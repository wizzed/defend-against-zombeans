"""Pacing of one bot game: python tools/pace.py shots/runs/one/x.csv
Minutes on each Siren level, kills per minute there, share of kills made by hand, danger to the Town Hall, downs."""
import csv, sys
for p in sys.argv[1:]:
    r = list(csv.DictReader(open(p, encoding="utf8")))
    f = lambda x, k: float(x.get(k) or 0)
    print("==", p.split("/")[-1], "%d rows, %.0f kills at %.1f min" % (len(r), f(r[-1], "kills"), f(r[-1], "t") / 60))
    lv = 0; start = r[0]
    for a in r + [None]:
        if a is None or f(a, "siren") != lv:
            if lv:
                e = r[-1] if a is None else a; m = (f(e, "t") - f(start, "t")) / 60; k = f(e, "kills") - f(start, "kills")
                part = [x for x in r if f(start, "t") <= f(x, "t") <= f(e, "t")]
                print("  L%d %5.1f min  %7.0f kills/min  hand %2.0f%%  hall low %3.0f%%  at cap %2.0f%%  alive max %d  downs %d" % (lv, m, k / max(m, .01), 100 * (f(e, "gunkills") - f(start, "gunkills")) / max(k, 1), 100 * min(f(x, "hall") for x in part), 100 * sum(f(x, "volume") >= 0.95 * max(f(y, "volume") for y in part) for x in part) / len(part), max(f(x, "alive") for x in part), f(e, "downs") - f(start, "downs")))
            if a is None: break
            lv = f(a, "siren"); start = a
    marks = [1e3, 1e4, 1e5, 2.5e5, 5e5, 7.5e5, 1e6]
    print("  reached:", ", ".join("%g at %.1f" % (m, next(f(x, "t") for x in r if f(x, "kills") >= m) / 60) for m in marks if f(r[-1], "kills") >= m))
