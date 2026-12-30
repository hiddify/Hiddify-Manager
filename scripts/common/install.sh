#!/bin/bash
source utils.sh
SCRIPT_DIR="$(cd "$(dirname -- "$0")" && pwd)"
remove_package apache2 needrestart needrestart-session
install_package apt-transport-https apt-utils at bash-completion build-essential ca-certificates cron curl default-libmysqlclient-dev dnsutils gawk git gnupg-agent gnupg2 iproute2 iptables jq less libev-dev libevdev2 libssl-dev locales logrotate lsb-release lsof pkg-config qrencode software-properties-common sudo ubuntu-keyring wget whiptail
activate_python_venv
#python -m pip config set global.index-url https://pypi.org/simple > /dev/null
# remove_package resolvconf
# rm /etc/resolv.conf
# ln -s /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf



groupadd -f hiddify-common
usermod -aG hiddify-common root

# rm /run/resolvconf/interface/*
#echo "nameserver 8.8.8.8" >/etc/resolv.conf
#echo "nameserver 1.1.1.1" >>/etc/resolv.conf
#echo "nameserver 8.8.8.8" >/etc/resolvconf/resolv.conf.d/base
#echo "nameserver 1.1.1.1" >>/etc/resolvconf/resolv.conf.d/base
#resolvconf -u
sudo systemctl unmask --now systemd-resolved.service
systemctl enable --now systemd-resolved >/dev/null 2>&1 || true

# install requirements for change_dns.py
install_pypi_package pyyaml > /dev/null
# change_dns.py rewrites netplan for good and runs netplan apply: only when the system resolvers fail while 8.8.8.8
# itself answers. At boot (this runs from cron @reboot) the network is often not up yet: no resolver answers, and the
# server's own DNS must not be replaced (nor the network reconfigured mid-boot) for that.
if ! nslookup google.com &> /dev/null && nslookup google.com 8.8.8.8 &> /dev/null; then
    warning "DNS is not working."
    ./change_dns.py 8.8.8.8 1.1.1.1
fi


ln -sf $(pwd)/sysctl.conf /etc/sysctl.d/hiddify.conf

if [ "${MODE}" != "docker" ];then
  sysctl --system > /dev/null
fi

# IPv4 only comes from the panel setting (the env var overrides it).
if [[ -z "$ONLY_IPV4" ]]; then
    ONLY_IPV4=$(hconfig only_ipv4 2>/dev/null)
fi

# The kernel may have IPv6 off (ipv6.disable=1, or sysctl disable_ipv6=1): then there is nothing to switch, and it must stay off.
if [[ ! -d /proc/sys/net/ipv6 ]] || [[ "$(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null)" == 1 ]]; then
    ONLY_IPV4=true
    KERNEL_IPV6=false
else
    KERNEL_IPV6=true
fi

if [[ "$ONLY_IPV4" != true ]]; then
    sysctl -w net.ipv6.conf.all.disable_ipv6=0
    sysctl -w net.ipv6.conf.default.disable_ipv6=0
    sysctl -w net.ipv6.conf.lo.disable_ipv6=0

    # Only a note: an IPv6 check that fails (a slow network, an outage during the install) must not turn IPv6 off.
    # Turning it off on an interface deletes the interface's IPv6 addresses, so every later check failed too and IPv6
    # never came back by itself (a node reached only over IPv6 stayed cut off). Only the panel's setting turns it off.
    if ! curl --connect-timeout 3 -s http://ipv6.google.com >/dev/null 2>&1; then
        echo "IPv6 does not reach the internet right now; it stays on (turn on 'IPv4 only' in the panel to switch it off)"
    fi
fi

INT_STAT=0
INT_STAT_STR='Enable'
if [[ "$ONLY_IPV4" == true ]]; then
    INT_STAT=1
    INT_STAT_STR="Disable"
fi

declare -a excluded_interfaces=("warp" "lo")

if [[ "$KERNEL_IPV6" == true ]]; then
for interface_name in $(ip link | awk -F': ' '$2 ~ /^[[:alnum:]]+$/ {print $2}'); do
    if [[ " ${excluded_interfaces[@]} " =~ " ${interface_name} " ]]; then
        continue
    fi

    # Disable IPv6 for the current interface
    sysctl -q -w "net.ipv6.conf.$interface_name.disable_ipv6=$INT_STAT"

    if [ $? -eq 0 ]; then
        echo "IPv6 ${INT_STAT_STR}d for $interface_name"
    else
        echo "Failed to $INT_STAT_STR IPv6 for $interface_name"
    fi
done
fi

bash google-bbr.sh > /dev/null


echo "@reboot root /opt/hiddify-manager/scripts/install.sh --no-gui --no-log >> /opt/hiddify-manager/data/log/reboot.log 2>&1" >/etc/cron.d/hiddify_reinstall_on_reboot
mv /etc/cron.d/hiddify_daily_memory_release /etc/cron.d/hiddify_daily > /dev/null 2>&1 || true
echo "@daily root /opt/hiddify-manager/scripts/common/daily_actions.sh >> /opt/hiddify-manager/data/log/daily_actions.log 2>&1" >/etc/cron.d/hiddify_daily
service cron reload >/dev/null 2>&1 || true

if [ "${MODE}" != "docker" ];then
  localectl set-locale LANG=C.UTF-8 >/dev/null 2>&1 || true
fi

update-locale LANG=C.UTF-8 >/dev/null 2>&1 || true

# Overwrite (do not append) so repeated installs do not duplicate the sudoers line.
echo "hiddify-panel ALL=(root) NOPASSWD: /opt/hiddify-manager/scripts/common/commander.py" >/etc/sudoers.d/hiddify
chmod 440 /etc/sudoers.d/hiddify

chmod +x /opt/hiddify-manager/scripts/hiddify
ln -sf /opt/hiddify-manager/scripts/hiddify /usr/bin/hiddify
mkdir -p /etc/bash_completion.d /etc/profile.d
ln -sf /opt/hiddify-manager/scripts/hiddify-completion.bash /etc/bash_completion.d/hiddify
ln -sf /opt/hiddify-manager/scripts/hiddify-profile.sh /etc/profile.d/hiddify.sh
if [ -f "$HOME/.bashrc" ] && ! grep -qF 'hiddify-completion.bash' "$HOME/.bashrc"; then
    echo '[ -f /opt/hiddify-manager/scripts/hiddify-completion.bash ] && . /opt/hiddify-manager/scripts/hiddify-completion.bash' >>"$HOME/.bashrc"
fi

# Ubuntu 24 often has no rpcbind: a bare `systemctl disable` exits 1 and painted
# "Common tools" red even though the install is fine. Only touch units that exist.
if systemctl cat rpcbind.socket >/dev/null 2>&1; then
  systemctl disable --now rpcbind.socket >/dev/null 2>&1 || true
fi
if systemctl cat rpcbind.service >/dev/null 2>&1; then
  systemctl disable --now rpcbind >/dev/null 2>&1 || true
fi

