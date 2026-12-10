# E3.5 應用層正式量測

統一量測機的兩台 Ubuntu VM 使用 Linux `6.8.0-151-generic`。量測腳本固定為 PR #12 的 `16a1713`。每組均完成 NGINX、Redis SET、Redis GET 各 10 次，共 120 次。NGINX 使用 2 threads、每次 30 秒，Redis 每次 100000 個請求。

| 拓撲 | 連線數 | veth | netkit |
| --- | ---: | --- | --- |
| 同節點 | 100 | [原始紀錄](veth_same-node_20261210T163211Z-24031/) | [原始紀錄](netkit_same-node_20261210T161529Z-12491/) |
| 跨節點 | 25 | [原始紀錄](veth_cross-node_20261210T171620Z-3375/) | [原始紀錄](netkit_cross-node_20261210T170501Z-6717/) |

跨節點原先以 100 條連線執行，兩種模式皆在第一輪 NGINX 重現請求逾時。各自確認 25 條連線的 NGINX 短測可完成後，統一以 25 條連線補跑兩組跨節點。失敗批次和短測保留在 [診斷紀錄](diagnostics/)。同一拓撲內可以比較 veth 與 netkit。跨拓撲的連線數不同，差異同時受拓撲與負載影響。

四組均有 `COMPLETE`、環境紀錄及三份 CSV，備份時逐檔核對 SHA-256。量測期間未出現 Windows 待機事件。
