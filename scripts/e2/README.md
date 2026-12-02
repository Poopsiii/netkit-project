# E2：不用 Kubernetes 的基礎實驗

在同一台 VM 內，用兩個 network namespace 比較 loopback、veth、netkit（不掛 BPF）。結果、判讀與驗證過程見 [成員 B 作業紀錄](../../docs/e2-log.md)。

## 檔案

| 檔案 | 用途 |
| --- | --- |
| `setup_netns.sh` | 建立或拆除拓撲：`loopback`、`veth`、`netkit`、`down`、`status` |
| `netperf_adapter.sh` | 跑一次 netperf，輸出 `run_bench.sh` 需要的 `metric,value` |
| `run_matrix.sh` | 依序建立三種拓撲，用 `run_bench.sh` 跑完整矩陣 |
| `report.py` | 產生中位數摘要表（`summary`）與封包大小／連線數折線圖（`sweep`） |

## 前置條件

- 專題 VM 已執行 `install.sh`，核心為 Linux 6.8（netkit 需要 `/usr/local/bin/ip-netkit`）。
- 開始前先確認沒有殘留：`sudo bash scripts/e2/setup_netns.sh down`、`sudo pkill netserver`。

## 正式量測（量測機）

在專案根目錄執行。每次 10 秒時約需 2.3 小時，期間不要使用 VM 做其他事。

```bash
sudo bash scripts/e2/run_matrix.sh results/final/e2 10
ls results/final/e2/*.csv | wc -l          # 應為 72
cat results/final/e2/failed.txt 2>/dev/null # 沒有輸出表示全部成功
```

- 某一組失敗時會記入 `failed.txt` 並繼續。用相同的 `OUT_DIR` 重跑，已完成的會自動略過。
- 結束時會自動拆除拓撲、停止 netserver，並把結果檔改回執行 sudo 的帳號。
- 只跑部分模式：`sudo bash scripts/e2/run_matrix.sh OUT_DIR 10 veth netkit`。

## 產生摘要與圖

```bash
python3 scripts/e2/report.py summary results/final/e2 > results/final/e2/summary.md
python3 scripts/e2/report.py sweep results/final/e2 --workload TCP_STREAM --metric throughput_mbps --by payload --output figures/e2-stream-throughput.png
python3 scripts/e2/report.py sweep results/final/e2 --workload TCP_RR --metric latency_mean_us --by payload --output figures/e2-rr-latency.png
python3 scripts/e2/report.py sweep results/final/e2 --workload TCP_CRR --metric rate_ops_s --by connections --output figures/e2-crr-rate-conns.png
```

## 量測條件

| 項目 | 設定 |
| --- | --- |
| 拓撲 | `e2-cli ⇄ (veth｜netkit) ⇄ root ns 路由 ⇄ (veth｜netkit) ⇄ e2-srv`；loopback 為 `e2-srv` 內的 `127.0.0.1` |
| netkit | `mode l3`、`policy forward`，不掛 BPF 程式 |
| 測試 | TCP_STREAM、TCP_RR、TCP_CRR |
| 封包大小 | 64、256、1024、4096、16384、65536 B（1 條連線） |
| 連線數 | 4、8（1024 B）；1 條連線取自封包大小掃描 |
| `payload_bytes` | STREAM 為 send 大小（`-m`），RR／CRR 為 request＝response 大小（`-r`） |
| 多連線彙總 | 吞吐與交易數加總、平均延遲取平均、p99 取各連線最大值（近似） |
| `cpu_pct` | 量測期間整台 VM 的 CPU 使用率（`/proc/stat` 差值，含 client、server、softirq） |
| `scenario` | `same-vm` |

## 已知限制

- client 與 server 在同一台 VM，4、8 條連線時 CPU 為 100%，這兩組反映 CPU 上限而非資料路徑差異。
- loopback netns 另有 dummy 網卡 `e2d0`（10.201.9.1/32），只為讓 netperf 能解析 `127.0.0.1`（netperf 以 `AI_ADDRCONFIG` 解析位址），不承載流量。
- 拓撲會暫時開啟 root ns 的 `net.ipv4.ip_forward`，`down` 時還原。
