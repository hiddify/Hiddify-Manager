#!/bin/bash
# Every Apply, install and reboot: WARP on -> the service (daemon.sh) runs and knows the settings; off -> disable.sh.
cd "$(dirname -- "$0")" || exit 1
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
# Version 14.2 wrote the whole WARP+ key into this log, and logs are pasted into public issues
sed -i -E '/Licen[cs]e Key:/ s/(: *)([^ .]{4})[^ .]+.*/\1\2.../' "$HIDDIFY_DATA/log/warp.log" 2>/dev/null
# Do not register a Cloudflare account, or keep the tunnel up, until an admin accepted the terms in the panel.
if ! warp_in_use; then
    bash disable.sh
    exit 0
fi
# An Apply does not install, and with WARP off usque was never downloaded. The download itself has no time limit.
[ -x ./usque ] || timeout 120 bash install.sh
if [ ! -x ./usque ]; then
    warning "WARP is not running: its program (usque) could not be downloaded. Try Apply again."
    exit 0
fi

# WARP that does not connect is never an error of the install: everything else works, the service goes on trying, and
# in Docker a failed step would restart the whole container in a loop.
if ! warp_usque_running || [ "$(cut -d' ' -f2 "$WARP_RUN/daemon")" != "$(warp_usque_version "$PWD")" ]; then
    warp_usque_stop_old_wireguard
    ln -sfn "$PWD/hiddify-warp.service" /etc/systemd/system/hiddify-warp.service
    systemctl daemon-reload
    systemctl enable hiddify-warp.service >/dev/null 2>&1
    systemctl restart hiddify-warp.service
fi
warp_usque_ask sync "${WARP_ASK_TIMEOUT:-75}"
rc=$?
if [ $rc = 0 ]; then
    success "WARP is WORKING!"
elif [ $rc = 3 ]; then
    info "WARP is busy with an earlier request (such as a new IP); it takes the new settings after that"
elif [ $rc != 1 ] && [ "$(cat "$WARP_RUN/state" 2>/dev/null)" = up ]; then
    info "WARP works; it is still settling the new settings with Cloudflare in the background"
elif [ $rc != 1 ]; then
    warning "WARP is not connected yet; it goes on in the background. Details: data/log/warp.out.log"
fi
exit 0
