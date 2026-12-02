#!/usr/bin/env bash
# E2-1 netns 拓撲（2026-12-02 於專題 VM 6.8.0-151 驗證）
#
# 用法：sudo bash scripts/e2/setup_netns.sh {loopback|veth|netkit|down|status}
#
# 拓撲（veth / netkit）：
#   [e2-cli] e2c1 10.201.1.2 ── e2h1 10.201.1.1 [root ns 路由轉送] e2h2 10.201.2.1 ── e2c2 10.201.2.2 [e2-srv]
#   client 在 e2-cli 執行 netperf，server 在 e2-srv 執行 netserver。
#   這是 Cilium「Pod 接到 host、host 轉送」的最小模型；
#   netkit 模式此處不掛 BPF（預設 policy forward），用來和 veth 做同條件對照。
# loopback：只建 e2-srv，client 與 server 都在 e2-srv 內走 127.0.0.1
#           （另有一張 dummy 網卡 e2d0，僅供 netperf 解析位址，不承載流量）。
set -euo pipefail

IPNK=/usr/local/bin/ip-netkit   # A 的 install.sh 裝的 iproute2 6.8（系統 ip 不支援 netkit）
CLI=e2-cli
SRV=e2-srv
STATE=/run/e2-netns.ip_forward  # 記住原本的 ip_forward，down 時還原

(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }

down() {
    ip netns del "$CLI" 2>/dev/null || true
    ip netns del "$SRV" 2>/dev/null || true
    # 刪掉 host 端即會連同 peer 一起刪除（veth 與 netkit 皆同）
    ip link del e2h1 2>/dev/null || true
    ip link del e2h2 2>/dev/null || true
    if [[ -f $STATE ]]; then
        sysctl -qw net.ipv4.ip_forward="$(cat "$STATE")"
        rm -f "$STATE"
    fi
}

make_pair() {  # make_pair MODE HOSTDEV NSDEV NETNS
    local mode=$1 hdev=$2 cdev=$3 ns=$4
    case $mode in
        veth)   ip link add "$hdev" type veth peer name "$cdev" ;;
        netkit) "$IPNK" link add "$hdev" type netkit peer name "$cdev" ;;  # 預設 mode l3、policy forward
    esac
    ip link set "$cdev" netns "$ns"
}

wire() {  # wire MODE IDX NETNS
    local mode=$1 i=$2 ns=$3
    make_pair "$mode" "e2h$i" "e2c$i" "$ns"
    ip addr add "10.201.$i.1/24" dev "e2h$i"
    ip link set "e2h$i" up
    ip -n "$ns" addr add "10.201.$i.2/24" dev "e2c$i"
    ip -n "$ns" link set "e2c$i" up
    ip -n "$ns" route add default via "10.201.$i.1" dev "e2c$i"
}

up() {
    local mode=$1
    down
    ip netns add "$SRV"
    ip -n "$SRV" link set lo up
    if [[ $mode == loopback ]]; then
        # netperf 用 getaddrinfo(AI_ADDRCONFIG) 解析位址：netns 內沒有非 loopback 的
        # IPv4 位址時，連 127.0.0.1 都會回 "Name or service not known"。
        # 加一張 dummy 網卡只為滿足這個檢查，量測流量仍走 lo。
        ip -n "$SRV" link add e2d0 type dummy
        ip -n "$SRV" addr add 10.201.9.1/32 dev e2d0
        ip -n "$SRV" link set e2d0 up
        echo "CLIENT_NS=$SRV TARGET=127.0.0.1"
        return
    fi
    ip netns add "$CLI"
    ip -n "$CLI" link set lo up
    sysctl -n net.ipv4.ip_forward > "$STATE"
    sysctl -qw net.ipv4.ip_forward=1
    wire "$mode" 1 "$CLI"
    wire "$mode" 2 "$SRV"
    # 互通檢查
    ip netns exec "$CLI" ping -c 3 -W 1 10.201.2.2
    echo "CLIENT_NS=$CLI TARGET=10.201.2.2"
}

status() {
    "$IPNK" -d link show e2h1 2>/dev/null || true
    "$IPNK" -d link show e2h2 2>/dev/null || true
    for ns in "$CLI" "$SRV"; do
        echo "== $ns"; ip -n "$ns" -br addr 2>/dev/null || true
    done
}

case ${1:-} in
    loopback|veth|netkit) up "$1" ;;
    down)   down ;;
    status) status ;;
    *) echo "用法：sudo bash $0 {loopback|veth|netkit|down|status}" >&2; exit 2 ;;
esac
