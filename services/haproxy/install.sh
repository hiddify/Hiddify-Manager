source /opt/hiddify-manager/scripts/common/utils.sh
rm -rf *.template
if is_installed sniproxy; then
    # systemctl kill hiddify-sniproxy > /dev/null 2>&1
    systemctl stop hiddify-sniproxy >/dev/null 2>&1
    systemctl disable hiddify-sniproxy >/dev/null 2>&1
    pkill -9 sniproxy >/dev/null 2>&1
fi

# Series 3.4 from haproxy.com (AWS-LC). Need >= 3.4.6 for the mux_quic RESET_STREAM
# crash fix (#5576 / upstream #3505); pin the floor to the current patch in that series.
HAPROXY_SERIES=3.4
HAPROXY_MIN_VERSION=3.4.7
# Only an installed one: a removed package still has a version
haproxy_version() { dpkg-query -W -f='${db:Status-Abbrev} ${Version}' haproxy-awslc 2>/dev/null | awk '$1 == "ii" {print $2}'; }
installed_ver=$(haproxy_version)
need_install=0
if [ -z "$installed_ver" ]; then
    need_install=1
elif ! dpkg --compare-versions "$installed_ver" ge "$HAPROXY_MIN_VERSION"; then
    echo "haproxy-awslc $installed_ver is below $HAPROXY_MIN_VERSION (QUIC crash fix); upgrading"
    need_install=1
fi

if [ "$need_install" = 1 ]; then
    CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
    REPO_TAG="ha${HAPROXY_SERIES//./}"

    echo "Adding HAProxy repo for ${CODENAME} (haproxy-${HAPROXY_SERIES})"
    install -d -m 0755 /usr/share/keyrings
    # Aside first: a failed download left an empty key, and with it every `apt-get update` reports the repository as not signed
    HAPROXY_KEY=/usr/share/keyrings/HAPROXY-key-community.asc
    if curl_nat64 -fsSL --retry 2 --connect-timeout 15 -o "$HAPROXY_KEY.new" https://pks.haproxy.com/linux/community/RPM-GPG-KEY-HAProxy && [ -s "$HAPROXY_KEY.new" ]; then
        chmod 644 "$HAPROXY_KEY.new" && mv -f "$HAPROXY_KEY.new" "$HAPROXY_KEY"
    else
        rm -f "$HAPROXY_KEY.new"
        [ -s "$HAPROXY_KEY" ] || error "Could not download HAProxy's signing key from pks.haproxy.com"
    fi
    HAPROXY_LIST=/etc/apt/sources.list.d/haproxy.list
    if [ -s "$HAPROXY_KEY" ]; then
        echo "deb [signed-by=$HAPROXY_KEY] https://www.haproxy.com/download/haproxy/performance/ubuntu/${REPO_TAG} ${CODENAME} main" >"$HAPROXY_LIST"
    else
        rm -f "$HAPROXY_LIST"
    fi
    with_lock apt apt-get -o DPkg::Lock::Timeout=900 update -qq
    echo "Installing haproxy-awslc (>= ${HAPROXY_MIN_VERSION})"
    if [ -n "$installed_ver" ]; then
        # install_package skips a package installed at any version: the old one would stay, and every boot would come
        # back here (key download, apt-get update) for nothing
        with_lock apt apt-get -o DPkg::Lock::Timeout=900 install -y --only-upgrade haproxy-awslc
    else
        install_package "haproxy-awslc"
    fi
else
    echo "haproxy-awslc $installed_ver is already installed (>= ${HAPROXY_MIN_VERSION})"
fi
systemctl kill haproxy >/dev/null 2>&1
systemctl stop haproxy >/dev/null 2>&1
systemctl disable haproxy >/dev/null 2>&1

ln -sf $(pwd)/hiddify-haproxy.service /etc/systemd/system/hiddify-haproxy.service
systemctl enable hiddify-haproxy.service

installed_ver=$(haproxy_version)
if [ -z "$installed_ver" ]; then
    error "HAProxy is not installed (see above)"
    exit 1
elif ! dpkg --compare-versions "$installed_ver" ge "$HAPROXY_MIN_VERSION"; then
    warning "HAProxy could not be upgraded to ${HAPROXY_MIN_VERSION}; $installed_ver stays"
fi
