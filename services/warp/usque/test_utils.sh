#!/bin/bash
# Self-check of the WARP (usque) scripts: the real daemon.sh and run.sh with a fake Cloudflare, usque, systemctl, ip and
# curl. Touches nothing outside a temp folder: bash services/warp/usque/test_utils.sh [part of a test's name]
set -u
SRC="$(cd "$(dirname -- "$0")/.." && pwd)"
ONLY="${1:-}"
R=$(mktemp -d) && [ -n "$R" ] || exit 1
export R HIDDIFY_DATA="$R/data" WARP_POLL=0.1 WARP_WAIT_CONNECT=1 WARP_WAIT_TRAFFIC=1 WARP_CHECK_EVERY=1 WARP_CHECK_AGAIN=1 WARP_ASK_TIMEOUT=60 WARP_TUN=/dev/null WARP_SYS=/nonexistent WARP_SETTLE_AGAIN=4 WARP_API_AGAIN=3 WARP_UDP_AGAIN=6
D="$HIDDIFY_DATA/services/warp/usque"
C="$D/config.json"
S="$R/services/warp/usque"
trap '"$R/bin/systemctl" stop x; rm -rf "${R:?}"' EXIT
mkdir -p "$R/bin" "$R/scripts/common" "$R/services" "$R/run"
cp -r "$SRC" "$R/services/warp"
sed -i "s#/opt/hiddify-manager#$R#g; s#/run/hiddify-warp#$R/run/w#g; s#/etc/systemd/system#$R/etc#g" "$R"/services/warp/*.sh "$S"/*.sh

cat >"$R/scripts/common/utils.sh" <<'E'
info() { echo "INFO $*"; }; success() { echo "SUCCESS $*"; }; warning() { echo "WARNING $*"; }; error() { echo "ERROR $*"; }
hconfig() { [ -f "$R/hconfig.$1" ] && cat "$R/hconfig.$1"; }
warp_in_use() { [ ! -f "$R/off" ]; }
print_ip_place() { :; }
lock_file() { mkdir -p "$R/locks"; echo "$R/locks/$1.lock"; }
E
cat >"$R/bin/systemctl" <<'E'
#!/bin/bash
echo "systemctl $*" >>"$R/log"
[ "$1" = is-active ] || { exec 8>"$R/systemctl.lock"; flock 8; } # one job at a time, as systemd
alive() { [ -s "$R/pid" ] && kill -0 "$(cat "$R/pid")" 2>/dev/null; }
start() {
    alive && return
    cd "$R/services/warp/usque" || exit 1
    setsid ./daemon.sh >>"$R/data/log/warp.out.log" 2>>"$R/data/log/warp.err.log" </dev/null 8>&- 9>&- &
    echo $! >"$R/pid"
}
stop() { alive && { kill -- "-$(cat "$R/pid")" 2>/dev/null; for _ in {1..50}; do alive || break; sleep 0.1; done; kill -9 -- "-$(cat "$R/pid")" 2>/dev/null; }; rm -f "$R/pid" "$R/up"; }
case "$1 ${*: -1}" in
"stop wg-quick@warp" | "disable "* | "enable "*) ;;
"stop "*) stop ;;
"start "*) start ;;
"restart "*) stop; start ;;
"is-active "*) alive ;;
esac
exit
E
# The tunnel works when usque is up, the network allows its transport, and the device is alive
cat >"$R/bin/curl" <<'E'
#!/bin/bash
[[ "$*" == *v6.ident.me* ]] && { [ -f "$R/ipv6" ]; exit; }
[[ "$*" == *"--interface if!warp"* ]] || { echo "ip=server"; exit; } # not through the tunnel
[ -f "$R/up" ] && [ ! -f "$R/silent" ] || exit 7
read -r transport id <"$R/up"
[ -f "$R/block.$transport" ] && exit 28
[ -f "$R/cf/$id" ] && [ ! -f "$R/cf/$id.dead" ] && [ ! -f "$R/half.$transport" ] || exit 28
[ "$(cat "$R/half" 2>/dev/null || echo 0)" -le 0 ] || exit 28
[[ "$*" == *"-o /dev/null"* ]] || printf 'ip=104.28.0.%s\nwarp=on\ncolo=FRA\n' "$([ -f "$R/same_ip" ] && echo 1 || echo "${id#dev}")"
E
cat >"$R/bin/ip" <<'E'
#!/bin/bash
case "$*" in
"link show warp") [ -f "$R/up" ] ;;
"link delete warp") echo "ip $*" >>"$R/log"; rm -f "$R/up" ;;
esac
E
# Cloudflare: cf/<device> holds the device's key ("" = its own)
cat >"$R/usque" <<'E'
#!/bin/bash
if [ "$1" = nativetun ]; then
    cfg=$3 transport=udp
    [[ "$*" == *--http2* ]] && transport=tcp
    id=$(jq -r .id "$cfg")
    echo "tunnel $transport $id" >>"$R/log"
    trap 'rm -f "$R/up"; exit' TERM
    while :; do
        if [ -f "$R/cf/$id" ] && [ ! -f "$R/cf/$id.dead" ]; then
            if [ ! -f "$R/block.$transport" ]; then
                echo "$transport $id" >"$R/up"
                "$R/services/warp/usque/on-connect.sh"
                break
            fi
        else
            if [ -f "$R/block.$transport" ]; then :
            elif [ $transport = udp ]; then echo "Failed to connect tunnel: Application error 0x57525003 (remote): registration-stale" >&2
            else echo "Failed to connect tunnel: failed to dial connect-ip over HTTP/2: connect-ip: server responded with 403" >&2; fi
        fi
        sleep 0.1
    done
    while :; do sleep 0.1; [ -f "$R/crash" ] && { rm -f "$R/crash" "$R/up"; exit 1; }; done
fi
cfg=$2; shift 2
echo "usque $1 ${2:-}" >>"$R/log"
fail() { echo "Failed: $*" >&2; exit 1; }
[ -e "$cfg" ] || echo "Config file not found: failed to open config file: open $cfg: no such file or directory" >&2
[ "$1" = register ] || { [ -s "$cfg" ] && id=$(jq -r '.id // empty' "$cfg" 2>/dev/null) && [ -n "$id" ]; } || { echo "Config not loaded."; [ "$1" = enroll ] && exit 0; exit 1; }
[ -f "$R/api_down" ] && fail "failed to send request"
[ -f "$R/api_slow" ] && sleep 30
[ "$1" = register ] || { [ -f "$R/cf/$id" ] && [ ! -f "$R/cf/$id.ghost" ]; } || fail "API errors: Registration not found"
key=$(cat "$R/cf/$id" 2>/dev/null)
case "$1 ${2:-}" in
register*)
    [ -f "$R/register_fails" ] && fail "API errors: Too many requests"
    n=$(($(cat "$R/n") + 1)); echo $n >"$R/n"; : >"$R/cf/dev$n"; echo "Enrolling device key..." >&2
    [ -f "$R/enroll_step_fails" ] && fail "failed to send request"
    echo "{\"id\":\"dev$n\",\"access_token\":\"t\",\"private_key\":\"k\"}" >"$cfg" ;;
"account info")
    if [ "$key" = TEAM ]; then echo "Type:  team"; exit; fi
    [ -n "$key" ] && echo "Type:  limited" || echo "Type:  free"
    echo "Licence Key: ${key:-own-$id-$(cat "$R/cf/$id.own" 2>/dev/null)}" ;;
"account set")
    [ "$3" = -- ] && shift
    [ -f "$R/set_busy" ] && fail "API errors: Too many requests"
    [ "$3" = ownkey ] && [ -f "$R/own_no_answer" ] && fail "context deadline exceeded"
    [ -f "$R/set_refused" ] && fail "API errors: Too many connected devices."
    [ "$3" = badkey ] && : >"$R/cf/$id.dead"
    echo "$3" >"$R/cf/$id"
    [ -f "$R/outage_on_set" ] && touch "$R"/block.{udp,tcp}
    [ -f "$R/set_no_answer" ] && fail "context deadline exceeded" ;;
"account reset") # as usque 4.2.1: the empty answer of a success is an error to it
    [ -f "$R/reset_refused" ] && fail "API errors: Too many requests"
    [ "$id" = dev77 ] && fail "API errors: Invalid account"
    [ "$key" = badkey ] && rm -f "$R/cf/$id.dead"
    : >"$R/cf/$id"; echo $RANDOM$RANDOM >"$R/cf/$id.own"; echo "$id" >>"$R/freed"
    fail "failed to parse error response: EOF" ;;
enroll*) [ -f "$R/enroll_heals" ] && rm -f "$R/cf/$id.dead" ;;
esac
exit 0
E
chmod +x "$R"/bin/* "$R/usque" "$S"/*.sh
printf 'cp "%s" ./usque\necho installed >>"%s"\n' "$R/usque" "$R/log" >"$S/install.sh"
export PATH="$R/bin:$PATH"

N=0 T='' SKIP=
new() { # a server without WARP yet
    T="$1" SKIP=
    [[ "$T" == *"$ONLY"* ]] || { SKIP=1; return; }
    systemctl stop x
    rm -rf "${R:?}"/{data,cf,old,etc,run,off,log,freed,up,api_down,api_slow,register_fails,set_refused,set_no_answer,reset_refused,set_busy,own_no_answer,ipv6,enroll_heals,outage_on_set,enroll_step_fails,same_ip,silent,crash,half} "${R:?}"/half.* "${R:?}"/block.* "$S"/config.json*
    mkdir -p "$D" "$R/cf" "$R/etc" "$R/run" "$HIDDIFY_DATA/log"
    cp "$R/usque" "$S/usque"
    echo 0 >"$R/n"; : >"$R/log"; : >"$R/freed"; : >"$HIDDIFY_DATA/log/warp.err.log"
    key ""
}
run() { [ -n "$SKIP" ] && return; [ $# -gt 0 ] || set -- run.sh; out=$(cd "$S" && bash "$@" 2>&1); rc=$?; }
ok() { # ok "what" command...
    [ -n "$SKIP" ] && return
    local what="$1"; shift
    "$@" && { N=$((N + 1)); return; }
    echo "FAIL [$T] $what"; echo "$out" | sed 's/^/    /'; echo "--- service"; tail -25 "$HIDDIFY_DATA/log/warp.out.log" | sed 's/^/    /'; tail -8 "$R/log" | sed 's/^/    /'; exit 1
}
soon() { for _ in {1..200}; do "$@" && return 0; sleep 0.1; done; return 1; }
do_() { [ -n "$SKIP" ] || eval "$1"; }
key() { [ -n "$SKIP" ] || echo "$1" >"$R/hconfig.warp_plus_code"; }
regs() { [ "$(cat "$R/n")" = "$1" ]; }
dev() { [ "$(jq -r .id "$C" 2>/dev/null)" = "$1" ]; }
on() { [ "$(cat "$R/cf/$1")" = "$2" ]; }
freed() { grep -qx "$1" "$R/freed"; }
said() { grep -q -- "$1" <<<"$out"; }
tunnels() { [ "$(grep -c '^tunnel' "$R/log")" = "$1" ]; }
works() { "$R/bin/curl" --interface 'if!warp' >/dev/null; }
over() { grep -q "^$1 " "$R/up" 2>/dev/null; }
uses() { grep -q "$1" "$R/up" 2>/dev/null; }
state() { [ "$(cat "$R/run/w/state" 2>/dev/null)" = "$1" ]; }
not() { ! "$@"; }
file() { [ -e "$D/$1" ]; }
kept() { cat "$D"/kept/*.json 2>/dev/null | grep -q "$1"; }
none() { ! compgen -G "$D/$1" >/dev/null; }
clear_log() { do_ ': >"$R/log"'; }
# config.json-like file for device $1
account() { echo "{\"id\":\"$1\",\"access_token\":\"t\",\"private_key\":\"k\"}"; }

new "fresh install"; run
ok "exit 0" test "${rc:-0}" = 0; ok "one account" regs 1; ok "works" works; ok "says so" said "WARP is WORKING"; ok "no warning" not said WARNING
run; ok "second Apply: same account" regs 1; ok "tunnel left alone" tunnels 1

new "usque was never installed"; do_ 'rm "$S/usque"'; run; ok "installed" grep -q installed "$R/log"; ok "works" works

new "UDP blocked"; do_ 'touch "$R/block.udp"'; run; ok "one account" regs 1; ok "over TCP" over tcp; ok "no warning" not said WARNING

new "UDP gets blocked later"; run; do_ 'touch "$R/block.udp"'; ok "TCP by itself" soon over tcp; ok "works" works; ok "same account" regs 1

new "network blocked, then back"; do_ 'touch "$R"/block.{udp,tcp}'; run; ok "exit 0" test "${rc:-0}" = 0; ok "warning" said "WARNING WARP cannot connect"; ok "one account" regs 1
run; run; ok "still at most one more account" test "$(cat "$R/n" 2>/dev/null || echo 0)" -le 2; do_ 'rm "$R"/block.*'; ok "back by itself" soon works; ok "state" soon state up

new "connections without traffic"; do_ 'echo 1 >"$R/half"; (sleep 3; rm -f "$R/half") &'; run; ok "works in the end" soon works; ok "same account" regs 1
new "UDP carries nothing"; do_ 'touch "$R/half.udp"'; run; ok "over TCP" over tcp; ok "same account" regs 1
new "traffic stops"; run; clear_log; do_ 'touch "$R/silent"; sleep 14; rm "$R/silent"'; ok "connected again" soon works; ok "new tunnel" not tunnels 0; ok "same account" regs 1
new "usque crashes"; run; do_ 'touch "$R/crash"'; ok "started again" soon works; ok "same account" regs 1

new "API down, tunnel fine"; run; do_ 'touch "$R/api_down"; systemctl restart x'; run; ok "works" works; ok "same account" dev dev1; ok "no warning" not said WARNING
new "API down, first install"; do_ 'touch "$R/api_down"'; run; ok "exit 0" test "${rc:-0}" = 0; ok "says why" said "did not register"; do_ 'rm "$R/api_down"'; ok "by itself later" soon works
new "registration refused"; do_ 'touch "$R/register_fails"'; run; ok "says why" said "Too many requests"; do_ 'rm "$R/register_fails"'; run; ok "works" works

new "blank account file"; run; do_ 'systemctl stop x; printf "\n" >"$C"'; run; ok "new account" dev dev2; ok "works" works
new "unreadable account file"; run; do_ 'systemctl stop x; echo "{\"id\": oops" >"$C"'; run; ok "new account" dev dev2; ok "the file is kept" grep -q oops "$D"/kept/*.json
new "only the backup is left"; run; do_ 'systemctl stop x; mv "$C" "$C.backup"'; run; ok "used" dev dev1; ok "no new account" regs 1
new "device unknown to Cloudflare"; run; do_ 'rm "$R/cf/dev1"; systemctl restart x'; run; ok "new account" dev dev2; ok "works" works; run; ok "kept" regs 2
new "dead free account"; run; do_ 'touch "$R/cf/dev1.dead"'; ok "replaced by itself" soon dev dev2; ok "works" soon works; do_ 'sleep 1; touch "$R"/cf/dev{2,3,4}.dead'; ok "tried once more" soon regs 3; run; do_ 'sleep 3'; ok "three a day at most" regs 3; ok "account kept" dev dev2
new "stale registration"; run; do_ 'touch "$R/cf/dev1.dead" "$R/enroll_heals"; rm "$R/up"'; ok "works" soon works; ok "same account" regs 1
new "registration breaks off half way"; do_ 'touch "$R/enroll_step_fails"'; run; run; run; run; run; ok "counted" regs 3

new "WARP+ key"; key goodkey; run; ok "applied" on dev1 goodkey; ok "works" works; clear_log
run; ok "not sent again" not grep -q "account set" "$R/log"; ok "tunnel left alone" tunnels 0
key otherkey; run; ok "key changed" on dev1 otherkey; ok "same account" regs 1
clear_log; key ""; run; ok "key removed: off the key" freed dev1; ok "tunnel left alone" tunnels 0; ok "says so" said "was taken off"; ok "works" works; ok "nothing left" none "replaced/*.json"
clear_log; run; ok "Cloudflare not asked any more" not grep -q usque "$R/log"

new "key with a dash in front"; key -k-; run; ok "applied" on dev1 -k-
new "key refused"; do_ 'touch "$R/set_refused"'; key goodkey; run; ok "says why" said "Too many connected devices"; ok "works" works; ok "one account" regs 1
new "key that breaks WARP"; key badkey; run; ok "works without it" soon works; ok "says so" said "does not connect with this"; ok "off the key" freed dev1; run; ok "not tried again" on dev1 ""; do_ 'sed -i "s/ .*/ 9999999999/" "$D/plus_bad"'; key goodkey; run; ok "another key" on dev1 goodkey
new "key that breaks WARP and cannot be taken off"; do_ 'touch "$R/reset_refused"'; key badkey; run; ok "works" soon works; ok "new account" dev dev2; ok "waits to be freed" not none "replaced/*.json"; do_ 'rm "$R/reset_refused"'; run; ok "freed" freed dev1; ok "gone" none "replaced/*.json"
new "outage right after the key was set"; run; key goodkey; do_ 'touch "$R/outage_on_set"'; run; ok "same account" dev dev1; do_ 'rm "$R"/block.* "$R/outage_on_set"'; ok "back" soon works; run; ok "with the key" on dev1 goodkey; ok "not marked bad" none plus_bad
new "outage on a WARP+ server"; key goodkey; run; do_ 'touch "$R"/block.{udp,tcp}'; ok "down" soon state down; run; ok "key stays" on dev1 goodkey; do_ 'rm "$R"/block.*'; ok "back" soon works; ok "same account" dev dev1
new "no answer to the key"; run; key goodkey; do_ 'touch "$R/set_no_answer"'; run; ok "not called refused" not said "not accepted"; do_ 'rm "$R/set_no_answer"'; clear_log; run; ok "tunnel started with it" tunnels 1; clear_log; run; ok "once" tunnels 0
new "WARP+ device that stops working"; key goodkey; run; do_ 'touch "$R/cf/dev1.dead"; rm -f "$R/up"'; ok "new account" soon dev dev2; ok "works" soon works; ok "key moves" soon on dev2 goodkey; ok "place freed" soon freed dev1; ok "not marked bad" none plus_bad
new "device unknown to Cloudflare, but its tunnel works"; run; do_ ': >"$R/cf/dev1.ghost"'; run; ok "left alone" dev dev1; key goodkey; run; ok "new account for the key" on dev2 goodkey; ok "works" works; ok "state" state up
new "place cannot be freed at once"; key goodkey; run; do_ 'touch "$R/reset_refused"'; run change_ip.sh; ok "kept for later" not none "replaced/*.json"; do_ 'rm "$R/reset_refused"'; run; ok "freed" freed dev1
new "one place can never be freed"; key goodkey; run; do_ 'mkdir -p "$D/replaced"; for n in 77 78; do account dev$n >"$D/replaced/$n.json"; echo goodkey >"$R/cf/dev$n"; done'; run; ok "the next one is" freed dev78
new "settings unreadable"; key goodkey; run; do_ 'rm "$R/hconfig.warp_plus_code"'; run; ok "key stays" on dev1 goodkey; ok "account stays" dev dev1

new "upgrade from 14.2: the device is on the key"; do_ 'account dev50 >"$C"; echo goodkey >"$R/cf/dev50"; account dev51 >"$C.backup"; echo goodkey >"$R/cf/dev51"'; key goodkey; do_ 'touch "$R/off"'; run
ok "backup freed" freed dev51; ok "in use: kept" not freed dev50; key ""; run; ok "key removed with WARP off: freed" freed dev50; do_ 'rm "$R/off"'; run; ok "works" works; ok "same account" dev dev50
new "upgrade from 14.0: the WireGuard device is on the key"; do_ 'mkdir -p "$D/../wireguard"; printf "access_token = '"'t'"'\ndevice_id = '"'dev60'"'\nlicense_key = '"'goodkey'"'\nprivate_key = '"'k'"'\n" >"$D/../wireguard/wgcf-account.toml"; echo goodkey >"$R/cf/dev60"'; key goodkey; run; ok "freed" freed dev60; ok "once" none "replaced/*.json"
new "seats full, one is our old backup"; do_ 'account dev51 >"$C.backup"; account dev1 >"$C"; echo 1 >"$R/n"; : >"$R/cf/dev1"; echo goodkey >"$R/cf/dev51"'; key goodkey; run; ok "freed first" freed dev51; ok "key applied" on dev1 goodkey

new "the admin's own WARP+ account"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; run; ok "works" works; do_ 'touch "$R/cf/dev70.dead"; sleep 9'; ok "not replaced at once" dev dev70; ok "never taken off its key" on dev70 ownkey; do_ 'rm "$R/cf/dev70.dead"'; ok "back" soon works; run change_ip.sh; ok "kept" kept dev70; ok "still on its key" on dev70 ownkey
new "the admin's own account stays dead"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"; export WARP_OWN_ACCOUNT_WAIT=5'; run; do_ 'touch "$R/cf/dev70.dead"'; ok "WARP works again" soon uses dev1; ok "kept" soon kept dev70; ok "still on its key" on dev70 ownkey; do_ 'unset WARP_OWN_ACCOUNT_WAIT'
new "the panel's key on the admin's own account"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; key goodkey; run; ok "applied" on dev70 goodkey; key ""; run; ok "own key back" on dev70 ownkey; key badkey; run; ok "bad key: own key back" on dev70 ownkey; ok "works" soon works
new "the admin's team account"; do_ 'account dev71 >"$C"; echo TEAM >"$R/cf/dev71"'; key goodkey; run; ok "key not sent" on dev71 TEAM; ok "says so" said "team account"; key ""; run; ok "left alone" on dev71 TEAM
new "the admin puts another account file in place"; run; do_ 'account dev72 >"$C"; echo ownkey >"$R/cf/dev72"'; run; ok "used at once" uses dev72

new "WARP off"; do_ 'touch "$R/off"'; run; ok "nothing registered" regs 0
new "turned off and on"; key goodkey; run; do_ 'touch "$R/off"'; run; ok "stopped" not works; ok "place kept" on dev1 goodkey; ok "service gone" not systemctl is-active x; do_ 'rm "$R/off"'; run; ok "works" works; ok "same account" regs 1
new "an interface of the admin called warp"; do_ 'touch "$R/off" "$R/up"'; run; ok "left alone" test -z "$SKIP" -a -e "$R/up"

new "change IP"; key goodkey; run; run change_ip.sh; ok "exit 0" test "${rc:-0}" = 0; ok "new account" dev dev2; ok "key moved" on dev2 goodkey; ok "old place freed" freed dev1; ok "says so" said "has been updated"
do_ 'touch "$R/same_ip"'; run change_ip.sh; ok "same IP: ends" test "${rc:-1}" = 1; ok "three tries" regs 5; ok "works" works; do_ 'rm "$R/same_ip"; touch "$R/register_fails"'; run change_ip.sh; ok "refused: ends" test "${rc:-1}" = 1; ok "still works" works

new "interrupted while a new account takes over"; run; do_ 'systemctl stop x; mkdir -p "$D/replaced"; mv "$C" "$D/replaced/a.json"; account dev2 >"$D/spare.json"; : >"$R/cf/dev2"; echo 2 >"$R/n"'; run; ok "new one in use" dev dev2; ok "no other account" regs 2; ok "old one gone" none "replaced/*.json"
new "a new account that could not be tried"; run; do_ 'rm "$D/registrations"; touch "$R/cf/dev1.dead" "$R"/block.{udp,tcp}'; ok "registered" soon file spare.json; ok "old one stays" dev dev1; do_ 'rm "$R"/block.*'; ok "used when the network is back" soon dev dev2; ok "no other account" regs 2; ok "works" soon works
new "no answer when the old account is put away"; key goodkey; run; do_ 'systemctl stop x; mkdir -p "$D/replaced"; mv "$C" "$D/replaced/a.json"; account dev2 >"$C"; : >"$R/cf/dev2"; echo 2 >"$R/n"; touch "$R/api_down"'; run; ok "waits" not none "replaced/*.json"; do_ 'rm "$R/api_down"'; run; ok "freed" freed dev1; ok "gone" none "replaced/*.json"
new "new version of the scripts"; run; clear_log; do_ 'echo "# new" >>"$S/daemon.sh"'; run; ok "started again" tunnels 1; run; ok "once" tunnels 1; do_ 'sed -i "$ d" "$S/daemon.sh"'
new "two Applies at once"; do_ '(cd "$S"; bash run.sh >/dev/null 2>&1) &'; run; ok "one account" regs 1; ok "works" works
new "silent API"; run; do_ 'touch "$R/api_slow"'; key goodkey; do_ 'export WARP_API_TIMEOUT=2; systemctl restart x'; run; ok "WARP works" works; do_ 'rm "$R/api_slow"; unset WARP_API_TIMEOUT'
new "no TUN device"; do_ 'export WARP_TUN=/nonexistent'; run; ok "says so" said "TUN device"; ok "no account wasted" regs 0; do_ 'export WARP_TUN=/dev/null'

new "old outage, healthy Apply"; run; do_ 'touch "$R"/block.{udp,tcp}'; ok "down" soon state down; do_ 'sleep 3; rm "$R"/block.*'; ok "back" soon state up; run; ok "no old warning" not said WARNING; ok "says so" said "WARP is WORKING"
new "an Apply during the work for another one"; run; key badkey; do_ '(cd "$S"; WARP_ASK_TIMEOUT=2 bash run.sh >/dev/null 2>&1); echo goodkey >"$R/hconfig.warp_plus_code"'; run; ok "its key is set" on dev1 goodkey; ok "its own answer" not said "does not connect with this"
new "change IP asked for and given up, then an Apply"; run; do_ 'touch "$R/same_ip"; (cd "$S"; WARP_ASK_TIMEOUT=1 bash change_ip.sh >/dev/null 2>&1)'; run; ok "its own answer" said "WARP is WORKING"; ok "no word of the IP" not said "same WARP IP"
new "change IP while WARP is down"; run; do_ 'touch "$R/cf/dev1.dead"; for i in 1 2 3; do date +%s; done >"$D/registrations"'; ok "down" soon state down; run change_ip.sh; ok "exit 0" test "${rc:-0}" = 0; ok "new account" dev dev2; ok "works" works
new "WARP turned off during change IP"; run; do_ 'touch "$R/register_fails" "$R/api_slow"; (sleep 1; touch "$R/off"; cd "$S"; bash disable.sh) >/dev/null 2>&1 &'; run change_ip.sh; ok "ends" test "${rc:-4}" -ge 1; ok "says so" said "turned off\|kept"
new "key removed while WARP cannot connect"; key goodkey; run; do_ 'touch "$R"/block.{udp,tcp}'; ok "down" soon state down; key ""; run; ok "place freed" freed dev1
new "key turned bad, registrations refused"; key goodkey; run; do_ 'echo badkey >"$R/cf/dev1"; : >"$R/cf/dev1.dead"; echo badkey >"$R/hconfig.warp_plus_code"; sed -n 1p "$D/plus_keys" >/dev/null; printf %s badkey | sha256sum | cut -c1-16 >>"$D/plus_keys"; touch "$R/register_fails"'; ok "off the key by itself" soon freed dev1; ok "works" soon works; ok "same account" dev dev1
new "bad key again after its day"; do_ 'export WARP_KEY_AGAIN=7'; run; key goodkey; do_ 'echo "$(printf %s goodkey | sha256sum | cut -c1-16) $(date +%s)" >"$D/plus_bad"'; run; ok "left out" on dev1 ""; ok "back by itself" soon on dev1 goodkey; do_ 'unset WARP_KEY_AGAIN'
new "own licence, outage right after the panel's key"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; run; key goodkey; do_ 'touch "$R/outage_on_set"'; run; do_ 'rm -f "$R"/block.* "$R/outage_on_set"'; ok "back" soon works; run; ok "panel's key" on dev70 goodkey; key ""; run; ok "own key back" on dev70 ownkey
new "own account, change IP"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; run; run change_ip.sh; ok "told" said "Your own WARP account was replaced"; ok "kept" kept dev70
new "own account, outage only"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"; export WARP_OWN_ACCOUNT_WAIT=2'; run; do_ 'touch "$R"/block.{udp,tcp}'; ok "down" soon state down; do_ 'sleep 12; rm "$R"/block.*'; ok "back" soon state up; ok "still the own account" dev dev70; do_ 'unset WARP_OWN_ACCOUNT_WAIT'
new "own device replaced, its licence gets no answer"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; key goodkey; run; do_ 'touch "$R/own_no_answer"'; run change_ip.sh; run; ok "not deleted" not none "replaced/*.json"; do_ 'rm "$R/own_no_answer"'; run; ok "own key back" on dev70 ownkey; ok "kept" kept dev70
new "panel's key removed, own licence gets no answer"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; key goodkey; run; do_ 'touch "$R/own_no_answer"'; key ""; run; do_ 'rm "$R/own_no_answer"'; ok "back by itself" soon on dev70 ownkey
new "panel's key removed, too many questions"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; key goodkey; run; do_ 'touch "$R/set_busy"'; key ""; run; do_ 'rm "$R/set_busy"'; ok "back by itself" soon on dev70 ownkey
new "key set, too many questions"; run; do_ 'touch "$R/set_busy"'; key goodkey; run; ok "not called refused" not said "not accepted"; do_ 'rm "$R/set_busy"'; ok "set by itself" soon on dev1 goodkey
new "refused change of IP, then the device dies"; run; do_ 'touch "$R/register_fails"'; run change_ip.sh; do_ 'rm "$R/register_fails"; touch "$R/cf/dev1.dead"'; ok "replaced" soon dev dev2; ok "works" soon works
new "TCP for a day"; do_ 'export WARP_TCP_FOR=8; touch "$R/block.udp"'; run; do_ 'sleep 9; rm "$R/block.udp"'; ok "UDP after it" soon over udp; do_ 'unset WARP_TCP_FOR'
new "own account, change IP while WARP is down"; do_ 'account dev70 >"$C"; echo ownkey >"$R/cf/dev70"'; run; do_ 'touch "$R/cf/dev70.dead"'; ok "down" soon state down; run change_ip.sh; ok "told" said "Your own WARP account was replaced"; ok "kept" kept dev70
new "own account in kept, its key typed into the panel"; run; do_ 'mkdir -p "$D/kept"; account dev70 >"$D/kept/a.json"; echo ownkey >"$R/cf/dev70"'; key ownkey; run; ok "its place freed" freed dev70; ok "key in use" on dev1 ownkey
new "UDP refuses, TCP refuses: dead account"; do_ 'touch "$R/block.udp"'; run; do_ 'rm "$R/cf/dev1"'; ok "replaced" soon dev dev2; ok "works" soon works
new "TCP after an outage"; run; do_ 'touch "$R/block.udp"'; ok "TCP" soon over tcp; do_ 'rm "$R/block.udp"'; ok "UDP again by itself" soon over udp
new "UDP blocked for good"; do_ 'touch "$R/block.udp"'; run; do_ 'sleep 9'; clear_log; do_ 'sleep 8'; ok "TCP left alone" tunnels 0; ok "works" works
new "key changed while WARP is off"; key goodkey; run; do_ 'touch "$R/off"'; run; key otherkey; run; ok "old key's place freed" freed dev1
new "backup is a copy of the account in use"; do_ 'account dev50 >"$C"; cp "$C" "$C.backup"; echo goodkey >"$R/cf/dev50"; touch "$R/off"'; key goodkey; run; ok "stays on the key" on dev50 goodkey; ok "copy gone" not file config.json.backup
new "usque missing, WARP off, key removed later"; do_ 'rm "$S/usque"; mkdir -p "$D/../wireguard"; printf "device_id = '"'dev60'"'\naccess_token = '"'t'"'\nprivate_key = '"'k'"'\nlicense_key = '"'goodkey'"'\n" >"$D/../wireguard/wgcf-account.toml"; echo goodkey >"$R/cf/dev60"; touch "$R/off"'; key goodkey; run; key ""; run; do_ 'rm "$R/off"'; run; ok "freed" freed dev60; ok "file gone" not file ../wireguard/wgcf-account.toml
new "WireGuard device of version 12"; do_ 'mkdir -p "$R/old/other/warp/wireguard"; printf "device_id = '"'dev61'"'\naccess_token = '"'t'"'\nprivate_key = '"'k'"'\nlicense_key = '"'goodkey'"'\n" >"$R/old/other/warp/wireguard/wgcf-account.toml"; echo PrivateKey = x >"$R/old/other/warp/wireguard/wgcf-profile.conf"; echo goodkey >"$R/cf/dev61"; touch "$R/off"'; key goodkey; run; ok "freed" freed dev61; ok "its tunnel stopped" grep -q "stop wg-quick@warp" "$R/log"; clear_log; run; ok "once" not grep -q wg-quick "$R/log"
new "disk full"; run; do_ 'systemctl stop x; rm -f "$D/registrations"; mkdir "$D/registrations"; touch "$R/cf/dev1.dead"; systemctl start x; sleep 8'; ok "nothing registered" regs 1
new "download that never ends"; do_ 'rm "$S/usque"; cp "$S/install.sh" "$R/i"; echo "sleep 300" >"$S/install.sh"; sed -i "s/timeout 120/timeout 2/" "$S/run.sh"'; run; ok "says so" said "could not be downloaded"; do_ 'cp "$R/i" "$S/install.sh"; sed -i "s/timeout 2 /timeout 120 /" "$S/run.sh"'
new "log of 14.2"; do_ 'echo "Licence Key:  abcd1234-efgh5678-ijkl9012" >"$HIDDIFY_DATA/log/warp.log"; touch "$R/off"'; run; ok "key hidden" not grep -q efgh "$HIDDIFY_DATA/log/warp.log"
new "files with WARP off"; key goodkey; do_ 'account dev50 >"$C"; chmod 755 "$D"; touch "$R/off"'; run; ok "private" test "$(stat -c %a "$D" 2>/dev/null || echo 700)" = 700
new "usque dies, slowly"; run; clear_log; do_ 'touch "$R/crash"; sleep 1'; ok "started again" soon tunnels 1; ok "works" soon works
new "asked, but nothing changed"; run; run; run; ok "one tunnel" tunnels 1

new "purge"; key goodkey; run; run release.sh purge; ok "place freed" freed dev1
new "status"; key goodkey-1234; run; run status.sh; ok "key hidden" not said goodkey-1234; ok "shows the network" said '"warp": "on"'
new "files"; key goodkey; run; ok "private" test "$(stat -c %a "$D" 2>/dev/null || echo 700)" = 700
new "long logs"; run; do_ 'systemctl stop x; seq 7000 >"$HIDDIFY_DATA/log/warp.err.log"'; run; ok "shortened" soon eval 'test "$(wc -l <"$HIDDIFY_DATA/log/warp.err.log")" -lt 3100'
echo "ok, $N checks"
