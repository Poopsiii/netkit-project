#!/usr/bin/env python3
"""E5 網卡對照圖：e1000 與 vmxnet3 下 host／veth／netkit 的 TCP_RR 與 TCP_STREAM。

用法（在專案根目錄）：
  python3 scripts/e5/plot_e5.py results/e5/dev-e1000-v3 results/e5/dev-vmxnet3-v2 \
      --output figures/e5-nic-comparison.png

每個資料夾須為同一種網卡（scenario），各模式各 10 次。
資料夾有 veth-bpf／netkit-bpf 時一併畫出：顏色與不掛 BPF 的同一裝置相同，加斜線區分。
長條為十次中位數，細線為十次最小值到最大值，長條頂端標中位數。
"""

import argparse
import csv
from pathlib import Path
from statistics import median

MODES = ["host", "veth", "netkit", "veth-bpf", "netkit-bpf"]
# 依 dataviz 參考調色盤的前三個類別色，已用 validate_palette.js 驗證（淺色背景）
COLORS = {"host": "#257de0", "veth": "#f47230", "netkit": "#00b894",
          "veth-bpf": "#f47230", "netkit-bpf": "#00b894"}
TEXT, TEXT_2, GRID = "#1f1f1f", "#6b6b6b", "#e6e6e6"
PANELS = [("TCP_RR", "rate_ops_s", "TCP_RR 64 B — transactions/s"),
          ("TCP_STREAM", "throughput_mbps", "TCP_STREAM 16 KB — Mbit/s")]


def load(directory):
    rows = []
    for path in sorted(Path(directory).glob("*.csv")):
        with path.open(encoding="utf-8", newline="") as source:
            rows += list(csv.DictReader(source))
    scenarios = {r["scenario"] for r in rows}
    if len(scenarios) != 1:
        raise SystemExit(f"{directory} 須只有一種 scenario，收到 {scenarios}")
    nic = scenarios.pop().removeprefix("cross-vm-")
    values = {}
    for r in rows:
        values.setdefault((r["workload"], r["metric"], r["mode"]), []).append(float(r["value"]))
    for key, v in values.items():
        if len(v) != 10:
            raise SystemExit(f"{directory} {key} 有 {len(v)} 筆，應為 10")
    return nic, values


def compact(x):
    return f"{x / 1000:.1f}K" if x >= 1000 else f"{x:.0f}"


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("directories", nargs="+")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--data-label", default="Dev data",
                        help="註腳中的資料說明，正式結果例如 \"Formal run 2026-12-11, 10 s per run, VMware CPL0\"")
    args = parser.parse_args()

    from matplotlib.backends.backend_agg import FigureCanvasAgg
    from matplotlib.figure import Figure
    from matplotlib.ticker import FuncFormatter

    groups = [load(d) for d in args.directories]
    modes = [m for m in MODES if any(k[2] == m for _, values in groups for k in values)]
    bpf = any(m.endswith("-bpf") for m in modes)
    figure = Figure(figsize=(12 if bpf else 10, 4.6), layout="constrained")
    FigureCanvasAgg(figure)
    axes = figure.subplots(1, 2)
    width = 0.8 / len(modes)
    for axis, (workload, metric, title) in zip(axes, PANELS):
        top = 0
        for gi, (nic, values) in enumerate(groups):
            for mi, mode in enumerate(modes):
                v = values.get((workload, metric, mode))
                if not v:
                    continue
                x = gi + (mi - (len(modes) - 1) / 2) * width
                m = median(v)
                axis.bar(x, m, width=width, color=COLORS[mode], edgecolor="white",
                         linewidth=2, label=mode if gi == 0 else None, zorder=2,
                         hatch="///" if mode.endswith("-bpf") else None)
                axis.vlines(x, min(v), max(v), color=TEXT_2, linewidth=1, zorder=3)
                axis.annotate(compact(m), (x, max(v)), xytext=(0, 3),
                              textcoords="offset points", ha="center", va="bottom",
                              fontsize=8.5 if len(modes) <= 3 else 7.5, color=TEXT)
                top = max(top, max(v))
        axis.set_xticks(range(len(groups)), [nic for nic, _ in groups], color=TEXT)
        axis.set_ylim(0, top * 1.15)
        axis.yaxis.set_major_formatter(FuncFormatter(lambda y, _: compact(y) if y else "0"))
        axis.set_title(title, fontsize=10.5, color=TEXT, loc="left")
        axis.grid(axis="y", color=GRID, linewidth=1)
        axis.set_axisbelow(True)
        for side in ("top", "right", "left"):
            axis.spines[side].set_visible(False)
        axis.spines["bottom"].set_color(GRID)
        axis.tick_params(axis="y", colors=TEXT_2, length=0)
        axis.tick_params(axis="x", length=0)
    axes[0].legend(frameon=False, loc="upper left", labelcolor=TEXT)
    figure.suptitle("E5: cross-VM throughput by virtual NIC"
                    + (", with and without BPF redirect" if bpf else " (netkit without BPF)"),
                    fontsize=12, color=TEXT, x=0.01, ha="left")
    figure.text(0.01, -0.02,
                "Median of 10 runs; whisker = min–max. netperf/netserver pinned to CPU 1 (-T 1,1); "
                f"vmxnet3 RX steered to queue 0; e1000 TSO/GSO off. {args.data_label}, kernel 6.8.",
                fontsize=8, color=TEXT_2, ha="left", va="top")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(args.output, dpi=160, bbox_inches="tight")
    print(args.output)


if __name__ == "__main__":
    main()
