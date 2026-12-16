# F4：E2 共同降速補做（CPL0、交錯順序）

**結論：在乾淨條件下（Hyper-V 關閉／Monitor Mode CPL0、只開一台 VM、接 AC、最佳效能），以交錯順序重跑 TCP_STREAM 4096 B 十輪，三種模式都很穩定（最大／最小 ≤ 1.06×），沒有再出現 12/10 那種約 5–9 倍的共同降速；netkit 比 veth 高 1.4%，但這個差距小於每個模式自己的波動範圍，只能說兩者相當。**

## 條件

| 項目 | 值 |
| --- | --- |
| 量測機 | B 的筆電（i7-13620H、Windows 11），VM1（`ubuntu-VMware-Virtual-Platform`），4 vCPU／3.8 GiB |
| 核心 | 6.8.0-151-generic |
| 虛擬化 | Hyper-V 關閉，`vmware.log` 顯示 `Monitor Mode: CPL0`；VM2 關機（只跑一台 VM） |
| Windows 電源 | AC、電源模式「最佳效能」，量測期間暫時關閉休眠（結束後改回 900 秒） |
| 工作負載 | netperf TCP_STREAM，訊息 4096 B，單連線，每次 10 秒，每個模式 10 次，不綁 CPU（與 A 12/10 對照批相同） |
| 順序 | 奇數輪 loopback → veth → netkit，偶數輪 netkit → veth → loopback |
| 時間 | 2026-12-16 06:49:00Z – 06:55:16Z |
| 腳本 | `scripts/followup/f4_e2_interleave.sh`（commit `138036b`） |

完整環境見 `environment.txt`（VM 內）與 `environment-host.txt`（Windows 端）；每次的開始時間和 loadavg 見 `runs.log`。

## 指令

```bash
out=results/followup/F4-e2-stream4096-cpl0-20261216T064839Z
mkdir -p "$out/logs" && sudo -v
script -q -f -T "$out/logs/run.timing" -c "sudo bash scripts/followup/f4_e2_interleave.sh $out" "$out/logs/run.log"
python3 scripts/e2/report.py summary "$out" > "$out/summary.md"
```

重播終端機畫面：`scriptreplay -t logs/run.timing logs/run.log`。

## 結果（中位數，Mbit/s）

| 批次 | 機器／模式 | 順序 | loopback | veth | netkit | netkit vs veth | loopback ÷ veth |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| `results/final/e2`（12/9） | A，ULM | 依模式分批 | 10381.3 | 2875.3 (n=9) | 3073.9 | +6.9% | 3.6× |
| `results/e2/e14-control-4096-61idQP`（12/10） | A，ULM | 依模式分批 | 1121.0 | 505.2 | 496.7 | −1.7% | 2.2× |
| **本批（12/16）** | **B，CPL0** | **交錯** | **50937.0** | **9419.4** | **9553.2** | **+1.4%** | **5.4×** |

本批範圍：loopback 49135–51532、veth 9196–9713、netkit 9308–9747；CPU 使用率 loopback 約 29%、veth 和 netkit 約 35%，十次之間幾乎沒有變化（`summary.md`）。

## 解讀與限制

- A 在 12/10 那批中，loopback 也一起掉了約 9 倍。loopback 不經過 veth 或 netkit，所以那次降速是**主機層級**的問題（例如 ULM 下和 Windows 搶 CPU、電源或溫度降頻），不是 datapath 本身造成的。本批在乾淨條件下沒有重現這種降速。
- 本批和 A 的批次是**不同的機器**，絕對數值不能直接相比，只能比較同一批內的相對關係和穩定度。
- 交錯順序加上十次結果都很集中，可以排除「某個模式剛好碰上主機變慢」的順序效應。在這個條件下，netkit 和 veth 的 STREAM 4096 B 差距落在雜訊範圍內。E2 正式結果中 netkit 高約 +6.9%，可能有一部分是 ULM 下分批量測造成的。
- 已補做 Hyper-V 開啟（ULM）的 A/B 對照：見 [F4-e2-stream4096-ulm-20261216T170800Z](../F4-e2-stream4096-ulm-20261216T170800Z/README.md)。同一台機器只改成 ULM，三種模式就一起降速（loopback 約 18 倍、veth／netkit 約 5.3 倍），netkit vs veth 仍是 +1.1%。
- 和大綱的差異：netperf 沒有加 `-v 2`，因為 `netperf_adapter.sh` 需要解析固定格式的輸出；完整的 netperf 原始輸出都在 `logs/run.log` 裡。
