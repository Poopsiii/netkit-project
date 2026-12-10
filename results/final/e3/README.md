# E3-4 netperf 正式量測

2026-12-10 於 A 的指定量測機執行。同節點與跨節點以 hostNetwork、veth、netkit 比較 TCP_STREAM、TCP_RR、TCP_CRR，每個條件重複 10 次，每次設定 10 秒。單連線。TCP_STREAM 使用 1024 B，TCP_RR／TCP_CRR 的 request 與 response 各 64 B。

- [摘要（中位數與 p99）](summary.md) · [20 張比較圖](figures/)
- [hostNetwork 與 veth 的 CSV](e3-veth/) · [netkit 的 CSV](e3-netkit/)
- [veth 叢集環境](e3-veth/environment.txt) · [netkit 叢集環境](e3-netkit/environment.txt) · [操作紀錄](../../../docs/e1-log.md)

兩台 VMware Ubuntu VM 各 4 vCPU、4 GB RAM，採 e1000／NAT、Linux `6.8.0-151-generic`，VMware 執行模式為 ULM。K3s 為 `v1.37.2+k3s1`，Cilium 為 `1.20.5`。依 [E3 操作說明](../../../scripts/e3/README.md) 建立拓撲。hostNetwork 在 veth 叢集上量測。CPU 使用率採 Server VM 的 `/proc/stat`，跨節點時只涵蓋執行 client Pod 的 Server VM。

每次 TCP_CRR 完成後間隔 65 秒，冷卻時間不納入 netperf 讀值。與 Windows 待機時間重疊的批次另存並重新量測。圖中 p99 代表十次觀測值的 nearest-rank p99，在十次時等於該批最大值。單次量測的請求延遲 p99 另以 `latency_p99_us` 記錄。

驗收確認原始矩陣有 18 組，各十次。跨節點 TCP_STREAM 在三種模式都出現明顯波動。12/10 白天在相同的 payload、連線數、時長、節點配置及 Cilium 模式下補跑各十次，波動仍存在。兩批均保留，摘要及圖表仍使用原始矩陣。

| 模式 | 原始範圍（Mbit/s） | 補跑範圍（Mbit/s） |
| --- | ---: | ---: |
| hostNetwork | 143.76–2398.64 | 76.80–318.26 |
| veth | 172.81–2477.21 | 75.13–365.64 |
| netkit | 143.05–2456.09 | 358.21–2374.49 |

補跑期間，Windows 事件紀錄未顯示新的待機。波動在有人監看時亦出現，沒有證據可把波動歸因於 Codex 額度。跨節點 TCP_STREAM 目前無法支持三種模式的穩定吞吐排名。補跑 CSV 與環境紀錄另見 [hostNetwork／veth](../../e3/e14-stream-repeat-veth/) 和 [netkit](../../e3/e14-stream-repeat-netkit/)。
