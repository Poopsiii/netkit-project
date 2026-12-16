# F4：E2 共同降速補做，Hyper-V 開啟（ULM）對照批

**結論：同一台筆電、同一個 VM、同一支腳本，只把 Hyper-V 打開（VMware 從 CPL0 變成 ULM），三種模式就一起大幅降速：loopback 降約 18 倍，veth、netkit 各降約 5.3 倍。但十次結果仍然很集中（最大／最小 ≤ 1.07×），netkit 和 veth 的差距也維持在 +1.1%。因此，ULM 本身就足以造成 E2 的「三種模式一起降速」，而且受影響最大的是不經過 veth／netkit 的 loopback。這是主機虛擬化層的效應，不影響同一批內 veth 和 netkit 的比較。**

CPL0 批見 [F4-e2-stream4096-cpl0-20261216T064839Z](../F4-e2-stream4096-cpl0-20261216T064839Z/README.md)，整體報告見 [補做實驗結果報告](../README.md)。

## 條件

和 CPL0 批相同，只差虛擬化模式：

| 項目 | CPL0 批（12/16 06:48Z） | 本批（12/16 17:08Z） |
| --- | --- | --- |
| Hyper-V／VBS／記憶體完整性 | 關 | **開**（重新開啟後的正常狀態） |
| VMware Monitor Mode | CPL0 | **ULM** |
| 量測機 | B 的筆電，VM1，4 vCPU，`6.8.0-151-generic`，只開 VM1 | 同左 |
| 電源 | AC、最佳效能、量測期間關閉休眠 | AC、最佳效能、不會睡眠；休眠 15 分鐘（量測 6 分鐘，未觸發） |
| 腳本 | `scripts/followup/f4_e2_interleave.sh`，TCP_STREAM 4096 B，交錯十輪，每次 10 秒 | 同左（git `12b863f`） |

主機端紀錄見 `environment-host.txt`，VM 端紀錄見 `environment.txt`。

## 指令

```bash
out=results/followup/F4-e2-stream4096-ulm-20261216T170800Z
mkdir -p "$out/logs" && sudo -v
script -q -f -T "$out/logs/run.timing" -c "sudo bash scripts/followup/f4_e2_interleave.sh $out" "$out/logs/run.log"
python3 scripts/e2/report.py summary "$out" > "$out/summary.md"
```

## 結果（中位數，Mbit/s）

| 批次 | 機器／模式 | 順序 | loopback | veth | netkit | netkit vs veth | 最大／最小 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| `results/final/e2`（12/9） | A，ULM | 依模式分批 | 10381.3 | 2875.3 (n=9) | 3073.9 | +6.9% | 3.6× |
| `results/e2/e14-control-4096-61idQP`（12/10） | A，ULM | 依模式分批 | 1121.0 | 505.2 | 496.7 | −1.7% | 2.2× |
| F4 CPL0 批（12/16） | B，CPL0 | 交錯 | 50937.0 | 9419.4 | 9553.2 | +1.4% | 1.06× |
| **本批（12/16）** | **B，ULM** | **交錯** | **2876.9** | **1779.3** | **1799.2** | **+1.1%** | **1.07×** |

- 本批範圍：loopback 2801–2913、veth 1705–1832、netkit 1727–1816。
- CPU 使用率：loopback 34.5%、veth 和 netkit 都是 45.7%。CPL0 批分別約 29%、35%、35%。
- ULM 相對 CPL0 的降幅：loopback 17.7 倍、veth 5.3 倍、netkit 5.3 倍。

## 解讀與限制

- **同一台機器上 A/B 對照，只改虛擬化模式，就重現了「三種模式一起降速」。** loopback 降得最多，是因為它幾乎純粹是 CPU 與記憶體複製；在 ULM 下，這部分受 Windows Hypervisor 的額外成本影響最大。
- **ULM 下的絕對數值在不同機器、不同時間差很多。** A 的 12/9 和 12/10 兩批 loopback 就差 9 倍，本批又落在兩者之間。所以 ULM 環境的跨批比較不可靠，只有同一批內的相對比較有意義。
- 本批在 ULM 下仍然很穩定（≤ 1.07×），netkit 和 veth 也相當。A 的 12/10 批再額外變慢，可能還有其他主機因素（例如負載、溫度、電源），這次沒有追查。
- 只量了 TCP_STREAM 4096 B 單連線一種條件。
