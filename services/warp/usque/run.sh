#!/bin/bash
source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/warp/usque/utils.sh
# Do not register a Cloudflare account, or keep the tunnel up, until an admin accepted the terms in the panel.
if ! warp_in_use; then
    bash disable.sh
    exit 0
fi
ensure_warp_data_links usque "$(pwd)"
# Already up and working (every reboot, update and Apply runs this again): keep it. The full check below deletes the
# warp interface, re-enrolls a new key and restarts the tunnel, dropping every connection going through WARP.
# change_ip.sh asks for the full run (WARP_FULL_CHECK=1): it has just registered a new account.
if [ -z "${WARP_FULL_CHECK:-}" ] && systemctl is-active --quiet hiddify-warp.service && [ -f "$(warp_usque_config)" ] &&
    ! unit_changed_since_start hiddify-warp && warp_usque_real_test 2; then
    WARP_PLUS_CHANGED=0
    apply_warp_usque_plus "$(pwd)" || true
    # usque account set updates the license server-side without changing config.json
    [ "$WARP_PLUS_CHANGED" = 1 ] && _restart_warp_usque
    exit 0
fi
stop_other_warp_backends

if ! check_warp_usque_connection "$(pwd)"; then
    if ! warp_usque_may_reset "$(pwd)"; then
        error "!!!!!!!!!!!!!!! WARP (usque) ERROR"
        exit 1
    fi
    if ! reset_warp_usque_account "$(pwd)" || ! check_warp_usque_connection "$(pwd)"; then
        # Last try without a WARP+ key (a bad key leaves the account unusable).
        export WARP_USQUE_SKIP_PLUS=1
        if ! warp_usque_may_reset "$(pwd)" || ! reset_warp_usque_account "$(pwd)" || ! check_warp_usque_connection "$(pwd)"; then
            error "!!!!!!!!!!!!!!! WARP (usque) ERROR"
            exit 1
        fi
    fi
fi
