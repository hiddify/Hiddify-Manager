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
        # The old state is not coloured: an "inactive"/"failed" before a (re)start is no problem by itself, and the
        # install progress window counts every red line as an error. The new state is red only when $ACTION did not
        # get the service where it goes (exact states: "inactive" also contains "active").
        local before_stat new_state new_status target=active
        [ "$ACTION" = "stop" ] && target=inactive
        before_stat=$(systemctl is-active $s 2>/dev/null)
        systemctl "$ACTION" $s &
        sleep 2
        for i in {1..10};do
            new_state=$(systemctl is-active $s 2>/dev/null)
            if [ "$ACTION" = "stop" ]; then
                case "$new_state" in active | activating | deactivating | reloading) ;; *) break ;; esac
            else
                [ "$new_state" = "$target" ] && break
                # crashed again ("activating" while it waits for Restart=): do not wait for a short "active" in between
                service_crash_looping $s && { new_state=auto-restart; break; }
            fi
            sleep 1
        done
        if [ "$new_state" = "$target" ]; then
            new_status=$(success "$new_state" 2>&1)
        else
            new_status=$(error "$new_state" 2>&1)
        fi
        # narrow enough for a phone (the panel shows this log)
        printf "%-24s %-8s -> %s\n" "$s" "$before_stat" "$new_status"
    fi
}
function main() {
    echo -e "\n--------------------------------------------"
    info "$(printf "%-24s %-12s%s" "Name" "Old Status" "New Status")"
    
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
