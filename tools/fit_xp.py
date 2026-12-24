"""Experience per kill at every old level threshold, from bot games: python tools/fit_xp.py shots/runs/one/f*.csv"""
import csv, sys, os
L = [0,1000,1700,2500,3800,5500,7500,9700,12200,15000,21000,27600,35000,42700,51000,60000,71500,84800,100000,115500,132000,150000,177000,210000,250000,293000,343000,400000,530000,700000]
out = {}
for f in sys.argv[1:]:
    r = [x for x in csv.DictReader(open(f)) if (x.get('xp') or '').isdigit()]
    if not r: continue
    top = 50000 if '_0' in f and any(k in os.path.basename(f) for k in ('AN', 'AF')) else 1000000
    row = []
    for i, k in enumerate(L):
        want = k * top / 1e6; hit = next((x for x in r if int(x['kills']) >= want and want > 0), None)
        row.append(int(hit['xp']) * 1e6 / top / k if hit else None)
    out[os.path.basename(f)[:-8]] = row
names = list(out); print('level  kills  ' + ' '.join('%10s' % n for n in names))
for i in range(1, 30): print('%5d %7d ' % (i + 1, L[i]) + ' '.join('%10s' % ('%.1f' % out[n][i] if out[n][i] else '-') for n in names))
