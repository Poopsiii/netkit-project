# E3-3 — 雙節點驗證結果

veth (2026-12-04) 與 netkit (2026-12-06) 均使用三個 BusyBox 1.36.1 Pods：client/local 在 Server，remote 在 Agent，HTTP port 8080。

| Mode | Same-node avg RTT (ms) | Cross-node avg RTT (ms) | Reverse avg RTT (ms) | ICMP loss | HTTP |
|---|---:|---:|---:|---|---|
| veth | 0.380 | 1.098 | 1.285 | 0% | 三方向通過 |
| netkit | 0.162 | 1.127 | 1.297 | 0% | 三方向通過 |

每方向僅五個 ping，非正式 benchmark；veth RTT 為先前操作紀錄整理，原始 ping 輸出未納入備份。netkit 原始輸出見 results/e3/validation/dual-node/netkit/connectivity.txt。背景 Pods 分布、日期與 API 位址不同，不能據此下效能結論。

兩節點皆 Native routing、BPF host routing、TCX、BPF masquerading、KubeProxyReplacement true；netkit Cluster health 2/2、Cilium controllers 14/14 healthy。實際介面配對：

| Pod | IP | Pod ifindex / peer | Host device | Type |
|---|---|---|---|---|
| netkit-client | 10.42.0.204 | 45 / 46 | lxc2b225b93796e | netkit L3 |
| netkit-local | 10.42.0.116 | 47 / 48 | lxcd019ae5db5a7 | netkit L3 |
| netkit-remote | 10.42.1.243 | 19 / 20 | lxcb0f47bfec5f3 | netkit L3 |

Host device output shows `netkit mode l3 type primary policy forward`. Server routes 10.42.1.0/24 via 192.168.178.129 ens33; Agent routes 10.42.0.0/24 via 192.168.178.128 ens33. All three endpoints ready. 原始證據位於 results/e3/validation/dual-node/。

限制：本次為 C 的開發機功能驗證，不是 A 的正式 netperf 結果。正式量測需統一 API 位址、背景服務、硬體、版本、拓撲與量測參數。單節點 netkit 裝置證據仍應獨立補驗，不以雙節點證據替代。
