#!/bin/bash
cd $(dirname -- "$0")
source ./utils.sh
if [ "$(id -u)" -ne 0 ]; then
    echo 'This script must be run by root' >&2
    exit 1
fi


checkOS






export DEBIAN_FRONTEND=noninteractive
NAME="installer"
LOG_FILE="$(log_file $NAME)"
export USE_VENV=true

# Never with data/ in it: that is the server's database, keys, certificates and backups (a tree whose scripts/ went
# missing, e.g. an interrupted update, must be repaired by the download below, not wiped).
if [ ! -f /opt/hiddify-manager/common/install.sh ] && [ ! -f /opt/hiddify-manager/scripts/install.sh ] && [ ! -e /opt/hiddify-manager/data ]; then
    rm -rf /opt/hiddify-manager
fi



if [ ! -d "/opt/hiddify-manager/" ] && [ -d "/opt/hiddify-config/" ]; then
    mv /opt/hiddify-config /opt/hiddify-manager
    ln -s /opt/hiddify-manager /opt/hiddify-config
fi
if [ ! -d "/opt/hiddify-manager/" ] && [ -d "/opt/hiddify-server/" ]; then
    mv /opt/hiddify-server /opt/hiddify-manager
    ln -s /opt/hiddify-manager /opt/hiddify-server
fi

function install_panel() {
    local force=${2:-true}
    local package_mode=${1:-release}
    if [ "$package_mode" == "false" ]; then
        package_mode="release"
    fi
    local update=0
    local panel_update=0
    update_progress "Upgrading..." "Upgrading Linux Packages for extra security..." 5
    apt-get update
    #apt upgrade -y
    # apt -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" --only-upgrade upgrade
    # apt dist-upgrade -y
    
    if ! is_installed hiddifypanel; then
        hiddify_bashrc_install_menu
    fi

    


    install_package curl clang libev-dev libevdev2 default-libmysqlclient-dev build-essential git ca-certificates pkg-config   jq wireguard  pkg-config #needed for installing uv and hiddifypanel

    update_panel "$package_mode" "$force"
    panel_update=$?
    # We downgrade the marshmallow because of api_flask is not supporting v4
    #/opt/hiddify-manager/.venv/bin/pip install "marshmallow<=3.26.1"
    
    if [[ $panel_update == 2 ]]; then
        # The panel package did not install: the configs are not updated (or installed) on top of a broken panel
        config_update=1
    else
        update_config "$package_mode" "$force"
        config_update=$?
    fi
    post_update_tasks  "$panel_update" "$config_update" "$package_mode"
    
    if is_installed hiddifypanel && [[ -z "$package_mode" || ($package_mode == "develop" || $package_mode == "beta" || $package_mode == "release") ]]; then
        hiddify-panel-cli set-setting -k package_mode -v $1
    fi
    # A failed panel or config update (or its install) is a failed run: the menu, the panel and the caller see it
    [[ $panel_update != 2 && $config_update != 2 ]]
}

# 0: updated, 1: nothing to update, 2: the update failed
function update_panel() {
    update_progress "Checking for Update..." "Hiddify Panel" 5
    local package_mode=$1
    local force=$2
    local current_panel_version=$(get_installed_panel_version)
    # Your existing logic for checking and updating the panel version based on the package mode
    # Set panel_update to 1 if an update is performed
    
    case "$package_mode" in
        docker)
            activate_python_venv
            # install_python310
            # uv pip install -U --no-deps --force-reinstall hiddify-panel/src
            # The Dockerfile's panel-ui stage provides the built UI; the image has no Node.js.
            if [ ! -f /opt/hiddify-manager/services/panel/src/hiddifypanel/static/admin-v2/index.html ]; then
                error "Admin UI bundle missing: build the image with the Dockerfile (panel-ui stage)"
                exit 1
            fi
            # the image build stops here at once, as for the missing UIs above
            uv pip install /opt/hiddify-manager/services/panel/src || { error "Could not install the panel package"; exit 1; }
            # pip install -U hiddifypanel
        ;;
        v*)
            update_progress "Updating..." "Hiddify Panel from $current_panel_version to $latest" 10
            panel_path=$(hiddifypanel_path)
            disable_panel_services
            if [ ! -z "$USE_VENV" ]; then
                activate_python_venv
                if [ "$USE_VENV" == "310" ];then
                    install_python310
                    install_panel_from_git "${package_mode}" pip || return 2 # failed (1 means nothing to update)
                else
                    install_panel_from_git "${package_mode}" "uv pip" || return 2 # failed (1 means nothing to update)
                fi
            else 
               install_python310
               install_panel_from_git "${package_mode}" pip3 || return 2 # failed (1 means nothing to update)
            fi
            update_progress "Updated..." "Hiddify Panel to ${package_mode}" 50
            return 0
        ;;
        develop|dev)
            # Use the latest commit from GitHub
            latest=$(get_commit_version Hiddify-Panel)
            activate_python_venv
            echo "DEVELOP: hiddify panel version current=$current_panel_version latest=$latest"
            if [[ "$current_panel_version" != "$latest" ]]; then
                echo "A newer develop panel is available. Updating..."
            fi
            if [[ $force == "true" || "$latest" != "$current_panel_version" ]]; then
                update_progress "Updating..." "Hiddify Panel from $current_panel_version to $latest" 10
                
                disable_panel_services
                
                install_panel_from_git "" "uv pip" || return 2 # failed (1 means nothing to update)
                panel_path=$(hiddifypanel_path)
                if [ -n "$latest" ]; then
                    echo "setting $latest in $panel_path/VERSION"
                    echo $latest > $panel_path/VERSION
                    sed -i "s/__version__='[^']*'/__version__='$latest'/" $panel_path/VERSION.py
                else
                    warning "Could not read the latest panel commit from GitHub: VERSION left as it is"
                fi
                update_progress "Updated..." "Hiddify Panel to $latest" 50
                return 0
            fi
        ;;
        beta)
            activate_python_venv
            latest=$(get_pre_release_version hiddify-panel)
            echo "BETA: hiddify panel version current=$current_panel_version latest=$latest"
            if [[ "$current_panel_version" != "$latest" ]]; then
                echo "A newer beta panel is available. Updating..."
            fi
            if [[ $force == "true" || "$current_panel_version" != "$latest" ]]; then
                update_progress "Updating..." "Hiddify Panel from $current_panel_version to $latest" 10
                # pip install -U --pre hiddifypanel==$latest
                disable_panel_services
                uv pip install -U --pre hiddifypanel || { error "Could not install the panel package"; return 2; }
                update_progress "Updated..." "Hiddify Panel to $latest" 50
                return 0
            fi
        ;;
        release) 
            #TODO release should change to 3.13
            #install_python310
            activate_python_venv
            # error "you can not install release version 8 using this script"
            # exit 1
            latest=$(get_release_version hiddify-panel)
            echo "RELEASE: hiddify panel version current=$current_panel_version latest=$latest"
            if [[ "$current_panel_version" != "$latest" ]]; then
                echo "A newer release panel is available. Updating..."
            fi
            if [[ $force == "true" || "$current_panel_version" != "$latest" ]]; then
                update_progress "Updating..." "Hiddify Panel from $current_panel_version to $latest" 10
                # pip3 install -U hiddifypanel==$latest
                disable_panel_services
                uv pip install -U wheel hiddifypanel || { error "Could not install the panel package"; return 2; }
                update_progress "Updated..." "Hiddify Panel to $latest" 50
                return 0
            fi
        ;;
        *)
            echo "Unknown package mode: $package_mode"
            exit 1
        ;;
    esac
    
    return 1
}

# 0: updated, 1: nothing to update, 2: the update (or its install) failed
function update_config() {
    update_progress "Checking for Update..." "Hiddify Config" 55
    local package_mode=$1
    local force=$2
    local current_config_version=$(get_installed_config_version)
    
    case "$package_mode" in
        docker)
            echo "installing in docker mode"
            # (the image build: its steps' errors stay warnings, as before)
            DO_NOT_RUN=true bash /opt/hiddify-manager/scripts/install.sh docker --no-gui --no-log
            echo "installing in docker mode finishs"
        ;;
        v*)
            update_progress "Updating..." "Hiddify Config from $current_config_version to $latest" 60
            export HIDDIFY_DISABLE_UPDATE=true
            #update_from_github "hiddify-manager.tar.gz" "https://github.com/hiddify/Hiddify-Manager/archive/refs/tags/${package_mode}.tar.gz" $latest
            update_from_github "hiddify-manager.zip" "https://github.com/hiddify/Hiddify-Manager/releases/download/${package_mode}/hiddify-manager.zip" $latest
            local update_code=$?
            [[ $update_code == 0 ]] || return 2 # failed (1 means nothing to update)
            update_progress "Updated..." "Hiddify Config to $latest" 100
            return 0
        ;;
        develop|dev)
            local latest=$(get_commit_version hiddify-manager)
            # GitHub not readable: keep the installed version rather than writing an empty VERSION
            [ -n "$latest" ] || latest="$current_config_version"
            echo "DEVELOP: Current Config Version=$current_config_version -- Latest=$latest"
            if [[ "$force" == "true" || "$latest" != "$current_config_version" ]]; then
                update_progress "Updating..." "Hiddify Config from $current_config_version to $latest" 60
                update_from_github "hiddify-manager.tar.gz" "https://github.com/hiddify/hiddify-manager/archive/refs/heads/dev.tar.gz" $latest
                local update_code=$?
                [[ $update_code == 0 ]] || return 2 # failed (1 means nothing to update)
                update_progress "Updated..." "Hiddify Config to $latest" 100
                return 0
            fi
        ;;
        beta)
            local latest=$(get_pre_release_version hiddify-manager)
            echo "BETA: Current Config Version=$current_config_version -- Latest=$latest"
            if [[ "$force" == "true" || "$latest" != "$current_config_version" ]]; then
                update_progress "Updating..." "Hiddify Config from $current_config_version to $latest" 60
                update_from_github "hiddify-manager.zip" "https://github.com/hiddify/hiddify-manager/releases/download/v$latest/hiddify-manager.zip"
                local update_code=$?
                [[ $update_code == 0 ]] || return 2 # failed (1 means nothing to update)
                update_progress "Updated..." "Hiddify Config to $latest" 100
                return 0
            fi
        ;;
        release)
            # error "you can not install release version 8 using this script"
            # exit 1
            local latest=$(get_release_version hiddify-manager)
            echo "RELEASE: Current Config Version=$current_config_version -- Latest=$latest"
            if [[ "$force" == "true" || "$latest" != "$current_config_version" ]]; then
                update_progress "Updating..." "Hiddify Config from $current_config_version to $latest" 60
                update_from_github "hiddify-manager.zip" "https://github.com/hiddify/hiddify-manager/releases/latest/download/hiddify-manager.zip"
                local update_code=$?
                [[ $update_code == 0 ]] || return 2 # failed (1 means nothing to update)
                update_progress "Updated..." "Hiddify Config to $latest" 100
                return 0
            fi

        ;;
        *)
            echo "Unknown package mode: $package_mode"
            exit 1
        ;;
    esac
    
    return 1
}

function post_update_tasks() {
    local panel_update=$1
    local config_update=$2
    local package_mode=$3
    
    if [[ $panel_update == 2 ]]; then
        error "The panel update failed: see the errors above"
    fi
    if [[ $config_update == 2 ]]; then
        error "The config update failed: see the errors above (the panel keeps running)"
    elif [[ $config_update != 0 && $panel_update != 2 ]]; then
        echo "---------------------Finished!------------------------"
    fi
    remove_lock $NAME

    if [ "$package_mode" != "docker" ];then
      # The new panel without the new configs (none, or their update failed): apply makes them with the new panel
      if [[ $panel_update == 0 && $config_update != 0 ]]; then
          hiddify apply || bash /opt/hiddify-manager/scripts/apply_configs.sh --no-gui --no-log
      elif [[ $panel_update == 0 ]]; then
          restart_hiddify_panel restart
      else
          restart_hiddify_panel start
      fi
      if [ "$CREATE_EASYSETUP_LINK" == "true" ];then
          hiddify-panel-cli set-setting --key create_easysetup_link --val True
      fi

      case "$package_mode" in
          release|beta)
              hiddify-panel-cli set-setting --key package_mode --val $package_mode
          ;;
          dev|develop)
              hiddify-panel-cli set-setting --key package_mode --val develop
          ;;
      esac
    fi
}

function update_from_github() {
    if [ -e /opt/hiddify-manager/.git ]; then
        echo "/opt/hiddify-manager is a git checkout (development): not overwriting it. Use git pull --recurse-submodules && make build"
        return 0
    fi
    local file_name=$1
    local url=$2
    local override_version=$3
    
    local file_type=${file_name##*.}
    mkdir -p /opt/hiddify-manager
    cd /opt/hiddify-manager || return 1

    # Downloaded and unpacked aside first: a 404 / captive page / cut connection never touches the installed tree, and
    # VERSION is only written once the new files are in place (else update.sh would think it is already updated).
    local work
    work=$(mktemp -d) || return 1
    if ! curl_nat64 -fsSL --retry 2 --connect-timeout 20 -o "$work/$file_name" "$url"; then
        echo "ERROR: could not download $url" >&2
        rm -rf "$work"
        return 1
    fi
    mkdir -p "$work/tree"
    case "$file_type" in
    zip)
        install_package unzip
        unzip -tq "$work/$file_name" >/dev/null && unzip -q -o "$work/$file_name" -d "$work/tree"
        ;;
    gz)
        gzip -t "$work/$file_name" && tar xzf "$work/$file_name" --strip-components=1 -C "$work/tree"
        ;;
    *)
        echo "Unsupported file type: $file_type" >&2
        false
        ;;
    esac
    if [ $? -ne 0 ] || [ -z "$(ls -A "$work/tree")" ]; then
        echo "ERROR: the downloaded $file_name is not a valid archive; nothing was changed" >&2
        rm -rf "$work"
        return 1
    fi
    # rsync writes each file to a temp name then renames. Plain `cp -a` truncates in place, so a
    # still-running update.sh (same inode) reads shifted bytes and dies with
    # "syntax error near unexpected token fi" right after "Finished!".
    install_package rsync
    rsync -a "$work/tree/" /opt/hiddify-manager/ || {
        rm -rf "$work"
        return 1
    }
    rm -rf "$work"
    if [[ -n "$override_version" ]]; then
        echo "$override_version" >VERSION
    fi

    # v12 and older tags keep install.sh in the repository root.
    local install_script=scripts/install.sh
    [ -f "$install_script" ] || install_script=install.sh
    bash "$install_script" --no-gui --no-log
    local install_code=$?
    if [[ $install_code != 0 ]]; then
        echo "ERROR: $install_script exited with code $install_code (config files were updated but not applied)" >&2
    fi
    return $install_code
}

function custom_version_installer(){
    #TAGS=$(curl -s "https://api.github.com/repos/hiddify/hiddify-manager/tags?per_page=1000" | jq -r '.[].name')
    TAGS=$(curl -s "https://pypi.org/pypi/hiddifypanel/json" | jq -r '.releases | keys[]'|sort -V -r)
    version_gt() {
        [ "$(printf '%s\n' "$@" | sort -V | head -n 1)" != "$1" ]
    }
    FILTERED_TAGS=("release" "" "beta" "" "dev" "")
    for tag in $TAGS; do
        if [[ ! $tag =~ dev ]] && version_gt "$tag" "10.0.0"; then
            FILTERED_TAGS+=("v$tag" "")
        fi
    done
    TAG_LIST=$(printf "%s " "${FILTERED_TAGS[@]}")
    SELECTED_TAG=$(whiptail --title "Custom version Installer" --menu "Choose a version! Note: Downgrade is not supported!" 20 70 12 "${FILTERED_TAGS[@]}" 3>&1 1>&2 2>&3)
    if [ $? -eq 0 ]; then
        echo "You selected: $SELECTED_TAG"
        $0 $SELECTED_TAG
    else
        echo "No tag selected."
        exit 1
    fi
}

if [[ " $@ " == *" custom "* ]];then
    custom_version_installer
    exit $?
fi


export USE_VENV=313
if [[ " $@ " == *" dev "* || " $@ " == *" docker "* || " $@ " == *" develop "* || " $@ " == *" beta "* ]];then
    export USE_VENV=313
fi

# Run the main function and log the output
if [[ " $@ " == *" --no-gui "* || "$(get_installed_panel_version) " == "8."* || "$NO_UI" == "true" ]]; then
    set -- "${@/--no-gui/}"
    set_lock $NAME
    if [[ " $@ " == *" --no-log "* ]]; then
        set -- "${@/--no-log/}"
        install_panel "$@"
        error_code=$?
    else
        install_panel "$@" |& tee $LOG_FILE
        error_code="${PIPESTATUS[0]}"
    fi
    
    remove_lock $NAME
else
    
    show_progress_window --subtitle "Installer" --log $LOG_FILE $0 $@ --no-gui --no-log
    
    error_code=$?
    if [[ $error_code != "0" ]]; then
        # echo less -r -P"Installation Failed! Press q to exit" +G "$log_file"
        msg_with_hiddify "Installation Failed! code=$error_code"
    else
        msg_with_hiddify "The installation has successfully completed."
        check_hiddify_panel $@ |& tee -a $LOG_FILE
        read -p "Press any key to go  to menu" -n 1 key
    fi
    if [ -f /opt/hiddify-manager/scripts/hiddify ]; then
        bash /opt/hiddify-manager/scripts/hiddify
    else
        # v12 and older layout
        bash /opt/hiddify-manager/menu.sh
    fi
fi
exit $error_code
