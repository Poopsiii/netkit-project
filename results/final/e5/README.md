# E5 雙 VM 正式量測

成員 B 於 2026-12-11 在自己的 Windows 11 筆電（i7-13620H、16 執行緒、24 GB RAM）上量測。VMware Workstation 26.0.1，兩台 VM 皆為 **Monitor Mode CPL0**（Windows 已關閉 Hyper-V／VBS），Ubuntu 24.04、Linux 6.8.0-151、4 vCPU、4 GB RAM。兩台以 LAN Segment `e5-net` 的第二張網卡相連，依序量測 vmxnet3（07:46–08:07 UTC）與 e1000（08:13–08:33 UTC）。每種網卡 5 種模式，每個條件 10 次、每次 10 秒，netperf／netserver 以 `-T 1,1` 綁在 CPU 1。

> 與 E2–E4 的差異：A 的量測機為 ULM，E5 為 CPL0；主機與 VM 記憶體也不同。E5 不與 E2–E4 的絕對數值直接比較，只比較同一批內各模式的相對差異。

- 原始資料：[e5-vmxnet3](../e5-vmxnet3/)、[e5-e1000](../e5-e1000/)（各 10 份 CSV、4 份 backlog 計數、`summary.md`）
- 環境紀錄：各資料夾的 `environment-host.txt`（Windows 端）、`environment-vm1.txt`、`environment-vm2.txt`
- 圖：[e5-nic-bpf.png](e5-nic-bpf.png)
- 方法與開發過程：[docs/e5-log.md](../../../docs/e5-log.md)；步驟：[scripts/e5/README.md](../../../scripts/e5/README.md)

## 量測條件

- 模式：host（兩台 root ns 直接互連）、veth、netkit（不掛 BPF，經 root ns 路由轉送）、veth-bpf、netkit-bpf（網卡 tcx ingress `bpf_redirect_peer` 收包；netkit peer 程式或 veth host 端 tcx ingress `bpf_redirect_neigh` 發包）。
- 工作負載：TCP_RR 64 B、TCP_STREAM 16384 B，單連線。
- e1000：關閉 TSO／GSO（開啟時大量重傳）。vmxnet3：RSS 收包全導到佇列 0（`ethtool -X equal 1`）。
- 開啟 IP 轉送時核心會自動關閉 LRO，因此 vmxnet3 的 host 模式 LRO 為 on，其餘四種模式為 off。
- Windows：接電源、電源模式「最佳效能」、量測期間停用睡眠與休眠；System 紀錄中兩批量測期間皆無睡眠事件。
- vmxnet3 批：開機後第一次設定時 RSS 未生效（vmxnet3 啟用網卡時會重設 RSS）。每種模式量測前均重新設定 RSS，批次結束時確認兩台的對照表皆為全 0。現有紀錄只涵蓋批次結束時的狀態。重現腳本會在啟用網卡後設定 RSS，讀取失敗、無佇列資料或出現非 0 佇列時會停止。

## 結果

![E5 正式結果](e5-nic-bpf.png)

十次中位數，括號內為相對 host：

| 網卡 | 指標 | host | veth | netkit | veth-bpf | netkit-bpf |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| e1000 | TCP_RR ops/s | 2598.0 | 2530.6（−2.6%） | 2418.5（−6.9%） | 2455.9（−5.5%） | 2612.0（+0.5%） |
| e1000 | TCP_STREAM Mbit/s | 2476.1 | 3482.3（+40.6%） | 3456.1（+39.6%） | 2673.8（+8.0%） | 2462.5（−0.6%） |
| vmxnet3 | TCP_RR ops/s | 14092.0 | 13230.1（−6.1%） | 13670.0（−3.0%） | 13965.1（−0.9%） | 14160.5（+0.5%） |
| vmxnet3 | TCP_STREAM Mbit/s | 3893.1 | 3395.4（−12.8%） | 3396.4（−12.8%） | 3743.0（−3.9%） | 3681.6（−5.4%） |
| vmxnet3 | 平均延遲 µs | 70.9 | 75.5（+6.5%） | 73.1（+3.1%） | 71.5（+0.9%） | 70.5（−0.5%） |

延遲、p99 與 CPU 見兩個資料夾的 `summary.md`。

### backlog 計數

每種模式量測完後，在 VM1 以 `scripts/e5/backlog_e5.bt` 統計 5 秒 TCP_RR 期間 e5h（發包）與 e5c（收包）進入 per-CPU backlog（`netif_rx`）的次數：

| 網卡 | 模式 | trans/s | e5h（發包） | e5c（收包） |
| --- | --- | ---: | ---: | ---: |
| e1000 | veth | 2610.10 | 13064 | 13060 |
| e1000 | netkit | 2809.25 | 14059 | 14055 |
| e1000 | veth-bpf | 3034.11 | 15185 | 0 |
| e1000 | netkit-bpf | 2961.27 | 0 | 0 |
| vmxnet3 | veth | 13843.06 | 69229 | 69225 |
| vmxnet3 | netkit | 13991.65 | 69973 | 69969 |
| vmxnet3 | veth-bpf | 14248.46 | 71257 | 0 |
| vmxnet3 | netkit-bpf | 12887.97 | 0 | 0 |

### 異常值

e1000 的 TCP_STREAM 有四次明顯偏低，期間沒有 Windows 睡眠或其他已知事件，因此**全部保留**，中位數不受影響，但該列「最大／最小」達 35.58 倍：

- host 第 4 次 1198、第 9 次 1639 Mbit/s
- veth-bpf 第 8 次 1193 Mbit/s
- netkit-bpf 第 2 次 70 Mbit/s

開發資料中 e1000 也有類似的偶發低值（出現在不同模式），推測為 VMware 模擬 e1000 的偶發現象。vmxnet3 各組的最大／最小在 1.33 倍以內。

## 判讀

1. **BPF 直接轉送讓兩種裝置都跳過 backlog。** 不掛 BPF 時 veth 與 netkit 收、發各進一次 backlog；veth-bpf 只省下收包方向；netkit-bpf 兩個方向皆為 0。這是論文「netkit 跳過 backlog」在跨 VM 情境的直接證據。
2. **vmxnet3：BPF 讓容器接近 host。** STREAM 與 host 的差距由 12.8% 縮到 3.9–5.4%，RR 與平均延遲回到 host 水準。
3. **netkit-bpf 與 veth-bpf 差距在雜訊範圍內**（vmxnet3：RR +1.4%、STREAM −1.6%）。改善主要來自 BPF 直接轉送；netkit 額外省下的發包方向 backlog，在單連線、虛擬網卡受限的情境下量不出差異。
4. **e1000：掛 BPF 後也與 host 相同**（netkit-bpf vs host：RR +0.5%、STREAM −0.6%），但 e1000 的 STREAM 在經過 backlog 的模式反而較高（約 +40%）。D 的火焰圖（[results/e5/flame-e1000](../../e5/flame-e1000/README.md)）顯示 netkit-bpf 的 `net_rx_action` 比例明顯較低，但尚不能證明是 backlog 批次處理所致，報告中保留為推測。
5. **網卡仍是最大因素**：vmxnet3 的 RR 約為 e1000 的 5.4 倍。

## 重建摘要與圖表

在 repo 根目錄執行：

```bash
python3 scripts/e2/report.py summary results/final/e5-vmxnet3 > results/final/e5-vmxnet3/summary.md
python3 scripts/e2/report.py summary results/final/e5-e1000 > results/final/e5-e1000/summary.md
python3 scripts/e5/plot_e5.py results/final/e5-e1000 results/final/e5-vmxnet3 \
    --data-label "Formal run 2026-12-11, 10 s per run, VMware CPL0" \
    --output results/final/e5/e5-nic-bpf.png
```
