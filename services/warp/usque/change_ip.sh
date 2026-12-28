#!/bin/bash
cd "$(dirname -- "$0")" || exit 1
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
if ! warp_in_use || ! warp_usque_running; then
    error "WARP is not running. Turn it on in the panel and apply the settings first."
    exit 1
fi
echo "Registering a new WARP account for a new IP; this may take some minutes..."
warp_usque_ask new-ip "${WARP_ASK_TIMEOUT:-400}"
rc=$?
case $rc in
2) error "WARP did not answer in time; it goes on in the background" ;;
3) error "WARP is still busy with an earlier request. Try again later." ;;
4) error "WARP was turned off meanwhile" ;;
esac
exit $rc
