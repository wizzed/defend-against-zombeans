"""The Siren and everything that calls, warns, celebrates or blows around it.

    python tools/sound/fx/siren.py [filter ...]     makes the families whose name contains a filter (no filter: all, takes minutes)
    python tools/sound/fx/siren.py proof            prints the comparison with a real two-tone rotor siren

THE MACHINE. A real air raid siren is a fan in a drum with holes: every hole that passes lets a puff of air out. Two drums sit on one axle, one with 10 holes, one with 12,
so they always sound 6:5 apart, a minor third, however fast they turn. Here it is built the same way: one axle speed, one table per drum with its holes (no two holes quite
equal, so the axle itself growls along), hiss that comes in the same puffs, motor whirr, a big flared horn, a head that turns, the canyon wall that answers.
The minor third is the luck of it: with the low drum on D, G, C#, E the pair is D F, G Bb, C# E, E G: notes of Dm and Bb, Gm, A. A third drum of 15 holes makes it a minor chord
(10:12:15), one of 16 holes a major one (10:12:16 = C# E A, D F Bb). So the Siren never plays a tune, it wails, and its turning points sit on the chords of the battle music."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
import numpy as np
from scipy.ndimage import uniform_filter1d
from score import *
from desk import takes, save, save_long, seamless, TARGETS
BEAT = R * 2 // 3; LOOP = 96 * BEAT   # 32,000 samples a beat, 3,072,000 for 64 s
F = lambda s: float(hz(midi(s)))
DO = {}
def make(*names):
    def deco(fn): DO.update({n: fn for n in names}); return fn
    return deco

# ---------------------------------------------------------------- the machine
def drum(ports, fmax, g, duty=.40, edge=.10, uneven=.05, top=10500, tilt=.55):
    """One turn of a drum as a table: every hole opens, stays open, closes. Only overtones below `top` when it turns fastest."""
    N = 16384; th = np.arange(N) / N * ports; k = np.floor(th).astype(int) % ports; u = th % 1
    w = duty * (1 + g.uniform(-uneven, uneven, ports))[k]; h = (1 + g.uniform(-uneven, uneven, ports))[k]; c = .5 + g.uniform(-uneven, uneven, ports)[k] * .25
    a = np.clip((w / 2 + edge / 2 - np.abs(u - c)) / edge, 0, 1) * h
    S = np.fft.rfft(a); S[0] = 0; q = np.arange(len(S)) * fmax / ports; S *= (np.arange(len(S)) / ports) ** tilt / (1 + np.exp(np.minimum(50, (q - top * .85) / (top * .05)))); a = np.fft.irfft(S, N); return a / np.sqrt((a ** 2).mean())
def spin(tab, rev): u = (rev % 1) * len(tab); i = u.astype(np.int64); f = u - i; return tab[i % len(tab)] * (1 - f) + tab[(i + 1) % len(tab)] * f
def track(keys, n, over=1.6, wob=22, rate=5.2, g=None, hics=()):
    """Speed of the low drum in Hz. keys: [(second, Hz, how it goes on from here)]: up motor on, fights its own weight; dn power off, coasts; go straight; - stays.
    It shoots over the top by about `over` semitones and shivers into place. wob: cents of a cheeky wobble that grows while it holds. hics: seconds where it hiccups."""
    t = np.arange(n) / R; f = np.full(n, float(keys[0][1])); semi = np.zeros(n)
    for (t0, a, how), (t1, b, nxt) in zip(keys, keys[1:]):
        i, j = int(t0 * R), min(n, int(t1 * R)); u = (np.arange(i, j) / R - t0) / max(t1 - t0, 1e-6); c = {"up": 2.6, "dn": 1.5}.get(how, 0)
        f[i:j] = a + (b - a) * ((1 - np.exp(-c * u)) / (1 - np.exp(-c)) if c else u) if how != "-" else a
        f[j:] = b
        if how == "up" and nxt == "-":
            k = np.arange(j, min(n, j + int(1.6 * R))) - j; s = k / R; semi[j:j + len(k)] += over * 1.65 * np.exp(-s / .22) * np.sin(2 * np.pi * 2.3 * s)
        if how == "-": s = (t1 - t0) * u; semi[i:j] += wob / 100 * np.clip((s - .35) / 1.0, 0, 1) * np.clip((t1 - t0 - s) / .12, 0, 1) * np.sin(2 * np.pi * rate * s)
    for h in hics: semi += 5.0 * np.exp(-((t - h) / .032) ** 2) - 2.0 * np.exp(-((t - h - .1) / .04) ** 2)
    f = uniform_filter1d(uniform_filter1d(f, int(.07 * R), mode="nearest"), int(.05 * R), mode="nearest")
    if g is not None: semi = semi + wander(n / R, 1.3, g, .06)[:n]
    return f * 2 ** (semi / 12)
def hicgate(n, hics):
    """The gulp of air that is missing after a hiccup."""
    t = np.arange(n) / R; a = np.ones(n)
    for h in hics: a *= 1 - .93 * np.exp(-((t - h - .085) / .034) ** 4)
    return a
def horn(x, size=1.0, bite=1.0, drive=1.8, open_=None):
    """The big flared horn: nothing below its mouth size, three humps where it honks (500 to 1400 Hz), dark above. open_: 0..1 curve, a lid that opens like a mouth."""
    s = 1 / size; x = hp(x, 210 * s, 2); x = eq(x, "peak", 560 * s, 7, 1.6); x = eq(x, "peak", 930 * s, 6.5, 2.0); x = eq(x, "peak", 1420 * s, 4.5, 2.0)
    x = x / (np.sqrt((x[np.abs(x) > 1e-6] ** 2).mean()) + 1e-12) * .3 if np.any(x) else x
    if open_ is not None: x = svf(x, 420 + (4600 * bite - 420) * np.clip(open_, 0, 1) ** 1.5, .9)
    x = tube(x, drive, .1); x = lp(x, 3000 * bite, 2); x = eq(x, "peak", 3700, -6, .8); return hp(x, 90, 2)
def siren(keys, d, g, ports=(10, 12), mix=(1, .8), over=1.6, wob=22, rate=5.2, hics=(), size=1.0, bite=1.0, drive=1.8, air=.10, whirr=.05, turn=0, phase=0.0, gates=None, power=1.4, lid=True, fade_=(.25, .6), tilt=.55):
    """A whole siren, dry, d seconds. gates: one loudness curve per drum (shutters). turn: turns of the head per second."""
    n = int(d * R); f = track(keys, n, over, wob, rate, g, hics); t = np.arange(n) / R; fmax = f.max() * 1.02
    if turn: f = f * 2 ** (-14 / 1200 * np.sin(2 * np.pi * (turn * t + phase)))
    rev = np.cumsum(f / ports[0]) / R; y = np.zeros(n); puff = np.zeros(n)
    a = (f / fmax) ** power * hicgate(n, hics); i, j = int(fade_[0] * R), int(fade_[1] * R); a[:i] *= np.sin(np.linspace(0, np.pi / 2, i)) ** 2; a[-j:] *= np.cos(np.linspace(0, np.pi / 2, j)) ** 2
    for k, (p, m) in enumerate(zip(ports, mix)):
        if np.isscalar(m) and m == 0: continue
        w = spin(drum(p, fmax * p / ports[0], g, tilt=tilt), rev) * m * (1 if gates is None else gates[k]); y += w; puff += np.maximum(w, 0)
    hiss = bp(white(d, g)[:n], 500, 5200, 1) * puff * air * 3
    w = bp(white(d, g)[:n], 260, 1300, 1) * (.35 + .65 * np.abs(np.sin(np.pi * 2 * rev))) + .10 * np.sin(2 * np.pi * rev * 4)
    head = 1.0 if not turn else .70 + .30 * np.cos(2 * np.pi * (turn * t + phase))
    x = horn((y + hiss) * a, size, bite, drive, (a * head if turn else a) ** .6 if lid else None)
    x = x * (a ** .35 if lid else 1) * (head ** .8 if turn else 1); return x + w * whirr * (f / fmax) * np.minimum(1, a * 4)
def slap(x, near=.52, far=.94, db=-11, wetdb=-17, dark=1500, tail=1.8):
    """The canyon answers: two walls, each darker than the last, and a little of its hollow. Mono."""
    x = pad(x, len(x) + int(tail * R)); y = x.copy()
    for d, a, c in ((near, db, dark), (far, db - 5, dark * .65)): i = int(d * R); y[i:] += lp(x, c, 2)[:-i] * amp(a)
    return y + mono(wet(lp(x, 2200, 1), "cave"))[:len(x)] * amp(wetdb)

# ---------------------------------------------------------------- the song: five stems, 24 bars, one wail language
class Loop:
    """64 seconds that bite their own tail. Everything is written in beats (0 to 96); a wail that runs past the end goes on at the start."""
    def __init__(s, seed): s.x = np.zeros(LOOP); s.log = []; s.g = rng(seed)
    def put(s, beat, y, gain=1.0):
        i = int(round(beat * BEAT)) % LOOP
        while len(y): m = min(len(y), LOOP - i); s.x[i:i + m] += y[:m] * gain; y = y[m:]; i = 0
    def wail(s, text, gain=1.0, hics=(), far_=None, **k):
        """'0 A2 up | 4 D4 - | 8 D4 dn | 12 D3' : beat, note of the low drum, what it does next."""
        q = [w.split() for w in text.split("|")]; b0 = float(q[0][0]); keys = [((float(w[0]) - b0) * 2 / 3, F(w[1]), w[2] if len(w) > 2 else "-") for w in q]
        s.log += [(b0 + a[0] * 1.5, b0 + b[0] * 1.5, w[1]) for w, a, b in zip(q, keys, keys[1:]) if a[2] == "-"]
        d = keys[-1][0]; gates = k.pop("gates", None); gates = gates(d, b0) if gates else None
        x = siren(keys, d, rng(int(s.g.integers(1 << 30))), hics=[(h - b0) * 2 / 3 for h in hics], gates=gates, **k); s.put(b0, slap(x, **(far_ or {})), gain); return s
    def out(s, name): print(name, "wailing on", " ".join("%g-%g:%s" % q for q in s.log)); x = hp(s.x, 70); x = x * amp(TARGETS[name]["lufs"] - loud(x)); two = limit(np.concatenate([x, x]), -1.5)[LOOP:]; return save_long(name, two)
def shutters(pattern, step=1.0, soft=.045, low=.03):
    """Lids in front of each drum: one string per drum, x open, . shut, one letter per `step` beats, going round. For Loop.wail(gates=)."""
    def f(d, b0):
        n = int(d * R); i = (np.arange(n) / BEAT / step).astype(int); return [np.maximum(low, uniform_filter1d(np.array([c == "x" for c in p], float)[i % len(p)], int(soft * R))) for p in pattern]
    return f

@make("siren_t1")
def t1(name):
    """aaaoooOOOOOOOooooouuuu. One old siren on the far roof, no hurry. Long wails, long rests."""
    L = Loop(11); k = dict(ports=(10, 12), mix=(1, .42), over=1.3, wob=30, rate=4.2, size=1.1, bite=.9, tilt=.8, drive=1.5, turn=1 / 16, whirr=.03, far_=dict(db=-8, wetdb=-13, dark=1200))
    L.wail("0 A2 up | 4 D4 - | 9 D4 dn | 16 D3 up | 20 G4 - | 23.5 G4 dn | 28 C#4 - | 30 C#4 dn | 35 A2", hics=[2.02], **k)
    L.wail("40 A2 up | 44 D4 - | 46 D4 dn | 49 G3 up | 52 G4 - | 54 G4 dn | 56 E4 - | 59.5 E4 dn | 66 G2", **k)
    L.wail("71 A2 up | 73 D4 - | 76 D4 dn | 80 G3 up | 82 G4 - | 87 G4 dn | 88 E4 - | 89.5 E4 dn | 94.5 G2", hics=[78.6], **k)
    return L.out(name)
@make("siren_t2")
def t2(name):
    """wooOOOP-ooo ... wooOOOP-ooo. The second roof, nearer, both drums wide open, wails every bar or two and answers the first."""
    L = Loop(22); k = dict(mix=(1, .95), over=1.8, wob=26, bite=1.0, tilt=.8, drive=1.8, turn=1 / 8, whirr=.035, far_=dict(db=-11, wetdb=-17))
    L.wail("1 A2 up | 4 D4 - | 6 D4 dn | 8 A3 up | 10 D4 - | 12 D4 dn | 15 D3 dn | 16 D3 up | 18 G4 - | 21 G4 dn | 24 E4 - | 27 E4 dn | 31 A2", hics=[2.6], **k)
    L.wail("34 A2 up | 36 D4 - | 37.5 D4 dn | 39 G3 up | 40 D4 - | 43 D4 dn | 46.5 A2", phase=.3, **k)
    L.wail("48 D3 up | 50 G4 - | 51 G4 dn | 52.5 G3 up | 54 G4 - | 55.5 G4 dn | 57 E4 - | 60 E4 up | 61 C#5 - | 62.5 C#5 dn | 67 A2", hics=[53.2], **k)
    L.wail("72 A2 up | 74 D4 - | 75 D4 dn | 76.5 G3 up | 78 D4 - | 79.5 D4 dn | 80.5 A3 up | 82 G4 - | 86 G4 dn | 88 E4 - | 91 E4 dn | 95.5 A2", phase=.6, **k)
    return L.out(name)
@make("siren_t3")
def t3(name):
    """HEE-hoo-HEE-hoo, wowowow. The fat one with lids: both drums run, shutters let out one, then the other. Real ones call it hi-lo and pulse."""
    L = Loop(33); k = dict(mix=(1, 1), over=1.5, wob=14, size=1.0, bite=1.1, tilt=.9, drive=2.6, turn=3 / 16, whirr=.05, far_=dict(db=-13, wetdb=-19), lid=False)
    hilo = shutters(["..xx", "xx.."]); quick = shutters([".x", "x."]); puls = shutters(["x.", "x."]); wow = shutters(["xxx.", "xxx."], .5, .09, .12)
    L.wail("2.5 G2 up | 4 D3 - | 15.5 D3 go | 16 G3 - | 23.5 G3 go | 24 E3 - | 28.5 E3 dn | 31 D2", gates=hilo, **k)
    L.wail("36 G2 up | 38 D3 - | 47.5 D3 dn | 49 G2 up | 50 G3 - | 55.5 G3 go | 56 C#4 - | 60 C#4 dn | 63 D2", gates=wow, **k)
    L.wail("64 G2 up | 65 D3 - | 71.5 D3 go | 72 D4 - | 76 D4 dn | 78 D2", gates=quick, **k)
    L.wail("79 G2 up | 80 G3 - | 87.5 G3 go | 88 E3 - | 90.5 E3 dn | 93 D2", gates=puls, **k)
    return L.out(name)
@make("siren_t4")
def t4(name):
    """weeOOWEEoowEEoow! Fast wail, up a beat, down a beat, a third drum bites on top, the head spins. Bars on, bars off."""
    L = Loop(44); k = dict(ports=(10, 12, 15), over=1.6, wob=0, bite=1.15, tilt=.85, drive=2.4, turn=3 / 8, whirr=.05, power=1.1, far_=dict(db=-14, wetdb=-20, dark=1800), fade_=(.12, .5)); mi, ma = (10, 12, 15), (10, 12, 16)
    def run(b, n, lo, hi, ports, step=1.0, end=2.0, **q):
        b -= step; s = "%g %s up" % (b, lo)   # b is the first peak
        for i in range(n): s += " | %g %s - | %g %s dn | %g %s %s" % (b + (2 * i + 1) * step, hi, b + (2 * i + 1.18) * step, hi, b + (2 * i + 2) * step, lo, "up" if i < n - 1 else "dn")
        z = b + 2 * n * step; L.wail(s + " | %g A2" % (z + end), **{**k, "ports": ports, "mix": (1, .9, .55), **q})
    run(2, 3, "D4", "D5", mi); run(10, 2, "D4", "D5", ma, end=1.5, hics=[11.4]); run(18, 3, "G3", "G4", mi, end=.9); run(26, 3, "E4", "C#5", ma, end=1.5)
    run(36, 1, "D4", "D5", mi, 2.0, 2); run(44, 1, "D4", "D5", ma, 1.0, 1); run(48, 2, "G3", "G4", mi, 2.0, 0.5); run(58, 2, "C#4", "C#5", ma, 1.0, 2)
    run(68, 4, "D4", "D5", mi, .5, 1.0); run(74, 2, "D4", "D5", ma, 1.0, 2); run(80, 3, "G3", "G4", mi, 1.0, 1); run(88, 2, "C#4", "C#5", ma, 1.0, 1.5, hics=[89.4])
    return L.out(name)
@make("siren_t5")
def t5(name):
    """WHOOP! WHOOP! WHOOP! ha-ha-ha-WAAAAAH. Everything at once and past the red line: yelps, a rattling lid, one great howl per round. Then it has to breathe."""
    L = Loop(55); mi, ma = (10, 12, 15), (10, 12, 16); k = dict(mix=(1, .95, .8), over=2.6, wob=45, rate=6.4, bite=1.25, tilt=1.0, drive=3.2, turn=3 / 4, whirr=.07, power=.9, far_=dict(db=-15, wetdb=-21, dark=1900), fade_=(.05, .3))
    def yelp(b, n, lo, hi, ports, step=1.0, up=.62):
        for i in range(n): c = b + (i - up) * step; L.wail("%g %s up | %g %s - | %g %s dn | %g %s" % (c, lo, c + up * step, hi, c + .74 * step, hi, c + .97 * step, lo), .95, **{**k, "ports": ports, "over": .8, "fade_": (.03, .07)})
    def howl(b, up, hold, dn, lo, hi, ports, hics=(), gates=None): L.wail("%g %s up | %g %s - | %g %s dn | %g %s" % (b, lo, b + up, hi, b + up + hold, hi, b + up + hold + dn, lo), hics=hics, gates=gates, **{**k, "ports": ports})
    ha = shutters(["x.", "x.", "x."], .5, .03, .08)
    yelp(1, 3, "D4", "D5", mi); howl(5, 3, 1.5, 2.2, "D4", "D5", ma, [6.2]); yelp(13, 2, "D4", "D5", ma); howl(15, 1, 5, 1.5, "G3", "G4", mi, gates=ha); howl(22.7, 1.3, 3, 2, "C#4", "C#5", ma, [26.4])
    yelp(33, 2, "D4", "D5", mi); howl(35, 1, 2, 2, "D4", "D5", mi, gates=ha); yelp(44, 6, "D4", "D5", ma, .5); howl(47, 1, 4, 1.5, "G3", "G4", mi, [50.5]); yelp(56, 3, "E4", "C#5", ma); howl(59.2, .8, 1.2, 1, "C#4", "C#5", ma)
    howl(64, 4, 3.8, 3, "D3", "D5", mi, [66.3, 70.2]); yelp(76, 3, "D4", "D5", ma); yelp(80, 3, "G3", "G4", mi); howl(83, 1, 2.4, .5, "G4", "G5", mi, gates=ha); howl(87, 1, 4.2, 1.8, "C#4", "C#5", ma, [90.3])
    return L.out(name)

# ---------------------------------------------------------------- odd parts
def norm(x, a=1.0): return x / (np.abs(x).max() + 1e-12) * a
def metal(g, f=420, t60=.35, d=.6, hard=.4, ms=1.2, soft=3200):
    """A struck piece of iron plate: crooked overtones, the high ones die first."""
    q = f * np.array([1, 1.58, 2.24, 2.92, 3.86, 5.1]) * g.uniform(.97, 1.03, 6); return norm(lp(modal(mallet(ms, hard, g), q, t60 / (q / q[0]) ** .7, 1 / np.arange(1, 7) ** .6, d), soft, 1))
def thud(d=.25, hi=210, lo=80, t60=.16, drive=2.0):
    """The weight behind a blow: a drop with overtones a small speaker can play."""
    t = T(d); f = lo + (hi - lo) * np.exp(-t / .028); return tube(np.sin(2 * np.pi * np.cumsum(f) / R) * perc(d, .0015, t60), drive)
def clunk(g, f=330, d=.4): """ka-TONK. A lever as long as an arm lands in its notch."""; return layer((0, lp(white(.008, g), 5200) * perc(.008, .0005, .01), .5), (0, thud(d * .7, 230, 95, .14), .9), (.002, metal(g, f, .16, d), .45), (.034, metal(g, f * 1.31, .09, d * .6), .28))
def steam(d, g, a=.02, t60=.8, lo=700, hi=4200): """pshhhh"""; n = int(d * R); return svf(hp(white(d, g), 400), hi * np.exp(-T(d)[:n] / (t60 * .8)) + lo, .8) * perc(d, a, t60)[:n]
def glue(x, drive=1.8, thr=-16, ratio=3.5, ceil=-1.5):
    """The press: every loud thing goes through it once."""
    x = comp(norm(x, .8), thr, ratio, .004, .07, 5.0); return limit(tube(x, drive, .06), ceil)
def cut(x, d, b=.05): return fade(pad(hp(x, 32), int(d * R)), .001, b)   # the filter takes out what the uneven clipping pushed to one side
def boom(g, d=2.4):
    """ba-BOOOM. One fat blow, a second right on its heels, and a cloud that rolls away."""
    n = int(d * R); t = T(d); f = 62 + 190 * np.exp(-t / .085); body = tube(np.sin(2 * np.pi * np.cumsum(f) / R) * perc(d, .002, 1.25), 4.0)
    cloud = svf(pink(d, g), 220 + 5200 * np.exp(-t / .16), .7) * perc(d, .002, 1.5); cloud += bp(pink(d, g), 160, 700, 1) * perc(d, .05, 1.9) * (1 + .4 * wander(d, 9, g)[:n]) * .8
    return layer((0, lp(white(.012, g), 7000) * perc(.012, .0004, .02), 1.1), (0, body, 1.12), (0, cloud, 1.2), (.105, thud(.5, 260, 62, .4, 3), .7), (.105, lp(white(.25, g), 2600) * perc(.25, .001, .2), .8))
def junk(g, d=2.6, n=9, first=.18):
    """Bits of tower come down: few, each one clear, and a hubcap that spins on its rim until it lies flat: wowowowowrrrr."""
    out = [(0, np.zeros(int(d * R)))]
    for i in range(n): t = first + (d * .55) * (i / n) ** 1.3 + g.uniform(0, .08); out.append((t, metal(g, g.uniform(260, 900), g.uniform(.12, .4), .6), g.uniform(.25, .55) * (1 - .5 * t / d)))
    t = d * .38; gap = .19
    while gap > .021 and t < d - .1: out.append((t, metal(g, 610 * g.uniform(.985, 1.015), .16, .25, ms=2.2), .34 * (gap / .19) ** .35)); t += gap; gap *= .885
    return pad(layer(*out), int(d * R))
def whine(d, g, lo="D4", oct_=1.55, ports=(10, 12, 15)):
    """wuuuuUUUUIIIIII! The Siren past its red line: faster and faster, shaking more and more. d seconds, then nothing."""
    n = int(d * R); u = np.linspace(0, 1, n); shake = np.sin(2 * np.pi * np.cumsum(5 + 9 * u) / R) * (.15 + .75 * u ** 2); f = F(lo) * 2 ** (oct_ * u ** 1.35 + shake / 12); rev = np.cumsum(f / 10) / R; y = sum(spin(drum(p, f.max() * p / 10, g, uneven=.05 + .02 * k), rev) * m for k, (p, m) in enumerate(zip(ports, (1, .9, .7)))); a = .35 + .65 * u ** 1.2
    y = (y + bp(white(d, g)[:n], 700, 4000, 1) * (.4 + 1.6 * u)) * a; x = horn(y, .95, 1.15, 3.0, a) * a
    rat = np.zeros(n); t = .1
    while t < d - .05: k = metal(g, g.uniform(380, 560), .07, .12); i = int(t * R); rat[i:i + len(k)] += k[:n - i] * (.15 + .3 * t / d); t += .11 - .065 * t / d + g.uniform(-.01, .01)
    return x + rat * .5

# ---------------------------------------------------------------- the Siren's own noises
@make("siren_start")
def start(name):
    """ka-CHUNK ... wuh-HIC! wuuooOOOOAAAAAH. Switch, a cough, spin-up. It reaches D (over F) at 2.667 s, just when the song's first wail does: the one hands over to the other."""
    def f(g, k): x = siren([(0, 48, "up"), (8 / 3, F("D4"), "-"), (3.8, F("D4"), "-")], 3.8, g, (10, 12), (1, .9), 2.0, 30, 4.6, hics=[1.02], bite=1.3, tilt=1.0, drive=2.2, whirr=.16, power=1.0, fade_=(.1, .75)); return cut(glue(layer((0, clunk(g, 300), .55), (.07, slap(x, .5, .9, -13, -18, tail=.5), 1.0), (.03, bp(white(.5, g), 200, 900) * perc(.5, .05, .5), .5)), 1.5), 4.1, .3)
    takes(name, f)
def throat(d, f, path, g, breath=.5):
    """A big soft creature behind the horn. f: Hz curve, path: [(second, first resonance, second resonance)]."""
    n = int(d * R); t = T(d); y = spin(drum(3, f.max(), g, .3, .25, .1), np.cumsum(f / 3) / R); s = y * .5 + white(d, g) * breath; a, b = (np.interp(t, [p[0] for p in path], [p[i] for p in path]) for i in (1, 2)); return svf(s, a, 4, "band") + .7 * svf(s, b, 5, "band") + .12 * lp(s, 900)
@make("siren_relax")
def relax_(name):
    """AAAAaaaoooouuuu ... haaaaaahhh. The power goes, the drums coast down, and then it lets its shoulders drop: a long pleased breath through the horn."""
    def f(g, k):
        x = siren([(0, F("D4"), "-"), (.12, F("D4"), "dn"), (2.0, F("D2"), "-")], 2.0, g, (10, 12), (1, .85), 0, 0, whirr=.10, power=1.0, fade_=(.02, .5)); t = T(1.5); e = np.interp(t, [0, .16, .5, 1.5], [0, 1, .75, 0]) ** 1.5
        sigh = throat(1.5, np.interp(t, [0, .2, 1.5], [F("A3"), F("A3") * 1.03, F("D3")]) * (1 + .012 * np.sin(2 * np.pi * 5 * t)), [(0, 420, 900), (.2, 760, 1250), (.8, 640, 1050), (1.5, 340, 760)], g, .55) * e
        return cut(glue(layer((0, slap(x, .5, .9, -14, -19, tail=.4), 1.0), (1.72, inroom(norm(sigh), "porch", .25), .62), (1.70, thud(.2, 160, 90, .12), .25)), 1.4), 3.35, .2)
    takes(name, f)
@make("siren_jammed")
def jammed(name):
    """ka-TONK ... mmRRRnph! The lever hits iron and the horn says what it thinks of you: a short flat honk that sags."""
    def f(g, k):
        t = T(.42); h = F("G3") * np.interp(t, [0, .05, .22, .42], [.86, 1.05, .98, .66]); rev = np.cumsum(h / 10) / R; y = spin(drum(10, 260, g, uneven=.35), rev) + .8 * spin(drum(12, 300, g, uneven=.35), rev); y *= 1 + .5 * np.sin(2 * np.pi * 31 * t); a = np.interp(t, [0, .02, .26, .42], [0, 1, .8, 0])
        return cut(glue(layer((0, clunk(g, 290, .3), 1.0), (.115, horn(y * a, 1.25, .8, 3.0, .35 + .65 * a) * a, .95), (.05, metal(g, 520, .06, .1), .3)), 2.0), .66, .06)
    takes(name, f)
@make("siren_pulse")
def pulse(name):
    """BWOOp. One puff of the horn, up into D over F and off again. It never stands still, because the game plays it a little faster or slower and it must not argue with the song."""
    def f(g, k): q = 1 + g.uniform(-.012, .012); x = siren([(0, F("A3") * q, "up"), (.10, F("D4") * q, "-"), (.24, F("D4") * q, "dn"), (.46, F("G3") * q, "-")], .46, g, (10, 12), (1, .9), .5, 0, bite=.95, drive=2.4, power=.6, whirr=.02, fade_=(.012, .2)); return cut(glue(layer((0, slap(x, .27, .43, -17, -20, tail=.3), 1), (0, thud(.12, 190, 120, .08), .3)), 1.4), .74, .12)
    takes(name, f, 5)
@make("siren_shift")
def shift_(name):
    """chk-CHK-wuUP. Out of one gear, into the next, and the drums jump after it."""
    def f(g, k): a, b = [("D3", "G3"), ("F3", "A3"), ("D3", "A3"), ("G3", "C4")][k % 4]; x = siren([(0, F(a), "up"), (.16, F(b), "-"), (.26, F(b), "dn"), (.40, F(a) * .8, "-")], .40, g, (10, 12), (1, .8), 1.0, 0, power=.5, whirr=.05, fade_=(.03, .16)); return cut(glue(layer((0, clunk(g, 410 * g.uniform(.96, 1.04), .2), .9), (.075, metal(g, 640, .07, .14), .6), (.09, x, .75)), 1.6), .53, .06)
    takes(name, f, 4)
RED = 1.70   # siren_controller.gd REDLINE_TIME: here it blows
def _blow(g, d):
    """BOOOM, bits, one drum flies off over the canyon: pyeeeooooouuu ... and the horn has the last word: meep."""
    t = T(1.5); fly = siren([(0, F("A5"), "dn"), (1.5, F("D3"), "-")], 1.5, g, (10,), (1,), 0, 0, size=.8, power=.4, whirr=0, fade_=(.12, .5), lid=False) * (1 + .3 * np.sin(2 * np.pi * 11 * t)); m = siren([(0, F("F4"), "-"), (.16, F("F4"), "dn"), (.42, F("D4") * .94, "-")], .42, g, (12,), (1,), 0, 0, size=.7, power=.3, whirr=0, fade_=(.03, .16))
    x = layer((0, boom(g, 2.6), 1.0), (.34, lp(fly, 2200, 1), .40), (0, junk(g, d - .9), .85)); x = slap(glue(x, 2.2), .55, .97, -12, -16, 1300, 1.0); return pad(layer((0, x), (d - .85, norm(m), .20)), int(d * R))
@make("siren_redline")
def redline(name):
    """wuuuUUUIIIIII-kk! hhhhh. The scream alone, 1.7 s long, chokes where the bang belongs and leaves room for siren_blowout."""
    takes(name, lambda g, k: cut(slap(glue(layer((0, fade(whine(RED - .06, g), .02, .02)), (RED - .05, metal(g, 700, .1, .2), .5), (RED, steam(.8, g, .01, .6), .25)), 1.6), .5, .9, -13, -19, tail=.9), 2.9, .4))
@make("siren_blowout")
def blowout(name): takes(name, lambda g, k: cut(_blow(g, 3.8), 3.8, .15))
@make("siren_explode")
def explode(name):
    """wuuuuUUUUIIIIII! (gulp) ba-BOOOOM, pyeeeoouu, wowowowrr, meep. The bang sits at exactly REDLINE_TIME, after 60 ms of nothing."""
    takes(name, lambda g, k: cut(layer((0, fade(glue(whine(RED - .07, g), 1.6), .02, .015), .42), (RED, _blow(g, 3.8))), 5.5, .15))
@make("overdrive_on")
def over_on(name):
    """clunk, tk-tk-tktktk, wrrrRRRIIII-WAAAAH! Somebody winds it up like a toy and lets go: all three drums, two octaves, and the brass of the band on top."""
    def f(g, k):
        from instruments.winds import horns
        c = []; t = .10; gap = .10
        while t < .74: c.append((t, metal(g, 760 * (1 + t * .5), .04, .08), .4)); t += gap; gap *= .88
        hit = .98; x = siren([(0, F("A2"), "up"), (hit, F("D5"), "-"), (2.0, F("D5"), "dn"), (2.7, F("D4"), "-")], 2.7, g, (10, 12, 15), (1, .95, .85), 2.6, 40, 6.5, bite=1.15, drive=3.0, whirr=.12, power=1.1, fade_=(.08, .6)); br = sum(pad(mono(horns(m, .85, .95, g, "!")), int(1.6 * R)) for m in (62, 69, 74))
        return cut(glue(layer((0, clunk(g, 300), .5), *[(a, b, .75) for a, b, _ in c], (0, slap(x, .45, .8, -14, -19, tail=.1), 1.0), (hit, norm(br), .55), (hit, thud(.4, 240, 73, .3, 3), 1.0), (hit, steam(.9, g, .004, .8), .35)), 2.0), 2.8, .15)
    takes(name, f)
@make("overdrive_off")
def over_off(name):
    """pyeeeoooouuw, pff, tonk. The spring has run out."""
    takes(name, lambda g, k: cut(glue(layer((0, slap(siren([(0, F("D5"), "dn"), (.85, F("D3"), "-")], .85, g, (10, 12, 15), (1, .9, .6), 0, 0, whirr=.08, power=.7, fade_=(.01, .3)), .4, .7, -16, -21, tail=.2), 1), (.62, steam(.4, g, .03, .35), .32), (.88, clunk(g, 270, .25), .55)), 1.6), 1.25, .08))

# ---------------------------------------------------------------- alarms that are not the Siren
def klaxon(rate, d, g, size=1.0, a=None):
    """A toothed wheel rattles over a steel skin in front of a small horn: raw ticks through resonances that stay put while the pitch runs. That is what tells it from the Siren."""
    n = int(d * R); f = np.interp(T(d), *zip(*rate)) * (1 + .012 * np.sin(2 * np.pi * 8.5 * T(d))); y = spin(drum(9, f.max(), g, .16, .06, .12, 9000, .5), np.cumsum(f / 9) / R); a = np.ones(n) if a is None else a; y = y * a
    x = .35 * lp(y, 900) + sum(m * svf(y, q / size, w, "band") for q, w, m in ((610, 7, 1.0), (1080, 8, .9), (1730, 8, .55), (2350, 7, .22))); return norm(lp(tube(norm(hp(x, 160)), 2.6), 3600, 2))
@make("alarm_breach")
def breach(name):
    """DRRRRRING-BAAP-BAAP-BAAAP! A hammer bell that will not stop and three square blasts of a wall horn. No glide anywhere: on, off, on, off."""
    def f(g, k):
        ring = np.zeros(int(1.6 * R)); hit = np.zeros(len(ring)); t = 0.0
        while t < 1.3: i = int(t * R); m = mallet(.5, .5, g); hit[i:i + len(m)] += m * g.uniform(.8, 1.1); t += 1 / 15.5 + g.normal(0, .0015)
        q = F("D5") * np.array([1, 1.51, 2.0, 2.74, 3.41]); ring = norm(modal(hit, q, [.7, .5, .55, .3, .2], [1, .55, .7, .25, .12], 1.6)); blasts = []
        for t, d in ((0, .20), (.30, .20), (.60, .58)):
            a = np.interp(T(d), [0, .006, d - .03, d], [0, 1, .92, 0]); r = [(0, F("D4") * .9), (.02, F("D4")), (d, F("D4"))]; blasts.append((t, klaxon(r, d, g, 1.05, a) + .8 * klaxon([(x, y * 1.5) for x, y in r], d, g, 1.0, a), .55)); blasts.append((t, thud(.16, 230, 110, .12), .5))
        return cut(glue(inroom(layer((0, ring, .42), *blasts), "porch", .22), 2.0), 1.75, .25)
    takes(name, f)
@make("miniboss_warn")
def warn(name):
    """aaaAH-OOOOO-gaaah ... aaaAH-OOOOOO-GAAAH! The dive horn of a submarine, twice, the second time higher, with something very large breathing under it."""
    def f(g, k):
        def ooga(s, d): a = np.interp(T(d), [0, .03, .16, .24, .5 * d + .1, d - .28, d - .2, d], [0, .8, .6, 1, 1, .7, .9, 0]); return klaxon([(0, 120 * s), (.15, 165 * s), (.27, 392 * s), (d - .42, 400 * s), (d - .22, 200 * s), (d, 118 * s)], d, g, 1.15, a) * a ** .3
        t = T(3.2); low = spin(drum(4, 75, g, .3, .2), np.cumsum(np.interp(t, [0, 1.2, 3.2], [F("D2"), F("D2"), F("D2") * .97]) / 4) / R) * np.interp(t, [0, .25, 1.0, 1.4, 1.8, 2.8, 3.2], [0, .8, .5, .3, 1, .8, 0]); low = tube(norm(eq(lp(low, 700), "peak", 230, 8, 1)), 2.5)
        return cut(glue(slap(layer((0, ooga(1, 1.22), 1.0), (1.50, ooga(F("A3") / F("G3"), 1.45), 1.1), (0, low, .24)), .5, .88, -14, -19, 1500, .6), 1.8), 3.6, .35)
    takes(name, f)
@make("herald_horn")
def herald(name):
    """ba-RRROOOOOH! An ox horn from the other side: a grunt on D, a crack, and up to the fifth, with a rattle in the throat."""
    def f(g, k):
        from instruments.winds import trombone, tuba
        up = [57, 57, 55][k % 3]; a = mono(trombone(50, .16, .9, g, "!")); b = mono(trombone(up, 1.05, .97, g, "~!")); c = mono(tuba(38, 1.1, .9, g, "!")); x = layer((0, a, .9), (.17, b, 1.0), (.19, mono(trombone(up, 1.0, .85, g, "~")), .6), (.17, c, .5)); t = np.arange(len(x)) / R
        x = x * (1 + .30 * np.sin(2 * np.pi * 27 * t + 1.5 * np.sin(2 * np.pi * 5 * t))); x = eq(eq(tube(norm(x), 3.0), "peak", 720, 5, 1.4), "peak", 3200, -6, .9); return cut(glue(slap(lp(x, 3800, 1), .42, .75, -15, -18, 1500, .5), 1.6), 1.75, .3)
    takes(name, f, 3)

# ---------------------------------------------------------------- the village band says something short
def tune(bpm, beats, parts, d, seed=1, end=.35, swing=.5):
    """parts: (name, instrument, notes in the shorthand of score.line, or a list, gain, pan, how loud, extra). Plays once, ends after d seconds."""
    s = Song("x", bpm, beats, swing=swing, seed=seed, once=True, tail=4.0)
    for q in parts:
        name, inst, notes, gain, pan, vel = q[:6]; k = dict(send={"hall": -13, "porch": -11}, stem="all", loose=.006, breath=.5); k.update(q[6] if len(q) > 6 else {}); s.player(name, inst, gain, pan, **k).play([n for t in ([notes] if isinstance(notes, str) else notes) for n in line(t, 0, vel)])
    x = eq(s.mix(loop=False, lufs=-16)["all"], "peak", 3700, -4, .8); return cut(x, d, end)
@make("milestone")
def milestone(name):
    """pa-pa-pa-PAAAA! ding. Four notes of the brass, straight up the ladder D F A D."""
    from instruments.winds import horns, trumpet, tuba
    from instruments.struck import snare, glock, crash
    save(name, glue(tune(150, 4, [("h", horns, "D4+A4:.5. F4+A4:.5. A4+D5:.5. D4+A4+D5:2!", 0, -.2, .8), ("t", trumpet, "D5:.5. F5:.5. A5:.5. D5+F5:2!", -3, .25, .8), ("b", tuba, "D2:.5. r:1 D2:1.5!", -1, 0, .8), ("s", snare, "D4:.25? D4:.25 D4:.5 D4:.5 D4:1!", -8, .1, .7), ("g", glock, "r:1.5 D6+A6:.5! F6:.5 A6:.5 D7:1", -9, .4, .6), ("c", crash, "r:1.5 C4:2.", -14, .3, .6)], 2.0), 1.3))
@make("front_push")
def push(name):
    """ta ta-ta-TAAA, ta-ta-TA-TAAAAA hey! The gate opens and the line walks forward."""
    from instruments.winds import horns, trumpet, trombone, tuba, hey
    from instruments.struck import snare, crash, taiko
    save(name, glue(tune(135, 6, [("h", horns, "D4:.5. D4:.25. D4:.25. A4:1! G4:.25. A4:.25. C5:.5 D5:2!", 0, -.25, .8), ("t", trumpet, "r:2 D5:.25. D5:.25. F5:.5 A5:2!", -2, .25, .85), ("p", trombone, "D3+A3:.5. r:.5 D3+A3:1! F3+C4:.5. G3+C4:.5 D3+A3:2!", -4, .1, .8), ("b", tuba, "D2:.5. A2:.5. D2:.5. A2:.5. F2:.5. G2:.5. D2:2!", -2, 0, .8), ("s", snare, "D4:.25 D4:.25? D4:.25 D4:.25? D4:.5! D4:.25? D4:.25 D4:.25 D4:.25 D4:.25 D4:.25 D4:1!", -8, -.1, .65), ("k", taiko, "C2:1! C2:1 C2:1 C2:1.5!", -5, 0, .8), ("c", crash, "r:3 C4:2", -13, .35, .7), ("y", hey, "r:3.5 A4:.6!", -8, 0, .8)], 3.2), 1.3))
@make("front_lost")
def lost(name):
    """wah ... wah ... wah ... waaaaauuuw. Four steps back, and somebody drops the big drum."""
    from instruments.winds import mutetrumpet, trombone, tuba, bassclarinet
    from instruments.struck import taiko, tin, crash
    save(name, glue(tune(112, 7, [("m", mutetrumpet, "A4:.75! G4:.75! F4:.75! D4:2.2~", 0, .2, .85), ("t", trombone, "F4:.7~. E4:.7~. D4:.7~. A3:2.4~.", 0, -.25, .85), ("b", tuba, "D3:.7. C3:.7. Bb2:.7. A2:.01? D2:2.2~.", -1, 0, .85), ("c", bassclarinet, "D3:.75 C3:.75 Bb2:.75 D3:2", -6, -.1, .7), ("k", taiko, "C2:.75! C2:.75 C2:.75 C2:1!", -4, 0, .8), ("j", tin, "r:4.25 C5:.25 A4:.25? E4:.5!", -11, .4, .6)], 3.6), 1.3))
@make("act_rise")
def rise(name):
    """drrrrrRRRRRR-BAAAM! One bar of roll at the pace of the song, then the whole band lands on the next downbeat (2.667 s)."""
    from instruments.winds import horns, trombone, tuba
    from instruments.struck import snare, timpani, crash, taiko
    x = tune(90, 8, [("h", horns, "D4:1? F4:1 G4:1 A4:.75 r:.25 D4+A4+D5:1.2!", 0, -.2, .62), ("p", trombone, "D3:2? D3+A3:1.75 r:.25 D3+A3:1.2!", -2, .2, .65), ("b", tuba, "r:4 D2:1.2!", 0, 0, .9), ("s", snare, " ".join("D4:.125%s" % ("?" if i < 12 else "") for i in range(31)) + " r:.125 D4:.5!", -3, .1, .62), ("k", timpani, "D2:3.8~! r:.2 D2:1!", -9, 0, .8), ("t", taiko, "r:4 C2:1!", -2, 0, .95), ("c", crash, "C4:3.9~ r:.1 C4:1.5!", -11, .3, .75)], 3.9, end=.5)
    save(name, glue(x * np.interp(T(3.9), [0, 2.5, 2.66, 3.9], [.4, .8, 1.1, 1.1])[:, None], 1.3))
@make("victory")
def victory(name):
    """pa-pa-PAAAA-pa-paaa! The bean motif turned to the sun (A D F# E D), oom-pah, everybody, and the Siren whoops because it is allowed to."""
    from instruments.winds import horns, trumpet, trombone, tuba, accordion, hey
    from instruments.struck import snare, crash, kick, glock, claps
    s = [("h", horns, "A3:.5. D4:.5. F#4:1! E4:.5 D4:.5 r:1 | A3:.5. D4:.5. F#4:.5 G4:.5 A4:1! F#4:1 | G4:.5 G4:.25. G4:.25. B4:1 A4:.5. G4:.5. A4:1! | D4+F#4+A4:3!", 0, -.25, .8), ("t", trumpet, "r:4 | r:2 A4:.5. A4:.5. D5:1 | B4:.5 D5:.5 G5:1! F#5:.5. E5:.5. C#5:1 | D5:.5 F#5:.5 A5:2!", -2, .25, .85), ("p", trombone, "F#3+A3:.5. r:.5 F#3+A3:.5. r:.5 F#3+A3:.5. r:.5 A3+C#4:.5. r:.5 | F#3+A3:.5. r:.5 F#3+A3:.5. r:.5 F#3+A3:.5. r:.5 A3+D4:.5. r:.5 | G3+B3:.5. r:.5 G3+B3:.5. r:.5 A3+C#4:.5. r:.5 A3+C#4:1! | D3+A3+D4:3!", -6, .1, .7),
         ("b", tuba, "D2:.5. r:.5 A2:.5. r:.5 D2:.5. r:.5 A2:.5. r:.5 | D2:.5. r:.5 A2:.5. r:.5 D2:.5. r:.5 F#2:.5. r:.5 | G2:.5. r:.5 D2:.5. r:.5 A2:.5. r:.5 A2:.5. C#3:.5. | D2:3!", -1, 0, .8), ("a", accordion, ("r:.5 D4+F#4+A4:.5. " * 4 + "| ") * 2 + "r:.5 D4+G4+B4:.5. r:.5 D4+G4+B4:.5. r:.5 C#4+E4+A4:.5. C#4+E4+A4:1 | D4+F#4+A4:3", -8, -.4, .6),
         ("s", snare, "r:.5 D4:.25 D4:.25? r:.5 D4:.5 r:.5 D4:.25 D4:.25? D4:.25? D4:.25 D4:.5 | r:.5 D4:.25 D4:.25? r:.5 D4:.5 r:.5 D4:.25 D4:.25? D4:.25 D4:.25 D4:.5! | r:.5 D4:.5 r:.5 D4:.5 D4:.25 D4:.25 D4:.25 D4:.25 D4:.25 D4:.25 D4:.25! D4:.25! | D4:1!", -8, .1, .65), ("k", kick, "C2:1! C2:1 C2:1 C2:1 | C2:1! C2:1 C2:1 C2:1 | C2:1! C2:1 C2:1 C2:1 | C2:1!", -5, 0, .75), ("c", crash, "C4:1. r:3 | r:4 | r:4 | C4:3!", -11, .35, .7), ("g", glock, "r:4 | r:4 | r:4 | D6:.25 F#6:.25 A6:.25 D7:1", -10, .4, .6), ("y", hey, "r:3 A4:.5! | r:4 | r:4 | r:.5 A4:.9~", -8, 0, .8)]
    x = tune(140, 16, s, 7.6, end=1.2); g = rng(7); w = siren([(0, F("D4"), "up"), (.45, F("F#5"), "-"), (.62, F("F#5"), "dn"), (1.2, F("D4"), "-")], 1.2, g, (10, 12), (1, .4), 1.2, 0, power=.6, fade_=(.03, .4)); save(name, glue(layer((0, x), (5.75, stereo(slap(w, .3, .5, -14, -18, tail=.3), .15), .13)), 1.3))
@make("defeat")
def defeat(name):
    """pa-pa-paaa ... pa ... paaaauuuuhhh ... (cough). The same tune with its hat in its hands. The last one to leave is the Siren, out of breath."""
    from instruments.winds import trombone, tuba, clarinet, accordion, bassclarinet
    from instruments.struck import taiko, bells
    s = [("t", trombone, "A3:.5 D4:.5 F4:1.5~ E4:.75 D4:1~ C#4:.6 D4:2.2~.", 0, -.15, .75), ("c", clarinet, "r:1 A4:1.5 G4:.75 F4:1 E4:.6 D4:2", -5, .3, .55), ("b", tuba, "D3:1 D2:1.5 A2:.75 Bb2:1 A2:.6 D2:2.4~.", -2, 0, .75), ("a", accordion, "r:1 D4+F4:1.5 C#4+G4:.75 D4+F4:1 C#4+E4:.6 D4+F4:2.2", -9, -.35, .45), ("k", taiko, "C2:1? C2:2.25 C2:1.6 C2:1!", -6, 0, .6), ("l", bells, "r:5 D4:2", -13, .3, .5)]
    x = tune(92, 9, s, 5.7, end=.8); g = rng(9); w = siren([(0, F("D3"), "up"), (.25, F("F4"), "-"), (.32, F("F4"), "dn"), (.9, F("D2"), "-")], .9, g, (10, 12), (1, .8), 0, 0, size=1.1, power=.8, hics=[.42], fade_=(.05, .4)); save(name, glue(layer((0, x), (4.35, stereo(slap(w, .4, .7, -14, -17, tail=.4), .2), .17)), 1.25))
@make("dawn_horn")
def dawn(name):
    """bwaaaa ... BWAAAA ... BWAAAAAAH! The sun over the canyon: B flat, C, and an open D without a third, so it is true whatever the band plays next."""
    from instruments.winds import horns, trombone, tuba, choir, trumpet
    from instruments.struck import timpani, crash, bells, taiko
    s = [("h", horns, "Bb3+D4+F4:2 C4+E4+G4:1.5 D4+A4+D5:4.5!", 0, -.2, .8), ("t", trumpet, "r:2 G4:.75 C5:.75 A5:4.4!", -4, .25, .85), ("p", trombone, "Bb2+F3:2 C3+G3:1.5 D3+A3:4.5!", -2, .15, .85), ("b", tuba, "Bb1:2 C2:1.5 D2:4.5!", 0, 0, .85), ("v", choir, "r:3.5 D4+A4+D5:4.6!", -3, 0, .8, dict(late=-.05, send={"hall": -8})), ("k", timpani, "Bb2:1.9~ C3:1.4~! r:.2 D2:1!", -4, 0, .8), ("w", taiko, "C2:1! r:1 C2:1! r:.5 C2:1!", -4, 0, .9), ("c", crash, "r:1 C4:2.4~ r:.1 C4:4!", -10, .3, .75), ("l", bells, "r:3.5 D4:2 A4:2", -10, -.3, .6)]
    save(name, glue(tune(92, 9, s, 6.7, end=1.4), 1.4))
@make("dawn_beam")
def beam(name):
    """mmmmMMM-VWOOOOOOOOAAAAAAH ... fwoop. 0.9 s of drawing breath, five seconds of poured sun (0.9 to 5.9 s, WINDUP and BURN in dawn_engine.gd), and the shutter falls."""
    def f(g, k):
        from instruments.winds import choir, pedal
        d = 7.4; t = T(d); n = len(t); on = np.interp(t, [0, .85, .9, 1.1, 5.85, 6.05, 7.4], [0, .0, 1, .9, 1, 0, 0]); q = [pad(mono(choir(m, 5.0, .85, g)), n) for m in (62, 69, 74)]; voices = np.concatenate([np.zeros(int(.86 * R)), norm(sum(q))])[:n]
        f0 = F("D3"); pad_ = sum(spin(drum(3, f0 * r * 1.01, g, .3, .2, .02, 8000), np.cumsum(f0 * r * (1 + .0025 * wander(d, 1.1, g)[:n]) / 3) / R) * m for r, m in ((1, 1), (1.4983, .8), (2.003, .8), (.5, .9))); mouth = np.interp(t, [0, .85, .95, 2.4, 4, 5.8, 6.1], [180, 700, 3200, 1300, 2300, 3000, 260]) * 2 ** (.35 * wander(d, 2.2, g)[:n]); pad_ = norm(svf(pad_, mouth, 1.1))
        heat = bp(pink(d, g), 500, 3000, 1) * (.6 + .4 * wander(d, 14, g)[:n]) * on; spit = lp(dust(d, 60, g), 2600) * on; up = siren([(0, F("D2"), "up"), (.86, F("D4"), "-")], .86, g, (10, 12, 15), (1, .6, .8), 0, 0, power=1.5, fade_=(.2, .02)); down = siren([(0, F("D4"), "dn"), (.6, F("D2"), "-")], .6, g, (10, 15), (1, .6), 0, 0, power=.8, whirr=0, fade_=(.01, .3))
        x = layer((0, pad_ * np.interp(t, [0, .85, .9, 5.85, 6.1, 7.4], [.12, .5, 1, 1, .0, 0]), .65), (0, voices * np.interp(t, [0, 5.8, 6.3, 7.4], [1, 1, .15, 0]), .55), (0, heat, .8), (0, spit, .5), (0, up, .5), (.9, thud(.7, 300, 73, .6, 3), .9), (.9, steam(.8, g, .003, .7), .5), (5.88, norm(down), .4), (5.95, clunk(g, 240, .4), .4)); return cut(slap(glue(x, 1.8), .5, .9, -14, -17, 1500, .6), 7.4, .5)
    takes(name, f)
@make("decoy_music")
def decoy(name):
    """doot-doot-DOOOT-da-doo, boing. A kazoo, a squeeze box and a cowbell out of a tin box with a tired cassette: 32 beats at 140 (hall_fall.gd dances to that)."""
    from instruments.winds import kazoo, accordion, tuba, jug
    from instruments.struck import kick, snare, hat, cowbell, xylophone, woodblock
    s = Song("decoy", 140, 32, seed=4, tail=3.0); P = lambda n, i, t, gain, vel, **k: s.player(n, i, gain, 0, stem="all", loose=.007, **k).play(line(t, 0, vel))
    P("lead", kazoo, "A4:.5 D5:.5 F5:1! E5:.5 D5:.5 r:1 | G4:.5 C5:.5 E5:1! D5:.5 C5:.5 r:1 | F4:.5 Bb4:.5 D5:1! C5:.5 Bb4:.5 r:1 | A4:.5. C5:.5. F5:.5. C5:.5. A4:1~. r:1 | A4:.5 D5:.5 F5:1! E5:.5 D5:.5 r:1 | G5:.75~ E5:.25 C5:1 D5:.5 E5:.5 r:1 | D5:.25. D5:.25. D5:.5 F5:.5. D5:.5. E5:.25. E5:.25. E5:.5 G5:.5. E5:.5. | F5:1! C5:.5. A4:.5. F4:1!~. r:1", 0, .75, breath=.6)
    P("xyl", xylophone, "r:3 D6:.25 A5:.25 F5:.5 | r:3 C6:.25 G5:.25 E5:.5 | r:3 Bb5:.25 F5:.25 D5:.5 | r:3 A5:.25 C6:.25 F6:.5 | r:3 D6:.25 A5:.25 F5:.5 | r:3 G5:.25 C6:.25 E6:.5 | r:4 | r:3 F6:.5! F5:.5!", -5, .65)
    P("acc", accordion, " | ".join("r:.5 %s:.4. r:.1 r:.5 %s:.4. r:.1 r:.5 %s:.4. r:.1 r:.5 %s:.4. r:.1" % ((c,) * 4) for c in "D4+F4+A4 E4+G4+C5 D4+F4+Bb4 C4+F4+A4 D4+F4+A4 E4+G4+C5 D4+F4+Bb4 C4+F4+A4".split()), -5, .6)
    P("bass", tuba, " | ".join("%s:.6. r:.4 %s:.6. r:.4 %s:.6. r:.4 %s:.6. r:.4" % (a, b, a, b) for a, b in (("D2", "A2"), ("C3", "G2"), ("Bb2", "F2"), ("F2", "C3"), ("D2", "A2"), ("C3", "G2"), ("Bb2", "C3"), ("F2", "C3"))), -2, .75)
    P("kick", kick, " ".join(["C2:1!"] * 32), -6, .7); P("snr", snare, " ".join(["r:.5 D4:.5"] * 28 + ["D4:.25 D4:.25 D4:.25 D4:.25"] * 2 + ["D4:.5! D4:.5!", "r:1"]), -10, .6); P("cow", cowbell, " ".join(["E4:1 r:.5 E4:.5 r:1 E4:1"] * 8), -10, .6); P("jug", jug, "r:28 | r:3 D2:.8~", -4, .8)
    x = mono(s.mix(lufs=-16)["all"]); n = len(x); q = np.concatenate([x, x, x]); w = np.arange(len(q)) + 26 * np.sin(2 * np.pi * np.arange(len(q)) * 9 / n) + 5 * np.sin(2 * np.pi * np.arange(len(q)) * 96 / n); q = np.interp(np.clip(w, 0, len(q) - 1), np.arange(len(q)), q)
    q = tube(comp(norm(lp(hp(q, 190, 2), 4600, 2), .8), -18, 4, .004, .08, 5), 2.2, .15); q = eq(eq(q, "peak", 850, 5, 1.1), "peak", 3400, -4, .9); save(name, q[n:2 * n])

# ---------------------------------------------------------------- air
def wind(d, g, lo, hi, q=1.2, rate=.25, depth=.6):
    """Moving air, two ears: the pitch and the strength wander together."""
    n = int(d * R); a = wander(d, rate, g)[:n]; out = []
    for c in range(2): b = .75 * a + .25 * wander(d, rate * 2, g)[:n]; out.append(svf(pink(d, g)[:n], np.exp(np.log(lo) + (np.log(hi) - np.log(lo)) * (b * .5 + .5)), q, "band") * (1 - depth + depth * (b * .5 + .5) * 2))
    return np.stack(out, 1)
def far(x, name, dry, wetg): return stereo(x) * dry if wetg == 0 else layer((0, stereo(x), dry), (0, wet(x, name), wetg))
@make("relax")
def meadow(name):
    """hhhhh ... tsoo-leee ... cricri ... klonk. Evening grass, a blackbird on the far roof who thinks before he speaks, crickets, a cow that has moved one step."""
    d, ov = 72.0, 3.0; D = d + ov; g = rng(71); n = int(D * R); x = pad(wind(D, g, 260, 900, .7, .12, .5), n) * .13 + pad(wind(D, g, 1200, 3000, .6, .2, .8), n) * .030; bits = []
    t = 3.0
    while t < d - 4:   # the blackbird: two to five round whistled notes, then a scratchy little end; long thoughts between
        pan = g.uniform(-.7, .1); u = t
        for i in range(int(g.integers(2, 6))):
            L = g.uniform(.12, .34); f = g.choice([1568, 1760, 2093, 2349]) * g.uniform(.98, 1.02); a, b = g.uniform(-3, 3, 2); s = T(L) / L; p = 2 * np.pi * np.cumsum(f * 2 ** ((a * (1 - s) ** 2 + b * s ** 2 + .3 * np.sin(2 * np.pi * 14 * T(L))) / 12)) / R; y = (np.sin(p + .25 * np.sin(p)) + .08 * np.sin(2 * p)) * np.sin(np.pi * s ** .8) ** 1.2; bits.append((u, stereo(far(y, "cave", .5, .35), pan), .060 * g.uniform(.6, 1))); u += L + g.uniform(.03, .14)
        L = .22; s = T(L) / L; p = 2 * np.pi * np.cumsum(3000 + 500 * np.sin(2 * np.pi * 23 * T(L)) - 500 * s) / R; bits.append((u + .02, stereo(far(np.sin(p) * np.sin(np.pi * s), "cave", .4, .3), pan), .013)); t = u + g.uniform(5, 11)
    for f0, pan, a, seed in ((3950, .75, .0075, 1), (4300, -.85, .0055, 2)):   # two crickets, far apart, each with his own clock and his own pauses
        c = rng(700 + seed); tt = np.arange(n) / R; r = 2.1 + .2 * seed; ph = np.cumsum(r * (1 + .03 * wander(D, .5, c)[:n])) / R % 1; tr = np.clip(np.sin(2 * np.pi * ph * 9), 0, 1) ** 1.5 * (ph < 3 / 9); on = np.clip(wander(D, .09, c)[:n] * 3 + .8, 0, 1); x += stereo(lp(np.sin(2 * np.pi * f0 * tt + .4 * np.sin(2 * np.pi * 61 * tt)) * tr, 7000, 1) * on * a, pan)
    for t in (9.3, 10.1, 27.6, 44.2, 44.9, 46.3, 61.5): bits.append((t, stereo(far(metal(g, 540 * g.uniform(.97, 1.03), .28, .8, .1, 2.5, 2000), "cave", .25, .5), .45), .075 * g.uniform(.5, 1)))   # cow bell, a field away
    for t in (17.5, 53.0):   # a bumblebee goes past
        L = 4.5; s = T(L) / L; f = 172 * (1.03 - .06 / (1 + np.exp(-(s - .5) * 14))) * (1 + .02 * wander(L, 6, g)); y = lp(spin(drum(2, 190, g, .3, .3), np.cumsum(f / 2) / R), 900) * np.exp(-((s - .5) / .16) ** 2); p = (s * 2 - 1) * (1 if t < 30 else -1) * .9; bits.append((t, np.stack([y * np.sqrt((1 - p) / 2), y * np.sqrt((1 + p) / 2)], 1), .009))
    x = pad(layer((0, x), *bits), n); x = seamless(hp(x, 60), ov); save_long(name, limit(x * amp(TARGETS[name]["lufs"] - loud(x)), -2))
@make("crimson")
def red(name):
    """oooouuuuhhh ... krrk ... The sky is red and holds its breath: a hollow wind that hangs around D and A, embers, a crow, iron that settles."""
    d, ov = 64.0, 3.0; D = d + ov; g = rng(72); n = int(D * R); x = pad(wind(D, g, 180, 520, 1.0, .15, .6), n) * .26
    for f, a in ((F("D3"), .16), (F("A3"), .13), (F("D4"), .05), (F("Bb3"), .045)):   # the canyon as a bottle: narrow resonances that come and go
        for c in range(2): x[:, c] += svf(pink(D, g)[:n], f * 2 ** (.35 * wander(D, .3, g)[:n] / 12), 26, "band") * np.clip(.45 + .75 * wander(D, .13, g)[:n], 0, 1) ** 1.5 * a * 9
    r = lp(pink(D, g)[:n], 110, 2) * (.5 + .5 * wander(D, .4, g)[:n]) ** 2; x += stereo(hp(tube(r * 1.6, 3.0), 55, 2)) * .10; x += np.stack([bp(dust(D, 5, rng(720 + c))[:n], 700, 4200, 1) for c in range(2)], 1) * .16; bits = []
    for t, pan in ((8.4, -.7), (30.5, .6), (31.4, .65), (51.0, -.3)):   # crow: a torn, falling "kraah"
        for i in range(int(g.integers(2, 4))): L = .34; s = T(L) / L; f = 520 * (1.05 - .25 * s) * g.uniform(.97, 1.03); y = spin(drum(5, 600, g, .3, .15, .3), np.cumsum(f / 5) / R) * (1 + .7 * np.sin(2 * np.pi * 72 * T(L))) + white(L, g); y = (svf(y, 1050 - 200 * s, 4, "band") + .5 * svf(y, 1750, 5, "band")) * np.sin(np.pi * s ** .6); bits.append((t + i * .52, stereo(far(norm(y), "cave", .3, .5), pan), .075))
    for t, f in ((19.0, 170), (42.7, 210), (58.3, 150)): L = 1.8; s = T(L) / L; y = modal(dust(L, 90 * np.sin(np.pi * s) ** 2, g), f * np.array([1, 2.3, 3.9, 5.6]), .25, [1, .8, .5, .3], L); bits.append((t, stereo(far(norm(lp(y, 1800)), "cave", .3, .6), g.uniform(-.6, .6)), .10))
    x = pad(layer((0, x), *bits), n); x = seamless(hp(x, 45), ov); save_long(name, limit(x * amp(TARGETS[name]["lufs"] - loud(x)), -2))
@make("storm")
def storm(name):
    """shhhhhh-HOOOOOuuuuh-shhhh, tk, tok-tok. Rain in sheets, gusts that lean on the village, a gutter that drips on a bucket, and far away something heavy is moved about."""
    d, ov = 64.0, 3.0; D = d + ov; g = rng(73); n = int(D * R); gust = np.clip(.5 + .7 * wander(D, .16, g)[:n], .05, 1.2); x = np.zeros((n, 2))
    for c in range(2): h = rng(730 + c); x[:, c] = eq(bp(pink(D, h)[:n], 500, 9000, 1), "peak", 3800, -6, .7) * (.45 + .55 * uniform_filter1d(gust, R // 3)) * .22 + bp(dust(D, 220, h)[:n], 900, 5000, 1) * .20
    x += pad(wind(D, g, 170, 620, 2.2, .3, .8), n) * gust[:, None] * .55 + pad(wind(D, g, 420, 800, 9, .35, .9), n) * (gust ** 2)[:, None] * .16; bits = []
    for t, L, pan in ((6, 7, -.5), (24, 8, .5), (45, 7, .1)): s = T(L) / L; y = lp(pink(L, g), 420, 2) * np.interp(s, [0, .06, .2, .45, 1], [0, 1, .5, .7, 0]) * (.55 + .45 * wander(L, 5, g)); bits.append((t, stereo(tube(norm(y), 2.2), pan), .11))
    t = 2.0
    while t < d: bits.append((t, stereo(modal(mallet(2.2, .1, g), np.array([392, 830, 1290]) * g.uniform(.96, 1.05), [.12, .07, .04], [1, .5, .3], .2) * 6, .55), g.uniform(.012, .03))); t += g.choice([.33, .7, 1.1, 1.9, 3.2]) * g.uniform(.85, 1.15)
    x = pad(layer((0, x), *bits), n); x = seamless(hp(x, 45), ov); save_long(name, limit(x * amp(TARGETS[name]["lufs"] - loud(x)), -2))

# ---------------------------------------------------------------- the proof
def proof():
    from dsp import load
    from desk import OUT
    def peak(x, f, w=.06):
        n = 1 << 18; P = np.abs(np.fft.rfft(x * np.hanning(len(x)), n)); q = np.fft.rfftfreq(n, 1 / R); m = np.nonzero((q > f * (1 - w)) & (q < f * (1 + w)))[0]; i = m[np.argmax(P[m])]; return q[i], 20 * np.log10(P[i] + 1e-9)
    g = rng(1); x = mono(load(os.path.join(OUT, "sfx", "siren_start.wav"))); a = x[int(3.05 * R):int(3.6 * R)]; lo, l0 = peak(a, F("D4")); hi, _ = peak(a, F("F4"))
    up = []   # when the low drum passes 50 and 90 % of full speed, read from the sound
    for t in np.arange(.3, 2.7, .05):
        y = x[int(t * R):int((t + .12) * R)]; n = 1 << 16; P = np.abs(np.fft.rfft(y * np.hanning(len(y)), n)); q = np.arange(len(P)) * R / n; c = np.geomspace(60, 330, 500); s = sum(np.log(1e-3 + np.interp(c * k * r, q, P) / P.max()) for k in range(1, 7) for r in (1, 1.2)); up.append((t + .06, c[np.argmax(s)]))
    t50 = next((t for t, f in up if f > .5 * lo), 0); t90 = next((t for t, f in up if f > .9 * lo), 0); H = [peak(a, lo * k, .02)[1] for k in range(1, 11)]; H2 = [peak(a, hi * k, .02)[1] for k in range(1, 9)]; top = max(H)
    print("%-44s %-34s %s" % ("", "real, from memory (not looked up)", "siren_start")); row = lambda *v: print("%-44s %-34s %s" % v)
    row("holes low / high drum", "10 / 12 (Carter, STH-10)", "10 / 12"); row("full speed, low / high tone", "about 460 / 550 Hz", "%.1f / %.1f Hz" % (lo, hi)); row("interval", "6:5, 316 cents", "%.0f cents" % (1200 * np.log2(hi / lo))); row("axle", "about 2800 a minute", "%.0f a minute" % (lo * 6)); row("half / 90 % of full speed after", "1 to 2 s / 3 to 6 s", "%.2f / %.2f s" % (t50, t90))
    row("overtones of the low drum, dB (1..10)", "all there, humps at the horn", " ".join("%.0f" % (h - top) for h in H)); row("overtones of the high drum, dB (1..8)", "same", " ".join("%.0f" % (h - top) for h in H2)); row("overtones within 30 dB", "10 and more", str(sum(h > top - 30 for h in H)))
    ch = {"Dm": {2, 5, 9}, "Bb": {10, 2, 5}, "Gm": {7, 10, 2}, "A": {9, 1, 4}}; har = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"] * 3; import io, contextlib
    global save_long; keep = save_long; made = {}; save_long = lambda n, x, **k: made.__setitem__(n, x) or x; logs = {}; out0 = Loop.out
    def spy(s, name): logs[name] = s.log; return s
    Loop.out = spy
    for n in ("siren_t1", "siren_t2", "siren_t3", "siren_t4", "siren_t5"):
        DO[n](n); x = mono(load(os.path.join(OUT, "siren", n + ".ogg"))); off = []; good = tot = 0.0; bars = 0
        for b0, b1, note in logs[n]:
            m = midi(note); tot += b1 - b0; q = b0 + (np.arange(50) + .5) / 50 * (b1 - b0)
            good += (b1 - b0) * np.mean([{m % 12, (m + 3) % 12} <= ch[har[int(v % 96) // 4]] | ({7} if har[int(v % 96) // 4] == "A" else set()) for v in q])
            bars += abs(b0 - round(b0)) < .02 and round(b0) % 2 == 0
            if b1 - b0 > 1: i = int(((b0 + b1) / 2 % 96) * BEAT); y = x[i - 12000:i + 12000]; fs = [peak(y, F(note) * r, .03) for r in (1, 1.2)]; k = int(np.argmax([v[1] for v in fs])); off.append(1200 * np.log2(fs[k][0] / (F(note) * (1, 1.2)[k])))
        print("%s  %2d tops, %2d arrive on beat 1 or 3, %3.0f %% of the held time both drums on chord notes, held notes off by %s cents, silent (-35 dB) %2.0f %% of the time, length %d" % (n, len(logs[n]), bars, 100 * good / tot, "%.0f median, %.0f worst" % (np.median(np.abs(off)), np.abs(off).max()) if off else "- (never holds)", 100 * np.mean([np.sqrt((v ** 2).mean()) < amp(-35) for v in x[:LOOP].reshape(-1, 4800)]), len(x)))
    Loop.out = out0; save_long = keep

if __name__ == "__main__":
    if "proof" in sys.argv: proof(); sys.exit()
    want = [a for a in sys.argv[1:] if a != "proof"]
    for n in ([n for n in DO if not want or any(w == n or w in n and w not in DO for w in want)]): import time; q = time.time(); DO[n](n); print("%-14s made in %.1f s" % (n, time.time() - q), flush=True)
