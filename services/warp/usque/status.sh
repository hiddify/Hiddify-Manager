cd "$(dirname -- "$0")"
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh

function main() {
    local cfg trace warp_state warp_ip warp_colo geo status
    cfg=$(warp_usque_config)
    info "- Warp Status (usque):"
    if [ -x ./usque ] && [ -f "$cfg" ]; then
        info "  - Account:"
        ./usque -c "$cfg" account info 2>&1 | sed 's|^|\t|' || true
    fi
    info "  - Network:"
    if trace=$(warp_fetch_trace); then
        warp_state=$(awk -F= '/^warp=/{print $2; exit}' <<<"$trace")
        warp_ip=$(awk -F= '/^ip=/{print $2; exit}' <<<"$trace")
        warp_colo=$(awk -F= '/^colo=/{print $2; exit}' <<<"$trace")
        [ -n "$warp_state" ] && echo "      warp=$warp_state"
        [ -n "$warp_colo" ] && echo "      colo=$warp_colo"
        [ -n "$warp_ip" ] && echo "      ip=$warp_ip"
        if [[ "$warp_ip" =~ ^[0-9a-fA-F.:]+$ ]]; then
            geo=$(curl -4 -fsS --connect-timeout 3 --max-time 5 "http://ip-api.com/line/${warp_ip}?fields=status,country,city,org" 2>/dev/null || true)
            status=$(sed -n '1p' <<<"$geo")
            if [ "$status" = "success" ]; then
                sed -n '2,$p' <<<"$geo" | sed '/^$/d; s|^|      |'
            fi
        fi
    else
        echo "      unavailable"
    fi
}

mkdir -p /opt/hiddify-manager/data/log/
main |& tee /opt/hiddify-manager/data/log/warp.log
