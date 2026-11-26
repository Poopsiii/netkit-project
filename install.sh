#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
    printf '請用 Ubuntu 的一般帳號執行 bash install.sh，腳本會在需要時使用 sudo。\n' >&2
    exit 1
fi

source /etc/os-release
if [[ $ID != ubuntu || $VERSION_ID != 24.04 || $(systemd-detect-virt --vm) != vmware ]]; then
    printf '請在專題指定的 VMware Ubuntu 24.04 VM 執行。\n' >&2
    exit 1
fi

kernel=$(uname -r)
if ! dpkg --compare-versions "${kernel%%-*}" ge 6.8; then
    printf '目前核心 %s，請先在目標 VM 啟動 Linux 6.8 或更新版本。\n' "$kernel" >&2
    exit 1
fi

sudo -v
sudo apt-get update
sudo apt-get install -y software-properties-common
sudo add-apt-repository -y --no-update universe
sudo add-apt-repository -y --no-update multiverse
sudo apt-get update
printf 'iperf3 iperf3/start_daemon boolean false\n' | sudo debconf-set-selections
sudo apt-get install -y \
    git curl ca-certificates open-vm-tools \
    netperf iperf3 bpftrace wrk redis-tools \
    iproute2 iptables conntrack socat ethtool jq sysstat \
    clang llvm libbpf-dev libelf-dev zlib1g-dev \
    build-essential pkg-config libmnl-dev libcap-dev libtirpc-dev xz-utils \
    linux-tools-common "linux-tools-$kernel" "linux-headers-$kernel" \
    python3 python3-matplotlib

# Ubuntu 24.04 的系統 ip 保留給系統服務，另裝專題使用的 ip-netkit。
version=6.8.0
archive="iproute2-$version.tar.xz"
sha256=03a6cca3d71a908d1f15f7b495be2b8fe851f941458dc4664900d7f45fcf68ce
workdir=$(mktemp -d)
trap 'rm -rf -- "$workdir"' EXIT
(
    cd "$workdir"
    curl --fail --location --retry 3 --output "$archive" \
        "https://www.kernel.org/pub/linux/utils/net/iproute2/$archive"
    printf '%s  %s\n' "$sha256" "$archive" | sha256sum --check
    tar -xf "$archive"
    cd "iproute2-$version"
    make -j "$(nproc)" SUBDIRS='lib ip'
    sudo install -m 0755 ip/ip /usr/local/bin/ip-netkit
)

printf '\nUbuntu %s，核心 %s\n' "$VERSION_ID" "$kernel"
netperf -V
iperf3 --version
bpftrace --version
dpkg-query -W wrk
/usr/local/bin/ip-netkit -Version
sudo unshare --net -- bash -e -c '
    /usr/local/bin/ip-netkit link add e1nk0 type netkit peer name e1nk1
    /usr/local/bin/ip-netkit -details link show dev e1nk0
'
printf '\n已建立並確認 netkit 裝置。暫用的網路命名空間在程序結束時清除。\n'
