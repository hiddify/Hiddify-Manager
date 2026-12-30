#!/bin/bash
# The WARP service: runs usque as the "warp" interface (xray / hiddify-core bind to it) and keeps it working.
#
# It alone starts and stops the tunnel and changes the account, so nothing here can run twice at the same time:
#   bring the tunnel up (UDP, else TCP) -> settle the WARP+ key and old devices -> watch it -> bring it up again ...
# and when it does not come up: renew or replace the account, as rarely as possible, and go on trying.
cd "$(dirname -- "$0")" || exit 1
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
WARP_USQUE="$PWD/usque"
ERR_LOG="$HIDDIFY_DATA/log/warp.err.log"

UP=           # the tunnel carries traffic
UP_SINCE=     # since when
TUNNEL=       # usque's PID
TRANSPORT=    # udp or tcp, of that usque
LOADED=       # hash of the account file it was started with
HAS_IPV6=     # this server had IPv6 at the last bring_up
REACHED=      # Cloudflare answered in the last bring_up (so the network is not the problem)
NO_TUN=       # usque may not use the TUN device
TCP_UNTIL=    # UDP does not work well here: TCP first until then
BUSY=         # packets received in the last check interval
UDP_AT=       # on TCP, maybe only because of an outage: when to look at UDP again
SHORT=0       # UDP tunnels in a row that died within minutes
KEY_SENT=     # the WARP+ key was sent, but the answer got lost
MAINTAIN_AT=  # when to settle what could not be settled now
DOWN_SINCE=   # when the tunnel was found dead
REPAIR_AT=    # when a dead tunnel may be the account's fault again (not before)
REPAIR_BLIND= # that last look was while nothing of Cloudflare could be reached
TASK_ID=      # the request being worked on
TASK=         # sync or new-ip
NEW_IP=       # the new account that a new-ip request asked for is in use
NOTES=        # messages for its answer
PAUSE=0       # seconds of the last pause between two rounds of tries

# note info|success|warning|error TEXT: for the log, and for the one who asked (run.sh prints it in the Apply window).
# What nobody asked for is in the log only: the next Apply must not warn about an outage that is long over. What the
# admin has to know anyway goes through warp_usque_notice.
function note() {
    echo "$(date '+%F %T') $2"
    [ -z "$TASK" ] || NOTES+="$("$1" "$2" 2>&1)"$'\n'
}

# Takes the waiting request. It is taken before its settings are read and answered by its own id: one that comes in
# during the work gets its own turn. (A task that is still open then has nobody waiting for it any more.)
function take_request() {
    requested || return 1
    read -r TASK_ID TASK <"$WARP_RUN/request"
    rm -f "${WARP_RUN:?}/request"
    NOTES=
    [ -n "$TASK" ]
}

function requested() {
    [ -e "$WARP_RUN/request" ]
}

# answer ok|failed
function answer() {
    local line
    [ -n "$TASK" ] || return 0
    if [ -s "$WARP_DATA/notice" ]; then
        while read -r line; do NOTES+="$(warning "$line" 2>&1)"$'\n'; done <"$WARP_DATA/notice"
        rm -f "${WARP_DATA:?}/notice"
    fi
    printf '%s %s\n%s' "$TASK_ID" "$1" "$NOTES" >"$WARP_RUN/answer.tmp" && mv -f "$WARP_RUN/answer.tmp" "$WARP_RUN/answer"
    TASK='' TASK_ID='' NOTES=''
}

function set_state() {
    echo "$1" >"$WARP_RUN/state"
}

# at_most_until VAR TIME: sets VAR unless it is sooner already
function at_most_until() {
    [ -n "${!1}" ] && [ "${!1}" -le "$2" ] || printf -v "$1" %s "$2"
}

# --- The tunnel ----------------------------------------------------------------------------------------------------

function stop_tunnel() {
    UP=
    if [ -n "$TUNNEL" ]; then
        kill "$TUNNEL" 2>/dev/null
        for _ in {1..30}; do
            kill -0 "$TUNNEL" 2>/dev/null || break
            sleep 0.1
        done
        kill -9 "$TUNNEL" 2>/dev/null
        wait "$TUNNEL" 2>/dev/null
        TUNNEL=
    fi
    ip link show warp >/dev/null 2>&1 && ip link delete warp >/dev/null 2>&1
}

function config_hash() {
    sha256sum 2>/dev/null <"${1:-$WARP_CONFIG}"
}

function host_is_ipv6_only() {
    [ -z "$(ip -4 route show default 2>/dev/null)" ] && [ -n "$(ip -6 route show default 2>/dev/null)" ]
}

# start_tunnel udp|tcp ACCOUNT_FILE
function start_tunnel() {
    local args=(nativetun -c "$2" -n warp --always-reconnect --on-connect "$PWD/on-connect.sh")
    stop_tunnel
    rm -f "${WARP_RUN:?}/connected"
    [ -n "$HAS_IPV6" ] || args+=(--no-tunnel-ipv6)
    # usque knows no IPv6 address of Cloudflare for TCP
    if host_is_ipv6_only; then args+=(--ipv6); elif [ "$1" = tcp ]; then args+=(--http2); fi
    TRANSPORT=$1
    echo "$1" >"$WARP_RUN/transport"
    LOADED=$(config_hash "$2")
    LOG_START=$(stat -c %s "$ERR_LOG" 2>/dev/null || echo 0)
    "$WARP_USQUE" "${args[@]}" 9>&- &
    TUNNEL=$!
}

# Without any IPv4 route the kernel drops the replies that come out of the tunnel (rp_filter): give them one, only for
# the address of the tunnel.
function route_replies() {
    local ip
    host_is_ipv6_only && ip link show warp >/dev/null 2>&1 || return 0
    ip=$(jq -r '.ipv4 // empty' "$WARP_CONFIG")
    ip route replace default dev warp table 8911 2>/dev/null
    [ -z "$ip" ] || ip rule show | grep -q "from $ip lookup 8911" || ip rule add from "$ip" lookup 8911 2>/dev/null
}

# Any answer through the tunnel within 3 seconds, from any of three places (asked at the same time).
function carries_traffic() {
    local url pids=() pid rc=1
    for url in https://www.cloudflare.com/cdn-cgi/trace https://1.1.1.1/cdn-cgi/trace http://www.gstatic.com/generate_204; do
        warp_curl -o /dev/null --max-time 3 "$url" 9>&- &
        pids+=($!)
    done
    for pid in "${pids[@]}"; do wait "$pid" && rc=0; done
    return $rc
}

# How often usque says that Cloudflare refuses this account (a stale or unknown device). UDP; TCP.
function refusals() {
    tail -c "+$((LOG_START + 1))" "$ERR_LOG" 2>/dev/null |
        grep -cE 'Application error|login failed|server responded with 40[13]'
}

# try_tunnel udp|tcp ACCOUNT_FILE. 0: works. 1: connected, but nothing comes back. 2: no connection. 3: refused.
function try_tunnel() {
    local start connected=
    start_tunnel "$@"
    start=$(warp_usque_now)
    while kill -0 "$TUNNEL" 2>/dev/null; do
        if [ -e "$WARP_RUN/connected" ]; then
            REACHED=1
            connected=${connected:-$(warp_usque_now)}
            route_replies
            if carries_traffic; then
                tunnel_is_up
                return 0
            fi
            [ $(($(warp_usque_now) - connected)) -lt "$WARP_WAIT_TRAFFIC" ] || return 1
        elif [ "$(refusals)" -ge 2 ]; then
            REACHED=1
            return 3
        elif [ $(($(warp_usque_now) - start)) -ge "$WARP_WAIT_CONNECT" ]; then
            return 2
        fi
        sleep 0.3
    done
    tail -c "+$((LOG_START + 1))" "$ERR_LOG" 2>/dev/null | grep -qiE 'TUN device.*(not permitted|denied|no such)' && NO_TUN=1
    return 2
}

function tunnel_is_up() {
    UP=1
    UP_SINCE=$(warp_usque_now)
    UDP_AT=
    # Over TCP although UDP may be fine: the network just came back, or bad luck with UDP. One look later.
    if [ "$TRANSPORT" = tcp ]; then UDP_AT=${TCP_UNTIL:-$((UP_SINCE + WARP_UDP_AGAIN))}; fi
    set_state up
    note info "WARP is connected ($TRANSPORT)"
}

# Over UDP, else over TCP (slower), for networks that block UDP or spoil it. On some servers up to a third of the
# connections are accepted but no packet ever comes back (any usque version, UDP and TCP); usque does not notice, and
# only a new connection helps: hence the repeated tries. $1: account file (default: the one in use).
function bring_up() {
    local transport order=(udp tcp)
    set_state starting
    REACHED= NO_TUN=
    HAS_IPV6=
    if warp_host_has_ipv6 || warp_host_has_ipv6; then HAS_IPV6=1; fi
    if [ -n "$TCP_UNTIL" ]; then
        if [ "$(warp_usque_now)" -lt "$TCP_UNTIL" ]; then order=(tcp udp); else TCP_UNTIL=; fi
    fi
    if host_is_ipv6_only; then order=(udp); fi
    for transport in "${order[@]}"; do
        for _ in 1 2 3; do
            try_tunnel $transport "${1:-$WARP_CONFIG}"
            case $? in
            0) return 0 ;;
            2) break ;;
            3) return 1 ;; # the account's fault, not the way's
            esac
            [ -z "$NO_TUN" ] || return 1
        done
    done
    return 1
}

# --- The account ---------------------------------------------------------------------------------------------------

# Registrations a day: three, or one where nothing of Cloudflare can be reached. A new account does not open a blocked
# network, and Cloudflare refuses servers that register too often.
function may_register() {
    local file="$WARP_DATA/registrations" now limit=3
    [ -n "$REACHED" ] || limit=1
    now=$(date +%s)
    if [ -f "$file" ]; then
        awk -v now="$now" '$1 > now - 86400 && $1 <= now' "$file" >"$file.tmp" && mv -f "$file.tmp" "$file"
    fi
    [ "$(cat "$file" 2>/dev/null | wc -l)" -lt $limit ]
}

# Puts a new account into spare.json. $1: "forced" (the admin asked for it: no daily limit) or nothing.
function register() {
    local new="$WARP_DATA/.new.json" file="$WARP_DATA/registrations" out rc lines
    if ! warp_in_use; then return 1; fi # only after an admin accepted Cloudflare's terms in the panel
    if [ "${1:-}" != forced ] && ! may_register; then
        note info "WARP: enough new accounts for today; going on with the current one"
        return 1
    fi
    # Counted before: a full disk or an end in the middle must not lift the limit
    lines=$(cat "$file" 2>/dev/null | wc -l)
    date +%s >>"$file"
    if [ "$(cat "$file" 2>/dev/null | wc -l)" -le "$lines" ]; then
        note warning "WARP cannot write to its folder (is the disk full?): $WARP_DATA"
        return 1
    fi
    rm -f "${WARP_DATA:?}/.new.json"
    out=$(warp_usque_run "$new" register -a -m hiddify -n "$(hostname)" 2>&1) # -a: accept the terms, see above
    rc=$?
    # Cloudflare has made no device, or the admin asked for it: not counted
    if [ "${1:-}" = forced ] || { [ $rc != 0 ] && [ $rc != 124 ] && ! grep -q 'Enrolling device key' <<<"$out"; }; then
        sed -i '$ d' "$file"
    fi
    if [ "$rc" != 0 ] || ! warp_usque_valid_config "$new"; then
        rm -f "${WARP_DATA:?}/.new.json"
        out=$(grep -vi 'config file' <<<"$out" | grep -oE '(API errors|[Ff]ailed to).*' | tail -1)
        note warning "Cloudflare did not register a new WARP account: ${out:-no answer}"
        [ -n "$UP" ] || REPAIR_AT=$(($(warp_usque_now) + 900))
        return 1
    fi
    chmod 600 "$new"
    mv -f "$new" "$WARP_DATA/spare.json" || return 1
    note info "Registered a new WARP account"
}

# Connects with a new account. Only when it works it takes the place of the current one, so neither a refused
# registration nor a network problem costs the account; it then stays as spare.json for the next try. $1 as for
# register, or "own": the current account is the admin's own and is tried once more before it is given up.
function try_new_account() {
    local spare="$WARP_DATA/spare.json"
    warp_usque_valid_config "$spare" || register "${1:-}" || return 1
    if bring_up "$spare" && [ "${1:-}" = own ]; then
        # Maybe the network only came back just now
        bring_up && return 0
        bring_up "$spare"
    fi
    if [ -z "$UP" ]; then
        if [ "$(refusals)" -gt 0 ]; then rm -f "${spare:?}"; fi
        stop_tunnel
        return 1
    fi
    [ ! -e "$WARP_CONFIG" ] || warp_usque_mv_to replaced "$WARP_CONFIG"
    mv -f "$spare" "$WARP_CONFIG"
    ensure_warp_data_links usque "$PWD"
}

# Enrolls the tunnel key of the account again (a "registration-stale" tunnel works after it). A new key only when the
# old one is unusable: after a timeout, Cloudflare could have the new one while the file has the old. On a copy, as
# usque empties the file before it writes.
function enroll() {
    local new="$WARP_DATA/.new.json" out
    cp -f "$WARP_CONFIG" "$new" || return 1
    if ! out=$(warp_usque_run "$new" enroll 2>&1); then
        if ! grep -qiE 'invalid public key|failed to get private key' <<<"$out" ||
            ! warp_usque_run "$new" enroll -r >/dev/null 2>&1; then
            rm -f "${WARP_DATA:?}/.new.json"
            return 1
        fi
    fi
    warp_usque_valid_config "$new" || return 1
    chmod 600 "$new"
    mv -f "$new" "$WARP_CONFIG"
}

# The tunnel does not come up: maybe the account's fault. Once an hour, sooner when Cloudflare's API gave no answer, and
# at once when an admin asks or Cloudflare can be reached again.
function repair_account() {
    local before
    if [ "$TASK" = new-ip ]; then
        before=
        account_is_own && before=1
        try_new_account forced || return 1
        [ -z "$before" ] || warp_usque_notice "$OWN_REPLACED"
        NEW_IP=1
        return 0
    fi
    if [ -n "$REPAIR_AT" ] && [ "$(warp_usque_now)" -lt "$REPAIR_AT" ]; then
        # an Apply changes nothing about a network where nothing of Cloudflare can be reached
        [ -n "$REACHED" ] && { [ -n "$TASK" ] || [ -n "$REPAIR_BLIND" ]; } || return 1
    fi
    REPAIR_BLIND=1
    [ -z "$REACHED" ] || REPAIR_BLIND=
    REPAIR_AT=$(($(warp_usque_now) + 3600))
    note info "WARP does not connect; renewing the key of this account"
    enroll && [ -z "$REPAIR_BLIND" ] && bring_up && return 0
    warp_usque_read_account "$WARP_CONFIG"
    if warp_usque_is_ours && [ -z "$REPAIR_BLIND" ]; then
        # The WARP+ key may be what Cloudflare does not like. It goes on again as soon as WARP is up, and is left out
        # for a day only when WARP breaks with it then (apply_key): now it may as well have been the network.
        if warp_usque_release "$WARP_CONFIG"; then
            bring_up && return 0
            warp_usque_read_account "$WARP_CONFIG"
        fi
    fi
    case "$WARP_STATE" in
    unknown | broken) # no answer from the API: it says nothing about the account
        REPAIR_AT=$(($(warp_usque_now) + WARP_API_AGAIN))
        return 1
        ;;
    rejected)
        note info "Cloudflare no longer knows this WARP account"
        try_new_account
        ;;
    free) try_new_account ;;
    *)
        if warp_usque_is_ours; then
            try_new_account # the WARP+ key goes on it afterwards
        elif [ $(($(warp_usque_now) - DOWN_SINCE)) -lt "$WARP_OWN_ACCOUNT_WAIT" ]; then
            note info "The WARP account ($WARP_STATE) was not set up by the panel: giving it ten minutes before trying another one"
            REPAIR_AT=$((DOWN_SINCE + WARP_OWN_ACCOUNT_WAIT))
            return 1
        else
            before=$(config_hash)
            try_new_account own || return 1
            [ "$(config_hash)" = "$before" ] ||
                warp_usque_notice "Your own WARP account does not connect any more; WARP uses a new free account. Yours is kept in $WARP_DATA/kept"
        fi
        ;;
    esac
}

# --- The WARP+ key -------------------------------------------------------------------------------------------------

function leave_out_key() {
    echo "$(warp_usque_key_hash "$1") $(date +%s)" >"$WARP_DATA/plus_bad"
    note warning "WARP does not connect with this WARP+ key; it goes on without it. The key is tried again after a day."
    at_most_until MAINTAIN_AT $(($(warp_usque_now) + WARP_KEY_AGAIN))
}

# Puts the panel's key on the device in use; the tunnel is up. Returns 1 when it has to be looked at again later. When
# WARP does not come up any more it is an outage: then the main loop goes on, and the key is settled when WARP is back.
function apply_key() {
    local key="$1" out bad='' since='' age
    [ -s "$WARP_DATA/plus_bad" ] && read -r bad since <"$WARP_DATA/plus_bad"
    if [ "$bad" = "$(warp_usque_key_hash "$key")" ]; then
        age=$(($(date +%s) - ${since:-0}))
        if [ "$age" -ge 0 ] && [ "$age" -lt "$WARP_KEY_AGAIN" ]; then
            note warning "WARP works without the WARP+ key: it did not connect with this key. The key is tried again after a day."
            at_most_until MAINTAIN_AT $(($(warp_usque_now) + WARP_KEY_AGAIN - age))
            return 0
        fi
    fi
    rm -f "${WARP_DATA:?}/plus_bad"
    warp_usque_read_account "$WARP_CONFIG"
    if [ "$WARP_STATE" = rejected ]; then
        note info "WARP works, but Cloudflare no longer knows this account: a new one for the WARP+ key"
        try_new_account || return 1
        warp_usque_read_account "$WARP_CONFIG"
    fi
    case "$WARP_STATE" in
    free | limited | unlimited) ;;
    unknown | broken | rejected) return 1 ;;
    *)
        note info "WARP uses a $WARP_STATE account; the WARP+ key of the panel is not used"
        return 0
        ;;
    esac
    if [ "$WARP_LICENCE" != "$key" ]; then
        bad=$(cat "$WARP_DATA/own_licence" 2>/dev/null)
        warp_usque_save_own_licence || return 1
        rm -f "${WARP_DATA:?}/plus_settled"
        if ! out=$(warp_usque_run "$WARP_CONFIG" account set -- "$key" 2>&1); then
            if warp_usque_refused "$out"; then
                [ -n "$bad" ] || rm -f "${WARP_DATA:?}/own_licence" # the own key is still on the device
                note warning "WARP works, but the WARP+ key was not accepted: ${out##*API errors: }"
                return 0
            fi
            KEY_SENT=1 # it may be on the device now
            return 1
        fi
        note success "WARP+ license applied"
    elif [ -z "$KEY_SENT" ]; then
        return 0 # on the device, and the tunnel was started with it
    fi
    KEY_SENT=
    bring_up || { enroll && bring_up; } || {
        warp_usque_api_retry
        if warp_usque_release "$WARP_CONFIG"; then bring_up; else try_new_account; fi && leave_out_key "$key"
    }
    return 0
}

# Settles everything that needs Cloudflare's API. What gets no answer is tried again in ten minutes. Only the key needs
# the tunnel up; a removed one is taken off also when WARP cannot connect.
function maintain() {
    local key left=0
    if requested && ! grep -q new-ip "$WARP_RUN/request"; then take_request; fi # before its settings are read
    MAINTAIN_AT=
    warp_usque_api_retry
    warp_usque_remember_key
    warp_usque_settle_replaced || left=1 # first, so that the key finds these places free
    if ! key=$(warp_usque_plus_key); then
        left=1
    elif [ -n "$key" ] && [ -n "$UP" ]; then
        apply_key "$key" || left=1
        [ -z "$UP" ] || warp_usque_settle_replaced || left=1 # a key that breaks WARP may have cost the account
    else
        [ -n "$key" ] || rm -f "${WARP_DATA:?}/plus_bad"
        warp_usque_release_old_key "$key"
        case $? in
        0) note info "The WARP+ key was taken off this server's device" ;;
        1) left=1 ;;
        esac
    fi
    if [ $left = 1 ]; then
        note info "WARP: something about the account could not be settled with Cloudflare; asking again in ten minutes"
        at_most_until MAINTAIN_AT $(($(warp_usque_now) + WARP_SETTLE_AGAIN))
    fi
}

# --- Requests ------------------------------------------------------------------------------------------------------

function current_ip() {
    warp_fetch_trace | sed -n 's/^ip=//p'
}

OWN_REPLACED="Your own WARP account was replaced for the new IP; it is kept in $WARP_DATA/kept"

# Set up by the admin, not by the panel
function account_is_own() {
    warp_usque_api_retry
    warp_usque_read_account "$WARP_CONFIG"
    [[ "$WARP_STATE" != @(unknown|free|rejected|broken) ]] && ! warp_usque_is_ours
}

function change_ip() {
    local before after='' own=
    before=$(current_ip)
    if account_is_own; then own=1; fi
    for _ in 1 2 3; do # each try registers one account
        if ! try_new_account forced; then
            note error "No new WARP account; the current one is kept"
            break
        fi
        [ -z "$own" ] || warp_usque_notice "$OWN_REPLACED"
        own=
        maintain
        [ "$TASK" = new-ip ] || return # nobody waits for the IP any more, somebody else has asked for something
        if [ -z "$UP" ]; then
            note error "WARP lost its connection with the new account; it goes on trying"
            break
        fi
        after=$(current_ip)
        if [ -z "$after" ]; then
            note info "WARP uses a new account; its IP could not be read"
            answer ok
            return
        elif [ "$after" != "$before" ]; then
            note success "WARP IP has been updated from '$before' to '$after'"
            answer ok
            return
        fi
    done
    if [ -n "$UP" ] && [ -n "$after" ]; then note error "Cloudflare gave the same WARP IP ($before) again. Try again later."; fi
    answer failed
}

# The settings may have changed. Leaves the tunnel alone unless something about it did.
function sync() {
    if [ "$(config_hash)" != "$LOADED" ]; then
        note info "The WARP account file was changed; connecting with it"
        UP=
    elif [ -z "$HAS_IPV6" ] && warp_host_has_ipv6; then
        note info "This server has IPv6 now; connecting again with it"
        UP=
    elif ! carries_traffic && ! carries_traffic; then
        UP=
    else
        maintain
    fi
    [ -z "$UP" ] || answer ok # otherwise when it is up again
}

# --- The loop ------------------------------------------------------------------------------------------------------

function received_packets() {
    cat "${WARP_SYS:-/sys}/class/net/warp/statistics/rx_packets" 2>/dev/null || echo 0
}

# The tunnel died: when UDP tunnels only ever live for minutes, TCP is the better way for a day.
function tunnel_died() {
    UP=
    [ "$TRANSPORT" = udp ] || return 0
    if [ $(($(warp_usque_now) - UP_SINCE)) -ge 300 ]; then
        SHORT=0
    elif [ $((SHORT += 1)) -ge 3 ]; then
        SHORT=0
        TCP_UNTIL=$(($(warp_usque_now) + WARP_TCP_FOR))
        note info "WARP over UDP does not last here; using TCP for a day"
    fi
}

# Returns when the tunnel has to be brought up (again).
function watch_tunnel() {
    local now check_at trim_at=0 last failures=0
    last=$(received_packets)
    check_at=$(($(warp_usque_now) + WARP_CHECK_EVERY))
    while [ -n "$UP" ]; do
        if [ -z "$TASK" ] && ! take_request; then sleep "$WARP_POLL"; fi
        now=$(warp_usque_now)
        if ! kill -0 "$TUNNEL" 2>/dev/null; then
            note info "usque ended; starting it again"
            UP=
        elif [ "$TASK" = new-ip ]; then
            change_ip
        elif [ -n "$TASK" ]; then
            sync
        elif [ -n "$MAINTAIN_AT" ] && [ "$now" -ge "$MAINTAIN_AT" ]; then
            maintain
            [ -z "$UP" ] || answer ok
        elif [ -n "$UDP_AT" ] && [ "$now" -ge "$UDP_AT" ] &&
            { [ -z "$TCP_UNTIL" ] || [ "${BUSY:-0}" -lt 200 ] || [ "$now" -ge $((UDP_AT + WARP_TCP_FOR)) ]; }; then
            # Where UDP is blocked this costs some seconds: soon after an outage, then once a day at a quiet moment
            note info "WARP is on TCP since UDP did not work; trying UDP again"
            TCP_UNTIL=
            bring_up
            [ -z "$UP" ] || [ "$TRANSPORT" != tcp ] || UDP_AT=$(($(warp_usque_now) + WARP_TCP_FOR)) TCP_UNTIL=$UDP_AT
        elif [ "$now" -ge "$check_at" ]; then
            if [ "$(received_packets)" != "$last" ] || carries_traffic; then
                failures=0
                check_at=$((now + WARP_CHECK_EVERY))
            elif [ $((failures += 1)) -ge 3 ]; then
                note info "Nothing comes through WARP any more; connecting again"
                tunnel_died
            else
                check_at=$((now + WARP_CHECK_AGAIN))
            fi
            BUSY=$(($(received_packets) - last))
            last=$(received_packets)
        elif [ "$now" -ge "$trim_at" ]; then
            trim_logs
            trim_at=$((now + 600))
        fi
    done
}

# The log files stay open for as long as the service runs: shortened in place.
function trim_logs() {
    local log
    for log in "$HIDDIFY_DATA"/log/warp.{out,err}.log; do
        [ -f "$log" ] && [ "$(wc -l <"$log")" -gt 6000 ] || continue
        tail -n 3000 "$log" >"$log.tmp" && cat "$log.tmp" >"$log"
        rm -f "${log:?}.tmp"
    done
}

# Waits before the next round of tries: longer each time up to $1 seconds, but not when somebody asks. The usque of the
# last try goes on trying meanwhile and may get through by itself.
function pause() {
    local end
    PAUSE=$((PAUSE == 0 ? 5 : PAUSE * 2))
    [ "$PAUSE" -le "$1" ] || PAUSE=$1
    end=$(($(warp_usque_now) + PAUSE))
    [ -n "$TUNNEL" ] || [ ! -e "$WARP_CONFIG" ] || [ -n "$NO_TUN" ] || start_tunnel "${TRANSPORT:-udp}" "$WARP_CONFIG"
    while [ "$(warp_usque_now)" -lt "$end" ] && ! requested; do
        if [ -n "$TUNNEL" ] && [ -e "$WARP_RUN/connected" ] && [ "$LOADED" = "$(config_hash)" ] && carries_traffic; then
            tunnel_is_up
            break
        fi
        sleep "$WARP_POLL"
    done
    trim_logs
}

# No way to connect now: says why ($1) and waits (up to $2 seconds).
function give_up_for_now() {
    set_state down
    note warning "$1"
    answer failed
    pause "$2"
}

# Times in seconds; the self-check shortens them
: "${WARP_POLL:=2}" "${WARP_WAIT_CONNECT:=12}" "${WARP_WAIT_TRAFFIC:=6}" "${WARP_CHECK_EVERY:=30}" "${WARP_CHECK_AGAIN:=5}"
: "${WARP_UDP_AGAIN:=600}" "${WARP_TCP_FOR:=86400}" "${WARP_API_AGAIN:=120}" "${WARP_SETTLE_AGAIN:=600}" "${WARP_KEY_AGAIN:=86400}" "${WARP_OWN_ACCOUNT_WAIT:=600}"

mkdir -p "$WARP_RUN" "$HIDDIFY_DATA/log"
warp_usque_private
exec 9>"$(lock_file warp-daemon)"
flock -w 10 9 || { echo "another WARP service is running"; exit 1; }
trap 'stop_tunnel; set_state down; exit 0' TERM INT
pkill -f "^$WARP_USQUE nativetun" 2>/dev/null # left by a killed daemon
rm -f "${WARP_RUN:?}/answer" "${WARP_RUN:?}/connected" "${WARP_RUN:?}/transport" "${WARP_DATA:?}/.new.json" "${WARP_DATA:?}/.wgcf.json"
set_state starting
echo "$$ $(warp_usque_version "$PWD")" >"$WARP_RUN/daemon"
ensure_warp_data_links usque "$PWD"

while :; do
    [ -n "$TASK" ] || take_request
    if [ -z "$UP" ] && ! warp_in_use; then # after an update that has not come to an end: the terms are not accepted
        set_state down
        answer failed
        sleep 30
        continue
    fi
    if [ ! -c "${WARP_TUN:-/dev/net/tun}" ] || [ -n "$NO_TUN" ]; then
        NO_TUN=
        give_up_for_now "WARP needs the TUN device (/dev/net/tun), which this server does not have or may not use. Ask the provider to enable TUN." 600
        [ ! -c "${WARP_TUN:-/dev/net/tun}" ] || bring_up
        continue
    fi
    if ! warp_usque_valid_config "$WARP_CONFIG"; then
        [ ! -s "$WARP_CONFIG" ] || warp_usque_mv_to kept "$WARP_CONFIG"
        if warp_usque_valid_config "$WARP_CONFIG.backup"; then
            mv -f "$WARP_CONFIG.backup" "$WARP_CONFIG"
        else
            REACHED=1 # nothing is known about the network yet
            if ! warp_usque_valid_config "$WARP_DATA/spare.json" && ! register; then
                give_up_for_now "WARP has no account yet; it goes on trying by itself." 900
                continue
            fi
            mv -f "$WARP_DATA/spare.json" "$WARP_CONFIG"
            ensure_warp_data_links usque "$PWD"
            REPAIR_AT=$(($(warp_usque_now) + WARP_API_AGAIN)) # a new account needs no repair
        fi
    fi
    if [ -z "$UP" ] && ! bring_up; then
        DOWN_SINCE=${DOWN_SINCE:-$(warp_usque_now)}
        [ -z "$NO_TUN" ] || continue
        [ -z "$TASK" ] || [ "$TASK" = new-ip ] || maintain # a removed key; the settings may be new
        warp_usque_api_retry
        if ! repair_account || [ -z "$UP" ]; then
            give_up_for_now "WARP cannot connect to Cloudflare (tried UDP and TCP). The rest of Hiddify works; WARP goes on trying. Details: data/log/warp.err.log" 60
            [ -n "$UP" ] || continue
        fi
    fi
    maintain
    if [ -n "$UP" ]; then
        PAUSE=0 REPAIR_AT= DOWN_SINCE=
        # a new IP asked for while WARP was down is there now; otherwise watch_tunnel sees to it
        [ "$TASK" = new-ip ] && [ -z "$NEW_IP" ] || answer ok
        NEW_IP=
        watch_tunnel
    fi
done
