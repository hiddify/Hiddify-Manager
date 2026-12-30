#!/bin/bash
cd "$(dirname -- "$0")" || exit 1
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
# Only what is ours: an interface "warp" may be the admin's own
if [ -L /etc/systemd/system/hiddify-warp.service ] || [ -d /run/hiddify-warp ]; then
    systemctl stop hiddify-warp.service >/dev/null 2>&1
    systemctl disable hiddify-warp.service >/dev/null 2>&1
    # Docker's systemctl can lose track of a running service
    if read -r pid _ 2>/dev/null <"$WARP_RUN/daemon" && grep -qa daemon.sh "/proc/$pid/cmdline" 2>/dev/null; then
        kill "$pid"
        for _ in {1..50}; do kill -0 "$pid" 2>/dev/null && sleep 0.1; done
    fi
    ip link show warp >/dev/null 2>&1 && ip link delete warp >/dev/null 2>&1
    rm -f /etc/systemd/system/hiddify-warp.service
    rm -rf /run/hiddify-warp
fi
warp_usque_stop_old_wireguard
bash release.sh
exit 0
