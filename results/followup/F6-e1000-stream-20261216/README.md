# F6：e1000 上 host 模式 TCP_STREAM 為什麼比 netkit 慢

**結論：e1000 每送一個封包的成本在兩種模式相同（`e1000_xmit_frame` 占 VM1 CPU 時間與送出封包數成正比）；差別在送出由誰、在哪裡執行。host 模式下，netperf 直接送封包常遇到 TX ring 滿，剩下的封包改由 CPU0 的 NET_TX softirq 重送，CPU0 也要花大量時間在 ACK 接收與送出完成處理（`e1000_clean`）；netkit 經過 backlog 後，轉送和送出集中在 CPU0 同一個 softirq 迴圈內批次執行，中斷少 18%、NET_TX softirq 少一半，所以同樣用滿一顆 vCPU 時能多送約 10% 的封包。這支持 v1 大綱的推測「經過 backlog 時封包被批次送出，降低每封包的額外成本」。**

## 條件

| 項目 | 值 |
| --- | --- |
| 量測機 | B 的筆電（i7-13620H、Windows 11），Hyper-V 關閉，兩台 VM 皆 `Monitor Mode: CPL0`，接 AC、最佳效能 |
| VM | VM1（client）、VM2（server），各 4 vCPU／4 GB，`6.8.0-151-generic` |
| 實驗網卡 | `ens37`，e1000，LAN Segment；TSO／GSO 關閉（`setup_e5.sh` 自動設定，同 E5 正式量測） |
| 拓撲 | E5 的 host 與 netkit（不掛 BPF），`scripts/e5/setup_e5.sh` |
| 工作負載 | netperf TCP_STREAM 16384 B、單連線、`-T 1,1`、每次 20 秒，每種模式 3 次；順序 host ×3 → netkit ×3 |
| perf | `perf record -e cpu-clock -F 99 -a -g`，VM1 錄第 5–15 秒，VM2 偵測到流量 3 秒後錄 10 秒；FlameGraph `41fee1f` |
| 時間 | 2026-12-16 08:05–08:10Z |
| 腳本 | `scripts/followup/f6_e1000_stream.sh`（`3d5d681`）、分析 `scripts/followup/f6_analyze.py` |

環境紀錄：`vm1/environment.txt`、`vm2/environment.txt`、`environment-host.txt`。

## 指令

```bash
OUT=results/followup/F6-e1000-stream-20261216
# 每種模式先 VM2、再 VM1（MODE = host、netkit）
script -q -f -T $OUT/vm2/logs/MODE.timing -c "sudo bash scripts/followup/f6_e1000_stream.sh 2 $OUT MODE" $OUT/vm2/logs/MODE.log   # VM2
script -q -f -T $OUT/vm1/logs/MODE.timing -c "sudo bash scripts/followup/f6_e1000_stream.sh 1 $OUT MODE" $OUT/vm1/logs/MODE.log   # VM1
python3 scripts/followup/f6_analyze.py $OUT > $OUT/analysis.md
```

正式量測前先做過一次短測（`REPS=1`，輸出到 `/tmp`，不保留）。

## 結果

完整表格見 [analysis.md](analysis.md)，火焰圖見 `vm*/MODE-runN.svg`。

| | host（3 次） | netkit（3 次） | 說明 |
| --- | --- | --- | --- |
| 吞吐（Mbit/s） | 2163–2194 | 2383–2405 | netkit 高約 10% |
| VM1 送出封包（20 秒） | 3.74–3.79 M | 4.12–4.16 M | |
| VM1 `e1000_xmit_frame` 占比 | 19.6–20.4% | 22.3–22.5% | 與封包數同比例增加 → 每封包成本相同 |
| VM1 `e1000_clean` 占比 | 12.4–14.0% | 2.1–2.4% | host 的 ACK 接收、送出完成處理都在這裡 |
| VM1 `net_tx_action` 占比 | 8.1–9.0% | 2.9–3.2% | TX ring 滿後由 qdisc 重送 |
| VM1 `process_backlog` 占比 | 0 | 19.3–19.8% | netkit：backlog → `ip_forward` → `e1000_xmit_frame` |
| VM1 ksoftirqd＋idle 中的 softirq | 約 22% | 約 25% | 兩者都約等於一顆 vCPU（CPU0）用滿 |
| VM1 網卡中斷 | 96.7–97.3 k（39 封包／次） | 79.5–82.5 k（51 封包／次） | |
| VM1 NET_TX softirq | 41.3–42.3 k（90 封包／次） | 19.1–19.2 k（216 封包／次） | |
| VM1 重傳 | 0 | 392–2870 | netkit 有少量重傳仍較快 |

VM2（接收端）兩種模式的 `e1000_clean` 與中斷合併程度相近（每次中斷 4.6–5.5 個封包），差異主要在送出端。

## 解讀

- **送出路徑不同**：host 模式由 netperf（CPU1）在系統呼叫中直接呼叫 `e1000_xmit_frame`。TX ring 常滿（`tx_restart_queue` 每次約 5.3 萬），佇列停住後，封包留在 qdisc，由 CPU0 的 NET_TX softirq 重送。ACK 也在 CPU0 的 `e1000_clean` 中處理並觸發 TCP 再送資料。CPU0 的時間被分散在重送、完成處理和 ACK 上。
- **netkit 把送出集中起來**：netperf 只把封包放進 backlog（CPU1 的 NET_RX 只有約 1.4 千次）。CPU0 的 ksoftirqd 在 `process_backlog` 迴圈中連續轉送並呼叫 `e1000_xmit_frame`，一次 NET_TX softirq 處理的封包是 host 的 2.4 倍，中斷少 18%。
- **瓶頸在單顆 vCPU 驅動模擬網卡的能力**：兩種模式 VM1 都約有一顆 vCPU 用滿在 softirq，其餘 vCPU 大多閒置。e1000 是 VMware 模擬的硬體，每次寫入網卡暫存器都會離開 VM 交給 VMware 處理；這段時間在 VM 內的 perf 看起來就是 `e1000_xmit_frame` 本身。所以誰能把那顆 vCPU 更多地花在真正的送出上，吞吐就較高。

## 限制

- 只有 3 次、20 秒，且量測時同時在錄 perf。本批 netkit 比 host 高約 10%，E5 正式量測（10 次、10 秒、不錄 perf）為 +40%（host 2476、netkit 3456），方向一致但幅度不同，可能受 perf 負擔、時長和重傳影響，本批沒有再細分。
- VM 內的 perf 看不到 VMware 模擬 e1000 的時間，只能從 VM 內的分布間接推論；要直接證明需在主機端量測 VM exit，本次未做。
- VM1 的 `ens37` 與 NAT 網卡 `ens33` 共用 IRQ 19，中斷數含 NAT 網卡（量測期間 NAT 幾乎沒有流量）。
- VM2 的計數器只涵蓋 10 秒錄製期間，VM1 的涵蓋整次 netperf。
- `vm1/netperf-summary.txt` 最前面 3 行 host（2102、2145、2145）是一次較早的執行，該次 VM2 沒有錄 perf，VM1 的檔案也被正式那次覆寫，因此不納入分析。
- netperf 未加 `-v 2`；原始輸出保留在 `vm1/*.netperf.txt` 與 `logs/`。
