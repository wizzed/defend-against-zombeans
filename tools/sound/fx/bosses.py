"""Bosses, hordes and the evil gate: python tools/sound/fx/bosses.py [filter]   (add --report for the voice table)

Every voice here is a throat, not a filter on noise: glottal pulses with their own pitch gesture (jitter, period doubling, chaos, a growl of the
false folds at 25 to 70 Hz) blown into a tube of the right length whose shape opens from "oo" to "aa" and closes again (Kelly-Lochbaum, one section
per sample of travel). Length of the tube is the size of the beast: bean 11 cm, man 17, elephant-ish 34, Colossus 60."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import numpy as np
from numba import njit
from scipy.signal import resample_poly, fftconvolve, lfilter
from scipy.ndimage import uniform_filter1d
from desk import *

# ================================================================ the throat
K = 4   # the source runs at 192 kHz: a shriek must not alias
@njit(cache=True)
def _folds(f0, press, sub, chaos, rate, rough, jit, R, seed):
    """Two folds slap shut f0 times a second. Out: flow derivative and how open they are. The false folds above them flutter at `rate`."""
    np.random.seed(seed); n = len(f0); y = np.zeros(n); o = np.zeros(n); p = 0.0; k = 0; x = 0.37; a = 1.0; dt = 1.0; q = np.random.random(); qd = 1.0; qr = 1.0; tail = 0.0
    for i in range(n):
        q += rate[i] * qr / R
        if q >= 1: q -= 1; qr = 1 + .16 * np.random.standard_normal(); qr = min(max(qr, .6), 1.5); qd = .75 + .5 * np.random.random()
        fl = (.5 + .5 * np.cos(2 * np.pi * q)) ** 1.6; gate = max(0.03, 1 - rough[i] * qd * fl)
        p += f0[i] * dt * (1 - .07 * rough[i] * fl) / R
        if p >= 1:
            p -= 1; k += 1; x = 3.93 * x * (1 - x); s = sub[i]; c = chaos[i]; odd = k & 1
            a = (1 - .8 * s * odd) * (1 - .75 * c * x) * (1 + 3 * jit[i] * np.random.standard_normal()); a = max(a, .03)
            dt = (1 + .10 * s * (odd - .5)) * (1 + .7 * c * (x - .5)) * (1 + jit[i] * np.random.standard_normal())
        t2 = .80 - .34 * press[i]; t1 = t2 * (.62 + .14 * press[i]); w = t2 - t1; ta = .045 - .036 * press[i]
        if p < t1: v = .5 * np.pi / t1 * np.sin(np.pi * p / t1) / (np.pi / 2 / w); u = .5 - .5 * np.cos(np.pi * p / t1)
        elif p < t2: v = -np.sin(np.pi / 2 * (p - t1) / w); u = np.cos(np.pi / 2 * (p - t1) / w)
        else: v = -np.exp(-(p - t2) / ta); u = 0.0
        y[i] = v * a * gate; o[i] = u * a * gate
    return y, o
@njit(cache=True)
def _tube(src, op, A, hop, lip, lipf, damp, R):
    """Waves run up and down a tube whose cross-section A[frame, section] moves. Open folds swallow part of what comes back."""
    n = len(src); N = A.shape[1]; r = np.zeros(N + 1); l = np.zeros(N + 1); jr = np.zeros(N + 1); jl = np.zeros(N + 1); y = np.empty(n); s = 0.0; c = np.exp(-2 * np.pi * lipf / R); k = np.zeros(N + 1); wl = 0.0
    for i in range(n):
        if i % 16 == 0:
            z = i / hop; f = min(int(z), A.shape[0] - 2); u = z - f
            for m in range(1, N):
                a0 = A[f, m - 1] * (1 - u) + A[f + 1, m - 1] * u; a1 = A[f, m] * (1 - u) + A[f + 1, m] * u; k[m] = (a0 - a1) / (a0 + a1)
        jr[0] = l[0] * (.88 - .45 * min(1.0, op[i])) + src[i]; s = (1 - c) * r[N - 1] + c * s; jl[N] = -lip * s
        for m in range(1, N): w = k[m] * (r[m - 1] + l[m]); jr[m] = r[m - 1] - w; jl[m] = l[m] + w
        for m in range(N): r[m] = jr[m] * damp; l[m] = jl[m + 1] * damp
        y[i] = r[N - 1]
    return y
# Mouth shapes: cross-section from the folds (left) to the lips (right), after the usual X-ray tables, simplified.
MOUTH = {"aa": [.6, .4, .5, .7, .6, .6, 1.2, 2.6, 4.2, 5.6, 6.4, 6.6, 6.0], "RA": [.6, .5, .8, 1.0, 1.2, 1.7, 2.6, 3.8, 5.2, 7.0, 9.0, 11., 13.],
    "oh": [.6, .6, 1.4, 1.6, 1.2, .9, 1.0, 2.0, 3.8, 5.0, 4.2, 2.2, 1.3], "oo": [.6, .8, 2.4, 4.0, 4.2, 3.2, 1.6, .6, .5, 1.8, 3.6, 2.0, .22],
    "uh": [.6, .7, 1.4, 1.8, 2.0, 2.2, 2.6, 3.0, 3.2, 3.2, 3.0, 2.6, 2.2], "ee": [.6, 1.4, 4.4, 5.4, 5.6, 4.2, 2.4, 1.0, .5, .4, .5, 1.0, 1.8],
    "ae": [.6, .6, 1.4, 2.0, 2.0, 2.0, 2.2, 2.6, 3.2, 4.0, 5.0, 6.4, 7.6], "mm": [.6, .8, 2.0, 3.0, 3.2, 2.8, 2.4, 2.4, 2.8, 2.6, 1.6, .5, .05], "er": [.6, .8, 1.8, 2.2, 1.6, 1.2, 2.0, 3.0, 2.0, .8, 1.6, 2.2, 1.6]}
def shape(name, N): return np.exp(np.interp(np.linspace(0, 12, N), np.arange(13), np.log(MOUTH[name])))
def sections(L): return max(10, int(round(L / 35000 * R)))
def formants(A, damp=.997, lip=.86, lipf=4000):
    """Where a still mouth rings, from its own impulse response."""
    x = np.zeros(8192); x[0] = 1; y = _tube(x, np.zeros(8192), np.stack([A, A]), 1e9, lip, lipf, damp, R); s = np.abs(np.fft.rfft(y, 65536)); f = np.fft.rfftfreq(65536, 1 / R); i = [j for j in range(20, 12000) if s[j] > s[j - 1] and s[j] >= s[j + 1]]; return [int(f[j]) for j in i[:4]]
def cv(v, d, log=False, soft=.02):
    """A number or points [(t, v), ...] as a smooth curve over d seconds."""
    if np.ndim(v) == 0: return np.full(int(round(d * R)), float(v))
    if not isinstance(v, (list, tuple)): return pad(v, int(round(d * R)))
    t, y = zip(*v); y = np.array(y, float); n = max(1, int(soft * R)) | 1; c = np.interp(T(d), t, np.log(y) if log else y); c = uniform_filter1d(uniform_filter1d(c, n, mode="nearest"), n, mode="nearest"); return np.exp(c) if log else c
def throat(d, f0, say, g, L=17., vol=1., press=.6, growl=45., rough=0., sub=0., chaos=0., breath=.08, jit=.008, drift=.02, spit=0., lipf=4000., damp=.997, wob=None):
    """One beast says something. f0, vol, press, growl, rough, sub, chaos, breath: numbers or points in time. say: [(t, mouth), ...].
    wob: (rate points, depth points) shakes jaw and pitch, for jowls and gargling."""
    n = int(round(d * R)); f = cv(f0, d, True, .03) * 2 ** wander(d, 6, g, drift) ; v = cv(vol, d, soft=.012); N = sections(L); fr = int(d * 250) + 2; tt = np.arange(fr) / 250; ts = [t for t, _ in say]; S = np.stack([np.log(shape(m, N)) for _, m in say]); A = np.empty((fr, N))
    for m in range(N): A[:, m] = np.interp(tt, ts, S[:, m])
    A = uniform_filter1d(uniform_filter1d(A, 9, axis=0, mode="nearest"), 9, axis=0, mode="nearest")
    if wob is not None:
        ph = np.cumsum(cv(wob[0], d) * (1 + wander(d, 9, g, .25))) / R; w = .5 - .5 * np.cos(2 * np.pi * ph); dp = cv(wob[1], d); q = np.interp(tt, T(d), w * dp); A[:, int(N * .6):] -= 2.6 * q[:, None] * np.linspace(.4, 1, N - int(N * .6)); f = f * (1 - .12 * w * dp); v = v * (1 - .8 * w * dp)
    up = lambda c: np.repeat(c, K); src, op = _folds(up(f), up(cv(press, d)), up(cv(sub, d)), up(cv(chaos, d)), up(cv(growl, d)), up(cv(rough, d)), up(cv(jit, d)), float(R * K), int(g.integers(1 << 30)))
    src = resample_poly(src, 1, K)[:n]; op = op[K // 2::K][:n]; b = lp(hp(g.standard_normal(n), 350, 1), 7000, 1) * cv(breath, d) * (.2 + op)
    if spit: b += bp(dust(d, 170 * spit * np.maximum(0, v), g), 900, 5200, 1) * spit * 2.2
    y = _tube((src + b) * v, op, np.exp(A), R / 250, .86, float(lipf), damp, float(R)); return hp(y, 28, 2)

# ================================================================ glue and places
def norm(x, r=.2):
    """Same weight for every layer: the loudest quarter second at RMS r."""
    n = min(len(x), int(.25 * R)); return x * r / (np.sqrt(uniform_filter1d(x ** 2, n).max()) + 1e-12)
def drop(f1, f2, t, d, t60, g=None, drive=2.):
    """The punch under a blow: a falling tone, bent until small speakers can play it."""
    f = f2 + (f1 - f2) * np.exp(-T(d) / t * 3); x = np.sin(2 * np.pi * np.cumsum(f) / R) * perc(d, .003, t60); return tube(x * drive, 1.4, .25)
def canyon(x, mix=.35, size=1., seed=5, dry=1.):
    """Rock walls far away: four answers, each later, darker and more smeared, over a thin tail. Mono."""
    g = rng(seed); n = int(2.6 * size * R); ir = np.zeros(n)
    for t, a, f in ((.21, .55, 2600), (.38, .75, 1900), (.63, .6, 1400), (.98, .42, 1050), (1.45, .24, 800)):
        i = int(t * size * R); m = int(.05 * size * R); c = g.standard_normal(m) * np.exp(-np.arange(m) / m * 4) * (g.random(m) < .06); c[0] = 2.; c = lp(c / np.sqrt((c ** 2).sum()), f, 2); j = min(m, n - i); ir[i:i + j] += a * c[:j]
    t = np.arange(n) / R; w = lp(g.standard_normal(n), 1700, 1) * 10 ** (-3 * t / (1.9 * size)) * np.clip((t - .05) / .2, 0, 1); ir += .5 * w / np.sqrt((w ** 2).sum()); y = fftconvolve(x, ir) * mix
    e = uniform_filter1d(np.abs(x), int(.12 * R)); y[:len(x)] *= 1 - .65 * np.minimum(1, e / (e.max() + 1e-12) * 2.2); y[:len(x)] += x * dry; return hp(y, 45, 2)   # the rocks wait until he is done
def spin(x):
    """Glottal pulses all point one way and hit the limiter with one shoulder. Turning the phases (no ear hears it) buys 2 to 3 dB."""
    for f in (90, 180, 330, 700): w = np.tan(np.pi * f / R); c = (w - 1) / (w + 1); x = lfilter([c, 1], [1, c], x)
    return x
def glue(x, drive=2., thr=-20, ratio=4., low=0., mid=0., harsh=-3., rel=.09, bot=45, bite=0.):
    x = spin(hp(x, bot, 2)); x = eq(x, "high", 1500, bite, .6) if bite else x; x = x / (np.abs(x).max() + 1e-9); x = comp(x, thr, ratio, .006, rel); x = tube(x / (np.abs(x).max() + 1e-9), drive, .1); x = eq(x, "low", 170, low) if low else x; x = eq(x, "peak", 1300, mid, .6) if mid else x; x = eq(x, "peak", 3700, harsh, .8) if harsh else x; return hp(x, bot, 2)
def cut(x, d, a=.002, b=.25): return fade(pad(x, d * R), a, b)

# ================================================================ raw stuff that is not a throat
def blow(g, f=70, d=.9, t60=.5, hard=1.):
    """A great weight lands: skin of the ground (falling tone and its bent partners), a crack of stone on top, dirt pushed away."""
    x = drop(f * 2.6, f, .11, d, t60, drive=2.6); n = len(x); x += .55 * drop(f * 5.2, f * 2.1, .05, d, t60 * .45, drive=2.); c = bp(white(d, g), 300, 2600, 1) * perc(d, .001, .07) * 1.6 * hard; s = svf(pink(d, g), 300 + 2600 * np.exp(-T(d) / .06), .8) * perc(d, .003, .26) * 1.3; return x + pad(c, n) + pad(s, n)
def rock(g, f=500, t60=.07):
    """One lump of masonry: dull, short, no ring."""
    f = f * np.array([1, 1.52, 2.13, 2.9, 3.7]) * g.uniform(.95, 1.05, 5); return modal(mallet(1.6, .4, g), f, t60 * np.array([1, .8, .6, .5, .4]), [1, .7, .5, .3, .2], .25)
def bone(g, f, t60=.09): f = f * np.array([1, 2.71, 5.1, 7.9]) * g.uniform(.985, 1.015, 4); return modal(mallet(.7, .5, g), f, t60 * np.array([1, .6, .35, .2]), [1, .55, .3, .15], .3)
def rubble(g, d, n, lo=180, hi=900, bias=1.6):
    x = np.zeros(int(d * R))
    for _ in range(n): t = g.random() ** bias * (d - .3); r = rock(g, np.exp(g.uniform(np.log(lo), np.log(hi))), g.uniform(.04, .09)); r = r / np.abs(r).max() * g.uniform(.2, 1) * (1 - .75 * t / d); i = int(t * R); x[i:i + len(r)] += r
    return x
def squelch(g, d, f=((0, 300), (.3, 1400), (.6, 400)), q=4.):
    """Dough pulled apart: bubbles of suction, a mouth without a voice."""
    t = T(d); e = np.repeat(g.random(int(d * 38) + 2) ** 1.5, int(R / 38) + 1)[:len(t)]; return svf(pink(d, g) * lp(e, 60, 1) * 2, cv([(a * d / f[-1][0], b) for a, b in f], d, True) * 2 ** wander(d, 14, g, .5), q, "band")
def wrap(n, parts):
    """Sounds laid on a ring: what runs over the end comes back at the start. So a loop has no seam at all."""
    y = np.zeros(n)
    for t, x, a in parts:
        i = int(t * R) % n
        while len(x): m = min(len(x), n - i); y[i:i + m] += x[:m] * a; x = x[m:]; i = 0
    return y
def around(fn, x): """Run glue over a loop as if it had always been playing."""; n = len(x); y = fn(np.concatenate([x, x, x])); return y[n:2 * n]
def far(x, m):
    """m metres away: highs go first, then the level."""
    return lp(x, 14000 / (1 + m / 14), 1) / (1 + m / 12)

# ================================================================ small throats
def bean(g, say, big=1.):
    """One zombean, 11 to 15 cm of throat, dead for a while: hoarse, sliding, a bit stupid."""
    L = g.uniform(11.5, 15.5) * big; b = np.exp(g.uniform(np.log(150), np.log(330))) / big; q = g.uniform(.96, 1.04); dr = .05; gr = g.uniform(34, 66); u = g.uniform
    if say == "raah": d = u(.9, 1.7); return throat(d, [(0, b * .9), (.18, b * 1.7 * q), (d * .6, b * 1.8), (d, b * .8)], [(0, "uh"), (.13, "RA"), (d * .7, "ae"), (d, "uh")], g, L, [(0, 0), (.06, .8), (.2, 1), (d * .65, .9), (d, 0)], .75, gr, .6, .25, .15, .2, .02, dr)
    if say == "moan": d = u(.9, 1.9); return throat(d, [(0, b * .8), (d * .35, b * 1.15), (d, b * .62)], [(0, "mm"), (d * .25, g.choice(["oo", "uh"])), (d * .55, g.choice(["oh", "aa", "er"])), (d, "mm")], g, L, [(0, 0), (.12, .8), (d * .5, 1), (d, 0)], .45, gr * .6, .35, .35, .05, .14, .015, dr)
    if say == "grunt": d = u(.16, .34); return throat(d, [(0, b * 1.3), (d, b * .75)], [(0, "uh"), (d * .4, g.choice(["uh", "oh", "ae"])), (d, "uh")], g, L, [(0, 0), (.02, 1), (d * .5, .8), (d, 0)], .6, gr, .5, .4, .1, .18, .02, dr)
    if say == "yelp": d = u(.25, .5); return throat(d, [(0, b * 1.4), (d * .3, b * 2.5), (d, b * 1.2)], [(0, "ee"), (d * .35, "aa"), (d, "oh")], g, L, [(0, 0), (.025, 1), (d * .5, .8), (d, 0)], .7, gr, .35, 0, .1, .12, .015, dr)
    if say == "babble":
        k = int(u(3, 7)); d = k * .17 + .15; f, m, v = [(0, b)], [(0, "mm")], [(0, 0)]
        for i in range(k): t = .03 + i * .17 * u(.93, 1.07); f += [(t + .06, b * u(1, 1.5)), (t + .14, b * u(.8, 1.1))]; m += [(t + .07, g.choice(["aa", "uh", "oh", "ae"])), (t + .155, g.choice(["mm", "ee", "oo"]))]; v += [(t + .05, u(.7, 1)), (t + .15, .15)]
        return throat(d, f, m, g, L, v + [(d, 0)], .55, gr, .3, .3, .05, .12, .015, dr)
    if say == "laugh":
        k = int(u(3, 6)); d = k * .15 + .12; f, v = [(0, b * 1.5)], [(0, 0)]
        for i in range(k): t = .02 + i * .15; f += [(t + .02, b * (1.9 - .13 * i)), (t + .1, b * (1.45 - .1 * i))]; v += [(t + .025, 1 - .1 * i), (t + .08, .6), (t + .125, .02)]
        return throat(d, f, [(0, "ae"), (d, "uh")], g, L, v + [(d, 0)], .6, gr, .35, .3, .05, .22, .015, dr)
    d = u(1.4, 2.3); return howl1(g, d, b * 2.1, L)   # "howl"
def howl1(g, d, top, L, rough=.24, brk=True, end=.55):
    """awooOOOOOooo: up from the chest in a slide, a small flip into the head voice, held with a sag and a swell, let go."""
    a = min(.55, d * .22); c = d * g.uniform(.60, .68); fl = 1.12 if brk else 1.0
    f = [(0, top * .46), (a * .55, top * .62), (a * .95, top * .86), (a * 1.05, top * fl), (a * 1.5, top), (d * .40, top * .955), (d * .52, top * 1.0), (c, top * 1.06), (c + .04, top * (.93 if brk else 1)), (d * .85, top * .74), (d, top * end)]
    f0 = cv(f, d, True, .03) * 2 ** (np.sin(2 * np.pi * (5.2 * T(d) + .12 * np.sin(4 * T(d)))) * .022 * np.interp(T(d), [0, a * 1.5, c, d], [0, .3, 1, 1.6]))
    return throat(d, f0, [(0, "uh"), (a * .5, "aa"), (a * 1.2, "oo"), (d * .47, "oh"), (c, "oo"), (d, "oo")], g, L, [(0, 0), (.07, .5), (a, .85), (d * .4, 1), (c, .9), (d * .85, .45), (d, 0)], [(0, .6), (a, .5), (d * .45, .62), (d, .2)], 38, [(0, .5), (a, rough), (c, rough), (d, rough * 3)], [(0, .3), (a, .06), (c, .06), (d * .9, .4), (d, .5)], [(0, .1), (a * .9, .1), (a * 1.05, .35), (a * 1.4, 0), (c, 0), (c + .05, .25), (d, .1)], [(0, .1), (d * .5, .05), (d, .16)], .006, .012)
_feet = []
def foot(g):
    """A bun in a wet sock hits dirt."""
    if not _feet:
        h = rng(77)
        for _ in range(28): f = np.exp(h.uniform(np.log(80), np.log(250))); x = drop(f * 2.4, f, .03, .16, .07, drive=1.8) + 1.9 * svf(white(.16, h), 450 + h.uniform(1200, 2800) * np.exp(-T(.16) / .02), 1.) * perc(.16, .002, .07) + (h.random() < .4) * bp(white(.16, h), 1200, 4500, 1) * perc(.16, .001, .03) * .8; _feet.append(fade(x, .001, .03))
    return _feet[int(g.integers(len(_feet)))]

# ================================================================ the big ones
def roar3(d, f0, say, g, vol, rough, chaos, wob, size=1., mix=(1., .8, .42), sub=.45, growl=(28, 42, 64)):
    """Three beasts in one neck. Tiger at the bottom, elephant in the middle, a man screaming on top. They follow one gesture, each a little late and off."""
    rough, chaos = (q if isinstance(q, list) else [(0, q), (d, q)] for q in (rough, chaos))
    lo = throat(d, [(t, f * g.uniform(.985, 1.015)) for t, f in f0], say, g, 58 * size, vol, .72, growl[0], rough, sub, chaos, .10, .012, .03, .0, wob=wob, lipf=3000)
    md = throat(d, [(t + .02, 3.02 * f) for t, f in f0], say, g, 33 * size, vol, .85, growl[1], rough, .3, chaos, .14, .012, .03, .03, wob=wob, lipf=3500)
    hi = throat(d, [(t + .05, 8.1 * f) for t, f in f0], say, g, 20 * size, [(t, v ** 2) for t, v in vol], .7, growl[2], [(t, min(1, r * 1.15)) for t, r in rough], .25, [(t, min(1, c * 1.3)) for t, c in chaos], .22, .015, .03, .04, wob=wob)
    return norm(lo) * mix[0] + eq(norm(md), "peak", 900, 3) * mix[1] + lp(norm(hi), 5200, 1) * mix[2]
def colossus_roar(g, k):
    # "bwaaAAAOOOOWRRRR": lips closed over a growl, the jaw drops, he rears up, the voice breaks, comes down, jowls flap
    mix = (1.35, .8, .42); p = [1, .97, 1.03][k % 3]; b = [1.52, 1.40, 1.62][k % 3]; e = [3.75, 3.9, 3.65][k % 3]
    f0 = [(0, 42 * p), (.4, 50 * p), (.62, 84 * p), (.85, 106 * p), (b, 120 * p), (b + .03, 152 * p), (b + .3, 140 * p), (2.3, 106 * p), (2.85, 72 * p), (3.1, 80 * p), (e, 46 * p)]
    say = [(0, "mm"), (.32, "oo"), (.52, "oh"), (.72, "RA"), (1.7, "RA"), (2.25, "aa"), (2.6, "oh"), (3.0, "uh"), (e - .2, "uh"), (e, "oo")]
    vol = [(0, 0), (.05, .5), (.35, .55), (.66, 1), (2.1, 1), (2.7, 1), (e - .35, .95), (e, 0)]
    x = roar3(e, f0, say, g, vol, [(0, .9), (.5, .85), (.8, .7), (b, .8), (2.4, .8), (e, .8)], [(0, .1), (.6, .1), (b - .03, .15), (b, .75), (b + .35, .3), (2.4, .15), (e, .3)], ([(0, 8), (2.6, 10), (e, 4.6)], [(0, 0), (2.4, 0), (2.75, .8), (e, 1.)]), mix=mix)
    x = x * cv([(0, 1), (2.45, .95), (2.8, 1.45), (e, 1.7)], len(x) / R)   # the jowls are half the joke: hold them up
    x = tube(x * 1.6, 1.8); x = layer((0, x), (0, drop(150, 52, .16, .7, .5) * .3), (.60, drop(190, 62, .2, .9, .7) * .5)); x = glue(x, 2.4, -20, 3.5, 5.5, 1., -3, bite=9.5); return cut(canyon(x, .34), 4.9, .002, .9)
def miniboss_roar(g, k):
    w = k % 3; p = 1 if k < 3 else [.96, 1.04, .97][w]
    if w == 0:   # the Hulk, a gorilla with a hangover: "RRRAAAAGH!"
        d = 1.55; p *= .74; f0 = [(0, 58 * p), (.10, 88 * p), (.3, 138 * p), (.75, 156 * p), (.78, 192 * p), (1.0, 165 * p), (d, 56 * p)]; x = roar3(d, f0, [(0, "er"), (.12, "ae"), (.25, "RA"), (1.05, "RA"), (1.3, "ae"), (d, "uh")], g, [(0, 0), (.025, .8), (.15, 1), (1.05, 1), (d, 0)], [(0, .9), (.3, .6), (.9, .75), (d, .9)], [(0, .3), (.7, .15), (.78, .7), (1.1, .35), (d, .4)], None, .9, (1.6, .8, .2), .55, (28, 32, 46)); low = 5.
    elif w == 1:   # the Broodmother: "skREEEEEAAAgh", a sow and a hawk, eggs rattle in her throat
        d = 1.6; f = [(0, 420 * p), (.12, 820 * p), (.32, 1180 * p), (.7, 1290 * p), (.74, 980 * p), (.95, 1120 * p), (d, 360 * p)]; say = [(0, "ee"), (.2, "ae"), (.5, "RA"), (1.1, "aa"), (d, "uh")]; v = [(0, 0), (.02, .8), (.15, 1), (1.0, 1), (d, 0)]; ch = [(0, .3), (.3, .1), (.70, .15), (.74, .8), (.95, .3), (d, .5)]
        a = throat(d, f, say, g, 19, v, .6, 62, .55, .2, ch, .2, .012, .03, .03); b = throat(d, [(t + .01, q / 2.02) for t, q in f], say, g, 24, v, .75, 47, .75, .4, ch, .2, .012, .03, .03); c = throat(d, [(t + .02, q / 6.1) for t, q in f], say, g, 40, v, .85, 29, .85, .5, .3, .15, .015, .04, .05); x = lp(norm(a), 4600, 1) * .6 + norm(b) * .9 + norm(c) * .75; low = 2.5
    else:   # the Dreadnought: "BWAAAARRP", an elephant in an iron helmet
        d = 1.6; f = [(0, 150 * p), (.07, 190 * p), (.24, 330 * p), (.42, 385 * p), (.62, 335 * p), (.93, 372 * p), (.97, 490 * p), (1.12, 430 * p), (d, 130 * p)]; say = [(0, "mm"), (.07, "oo"), (.2, "aa"), (.55, "RA"), (1.05, "RA"), (1.35, "oh"), (d, "oo")]; v = [(0, 0), (.02, .7), (.14, 1), (1.1, 1), (d, 0)]
        a = throat(d, f, say, g, 44, v, .95, 27, .8, .25, [(0, .1), (.95, .1), (1., .6), (1.2, .25), (d, .3)], .1, .01, .02, .02); b = throat(d, [(t + .015, q * .334) for t, q in f], say, g, 52, v, .9, 27, .7, .5, .15, .1, .012, .03); c = throat(d, [(t + .03, q * 2.52) for t, q in f], say, g, 22, v, .8, 58, .7, .2, .35, .2, .012, .03)
        x = norm(a) + norm(b) * .9 + norm(c) * .3; h = modal(x * .02, [236, 415, 667, 980, 1430], [.12, .1, .08, .07, .05], [1, .9, .8, .5, .4], len(x) / R); x = x + norm(h) * .45; low = 1.
    x = tube(x * 1.6, 2.); x = layer((0, x), (0, drop(230, 85, .08, .45, .3) * .35)); x = glue(x, 2.4, -20, 4, low + 1.5, 1.5, -3.5, bite=8); return cut(canyon(x, .26, .7), 2.45, .002, .6)
def roar_digger(g, k):
    # "snrf-snrf ... mmGRROOOAAAGH": a mole as big as a shed, mouth full of gravel
    p = [1, .92][k % 2]; d = 1.62; f0 = [(0, 74 * p), (.10, 60 * p), (.2, 82 * p), (.28, 62 * p), (.42, 104 * p), (.62, 168 * p), (.95, 176 * p), (.99, 128 * p), (1.25, 104 * p), (d, 44 * p)]
    x = roar3(d, f0, [(0, "mm"), (.12, "oo"), (.2, "mm"), (.34, "er"), (.55, "RA"), (.98, "aa"), (1.25, "oh"), (d, "mm")], g, [(0, 0), (.03, .6), (.1, .15), (.17, .65), (.25, .15), (.45, 1), (1.1, 1), (d, 0)], [(0, .9), (.5, .7), (d, .95)], [(0, .5), (.6, .15), (.98, .6), (d, .4)], None, 1.05, (1.7, .7, .12), .6, (24, 29, 41))
    x = layer((0, norm(tube(x * 1.6, 2.), .3)), (.05, norm(rubble(g, 1.3, 30, 170, 900, 2.0), .07)), (.4, drop(210, 70, .08, .5, .35) * .3)); x = glue(x, 2.4, -20, 4, 6, 1.5, -3.5, bite=8); return cut(canyon(x, .24, .7), 2.45, .002, .6)
def roar_juggler(g, k):
    # "hyyyAAAH! HA-ha-ha-hah": he has told himself the one about the bomb
    p = [1, 1.09][k % 2]; d = 1.66; f = [(0, 170 * p), (.12, 300 * p), (.3, 470 * p), (.52, 520 * p), (.6, 380 * p)]; v = [(0, 0), (.03, .7), (.15, 1), (.52, 1), (.62, .05)]
    for i, t in enumerate((.68, .9, 1.11, 1.31)): f += [(t + .02, (560 - 62 * i) * p), (t + .13, (360 - 40 * i) * p)]; v += [(t + .025, 1 - .08 * i), (t + .11, .75), (t + .165, .04)]
    f.append((d, 150 * p)); v.append((d, 0)); say = [(0, "ee"), (.12, "ae"), (.25, "RA"), (.6, "ae"), (.75, "aa"), (1.2, "ae"), (d, "uh")]; ch = [(0, .1), (.45, .15), (.55, .6), (.7, .2), (d, .4)]
    a = throat(d, f, say, g, 21, v, .75, 52, .5, .2, ch, .2, .012, .03, .03); b = throat(d, [(t + .008, q * .5) for t, q in f], say, g, 31, v, .85, 36, .75, .4, ch, .15, .012, .03, .03); c = throat(d, [(t + .016, q * .25) for t, q in f], say, g, 48, v, .85, 27, .8, .5, .25, .12, .012, .03, .04)
    x = lp(norm(a), 5200, 1) * .75 + norm(b) + norm(c) * .8; x = tube(x * 1.6, 2.); x = glue(x, 2.4, -20, 4, 4, 1.5, -3.5, bite=8); return cut(canyon(x, .26, .7), 2.45, .002, .6)
def roar_poker(g, k):
    # "hmmmm ... heh. heh. HEH-heh-heh": he has seen your cards. Slow and low, and the last three are too sure of themselves
    p = [1, 1.07][k % 2]; d = 1.72; f = [(0, 120 * p), (.18, 150 * p), (.42, 128 * p)]; v = [(0, 0), (.06, .5), (.3, .55), (.43, .05)]
    for i, (t, a, b, l) in enumerate(((.48, 215, 150, .75), (.74, 235, 160, .85), (1.0, 330, 215, 1.), (1.2, 290, 185, .95), (1.38, 250, 150, .85))): f += [(t + .02, a * p), (t + .15, b * p)]; v += [(t + .025, l), (t + .12, l * .7), (t + .175, .04)]
    f.append((d, 95 * p)); v.append((d, 0)); say = [(0, "mm"), (.4, "mm"), (.48, "ae"), (.7, "eh"), (1.0, "ae"), (1.2, "aa"), (d, "uh")]; ch = [(0, .1), (.45, .3), (.9, .2), (d, .45)]
    say = [(t, q if q != "eh" else "ae") for t, q in say]
    a = throat(d, f, say, g, 24, v, .75, 44, .45, .2, ch, .2, .012, .03, .03); b = throat(d, [(t + .008, q * .5) for t, q in f], say, g, 36, v, .85, 32, .7, .45, ch, .15, .012, .03, .03); c = throat(d, [(t + .016, q * .25) for t, q in f], say, g, 55, v, .85, 25, .8, .5, .25, .12, .012, .03, .04)
    x = lp(norm(a), 4600, 1) * .7 + norm(b) + norm(c) * .85; x = tube(x * 1.6, 2.); x = glue(x, 2.4, -20, 4, 3, 1.5, -3.5, bite=8); return cut(canyon(x, .28, .7), 2.45, .002, .6)
def colossus_hurt(g, k):
    # "GRAAH-uh!": a stubbed toe the size of a cart
    p = [1, 1.05, .95, 1.02, .98][k % 5]; h = [.60, .56, .64, .58, .62][k % 5]; d = h + .42
    f0 = [(0, 78 * p), (.06, 150 * p), (.17, 214 * p), (.36, 140 * p), (h - .1, 70 * p), (h, 78 * p), (h + .06, 138 * p), (h + .2, 88 * p), (d, 48 * p)]
    x = roar3(d, f0, [(0, "er"), (.07, "RA"), (.3, "aa"), (h - .1, "uh"), (h, "uh"), (h + .06, "oh"), (d, "oo")], g, [(0, 0), (.015, .9), (.08, 1), (.3, .9), (h - .08, .06), (h - .01, .06), (h + .04, .8), (h + .16, .6), (d, 0)], [(0, .8), (.12, .6), (h, .75), (d, .85)], [(0, .5), (.1, .2), (.2, .35), (h, .3), (d, .2)], None, .9, (1., .9, .5), .4, (30, 40, 60))
    x = tube(x * 1.6, 2.); x = layer((0, x), (0, drop(240, 70, .07, .5, .3) * .4)); x = glue(x, 2.2, -20, 4, 1.5, 1.5, -3, bite=9); return cut(canyon(x, .24, .75), 1.65, .002, .5)
def boss_die(g, k):
    # "GRAAAAOOOOOooooo-blblbl ... BOOOMMM ... hhhuuurrrgh ... (yay!)": the body lands at 2.7 s, in step with the act
    f0 = [(0, 96), (.12, 168), (.5, 182), (.9, 170), (.93, 142), (1.4, 126), (2.0, 84), (2.7, 40)]; d = 2.72
    a = roar3(d, f0, [(0, "er"), (.1, "RA"), (.9, "RA"), (1.3, "aa"), (1.8, "oh"), (2.3, "oo"), (d, "oo")], g, [(0, 0), (.02, .9), (.1, 1), (1.3, 1), (2.2, .7), (2.62, .45), (d, 0)], [(0, .6), (.3, .4), (1, .55), (2, .7), (d, .9)], [(0, .4), (.3, .1), (.9, .15), (.93, .8), (1.2, .3), (d, .4)], ([(0, 6), (1.5, 7), (2.2, 13), (d, 7)], [(0, 0), (1.3, .0), (1.8, .6), (2.2, .9), (d, .9)]), 1., (1., .9, .5))
    b = throat(1.7, [(0, 74), (.12, 92), (.5, 60), (1.2, 40), (1.7, 30)], [(0, "uh"), (.1, "aa"), (.5, "er"), (1.1, "oo"), (1.7, "mm")], g, 55, [(0, 0), (.04, 1), (.4, .7), (1.1, .45), (1.7, 0)], .6, 24, .7, .6, .3, .5, .02, .05, .3, wob=([(0, 11), (.6, 12), (1.7, 4)], [(0, .1), (.35, .8), (1.7, .95)]))
    b2 = throat(1.7, [(0, 210), (.12, 262), (.5, 170), (1.2, 116), (1.7, 84)], [(0, "uh"), (.1, "aa"), (.5, "er"), (1.1, "oo"), (1.7, "mm")], g, 30, [(0, 0), (.04, 1), (.4, .6), (1.1, .4), (1.7, 0)], .6, 24, .7, .5, .3, .5, .02, .05, .3, wob=([(0, 11), (.6, 12), (1.7, 4)], [(0, .1), (.35, .8), (1.7, .95)]))
    small = throat(.55, [(0, 330), (.14, 440), (.22, 587), (.36, 587), (.55, 470)], [(0, "ee"), (.16, "ae"), (.4, "ee"), (.55, "ee")], g, 11.5, [(0, 0), (.03, .7), (.25, 1), (.4, .6), (.55, 0)], .5, 40, .1, 0, 0, .06)
    fall = blow(g, 46, 1.6, 1.0, 1.) + pad(rubble(g, 1.6, 46, 150, 900) * .5, 1.6 * R)
    a = a * cv([(0, 1), (1.7, 1), (2.15, 2.4), (d, 2.4)], len(a) / R); x = layer((0, tube(a * 1.6, 1.9)), (0, drop(230, 62, .1, .6, .4) * .35), (2.7, norm(fall, .27)), (2.95, squelch(g, .6) * .25), (3.12, norm(b, .13) + norm(b2, .1)))
    x = glue(x, 2.2, -20, 3.2, .5, 1.2, -3, .12, bite=6); x = canyon(x, .36, 1.1); s = canyon(small, .5, .8); return cut(layer((0, x), (5.25, s * .1 / np.abs(small).max())), 6.6, .002, .7)
def miniboss_die(g, k):
    # "WRAAAaauugh-blblb ... whump": he sinks for 2.7 s, then lies down
    p = [1, 1.12, .9][k % 3]; d = 2.45; f0 = [(0, 118 * p), (.1, 196 * p), (.4, 208 * p), (.62, 190 * p), (.65, 158 * p), (1.1, 134 * p), (1.7, 82 * p), (d, 46 * p)]
    x = roar3(d, f0, [(0, "oo"), (.08, "RA"), (.6, "RA"), (1.0, "ae"), (1.5, "uh"), (1.9, "oo"), (d, "mm")], g, [(0, 0), (.02, .9), (.1, 1), (.9, 1), (1.6, .7), (2.2, .4), (d, 0)], [(0, .7), (.3, .4), (1, .6), (d, .9)], [(0, .4), (.3, .1), (.62, .15), (.65, .8), (.9, .3), (d, .4)], ([(0, 7), (1.2, 7), (1.8, 14), (d, 7)], [(0, 0), (1.0, 0), (1.5, .6), (d, .95)]), .72, (1., .95, .45), .45, (32, 38, 58))
    x = x * cv([(0, 1), (1.3, 1), (1.7, 2.6), (d, 3.)], len(x) / R); x = layer((0, tube(x * 1.6, 1.9)), (0, drop(250, 90, .07, .4, .25) * .35), (2.68, norm(blow(g, 70, .5, .32, .6), .15))); x = glue(x, 2.3, -20, 3.5, 2, 1.5, -3.5, bite=8); return cut(canyon(x, .26, .7), 3.3, .002, .55)
def colossus_step(g, k):
    # "BOOMMkrrsh": somebody puts a house down
    f = [54, 51, 57, 52, 55][k % 5]; x = norm(blow(g, f, 1.1, .38, 1.2), .3) + pad(norm(rubble(g, .9, 26, 170, 800, 2.2), .05), 1.1 * R)
    for t, q in ((.0, 210), (.012, 330), (.055, 260)): x = layer((0, x), (t, rock(g, q * g.uniform(.95, 1.05), .12) * .18))
    s = svf(pink(1.1, g), cv([(0, 2600), (.25, 1100), (1.1, 350)], 1.1, True), .8, "band") * cv([(0, 0), (.05, .3), (.12, .55), (.5, .18), (1.1, 0)], 1.1); x = layer((0, x), (0, s * .5)); x = glue(x, 3.4, -24, 5, 8, 0, -3, .05, bite=5); return cut(canyon(x, .2, .6), 1.45, .001, .5)

# ================================================================ the horde
def horde_howl(g, k):
    # "awooOOOOOooo". 1, 2, 4 alone, the others are answered. Tops are notes of D, no two on the same one.
    solo = [(440, 14.5, 2.75), (349.2, 17.5, 2.9), (523.3, 13, 2.5), (392, 16, 2.85), (293.7, 19, 2.9), (466, 14, 2.4)][k % 6]; ans = {2: [(349.2, 16, 1.0, 2.3, .5)], 4: [(440, 13.5, .75, 2.2, .5), (587.3, 12, 1.35, 1.8, .35)], 5: [(523.3, 12.5, .55, 2.2, .55), (392, 17, 1.2, 2.2, .45)]}.get(k % 6, [])
    top, L, d = solo; top = 440 if k % 6 == 5 else top; parts = [(0, norm(howl1(g, d, top, L)))]
    for f, l, t, e, a in ans: parts.append((t, norm(far(howl1(g, e, f, l, .15, g.random() < .7), 25)), a))
    x = layer(*parts); x = comp(x, -16, 2.5, .01, .15); x = tube(x * 1.5, 1.3); x = eq(eq(x, "high", 1100, 7, .6), "peak", 3400, -4, .8); return cut(canyon(hp(x, 120), .5, 1.), 3.85, .004, .9)
def crowd_roar(g, d, n, rise, stop, spread, says=("raah",), depth=60):
    """n beans shout, each when he gets it."""
    x = np.zeros(int((d + 2) * R))
    for i in range(n): v = norm(bean(g, g.choice(says))); t = max(0, rise + g.normal(0, spread)) if i % 3 else g.uniform(.0, stop); m = 4 + depth * g.random() ** 1.3; i0 = int((t + m / 340) * R); v = far(v, m)[:max(0, len(x) - i0)]; x[i0:i0 + len(v)] += v
    return x
def horde_roar(g, k):
    # "hrrrRAAAAAAHHhh!": a stadium when the gate opens
    x = np.zeros(int(3.4 * R))
    for i in range(30):
        b = np.exp(g.uniform(np.log(165), np.log(255))); L = g.uniform(12, 17); t = abs(g.normal(0, .07)) if i > 4 else i * .02; e = g.uniform(1.7, 2.5); u = g.uniform(.48, .6)
        v = norm(throat(e, [(0, b * .6), (u * .6, b * .9), (u, b * 1.75), (e * .62, b * 2.05), (e, b * .6)], [(0, "er"), (u * .6, "uh"), (u, "RA"), (e * .75, g.choice(["ae", "aa"])), (e, "uh")], g, L, [(0, 0), (.05, .35), (u * .7, .5), (u, 1), (e * .7, .9), (e, 0)], .75, g.uniform(36, 66), .5, .25, [(0, .1), (e * .4, .1), (e * .45, g.uniform(0, .6)), (e * .6, .1), (e, .2)], .1, .012, .03)); m = 2 + 62 * i / 30; i0 = int((t + m / 340) * R); v = far(v, m)[:len(x) - i0]; x[i0:i0 + len(v)] += v
    big = roar3(2.3, [(0, 62), (.4, 80), (.6, 112), (1.4, 116), (2.3, 60)], [(0, "er"), (.4, "uh"), (.6, "RA"), (1.6, "aa"), (2.3, "uh")], g, [(0, 0), (.1, .4), (.55, 1), (1.5, .9), (2.3, 0)], .6, .2, None, .75); x = norm(x, .25); x[:len(big)] += norm(big, .13)
    st = np.zeros(len(x))
    for _ in range(80): i0 = int(g.uniform(.3, 2.9) * R); f = foot(g); st[i0:i0 + len(f)] += f[:len(st) - i0] * g.uniform(.2, 1)
    x = layer((0, x), (0, norm(st, .07)), (0, drop(200, 75, .1, .5, .35) * .13)); x = glue(x, 2., -18, 3, 3., 1., -4, bite=6); return cut(canyon(x, .3, .8), 3.5, .003, .8)
def horde_close(g, k):
    # "RAH! rah-RAAH!": right there, over the wall. Eight you could count
    x = np.zeros(int(2.4 * R)); ts = [0, .10, .27, .41, .55, .72, .90, 1.05]
    for i, t in enumerate(ts): t = t + (g.uniform(-.03, .03) if i else 0); v = norm(bean(g, "raah" if i in (0, 2, 4, 6) else g.choice(["yelp", "laugh", "grunt"]), 1.25 if i == 0 else 1.)); v = v[int(.02 * R):] if i == 0 else v; v = far(v, 2 + 2.5 * i) if i else v * 1.2; j = int(t * R); v = v[:len(x) - j]; x[j:j + len(v)] += v
    st = np.zeros(len(x))
    for _ in range(46): i0 = int(g.uniform(0, 1.7) * R); f = foot(g); st[i0:i0 + len(f)] += f * g.uniform(.3, 1)
    x = layer((0, x), (0, norm(st, .09)), (0, drop(260, 95, .06, .35, .22) * .25)); x = glue(x, 2.2, -18, 3.5, 2.5, 1., -4, bite=5); return cut(canyon(x, .2, .6), 2.2, .002, .5)
def ringcrowd(g, d, plan, near, deep, feet, run=None):
    """A crowd on a loop: plan = {what: how many}. near and deep in metres. Feet in little gaits, each bean its own pace."""
    parts = []
    for say, n in plan.items():
        for i in range(n): v = norm(bean(g, say)); m = near + (deep - near) * g.random() ** .8; parts.append(((i + g.uniform(-.45, .45)) * d / n + g.random() * .3, far(v, m), g.uniform(.6, 1.1)))
    for i in range(feet):
        t = (i + g.random()) * d / feet; w = run or g.uniform(.34, .62); a = g.uniform(.15, .6); m = near + (deep - near) * g.random() ** .7
        for j in range(int(g.integers(5, 13))): parts.append((t + j * w * g.uniform(.93, 1.07), far(foot(g), m), a * g.uniform(.6, 1.1)))
    return wrap(int(d * R), parts)
def loops(name):
    g = rng(sum(map(ord, name)))
    if name == "horde_far":   # a fairground of the dead behind the hill: single moans, laughs, a howl, nobody together
        x = ringcrowd(g, 11., dict(moan=17, raah=8, babble=7, laugh=4, yelp=6, howl=4), 8, 60, 14); y = around(lambda v: glue(canyon(v, .3, 1.)[:len(v)], 1.2, -16, 1.7, 0, 1., -3, .25, 80, 6), x)
    elif name == "horde_loop":   # between them: grunts, muttering, chewing, a giggle behind you
        x = ringcrowd(g, 7.8, dict(grunt=15, moan=8, babble=8, laugh=3, yelp=3), 1.5, 18, 14) + .8 * ringcrowd(g, 7.8, dict(moan=12, raah=4), 25, 45, 0); y = around(lambda v: glue(inroom(v, "booth", .1)[:len(v)].mean(1), 1.3, -16, 1.7, 0, 1., -4, .25, 70, 6), x)
    else:   # stampede: feet, feet, feet, and panting
        x = ringcrowd(g, 7.8, dict(grunt=16, raah=6, yelp=4), 4, 24, 0) * .8 + 1.5 * ringcrowd(g, 7.8, {}, 1, 26, 46, .27) + 1.5 * ringcrowd(g, 7.8, {}, 12, 30, 40, .24); y = around(lambda v: glue(v, 1.5, -18, 2.2, 1, .5, -4, .12, 60, 6), x)
    return y

# ================================================================ the gate and the towers
def deep(d, f0, say, g, vol, L=95, breath=.3, wob=None, rough=.5, sub=.55, clash=1.06):
    """What lives behind the portal: two throats longer than a man, half a step apart, creaking more than singing, and somebody whispering along."""
    a = throat(d, f0, say, g, L, vol, .8, 22, rough, sub, .15, breath, .015, .04, .05, 2600, wob=wob); b = throat(d, [(t + .06, f * 2 * clash if i not in (0, len(f0) - 1) else f * 2) for i, (t, f) in enumerate(f0)], say, g, L * .52, vol, .7, 27, rough, sub * .8, .1, breath, .015, .04, .05, 3000, wob=wob); c = throat(d, [(t + .1, f * 4.02) for t, f in f0], say, g, 25, [(t, v ** 1.5) for t, v in vol], .5, 31, .4, .3, .2, breath * 3, .02, .06)
    return norm(a) + norm(b) * .85 + norm(c) * .32
def grind(g, d, vol):
    """Stone lips dragged open: stick and slip."""
    x = np.zeros(int(d * R) + R); t = 0.
    while t < d - .1: v = np.interp(t, *zip(*vol)); r = rock(g, g.uniform(110, 420), .08) * v * g.uniform(.4, 1); i = int(t * R); x[i:i + len(r)] += r; t += g.exponential(.028) + .012
    return x[:int(d * R)]
def dread(name, g, k=0):
    if name == "dread_open":   # "mmmmMMMOOOAAAAAHHHhhh": the hill opens its mouth
        d = 4.3; vol = [(0, 0), (.1, .4), (1.2, .6), (1.75, 1), (2.8, .95), (3.7, .5), (d, 0)]; x = deep(d, [(0, 27), (1.1, 36), (1.75, 66), (2.3, 78), (3.1, 58), (d, 29)], [(0, "mm"), (.6, "mm"), (1.3, "oo"), (1.9, "RA"), (2.7, "aa"), (3.4, "oh"), (d, "oo")], g, vol); x = layer((0, x), (0, norm(grind(g, 2.1, [(0, .5), (1.4, 1), (2.1, .1)]), .1)), (0, drop(150, 55, .15, .7, .5) * .25), (1.7, drop(170, 52, .2, 1., .8) * .5)); return cut(canyon(glue(x, 2., -20, 3, 0, 2.5, -2, .15), .5, 1.1), 5.3, .003, 1.)
    if name == "dread_close":   # "AAAOOOoooomp - glup": and swallows
        d = 1.55; x = deep(d, [(0, 66), (.2, 84), (.8, 54), (d, 28)], [(0, "aa"), (.3, "RA"), (.8, "oh"), (1.2, "oo"), (1.45, "mm"), (d, "mm")], g, [(0, 0), (.03, .9), (.2, 1), (.9, .8), (1.42, .5), (d, 0)]); gl = throat(.42, [(0, 95), (.12, 62), (.2, 120), (.42, 190)], [(0, "oo"), (.1, "mm"), (.2, "oo"), (.42, "mm")], g, 40, [(0, 0), (.02, 1), (.1, .3), (.2, 1), (.42, 0)], .4, 20, .2, .2, 0, .2); x = layer((0, x), (0, drop(180, 60, .1, .5, .4) * .4), (1.5, norm(blow(g, 55, .8, .5, .8), .26)), (1.52, norm(gl, .15))); return cut(canyon(glue(x, 2.1, -20, 3.5, 0, 2.5, -2), .4, .9), 3.1, .002, .8)
    if name == "dread_wake":   # "hhhhIIIK! ... grrrooOOH?": it breathes in, it has seen you
        a = throat(.95, [(0, 52), (.6, 96), (.95, 150)], [(0, "oo"), (.5, "ae"), (.95, "ee")], g, 60, [(0, 0), (.1, .3), (.88, 1), (.93, 1), (.95, 0)], .4, 26, .6, .6, .3, .9, .02, .04, .1); b = throat(.95, [(0, 210), (.6, 400), (.95, 640)], [(0, "oo"), (.5, "ae"), (.95, "ee")], g, 22, [(0, 0), (.1, .15), (.88, 1), (.93, 1), (.95, 0)], .4, 33, .6, .4, .4, .9, .02, .04, .1)
        d = 1.7; c = deep(d, [(0, 46), (.3, 40), (.9, 48), (1.35, 74), (d, 92)], [(0, "mm"), (.35, "er"), (.9, "oo"), (1.3, "oh"), (d, "oo")], g, [(0, 0), (.04, .9), (.8, .8), (1.3, 1), (d, 0)], rough=.75); x = layer((0, norm(a, .15) + norm(b, .12)), (1.2, c), (1.2, drop(170, 58, .12, .6, .4) * .5)); return cut(canyon(glue(x, 2., -20, 3, 0, 2.5, -2), .4, .9), 3.7, .02, .8)
    # dread_groan "mrrrOOOAAAoorrrm": the stomach of a mountain turns over
    d = [2.7, 2.5, 2.9, 2.6][k % 4]; p = [1, 1.09, .92, 1.03][k % 4]; f = [[(0, 34), (.5, 48), (1.1, 88), (1.7, 62), (d, 30)], [(0, 82), (.5, 58), (1.2, 40), (1.8, 70), (d, 34)], [(0, 30), (.8, 40), (1.5, 92), (1.9, 84), (d, 36)], [(0, 42), (.7, 84), (1.0, 46), (1.6, 78), (d, 32)]][k % 4]
    x = deep(d, [(t, q * p) for t, q in f], [(0, "mm"), (.5, "oo"), (1.2, ["aa", "er", "RA", "ae"][k % 4]), (1.8, "oh"), (d, "mm")], g, [(0, 0), (.06, .6), (.6, .8), (1.2, 1), (1.9, .8), (d, 0)], wob=([(0, 5), (d, 3.4)], [(0, .1), (1.4, .15), (2, .6), (d, .6)])); x = layer((0, x), (0, drop(140, 52, .12, .5, .35) * .15), (.2, norm(grind(g, 1.8, [(0, .3), (.8, 1), (1.8, .1)]), .05))); return cut(canyon(glue(x, 1.9, -20, 3, 0, 2.5, -2, .15), .45, 1.), 3.9, .003, .9)
def dread_loop():
    # "hhhhoooo ... hhhaaaaa": it sleeps with its mouth open. Two breaths, not alike, on a ring
    g = rng(4711); D = 7.8; parts = []
    for t, i, o, p in ((.0, 1.5, 2.2, 1.), (4.05, 1.35, 2.0, .94)):
        a = throat(i, [(0, 44 * p), (i, 78 * p)], [(0, "oo"), (i * .7, "er"), (i, "oo")], g, 85, [(0, 0), (i * .75, .8), (i, 0)], .45, 19, .7, .6, .2, .2, .03, .05); b = throat(o, [(0, 72 * p), (.4, 60 * p), (o, 30 * p)], [(0, "oo"), (.35, "aa"), (o * .6, "oh"), (o, "oo")], g, 85, [(0, 0), (.3, 1), (o * .6, .6), (o, 0)], .6, 21, .75, .65, .15, .1, .02, .05); c = throat(o, [(0, 218 * p), (.4, 182 * p), (o, 91 * p)], [(0, "oo"), (.35, "aa"), (o * .6, "oh"), (o, "oo")], g, 42, [(0, 0), (.3, 1), (o * .6, .5), (o, 0)], .6, 21, .75, .5, .15, .12, .02, .05)
        parts += [(t, norm(a), .6), (t + i + .12, norm(b), 1.), (t + i + .14, norm(c), .6)]
    for _ in range(9): parts.append((g.uniform(0, D), far(norm(bean(g, "babble")), 30), .35))
    parts.append((0, norm(throat(D + .6, [(0, 41), (2, 38), (5, 43), (D + .6, 41)], [(0, "oo"), (4, "er"), (D + .6, "oo")], g, 95, [(0, 0), (.6, 1), (D, 1), (D + .6, 0)], .7, 17, .6, .7, .1, .1, .02, .04)), .35)); return around(lambda v: glue(canyon(v, .5, 1.)[:len(v)], 1.6, -20, 2.2, 0, 3., -2, .25), wrap(int(D * R), parts))
def rib_open(g, k):
    # "KRRRAK! tok-tok-tok-tok-tok SHLOOORP ... ba-DUM ba-DUM": the ribs go like a xylophone, then the heart lies bare
    x = [(0, norm(blow(g, 80, .8, .4, 1.4), .42)), (.0, bone(g, 293.7, .2) * 1.6), (.018, bone(g, 415, .12) * 1.3)]
    for i, (t, f) in enumerate(((.16, 349.2), (.27, 392), (.37, 440), (.46, 523.3), (.54, 587.3), (.61, 698.5), (.67, 784), (.72, 880))): b = bone(g, f, .11); x += [(t + g.uniform(-.008, .008), b / np.abs(b).max() * .62), (t, norm(bp(white(.12, g), 500, 3000, 1) * perc(.12, .001, .05), .09)), (t, drop(f, f * .35, .02, .12, .07) * .3)]
    s = throat(.95, [(0, 90), (.5, 150), (.95, 70)], [(0, "mm"), (.3, "oo"), (.55, "ae"), (.8, "oo"), (.95, "mm")], g, 45, [(0, 0), (.3, .6), (.6, 1), (.95, 0)], .4, 30, .8, .6, .3, 1.6, .02, .05, .6); x += [(.68, norm(s, .16)), (.68, norm(squelch(g, 1., ((0, 260), (.55, 1700), (1., 300)), 5.), .13)), (1.55, norm(blow(g, 75, .4, .2, .6), .14))]
    for t in (1.95, 2.6): x += [(t, drop(150, 62, .05, .3, .2) * .4), (t + .17, drop(190, 70, .06, .4, .28) * .55), (t + .17, rock(g, 180, .07) * .5)]
    return cut(canyon(glue(layer(*x), 2.3, -18, 3.5, 1., 1., -3), .24, .7), 3.5, .001, .4)

# ================================================================ arrivals: animals, not words
# The first set of roars sang vowels ("oo-RA-aa") and the warning was a diving horn. The user found it weird. So: one jaw that opens once and
# stays open, a pitch that barely moves, and most of the sound is torn breath that flutters, as with a lion or a bear.
def beast(d, f, g, L, top=1900., growl=27., rag=.26, air=.3, bright=.12):
    """d seconds, f = (start, height, end) of the pitch in Hz, L = length of the neck in cm, top = where the breath gets dark."""
    f0 = [(0, f[0]), (.22, f[1] * .88), (d * .36, f[1]), (d * .62, f[1] * .84), (d, f[2])]; jaw = [(0, "uh"), (.14, "aa"), (d * .74, "aa"), (d, "uh")]
    v = [(0, 0), (.05, .55), (.17, 1), (d * .55, .95), (d * .8, .55), (d, 0)]; ro = [(0, .85), (d * .3, .55), (d * .7, .65), (d, .92)]; ch = [(0, rag), (d * .3, rag * .7), (d * .7, rag), (d, .55)]
    a = throat(d, f0, jaw, g, L, v, .8, growl, ro, .45, ch, .12, .009, .03, .0, lipf=1700); b = throat(d, [(t + .012, 1.49 * q) for t, q in f0], jaw, g, L * .72, v, .8, growl * 1.37, ro, .4, ch, .14, .011, .03, .0, lipf=2000)
    n = int(d * R); t = T(d)[:n]; ph = np.cumsum(growl * (1 + wander(d, 7, g, .3)[:n])) / R; fl = .25 + .75 * (.5 + .5 * np.cos(2 * np.pi * ph)) ** 1.5
    w = pink(d, g)[:n]; br = bp(w, 160, top, 1) * fl + bright * bp(white(d, g)[:n], top, top * 2.4, 1) * fl ** 2 * .35; br = br * cv(v, d)[:n]
    return norm(a)[:n] + .6 * norm(b)[:n] + air * norm(br)
def arrive(x, g, low, d, thump=58, room=.34, size=.9, drive=2.1):
    x = tube(x * 1.5, 1.8); x = layer((0, x), (.10, drop(thump * 3, thump, .18, .9, .6) * .4)); x = glue(x, drive, -20, 3.2, low, 0, -6, bite=1.5); x = lp(x, 3800, 1); return cut(canyon(x, room, size), d, .004, .8)
def roar_new(kind):
    def f(g, k):
        p = [1, .93][k % 2]; q = lambda a, b, c: (a * p, b * p, c * p)
        if kind == "hulk": return arrive(beast(1.75, q(52, 88, 46), g, 46, 1700, 27), g, 5, 2.9)
        if kind == "burrower": return arrive(layer((0, beast(1.85, q(40, 64, 34), g, 56, 1000, 22, .34)), (.1, norm(rubble(g, 1.4, 34, 150, 700, 2.0), .06))), g, 6, 3.0, 48)
        if kind == "broodmother": return arrive(beast(1.7, q(92, 150, 74), g, 31, 2600, 38, .4, .6, .4), g, 4, 2.8, 66)
        if kind == "dreadnought": x = beast(1.9, q(58, 96, 50), g, 60, 1100, 25, .22); h = modal(x * .02, [118, 207, 333, 490, 715], [.2, .16, .13, .11, .08], [1, .9, .7, .5, .3], len(x) / R); return arrive(x + .35 * norm(h)[:len(x)], g, 5, 3.0, 50)
        if kind == "juggler": return arrive(beast(1.55, q(104, 172, 84), g, 28, 1900, 34, .3, .3), g, 4, 2.7, 70)
        return arrive(beast(1.7, q(70, 112, 58), g, 37, 1500, 29, .26), g, 5, 2.8)
    return f
def colossus_new(g, k):
    p = [1, .95, 1.05][k % 3]; x = beast(3.5, (33 * p, 57 * p, 27 * p), g, 74, 900, 19, .26, .3); y = beast(3.3, (66 * p, 118 * p, 52 * p), g, 44, 1300, 26, .26); return arrive(layer((0, x), (.09, y * .55)), g, 6, 5.0, 40, .38, 1.15)
def warn_new(g, k):
    """One blow on the biggest drum there is, and low brass that swells out of it and dies away. Once."""
    from instruments.winds import trombone, tuba
    x = layer((0, norm(blow(g, 44, 1.6, 1.0, .5), .34))); t = np.arange(int(2.2 * R)) / R; sw = np.interp(t, [0, .12, .5, 1.2, 2.2], [0, .75, 1, .7, 0])
    for n, a in ((26, 1.), (33, .8), (38, .7), (39, .28)): y = mono((tuba if n < 36 else trombone)(n, 2.0, .9, g, "")); y = pad(y, len(t)); x = layer((0, x), (.03, norm(y, .12) * a * sw))
    return cut(canyon(glue(lp(x, 2600, 1), 1.9, -20, 3, 3, 0, -5), .3, 1.), 3.6, .002, 1.0)

# ================================================================ desk
JOBS = {"colossus_roar": (colossus_roar, 3), "miniboss_roar_hulk": (lambda g, k: miniboss_roar(g, k * 3), 2), "miniboss_roar_broodmother": (lambda g, k: miniboss_roar(g, k * 3 + 1), 2), "miniboss_roar_dreadnought": (lambda g, k: miniboss_roar(g, k * 3 + 2), 2), "miniboss_roar_burrower": (roar_digger, 2), "miniboss_roar_poker": (roar_poker, 2), "miniboss_roar_juggler": (roar_juggler, 2), "colossus_hurt": (colossus_hurt, 5), "boss_die": (boss_die, 1), "miniboss_die": (miniboss_die, 3), "colossus_step": (colossus_step, 5), "horde_howl": (horde_howl, 6), "horde_roar": (horde_roar, 3), "horde_close": (horde_close, 3), "rib_open": (rib_open, 1),
    "dread_open": (lambda g, k: dread("dread_open", g, k), 1), "dread_close": (lambda g, k: dread("dread_close", g, k), 1), "dread_wake": (lambda g, k: dread("dread_wake", g, k), 1), "dread_groan": (lambda g, k: dread("dread_groan", g, k), 4)}
LOOPS = {"horde_far": lambda: loops("horde_far"), "horde_loop": lambda: loops("horde_loop"), "stampede_loop": lambda: loops("stampede_loop"), "dread_loop": dread_loop}
JOBS.update({"miniboss_roar_" + q: (roar_new(q), 2) for q in ("hulk", "burrower", "broodmother", "dreadnought", "juggler", "poker")}); JOBS.update({"colossus_roar": (colossus_new, 3), "miniboss_warn": (warn_new, 1)})
def main(want=""):
    for n, (f, k) in JOBS.items():
        if want in n: takes(n, f, k); print(n, k, flush=True)
    for n, f in LOOPS.items():
        if want in n: save(n, f()); print(n, flush=True)

# ================================================================ the table: what a zoologist would write down
def track(x, lo, hi, win=.08, hop=.05):
    """(time, pitch, how clear) by autocorrelation."""
    y = lp(x, 2500, 2)[::4]; r = R // 4; n = int(win * r) * 2; o = []; w = np.hanning(n)
    for i in range(0, max(1, len(y) - n), int(hop * r)):
        s = (y[i:i + n] - y[i:i + n].mean()) * w; F = np.fft.rfft(s, 2 * n); a = np.fft.irfft(np.abs(F) ** 2)[:n]; W = np.fft.irfft(np.abs(np.fft.rfft(w, 2 * n)) ** 2)[:n]; a = a / (a[0] + 1e-12) * W[0] / np.maximum(W, W[0] * .05); i0, i1 = int(r / hi), min(int(r / lo), int(n * .6)); s = a[i0:i1]; j = [q for q in range(1, len(s) - 1) if s[q] > s[q - 1] and s[q] >= s[q + 1] and s[q] > .87 * s.max()]; j = (j[0] if j else int(np.argmax(s))) + i0; o.append((round((i + n / 2) / r, 2), r / j, float(a[j])))
    return o
def roughness(x, lo=20, hi=120):
    """The strongest flutter of the envelope between lo and hi Hz, and its depth in percent."""
    e = lp(np.abs(hp(x, 250, 2)), 200, 2)[::60]; r = R // 60; e = e - lp(e, 12 * R / r, 1); p = np.abs(np.fft.rfft(e * np.hanning(len(e)), 8 * len(e))) ** 2; f = np.fft.rfftfreq(8 * len(e), 1 / r); m = (f > lo) & (f < hi); m0 = lp(np.abs(hp(x, 250, 2)), 200, 2).mean(); from_ = uniform_filter1d(p, 40); i = np.nonzero(m)[0][np.argmax(from_[m])]; return round(float(f[i])), round(100 * float(np.sqrt(2 * p[m].sum() / (p.sum() + 1e-20) * (e ** 2).mean()) / (m0 + 1e-12)))
def lpc(x, at, top=2400, order=12, win=.12):
    """Formants measured in the finished sound around a moment."""
    k = int(R / 2 / top); y = resample_poly(x[max(0, int((at - win / 2) * R)):int((at + win / 2) * R)], 1, k); y = np.diff(y) * np.hanning(len(y) - 1); a = np.correlate(y, y, "full")[len(y) - 1:len(y) + order]; from scipy.linalg import solve_toeplitz; c = solve_toeplitz(a[:-1] + np.r_[a[0] * 1e-4, np.zeros(order - 1)], a[1:]); z = np.roots(np.r_[1, -c]); z = z[z.imag > 0]; f = np.angle(z) * R / k / 2 / np.pi; b = -np.log(np.abs(z)) * R / k / np.pi; return sorted(int(q) for q, w in zip(f, b) if w < 260 and q > 60)
def report():
    """Reads the finished files. Pitch of the common period, roughness, formants with the mouth open and nearly shut."""
    for n, lo, hi, op, cl, note in (("colossus_roar_1", 34, 170, 1.2, .4, "lion/tiger 40-200, red deer 60-170"), ("colossus_hurt_1", 45, 200, .2, .95, ""), ("miniboss_roar_1", 50, 210, .6, 1.4, "tiger 80-250"), ("miniboss_roar_2", 60, 1500, .6, 1.4, "sow, human scream 400-2000"), ("miniboss_roar_3", 45, 480, .7, 1.45, "elephant trumpet 300-600"), ("boss_die", 34, 200, .5, 2.2, ""), ("miniboss_die_1", 40, 230, .4, 1.9, ""), ("horde_howl_1", 150, 700, .3, 1.2, "wolf 150-780"), ("horde_howl_4", 150, 700, .3, 1.2, "wolf 150-780"), ("dread_open", 24, 100, 2.0, .8, ""), ("dread_groan_1", 24, 110, 1.3, .4, "")):
        x = mono(load(os.path.join(OUT, "sfx", n + ".wav"))); tr = track(x, lo, hi, .1 if lo < 60 else .06, .1); print("%-16s rough %d Hz %d%%  formants open %s  shut %s  %s\n   pitch " % (n, *roughness(x), lpc(x, op)[:4], lpc(x, cl)[:4], note) + " ".join("%.1f:%d%s" % (t, f, "" if c > .45 else "?") for t, f, c in tr[::2] if t < len(x) / R - .7))
if __name__ == "__main__": report() if "--report" in sys.argv else main(*sys.argv[1:2])
