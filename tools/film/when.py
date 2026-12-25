"""python tools/film/when.py talk1.txt film.json out.txt     Puts real seconds behind '# event:n+s name'. The n-th such event (from 1), then so many seconds later."""
import json, re, sys
src, log, out = sys.argv[1:4]; ev = [{"e": "title", "t": 0.0}] + [x for x in json.load(open(log)) if x["e"] != "title"]; res = []; bad = 0; last = -1
for l in open(src, encoding="utf-8"):
    m = re.match(r"#\s+([a-z_0-9]+?)(?::(\d+))?([-+][\d.]+)?\s+(\w+(?: new)?)\s*$", l)
    if not m or re.match(r"#\s+[\d.]+\s", l): res.append(l); continue
    t = [x["t"] for x in ev if x["e"] == m[1]]; n = int(m[2] or 1)
    if len(t) < n: print("NO EVENT", l.strip(), "only", len(t)); bad += 1; continue
    s = t[n - 1] + float(m[3] or 0)
    if s < last: print("OUT OF ORDER", l.strip(), "%.1f after %.1f" % (s, last)); bad += 1
    last = s; res.append("# %.1f %s\n" % (s, m[4]))
open(out, "w", encoding="utf-8", newline="\n").write("".join(res)); print("%d scenes, %d problems" % (sum(x[0] == "#" for x in res), bad))
