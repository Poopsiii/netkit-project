# E4 正式追蹤紀錄

- [E2 單 VM](e2/)使用 TCP_RR 64 B。veth 與 netkit 均觀測到每筆交易約 4 次指定介面的 `netif_rx` 事件。直方圖呈現追蹤 hook 間隔，包含其他處理時間。
- [E3 veth](e3-veth/)與 [E3 netkit 同節點](e3-netkit/same-node/)使用 TCP_STREAM 1024 B。兩個同節點 Pod 都在主 VM。veth 同節點的客戶端對應主機介面在負載時記到 146445 次 `netif_rx`，netkit 同節點則記到 1 次。
- E3 跨節點比較採用 [veth 原批](e3-veth/cross-node/)與 [netkit 補跑](e3-netkit-cross-retest/cross-node/)，兩端核心均為 `6.8.0-151-generic`。veth 客戶端對應主機介面的閒置／負載計數為 7／70658，netkit 為 5／1。[首次 netkit 跨節點](e3-netkit/cross-node/)的 Agent 核心為 `6.8.0-155-generic`，保留供追查。

- [E3 hostNetwork](e3-hostnetwork/)為保留 Cilium netkit 的叢集上的主機網路對照。同節點走 `lo`，跨節點走主 VM 的 `enp0s17`。兩組皆以 TCP_STREAM 1024 B 產出閒置／負載計數及 CPU 火焰圖，裝置計數涵蓋 VM 背景流量。

E3 的計數以主 VM 裝置名稱彙整，表述限於對應的客戶端介面。計數與 perf 使用不同的負載執行，CPU 取樣也涵蓋主 VM 的背景活動。每個情境各做一次追蹤，吞吐以先前 E3 重複量測為準。
