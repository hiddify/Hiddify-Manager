#!/bin/bash
cd "$(dirname -- "$0")" || exit 1
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
WARP_USQUE="$PWD/usque"

# The panel's status page reads the "key": "value" lines (admin_v2 status-parse.ts)
function main() {
    local trace
    info "- Warp Status (usque):"
    info "  - Network:"
    if trace=$(warp_fetch_trace); then
        sed -nE 's/^(warp|colo)=(.*)/      "\1": "\2"/p' <<<"$trace"
        echo "      \"transport\": \"$(cat "$WARP_RUN/transport" 2>/dev/null)\""
        print_ip_place "$(sed -n 's/^ip=//p' <<<"$trace")" | sed 's|^|      |'
    else
        echo "      not connected"
    fi
    if [ -x "$WARP_USQUE" ] && [ -f "$WARP_CONFIG" ]; then
        info "  - Account:"
        # this log is pasted into public issues: the key stays hidden
        WARP_API_TIMEOUT=4 warp_usque_run "$WARP_CONFIG" account info 2>&1 |
            sed -E '/^Licen[cs]e Key:/ s/(: *)([^ ]{4}).*/\1\2.../; s|/reg/[^ "/]+|/reg/...|g; s|^|\t|'
    fi
}

mkdir -p /opt/hiddify-manager/data/log/
main |& tee /opt/hiddify-manager/data/log/warp.log
