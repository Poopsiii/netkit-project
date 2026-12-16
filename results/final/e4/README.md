# E4 正式追蹤紀錄

- [E2 單 VM](e2/)使用 TCP_RR 64 B。veth 與 netkit 均觀測到每筆交易約 4 次指定介面的 `netif_rx` 事件。直方圖呈現追蹤 hook 間隔，包含其他處理時間。
- [E3 veth](e3-veth/)與 [E3 netkit 同節點](e3-netkit/same-node/)使用 TCP_STREAM 1024 B。兩個同節點 Pod 都在主 VM。veth 同節點的客戶端對應主機介面在負載時記到 146445 次 `netif_rx`，netkit 同節點則記到 1 次。
- E3 跨節點比較採用 [veth 原批](e3-veth/cross-node/)與 [netkit 補跑](e3-netkit-cross-retest/cross-node/)，兩端核心均為 `6.8.0-151-generic`。veth 客戶端對應主機介面的閒置／負載計數為 7／70658，netkit 為 5／1。[首次 netkit 跨節點](e3-netkit/cross-node/)的 Agent 核心為 `6.8.0-155-generic`，保留供追查。

- [E3 hostNetwork](e3-hostnetwork/)為保留 Cilium netkit 的叢集上的主機網路對照。同節點走 `lo`，跨節點走主 VM 的 `enp0s17`。兩組皆以 TCP_STREAM 1024 B 產出閒置／負載計數及 CPU 火焰圖，裝置計數涵蓋 VM 背景流量。

E3 的計數以主 VM 裝置名稱彙整，表述限於對應的客戶端介面。netkit 的「1 次」只代表客戶端對應的主機介面幾乎沒有進入 backlog；依 Linux 6.8 的 `netkit_xmit()`，封包從 netkit 交給目的 Pod 的 `eth0` 時仍會呼叫 `__netif_rx()`，也就是仍會經過一次 backlog。這段事件記在 Pod 內的 `eth0` 上，不在上述計數範圍內，本次也沒有直接計數，因此不能解讀為整條路徑都沒有經過 backlog。計數與 perf 使用不同的負載執行，CPU 取樣也涵蓋主 VM 的背景活動。每個情境各做一次追蹤，吞吐以先前 E3 重複量測為準。

## 重現步驟

在專題 Ubuntu VM 使用 Linux `6.8.0-151-generic`。先確認 `bpftrace`、同核心版本的 `perf`、netperf 和 netkit 專用 iproute2 工具均可用。正式量測使用 FlameGraph 提交 `41fee1f99f9276008b7cd112fca19dc3ea84ac32`，工作目錄為 `~/FlameGraph`。

### E2 單 VM

從 repo 根目錄執行。先用 `ip netns list` 確認沒有正在使用的 `e2-cli` 或 `e2-srv`，再依序跑兩種模式。獨立 PID 命名空間讓腳本清理測試用 netserver 時保留 VM 原有服務。

```bash
out=$(mktemp -d "$HOME/e4-e2-replay.XXXXXX")
for mode in veth netkit; do
    sudo unshare --fork --pid --mount-proc \
        bash scripts/e4/run_e4_smoke.sh "$mode" "$out" || break
    sudo env FLAMEGRAPH_DIR="$HOME/FlameGraph" \
        unshare --fork --pid --mount-proc \
        bash scripts/e4/capture_flamegraph.sh "$mode" "$out" || break
done
```

### E3 雙 VM

依 [雙節點設定](../../../docs/e3-dual-node-setup.md) 建立 K3s 與 Cilium，並依 [E3 netperf 文件](../../../scripts/e3/README.md) 準備 `e3-netperf` 的 netperf ConfigMap。兩個節點和 Cilium 都須就緒，測試 namespace 中的 netperf Pods 須先清空。

原追蹤腳本保存在 [veth](e3-veth/run-veth.sh)、[netkit](e3-netkit/run-netkit.sh)、[netkit 跨節點補跑](e3-netkit-cross-retest/run-netkit-cross-retest.sh) 和 [hostNetwork](e3-hostnetwork/run-hostnetwork.sh)。將要跑的腳本複製到主 VM 使用者家目錄下的獨立子目錄，核對腳本中的 `repo`、`fg`、`client`、`agent` 與 kubeconfig 路徑，再在主 VM 用 `sudo bash 腳本路徑` 執行。腳本會建立新的輸出目錄。每輪先確認 Cilium datapath 符合腳本所要求的模式，hostNetwork 對照使用本次量測的 Cilium netkit 叢集。完成後核對 `COMPLETE`、Pod 位置、計數紀錄與 SVG。
