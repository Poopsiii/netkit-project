#!/usr/bin/env python3
"""結果整理（E2、E5 共用）：summary 印出中位數對照表，sweep 畫封包大小／連線數折線圖。

一個資料夾只能放同一種實驗與情境（例如 E5 的 e1000 與 vmxnet3 分開放）。

用法（在專案根目錄）：
  python3 scripts/e2/report.py summary results/e2/dev-1202 > results/e2/dev-1202/summary.md
  python3 scripts/e2/report.py sweep results/e2/dev-1202 --workload TCP_STREAM \
      --metric throughput_mbps --by payload --output figures/e2-stream-throughput.png

sweep 的 --by payload 使用 connections=1 的資料；--by connections 使用
payload=1024 B 的資料（connections=1 取自封包大小掃描）。
每個點為十次量測的中位數，陰影為十次的最小值到最大值。
"""

import argparse
import csv
from collections import defaultdict
from pathlib import Path
from statistics import median

MODE_ORDER = ["loopback", "host", "veth", "netkit", "veth-bpf", "netkit-bpf"]
# 對照欄：(A, B)，資料夾同時有這兩種模式時才顯示 (A − B) / B
PAIRS = [("netkit", "veth"), ("netkit-bpf", "veth-bpf"), ("netkit-bpf", "netkit")]
COLORS = {"loopback": "#7a7a7a", "host": "#7a7a7a", "veth": "#27728a", "netkit": "#a64b07"}
UNITS = {
    "throughput_mbps": "Mbit/s", "rate_ops_s": "ops/s", "latency_mean_us": "us",
    "latency_p99_us": "us", "cpu_pct": "%",
}
CONN_SWEEP_PAYLOAD = "1024"


def load(directory):
    """回傳 {(workload, payload, conns, metric): {mode: [values]}}，並檢查主機與核心一致。"""
    data = defaultdict(lambda: defaultdict(list))
    machines, settings = set(), set()
    files = sorted(Path(directory).glob("*.csv"))
    if not files:
        raise SystemExit(f"{directory} 沒有 CSV")
    for path in files:
        with path.open(encoding="utf-8", newline="") as source:
            for row in csv.DictReader(source):
                machines.add((row["hostname"], row["kernel"]))
                settings.add((row["experiment"], row["scenario"]))
                key = (row["workload"], row["payload_bytes"], row["connections"], row["metric"])
                data[key][row["mode"]].append(float(row["value"]))
    if len(machines) != 1:
        raise SystemExit(f"資料來自多台主機或多個核心：{machines}")
    if len(settings) != 1:
        raise SystemExit(f"一個資料夾只能有一種實驗與情境：{settings}")
    for key, modes in data.items():
        for mode, values in modes.items():
            if len(values) != 10:
                raise SystemExit(f"{key} {mode} 有 {len(values)} 筆，應為 10")
    experiment, scenario = settings.pop()
    return data, machines.pop(), f"{experiment.upper()} / {scenario}"


def ordered(modes):
    return [m for m in MODE_ORDER if m in modes] + sorted(set(modes) - set(MODE_ORDER))


def summary(args):
    data, (host, kernel), label = load(args.directory)
    all_modes = ordered({m for modes in data.values() for m in modes})
    pairs = [p for p in PAIRS if p[0] in all_modes and p[1] in all_modes]
    print(f"# {label} 結果摘要\n\n來源：`{args.directory}`，主機 `{host}`，核心 `{kernel}`。"
          "數值為十次量測的中位數；「A vs B」為 (A − B) / B；"
          "「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。\n")
    for metric in UNITS:
        keys = sorted((k for k in data if k[3] == metric),
                      key=lambda k: (k[0], int(k[2]), int(k[1])))
        if not keys:
            continue
        print(f"## {metric}（{UNITS[metric]}）\n")
        print("| workload | payload B | conns | " + " | ".join(all_modes)
              + "".join(f" | {a} vs {b}" for a, b in pairs) + " | 最大／最小 |")
        print("| --- | ---: | ---: | " + " | ".join("---:" for _ in all_modes + pairs) + " | ---: |")
        for key in keys:
            med = {m: median(v) for m, v in data[key].items()}
            cells = [f"{med[m]:.1f}" if m in med else "—" for m in all_modes]
            diffs = [f"{(med[a] - med[b]) / med[b] * 100:+.1f}%" if a in med and med.get(b) else "—"
                     for a, b in pairs]
            spreads = [max(v) / min(v) for v in data[key].values() if min(v) > 0]
            spread = f"{max(spreads):.2f}×" if spreads else "—"
            print(f"| {key[0]} | {key[1]} | {key[2]} | " + " | ".join(cells)
                  + "".join(f" | {d}" for d in diffs) + f" | {spread} |")
        print()


def sweep(args):
    from matplotlib.backends.backend_agg import FigureCanvasAgg
    from matplotlib.figure import Figure

    data, (host, kernel), label = load(args.directory)
    series = defaultdict(dict)  # mode -> {x: values}
    for (workload, payload, conns, metric), modes in data.items():
        if workload != args.workload or metric != args.metric:
            continue
        if args.by == "payload" and conns == "1":
            x = int(payload)
        elif args.by == "connections" and payload == CONN_SWEEP_PAYLOAD:
            x = int(conns)
        else:
            continue
        for mode, values in modes.items():
            series[mode][x] = values
    if not series:
        raise SystemExit("找不到符合條件的資料")

    figure = Figure(figsize=(7, 4.4), layout="constrained")
    FigureCanvasAgg(figure)
    axis = figure.subplots()
    for mode in ordered(series):
        xs = sorted(series[mode])
        axis.plot(xs, [median(series[mode][x]) for x in xs], marker="o",
                  color=COLORS.get(mode), label=mode)
        axis.fill_between(xs, [min(series[mode][x]) for x in xs],
                          [max(series[mode][x]) for x in xs],
                          color=COLORS.get(mode), alpha=0.15, linewidth=0)
        print(mode, "\t".join(f"{x}:{median(series[mode][x]):.1f}" for x in xs), sep="\t")
    if args.by == "payload":
        axis.set_xscale("log", base=2)
        axis.set_xlabel("Payload size [B] (connections = 1)")
        fixed = "connections = 1"
    else:
        axis.set_xlabel(f"Concurrent connections (payload = {CONN_SWEEP_PAYLOAD} B)")
        fixed = f"payload = {CONN_SWEEP_PAYLOAD} B"
    xs_all = sorted({x for s in series.values() for x in s})
    axis.set_xticks(xs_all, [str(x) for x in xs_all])
    axis.set_ylabel(f"{args.metric} [{UNITS[args.metric]}]")
    axis.set_ylim(bottom=0)
    axis.set_title(f"{label} / {args.workload} ({fixed})\n"
                   f"median of 10 runs, band = min–max · {kernel}", fontsize=10)
    axis.grid(alpha=0.25)
    axis.legend()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(args.output, dpi=160)
    print(args.output)


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("summary")
    p.add_argument("directory")
    p.set_defaults(func=summary)
    p = sub.add_parser("sweep")
    p.add_argument("directory")
    p.add_argument("--workload", required=True, choices=["TCP_STREAM", "TCP_RR", "TCP_CRR"])
    p.add_argument("--metric", required=True, choices=list(UNITS))
    p.add_argument("--by", required=True, choices=["payload", "connections"])
    p.add_argument("--output", type=Path, required=True)
    p.set_defaults(func=sweep)
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
