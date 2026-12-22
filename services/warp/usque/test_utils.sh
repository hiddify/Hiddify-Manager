#!/bin/bash
# Self-check for WARP usque health checks and account protection:
#   bash services/warp/usque/test_utils.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname -- "$0")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
fail() {
    echo "FAIL: $*" >&2
    exit 1
}
assert_eq() {
    local actual="$1" expected="$2" msg="$3"
    [ "$actual" = "$expected" ] || fail "$msg (expected='$expected', actual='$actual')"
}
assert_contains() {
    local haystack="$1" needle="$2" msg="$3"
    grep -qF -- "$needle" <<<"$haystack" || fail "$msg (missing '$needle' in: $haystack)"
}
assert_not_contains() {
    local haystack="$1" needle="$2" msg="$3"
    if grep -qF -- "$needle" <<<"$haystack"; then
        fail "$msg (unexpected '$needle' in: $haystack)"
    fi
}
ok() {
    PASS=$((PASS + 1))
    echo "ok $PASS - $1"
}

export HIDDIFY_DATA="$TMP/data"
export WARP_TEST_SLEEP=0
export WARP_RESTART_DELAY=0
export WARP_CHANGE_IP_SLEEP=0
export MOCK_DIR="$TMP/mock"
BIN_DIR="$TMP/bin"
SVC_DIR="$TMP/svc"
mkdir -p "$BIN_DIR" "$SVC_DIR" "$MOCK_DIR" "$HIDDIFY_DATA/services/warp/usque" "$HIDDIFY_DATA/log"

# Minimal helper stubs matching scripts/common/utils.sh
info() { :; }
success() { :; }
warning() { :; }
error() { echo "ERROR: $*" >&2; }
hconfig() {
    if [ "${1:-}" = "warp_plus_code" ] && [ -f "$MOCK_DIR/warp_plus_code" ]; then
        cat "$MOCK_DIR/warp_plus_code"
        return 0
    fi
    return 1
}
warp_in_use() { return 0; }
unit_changed_since_start() { return 1; }

# Stub system binaries in PATH
cat >"$BIN_DIR/systemctl" <<'EOF'
#!/bin/bash
echo "systemctl $*" >>"$MOCK_DIR/calls.log"
exit 0
EOF
cat >"$BIN_DIR/ip" <<'EOF'
#!/bin/bash
exit 1
EOF
cat >"$BIN_DIR/realpath" <<'EOF'
#!/bin/bash
printf '%s\n' "$1"
EOF
cat >"$BIN_DIR/curl" <<'EOF'
#!/bin/bash
echo "curl $*" >>"$MOCK_DIR/curl.log"
url="${@: -1}"
if [ -f "$MOCK_DIR/curl_script" ]; then
    # shellcheck source=/dev/null
    source "$MOCK_DIR/curl_script"
    exit $?
fi
exit 1
EOF
chmod +x "$BIN_DIR/systemctl" "$BIN_DIR/ip" "$BIN_DIR/realpath" "$BIN_DIR/curl"
export PATH="$BIN_DIR:$PATH"

# Stub ./usque binary inside $SVC_DIR
cat >"$SVC_DIR/usque" <<'EOF'
#!/bin/bash
echo "usque $*" >>"$MOCK_DIR/calls.log"
cfg=""
args=()
while [ $# -gt 0 ]; do
    case "$1" in
        -c) cfg="$2"; shift 2 ;;
        *) args+=("$1"); shift ;;
    esac
done
cmd="${args[0]:-}"
sub="${args[1]:-}"
if [ "$cmd" = "account" ] && [ "$sub" = "info" ]; then
    if [ -f "$MOCK_DIR/account_info_rc" ]; then
        exit "$(cat "$MOCK_DIR/account_info_rc")"
    fi
    if [ -f "$MOCK_DIR/account_info" ]; then
        cat "$MOCK_DIR/account_info"
        exit 0
    fi
    exit 1
elif [ "$cmd" = "account" ] && [ "$sub" = "set" ]; then
    echo "set:${args[2]:-}" >>"$MOCK_DIR/events.log"
    [ -f "$MOCK_DIR/account_set_rc" ] && exit "$(cat "$MOCK_DIR/account_set_rc")"
    exit 0
elif [ "$cmd" = "account" ] && [ "$sub" = "reset" ]; then
    id=$(cat "$cfg" 2>/dev/null || echo missing)
    echo "reset:$id" >>"$MOCK_DIR/events.log"
    exit 0
elif [ "$cmd" = "register" ]; then
    echo "register" >>"$MOCK_DIR/events.log"
    if [ -f "$MOCK_DIR/register_rc" ] && [ "$(cat "$MOCK_DIR/register_rc")" != 0 ]; then
        exit "$(cat "$MOCK_DIR/register_rc")"
    fi
    echo "new-account-id" >"$cfg"
    exit 0
elif [ "$cmd" = "enroll" ]; then
    echo "enroll:${args[1]:-}" >>"$MOCK_DIR/events.log"
    if [ "${args[1]:-}" = "-r" ]; then
        [ -f "$MOCK_DIR/enroll_r_rc" ] && exit "$(cat "$MOCK_DIR/enroll_r_rc")"
        exit 0
    fi
    [ -f "$MOCK_DIR/enroll_rc" ] && exit "$(cat "$MOCK_DIR/enroll_rc")"
    exit 0
fi
exit 0
EOF
chmod +x "$SVC_DIR/usque"

# Source the real helpers
# shellcheck source=/dev/null
source "$SCRIPT_DIR/utils.sh"
# Override after sourcing so tests never touch /etc/systemd/system or /opt/hiddify-manager
install_warp_usque_unit() { :; }

reset_mocks() {
    rm -f "$MOCK_DIR"/* "$HIDDIFY_DATA/services/warp/usque/config.json" \
        "$HIDDIFY_DATA/services/warp/usque/config.json.backup" \
        "$HIDDIFY_DATA/services/warp/usque"/.config.json.prev.* \
        "$SVC_DIR/config.json" "$SVC_DIR/config.json.backup"
    unset WARP_USQUE_BACKED_UP WARP_FORCE_RESET WARP_USQUE_SKIP_PLUS WARP_PLUS_CHANGED
}

# 1. warp_fetch_trace: warp=on, warp=plus, warp=off, fallback to 1.1.1.1
reset_mocks
cat >"$MOCK_DIR/curl_script" <<'EOF'
case "$url" in
    *www.cloudflare.com*) printf 'ip=104.28.0.1\nwarp=on\ncolo=FRA\n' ;;
    *) return 1 ;;
esac
EOF
out=$(warp_fetch_trace) || fail "warp_fetch_trace should succeed for warp=on"
assert_contains "$out" "warp=on" "warp_fetch_trace output"

cat >"$MOCK_DIR/curl_script" <<'EOF'
case "$url" in
    *www.cloudflare.com*) printf 'ip=104.28.0.2\nwarp=plus\ncolo=AMS\n' ;;
    *) return 1 ;;
esac
EOF
out=$(warp_fetch_trace) || fail "warp_fetch_trace should succeed for warp=plus"
assert_contains "$out" "warp=plus" "warp_fetch_trace plus output"

cat >"$MOCK_DIR/curl_script" <<'EOF'
printf 'ip=1.2.3.4\nwarp=off\ncolo=FRA\n'
EOF
if warp_fetch_trace >/dev/null; then
    fail "warp_fetch_trace must fail when warp=off"
fi

cat >"$MOCK_DIR/curl_script" <<'EOF'
case "$url" in
    *www.cloudflare.com*) return 28 ;;
    *1.1.1.1*) printf 'ip=104.28.0.3\nwarp=on\ncolo=CDG\n' ;;
esac
EOF
out=$(warp_fetch_trace) || fail "warp_fetch_trace should fall back to 1.1.1.1"
assert_contains "$out" "colo=CDG" "warp_fetch_trace fallback output"
ok "warp_fetch_trace handles warp=on/plus/off and fallback to 1.1.1.1"

# 2. warp_usque_real_test: transient failures then success; exhausted retries fail
reset_mocks
echo 0 >"$MOCK_DIR/count"
cat >"$MOCK_DIR/curl_script" <<'EOF'
n=$(( $(cat "$MOCK_DIR/count") + 1 ))
echo "$n" >"$MOCK_DIR/count"
if [ "$n" -le 4 ]; then
    return 28
fi
printf 'ip=104.28.0.1\nwarp=plus\ncolo=FRA\n'
EOF
warp_usque_real_test 4 || fail "warp_usque_real_test should pass when 1.1.1.1 succeeds on try 2/4"
echo 0 >"$MOCK_DIR/count"
cat >"$MOCK_DIR/curl_script" <<'EOF'
n=$(( $(cat "$MOCK_DIR/count") + 1 ))
echo "$n" >"$MOCK_DIR/count"
return 28
EOF
if warp_usque_real_test 3; then
    fail "warp_usque_real_test should fail when retries are exhausted"
fi
assert_eq "$(cat "$MOCK_DIR/count")" "6" "3 tries x 2 URLs should invoke curl 6 times"
ok "warp_usque_real_test retries transient failures and fails when exhausted"

# 3. warp_usque_may_reset: missing, free, limited, team, unknown, WARP_FORCE_RESET=1
reset_mocks
warp_usque_may_reset "$SVC_DIR" || fail "should allow reset when config is missing"
echo "old-id" >"$HIDDIFY_DATA/services/warp/usque/config.json"
printf 'Account ID:\tabc\nType:\tfree\n' >"$MOCK_DIR/account_info"
warp_usque_may_reset "$SVC_DIR" || fail "should allow reset on free account"
printf 'Account ID:\tabc\nType:\tlimited\n' >"$MOCK_DIR/account_info"
if warp_usque_may_reset "$SVC_DIR"; then
    fail "must block reset on limited (WARP+) account"
fi
printf 'Account ID:\tabc\nType:\tteam\n' >"$MOCK_DIR/account_info"
if warp_usque_may_reset "$SVC_DIR"; then
    fail "must block reset on team account"
fi
echo 1 >"$MOCK_DIR/account_info_rc"
if warp_usque_may_reset "$SVC_DIR"; then
    fail "must block reset when account type is unknown"
fi
WARP_FORCE_RESET=1 warp_usque_may_reset "$SVC_DIR" || fail "WARP_FORCE_RESET=1 must allow reset"
ok "warp_usque_may_reset protects paid and unknown accounts"

# 4. apply_warp_usque_plus: matching key skipped, differing key applied, empty/skip ignored
reset_mocks
echo "old-id" >"$HIDDIFY_DATA/services/warp/usque/config.json"
echo "KEY-1111-2222" >"$MOCK_DIR/warp_plus_code"
printf 'Type:\tlimited\nLicence Key:\tKEY-1111-2222\n' >"$MOCK_DIR/account_info"
apply_warp_usque_plus "$SVC_DIR" || fail "matching key should return 0"
assert_eq "$WARP_PLUS_CHANGED" "0" "WARP_PLUS_CHANGED when key already applied"
[ ! -f "$MOCK_DIR/events.log" ] || fail "account set must be skipped when key matches"

printf 'Type:\tfree\nLicence Key:\tOTHER-KEY\n' >"$MOCK_DIR/account_info"
apply_warp_usque_plus "$SVC_DIR" || fail "differing key should apply"
assert_eq "$WARP_PLUS_CHANGED" "1" "WARP_PLUS_CHANGED when key applied"
assert_contains "$(cat "$MOCK_DIR/events.log")" "set:KEY-1111-2222" "account set called with new key"

rm -f "$MOCK_DIR/events.log" "$MOCK_DIR/warp_plus_code"
apply_warp_usque_plus "$SVC_DIR" || fail "empty key should return 0"
assert_eq "$WARP_PLUS_CHANGED" "0" "WARP_PLUS_CHANGED when key empty"
[ ! -f "$MOCK_DIR/events.log" ] || fail "account set must not run when key empty"

echo "KEY-1111-2222" >"$MOCK_DIR/warp_plus_code"
WARP_USQUE_SKIP_PLUS=1 apply_warp_usque_plus "$SVC_DIR" || fail "skip flag should return 0"
assert_eq "$WARP_PLUS_CHANGED" "0" "WARP_PLUS_CHANGED when WARP_USQUE_SKIP_PLUS=1"
[ ! -f "$MOCK_DIR/events.log" ] || fail "account set must not run when WARP_USQUE_SKIP_PLUS=1"
ok "apply_warp_usque_plus skips matching/empty keys and sets WARP_PLUS_CHANGED"

# 5. reset_warp_usque_account: paid blocked; forced unbinds after register before set; failed register restores without unbind
reset_mocks
echo "paid-id" >"$HIDDIFY_DATA/services/warp/usque/config.json"
echo "KEY-PAID-1234" >"$MOCK_DIR/warp_plus_code"
printf 'Type:\tlimited\nLicence Key:\tKEY-PAID-1234\n' >"$MOCK_DIR/account_info"
if reset_warp_usque_account "$SVC_DIR"; then
    fail "reset_warp_usque_account must refuse paid account without WARP_FORCE_RESET=1"
fi
assert_eq "$(cat "$HIDDIFY_DATA/services/warp/usque/config.json")" "paid-id" "paid config preserved"
[ ! -f "$MOCK_DIR/events.log" ] || fail "no usque mutations allowed when reset refused"

echo 1 >"$MOCK_DIR/register_rc"
if WARP_FORCE_RESET=1 reset_warp_usque_account "$SVC_DIR"; then
    fail "reset_warp_usque_account should fail when register fails"
fi
assert_eq "$(cat "$HIDDIFY_DATA/services/warp/usque/config.json")" "paid-id" "config restored after failed register"
assert_not_contains "$(cat "$MOCK_DIR/events.log")" "reset:" "must not unbind old device when register fails"

rm -f "$MOCK_DIR/register_rc" "$MOCK_DIR/events.log"
unset WARP_USQUE_BACKED_UP
# Force account info to show no key on the newly registered config so account set runs
cat >"$MOCK_DIR/account_info" <<'EOF'
Type:	free
EOF
WARP_FORCE_RESET=1 reset_warp_usque_account "$SVC_DIR" || fail "forced reset should succeed"
events=$(tr '\n' ',' <"$MOCK_DIR/events.log")
assert_eq "$events" "register,reset:paid-id,set:KEY-PAID-1234," "order must be register -> unbind old -> set key"
assert_eq "$(cat "$HIDDIFY_DATA/services/warp/usque/config.json")" "new-account-id" "new config saved"
ok "reset_warp_usque_account preserves on refusal/failure and unbinds in safe order"

# 6. check_warp_usque_connection: recovers via enroll -r; fails cleanly on paid account without reset
reset_mocks
echo "paid-id" >"$HIDDIFY_DATA/services/warp/usque/config.json"
printf 'Type:\tlimited\nLicence Key:\tKEY-PAID\n' >"$MOCK_DIR/account_info"
echo "KEY-PAID" >"$MOCK_DIR/warp_plus_code"
echo 0 >"$MOCK_DIR/count"
cat >"$MOCK_DIR/curl_script" <<'EOF'
if [ -f "$MOCK_DIR/reenrolled" ]; then
    printf 'ip=104.28.9.9\nwarp=plus\ncolo=FRA\n'
    exit 0
fi
exit 28
EOF
# Mark reenrolled once enroll -r is invoked
cat >"$SVC_DIR/usque" <<'EOF'
#!/bin/bash
cfg=""
args=()
while [ $# -gt 0 ]; do
    case "$1" in
        -c) cfg="$2"; shift 2 ;;
        *) args+=("$1"); shift ;;
    esac
done
cmd="${args[0]:-}"
sub="${args[1]:-}"
if [ "$cmd" = "account" ] && [ "$sub" = "info" ]; then
    cat "$MOCK_DIR/account_info"
    exit 0
elif [ "$cmd" = "register" ]; then
    echo "register" >>"$MOCK_DIR/events.log"
    echo "new-id" >"$cfg"
    exit 0
elif [ "$cmd" = "enroll" ]; then
    echo "enroll:${args[1]:-}" >>"$MOCK_DIR/events.log"
    if [ "${args[1]:-}" = "-r" ]; then
        [ -f "$MOCK_DIR/enroll_r_rc" ] && exit "$(cat "$MOCK_DIR/enroll_r_rc")"
        touch "$MOCK_DIR/reenrolled"
    fi
    exit 0
fi
exit 0
EOF
chmod +x "$SVC_DIR/usque"
WARP_TEST_TRIES=2 check_warp_usque_connection "$SVC_DIR" || fail "should recover paid account via enroll -r"
events=$(tr '\n' ',' <"$MOCK_DIR/events.log")
assert_eq "$events" "enroll:,enroll:-r," "must recover via enroll -r without register"
assert_eq "$(cat "$HIDDIFY_DATA/services/warp/usque/config.json")" "paid-id" "paid account kept"

rm -f "$MOCK_DIR/events.log" "$MOCK_DIR/reenrolled"
echo 1 >"$MOCK_DIR/enroll_r_rc"
if WARP_TEST_TRIES=2 check_warp_usque_connection "$SVC_DIR"; then
    fail "must fail when enroll -r also fails and account is paid"
fi
assert_not_contains "$(cat "$MOCK_DIR/events.log")" "register" "must not register over paid account"
assert_eq "$(cat "$HIDDIFY_DATA/services/warp/usque/config.json")" "paid-id" "paid account still intact"
ok "check_warp_usque_connection tries enroll -r before reset and keeps paid accounts"

# 7. change_ip.sh: updates IP and unbinds old device; stops after WARP_CHANGE_IP_TRIES
reset_mocks
cat >"$TMP/common_utils.sh" <<'EOF'
info() { :; }
success() { :; }
warning() { :; }
error() { echo "ERROR: $*" >&2; }
hconfig() { return 1; }
EOF
sed \
    -e "s|/opt/hiddify-manager/scripts/common/utils.sh|$TMP/common_utils.sh|g" \
    -e "s|/opt/hiddify-manager/services/warp/usque/utils.sh|$SCRIPT_DIR/utils.sh|g" \
    "$SCRIPT_DIR/change_ip.sh" >"$SVC_DIR/change_ip.sh"
cat >"$SVC_DIR/run.sh" <<'EOF'
#!/bin/bash
echo "run:force=${WARP_FORCE_RESET:-}:full=${WARP_FULL_CHECK:-}" >>"$MOCK_DIR/events.log"
exit 0
EOF
cat >"$SVC_DIR/usque" <<'EOF'
#!/bin/bash
cfg=""
args=()
while [ $# -gt 0 ]; do
    case "$1" in
        -c) cfg="$2"; shift 2 ;;
        *) args+=("$1"); shift ;;
    esac
done
cmd="${args[0]:-}"
sub="${args[1]:-}"
if [ "$cmd" = "register" ]; then
    n=$(( $(cat "$MOCK_DIR/reg_n" 2>/dev/null || echo 0) + 1 ))
    echo "$n" >"$MOCK_DIR/reg_n"
    echo "register:$n" >>"$MOCK_DIR/events.log"
    echo "acc-$n" >"$cfg"
    exit 0
elif [ "$cmd" = "account" ] && [ "$sub" = "reset" ]; then
    echo "reset:$(cat "$cfg")" >>"$MOCK_DIR/events.log"
    exit 0
elif [ "$cmd" = "account" ] && [ "$sub" = "info" ]; then
    printf 'Type:\tlimited\n'
    exit 0
fi
exit 0
EOF
chmod +x "$SVC_DIR/usque" "$SVC_DIR/run.sh" "$SVC_DIR/change_ip.sh"
echo "acc-0" >"$HIDDIFY_DATA/services/warp/usque/config.json"
cat >"$MOCK_DIR/curl_script" <<'EOF'
if [ -f "$MOCK_DIR/reg_n" ]; then
    printf 'ip=104.28.0.2\nwarp=plus\ncolo=FRA\n'
else
    printf 'ip=104.28.0.1\nwarp=plus\ncolo=FRA\n'
fi
EOF
out=$(WARP_CHANGE_IP_TRIES=3 bash "$SVC_DIR/change_ip.sh") || fail "change_ip.sh should succeed when IP changes"
assert_contains "$out" "104.28.0.1" "old IP reported"
assert_contains "$out" "104.28.0.2" "new IP reported"
events=$(tr '\n' ',' <"$MOCK_DIR/events.log")
assert_eq "$events" "register:1,reset:acc-0,run:force=0:full=1," "change_ip unbinds old device and clears WARP_FORCE_RESET for run.sh"

# Same IP every time: must stop after WARP_CHANGE_IP_TRIES=3
rm -f "$MOCK_DIR/events.log" "$MOCK_DIR/reg_n"
cat >"$MOCK_DIR/curl_script" <<'EOF'
printf 'ip=104.28.0.1\nwarp=plus\ncolo=FRA\n'
EOF
if WARP_CHANGE_IP_TRIES=3 bash "$SVC_DIR/change_ip.sh" >/dev/null 2>&1; then
    fail "change_ip.sh must fail when IP never changes"
fi
assert_eq "$(cat "$MOCK_DIR/reg_n")" "3" "change_ip.sh must stop after WARP_CHANGE_IP_TRIES"
ok "change_ip.sh unbinds old device and stops after bounded retries"

# 8. status.sh: uses cdn-cgi/trace via warp, queries ip-api.com directly, survives ip-api failure
reset_mocks
echo "acc-1" >"$HIDDIFY_DATA/services/warp/usque/config.json"
printf 'Account ID:\tacc-1\nType:\tlimited\n' >"$MOCK_DIR/account_info"
sed \
    -e "s|/opt/hiddify-manager/scripts/common/utils.sh|$TMP/common_utils.sh|g" \
    -e "s|/opt/hiddify-manager/services/warp/usque/utils.sh|$SCRIPT_DIR/utils.sh|g" \
    -e "s|/opt/hiddify-manager/data/log/|$HIDDIFY_DATA/log/|g" \
    "$SCRIPT_DIR/status.sh" >"$SVC_DIR/status.sh"
chmod +x "$SVC_DIR/status.sh"
cat >"$MOCK_DIR/curl_script" <<'EOF'
case "$url" in
    *cdn-cgi/trace*)
        printf 'ip=104.28.10.20\nwarp=plus\ncolo=FRA\n'
        ;;
    *ip-api.com/line/104.28.10.20*)
        for a in "$@"; do
            [ "$a" = "--interface" ] && exit 99
        done
        printf 'success\nGermany\nFrankfurt\nCloudflare, Inc.\n'
        ;;
    *) exit 1 ;;
esac
EOF
out=$(bash "$SVC_DIR/status.sh") || fail "status.sh should succeed"
assert_contains "$out" "warp=plus" "status shows warp state"
assert_contains "$out" "colo=FRA" "status shows colo"
assert_contains "$out" "ip=104.28.10.20" "status shows ip"
assert_contains "$out" "Germany" "status shows country from direct ip-api lookup"
assert_contains "$out" "Frankfurt" "status shows city from direct ip-api lookup"
assert_contains "$out" "Cloudflare, Inc." "status shows org from direct ip-api lookup"

# ip-api.com fails: warp/colo/ip still displayed
cat >"$MOCK_DIR/curl_script" <<'EOF'
case "$url" in
    *cdn-cgi/trace*) printf 'ip=104.28.10.20\nwarp=on\ncolo=AMS\n' ;;
    *ip-api.com*) exit 28 ;;
esac
EOF
out=$(bash "$SVC_DIR/status.sh") || fail "status.sh should succeed even if ip-api fails"
assert_contains "$out" "warp=on" "status still shows warp when ip-api fails"
assert_contains "$out" "colo=AMS" "status still shows colo when ip-api fails"
assert_contains "$out" "ip=104.28.10.20" "status still shows ip when ip-api fails"
ok "status.sh uses trace through WARP and direct ip-api lookup"

echo "ALL $PASS TESTS PASSED"
