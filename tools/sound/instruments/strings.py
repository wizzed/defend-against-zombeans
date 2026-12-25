"""Strings, plucked and bowed, by digital waveguides. Every instrument: inst(midi, seconds, vel, g, k="") -> 48 kHz float array.

Plucked: ukulele nylon steel banjo baritone upright ebass pizz.   Bowed: fiddle cello section.
Helpers: chord (one real strum), rasg (flamenco roll), strums (a Player strums a written part, down on the beat, up between),
legato (a Player plays a line in which `~` really ties notes: one bow stroke, or hammer-ons and pull-offs on plucked strings).

Marks on plucked strings:  `.` stopped short, palm on the strings | `?` dead chuck, nearly no pitch | `!` dug in (ebass: pick)
                           `~` no pick noise, soft attack, rings on over the next note | `/` slides in from two semitones below
Marks on bowed strings:    `.` spiccato, the bow bounces off | `?` flautando, airy and thin | `!` bitten attack
                           `~` slides into the note from below, and the bow stays on the string at the end
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import numpy as np
from numba import njit
from scipy.signal import fftconvolve, resample_poly, lfilter, firwin
from dsp import R, T, hz, amp, rng, stereo, pad, lp, hp, bp, eq, fade, wander, tube, loud

# ---------------------------------------------------------------- the string
@njit(cache=True)
def _onepole(f0, t0, fh, th, sr):
    """Loss filter g(1-p)/(1-p/z) for one round trip: -60 dB after t0 s at f0 and after th s at fh. Returns g, p, phase delay at f0."""
    g0 = 10.0 ** (-3 / (f0 * t0)); gh = 10.0 ** (-3 / (f0 * min(th, t0 * .98))); w0 = 2 * np.pi * f0 / sr; wh = 2 * np.pi * max(fh, 1.7 * f0) / sr; r = gh / g0
    a = 0.0; b = .985
    for _ in range(40):
        p = (a + b) / 2; q = np.sqrt((1 - 2 * p * np.cos(w0) + p * p) / (1 - 2 * p * np.cos(wh) + p * p))
        if q > r: a = p
        else: b = p
    g = min(.99999, g0 * np.sqrt(1 - 2 * p * np.cos(w0) + p * p) / (1 - p)); return g, p, np.arctan2(p * np.sin(w0), 1 - p * np.cos(w0)) / w0

@njit(cache=True)
def _appd(a, w):
    """Phase delay in samples of the allpass (a + 1/z) / (1 + a/z)."""
    return (w + 2 * np.arctan2(-a * np.sin(w), 1 + a * np.cos(w))) / w

@njit(cache=True)
def _stiff(f0, B, M, sr):
    """Allpass coefficient so that partial k is stretched by sqrt(1 + B k^2), as in a stiff string."""
    k = max(3.0, min(12.0, .16 * sr / f0)); w0 = 2 * np.pi * f0 / sr; wk = w0 * k * np.sqrt((1 + B * k * k) / (1 + B)); want = sr / f0 * (1 - np.sqrt((1 + B) / (1 + B * k * k))) / M
    a = -.93; b = 0.0
    for _ in range(40):
        c = (a + b) / 2
        if _appd(c, w0) - _appd(c, wk) > want: a = c
        else: b = c
    return c

@njit(cache=True)
def _loop(exc, per, fix, n, g1, p1, g2, p2, rel, rk, ap, M, thr, bz):
    """One polarisation. exc goes in at the bridge, per is the period in samples (may move), fix the delay of the filters at the fundamental.
    From sample rel on, the finger comes down: losses move from (g1, p1) to (g2, p2). thr, bz: the string slaps on the fingerboard above thr."""
    size = 32
    while size < per.max() + 16: size *= 2
    mask = size - 1; buf = np.zeros(size); y = np.zeros(n); ax = np.zeros(M + 1); s = 0.0; lpz = 0.0; last = -1.0; c = np.zeros(6); i0 = 0; w = 0; q1 = p1 / (1 - p1)
    for i in range(n):
        if i >= rel: s += (1 - s) * rk
        g = g1 + (g2 - g1) * s; p = p1 + (p2 - p1) * s; D = max(3.01, per[i] - fix - (p / (1 - p) - q1))
        if D != last:
            i0 = int(D) - 2; x = D - i0; last = D
            for a in range(6):
                v = 1.0
                for b in range(6):
                    if a != b: v *= (x - b) / (a - b)
                c[a] = v
        v = 0.0
        for a in range(6): v += c[a] * buf[(w - i0 - a) & mask]
        for a in range(M): u = v - ap * ax[a]; v = ap * u + ax[a]; ax[a] = u
        lpz = g * (1 - p) * v + p * lpz; o = lpz + (exc[i] if i < len(exc) else 0.0)
        if o > thr: o = thr + (o - thr) * (1 - bz)
        buf[w] = o; w = (w + 1) & mask; y[i] = o
    return y

# ---------------------------------------------------------------- bodies: modal impulse responses, built once per process
_IR = {}
def _body(name, freqs, top, env, dense=(600, 7000, 45), q=(30, 22), direct=0.0, ln=.16, seed=1, bright=11000, keep=1.0):
    """freqs: the known low modes (Hz, Q, dB). Above dense[0] the modes get crowded; env (Hz, dB) shapes them. direct: what reaches the ear without the body.
    keep: how much of its hills and holes the body keeps against its own half-octave average (1 all). A good maker evens them out, so that no note honks or dies."""
    if name in _IR: return _IR[name]
    g = rng(seed); t = np.arange(int(ln * R)) / R; ef, ed = np.log(np.array([e[0] for e in env], float)), np.array([e[1] for e in env], float); x = np.zeros(len(t)); ms = [(f, Q, d) for f, Q, d in freqs]; f = dense[0]
    while f < min(top, dense[1]): ms.append((f, g.uniform(.7, 1.35) * np.interp(f, (dense[0], dense[1]), q), g.uniform(-4, 3) + np.interp(np.log(f), ef, ed))); f += dense[2] * (f / dense[0]) ** .75 * g.uniform(.5, 1.5)
    for i, (f, Q, d) in enumerate(ms): a = np.pi * f / Q; x += amp(d) * 2 * a / R * np.exp(-a * t) * np.sin(2 * np.pi * f * t) * (1 if i < 2 else g.choice([-1, 1]))
    x[0] += direct; x = x * np.minimum(1, (t[-1] - t) / .02); x = lp(x, bright, 2); _IR[name] = x if keep == 1 else _planed(x, keep); return _IR[name]
def _planed(x, keep):
    """Shaves the peaks of a body response and fills its holes with a minimum-phase filter; the broad colour stays."""
    N = 1 << 15; f = np.fft.rfftfreq(N, 1 / R); d = 20 * np.log10(np.abs(np.fft.rfft(x, N)) + 1e-9); lf = np.log2(np.maximum(f, 20)); u = np.arange(np.log2(35), np.log2(16000), 1 / 96); w = np.exp(-.5 * (np.arange(-120, 121) / 96 / .36) ** 2); q = np.interp(u, lf, d)
    m = np.convolve(q, w, "same") / np.convolve(np.ones(len(q)), w, "same"); e = np.clip((m - q) * (1 - keep), -12, 16) * np.clip((u - u[0]) * 3, 0, 1) * np.clip((u[-1] - u) * 2, 0, 1); c = np.interp(lf, u, e, 0, 0) * np.log(10) / 20
    h = np.fft.irfft(c, N); h[1:N // 2] *= 2; h[N // 2 + 1:] = 0; k = np.fft.irfft(np.exp(np.fft.rfft(h)), N)[:int(.12 * R)]; y = fftconvolve(x, k)[:len(x)]; return y * np.minimum(1, (len(x) - 1 - np.arange(len(x))) / (.02 * R))
def _guitar_body(n): return _body("nylon%d" % n if n == 0 else "steel", *(
    ([(98, 22, 0), (192, 28, 1), (232, 26, -3), (322, 11, -2), (392, 34, -4), (455, 32, -9), (530, 34, -5)], 9000, [(500, -5), (900, -8), (1600, -8), (3000, -12), (5000, -20), (9000, -34)], (590, 9000, 42), (34, 26), .035, .2, 11, 9000, .25) if n == 0 else
    ([(104, 20, 0), (208, 26, 0), (252, 26, -4), (300, 11, -4), (418, 26, -4), (505, 32, -6), (590, 34, -5)], 13000, [(500, -5), (900, -7), (1600, -5), (3000, -3), (5000, -6), (9000, -14), (13000, -26)], (640, 13000, 45), (36, 28), .08, .2, 23, 14000, .2)))
def _uke_body(): return _body("uke", [(208, 16, -2), (372, 20, 1), (455, 22, -5), (560, 24, -3), (690, 26, -5), (840, 26, -4)], 9000, [(800, -5), (1500, -7), (2600, -8), (4000, -15), (9000, -34)], (930, 9000, 70), (28, 20), .03, .12, 31, 9500, .3)
def _banjo_body(): return _body("banjo", [(235, 7, -9), (318, 9, -1), (505, 10, 0), (690, 12, 0), (835, 12, -1), (1010, 13, 0)], 12000, [(1000, -1), (2000, 0), (3200, -1), (5000, -8), (9000, -20), (12000, -28)], (1150, 12000, 130), (15, 14), .07, .09, 41, 12000, .2)
def _bass_body(): return _body("upright", [(47, 5, -3), (64, 8, 0), (101, 12, 2), (118, 14, -1), (158, 16, 0), (203, 18, -2), (262, 20, -5), (330, 20, -6)], 5000, [(300, -6), (600, -9), (1100, -13), (2000, -19), (3500, -28), (5000, -36)], (380, 5000, 34), (22, 20), .05, .3, 53, 5500)
def _violin_body(i=0):
    s = 1 + .035 * np.sin(i * 2.4); return _body("violin%d" % i, [(274 * s, 13, -2), (405 * s, 18, -8), (448 * s, 14, 0), (548 * s, 14, 0), (690 * s, 18, -4), (835 * s, 20, -4), (905 * s, 16, -2), (1010 * s, 22, -4)], 13000, [(900, -4), (1300, -4), (1800, -1), (2400, 3), (3000, 2), (4200, -7), (6000, -18), (9000, -28), (13000, -42)], (1080 * s, 13000, 75), (34, 24), .012, .1, 61 + i, 12000, .4)
def _viola_body(i=0):
    s = 1 + .035 * np.sin(i * 1.7); return _body("viola%d" % i, [(222 * s, 13, -1), (330 * s, 18, -7), (360 * s, 14, 0), (435 * s, 14, 0), (560 * s, 18, -4), (690 * s, 20, -3), (740 * s, 16, -2), (830 * s, 22, -4)], 11000, [(700, -5), (1100, -5), (1600, -2), (2100, -1), (3000, -7), (4500, -17), (8000, -30), (11000, -42)], (880 * s, 11000, 60), (32, 24), .012, .12, 71 + i, 10000, .4)
def _cello_body(i=0):
    s = 1 + .035 * np.sin(i * 2.1); return _body("cello%d" % i, [(64 * s, 5, -7), (97 * s, 12, 0), (141 * s, 16, -3), (178 * s, 13, 0), (212 * s, 14, 0), (295 * s, 16, -3), (370 * s, 18, -3), (455 * s, 20, -4)], 9000, [(400, -6), (700, -7), (1100, -4), (1700, -4), (2400, -8), (3500, -17), (6000, -30), (9000, -42)], (520 * s, 9000, 40), (32, 24), .012, .16, 81 + i, 8000, .25)
def _spring():
    """A small amp's spring tank: each echo is a chirp, the lows arrive first. Unit energy."""
    if "spring" not in _IR:
        n = int(.9 * R); y = np.zeros(n)
        for d0, w, s in ((.031, .8, 21), (.039, .7, 22)):
            x = np.zeros(n); g = rng(s); q = d0
            for j in range(12): i = int(q * R); x[i] += w * (-.72) ** j; q += d0 * g.uniform(.97, 1.03)
            e = np.zeros(n); e[0] = 1
            for _ in range(60): e = lfilter([.62, 1], [1, .62], e)
            y += fftconvolve(x, e)[:n]
        y = hp(lp(y, 3800, 4), 180, 2) * 10 ** (-1.2 * np.arange(n) / R); _IR["spring"] = fade(y / np.sqrt((y ** 2).sum()), .001, .1)
    return _IR["spring"]

# ---------------------------------------------------------------- plucking
_CAL = {}
def _pitch(x, f0):
    """Pitch by autocorrelation near f0, as the ear hears a string whose partials are a little stretched."""
    m = x[len(x) // 6: len(x) // 6 + R // 2]; m = m - m.mean(); n = len(m); a = np.fft.irfft(np.abs(np.fft.rfft(m, 2 * n)) ** 2)[:n]; a = a * n / np.maximum(1, n - np.arange(n)); lo, hi = int(R / f0 * .95), int(R / f0 * 1.05) + 3; i = lo + int(np.argmax(a[lo:hi])); y0, y1, y2 = a[i - 1], a[i], a[i + 1]; return R / (i + .5 * (y0 - y2) / (y0 - 2 * y1 + y2 + 1e-12))
def _blow(x):
    """The loudest tenth of a second, K-weighted: how hard a plucked note hits."""
    k = hp(eq(pad(x, max(len(x), 4800)), "high", 1500, 4.0, .71), 38, 2) ** 2; c = np.cumsum(np.concatenate([[0.0], k])); return 10 * np.log10(2 * (c[4800:] - c[:-4800]).max() / 4800 + 1e-12) - .691
# how far the blow stands above the loudness of the whole note, at the lowest and the highest note: with it two neighbours hit alike and last alike
_HIT = {"steel": (4.3, 9.4, -21.0), "nylon": (5.5, 9.7, -21.1), "banjo": (9.6, 8.6, -20.55), "ukulele": (8.75, 9.35, -20.6), "upright": (6.9, 9.6, -20.85)}   # and where that leaves the mean
def _level(name, raw, m):
    """A plain note at v .7, played once per pitch and process, decides its gain (so the whole range speaks evenly, -20 LUFS) and its stretch: a stiff string is tuned by ear, a hair flat."""
    key = (name, int(round(m)))
    if key not in _CAL:
        x = raw(key[1], 1.2, .7, rng(7), ""); l = loud(pad(x, int(.9 * R)))
        if name in _HIT: hw = .5 if name == "nylon" else .35; ys = [x] + [raw(key[1], 1.0, .7, rng(q), "") for q in (8, 9, 10, 11)]; l = float(np.mean([hw * loud(pad(y, int(.9 * R))) + (1 - hw) * (_blow(y) - np.interp(key[1], RANGE[name], _HIT[name][:2])) for y in ys])) - 20 - _HIT[name][2]
        _CAL[key] = (float(amp(-20 - l)), float(np.clip(1200 * np.log2(_pitch(x, float(hz(key[1]))) / hz(key[1])), -25, 25)))
    return _CAL[key]
def _safe(x):
    """Never over 0 dBFS: a hot note is turned down half way, the tips of its first swings are rounded for the rest."""
    p = np.abs(x).max()
    if p <= .93: return x
    x = x * (.93 / p) ** .5; a = np.abs(x); return np.where(a > .6, np.sign(x) * (.6 + .33 * np.tanh((a - .6) / .33)), x)
def _pluck(S, ms, ds, v, g, k):
    """The common voice of all plucked strings. ms, ds: one note, or several tied by hammer-ons and pull-offs. Returns the string at the bridge, and the noise that goes straight to the body."""
    m = ms[0]; f0 = float(hz(m)); d = float(sum(ds)); N = R / f0; dead, stop, soft, dig = "?" in k, "." in k, "~" in k, "!" in k
    x = (m - S["lo"]) / 12.0; t0 = S["t0"] * 2.0 ** (-S["fall"] * x) * g.uniform(.93, 1.07); th = min(S["th"] * 2.0 ** (-S.get("hfall", .25) * x), t0 * .8); relT = S["rel"] * (3 if soft else 1)
    if dead: t0, th = .055 * g.uniform(.8, 1.2) * S.get("dead", 1), .022
    elif stop: t0, th = S.get("palm", .28) * g.uniform(.85, 1.15), .05
    beta = float(np.clip(S["beta"] * g.uniform(.86, 1.16) * (1 - .18 * (v - .7)), .03, .48)); fc = S["fc"] * (v / .7) ** S.get("vb", 1.5) * 2 ** (.35 * x * S.get("track", .5)) * g.uniform(.88, 1.13) * (.55 if soft else 1) * (1.5 if dig else 1) * (.7 if stop else 1)
    fc = float(np.hypot(fc, 1.6 * f0))
    # an ideal pluck at beta: the force on the bridge is a pulse of width beta; the flesh or the pick rounds its corners
    L = int(N) + 2; q = np.arange(L, dtype=float); e = np.clip(beta * N - q, 0, 1) - beta * np.clip(N - q, 0, 1); a = v / (4 * beta * (1 - beta)) ** .4
    ex = lp(np.concatenate([e, np.zeros(int(min(N, 400)) + 200)]), min(fc, 19000), 2) * a; nl = int(.004 * R * S.get("ntime", 1)); nz = np.zeros(max(len(ex), nl * 2)); b = g.standard_normal(nl) * np.hanning(nl * 2 + 1)[nl + 1:] ** 1.5
    nz[:nl] = b * a * S["noise"] * (2.2 if dead else 1) * (.15 if soft else 1) * (.5 + .9 * v); nz = lp(nz, min(16000, S.get("nfc", 5000) * (.5 + .8 * v)), 1); ex = pad(ex, len(nz)) + nz * .25
    n = int((min(d, 1.25 * t0) + min(relT * 1.1, t0) + .03) * R); rel = int(d * R); per = np.full(n, N)
    if len(ms) > 1 or "/" in k or S["glide"] * v > 0:
        c = np.zeros(n); at = 0.0
        if "/" in k: i = min(n, int(min(.09, d * .4) * R)); c[:i] = -200 * np.cos(np.linspace(0, np.pi / 2, i)) ** 2
        for j in range(1, len(ms)):
            at += ds[j - 1]; i = int(at * R); w = max(8, int(.004 * R)); c[i:] += 100 * (ms[j] - ms[j - 1]) * np.clip(np.arange(max(0, n - i)) / w, 0, 1); up = ms[j] > ms[j - 1]
            h = lp(np.concatenate([np.full(int(N * .4), 1.0), np.zeros(300)]), fc * (.7 if up else 1), 2); h -= h.mean(); ex = pad(ex, max(len(ex), i + len(h))); ex[i:i + len(h)] += h * a * (.42 if up else .5) * g.uniform(.85, 1.1)
        c += S["glide"] * v ** 2 * np.exp(-np.arange(n) / (R * .09)); per = N * 2.0 ** (-c / 1200)
    M = 4 if S["B"] > 0 else 0; ap = _stiff(f0, S["B"] * 2.0 ** (S.get("Bup", .8) * x), 4, R) if M else 0.0; apd = M * _appd(ap, 2 * np.pi * f0 / R) if M else 0.0; y = np.zeros(n); thr = S.get("thr", 9.0); det = S["det"] * g.uniform(.6, 1.4) * g.choice([-1, 1]); w2 = S["w2"] * g.uniform(.6, 1.3)
    g2, p2, _ = _onepole(f0, relT if not soft else relT, 2500., relT * .4, float(R));
    for wt, ts, dt, sh in ((1.0, 1.0, -det * w2 / (1 + w2), 1.0), (w2, S["two"], det / (1 + w2), .8)):   # the stiff direction of the bridge, and the loose one
        g1, p1, pd = _onepole(f0, t0 * ts, S.get("fh", 4000.), th * ts ** .5, float(R)); y += wt * _loop(ex * sh, per * 2.0 ** (-dt / 1200), pd + apd, n, g1, p1, min(g2, g1), max(p2, p1), rel, 1 / (.006 * R), ap, M, thr, S.get("bz", 0.0))
    dk = lp(y, 1100, 1); y = dk + (y - dk) * (v / .7) ** .55; s = nz * 1.0   # soft flesh rolls off the string, a hard stroke snaps
    if rel < n - 400 and not dead: r = g.standard_normal(400) * np.hanning(400); s = pad(s, n); s[rel:rel + 400] += lp(r, 900, 1) * .02 * a * S["noise"] ** .5
    if dead and S.get("dead", 1) == 1: y = hp(y, 420, 2) * 1.8; s = pad(s, max(len(s), 1400)); s[:1400] += bp(g.standard_normal(1400) * np.exp(-np.arange(1400) / 260), 900, 5200, 1) * a * .10   # the chuck: palm and pick scrape over stopped strings
    j = min(len(y), int(.02 * R)); y[-j:] *= np.cos(np.linspace(0, np.pi / 2, j)) ** 2; q = S.get("cg", 1) if dead else S.get("sg", 1) if stop else 1.0; return y * q, s * q, f0
def _wood(y, s, ir, noise=1.0):
    x = fftconvolve(y + pad(s, len(y)) * noise, ir); return x
def _finish(x, m, S, end=.03): return fade(hp(x, S.get("hp", float(hz(m)) * .45), 2), .0004, end)
def _make(name, S, tone):
    def raw(m, d, v, g, k): return tone(m, d, v, g, k, S)
    def inst(m, d, v, g, k=""):
        v = float(np.clip(v, .05, 1)); a, c = _level(name, raw, m); return _safe(raw(m - c / 100, d, v, g, k) * a * amp(g.normal(0, .35)))
    def run(ms, ds, v, g, k=""): a, c = _level(name, raw, ms[0]); return _safe(raw(tuple(q - c / 100 for q in ms), tuple(ds), float(np.clip(v, .05, 1)), g, k) * a)
    return inst, run
def _seq(m, d): return (list(m), list(d)) if isinstance(m, tuple) else ([m], [d])
def _halo(opens):
    """The strings that nobody plucks answer softly, and keep whispering when the note is stopped."""
    if opens not in _IR:
        g = rng(sum(opens)); t = np.arange(int(.9 * R)) / R; x = np.zeros(len(t))
        for o in opens:
            for j in range(1, 7): f = float(hz(o + g.normal(0, .03))) * j; x += np.sin(2 * np.pi * f * t + g.uniform(0, 6.28)) * 10 ** (-3 * t / (1.6 / j ** .5)) / j ** .7
        x *= np.minimum(1, t / .004) * np.cos(np.linspace(0, np.pi / 2, len(t))) ** 2; _IR[opens] = x * .00006
    return _IR[opens]
def _acoustic(body):
    def tone(m, d, v, g, k, S):
        ms, ds = _seq(m, d); y, s, f0 = _pluck(S, ms, ds, v, g, k); x = _wood(y, s, body(), S.get("tap", 1.0))
        if "?" not in k and "." not in k: h = _halo(tuple(o for o in S["open"] if not S.get("own") or abs(o - ms[0]) > .6)); w = fftconvolve(y, h); w[:len(x)] += x; x = w
        return _finish(x, ms[0], S, .06)
    return tone

# t0: seconds to -60 dB of the fundamental at lo, falling by `fall` octaves per octave; th: the same at fh. beta: where it is plucked. fc: how sharp the finger or pick is.
# two, w2, det: second polarisation, how much longer it rings, its weight, its detuning in cents. rel: the finger comes back. B: stiffness.
_UKE = dict(cg=.55, open=(67, 60, 64, 69), lo=60, t0=1.9, fall=.75, th=.24, beta=.27, fc=2900, noise=.10, nfc=4200, rel=.16, glide=6, det=1.1, two=1.7, w2=.35, B=0, palm=.17)
_NYL = dict(cg=1.1, open=(40, 45, 50, 55, 59, 64), lo=40, t0=4.6, fall=.45, th=.3, beta=.22, fc=2700, noise=.07, nfc=4500, rel=.2, glide=5, det=.7, two=1.8, w2=.35, B=0, palm=.24)
_STL = dict(own=1, cg=1.1, sg=1.6, open=(40, 45, 50, 55, 59, 64, 71), lo=40, t0=8.0, fall=.45, th=1.05, beta=.16, fc=7500, noise=.12, nfc=8000, rel=.2, glide=5, det=.6, two=1.8, w2=.35, B=3e-5, palm=.26)
_BAN = dict(cg=.55, open=(67, 50, 55, 59, 62), lo=48, t0=1.5, fall=.42, th=.34, beta=.11, fc=6800, noise=.10, nfc=8500, rel=.12, glide=4, det=1.0, two=1.7, w2=.3, B=1.5e-5, palm=.14, track=.2)
_BAR = dict(cg=1.8, sg=2.4, lo=35, t0=9.0, fall=.45, th=1.1, beta=.13, fc=5200, noise=.05, nfc=7000, rel=.13, glide=9, det=.5, two=1.5, w2=.4, B=5e-5, palm=.3)
_UPR = dict(lo=28, t0=3.2, fall=.55, th=.22, fh=2000., beta=.24, fc=950, noise=.16, nfc=1800, rel=.13, glide=9, det=.8, two=1.6, w2=.4, B=6e-5, palm=.3, thr=.62, bz=.35, hp=26, ntime=2.5, dead=1.6)
_EBS = dict(cg=1.7, sg=1.3, lo=28, t0=8.0, fall=.5, th=.42, fh=2500., beta=.2, fc=1700, noise=.05, nfc=3000, rel=.1, glide=8, det=.4, two=1.4, w2=.35, B=7e-5, palm=.3, thr=.95, bz=.25, hp=26, dead=1.4)
_PIZ = dict(lo=36, t0=1.25, fall=.36, th=.16, beta=.24, fc=2300, noise=.08, nfc=3500, rel=.2, glide=7, det=1.2, two=1.5, w2=.35, B=0, palm=.2)

def _electric(m, d, v, g, k, S):
    ms, ds = _seq(m, d); y, s, f0 = _pluck(S, ms, ds, v, g, k); N = R / f0; D = .19 * N; i = int(D); y = pad(y + pad(s, len(y)) * .5, len(y) + int(.45 * R)); z = np.zeros_like(y); z[i + 1:] = y[:-i - 1] * (D - i); z[i:] += y[:len(y) - i] * (1 - D + i)
    x = lp(eq(hp(y - z, 60, 1), "peak", 3100, 6, 1.6), 4600, 2); x = tube(x * .9 + .10 * x * np.abs(x), 1.5, .1); x = lp(eq(eq(eq(hp(x, 72, 2), "peak", 125, 2.5, 1.0), "peak", 480, -3, .8), "peak", 2500, 4, 1.1), 5200, 4)
    if "?" not in k: x = x + fftconvolve(x, _spring())[:len(x)] * .16
    return _finish(x, ms[0], S, .12)
def _upright_tone(m, d, v, g, k, S):
    if "bass" not in _IR:   # microphone on the wood, and a little pickup for weight, evened out together
        w = _bass_body(); q = np.zeros(len(w)); q[0] = 1; _IR["bass"] = _planed(w + .42 * eq(lp(hp(q, 30, 1), 1500, 1), "peak", 750, 3, .8), .3)
    ms, ds = _seq(m, d); y, s, f0 = _pluck(S, ms, ds, v, g, k); body = fftconvolve(y, _IR["bass"]) + pad(fftconvolve(pad(s, len(y)) * 1.5, _bass_body()), len(y) + len(_IR["bass"]) - 1)
    t = np.arange(len(body)) / R; tap = lp(np.pad(g.standard_normal(700) * np.hanning(700), (0, 900)), 420, 2) * (.16 if "?" in k else .07) * (.4 + v); knock = pad(fftconvolve(tap, _bass_body()), len(body)) * v
    return _finish(tube((body + knock) * .8, 1.1, .08), ms[0], S)
def _ebass_tone(m, d, v, g, k, S):
    if "!" in k: S = dict(S, fc=4200, beta=.13, noise=.14, nfc=7000, th=.6, vb=.8)
    ms, ds = _seq(m, d); y, s, f0 = _pluck(S, ms, ds, v, g, k); N = R / f0; D = .24 * N; i = int(D); y = y + pad(s, len(y)); z = np.zeros_like(y); z[i + 1:] = y[:-i - 1] * (D - i); z[i:] += y[:len(y) - i] * (1 - D + i)
    x = eq(lp(y * 1.0 - .8 * z, 3600, 2), "peak", 2300, 3, 1.0); x = tube(eq(x, "low", 110, 4) * .8, 1.4, .1); return _finish(eq(eq(lp(x, 4200, 2), "peak", 400, -3, .8), "peak", 85, 2, .9), ms[0], S)

ukulele, _r_uke = _make("ukulele", _UKE, _acoustic(_uke_body)); nylon, _r_nyl = _make("nylon", _NYL, _acoustic(lambda: _guitar_body(0))); steel, _r_stl = _make("steel", _STL, _acoustic(lambda: _guitar_body(1))); banjo, _r_ban = _make("banjo", _BAN, _acoustic(_banjo_body))
baritone, _r_bar = _make("baritone", _BAR, _electric); upright, _r_upr = _make("upright", _UPR, _upright_tone); ebass, _r_ebs = _make("ebass", _EBS, _ebass_tone)

# ---------------------------------------------------------------- the bow
@njit(cache=True)
def _bowstring(per, beta, vb, fb, hair, os, g1, p1, pd, nut, mus, mud, v0, start, phase):
    """A bowed string: two waveguides meet under the bow, where rosin either sticks or slips (hyperbolic friction with hysteresis, Friedlander's rule).
    per: period in samples at 48 kHz, vb: bow speed, fb: bow force, hair: roughness of the hair; all control curves at 48 kHz.
    start: how much of the string already swings in Helmholtz motion at the first sample (a good player's clean start; less is scratchier). Returns the force on the bridge at os * 48 kHz."""
    n = len(per); size = 32
    while size < per.max() * os + 16: size *= 2
    mask = size - 1; A = np.zeros(size); B = np.zeros(size); out = np.zeros(n * os); w = 0; lpz = 0.0; stick = True; dmu = mus - mud
    P = per[0] * os; pp = start * vb[0] / beta[0]; tau = beta[0] * P / 2
    for j in range(1, size): u = (-j + tau) / P + phase; B[size - j] = pp * (u - np.floor(u) - .5); u = (-j - tau) / P + phase; A[size - j] = -pp * (u - np.floor(u) - .5)
    for i in range(n):
        P = per[i] * os; Db = max(2.0, beta[i] * P - pd); Dn = max(2.0, P - Db - pd); ib = int(Db); fbk = Db - ib; ia = int(Dn); fa = Dn - ia; F = fb[i] * (1 + hair[i]); V = vb[i] * (1 + .06 * hair[i])
        c0 = -fa * (fa - 1) * (fa - 2) / 6; c1 = (fa + 1) * (fa - 1) * (fa - 2) / 2; c2 = -(fa + 1) * fa * (fa - 2) / 2; c3 = (fa + 1) * fa * (fa - 1) / 6
        for o in range(os):
            b = (1 - fbk) * B[(w - ib) & mask] + fbk * B[(w - ib - 1) & mask]; lpz = g1 * (1 - p1) * b + p1 * lpz; r = -lpz
            a = -nut * (c0 * A[(w - ia + 1) & mask] + c1 * A[(w - ia) & mask] + c2 * A[(w - ia - 1) & mask] + c3 * A[(w - ia - 2) & mask]); vh = a + r; f = 0.0
            if F > 1e-9:
                dl = (V - vh); sg = 1.0 if dl >= 0 else -1.0; D = dl * sg; lim = mus * F / 2; ok = False; x = 0.0   # half: the wave impedance is 1, force = 2 (v - vh)
                if (not stick) or D > lim:
                    q = D - F * mud / 2; h = q - v0; cc = v0 * (q - F * dmu / 2); disc = h * h + 4 * cc
                    if disc >= 0:
                        x = (h + np.sqrt(disc)) / 2; ok = x > 0
                if ok: stick = False; f = sg * (D - x)
                else: stick = True; f = dl
            else: stick = False
            A[w] = r + f; B[w] = a + f; w = (w + 1) & mask; out[i * os + o] = b
    return out

_FID = dict(cal=-21.4, open=(55, 62, 69, 76), lo=55, os=4, t0=1.1, th=.045, fh=5000., beta=.115, vib=17, rate=5.6, rosin=.065, hiss=.015, hp=150, ring=.32, speak=.027, first=.22, grab=.5)
_CEL = dict(cal=-21.0, open=(36, 43, 50, 57), lo=36, os=2, t0=1.8, th=.06, fh=3000., beta=.11, vib=15, rate=5.1, rosin=.042, hiss=.010, hp=50, ring=.42, speak=.042, first=.3, grab=.5)
_U = np.linspace(0, 1, 65)
def _drift(n, rate, g, depth):
    """dsp.wander, worked out coarsely and drawn through: much quicker."""
    w = wander((n // 64 + 2) / R, rate * 64, g, depth); return np.interp(np.arange(n) / 64.0, np.arange(len(w)), w)
def _bowed(S, ms, ds, v, g, k, tune=0.0, straight=False, swell=0.0, os=None):
    """One bow stroke over one or several notes. tune: cents that this string plays flat by itself."""
    os = os or S["os"]; d = float(sum(ds)); m = ms[0]; f0 = float(hz(m)); spic, thin, bite, slide = "." in k, "?" in k, "!" in k, "~" in k; low = 2 ** (-(m - S["lo"]) / 40.0)
    hold = min(d, .13 * low + .03) if spic else d; ring = S["ring"] * low * (1.3 if spic else 1); n = int((max(hold, .05) + ring) * R); t = np.arange(n) / R; hold = max(hold, .05); nh = min(n, int(hold * R))
    # left hand: intonation settles, vibrato comes late and is never quite regular
    c = np.zeros(n); at = 0.0
    if not straight:
        c += g.normal(0, 5) * np.exp(-t / .06) + g.normal(0, 1.2) + _drift(n, 3, g, 1.8); vd = np.zeros(n); at = 0.0
        for j, dd in enumerate(ds):   # every note has its own vibrato: none on short ones, late and growing on long ones, now and then nearly none
            if dd > .34: on = min(g.uniform(.13, .34), dd * .5); gr = g.uniform(.25, .4) + .25 * min(dd, 2.0); w = g.uniform(.6, 1.3) * (.3 if g.random() < .12 else 1) * float(np.clip(.55 + .4 * dd, .6, 1.2)); vd = np.maximum(vd, w * np.interp(t, at + on + gr * _U, _U ** 1.3) * (t < at + dd + (9 if j == len(ds) - 1 else 0)))
            at += dd
        vd = lp(vd, 8, 1); rate = S["rate"] * g.uniform(.88, 1.13) * (1 + _drift(n, 1.5, g, .07)); dep = S["vib"] * (.6 + .6 * v) * (.4 if thin else 1) * (1 + _drift(n, 2, g, .22)); ph = 2 * np.pi * np.cumsum(rate) / R + g.uniform(0, 6.28); c += dep * vd * (np.sin(ph) + .12 * np.sin(2 * ph + 1))
    if slide and len(ms) == 1: w = float(np.clip(d * .3, .05, .16)); c -= g.uniform(150, 230) * .5 * (1 + np.cos(np.pi * np.clip(t / w, 0, 1)))
    dip = np.ones(n); at = 0.0
    if "=" in k:   # tremolo: the bow turns round ten times a second
        c += float(np.interp(m, (48, 66), (9, 1)))   # the short strokes drag the pitch down
        q = 0.0; deep = float(np.interp(m, (48, 66), (.5, .8)))
        while q < d: q += g.normal(.098, .008); i, j = max(0, int((q - .05) * R)), max(0, int((q + .05) * R)); dip[i:j] -= deep * np.exp(-((t[i:j] - q) / .016) ** 2)
        dip = np.maximum(dip, .1)
    for j in range(1, len(ms)):
        at += ds[j - 1]; st = ms[j] - ms[j - 1]; w = .018 + .009 * min(5, abs(st)) * (2.0 if abs(st) > 2 else 1); c += 100 * st * .5 * (1 - np.cos(np.pi * np.clip((t - at + w * .5) / w, 0, 1))); dip -= (.55 if st == 0 else .14) * np.exp(-((t - at) / (.022 if st == 0 else .015)) ** 2)
    per = R / f0 * 2.0 ** (-(c + tune) / 1200)
    # right hand: speed and force of the bow. No two strokes alike: where it swells or dies away, how fast, how heavy, how near the bridge
    hv, sv, bv, lean, top = (1.0, 1.0, 1.0, 0.0, .5) if straight else (g.uniform(.84, 1.2), g.uniform(.93, 1.08), g.uniform(.84, 1.17), g.uniform(-.17, .17), g.uniform(.3, .75))
    sp = S["speak"] * (1.5 - .7 * v) * low * (.55 if bite or spic else 1) * (1.6 if thin else 1) + swell; first = S.get('first', .16) * (.5 if thin else .35 if swell else 1); up = np.clip(t / sp, 0, 1); up = first + (1 - first) * up * up * (3 - 2 * up)
    if spic: env = np.sin(np.pi * np.clip((t + .004) / (hold + .004), 0, 1) ** .6) ** .8
    else:
        off = (.05 if slide else .035) * low; arch = 1 + (np.interp(t, d * _U, (.10 if straight else .16) * np.sin(np.pi * _U ** (np.log(.5) / np.log(top))) + lean * (2 * _U - 1)) if d > .2 else 0) + (.35 * np.exp(-t / .05) if bite else 0); env = up * arch * np.clip((hold - t) / min(off, hold * .4), 0, 1) ** .7
    if not straight: env = env * (1 + _drift(n, 4, g, .05))
    beta = float(np.clip(S["beta"] * bv * (1.45 if thin else 1) * (1.12 - .22 * v), .05, .22)) * (1 + (_drift(n, 1.5, g, .05) if not straight else 0)); beta = np.broadcast_to(beta, (n,)).copy()
    V = sv * (.05 + .22 * v) * env * dip; gate = dip if '=' in k else 1.0; mus, mud = .8, .3; press = hv * (.34 + .2 * v) * (1 + .5 * max(0, (60 - m) / 24) * (1.25 - v)) * (.8 if thin else 1) * (1.25 if bite else 1); fmax = 2 * (.05 + .22 * v) / (beta * (mus - mud))
    fenv = np.clip(.5 + t / .004, 0, 1) * (1 + S.get('grab', .35) * np.exp(-t / (.7 * sp + .01))) * (np.clip((hold - t) / .012, 0, 1) if not spic else np.clip(env * 1.6, 0, 1)); F = press * fmax * fenv * (S.get('lean', .12) + (1 - S.get('lean', .12)) * np.minimum(env, 1.3)) * gate
    hair = lp(g.standard_normal(n), 7000, 1) * S["rosin"] * (1.8 if thin else 1)
    g1, p1, pd = _onepole(f0, S["t0"] * low, S["fh"], S["th"] * low * (.8 + .5 * v), float(R * os)); o = _bowstring(per, beta, V, F, hair, os, g1, p1, pd, .997, mus, mud, .06, g.uniform(.75, 1) * (.75 if bite else 1), g.random())
    y = resample_poly(o, 1, os)[:n] if os > 1 else o; dk = lp(y, 1300, 1); y = dk + (y - dk) * np.clip(v * env * dip / .7, .05, 1.6) ** .75   # more bow, more edge
    if S.get("open") and not straight:   # quick notes and wide leaps: the bow rolls over to another string, scrapes it and lets it whisper
        at = 0.0; amp0 = (.05 + .22 * v) / S["beta"]; cr = []
        for j, dd in enumerate(ds):
            if (dd < .24 and g.random() < .6 and "." not in k) or (j and abs(ms[j] - ms[j - 1]) >= 5): cr.append((at, ms[j]))
            at += dd
        for at, q in cr:
            i = max(0, int((at - (.012 if at else 0)) * R)); L = min(n - i, int(.13 * R)); u = np.arange(max(0, L)) / R; near = sorted(S["open"], key=lambda o: abs(o - q + 4))[0]; fo = float(hz(near)); z = sum(np.sin(2 * np.pi * fo * h * u + h) / h for h in range(1, 9)) * np.minimum(1, u / .004) * np.exp(-u / .024) * .045
            z += lp(g.standard_normal(len(u)), 5200, 1) * np.exp(-((u - .010) / .008) ** 2) * .10; y[i:i + len(u)] += z * amp0 * g.uniform(.5, 1.2)
    hiss = bp(g.standard_normal(n), 1200, 7500, 1) * S["hiss"] * env * (.6 + .8 * v) * (2.2 if thin else 1); y = fade(y, .0005, .03); return y, hiss
def _tuned(name, S, m, os=None, v=.7, thin=False):
    """How flat this pitch plays under the bow (friction flattens a string, more with force): measured on straight notes, soft and loud, then corrected."""
    def one(vv):
        key = ("bow", name, int(round(m)), vv, thin)
        if key not in _CAL:
            c = 0.0; f0 = float(hz(key[2]))
            for _ in range(2):
                f = []
                for q in (3, 4): y, _h = _bowed(S, [key[2]], [.5], vv, rng(q), "?" if thin else "", c, True, 0.0, os); a = y[int(.22 * R):int(.46 * R)]; F = np.fft.rfft((a - a.mean()) * np.hanning(len(a)), 1 << 17); k0 = f0 * (1 << 17) / R; lo, hi = int(k0 * .94), int(k0 * 1.06) + 2; i = lo + int(np.argmax(np.abs(F[lo:hi]))); l0, l1, l2 = np.log(np.abs(F[i - 1:i + 2]) + 1e-12); f.append((i + .5 * (l0 - l2) / (l0 - 2 * l1 + l2 - 1e-12)) * R / (1 << 17))
                c += float(np.clip(-1200 * np.log2(np.mean(f) / f0), -60, 60))
            _CAL[key] = c
        return _CAL[key]
    return float(np.interp(v, (.3, .65, 1), (one(.3), one(.65), one(1.0))))
def _solo(name, S, body):
    def raw(m, d, v, g, k, straight=False):
        ms, ds = _seq(m, d); y, h = _bowed(S, ms, ds, v, g, k, _tuned(name, S, ms[0], None, v, "?" in k), straight); ir = body(); x = fftconvolve(y, ir) + .02 * pad(fftconvolve(h * 40, ir), len(y) + len(ir) - 1); return fade(hp(x, min(S["hp"], float(hz(ms[0])) * .6), 2), .001, .04)
    def lev(m):
        key = (name, int(round(m)))
        if key not in _CAL: _CAL[key] = float(amp(S["cal"] - loud(raw(key[1], 1.0, .7, rng(7), "", True))))   # a plain, even stroke is the yardstick
        return _CAL[key]
    def play(m, d, v, g, k): v = float(np.clip(v, .05, 1)); return _safe(raw(m, d, v, g, k) * lev(m if not isinstance(m, tuple) else m[0]) * amp(g.normal(0, .3)) * (v / .7) ** .35)
    return (lambda m, d, v, g, k="": play(m, d, v, g, k)), (lambda ms, ds, v, g, k="": play(tuple(ms), tuple(ds), v, g, k))
fiddle, _r_fid = _solo("fiddle", _FID, _violin_body); cello, _r_cel = _solo("cello", _CEL, _cello_body)

# ---------------------------------------------------------------- many players
_SEATS = np.array([-.75, .55, -.45, .8, -.2, .3, -.6, .1])
def _trim(x, a):
    """Cuts the silence behind the last sound."""
    e = np.abs(x).max(1); i = np.nonzero(e > e.max() * 3e-4)[0]; return fade(x[:min(len(x), int(i[-1]) + 1200)], a, .04)
def _desk(m, i):
    """Who plays this pitch: violins, violas or cellos, mixed around the borders. Returns string data and body."""
    z = m + (i % 4 - 1.5) * 2.0; f = i % 3
    if z >= 62: return dict(_FID, open=(), os=2, vib=14, rosin=.045), _violin_body(f + 1), 0
    if z >= 51: return dict(_FID, open=(), lo=48, os=2, vib=14, th=.055, fh=4000., rosin=.045, speak=.034, first=.26), _viola_body(f), 1
    return dict(_CEL, open=(), vib=13, rosin=.045), _cello_body(f + 1), 2
def _many(m, d, v, g, k, n=8):
    ms, ds = _seq(m, d); m0 = ms[0]; L = int((sum(ds) + 1.0) * R); out = {}; spread = .012 if ("." in k or "!" in k) else .028; kk = k.replace("~", "") if len(ms) == 1 else k
    for i in range(n):
        S, ir, fam = _desk(m0, i); q = dict(S, rate=S["rate"] * g.uniform(.92, 1.1)); sw = 0 if ("." in k or "!" in k) else min((.05 + .13 * (1 - v)) * g.uniform(.8, 1.25), sum(ds) * .22); wait = 0 if i == 0 else g.uniform(0, spread) * (1.6 - v); det = g.normal(0, 4.0)
        y, h = _bowed(q, [x + det / 100 for x in ms], ds, float(np.clip(v * g.uniform(.88, 1.08), .05, 1)), g, kk, _tuned("desk%d%d" % (fam, S["lo"]), S, m0, 2, v, "?" in k), False, sw); y = y + h * .8; a = (_SEATS[i % 8] + 1) * np.pi / 4; j = int(wait * R); b = out.setdefault((fam, i % 3), [ir, np.zeros((L, 2))])[1]; y = y[:L - j]; b[j:j + len(y), 0] += y * np.cos(a); b[j:j + len(y), 1] += y * np.sin(a)
    x = sum(np.stack([fftconvolve(b[:, c], pad(ir, 7680)) for c in (0, 1)], 1) for ir, b in out.values()); return _trim(hp(x, 45 if m0 < 50 else 110, 2), .001)
def _pluckers(m, d, v, g, k, n=8):
    ms, ds = _seq(m, d); m0 = ms[0]; L = int((min(sum(ds), 1.6) + .75) * R); out = {}
    for i in range(n):
        S, ir, fam = _desk(m0, i); y, s, _f = _pluck(_PIZ, [x + g.normal(0, 3.5) / 100 for x in ms], ds, float(np.clip(v * g.uniform(.85, 1.1), .05, 1)), g, k); y = y + pad(s, len(y)); a = (_SEATS[i % 8] + 1) * np.pi / 4; j = 0 if i == 0 else int(g.uniform(0, .024) * (1.35 - .6 * v) * R); b = out.setdefault((fam, i % 3), [ir, np.zeros((L, 2))])[1]; y = y[:L - j]; b[j:j + len(y), 0] += y * np.cos(a); b[j:j + len(y), 1] += y * np.sin(a)
    x = sum(np.stack([fftconvolve(b[:, c], pad(ir, 7680)) for c in (0, 1)], 1) for ir, b in out.values()); return _trim(hp(x, 45 if m0 < 50 else 110, 2), .0004)
def _together(m):
    """Loudness of the section at this pitch if its players add up as strangers do, by energy: free of the luck of one take."""
    e = 0.0
    for i in range(8): S, ir, fam = _desk(m, i); y, h = _bowed(S, [m], [.5], .7, rng(i), "", _tuned("desk%d%d" % (fam, S["lo"]), S, m, 2), True, 0.0, 2); x = hp(eq(fftconvolve(y, ir), "high", 1500, 4.0, .71), 45 if m < 50 else 110, 2)[int(.2 * R):int(.45 * R)]; e += (x ** 2).mean()
    return -.691 + 10 * np.log10(e + 1e-12)
def _crowd(name, fn, dref, target=-20):
    def lev(m):
        key = (name, int(round(m)))
        if key not in _CAL and fn is _many: _CAL[key] = float(amp(target - _together(key[1])))
        if key not in _CAL: _CAL[key] = float(amp(target - np.mean([loud(pad(fn(key[1], dref, .7, rng(q), ""), int(.9 * R))) for q in (7, 8, 9)])))
        return _CAL[key]
    def inst(m, d, v, g, k=""): v = float(np.clip(v, .05, 1)); return _safe(fn(m, d, v, g, k) * lev(m) * (v / .7) ** .3)
    def run(ms, ds, v, g, k=""): v = float(np.clip(v, .05, 1)); return _safe(fn(tuple(ms), tuple(ds), v, g, k) * lev(ms[0]) * (v / .7) ** .3)
    return inst, run
section, _r_sec = _crowd("section", _many, 1.2, -19.4); pizz, _r_piz = _crowd("pizz", _pluckers, .6, -24)
def trem(m, d, v, g, k=""):
    """The string section with bow tremolo: danger, cold, the moment before something happens. Range and marks as `section`."""
    return section(m, d, v, g, k + "=")

# ---------------------------------------------------------------- playing together
def chord(inst, ms, d, v, g, strum=.018, up=False, k=""):
    """One strum: string by string (strum = seconds between strings), uneven, all strings stopped together. Up strokes are lighter and lean on the high strings."""
    ms = sorted(ms, reverse=up); n = len(ms); t = 0.0; out = []; w = strum * g.uniform(.85, 1.2) * (1.25 - .4 * v) * (.7 if "?" in k else 1)
    for i, m in enumerate(ms):
        lean = (1 - .10 * i if up else .88 + .12 * i / max(1, n - 1)) * (.88 if up else 1); x = inst(m, max(.03, d - t), float(np.clip(v * lean * g.uniform(.86, 1.1), .05, 1)), g, k); out.append((int(t * R), x)); t += w * g.uniform(.7, 1.3) * (1 - .35 * i / n)
    L = max(i + len(x) for i, x in out); y = np.zeros((L, 2) if any(x.ndim == 2 for _, x in out) else L)
    for i, x in out: y[i:i + len(x)] += x
    return _safe(y * n ** -.45)
def rasg(ms, d, v, g, strokes=4, gap=.052, inst=None):
    """Rasgueado: the fingers fan over the strings one after the other, the last stroke lands and rings for d. It lasts (strokes - 1) * gap before the landing."""
    inst = inst or nylon; out = []; t = 0.0
    for i in range(strokes): last = i == strokes - 1; out.append((int(t * R), chord(inst, ms if last or i % 2 == 0 else sorted(ms)[-4:], d if last else gap * 1.1, v if last else v * (.55 + .3 * i / strokes), g, .009 if last else .005, not last and i % 2 == 1, "!" if last else ""))); t += gap * g.uniform(.9, 1.1)
    y = np.zeros(max(i + len(x) for i, x in out))
    for i, x in out: y[i:i + len(x)] += x
    return _safe(y)
def _when(p, b): p.drift = .8 * p.drift + .2 * p.g.normal(0, p.loose); return p.song.at(b) + p.late + p.drift + p.g.normal(0, p.loose * .5)
def strums(p, notes, strum=.018, grid=.5, up=None):
    """A Player strums a written part (chords as from `line`). Beats that are odd multiples of grid are up strokes, or give up=True/False. Marks work: `?` chuck, `.` stopped, `!` dug in."""
    for b, ms, d, v, k in notes:
        u = bool(int(round(b / grid)) % 2) if up is None else up; t = _when(p, b); ln = max(.03, p.song.at(b + d) - p.song.at(b)); p.put(chord(p.inst, ms, ln, float(np.clip(v + p.g.normal(0, p.touch), .05, 1)), rng(int(p.g.integers(1 << 31))), strum, u, k), t - strum * .4 * (b > 0))
    return p
def legato(p, notes):
    """A Player plays a line in which `~` ties a note to the next: one bow stroke with the left hand moving (fiddle, cello, section), hammer-ons and pull-offs (plucked).
    Best way to write a singing fiddle line: 'A4:1~ C5:.5~ B4:.5 | E5:2'. Notes without `~` start a new stroke. Chords inside are played as they are."""
    run = RUN.get(p.inst); i = 0; notes = sorted(notes, key=lambda q: q[0])
    while i < len(notes):
        j = i
        while run and "~" in notes[j][4] and j + 1 < len(notes) and len(notes[j][1]) == len(notes[j + 1][1]) == 1 and abs(notes[j + 1][0] - notes[j][0] - notes[j][2]) < .02: j += 1
        if j == i: p.play([notes[i]])
        else:
            q = notes[i:j + 1]; t = _when(p, q[0][0]); at = [p.song.at(z[0]) for z in q] + [p.song.at(q[-1][0] + q[-1][2])]; vm = float(np.mean([z[3] for z in q])); x = run([z[1][0] for z in q], np.diff(at).tolist(), float(np.clip(vm + p.g.normal(0, p.touch), .05, 1)), rng(int(p.g.integers(1 << 31))), "".join(c for c in q[0][4] if c in "!?=") )
            e = np.interp(np.arange(len(x)) / R, [a - at[0] + o for a in at[:-1] for o in (0, .05)], [w for a, z in enumerate(q) for w in (q[max(0, a - 1)][3] / vm, z[3] / vm)]); p.put((x.T * e).T, t)
        i = j + 1
    return p
DOC = dict(
    ukulele="Small nylon-strung box, warm, short (1 to 2 s). Island strums, bouncy offbeats, light tunes. `?` chucks between the chords make it groove.",
    nylon="Spanish guitar, finger and nail, round, rings 2 to 5 s. Arpeggios, quiet tunes, rasg() rolls. `.` palm, `?` chuck, `~` hammer-on softness.",
    steel="Folk guitar with a pick, bright, rings 3 to 9 s. Full five and six string strums, campfire picking, boom-chuck.",
    banjo="Skin and metal picks: sharp, nasal, gone in about a second. Rolls of sixteenths, comic answers. Tiring as a carpet: let it rest.",
    baritone="Electric baritone guitar through a small tube amp with spring tank. Low riffs, surf tremolo picking (written as sixteenths), lonely twang. `.` palm-muted chug. The spring is built in.",
    upright="Plucked double bass: thump, wood, a growl when dug in. Carries the low end. Walking lines, two-beat. `?` dead note, `.` stopped, `~` rings over, `/` slides in.",
    ebass="Fingered electric bass, round and even, long. `!` changes to a pick: harder, brighter. Drive for fights. `?` dead note.",
    fiddle="One bowed violin, a real stick-slip string. Tunes from D4 to E6. Write lines for legato(); `.` spiccato, `!` bite, `?` airy, `~` slides in from below. Vibrato comes only on notes longer than .3 s.",
    cello="One bowed cello. Warm long tones and low tunes, C2 to C5, `.` for short bouncing basses.",
    section="Eight string players in stereo, violins to cellos by pitch. Pads, swells (soft: slow entry), stabs with `.` or `!`. One pitch per call, so three or four notes make a full orchestra: keep it low in the mix.",
    pizz="Eight players plucking, not quite together, stereo. Sneaking, comedy, light bass and tune in octaves.")
for _n, _d in DOC.items(): globals()[_n].__name__ = _n; globals()[_n].__doc__ = _d
RUN = {ukulele: _r_uke, nylon: _r_nyl, steel: _r_stl, banjo: _r_ban, baritone: _r_bar, upright: _r_upr, ebass: _r_ebs, fiddle: _r_fid, cello: _r_cel, section: _r_sec, pizz: _r_piz, trem: lambda ms, ds, v, g, k="": _r_sec(ms, ds, v, g, k + "=")}
RANGE = {"ukulele": (60, 84), "nylon": (40, 79), "steel": (40, 81), "banjo": (48, 81), "baritone": (35, 76), "upright": (28, 60), "ebass": (28, 64), "fiddle": (55, 93), "cello": (36, 72), "section": (36, 91), "trem": (48, 91), "pizz": (36, 88)}
