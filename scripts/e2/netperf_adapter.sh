#!/usr/bin/env bash
# E2-2 量測轉接器：跑一次 netperf，依 docs/benchmark.md 輸出 metric,value
#
# 用法：netperf_adapter.sh CLIENT_NS TARGET TEST SIZE CONNS [SECONDS] [CPUS]
#   TEST  = TCP_STREAM | TCP_RR | TCP_CRR
#   SIZE  = STREAM 為每次 send 的位元組（-m）；RR/CRR 為 request=response 大小（-r）
#   CONNS = 並行 netperf 數。多連線時：吞吐/交易數加總、平均延遲取平均、
#           p99 取各連線 p99 的最大值（近似值，報告時須註明）
#   CLIENT_NS 為 - 時直接在 root network namespace 執行 netperf（E5 的 host 模式）
#   CPUS  = 選用，傳給 netperf -T，例如 1,1 表示本機 netperf 與遠端 netserver 都綁 CPU 1。
#           每條連線都綁同一組 CPU，建議只在 CONNS=1 時使用（E5 使用，E2 不使用）
#   cpu_pct = 量測期間「執行本腳本的 VM」的 CPU 使用率（/proc/stat 差值）。
#             E2 的 client 與 server 在同一台 VM，含兩端與 softirq；E5 只含 client 端 VM
# 需以 root 執行（ip netns exec）。原始 netperf 輸出寫到標準錯誤。
set -euo pipefail

ns=$1 target=$2 test=$3 size=$4 conns=$5 secs=${6:-10} cpus=${7:-}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

# STREAM 用 -f m 讓 THROUGHPUT 以 10^6 bits/s 回報；
# RR/CRR 不可加 -f m，否則 THROUGHPUT 會變成位元率而不是 Trans/s。
case $test in
    TCP_STREAM)     fmt=(-f m); opt=(-m "$size");       keys=THROUGHPUT,THROUGHPUT_UNITS ;;
    TCP_RR|TCP_CRR) fmt=();     opt=(-r "$size,$size"); keys=THROUGHPUT,THROUGHPUT_UNITS,MEAN_LATENCY,P99_LATENCY ;;
    *) echo "未知的 TEST：$test" >&2; exit 2 ;;
esac

cpu_snapshot() {  # 輸出：busy total
    awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; print t-$5-$6, t}' /proc/stat
}

if [[ $ns == - ]]; then run_in=(); else run_in=(ip netns exec "$ns"); fi
if [[ -n $cpus ]]; then pin=(-T "$cpus"); else pin=(); fi

read -r busy1 total1 < <(cpu_snapshot)
pids=()
for i in $(seq "$conns"); do
    "${run_in[@]}" netperf -H "$target" -t "$test" -l "$secs" "${fmt[@]}" "${pin[@]}" -P 0 \
        -- "${opt[@]}" -k "$keys" > "$tmp/$i.out" 2> "$tmp/$i.err" &
    pids+=($!)
done
failed=0
for p in "${pids[@]}"; do wait "$p" || failed=1; done
read -r busy2 total2 < <(cpu_snapshot)

# 先印出 netperf 的原始輸出與錯誤，失敗時才看得到原因
cat "$tmp"/*.out "$tmp"/*.err >&2
(( failed == 0 )) || { echo "netperf 回傳非零狀態（$test，ns=$ns，target=$target）" >&2; exit 1; }

# 每個連線都必須有結果，且單位正確，否則視為失敗
for i in $(seq "$conns"); do
    grep -q '^THROUGHPUT=' "$tmp/$i.out" || { echo "第 $i 條連線沒有結果" >&2; exit 1; }
    units=$(sed -n 's/^THROUGHPUT_UNITS=//p' "$tmp/$i.out")
    if [[ $test == TCP_STREAM ]]; then
        [[ $units == '10^6bits/s' ]] || { echo "STREAM 單位應為 10^6bits/s，收到 $units" >&2; exit 1; }
    else
        [[ $units != *bits* ]] || { echo "$test 單位應為交易數，收到 $units" >&2; exit 1; }
    fi
done

awk -F= -v test="$test" -v n="$conns" '
    $1=="THROUGHPUT"   { t += $2 }
    $1=="MEAN_LATENCY" { m += $2 }
    $1=="P99_LATENCY"  { if ($2 > p) p = $2 }
    END {
        if (test == "TCP_STREAM") printf "throughput_mbps,%.3f\n", t
        else printf "rate_ops_s,%.3f\nlatency_mean_us,%.3f\nlatency_p99_us,%.3f\n", t, m/n, p
    }' "$tmp"/*.out

awk -v b1="$busy1" -v t1="$total1" -v b2="$busy2" -v t2="$total2" \
    'BEGIN { printf "cpu_pct,%.3f\n", 100 * (b2-b1) / (t2-t1) }'
