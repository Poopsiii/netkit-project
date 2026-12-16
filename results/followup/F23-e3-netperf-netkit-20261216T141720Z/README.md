# F2/F3：E3 netperf，netkit（10 次）

**結論：netkit 的所有項目都和 veth 第一輪相當。同節點 RR、CRR，以及跨節點 RR、CRR 的差距都在 1% 以內。跨節點 STREAM 以同一批的 hostNetwork 為基準是 +0.3%，而且沒有重傳。同節點 TCP_CRR 一樣比 hostNetwork 慢 34.9%，所以這個開銷和網路裝置無關。**

三批的比較與判讀見 [補做實驗結果報告](../README.md#f2f3e3-netperf-在乾淨叢集重跑)。

- 時間：2026-12-16 14:17–15:22 UTC，git `da8ed79`。兩台 VM 都從快照 `k3s-no-cni` 重新安裝 Cilium netkit（`scripts/followup/e3_cluster.sh cilium netkit 192.168.5.131`），兩個節點的 Device Mode 都是 netkit。主機環境見 `environment-host.txt`（CPL0）。
- 指令：
  ```bash
  script -q -f -T $out/logs/run.timing -c "sudo bash scripts/followup/f23_e3_netperf.sh $out netkit" $out/logs/run.log
  ```

| 測試 | hostNetwork | netkit | 差距 | netkit 最大／最小 |
| --- | ---: | ---: | ---: | ---: |
| 跨節點 STREAM 1024 B（Mbit/s） | 2042.7 | 2048.2 | +0.3% | 1.17× |
| 跨節點 RR 64 B（次/秒） | 2535.6 | 2586.2 | +2.0% | 1.14× |
| 跨節點 CRR 64 B（次/秒） | 661.1 | 637.7 | −3.5% | 1.17× |
| 同節點 RR 64 B（次/秒） | 26154.7 | 27414.8 | +4.8% | 1.06× |
| 同節點 CRR 64 B（次/秒） | 13761.0 | 8962.5 | −34.9% | 1.04× |

這一批的跨節點 STREAM，有幾次 hostNetwork 和 netkit 同時出現約 2330 Mbit/s 的高值，所以最大／最小是 1.17–1.18×。兩者的十次重傳數都是 0。
