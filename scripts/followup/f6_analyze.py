#!/usr/bin/env python3
"""F6 分析：彙整 f6_e1000_stream.sh 的計數器前後差與火焰圖（folded stacks）占比。

用法：python3 scripts/followup/f6_analyze.py results/followup/F6-e1000-stream-YYYYMMDD > OUT/analysis.md
計數器：VM1 的 .before／.after 涵蓋整次 netperf（約 20 秒）；VM2 的只涵蓋偵測到流量後的 10 秒。
火焰圖占比＝含該函式的樣本數 ÷ 全部樣本數（4 顆 vCPU × 10 秒，含 idle）。
"""
import collections
import re
import sys
from pathlib import Path

d = Path(sys.argv[1])
NCPU = 4
MODES = ['host', 'netkit']


def sections(path):
    s, cur = collections.OrderedDict(), None
    for line in path.read_text(encoding='utf-8', errors='replace').splitlines():
        if line.startswith('## '):
            cur = line[3:]
            s[cur] = []
        elif cur:
            s[cur].append(line)
    return s


def nstat(lines):
    r = {}
    for l in lines:
        p = l.split()
        if len(p) >= 2 and p[1].isdigit():
            r[p[0]] = int(p[1])
    return r


def ethtool(lines):
    return {m.group(1): int(m.group(2)) for l in lines if (m := re.match(r'\s+(\S+):\s+(\d+)$', l))}


def percpu(lines, name):
    for l in lines:
        p = l.split()
        if p and p[0].rstrip(':') == name:
            return [int(x) for x in p[1:1 + NCPU]]
    return [0] * NCPU


def irq(lines, nic):
    tot = 0
    for l in lines:
        if l.rstrip().endswith(nic):
            tot += sum(int(x) for x in l.split()[1:1 + NCPU])
    return tot


def nic_of(vm):
    env = (d / vm / 'environment.txt').read_text(encoding='utf-8', errors='replace')
    return re.search(r'experiment_nic=(\S+)', env).group(1)


def counters(vm, mode, r):
    p = d / vm / f'{mode}-run{r}'
    b, a = sections(Path(f'{p}.before')), sections(Path(f'{p}.after'))
    tcp = {}
    for sec in a:
        if sec.startswith('nstat') and not sec.endswith('root ns') or (mode == 'host' and sec == 'nstat root ns'):
            nb, na = nstat(b.get(sec, [])), nstat(a[sec])
            tcp = {k: na.get(k, 0) - nb.get(k, 0) for k in na}
    eb, ea = ethtool(b['ethtool -S']), ethtool(a['ethtool -S'])
    eth = {k: ea[k] - eb.get(k, 0) for k in ea}
    nic = nic_of(vm)
    soft = {k: [x - y for x, y in zip(percpu(a['softirqs'], k), percpu(b['softirqs'], k))] for k in ('NET_TX', 'NET_RX')}
    return dict(tx=eth.get('tx_packets', 0), rx=eth.get('rx_packets', 0), restart=eth.get('tx_restart_queue', 0),
                retrans=tcp.get('TcpRetransSegs', 0), irq=irq(a['interrupts'], nic) - irq(b['interrupts'], nic),
                net_tx=sum(soft['NET_TX']), net_rx=soft['NET_RX'])


CATS = [
    ('idle（halt）', lambda s: s.endswith('pv_native_safe_halt')),
    ('e1000_xmit_frame', lambda s: 'e1000_xmit_frame' in s),
    ('net_tx_action', lambda s: 'net_tx_action' in s),
    ('process_backlog', lambda s: 'process_backlog' in s),
    ('e1000_clean', lambda s: 'e1000_clean' in s),
    ('netperf／netserver 行程', lambda s: s.startswith(('netperf', 'netserver'))),
    ('ksoftirqd', lambda s: s.startswith('ksoftirqd')),
]


def flame(vm, mode, r):
    tot, c = 0, [0] * len(CATS)
    for line in (d / vm / f'{mode}-run{r}.folded').read_text(encoding='utf-8', errors='replace').splitlines():
        st, n = line.rsplit(' ', 1)
        st, n = st.strip(), int(n)
        tot += n
        for i, (_, fn) in enumerate(CATS):
            if fn(st):
                c[i] += n
    return [100 * x / tot for x in c]


def throughput(mode, r):
    t = (d / 'vm1' / f'{mode}-run{r}.netperf.txt').read_text(encoding='utf-8', errors='replace').split()
    return float(t[-1])


print(f'# F6 分析（由 `scripts/followup/f6_analyze.py {d.as_posix()}` 產生）\n')
print('## VM1（送出端）計數器，整次 netperf（約 20 秒）\n')
print('| 量測 | Mbit/s | tx 封包 | 網卡中斷 | 封包／中斷 | NET_TX softirq | 封包／NET_TX | NET_RX（CPU0／CPU1） | tx_restart_queue | 重傳 |')
print('| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: | ---: |')
for m in MODES:
    for r in (1, 2, 3):
        c = counters('vm1', m, r)
        print(f"| {m} {r} | {throughput(m, r):.0f} | {c['tx']:,} | {c['irq']:,} | {c['tx'] / max(c['irq'], 1):.1f} | "
              f"{c['net_tx']:,} | {c['tx'] / max(c['net_tx'], 1):.0f} | {c['net_rx'][0]:,}／{c['net_rx'][1]:,} | "
              f"{c['restart']:,} | {c['retrans']:,} |")
print('\n## VM2（接收端）計數器，偵測到流量後 10 秒\n')
print('| 量測 | rx 封包 | 網卡中斷 | 封包／中斷 | NET_RX（CPU0／CPU1） |')
print('| --- | ---: | ---: | ---: | --- |')
for m in MODES:
    for r in (1, 2, 3):
        c = counters('vm2', m, r)
        print(f"| {m} {r} | {c['rx']:,} | {c['irq']:,} | {c['rx'] / max(c['irq'], 1):.1f} | {c['net_rx'][0]:,}／{c['net_rx'][1]:,} |")
for vm, title in (('vm1', 'VM1（送出端）'), ('vm2', 'VM2（接收端）')):
    print(f'\n## {title}火焰圖占比（% of 4 vCPU × 10 s，含該函式的樣本）\n')
    print('| 量測 | ' + ' | '.join(k for k, _ in CATS) + ' |')
    print('| --- |' + ' ---: |' * len(CATS))
    for m in MODES:
        for r in (1, 2, 3):
            print(f'| {m} {r} | ' + ' | '.join(f'{x:.1f}' for x in flame(vm, m, r)) + ' |')
