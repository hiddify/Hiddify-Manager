#!/bin/bash
# Gives places on the WARP+ key back (5 devices at most) while the service is stopped.
#   release.sh        WARP is off: the devices that are not used any more, and the one in use if the key was removed or
#                     changed in the panel
#   release.sh purge  before uninstall deletes the account files: every device of this server
cd "$(dirname -- "$0")" || exit 0
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
WARP_USQUE="$PWD/usque"
warp_usque_private
[ "${1:-}" != purge ] || systemctl stop hiddify-warp.service >/dev/null 2>&1
warp_usque_remember_key
[ -s "$WARP_DATA/plus_keys" ] || exit 0
if [ ! -x "$WARP_USQUE" ]; then # never downloaded since an update from a version without it
    [ "${1:-}" = purge ] || exit 0
    warp_usque_adopt_wgcf
    compgen -G "$WARP_DATA/replaced/*.json" >/dev/null || exit 0
    timeout 120 bash install.sh
fi
if [ "${1:-}" = purge ]; then
    [ ! -f "$WARP_CONFIG" ] || warp_usque_mv_to replaced "$WARP_CONFIG"
    warp_usque_settle_replaced || warning "Cloudflare did not answer: this server may still hold a place on the WARP+ key"
    exit 0
fi
warp_usque_settle_replaced
if key=$(warp_usque_plus_key); then warp_usque_release_old_key "$key"; fi
exit 0
