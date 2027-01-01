source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/scripts/common/package_manager.sh
rm -rf configs/*.template

# latest= #$(get_release_version hiddify-hiddify-core)
version="" #use specific version if needed otherwise it will use the latest



# packages.db (data/) outlives services/: force the download when the binary is gone, otherwise download_package says
# "already downloaded" and the tar below has no archive to unpack.
force=""
is_installed ./hiddify-core || force=force
if download_package hiddify-core sb.tar.gz "$version" $force; then
    tar -xzf sb.tar.gz  || exit 1
    cp -rf hiddify-core-*/. . || exit 2  # -r: the archive has a lib/ folder too
    # The archive too (~29 MB): the recorded version (set_installed_version below), not the file, skips the next download.
    # (This line removed a nonexistent sb.zip and failed on every run: no symlink, no recorded version, no tor.)
    rm -rf sb.tar.gz hiddify-core-*/ || exit 3
    chown root:root hiddify-core || exit 4
    chmod +x hiddify-core || exit 5
    ln -sf /opt/hiddify-manager/services/hiddify-core/hiddify-core /usr/bin/hiddify-core || exit 6
    rm geosite.db 2>/dev/null 
    set_installed_version hiddify-core $version
elif ! is_installed ./hiddify-core; then
    error "hiddify-core could not be downloaded (see above)"
    exit 1
fi

# hiddify-core starts this program itself for the Tor outbound.
# From Tor's own repository: Ubuntu's package stays several (security) releases behind.
TOR_MIN_VERSION=0.4.9.18
TOR_KEY_FINGERPRINT=A3C4F0F979CAA22CDBA8F512EE8CBC9E886DDD89
TOR_KEYRING=/usr/share/keyrings/deb.torproject.org-keyring.gpg # the keyring package below keeps this file up to date
TOR_LIST=/etc/apt/sources.list.d/tor.list

function add_tor_repo() {
    local codename key
    codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
    install_package curl gnupg ca-certificates
    key=$(mktemp) || return 1
    if ! curl -fsSL --retry 2 --connect-timeout 15 --max-time 60 -o "$key" "https://deb.torproject.org/torproject.org/${TOR_KEY_FINGERPRINT}.asc" ||
        ! gpg --batch --show-keys --with-colons "$key" 2>/dev/null | grep -q "^fpr:.*:${TOR_KEY_FINGERPRINT}:"; then
        rm -f "$key"
        return 1
    fi
    install -d -m 0755 /usr/share/keyrings
    gpg --batch --yes --dearmor -o "$TOR_KEYRING" "$key" && chmod 644 "$TOR_KEYRING" || { rm -f "$key"; return 1; }
    rm -f "$key"
    echo "deb [arch=$(dpkg --print-architecture) signed-by=$TOR_KEYRING] https://deb.torproject.org/torproject.org $codename main" >"$TOR_LIST"
    # Only this list: a broken list of another program must not stop Tor
    with_lock apt apt-get -o DPkg::Lock::Timeout=900 -o APT::Update::Error-Mode=any update -qq \
        -o Dir::Etc::sourcelist="$TOR_LIST" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0
}

tor_ver=$(dpkg-query -W -f='${Version}' tor 2>/dev/null || true)
if [ -z "$tor_ver" ] || ! dpkg --compare-versions "$tor_ver" ge "$TOR_MIN_VERSION"; then
    echo "Installing Tor (>= ${TOR_MIN_VERSION}) from deb.torproject.org; installed: ${tor_ver:-none}"
    if add_tor_repo &&
        with_lock apt apt-get -o DPkg::Lock::Timeout=900 install -y --no-install-recommends tor deb.torproject.org-keyring; then
        # Ubuntu's automatic security updates do not cover other repositories unless they are listed
        echo 'Unattended-Upgrade::Origins-Pattern { "origin=TorProject"; };' >/etc/apt/apt.conf.d/52hiddify-tor
    else
        # No access to torproject.org, or no build for this system: never leave a list that breaks `apt-get update`
        echo "Tor's repository is not usable here; keeping the system's own Tor package"
        rm -f "$TOR_LIST"
        install_package tor
    fi
fi
systemctl disable --now tor 2>/dev/null || true
