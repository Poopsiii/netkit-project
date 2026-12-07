# E4：E2 個人 VM 開發驗證

使用 E2 veth 與 netkit 拓撲，netkit 未掛 BPF redirect。
流量為單連線 TCP_RR，request/response 各 64 B，10 秒。
bpftrace 觀測窗為 15 秒，包含流量前後的少量背景封包。
本資料為個人 VM 單次開發驗證，非正式效能比較。

## Backlog baseline

| 模式 | netperf trans/s | netif_rx 合計 | 每筆交易事件數 |
| --- | ---: | ---: | ---: |
| veth | 25794.63 | 1032016 | 4.0009 |
| netkit | 26882.05 | 1075376 | 4.0003 |

每筆交易事件數 = netif_rx 合計 /（trans/s × netperf 秒數）。
兩種模式在四個介面各約一次，合計約四次，符合未掛 BPF 的預期。
原始總數不同主要受交易數影響，不能直接當成路徑成本差異。

netif_rx 是一般 backlog 路徑的指標，並非 process_backlog 函式呼叫數。
原始 bpftrace 輸出重複列印兩次，繪圖只取一份。

## Hook 間隔分布

圖表使用各模式樣本百分比，縱軸為 symlog。
[0] 代表轉換成整數微秒後為零，不代表完全沒有延遲。

目前僅為 netif_rx 到 netif_receive_skb 的 skb 配對間隔。
尚未完整驗證事件順序、skb 重用及配對遺失，
不可當成純 backlog 排隊時間、RTT 或應用延遲，
也不能據此宣稱 netkit 延遲優於 veth。

## 重現圖表

在專案根目錄執行：

    python3 scripts/e4/plot_e2.py

輸出：
- figures/e4/e2-backlog-normalized.png
- figures/e4/e2-hook-interval.png

perf.data、perf.script、folded 中間檔保留本機。
