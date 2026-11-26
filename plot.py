#!/usr/bin/env python3
"""Plot per-mode median and nearest-rank p99 from complete benchmark CSVs."""

import argparse
import csv
import math
from pathlib import Path
from statistics import median

from scripts.bench_csv import FIELDS, METRICS, REPETITIONS, metric_value


CONDITIONS = (
    "experiment", "workload", "scenario", "payload_bytes", "connections",
    "hostname", "kernel",
)
FILTERS = CONDITIONS[:5]
METRIC_LABELS = {
    "throughput_mbps": "Throughput",
    "rate_ops_s": "Operation rate",
    "latency_mean_us": "Mean latency per run",
    "latency_p99_us": "p99 latency per run",
    "cpu_pct": "CPU utilization",
    "event_count": "Event count",
}


def load_measurements(paths, metric, filters):
    conditions = set()
    modes = {}
    for path in paths:
        with path.open(encoding="utf-8", newline="") as source:
            reader = csv.DictReader(source, strict=True)
            if reader.fieldnames != list(FIELDS):
                raise ValueError(f"{path} 的 CSV 欄位與共用格式不同")
            for row in reader:
                location = f"{path}:{reader.line_num}"
                if None in row or None in row.values():
                    raise ValueError(f"{location} 的欄位數不符")
                if row["metric"] != metric or any(row[key] != val for key, val in filters.items()):
                    continue
                try:
                    if row["unit"] != METRICS[metric]:
                        raise ValueError("指標的單位不符")
                    value = metric_value(metric, row["value"])
                    run = int(row["run"])
                    if not 1 <= run <= REPETITIONS:
                        raise ValueError(f"run 必須在 1 到 {REPETITIONS} 之間")
                    if not row["mode"].strip():
                        raise ValueError("mode 不可空白")
                    conditions.add(tuple(row[key] for key in CONDITIONS))
                    mode_runs = modes.setdefault(row["mode"], {})
                    if run in mode_runs:
                        raise ValueError(f"{row['mode']} 的第 {run} 次重複出現")
                    mode_runs[run] = value
                except ValueError as error:
                    raise ValueError(f"{location}：{error}") from error
    if not modes:
        raise ValueError("找不到符合指標和篩選條件的資料")
    if len(conditions) != 1:
        raise ValueError("一張圖須使用同一實驗條件、主機與核心，請加篩選條件或縮小輸入檔案範圍")
    for mode, runs in modes.items():
        if len(runs) != REPETITIONS:
            raise ValueError(f"{mode} 只有 {len(runs)} 次有效量測，應有 {REPETITIONS} 次")
    return conditions.pop(), modes


def draw(output, metric, condition, modes):
    from matplotlib.backends.backend_agg import FigureCanvasAgg
    from matplotlib.figure import Figure

    names = sorted(modes)
    medians, p99s = [], []
    for name in names:
        values = sorted(modes[name].values())
        medians.append(median(values))
        p99s.append(values[math.ceil(0.99 * len(values)) - 1])

    experiment, workload, scenario, payload, connections, _, _ = condition
    title = f"{experiment.upper()} / {workload} / {scenario}"
    details = []
    if payload:
        details.append(f"Payload {payload} B")
    if connections:
        details.append(f"Connections {connections}")
    if details:
        title += "\n" + " · ".join(details)

    figure = Figure(figsize=(max(6.4, 1.1 * len(names) + 2), 4.4), layout="constrained")
    FigureCanvasAgg(figure)
    axis = figure.subplots()
    positions = range(len(names))
    axis.bar(positions, medians, width=0.55, color="#27728a", label="Median across runs")
    axis.scatter(positions, p99s, color="#a64b07", marker="D", zorder=3,
                 label="p99 across runs (nearest rank)")
    axis.set_xticks(list(positions), names)
    axis.set_ylabel(f"{METRIC_LABELS[metric]} [{METRICS[metric]}]")
    axis.set_xlim(-0.5, len(names) - 0.5)
    axis.set_title(title)
    axis.set_ylim(bottom=0, top=max(p99s) * 1.24 or 1)
    axis.grid(axis="y", alpha=0.25)
    axis.set_axisbelow(True)
    axis.legend(loc="upper right")
    output.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(output, dpi=160)

    for name, middle, p99 in zip(names, medians, p99s):
        print(f"{name}\tn={REPETITIONS}\tmedian={middle:.6g}\tp99={p99:.6g}\t{METRICS[metric]}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path, nargs="+", help="CSV 檔案")
    parser.add_argument("--metric", choices=METRICS, required=True)
    parser.add_argument("--output", type=Path, required=True, help="輸出 .png 或 .svg")
    for field in FILTERS:
        parser.add_argument(f"--{field.replace('_', '-')}", help=f"只選取指定的 {field}")
    args = parser.parse_args()
    if args.output.suffix not in (".png", ".svg"):
        parser.error("--output 檔名須以 .png 或 .svg 結尾")
    filters = {field: getattr(args, field) for field in FILTERS if getattr(args, field) is not None}
    try:
        condition, modes = load_measurements(args.csv, args.metric, filters)
        draw(args.output, args.metric, condition, modes)
    except (csv.Error, ImportError, OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
