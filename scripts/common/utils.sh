export HIDDIFY_DIR="/opt/hiddify-manager"
export HIDDIFY_SCRIPTS="$HIDDIFY_DIR/scripts"
export HIDDIFY_SERVICES="$HIDDIFY_DIR/services"
export HIDDIFY_DATA="$HIDDIFY_DIR/data"
export HIDDIFY_GENERATED="$HIDDIFY_DIR/generated"
# Locks are runtime state: tmpfs (/run), never in data/ (backups, restores, a copied server)
export HIDDIFY_LOCKS="/run/hiddify/locks"
# Single source of truth for the panel's durable config — must match the default
# baked into hiddifypanel/__init__.py and base.py.
export HIDDIFY_PANEL_CFG_PATH="$HIDDIFY_DATA/hiddify-panel/app.cfg"
export venv_path="/opt/hiddify-manager/.venv313"

# ---------------------------------------------------------------------------------
# External database: the panel normally uses the locally installed MariaDB and
# Redis, but it can point at a remote instance instead by defining the
# connection URIs (docker: docker.env; bare-metal: export in the shell that
# runs install.sh / updates):
#
#     SQLALCHEMY_DATABASE_URI="mysql+mysqldb://user:pass@db-host:3306/hiddifypanel?charset=utf8mb4"
#     REDIS_URI_MAIN="redis://:pass@redis-host:6379/0"
#
# services/panel/run.sh persists both URIs in app.cfg together with a
# HIDDIFY_EXTERNAL_* marker, so later installs/updates remember "external"
# even when the env vars are no longer set. Marker names must not start with
# "SQLALCHEMY_DATABASE_URI" / "REDIS_URI": run.sh deletes the config lines by
# those prefixes when it rewrites its config.
# See docs/EXTERNAL_DATABASE.md.
# ---------------------------------------------------------------------------------

# True when the panel is configured to use an external MySQL/MariaDB server
# (URI in the environment right now, or persisted by a previous run).
function is_panel_db_external() {
    [ -n "${SQLALCHEMY_DATABASE_URI:-}" ] && return 0
    [ -f "$HIDDIFY_PANEL_CFG_PATH" ] && grep -q '^HIDDIFY_EXTERNAL_DB=True' "$HIDDIFY_PANEL_CFG_PATH" && return 0
    return 1
}

# True when the panel is configured to use an external Redis server.
function is_panel_redis_external() {
    [ -n "${REDIS_URI_MAIN:-}" ] && return 0
    [ -f "$HIDDIFY_PANEL_CFG_PATH" ] && grep -q '^HIDDIFY_EXTERNAL_REDIS=True' "$HIDDIFY_PANEL_CFG_PATH" && return 0
    return 1
}

# Backups are full database dumps (secrets, user ids): owned by the panel user, not world-readable.
# hiddify-panel-cli backup runs as hiddify-panel, so a root-owned dir (e.g. left by a panel run
# as root) makes every backup fail with "Permission denied".
function ensure_panel_backup_dir() {
    local dir="$HIDDIFY_DATA/backup"
    mkdir -p "$dir"
    if id -u hiddify-panel >/dev/null 2>&1; then
        chown -R hiddify-panel:hiddify-panel "$dir"
    fi
    chmod 750 "$dir"
    find "$dir" -type f -exec chmod 640 {} + 2>/dev/null || true
}

function ensure_service_group() {
    groupadd -f hiddify-common
    local user
    for user in root hiddify-panel dns_proxy hiddify-cli tgproxy; do
        id -u "$user" >/dev/null 2>&1 && usermod -aG hiddify-common "$user"
    done
}

# generated/ is owned by hiddify-panel and group hiddify-common.
# Directories stay searchable (setgid 2770). Config files are 660 so the panel
# can rewrite them and every service account in the group can read them.
function ensure_generated_permissions() {
    ensure_service_group
    mkdir -p "$HIDDIFY_GENERATED/client" "$HIDDIFY_GENERATED/include"
    chown -R $USER:hiddify-common "$HIDDIFY_GENERATED"
    find "$HIDDIFY_GENERATED" -type d -exec chmod 2770 {} \;
    find "$HIDDIFY_GENERATED" -type f -exec chmod 660 {} \;
}

# data/cert: the certificates HAProxy serves. The panel writes them from its database (hiddifypanel/acme/store.py):
# owned by hiddify-panel, group hiddify-common (setgid, so new files get it), files 640.
function ensure_cert_dir() {
    local dir="$HIDDIFY_DATA/cert"
    mkdir -p "$dir"
    ensure_service_group
    # _default/: the certificate for clients without SNI (HAProxy's default-crt); HAProxy does not start without it
    bash /opt/hiddify-manager/services/haproxy/ensure_default_cert.sh
    if id -u hiddify-panel >/dev/null 2>&1; then
        chown -R hiddify-panel:hiddify-common "$dir"
    fi
    chmod 2750 "$dir" "$dir/_default" 2>/dev/null
    find "$dir" -type f -exec chmod 640 {} + 2>/dev/null || true
}

# Logs were in data/log/system (before v14): move them up to data/log. A running service keeps writing to its moved file
# (same file system) until its unit, now pointing to data/log, is restarted.
function migrate_log_dir() {
    local old="$HIDDIFY_DATA/log/system"
    [ -d "$old" ] && [ ! -L "$old" ] || return 0
    local entry
    for entry in "$old"/* "$old"/.[!.]*; do
        [ -e "$entry" ] || continue
        # mv keeps the inode: writers holding it open go on writing to it at its new place
        [ -e "$HIDDIFY_DATA/log/${entry##*/}" ] || mv "$entry" "$HIDDIFY_DATA/log/"
    done
    rm -rf "$old"
}

function ensure_hiddify_data_dirs() {
    # Shared permanent paths only. Each service creates its own data dirs.
    mkdir -p \
        "$HIDDIFY_DATA/log" \
        "$HIDDIFY_GENERATED/client" \
        "$HIDDIFY_GENERATED/include"
    migrate_log_dir
    ensure_panel_backup_dir
    ensure_cert_dir
    ensure_generated_permissions
}

# The startup menu is one line in bashrc. Turning it off comments that line
# (`# hiddify`). Installation must leave the comment in place and not append
# `hiddify` again.

function hiddify_bashrc_menu_disabled() {
    local bashrc="${1:-$HOME/.bashrc}"
    [ -f "$bashrc" ] && grep -qE '^[[:space:]]*#[[:space:]]*hiddify[[:space:]]*$' "$bashrc"
}

function hiddify_bashrc_strip_legacy_menu() {
    local bashrc="${1:-$HOME/.bashrc}"
    [ -f "$bashrc" ] || return 0
    sed -i \
        -e 's|/opt/hiddify-config/menu.sh||g' \
        -e 's|/opt/hiddify-server/menu.sh||g' \
        -e 's|/opt/hiddify-manager/menu.sh||g' \
        -e 's|/opt/hiddify-manager/scripts/menu.sh||g' \
        -e 's|cd /opt/hiddify-manager/||g' \
        "$bashrc"
}

function hiddify_bashrc_disable_menu() {
    local bashrc="${1:-$HOME/.bashrc}"
    touch "$bashrc"
    hiddify_bashrc_strip_legacy_menu "$bashrc"
    if grep -qE '^[[:space:]]*hiddify[[:space:]]*$' "$bashrc"; then
        sed -i -E 's/^[[:space:]]*hiddify[[:space:]]*$/# hiddify/' "$bashrc"
    elif ! hiddify_bashrc_menu_disabled "$bashrc"; then
        echo "# hiddify" >>"$bashrc"
    fi
}

function hiddify_bashrc_enable_menu() {
    local bashrc="${1:-$HOME/.bashrc}"
    touch "$bashrc"
    hiddify_bashrc_strip_legacy_menu "$bashrc"
    if hiddify_bashrc_menu_disabled "$bashrc"; then
        sed -i -E 's/^[[:space:]]*#[[:space:]]*hiddify[[:space:]]*$/hiddify/' "$bashrc"
    fi
    if ! grep -qE '^[[:space:]]*hiddify[[:space:]]*$' "$bashrc"; then
        echo "hiddify" >>"$bashrc"
    fi
}

# Append the startup line only when the user has not commented it out.
function hiddify_bashrc_install_menu() {
    local bashrc="${1:-$HOME/.bashrc}"
    touch "$bashrc"
    hiddify_bashrc_strip_legacy_menu "$bashrc"
    if hiddify_bashrc_menu_disabled "$bashrc"; then
        return 0
    fi
    if ! grep -qE '^[[:space:]]*hiddify[[:space:]]*$' "$bashrc"; then
        echo "hiddify" >>"$bashrc"
    fi
}

# Usage: hiddify_random_password [length]  (default 49)
function hiddify_random_password() {
    local len="${1:-49}"
    < /dev/urandom tr -dc 'a-zA-Z0-9' | head -c "$len"
    echo
}

# The version of a dev install: the date of the newest commit of a branch, as MM-DDTHH:MM (UTC). The branch is dev by
# default: what dev/develop installs (the panel is cloned from its default branch dev, the manager from refs/heads/dev).
# GitHub's commits page changes its JSON (the commits moved under .payload.commitsRefRoute), and a path that no longer
# exists gave "null" and an empty VERSION. So try that page, its Atom feed and the API in turn, and only take a date.
function get_commit_version() {
    local repo="$1" branch="${2:-dev}" date="" page
    page=$(curl_nat64 -sL -m 20 -H "Accept: application/json" "https://github.com/hiddify/$repo/commits/$branch.atom")
    date=$(echo "$page" | jq -r '(.payload.commitsRefRoute.commitGroups // .payload.commitGroups // [])[0].commits[0].committedDate // empty' 2>/dev/null)
    if ! [[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T ]]; then
        date=$(curl_nat64 -sL -m 20 "https://github.com/hiddify/$repo/commits/$branch.atom" | grep -m 1 -o '<updated>[^<]*</updated>' | sed -E 's#</?updated>##g')
    fi
    if ! [[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T ]]; then
        date=$(curl_nat64 -sL -m 20 "https://api.github.com/repos/hiddify/$repo/commits/$branch" | jq -r '.commit.committer.date // empty' 2>/dev/null)
    fi
    if ! [[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T ]]; then
        echo "Could not read the latest commit date of $repo ($branch) from GitHub" >&2
        return 1
    fi
    commit_version "$date"
}

# commit_version <commit date (ISO 8601)>
# The development version of a commit: MM-DDTHH:MM of its commit date. In UTC: the page gives the committer's
# offset (+03:30), the feed and the API give Z; update.sh compares this with the installed VERSION, and the panel
# shows it (write_panel_commit), so every source must give the same text for the same commit.
function commit_version() {
    local date="$1" utc
    utc=$(date -u -d "$date" +%Y-%m-%dT%H:%M 2>/dev/null) && date="$utc"
    echo "${date:5:11}"
}

# GitHub and some other hosts have no IPv6 address: on a server without IPv4 every download from them fails, and the
# install goes on without the proxy cores. curl_nat64 is curl for these hosts: on such a server (only there, and only when
# the normal way fails) it goes through a public NAT64 gateway (https://nat64.net). The gateway only passes the packets
# on: TLS is still between this server and the host, and curl checks the host's certificate as always.
NAT64_PREFIXES="${NAT64_PREFIXES:-2a01:4f8:c2c:123f:64:5 2a01:4f9:c010:3f02:64:0 2a00:1098:2c:0:0:5}"
IPV4_ONLY_HOSTS="github.com api.github.com codeload.github.com objects.githubusercontent.com release-assets.githubusercontent.com pks.haproxy.com"

function has_ipv4_route() {
    ip -4 route get 1.1.1.1 >/dev/null 2>&1
}

# nat64_addresses <prefix>: "host:443:[address]" of each of these hosts behind this gateway, one per line.
function nat64_addresses() {
    local host
    for host in $IPV4_ONLY_HOSTS; do
        # not getent: it leaves IPv4 addresses out on a machine without IPv4
        python3 -c 'import socket, sys
a = socket.inet_aton(socket.getaddrinfo(sys.argv[1], 443, socket.AF_INET, socket.SOCK_STREAM)[0][4][0])
print("%s:443:[%s:%02x%02x:%02x%02x]" % (sys.argv[1], sys.argv[2], *a))' "$host" "$1" 2>/dev/null
    done
}

function curl_nat64() {
    local code prefix line
    curl "$@"
    code=$?
    case $code in
    6 | 7 | 28) ;; # no address, no connection, timeout
    *) return $code ;;
    esac
    has_ipv4_route && return $code
    for prefix in $NAT64_PREFIXES; do
        local resolve=()
        while read -r line; do resolve+=(--resolve "$line"); done < <(nat64_addresses "$prefix")
        [ ${#resolve[@]} -gt 0 ] || return $code
        curl "${resolve[@]}" --connect-timeout 10 "$@"
        code=$?
        case $code in
        6 | 7 | 18 | 28 | 35 | 52 | 55 | 56 | 92) ;; # this gateway is down or broke the connection: the next one
        *) return $code ;;
        esac
    done
    return $code
}

# git for GitHub addresses, as curl_nat64 (needs git 2.37: Ubuntu 24.04 and later). The addresses go in a config file:
# unlike `git -c`, the submodules' own git processes read it too.
function git_nat64() {
    local code prefix config
    git "$@" && return 0
    code=$?
    has_ipv4_route && return $code
    config=$(mktemp) || return $code
    for prefix in $NAT64_PREFIXES; do
        { echo "[http]"; nat64_addresses "$prefix" | sed 's/^/    curloptResolve = "/; s/$/"/'; } >"$config"
        GIT_CONFIG_GLOBAL="$config" git "$@" && code=0 && break
    done
    rm -f "$config"
    return $code
}

function get_pre_release_version() {
    # lastversion "$1" --pre --at github
    VERSION=$(curl_nat64 -sL "https://api.github.com/repos/hiddify/$1/releases" | jq -r 'map(select(.prerelease == true or .draft == true)) | sort_by(.created_at) | last | .tag_name')
    VERSION=${VERSION/#v/}
    echo $VERSION
}

function get_release_version() {
    VERSION=$(curl_nat64 -sL "https://api.github.com/repos/hiddify/$1/releases" | jq -r 'map(select(.prerelease == false)) | sort_by(.created_at) | last | .tag_name')
    if [ -z $VERSION ]; then
        # COMMIT_URL=https://api.github.com/repos/hiddify/$1/releases/latest
        # VERSION=$(curl -s --connect-timeout 1 $COMMIT_URL | jq -r .tag_name)
        location=$(curl_nat64 -sI "https://github.com/hiddify/$1/releases/latest" | grep -i location | awk -F' ' '{print $2}' | tr -d '\r')
        if [[ $location == *"latest"* ]]; then
            location=$(curl_nat64 -sI "$location" | grep -i location | awk -F' ' '{print $2}' | tr -d '\r')
        fi

        VERSION=$(echo $location | rev | awk -F/ '{print $1}' | rev)
        VERSION="${VERSION//$'\r'/}"
    fi
    VERSION=${VERSION/#v/}
    echo $VERSION
}

function hiddifypanel_path() {
    activate_python_venv
    timeout 15 /opt/hiddify-manager/.venv313/bin/python -c "import os,hiddifypanel;print(os.path.dirname(hiddifypanel.__file__),end='')" 2>&1 || echo "panel is not installed yet."
}
function get_installed_panel_version() {
    activate_python_venv
    version=$(cat "$(hiddifypanel_path)/VERSION" 2>/dev/null)
    if [ -z "$version" ]; then
        version="-"
    fi
    echo $version
}
function get_installed_config_version() {
    version=$(cat /opt/hiddify-manager/VERSION 2>/dev/null)

    if [ -z "$version" ]; then
        version="-"
    fi
    echo $version
}

function get_package_mode() {
    reload_all_configs | jq -r '.chconfigs["0"].package_mode'
}

# error/warning: only for real problems (something failed, or the admin must act). The install progress window
# (cli_progress) counts every red line as an error and every yellow one as a warning.
function error() {
    echo -e "\033[91m$1\033[0m" >&2
}

function warning() {
    echo -e "\033[93m$1\033[0m" >&2
}

# info: progress, headings and expected states. Cyan: not counted as a problem by the progress window.
function info() {
    echo -e "\033[96m$1\033[0m" >&2
}

function success() {
    echo -e "\033[92m$1\033[0m" >&2
}

# A service that exited (crashed) and waits for systemd to start it again (Restart=): is-active says "activating" then too
function service_crash_looping() {
    [ "$(systemctl show -p SubState --value "$1" 2>/dev/null)" = auto-restart ]
}

function get_pretty_service_status() {
    status=$(systemctl is-active $1)
    if [ $? == 0 ]; then
        success $status
    elif service_crash_looping $1; then
        error auto-restart
    elif [ "$status" = activating ] || [ "$status" = reloading ]; then
        info $status  # on its way up (just (re)started): not a problem yet
	else
        error $status
	fi
}
function add_DNS_if_failed() {
    # Domain to check
    DOMAIN="yahoo.com"

    # Use dig to resolve the domain
    dig +short $DOMAIN >/dev/null 2>&1

    # Check the exit status of the dig command
    if [ $? -ne 0 ]; then
        echo "Dig failed to resolve $DOMAIN! Adding nameserver 8.8.8.8 to /etc/resolv.conf..."
        # Check if 8.8.8.8 is already in the file to avoid appending it multiple times
        grep -q "8.8.8.8" /etc/resolv.conf || echo "nameserver 8.8.8.8" | sudo tee -a /etc/resolv.conf
        # else
        # echo "Dig resolved $DOMAIN successfully!"
    fi

}

function disable_ansii_modes() {
    echo -e "\033[?25l"
    echo -e "\e[?1003l"
    #echo -e '\033c'
    echo -e '\e[?25h'
    tput sgr0
    pkill -9 dialog
}

function update_progress() {
    title="${1^}"
    text="$2"
    percentage="$3"
    echo -e "####$percentage####$title####$text####"
}

function restart_hiddify_panel() {
    # Finish apply/install work (including progress 100) before calling this.
    # ``systemctl kill`` / a blocking restart SIGTERMs every process in the
    # hiddify-panel cgroup. apply must run outside that cgroup (commander.py
    # uses systemd-run) and restart here must be --no-block.
    if ! command -v systemctl >/dev/null 2>&1; then
        return 0
    fi
    local mode="${1:-restart}"
    if [ "$mode" = "start" ]; then
        systemctl start --no-block hiddify-panel
    else
        systemctl restart --no-block hiddify-panel
    fi
}

# The unit (running or still starting) started before its unit file, or one of the files given, last changed: a reload,
# or leaving it running, would keep the old ExecStart / environment / config.
function unit_changed_since_start() {
    local unit="$1" started start_s f
    shift
    started=$(systemctl show -p ExecMainStartTimestamp --value "$unit" 2>/dev/null)
    [ -n "$started" ] || return 1
    start_s=$(date -d "$started" +%s 2>/dev/null || echo 0)
    for f in "$(readlink -f "/etc/systemd/system/$unit.service")" "$@"; do
        [ -f "$f" ] && [ "$(stat -c %Y "$f")" -gt "$start_s" ] && return 0
    done
    return 1
}

function is_installed_pypi_package() {
    activate_python_venv
    package_name="$1"
    if [ "$USE_VENV" == "310" ];then
        if pip list --format=freeze | grep -E "^$package_name" >/dev/null; then
            return 0
        else
            echo "Package $package_name is not installed."
            return 1
        fi
    else 
        if uv pip list --format=freeze | grep -E "^$package_name" >/dev/null; then
            return 0
        else
            echo "Package $package_name is not installed."
            return 1
        fi
    fi
}

function install_pypi_package() {
    activate_python_venv
    for package in $@; do
        if ! is_installed_pypi_package $package; then
            if [ "$USE_VENV" == "310" ];then
                pip install -U $package
            else
                uv pip install -U $package
            fi
        fi
    done
}
function is_installed_package() {
    package_spec="$1"

    # Extract package name and version from the package specification
    package_name=$(echo "$1" | cut -d'=' -f1)
    version=$(echo "$1" | cut -s -d'=' -f2)
    if dpkg -l | grep -qE "^ii  $package_name *$version"; then
        return 0
    else
        echo "$package_name version $version is not installed."
        return 1
    fi
}
install_package() {
    # scripts/install.sh installs scripts/common, services/redis and
    # services/mysql in parallel, so several apt runs would otherwise start at
    # once and all but one fail on the dpkg lock. The failure path below then
    # repairs them out of order, which can leave a package unpacked but
    # unconfigured and run its postinst long after the service's own install
    # script finished — for mariadb-server that postinst re-initializes the
    # datadir and wipes the panel DB user services/mysql/install.sh just
    # created. The lock also covers the is-installed check, so a second run
    # cannot decide to install what the first one is already installing.
    (
        flock 9
        local not_installed_packages=""
        local package

        for package in "$@"; do
            if ! is_installed_package "$package"; then
                # The package is not installed, add it to the list
                not_installed_packages+=" $package"
            fi
        done

        if [ -n "$not_installed_packages" ]; then
            # On a fresh server unattended-upgrades usually holds the dpkg lock
            # for minutes; wait for it instead of failing every retry on it.
            local apt_wait="-o DPkg::Lock::Timeout=900"
            apt-get $apt_wait install -y --no-install-recommends $not_installed_packages

            # Check if installation failed
            if [ $? -ne 0 ]; then
                apt-get $apt_wait --fix-broken install -y
                apt-get $apt_wait update
                #retries for 3 times
                apt-get $apt_wait install -y $not_installed_packages ||apt-get $apt_wait install -y $not_installed_packages||apt-get $apt_wait install -y $not_installed_packages
            fi
        fi
    ) 9>"$(lock_file apt)"
}

function remove_package() {
    for package in $@; do
        if dpkg -l | grep -q "^ii  $package"; then
            with_lock apt apt-get remove -y --auto-remove "$package"
        fi
    done
}

# --- Admin V2 UI (Vue) -------------------------------------------------------
# The built UI (hiddifypanel/static/admin-v2/) is not in git. Release/beta wheels
# ship it prebuilt (release workflow); every install from source builds it here.

HIDDIFY_PANEL_GIT_URL="https://github.com/hiddify/HiddifyPanel"

function _node_major() {
    command -v node >/dev/null 2>&1 || { echo 0; return; }
    node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0
}


# Node.js for building the admin UI only. The system's node is used when it is new
# enough; otherwise the official prebuilt Node goes into a private directory (no apt
# packages: Ubuntu 22.04's nodejs 12/libnode conflicts with newer node packages).
HIDDIFY_NODE_VERSION="${HIDDIFY_NODE_VERSION:-22.23.3}"
# npm for that private Node (newer than the one bundled with it); needs node ^22.22.2.
HIDDIFY_NPM_VERSION="${HIDDIFY_NPM_VERSION:-12.1.0}"
HIDDIFY_NODE_MIRRORS="${HIDDIFY_NODE_MIRRORS:-https://nodejs.org/dist https://npmmirror.com/mirrors/node}"

function _node_arch() {
    case "$(uname -m)" in
        x86_64 | amd64) echo x64 ;;
        aarch64 | arm64) echo arm64 ;;
        armv7l) echo armv7l ;;
        *) return 1 ;;
    esac
}

function _download_nodejs() {
    local arch dir name mirror tmp
    arch=$(_node_arch) || { error "No prebuilt Node.js for CPU $(uname -m)" >&2; return 1; }
    name="node-v${HIDDIFY_NODE_VERSION}-linux-${arch}"
    dir="$HIDDIFY_DIR/.cache/nodejs/$name"
    if [ -x "$dir/bin/node" ]; then
        echo "$dir"
        return 0
    fi
    install_package curl xz-utils ca-certificates >/dev/null 2>&1
    tmp=$(mktemp -d /var/tmp/hiddify-node.XXXXXX) || return 1
    for mirror in $HIDDIFY_NODE_MIRRORS; do
        info "Downloading Node.js v${HIDDIFY_NODE_VERSION} from ${mirror} (only to build the admin UI)..." >&2
        if curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp/$name.tar.xz" "$mirror/v${HIDDIFY_NODE_VERSION}/$name.tar.xz" &&
            curl -fsSL --retry 2 --connect-timeout 15 -o "$tmp/SHASUMS256.txt" "$mirror/v${HIDDIFY_NODE_VERSION}/SHASUMS256.txt" &&
            (cd "$tmp" && grep " $name.tar.xz\$" SHASUMS256.txt | sha256sum -c --status); then
            mkdir -p "$(dirname "$dir")"
            rm -rf "$dir"
            if tar -xJf "$tmp/$name.tar.xz" -C "$(dirname "$dir")"; then
                rm -rf "$tmp"
                echo "$dir"
                return 0
            fi
        fi
        info "Node.js download from ${mirror} failed or did not verify; trying the next mirror" >&2
        rm -f "$tmp/$name.tar.xz" "$tmp/SHASUMS256.txt"
    done
    rm -rf "$tmp"
    return 1
}

function ensure_nodejs() {
    # Docker images get the UI from the Dockerfile's build stage and must not carry Node.js.
    if [ "${DOCKER_MODE:-}" = "true" ]; then
        error "Not installing Node.js in Docker: the admin UI is built in the Dockerfile's panel-ui stage"
        return 1
    fi
    # vite needs Node >= 18.
    if [ "$(_node_major)" -ge 18 ] && command -v npm >/dev/null 2>&1; then
        return 0
    fi
    local dir
    if ! dir=$(_download_nodejs); then
        error "Could not get Node.js v${HIDDIFY_NODE_VERSION} (tried: ${HIDDIFY_NODE_MIRRORS}). Set HIDDIFY_NODE_MIRRORS to a reachable mirror."
        return 1
    fi
    # Only this shell (the installer) sees it; nothing is installed system-wide.
    export PATH="$dir/bin:$PATH"
    [ "$(_node_major)" -ge 18 ] && command -v npm >/dev/null 2>&1 || return 1
    # Upgrade the private copy's npm once; `-g` installs into $dir (Node's own prefix), not the system.
    if [ -n "$HIDDIFY_NPM_VERSION" ] && [ "$(npm -v 2>/dev/null)" != "$HIDDIFY_NPM_VERSION" ]; then
        info "Updating npm $(npm -v) -> $HIDDIFY_NPM_VERSION (private Node only)..." >&2
        if ! npm install -g --no-audit --no-fund --loglevel=error "npm@$HIDDIFY_NPM_VERSION"; then
            warning "Could not update npm; building with npm $(npm -v)" >&2
        fi
    fi
    return 0
}

# The UI build needs ~1.2 GB of RAM (Node heap capped at HIDDIFY_UI_BUILD_HEAP_MB; it fails
# below ~900 MB). Small
# VPSes get the build OOM-killed, so add a temporary swap file for the build when
# free RAM + swap is below HIDDIFY_UI_BUILD_MIN_MEM_MB; it is removed right after.
HIDDIFY_UI_BUILD_HEAP_MB="${HIDDIFY_UI_BUILD_HEAP_MB:-2048}"
HIDDIFY_UI_BUILD_MIN_MEM_MB="${HIDDIFY_UI_BUILD_MIN_MEM_MB:-1600}"
_HIDDIFY_UI_SWAPFILE="/var/tmp/hiddify-ui-build.swap"

function _mem_available_mb() {
    awk '/^(MemAvailable|SwapFree):/ {sum += $2} END {print int(sum / 1024)}' /proc/meminfo
}

function _add_build_swap() {
    local have need size_mb disk_mb
    have=$(_mem_available_mb)
    need=$HIDDIFY_UI_BUILD_MIN_MEM_MB
    [ "$have" -ge "$need" ] && return 0
    size_mb=$(( need - have ))
    [ "$size_mb" -lt 1024 ] && size_mb=1024
    [ "$size_mb" -gt 2048 ] && size_mb=2048
    disk_mb=$(df -Pm /var/tmp | awk 'NR==2 {print $4}')
    if [ "${disk_mb:-0}" -lt $(( size_mb + 512 )) ]; then
        warning "Only ${have} MB of memory free and not enough disk for temporary swap; the admin UI build may fail"
        return 0
    fi
    info "Only ${have} MB of memory free: adding ${size_mb} MB of temporary swap for the admin UI build"
    swapoff "$_HIDDIFY_UI_SWAPFILE" >/dev/null 2>&1
    rm -f "$_HIDDIFY_UI_SWAPFILE"
    if ! { fallocate -l "${size_mb}M" "$_HIDDIFY_UI_SWAPFILE" 2>/dev/null || dd if=/dev/zero of="$_HIDDIFY_UI_SWAPFILE" bs=1M count="$size_mb" status=none; }; then
        rm -f "$_HIDDIFY_UI_SWAPFILE"
        return 0
    fi
    chmod 600 "$_HIDDIFY_UI_SWAPFILE"
    if ! { mkswap "$_HIDDIFY_UI_SWAPFILE" >/dev/null && swapon "$_HIDDIFY_UI_SWAPFILE"; }; then
        # e.g. containers or filesystems that cannot swap: build without it
        rm -f "$_HIDDIFY_UI_SWAPFILE"
    fi
    return 0
}

function _remove_build_swap() {
    [ -f "$_HIDDIFY_UI_SWAPFILE" ] || return 0
    swapoff "$_HIDDIFY_UI_SWAPFILE" >/dev/null 2>&1
    rm -f "$_HIDDIFY_UI_SWAPFILE"
}

# build_panel_admin_ui <panel source dir> [--force]
# Builds the admin UI into <dir>/hiddifypanel/static/admin-v2/ when it is missing
# or older than its sources. No-op for trees without the UI source (e.g. a wheel).
function build_panel_admin_ui() {
    local src="${1%/}" force="${2:-}"
    local ui="$src/hiddifypanel/admin_v2"
    local out="$src/hiddifypanel/static/admin-v2/index.html"
    if [ ! -f "$ui/package.json" ]; then
        return 0
    fi
    if [ "$force" != "--force" ] && [ -f "$out" ] &&
        [ -z "$(find "$ui/src" "$ui/index.html" "$ui/package-lock.json" "$ui/vite.config.ts" "$src/hiddifypanel/translations.i18n" -newer "$out" -print -quit 2>/dev/null)" ]; then
        return 0
    fi
    update_progress "Building..." "Hiddify Panel admin UI (this can take a few minutes)" 30
    ensure_nodejs || { error "Node.js >= 18 is required to build the admin UI"; return 1; }
    # Only clean up node_modules we created: a developer's own checkout keeps theirs.
    local had_node_modules=0
    [ -d "$ui/node_modules" ] && had_node_modules=1
    _add_build_swap
    local rc=0
    (cd "$ui" && npm ci --no-audit --no-fund --loglevel=error &&
        NODE_OPTIONS="--max-old-space-size=$HIDDIFY_UI_BUILD_HEAP_MB ${NODE_OPTIONS:-}" npm run build) || rc=$?
    _remove_build_swap
    if [ "$rc" != 0 ]; then
        if [ "$rc" = 137 ] || dmesg 2>/dev/null | tail -n 20 | grep -qi "killed process.*node"; then
            error "Building the admin UI ran out of memory (needs ~1.2 GB free RAM or swap)"
        else
            error "Building the admin UI failed (see the npm output above)"
        fi
        return 1
    fi
    if [ "$had_node_modules" = 0 ] && [ -z "${HIDDIFY_KEEP_NODE_MODULES:-}" ]; then
        rm -rf "$ui/node_modules"
    fi
    success "Admin UI built"
}

# check_panel_user_ui <panel source dir>
# Checks the built user_front before it is installed: manifest.json parses, the entry
# bundle (and its CSS) exist, and the bundle is not the one corrupted by the old
# install_prebuilt.sh sed (see the comment in the Python check).
function check_panel_user_ui() {
    local src="${1%/}"
    python3 - "$src/hiddifypanel/static/user-front" <<'PY'
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
try:
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
except (OSError, ValueError) as e:
    sys.exit(f"user UI manifest.json is missing or invalid: {e}")
if not isinstance(manifest, dict):
    sys.exit("user UI manifest.json is not a JSON object")
entry = next(
    (e for e in manifest.values() if isinstance(e, dict) and e.get("isEntry") and e.get("file")),
    None,
)
if entry is None:
    sys.exit("user UI manifest.json has no entry")
files = [entry["file"], *(entry.get("css") or [])]
missing = [f for f in files if not (root / f).is_file() or (root / f).stat().st_size == 0]
if missing:
    sys.exit(f"user UI build is missing {', '.join(missing)}")
# hiddify-user-front before 3629067 rewrote the bundle with
# sed 's|../i18n/|../static/user-front/i18n/|g'. The unescaped dots matched the
# ')}/i18n/' part of the locale path and removed ')}', so the bundle no longer
# parses and the user page stays blank. The fixed installer copies gh-pages as is.
if "../static/user-front/i18n" in (root / entry["file"]).read_text(encoding="utf-8", errors="replace"):
    sys.exit(
        f"user UI bundle {entry['file']} is corrupted by the old install_prebuilt.sh sed; "
        "use a newer panel version (14.5.0b2 or later)"
    )
PY
}

# build_panel_user_ui <panel source dir> [--force]
# Builds user_front into <dir>/hiddifypanel/static/user-front/ (same model as admin_v2).
# Default: prebuilt gh-pages (safe on small VPS). Set HIDDIFY_USER_FRONT_FROM_SOURCE=1 to compile.
function build_panel_user_ui() {
    local src="${1%/}" force="${2:-}"
    local ui="$src/hiddifypanel/user_front"
    local out="$src/hiddifypanel/static/user-front/manifest.json"
    local build_sh="$ui/scripts/build.sh"
    local prebuilt_sh="$ui/scripts/install_prebuilt.sh"
    if [ ! -f "$ui/package.json" ]; then
        return 0
    fi
    if [ "$force" != "--force" ] && [ -f "$out" ] &&
        [ -z "$(find "$ui/src" "$ui/index.html" "$ui/package-lock.json" "$ui/vite.config.ts" "$ui/public" -newer "$out" -print -quit 2>/dev/null)" ]; then
        # A run that failed the check below leaves its files behind: "up to date" must not accept them
        check_panel_user_ui "$src" && return 0
        warning "The installed user UI is not usable: installing it again"
    fi
    update_progress "Building..." "Hiddify Panel user UI" 32
    local rc=0
    if [ "${HIDDIFY_USER_FRONT_FROM_SOURCE:-}" = "1" ] && [ -f "$build_sh" ]; then
        ensure_nodejs || { error "Node.js >= 18 is required to build the user UI from source"; return 1; }
        local had_node_modules=0
        [ -d "$ui/node_modules" ] && had_node_modules=1
        _add_build_swap
        NODE_OPTIONS="--max-old-space-size=${HIDDIFY_USER_FRONT_HEAP_MB:-1024} ${NODE_OPTIONS:-}" \
            bash "$build_sh" || rc=$?
        _remove_build_swap
        if [ "$had_node_modules" = 0 ] && [ -z "${HIDDIFY_KEEP_NODE_MODULES:-}" ]; then
            rm -rf "$ui/node_modules"
        fi
        # OOM / failed compile → still ship a working UI from gh-pages.
        if [ "$rc" != 0 ] && [ -f "$prebuilt_sh" ]; then
            warning "user_front source build failed; installing prebuilt gh-pages"
            rc=0
            bash "$prebuilt_sh" || rc=$?
        fi
    elif [ -f "$prebuilt_sh" ]; then
        bash "$prebuilt_sh" || rc=$?
    else
        return 0
    fi
    if [ "$rc" != 0 ]; then
        error "Installing the user UI failed (see the output above)"
        return 1
    fi
    if ! check_panel_user_ui "$src"; then
        error "The user UI build is not usable"
        return 1
    fi
    success "User UI ready"
}

# build_panel_ui <panel source dir> [--force]
# Builds admin + user frontends for a panel source tree (no-op when sources are absent).
function build_panel_ui() {
    build_panel_admin_ui "$@" || return $?
    build_panel_user_ui "$@" || return $?
}

# write_panel_commit <panel source dir>
# Records the source's commit in hiddifypanel/COMMIT (untracked): its hash, then its version as get_commit_version
# gives it (commit_version), so a panel installed from it shows "DEV <version> · <hash>" instead of only "DEV":
# the installed package has no .git.
# Only from the panel's own checkout: without its .git, git would answer with the manager's commit.
function write_panel_commit() {
    local src="$1" top commit date
    top=$(git -C "$src" rev-parse --show-toplevel 2>/dev/null) || return 0
    [ "$(realpath "$top")" = "$(realpath "$src")" ] || return 0
    commit=$(git -C "$src" rev-parse HEAD 2>/dev/null) || return 0
    date=$(git -C "$src" show -s --format=%cI HEAD 2>/dev/null) || return 0
    printf '%s\n%s\n' "$commit" "$(commit_version "$date")" >"$src/hiddifypanel/COMMIT"
}

# install_panel_from_git [ref] [pip command]
# Installs the panel from GitHub (develop / tags): clone, build the UI, install.
# `pip install git+...` cannot be used any more: it would install without the UI.
function install_panel_from_git() {
    local ref="${1:-}" pip_cmd="${2:-uv pip}"
    if is_dev_checkout; then
        warning "Development checkout: the panel stays installed from $HIDDIFY_DIR/services/panel/src (git pull to update it)"
        return 0
    fi
    install_package git
    # Outside $HIDDIFY_DIR on purpose: the config renderer (scripts/common/jinja.py) walks
    # $HIDDIFY_DIR for *.j2 and would try to render the panel's own templates.
    local dir
    dir=$(mktemp -d /var/tmp/hiddify-panel-src.XXXXXX) || return 1
    local rc=0
    if ! git_nat64 clone --quiet --depth 1 --recurse-submodules ${ref:+--branch "$ref"} "$HIDDIFY_PANEL_GIT_URL" "$dir/src"; then
        error "Could not download the panel source (${ref:-default branch})"
        rc=1
    elif ! build_panel_ui "$dir/src" --force; then
        rc=1
    else
        write_panel_commit "$dir/src"
        { $pip_cmd install -U --no-deps --force-reinstall "$dir/src" && $pip_cmd install "$dir/src"; } || rc=$?
    fi
    # Always clean up, also when the download or the UI build failed.
    rm -rf "$dir"
    return $rc
}

function is_installed() {
    if ! command -v "$1" >/dev/null 2>&1; then
        return 1
    fi
    return 0
}

function msg_with_hiddify() {
    text=$(
        cat <<END
                                  ▓▓▓
                                ▓▓▓▓▓
                           ▓▓▓       
                         ▓▓▓▓▓  ▓▓▓▓▓
                    ▓▓▓  ▓▓▓▓▓  ▓▓▓▓▓
                 ▓▓▓▓▓▓  ▓▓▓▓▓  ▓▓▓▓▓
                 ▓▓▓▓▓▓▓▓▓▓▓▓▓  ▓▓▓▓▓
                 ▓▓▓▓▓▓  ▓▓▓▓▓  ▓▓▓▓▓
END
    )
    msg "$text \n\n$1"

}
function center_text() {
    local text="$1"
    local screen_width="$(tput cols)"
    local longest_line_length="$(echo "$text" | awk '{ print length }' | sort -rn | head -1)"
    local padding_width="$(((screen_width - longest_line_length) / 2))"
    while IFS= read -r line; do
        printf "%*s%s\n" $padding_width "" "$line"
    done <<<"$text"
}

function msg() {
    install_package whiptail
    NEWT_COLORS='title=blue, textbox=blue, border=blue, button=black,blue' whiptail --title Hiddify --msgbox "$1" 0 60
    disable_ansii_modes
}


function install_python() {
    # Check if USE_VENV is not set or is empty
    if [ -z "${USE_VENV}" ]; then
        # echo "USE_VENV variable is not set or is empty. Exiting..."
        export USE_VENV=313
    fi
    
    # region install python3.10 system-widely
    rm -rf /usr/lib/python3/dist-packages/blinker*
    

    # endregion

    # region make virtual env
    # Some third-party packages are not compatible with python3.13 eg. grpcio-tools
    # Therefore we still use python3.10 
    # Check if USE_VENV doesn't exist or is true
    # if [ "${USE_VENV}" = true ]; then
        activate_python_venv
    # fi
    # endregion

}
function create_python_venv() {
    if [ "${USE_VENV}" = "310" ]; then
        export venv_path="/opt/hiddify-manager/.venv/"
        if [ ! -d "$venv_path" ]; then
            install_package python3.10-venv
            python3.10 -m venv "$venv_path"
        fi
    else 
        if ! is_installed ${venv_path}/bin/python3.13 ;then
            rm -rf ${venv_path}
            if ! is_installed uv ;then
                curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/bin/ UV_NO_MODIFY_PATH=1 UV_PYTHON_INSTALL_DIR=/usr/local/share/uv sh -s --
            fi
            UV_PYTHON_INSTALL_DIR=/usr/local/share/uv uv venv ${venv_path} --python=3.13
        fi
    fi
    
}
function activate_python_venv() {
    create_python_venv
    if [ -z "$VIRTUAL_ENV" ]; then
        if [ "${USE_VENV}" = "310" ]; then
            export venv_path="/opt/hiddify-manager/.venv"    
        fi
        source "${venv_path}/bin/activate"
    fi
}


function install_python310() {
    # Check if USE_VENV is not set or is empty
   # if [ -z "${USE_VENV}" ]; then
        # echo "USE_VENV variable is not set or is empty. Exiting..."
  #  fi
    export USE_VENV=310
    # region install python3.10 system-widely
    rm -rf /usr/lib/python3/dist-packages/blinker*
    if ! is_installed /opt/hiddify-manager/.venv/bin/python3.10 ;then
        rm -rf /opt/hiddify-manager/.venv/
    fi
    if ! python3.10 --version &>/dev/null; then
        echo "Python 3.10 is not installed. "
        install_package software-properties-common
        add-apt-repository -y ppa:deadsnakes/ppa
    #    sudo apt-get -y remove python*
    fi
    install_package python3.10-dev
    # ln -sf $(which python3.10) /usr/bin/python3
    ln -sf /usr/bin/python3 /usr/bin/python
    if ! pip --version>/dev/null; then
        curl https://bootstrap.pypa.io/get-pip.py | python3.10 -
        python3.10 -m pip install -U pip
    fi
    # endregion

    # region make virtual env
    # Some third-party packages are not compatible with python3.13 eg. grpcio-tools
    # Therefore we still use python3.10 
    # Check if USE_VENV doesn't exist or is true
#    if [ "${USE_VENV}" = "310" ]; then
        activate_python_venv
 #   fi
    # endregion

}
# How a panel link's certificate looks to a browser: trusted, self_signed (or otherwise not trusted) or insecure (http).
# Asks this server itself, so a domain behind a CDN or not resolving yet is still checked.
function link_cert_state() {
    local url="$1" host
    [[ "$url" == http://* ]] && { echo insecure; return; }
    # Ask this server itself, so a domain behind a CDN or not resolving yet is still checked.
    host="${url#https://}"
    host="${host%%/*}"
    [[ "$host" == \[* ]] || host="${host%%:*}"  # strip :port, keep [IPv6] intact
    # openssl sends the ClientHello immediately; curl loads the whole CA bundle first, which on slow
    # boards takes longer than the 100ms rpxy-l4 waits for the SNI of a new connection. The probe then
    # fails and a perfectly valid certificate is reported as self-signed.
    # An IP is checked against the certificate's IP SANs (-verify_hostname only matches DNS names, so a valid IP
    # certificate would look self-signed) and, like a browser, without SNI.
    local -a check=(-servername "$host" -verify_hostname "$host")
    if [[ "$host" == \[* || "$host" =~ ^[0-9.]+$ ]]; then
        host="${host#[}"
        check=(-noservername -verify_ip "${host%]}")
    fi
    if timeout 8 openssl s_client -connect 127.0.0.1:443 "${check[@]}" \
        -verify_return_error </dev/null >/dev/null 2>&1; then
        echo trusted
    else
        echo self_signed
    fi
}

# The panel's links, grouped by how safe they are to open: a trusted certificate (green), self-signed (cyan: the
# browser warns), plain http (magenta). Clickable in terminals that support links. Not red/yellow: the install
# progress window would count every link as an error/warning, though they are expected (a fresh install has no
# trusted certificate yet, and the http links always exist).
function print_panel_links() {
    local -a trusted=() self_signed=() insecure=()
    local link
    while read -r link; do
        [ -n "$link" ] || continue
        case "$(link_cert_state "$link")" in
        trusted) trusted+=("$link") ;;
        self_signed) self_signed+=("$link") ;;
        *) insecure+=("$link") ;;
        esac
    done < <(jq -r '.panel_links[]' /opt/hiddify-manager/data/current.json | awk '!seen[$0]++')

    local reset=$'\e[0m' dim=$'\e[2m' bold=$'\e[1m'
    _panel_link_group() {  # color icon title note links...
        local color="$1" icon="$2" title="$3" note="$4"
        shift 4
        [ $# -gt 0 ] || return 0
        printf "%s%s %s%s%s  %s%s%s\n" "$color$bold" "$icon" "$title" "$reset" "" "$dim" "$note" "$reset"
        for link in "$@"; do
            printf "%s\e]8;;%s\e\\%s\e]8;;\e\\%s\n" "$color" "$link" "$link" "$reset"
        done
        echo
    }
    echo
    printf "  %sOpen your panel%s\n\n" "$bold" "$reset"
    # The best last: right above the prompt, where the eye lands
    _panel_link_group $'\e[95m' "✖" "Insecure" "not encrypted (http): avoid" "${insecure[@]}"
    _panel_link_group $'\e[96m' "⚠" "Self-signed" "the browser warns; use these only if the secure ones do not open" "${self_signed[@]}"
    _panel_link_group $'\e[92m' "✔" "Secure" "a trusted certificate" "${trusted[@]}"
}

function check_hiddify_panel() {
    if [ "$MODE" != "apply_users" ]; then
        reload_all_configs >/dev/null
        
        if [[ $? != 0 ]]; then
            error "Exception in Hiddify Panel. Please send the log to hiddify@gmail.com"
            exit 4
        fi
        echo -e "\n\n"

        bash /opt/hiddify-manager/scripts/status.sh
        print_logo

        install_package qrencode
        center_text "$(qrencode -t utf8 -m 2 $(cat /opt/hiddify-manager/data/current.json | jq -r '.panel_links[]' | tail -n 1))"
        echo ""
        center_text $'\t\033[92mFinished! Thank you for helping to skip filternet.\033[0m'
        
        echo -e "\n"
        print_panel_links

        # (cd hiddify-panel && python3 -m hiddifypanel admin-links)
        
        for s in hiddify-xray hiddify-core hiddify-haproxy hiddify-mysql; do
            [ $s == "hiddify-xray" ] && [ "$(hconfig 'core_type')" != "xray" ] && continue
            [ $s == "hiddify-mysql" ] && [ "$DOCKER_MODE" == "true" ] && continue
            s=${s##*/}
            s=${s%%.*}
            for i in $(seq 1 10); do
                if [[ "$(systemctl is-active "$s")" =~ ^(active|reloading)$ ]]; then
                    break
                else
                    if [ $i -eq 10 ]; then
                        error "important service $s is not activated after 10 seconds"
                        error "Installation Failed!"
                        exit 32
                    fi
                    info "an important service $s is not active yet; waiting"
                    sleep 1
                fi
            done
            
        done
    fi
}


# The Hiddify logo: a plain text drawing (also shown by the progress window, cli_progress --logo)
export HIDDIFY_LOGO="$HIDDIFY_SCRIPTS/common/logo.ico"

# The logo centered, in blue
function print_logo() {
    local LC_ALL=C.UTF-8 width longest=0 line
    width="$(tput cols 2>/dev/null || echo 80)"
    while IFS= read -r line; do
        [ "${#line}" -gt "$longest" ] && longest=${#line}  # characters, not bytes (▓ is 3 bytes)
    done <"$HIDDIFY_LOGO"
    local pad=$(((width - longest) / 2))
    [ "$pad" -lt 0 ] && pad=0
    while IFS= read -r line; do
        printf "%*s\033[0;34m%s\033[0m\n" "$pad" "" "$line"
    done <"$HIDDIFY_LOGO"
}

function show_progress_window() {
    # Without a usable terminal (a pipe, cron, ssh without -t) cli_progress prints the output as it comes instead
    activate_python_venv
    uv pip install -q "cli-progress>=3.0.5"
    disable_ansii_modes
    # The logo and the progress; the output behind L (and always in the --log file)
    python -m cli_progress --title "Hiddify Manager" --logo "$HIDDIFY_LOGO" "$@"
    exit_code=$?
    disable_ansii_modes
    return $exit_code
}

function log_dir() {
    LOG_DIR="/opt/hiddify-manager/data/log"
    mkdir -p "$LOG_DIR" >/dev/null 2>&1
    echo $LOG_DIR
}

function log_file() {
    echo "$(log_dir)/${1}.log"
}

# Keep a log to its last 3000 lines once it passes 6000.
function trim_log() {
    if [ -f "$1" ] && [ "$(wc -l <"$1")" -gt 6000 ]; then
        tail -n 3000 "$1" >"$1.tmp" && mv "$1.tmp" "$1"
    fi
}

# Put the time in front of every line read from stdin.
function add_time() {
    while IFS= read -r line; do echo "$(date +%T) $line"; done
}

# run_timed LABEL COMMAND...: run a command, saying when it starts and ends (seconds, exit code); a failure is also said on stderr.
function run_timed() {
    local label="$1" start=$SECONDS rc
    shift
    echo "$label: start"
    "$@"
    rc=$?
    echo "$label: end in $((SECONDS - start))s (exit $rc)"
    [ "$rc" -eq 0 ] || error "$label: failed (exit $rc)"
    return $rc
}

# run_logged NAME COMMAND...: run a command and keep what it prints in $(log_dir)/NAME.out.log and its errors in
# NAME.err.log (one header line per run, then the lines with their time). Also prints them. Returns the command's exit code.
function run_logged() {
    local name="$1" out err tmp_out tmp_err rc
    shift
    out="$(log_file "$name.out")"
    err="$(log_file "$name.err")"
    trim_log "$out"
    trim_log "$err"
    tmp_out="$(mktemp)"
    tmp_err="$(mktemp)"
    "$@" >"$tmp_out" 2>"$tmp_err"
    rc=$?
    echo "===== $(date '+%F %T') $name: exit $rc =====" | tee -a "$out" >>"$err"
    add_time <"$tmp_out" | tee -a "$out"
    add_time <"$tmp_err" | tee -a "$err" >&2
    rm -f "$tmp_out" "$tmp_err"
    return $rc
}

# Every mutex in hiddify is an flock on a file under $HIDDIFY_LOCKS. The kernel
# ties the lock to the open file descriptor, so it is released the moment the
# owning process goes away — clean exit, kill -9, crash or power loss alike.
# The .lock files carry no state, so one left behind after a crash never blocks
# a later run: there is nothing to clean up and no staleness timeout to tune.
# A development checkout: /opt/hiddify-manager is the git clone itself (DEVELOPMENT.md). The panel is then installed
# editable from services/panel/src, and the updater never overwrites the tree (git pull instead).
function is_dev_checkout() {
    [ -d "$HIDDIFY_DIR/.git" ] || [ -f "$HIDDIFY_DIR/.git" ]
}

function lock_file() {
    # 755: the panel (hiddify-panel) opens them read-only to see whether an install runs (apply_api.py)
    mkdir -p -m 755 "$HIDDIFY_LOCKS" >/dev/null 2>&1
    echo "$HIDDIFY_LOCKS/${1}.lock"
}

# Run a command while holding a named lock, waiting for it to become free.
# -o keeps the command from passing the lock on to anything it spawns.
function with_lock() {
    local name="$1"
    shift
    flock -o "$(lock_file "$name")" "$@"
}

# Take a named lock for the lifetime of this shell, or fail fast if it is held.
function set_lock() {
    exec {HIDDIFY_LOCK_FD}>"$(lock_file "$1")"
    if ! flock -n "$HIDDIFY_LOCK_FD"; then
        error "Another installation is running.... Please wait until it finishes."
        exit 12
    fi
}

function remove_lock() {
    [ -n "$HIDDIFY_LOCK_FD" ] || return 0
    # Closing the descriptor is what releases the lock.
    exec {HIDDIFY_LOCK_FD}>&-
    unset HIDDIFY_LOCK_FD
}


function hconfig() {
    local json_file="/opt/hiddify-manager/data/current.json"
    [ ! -f "$json_file" ] && { error "panel config file not found"; return 1; }

    local key=$1
    local essential_vars=$(jq -r '.chconfigs["0"] | to_entries[] | .key' "$json_file")
    for var in $essential_vars; do
        if [ "$key" == "$var" ]; then
            local value=$(jq -r --arg var "$var" '.chconfigs["0"][$var]' "$json_file")
            echo "$value"
            return 0  # Exit the function with success status
        fi
    done

    # If the key is not found, return an error status
    error "Error: Key not found: $key"
    return 1
}

# An IP with its country, city and network, one "key": "value" per line: the panel's status page reads them
# (admin_v2 status-parse.ts). Asked directly: ip-api.com does not answer some proxy / WARP exits.
function print_ip_place() {
    [[ "$1" =~ ^[0-9a-fA-F.:]+$ ]] || return 0
    curl -fsS --connect-timeout 3 --max-time 5 "http://ip-api.com/json/$1?fields=country,city,org" 2>/dev/null |
        jq -r 'to_entries[] | "\"\(.key)\": \"\(.value | tostring | gsub("\""; ""))\""' 2>/dev/null
    echo "\"query\": \"$1\""
}

# Same rule as the panel's warp_may_route: WARP is on and warp_tos_accepted is the JSON boolean true.
# A missing key (panel not migrated, or terms never accepted) is off.
function warp_in_use() {
    local mode accepted
    mode=$(hconfig warp_mode 2>/dev/null) || mode=disable
    [[ "$mode" == "disable" ]] && return 1
    accepted=$(hconfig warp_tos_accepted 2>/dev/null) || return 1
    [[ "$accepted" == "true" ]]
}
#TODO: check functionality when not using the venv
# Hiddify's systemd units, one name per line (no ".service"): the unit files one and two levels under services/ (not
# services/deprecated; ** without globstar is only one level), the running / enabled instances of the template units
# (hiddify-*@*), and the WireGuard interfaces. For stop / restart / status / uninstall.
function hiddify_service_units() {
    (
        shopt -s nullglob # in this subshell only
        local f name
        for f in "$HIDDIFY_SERVICES"/*/*.service "$HIDDIFY_SERVICES"/*/*/*.service; do
            [[ "$f" == "$HIDDIFY_SERVICES/deprecated/"* ]] && continue
            name=${f##*/}
            name=${name%.service}
            [[ "$name" == *@ ]] && continue # a template: its instances come from systemd below
            echo "$name"
        done
        systemctl list-units --all --plain --no-legend 'hiddify-*@*.service' 2>/dev/null | awk '{print $1}' | sed 's/\.service$//'
        echo wg-quick@warp
        echo wg-quick@hiddifywg
    ) | sort -u
}

function hiddify-panel-run() {
    local user=$(whoami)
    local base_command="export HIDDIFY_CFG_PATH='$HIDDIFY_PANEL_CFG_PATH'; cd /opt/hiddify-manager/services/panel/; source ${venv_path}/bin/activate && $@"
    local command=""

    if [ "$user" == "hiddify-panel" ]; then
        command="$base_command"
    else
        command="su hiddify-panel -c \"$base_command\""
    fi

    eval "$command"
}

function hiddify-panel-cli() {
  hiddify-panel-run "python3 -m hiddifypanel $*"
}
# region installer utils
function checkOS() {
    # List of supported distributions
    #supported_distros=("Ubuntu" "Debian" "Fedora" "CentOS" "Arch")
    supported_distros=("Ubuntu")
    # Get the distribution name and version
    if [[ -f "/etc/os-release" ]]; then
        source "/etc/os-release"
        distro_name=$NAME
        distro_version=$VERSION_ID
    else
        echo "Unable to determine distribution."
        exit 1
    fi
    # Check if the distribution is supported
    if [[ " ${supported_distros[@]} " =~ " ${distro_name} " ]]; then
        echo "Your Linux distribution is ${distro_name} ${distro_version}"
        : #no-op command
    else
        # Print error message in red
        echo -e "\e[31mYour Linux distribution (${distro_name} ${distro_version}) is not currently supported.\e[0m"
        exit 1
    fi
    
    # This script only works on Ubuntu 22 and above
    if [ "$(uname)" == "Linux" ]; then
        version_info=$(lsb_release -rs | cut -d '.' -f 1)
        # Check if it's Ubuntu and version is below 22
        if [ "$(lsb_release -is)" == "Ubuntu" ] && [ "$version_info" -lt 22 ]; then
            echo "This script only works on Ubuntu 22 and above"
            exit
        fi
    fi
}
function disable_panel_services() {
    # rm /etc/cron.d/hiddify_usage_update
    # rm /etc/cron.d/hiddify_auto_backup
    # service cron reload >/dev/null 2>&1
    # kill -9 $(pgrep -f 'hiddifypanel update-usage')
    # systemctl restart hiddify-mysql
    echo ""
}

function vercomp () {
    if [[ $1 == $2 ]]
    then
        echo 0
        return 0
    fi
    local IFS=.
    local i ver1=($1) ver2=($2)
    # fill empty fields in ver1 with zeros
    for ((i=${#ver1[@]}; i<${#ver2[@]}; i++))
    do
        ver1[i]=0
    done
    for ((i=0; i<${#ver1[@]}; i++))
    do
        if [[ -z ${ver2[i]} ]]
        then
            # fill empty fields in ver2 with zeros
            ver2[i]=0
        fi
        if ((10#${ver1[i]//[!0-9]/} > 10#${ver2[i]//[!0-9]/}))
        then
            echo 1
            return 1
        fi
        if ((10#${ver1[i]//[!0-9]/} < 10#${ver2[i]//[!0-9]/}))
        then
            echo 2
            return 2
        fi
    done
    echo 0
    return 0
}


function check_venv_compatibility() {
    package_mode=${1:-release}

    if [ "$package_mode" == "false" ]; then
        package_mode="release"
    fi

    first_release_compatible_venv_version=v10.30

    case "$package_mode" in
        v*)
            # Check if version is greater than or equal to the compatible release version
            
            if [ $(vercomp "$package_mode" "$first_release_compatible_venv_version") == 0 ] || [ $(vercomp "$package_mode" "$first_release_compatible_venv_version") == 1 ]; then
                USE_VENV=310
            fi
        ;;
        develop|dev)
            # Develop is always venv compatible
            USE_VENV=313
        ;;
        beta)
            # Beta is always venv compatible
            USE_VENV=313
        ;;
        release)
            # Get the latest release version
            USE_VENV=313
        ;;
        *)
            echo "Unknown package mode: $package_mode"
            exit 1
        ;;
    esac
}

function hiddify-http-api(){
    api_path=$(jq -r '.api_path // empty' /opt/hiddify-manager/data/current.json 2>/dev/null)
    api_key=$(jq -r '.api_key // empty' /opt/hiddify-manager/data/current.json 2>/dev/null)
    

    if [ -z "$api_path" ] || [ -z "$api_key" ]; then
        echo "invalid config file"
        return 1
    fi
    temp_file=$(mktemp)
    http_status=$(curl -s -o $temp_file -w "%{http_code}" http://localhost:9000/${api_path}/api/v2/$1 --header "Hiddify-API-Key: ${api_key}")
    cat $temp_file
    rm $temp_file
    if [ "$http_status" -ne 200 ];then
        echo $http_status    
        return 1$http_status
    fi
    return 0
}

function is_valid_current_json() {
    # the output, not the exit code: jq 1.6 ends with 0 on an empty file (disk full)
    [ "$(jq '(.chconfigs["0"] | type == "object") and (.domains | type == "array")' "$1" 2>/dev/null)" = true ]
}

function reload_all_configs(){
    # Fetch into a temp file and replace current.json only when the result is
    # valid: the API reads its credentials from the current copy, and every
    # service script depends on it.
    local cfg=/opt/hiddify-manager/data/current.json
    local tmp
    tmp=$(mktemp "$cfg.XXXXXX") || return 1
    # HIDDIFY_NO_HTTP_API: the running panel is the old one (an upgrade restarts it only at the end), ask the new code.
    if [ "$HIDDIFY_NO_HTTP_API" = "true" ] || ! hiddify-http-api admin/all-configs/ >"$tmp" || ! is_valid_current_json "$tmp"; then
        if ! hiddify-panel-cli all-configs >"$tmp" || ! is_valid_current_json "$tmp"; then
            error "Failed to read configs from Hiddify Panel; keeping the previous $cfg"
            rm -f "$tmp"
            return 1
        fi
    fi
    chmod 600 "$tmp"
    mv -f "$tmp" "$cfg" || { rm -f "$tmp"; return 1; }
    cat "$cfg"
}

# The ports the generated configs listen on, one per line.
function generated_listen_ports() {
    {
        jq -r '.. | objects | .listen_port, .nat_traversal_port | numbers' "$HIDDIFY_GENERATED/hiddify-core.json"
        jq -r '.inbounds[]?.port | numbers' "$HIDDIFY_GENERATED/xray.json"
        grep -E '^[[:space:]]*bind[[:space:]]' "$HIDDIFY_GENERATED/haproxy.cfg" | grep -oE ':[0-9]+' | tr -d ':'
        # every public port: Mieru's ranges, WireGuard, ...
        sed -nE 's/^allow_port "(tcp|udp)" ([0-9]+).*/\2/p' "$HIDDIFY_GENERATED/firewall.sh"
    } 2>/dev/null | sort -nu
}

# Keep Linux from giving the ports our services listen on to outgoing connections (it picks those from
# ip_local_port_range, 32768-60999, where many of our ports are): one that holds the port of a proxy makes
# hiddify-core or xray exit with "address already in use", and every proxy is down until it ends.
# Kept in sysctl.d for the next boot. Ports the admin reserved are kept too.
function reserve_listen_ports() {
    local conf="${HIDDIFY_PORTS_SYSCTL:-/etc/sysctl.d/hiddify-ports.conf}" key=net.ipv4.ip_local_reserved_ports
    local first last current ours others ports
    read -r first last < <(sysctl -n net.ipv4.ip_local_port_range 2>/dev/null)
    [ -n "$last" ] || return 0
    ports=$(generated_listen_ports | awk -v a="$first" -v b="$last" '$1 >= a && $1 <= b')
    [ -n "$ports" ] || return 0 # no config was rendered: leave it as it is
    # What is reserved now and is not ours from the last time: the kernel shows ports in a row as a range
    ours=$(sed -nE 's/^# ours: //p' "$conf" 2>/dev/null | tr ',' '\n')
    current=$(sysctl -n "$key" 2>/dev/null | tr ',' '\n' | awk -F- 'NF { for (p = $1; p <= ($2 ? $2 : $1); p++) print p }')
    others=$(grep -vxF -f <(printf '%s\n' "${ours:-none}") <<<"$current")
    ours=$(paste -sd, <<<"$ports")
    ports=$(printf '%s\n' "$others" "$ports" | grep . | sort -nu | paste -sd,)
    printf '# Written by hiddify-manager (reserve_listen_ports in scripts/common/utils.sh)\n# ours: %s\n%s = %s\n' "$ours" "$key" "$ports" >"$conf" 2>/dev/null
    # A container may not be allowed to change it: the services run without it, as before
    sysctl -q -w "$key=$ports" >/dev/null 2>&1 || true
}

# Who else on this server has the IKEv2 ports (strongSwan, Libreswan, ...), as "<port> <program>" lines for the panel: it
# then leaves its IKEv2 proxy out (UDP), or only its TCP fallback, since hiddify-core does not start at all when it cannot
# bind a port. The panel cannot see the programs of other users itself.
function write_foreign_ports() {
    local proto port file
    mkdir -p "$HIDDIFY_GENERATED"
    for proto in udp tcp; do
        file="$HIDDIFY_GENERATED/foreign-$proto-ports"
        for port in 500 4500; do
            [ "$proto" = tcp ] && [ "$port" = 500 ] && continue # IKEv2 over TCP has one port
            ss -Hlnp "--$proto" "sport = :$port" 2>/dev/null | grep -v '"hiddify-core"' |
                sed -nE "s/.*users:\(\(\"([^\"]+)\".*/$port \1/p; t; s/.*/$port ?/p" | head -1
        done >"$file"
        chown "$USER:hiddify-common" "$file" 2>/dev/null
        chmod 660 "$file"
    done
}

# Render xray/hiddify-core/haproxy/dns_proxy configs into $HIDDIFY_GENERATED.
# Prefers the running panel's HTTP API (no extra Python/module load); falls
# back to the CLI (spawns its own interpreter) only if the panel isn't reachable.
function dump_server_configs() {
    write_foreign_ports
    render_server_configs "$@" || return
    reserve_listen_ports # before the services start on the new ports
}

function render_server_configs() {
    # Optional comma-separated cores (xray,hiddify-core,wireguard,telemt). Empty means all.
    local cores="${1:-}"
    local query=""
    [ "$MODE" = "apply_users" ] && query="no_invalidate_cache=1"
    if [ -n "$cores" ]; then
        local enc
        enc=$(printf '%s' "$cores" | jq -sRr @uri)
        query="${query:+$query&}cores=${enc}"
    fi
    [ -n "$query" ] && query="?${query}"
    # HIDDIFY_NO_HTTP_API: the running panel is the old one (an upgrade restarts it only at the end), use the new code.
    if [ "$HIDDIFY_NO_HTTP_API" != "true" ] && hiddify-http-api "admin/dump-server-configs/${query}" >/dev/null; then
        return 0
    fi

    local flags=()
    [ "$MODE" = "apply_users" ] && flags+=(--no-invalidate-cache)
    [ -n "$cores" ] && flags+=(--cores "$cores")
    hiddify-panel-cli dump-server-configs "$HIDDIFY_GENERATED" "${flags[@]}"
}


set_files_in_folder_readable_to_hiddify_common_group() {
    # Ensure paths with spaces or special characters are handled correctly
    file=$1
    find "$file" -type d -exec chmod u+rx,g+rx,o-rwx {} \;  # Directories get rwx for owner, rw- for group
    find "$file" -type f -exec chmod 640 {} \;  # Files get rw- for owner and group
    find "$file" -exec chown :hiddify-common {} \;
    # Handle parent directories if the parent is not "hiddify-manager"
    # Resolve the absolute path of the input
    
    parent=$(realpath "$file")

    while [[ $(basename "$parent") != "hiddify-manager" && "$parent" != "/" ]]; do
        # echo "Setting permissions on $parent"
        chmod u+rx,g+rx "$parent"  # Set permissions on the parent
        chown :hiddify-common "$parent"  # Change ownership to the group
        parent=$(dirname "$parent")  # Move to the next parent directory
    done
}