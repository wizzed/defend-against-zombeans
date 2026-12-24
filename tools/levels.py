"""When did a bot game reach each level?  python tools/levels.py shots/runs/one/f*.csv"""
import csv, sys, os
for f in sys.argv[1:]:
    r = [x for x in csv.DictReader(open(f)) if (x.get('level') or '').isdigit()]
    if not r: print(os.path.basename(f), 'no levels'); continue
    goal = max(int(x['kills']) for x in r); got = {}
    for x in r: got.setdefault(int(x['level']), x)
    l = r[-1]; print('%-28s t %5s kills %8s xp %9s level %2s guns %3s hall %s score %s by hand %s' % (os.path.basename(f)[:-4], l['t'], l['kills'], l['xp'], l['level'], l['guns'], l['hall'], l['score'], l['gunkills']))
    print('   ', '  '.join('%d: %dm %s' % (k, int(x['t']) / 60, x['kills']) for k, x in sorted(got.items()) if k in (2, 5, 10, 15, 20, 25, 30)))
