# E3 同節點 veth／netkit／hostNetwork：D 的開發觀測

環境：單台 VMware Ubuntu 24.04.5，Kernel 6.8.0-151-generic，
K3s v1.37.2+k3s1、Cilium 1.20.5。
兩種模式由同一個安裝 Cilium 前的快照分別部署。

測試為 Pod-to-Pod TCP_STREAM、1024 B、單連線。
屬個人 VM 開發觀測，非正式效能統計。

## perf 結果

全 VM cpu-clock、99 Hz、-g；每種模式各錄製一次 10 秒流量。

| 指標 | veth | netkit |
| --- | ---: | ---: |
| STREAM Mbit/s | 2152.91 | 2019.49 |
| perf samples | 2015 | 2029 |
| __dev_queue_xmit Children | 32.61% | 30.41% |
| net_rx_action Children | 30.32% | 22.57% |
| process_backlog Children | 28.83% | 20.50% |

Children 包含子函式，比例互相重疊，不能加總。
採樣涵蓋整台 VM，不能全部歸因於測試 Pod。
單次吞吐差異不能用來宣稱任一模式效能較佳。

## 選定 host 端介面的 netif_rx 計數

bpftrace 觀測 15 秒，期間執行 10 秒 TCP_STREAM。
此測試與 perf 錄製分開執行。

| 指標 | veth | netkit |
| --- | ---: | ---: |
| 同次 STREAM Mbit/s | 1882.18 | 1885.32 |
| client host 端 netif_rx | 1920539 | 0 |
| server host 端 netif_rx | 891479 | 0 |

兩種模式的 idle 對照均未輸出計數。
未輸出計數表示該觀測窗內 map 沒有符合事件，
不是 bpftrace 明確列印數字零。

netkit 再驗證一次：
- STREAM 1917.04 Mbit/s。
- client host 端 TX packets 增加 910137。
- server host 端 TX packets 增加 2024947。
- 選定兩張介面的 netif_rx 仍未輸出計數。
- 裝置確認為 netkit L3，endpoint 與 Pod IP 已對應。

這支持流量存在時，netkit 避開選定 host 端介面的
netif_rx 路徑；不代表整台 VM 或所有封包完全沒有 backlog。

STREAM 的資料與 ACK 不對稱；此事件數不是交易數，
也不應直接當成線上封包數或套用 E2 TCP_RR 每交易四次規則。
不同吞吐、分段與聚合也會影響事件數。

## hostNetwork 補充觀測

在既有 netkit 叢集建立兩個同節點 hostNetwork Pod。
目標為 192.168.229.138:22065，路由確認經過 lo。
此測試保留 Cilium，並非移除 Cilium 的乾淨主機基準。
沿用 TCP_STREAM、1024 B、10 秒及全 VM cpu-clock 99 Hz 採樣。

| 指標 | veth | netkit | hostNetwork |
| --- | ---: | ---: | ---: |
| STREAM Mbit/s | 2152.91 | 2019.49 | 4351.72 |
| perf samples | 2015 | 2029 | 2030 |
| __dev_queue_xmit Children | 32.61% | 30.41% | 14.29% |
| net_rx_action Children | 30.32% | 22.57% | 13.65% |
| process_backlog Children | 28.83% | 20.50% | 12.96% |

各模式分別於不同時間單次錄製，且使用不同網路路徑。
這些結果僅用來描述觀測，不能視為正式效能排名。
Children 比例包含子函式、互相重疊，且以全 VM 樣本為分母；
較低比例不直接代表每位元組 CPU 成本較低。
hostNetwork 本次尚未做獨立 netif_rx 計數或延遲直方圖。
證據位於 results/e4/e3-hostnetwork-same-node/。

## 交付與限制

每種模式目錄包含：
- endpoint、介面與環境證據。
- perf Self／Children 表及 flamegraph.svg。
- backlog idle／loaded 與同次 netperf 輸出。
- netkit 額外的介面計數前後驗證。

目前已完成同節點 veth／netkit／hostNetwork TCP_STREAM 開發觀測。
尚未涵蓋跨節點、其他 workload 或正式重複量測。
本次未量測 E3 延遲直方圖。

C 的 E3-4 工具來自 origin/c/e3-netperf，未混入本次提交。
大型 perf.data、perf.script、folded.txt 留在本機。
