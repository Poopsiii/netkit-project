#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 6 ]]; then
    echo "Usage: $0 NAMESPACE CLIENT_POD TARGET_IP TEST SIZE_BYTES SECONDS" >&2
    exit 2
fi

namespace=$1 client=$2 target=$3 test=$4 size=$5 seconds=$6
case "$test" in
    TCP_STREAM)
        global_args=(-f m)
        test_args=(-m "$size")
        keys=THROUGHPUT,THROUGHPUT_UNITS
        ;;
    TCP_RR|TCP_CRR)
        global_args=(-j)
        test_args=(-r "$size,$size")
        keys=THROUGHPUT,THROUGHPUT_UNITS,MEAN_LATENCY,P99_LATENCY
        ;;
    *)
        echo "Unsupported test: $test" >&2
        exit 2
        ;;
esac

cpu_snapshot() {
    awk '/^cpu / {
        busy = $2 + $3 + $4 + $7 + $8 + $9
        print busy, busy + $5 + $6
        exit
    }' /proc/stat
}

read -r busy_before total_before < <(cpu_snapshot)
raw=$(timeout "$((seconds + 30))s" sudo k3s kubectl -n "$namespace" exec "$client" \
    -- /opt/netperf/netperf "${global_args[@]}" \
    -H "$target" -p 22065 -t "$test" -l "$seconds" -P 0 \
    -- "${test_args[@]}" -k "$keys")
read -r busy_after total_after < <(cpu_snapshot)

printf '%s\n' "$raw" >&2
printf '%s\n' "$raw" | awk -F= -v test="$test" \
    -v busy_before="$busy_before" -v busy_after="$busy_after" \
    -v total_before="$total_before" -v total_after="$total_after" '
    function number(value) { return value ~ /^[0-9]+([.][0-9]+)?$/ }
    function fail(message) { print message > "/dev/stderr"; exit 1 }
    { value[$1] = $2 }
    END {
        rate = value["THROUGHPUT"]
        units = value["THROUGHPUT_UNITS"]
        if (!number(rate) || rate <= 0) fail("Missing or invalid THROUGHPUT")
        if (total_after <= total_before) fail("Invalid CPU snapshot")

        if (test == "TCP_STREAM") {
            if (units != "10^6bits/s") fail("Unexpected TCP_STREAM units: " units)
            printf "throughput_mbps,%.3f\n", rate
        } else {
            mean = value["MEAN_LATENCY"]
            p99 = value["P99_LATENCY"]
            if (units != "Trans/s") fail("Unexpected transaction units: " units)
            if (!number(mean) || !number(p99)) fail("Missing or invalid latency fields")
            printf "rate_ops_s,%.3f\nlatency_mean_us,%.3f\nlatency_p99_us,%.3f\n", rate, mean, p99
        }

        printf "cpu_pct,%.3f\n", 100 * (busy_after - busy_before) / (total_after - total_before)
    }'
