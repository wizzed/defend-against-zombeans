"""Throats and feet: every small creature of the game speaks through one synthesiser, `say`.

    python tools/sound/fx/voices.py [filter]     builds build/sound/out/sfx/<name>_k.wav

How a voice is made here, as in a real head:
  folds   an LF glottal pulse (Fant's Rd: .3 pressed, 1 normal, 2.7 sighing), every cycle a little off in time (jit) and strength (shim),
          every second one weaker (sub: the octave-down rattle of a voice under pressure), false folds that flap on top (growl), breath
          that only passes while the folds are open
  mouth   five moving formants and three fixed ones above, written as phonemes [(second, "m"), (second, "uh"), ...]
  nose    a second tube with its own zero, open for m and n
  lips    `pop` for p b t d k g, `air` for h s sh f
k is the size of the throat: 1 is a grown man, 1.4 a small bean, .65 something you should run from."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
from scipy.ndimage import gaussian_filter1d
from functools import lru_cache
S = 2 * R; C = 32   # the throat runs at 96 kHz, its muscles are read every 32 samples

# ---------------------------------------------------------------- the folds
RD = np.linspace(.3, 2.7, 33); PH = 2048
@lru_cache(None)
def _pulses():
    """LF model: flow derivative of one cycle for each Rd, strongest excitation = -1. Second table: when the folds close."""
    out = np.zeros((len(RD), PH + 1)); te_ = np.zeros(len(RD)); t = np.arange(PH + 1) / PH
    for i, rd in enumerate(RD):
        ra = (-1 + 4.8 * rd) / 100; rk = (22.4 + 11.8 * rd) / 100; rg = rk / (4 * (.11 * rd / (.5 + 1.2 * rk) - ra)); tp = 1 / (2 * rg); te = min(.97, tp * (1 + rk)); ta = min(ra, (1 - te) * .9); w = np.pi / tp
        e = 1 / ta
        for _ in range(60): e = (1 - np.exp(-e * (1 - te))) / ta
        ret = lambda u: -(np.exp(-e * (u - te)) - np.exp(-e * (1 - te))) / (e * ta); u2 = np.linspace(te, 1, 2000); tail = np.trapezoid(ret(u2), u2); u1 = np.linspace(0, te, 4000)
        def total(a): y = np.exp(a * (u1 - te)) * np.sin(w * u1); return np.trapezoid(y / -y[-1], u1) + tail
        lo, hi = -20.0, 120.0
        for _ in range(60):
            m = (lo + hi) / 2
            if total(m) > 0: lo = m
            else: hi = m
        y = np.exp(lo * (t - te)) * np.sin(w * t) / -np.sin(w * te); out[i] = np.where(t < te, y, ret(np.maximum(t, te))); te_[i] = te
    return out, te_
@njit(cache=True)
def _folds(n, f0, amp, rd, br, jit, shim, sub, gd, gr, td, tr, rnd, nz, tab, tes, S, C, PH):
    y = np.zeros(n); ph = .3; per = 1.0; a = 1.0; odd = 0; c = 0; pg = 0.2; pt = 0.0; ln = 0.0; m = len(tab) - 1; pgr = 1.0
    for i in range(n):
        j = i // C; u = (i % C) / C; L = lambda v: v[j] * (1 - u) + v[j + 1] * u
        G = L(gd); cg = .5 + .5 * np.cos(2 * np.pi * pg); pg += L(gr) * pgr / S
        if pg >= 1: pg -= 1; c += 1; pgr = 1 + .16 * rnd[c % len(rnd)]
        T = L(td); ct = .5 + .5 * np.cos(2 * np.pi * pt); pt += L(tr) / S; pt -= pt >= 1
        ph += L(f0) * per * (1 - .10 * G * cg) / S
        if ph >= 1:
            ph -= 1; c += 1; odd = 1 - odd; q = L(sub); z = rnd[c % len(rnd)]; per = 1 / max(.5, 1 + L(jit) * z + q * .07 * (1 if odd else -1)); a = max(.05, 1 + L(shim) * rnd[(c * 7 + 3) % len(rnd)] - q * .7 * odd)
        r = (L(rd) - .3) / 2.4 * m; r = min(max(r, 0.0), m - 1e-6); k = int(r); w = r - k; x = ph * PH; h = int(x); v = x - h
        e = (tab[k, h] * (1 - v) + tab[k, h + 1] * v) * (1 - w) + (tab[k + 1, h] * (1 - v) + tab[k + 1, h + 1] * v) * w
        te = tes[k]; op = np.sin(np.pi * ph / te) if ph < te else 0.0; ln += .3 * (nz[i] - ln)
        B = L(br); y[i] = (e * a * L(amp) + ln * B * (.35 + .9 * op * min(1.0, L(amp) * 3)) * .55) * (1 - G * cg ** 1.5) * (1 - T * ct ** 1.3)
    return y

# ---------------------------------------------------------------- the mouth
# Formants of a grown man (Peterson & Barney 1952), F4 and F5 by hand. Then: how far the lips are open, how far the nose is.
V = lambda a, b, c, d=3400, e=4500, o=1.0, n=0.0: (a, b, c, d, e, o, n)
MOUTH = {"i": V(270, 2290, 3010), "I": V(390, 1990, 2550), "e": V(530, 1840, 2480), "ae": V(660, 1720, 2410), "a": V(730, 1090, 2440), "o": V(570, 840, 2410), "U": V(440, 1020, 2240), "u": V(300, 870, 2240, o=.8), "uh": V(640, 1190, 2390), "er": V(490, 1350, 1690),
    "A": V(850, 1250, 2500), "O": V(480, 760, 2350),                                       # wide open for shouting, and a round sung o
    "m": V(250, 900, 2200, o=0.0, n=1.0), "n": V(250, 1700, 2600, o=0.0, n=1.0), "ny": V(270, 2150, 2900, o=.05, n=1.0),
    "b": V(200, 800, 2200, o=.03), "d": V(200, 1750, 2650, o=.03), "g": V(200, 1900, 2200, o=.03),   # closed: only the voice bar gets out
    "w": V(290, 650, 2200, o=.55), "j": V(270, 2200, 3000, o=.7), "l": V(350, 1050, 2650, o=.5), "r": V(330, 1200, 1620, o=.6), "z": V(300, 1700, 2550, o=.22)}
@njit(cache=True)
def _tract(x, F, B, S, C):
    y = np.empty_like(x); m = len(F); a = np.zeros((m, 3)); s = np.zeros((m, 2))
    for i in range(len(x)):
        if i % 8 == 0:
            j = i // C; u = (i % C) / C
            for q in range(m): f = min(F[q, j] * (1 - u) + F[q, j + 1] * u, S * .4); b = B[q, j]; r = np.exp(-np.pi * b / S); a[q, 2] = -r * r; a[q, 1] = 2 * r * np.cos(2 * np.pi * f / S); a[q, 0] = 1 - a[q, 1] - a[q, 2]
        v = x[i]
        for q in range(m): v = a[q, 0] * v + a[q, 1] * s[q, 0] + a[q, 2] * s[q, 1]; s[q, 1] = s[q, 0]; s[q, 0] = v
        y[i] = v
    return y
def _pole(x, f, b): r = np.exp(-np.pi * b / S); c = 2 * r * np.cos(2 * np.pi * f / S); return lfilter([1 - c + r * r], [1, -c, r * r], x)
def _zero(x, f, b): r = np.exp(-np.pi * b / S); c = 2 * r * np.cos(2 * np.pi * f / S); return lfilter(np.array([1, -c, r * r]) / (1 - c + r * r), [1], x)
def _cv(p, m, sm=.006, log=False):
    if np.isscalar(p): return np.full(m, float(p))
    t, v = zip(*p); v = np.log(v) if log else np.array(v, float); y = np.interp(np.arange(m) * C / S, t, v); y = gaussian_filter1d(y, sm * S / C, mode="nearest") if sm else y; return np.exp(y) if log else y
LAST = {}   # what the muscles did in the last word, for the checks
def say(g, d, f0, mouth, k=1.2, amp=1.0, rd=1.0, breath=.08, jit=.008, shim=.05, sub=0.0, growl=0.0, grate=45.0, trill=0.0, trate=24.0, vib=0.0, bw=1.0, glide=.012, nose=1.0, drift=.012, whisper=False):
    """One word. Numbers may be curves [(second, value), ...]. mouth: [(second, phoneme), ...], straight lines between them, rounded by `glide`."""
    n = int(d * S); m = n // C + 3; t = np.arange(m) * C / S; f = _cv(f0, m, .008, True); f = f * (1 + np.interp(t, np.linspace(0, d + .1, max(4, int(d * 7))), g.uniform(-1, 1, max(4, int(d * 7)))) * drift) * (1 + _cv(vib, m) * np.sin(2 * np.pi * 5.6 * t + g.uniform(0, 6)))
    pts = np.array([MOUTH[p] for _, p in mouth]); tm = [q for q, _ in mouth]; F = np.array([gaussian_filter1d(np.interp(t, tm, pts[:, c]), glide * S / C, mode="nearest") for c in range(5)]) * k
    op, na = (gaussian_filter1d(np.interp(t, tm, pts[:, c]), .004 * S / C, mode="nearest") for c in (5, 6)); hi = np.clip(f * 1.3 / F[0] - 1, 0, 1); F[0] = np.maximum(F[0], np.minimum(f * 1.3, 1100))   # a singer opens the mouth so that the first formant never falls under the note: sitting on it would whistle
    top = np.array([5500, 6600, 7700.])[:, None] * k * np.ones(m); B = np.vstack([np.stack([.075 * F[0] + 35 + .28 * f * hi, .05 * F[1] + 25, .05 * F[2] + 40, 0 * t + 200 * k, 0 * t + 280 * k]), np.full((3, m), 520 * k)]) * bw
    tab, tes = _pulses(); A = _cv(amp, m, .003); src = (g.standard_normal(n) * .3 * np.interp(np.arange(n), np.arange(m) * C, np.maximum(A, _cv(breath, m)))) if whisper else _folds(n, f, A, _cv(rd, m), _cv(breath, m, .004), _cv(jit, m), _cv(shim, m), _cv(sub, m), _cv(growl, m), _cv(grate, m), _cv(trill, m), _cv(trate, m), g.standard_normal(4096).clip(-2, 2), g.standard_normal(n), tab, tes, float(S), C, PH)
    up = lambda v: np.interp(np.arange(n), np.arange(m) * C, v); y = _tract(src, np.vstack([F, top]), B, float(S), C) * up(op)
    if na.max() > .01:
        q = _zero(_pole(_pole(_pole(_pole(src, 260 * k ** .7, 70), 1000 * k, 140), 2150 * k, 220), 3300 * k, 400), 780 * k, 130); y = y + q * up(na) * .55 * nose
    LAST.update(f0=f[:-2], F=F[:, :-2], t=t[:-2], k=k); y = resample_poly(y, 1, 2)[:int(d * R)]; return fade(y / (np.abs(y).max() + 1e-9), .001, .008)

PLACE = {"p": (900, .6, 9), "b": (500, .7, 6), "t": (3300, .9, 9), "d": (2600, .9, 6), "k": (1700, 1.6, 14), "g": (1500, 1.6, 9)}
def pop(kind, g, k=1.2):
    """The lips or the tongue let go: a tiny pressure step and a breath through the place where they were."""
    f, q, ms = PLACE[kind]; n = int(.05 * R); t = np.arange(n) / R; x = svf(g.standard_normal(n), f * k, q, "band") * np.exp(-t / (ms * .0006)); s = np.sin(2 * np.pi * (170 * k) * t) * np.exp(-t / .006) * (.55 if kind in "pb" else .15); return fade(x / np.abs(x).max() * .7 + s, .0006, .01)
def air(g, pts, f=[(0, 1500)], q=.8, lo=250, hi=9000):
    """Breath without a voice: loudness curve and a moving colour."""
    d = pts[-1][0]; e = curve(pts); x = svf(g.standard_normal(len(e)), curve(f, d)[:len(e)], q, "band"); return lp(hp(x, lo), hi) * gaussian_filter1d(e, .002 * R) * .5
def blob(f, up, d, g=None):
    """A bubble comes up through slime: a short tone that climbs as the neck closes (Minnaert)."""
    t = T(d); u = t / d; c = f * (1 + (up - 1) * u ** 1.6); ph = np.cumsum(c) / R * 2 * np.pi; e = np.minimum(1, t / .004) * np.exp(-u * 3.6) * (1 - u) ** .5; x = np.sin(ph + .5 * np.sin(ph * .5)) + .3 * np.sin(2.7 * ph) * np.exp(-u * 3)
    if g is not None: x = nrm(x) + .7 * nrm(svf(g.standard_normal(len(t)), c * 2.1, 5, "band")) + .5 * nrm(lp(g.standard_normal(len(t)), 3500)) * np.exp(-t / .004)   # the skin tears
    return x * e
def drop(f, to, d, a=.0015, bend=.25):
    """The body of a blow: a tone that falls fast, then sits."""
    t = T(d); return np.sin(2 * np.pi * np.cumsum(to + (f - to) * np.exp(-t / (d * bend))) / R) * np.minimum(1, t / a) * np.exp(-t / (d * .24)) * np.minimum(1, (d - t) / .004)
def rasp(g, x, f, e=1.0, q=1.1):
    """Wet air torn up by the same folds: noise that opens and shuts with the voice x."""
    v = lp(np.abs(x), 90); return nrm(lp(svf(g.standard_normal(len(x)), f, q, "band"), 5200) * v * e)
def nrm(x, a=1.0): return x / (np.abs(x).max() + 1e-9) * a
def glue(x, drive=1.8, low=0.0, mid=0.0, fm=1300, edge=12.0, fe=1500, hurt=-3.0, air_=0.0, cut=60, thr=-16, ratio=3.5, rel=.05, room_=.0, end=.02, top=12500):
    """Desk of the family: one push, one squeeze, a dip where many voices would hurt, a little porch wall behind it."""
    x = nrm(eq(hp(x, cut), "high", fe, edge, .7)); x = hp(tube(x, drive), cut); x = comp(nrm(x), thr, ratio, .004, rel); x = eq(x, "low", 190, low) if low else x; x = eq(x, "peak", fm, mid, .8) if mid else x; x = eq(x, "peak", 3700, hurt, .7); x = lp(x, top); x = eq(x, "high", 7000, air_) if air_ else x
    if room_: n = len(x); w = mono(wet(np.concatenate([x, np.zeros(int(.12 * R))]), "booth"))[:n + int(.10 * R)]; w = hp(w, 250) * room_; w[:n] += x; x = w
    return fade(limit(nrm(x), -1.5), .0012, end)

# ================================================================ zombeans
def groan_shambler(g, k):
    """ "mmmuuuuhhh": somebody who was asleep a second ago and will be again. Hum, a slow open mouth, all the air goes out, the voice creaks shut."""
    p = 1 + .035 * g.uniform(-1, 1); s = g.uniform(.93, 1.05); q = [1, 1.06, .95][k % 3]; f = lambda *v: [(t * s, h * p) for t, h in v]
    x = say(g, 1.3 * s, f((0, 116), (.2, 128), (.42, 168 * q), (.62, 150), (.95, 104), (1.12, 74), (1.3, 58)), [(0, "m"), (.23 * s, "m"), (.36 * s, "U"), (.55 * s, "uh"), (.85 * s, "uh"), (1.2 * s, "U")], k=1.0,
        amp=[(0, 0), (.05, .5), (.24 * s, .75), (.42 * s, 1), (.75 * s, .75), (1.05 * s, .4), (1.3 * s, 0)], rd=[(0, 1.6), (.4, 1.3), (.8 * s, 1.9), (1.1 * s, 1.0)], breath=[(0, .05), (.4 * s, .15), (.85 * s, .55), (1.1 * s, .7), (1.28 * s, 0)], jit=[(0, .01), (.9 * s, .015), (1.05 * s, .09)], shim=[(0, .06), (1.05 * s, .3)], drift=.02)
    return glue(x, 1.7, 1, edge=9, fe=1100, room_=.10, end=.05)
def groan_runner(g, k):
    """ "nyeh-nyeh-RAAH": three quick syllables on a trampoline, the last one tears."""
    p = 1 + .035 * g.uniform(-1, 1); s = g.uniform(.94, 1.05); f = lambda *v: [(t * s, h * p) for t, h in v]; q = [(1, 1), (1.1, 1), (1, 1.12)][k % 3]
    x = say(g, .74 * s, f((0, 300), (.075, 470 * q[0]), (.15, 330), (.2, 340), (.275, 540 * q[1]), (.355, 370), (.42, 520), (.5, 720), (.62, 610), (.74, 360)), [(0, "ny"), (.035 * s, "ny"), (.075 * s, "ae"), (.13 * s, "e"), (.17 * s, "ny"), (.21 * s, "ny"), (.25 * s, "ae"), (.32 * s, "e"), (.36 * s, "r"), (.40 * s, "r"), (.46 * s, "A"), (.62 * s, "ae"), (.74 * s, "e")], k=1.42,
        amp=[(0, .3), (.03, .8), (.12 * s, .85), (.17 * s, .3), (.21 * s, .5), (.25 * s, .9), (.31 * s, .8), (.36 * s, .3), (.41 * s, .7), (.47 * s, 1), (.6 * s, .9), (.74 * s, 0)], rd=[(0, .8), (.4 * s, .8), (.5 * s, .5)], sub=[(0, 0), (.44 * s, 0), (.5 * s, .8), (.74 * s, .9)], growl=[(0, 0), (.42 * s, 0), (.5 * s, .7), (.74 * s, .8)], grate=72, breath=[(0, .06), (.45 * s, .15), (.7 * s, .3)], jit=.012, glide=.008)
    return glue(x, 1.6, 0, edge=5, hurt=-6, cut=120, room_=.08)
def groan_heavy(g, k):
    """ "DUHHHRRR": the biggest head with the least in it. Tongue lets go, one flat dull vowel, the lips flap at the end like a tired horse."""
    p = 1 + .03 * g.uniform(-1, 1); s = g.uniform(.95, 1.06); f = lambda *v: [(t * s, h * p) for t, h in v]
    x = say(g, 1.08 * s, f((0, 84), (.09, 138), (.28, 104), (.52, 96), (.62, 112), (.85, 82), (1.08, 58)), [(0, "d"), (.035, "d"), (.075, "uh"), (.42 * s, "uh"), (.62 * s, "er"), (1.08 * s, "er")], k=.76,
        amp=[(0, .5), (.03, .6), (.06, 1), (.45 * s, .9), (.8 * s, .75), (1.08 * s, 0)], rd=[(0, .7), (.5 * s, .9), (1, .8)], sub=.18, shim=.12, jit=.015, trill=[(0, 0), (.5 * s, 0), (.58 * s, .97), (1.08 * s, 1)], trate=[(0, 24), (.6 * s, 23), (1.08 * s, 15)], breath=.1, bw=1.15)
    x = nrm(x) + .14 * rasp(g, x, 1300); x = layer((0, x), (.045, pop("d", g, .76), .5), (.05, drop(170, 85, .16), .45)); return glue(x, 2.6, 1, 2, 900, edge=17, fe=900, room_=.10, end=.04)
def groan_bloater(g, k):
    """ "blooOORRP": a burp with a swamp under it. The folds are slack and wet: slow lumpy pulses, the mouth a round tunnel that opens and is shut by the lips."""
    p = 1 + .04 * g.uniform(-1, 1); s = g.uniform(.94, 1.06); f = lambda *v: [(t * s, h * p) for t, h in v]
    x = say(g, 1.0 * s, f((0, 95), (.14, 105), (.35, 74), (.6, 92), (.82, 128), (1.0, 150)), [(0, "b"), (.05, "b"), (.075, "l"), (.12, "l"), (.2, "u"), (.42 * s, "O"), (.68 * s, "a"), (.88 * s, "o"), (.965 * s, "O"), (.985 * s, "b")], k=.9,
        amp=[(0, .4), (.06, .7), (.2, .8), (.6 * s, 1), (.93 * s, 1), (.985 * s, .5), (1.0 * s, 0)], rd=.55, sub=[(0, .2), (.3 * s, .6), (.9 * s, .5)], jit=[(0, .02), (.3 * s, .10), (.9 * s, .07)], shim=.35, growl=[(0, .1), (.25 * s, .75), (.7 * s, .8), (.95 * s, .6)], grate=[(0, 24), (.4 * s, 21), (.95 * s, 38)], breath=.12, bw=1.25)
    b = np.zeros(int(1.3 * s * R)); u = .2 * s
    for i in range(5): q = blob(g.uniform(190, 300) * (1 + .13 * i), 1.9, g.uniform(.05, .09), g); j = int(u * R); b[j:j + len(q)] += q * g.uniform(.5, 1); u += g.uniform(.10, .17) * s
    x = nrm(x) + .18 * rasp(g, x, 1200); x = layer((0, x), (.05, pop("b", g, .8), .35), (0, b, .36), (.99 * s, pop("p", g, .7), .5), (1.06 * s, blob(240 * p, 2.1, .09, g), .32), (1.17 * s, blob(330 * p, 2.0, .07, g), .2)); return glue(x, 2.4, 0, 2, 500, edge=16, fe=1100, cut=70, room_=.10)
def groan_apex(g, k):
    """ "grrrRRAAAOWRrrr": no joke in this one. A deep chest, false folds flapping at 30 to 40 a second, the mouth opens, the voice splits, and closes to a rumble."""
    p = 1 + .03 * g.uniform(-1, 1); s = g.uniform(.95, 1.05); f = lambda *v: [(t * s, h * p) for t, h in v]; q = [1, 1.08, .94, 1.03][k % 4]
    mouth = [(0, "g"), (.05, "O"), (.35 * s, "er"), (.6 * s, "a"), (.8 * s, "A"), (1.1 * s, "a"), (1.4 * s, "o"), (1.75 * s, "U"), (1.95 * s, "u")]; A = [(0, .15), (.08, .32), (.42 * s, .42), (.62 * s, 1), (1.15 * s, 1), (1.45 * s, .45), (1.95 * s, 0)]
    x = say(g, 1.95 * s, f((0, 58), (.4, 66), (.7, 122 * q), (.9, 134 * q), (1.2, 104), (1.5, 72), (1.95, 50)), mouth, k=.68, amp=A, rd=[(0, .8), (.7 * s, .4), (1.2 * s, .45), (1.6 * s, .9)], sub=[(0, .3), (.7 * s, .6), (1.3 * s, .5)], jit=.03, shim=.18, growl=[(0, .85), (.5 * s, .7), (.9 * s, .5), (1.4 * s, .8), (1.95 * s, .9)], grate=[(0, 29), (.8 * s, 41), (1.95 * s, 25)], breath=[(0, .15), (.8 * s, .4), (1.6 * s, .25)], bw=1.1)
    y = say(g, 1.95 * s, f((0, 93), (.35, 108), (.7, 177 * q), (.95, 189 * q), (1.2, 156), (1.5, 114), (1.95, 78)), mouth, k=.8, amp=[(0, 0), (.4 * s, .1), (.75 * s, 1), (1.2 * s, .8), (1.5 * s, 0), (1.95 * s, 0)], rd=.35, sub=.5, jit=.05, shim=.25, growl=.6, grate=[(0, 58), (1.95, 50)], breath=.5)
    e = np.interp(T(len(x) / R), [0, .1, .5 * s, .7 * s, 1.15 * s, 1.5 * s, 1.95 * s], [.15, .3, .35, 1, .9, .35, 0]); spit = rasp(g, x, 1150 + 550 * e, e)
    x = x + .45 * y; c = svf(x, 105 * p, 2.2, "band"); return glue(nrm(x) + .75 * nrm(c) + .30 * spit, 3.0, 4, 3, 1000, edge=14, fe=850, cut=45, thr=-15, ratio=2.5, room_=.14, end=.12)
def zombie_alert(g, k):
    """ "huh?! BRAAAH": a question that goes up, a blink of silence, then the whole mouth."""
    p = 1 + .04 * g.uniform(-1, 1); s = g.uniform(.95, 1.05); f = lambda *v: [(t * s, h * p) for t, h in v]
    a = say(g, .15, f((0, 190), (.07, 230), (.15, 360)), [(0, "uh"), (.1, "uh"), (.15, "U")], k=1.15, amp=[(0, .2), (.02, 1), (.12, .8), (.15, 0)], rd=1.1, breath=[(0, 1), (.025, .15)])
    b = say(g, .44 * s, f((0, 180), (.05, 250), (.14, 300), (.28, 262), (.44, 160)), [(0, "b"), (.02, "b"), (.04, "r"), (.07, "r"), (.12, "A"), (.3, "a"), (.44, "uh")], k=1.12, amp=[(0, .4), (.03, .9), (.1, 1), (.3, .9), (.44 * s, 0)], rd=.5, sub=[(0, .2), (.12, .55)], growl=.45, grate=58, jit=.02, shim=.12, breath=[(0, .1), (.3, .35)])
    return glue(layer((0, a, .55), (.20 * s, nrm(b) + .18 * rasp(g, b, 1600)), (.215 * s, pop("b", g, 1.1), .5)), 2.2, 1, 2, 1100, edge=18, fe=1500, hurt=-4, room_=.10)
def zombie_attack(g, k):
    """ "RRAUM!": the mouth is already open, then it is shut. Clay teeth meet at the end."""
    p = 1 + .035 * g.uniform(-1, 1); f = lambda *v: [(t, h * p) for t, h in v]
    x = say(g, .29, f((0, 230), (.03, 265), (.1, 215), (.18, 150), (.29, 105)), [(0, "r"), (.008, "r"), (.028, "A"), (.09, "a"), (.15, "O"), (.18, "m"), (.29, "m")], k=1.08, amp=[(0, 1), (.02, 1), (.06, .85), (.14, .75), (.2, .4), (.29, 0)], rd=.5, sub=.45, growl=[(0, .5), (.12, .4), (.18, 0)], grate=62, jit=.02, shim=.1, breath=.2, glide=.005)
    x = nrm(x) + .18 * rasp(g, x, 1500); c = modal(mallet(.8, .3, g), np.array([610, 1130, 1720]) * p, [.03, .022, .015], [1, .6, .35], .06); return glue(layer((0, x), (0, drop(280, 120, .10), .85), (.172, nrm(c), .55)), 2.6, 1, 2, 1000, edge=18, fe=1200, hurt=-4, room_=.07)
def zombie_calm(g, k):
    """Takes 1 3 5: a snore, "hhnnNNKK ... pfooo". Takes 2 4 6: a yawn, "aaaAAAaaoom"."""
    p = 1 + .05 * g.uniform(-1, 1); s = g.uniform(.95, 1.05)
    if k % 2 == 0:
        x = say(g, .6 * s, [(0, 62 * p), (.35 * s, 84 * p), (.6 * s, 70 * p)], [(0, "U"), (.3 * s, "er"), (.6 * s, "U")], k=1.0, amp=[(0, 0), (.2 * s, .5), (.45 * s, .8), (.57 * s, .7), (.6 * s, 0)], rd=1.0, breath=[(0, .2), (.3 * s, 1.1), (.55 * s, 1.3), (.6 * s, 0)], jit=.05, shim=.3, growl=[(0, .6), (.4 * s, .92)], grate=[(0, 24), (.55 * s, 33)], bw=1.4)
        o = air(g, [(0, 0), (.05, .8), (.18, .55), (.5 * s, 0)], [(0, 900), (.12, 620), (.5, 480)], 1.6, 200, 3500); v = say(g, .4 * s, [(0, 150 * p), (.4 * s, 96 * p)], [(0, "u"), (.4 * s, "u")], k=1.05, amp=[(0, 0), (.06, .5), (.4 * s, 0)], rd=2.5, breath=.3)
        return glue(layer((0, x, .9), (.72 * s, pop("p", g, .9), .22), (.73 * s, o, .8), (.75 * s, v, .30)), 1.4, 2, edge=5, hurt=-4, room_=.10, end=.06, top=6500)
    x = say(g, 1.35 * s, [(0, 190 * p), (.35 * s, 300 * p), (.6 * s, 285 * p), (1.0 * s, 150 * p), (1.35 * s, 112 * p)], [(0, "uh"), (.3 * s, "A"), (.62 * s, "a"), (.95 * s, "O"), (1.08 * s, "u"), (1.15 * s, "m"), (1.35 * s, "m")], k=1.05, amp=[(0, 0), (.12, .5), (.4 * s, 1), (.7 * s, .8), (1.1 * s, .45), (1.35 * s, 0)], rd=[(0, 2.4), (.4 * s, 1.5), (1.0 * s, 2.0)], breath=[(0, .9), (.3 * s, .5), (.8 * s, .6), (1.1 * s, .1)], vib=[(0, 0), (.6 * s, .02), (1.1 * s, .03)], drift=.02)
    return glue(x, 1.4, 2, edge=11, hurt=-4, room_=.10, end=.06)
def leaper(g, k):
    """ "wheeEEE-yah": a child on a slide, with a bite at the end."""
    p = 1 + .03 * g.uniform(-1, 1); s = g.uniform(.96, 1.05); f = lambda *v: [(t * s, h * p) for t, h in v]
    x = say(g, .7 * s, f((0, 300), (.08, 370), (.4, 860), (.46, 880), (.52, 640), (.6, 560), (.7, 330)), [(0, "w"), (.05, "w"), (.12, "i"), (.42 * s, "i"), (.47 * s, "j"), (.53 * s, "A"), (.7 * s, "a")], k=1.3, amp=[(0, .3), (.05, .7), (.3 * s, .8), (.44 * s, .75), (.5 * s, 1), (.62 * s, .8), (.7 * s, 0)], rd=[(0, 1.2), (.4 * s, .9), (.5 * s, .5)], sub=[(0, 0), (.45 * s, 0), (.52 * s, .5)], growl=[(0, 0), (.46 * s, 0), (.52 * s, .45)], grate=66, vib=[(0, 0), (.3, .012)], breath=[(0, .7), (.08, .18), (.6, .3)], jit=.01)
    w = air(g, [(0, 0), (.1, .4), (.42 * s, 1), (.6 * s, 0)], [(0, 500), (.42, 1500), (.6, 700)], 1.0); return glue(layer((0, x), (0, w, .22)), 1.7, 0, edge=-3, hurt=-8, cut=130, room_=.10)
def spitter(g, k):
    """ "hrrRRK-ptoo": the throat is swept with a broom, the tongue shuts, the cheeks fill, and off it goes."""
    p = 1 + .035 * g.uniform(-1, 1); f = lambda *v: [(t, h * p) for t, h in v]
    x = say(g, .33, f((0, 105), (.2, 135), (.33, 170)), [(0, "uh"), (.15, "uh"), (.29, "e"), (.32, "g")], k=1.0, amp=[(0, .3), (.12, .7), (.29, 1), (.325, 0)], rd=.4, sub=.5, jit=.06, shim=.3, growl=[(0, .8), (.3, .95)], grate=[(0, 26), (.3, 44)], breath=[(0, .9), (.2, 1.5), (.3, 1.7), (.325, 0)], bw=1.2)
    t = say(g, .19, f((0, 330), (.05, 380), (.19, 230)), [(0, "u"), (.19, "u")], k=1.12, amp=[(0, .2), (.02, 1), (.1, .7), (.19, 0)], rd=1.0, breath=[(0, 1.6), (.04, .3)])
    sp = air(g, [(0, 0), (.004, 1), (.03, .5), (.13, 0)], [(0, 2300), (.13, 900)], .9); return glue(layer((0, x), (.325, pop("k", g, 1.0), .6), (.43, pop("p", g, .9), 1.0), (.432, drop(380, 150, .09), .5), (.435, sp, .6), (.445, t, .85)), 2.0, 0, 2, 900, edge=9, hurt=-4, room_=.10)
def spit_land(g, k):
    """ "SPLAPpp-blup": a ladle of cold porridge hits a stone, spreads, and two bubbles come up."""
    p = 1 + .05 * g.uniform(-1, 1); n = air(g, [(0, 0), (.002, 1), (.022, .55), (.07, .18), (.2, 0)], [(0, 2100), (.05, 900), (.2, 420)], .7, 150, 7500)
    fl = .4 + .6 * np.clip(np.sin(2 * np.pi * np.cumsum(curve([(0, 60), (.3, 22)])) / R) + .3, 0, 1); m = nrm(svf(g.standard_normal(int(.3 * R)), curve([(0, 1500), (.06, 720), (.3, 380)]), 1.6, "band") * perc(.3, .003, .42) * fl); lips = nrm(svf(g.standard_normal(int(.3 * R)), curve([(0, 2600), (.3, 1300)]), 1.2, "band") * perc(.3, .02, .3) * fl)
    x = layer((0, n, 1.3), (.001, tube(drop(340 * p, 125 * p, .11), 2.5), .7), (.004, m, 1.0), (.012, lips, .35)); u = .13
    for i in range(3): x = layer((0, x), (u, blob(g.uniform(260, 340) * p * (1 + .28 * i), 2.1, .06, g), .30 * .72 ** i)); u += g.uniform(.06, .10)
    return glue(x, 2.4, 1, edge=6, hurt=-7, room_=.10, end=.05)

# ================================================================ your own bean, 1.38 of a man's formants, talks at 300 to 550 Hz
BEAN = 1.38
def bean(g, d, f0, mouth, **o): o = {**dict(k=BEAN, rd=.95, breath=.12, jit=.008, shim=.05, glide=.008), **o}; return say(g, d, f0, mouth, **o)
def hurt(g, k):
    """oof! ow! gah! ugh! ai! hah! dow! bweh! Short, round, a little surprised at itself. All fall, none of them whines."""
    p = 1 + .02 * g.uniform(-1, 1); f = lambda *v: [(t, h * p) for t, h in v]; hit = [(0, .3), (.012, 1), (.12, .85)]; puff = [(0, .5), (.02, .1), (.13, .15), (.18, .6), (.24, 0)]
    if k == 0: x = layer((0, bean(g, .2, f((0, 420), (.03, 450), (.2, 250)), [(0, "U"), (.07, "u"), (.2, "u")], amp=hit + [(.17, 0)])), (.13, air(g, [(0, 0), (.02, 1), (.11, 0)], [(0, 1100), (.11, 800)], .8, 300, 5000), .5))           # oof
    elif k == 1: x = bean(g, .3, f((0, 470), (.05, 560), (.3, 290)), [(0, "A"), (.08, "a"), (.2, "o"), (.3, "u")], amp=hit + [(.3, 0)], rd=.7)                                                                                   # ow
    elif k == 2: x = layer((0, bean(g, .25, f((0, 330), (.03, 430), (.1, 420), (.25, 280)), [(0, "g"), (.012, "g"), (.035, "ae"), (.14, "A"), (.25, "uh")], amp=hit + [(.25, 0)], rd=.5, sub=.45, growl=.3, grate=75)), (.012, pop("g", g, 1.4), .6))      # gah
    elif k == 3: x = layer((0, bean(g, .2, f((0, 340), (.04, 325), (.2, 215)), [(0, "uh"), (.1, "uh"), (.17, "g")], amp=hit + [(.165, .5), (.19, 0)], rd=.5, sub=.35)), (.19, pop("k", g, 1.2), .3))                              # ugh
    elif k == 4: x = bean(g, .26, f((0, 520), (.05, 640), (.12, 560), (.26, 380)), [(0, "a"), (.07, "a"), (.16, "i"), (.26, "i")], amp=hit + [(.26, 0)])                                                                         # ai
    elif k == 5: x = bean(g, .24, f((0, 380), (.05, 470), (.24, 340)), [(0, "ae"), (.24, "uh")], amp=[(0, 0), (.02, .5), (.035, 1), (.12, .8), (.2, 0)], breath=[(0, 1.6), (.03, .3), (.12, .4), (.24, 0)], rd=1.3)                 # hah
    elif k == 6: x = layer((0, bean(g, .3, f((0, 400), (.05, 500), (.13, 400), (.18, 440), (.3, 270)), [(0, "d"), (.012, "d"), (.03, "a"), (.1, "O"), (.13, "w"), (.18, "a"), (.3, "o")], amp=[(0, .4), (.03, 1), (.1, .7), (.13, .5), (.18, .8), (.3, 0)], rd=.75)), (.012, pop("d", g, 1.4), .5))   # dow-ow
    else: x = layer((0, bean(g, .27, f((0, 300), (.05, 390), (.27, 330)), [(0, "b"), (.015, "b"), (.03, "w"), (.05, "w"), (.09, "e"), (.27, "ae")], amp=hit + [(.27, 0)], rd=.8)), (.015, pop("b", g, 1.4), .6))                                    # bweh
    return glue(layer((0, x), (0, drop(300, 150, .07), .35)), 1.8, 1, edge=[10, 19, 11, 11, 7, 12, 18, 9][k % 8], hurt=-4, cut=110, room_=.05)
def downed(g, k):
    """ "wuh-ohhh-oooohh... fwump": the knees go first, the voice slides down the stairs after them, then the whole bean lies in the grass."""
    x = bean(g, 1.12, [(0, 330), (.1, 440), (.17, 370), (.24, 520), (.42, 494), (.7, 330), (.95, 220), (1.12, 175)], [(0, "w"), (.05, "uh"), (.12, "uh"), (.18, "w"), (.24, "O"), (.5, "o"), (.8, "U"), (1.12, "u")], amp=[(0, .3), (.06, .9), (.13, .7), (.175, .15), (.24, 1), (.6, .8), (1.0, .4), (1.12, 0)], rd=[(0, .8), (.5, 1.1), (1.0, 2.0)], vib=[(0, 0), (.4, .01), (.7, .045), (1.12, .05)], breath=[(0, .1), (.6, .2), (1.0, .5)])
    f1 = clay(g, 190, 72, .22, .9); f2 = clay(g, 230, 95, .14, .6); o = air(g, [(0, 0), (.05, 1), (.3, 0)], [(0, 900), (.3, 450)], 1.1, 200, 4000)
    return glue(layer((0, x), (0, drop(240, 90, .16), .7), (1.16, f1, 1.1), (1.31, f2, .5), (1.36, o, .3)), 1.9, 2, edge=16, room_=.10, end=.1)
def revive(g, k):
    """ "hhhHH! ba-da-DAAH!": a big gulp of air, then up the stairs D F A, back on both feet."""
    D, F_, A_ = 293.66, 349.23, 440.0; i = air(g, [(0, 0), (.16, 1), (.2, 0)], [(0, 700), (.2, 2300)], 1.3, 300, 7000)
    x = bean(g, .82, [(0, D * .9), (.03, D), (.12, D), (.15, F_), (.25, F_), (.28, A_ * .94), (.34, A_), (.7, A_), (.82, A_ * .9)], [(0, "b"), (.015, "b"), (.04, "a"), (.1, "a"), (.13, "d"), (.145, "d"), (.17, "a"), (.23, "a"), (.26, "d"), (.275, "d"), (.31, "A"), (.6, "a"), (.82, "uh")], amp=[(0, .4), (.03, .9), (.12, .6), (.16, .9), (.25, .6), (.3, 1), (.55, .85), (.82, 0)], vib=[(0, 0), (.4, .004), (.6, .02)], rd=.75, drift=.004)
    b = np.zeros(int(1.2 * R))
    for t, m, a in ((.215, 62, .7), (.345, 65, .7), (.485, 69, .9), (.485, 74, .7), (.60, 81, .35)): q = modal(mallet(1.2, .2, g), hz(m) * np.array([1, 3.93, 9.2]), [.5, .12, .04], [1, .22, .05], .55); j = int(t * R); q = nrm(q) * a; b[j:j + len(q)] += q[:len(b) - j]
    return glue(layer((0, i, .45), (.2, x), (.215, pop("b", g, 1.4), .6), (.34, pop("d", g, 1.4), .3), (.47, pop("d", g, 1.4), .35), (.2, drop(280, 146, .16), .5), (0, b, .28)), 1.6, 1, edge=15, hurt=-4, cut=90, room_=.12, end=.12)
def jump(g, k):
    """ "hup!": one small push of breath and it closes on the p."""
    p = 1 + .025 * g.uniform(-1, 1) + (k % 3 - 1) * .02; x = bean(g, .13, [(0, 270 * p), (.025, 320 * p), (.12, 540 * p)], [(0, "U"), (.03, "uh"), (.095, "uh"), (.115, "b")], amp=[(0, .5), (.012, 1), (.09, .9), (.118, .1), (.13, 0)], breath=[(0, 1.3), (.015, .25)], rd=1.0)
    return glue(layer((0, x), (.125, pop("p", g, 1.2), .35), (0, drop(230, 120, .07), .45), (.03, air(g, [(0, 0), (.04, 1), (.16, 0)], [(0, 700), (.16, 1500)], .8, 300, 6000), .18)), 1.5, 1, cut=100, end=.04)
def soldier_spawn(g, k):
    """yessir! aye-aye! reddy! hup-hup! in bean: chin up, two syllables, out of the door."""
    p = 1 + .03 * g.uniform(-1, 1); q = 1.12; f = lambda *v: [(t, h * p) for t, h in v]; K = dict(k=1.5, rd=.75)
    if k % 4 == 0: x = layer((0, bean(g, .42, f((0, 400), (.08, 470), (.17, 430), (.22, 560), (.42, 430)), [(0, "j"), (.03, "j"), (.075, "e"), (.12, "e"), (.15, "z"), (.18, "z"), (.22, "er"), (.42, "uh")], amp=[(0, .4), (.04, .9), (.12, .8), (.15, .25), (.185, .25), (.22, 1), (.32, .8), (.42, 0)], **K)), (.125, air(g, [(0, 0), (.02, 1), (.05, 1), (.075, 0)], [(0, 6800), (.075, 6500)], 1.2, 3000, 11000), .30))
    elif k % 4 == 1: x = bean(g, .42, f((0, 420), (.06, 500), (.17, 400), (.21, 480), (.27, 640), (.42, 500)), [(0, "a"), (.06, "a"), (.14, "i"), (.18, "j"), (.23, "a"), (.29, "a"), (.36, "i"), (.42, "i")], amp=[(0, .5), (.015, 1), (.12, .7), (.18, .25), (.22, .95), (.32, .8), (.42, 0)], **K)
    elif k % 4 == 2: x = layer((0, bean(g, .38, f((0, 380), (.08, 480), (.17, 440), (.22, 600), (.38, 540)), [(0, "r"), (.025, "r"), (.07, "e"), (.13, "e"), (.155, "d"), (.17, "d"), (.2, "I"), (.25, "i"), (.38, "i")], amp=[(0, .5), (.05, 1), (.13, .8), (.16, .3), (.2, .95), (.28, .8), (.38, 0)], **K)), (.17, pop("d", g, 1.5), .4))
    else: x = layer((0, bean(g, .36, f((0, 400), (.09, 460), (.2, 520), (.33, 620)), [(0, "uh"), (.07, "uh"), (.095, "b"), (.19, "b"), (.215, "uh"), (.3, "uh"), (.33, "b")], amp=[(0, .5), (.015, 1), (.08, .8), (.105, 0), (.185, 0), (.205, 1), (.3, .8), (.335, 0)], breath=[(0, 1), (.02, .1), (.1, 0), (.18, 0), (.19, 1), (.21, .1), (.33, 0)], **K)), (.1, pop("p", g, 1.4), .3), (.335, pop("p", g, 1.4), .35))
    return glue(x, 1.6, 1, edge=[2, 12, 0, 16][k % 4], hurt=-5, cut=130, room_=.08)
def soldier_down(g, k):
    """ "waa-aah... pff": a tin soldier falls over, more puzzled than hurt."""
    p = 1 + .03 * g.uniform(-1, 1); f = lambda *v: [(t, h * p) for t, h in v]
    m = [[(0, "w"), (.03, "w"), (.08, "A"), (.2, "a"), (.42, "o")], [(0, "ae"), (.06, "A"), (.14, "w"), (.19, "o"), (.42, "u")], [(0, "j"), (.03, "j"), (.08, "a"), (.2, "O"), (.42, "u")]][k % 3]
    x = bean(g, .42, f((0, 440), (.07, 600), (.2, 470), (.42, 235)), m, amp=[(0, .4), (.05, 1), (.25, .8), (.42, 0)], k=1.5, rd=[(0, .7), (.42, 1.8)], vib=[(0, 0), (.15, .02), (.42, .05)])
    return glue(layer((0, x), (.44, clay(g, 250, 120, .12, .8), .7), (.455, air(g, [(0, 0), (.015, 1), (.12, 0)], [(0, 1100), (.12, 600)], .8, 250, 5000), .3)), 1.7, 1, edge=16, hurt=-4, cut=110, room_=.08)
def emote(g, k):
    """Happy babble: "ba-da-bee!" "wa-ha-ha!" "meep-moop!" "ya-ba-doo!" "la-li-loo!" "bibbidi-boo!" Always D F G A C, always ends well."""
    D, F_, G_, A_, c = 293.66, 349.23, 392.0, 440.0, 523.25; W = [(("b", "a", D), ("d", "a", F_), ("b", "i", A_)), (("w", "a", F_), ("h", "a", A_), ("h", "a", c)), (("m", "i", A_), ("m", "u", D * 1.0), ("m", "i", c)), (("j", "a", F_), ("b", "a", G_), ("d", "u", c)), (("l", "a", A_), ("l", "i", c), ("l", "u", F_)), (("b", "I", D), ("d", "I", F_), ("b", "u", A_))][k % 6]
    s = .15; f, m, a, b, ex = [], [], [], [], []
    for i, (con, vow, note) in enumerate(W):
        t = i * s; L = .22 if i == 2 else s; f += [(t, note * .94), (t + .035, note), (t + L - .03, note * (1.0 if i < 2 else .97))]
        if con == "h": m += [(t, vow), (t + L - .01, vow)]; b += [(t - .01, .1), (t + .005, 1.2), (t + .035, .1)]; a += [(t, .1), (t + .04, 1), (t + L - .035, .8)]
        else: m += [(t, con), (t + .018, con), (t + .05, vow), (t + L - .02, vow)]; a += [(t, .45), (t + .045, 1), (t + L - .025, .8)]
        if con in "bd": ex.append((t + .018, pop(con, g, 1.4), .4))
    f = [(max(0, t), v) for t, v in f]; a[-1] = (.44, .7); a.append((.52, 0)); x = bean(g, .52, f, m, amp=a, breath=[(0, .12)] + b if b else .12, rd=1.0, drift=.004, vib=[(0, 0), (.36, .015)]); return glue(layer((0, x), *ex), 1.6, 1, edge=[11, 18, 4, 17, 5, 12][k % 6], hurt=-4, cut=120, room_=.08)

# ================================================================ feet, air and heart
def clay(g, f, to, d, soft=1.0):
    """A soft clay foot on grass: a round thump, dough that gives way, blades that bend. No stick, no click."""
    n = int(d * R); t = np.arange(n) / R; q = svf(g.standard_normal(n), curve([(0, 1300), (d * .3, 650), (d, 350)], d)[:n], .8, "low") * np.minimum(1, t / .003) * np.exp(-t / (d * .16)); b = drop(f, to, d, .003 * soft, .18); return pad(b, n) + q / np.sqrt((q[:int(.05 * R)] ** 2).mean()) * .20
def footstep(g, k):
    """ "tup": the most heard sound of the game. Sixteen feet of the same weight; only the grass is different."""
    p = 1 + .03 * g.uniform(-1, 1); d = .15; t = T(d); gr = hp(lp(g.standard_normal(len(t)), 4200, 1), 900) * np.interp(t, [0, .006, .03, .055, .15], [0, .7, .35, .5, 0]) ** 1.3
    x = clay(g, 210 * p, 104 * p, d) + .045 * gr / np.sqrt((gr ** 2).mean()); x = eq(tube(nrm(x), 1.6), "peak", 3500, -4, .7); return fade(lp(hp(x, 70), 7500, 1), .0015, .04)
def land(g, k):
    """ "FUMP-f": both feet and the belly after them."""
    p = 1 + .03 * g.uniform(-1, 1); x = layer((0, clay(g, 230 * p, 82 * p, .2), 1.0), (.018, clay(g, 260 * p, 100 * p, .15), .5), (.02, air(g, [(0, 0), (.02, 1), (.15, 0)], [(0, 1700), (.15, 800)], .8, 400, 6500), .9)); return glue(x, 2.0, 0, edge=5, hurt=-5, cut=55, end=.05)
def dash(g, k):
    """ "fwOOP": air is pushed aside, the pitch goes over a hill."""
    p = 1 + .03 * g.uniform(-1, 1); e = [(0, .2), (.015, .5), (.095, 1), (.2, .35), (.38, 0)]; a = air(g, e, [(0, 330 * p), (.10, 2000 * p), (.38, 300 * p)], 2.6, 160, 9000); b = air(g, e, [(0, 170), (.10, 620 * p), (.38, 140)], 3.5, 90, 2500); c = air(g, [(0, .3), (.07, 1), (.22, 0)], [(0, 7000), (.22, 5000)], .7, 4500, 12000)
    return glue(layer((0, a, 1.0), (0, b, 1.5), (0, c, .16), (0, drop(200, 95, .12), .28)), 1.8, 2, edge=0, hurt=-5, cut=70, end=.08)
def heartbeat(g, k):
    """ "b-dum": lub and dub heard through your own chest. Low, soft edged, over quickly."""
    h = lambda f, to, d: tube(drop(f, to, d, .007, .3), 2.2); x = layer((0, h(118, 58, .15)), (0, h(330, 190, .10), .42), (.145, h(138, 70, .13), .72), (.145, h(390, 230, .085), .34)); return fade(lp(hp(nrm(x), 42), 900, 2), .002, .03)
def critical(g, k):
    """ "DUMM ... hhHH!": one huge heartbeat, the world goes dull, and your bean gasps. Under it the bare fifth D A, going away."""
    b = layer((0, tube(drop(190, 73.4, .5, .003, .12), 2.6)), (0, drop(380, 146.8, .3, .003, .12), .5)); r = modal(mallet(5), [73.4, 146.8, 220, 293.7, 349.2, 440], [1.1, 1.3, 1.2, .9, .8, .5], [.35, 1, 1, .7, .55, .3], 1.1); r = nrm(r) * (1 + .18 * np.sin(2 * np.pi * 5 * T(1.1)))
    i = bean(g, .26, [(0, 420), (.12, 560), (.26, 700)], [(0, "uh"), (.12, "A"), (.26, "e")], amp=[(0, 0), (.1, .35), (.2, .35), (.26, 0)], breath=[(0, 0), (.05, 1.3), (.2, 2), (.26, 0)], rd=2.0)
    n = air(g, [(0, 1), (.012, .5), (.06, 0)], [(0, 1500), (.06, 500)], .7, 200, 6000); return glue(layer((0, nrm(b)), (0, n, .6), (0, fade(r, .001, .5), .6), (.17, i, .75), (.60, tube(drop(130, 65, .2, .006, .3), 2.2), .35)), 1.8, 1, hurt=-5, cut=48, thr=-14, ratio=3, room_=.12, end=.2)

COUNT = dict(footstep=16, hurt=8, groan_shambler=6, groan_runner=6, groan_heavy=6, groan_bloater=6, groan_apex=5, zombie_alert=6, zombie_attack=6, spit_land=5, soldier_spawn=8, soldier_down=6, emote=6, jump=5, land=4, dash=4)
NAMES = [n for n in TARGETS if callable(globals().get(n))]          # every sound that has a recipe in this file
def make(name): return takes(name, globals()[name], COUNT.get(name))
if __name__ == "__main__":
    want = sys.argv[1] if len(sys.argv) > 1 else ""
    for n in NAMES:
        if want in n: x = make(n); print("%-16s %d takes, %.2f to %.2f s" % (n, len(x), min(map(len, x)) / R, max(map(len, x)) / R), flush=True)
