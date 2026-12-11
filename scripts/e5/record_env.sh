#!/usr/bin/env bash
# E5 正式量測：記錄這台 VM 的環境（在 setup_e5.sh 設定好之後執行，才看得到 offload／RSS 設定）
#
# 用法：sudo bash scripts/e5/record_env.sh OUT_DIR NODE
#   例：sudo bash scripts/e5/record_env.sh results/final/e5-vmxnet3 1
# 輸出：OUT_DIR/environment-vmNODE.txt，同時印在畫面上。
# Windows 主機端（Monitor Mode、電源設定等）另外記錄在 environment-host.txt。
set -euo pipefail

out=${1:?用法：sudo bash record_env.sh OUT_DIR NODE}
node=${2:?用法：sudo bash record_env.sh OUT_DIR NODE}
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)

def=$(ip -4 route show default | awk '{print $5; exit}')
nic=
for d in /sys/class/net/*; do
    n=${d##*/}
    if [[ -e $d/device && $n != "$def" ]]; then nic=$n; fi
done
[[ -n $nic ]] || { echo "找不到實驗網卡" >&2; exit 1; }

mkdir -p "$out"
file="$out/environment-vm$node.txt"
{
    echo "recorded_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "node=$node"
    echo "git_commit=$(git -C "$root" rev-parse --short HEAD)"
    echo "hostname=$(hostname)"
    echo "kernel=$(uname -r)"
    echo "vcpu=$(nproc)"
    grep MemTotal /proc/meminfo
    echo "nic=$nic"
    ethtool -i "$nic" | grep -E '^(driver|version):'
    echo "--- offload ---"
    ethtool -k "$nic" | grep -E '^(tcp-segmentation-offload|generic-segmentation-offload|generic-receive-offload|large-receive-offload):'
    echo "--- rx queues / RSS ---"
    ethtool -l "$nic" 2>&1 | sed -n '/Current/,$p' || true
    ethtool -x "$nic" 2>&1 | head -6 || true
    echo "--- tools ---"
    netperf -V 2>&1 | head -1
    /usr/local/bin/ip-netkit -V 2>&1 | head -1
    dpkg-query -W -f='libbpf ${Version}\n' libbpf1 2>/dev/null || true
    clang --version 2>&1 | head -1
    bpftrace --version 2>&1 | head -1
    echo "net.ipv4.ip_forward=$(sysctl -n net.ipv4.ip_forward)"
} | tee "$file"

if [[ -n ${SUDO_USER:-} ]]; then chown "$SUDO_USER:" "$out" "$file"; fi
echo "已寫入 $file"
