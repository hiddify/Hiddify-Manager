#!/bin/bash
cd /opt/hiddify-manager
source /opt/hiddify-manager/scripts/common/utils.sh

# Create necessary directories and define constants

NAME="update"
LOG_FILE="$(log_file $NAME)"

# Install may replace this file while we are still reading it. Re-exec from a private copy so the
# running bash keeps a stable script (avoids "syntax error near unexpected token fi" after Finished!).
if [[ -z "${HIDDIFY_UPDATE_COPIED:-}" && -f "$0" && "$0" == */scripts/update.sh ]]; then
    _upd_tmp=$(mktemp /tmp/hiddify-update.XXXXXX) || exit 1
    cp -a "$0" "$_upd_tmp"
    chmod 700 "$_upd_tmp"
    export HIDDIFY_UPDATE_COPIED=1
    exec bash "$_upd_tmp" "$@"
fi

function cleanup() {
    error "Script interrupted. Exiting..."
    # disable_ansii_modes
    #    reset
    remove_lock $NAME
    exit 1
}

trap cleanup SIGINT

function main() {
    if is_dev_checkout; then
        warning "$HIDDIFY_DIR is a git checkout (development): not overwriting it with a download."
        warning "Update it with: cd $HIDDIFY_DIR && git pull --recurse-submodules && make build"
        return 0
    fi
    update_progress "Hiddify Updater" "Checking for update" 1
    echo "Checking for update..."
    local force=false
    local manager_update=0
    local panel_update=0

    if [[ -n "$1" ]]; then
        local package_mode=$1
        force=true
    else
        local package_mode=$(get_package_mode)
    fi
    local current_config_version=$(get_installed_config_version)
    local current_panel_version=$(get_installed_panel_version)

    # if [[ $package_mode == "release" ]] && [[ $current_config_version == *"dev"* || ! $current_panel_version == 10* || ! $current_panel_version == 9* ]]; then
    #     bash common/downgrade.sh
    #     return 0
    # fi

    rm -rf sniproxy caddy
    update_progress "Hiddify Updater" "Creating a backup" 5
    echo "Creating a backup ..."
    ./services/panel/backup.sh

    case "$package_mode" in
    dev|develop)
        # Use the latest commit from GitHub
        latest_panel=$(get_commit_version Hiddify-Panel)
        latest_manager=$(get_commit_version hiddify-manager)
        update_script="https://raw.githubusercontent.com/hiddify/Hiddify-Manager/refs/heads/dev/scripts/common/download.sh"
        ;;
    beta)
        latest_panel=$(get_pre_release_version hiddify-panel)
        latest_manager=$(get_pre_release_version hiddify-manager)
        update_script="https://raw.githubusercontent.com/hiddify/Hiddify-Manager/refs/heads/beta/scripts/common/download.sh"
        ;;
    release)
        latest_panel=$(get_release_version hiddify-panel)
        latest_manager=$(get_release_version hiddify-manager)
        update_script="https://raw.githubusercontent.com/hiddify/Hiddify-Manager/refs/heads/main/scripts/common/download.sh"
        ;;
    *)
        update_script="https://raw.githubusercontent.com/hiddify/Hiddify-Manager/refs/heads/main/scripts/common/download.sh"
        ;;
    esac

    [[ "$latest_panel" != "$current_panel_version" ]] && panel_update=1
    [[ "$latest_manager" != "$current_config_version" ]] && manager_update=1
    echo "$package_mode Latest panel version: $latest_panel Installed: $current_panel_version Lastest manager version: $latest_manager Installed: $current_config_version"
    if [[ "$force" == "true" || $panel_update == 1 || $manager_update == 1 ]]; then
        # The running panel stays the old code until install.sh restarts it at the end: install.sh must read the configs
        # and dump them with the CLI (the new code), not through the panel's HTTP API (reload_all_configs, dump_server_configs).
        export HIDDIFY_NO_HTTP_API=true
        # Downloaded first: a failed download must not run an empty script (that "succeeds")
        local updater
        if updater=$(curl -fsSL "$update_script") && [ -n "$updater" ]; then
            bash <(printf '%s\n' "$updater") "$package_mode" "$force" "--no-gui" "--no-log"
            update_code=$?
        else
            error "Could not download the updater from $update_script"
            update_code=1
        fi
    else
        echo "Nothing to update"
        update_code=0
    fi
    remove_lock $NAME
    if [[ $update_code != 0 ]]; then
        error "The update failed (code $update_code): see the errors above"
        return $update_code
    fi
    echo "---------------------Finished!------------------------"

}
if [[ "$HIDDIFY_DISABLE_UPDATE" == "1" || "$HIDDIFY_DISABLE_UPDATE" == "true" ]];then
    error "Updating is disabled because env variable HIDDIFY_DISABLE_UPDATE == $HIDDIFY_DISABLE_UPDATE"
    exit 9
elif [[ " $@ " == *" --no-gui "* ]]; then
    set -- "${@/--no-gui/}"
    set_lock $NAME
    if [[ " $@ " == *" --no-log "* ]]; then
        set -- "${@/--no-log/}"
        main "$@"
        error_code=$?
    else
        main "$@" |& tee $LOG_FILE
        error_code=${PIPESTATUS[0]} # main's, not tee's
    fi
    remove_lock $NAME
else
    show_progress_window --subtitle "Updater" --log $LOG_FILE /opt/hiddify-manager/scripts/update.sh $@ --no-gui --no-log
    error_code=$?
    if [[ $error_code != "0" ]]; then
        # echo less -r -P"Installation Failed! Press q to exit" +G "$log_file"
        msg_with_hiddify "Installation Failed! code=$error_code"
    else
        msg_with_hiddify "The update has successfully completed."
        check_hiddify_panel $@ |& tee -a $LOG_FILE
    fi
fi
exit $error_code
