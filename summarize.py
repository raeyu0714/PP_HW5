"""Validate Nova logs and plot OSU medians using the Python standard library."""
import csv
import math
import re
import sys
from collections import defaultdict
from pathlib import Path
from statistics import median

root = Path(sys.argv[1])
repeats = int(sys.argv[2])
checks = []
rows = []
configs = []
samples = defaultdict(list)
series = [('single', 'default'), ('single', 'tcp'), ('single', 'sm,self'), ('multi', 'tcp')]


def read(name):
    if not (root / (name + '.log.ok')).exists():
        return ''
    path = root / (name + '.log')
    return path.read_text(errors='replace') if path.exists() else ''


def check(name, passed):
    checks.append(('PASS ' if passed else 'FAIL ') + name)


def transport(name, data, tls, scope):
    settings = re.findall(r'^UCX_TLS=(.*)$', data, re.M)
    selected = re.findall(r'^.*?\b(self|intra-node|inter-node) cfg#(\d+) tag\(([^)]+)\)', data, re.M)
    for kind, index, lanes in selected:
        configs.append((name, tls, kind, index, lanes))
    peers = [lanes for kind, _, lanes in selected if kind == scope]
    if not peers or settings != [tls] * len(selected):
        return False
    if tls == 'tcp' or scope == 'inter-node':
        return all('tcp/' in lanes for lanes in peers)
    if tls == 'sm,self':
        return all('tcp/' not in lanes for lanes in peers)
    return True


trace = read('trace')
check('trace', re.search(r'BEGIN ucp_ep_create.*UCX_TLS=self.*self cfg#.*END ucp_ep_create Success', trace, re.S))
hello = read('hello')
check('hello', 'Hello world' in hello and transport('hello', hello, 'tcp', 'self'))
check('info', read('info').count('Hello world') == 2)
for name, scope in [('local', 'intra-node'), ('remote', 'inter-node')]:
    data = read(name)
    check(name, transport(name, data, 'all', scope) and
          "sent message 'Hello from rank 0'" in data and
          "received message 'Hello from rank 0'" in data)

for mode, tls in series:
    for test in ('latency', 'bw'):
        for i in range(1, repeats + 1):
            name = '{}-{}-{}-{}'.format(mode, tls, test, i)
            data = read(name)
            pairs = re.findall(r'^[ \t]*(\d+)[ \t]+(\d+(?:\.\d+)?)[ \t]*$', data, re.M)
            values = {int(size): float(value) for size, value in pairs}
            scope = 'intra-node' if mode == 'single' else 'inter-node'
            valid = transport(name, data, 'all' if tls == 'default' else tls, scope)
            valid = valid and len(values) == len(pairs) and len(values) >= 2
            check(name, valid)
            if valid:
                for size, value in sorted(values.items()):
                    rows.append((mode, tls, test, size, i, value))
                    samples[mode, tls, test, size].append(value)


def save(filename, header, records):
    with (root / filename).open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(header.split())
        writer.writerows(records)


save('transports.csv', 'case requested scope cfg lanes', configs)
save('raw.csv', 'mode tls test bytes repeat value', rows)
stats = [key + (len(v), median(v), min(v), max(v)) for key, v in sorted(samples.items())]
save('summary.csv', 'mode tls test bytes n median min max', stats)
check('complete repeats per size', bool(stats) and all(r[4] == repeats for r in stats))


def plot(test, title):
    points = [(m, t, size, val) for m, t, k, size, n, val, _, _ in stats
              if k == test and n == repeats and val > 0]
    if not points:
        return
    sizes = sorted({p[2] for p in points})
    lo = math.floor(math.log10(min(p[3] for p in points)))
    hi = max(lo + 1, math.ceil(math.log10(max(p[3] for p in points))))
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 980 510" font-family="sans-serif" font-size="14">',
           '<rect width="980" height="510" fill="white"/>',
           '<text x="80" y="35" font-size="22">OSU median {} · log scale</text>'.format(title)]
    def x(size):
        return 90 + 840 * sizes.index(size) / max(1, len(sizes)-1)
    def y(val):
        return 425 - 330 * (math.log10(val)-lo)/(hi-lo)
    for power in range(lo, hi+1):
        yi = y(10**power)
        svg.append('<path d="M90 {0}H930" stroke="#ccd5df"/><text x="78" y="{0}" text-anchor="end">{1:g}</text>'.format(yi, 10**power))
    for size in sizes[::max(1, math.ceil(len(sizes)/10))]:
        svg.append('<text x="{}" y="450" text-anchor="middle">{}</text>'.format(x(size), size))
    for j, (mode, tls) in enumerate(series):
        color = ['#114b98', '#b74500', '#008264', '#8544a4'][j]
        coords = [(x(s), y(v)) for m, t, s, v in points if (m, t) == (mode, tls)]
        if not coords:
            continue
        svg.append('<text x="{}" y="70" fill="{}">{} / {}</text>'.format(90+210*j, color, mode, tls))
        svg.append('<polyline fill="none" stroke="{}" stroke-width="2.5" points="{}"/>'.format(color, ' '.join('{},{}'.format(*p) for p in coords)))
        for a, b in coords:
            svg.append('<circle cx="{}" cy="{}" r="3" fill="{}"/>'.format(a, b, color))
    svg.append('<text x="510" y="485" text-anchor="middle">Message size (bytes)</text></svg>')
    (root / (test+'.svg')).write_text('\n'.join(svg))


plot('latency', 'latency (µs)')
plot('bw', 'bandwidth (MB/s)')
report = '\n'.join(checks) + '\n'
(root / 'checks.txt').write_text(report)
print(report)
sys.exit(int(any(line.startswith('FAIL') for line in checks)))
