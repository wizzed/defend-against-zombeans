"""The zombeans and their bosses: every voice, foot and burp of the horde.   python tools/sound/make/creatures.py [filter]

A throat is a tube of 3.6 mm slices (Kelly-Lochbaum waveguide at 96 kHz) with a nose beside it; its length in cm is the size of the bean (a man has 17).
Vocal folds push flow pulses into it (opening, abrupt closing, soft return) with jitter, shimmer and breath. Above them sit the false folds: they swing
once for every 2 or 3 pulses and choke voice and breath, which is what a growl is. (The tube goes back to survive-against-zombean/tools/audio/sfx/creatures.py.)
On top of it sits a mouth that can speak: speak(g, "b.05 i.5 n.3 z.2", ...) is "beeeanz". Muscles are slow, big ones slower, so sounds run into each other."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
from scipy.ndimage import gaussian_filter1d
F2 = 2 * R; HOP = 96   # the muscles move once a millisecond

# ---------------------------------------------------------------- the throat
X = np.linspace(0, 1, 11)   # folds to lips, areas in cm2
SHAPE = {"a": [.4, .6, .5, .6, .8, 1.5, 3, 4.5, 5.5, 4.5, 4.5], "i": [.5, 3, 4, 4.3, 4, 2.5, 1, .3, .2, .5, 1.6], "u": [.5, 2, 3.5, 4.5, 3.5, 2.5, .5, .3, 1.5, 3, .35],
    "o": [.4, .7, .8, .9, .9, 1.5, 3.5, 5.5, 5, 2.5, .7], "e": [.5, 2, 2.5, 3, 2.8, 2, 1.3, .9, 1, 1.8, 2.5], "A": [.5, 1.2, 1.4, 1.5, 1.8, 2, 2.4, 2.8, 3.5, 4.2, 5],
    "@": [.5, 1.5, 1.8, 2, 2.2, 2.3, 2.4, 2.5, 2.7, 2.8, 2.3], "r": [.5, 1.5, 1.1, 1.2, 2.5, 3, 1.6, .45, 1.5, 3, .9], "n": [.5, 2.5, 3, 3, 3, 3, 2.5, 2, .5, .01, 1.5],
    "s": [.5, 2.5, 3, 3.2, 3, 2.4, 1.7, 1, .5, .13, 1.2], "g": [.5, 2, 3, 3.4, 2.4, .6, .004, .8, 2.2, 3, 2.4]}
# sound: shape, lips, nose, voice, breath, hiss at the narrowest place, seconds
PH = {**{v: (v, 1.0, .04, 1.0, 1.0, 0, .25) for v in "aiuoeA@"}, "O": ("a", 1.45, 0, 1.1, 1.0, 0, .3), "r": ("r", .8, .03, .85, 1, 0, .09), "w": ("u", .35, 0, .8, 1, 0, .07), "y": ("i", .8, 0, .85, 1, 0, .06),
    "m": ("@", 0, 1, .75, .6, 0, .12), "n": ("n", 1, 1, .75, .6, 0, .12), "b": ("@", 0, 0, .45, .3, 0, .06), "p": ("@", 0, 0, 0, .3, 0, .07), "d": ("n", 1, .02, .45, .3, 0, .06), "t": ("n", 1, 0, 0, .3, 0, .06),
    "g": ("g", 1, 0, .4, .3, 0, .06), "k": ("g", 1, 0, 0, .3, 0, .07), "s": ("s", .9, 0, .0, 1, 1.0, .14), "z": ("s", .9, 0, .6, 1, .5, .14), "f": ("e", .13, 0, 0, 1, .5, .1), "h": (None, 1, .1, .12, 4.0, 0, .07), "-": (None, .7, .1, 0, .5, 0, .06)}
BURST = {"b": .7, "p": 1.7, "d": .5, "t": 1.4, "g": .5, "k": 1.4}
NOSE = np.interp(np.linspace(0, 1, 60), [0, .15, .4, .7, 1], [.1, 1.6, 2.6, 1.8, .5])
@njit(cache=True)
def _throat(n, hop, f0, pr, oq, ta, br, jit, shim, sub, growl, fric, fi, K, rL, rR, rN, KN, ns, noise, rp, fs):
    N = K.shape[1] - 1; M = len(KN); Rw = np.zeros(N); L = np.zeros(N); jR = np.zeros(N + 1); jL = np.zeros(N + 1); nR = np.zeros(M); nL = np.zeros(M); qR = np.zeros(M + 1); qL = np.zeros(M + 1)
    out = np.zeros(n); ph = 0.0; c = 0; am = 1.0; per = 1.0; gp = 0.0; every = 2.0; lpf = 0.0; lpn = 0.0; nz = 0.0; fz = 0.0
    for i in range(n):
        h = i // hop; u = (i % hop) / hop; F = f0[h] * (1 - u) + f0[h + 1] * u; P = pr[h] * (1 - u) + pr[h + 1] * u
        ph += F / fs * per
        if ph >= 1:
            ph -= 1; c += 1; per = max(.5, 1 + jit[h] * rp[2 * c % len(rp)]); am = 1 + shim[h] * rp[(2 * c + 1) % len(rp)]
            if c % 2: am *= 1 - sub[h]; per *= 1 + .12 * sub[h]
        # the false folds: one swing for 2 pulses, sometimes 3, never quite in step
        gp += F / fs / every * (1 + .10 * rp[(c // 2) % len(rp)])
        if gp >= 1: gp -= 1; every = 3.0 if rp[(7 * c) % len(rp)] > 1.0 else 2.0
        gate = 1 - growl[h] * (.5 + .5 * np.cos(2 * np.pi * gp)) ** 1.3
        Te = oq[h]; Tp = .67 * Te; Tn = Te - Tp; E = np.pi / 2 / Tn
        if ph < Tp: s = .5 * np.pi / Tp * np.sin(np.pi * ph / Tp); U = .5 - .5 * np.cos(np.pi * ph / Tp)
        elif ph < Te: s = -E * np.sin(np.pi / 2 * (ph - Tp) / Tn); U = np.cos(np.pi / 2 * (ph - Tp) / Tn)
        else: s = -E * np.exp(-(ph - Te) / (ta[h] * F)); U = 0.0
        nz += .45 * (noise[i] - nz)
        src = (P * (.12 * s * am + br[h] * nz * (.15 + U) * 1.5) + (br[h] * .04 * nz if P < .2 else 0.0)) * gate
        jR[0] = L[0] * .86 + src
        lpf += .5 * (Rw[N - 1] - lpf); jL[N] = -.93 * lpf
        for j in range(1, N):
            k = K[h, j] * (1 - u) + K[h + 1, j] * u; w = k * (Rw[j - 1] + L[j]); jR[j] = Rw[j - 1] - w; jL[j] = L[j] + w
        a = Rw[ns - 1]; b = L[ns]; e = nL[0]
        q = rL[h] * (1 - u) + rL[h + 1] * u; jL[ns] = q * a + (1 + q) * (e + b)
        q = rR[h] * (1 - u) + rR[h + 1] * u; jR[ns] = q * b + (1 + q) * (a + e)
        q = rN[h] * (1 - u) + rN[h + 1] * u; qR[0] = q * e + (1 + q) * (b + a)
        lpn += .5 * (nR[M - 1] - lpn); qL[M] = -.9 * lpn
        for j in range(1, M): w = KN[j] * (nR[j - 1] + nL[j]); qR[j] = nR[j - 1] - w; qL[j] = nL[j] + w
        fz += .5 * (noise[n - 1 - i] - fz); z = fric[h] * fz; jR[fi[h]] += z; jL[fi[h]] += z
        for j in range(N): Rw[j] = jR[j] * .9988; L[j] = jL[j + 1] * .9988
        for j in range(M): nR[j] = qR[j] * .9975; nL[j] = qL[j + 1] * .9975
        out[i] = Rw[N - 1] - jL[N] + .8 * (nR[M - 1] - qL[M])   # what flows out; the source is already the derivative
    return out
def _c(v, k, d, soft=6):
    """A number, or points (0..1 of the whole, value), as a muscle curve with a value every ms."""
    if isinstance(v, np.ndarray): return v
    if not isinstance(v, (list, tuple)): return np.full(k, float(v))
    t, y = zip(*v); y = np.interp(np.arange(k) / 1000, np.asarray(t) * d, y); return gaussian_filter1d(y, soft, mode="nearest") if soft else y
def speak(g, say, tune, size=13.0, slow=None, press=None, oq=.56, ta=.2, breath=.16, jit=.018, shim=.09, sub=0.0, growl=0.0, drift=.035, bright=5200, wide=1.0, flap=None, hum=0.0, tempo=1.0):
    """say: sounds with seconds behind them, "b i.5 n.3". tune: Hz, or points (0..1, Hz). All other numbers may be points (0..1, value) too.
    slow: laziness of the tongue in ms; ta: ms the folds take to shut (big is dark); sub: every other pulse weak; growl: false folds; wide: how far the mouth opens;
    flap: (rate, depth) lips that flutter in the wind, both may be points; hum: lets the nose hum along. Peak is 1."""
    toks = [(p[0], float(p[1:] or PH[p[0]][6]) * tempo * g.uniform(.93, 1.07)) for p in say.split()]; d = sum(t for _, t in toks); n = 2 * len(T(d)); k = n // HOP + 3; N = max(10, int(round(size / .365))); x = np.linspace(0, 1, N); slow = slow or 12 + size * 1.1
    A = np.zeros((k, 11)); lips = np.zeros(k); nose = np.zeros(k); pr = np.zeros(k); br = np.zeros(k); fr = np.zeros(k); t = 0.0; shapes = [PH[p][0] for p, _ in toks]; bursts = []
    for i, (p, s) in enumerate(toks):
        a, b = int(t * 1000), (int((t + s) * 1000) if i < len(toks) - 1 else k); sh = shapes[i] or next((q for q in shapes[i + 1:] + shapes[:i][::-1] if q), "@"); A[a:b] = np.log(SHAPE[sh]); _, lips[a:b], nose[a:b], pr[a:b], br[a:b], fr[a:b], _ = PH[p]; t += s
        if p in BURST: bursts.append((int(t * 1000), BURST[p]))
    A = np.stack([np.interp(x, X, r) for r in np.eye(11)], 1) @ gaussian_filter1d(A, slow, axis=0, mode="nearest").T; A = np.exp(A.T); lips = gaussian_filter1d(lips, 5, mode="nearest") * _c(wide, k, d); nose = gaussian_filter1d(nose, slow * .7, mode="nearest"); pr = gaussian_filter1d(pr, 9, mode="nearest"); br = gaussian_filter1d(br, 8, mode="nearest"); fr = gaussian_filter1d(fr, 7, mode="nearest") * .55
    for a, v in bursts: q = np.arange(k) - a; fr += v * .5 * np.exp(-np.maximum(q, 0) / 7) * (q >= -1)
    if flap: r, dep = _c(flap[0], k, d), _c(flap[1], k, d); w = np.sin(2 * np.pi * np.cumsum(r * (1 + pad(wander(k / 1000 + .01, 9, g, .2)[::48], k))) / 1000); lips = lips * (1 - dep * np.clip(.5 + .9 * w, 0, 1)); pr = pr * (1 - .5 * dep * np.clip(.5 + .9 * w, 0, 1))
    m = np.clip((x - .9) / .06, 0, 1) if N > 20 else (x > .88) * 1.0; A = np.maximum(1e-3, A * (1 - m + m * np.clip(lips, 0, 1.7)[:, None] ** 2)); K = np.zeros((k, N + 1)); K[:, 1:N] = (A[:, :-1] - A[:, 1:]) / (A[:, :-1] + A[:, 1:])
    ns = max(3, int(N * .42)); An = np.maximum(1e-4, np.maximum(nose, _c(hum, k, d)) * 1.3); M = max(6, int(N * .64)); no = np.interp(np.linspace(0, 1, M), np.linspace(0, 1, 60), NOSE); KN = np.zeros(M); KN[1:] = (no[:-1] - no[1:]) / (no[:-1] + no[1:]); s = A[:, ns - 1] + A[:, ns] + An
    i0 = N // 2; fi = np.minimum(N - 1, i0 + np.argmin(A[:, i0:], 1) + 1)
    f = np.exp(_c([(0, np.log(tune))] if not isinstance(tune, list) else [(a, np.log(b)) for a, b in tune], k, d, 9)) * (1 + pad(wander(k / 1000 + .01, 6, g, drift)[::48], k) + pad(wander(k / 1000 + .01, 21, g, drift * .4)[::48], k))
    pr = pr * _c(press if press is not None else [(0, .2), (min(.2, .035 / d), 1), (.55, .92), (max(.6, 1 - .16 / d), .7), (1, 0)], k, d, 5); edge = np.minimum(1, (np.arange(k)[::-1] - 3).clip(0) / 25)
    y = _throat(n, HOP, f, np.maximum(0, pr) * edge, np.clip(_c(oq, k, d), .25, .9), np.maximum(.03, _c(ta, k, d)) / 1000, _c(breath, k, d) * br, _c(jit, k, d), _c(shim, k, d), _c(sub, k, d), _c(growl, k, d), np.maximum(0, fr * edge), fi, K, (2 * A[:, ns - 1] - s) / s, (2 * A[:, ns] - s) / s, (2 * An - s) / s, KN, ns, g.standard_normal(n), np.clip(g.standard_normal(4096), -2.2, 2.2), float(F2))
    y = lp(lp(resample_poly(y, 1, 2), bright, 2), bright * 1.6, 1)   # soft wet walls swallow the highs
    y = hp(y, 28 if size > 24 else 45 if size > 18 else 85, 2); return norm(y)
def formants(shape, size=17.0):
    """Peaks of the tube alone (whispered), for checking the vowels."""
    from scipy.signal import welch
    y = speak(rng(1), shape + "1.2", 60, size, press=1.0, breath=8, oq=.9, ta=2, drift=0, shim=0, bright=9000); f, p = welch(y[4800:-4800], R, nperseg=1024, nfft=8192); p = gaussian_filter1d(np.log(p), 5); return [int(f[i]) for i in range(1, len(p) - 1) if p[i] > p[i - 1] and p[i] > p[i + 1] and 150 < f[i] < 4500]

# ---------------------------------------------------------------- flesh, tin, earth, valley
def norm(x): return x / (np.abs(x).max() + 1e-9)
def chest(x, f, q=2.5, mix=.5): """A body that hums along."""; return x + mix * 2 * svf(x, f, q, "band")
def var(g, p, t=.03, v=.05): """The same gesture, never twice alike."""; s = g.uniform(-v, v); return [(float(np.clip(a + g.uniform(-t, t) * (0 < a < 1), 0, 1)), b * (1 + s + g.uniform(-v, v) * .6)) for a, b in p]
def bubble(f, g, rise=None):
    """One bubble rings at the pitch of its size, climbs as it nears the surface, dies by its own damping."""
    q = 11 + 5 * g.random(); dur = min(.14, 2.2 * q / f); t = T(dur); r = g.uniform(2, 9) if rise is None else rise; w = np.cumsum(f * (1 + r * t)) / R; return np.sin(2 * np.pi * w) * np.exp(-np.pi * f / q * t) * np.minimum(1, t / .0012) * np.minimum(1, (dur - t) / .003)
def glug(d, n, lo, hi, g, when=None):
    y = np.zeros(int(d * R) + 9000)
    for u in np.sort(g.random(n)): b = bubble(np.exp(g.uniform(np.log(lo), np.log(hi))), g); i = int((when(u) if when else u) * d * R); y[i:i + len(b)] += b * g.uniform(.15, 1) ** 1.5
    return fade(y[:len(T(d))], .0005, .006)
def smack(g, f=900):
    """Lips or tongue let go: a small wet cavity opens."""
    d = .045; t = T(d); x = pad(mallet(.8, 1.0, g), len(t)) + .02 * pink(d, g) * np.exp(-t / .008); return fade(norm(svf(x, f * (1 + 1.1 * (1 - np.exp(-t / .009))), 5, "band") + .4 * svf(x, f * 2.3, 4, "band")), .0003, .01)
def chomp(g, f=620):
    """Teeth that are beans: two hard little husks meet, the jaw answers below."""
    d = .11; return norm(modal(mallet(1.3, .5, g), f * np.array([.36, 1, 1.63, 2.5, 3.3]) * g.uniform(.95, 1.05, 5), [.07, .045, .03, .018, .012], [1.1, 1, .7, .35, .2], d))
def slap(d, g, f=(1700, 320), lumps=60):
    """Dough on something: noise whose colour falls, broken into sticky lumps."""
    t = T(d); l = lp(np.abs(dust(d, lumps * 8, g)), 90, 1); return norm(svf(pink(d, g) * (.35 + l / (l.max() + 1e-9)), f[1] + (f[0] - f[1]) * np.exp(-t / d * 6), 1.2) * np.exp(-t / d * 5) * np.minimum(1, t / .0015))
def thud(d, f, g, hard=.3):
    """A soft heavy thing on dry earth: the ground gives, a few dull modes, grit."""
    y = norm(modal(mallet(np.clip(520 / f, 3, 12), hard, g), f * np.array([1, 1.62, 2.3, 3.4, 4.7]) * g.uniform(.95, 1.05, 5), np.array([.2, .14, .1, .07, .05]) * (80 / f) ** .4, [1, .7, .5, .32, .2], d)); return y + .35 * norm(bp(pink(d, g), 260, 1500, 1) * perc(d, .002, .09))
@njit(cache=True)
def _lid(s, grav, e, R):
    """A loose thing lying on something that shakes: when they meet, and how hard."""
    y = 0.0; v = 0.0; hit = np.zeros(len(s)); ps = 0.0
    for i in range(len(s)):
        sv = (s[i] - ps) * R; ps = s[i]; v -= grav / R; y += v / R
        if y <= s[i]:
            if v < sv: dv = sv - v; v = sv + e * dv; hit[i] = dv if dv > .02 else 0.0
            y = s[i]
    return hit
POT = np.array([1, 1.74, 2.62, 3.71, 4.55, 6.1, 7.4])
def pot(g, f=430, d=.4, v=1.0, dull=1.0): """A tin pot is struck."""; return norm(modal(mallet(1.0 / v, .4, g), f * POT * g.uniform(.985, 1.015, 7), np.array([.30, .27, .22, .17, .12, .08, .05]) * dull, [.6, 1, .9, .65, .4, .2, .1], d))
def in_pot(v, g, f=236, lid=.3):
    """The voice stands in a tin pot: the air column closed at the top answers at odd multiples, the walls ring, the rim rattles on the shoulders."""
    v = pad(v, len(v) + int(.18 * R)); dl = int(R / (4 * f)); b = np.zeros(dl * 2 + 1); a = np.zeros(dl * 2 + 1); b[0] = 1; a[0] = 1; a[-2:] = [.36, .36]; air = lfilter([1.0], a, v)
    wall = norm(modal(v, f * POT * 1.7 * g.uniform(.98, 1.02, 7), [.1, .12, .1, .08, .06, .04, .03], [.8, 1, .8, .5, .3, .15, .1], len(v) / R)); h = _lid(lp(v, 240) * 8e-4, 45.0, .4, float(R)); r = modal(np.convolve(h, mallet(.6))[:len(v)], np.array([940, 1480, 2210, 3050]) * g.uniform(.96, 1.04), [.07, .06, .045, .03], [1, .9, .5, .25], len(v) / R); r = np.tanh(r / (3.5 * np.sqrt((r ** 2).mean()) + 1e-9))
    return norm(norm(air) * .75 + wall * .4 + r * lid)
def beanfall(d, n, g, late=1.8, lo=600, hi=2100):
    """Dry beans raining on boards and earth, each hops once or twice."""
    y = np.zeros(int(d * R) + 24000)
    for u in g.random(n) ** late:
        f = np.exp(g.uniform(np.log(lo), np.log(hi))); at = u * d * .8; v = g.uniform(.2, 1); gap = g.uniform(.05, .12)
        for _ in range(g.integers(1, 5)):
            b = norm(modal(mallet(g.uniform(.5, 1.1), .3, g), f * np.array([1, 1.71, 2.9, .37]), [.02, .014, .009, .035], [1, .5, .2, .6], .06)); i = int(at * R)
            if i + len(b) < len(y): y[i:i + len(b)] += b * v
            at += gap; gap *= .58; v *= .5
    return y[:len(T(d))]
_v = {}
def valley(kind="near"):
    """What the canyon does to a loud sound: walls at 25 to 180 m throw it back, each echo wider and darker, with a dark tail under them."""
    if kind not in _v:
        g = rng(77); far = kind == "far"; n = int((2.6 if far else 1.7) * R); t = np.arange(n) / R; y = lp(g.standard_normal(n), 900 if far else 1300, 1) * 10 ** (-3 * t / (2.4 if far else 1.5)) * np.clip((t - .03) / .15, 0, 1) * .010
        for at, w, a, f in ((.15, .012, 1, 2200), (.26, .02, .8, 1700), (.41, .03, .62, 1300), (.66, .05, .45, 950), (1.04, .08, .3, 700)): m = int(w * 6 * R); e = lp(g.standard_normal(m), f, 2) * np.hanning(m); e *= a / np.sqrt((e ** 2).sum()); i = int(at * R); m = min(m, n - i); y[i:i + m] += e[:m]
        _v[kind] = y / np.sqrt((y ** 2).sum())
    return _v[kind]
def out_there(x, mix, kind="near"): return layer((0, x), (0, fftconvolve(x, valley(kind)), mix))
def roomy(x, name="porch", mix=.15): return mono(inroom(x, name, mix))
def end(x, d=None, a=.002, b=.08, top=6500, clear=0.0):
    """Shut the door: length, no highs that sting, no clicks. clear (dB) takes boom away and lifts the band where words live."""
    x = hp(lp(eq(mono(x), "peak", 3300, -3.5, .7), top, 1), 24, 1); x = eq(eq(x, "low", 190, -clear), "peak", 1250, clear, .55) if clear else x; return fade(pad(x, d * R) if d else x, a, b)
def tight(x, thr=-14, ratio=3.0): return comp(norm(x), thr, ratio, .006, .11)

# ---------------------------------------------------------------- five kinds of groan
# say, tune, body and character of each take: one row is one bean
SHAMBLER = [("b i.42 n.5", [(0, 100), (.25, 122), (.6, 128), (1, 84)], dict(size=15)),                                                    # beeean
    ("u.3 @.35 o.35", [(0, 96), (.3, 118), (1, 76)], dict(size=16, sub=[(0, .1), (1, .6)])),                                             # uuuh
    ("b r.1 e.32 i.2 n.22 z.18", [(0, 104), (.3, 136), (.7, 112), (1, 88)], dict(size=14.5)),                                             # braaains
    ("m.45 @.2 r.25", [(0, 112), (.4, 104), (.75, 122), (1, 90)], dict(size=15.5, growl=[(0, 0), (.7, .3), (1, .5)])),                   # mmm-uhr
    ("h.1 o.35 -.09 h.06 o.45", [(0, 118), (.35, 98), (.5, 128), (1, 82)], dict(size=15, breath=.35)),                                    # ho... hooo
    ("m.12 o.2 r.18 b.07 i.35 n.35", [(0, 92), (.2, 108), (.5, 100), (.65, 126), (1, 86)], dict(size=15.5)),                              # more beean
    ("a.18 o.2 a.25 @.3 -.05 @.12", [(0, 84), (.35, 142), (.6, 126), (.85, 92), (1, 104)], dict(size=16.5, breath=[(0, .1), (.4, .34), (1, .25)])),   # a yawn that forgets itself
    ("d.05 @.16 -.06 d.05 @.18 w.06 e.35", [(0, 122), (.25, 106), (.5, 118), (.8, 100), (1, 92)], dict(size=14)),                        # duh, duweh
    ("n.2 y.08 a.22 r.3 m.3", [(0, 98), (.4, 116), (1, 80)], dict(size=15, sub=[(0, .3), (1, .5)], growl=.25)),                          # nyarm
    ("b i.28 n.1 -.1 b i.2 n.12 z.16", [(0, 112), (.25, 124), (.45, 102), (.65, 134), (1, 94)], dict(size=14))]                           # bean. beans.
def groan_shambler(g, k):
    s, f, b = SHAMBLER[k]; v = speak(g, s, var(g, f), **{**dict(breath=.24, slow=36, ta=.24, oq=.62, jit=.022, shim=.12, hum=.12), **b}); d = len(v) / R; ps = [(0, chest(v, 210, 2, .25))]
    if k in (0, 4, 7, 9): ps.append((max(0, d - .1), smack(g, g.uniform(600, 800)), .12))
    if k in (3, 6, 8): ps.append((0, glug(d, 5, 500, 1300, g), .07))
    return end(roomy(layer(*ps), "porch", .12), min(1.66, d + .2), .004, .1, 5200, 4.0)
RUNNER = [("h.03 A.1 -.05 h.03 A.1 -.05 e.2", [(0, 250), (.35, 280), (.7, 390), (1, 300)], dict(size=9)),                                 # heh heh HEH
    ("y.04 i.12 a.22", [(0, 330), (.35, 420), (1, 240)], dict(size=9.6)),                                                                # yeeah
    ("b i.13 n.05 b i.12 n.06 b i.14 n.08", [(0, 290), (.33, 330), (.66, 380), (1, 330)], dict(size=8.8, slow=13, growl=.62, sub=.3)),                       # beanbeanbean
    ("r.1 A.26 @.12", [(0, 220), (.4, 340), (1, 210)], dict(size=9.6, growl=.75)),                                                        # rraah
    ("n.05 y.04 A.12 -.04 n.05 y.04 A.17", [(0, 300), (.4, 260), (.6, 370), (1, 280)], dict(size=8.2, hum=.5)),                          # nyah-nyah
    ("i.3 a.2", [(0, 260), (.5, 520), (.62, 300), (1, 230)], dict(size=8.8, sub=[(0, .1), (.5, 0), (.65, .5), (1, .5)])),                # a voice that breaks
    ("g.04 i.1 m.04 i.1 -.05 g.04 i.1 m.04 i.16", [(0, 310), (.3, 340), (.55, 330), (.8, 410), (1, 330)], dict(size=8.6, slow=13, growl=.62, sub=.3)),       # gimme gimme
    ("h.05 r.12 k.05 a.24", [(0, 230), (.4, 260), (.55, 360), (1, 220)], dict(size=10, growl=.6, breath=.36)),                             # hrrk-ah
    ("w.05 o.08 w.05 o.08 w.05 u.22", [(0, 270), (.3, 330), (.5, 300), (.8, 450), (1, 370)], dict(size=8.8, growl=.7, sub=.35, wide=1.25)),                            # wo-wo-wuu
    ("a.09 -.03 a.09 -.03 a.09 -.03 A.17", [(0, 340), (.3, 310), (.6, 350), (1, 260)], dict(size=9.2, growl=.4))]                         # yap
def groan_runner(g, k):
    s, f, b = RUNNER[k]; v = speak(g, s, var(g, f, .02), **{**dict(breath=.34, ta=.11, oq=.48, jit=.03, shim=.2, growl=.38, sub=.12, drift=.05, press=[(0, .5), (.03, 1), (.8, 1), (1, 0)], bright=5600), **b}); d = len(v) / R
    v = eq(v, "high", 2100, -7.0) if k in (1, 7, 9) else v   # wide open small mouths sit right where it hurts
    return end(roomy(layer((0, tube(v * .8, 1.6)), (0, glug(d, 4, 900, 2400, g), .05)), "booth", .16), min(1.0, d + .13), .002, .06, 4000, 2.5)
BLOATER = [("b.07 o.3 u.2 @.4", [(0, 66), (.3, 86), (1, 52)], dict(size=19)), ("u.25 r.2 b.09 @.3 -.1 @.1", [(0, 74), (.35, 64), (.6, 92), (1, 60)], dict(size=18)),
    ("b i.4 n.45", [(0, 70), (.3, 88), (1, 58)], dict(size=18)), ("h.08 o.25 h.07 o.22 h.07 o.35", [(0, 88), (.35, 80), (1, 62)], dict(size=20)),    # beeean; ho ho hoo
    ("m.5 u.3 m.2", [(0, 68), (.5, 82), (1, 56)], dict(size=19)), ("f.07 u.35 d.06 @.35", [(0, 78), (.4, 92), (1, 56)], dict(size=18)),               # mmmum; food
    ("O.5 @.2 p.08 -.15", [(0, 60), (.3, 78), (.75, 58), (1, 54)], dict(size=20, growl=.95, jit=.09)), ("g.05 u.1 g.05 u.1 g.05 u.12 o.4", [(0, 84), (.4, 72), (.7, 86), (1, 56)], dict(size=18.5))]   # a burp; gluglug
def groan_bloater(g, k):
    s, f, b = BLOATER[k]; v = speak(g, s, var(g, f), **{**dict(breath=.26, slow=42, ta=.2, oq=.55, jit=.035, shim=.16, sub=.25, growl=.5, drift=.05, hum=.1), **b}); d = len(v) / R
    # the belly is a bag of soup: big slow bubbles press on the breath, so the voice gurgles with them
    n = int(16 * d); slosh = glug(d, n, 110, 330, g); small = glug(d, int(20 * d), 350, 1000, g); e = lp(np.abs(slosh), 22, 1); e = e / (e.max() + 1e-9); v = v * (1 - .55 * e)
    env = np.sqrt(lp(v ** 2, 9, 1).clip(0)); env = .35 + .65 * env / (env.max() + 1e-9); x = tube(layer((0, chest(v, 128, 2.2, .4), .8), (0, norm(slosh) * env, .42), (0, norm(small) * env, .13)), 1.4)
    if k == 6: x = layer((0, x), (d - .16, smack(g, 480), .35), (d - .1, glug(.12, 5, 300, 900, g), .15))
    return end(roomy(x, "booth", .16), min(1.78, d + .17), .003, .1, 4800, 4.0)
HEAVY = [("h.05 r.22 o.4", [(0, 82), (.4, 104), (1, 70)], dict(size=17, growl=.6)), ("b i.32 n.35", [(0, 88), (.4, 108), (1, 78)], dict(size=16)), ("O.25 -.06 h.05 o.35", [(0, 104), (.35, 86), (.55, 112), (1, 74)], dict(size=17)),
    ("m.28 r.2 @.3", [(0, 78), (.5, 92), (1, 66)], dict(size=18, sub=.4)), ("n.1 o.18 -.08 n.09 o.35", [(0, 96), (.35, 82), (.6, 110), (1, 72)], dict(size=16.5)), ("w.06 a.16 w.06 o.4", [(0, 80), (.25, 116), (.6, 94), (1, 68)], dict(size=17.5, growl=.5)),
    ("b r.09 e.24 n.12 z.14", [(0, 92), (.45, 116), (1, 80)], dict(size=16)), ("a.1 -.05 u.12 -.06 r.15 o.25", [(0, 100), (.4, 84), (.7, 106), (1, 70)], dict(size=17, growl=.55))]
def groan_heavy(g, k):
    s, f, b = HEAVY[k]; v = speak(g, s, var(g, f), **{**dict(breath=.2, slow=34, ta=.13, oq=.52, jit=.03, shim=.14, growl=.4, sub=.15), **b}); x = in_pot(v, g, g.uniform(215, 262), .22); d = len(x) / R
    for a in g.uniform(0, d * .7, 2): x = layer((0, x), (a, pot(g, g.uniform(330, 420), .3, .6, .5), g.uniform(.05, .12)))   # the pot knocks on the shoulders
    return end(roomy(x, "booth", .13), min(1.38, d + .1), .003, .08, 5200)
APEX = [("h.05 r.2 O.7 o.4", [(0, 44), (.25, 66), (.55, 74), (1, 38)], dict(size=27)), ("b.08 i.6 a.15 n.5", [(0, 46), (.3, 68), (.6, 62), (1, 40)], dict(size=25)), ("r.35 a.5 r.35 @.2", [(0, 54), (.35, 50), (.6, 78), (1, 42)], dict(size=26, growl=.95)),
    ("m.4 O.65 u.4", [(0, 40), (.35, 52), (.6, 72), (1, 36)], dict(size=29)), ("O.35 -.1 h.1 O.75", [(0, 72), (.3, 52), (.5, 80), (1, 42)], dict(size=27)), ("b.07 r.15 e.45 i.2 n.3 z.25", [(0, 50), (.35, 76), (.7, 58), (1, 42)], dict(size=25))]
def groan_apex(g, k):
    s, f, b = APEX[k]; q = dict(breath=.24, slow=48, ta=.1, oq=.46, jit=.035, shim=.17, growl=[(0, .5), (.5, .85), (1, .8)], sub=[(0, .2), (1, .5)], drift=.045); q.update(b); st = g.bit_generator.state; v = speak(g, s, var(g, f, 0, .04), **q); g.bit_generator.state = st
    f2 = [(a, y * 1.98) for a, y in f]; v2 = speak(g, s, f2, **{**q, "size": b["size"] * .82, "growl": .9, "breath": .4, "oq": .5}); d = len(v) / R   # the false folds have a voice of their own, an octave up
    x = tube(layer((0, chest(chest(v, 92, 1.6, .5), 190, 1.8, .4), .7), (0, v2, .38), (0, norm(glug(d, int(9 * d), 130, 420, g)), .1)) * .8, 1.9); return end(out_there(roomy(tight(x), "porch", .12), .13), min(2.6, d + .5), .004, .22, 5000, 2.5)
ALERT = [("h.04 @.12 -.05 w.04 o.1 a.16", [(0, 150), (.4, 160), (.6, 250), (1, 330)], 12), ("u.1 -.03 O.2", [(0, 170), (.35, 180), (.55, 340), (1, 260)], 12.5), ("m.12 -.03 h.04 m.2", [(0, 180), (.4, 165), (.6, 230), (1, 350)], 12),    # huh? wuah!; uh-OH; hm? hmmm?
    ("b i.1 n.06 z.07 -.02 b i.12 n.12", [(0, 190), (.4, 230), (.6, 270), (1, 390)], 11), ("O.09 i.2 y.05", [(0, 200), (.25, 290), (1, 205)], 13), ("w.05 a.13 -.04 w.04 a.16", [(0, 170), (.35, 260), (.6, 200), (1, 300)], 12.5),               # beans? BEAN!; oi!; wa-wah
    ("h.09 A.3", [(0, 200), (.3, 400), (.7, 380), (1, 300)], 11), ("g.04 u.07 -.03 e.22", [(0, 160), (.35, 190), (.5, 300), (1, 360)], 12)]                                                                                               # a gasp; gu-eh?
def zombie_alert(g, k):
    s, f, z = ALERT[k]; v = speak(g, s, var(g, f, .02), z, breath=.24, slow=17, ta=.14, oq=.5, jit=.022, shim=.12, growl=.12, press=[(0, .7), (.05, 1), (.85, .9), (1, 0)]); return end(roomy(v, "booth", .15), min(.68, len(v) / R + .1), .002, .05, 5600, 3.0)
ATTACK = [("O.2 @.08", 230, 13, .6), ("n.02 o.1 m.1", 240, 12, .3), ("r.05 A.2", 200, 14, .8), ("y.02 a.1 m.1", 270, 11.5, .3), ("g.03 a.16 @.05", 190, 14, .7), ("b.02 A.2", 220, 12.5, .5), ("h.02 a.12 p.06", 250, 13, .5), ("m.05 a.1 n.08", 210, 13, .4)]   # rah, nom, yam, gah, bah, hap, man
def zombie_attack(g, k):
    s, f, z, gr = ATTACK[k]; v = speak(g, s, var(g, [(0, f * 1.25), (.15, f * 1.3), (1, f * .62)], 0, .06), z, breath=.28, slow=9, ta=.12, oq=.48, jit=.03, shim=.18, growl=gr, press=[(0, 1.6), (.12, 1.5), (.45, .8), (1, 0)])
    x = layer((0, thud(.16, g.uniform(135, 175), g, .6), .62), (.001, slap(.09, g, (1500, 500)), .5), (.004, v, .62), (.0 if k % 2 else .13, chomp(g, g.uniform(520, 760)), .42 if k % 2 else .3)); return end(roomy(x, "booth", .1), .37, .0004, .06, 5400)
def zombie_calm(g, k):
    """Asleep on their feet: sighs, a snore, lips that flutter, a happy hum, a word in a dream."""
    q = dict(slow=40, ta=.36, oq=.7, jit=.016, shim=.08, breath=.32, drift=.03, press=[(0, 0), (.12, .8), (.4, 1), (1, 0)])
    if k == 0: x = speak(g, "h.12 a.3 @.45", var(g, [(0, 150), (.3, 142), (1, 84)]), 14, **q)                                                                       # a sigh
    elif k == 1:   # a snore: the soft palate flaps in the breath, then a small whistle out
        a = .55; t = T(a); fl = np.cumsum(34 + wander(a, 6, g, 6)) / R; fl = np.clip(np.sin(2 * np.pi * fl), 0, 1) ** 2.2; n = pink(a, g) * fl * np.sin(np.pi * (t / a) ** .7); sn = norm(svf(n, 420, 3, "band") + .7 * svf(n, 980, 4, "band") + .25 * svf(n, 2100, 4, "band") + .8 * svf(n, 165, 3, "band")); w = speak(g, "h.1 u.42", [(0, 175), (1, 110)], 13, breath=1.6, ta=.5, oq=.8, press=[(0, 0), (.3, .5), (1, 0)]); x = layer((0, sn, .9), (.68, w, .4))
    elif k == 2: x = speak(g, "m.2 b i.3 n.45", var(g, [(0, 128), (.35, 150), (1, 98)]), 13, **q)                                                                    # mm, beeean
    elif k == 3: x = speak(g, "h.08 @.14 p.05 u.6", [(0, 130), (.3, 120), (1, 86)], 14, flap=([(0, 24), (.3, 24), (1, 15)], [(0, 0), (.28, 0), (.34, .95), (1, .9)]), **q)   # a horse's sigh
    elif k == 4: x = speak(g, "m.3 m.28 m.45", [(0, 147), (.24, 147), (.3, 175), (.52, 174), (.6, 147), (1, 145)], 12.5, hum=1.0, **{**q, "press": [(0, 0), (.08, .9), (.26, .55), (.32, 1), (.53, .55), (.6, .9), (1, 0)]})   # hums D F D
    elif k == 5: x = layer((0, speak(g, "n.14 y.05 a.12 m.1 -.06 n.06 y.05 a.14 m.28", var(g, [(0, 118), (.3, 138), (.6, 112), (1, 90)]), 13, **q)), (.42, smack(g, 700), .2), (.86, smack(g, 640), .16))      # dreams of dinner
    elif k == 6: x = speak(g, "h.2 A.16 o.3 @.35", [(0, 165), (.25, 210), (.55, 160), (1, 78)], 14.5, **{**q, "breath": .5})                                         # a yawn
    else: x = speak(g, "m.35 -.08 z.2 n.3", [(0, 104), (.4, 112), (1, 84)], 15, **{**q, "sub": .4})
    return end(roomy(x, "porch", .14), min(1.42, len(x) / R + .15), .008, .12, 3800, 1.5)

# ---------------------------------------------------------------- specialists
def leaper(g, k):
    """Crouches for 0.35 s (that is what the game does), strains like a wound spring, and off it goes."""
    c = .335; f = [235, 200, 270, 215][k]; up = [2.3, 2.6, 1.9, 2.4][k]; say = ["y.03 A.17 i.16", "w.04 @.18 u.14", "b A.18 o.14", "h.02 A.2 o.13"][k]; z = [8.6, 9.6, 8, 9][k]
    a = speak(g, ["n.32", "m.3 @.03", "n.12 g.05 n.16", "m.12 r.2"][k], [(0, f * .6), (.8, f * .95), (1, f * 1.1)], z, press=[(0, .7), (.5, .6), (.9, 1), (1, 0)], sub=.45, growl=.5, breath=.2, ta=.12, oq=.42, jit=.05, shim=.25)
    v = speak(g, say, [(0, f * up * .7), (.18, f * up), (.55, f * up * .93), (1, f * up * .66)], z, press=[(0, 1.2), (.1, 1), (.7, .8), (1, 0)], breath=.24, ta=.09, oq=.46, growl=.42, sub=[(0, .3), (.2, .05), (.8, .1), (1, .5)], jit=.03, shim=.14, slow=14)
    sp = T(c); coil = np.zeros(len(sp)); ph = np.cumsum(38 + 80 * (sp / c) ** 1.5) / R; hits = np.nonzero(np.diff(np.floor(ph)) > 0)[0]; coil[hits] = g.uniform(.4, 1, len(hits)); coil = norm(modal(np.convolve(coil, mallet(.8))[:len(sp)], [310, 720, 1150, 1720], [.05, .04, .03, .02], [1, .8, .6, .3], c)) * (.3 + .7 * sp / c)   # tendons creak tighter
    whoosh = svf(pink(.3, g), curve([(0, 500), (.07, 1500), (.3, 420)]), 1.3, "band") * curve([(0, 0), (.03, 1), (.3, 0)])
    return end(roomy(layer((0, a, .42), (0, coil, .16), (0, slap(.1, g, (900, 300)), .16), (c, thud(.16, 118, g, .5), .75), (c, slap(.08, g, (2200, 700)), .32), (c + .008, v, .85), (c, norm(whoosh), .3)), "booth", .14), .88, .001, .07, 5600, 1.5)
def spitter(g, k):
    """Hhhrrk-PTOO. The blob leaves with the call, so the clearing of the throat is short."""
    a = [.12, .15, .1, .135][k]; f = [105, 88, 128, 96][k]; h = speak(g, ["h.04 r.06 g.03", "h.05 r.09 g.02", "r.07 k.03", "h.05 o.05 g.035"][k], [(0, f), (1, f * 1.5)], [14, 16, 12, 15][k], press=[(0, .9), (1, 1)], breath=.9, growl=.95, sub=.6, jit=.1, shim=.35, slow=10, ta=.12)
    o = speak(g, ["p.02 u.2", "p.02 o.13 u.1", "p.02 a.05 u.1", "p.02 u.12 @.08"][k], [(0, f * 2.6), (.25, f * 2.1), (1, f * 1.3)], [14, 16, 12, 15][k], press=[(0, .5), (.1, 1), (1, 0)], breath=.8, growl=.3, shim=.2, slow=12)
    puff = svf(pink(.13, g), curve([(0, 1900), (.13, 500)]), 1.4, "band") * perc(.13, .001, .11); lips = smack(g, [430, 370, 520, 400][k]); thp = norm(modal(mallet(3, .2, g), np.array([1, 1.9]) * [185, 160, 215, 170][k], [.09, .05], [1, .5], .15))
    trail = glug(.34, 24, 380, 1500, g, lambda u: u ** 1.6) * np.linspace(1, .2, len(T(.34)))
    return end(roomy(layer((0, tube(h, 2.2), .55), (0, norm(glug(a, 7, 260, 800, g)), .22), (a, lips, .8), (a, thp, .8), (a, norm(puff), .62), (a + .004, o, .5), (a + .02, slap(.16, g, (2000, 500)), .3), (a + .03, norm(trail), .3)), "booth", .13), .72, .001, .07, 5600)
def spit_land(g, k):
    """A bucket of warm soup arrives: the flat slap, the crown of drops falling back, bubbles that give up."""
    d = .56; f = [112, 96, 130, 104][k]; drops = glug(.4, 34, 500, 2100, g, lambda u: u ** 1.5) * np.linspace(1, .15, len(T(.4)))
    x = layer((0, thud(.24, f, g, .5), .8), (0, slap(.26, g, (2400, 380), 80), .8), (.004, norm(svf(pad(mallet(2.4, .4, g), .2 * R), curve([(0, 260), (.05, 520), (.2, 620)]), 5, "band")), .42), (.035, norm(drops), .3), (.12, norm(glug(.38, 9, 170, 460, g)), .34), (.09, slap(.2, g, (1200, 300), 30), .22)); return end(roomy(tight(x, -10, 2.5), "booth", .12), d, .0004, .1, 5200)
def chicken(g, k):
    """A hen that is a bean. Bok, bok, ba-GAWK."""
    s, f, z = [("b.02 o.07 k.05 -.06 b.02 o.07 k.06", [(0, 330), (.15, 400), (.45, 300), (.65, 420), (1, 310)], 6.6), ("b.02 @.05 g.04 o.2 k.05", [(0, 340), (.25, 360), (.45, 640), (.75, 560), (1, 380)], 7.6), ("r.12 o.09 k.05", [(0, 290), (.6, 350), (1, 300)], 7)][k]
    return end(roomy(speak(g, s, var(g, f, .02), z, slow=8, breath=.2, ta=.12, oq=.45, jit=.025, shim=.14, growl=.25 if k < 2 else .8, sub=.15, press=[(0, .8), (.05, 1), (.9, 1), (1, 0)], bright=5600), "booth", .12), .5, .002, .05, 5600)

# ---------------------------------------------------------------- crowds
TALK = ["b i.4 n.4", "u.5 @.3", "m.6", "b r.1 e.35 i.15 n.2 z.12", "h.1 o.6", "r.3 @.4", "m.15 o.3 r.3", "a.3 @.35", "n.2 y.06 a.3 m.2", "o.35 u.45", "h.08 @.18 -.08 h.06 @.3", "b i.25 n.15 z.15", "@.2 m.3 @.25", "w.08 a.4 o.2", "s.12 u.3 p.06", "d.05 @.2 b.05 @.3"]
YELL = ["O.9 o.5", "u.3 O.9", "b i.9 n.3", "A.9 @.3", "r.2 O.9", "w.07 O.8 u.4", "b i.5 n.15 z.25", "h.08 e.9", "i.4 O.7", "o.9 u.3"]
def person(g, say=None, angry=0.0, up=1.0, long=1.0):
    """Anybody from the crowd: mostly shamblers, some runners, a few fat ones."""
    q = g.random(); z, f = (g.uniform(13, 17), g.uniform(85, 150)) if q < .6 else (g.uniform(8.5, 11), g.uniform(170, 290)) if q < .85 else (g.uniform(18, 24), g.uniform(55, 85)); f *= up; r = g.uniform(1.1, 1.45); a = g.uniform(.25, .5)
    return speak(g, say or TALK[g.integers(len(TALK))], [(0, f * .9), (a, f * r), (.75, f * (1 + r) / 2), (1, f * .74)], z, breath=g.uniform(.2, .5), slow=30, ta=g.uniform(.12, .3) * (1 - .4 * angry), oq=g.uniform(.45, .65), jit=.03, shim=.15, growl=float(np.clip(g.uniform(0, .4) + angry * .6, 0, .95)), sub=g.uniform(0, .4), drift=.045, tempo=long * g.uniform(.85, 1.25), press=[(0, 0), (.12, .8), (.45, 1), (.8, .7), (1, 0)])
def around(n, items):
    """Lay sounds on a ring of n samples: what runs over the end goes on at the start."""
    y = np.zeros(n)
    for at, x, a in items: i = int(at) % n; x = x[:n]; m = min(len(x), n - i); y[i:i + m] += x[:m] * a; y[:len(x) - m] += x[m:] * a
    return y
def ringing(fn, x): """Filters and rooms on a ring: go round twice, keep the second."""; n = len(x); return fn(np.concatenate([x, x]))[n:2 * n]
def even(n, k, g): """k moments spread fairly over the ring, none on a beat."""; return (np.arange(k) + g.uniform(-.9, .9, k)) * n / k
def other(x, r): """The same voice from a body r times as big."""; return np.interp(np.arange(0, len(x) - 1, 1 / r), np.arange(len(x)), x)
def slow_ring(n, g, k=(1, 2, 3, 5)): """A curve around 1 that closes on itself."""; t = np.arange(n) / n; y = sum(np.sin(2 * np.pi * (q * t + g.random())) / np.sqrt(q) for q in k); return 1 + y / np.abs(y).max()
def horde_loop(g, k):
    """14 s inside a sleepy mob: a dozen mutter at any time, feet drag, somebody smacks, somebody has the hiccups."""
    n = 14 * R; far = [(p, person(g), g.uniform(.25, .6)) for p in even(n, 96, g)]; near = [(p, person(g), g.uniform(.5, .85)) for p in even(n, 34, g)]
    a = ringing(lambda y: lp(y, 850, 1), around(n, far)); b = around(n, near); drag = []
    for p in even(n, 120, g): d = g.uniform(.12, .3); drag.append((p, bp(pink(d, g), 180, g.uniform(500, 1100), 1) * curve([(0, 0), (d * .3, 1), (d, 0)], d), g.uniform(.2, .8))); drag.append((p + .03 * R + d * R, thud(.14, g.uniform(90, 150), g, .2), g.uniform(.04, .16)))
    wet = [(p, smack(g, g.uniform(500, 1000)), g.uniform(.04, .12)) for p in even(n, 26, g)] + [(p, glug(.3, 6, 160, 600, g), g.uniform(.04, .14)) for p in even(n, 14, g)]
    x = a * .9 + b * .75 + around(n, drag) * .55 + around(n, wet); x = ringing(lambda y: lp(eq(mono(inroom(y, "porch", .22, False)), "peak", 3300, -3, .7), 4200, 1), x); return ringing(lambda y: comp(y, dbfs(x) - 14, 2.0, .02, .3), x)
def horde_far(g, k):
    """16 s of a stadium behind the hill. No wind, no noise bed: 640 throats, the air between, the canyon. Moods run through the crowd like waves."""
    n = 16 * R; bank = [person(g, YELL[i % len(YELL)], g.uniform(0, .5), 1.0, 1.5) for i in range(64)]; mood = slow_ring(n, g, (2, 3, 5, 7)); items = []
    for p in even(n, 640, g): v = bank[g.integers(64)]; items.append((p, other(v, g.uniform(.85, 1.25)), g.uniform(.1, .5) ** 1.3 * (.72 + .28 * mood[int(p) % n])))
    for p in even(n, 7, g): items.append((p, other(bank[g.integers(64)], g.uniform(.85, 1.1)), g.uniform(.38, .5)))   # now and then one stands out
    x = around(n, items); x = ringing(lambda y: lp(lp(y, 1100, 1), 1500, 1), x); w = ringing(lambda y: fftconvolve(y, valley("far"))[:len(y)], x); return x * .45 + w * .95
def horde_howl(g, k):
    """One throws its head back. A breath later the others cannot help it."""
    f0 = [147, 110, 175, 131, 220, 98][k]; z = [14, 17, 12, 15.5, 9.5, 20][k]; say = ["a.12 u.5 O.35 u.7", "u.45 o.5 u.65", "b i.25 u.6 o.3 u.4", "a.1 o.6 u.9", "y.04 i.2 u.7 o.35", "m.25 O.5 u.8"][k]; q = dict(breath=.28, slow=45, ta=.22, oq=.6, jit=.014, shim=.08, drift=.02, press=[(0, .25), (.08, .8), (.4, 1), (.8, .7), (1, 0)])
    vib = lambda f, up, d: [(u, f * float(np.interp(u, [0, .16, .3, .7, 1], [.72, up, up * 1.03, up * .98, .68])) * (1 + .022 * np.sin(2 * np.pi * 5.1 * u * d + f) * np.clip((u - .3) * 4, 0, 1))) for u in np.linspace(0, 1, 60)]
    lead = speak(g, say, vib(f0, 1.5, 1.65), z, growl=[(0, .5), (.2, .05), (.8, .1), (1, .5)], sub=[(0, .3), (.2, 0), (.85, 0), (1, .4)], **q); ps = [(0, lead, 1.0)]; t = .8
    for i in range(6): f = f0 * [1.0, .75, 1.2, .667, 1.335, .5][i] * g.uniform(.98, 1.02); v = speak(g, ["u.3 O.3 u.6", "o.4 u.7", "a.1 u.8 o.2"][i % 3], vib(f, g.uniform(1.35, 1.6), 1.2), float(np.clip(z * (f0 / f) ** .7, 8.5, 24)), growl=.1, **q); ps.append((t, lp(v, 1500 - 120 * i, 1), .5 * .86 ** i)); t += g.uniform(.1, .3)
    x = layer(*ps); return end(out_there(lp(x, 2600, 1), .5, "far"), 3.8, .006, .7, 3600)
def horde_roar(g, k):
    """The surge. Three hotheads shout, and in half a second the whole hill is one throat; under it they start to run."""
    n = 3.8; ps = []; first = [("r.12 O.8 o.3", 118, 17), ("b i.55 n.2 z.3", 190, 12), ("u.1 O.9", 82, 23)]
    for i, (s, f, z) in enumerate(first): f *= [1, 1.1, .92, 1.05][(k + i) % 4]; ps.append((i * .16, speak(g, s, [(0, f * .8), (.25, f * 1.6), (.7, f * 1.45), (1, f * .8)], z, growl=.75, breath=.3, ta=.09, oq=.45, jit=.035, shim=.18, wide=1.2, press=[(0, .8), (.1, 1), (.8, .9), (1, 0)]), .62))
    bank = [person(g, YELL[(i + k) % len(YELL)], .7, 1.25, 1.3) for i in range(48)]
    for i in range(170): v = other(bank[g.integers(48)], g.uniform(.82, 1.2)); at = .35 + 1.45 * g.beta(2.2, 2.4); r = g.random(); ps.append((at, lp(v, 900 + 2600 * r, 1), (.05 + .2 * r ** 2)))
    e = np.interp(T(n), [0, .5, 1.2, 2.0, n], [0, .35, 1, .8, 0]); st = np.zeros(len(T(n)) + R)
    for _ in range(230): t = .3 + 2.9 * g.beta(1.5, 1.6); s = STEPS(g)[g.integers(24)]; i = int(t * R); st[i:i + len(s)] += s * g.uniform(.2, 1)
    pots = [(.35 + 1.8 * g.random(), pot(g, g.uniform(300, 620), .4), g.uniform(.03, .09)) for _ in range(14)]
    x = layer(*ps, (0, norm(st[:len(e)] * e), .6), *pots); u = np.arange(len(x)) / R; x = tube(tight(x, -12, 2.2) * np.interp(u, [0, .35, 1.45, 2.3, 4], [.5, .5, 1.1, 1, .8]), 1.8); return end(out_there(x, .28, "far"), n, .004, .9, 4600)
_steps = []
def STEPS(g):
    """24 soft bean feet on dry earth: a doughy pat, the ground's dull answer, a crunch of crumbs."""
    if not _steps:
        h = rng(5)
        for i in range(24):
            f = np.exp(h.uniform(np.log(78), np.log(185))); d = .17; grit = lp(dust(d, h.uniform(300, 900) * np.exp(-T(d) / .03), h), 3200, 1); x = thud(d, f, h, .25) + .5 * slap(d, h, (h.uniform(600, 1300), 220), 40) + .35 * norm(modal(grit, [420, 760, 1240], [.012, .01, .008], [1, .8, .5], d)); _steps.append(fade(norm(x), .0006, .03))
    return _steps
def stampede_loop(g, k):
    """14 s of a mob running past: 150 beans, each with its own legs, limp, weight and pot. Nothing but single steps, about 4,000 of them."""
    n = 14 * R; steps = STEPS(g); items = []; pots = []
    for p in even(n, 150, g):
        big = g.random() < .16; rate = g.uniform(3.0, 4.0) if big else g.uniform(4.2, 7.2); stay = g.uniform(3.2, 6.5); m = g.uniform(.25, 1) ** 1.6; a, b = steps[g.integers(24)], steps[g.integers(24)]; r = g.uniform(1.25, 1.6) if big else g.uniform(.8, 1.15); a, b = other(a, r), other(b, r * g.uniform(.94, 1.06)); limp = g.uniform(-.07, .07); can = pot(g, g.uniform(420, 900), .13, 1, .35) if g.random() < .13 else None; t = 0.0; i = 0
        while t < stay:
            e = np.sin(np.pi * t / stay) ** 1.4; v = m * e * g.uniform(.55, 1) * (1.5 if big else 1); at = p + (t + (limp / rate if i % 2 else 0) + g.normal(0, .009)) * R; items.append((at, (b if i % 2 else a), v))
            if can is not None and g.random() < .75: pots.append((at + g.uniform(.01, .05) * R, can, .1 * v))
            t += g.uniform(.93, 1.07) / rate; i += 1
    huff = [(p, person(g, ["h.08 a.1", "h.07 @.1", "b i.12 n.1", "r.2", "h.06 o.1"][g.integers(5)]), g.uniform(.05, .16)) for p in even(n, 60, g)]; x = around(n, items); near = ringing(lambda y: hp(y, 45, 2), x); stampede_loop.count = len(items)
    y = near + around(n, pots) * 1.0 + around(n, huff) * 1.1; y = ringing(lambda q: layer((0, q), (0, fftconvolve(q, valley()), .28))[:len(q)], y); return ringing(lambda q: lp(comp(q, dbfs(y) - 12, 2.2, .004, .12), 3400, 1), y)

# ---------------------------------------------------------------- the gate and the mountain
def dread_groan(g, k):
    """The black gate stirs: beams that stick and slip under load, iron that takes the strain, and behind it something large says the word."""
    d = [3.4, 3.9, 3.6, 3.7][k]; t = T(d); r = np.interp(t, np.array([0, .2, .5, .75, 1]) * d, [[14, 34, 22, 46, 11], [22, 13, 38, 20, 9], [30, 44, 17, 29, 12], [11, 26, 52, 24, 14]][k]) * (1 + wander(d, 5, g, .25)); ph = np.cumsum(r) / R; hit = np.nonzero(np.diff(np.floor(ph)) > 0)[0]; x = np.zeros(len(t)); x[hit] = g.uniform(.35, 1, len(hit)) * (.4 + .6 * np.interp(hit / len(t), [0, .1, .6, 1], [0, 1, .8, 0]))
    x = np.convolve(x, mallet(2.2))[:len(t)]; f = np.array([96, 151, 212, 305, 418, 560, 790, 1130]) * [1, .9, 1.12, .96][k]; wood = norm(modal(x, f * g.uniform(.98, 1.02, 8), [.2, .17, .14, .11, .08, .06, .04, .03], [.8, 1, .9, .8, .6, .45, .3, .18], d)); iron = norm(modal(x, f * 2.37, np.array([.9, 1.1, .8, .6, .5, .4, .3, .2]), [.3, 1, .7, .5, .35, .2, .1, .05], d))
    b = [41, 36, 46, 39][k]; v = speak(g, ["b.1 i1.1 a.2 n.9", "m.4 O1.0 u.9", "o.9 r.4 O.7 u.5", "b.1 r.3 e.8 i.3 n.5 z.4"][k], [(0, b), (.35, b * 1.5), (.65, b * 1.3), (1, b * .8)], 38, slow=70, breath=.35, ta=.14, oq=.46, growl=.7, sub=.3, jit=.03, shim=.15, press=[(0, 0), (.2, .8), (.5, 1), (1, 0)])
    x = tube(layer((0, wood, .62), (0, iron, .13), (.35, chest(chest(v, 74, 1.5, .4), 175, 1.6, .7), .62)) * .9, 1.7); return end(out_there(lp(x, 2300, 1), .5, "far"), min(4.25, d + .5), .01, .8, 3400, 2.5)
def giant(g, say, tune, size=42, d2=1.0, crack=None, **k):
    """A mountain with a mouth: the great folds, the false ones an octave up in a smaller space, a body that answers at 60, 130 and 260 Hz, a gale through all of it, and gravel in the throat."""
    q = {**dict(slow=60, breath=.24, ta=.08, oq=.44, growl=.8, sub=.3, jit=.03, shim=.16, drift=.035, wide=1.15), **k}; st = g.bit_generator.state; v = speak(g, say, tune, size, **q); g.bit_generator.state = st
    h = crack or [(a, f * 2.0) for a, f in tune]; v2 = speak(g, say, h, size * .66, **{**q, "breath": .45, "growl": .92 if not crack else .5, "oq": .5, "ta": .12}); g.bit_generator.state = st; v3 = speak(g, say, [(a, f * 1.5) for a, f in tune], size * .8, **{**q, "breath": 2.2, "growl": .9, "shim": .3})
    x = layer((0, chest(chest(chest(v, 62, 1.4, .4), 130, 1.5, .55), 262, 1.6, .5), .62), (0, v2, .42 * d2), (0, v3, .28)); e = np.sqrt(lp(x ** 2, 12, 1).clip(0)); gravel = lp(np.abs(dust(len(x) / R, 260, g)), 500, 1); gravel = norm(modal(gravel[:len(x)], [170, 290, 460, 730], [.05, .04, .03, .02], [1, 1, .8, .5], len(x) / R)) * e / (e.max() + 1e-9)
    x = layer((0, norm(x)), (0, gravel, .22)); return tube(tight(eq(x, "low", 78, 9.0 if size > 32 else 4.0) , -15, 3) * 1.1, 2.2)
def colossus_roar(g, k):
    """Growls while it draws itself up, opens at 0.65 s where the animation throws its head forward, and the valley says it again."""
    say, f, cr = [("m.3 r.32 O1.5 o.6 u.5", [(0, 34), (.19, 46), (.28, 74), (.5, 70), (.75, 56), (1, 30)], None),
        ("m.25 b.38 i.9 a.3 n.6 z.45", [(0, 36), (.2, 40), (.3, 78), (.55, 72), (.75, 55), (1, 34)], None),                     # BEEEANS
        ("r.6 O.75 u.2 A1.0 o.55", [(0, 32), (.2, 44), (.3, 68), (.48, 60), (.55, 58), (.68, 84), (1, 32)], [(0, 64), (.2, 88), (.3, 136), (.48, 120), (.6, 128), (.63, 330), (.70, 345), (.725, 165), (1, 62)])][k]   # its voice breaks
    x = giant(g, say, var(g, f, 0, .03), [44, 41, 46][k], crack=cr, press=[(0, .45), (.16, .5), (.2, 1), (.6, 1), (.8, .8), (1, 0)], growl=[(0, .95), (.2, .7), (.6, .85), (1, .95)]); d = len(x) / R
    return end(out_there(roomy(x, "hall", .09), .30, "far"), min(5.15, d + 1.3), .003, 1.0, 4600)
def colossus_hurt(g, k):
    say, f = [("O.25 u.5 @.2", [(0, 120), (.12, 134), (.4, 92), (1, 46)]), ("@.18 f.12 -.08 o.4", [(0, 112), (.2, 82), (.55, 74), (1, 44)]), ("a.12 i.25 a.35", [(0, 104), (.2, 150), (.45, 122), (1, 48)]), ("n.05 O.35 -.07 h.05 u.35", [(0, 96), (.18, 128), (.5, 70), (.65, 88), (1, 50)])][k]   # OWW, oof... ooh, AIEH, ngOH hoo
    x = giant(g, say, var(g, f, 0, .04), 34, slow=26, growl=[(0, .35), (.4, .6), (1, .9)], press=[(0, 1.4), (.06, 1.3), (.5, .85), (1, 0)]); return end(out_there(roomy(layer((0, x), (0, thud(.3, 62, g, .4), .5), (0, slap(.12, g, (1500, 300)), .22)), "porch", .1), .26, "far"), 1.6, .001, .45, 4800)
def colossus_step(g, k):
    """The blow, the ground that sinks and swings back, stones, and a moment later every plate in the village."""
    d = 1.62; t = T(d); f = [37, 33, 41, 35][k]; sole = slap(.2, g, (900, 160), 30); push = pad(mallet(11, .15, g), len(t)); push2 = np.roll(push, int(.03 * R)) * .28   # heel, then the rest of the foot
    earth = norm(modal(push + push2, f * np.array([1, 1.7, 2.6]), [.55, .34, .22], [1, .7, .5], d)); near = norm(modal(push + push2, np.array([128, 171, 232, 318, 415]) * g.uniform(.94, 1.06, 5), [.2, .17, .13, .1, .07], [1, .9, .75, .5, .3], d)); hall = norm(bp(pink(d, g), 60, 380, 1) * perc(d, .006, .5))
    grit = dust(d, np.interp(t, [0, .01, .12, .5, d], [0, 900, 260, 40, 0]), g); grit = norm(modal(grit, [310, 520, 860, 1400], [.02, .016, .012, .008], [1, .9, .6, .3], d))
    shake = lp(earth, 60) * np.interp(t, [0, .05, .12, .9, d], [0, 0, 1, .4, 0]); cut = np.zeros(len(t))   # the ground wave arrives a little later and throws the crockery about
    for fs, t6, e, a in (((1180, 2060, 2870), .22, .5, 1), ((1620, 2350, 7900), .3, .42, .7), ((890, 1510, 2240), .12, .55, .9), ((2100, 7300, 9100), .35, .38, .4), ((640, 1090, 1730), .16, .5, .8)): h = _lid(shake * g.uniform(2.2, 4.5) * 1e-3, 9.8, e, float(R)); cut += a * norm(modal(np.convolve(h, mallet(.35))[:len(t)], np.array(fs) * g.uniform(.95, 1.05), [t6, t6 * .7, t6 * .5], [1, .6, .35], d))
    x = tube(tight(layer((0, earth, .55), (0, near, 1.0), (0, sole, .6), (0, hall, .5)), -12, 2.6) * 1.1, 2.0); return end(out_there(layer((0, x), (0, grit, .12), (.03, norm(cut)[:int((d - .03) * R)], .16)), .16, "near"), d, .0004, .4, 7500)

# ---------------------------------------------------------------- the lesser giants
def miniboss_roar(g, k):
    """Look at me: a bark at once (the picture shakes with the first sample), a huge breath in, and at 0.75 s, when it throws its head forward, the roar itself, which ends in its own name."""
    b = [88, 72, 100][k]; bark = giant(g, ["r.05 O.24", "h.03 A.25", "g.03 o.26"][k], [(0, b * 1.25), (.2, b * 1.45), (1, b * .8)], [27, 31, 24][k], slow=14, press=[(0, 1.3), (.5, 1), (1, 0)], growl=.6); t = T(.44); air = svf(pink(.44, g), 380 + 900 * (t / .44) ** 1.5, 2.2, "band") + .6 * svf(pink(.44, g), 1100 + 700 * t / .44, 3, "band"); air = norm(air * np.sin(np.pi * (t / .44) ** 1.6) * (1 + .5 * np.sin(2 * np.pi * np.cumsum(27 + 12 * t) / R)))
    say, f, cr = [("b.05 O.65 -.01 O.32 o.35", [(0, .8), (.12, 1.5), (.45, 1.42), (.6, 1.62), (1, .62)], None), ("m.04 O.5 i.3 a.45", [(0, .75), (.15, 1.35), (.45, 1.5), (.65, 1.7), (1, .6)], None), ("b.05 i.7 a.12 n.24 z.24", [(0, .9), (.12, 1.5), (.5, 1.6), (1, .7)], [(0, 1.8), (.12, 3), (.5, 3.2), (.53, 5.4), (.6, 5.5), (.63, 3.1), (1, 1.4)])][k]
    r = giant(g, say, [(a, b * y) for a, y in f], [27, 31, 24][k], crack=[(a, b * y) for a, y in cr] if cr else None, press=[(0, .9), (.06, 1.15), (.7, 1), (1, 0)], growl=[(0, .5), (.4, .85), (1, .95)])
    return end(out_there(roomy(layer((0, bark, .8), (0, thud(.25, 70, g), .4), (.3, air, .16), (.72, r, 1.0), (.72, thud(.3, 58, g), .35)), "porch", .1), .24, "far"), 2.47, .001, .5, 5200)
def topple(d, g): """Something tall goes over: air makes way, faster and faster."""; t = T(d); u = t / d; return norm(svf(pink(d, g), 160 + 900 * u ** 2, 1.4, "band") * u ** 1.7 * (1 + .25 * wander(d, 11, g)))
def miniboss_die(g, k):
    """Hit, staggers, says so, and goes over; at 2.7 s the game has its blast for the ground, here is the flesh for it."""
    b = [92, 78, 104][k]; a = giant(g, ["O.4 o.25", "A.35 @.3", "b i.4 n.2"][k], [(0, b * 1.5), (.15, b * 1.75), (.5, b * 1.3), (1, b * .85)], 27, slow=22, press=[(0, 1.3), (.3, 1), (1, 0)]); c = giant(g, ["u.12 -.06 o.22", "m.14 -.05 @.2", "n.1 o.12 -.04 o.14"][k], [(0, b * .8), (.4, b * .9), (1, b * 1.1)], 27, slow=22)
    f = giant(g, ["o.4 O.45 u.35", "O.5 i.3 u.35", "w.1 O.6 o.45"][k], [(0, b * 1.1), (.3, b * 1.7), (.6, b * 1.25), (1, b * .42)], 27, crack=[(0, b * 2.2), (.28, b * 3.4), (.31, b * 5.2), (.42, b * 4.6), (.45, b * 2.7), (1, b * .8)], press=[(0, .5), (.2, 1), (.85, .8), (1, 0)])
    hit = layer((0, thud(.4, 54, g, .4), 1), (0, slap(.3, g, (1700, 200), 60), .7), (.03, norm(glug(.3, 16, 170, 700, g)), .3)); x = layer((0, a, .9), (.0, slap(.12, g), .2), (.62, thud(.22, 72, g), .5), (.78, c, .5), (1.12, thud(.22, 64, g), .55), (1.34, f, .75), (1.7, topple(.95, g), .3), (2.66, hit, .85), (2.74, beanfall(.55, 26, g), .1)); return end(out_there(roomy(x, "porch", .1), .18, "far"), 2.86, .001, .13, 5200)
def boss_die(g, k):
    """0.0 disbelief. 0.5 to 1.4 three steps of a drunk mountain. 1.5 over it goes, singing. 2.7 the valley floor. Then the air leaves through the lips,
    pots and beans fall off, and what is left inside is one small bean, who says goodbye."""
    a = giant(g, "O.35 -.04 h.05 @.2 o.3", [(0, 100), (.12, 150), (.4, 112), (.6, 92), (1, 70)], 40, slow=26, press=[(0, 1.35), (.3, 1), (1, 0)])
    b = giant(g, "o.2 -.08 n.08 o.35", [(0, 62), (.35, 58), (.6, 78), (1, 56)], 40, slow=35); fall = giant(g, "u.15 O.55 A.2 o.25 u.2", [(0, 58), (.2, 104), (.5, 92), (1, 30)], 40, crack=[(0, 118), (.18, 210), (.3, 240), (.33, 430), (.55, 400), (.6, 210), (1, 56)], press=[(0, .5), (.12, 1), (.85, .85), (1, 0)])
    t = T(1.6); push = pad(mallet(12, .2, g), len(t)) + np.roll(pad(mallet(16, .2, g), len(t)), int(.07 * R)) * .7; quake = norm(modal(push, [31, 47, 68, 103], [.9, .6, .4, .3], [1, .8, .6, .5], 1.6)); mid = norm(modal(push, [124, 177, 246, 331, 452], [.3, .25, .2, .15, .1], [1, .9, .8, .5, .3], 1.6)); crash = tube(tight(layer((0, quake, .8), (0, mid, .8), (0, slap(.5, g, (2000, 170), 90), .75), (0, norm(bp(pink(1.6, g), 70, 700, 1) * perc(1.6, .004, .9)), .45), (.02, norm(glug(.9, 46, 140, 900, g, lambda u: u ** 1.6)), .3)), -14, 3), 2.4)
    leak = speak(g, "p.04 u1.35", [(0, 168), (.25, 210), (.6, 128), (1, 46)], 21, breath=.7, growl=.45, sub=.3, jit=.07, shim=.25, ta=.14, press=[(0, .7), (.1, 1), (.6, .75), (.8, .35), (.86, .6), (1, 0)], flap=([(0, 34), (.3, 40), (1, 9)], .97)); leak = layer((0, leak), (0, norm(glug(1.3, 22, 160, 620, g)), .16))
    bye = speak(g, "b.05 i.5 n.45", [(0, 262), (.2, 311), (.55, 294), (1, 208)], 9.5, breath=.4, ta=.22, oq=.6, jit=.025, shim=.1, hum=.15, press=[(0, .2), (.1, .9), (.5, .8), (.8, .5), (1, 0)]); ps = [(0, a, .62), (.5, thud(.35, 46, g), .5), (.95, thud(.35, 42, g), .55), (.92, b, .36), (1.38, thud(.35, 39, g), .6), (1.5, fade(fall[:int(1.13 * R)], .001, .12), .58), (1.75, fade(topple(.88, g), .001, .05), .25), (2.69, crash, 1.5), (3.06, thud(.4, 50, g), .55), (2.95, beanfall(2.9, 150, g, 1.7), .24), (3.72, leak, .75), (5.72, bye, .30)]
    at = 3.25; gap = .34   # a pot rolls off its head and settles
    for i in range(9): ps.append((at, pot(g, 372 * (1 + .012 * i), .45, .8 / (1 + .1 * i), 1), .34 * .84 ** i)); at += gap; gap *= .78
    for i, (t0, v) in enumerate(((6.86, .16), (7.02, .09), (7.12, .05), (7.18, .03))): ps.append((t0, chomp(g, 880), v))   # the last bean
    return end(out_there(roomy(layer(*ps), "hall", .05), .17, "far"), 7.7, .001, .35, 5400)

ALL = {"groan_shambler": 10, "groan_runner": 10, "groan_bloater": 8, "groan_heavy": 8, "groan_apex": 6, "zombie_alert": 8, "zombie_attack": 8, "zombie_calm": 8, "leaper": 4, "spitter": 4, "spit_land": 4, "chicken": 3, "horde_loop": 1, "horde_far": 1, "horde_howl": 6, "horde_roar": 4, "stampede_loop": 1, "dread_groan": 4, "colossus_hurt": 4, "colossus_roar": 3, "colossus_step": 4, "miniboss_roar": 3, "miniboss_die": 3, "boss_die": 1}
if __name__ == "__main__":
    import time
    for name, n in ALL.items():
        if len(sys.argv) > 1 and not any(a in name for a in sys.argv[1:]): continue
        t0 = time.time(); xs = takes(name, globals()[name], n); print("%-16s %2d takes  %s s  %.1f s work" % (name, len(xs), " ".join("%.2f" % (len(x) / R) for x in xs), time.time() - t0), flush=True)
