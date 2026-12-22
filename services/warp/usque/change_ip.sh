#!/bin/bash
cd "$(dirname -- "$0")"
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
ensure_warp_data_links usque "$(pwd)"

get_current_warp_ip() {
    warp_fetch_trace | awk -F= '/^ip=/{print $2; exit}'
}

change_warp_ip() {
    if [ ! -f "$(warp_usque_config)" ]; then
        WARP_FORCE_RESET=0 WARP_FULL_CHECK=1 bash run.sh
        return $?
    fi
    # The user explicitly asked for a new IP; reset_warp_usque_account unbinds the old device after register succeeds.
    WARP_FORCE_RESET=1 reset_warp_usque_account "$(pwd)" || return $?
    WARP_FORCE_RESET=0 WARP_FULL_CHECK=1 bash run.sh
}

current_warp_ip=$(get_current_warp_ip)
echo "Your current WARP IP is $current_warp_ip"

max_tries="${WARP_CHANGE_IP_TRIES:-5}"
sleep_s="${WARP_CHANGE_IP_SLEEP:-1}"
new_warp_ip=""
for ((attempt = 1; attempt <= max_tries; attempt++)); do
    change_warp_ip || warning "Attempt $attempt/$max_tries failed while renewing WARP"
    new_warp_ip=$(get_current_warp_ip)
    if [ "$current_warp_ip" != "$new_warp_ip" ] && [ -n "$new_warp_ip" ]; then
        echo "WARP IP has been updated from '$current_warp_ip' to '$new_warp_ip'"
        exit 0
    fi
    echo "Attempt $attempt/$max_tries: new IP '$new_warp_ip' is the same as '$current_warp_ip'"
    [ "$attempt" -lt "$max_tries" ] && sleep "$sleep_s"
done
error "Failed to obtain a new WARP IP after $max_tries attempts"
exit 1
