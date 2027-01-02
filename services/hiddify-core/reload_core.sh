#!/bin/bash
# ExecReload of hiddify-core.service; $1: its main process. Sends SIGHUP and returns when the core has applied the config.
#
# A SIGHUP that comes while the core still starts ends it, and every proxy is down until systemd starts it again. With a Tor
# outbound a start takes seconds. systemd runs one reload at a time, and makes one of those asked for meanwhile.
pid=$1
config=/opt/hiddify-manager/generated/hiddify-core.json

# A core from 6.3 on applies what it can without a restart and keeps its sockets, so those tell nothing. It counts in its
# state file (see start_core.sh) what it did: exactly one number goes up for each signal.
# start_core.sh is this process until it becomes the core: a signal would end it, and its command line has no state file yet.
for ((i = 0; i < 50; i++)); do
    grep -q start_core.sh "/proc/$pid/cmdline" 2>/dev/null || break
    sleep 0.2
done
state=$(tr '\0' '\n' 2>/dev/null <"/proc/$pid/cmdline" | sed -n '/^--state-file$/{n;p;q}')
handled() { jq -r '.starts + .reloads + .refused' "$state" 2>/dev/null || echo 0; }

# Wait until the core has handled more than $1 starts and signals, $2 seconds at most. 1: not in that time; 2: the core ended.
wait_handled() {
    local now end=$((SECONDS + $2))
    while ((SECONDS < end)); do
        now=$(handled)
        ((${now:-0} > $1)) && return 0
        kill -0 "$pid" 2>/dev/null || return 2
        sleep 0.2
    done
    return 1
}

if [ -n "$state" ]; then
    wait_handled 0 40 # it may still be starting
    if [ $? -eq 2 ]; then
        # systemd starts it again, with the new config; nobody does in Docker
        [ -d /run/systemd/system ] && exit 0
        echo "hiddify-core ended while it started" >&2
        exit 1
    fi
    before=$(handled)
    refused=$(jq -r .refused "$state" 2>/dev/null || echo 0)
    kill -HUP "$pid" || exit
    wait_handled "${before:-0}" 30
    case $? in
        0)
            if [ "$(jq -r .refused "$state")" != "${refused:-0}" ]; then
                echo "hiddify-core refused the new config, the one before it still runs: $(jq -r .error "$state")" >&2
                exit 1
            fi
            exit 0
            ;;
        1) echo "hiddify-core did not apply the new config in 30 s: it is still starting" >&2 ;;
        2) echo "hiddify-core ended at a reload: see its log for the reason" >&2 ;;
    esac
    exit 1
fi

# An older core. The socket of its first inbound, which it opens after its outbounds: another one after each reload.
port=$(jq -r '[.inbounds[]?.listen_port | numbers][0] // empty' "$config" 2>/dev/null)
inbound_socket() {
    ss -Hltnpe "sport = :$port" 2>/dev/null | grep -F "pid=$pid," | grep -oE 'ino:[0-9]+' | sort | head -1
}

# Wait until the inbound has a socket that is not $1, $2 seconds at most. 1: not in that time; 2: the core ended.
wait_listening() {
    local now end=$((SECONDS + $2))
    while ((SECONDS < end)); do
        now=$(inbound_socket)
        [ -n "$now" ] && [ "$now" != "$1" ] && return 0
        kill -0 "$pid" 2>/dev/null || return 2
        sleep 0.2
    done
    return 1
}

if [ -z "$port" ]; then
    kill -HUP "$pid"
    exit
fi

# A core that has just started, by systemd or a restart, may not listen yet, or only on its first inbounds.
if [ "$(ps -o etimes= -p "$pid" 2>/dev/null || echo 0)" -lt 60 ]; then
    wait_listening "" 40
    case $? in
        0) sleep 1 ;;
        1) ;; # hangs: a core before 6.3 ends by the signal, and systemd starts it with the new config
        2)
            # systemd starts it again, with the new config; nobody does in Docker
            [ -d /run/systemd/system ] && exit 0
            echo "hiddify-core ended while it started" >&2
            exit 1
            ;;
    esac
fi
before=$(inbound_socket)
kill -HUP "$pid" || exit
wait_listening "$before" 30
case $? in
    0) sleep 1 ;; # what the core starts after its first inbound
    1)
        echo "hiddify-core does not listen anew 30 s after a reload: it refused the new config, or is still starting" >&2
        exit 1
        ;;
    2)
        echo "hiddify-core ended at a reload: see its log for the reason" >&2
        exit 1
        ;;
esac
