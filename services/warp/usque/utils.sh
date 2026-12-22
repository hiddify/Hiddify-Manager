# WARP usque (MASQUE) helpers — source after scripts/common/utils.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../utils.sh"

# Permanent account file (survives a release unzip of services/). Symlinked into svc_dir for convenience.
function warp_usque_data_dir() {
    echo "$HIDDIFY_DATA/services/warp/usque"
}

function warp_usque_config() {
    echo "$(warp_usque_data_dir)/config.json"
}

function warp_usque_real_test() {
    local tries="${1:-1}"
    local delay="${WARP_TEST_SLEEP:-2}"
    local i
    for ((i = 1; i <= tries; i++)); do
        if warp_fetch_trace >/dev/null; then
            success "WARP is WORKING!"
            return 0
        fi
        [ "$i" -lt "$tries" ] && sleep "$delay"
    done
    info "WARP is not working (yet)"
    return 1
}

function stop_other_warp_backends() {
    # Only one process may own the "warp" interface.
    systemctl stop --now wg-quick@warp >/dev/null 2>&1 || true
    systemctl disable wg-quick@warp >/dev/null 2>&1 || true
    ip link show warp >/dev/null 2>&1 && ip link delete warp >/dev/null 2>&1 || true
}

function install_warp_usque_unit() {
    local svc_dir="${1:-.}"
    mkdir -p /opt/hiddify-manager/data/log/system
    ln -sfn "$(realpath "$svc_dir/hiddify-warp.service")" /etc/systemd/system/hiddify-warp.service
    systemctl daemon-reload
    systemctl enable hiddify-warp.service
}

function warp_usque_exec() {
    local svc_dir="${1:-.}"
    shift
    local cfg
    cfg=$(warp_usque_config)
    (cd "$svc_dir" && ./usque -c "$cfg" "$@")
}

function warp_usque_account_field() {
    local svc_dir="${1:-.}"
    local pattern="${2:?}"
    warp_usque_exec "$svc_dir" account info 2>/dev/null |
        awk -v pat="$pattern" '
            $0 ~ pat {
                sub(/^[^:]*:[[:space:]]*/, "")
                sub(/[[:space:]\r]+$/, "")
                print
                exit
            }
        '
}

# Only replace an account that is known to be free, unless WARP_FORCE_RESET=1.
# Paid accounts (limited/unlimited/team) and unreachable/unknown accounts are kept
# so a transient failure cannot burn WARP+ device seats or wipe an imported config.
function warp_usque_may_reset() {
    local svc_dir="${1:-.}"
    local type
    [ -f "$(warp_usque_config)" ] || return 0
    [ "${WARP_FORCE_RESET:-}" = 1 ] && return 0
    type=$(warp_usque_account_field "$svc_dir" '^Type:' | tr '[:upper:]' '[:lower:]')
    [ "$type" = "free" ] && return 0
    warning "WARP account type is '${type:-unknown}': keeping existing account"
    return 1
}

# Unbind a discarded config's device from its WARP+ license to free the device seat.
function warp_usque_unbind_config() {
    local svc_dir="${1:-.}"
    local cfg="${2:-$(warp_usque_config)}"
    [ -f "$cfg" ] || return 0
    (cd "$svc_dir" && ./usque -c "$cfg" account reset >/dev/null 2>&1) || true
}

function apply_warp_usque_plus() {
    local svc_dir="${1:-.}"
    local key current_key
    WARP_PLUS_CHANGED=0
    # Set WARP_USQUE_SKIP_PLUS=1 for a last-chance connect without a bad license key.
    [ "${WARP_USQUE_SKIP_PLUS:-}" = 1 ] && return 0
    key=$(hconfig warp_plus_code 2>/dev/null || true)
    key=${key//[[:space:]]/}
    [ -z "$key" ] && return 0
    current_key=$(warp_usque_account_field "$svc_dir" '^Licen[cs]e Key:')
    if [ "$current_key" = "$key" ]; then
        info "WARP+ license already applied"
        return 0
    fi
    if warp_usque_exec "$svc_dir" account set "$key"; then
        WARP_PLUS_CHANGED=1
        success "WARP+ license applied"
        return 0
    fi
    warning "WARP+ license failed; continuing with the current account"
    return 1
}

function reset_warp_usque_account() {
    local svc_dir="${1:-.}"
    local data cfg prev=""
    data=$(warp_usque_data_dir)
    cfg=$(warp_usque_config)
    warp_usque_may_reset "$svc_dir" || return 1
    echo "Resetting WARP (usque) account..."
    mkdir -p "$data"
    if [ -e "$cfg" ]; then
        # Keep the account the run started with as the backup, not one registered a moment ago.
        if [ -z "${WARP_USQUE_BACKED_UP:-}" ]; then
            cp -f "$cfg" "$data/config.json.backup" 2>/dev/null || true
            export WARP_USQUE_BACKED_UP=1
        fi
        prev=$(mktemp "$data/.config.json.prev.XXXXXX")
        mv -f "$cfg" "$prev" 2>/dev/null || true
    elif [ -e "$svc_dir/config.json" ] && [ ! -L "$svc_dir/config.json" ]; then
        # Leftover from before configs lived in data/: archive it.
        cp -f "$svc_dir/config.json" "$data/config.json.backup" 2>/dev/null || true
        prev=$(mktemp "$data/.config.json.prev.XXXXXX")
        mv -f "$svc_dir/config.json" "$prev" 2>/dev/null || true
    fi
    rm -f "$svc_dir/config.json" "$cfg"
    local rc=0
    # -a is Cloudflare's register flag. This service is started only after an admin accepted the terms in the panel.
    (cd "$svc_dir" && ./usque register -a -m hiddify -n "$(hostname)" -c "$cfg") || rc=$?
    if [ "$rc" != 0 ]; then
        if [ -n "$prev" ] && [ -f "$prev" ]; then
            mv -f "$prev" "$cfg"
        elif [ -e "$data/config.json.backup" ]; then
            cp -f "$data/config.json.backup" "$cfg"
        fi
        ensure_warp_data_links usque "$svc_dir"
        return $rc
    fi
    if [ -n "$prev" ] && [ -f "$prev" ]; then
        warp_usque_unbind_config "$svc_dir" "$prev"
        rm -f "$prev"
    fi
    ensure_warp_data_links usque "$svc_dir"
    apply_warp_usque_plus "$svc_dir" || true
}

function _restart_warp_usque() {
    stop_other_warp_backends
    systemctl restart hiddify-warp.service
}

function check_warp_usque_connection() {
    local svc_dir="${1:-.}"
    local cfg tries delay reenrolled=0
    cfg=$(warp_usque_config)
    tries="${WARP_TEST_TRIES:-15}"
    delay="${WARP_RESTART_DELAY:-2}"
    echo "Checking WARP (usque)..."
    ensure_warp_data_links usque "$svc_dir"
    if ! [ -f "$cfg" ]; then
        reset_warp_usque_account "$svc_dir" || return $?
    fi
    apply_warp_usque_plus "$svc_dir" || true
    if ! warp_usque_exec "$svc_dir" enroll </dev/null >/dev/null 2>&1; then
        info "WARP enroll failed; regenerating key on the existing account"
        if warp_usque_exec "$svc_dir" enroll -r </dev/null >/dev/null 2>&1; then
            reenrolled=1
        else
            info "WARP enroll with new key failed; registering a new account"
            reset_warp_usque_account "$svc_dir" || return $?
            warp_usque_exec "$svc_dir" enroll </dev/null >/dev/null 2>&1 || return $?
        fi
    fi
    ensure_warp_data_links usque "$svc_dir"
    install_warp_usque_unit "$svc_dir"
    _restart_warp_usque
    echo "Starting WARP... checking real connectivity"
    sleep "$delay"
    if warp_usque_real_test "$tries"; then
        return 0
    fi
    if [ "$reenrolled" = 0 ]; then
        info "WARP connectivity failed; regenerating key on the existing account"
        if warp_usque_exec "$svc_dir" enroll -r </dev/null >/dev/null 2>&1; then
            ensure_warp_data_links usque "$svc_dir"
            _restart_warp_usque
            sleep "$delay"
            if warp_usque_real_test "$tries"; then
                return 0
            fi
        fi
    fi
    info "WARP connectivity failed; registering a new account"
    reset_warp_usque_account "$svc_dir" || return $?
    warp_usque_exec "$svc_dir" enroll </dev/null >/dev/null 2>&1 || return $?
    ensure_warp_data_links usque "$svc_dir"
    _restart_warp_usque
    sleep "$delay"
    warp_usque_real_test "$tries" || return $?
}
