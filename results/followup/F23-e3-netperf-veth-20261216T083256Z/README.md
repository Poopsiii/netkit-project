# F2/F3：E3 netperf，veth 第一輪（10 次）

**結論：在 CPL0 的乾淨叢集上，veth 跨節點 TCP_STREAM 十次都在 2167–2225 Mbit/s 之間（最大／最小 1.03×），和 hostNetwork 相當。A 正式批中位數 430 Mbit/s 的情況沒有重現。唯一明顯的差異是同節點 TCP_CRR，Pod 網路比 hostNetwork 慢 34.8%。**

三批的比較與判讀見 [補做實驗結果報告](../README.md#f2f3e3-netperf-在乾淨叢集重跑)。

- 時間：2026-12-16 08:33–09:38 UTC，git `b751435`。主機環境見 `environment-host.txt`（兩台 VM 皆為 CPL0）。
- 指令：
  ```bash
  script -q -f -T $out/logs/run.timing -c "sudo bash scripts/followup/f23_e3_netperf.sh $out veth" $out/logs/run.log
  ```
- 檔案：
  - `{hostNetwork,veth}_{cross,same}-node_TCP_*.csv`：原始 CSV；
  - `runs.log`：每次的值、重傳數、loadavg；
  - `environment.txt`：兩個節點的 `cilium-dbg status --verbose` 與 `cilium-config`；
  - `pods.yaml`、`logs/`。

| 測試 | hostNetwork | veth | 差距 | veth 最大／最小 |
| --- | ---: | ---: | ---: | ---: |
| 跨節點 STREAM 1024 B（Mbit/s） | 2091.5 | 2184.4 | +4.4% | 1.03× |
| 跨節點 RR 64 B（次/秒） | 2528.6 | 2596.7 | +2.7% | 1.23× |
| 跨節點 CRR 64 B（次/秒） | 662.8 | 633.6 | −4.4% | 1.23× |
| 同節點 RR 64 B（次/秒） | 26137.9 | 27365.7 | +4.7% | 1.02× |
| 同節點 CRR 64 B（次/秒） | 13792.4 | 8987.2 | −34.8% | 1.02× |

veth 跨節點 STREAM 每次有 6–167 次本機重傳；hostNetwork 十次中只有一次有重傳（41 次）。
