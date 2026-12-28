# WARP helpers — source after scripts/common/utils.sh

function ensure_warp_data_links() {
    # Move permanent WARP account/config files into data/ and symlink them back.
    # A fresh real file in svc_dir (e.g. after wgcf register) replaces the data/ copy —
    # otherwise a broken account in data/ is kept forever and the new register is deleted.
    local kind="${1:?}"
    local svc_dir="${2:-.}"
    local data="$HIDDIFY_DATA/services/warp/$kind"
    mkdir -p "$data"
    chmod 700 "$data" # account keys and tokens
    local f src dst
    for f in wgcf-account.toml wgcf-account.toml.backup warp.conf wgcf-profile.conf config.json config.json.backup; do
        src="$svc_dir/$f"
        dst="$data/$f"
        if [ -f "$src" ] && [ ! -L "$src" ]; then
            mv -f "$src" "$dst"
        fi
        if [ -e "$dst" ]; then
            ln -sfn "$dst" "$src"
        fi
    done
}

# True when the kernel has IPv6 on and it reaches the internet.
function warp_host_has_ipv6() {
    [ -d /proc/sys/net/ipv6 ] || return 1
    [ "$(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null)" = 1 ] && return 1
    # timeout: before curl 7.88 its own limits do not cover the name lookup
    timeout 3 curl --connect-timeout 1 -s https://v6.ident.me/ >/dev/null 2>&1
}

# curl through the WARP interface and nothing else ("if!": never a host name; no proxy of the environment).
function warp_curl() {
    timeout 6 curl -4 -sS --noproxy '*' --interface 'if!warp' "$@" 2>/dev/null
}

# Cloudflare's own view of a request through the WARP interface; fails unless it says that it came through WARP.
function warp_fetch_trace() {
    local url trace
    for url in "https://www.cloudflare.com/cdn-cgi/trace" "https://1.1.1.1/cdn-cgi/trace"; do
        if trace=$(warp_curl -f --connect-timeout 2 --max-time 4 "$url") &&
            grep -qE '^warp=(on|plus)$' <<<"$trace"; then
            printf '%s\n' "$trace"
            return 0
        fi
    done
    return 1
}

# Is the WARP interface up and working?
function warp_real_test() {
    if warp_fetch_trace >/dev/null; then
        success "WARP is WORKING!"
        return 0
    fi
    info "WARP is not working (yet)"
    return 1
}
