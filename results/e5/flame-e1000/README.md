# E5 e1000 TCP_STREAM：VM1 火焰圖比較

D 在個人雙 VM 環境執行的初步追蹤，非正式效能量測。
兩台實驗網卡皆為 e1000，透過同一 LAN Segment 連線。
兩台均使用相同模式，setup_e5.sh 關閉 e1000 的 TSO/GSO。

## 方法

- 流量：VM1 e5-cli → VM2 e5-srv，10.202.2.2
- TCP_STREAM，send size 16384 B，單連線，10 秒
- netperf/netserver CPU affinity：-T 1,1
- VM1 perf：全 CPU、cpu-clock、99 Hz、-g
- netkit 與 netkit-bpf 各錄製一次
- 環境資訊見 environment.txt；該檔於量測後保存

## 結果

| 指標 | netkit | netkit-bpf |
| --- | ---: | ---: |
| STREAM Mbit/s | 1835.47 | 1445.30 |
| perf samples | 2079 | 2060 |
| e1000_xmit_frame Self | 21.12% | 15.63% |
| e1000_xmit_frame Children | 22.66% | 17.09% |
| process_backlog Children | 22.46% | 未列出 |
| net_rx_action Children | 27.22% | 4.03% |
| __dev_queue_xmit Children | 27.66% | 19.76% |
| sch_direct_xmit Children | 23.81% | 17.82% |
| __qdisc_run Children | 1.88% | 2.38% |

Children 包含子函式成本，各列互相重疊，不可加總。
未列出不代表函式從未執行；Self 為零也不代表沒有經過該路徑。

## 判讀與限制

netkit 火焰圖可見 process_backlog 的送出路徑；
netkit-bpf 可見 BPF redirect 路徑。
net_rx_action 的累積採樣比例明顯下降，支持 BPF 減少 backlog 路徑。

本次 netkit-bpf 吞吐比 netkit 低約 21.3%，方向與 B 的觀察一致。
但採樣涵蓋全 VM CPU，包含 idle，且兩種模式各只有一次錄製；
比例不能直接解讀為每封包或每位元組成本。

因此目前不能證明 backlog 批次處理降低 e1000 模擬成本。
該解釋仍為推測，需重複量測及額外批次/送出事件證據。
先前未錄 perf 的 netkit 5 秒試跑為 2698.22 Mbit/s，
與錄製期間有差距，顯示波動或觀測成本仍需考慮。

## 檔案

- *-flamegraph.svg：火焰圖
- *-record.txt：錄製時 netperf 與 perf 輸出
- *-self.txt：函式自身採樣比例
- *-children.txt：包含子函式的累積採樣比例
- environment.txt：量測後保存的環境資訊
- netkit-stream-check.txt：未錄 perf 的初步連線試跑

perf.data、perf.script、folded 中間檔保留本機，不提交。
