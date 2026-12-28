# WARP usque (MASQUE): paths, the account file and Cloudflare's API — source after scripts/common/utils.sh
#
# Who does what: the service (daemon.sh) alone owns the tunnel and the account. run.sh (every Apply) and change_ip.sh
# only ask it (warp_usque_ask) and print what it says. release.sh works on the files while the service is stopped.
source "$(dirname -- "${BASH_SOURCE[0]}")/../utils.sh"

# Permanent files (they survive a release unzip of services/). config.json is symlinked into the service's folder.
#   config.json         the account in use; only an account that works takes its place
#   spare.json          a new account that could not be tried yet (network down): used before another is registered
#   config.json.backup  of version 14.2: the account replaced last, may still hold a place on the WARP+ key
#   replaced/*.json     accounts that are not used any more, until it is clear that they hold no place on the key
#   kept/*.json         of those, the ones that are not ours to throw away (set up by the admin, or unreadable)
#   plus_keys           hashes of the WARP+ keys that were set in the panel: a device on one of them is ours
#   plus_bad            "<hash> <time>": a WARP+ key that broke the tunnel, left out for a day
#   plus_settled        key and account for which nothing is left to do at Cloudflare while WARP is off
#   own_licence         "<device id> <licence>": what the admin had put on the device before the panel's key
#   registrations       times of the registrations of the last day
#   notice              messages for the admin that must not get lost before the next Apply
WARP_DATA="$HIDDIFY_DATA/services/warp/usque"
WARP_CONFIG="$WARP_DATA/config.json"

# While the service runs:
#   daemon      "<pid> <version>" of the running daemon
#   state       up | down | starting
#   transport   udp | tcp
#   connected   Cloudflare accepted the connection (written by on-connect.sh)
#   request     "<id> <command>" for the daemon, answer: "<id> <result>" and its messages
WARP_RUN=/run/hiddify-warp

# Seconds since the boot: the clock may be set while we wait, and bash's SECONDS follows it.
function warp_usque_now() {
    local up
    read -r up _ </proc/uptime
    echo "${up%%.*}"
}

# Of the service's own files. Not their times: an update keeps those of the release archive.
function warp_usque_version() {
    cat "$1"/{hiddify-warp.service,daemon.sh,on-connect.sh,utils.sh,../utils.sh} 2>/dev/null | sha256sum | cut -c1-16
}

function warp_usque_running() {
    local pid
    systemctl is-active --quiet hiddify-warp.service 2>/dev/null || return 1
    read -r pid _ 2>/dev/null <"$WARP_RUN/daemon" && kill -0 "$pid" 2>/dev/null
}

# Asks the running service for "sync" (the settings may have changed) or "new-ip" and prints its messages. $2: how many
# seconds to wait. Returns 0 when WARP works, 1 when not, 2 when there is no answer in time (the daemon goes on), 3 when
# somebody else's question is still being worked on, 4 when the service has ended.
function warp_usque_ask() {
    local command="$1" end id result rest gone=0
    end=$(($(warp_usque_now) + $2))
    (
        flock -w "$2" 9 || exit 3 # one question at a time
        mkdir -p "$WARP_RUN"
        id="$$-$RANDOM"
        rm -f "${WARP_RUN:?}/answer"
        echo "$id $command" >"$WARP_RUN/request.tmp" && mv -f "$WARP_RUN/request.tmp" "$WARP_RUN/request" || exit 2
        while [ "$(warp_usque_now)" -lt "$end" ]; do
            if [ -e "$WARP_RUN/answer" ] && read -r rest result <"$WARP_RUN/answer" && [ "$rest" = "$id" ]; then
                tail -n +2 "$WARP_RUN/answer"
                [ "$result" = ok ]
                exit
            fi
            if warp_usque_running; then
                gone=0
            elif [ $((gone += 1)) -gt 30 ]; then # not just being started again
                rm -f "${WARP_RUN:?}/request"
                exit 4
            fi
            sleep 0.5
        done
        exit 2
    ) 9>"$(lock_file warp-client)"
}

# usque on the account file $1. A time limit, as usque has none, and no stdin, as it may ask questions.
function warp_usque_run() {
    local cfg="$1"
    shift
    timeout "${WARP_API_TIMEOUT:-20}" "$WARP_USQUE" -c "$cfg" "$@" </dev/null
}

# A readable account file. (jq 1.6 ends with 0 on a file without any value: its output counts.)
function warp_usque_valid_config() {
    [ "$(jq -r '[.id, .access_token, .private_key] | all(type == "string" and length > 0)' "$1" 2>/dev/null)" = true ]
}

# Asks Cloudflare about the account file $1. Sets WARP_STATE:
#   free | limited | unlimited | team | ...   the account's type
#   broken     the file cannot be read
#   rejected   Cloudflare no longer knows this device
#   unknown    no answer (API blocked, down or rate limited): says nothing about the account
# and WARP_LICENCE, the key it is on (empty for a team account). After one "unknown" the API is not asked again until
# warp_usque_api_retry: every question may take the full time limit.
function warp_usque_read_account() {
    local out
    WARP_STATE=unknown WARP_LICENCE=
    if ! warp_usque_valid_config "$1"; then
        WARP_STATE=broken
        return
    fi
    [ -z "${WARP_API_DOWN:-}" ] || return
    out=$(warp_usque_run "$1" account info 2>&1)
    if grep -q '^Type:' <<<"$out"; then
        WARP_STATE=$(sed -n 's/^Type:[[:space:]]*//p' <<<"$out" | head -1 | tr -d '\r ' | tr '[:upper:]' '[:lower:]')
        WARP_LICENCE=$(sed -nE 's/^Licen[cs]e Key:[[:space:]]*//p' <<<"$out" | head -1 | tr -d '\r ')
    elif grep -qiE 'API errors:.*(not authorized|unauthorized|not found)' <<<"$out"; then
        WARP_STATE=rejected
    else
        WARP_API_DOWN=1
    fi
}

function warp_usque_api_retry() {
    WARP_API_DOWN=
}

# --- The WARP+ key -------------------------------------------------------------------------------------------------

function warp_usque_key_hash() {
    printf %s "$1" | sha256sum | cut -c1-16
}

# The WARP+ key of the panel. Fails when the settings cannot be read (that is not "no key").
function warp_usque_plus_key() {
    local key
    key=$(hconfig warp_plus_code 2>/dev/null) || return 1
    [ "$key" = null ] && key=
    echo "${key//[[:space:]]/}"
}

# Remembers the panel's key. Whose a device is then shows its licence alone, also after the key was changed or removed,
# and for devices that older versions put on the key. A key that is new here may be the one of a kept account.
function warp_usque_remember_key() {
    local key hash f
    key=$(warp_usque_plus_key) && [ -n "$key" ] || return 0
    hash=$(warp_usque_key_hash "$key")
    grep -qxF "$hash" "$WARP_DATA/plus_keys" 2>/dev/null && return 0
    echo "$hash" >>"$WARP_DATA/plus_keys"
    for f in "$WARP_DATA"/kept/*.json; do
        [ ! -e "$f" ] || warp_usque_mv_to replaced "$f"
    done
}

# After warp_usque_read_account: is that device on a key of the panel?
function warp_usque_is_ours() {
    [ -n "$WARP_LICENCE" ] && grep -qxF "$(warp_usque_key_hash "$WARP_LICENCE")" "$WARP_DATA/plus_keys" 2>/dev/null
}

# Takes the device of the account file $1 off a key of the panel, if it is on one. It goes on as a free account, also
# with its tunnel up. usque (4.2.1) calls Cloudflare's empty "done" answer (204) an error, so the account is asked again.
# Returns 1 when that was not possible (now).
function warp_usque_unbind() {
    warp_usque_read_account "$1"
    [ "$WARP_STATE" != unknown ] || return 1
    warp_usque_is_ours || return 0
    warp_usque_run "$1" account reset >/dev/null 2>&1 && return 0
    warp_usque_read_account "$1"
    [ "$WARP_STATE" != unknown ] && ! warp_usque_is_ours
}

# Before the panel's key goes on a device with another WARP+ key (after warp_usque_read_account): that one comes back
# when the panel's key does not work or is removed. Returns 1 when it cannot be written down: then the key must wait.
function warp_usque_save_own_licence() {
    local line
    [ "$WARP_STATE" != free ] && [ -n "$WARP_LICENCE" ] && ! warp_usque_is_ours || return 0
    line="$(jq -r .id "$WARP_CONFIG") $WARP_LICENCE"
    (umask 077 && echo "$line" >"$WARP_DATA/own_licence") 2>/dev/null
    [ "$(cat "$WARP_DATA/own_licence" 2>/dev/null)" = "$line" ]
}

function warp_usque_is_own_device() {
    local id licence
    [ -s "$WARP_DATA/own_licence" ] && read -r id licence <"$WARP_DATA/own_licence" &&
        [ "$id" = "$(jq -r .id "$1" 2>/dev/null)" ]
}

# Is usque's error $1 a refusal that will not change by itself? (No answer, or too many questions, says nothing.)
function warp_usque_refused() {
    grep -q 'API errors' <<<"$1" && ! grep -qiE 'too many requests|rate limit|try again' <<<"$1"
}

# Takes the device of $1 off the panel's key and gives an admin's own device its licence back.
# Returns 1 when something is left for later.
function warp_usque_release() {
    local id licence out
    warp_usque_unbind "$1" || return 1
    warp_usque_is_own_device "$1" || return 0
    read -r id licence <"$WARP_DATA/own_licence"
    if ! out=$(warp_usque_run "$1" account set -- "$licence" 2>&1); then
        warp_usque_refused "$out" || return 1
        mkdir -p "$WARP_DATA/kept" && mv -f "$WARP_DATA/own_licence" "$WARP_DATA/kept/own_licence"
        warp_usque_notice "Your own WARP+ key could not be put back on the WARP account (${out##*API errors: }); it is in $WARP_DATA/kept/own_licence"
        return 0
    fi
    rm -f "${WARP_DATA:?}/own_licence"
}

# --- Files ---------------------------------------------------------------------------------------------------------

function warp_usque_notice() {
    echo "$1" >>"$WARP_DATA/notice"
}

# mv_to DIR FILE: into a folder of WARP_DATA, under a new name
function warp_usque_mv_to() {
    local dir="$WARP_DATA/$1"
    mkdir -p "$dir" && mv -f "$2" "$(mktemp "$dir/XXXXXX.json")" && chmod 600 "$dir"/*.json
}

function warp_usque_private() {
    mkdir -p "$WARP_DATA" && chmod 700 "$WARP_DATA"
}

# The WARP of versions before 14.1 (WireGuard, wgcf): its folder there, and where the update of version 12 put it
WARP_OLD_DIRS=("$HIDDIFY_DATA/services/warp/wireguard" /opt/hiddify-manager/old/other/warp/wireguard)

# Its device is on the WARP+ key too. usque's account commands need only id and token, so it is put with the other
# accounts that are not used any more.
function warp_usque_adopt_wgcf() {
    local dir file licence tmp
    for dir in "${WARP_OLD_DIRS[@]}"; do
        for file in "$dir"/wgcf-account.toml{,.backup,.released}; do
            [ -f "$file" ] || continue
            licence=$(sed -nE "s/^license_key *= *['\"]?([^'\"]*).*/\1/p" "$file")
            if [ -n "$licence" ] && grep -qxF "$(warp_usque_key_hash "$licence")" "$WARP_DATA/plus_keys" 2>/dev/null; then
                tmp="$WARP_DATA/.wgcf.json"
                (umask 077 && sed -nE "s/^(device_id|access_token|private_key) *= *['\"]?([^'\"]*).*/\1 \2/p" "$file" |
                    jq -Rn '[inputs | split(" ") | {(if .[0] == "device_id" then "id" else .[0] end): .[1]}] | add' >"$tmp") &&
                    warp_usque_valid_config "$tmp" && warp_usque_mv_to replaced "$tmp" && rm -f "${file:?}"
            fi
        done
    done
}

# Its tunnel, when it is still set up: only one can own the "warp" interface. Not an admin's own wg-quick@warp.
function warp_usque_stop_old_wireguard() {
    local dir profile live=/etc/wireguard/warp.conf
    for dir in "${WARP_OLD_DIRS[@]}"; do
        for profile in "$dir"/{wgcf-profile,warp}.conf; do
            [ -f "$profile" ] || continue
            if [ ! -e "$live" ] || [ "$(grep '^PrivateKey' "$live")" = "$(grep '^PrivateKey' "$profile")" ]; then
                systemctl stop wg-quick@warp >/dev/null 2>&1
                systemctl disable wg-quick@warp >/dev/null 2>&1
            fi
            rm -f "${profile:?}" # once
        done
    done
}

# Gives back the places on the WARP+ key that devices of this server hold without using them, and files away or deletes
# their accounts. Returns 1 when something is left for later.
function warp_usque_settle_replaced() {
    local f left=0
    [ ! -s "$WARP_DATA/plus_keys" ] || warp_usque_adopt_wgcf
    f="$WARP_CONFIG.backup"
    if [ -e "$f" ] && [ -e "$WARP_CONFIG" ]; then
        # 14.2 put a copy of the account in use there when a registration failed
        if [ "$(jq -r .id "$f" 2>/dev/null)" = "$(jq -r .id "$WARP_CONFIG" 2>/dev/null)" ]; then
            rm -f "${f:?}"
        else
            warp_usque_mv_to replaced "$f"
        fi
    fi
    for f in "$WARP_DATA"/replaced/*.json; do
        [ -e "$f" ] || continue
        warp_usque_read_account "$f"
        case "$WARP_STATE" in
        unknown) left=1 ;;
        rejected) rm -f "${f:?}" ;; # nothing to miss
        broken) warp_usque_mv_to kept "$f" ;;
        *)
            if warp_usque_is_own_device "$f"; then # also when only its own licence is still missing
                warp_usque_release "$f" && warp_usque_mv_to kept "$f" || left=1
            elif warp_usque_is_ours; then
                warp_usque_unbind "$f" && rm -f "${f:?}" || left=1
            elif [ "$WARP_STATE" = free ]; then
                rm -f "${f:?}"
            else
                warp_usque_mv_to kept "$f"
            fi
            ;;
        esac
    done
    return $left
}

# Takes the device in use off a key of the panel that is not there any more (removed or changed; $1: the key now).
# Returns 1 when that has to wait, 2 when there was nothing to do.
function warp_usque_release_old_key() {
    local mark
    [ -s "$WARP_DATA/plus_keys" ] && [ -f "$WARP_CONFIG" ] || return 2
    mark="$(printf '%s' "$1" | cat - "$WARP_CONFIG" | sha256sum | cut -c1-16)"
    [ "$(cat "$WARP_DATA/plus_settled" 2>/dev/null)" != "$mark" ] || return 2
    warp_usque_read_account "$WARP_CONFIG"
    [ "$WARP_STATE" != unknown ] || return 1
    if [ "$WARP_LICENCE" != "$1" ] && { warp_usque_is_ours || warp_usque_is_own_device "$WARP_CONFIG"; }; then
        warp_usque_release "$WARP_CONFIG" || return 1
        echo "$mark" >"$WARP_DATA/plus_settled"
        return 0
    fi
    echo "$mark" >"$WARP_DATA/plus_settled"
    return 2
}
