# E1-3 共用量測與 CSV 格式

## 接入各組實驗

在專題 Ubuntu VM 執行。先依各實驗的說明啟動拓撲、服務端或追蹤工具。把一次量測包成可直接呼叫的命令，標準輸出每行寫一組 `metric,value`，省略表頭。原始工具輸出及除錯訊息可寫到檔案或標準錯誤。量測失敗時讓命令回傳非零狀態。每次執行都要輸出同一組指標，且同一個指標只能出現一次。輸出值使用小數點，不加千位分隔。未量測到的指標直接省略。

```text
bash run_bench.sh OUT.csv EXPERIMENT MODE WORKLOAD SCENARIO PAYLOAD_BYTES CONNECTIONS -- COMMAND [ARG ...]
```

一次呼叫對應一個模式與一組固定條件。框架會依序執行命令十次，全部通過後才發布 CSV。每批請用新檔名，保留原始資料。服務端的啟動與清理由各實驗腳本負責。

## CSV 欄位

UTF-8，首列為表頭。每列對應一次重複量測中的一個指標。

| 欄位 | 內容 |
| --- | --- |
| `experiment` | 實驗編號，例如 `e2`、`e3`、`e3-app`、`e4`、`e5` |
| `mode` | 比較組別，例如 `loopback`、`veth`、`netkit` |
| `workload` | 測試類型，例如 `TCP_STREAM`、`TCP_RR`、`wrk` |
| `scenario` | 固定情境，例如 `same-node`、`cross-node-vmxnet3`。要比較網卡時，可把網卡放在 `mode`，情境保留為 `cross-node`。所有待比較的組別使用相同情境值 |
| `payload_bytes` | 應用程式訊息或請求大小，單位 B。請在實驗說明註明是哪一種大小 |
| `connections` | 並行連線數 |
| `run` | 此批第幾次量測，1 至 10 |
| `started_utc` | 每次呼叫量測命令的開始時間，ISO 8601 UTC |
| `hostname`、`kernel` | 執行框架的 Ubuntu VM 主機名稱與核心版本 |
| `metric`、`unit`、`value` | 指標名稱、固定單位、觀測值 |

`PAYLOAD_BYTES`、`CONNECTIONS` 不適用時，指令用 `-`，CSV 中會留空。各實驗另記錄量測時長、CPU 統計範圍、工具參數。跨節點時也記錄另一台 VM 的設定與核心。正式結果由 A 在指定量測機重跑後放入 `results/final/`。

| 指標 | 單位 | 意義 |
| --- | --- | --- |
| `throughput_mbps` | Mbit/s | 吞吐量。bits/s 除以 1,000,000 |
| `rate_ops_s` | ops/s | 每秒交易、請求或操作數。相同比較使用相同操作定義 |
| `latency_mean_us` | us | 工具回報的單次量測平均延遲。毫秒乘以 1,000 |
| `latency_p99_us` | us | 工具由單次量測的請求或封包延遲樣本算出的 p99 |
| `cpu_pct` | % | CPU 使用率。跨模式須使用相同工具、範圍及正規化方式 |
| `event_count` | count | 指定事件的整數計數。事件種類可放在 `workload` |

## 繪圖

用 `python3 plot.py` 讀取一份或多份相同格式的 CSV，指定一個指標與輸出檔。可用 `--experiment`、`--workload`、`--scenario`、`--payload-bytes`、`--connections` 篩選。一張圖比較同一組條件、同一台 VM 與核心下的模式，各模式恰好十次。相同模式有多批資料時，請明確選擇納入的檔案。

圖上的中位數和 p99 都是針對**十次重複的觀測值**。p99 用 nearest-rank 法，十次時等於最大值。若選擇 `latency_p99_us`，圖上的統計是以每次量測的請求級 p99 為輸入。

## VM 內的驗證範例

以下用 iperf3 驗證整套流程。第一個終端機啟動 loopback 伺服器。

```bash
iperf3 -s -B 127.0.0.1 -p 15201
```

第二個終端機在專案根目錄執行。完成後回到第一個終端機按 Ctrl+C 停止伺服器。

```bash
bash run_bench.sh results/e1-smoke/local-loopback.csv e1-smoke loopback iperf3 workflow-check - 1 -- \
  bash -o pipefail -c 'iperf3 -c 127.0.0.1 -p 15201 -t 1 -J | jq -er "select(.error == null) | .end.sum_received.bits_per_second / 1000000 | [\"throughput_mbps\", .] | @csv"'
python3 plot.py results/e1-smoke/local-loopback.csv --metric throughput_mbps --output figures/local-loopback.png
```

共用 repository 中的 [實測 CSV](../results/e1-smoke/loopback.csv) 和 [範例圖](../figures/e1-smoke-loopback.png) 來自 A 在參考 VM 的十次真實量測，供團隊檢查格式與繪圖流程。
