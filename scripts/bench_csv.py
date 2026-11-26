"""Run a benchmark adapter and write the shared CSV format."""

import csv
from datetime import datetime, timezone
import math
import os
from pathlib import Path
import platform
import socket
import subprocess
import sys
import tempfile


FIELDS = (
    "experiment", "mode", "workload", "scenario", "payload_bytes",
    "connections", "run", "started_utc", "hostname", "kernel",
    "metric", "unit", "value",
)
METRICS = {
    "throughput_mbps": "Mbit/s",
    "rate_ops_s": "ops/s",
    "latency_mean_us": "us",
    "latency_p99_us": "us",
    "cpu_pct": "%",
    "event_count": "count",
}
REPETITIONS = 10
USAGE = (
    "用法：bash run_bench.sh OUT.csv EXPERIMENT MODE WORKLOAD SCENARIO "
    "PAYLOAD_BYTES CONNECTIONS -- COMMAND [ARG ...]\n"
    "PAYLOAD_BYTES 和 CONNECTIONS 可用 - 表示不適用。"
)


def optional_positive_int(value):
    if value in ("", "-"):
        return ""
    if not value.isascii() or not value.isdecimal() or int(value) < 1:
        raise ValueError(f"預期正整數或 -，收到 {value!r}")
    return str(int(value))


def metric_value(metric, raw_value):
    if metric not in METRICS:
        raise ValueError(f"未定義的指標 {metric!r}")
    try:
        value = float(raw_value)
    except ValueError as error:
        raise ValueError(f"{metric} 的值必須是數字，收到 {raw_value!r}") from error
    if not math.isfinite(value) or value < 0:
        raise ValueError(f"{metric} 的值必須是有限的非負數")
    if metric == "event_count":
        if not raw_value.isascii() or not raw_value.isdecimal():
            raise ValueError("event_count 請輸出非負整數")
        return int(raw_value)
    return value


def parse_adapter_output(stdout):
    measurements = {}
    for row in csv.reader(stdout.splitlines(), strict=True):
        if len(row) != 2:
            raise ValueError("量測程式的每行標準輸出必須是 metric,value")
        metric, raw_value = row
        if metric in measurements:
            raise ValueError(f"同一次量測重複輸出 {metric}")
        measurements[metric] = metric_value(metric, raw_value)
    if not measurements:
        raise ValueError("量測程式沒有輸出指標")
    return measurements


def run_benchmark(args):
    if len(args) < 9 or args[7] != "--":
        raise ValueError(USAGE)
    output, experiment, mode, workload, scenario, payload, connections = args[:7]
    if any(not field.strip() or "\n" in field or "\r" in field
           for field in (experiment, mode, workload, scenario)):
        raise ValueError("實驗、模式、工作負載和情境都必須是非空白的單行文字")
    output = Path(output)
    if output.suffix != ".csv":
        raise ValueError("輸出檔名須以 .csv 結尾")
    if output.exists():
        raise ValueError(f"輸出已存在，請使用新的檔名：{output}")
    payload = optional_positive_int(payload)
    connections = optional_positive_int(connections)
    if platform.system() != "Linux":
        raise ValueError("請在專題 Ubuntu VM 執行量測")
    virt = subprocess.run(
        ["systemd-detect-virt", "--vm"], capture_output=True, text=True, check=False
    )
    os_release = platform.freedesktop_os_release()
    if virt.stdout.strip() != "vmware" or (os_release.get("ID"), os_release.get("VERSION_ID")) != ("ubuntu", "24.04"):
        raise ValueError("請在 VMware Ubuntu 24.04 專題 VM 執行量測")

    machine = (socket.gethostname(), platform.release())
    expected_metrics = None
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="utf-8", newline="", dir=output.parent, prefix=".bench-"
    ) as temporary:
        writer = csv.writer(temporary, lineterminator="\n")
        writer.writerow(FIELDS)
        for run in range(1, REPETITIONS + 1):
            started = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
            print(f"第 {run}/{REPETITIONS} 次", file=sys.stderr)
            try:
                completed = subprocess.run(args[8:], stdout=subprocess.PIPE, text=True, check=True)
                measurements = parse_adapter_output(completed.stdout)
                if expected_metrics is None:
                    expected_metrics = set(measurements)
                if set(measurements) != expected_metrics:
                    raise ValueError("每次量測必須輸出相同的指標")
            except (ValueError, OSError, csv.Error, subprocess.CalledProcessError) as error:
                raise ValueError(f"第 {run} 次量測失敗：{error}") from error
            for metric, value in measurements.items():
                writer.writerow((
                    experiment, mode, workload, scenario, payload, connections,
                    run, started, *machine, metric, METRICS[metric], value,
                ))
        temporary.flush()
        # Publish only complete results and fail atomically if another run used this filename.
        os.link(temporary.name, output)
    print(output)


if __name__ == "__main__":
    try:
        if sys.argv[1:] in (["-h"], ["--help"]):
            print(USAGE)
        else:
            run_benchmark(sys.argv[1:])
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
