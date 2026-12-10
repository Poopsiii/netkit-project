# E3 跨節點：D 的開發觀測

兩台 VMware VM，Kernel 6.8.0-151-generic、
K3s v1.37.2+k3s1、Cilium 1.20.5。
client 在 VM1，server 在 VM2。
TCP_STREAM、1024 B、單連線。

## VM1 送出端 perf

全 VM cpu-clock、99 Hz、call stacks，各模式一次 10 秒。

| 指標 | veth | netkit |
| --- | ---: | ---: |
| 同次吞吐 Mbit/s | 547.640 | 1292.180 |
| perf samples | 2033 | 2016 |
| net_rx_action Children | 34.28% | 20.39% |
| process_backlog Children | 25.48% | 0.15% |
| __dev_queue_xmit Children | 30.69% | 31.70% |
| e1000_xmit_frame Children | 23.71% | 26.88% |
| e1000_xmit_frame Self | 22.53% | 25.50% |

Children 比例互相重疊，不能相加。
全 VM 採樣包含背景活動與 idle，不能全部歸因於測試流量。
不同吞吐下的採樣比例不等於每位元組 CPU 成本。

## netif_rx 計數

與 perf 分開執行：15 秒追蹤窗內執行 10 秒流量。

- veth：同次吞吐 412.070 Mbit/s。
  client Pod 10.42.0.185 的 host 端介面 lxcbc302e87d705
  計數為 158137；閒置對照未列出該介面。
- netkit：同次吞吐 464.560 Mbit/s。
  client Pod 10.42.0.42 對應 lxcc796af741d22，
  loaded 與再次驗證均未列出該介面的計數。

未列出表示觀測窗內沒有符合的 map entry。
netkit 介面 link counters 未隨驗證流量改變，因此不把它
當作流量存在的獨立證明；另一輪 ens33 計數與 netperf
結果支持跨 VM 流量存在，但不是同一輪逐封包驗證。

以上與 netkit 減少所觀測 backlog 路徑的方向一致，
不代表整台 VM 或所有封包完全沒有 backlog。

## 交付與限制

兩模式目錄保存火焰圖、函式採樣表、環境、
netperf 輸出及 idle／loaded 計數。
veth client endpoint 的 JSON 已保存，供核對介面。

僅為個人 VM 單次開發觀測，吞吐有明顯波動，
不可用來取代 A 的正式效能統計或宣稱效能排名。
本次只追蹤 VM1，沒有 VM2 收包端 perf 或排隊延遲。
大型 perf.data、perf.script、folded.txt 保留本機。
