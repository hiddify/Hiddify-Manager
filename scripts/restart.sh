#!/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin

cd /opt/hiddify-manager
source /opt/hiddify-manager/scripts/common/utils.sh
ACTION="${HIDDIFY_SYSTEMCTL_ACTION:-restart}"
LOG_NAME="restart"
case "$ACTION" in
start) LOG_NAME="run" ;;
stop) LOG_NAME="stop" ;;
esac
function restart_service() {
    local s=$1
    if systemctl is-enabled $s >/dev/null 2>&1 ; then
        before_stat=$(get_pretty_service_status $s 2>&1)
        systemctl "$ACTION" $s &
        sleep 2
        for i in {1..10};do
            new_status=$(get_pretty_service_status $s 2>&1)
            if [ "$ACTION" = "stop" ]; then
                [[ "$new_status" != *active* ]] && break
            else
                [[ "$new_status" == *active* ]] && break
            fi
            sleep 1
        done
        # narrow enough for a phone (the panel shows this log); the states are coloured, so pad by their visible length
        local plain
        plain=$(printf '%s' "$before_stat" | sed 's/\x1b\[[0-9;]*m//g')
        printf "%-24s %s%*s -> %s\n" "$s" "$before_stat" $((8 - ${#plain} > 0 ? 8 - ${#plain} : 0)) "" "$new_status"
    fi
}
function main() {
    echo -e "\n--------------------------------------------"
    warning "$(printf "%-24s %-12s%s" "Name" "Old Status" "New Status")"
    
    # Restart services and get their status (except hiddify-panel)
    for ss in $(hiddify_service_units); do
        case "$ss" in
            *hiddify-panel*|*hiddify-cli*)
                continue
                ;;
            wg-quick@warp|hiddify-warp)
                warp_in_use || continue
                ;;
        esac
        restart_service $ss &
    done
    wait
    # Restart hiddify-panel separately from others
    for ss in hiddify-panel;do
        restart_service $ss &
    done
    wait

    echo -e "--------------------------------------------\n"
}
mkdir -p /opt/hiddify-manager/data/log/
main $@|& tee /opt/hiddify-manager/data/log/${LOG_NAME}.log
