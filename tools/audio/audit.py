"""Mix audit: what the per-file checks in analyze.py cannot see. Compares sounds with each other, the way an ear does.
    python tools/audio/audit.py [name-filter]
Prints outliers only: true peak, clicks at the edges, painful presence, wasted tail, weak attack, siblings that differ
too much or not at all, different sounds that are nearly the same, and each role's place in the mix."""
import sys, os, glob, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from concurrent.futures import ProcessPoolExecutor
from dsp import *
import sfx, gun_layers, battle

BANDS = np.geomspace(60, 16000, 25)
LONG = ("music", "siren", "ambience")

def one(f):
    x = load(f); m = x if x.ndim == 1 else x.mean(1); stem = os.path.basename(f)[:-4]; grp = os.path.basename(os.path.dirname(f))
    base = re.sub(r"_\d+$", "", stem); reg = sfx.REG.get(stem) or sfx.REG.get(base); loop = grp in LONG or bool(reg and reg["loop"])
    pk = np.abs(m).max() + 1e-9; n = len(m)
    up = signal.resample_poly(m[: SR * 12], 4, 1)
    p = np.abs(np.fft.rfft(m)) ** 2; fr = np.fft.rfftfreq(n, 1 / SR); P = p.sum() + 1e-20
    band = np.array([p[(fr >= a) & (fr < b)].sum() for a, b in zip(BANDS[:-1], BANDS[1:])]) / P
    # Pain lives at 2.5-6 kHz: how loud is that band alone, at its worst 50 ms?
    pres = loudness(bp(m, 2500, 6000), .05); body = loudness(lp(m, 250), .1)
    k = np.convolve(kweight(m) ** 2, np.ones(N(.02)) / N(.02), "same")
    env = 10 * np.log10(k / k.max() + 1e-9); live = np.nonzero(env > -40)[0]
    # Clicks: a jump in the last or first sample, or one inside bigger than anything the sound itself does nearby.
    d = np.abs(np.diff(m)); loc = maximum_filter1d(np.concatenate([d[:0], uniform_filter1d(d, 441)]), 3); spike = (d / (loc + .004)).max()
    return dict(stem=stem, base=base, grp=grp, loop=loop, sec=n / SR, tp=20 * np.log10(np.abs(up).max() + 1e-9), lufs=loudness(x, 0 if loop else .1), pres=pres, body=body,
                edge=-99 if loop else 20 * np.log10(max(abs(m[0]), abs(m[-1])) / pk + 1e-6), tail=0 if loop else (n - live[-1]) / SR, spike=float(spike),
                att=0 if loop else float(np.argmax(np.abs(m) > .5 * pk)) / SR, dead=float((np.abs(m) < 3e-4).mean()), band=band, env=np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, n), np.maximum(env, -50)))

def alike(a, b):
    """0..1: same colour, same shape, same length."""
    c = np.minimum(a["band"], b["band"]).sum(); e = 1 - np.abs(a["env"] - b["env"]).mean() / 25; l = min(a["sec"], b["sec"]) / max(a["sec"], b["sec"])
    return c * max(e, 0) * l

def main():
    want = sys.argv[1:]; fs = [f for f in sorted(glob.glob(OUT + "/**/*.wav", recursive=True)) if not want or any(w in f for w in want)]
    with ProcessPoolExecutor(8) as ex: rows = list(ex.map(one, fs, chunksize=8))
    by = {}; bad = 0
    for s in rows: by.setdefault(s["base"], []).append(s)
    for s in rows:
        o = []
        if s["tp"] > -.3: o.append("true peak %.1f" % s["tp"])
        if s["edge"] > -46: o.append("edge click %.0f dB" % s["edge"])
        if s["spike"] > 26 and not s["loop"]: o.append("inner click %.0f" % s["spike"])
        if s["pres"] > -17: o.append("piercing %.1f" % s["pres"])
        if s["tail"] > .25 and s["tail"] > .3 * s["sec"]: o.append("empty tail %.2fs" % s["tail"])
        if s["dead"] > .3 and not s["loop"] and not s["stem"].startswith(("reload_", "ui_", "footstep")): o.append("silent %.0f%%" % (100 * s["dead"]))
        if s["stem"].startswith(("fire_", "hit_", "gun_", "kill_", "turret_")) and "laser" not in s["stem"] and s["att"] > .03 and not s["loop"]: o.append("soft attack %.0f ms" % (1000 * s["att"]))
        if o: bad += 1; print("%-24s %5.2fs %6.1f  %s" % (s["stem"], s["sec"], s["lufs"], ", ".join(o)))
    print("-- families: loudness spread and sameness")
    for b, v in by.items():
        if len(v) < 2 or v[0]["grp"] in LONG: continue
        sp = np.ptp([s["lufs"] for s in v]); sm = min((alike(p, q) for i, p in enumerate(v) for q in v[:i]), default=0); hi = max((alike(p, q) for i, p in enumerate(v) for q in v[:i]), default=0)
        if sp > 1.2 or hi > .97: bad += 1; print("%-24s spread %.1f dB, closest pair %.2f, farthest %.2f" % (b, sp, hi, sm))
    print("-- different names, nearly the same sound")
    firsts = [v[0] for v in by.values() if v[0]["grp"] not in LONG]; pairs = [(alike(p, q), p["base"], q["base"]) for i, p in enumerate(firsts) for q in firsts[:i]]
    for a, p, q in sorted(pairs, reverse=True)[:14]:
        if a > .72: print("   %.2f  %s / %s" % (a, p, q))
    print("-- families, loudest first: loudness, presence, low body, seconds")
    for b, v in sorted(by.items(), key=lambda t: -t[1][0]["lufs"]): print("   %-20s %6.1f %6.1f %6.1f %6.2f" % (b, *[np.mean([s[k] for s in v]) for k in ("lufs", "pres", "body", "sec")]))
    print("%d files, %d outliers" % (len(rows), bad))

if __name__ == "__main__": main()
