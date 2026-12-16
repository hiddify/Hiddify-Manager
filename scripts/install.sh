#!/bin/bash
cd /opt/hiddify-manager
source /opt/hiddify-manager/scripts/common/utils.sh
ensure_hiddify_data_dirs
if [ -f /opt/hiddify-manager/scripts/migrate_layout.sh ]; then
    bash /opt/hiddify-manager/scripts/migrate_layout.sh
fi
NAME="0-install"
LOG_FILE="$(log_file $NAME)"
# Fix the installation directory
if [ ! -d "/opt/hiddify-manager/" ] && [ -d "/opt/hiddify-server/" ]; then
    mv /opt/hiddify-server /opt/hiddify-manager
    ln -s /opt/hiddify-manager /opt/hiddify-server
fi
if [ ! -d "/opt/hiddify-manager/" ] && [ -d "/opt/hiddify-config/" ]; then
    mv /opt/hiddify-config/ /opt/hiddify-manager/
    ln -s /opt/hiddify-manager /opt/hiddify-config
fi

export DEBIAN_FRONTEND=noninteractive
if [ "$(id -u)" -ne 0 ]; then
    echo 'This script must be run by root' >&2
    exit 1
fi
# ---------------------------------------------------------------------------------------------
# Parallel steps with honest progress.
#
#   add_task [-n UNITS] "Label" command args...   queue a step (UNITS: how many progress_tick calls
#                                                  it makes in total, default 1; the last one is
#                                                  made for it when the command returns)
#   run_parallel FROM TO "Group"                  run everything queued at once; the bar moves from
#                                                  FROM% to TO% by one unit each time a step ends
#   progress_tick "Label"                         one unit done (for steps made of several parts)
# ---------------------------------------------------------------------------------------------
declare -a _TASK_LABELS=() _TASK_CMDS=() _TASK_UNITS=()
# The steps that failed (in run_parallel, or run on their own through run_step): the install then ends with an error
# (after finishing the rest)
declare -a FAILED_STEPS=()

function has_failed() { # has_failed "Label": the step is in FAILED_STEPS
    local s
    for s in "${FAILED_STEPS[@]}"; do [ "$s" == "$1" ] && return 0; done
    return 1
}

function mark_failed() { # a step failed: once in FAILED_STEPS, whichever way it ran
    has_failed "$1" || FAILED_STEPS+=("$1")
}

function mark_ok_again() { # a retry of a step worked: its earlier failure does not count
    local s kept=()
    for s in "${FAILED_STEPS[@]}"; do [ "$s" == "$1" ] || kept+=("$s"); done
    FAILED_STEPS=("${kept[@]}")
}

function run_step() { # run_step "Label" command...: a step run on its own, counted in FAILED_STEPS when it fails
    local label="$1"; shift
    "$@" && return 0
    local rc=$?
    # In Docker these standalone steps stay uncounted, as before this function existed: the container entrypoint
    # (docker-init.sh, set -e) would stop on them. The run_parallel steps count there as they always did.
    [ "$DOCKER_MODE" == "true" ] || mark_failed "$label"
    return $rc
}

function retry_step() { # retry_step "Label" command...: the same step run again; working clears its earlier failure
    run_step "$@" || return
    mark_ok_again "$1"
}

function add_task() {
    local units=1
    if [ "$1" == "-n" ]; then units=$2; shift 2; fi
    local label="$1"; shift
    _TASK_LABELS+=("$label")
    _TASK_UNITS+=("$units")
    _TASK_CMDS+=("$(printf '%q ' "$@")")
}

function progress_tick() {
    (
        flock 9
        local finished=$(( $(<"$PROGRESS_DIR/finished") + 1 ))
        echo "$finished" >"$PROGRESS_DIR/finished"
        local percent=$(( PROGRESS_FROM + (PROGRESS_TO - PROGRESS_FROM) * finished / PROGRESS_TOTAL ))
        update_progress "${PROGRESS_GROUP}" "$1 ($finished/$PROGRESS_TOTAL)" "$percent"
    ) 9>"$PROGRESS_DIR/lock"
}

function run_parallel() {
    local total=0 units i
    for units in "${_TASK_UNITS[@]}"; do total=$((total + units)); done
    if [ "$total" -eq 0 ]; then return 0; fi

    export PROGRESS_FROM=$1 PROGRESS_TO=$2 PROGRESS_GROUP="$3" PROGRESS_TOTAL=$total
    export PROGRESS_DIR="$(mktemp -d)"
    echo 0 >"$PROGRESS_DIR/finished"
    : >"$PROGRESS_DIR/failed"
    update_progress "${PROGRESS_GROUP}" "Starting ${#_TASK_LABELS[@]} steps in parallel" "$PROGRESS_FROM"

    for i in "${!_TASK_LABELS[@]}"; do
        (
            eval "${_TASK_CMDS[$i]}"
            local rc=$?
            [ "$rc" != 0 ] && echo "${_TASK_LABELS[$i]}" >>"$PROGRESS_DIR/failed"
            progress_tick "${_TASK_LABELS[$i]}"
        ) &
    done
    wait

    if [ -s "$PROGRESS_DIR/failed" ]; then
        error "These steps reported an error: $(paste -sd, "$PROGRESS_DIR/failed")"
        local failed_label
        while IFS= read -r failed_label; do mark_failed "$failed_label"; done <"$PROGRESS_DIR/failed"
    fi
    rm -rf "$PROGRESS_DIR"
    _TASK_LABELS=() _TASK_CMDS=() _TASK_UNITS=()
}

# Certificates: the panel gets them (Let's Encrypt, then ZeroSSL; HAProxy answers the challenges) and renews them by
# itself. Install / reinstall (including quick setup) waits here for every domain that needs a real certificate — not
# only the first one — so all admin links can be HTTPS before "Finished!". Each issued cert is stored and loaded into
# HAProxy immediately; cores are rebuilt via apply-users. Domains that fail stay self-signed and the Domains page
# keeps retrying.
function wait_for_certificates() {
    update_progress "${PROGRESS_ACTION}" "Getting certificates (Let's Encrypt / ZeroSSL)" 98
    # No --first: that skipped the whole run once any domain already had a real cert, so new quick-setup domains
    # never got one. With no flag, only domains that are still due are issued; already-valid ones are left alone.
    local out rc=0
    # stdout is the RenewSummary JSON; ACME logs go to stderr and stay visible in the install log
    out=$(hiddify-panel-cli issue-certificates) || rc=$?
    echo "$out"
    if [ "$rc" == 3 ]; then
        # Exit 3 = at least one certificate changed (already in HAProxy + apply-users). Refresh generated configs and
        # hiddify-core once more through the installer path so a mid-install race cannot leave it stale.
        retry_step "Configs" bash scripts/common/replace_variables.sh
        # only run.sh here (no install): a failed install in step 3 keeps counting
        DO_NOT_INSTALL=true run_step "Hiddify Core" install_run services/hiddify-core
        rc=0
    fi
    if [ "$rc" != 0 ]; then
        warning "Certificates could not be issued now; the panel keeps trying (Domains page)"
        return
    fi
    # Partial ACME failures still exit 0 (or 3 when something was issued): surface them so the log is clear.
    local failed
    failed=$(echo "$out" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(int(d.get("failed") or 0))' 2>/dev/null) || failed=0
    if [ "${failed:-0}" -gt 0 ]; then
        warning "$failed domain certificate(s) could not be issued now; those stay self-signed until the Domains page retries"
    fi
}

function main() {
    update_progress "Please wait..." "We are going to install Hiddify..." 0
    export ERROR=0
    
    export PROGRESS_ACTION="Installing..."
    if [ "$MODE" == "apply_users" ];then
        export DO_NOT_INSTALL="true"
    elif [ -d "/hiddify-data-default/" ] && [ -z "$(ls -A /hiddify-data/ 2>/dev/null)" ]; then
        cp -r /hiddify-data-default/* /hiddify-data/
    fi
    if [ "$DO_NOT_INSTALL" == "true" ];then
        PROGRESS_ACTION="Applying..."
    fi

    export USE_VENV=313

    install_python
    activate_python_venv
    
    if [ "$MODE" != "apply_users" ]; then
        clean_files

        # 1) Common tools, redis and mysql (independent of each other). A service is
        #    skipped when the panel is configured to use an external server for it:
        #    SQLALCHEMY_DATABASE_URI / REDIS_URI_MAIN (env), or the HIDDIFY_EXTERNAL_*
        #    markers run.sh persisted in the panel's app.cfg on a previous run.
        add_task "Common tools and requirements" runsh install.sh scripts/common
        if [ "$DOCKER_MODE" != "true" ]; then
            if is_panel_redis_external; then
                echo "External Redis configured (REDIS_URI_MAIN): skipping the local Redis install"
            else
                add_task "Redis" install_run services/redis
            fi
            if is_panel_db_external; then
                echo "External database configured (SQLALCHEMY_DATABASE_URI): skipping the local MySQL install"
            else
                add_task "MySQL" install_run services/mysql
            fi
        fi
        run_parallel 2 6 "Common Tools and Requirements"

        if [ "$DOCKER_MODE" != "true" ] && ! is_panel_db_external && has_failed "MySQL"; then
            # The panel needs mysql: retry the parallel "MySQL" step when it failed (it working clears that failure).
            # When it worked, mysql is running and the panel user is checked (services/mysql/install.sh).
            retry_step "MySQL" install_run services/mysql
        fi
        # The panel needs them all (it generates the reality pair, ...)
        update_progress "${PROGRESS_ACTION}" "Hiddify Panel" 7
        run_step "Hiddify Panel" install_run services/panel
    fi

    # The configs are rendered for the installed hiddify-core version (hiddifycore_version in the templates): install
    # it first, or an upgrade renders for the old core and the new one refuses the config (crash loop). Step 3 then
    # only runs it.
    core_installed=false
    if [ "$MODE" != "apply_users" ] && [ "$DO_NOT_INSTALL" != "true" ]; then
        update_progress "${PROGRESS_ACTION}" "Hiddify Core" 8
        # (not counted: when it fails, step 3 installs it again and counts that one)
        DO_NOT_RUN=true install_run services/hiddify-core && core_installed=true
    fi

    # 2) Read the panel's configs
    if [ "$DO_NOT_RUN" != "true" ]; then
        update_progress "HiddifyPanel" "Reading Configs from Panel..." 9
        set_config_from_hpanel

        update_progress "Applying Configs" "..." 11
        run_step "Configs" bash scripts/common/replace_variables.sh
    fi

    # 3) All the services at once; the bar moves each time one of them finishes
    if [ "$MODE" != "apply_users" ]; then
        bash ./services/deprecated/remove_deprecated.sh
        add_task "System settings" runsh run.sh scripts/common
        add_task "Firewall" install_run services/firewall
        add_task "Rpxy L4 (traffic splitting)" install_run services/rust-rpxy-l4
        add_task "Haproxy" install_run services/haproxy
        add_task "Personal SpeedTest" install_run services/speedtest "$(hconfig "speed_test")"
        add_task "DNS Proxy" install_run services/dns_proxy "$(hconfig "dnstt_enable")"
        # telemt serves MTProxy FakeTLS (telegram_enable) and the Telegram web proxy (telegram_webproxy_enable)
        telegram_on=false
        [ "$(hconfig telegram_enable)" = "true" ] || [ "$(hconfig telegram_webproxy_enable)" = "true" ] && telegram_on=true
        add_task "Telegram Proxy" install_run services/telegram "$telegram_on"
        # Deprecated: hiddify-core serves SS FakeTLS with its own simple-obfs server; this only removes obfs-server
        add_task "FakeTLS Proxy" install_run services/ssfaketls false
        # Off until WARP is enabled and an admin has accepted Cloudflare's terms (otherwise register -a would accept them unseen).
        warp_on=false
        warp_in_use && warp_on=true
        add_task "Warp" install_run services/warp "$warp_on"
        add_task "Xray" install_run services/xray 1
    fi
    add_task "Wireguard" install_run services/wireguard "$(hconfig "wireguard_enable")"
    if [ "$core_installed" == "true" ]; then
        # installed above, before the configs were rendered: only run it now
        add_task "Hiddify Core" DO_NOT_INSTALL=true install_run services/hiddify-core
    else
        add_task "Hiddify Core" install_run services/hiddify-core
    fi
    add_task "Clash Meta" install_run services/clash
    run_parallel 11 98 "${PROGRESS_ACTION}"
    if [ "$MODE" != "apply_users" ] && [ "$DO_NOT_RUN" != "true" ]; then
        wait_for_certificates
    fi

    update_progress "${PROGRESS_ACTION}" "Almost Finished" 98
    echo "---------------------Finished!------------------------"
    remove_lock $NAME
    update_progress "${PROGRESS_ACTION}" "Done" 100
    # Restart the panel only when its code was (re)installed (install / update). Applying configs or users does not
    # change the panel: it reads the new settings from the database (the caches are cleared when they change).
    if [ "$DO_NOT_INSTALL" != "true" ]; then
        restart_hiddify_panel restart
    else
        restart_hiddify_panel start
    fi
    if [ ${#FAILED_STEPS[@]} -gt 0 ]; then
        error "Finished with errors in: $(IFS=,; echo "${FAILED_STEPS[*]}") (see the log above)"
        return 1
    fi
}

function clean_files() {
    rm -rf data/log/xray*
    # leftover jinja output from the old data/services layout
    rm -rf /opt/hiddify-manager/data/services/xray/json/*.json
    rm -rf /opt/hiddify-manager/data/services/hiddify-core/json/*.json
    rm -rf /opt/hiddify-manager/data/services/haproxy/*.cfg
    find /opt/hiddify-manager/services/xray/configs /opt/hiddify-manager/services/hiddify-core/configs \
        -type f -name '*.json' ! -name '*.j2' -delete 2>/dev/null || true
    # leftover in-tree files (not the generated/ symlinks)
    rm -f /opt/hiddify-manager/services/rust-rpxy-l4/config.toml
    find ./ -type f -name "*.template" -exec rm -f {} \;
}

function cleanup() {
    error "Script interrupted. Exiting..."
    # disable_ansii_modes
    remove_lock $NAME
    exit 9
}

# Trap the Ctrl+C signal and call the cleanup function
trap cleanup SIGINT

function set_config_from_hpanel() {
    reload_all_configs >/dev/null
    if [[ $? != 0 ]]; then
        error "Exception in Hiddify Panel. Please send the log to hiddify@gmail.com"
        exit 4
    fi
    
    export SERVER_IP=$(curl --connect-timeout 1 -s https://v4.ident.me/)
    # No probe when the kernel has IPv6 off: it cannot succeed.
    export SERVER_IPv6=
    if [ -d /proc/sys/net/ipv6 ] && [ "$(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null)" != 1 ]; then
        SERVER_IPv6=$(curl --connect-timeout 1 -s https://v6.ident.me/)
    fi
}

# Install and run a service; returns non-zero when its install.sh or run.sh failed (run_parallel reports it).
function install_run() {
    echo "======================$1====================================={"
    local start_time=$(date +%s) rc=0

    if [ "$DO_NOT_INSTALL" != "true" ];then
        if [ "$DOCKER_MODE" == "true" ]; then
            # Docker installs at image build, before the settings exist: install every service; the container start
            # enables or disables each one.
            runsh install.sh "$1" || rc=$?
        else
            runsh install.sh "$@" || rc=$?
        fi
        if [ "$MODE" != "apply_users" ] && [ "$DOCKER_MODE" != "true"  ]; then
            systemctl daemon-reload
        fi
    fi
    if [ "$DO_NOT_RUN" != "true" ];then
        runsh run.sh "$@" || rc=$?
    fi

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))
    [ "$rc" != 0 ] && error "$1 failed (exit code $rc)"
    echo "}========================$1 (took ${duration}s)=============================="
    return $rc
}

# Run a service's install.sh / run.sh (disable.sh when its setting is off); its exit code is returned.
function runsh() {
    local command=$1 rc=0
    if [[ $3 == "false" || $3 == "0" ]]; then
        command=disable.sh
    fi
    pushd "$2" >>/dev/null || return 1
    if [[ -f $command ]]; then
        echo "===$command $2"
        bash "$command" || rc=$?
    fi
    popd >>/dev/null
    return $rc
}

if [[ " $@ " == *" --no-gui "* ]]; then
    set -- "${@/--no-gui/}"
    export MODE="$1"
    set_lock $NAME
    if [[ " $@ " == *" --no-log "* ]]; then
        set -- "${@/--no-log/}"
        main
        error_code=$?
    else
        main |& tee $LOG_FILE
        error_code=${PIPESTATUS[0]} # main's, not tee's
    fi
    remove_lock $NAME
else
    show_progress_window --subtitle $(get_installed_config_version) --log $LOG_FILE /opt/hiddify-manager/scripts/install.sh $@ --no-gui --no-log
    error_code=$?
    if [[ $error_code != "0" ]]; then
        # echo less -r -P"Installation Failed! Press q to exit" +G "$log_file"
        msg_with_hiddify "Installation Failed! $error_code"
    else
        msg_with_hiddify "The installation has successfully completed."
        check_hiddify_panel $@ |& tee -a $LOG_FILE
    fi
fi

exit $error_code
