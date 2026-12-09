from pathlib import Path
import re
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

root = Path(__file__).resolve().parents[2]
modes = [
    ("veth", "e3-veth-same-node"),
    ("netkit", "e3-netkit-same-node"),
    ("hostNetwork", "e3-hostnetwork-same-node"),
]
symbols = ["__dev_queue_xmit", "net_rx_action", "process_backlog"]

fig, ax = plt.subplots(figsize=(10, 5))
width = 0.25
for offset, (label, folder) in enumerate(modes):
    path = root / "results/e4" / folder / "children.txt"
    text = path.read_text()
    values = []
    for symbol in symbols:
        match = re.search(
            r"^\s*([\d.]+)%\s+[\d.]+%\s+\[[^]]+\]\s+"
            + re.escape(symbol) + r"\s",
            text, re.MULTILINE,
        )
        if not match:
            raise SystemExit(f"Missing symbol {symbol}: {path}")
        values.append(float(match.group(1)))
    bars = ax.bar(
        [i + (offset - 1) * width for i in range(len(symbols))],
        values, width, label=label,
    )
    ax.bar_label(bars, fmt="%.2f", fontsize=8)

ax.set_xticks(range(len(symbols)), symbols)
ax.set_ylabel("Children (% of whole-VM samples)")
ax.set_title("E3 same-node TCP_STREAM: single-run perf observations")
ax.set_ylim(0, 40)
ax.legend()
fig.text(
    0.5, 0.02,
    "Overlapping inclusive percentages; not additive. "
    "Separate runs; hostNetwork uses lo with Cilium installed.",
    ha="center", fontsize=8,
)
fig.tight_layout(rect=(0, 0.06, 1, 1))
out = root / "figures/e4/e3-same-node-perf.png"
out.parent.mkdir(parents=True, exist_ok=True)
fig.savefig(out, dpi=180)
plt.close(fig)
print(f"Saved: {out}")
