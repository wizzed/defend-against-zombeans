"""python tools/film/fit.py talk.txt film_seconds     Does every scene have time to be said? About 2.7 words a second, a breath between lines."""
import sys
sc = []; end = float(sys.argv[2])
for l in open(sys.argv[1], encoding="utf8"):
    if l[0] == "#": sc.append([float(l.split()[1]), l.split()[2], 0, 0])
    elif l[0] in "AB": sc[-1][2] += len(l.split(":", 1)[1].split()); sc[-1][3] += 1
for a, b in zip(sc, sc[1:] + [[end, "end", 0, 0]]):
    need = a[2] / 2.7 + a[3] * .08; have = b[0] - a[0]
    print("%-6s %-9s %6.1f  needs %4.1f of %5.1f" % ("TIGHT" if need > have else "long" if have - need > 14 else "", a[1], a[0], need, have))
print(sum(s[2] for s in sc), "words,", end, "s")
