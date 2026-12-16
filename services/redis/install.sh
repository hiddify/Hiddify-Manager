source /opt/hiddify-manager/scripts/common/utils.sh
source /opt/hiddify-manager/services/redis/utils.sh
cd "$(dirname -- "$0")"

if ! is_installed redis-server; then
    add-apt-repository -y universe
    install_package redis-server
fi

# STOP any running system redis first to avoid a window without a password
systemctl disable --now redis-server >/dev/null 2>&1 || true
# ...and any other redis-server left running, but never Hiddify's own (hiddify-redis.service): it shares the name, and
# a kill -9 loses what it has not saved yet (the usage counters); this runs on every boot and update
for pid in $(pgrep -x redis-server); do
    grep -q 'hiddify-redis\.service' "/proc/$pid/cgroup" 2>/dev/null || kill -9 "$pid" 2>/dev/null || true
done

ensure_redis_data_dirs

if [ -f dump.rdb ] && [ ! -f "$HIDDIFY_DATA/redis/dump.rdb" ]; then
    mv dump.rdb "$HIDDIFY_DATA/redis/dump.rdb"
    chown redis:redis "$HIDDIFY_DATA/redis/dump.rdb"
fi

# Password + live conf: create once; --sync repairs requirepass (install-only changes)
ensure_redis_data --sync "$(pwd)/redis.conf"

ln -sf "$(pwd)/hiddify-redis.service" /etc/systemd/system/hiddify-redis.service >/dev/null 2>&1
systemctl daemon-reload >/dev/null 2>&1 || true
systemctl enable hiddify-redis

