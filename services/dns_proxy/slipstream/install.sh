source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/scripts/common/package_manager.sh

# https://github.com/EndPositive/slipstream
# Package name expected in packages.lock once pinned; soft-fail if missing.
force=""
[[ -x ./slipstream-server ]] || force=force
if download_package slipstream slipstream-server "" $force; then
    chmod +x slipstream-server
    set_installed_version slipstream
elif [[ ! -x ./slipstream-server ]]; then
    warning "WARNING: slipstream-server binary not installed (add slipstream to packages.lock)"
fi
chown dns_proxy:dns_proxy slipstream-server 2>/dev/null || true

# slipstream-server will not start without a TLS certificate (it looks for certs/cert.pem and certs/key.pem
# and exits 255). Clients do not pin it, so one self-signed pair per server is enough. It lives here, not in
# generated/, because the panel rewrites generated/dns_proxy on every apply.
mkdir -p certs
if [[ ! -s certs/cert.pem || ! -s certs/key.pem ]]; then
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 \
        -subj "/CN=slipstream" -keyout certs/key.pem -out certs/cert.pem >/dev/null 2>&1 ||
        warning "WARNING: could not create the slipstream certificate"
fi
chown -R root:dns_proxy certs 2>/dev/null || true
chmod 750 certs && chmod 640 certs/*.pem 2>/dev/null || true
