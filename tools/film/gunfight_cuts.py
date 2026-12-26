# The gunfight trailer, read by trailer.py --plan=gunfight_cuts.py. Footage: scripts/tests/film_guns.gd. Lengths in bars (8/3 s).
import json, re
PRE = "g_" if DRAFT else "gf_"
CUTS = [
 ("one", .45, 2, 1.25), ("card", "1 DOWN", .5, 1.2), ("card", "999,999 TO GO", .5, 1.2),
 ("early1", 2.6, .5, 1.0), ("early1", 7.2, .5, 1.0), ("early2", 2.1, .5, 1.0), ("early2", 4.62, .5, 1.0), ("early1", 10.7, .5, 1.0), ("early3", 2.75, .5, 1.0), ("early2", 9.3, .5, 1.0),
 ("card", "BIGGER GUNS", .5, 1.2), ("late1", 2.55, .5, 1.0), ("late1", 9.4, .5, 1.0), ("late1", 6.5, .5, 1.0), ("late2", 10.0, .5, 1.0), ("scope", 2.45, 1, 1.1), ("late2", .9, .5, 1.0), ("late3", 7.95, .5, .9), ("late2", 5.0, .5, 1.0), ("late3", 2.0, .5, 1.0),
 ("leap", 1.55, 2, 1.0), ("card", "ALL 22 GUNS", .5, 1.2), ("swap", 0, 4, 1.0), ("card", "BIGGER TARGETS", .5, 1.2),
 ("hulk", 2.0, 1, 1.0), ("duel", 7.2, 1, .9), ("duel", 12.3, .5, .9), ("orbit", 1.2, 1.5, .9), ("above", 3.0, 1, 1.0),
 ("end", .7, 1.5, 1.4), ("card", "TITLE", 2, .9)]
NAMES = {w["id"]: w["name"].upper() for w in json.load(open(R + "data/weapons.json", encoding="utf8"))["guns"]}
def guns(take): return [(float(a), b) for a, b in re.findall(r'^EV +([\d.]+) gun .*?"id": "(\w+)"', open(O + PRE + take + ".log", encoding="utf8", errors="replace").read(), re.M)]
CUTS = [(t, a, b, v * (1.0 if t == "card" else 1.35 if (t, a) == ("late2", .9) or t in ("hulk", "orbit", "above") else 1.7)) for t, a, b, v in CUTS]          # the guns lead, the music follows
CAPS = {}
for i, (take, at, bars, vol) in enumerate(CUTS):
    if take == "swap": at = guns(take)[0][0]; CUTS[i] = (take, at, bars, vol)          # the first gun change lies on the beat
    if take in ("early1", "early2", "early3", "late1", "late2", "late3", "swap"):
        g = guns(take) + [(1e9, "")]; end = at + bars * BAR; CAPS[i] = [(max(0, t - at), min(end, u) - at, NAMES[k]) for (t, k), (u, _) in zip(g, g[1:]) if t < end - .05 and u > at + .05]
    if take in ("one", "scope", "leap", "end"): CAPS[i] = [({"one": .6, "end": .5}.get(take, 0), bars * BAR, NAMES[{"one": "pistol", "scope": "sniper", "leap": "rocketpod", "end": "railgun"}[take]])]
FULL = {"tense_1": 1.0, "tense_2": 1.0, "drive": 1.0}
MUSIC = [({"thin": 1.0}, 0, 3, 1.1, .3), (FULL, 4, 11, 1.0, .1), (dict(FULL, hero=.8), 39.5, 8, .78, .05), (dict(FULL, hero=.8), 45.5, 2, .78, .5), ({}, 0, 1.5, 0, 0), ({"dawn": 1.0, "drive": .6}, 40, 2, 1.7, 0)]
DUCK = [(12.45, 13.3, .22)]          # time stands still over the horde
MUSIC_DB = "-1dB"
SKIP = ()
def skips(take, at): return False
