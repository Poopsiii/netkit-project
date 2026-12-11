#!/usr/bin/env bash
# E5 跨 VM 拓撲（第一階段 host／veth／netkit 不掛 BPF；第二階段 veth-bpf／netkit-bpf）
#
# 用法：sudo bash scripts/e5/setup_e5.sh NODE MODE
#   NODE = 1（client，192.168.50.1）｜2（server，192.168.50.2）
#   MODE = host｜veth｜netkit｜veth-bpf｜netkit-bpf｜down｜status｜stats
#   兩台 VM 都要用相同 MODE 各執行一次（node1 跑 1、node2 跑 2）。
#
# 拓撲：
#   host：   [VM1 root ns] 192.168.50.1 ═ 實驗網卡 ═ 192.168.50.2 [VM2 root ns]
#   veth／netkit：
#   [e5-cli] e5c 10.202.1.2 ─ e5h ─[VM1 路由]═ 實驗網卡 ═[VM2 路由]─ e5h ─ e5c 10.202.2.2 [e5-srv]
#   veth-bpf／netkit-bpf：拓撲同上，另外掛 bpf/e5_redirect.bpf.c，收包由網卡直接
#   redirect_peer 進 namespace、發包直接 redirect_neigh 到網卡，跳過 root ns 路由。
#   須先以一般使用者執行 make -C scripts/e5/bpf。stats 顯示各路徑的封包計數。
#
# 實驗網卡：VMware 的 LAN Segment 網卡。腳本自動挑出「有實體裝置、且不是預設路由」
# 的那張網卡，所以從 e1000 換成 vmxnet3、介面名稱改變也不用改腳本。
# 腳本會寫入 /etc/NetworkManager/conf.d/99-e5-net.conf，讓 NetworkManager 永久不管理
# 這張網卡（否則它會一直對沒有 DHCP 的 LAN Segment 要 IP，跳出連線失敗通知），
# 再設定 192.168.50.NODE/24（IP 不會永久保存，重開機後再執行一次腳本即可）。
# 網卡為 e1000 時另外關閉 TSO／GSO：2026-12-04 實測開著時 5 秒 STREAM 重傳 101 次、
# 十次結果相差 57 倍；關閉後五次皆約 2.0 Gbit/s。
# 網卡為 vmxnet3 時把 RSS 收包全部導到佇列 0：2026-12-04 實測 4 個佇列時，veth／netkit
# 的 STREAM 依連線被分到哪個佇列（CPU）而分成約 4 與 8–11 Gbit/s 兩群；導到單一佇列後
# 5 次中 4 次為 4.1–4.4 Gbit/s，與 host 相近。TSO 等 offload 維持 vmxnet3 預設。
set -euo pipefail

IPNK=/usr/local/bin/ip-netkit
STATE=/run/e5-netns.ip_forward
BPF_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/bpf" && pwd)
PIN=/sys/fs/bpf/e5

usage() { echo "用法：sudo bash $0 {1|2} {host|veth|netkit|veth-bpf|netkit-bpf|down|status|stats}" >&2; exit 2; }
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }

node=${1:-}; mode=${2:-}
case $node in
    1) peer=2; ns=e5-cli ;;
    2) peer=1; ns=e5-srv ;;
    *) usage ;;
esac

find_nic() {
    local def nics=() d n
    def=$(ip -4 route show default | awk '{print $5; exit}')
    for d in /sys/class/net/*; do
        n=${d##*/}
        if [[ -e $d/device && $n != "$def" ]]; then nics+=("$n"); fi
    done
    if (( ${#nics[@]} != 1 )); then
        echo "找不到唯一的實驗網卡（預設路由走 ${def:-無}，候選：${nics[*]:-無}）" >&2
        exit 1
    fi
    echo "${nics[0]}"
}

NM_CONF=/etc/NetworkManager/conf.d/99-e5-net.conf

nm_release() {  # 讓 NetworkManager 永久不管理實驗網卡（以 MAC 指定，換網卡類型後仍有效）
    local mac
    mac=$(cat "/sys/class/net/$nic/address")
    if [[ -d ${NM_CONF%/*} ]] && ! grep -qs "mac:$mac" "$NM_CONF"; then
        printf '# E5 實驗網卡（LAN Segment），不由 NetworkManager 管理\n[keyfile]\nunmanaged-devices=mac:%s\n' \
            "$mac" > "$NM_CONF"
        nmcli general reload conf 2> /dev/null || systemctl reload NetworkManager 2> /dev/null || true
        echo "已設定 NetworkManager 不管理 $nic（$mac）：$NM_CONF"
    fi
    if command -v nmcli > /dev/null; then nmcli device set "$nic" managed no 2> /dev/null || true; fi
}

nic_offload() {  # 依網卡類型調整，讓量測可重現（原因見檔頭說明）
    local driver
    driver=$(ethtool -i "$nic" | awk '/^driver:/{print $2}')
    case $driver in
        e1000)
            ethtool -K "$nic" tso off gso off
            echo "e1000：已關閉 $nic 的 TSO／GSO（VMware 模擬的 e1000 開 TSO 時 STREAM 大量重傳、極不穩定）"
            ;;
        vmxnet3)
            # Linux 6.8 的 vmxnet3 不支援 ethtool -L 改佇列數，改用 RSS 對照表把收包全導到佇列 0。
            # vmxnet3 每次啟用網卡都會把對照表重設為預設值，所以必須在網卡啟用後才設定（見 nic_up）。
            ethtool -X "$nic" equal 1
            local rss
            if ! rss=$(ethtool -x "$nic") || ! awk '
                $1 ~ /^[0-9]+:$/ {
                    for (i = 2; i <= NF; i++) {
                        entries++
                        if ($i !~ /^0$/) bad = 1
                    }
                }
                END { exit (entries == 0 || bad) }
            ' <<< "$rss"; then
                echo "vmxnet3：無法確認 $nic 的 RSS 對照表全部導向佇列 0" >&2
                exit 1
            fi
            echo "vmxnet3：已將 $nic 的 RSS 收包全部導到佇列 0（已確認對照表全為 0）"
            ;;
    esac
}

nic_up() {
    nic=$(find_nic)
    nm_release
    ip link set "$nic" up  # 先啟用：vmxnet3 啟用時會重設 RSS 對照表
    nic_offload
    if ! ip -4 addr show dev "$nic" | grep -q "192.168.50.$node/24"; then
        ip addr flush dev "$nic"
        ip addr add "192.168.50.$node/24" dev "$nic"
    fi
}

bpf_down() { rm -rf "$PIN"; }  # 刪掉釘選的 link 即卸除所有 E5 BPF 程式

bpf_up() {  # bpf_up veth|netkit
    local f
    for f in e5_bpf e5_redirect.bpf.o; do
        [[ -e $BPF_DIR/$f ]] || { echo "缺少 $BPF_DIR/$f，請先以一般使用者執行：make -C scripts/e5/bpf" >&2; exit 1; }
    done
    "$BPF_DIR/e5_bpf" attach "$BPF_DIR/e5_redirect.bpf.o" "$1" "$nic" e5h \
        "10.202.$node.0" "10.202.$peer.0" || { bpf_down; echo "BPF 掛載失敗，已卸除" >&2; exit 1; }
}

ns_down() {
    bpf_down
    ip netns del "$ns" 2> /dev/null || true
    ip link del e5h 2> /dev/null || true
    ip route del "10.202.$peer.0/24" 2> /dev/null || true
    if [[ -f $STATE ]]; then
        sysctl -qw net.ipv4.ip_forward="$(cat "$STATE")"
        rm -f "$STATE"
    fi
}

ns_up() {  # ns_up veth|netkit
    ns_down
    ip netns add "$ns"
    ip -n "$ns" link set lo up
    case $1 in
        veth)   ip link add e5h type veth peer name e5c ;;
        netkit) "$IPNK" link add e5h type netkit peer name e5c ;;  # 預設 mode l3、policy forward
    esac
    ip link set e5c netns "$ns"
    ip addr add "10.202.$node.1/24" dev e5h
    ip link set e5h up
    ip -n "$ns" addr add "10.202.$node.2/24" dev e5c
    ip -n "$ns" link set e5c up
    ip -n "$ns" route add default via "10.202.$node.1" dev e5c
    ip route add "10.202.$peer.0/24" via "192.168.50.$peer" dev "$nic"
    [[ -f $STATE ]] || sysctl -n net.ipv4.ip_forward > "$STATE"
    sysctl -qw net.ipv4.ip_forward=1
}

status() {
    nic=$(find_nic)
    echo "實驗網卡：$nic，driver：$(ethtool -i "$nic" | awk '/^driver:/{print $2}')"
    ip -br addr show dev "$nic"
    "$IPNK" -d link show e5h 2> /dev/null | sed -n '1p;3p' || true
    ip -n "$ns" -br addr 2> /dev/null || true
    if [[ -d $PIN ]]; then echo "已掛載的 E5 BPF：$(ls "$PIN" | tr '\n' ' ')"; else echo "未掛載 E5 BPF"; fi
}

case $mode in
    host)
        nic_up; ns_down
        echo "實驗網卡 $nic 已設定 192.168.50.$node/24"
        if [[ $node == 1 ]]; then echo "CLIENT_NS=- TARGET=192.168.50.2"; fi
        ;;
    veth|netkit)
        nic_up; ns_up "$mode"
        echo "$mode 拓撲完成（$ns，10.202.$node.2）。另一台也設定好後，用下列指令測試互通："
        echo "  sudo ip netns exec $ns ping -c 3 10.202.$peer.2"
        if [[ $node == 1 ]]; then echo "CLIENT_NS=e5-cli TARGET=10.202.2.2"; fi
        ;;
    veth-bpf|netkit-bpf)
        nic_up; ns_up "${mode%-bpf}"; bpf_up "${mode%-bpf}"
        echo "$mode 拓撲完成（$ns，10.202.$node.2）。另一台也設定好後，用下列指令測試互通："
        echo "  sudo ip netns exec $ns ping -c 3 10.202.$peer.2"
        if [[ $node == 1 ]]; then echo "CLIENT_NS=e5-cli TARGET=10.202.2.2"; fi
        ;;
    down)   ns_down ;;
    status) status ;;
    stats)  "$BPF_DIR/e5_bpf" stats ;;
    *) usage ;;
esac
