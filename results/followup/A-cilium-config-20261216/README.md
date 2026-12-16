# A 的正式量測叢集 Cilium 設定（2026-12-16 擷取）

A 於 2026-12-16 從正式量測用的雙節點叢集擷取，供 F1／F2／F3 比對設定用。兩種模式都啟用 Hubble、Hubble Relay 停用，與 B 筆電上的補做叢集預設相同。

- `veth/`、`netkit/`：`cilium status --verbose`、`cilium config view`、節點與 Device Mode 紀錄（原檔，未修改）。
- 注意：擷取 netkit 設定時，代理節點核心為 6.8.0-155-generic，正式量測時為 6.8.0-151-generic。
