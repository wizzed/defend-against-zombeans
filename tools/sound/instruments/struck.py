"""Everything that is struck, shaken, scraped or stomped: the drum kit, kitchen junk, bars, bells and an old upright piano.
Every sound is a real mechanism: banks of vibration modes hit at a place with a force, wires that bounce on a skin, plates whose energy climbs
from low to high modes, beads that collide. The object stays the same from stroke to stroke (its modes are fixed); the stroke changes (place, force, angle).
inst(m, d, v, g, k="") -> stereo or mono array, see BRIEF.md. Marks are explained in every docstring. RANGE, KIT and the grooves are at the end."""
import os, sys
from functools import lru_cache
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import numpy as np
from numba import njit
from scipy.signal import fftconvolve
from scipy.special import jv, jn_zeros
from dsp import R, T, hz, amp, rng, stereo, mono, pad, lp, hp, bp, eq, fade, wander, wet

sys.modules.setdefault("struck", sys.modules[__name__])   # numba's cache remembers the module name: works whether imported as struck or as instruments.struck

# ------------------------------------------------------------------ engines
@njit(cache=True, fastmath=True)
def _bank(x, f, t60, a, wl, wr, n, bend, hop, R):
    """Modes driven by x. Written so that the inner loop runs over modes (fast). bend: pitch factor per hop samples (len 0: none)."""
    out = np.zeros((n, 2)); M = len(f); C = 32
    for s in range(0, M, C):
        c = min(C, M - s); re = np.zeros(C); im = np.zeros(C); cr = np.zeros(C); ci = np.zeros(C); aa = np.zeros(C); l_ = np.zeros(C); r_ = np.zeros(C); tm = 0.0
        for j in range(c):
            r = 10.0 ** (-3.0 / (t60[s + j] * R)); w = 2 * np.pi * f[s + j] / R; cr[j] = r * np.cos(w); ci[j] = r * np.sin(w); aa[j] = a[s + j]; l_[j] = wl[s + j]; r_[j] = wr[s + j]; tm = max(tm, t60[s + j])
        end = min(n, len(x) + int(tm * 1.7 * R))
        for i in range(end):
            if len(bend) and i % hop == 0:
                b = bend[min(i // hop, len(bend) - 1)]
                for j in range(c): r = 10.0 ** (-3.0 / (t60[s + j] * R)); w = min(3.0, 2 * np.pi * f[s + j] * b / R); cr[j] = r * np.cos(w); ci[j] = r * np.sin(w)
            u = x[i] if i < len(x) else 0.0; L = 0.0; Q = 0.0
            for j in range(C):
                p = cr[j] * re[j] - ci[j] * im[j] + aa[j] * u; q = ci[j] * re[j] + cr[j] * im[j]; re[j] = p; im[j] = q; L += q * l_[j]; Q += q * r_[j]
            out[i, 0] += L; out[i, 1] += Q
    return out
def _u(f): """A fixed number in -1..1 for every mode: where it radiates to."""; return np.sin(np.asarray(f) * 12.9898 + 4.1)
def ring(x, f, t60, a, d, wide=0.0, bend=None, hop=48):
    """Modes f (Hz) with decay t60 (s) and weight a, struck by x. Stereo; the mono sum does not depend on wide."""
    f = np.atleast_1d(np.asarray(f, float)); t, a = (np.broadcast_to(np.asarray(q, float), f.shape) for q in (t60, a)); ok = (f > 15) & (f < 21000) & (np.abs(a) > 1e-7); f, t, a = f[ok], np.maximum(t[ok], 1e-3), a[ok]; o = np.argsort(-t); f, t, a = f[o], t[o], a[o]; u = _u(f) * wide
    return _bank(np.asarray(x, float), f, t, a, 1 + u, 1 - u, _n(d), np.zeros(0) if bend is None else np.asarray(bend, float), hop, float(R))
def blow(ms, g=None, rough=0.0):
    """A push of the given length with area 1, quicker in than out, fractional lengths allowed. rough: grain of the surface."""
    n = max(2.2, ms * R / 1000); i = np.arange(int(np.ceil(n)) + 1); h = np.where(i < n, np.sin(np.pi * np.minimum(i / n, 1) ** .78) ** 1.45, 0); h[0] = h[1] * .15; h /= h.sum()
    if rough and g is not None: h = h * (1 + rough * g.standard_normal(len(h))); h /= max(.3, h.sum())
    return h
def pulses(n, t, a, ms=.12):
    """Many small knocks at times t (s) with heights a."""
    x = np.zeros(n + 2); p = np.asarray(t) * R; ok = (p >= 0) & (p < n); p = p[ok]; a = np.broadcast_to(a, ok.shape)[ok]; i = p.astype(int); u = p - i; np.add.at(x, i, a * (1 - u)); np.add.at(x, i + 1, a * u); return fftconvolve(x[:n], blow(ms))[:n]
def _n(d): return int(d * R + 1e-6)
def vel(v): return (max(.02, v) / .7) ** 1.5
def _soft(v, p=.4): """Soft blows touch longer."""; return (.7 / max(v, .12)) ** p
def env(n, *pts): """Straight lines through (seconds, value)."""; t, y = zip(*pts); return np.interp(np.arange(n) / R, t, y)
def let_go(x, d, t60=.12, dark=True):
    """A damper or a hand touches it after d seconds: highs stop first."""
    n = len(x); t = np.maximum(0, np.arange(n) / R - d); e = 10 ** (-3 * t / t60); e2 = 10 ** (-3 * t / (t60 * .35))
    if not dark: return (x.T * e).T
    lo = lp(x, 700, 1); return (lo.T * e + (x - lo).T * e2).T
def _hand(g):
    """Which hand, and how the stick lies in it: side (1 right, -1 left, lands somewhere else) and a factor on the contact time (steep tip: short and bright, flat stick: long and dull)."""
    s = 1 if g.random() < .55 else -1; return s, float(np.exp(np.clip(g.normal(.05 if s < 0 else -.04, .2), -.42, .42)))
def _even(y, p=.75):
    """A drummer hears himself and evens out the strokes: most of the level that comes from hitting another place is taken back, the change of tone stays."""
    h = hp(mono(y[:4800]), 300, 1); return y * (np.sqrt((h * h).mean()) + 1e-9) ** -p
def _safe(x):
    """Only the very top of the hardest strokes is rounded, as a microphone preamp does. Never over 0 dBFS."""
    p = np.abs(x); return x if p.max() < .68 else np.where(p < .68, x, np.sign(x) * (.68 + .22 * np.tanh((p - .68) / .22)))
def _done(k, name, x, v, m=None, tail=.03, low=28):
    """Sets the measured level (CAL), the force curve, and ends without a click."""
    c = next((CAL[name + q] for q in k if name + q in CAL), CAL.get(name, 0.0)); c = np.interp(m if m is not None else 60, *zip(*c)) if isinstance(c, (list, tuple)) else c
    if name in SOFT: ms, tab = SOFT[name]; c += float(np.interp(m if m is not None else 60, ms, [np.interp(v, SOFT_V, r) for r in tab]))
    return fade(_safe(hp(x, low, 1 if low < 60 else 2) * amp(c) * vel(v)), .0001, tail)

# ---- skins
@lru_cache(None)
def _zeros(M=22, N=12):
    r = [(m, n + 1, z) for m in range(M) for n, z in enumerate(jn_zeros(m, N))]; r.sort(key=lambda q: q[2]); return tuple(np.array(c, float) for c in zip(*r))
def skin(f01, fmax, rho, th, p=1.0, rise=1.0, split=.004, monop=1.0):
    """Modes of a round skin struck at radius rho (0 centre, 1 rim) and angle th. p bends the series (air, stiffness), rise lifts everything above the first mode."""
    m, n, z = _zeros(); f = f01 * (z / 2.4048) ** p * np.where(m + n > 1, rise, 1); ok = f < fmax; m, n, z, f = m[ok], n[ok], z[ok], f[ok]; q = jv(m, z * rho) / np.maximum(.12, np.abs(jv(m + 1, z))) / np.sqrt(z)
    rad = np.where(m == 0, monop, np.where(m == 1, .62, np.where(m == 2, .45, .36))) * np.minimum(1.6, .7 + f / 2500); s = 1 + split * _u(z); s2 = 1 - split * _u(z); two = m > 0
    return np.concatenate([f * s, f[two] * s2[two]]), np.concatenate([q * rad * np.cos(m * th), (q * rad * np.sin(m * th))[two]]), np.concatenate([m, m[two]])
def tight(n, v, depth, t60, hop=48):
    """A hard blow stretches the skin, so it starts a little sharp and settles. depth at v=1."""
    e = np.arange(n // hop + 2) * hop / R; return np.sqrt(1 + 2 * depth * (vel(v) / vel(1)) ** 2 * 10 ** (-6 * e / t60))
@njit(cache=True)
def _rattle(h, y0, om, e, w, grp, q):
    """Wires pressed against a moving skin h (points x samples) by a preload of 1, with own spring om (rad/sample) and bounce e. Returns the knocks, left and right."""
    P, n = h.shape; out = np.zeros((2, n))
    for j in range(len(y0)):
        s = h[j % P]; y = s[0] + y0[j]; vy = 0.0; last = s[0]; A = q[j]; k = om[j] * om[j]
        for i in range(n):
            vh = s[i] - last; last = s[i]; vy -= A + k * y; y += vy
            if y < s[i]:
                rel = vy - vh; y = s[i]
                if rel < 0: vy = vh - e[j] * rel; out[grp[j], i] -= (1 + e[j]) * rel * w[j]
    return out

# ---- cymbals
@lru_cache(None)
def _plate_table(c, seed, top=19500, p=1.93, bell=()):
    """Every mode of a hammered bronze plate: m nodal lines, n nodal rings, f = c (m + 2n)^p, each pair split, hammering scatters them. One mode every 10 to 30 Hz, as measured on real cymbals."""
    g = rng(seed); rows = []
    for k in range(2, 90):
        for n in range(k // 2 + 1):
            m = k - 2 * n; f = c * k ** p * np.exp(g.normal(0, .028 + .05 * min(1, k / 12))); s = g.uniform(.0008, .006); ph = g.uniform(0, 6.28)
            rows.append((f * (1 - s), m, k, ph)); 
            if m: rows.append((f * (1 + s), m, k, ph + np.pi / 2))
    a = np.array([r for r in rows if 45 < r[0] < top]); a = a[np.argsort(a[:, 0])]; return a
BANDS = np.geomspace(90, 20000, 25)
@njit(cache=True)
def _cascade(E, loss, fc, alpha, kill, nb, h):
    """Energy per band over time: nonlinear plates pass energy upwards, faster the harder they shake. Returns power flowing in and the extra loss of each band."""
    B = len(E); P = np.zeros((B, nb)); X = np.zeros((B, nb)); E = E.copy()
    for i in range(nb):
        tot = E.sum(); q = np.zeros(B + 1)
        for b in range(B):
            r = alpha * np.sqrt(fc[b] / 1000) * tot ** .7 if b < B - 1 else 0.0; r = min(r, .5 / h); q[b + 1] = r * E[b]; X[b, i] = r + kill[i]; P[b, i] = q[b]
        for b in range(B): E[b] = max(0.0, (E[b] + h * (P[b, i])) * np.exp(-h * (loss[b] + X[b, i])))
    return P, X
@njit(cache=True, fastmath=True)
def _plate(x, nz, f, t60, a, wl, wr, lo, hi, D, L, hop, n, R):
    out = np.zeros((n, 2)); C = 32
    for b in range(len(lo)):
        for s in range(lo[b], hi[b], C):
            c = min(C, hi[b] - s); re = np.zeros(C); im = np.zeros(C); cr = np.zeros(C); ci = np.zeros(C); aa = np.zeros(C); l_ = np.zeros(C); r_ = np.zeros(C); sg = np.zeros(C); tm = 0.0
            for j in range(c):
                r = 10.0 ** (-3.0 / (t60[s + j] * R)); w = 2 * np.pi * f[s + j] / R; cr[j] = r * np.cos(w); ci[j] = r * np.sin(w); aa[j] = a[s + j]; l_[j] = wl[s + j]; r_[j] = wr[s + j]; sg[j] = 1.0 if (s + j) % 2 else -1.0; tm = max(tm, t60[s + j])
            for i in range(n):
                if i % hop == 0:
                    e = 0.0
                    for j in range(c): e += re[j] * re[j] + im[j] * im[j]
                    if i > len(x) and e < 1e-14 and D[b, i // hop] < 1e-9: break
                    dr = D[b, i // hop]; ls = L[b, i // hop]
                u = x[i] if i < len(x) else 0.0; z = nz[i] * dr; Lq = 0.0; Rq = 0.0
                for j in range(C):
                    p = ls * (cr[j] * re[j] - ci[j] * im[j]) + aa[j] * u + sg[j] * z; q = ls * (ci[j] * re[j] + cr[j] * im[j]); re[j] = p; im[j] = q; Lq += q * l_[j]; Rq += q * r_[j]
                out[i, 0] += Lq; out[i, 1] += Rq
    return out
def plate(tab, x, d, g, v, rho, t60, rad, alpha=0.0, kill=None, wide=.5, th=None, extra=None):
    """A cymbal struck by x at radius rho. t60(f), rad(f): decay and how well each pitch reaches the ear. alpha: how fast energy climbs. kill: extra damping per second over time (a hand, a pedal)."""
    f, m, k, ph = tab.T; th = g.uniform(0, 6.28) if th is None else th; a = jv(m, np.pi / 2 * k * rho) * np.cos(m * th + ph) * np.sqrt(k) * .6
    if extra is not None: f = np.concatenate([f, extra[0]]); a = np.concatenate([a, extra[1]]); o = np.argsort(f); f, a = f[o], a[o]
    t6 = t60; t60 = lambda q: t6(q) / (1 + (q / 15500) ** 3); t = t60(f); n = _n(d); hop = 48;  # the very highest modes lose their energy to the air at once
    nb = n // hop + 2; lo = np.searchsorted(f, BANDS[:-1]); hi = np.searchsorted(f, BANDS[1:]); lo[0] = 0; N = np.maximum(1, hi - lo); fc = np.sqrt(BANDS[1:] * BANDS[:-1])
    X = np.abs(np.fft.rfft(x[:4096], 8192)); e = (a * np.interp(f, np.fft.rfftfreq(8192, 1 / R), X)) ** 2; E = np.array([e[i:j].sum() for i, j in zip(lo, hi)]); s = E.sum() + 1e-20
    P, Xl = _cascade(E / s * (vel(v) / vel(1)) ** 2, 13.8 / t60(fc), fc, alpha, np.zeros(nb) if kill is None else pad(kill, nb), nb, hop / R)
    D = np.sqrt(P * s / (vel(v) / vel(1)) ** 2 / R / N[:, None]); w = rad(f); u = _u(f) * wide
    return _plate(np.asarray(x, float), g.standard_normal(n + 1), f, t, a, w * (1 + u), w * (1 - u), lo, hi, D, np.exp(-Xl / 2 / R), hop, n, float(R))
@lru_cache(None)
def _PING(): q = rng(88); return np.sort(q.uniform(2300, 9500, 40)), q.uniform(.035, .11, 40), q.choice([-1, 1], 40) * q.uniform(.5, 1, 40)
def ping(ms, g, d):
    """The first bending wave that runs out under the stick, before the plate knows how big it is: the 'tick' that carries the time."""
    f, t, a = _PING(); return ring(blow(ms, g, .2), f, t, a * g.uniform(.7, 1.3, 40), d, .4)
def stick_wood(g, d=.08):
    """The stick itself rings too: short, woody."""
    return ring(blow(.25), np.array([1020, 2260, 3900, 5700]) * g.uniform(.97, 1.03), [.035, .025, .016, .01], [.5, .8, .6, .4], d)

# ------------------------------------------------------------------ drum kit
def kick(m, d, v, g, k=""):
    """20 inch bass drum, felt beater, two skins and a blanket: thump, air, a soft slap of felt. `.` beater stays on the skin (short, dry), `!` wooden side of the beater, `~` open and ringing."""
    n = .9 if "~" in k else .55; rho = g.uniform(.03, .3); th = g.uniform(0, 6.28); foot = float(np.exp(g.normal(0, .1))); ln = .55 if "." in k else 1.7 if "~" in k else 1; wood = "!" in k
    f, a, mm = skin(60, 3200, rho, th, p=.93, rise=1.12, monop=.85); t = ln * np.where(f < 70, .34, np.where(f < 200, .26, .16)) / (1 + f / 900); b = tight(_n(n), v, .10, .16)
    ms = (3.0 if wood else 6.2) * (.7 / max(v, .1)) ** .3 * foot; x = blow(ms, g, .25)
    y = ring(x, f, t, a, n, .15, b) + ring(x, [94, 131], [.2 * ln, .13], [.35, .16], n, 0, b)           # the front skin and the air between them
    y += ring(blow(ms * .22, g, .8), [410, 730, 1190, 1850, 2900, 4300], [.03, .022, .016, .012, .008, .005], np.array([.5, .55, .5, .42, .3, .2]) * g.uniform(.6, 1.4, 6) / foot ** 1.5 * (.35 + .9 * v) * (2.2 if wood else 1), n, .2)  # skin of the beater patch
    shell = ring(blow(3), [178, 263, 391, 540], [.1, .08, .06, .05], [.06, .05, .04, .03], n, .4); return _done(k, "kick", y + shell, v, tail=.08, low=30)
def _wires(n, hs, v, g, q, N=44, loose=1.0):
    """Snare wires on the lower skin. q: how violently the skin throws them at v=.7."""
    acc = np.abs(np.diff(hs, 2, axis=1)).max() + 1e-12; h = hs / acc * q * vel(v); W = _WIRE(N); k = _rattle(h, np.zeros(N), W[0] * loose, W[1], W[2], (np.arange(N) // 3 % 2).astype(np.int64), W[3]); k *= .0022 / (q * vel(v))
    f, t, a = _WIREBANK(); out = 0
    for c in range(2): y = ring(fftconvolve(k[c], blow(.09))[:n], f * (1 + .013 * c), t, a, n / R)[:, 0]; out = out + stereo(y, -.35 + .7 * c)
    return hp(out, 650, 2)
@lru_cache(None)
def _WIRE(N): g = rng(77); return g.uniform(60, 170, N) * 2 * np.pi / R, g.uniform(.25, .6, N), g.uniform(.5, 1.3, N), np.exp(g.uniform(-2.2, 1.2, N))
@lru_cache(None)
def _WIREBANK(): g = rng(78); f = np.sort(np.geomspace(900, 15500, 170) * np.exp(g.normal(0, .012, 170))); return f, .004 + .012 * (2500 / (f + 1500)), g.choice([-1, 1], 170) * g.uniform(.75, 1.1, 170) * .75 * (f / 4500) ** .55 / (1 + (f / 9000) ** 3)
def snare(m, d, v, g, k="", wires=True):
    """14 inch wooden snare with real wires that jump on the lower skin. Plain: near the centre. `?` ghost: tip of the stick near the rim, mostly wires. `!` rimshot: hoop and skin together, ringing.
    `.` rim click: stick lies on the skin and clacks on the hoop. `~` press roll for as long as the note lasts."""
    if "~" in k: return _roll(lambda t, a, i: _snare(max(.05, v * a * .62), g, "?", wires, .75 if i % 2 else 1, 22, .26), d, 24 + 6 * v, g, v, buzz=True)
    return _snare(v, g, k, wires)
def _snare(v, g, k, wires=True, hand=1.0, N=44, dur=0):
    dur = dur or .42 + .16 * min(1, v); n = _n(dur); shot = "!" in k; soft = "?" in k; click = "." in k; side, tip = _hand(g); th = (.6 if side > 0 else 2.4) + g.normal(0, .5); rho = g.uniform(.46, .78) if soft else g.uniform(.28, .5) if shot else (.17 if side > 0 else .3) + g.uniform(-.13, .13)
    f, a, mm = skin(186, 7200, rho, th, p=1.05, rise=.94, monop=1.0); t = np.where(f < 230, .17, .26) / (1 + (f / 1100) ** 1.15); t = t * (1.45 if shot else 1); b = tight(n, v, .05, .12)
    ms = (1.25 if soft else .75 if shot else .95) * (.7 / max(v, .12)) ** .25 * tip * hand ** -.2; x = blow(ms, g, .25)
    if click:
        x = blow(.5 * g.uniform(.9, 1.15), g, .2); w = np.array([865, 1240, 1890, 2710, 3650, 4980]) * g.uniform(.985, 1.015)
        y = ring(x, w, [.05, .035, .04, .024, .016, .01], [.55, .8, 1.0, .62, .4, .25], dur, .25) + ring(blow(1.6), [212, 338, 520], [.07, .06, .05], [.22, .3, .2], dur, .1) + ring(x, f[4:60], t[4:60] * .35, a[4:60] * .05, dur, .2); q, ww = 40, .5
    else:
        y = ring(x, f, t, a, dur, .22, b) + ring(x, 332 * g.uniform(.998, 1.002), .11, .42 * (.4 if soft else 1), dur, 0, b)
        if shot: y += ring(blow(.35, g, .3), [418, 1085, 1610, 2240, 3120, 4260, 5480], [.16, .2, .17, .13, .09, .06, .04], np.array([.3, .6, .75, .6, .5, .34, .22]) * .8 * g.uniform(.6, 1.4, 7), dur, .4)
        y += ring(blow(.3, g, .5), [1350, 2480, 3950, 6100], [.011, .008, .006, .004], np.array([.35, .4, .34, .22]) * g.uniform(.6, 1.4, 4) / tip ** 1.5 * (.3 + .8 * v) * (.4 if soft else 1), dur, .2); q, ww = (330 if soft else 420), (1.0 if soft else 1.0)
    if not wires: return _done(k, "snare", y, v)
    lowf = np.array([186, 332, 276, 281, 402, 409.]); lt = np.array([.27, .2, .4, .38, .3, .28]); hs = []; hb = np.ones(0)
    for c in range(3): s = np.array([1, .8, np.cos(th + c * .9) * rho * 1.6, np.sin(th + c * .9) * rho * 1.6, np.cos(2 * th + c * 1.7) * rho, np.sin(2 * th + c * 1.7) * rho]); hs.append(ring(blow(max(ms, .8)), lowf, lt, s, dur)[:, 0])
    mix = float(np.exp(g.normal(0, .17))); return _done(k, "snare", y * mix + ww / mix * _wires(n, np.array(hs), v, g, q, N) * (44 / N) ** .5, v, tail=.06)
def _roll(stroke, d, rate, g, v, buzz=False, grow=.0):
    """Two hands: strokes at rate per second, the left hand a little weaker. grow > 0: crescendo."""
    t = 0.0; parts = []; i = 0
    while t < max(d - .3 / rate, .01):
        u = t / max(d, .1); parts.append((t, stroke(t, (1 if i % 2 == 0 else .86) * (1 - grow + grow * u if grow else .92 + .16 * np.sin(np.pi * u)) * g.uniform(.86, 1.08), i))); t += g.normal(1, .06) / rate; i += 1
    n = max(int(p[0] * R) + len(p[1]) for p in parts); out = np.zeros((n, 2))
    for s, x in parts: i = int(s * R); out[i:i + len(x)] += (stereo(x) if x.ndim == 1 else x) * (1.35 if buzz else 1.2)
    return fade(_safe(out), .0001, .03)
def brush(m, d, v, g, k=""):
    """Wire brush on the snare. Plain: a tap, forty thin wires landing within a few thousandths. `!` a slap with the handle's weight. `~` swish(d, v, g): stirring as long as the note."""
    if "~" in k: return swish(d, v, g)
    dur = .34; n = _n(dur); N = 46; slap = "!" in k; spread = (.0016 if slap else .0032) * (.7 / max(v, .15)) ** .3; t = np.abs(g.normal(0, spread, N)) + .0002; am = g.uniform(.3, 1, N); t2 = t + g.uniform(.009, .03, N) ; x = pulses(n, np.concatenate([t, t2]), np.concatenate([am, am * .22]), .16) / N
    th = g.uniform(0, 6.28); f, a, _ = skin(186, 5200, g.uniform(.25, .6), th, p=1.05, rise=.94); tt = np.where(f < 230, .13, .2) / (1 + (f / 900) ** 1.2); body = ring(fftconvolve(x, blow(1.1))[:n], f, tt, a, dur, .25) * 2.4
    fw, tw, aw = _WIREBANK(); hiss = ring(x, fw, tw * .9, aw, dur, .5) * .85; xs = fftconvolve(x, blow(1.4))[:n]; hs = np.array([ring(xs, [186, 332, 276, 281, 402], [.14, .1, .2, .2, .15], np.array([1, .7, np.cos(th + c * .9), np.sin(th + c * .9), .5 * np.cos(2 * th + c * 1.7)]) * g.uniform(.6, 1.4, 5), dur)[:, 0] for c in range(3)])
    flat = float(np.exp(g.normal(0, .3))); return _done(k, "brush", body * flat ** .6 + hiss / flat + .5 / flat ** .5 * _wires(n, hs, v, g, 40), v)
def swish(d, v, g, k=""):
    """Brush stirred over the coated skin in a circle: each wire catches on thousands of tiny grains; faster arm, brighter and louder. Lasts d seconds and breathes. Use one per beat or per half bar."""
    dur = d + .09; n = _n(dur); t = np.arange(n) / R; u = t / max(d, .05); sp = np.clip(u / .16, 0, 1) ** .8 * np.clip((1.06 - u) / .4, 0, 1) ** .9; sp = np.clip(sp, 0, 1) * (1 + .22 * np.sin(2 * np.pi * u * g.uniform(.8, 1.2) + g.uniform(0, 6.28))) * (1 + wander(dur, 13, g, .16)[:n]); sp = np.maximum(sp, 0)
    e = (g.random((3, n)) < (.02 + .16 * sp)) * g.standard_exponential((3, n)) ** 1.5 * g.choice([-1., 1.], (3, n)) * sp; fw, tw, aw = _WIREBANK(); out = 0
    for c, (pan, ff) in enumerate(((-.5, .8), (.5, .92), (0, 1.08))): out = out + stereo(ring(fftconvolve(e[c], blow(.16 - .05 * v))[:n], fw * ff, tw * .55, np.abs(aw) * np.where(np.arange(170) % 2, 1, -1) / (1 + (fw / 7000) ** 2), dur)[:, 0], pan)
    br = lp(out, 2600, 1); s = np.clip(sp, 0, 1.2)[:, None]; out = hp(br * (1.0 - .5 * s) + (out - br) * s ** .7, 700, 2)
    f, a, _ = skin(186, 1800, .5, g.uniform(0, 6)); out = out + ring(e[0], f, .06, a, dur, .3) * .05; return _done(k, "swish", fade(out, .004, .05), v)
def tom(m, d, v, g, k=""):
    """Toms. m is the pitch of the drum, MIDI 40 (big floor tom) to 57 (small); 43, 48, 53 make a set. `!` rimshot, `?` soft tip near the rim, `.` muffled with a cloth."""
    m = float(np.clip(m, 34, 64)); f1 = hz(m); dur = float(np.clip(1.5 * (100 / f1) ** .5, .7, 1.7)) * (.45 if "." in k else 1); side, tip = _hand(g); rho = g.uniform(.5, .76) if "?" in k else (.2 if side > 0 else .32) + g.uniform(-.13, .13); th = g.uniform(0, 6.28); f, a, mm = skin(f1, 4200, rho, th, p=.97, rise=1.0); q = .35 if "." in k else 1
    t = q * (100 / f1) ** .35 * np.where(mm == 0, .62, .95) / (1 + (f / (f1 * 4.2)) ** 1.2); b = tight(_n(dur), v, .075, .22); ms = 1.9 * (130 / f1) ** .35 * (.7 / max(v, .12)) ** .28 * tip; x = blow(ms, g, .2); y = ring(x, f, t, a, dur, .22, b) + ring(x, f1 * 1.72, .3 * q, .28, dur, 0, b)
    y += ring(blow(.35, g, .5), [980, 1720, 2900, 4600], [.016, .011, .008, .005], np.array([.4, .4, .3, .2]) * (.12 + .4 * v), dur, .2) + ring(blow(2), np.array([2.9, 4.3, 6.1]) * f1, [.1, .07, .05], [.07, .06, .04], dur, .4)
    if "!" in k: y += ring(blow(.35, g, .3), [402, 960, 1540, 2380, 3500], [.15, .17, .13, .09, .05], [.2, .4, .45, .35, .25], dur, .4)
    return _done(k, "tom", y, v, m, tail=.15)
HAT = lambda: (_plate_table(13.5, 141), _plate_table(15.5, 142))
def _hatrad(f): return (f / 3500) ** 1.4 / (1 + (420 / f) ** 2) / np.sqrt(1 + (f / 13000) ** 4)
def hat(m, d, v, g, k=""):
    """14 inch hi-hat, two bronze plates that chatter on each other. Plain: closed, tip of the stick. `!` shoulder of the stick on the edge, a bit loose. `~` open: rings and sizzles for d, then the foot closes it.
    `.` foot only: chick. `?` closed very tight and light."""
    foot = "." in k; opn = "~" in k; acc = "!" in k; dur = min(d, 1.6) + .16 if opn else .2 if "?" in k else .34; n = _n(dur); A, B = HAT(); lo = g.uniform(.76, 1.32); side, tip = _hand(g)
    free = lambda f: 1.9 / (1 + f / 4200)
    if opn: t = lambda f: 1 / (1 / free(f) + 1.0); kill = env(n // 48 + 2, (0, 0), (max(.02, (dur - .16)) / 48, 0), (max(.02, dur - .16) / 48 + .012 / 48, 120), (9, 120))
    else: ct = (.1 if "?" in k else .22 if acc else .14 + .03 * v) * lo * (.8 if foot else 1); t = lambda f: 1 / (1 / free(f) + (.7 + .3 * np.minimum(3, f / 5000)) / ct); kill = None
    if foot:
        N = 34; tt = np.abs(g.normal(.0025, .0022, N)); x = pulses(int(.03 * R), tt, g.uniform(.2, 1, N) * g.choice([1, 1, -1], N), .17) / 5; y = plate(A, x, dur, g, v, .97, t, _hatrad, 0) + plate(B, x, dur, g, v, .97, t, _hatrad, 0)
        y = y + ring(blow(1.6), [310, 455, 690, 1130], [.05, .045, .04, .03], [.5, .45, .35, .25], dur, .3) * .5; return _done(".", "hat", y, v)
    rho = g.uniform(.86, .99) if acc or opn else (.82 if side > 0 else .66) + g.uniform(-.12, .12); th = (1.1 if side > 0 else 2.3) + g.normal(0, .4); ms = (.19 if acc or opn else .1) * (.7 / max(v, .12)) ** .3 * tip ** 1.5; x0 = blow(ms, g, .3)
    # the two plates knock on each other: low modes of both, contact where the gap closes
    P = 5; g2 = rng(5); lt = .5 if opn else .06 * lo; fl = np.array([118, 176, 243, 322, 411, 505, 640, 790.]); gap = (.16 if opn else .05) / vel(v) ** .6; ev = np.zeros(n)
    for c in range(P):
        w = ring(blow(.6), fl * (1 + .02 * c), lt / (1 + fl / 700), g2.uniform(-1, 1, 8) * np.cos(np.arange(8) * (th + c)) , dur)[:, 0]; w = w / 2.2; if_ = np.nonzero((w[1:] < -gap) & (w[:-1] >= -gap))[0]; sp = np.abs(w[np.minimum(if_ + 1, n - 1)] - w[if_])
        for i, s in zip(if_, sp):
            j = np.arange(5); tt = i + g.uniform(0, 60, 5) + j * g.uniform(8, 40); q = tt[tt < n - 2].astype(int); ev[q] += s * 9 * g.uniform(.45, 1, len(q)) * g.choice([-1, 1], len(q))
    x = pad(x0, n) + fftconvolve(ev, blow(.12))[:n] * .5; al = (55 if opn else 25)
    y = plate(A, x, dur, g, v, rho, t, _hatrad, al, kill, .45, th) + plate(B, pad(x0, n) * .35 + fftconvolve(ev, blow(.12))[:n] * .5, dur, g, v, .95, t, _hatrad, al, kill, .45)
    y += stick_wood(g, dur)[:len(y)] * .12 * tip ** 2 * (.4 + v)
    y = _even(y) * (np.clip(v, .05, .7) / .7) ** .25
    if opn and d > .12: z = hat(m, d, max(.1, v * .35), g, "."); i = int((dur - .16) * R); q = min(len(z), n - i); y[i:i + q] += z[:q] / amp(CAL.get("hat~", 0)) / vel(v)
    return _done(k, "hat", y, v, tail=.03, low=150)
def _ridet(f): return 8.5 / (1 + (f / 1500) ** 1.0)
def ride(m, d, v, g, k=""):
    """20 inch ride. Plain: stick tip on the bow, a clear ping over a dark wash. `!` the bell, `~` shoulder on the edge (crash-ride wash), `.` held by the other hand after d. Notes may overlap, it rings about 3 s."""
    bell = "!" in k; edge = "~" in k and not bell; dur = 3.4 if not "." in k else min(d, 2.5) + .3; tab = _plate_table(8.6, 201); rho = g.uniform(.1, .16) if bell else g.uniform(.88, .99) if edge else g.uniform(.45, .82); side, tip = _hand(g); th = .7 + g.normal(0, .5); ms = (.3 if bell else .6 if edge else .1) * (.7 / max(v, .12)) ** .3 * tip ** 1.4
    fb = np.array([528, 811, 1237, 1893, 2710, 3625, 4790, 6120, 7800]); ab = np.array([.5, .8, 1, .85, .7, .5, .35, .25, .15]) * (1.5 if bell else .1) * g.uniform(.6, 1.4, 9); rad = lambda f: (f / 2500) ** .75 / (1 + (330 / f) ** 2) / np.sqrt(1 + (f / 9000) ** 3)
    kill = env(_n(dur) // 48 + 2, (0, 0), (min(d, 2.5) / 48, 0), (min(d, 2.5) / 48 + .02 / 48, 70), (99, 70)) if "." in k else None
    y = plate(tab, blow(ms, g, .3), dur, g, v, rho, _ridet, rad, 35 if edge else 9, kill, .5, th, extra=(fb, ab)); y += pad(stick_wood(g), len(y)) * (.5 if bell else 1.0) * tip ** 1.5 * (.6 + .5 * v); y += 0 if edge else ping(ms, g, dur) * (.5 if bell else 1.5) * float(np.exp(g.normal(0, .3))); return _done("!" if bell else k, "ride", _even(y) * (np.clip(v, .05, .7) / .7) ** (.2 if bell else .1), v, tail=.9 if "." not in k else .05, low=120)
def crash(m, d, v, g, k=""):
    """16 inch thin crash, shoulder of the stick on the edge: it opens in the first hundredths of a second and darkens for four seconds. Soft hits only hum and shimmer. `.` choked by hand after d. `~` mallet roll that swells over d, then rings."""
    if "~" in k:
        N = int(max(4, d * 13)); q = np.linspace(0, 1, N); dur = min(d, 6) + 3.2; n = _n(dur); x = np.zeros(n)
        for i, u in enumerate(q): j = int((u * d * .96 + abs(g.normal(0, .008))) * R); b = blow(3.4 - 1.2 * u) * (.08 + .92 * u ** 1.6) * g.uniform(.8, 1.15); x[j:j + len(b)] += b[:max(0, n - j)]
        y = plate(_plate_table(10.5, 161), x * .5, dur, g, v, .95, lambda f: 6 / (1 + f / 2600), _crad, 0)
        # what climbs up follows the energy of what was put in
        en = np.convolve(np.repeat(np.add.reduceat(np.abs(x), np.arange(0, n, 480)), 480)[:n], np.exp(-np.arange(int(.5 * R)) / R / .16)[::48], "same"); en = pad(en, n); en = lp(en / en.max(), 5, 2); nz = g.standard_normal(n) * np.maximum(0, en) ** 2.2
        f, *_ = _plate_table(10.5, 161).T; f = f[f > 1500]; hiss = ring(nz * .008, f, 4.6 / (1 + f / 2700), _crad(f), dur, .5); return _done(k, "crash", y + hiss, v, tail=1.2, low=110)
    dur = 4.6 if "." not in k else min(d, 3) + .3; kill = env(_n(dur) // 48 + 2, (0, 0), (min(d, 3) / 48, 0), (min(d, 3) / 48 + .03 / 48, 60), (99, 60)) if "." in k else None
    y = plate(_plate_table(10.5, 161), blow(.5 * (.7 / max(v, .12)) ** .35 * _hand(g)[1] ** 1.6, g, .3), dur, g, v, g.uniform(.86, .99), lambda f: 6 / (1 + f / 2600), _crad, 140, kill, .55); y += pad(stick_wood(g), len(y)) * .5; return _done(k, "crash", _even(y) * (max(v, .7) / .7) ** -.35, v, tail=1.2 if "." not in k else .05, low=110)
def _crad(f): return (f / 2500) ** .65 / (1 + (380 / f) ** 2) / np.sqrt(1 + (f / 11000) ** 4)
def splash(m, d, v, g, k=""):
    """10 inch splash: a quick bright 'pshh', gone in a second. `.` choked after d."""
    dur = 1.7 if "." not in k else min(d, 1) + .2; kill = env(_n(dur) // 48 + 2, (0, 0), (min(d, 1) / 48, 0), (min(d, 1) / 48 + .02 / 48, 80), (99, 80)) if "." in k else None
    y = plate(_plate_table(20, 101), blow(.3 * (.7 / max(v, .12)) ** .35 * g.uniform(.9, 1.1), g, .3), dur, g, v, g.uniform(.93, .99), lambda f: 1.9 / (1 + f / 4200), lambda f: _crad(f) * (f / 3000) ** .15, 95, kill, .5); y += pad(stick_wood(g), len(y)) * .4; return _done(k, "splash", y, v, tail=.4, low=180)

# ------------------------------------------------------------------ hands and junk
@lru_cache(None)
def _zils(seed, N, lo, hi, modes): g = rng(seed); return [(np.sort(g.uniform(lo, lo * 1.35) * np.array([1, 1.52, 2.03, 2.41, 2.98, 3.55, 4.2, 5.1])[:modes] * np.exp(g.normal(0, .03, modes))), g.uniform(.4, 1, modes), g.uniform(-.7, .7)) for _ in range(N)]
def _jingle(n, starts, amps, table, g, t60, bounce=.62, first=.017, ms=.07, more=7):
    """Loose metal discs or balls: each start throws all of them, every one bounces a few times in its own rhythm."""
    out = np.zeros((n, 2))
    for f, a, pan in table:
        tt = []; aa = []
        for s, q in zip(starts, amps):
            t = s + abs(g.normal(0, .0035)); h = q * g.uniform(.4, 1.1); dt = first * g.uniform(.6, 1.5) * (.5 + q)
            for _ in range(more): tt.append(t); aa.append(h * g.choice([-1, 1])); t += dt; dt *= bounce * g.uniform(.85, 1.15); h *= bounce * g.uniform(.7, 1.1)
        out += stereo(ring(pulses(n, np.array(tt), np.array(aa), ms), f * g.uniform(.997, 1.003), t60 / (1 + f / 9000), a, n / R)[:, 0], pan)
    return hp(out, 1500, 2)
def tambourine(m, d, v, g, k=""):
    """Wooden tambourine with skin and eight pairs of jingles. Plain: struck with the fingers. `!` with the heel of the hand, big skin. `.` held, short. `~` shaken for d. `?` just a touch."""
    tab = _zils(301, 9, 2900, 4200, 7); 
    if "~" in k: r = 10.5 + 2 * v; N = max(2, int(d * r)); dur = d + .35; s = np.arange(N) / r + np.abs(g.normal(0, .006, N)); a = np.where(np.arange(N) % 2, .6, 1) * g.uniform(.75, 1.1, N); return _done(k, "tambourine", _jingle(_n(dur), s, a, tab, g, .26, ms=.075 * _soft(v)), v)
    dur = .28 if "." in k else .62; n = _n(dur); y = _jingle(n, [0, .03], [1, .35 if "." not in k else .1], tab, g, .07 if "." in k else .28, ms=.075 * _soft(v), more=4 if "." in k else 8) * .5; f, a, _ = skin(238, 3000, g.uniform(.4, .75), g.uniform(0, 6)); big = 2.4 if "!" in k else .3 if "?" in k else 1
    return _done(k, "tambourine", y + ring(blow(1.8 / (.6 + v * .6), g, .2), f, .16 / (1 + f / 900), a, dur, .2) * .9 * big * float(np.exp(g.normal(0, .3))), v)
def _beads(dur, rate, size, g, sp): n = _n(dur); return (g.random(n) < np.clip(rate * sp / R, 0, 1)) * np.exp(g.normal(0, size, n)) * g.choice([-1., 1.], n) * sp
def shaker(m, d, v, g, k=""):
    """A tin with dried beans and rice in it. One stroke per note; the beans land together, then trickle. `~` there and back within d, `!` hard and tight, `?` lazy. Good in quavers with accents."""
    ln = float(np.clip(d, .09, .3)); dur = (d if "~" in k else ln) + .12; n = _n(dur); t = np.arange(n) / R; w = .011 if "!" in k else .03 if "?" in k else .019
    st = lambda s, q: q * np.clip((t - s) / w, 0, 1) ** 2.2 * np.exp(-np.maximum(0, t - s - w) / (.024 + .012 * q)) + q * .1 * np.clip((t - s) / .01, 0, 1) * np.exp(-np.maximum(0, t - s) / .07)
    sp = st(0, 1) + (st(max(.07, d * .5) + g.normal(0, .004), .6) if "~" in k else 0); hard = _beads(dur, 5200, .8, g, sp); big = _beads(dur, 500, .5, g, sp) * 2.2; b = blow(.11 - .04 * v)
    f = np.array([1450, 2320, 3480, 4650, 6100, 7700, 9400, 11800]); f = f * g.uniform(.94, 1.06); y = ring(fftconvolve(hard, b)[:n], f, [.007, .006, .006, .005, .0045, .004, .0035, .003], np.array([.25, .4, .7, -.8, 1, -.9, .7, -.5]) * g.uniform(.65, 1.35, 8), dur, .35); y += ring(fftconvolve(big, blow(.4))[:n], [610, 980, 1520, 2350], [.018, .014, .011, .008], [.3, .4, .4, .4], dur, .3) * .5
    return _done(k, "shaker", y + fftconvolve(hard, b)[:n, None] * .25, v, low=900)
@lru_cache(None)
def _people(): g = rng(9); return [dict(f=g.uniform(820, 1750), q=g.uniform(.004, .009), pan=p, late=g.normal(0, .009), r=g.uniform(.6, 1.05), far=g.uniform(0, 1)) for p in (-.75, -.4, -.1, .2, .5, .8, 0)]
def _clap(p, v, g, n):
    """Two palms: an air pocket that is squeezed out (its resonance), skin on skin, and a bright snap where the fingers meet."""
    ft = p["f"] * g.uniform(.9, 1.12); N = 26; t = np.abs(g.normal(0, .0011, N)); x = pulses(n, t, g.uniform(-.35, 1, N), .14 - .05 * v) / 7; f = ft * np.array([.52, 1, 1.42, 2.1, 2.9, 4.1, 5.6, 7.4]); tq = p["q"] * np.array([1.6, 2.2, 1.5, 1.2, .9, .7, .55, .4]) * 1.5
    y = ring(x, f, tq, np.array([.5, 1.2, .8, .7, .55, .5, .35, .22]) * g.uniform(.75, 1.25, 8) * (.5 + .7 * v) ** (np.arange(8) / 5), n / R)[:, 0]; i = int((.0021 + .002 * p["far"]) * R); y[i:] += .2 * y[:-i]; return lp(y, 9500 - 3500 * p["far"], 1) * p["r"]
def claps(m, d, v, g, k=""):
    """Five or six people clapping, not quite together. `.` one person alone, `!` all seven, tight and hard, `?` two shy ones, `~` applause for d."""
    pp = _people(); 
    if "~" in k:
        dur = d + .3; n = _n(dur); out = np.zeros((n + R, 2))
        for i in range(14):
            p = dict(pp[i % 7], f=pp[i % 7]["f"] * g.uniform(.8, 1.25), pan=g.uniform(-.9, .9)); t = g.uniform(0, .18); r = g.uniform(3.6, 5.2)
            while t < d: y = _clap(p, v, g, 3600) * min(1, t / .3 + .4) * min(1, (d - t) / .4 + .15) * g.uniform(.6, 1); j = int(t * R); out[j:j + 3600] += stereo(y, p["pan"]); t += g.normal(1, .06) / r
        return _done(k, "claps", out[:n] * .6, v, low=380)
    who = [g.integers(7)] if "." in k else pp and list(range(7)) if "!" in k else list(g.permutation(7)[:2]) if "?" in k else list(g.permutation(7)[:6]); n = int(.2 * R); out = np.zeros((n + 4000, 2)); tt = [pp[i]["late"] * (.6 if "!" in k else 1) + g.normal(0, .0035) for i in who]; t0 = min(tt)
    for i, t in zip(who, tt): y = _clap(pp[i], v, g, n); j = int((t - t0) * R); out[j:j + n] += stereo(y, pp[i]["pan"] * .8)
    return _done(k, "claps", out * (1.6 if "." in k else 1.2 if "?" in k else 1), v, low=380)
def snaps(m, d, v, g, k=""):
    """Finger snaps: the finger lands in the ball of the thumb over a little hollow. Two people; `.` one."""
    n = int(.16 * R); out = np.zeros((n + 1000, 2))
    for i in range(1 if "." in k else 2):
        c = (2050, 2480)[i] * g.uniform(.95, 1.06); x = pulses(n, np.abs(g.normal(0, .0002, 9)), g.uniform(.5, 1, 9), .15 * _soft(v, .6)) / 5; y = ring(x, c * np.array([.44, 1, 1.63, 2.4, 3.3, 4.4]), [.012, .021, .013, .009, .006, .004], [.35, 1.2, .7, .5, .35, .2], n / R)[:, 0]; j = int(i * g.uniform(.001, .009) * R); y[90:] += .16 * y[:-90]; out[j:j + n] += stereo(y, (-.35, .4)[i])
    return _done(k, "snaps", out, v, low=700)
@lru_cache(None)
def _floor(): g = rng(44); f = np.sort(np.concatenate([[68, 83, 97, 121], g.uniform(130, 900, 46), g.uniform(900, 2600, 30)])); return f, .2 / (1 + f / 260), g.choice([-1, 1], len(f)) * g.uniform(.4, 1, len(f)) / (1 + (f / 330) ** 1.1)
def stomp(m, d, v, g, k=""):
    """Boots on a wooden floor over a hollow: heel, then the sole, boards that knock. Three people; `.` one foot, `!` everybody with both feet, `?` a tap of the toe."""
    f, t, a = _floor(); N = 1 if "." in k or "?" in k else 5 if "!" in k else 3; dur = .5; n = _n(dur); out = np.zeros((n, 2)); base = abs(g.normal(0, .002))
    for i in range(N):
        s = 0 if i == 0 else abs(g.normal(.006, .006)); toe = s + g.uniform(.009, .022); aw = a * np.cos(_u(f * 1.3 + i) * 3 + g.uniform(-.5, .5)); b = np.zeros(n); q = blow((3.4 if "?" not in k else 1.4) * (.7 / max(v, .15)) ** .3, g, .3); j = int(s * R); b[j:j + len(q)] += q; q = blow(5, g, .4); j = int(toe * R); b[j:j + len(q)] += q * .5
        y = ring(b, f, t, aw, dur, .3); cl = pulses(n, s + np.abs(g.normal(0, .0012, 8)), g.uniform(0, 1, 8), .25); y += ring(cl, np.array([740, 1310, 2150, 3300]) * g.uniform(.9, 1.1), [.02, .014, .01, .006], [.42, .5, .42, .28], dur, .2) * (.4 + v); out += stereo(y, (0, -.5, .5, -.8, .8)[i] * .6) * (1 if i == 0 else .7)
    return _done(k, "stomp", out, v, low=32, tail=.08)
def woodblock(m, d, v, g, k=""):
    """Slotted hardwood block. m gives the size, 72 to 96 (clip-clop with two of them; 76 and 81). `.` damped, `?` the soft side of the stick."""
    f0 = hz(float(np.clip(m, 64, 100))); q = .5 if "." in k else 1; ms = (.9 if "?" in k else .42) * (.7 / max(v, .12)) ** .25 * _hand(g)[1]; p = g.uniform(.7, 1.3, 7); p[0] = 1; f = f0 * np.array([1, 1.47, 2.09, 2.71, 3.62, 4.9, 6.4]); y = ring(blow(ms, g, .2), f, np.array([.085, .05, .038, .028, .02, .012, .008]) * q * (900 / f0) ** .5, np.array([1, .75, 1.0, .7, .55, .4, .25]) * p ** 1.6, .3, .2)
    return _done(k, "woodblock", y + ring(blow(.2, g, .6), [2900, 5200, 7600], [.006, .004, .003], [.2, .2, .12], .3) * v, v, m, low=300)
def cowbell(m, d, v, g, k=""):
    """Folded steel bell with a real cow's dent in it, thick stick on the mouth. `.` hand on it, `?` tip on the top (small, high). m moves the pitch around 68."""
    s = 2 ** ((float(np.clip(m, 58, 80)) - 68) / 12) if m >= 58 else 1; f = np.array([561, 846, 1138, 1497, 1732, 2316, 2741, 3377, 4123, 5010, 6240, 7650]) * s; a = np.array([1, .95, .3, .5, .35, .45, .3, .35, .25, .2, .12, .08]); a = a * g.uniform(.6, 1.4, 12) * (np.where(np.arange(12) < 2, .35, 1.4) if "?" in k else 1); t = np.array([.42, .36, .2, .22, .16, .14, .12, .1, .08, .06, .05, .04]) * (.28 if "." in k else 1)
    return _done(k, "cowbell", ring(blow(.55 * (.7 / max(v, .12)) ** .3 * g.uniform(.9, 1.1), g, .25), f, t, a, .55, .25) + ring(blow(.8), [1240, 2300], [.02, .012], [.3, .2], .55), v)
def _scrape(dur, d, ridges, g, shape, jit=.07):
    """Times and heights of a stick jumping from ridge to ridge while the hand moves."""
    u = (np.arange(ridges) + g.normal(0, jit, ridges)) / ridges; t = np.interp(u, shape[1], shape[0]) * d; sp = np.gradient(t); a = np.clip(np.median(sp) / np.maximum(sp, 1e-5), .2, 2.2) ** .6 * g.uniform(.65, 1.15, ridges); return t, a
def washboard(m, d, v, g, k=""):
    """Zinc washboard played with thimbles. Plain: a short stroke over the ridges. `~` a long scrape over d, `.` tap with the thimbles, `!` a tap and a stroke."""
    f = np.array([730, 1120, 1690, 2240, 2980, 3750, 4680, 5900, 7400, 9300]); t6 = np.array([.05, .045, .04, .032, .028, .022, .018, .014, .01, .007]); a = np.array([.3, .5, .7, 1, .9, 1, .8, .7, .45, .3]); ln = d if "~" in k else min(.11, max(.06, d * .7)); dur = (ln if "." not in k else 0) + .16; n = _n(dur); x = np.zeros(n)
    if "." not in k:
        for w in range(3): t, h = _scrape(dur, ln, int(17 + 60 * ln), g, ((0, .4, 1), (0, .33, 1)), .1); x += pulses(n, t + w * g.uniform(.0008, .003), h * (.55 if w else 1), .15 * _soft(v, .7))
        x *= .3
    if "." in k or "!" in k: x += pulses(n, np.abs(g.normal(0, .0016, 4)), g.uniform(.5, 1, 4), .16 * _soft(v, .7))
    return _done(k, "washboard", ring(x, f * g.uniform(.99, 1.01), t6, a * g.uniform(.55, 1.45, 10), dur, .4) + ring(x, [240, 390, 560], [.05, .04, .04], [.12, .16, .16], dur, .2), v, low=280)
def cajon(m, d, v, g, k=""):
    """Wooden box drum with wires behind the front. Plain: bass, palm in the middle. `!` slap at the top corner with wires, `?` finger tap, `.` muted knock."""
    slap = "!" in k; tap = "?" in k; dur = .45; n = _n(dur); f = np.array([84, 128, 176, 233, 302, 371, 455, 560, 690, 840, 1040, 1290, 1600, 2050, 2600, 3300]); lowg = .16 if slap else .3 if tap else 1; a = np.where(f < 200, lowg * np.array([1, .75, .45] + [0] * 13), (1.0 if slap or tap else .2) / (1 + (f / 900) ** .8)) * g.uniform(.75, 1.25, 16) ** 1.5 * np.where(np.arange(16) % 2, 1, -1); t = np.where(f < 200, .2, .09) / (1 + f / 1500) * (.5 if "." in k else 1)
    ms = (1.1 if slap else 1.5 if tap else 4.2) * (.7 / max(v, .12)) ** .3; y = ring(blow(ms, g, .25), f, t, a, dur, .25, tight(n, v, .03, .1)) + ring(pulses(n, np.abs(g.normal(0, .0012, 10)), g.uniform(-.2, 1, 10), .2) / 6, [1150, 1900, 2900, 4400, 6300], [.012, .01, .007, .005, .003], np.array([.5, .6, .5, .35, .2]) * (1 if slap else .4 if tap else .16), dur, .2); hs = np.array([ring(blow(max(1, ms * .6)), [176, 302, 455, 690], [.12, .1, .08, .05], g.uniform(.4, 1, 4), dur)[:, 0] for _ in range(3)])
    return _done(k, "cajon", y + (.8 if slap else .5 if tap else .35) * _wires(n, hs, v, g, 60 if slap else 22), v, low=35)
def tin(m, d, v, g, k=""):
    """An empty tin can hit with a spoon: thin walls, many close pairs of modes, a hollow inside. m (60 to 84) gives the size. `.` with beans in it, `!` it rolls a little after the blow."""
    s = 2 ** ((float(np.clip(m, 55, 90)) - 72) / 12) if m >= 55 else 1; f = np.array([612, 634, 903, 941, 1386, 1421, 1978, 2030, 2655, 2742, 3480, 3610, 4530, 5720, 7100, 9000]) * s; w = g.uniform(.4, 1, 16) * np.array([.5, .6, .8, .7, 1, .8, .9, .7, .8, .6, .6, .5, .45, .4, .25, .15]) * np.where(np.arange(16) % 3, 1, -1); t = .19 / (1 + f / 3800); dur = .5 if "!" in k else .34; n = _n(dur); x = pad(blow(.24 * (.7 / max(v, .12)) ** .3 * g.uniform(.9, 1.1), g, .3), n)
    if "!" in k: tt = .075 + np.cumsum(.07 * .74 ** np.arange(7) * g.uniform(.85, 1.15, 7)); x += pulses(n, tt, .4 * .74 ** np.arange(7) * g.uniform(.7, 1.1, 7), .3)
    y = ring(x, f, t, w, dur, .35) + ring(x, 430 * s, .05, .8, dur)
    if "." in k: b = pulses(n, np.abs(g.normal(.012, .022, 40)), g.standard_exponential(40) * .16, .2); y += ring(b, f, t * .25, w, dur, .4)
    return _done(k, "tin", y, v, low=280)
def pots(m, d, v, g, k=""):
    """Kitchen pots hit with a wooden spoon; m gives the pitch, 57 to 88. Dented, so each note beats slowly. `.` hand on the rim, `!` a metal spoon, `~` roll for d."""
    if "~" in k: return _roll(lambda t, a, i: pots(m, d, max(.05, v * a * .8), g, ""), d, 13, g, v)
    kg = rng(500 + int(round(m))); f0 = float(hz(m)); r = np.array([1, 1.0045, 2.32, 2.345, 2.92, 3.9, 3.94, 5.63, 7.2, 9.4]) ; r[2:] *= np.exp(kg.normal(0, .025, 8)); a = np.array([1, .16, .3, .16, .22, .24, .14, .16, .1, .06]) * np.concatenate([[1, 1], g.uniform(.6, 1.35, 8)]); f = f0 * r; t = np.minimum(1.9, 1.5 * (440 / f0) ** .4) / (1 + (f / 2600) ** 1.1) * kg.uniform(.85, 1.15) * (.18 if "." in k else 1); hard = "!" in k
    dur = float(np.clip(t.max() * 1.05, .3, 1.8)); y = ring(blow((.3 if hard else .85) * (.7 / max(v, .12)) ** .28 * g.uniform(.9, 1.1), g, .15), f, t, a, dur, .3); y += ring(blow(.7, g, .3), [480, 910, 1680, 2900], [.03, .022, .014, .008], [.16, .2, .16, .1], dur) * (1.3 if not hard else .4); return _done(k, "pots", y, v, m, tail=.15)
def sleigh(m, d, v, g, k=""):
    """A strap with two dozen small round bells, each with a steel ball inside. Plain: one shake. `~` keeps jingling for d, `.` short, `?` barely moved."""
    tab = [(np.concatenate([f, f[:1] * 2.93, f[:1] * 3.71, f[1:2] * 3.3]), np.concatenate([a, [.75, .7, .6]]), p) for f, a, p in _zils(302, 13, 2700, 5200, 3)]
    if "~" in k: N = max(2, int(d * 8.4)); s = np.arange(N) / 8.4 + np.abs(g.normal(0, .008, N)); a = np.where(np.arange(N) % 2, .55, 1) * g.uniform(.7, 1.1, N); dur = d + .5
    else: s = [0, g.uniform(.035, .06)]; a = [1, .25 if "." in k else .5]; dur = .35 if "." in k else .7
    return _done(k, "sleigh", _jingle(_n(dur), s, a, tab, g, .16 if "." in k else .42, .66, .014, .06 * _soft(v, .6), 9), v, low=300)
def castanets(m, d, v, g, k=""):
    """A pair of hardwood shells. Plain: one clack (it is always two shells, a hair apart). `~` trill for d, `!` both hands."""
    f = np.array([1180, 1430, 2260, 2790, 3650, 4900, 6700]); t = np.array([.03, .028, .02, .017, .012, .008, .005]); hits = [(0, 1)] if "~" not in k else [(i / 15 + g.normal(0, .003) * (i > 0), g.uniform(.6, 1) * (1 if i % 4 == 0 else .7)) for i in range(max(2, int(d * 15)))]; dur = hits[-1][0] + .14; n = _n(dur); out = np.zeros((n, 2))
    for c in range(2 if "!" in k else 1):
        x = np.zeros(n)
        for s, q in hits: x += pulses(n, [s + .004 * c, s + .004 * c + g.uniform(.0012, .003), s + g.uniform(.009, .014)], [q, q * g.uniform(.4, .8), q * .15], .22 * (.7 / max(v, .12)) ** .3)
        out += stereo(ring(x, f * (1 + .09 * c) * g.uniform(.985, 1.015), t, np.array([1, .7, .8, .6, .5, .35, .2]) * g.uniform(.75, 1.25, 7), dur)[:, 0], -.3 + .6 * c)
    return _done(k, "castanets", out, v, low=700)
def guiro(m, d, v, g, k=""):
    """Dried gourd with notches and a stick: long stroke over d. `.` a short flick, `~` there and back."""
    ln = float(min(.07, d)) if "." in k else max(.09, d * .82); dur = ln + .1; n = _n(dur); f = np.array([520, 1080, 1750, 2480, 3300, 4600, 6300, 8200]); t6 = np.array([.022, .02, .016, .012, .009, .006, .004, .003])
    if "~" in k: t1, a1 = _scrape(dur, ln * .55, int(10 + 48 * ln), g, ((0, .5, 1), (0, .36, 1))); t2, a2 = _scrape(dur, ln * .4, int(8 + 40 * ln), g, ((0, .5, 1), (0, .6, 1))); t = np.concatenate([t1, t2 + ln * .6]); a = np.concatenate([a1, a2 * .75])
    else: t, a = _scrape(dur, ln, int(9 + 62 * ln), g, ((0, .6, 1), (0, .42, 1)))
    x = pulses(n, t, a, .24 * _soft(v, .7)) + pulses(n, t + g.uniform(.0006, .0016, len(t)), a * -.35, .15); return _done(k, "guiro", ring(x, f * g.uniform(.98, 1.02), t6, np.array([.45, .8, .9, 1, .9, .7, .5, .3]) * g.uniform(.85, 1.15, 8), dur, .3), v, low=420)
def framedrum(m, d, v, g, k=""):
    """Big frame drum, thin goat skin on a wooden ring. Plain: thumb near the middle, 'doum'. `!` slap, `.` finger at the rim, 'tek', `~` rubbed roll for d, `?` soft fingers."""
    if "~" in k: return _roll(lambda t, a, i: framedrum(m, .2, max(.05, v * a * .75), g, "?"), d, 15, g, v)
    slap = "!" in k; tek = "." in k; dur = .55 if tek or slap else 1.1; rho = g.uniform(.8, .92) if tek else g.uniform(.3, .5) if slap else g.uniform(.3, .48); f, a, mm = skin(92, 3800, rho, g.uniform(0, 6.28), p=.98, rise=1.0); a = a * np.where(mm + f / 1e4 < .01, .25 if tek or slap else 1, 1); t = np.where(mm == 0, .42, .75) / (1 + f / 420) * (.4 if slap else 1); ms = (.7 if tek else .9 if slap else 3.2) * (.7 / max(v, .12)) ** .28 * g.uniform(.92, 1.08)
    y = ring(blow(ms, g, .25), f, t, a, dur, .25, tight(_n(dur), v, .11, .3)) + ring(blow(ms * .5, g, .6), [640, 1210, 1980, 3200], [.03, .02, .014, .008], np.array([.3, .35, .35, .2]) * (.2 if not (slap or tek) else .9), dur, .2); return _done(k, "framedrum", y, v, tail=.15, low=35)
def taiko(m, d, v, g, k=""):
    """Big barrel drum, thick skin, heavy wooden sticks. m 28 to 45 (33 is home). `.` the wooden rim, 'ka'. `!` both sticks, not quite together. `~` roll that grows over d."""
    if "~" in k: return _roll(lambda t, a, i: taiko(m, d, max(.05, v * a * .85), g, ""), d, 9.5, g, v, grow=.6)
    dur = 1.5; n = _n(dur)
    if "." in k: return _done(k, "taiko", ring(blow(.6, g, .2), np.array([395, 712, 1130, 1660, 2390, 3300]) * g.uniform(.98, 1.02), [.09, .07, .05, .035, .025, .015], [.5, .9, .8, .6, .4, .25], .4, .3), v, m)
    f1 = hz(float(np.clip(m, 26, 50)) if m < 55 else 33.); y = np.zeros((n, 2))
    for c in range(2 if "!" in k else 1):
        f, a, mm = skin(f1, 2600, g.uniform(.05, .3), g.uniform(0, 6.28), p=.96, rise=1.06, monop=.7); t = np.where(mm == 0, .75, .95) / (1 + (f / 190) ** 1.1); ms = 2.8 * (.7 / max(v, .12)) ** .25 * g.uniform(.92, 1.08); x = np.concatenate([np.zeros(int(c * g.uniform(.004, .012) * R)), blow(ms, g, .25)]); y += ring(x, f, t, a, dur, .2, tight(n, v, .13, .4)) * (.8 if c else 1)
        y += ring(np.concatenate([np.zeros(len(x) - int(ms * 48)), blow(.6, g, .4)]) if c else blow(.6, g, .4), [330, 540, 860, 1430, 2200, 3300], [.09, .07, .05, .025, .014, .008], np.array([.1, .13, .15, .2, .16, .1]) * (.3 + v), dur, .4)
    return _done(k, "taiko", y, v, m, tail=.3, low=24)
def timpani(m, d, v, g, k=""):
    """Kettledrums, tuned: MIDI 38 to 60. Felt sticks. `~` roll over d (add `!` to make it a crescendo), `.` hand on the skin after d, `!` harder sticks."""
    m = float(m); f1 = float(hz(m)); r = np.array([1, 1.504, 1.985, 2.44, 2.895, 3.33, .845, 1.73, 2.2, 2.68, 3.8, 4.25]); T0 = np.array([3.4, 2.9, 2.3, 1.8, 1.3, 1, .35, .5, .8, .6, .7, .5]) * (110 / f1) ** .4; w = np.array([1, .72, .42, .27, .17, .1, .55, .25, .16, .1, .07, .05]); hard = 1.8 if "!" in k and "~" not in k else 1; dur = 2.6 if "~" not in k else d + 1.8
    if "." in k: dur = min(dur, d + .35)
    n = _n(dur); x = np.zeros((2, n)); 
    if "~" in k:
        rate = 11.5 + (f1 - 70) / 30; s = 0.0; i = 0
        while s < d: u = s / d; q = blow(5.5 - 2 * v, g, .1) * ((.25 + .85 * u ** 1.4) if "!" in k else .85 + .15 * np.sin(np.pi * u)) * g.uniform(.82, 1.12) * .34; j = int(s * R); q = q[:n - j]; x[i % 2, j:j + len(q)] += q; s += g.normal(1, .07) / rate; i += 1
    else: q = blow(6.0 / hard * (.7 / max(v, .12)) ** .35 * g.uniform(.92, 1.08), g, .15); x[0, :len(q)] = q
    y = np.zeros((n, 2)); b = tight(n, v, .006, .5)
    for c in range(1 if "~" not in k else 2): p = 1 + g.normal(0, .13, 12); p[6] *= g.uniform(.5, 1.2); p[0] = 1; y += ring(x[c], f1 * r, T0, w * p, dur, .3, b)
    x0 = x.sum(0); y += ring(fftconvolve(x0, blow(1.2))[:n], [340, 520, 810, 1300], [.06, .05, .03, .018], np.array([.2, .2, .2, .15]) * (.2 + .5 * v) * hard, dur, .3)
    if "." in k: y = let_go(y, d, .18)
    return _done(k, "timpani", y, v, m, tail=.6 if "." not in k else .04, low=30)
def anvil(m, d, v, g, k=""):
    """Blacksmith's anvil: hard, high, very long. m around 84 moves it. `.` damped, `?` the hammer bounces off lightly."""
    s = 2 ** ((float(np.clip(m, 72, 96)) - 84) / 12) if m >= 72 else 1; f = np.array([1046, 1893, 2718, 3127, 4215, 5290, 6480, 7930, 9600, 11800]) * s; t = np.array([1.5, 1.9, 1.7, 1.5, 1.3, 1, .7, .5, .35, .22]) * (.1 if "." in k else 1); a = np.array([.35, .8, 1, .6, .8, .55, .5, .35, .25, .15]) * g.uniform(.6, 1.35, 10); dur = .4 if "." in k else 1.9; n = _n(dur); x = pad(blow(.13 * (.7 / max(v, .12)) ** .25, g, .2), n); tt = [.09 * g.uniform(.9, 1.1), .15 * g.uniform(.95, 1.05)]
    if "?" in k: x = x + pulses(n, tt, [.35, .15], .16)
    f = np.concatenate([f, f * (1 + .0011 * (1 + _u(f)))]); y = ring(x, f, np.tile(t, 2), np.concatenate([a, a * .4]), dur, .35) + ring(blow(1.2), [180, 310, 540], [.06, .05, .04], [.3, .35, .3], dur); return _done(k, "anvil", y, v, tail=.5)

# ------------------------------------------------------------------ pitched bars, plates, tongues and tubes
_FF = np.array([4.730, 7.853, 10.996, 14.137, 17.279])
def _barmodes(x):
    """How much a blow at place x (0 to 1 along a free bar) feeds each mode: the second one stands still in the middle."""
    e = x - .5; return np.array([1, 1, 1, 1, 1.]) * np.array([np.cos(4.73 * e) if i % 2 == 0 else np.sin(_FF[i] * e) for i in range(5)]) * np.array([1, 1, .8, .8, .7])
def _key(m, seed, c=1.3): """Each bar is filed by hand: a fixed small mistune."""; return 2 ** (rng(seed * 1000 + int(round(m * 10))).uniform(-c, c) / 1200)
def _tremolo(fn, m, d, v, g, rate):
    return _roll(lambda t, a, i: fn(m, .1, max(.05, v * a * .85), g, "r"), max(d, .08), rate * g.uniform(.95, 1.05), g, v)
def marimba(m, d, v, g, k=""):
    """Rosewood bars over tubes, yarn mallets: 36 to 96, best 45 to 84. Warm, round; the low end is a bass instrument. `~` roll for d, `!` harder mallet, `.` dead stroke. Rings by itself, d does not matter."""
    if "~" in k: return _tremolo(marimba, m, d, v, g, 11 + (m - 48) / 12)
    f0 = float(hz(m)) * _key(m, 1); x = .5 + g.normal(0, .055); s = _barmodes(x); r = np.array([1, 3.94, 9.3, 16.2, 24]); t1 = float(np.interp(m, [36, 48, 60, 72, 84, 96], [2.6, 1.9, 1.15, .6, .3, .16])); t = t1 * np.array([1, .3, .13, .07, .05]); w = np.array([1, .5, .55, .35, .2]) * s; w[1] = 1.0 + .9 * s[1]; dead = .16 if "." in k else 1
    ms = float(np.interp(m, [36, 60, 96], [3.0, 1.35, .5])) * (.55 if "!" in k else 1) * _soft(v, .6) * g.uniform(.93, 1.07); dur = max(.18, t1 * 1.1) * (.4 if "." in k else 1); y = ring(blow(ms, g, .08), f0 * r, t * dead, w, dur, .12) + ring(blow(ms), f0 * 1.0025, t1 * .35 * dead, .28, dur) + ring(blow(ms * .4, g, .4), [310, 545, 930, 1580, 2700], [.035, .028, .02, .013, .008], np.array([.22, .3, .28, .22, .14]) * (.15 + 1.5 * v), dur); return _done(k, "marimba", y, v, m, tail=.08)
def xylophone(m, d, v, g, k=""):
    """Hard wooden bars undercut to 1 : 3, over tubes: 65 to 108. Dry, bony, funny: a wooden tock with a hollow note in it. `~` roll, `?` rubber mallets, `.` stopped."""
    if "~" in k: return _tremolo(xylophone, m, d, v, g, 14)
    kg = rng(2200 + int(round(m))); f0 = float(hz(m)) * _key(m, 2); s = _barmodes(.5 + g.normal(0, .06)); side = g.normal(0, .5); t1 = float(np.interp(m, [65, 77, 89, 101, 108], [.75, .48, .27, .15, .11])); ms = float(np.interp(m, [65, 108], [.31, .075])) * (2.4 if "?" in k else 1) * _soft(v, .55) * g.uniform(.85, 1.17); dur = max(.18, t1 * 1.1); q = .25 if "." in k else 1
    r = np.array([1, 3.0 * 2 ** (kg.normal(0, 9) / 1200), 6.15 * 2 ** (kg.normal(0, 25) / 1200), 10.3, 15.3, 21.2, 1.98, 4.55]); r[6:] *= np.exp(kg.normal(0, .03, 2)); w = np.array([1, 1.2 + .8 * s[1], 2.4 * abs(s[2]) + .8, 1.7 + .5 * s[3], 1.3, 1.0, .10 * side, .5 * side])   # the last two: the bar twists when it is not hit on its middle line
    bar = ring(blow(ms, g, .1), f0 * r, t1 * q * np.array([1, .8, .42, .22, .13, .09, .3, .2]), w, dur, .12); tt = .1 * (700 / f0) ** .4
    tube = ring(bar.mean(1), f0 * np.array([1.0011, 3.03]), [tt, tt * .5], np.array([.45, .25]) * 13.8 / (tt * np.array([1, .5]) * R), dur, .1)   # a closed tube under each bar: sounds a moment later, a little beside the bar
    tock = ring(blow(.26 * _soft(v, .3), g, .4), np.array([275, 455, 820, 1240, 1980, 2900, 4400]) * g.uniform(.985, 1.015), [.045, .04, .03, .024, .016, .011, .007], np.array([.35, .6, .9, 1.0, .9, .75, .5]) * g.uniform(.75, 1.25, 7), dur, .2)
    return _done(k, "xylophone", bar + tube + tock * (.3 + 1.1 * v) * .8, v, m, tail=.05)
def glock(m, d, v, g, k=""):
    """Glockenspiel, small steel bars and a brass mallet: 77 to 108. Real glitter above 8 kHz; on top of a tune, few notes. `?` rubber mallet, `.` damped after d."""
    kg = rng(3300 + int(round(m))); f0 = float(hz(m)) * _key(m, 3, 1.0); s = _barmodes(.5 + g.normal(0, .08)); side = g.normal(0, .5); t1 = float(np.interp(m, [77, 89, 101, 108], [4.2, 3.0, 1.7, 1.2])); dur = min(2.8, t1) if "." not in k else d + .2; ms = (.3 if "?" in k else .055) * _soft(v, .6) * g.uniform(.85, 1.17)
    r = np.array([1, 1.0009, 2.756, 2.768, 5.404, 8.933, 13.34, 18.64, 3.61, 7.3]); r[2:] *= np.exp(kg.normal(0, .004, 8)); w = np.array([1, .3, .8 + .5 * s[1], .25, .75 * abs(s[2]) + .3, .55 + .2 * s[3], .45, .35, .6 * side, .5 * side])
    y = ring(blow(ms, g, .1), f0 * r, t1 * np.array([1, .8, .55, .4, .32, .2, .12, .08, .2, .12]), w, dur, .25) + ring(blow(.09, g, .5), [3100, 5600, 8400, 11300, 14200], [.01, .009, .008, .007, .005], np.array([.2, .25, .3, .28, .2]) * (.2 + v) * (.2 if "?" in k else 1), dur, .4); y = let_go(y, d, .1) if "." in k else y; return _done(k, "glock", y, v, m, tail=.5 if "." not in k else .03)
def celesta(m, d, v, g, k=""):
    """Felt hammers on steel plates over little wooden boxes: 60 to 103. Bell on top, round wooden belly below; rings while held, then a felt damper you can just hear. Lullabies, magic, snow."""
    kg = rng(4400 + int(round(m))); f0 = float(hz(m)) * _key(m, 4, 1.0); t1 = float(np.interp(m, [60, 72, 84, 96, 103], [3.2, 2.6, 1.8, 1.1, .8])); d1 = max(d, .15); dur = min(d1 + .35, t1 * 1.1); ms = float(np.interp(m, [60, 103], [.55, .10])) * _soft(v, .65) * g.uniform(.88, 1.13); n = _n(dur)
    r = np.array([1, 2 ** (kg.uniform(1.1, 2.0) / 1200), 2.756, 2.768, 5.404, 8.933, 3.9]); r[2:] *= np.exp(kg.normal(0, .006, 5)); w = np.array([1, .38, .72, .25, 1.8, 1.8, .3 * g.uniform(-1, 1)]); w[2:] *= g.uniform(.7, 1.3, 5)
    y = ring(blow(ms, g, .05), f0 * r, t1 * np.array([1, .9, .6, .5, .26, .14, .2]), w, dur, .15)
    hi = f0 * np.array([5.404, 8.933, 13.34, 18.64, 24.8, 31.9, 39.7]); y += ring(blow(.075 * _soft(v, .6), g, .3), hi, np.minimum(.22, t1 * .5 / (1 + (hi / 2500) ** 1.2)), np.array([.10, .16, .2, .2, .18, .15, .12]) * g.uniform(.6, 1.4, 7) * (.12 + 1.1 * v), dur, .45)   # the wooden core behind the felt: short, bright
    y += ring(blow(1.2, g, .3), [262, 432, 712, 1252], [.05, .042, .03, .02], np.array([.3, .4, .4, .32]) * g.uniform(.8, 1.2, 4) * (.5 + .7 * v), dur, .25); y = let_go(y, d1, .3)
    i = _n(d1)
    if i < n - 600: z = pulses(n - i, g.uniform(0, .022, 26), g.uniform(-.4, 1, 26), .5) / 8; y[i:] += ring(z, [240, 520, 980, 1900, 3300], [.03, .025, .018, .01, .006], [.10, .12, .10, .08, .05], (n - i) / R, .2)[:n - i]
    return _done(k, "celesta", y, v, m, tail=.05)
def musicbox(m, d, v, g, k=""):
    """Steel comb plucked by the pins of a turning drum, in a small wooden box: 60 to 100. Up to 4 cents out of tune, up to 8 thousandths late, as pins are; a scrape and a tick before the note, its neighbours rattle along. Rings by itself."""
    kg = rng(5500 + int(round(m))); f0 = float(hz(m)) * _key(m, 5, 3.6); t1 = float(np.interp(m, [60, 72, 84, 100], [2.8, 2.2, 1.5, .8])); dur = min(2.4, t1 * 1.05); n = _n(dur); late = float(np.clip(kg.uniform(0, .004) + g.uniform(0, .004), 0, .008)); lift = .003 * g.uniform(.7, 1.4); x = np.zeros(_n(.03)); b = blow((.10 + .08 * (1 - v)) * g.uniform(.85, 1.2)); i = _n(late + lift); x[i:i + len(b)] += b
    e = pulses(len(x), late + lift * np.sort(g.uniform(0, .9, 5)), g.uniform(.3, 1, 5) * np.array([.5, .7, .8, .9, 1]) * g.choice([-1, 1], 5), .08) * .09   # the pin drags along the tooth, then lets it snap
    r = np.array([1, 2 ** (kg.uniform(1.2, 2.0) / 1200), 6.267, 6.30, 17.55, 34.4]); r[2:] *= np.exp(kg.normal(0, .012, 4)); w = np.array([1, .4, .62, .25, 1.4, 1.2]); w[2:] *= g.uniform(.7, 1.3, 4)
    y = ring(x + e, f0 * r, t1 * np.array([1, .85, .45, .4, .15, .08]), w, dur, .2) + ring(x + e, [262, 340, 590, 960, 1250, 1720, 3150, 5200, 8300, 11200], [.06, .055, .045, .035, .03, .022, .012, .009, .008, .006], np.array([.1, .14, .22, .22, .18, .16, .2, .2, .2, .16]) * g.uniform(.75, 1.25, 10), dur, .35)
    nb = np.array([-5, -3, -2, 2, 3, 5, 7]); ff = f0 * 2 ** (nb / 12); t2 = np.array([0, .006, .013, .021]) + late + lift + g.uniform(0, .003, 4); y += ring(pulses(n, t2, [.5, .4, -.3, .2], .1), np.concatenate([ff * 6.27, [3900, 6700]]), np.concatenate([np.full(7, .09), [.02, .012]]), np.concatenate([g.uniform(.02, .10, 7), [.14, .12]]), dur, .5)   # the comb: neighbours answer
    return _done(k, "musicbox", y, v, m, tail=.4)
def kalimba(m, d, v, g, k=""):
    """Thumb piano on a hollow box, with rings on the tongues that buzz when it is played hard: 48 to 88. `.` damped by the thumb, `?` without nail."""
    f0 = float(hz(m)) * _key(m, 6, 2.0); t1 = float(np.interp(m, [48, 60, 72, 88], [1.7, 1.4, .95, .5])) * (.25 if "." in k else 1); dur = t1 * 1.05 + .05; n = _n(dur); x = blow((1.0 if "?" in k else .36) * _soft(v, .7), g, .1); y = ring(x, f0 * np.array([1, 5.62, 14.9]), t1 * np.array([1, .2, .06]), [1, .3 * g.uniform(.7, 1.3), .15], dur, .1, tight(n, v, .0015, .15))
    h = y[:, 0]; ac = np.abs(np.diff(h, 2)).max() + 1e-9; q = 5 * vel(v); bz = _rattle((h / ac * q)[None], np.zeros(3), np.array([.01, .013, .017]), np.array([.3, .4, .5]), np.ones(3), np.array([0, 1, 0]), np.array([1.6, 2.2, 1.9]))
    buzz = ring(bz.sum(0), [2350, 3400, 4750, 6600], [.012, .01, .007, .005], np.array([.5, .7, .5, .3]) * .012 / q, dur, .3); return _done(k, "kalimba", y + buzz + ring(x, [172, 265, 420, 760, 1300], [.07, .06, .045, .03, .015], [.2, .18, .12, .1, .08], dur, .2), v, m, tail=.08)
def vibes(m, d, v, g, k="", motor=5.2, depth=.38):
    """Vibraphone: aluminium bars, turning discs in the tubes (motor in Hz, 0 for off), 53 to 89. Held for d, then the pedal. `!` hard cord mallets, `.` pedal up."""
    f0 = float(hz(m)) * _key(m, 7, 1.0); t1 = float(np.interp(m, [53, 65, 77, 89], [9, 7, 4.5, 2.6])); dur = min(d + (.12 if "." in k else .45), 6.5); s = _barmodes(.5 + g.normal(0, .05)); ms = float(np.interp(m, [53, 89], [.95, .45])) * (.5 if "!" in k else 1) * _soft(v, .6) * g.uniform(.93, 1.07); w = np.array([1, .6 + .6 * s[1], .3 * abs(s[2]) + .08])
    a = ring(blow(ms, g, .06), f0 * np.array([1, 1.0004]), [t1, t1 * .8], [1, .15], dur); b = ring(blow(ms, g, .06), f0 * np.array([3.98, 9.9]), [t1 * .25, t1 * .07], w[1:], dur, .3); n = len(a); ph = g.uniform(0, 6.28); lfo = 1 - depth * (motor > 0) * (.5 + .5 * np.sin(2 * np.pi * motor * g.uniform(.99, 1.01) * np.arange(n) / R + ph)) 
    y = (a.T * lfo).T + b + ring(blow(ms * .6, g, .3), [420, 760, 1350], [.02, .015, .01], [.16, .2, .17], dur); return _done(k, "vibes", let_go(y, d, .1 if "." in k else .4), v, m, tail=.05)
def bells(m, d, v, g, k=""):
    """Tubular bells, rawhide hammer on the cap: 60 to 79. The heard note is a missing one, an octave under the fourth mode, so give them space: one note a bar. `.` pedal damper after d."""
    kg = rng(6600 + int(round(m))); f0 = float(hz(m)) * _key(m, 8, 1.0); i = np.arange(1, 17); r = 2 * ((2 * i + 1) / 9.) ** 2 * (1 - .004 * np.maximum(0, i - 5)); t = np.array([5, 7.5, 8, 7, 5.5, 4, 2.9, 2.1, 1.5, 1.1, .85, .65, .5, .4, .32, .26]) * (400 / f0) ** .3; w = np.array([.1, .22, .5, 1, .95, .75, .5, .36, .27, .2, .15, .11, .08, .06, .05, .04]) * g.uniform(.8, 1.2, 16); f = f0 * r; f2 = f * (1 + .0007 * (1.5 + _u(f))); ff = np.concatenate([f, f2]); dur = 5.2 if "." not in k else min(d, 5) + .4
    y = ring(blow(.36 * _soft(v, .5) * g.uniform(.88, 1.13), g, .1), ff, np.tile(t, 2), np.concatenate([w, w * .35]), dur, .25); hi = np.arange(16) > 5; y += ring(blow(.09 * _soft(v, .5), g, .3), f[hi], t[hi] * .8, w[hi] * .3 * (.2 + v), dur, .4)   # the hard edge of the hammer
    y += ring(blow(.7, g, .4), [690, 1240, 2150, 3900], [.03, .02, .014, .008], np.array([.25, .3, .25, .15]) * (.5 + v), dur); y = let_go(y, d, .3) if "." in k else y; return _done(k, "bells", y, v, m, tail=1.6 if "." not in k else .05)
def _hammer(mh, K, p, Z, v0, back, refl, n, os, R):
    """Felt hammer on strings (wave impedance Z): the force pulse. Harder is shorter and sharper because felt stiffens. The wave comes back from the near end after `back` seconds."""
    dt = 1.0 / (R * os); y = 0.0; vy = v0; s = 0.0; F = np.zeros(n * os); D = max(1, int(back / dt)); out = np.zeros(n)
    for i in range(n * os):
        c = y - s; f = K * c ** p if c > 0 else 0.0; f = min(f, mh * v0 / dt * .2); F[i] = f; vs = f / (2 * Z) - (refl * F[i - D] / (2 * Z) if i >= D else 0.0); s += vs * dt; vy -= f / mh * dt; y += vy * dt; out[i // os] += f / os
    return out
@lru_cache(None)
def _board():
    """Soundboard of one particular old upright: its peaks and holes, the same for every key."""
    g = rng(1911); f = np.sort(np.concatenate([[74, 98, 131, 163, 204], g.uniform(220, 1200, 30), g.uniform(1200, 3500, 14)])); lf = np.linspace(np.log(25), np.log(20000), 90); c = np.convolve(g.normal(0, 1, 94), [.25, .5, .75, .5, .25], "same")[2:92]; return f, .16 / (1 + f / 500), g.choice([-1, 1], len(f)) * g.uniform(.4, 1, len(f)) / (1 + (f / 500)), lf, c * 1.7
def piano(m, d, v, g, k="", sour=1.0):
    """Old upright in a tavern: 24 to 103. Felt hammers, two or three strings per key that do not quite agree, stiff strings, a boxy soundboard, wooden key noise. Held for d, then the damper (`~` pedal: rings on).
    `.` very short, `!` struck. Low octaves for bass, tenths and vamps in the middle. sour=1 lived-in, 4 is honky(), 0 freshly tuned."""
    m = float(m); f1 = float(hz(m)); kg = rng(7000 + int(round(m))); B = float(np.exp(np.interp(m, [21, 33, 45, 57, 69, 81, 93, 105], np.log([6e-4, 2.6e-4, 1.8e-4, 3e-4, 7.5e-4, 2.2e-3, 7e-3, 2e-2])))); f1 *= 2 ** (float(np.interp(m, [21, 36, 48, 72, 90, 105], [-9, -2.5, -.5, .5, 3.5, 11])) / 1200)
    N = int(min(70, np.sqrt(max(1, 13000 / f1)) * 8, 14500 / f1)) + 1; n = np.arange(1, N + 1); f = f1 * n * np.sqrt((1 + B * n * n) / (1 + B)); f, n = f[f < 15000], n[f < 15000]; S = 1 if m < 31 else 2 if m < 47 else 3
    v0 = .45 + 4.6 * v ** 1.6 * (1.25 if "!" in k else 1) * g.uniform(.92, 1.08); mh, K, p, Z = (np.exp(np.interp(m, [36, 60, 96], np.log(q))) for q in ([.0068, .0040, .0024], [7e9, 3.6e11, 7e13], [2.6, 3.0, 3.5], [3.7, 4.1, 3.9])); b = float(np.interp(m, [30, 60, 100], [.125, .12, .075])) ; x = _hammer(mh, K, p, Z, v0, 2 * b / (2 * f1), .85, int(.009 * R), 8, float(R)); x /= x.sum() ** .5 * .09 * v0 ** .5 * 6
    T1 = float(np.interp(m, [24, 36, 48, 60, 72, 84, 96, 103], [15, 13, 10.5, 8, 5.4, 3, 1.4, .9])); fr, tr, ar, lf, cb = _board(); dk = 1 + (f / 1500) ** .9 * (1.2 + (m < 45) * .6); t = T1 * (dk[0] / dk) ** .9 * np.exp(kg.normal(0, .16, len(f))); w = np.abs(np.sin(np.pi * n * (b + g.normal(0, .0012)))) ; w = np.maximum(w, .05) * 10 ** (np.interp(np.log(f), lf, cb) / 20) / (1 + (95 / f) ** 2) / np.sqrt(1 + (f / 5200) ** 3)
    rel = .06 if "." in k else .16 + .16 * max(0, (55 - m) / 30); hold = min(d, 5.5) if "~" not in k else min(d + 2.5, 6); dur = min(hold + rel * 1.3, T1 * 1.2 + .1); det = kg.normal(0, 1, S) * .85 * sour + np.linspace(-1, 1, S) * 1.1 * sour * (S > 1) if S > 1 else np.zeros(1); det = det - det.mean(); ff = []; tt = []; aa = []
    for i in range(S): c = 2 ** (det[i] / 1200); ff += [f * c]; tt += [t * (.75, 2.2, 1.3)[i] if S > 1 else t]; aa += [w * (1, .62, .8)[i] * g.uniform(.82, 1.18) / (1, 1.62, 2.42)[S - 1]]
    if S == 1: ff += [f * 1.0004]; tt += [t * .3]; aa += [w * .7]
    y = ring(x, np.concatenate(ff), np.concatenate(tt), np.concatenate(aa), dur, .16); y = let_go(y, hold, rel) if m < 91 else y
    y += ring(blow(2.6, g, .3), fr, tr, ar * g.uniform(.7, 1.3, len(fr)), dur, .4) * (.05 + .10 * v) * (1.6 if m > 80 else 1)
    if len(y) > (hold + .02) * R: z = ring(blow(3.5, g, .4), fr[:26], tr[:26] * .6, ar[:26], dur - hold, .3) * .012; i = len(y) - len(z); y[i:] += z   # key and damper fall back
    return _done(k, "piano", stereo(y, float(np.clip((m - 60) / 90, -.35, .35))), v, m, tail=.03, low=30)
def honky(m, d, v, g, k=""):
    """The same piano after thirty years of beer: strings up to 15 cents apart. Ragtime, saloon, chase scenes."""
    return piano(m, d, v, g, k, sour=5.0)

# ------------------------------------------------------------------ everything in one hand
KIT = {35: (kick, "~"), 36: (kick, ""), 37: (snare, "."), 38: (snare, ""), 39: (claps, ""), 40: (snare, "!"), 41: (tom, 41), 42: (hat, ""), 43: (tom, 43), 44: (hat, "."), 45: (tom, 46), 46: (hat, "~"), 47: (tom, 48), 48: (tom, 51), 49: (crash, ""), 50: (tom, 54), 51: (ride, ""), 53: (ride, "!"), 54: (tambourine, ""), 55: (splash, ""), 56: (cowbell, ""), 59: (ride, "~"), 70: (shaker, ""), 75: (castanets, ""), 76: (woodblock, 81), 77: (woodblock, 76), 31: (brush, ""), 32: (brush, "~"), 33: (stomp, ""), 34: (snaps, "")}
def kit(m, d, v, g, k=""):
    """One drummer with everything, by General MIDI number: 36 kick, 38 snare, 37 rim click, 40 rimshot, 42 closed hat, 44 foot, 46 open, 51 ride, 53 bell, 49 crash, 55 splash, 41 43 45 47 48 50 toms, 31 brush tap, 32 swish, 33 stomp, 39 claps."""
    fn, a = KIT[int(m)]; return fn(a, d, v, g, k) if not isinstance(a, str) else fn(60, d, v, g, a + k)
# ------------------------------------------------------------------ grooves: starting points, in score.py's note format
def _x(b, v, k="", d=.5, m=60): return (float(b), [m], d, float(np.clip(v, .05, 1)), k)
def _feel(parts, g, bars, bar=4, spread=.035):
    """Nobody hits twice the same: a little weight on the first of every fourth bar, a slow breath over four bars, small slips."""
    return {n: [(b, m, d, float(np.clip(v * (1 + .06 * np.sin(2 * np.pi * (b / bar) / 4 - 1) + g.normal(0, spread)), .05, 1)), k) for b, m, d, v, k in sorted(q, key=lambda z: z[0])] for n, q in parts.items() if q}
def two_beat(bars=4, at=0.0, v=.6, seed=1, fill=True):
    """Brushed two-beat for a walk or a tavern: kick on 1 and 3, stirring under everything, taps on 2 and 4, a pick-up every fourth bar. Keys: kick, brush, hat."""
    g = rng(seed); q = {"kick": [], "brush": [], "hat": []}
    for b in range(bars):
        o = at + 4 * b; last = fill and b % 4 == 3
        q["kick"] += [_x(o, v * 1.05), _x(o + 2, v * .88)] + ([_x(o + 3.5, v * .5)] if g.random() < .3 else []); q["hat"] += [_x(o + 1, v * .75, "."), _x(o + 3, v * .8, ".")]
        q["brush"] += [_x(o + i, v * (.72, .5)[i % 2], "~", .92) for i in range(4)] + [_x(o + 1, v * 1.1), _x(o + 3, v * 1.15)]
        q["brush"] += [_x(o + 2.5, v * .5), _x(o + 3.5, v * .75), _x(o + 3.75, v * .6)] if last else [_x(o + t, v * .42) for t in (1.5, 2.5, 3.5) if g.random() < .5]
    return _feel(q, g, bars)
def train(bars=4, at=0.0, v=.6, seed=1, inst="snare", fill=True):
    """Train beat, running semiquavers of ghosts with accents behind the beat; for chases. Keys: kick, and inst (snare or brush)."""
    g = rng(seed); q = {"kick": [], inst: []}
    for b in range(bars):
        o = at + 4 * b; last = fill and b % 4 == 3; q["kick"] += [_x(o + i, v * (1, .85)[i % 2]) for i in range(4)]
        for i in range(16):
            a = i % 4 == 2; soft = (.36, .3, 0, .42)[i % 4]
            if last and i >= 10: q[inst].append(_x(o + i / 4, v * (.55 + .1 * (i - 10)), "", .25)); continue
            if not a and g.random() < .08: continue
            q[inst].append(_x(o + i / 4, v * (1.12 if a else soft), "" if a else "?", .25))
    return _feel(q, g, bars)
def stomp_clap(bars=4, at=0.0, v=.7, seed=1, fill=True):
    """Everyone in the barn: stomps on 1, 3 and before 3, claps on 2 and 4. Keys: stomp, claps, tambourine."""
    g = rng(seed); q = {"stomp": [], "claps": [], "tambourine": []}
    for b in range(bars):
        o = at + 4 * b; last = fill and b % 4 == 3; q["stomp"] += [_x(o, v * 1.1, "!" if b % 4 == 0 else ""), _x(o + 2, v * .95)] + ([_x(o + 1.5, v * .6, ".")] if b % 2 else []) + ([_x(o + 2.5, v * .8), _x(o + 3.5, v * .7, ".")] if last else [])
        q["claps"] += [_x(o + 1, v), _x(o + 3, v * 1.1, "!" if last else "")] + ([_x(o + 3.5, v * .7, "?")] if last else []); q["tambourine"] += [_x(o + i / 2, v * ((.5, .32, .85, .36)[i % 4]), "?" if i % 4 != 2 else "") for i in range(8)]
    return _feel(q, g, bars)
def shuffle(bars=4, at=0.0, v=.6, seed=1, top="ride", fill=True):
    """Backbeat for the full band. Give the Song a swing of .6 to .667 for a shuffle, .5 for straight. Ghost notes, the kick talks. Keys: kick, snare, and top (ride or hat), crash."""
    g = rng(seed); q = {"kick": [], "snare": [], top: [], "crash": []}
    for b in range(bars):
        o = at + 4 * b; last = fill and b % 4 == 3; q["kick"] += [_x(o, v * 1.15), _x(o + 2, v)] + [[_x(o + 2.5, v * .8)], [_x(o + 1.5, v * .7), _x(o + 3.5, v * .75)], [_x(o + 3.5, v * .7)], [_x(o + 1.5, v * .8)]][b % 4]
        q["snare"] += [_x(o + 1, v * 1.2), _x(o + 3, v * (1.25 if not last else 1.1))] + [_x(o + t, v * .42, "?") for t in (.5, 1.5, 2.5, 3.5) if g.random() < (.55 if not last else .2)]
        if last: q["snare"] += [_x(o + 3 + t, v * z, "", .25) for t, z in ((.25, .55), (.5, .8), (.75, 1.05))]
        q[top] += [_x(o + i / 2, v * ((1.05, .55, 1.2, .6)[i % 4])) for i in range(8 if not last else 6)]
        if b % 8 == 0 and b: q["crash"].append(_x(o, v * 1.2))
    return _feel(q, g, bars)
def waltz(bars=8, at=0.0, v=.6, seed=1):
    """Three in a bar: kick, tap, tap. Keys: kick, brush, tambourine."""
    g = rng(seed); q = {"kick": [], "brush": [], "tambourine": []}
    for b in range(bars):
        o = at + 3 * b; q["kick"].append(_x(o, v * (1.1 if b % 2 == 0 else .9))); q["brush"] += [_x(o, v * .6, "~", 1.6), _x(o + 1, v * .85), _x(o + 2, v * (.7 if b % 4 != 3 else 1))] + ([_x(o + 2.5, v * .6)] if b % 4 == 3 else []); q["tambourine"] += [_x(o + 2, v * .5, "?")] if b % 2 else []
    return _feel(q, g, bars, 3)
def junk(bars=4, at=0.0, v=.6, seed=1):
    """Kitchen percussion chatter for on top of a beat. Keys: washboard, woodblock, tin, shaker."""
    g = rng(seed); q = {"washboard": [], "woodblock": [], "tin": [], "shaker": []}
    for b in range(bars):
        o = at + 4 * b; q["shaker"] += [_x(o + i / 2, v * (.6, 1)[i % 2], "" if i % 2 else "?", .5) for i in range(8)]; q["washboard"] += [_x(o + 1, v), _x(o + 3, v * 1.1)] + ([_x(o + 3.5, v * .6, ".")] if b % 2 else [_x(o + 2.5, v * .5, ".")])
        for t, m, z in [((.75, 81, .7), (1.5, 76, .8), (2.75, 81, .6)), ((.5, 76, .6), (2, 81, .8), (2.5, 76, .7), (3.5, 81, .5))][b % 2]: q["woodblock"].append(_x(o + t, v * z, "", .25, m))
        if b % 4 == 3: q["tin"] += [_x(o + 3, v, "", .5, 72), _x(o + 3.5, v * .8, "!", .5, 76)]
    return _feel(q, g, bars)
def tom_fill(at=0.0, beats=2, v=.7, toms=(53, 48, 43)):
    """Round the toms, getting louder. A plain note list for tom."""
    n = int(beats * 4); return [_x(at + i / 4, v * (.62 + .48 * i / max(1, n - 1)) * (1, .8, .92, .8)[i % 4], "", .25, toms[min(len(toms) - 1, i * len(toms) // n)]) for i in range(n)]
def play(song, parts, gain=0.0, send=None, stem="beat", pans=None, **kw):
    """Shortcut: one Player for every part of a groove. Returns {name: player} so more can be played on them."""
    pans = pans or {"hat": .35, "ride": -.35, "crash": .4, "tambourine": .45, "shaker": -.5, "woodblock": .5, "washboard": -.4, "tin": .6, "claps": .1}; out = {}
    for n, q in parts.items(): out[n] = song.player(n, globals()[n], gain, pans.get(n, 0.0), send or {"club": -14}, stem, **kw).play(q)
    return out

RANGE = {"marimba": (36, 96), "xylophone": (65, 108), "glock": (77, 108), "celesta": (60, 103), "musicbox": (60, 100), "kalimba": (48, 88), "vibes": (53, 89), "bells": (60, 79), "piano": (24, 103), "honky": (24, 103), "pots": (57, 88), "timpani": (38, 60), "tom": (40, 57), "taiko": (28, 45), "woodblock": (72, 96), "tin": (60, 84), "cowbell": (60, 76), "anvil": (76, 92)}
# how the level of soft and loud blows departs from the common force curve: dB for each pitch (rows) and force SOFT_V, measured
SOFT_V = (.05, .15, .3, .5, .7, .95)
SOFT = {
    'celesta': ((60, 66, 72, 78, 84, 90, 96, 103), [
        [0.7, 1.0, 1.2, 0.4, -0.4, -1.2],
        [-1.2, -0.4, 0.6, 0.3, -0.4, -1.3],
        [-4.1, -2.5, -0.2, 0.0, -0.4, -1.1],
        [-9.5, -6.1, -1.2, -0.3, -0.2, -0.5],
        [-13.7, -12.6, -2.8, -0.6, -0.1, -0.1],
        [-10.5, -13.7, -5.6, -1.2, 0.0, 0.5],
        [-13.7, -12.3, -10.2, -2.1, 0.1, 1.3],
        [-14.9, -17.2, -15.8, -3.8, 0.2, 2.2]]),
    'xylophone': ((65, 72, 79, 86, 93, 100, 108), [
        [3.6, 3.4, 2.2, 0.8, 0.1, -0.4],
        [2.9, 2.7, 2.1, 1.1, 0.3, -0.3],
        [1.4, 2.1, 2.1, 1.5, 1.0, 0.4],
        [-2.5, -0.7, 1.3, 0.9, 0.6, 0.2],
        [-9.8, -6.2, -0.4, 0.5, 0.5, 0.3],
        [-11.6, -11.5, -3.1, -0.1, 0.5, 0.6],
        [-10.2, -9.6, -6.6, -1.0, 0.6, 1.1]]),
    'sleigh': ((60,), [
        [-3.6, -2.7, -0.8, -0.1, -0.0, 0.2]]),
}
# levels in dB, measured so that v=.7 gives the loudness of a real kit (loudest 100 ms); (midi, dB) where it depends on pitch
CAL = {
    'kick': -6.4, 'kick!': -9.0, 'kick.': -5.0, 'kick~': -7.5, 'snare': -18.5, 'snare?': -20.5, 'snare!': -15.8, 'snare.': -15.8, 'brush': -16.6, 'brush!': -13.5,
    'swish': -40.0, 'tom': [(36, -13.4), (39, -13.3), (42, -13.1), (45, -12.8), (48, -12.5), (51, -12.1), (54, -11.6), (57, -11.1), (60, -10.5)], 'hat': -32.5,
    'hat!': -27.9, 'hat~': -30.2, 'hat.': -26.5, 'hat?': -35.0, 'ride': -33.5, 'ride!': -28.3, 'ride~': -23.5, 'crash': -22.5, 'crash~': -14.4, 'splash': -20.9,
    'tambourine': -21.4, 'tambourine~': -28.4, 'tambourine?': -25.3, 'shaker': -34.1, 'claps': -4.5, 'claps.': -1.9, 'claps?': -3.6, 'claps!': -2.8, 'claps~': -1.5,
    'snaps': -7.1, 'stomp': -11.1, 'stomp.': -12.3, 'stomp!': -10.0, 'stomp?': -18.4,
    'woodblock': [(66, -11.9), (70, -11.6), (74, -11.3), (78, -10.4), (82, -9.6), (86, -8.2), (90, -6.9), (94, -4.1), (98, -1.3)], 'cowbell': -18.2, 'washboard': -17.7,
    'washboard.': -17.7, 'cajon': -11.0, 'cajon!': -10.6, 'cajon?': -13.7, 'cajon.': -10.8, 'tin': -16.7,
    'pots': [(57, -19.1), (63, -18.8), (69, -18.0), (75, -15.9), (81, -12.9), (87, -7.2), (88, -6.1)], 'sleigh': -34.3, 'castanets': -12.0, 'guiro': -19.8,
    'framedrum': -8.9, 'framedrum!': -7.4, 'framedrum.': -14.2, 'framedrum?': -12.9, 'taiko': [(26, -9.8), (31, -9.3), (36, -8.6), (41, -7.7), (46, -6.4), (48, -5.9)],
    'taiko.': -7.5, 'timpani': [(38, -16.0), (42, -15.3), (46, -13.5), (50, -11.4), (54, -7.4), (58, -1.8), (60, 0.7)],
    'timpani~': [(38, -13.4), (42, -15.0), (46, -13.2), (50, -13.3), (54, -11.0), (58, -7.3), (60, -4.5)], 'anvil': -28.1,
    'marimba': [(36, -19.0), (42, -19.1), (48, -18.7), (54, -18.1), (60, -17.4), (66, -16.3), (72, -14.3), (78, -12.3), (84, -9.9), (90, -7.8), (96, -6.3)],
    'xylophone': [(65, -25.2), (68, -24.7), (71, -24.0), (74, -23.0), (77, -22.6), (80, -21.6), (83, -20.9), (86, -20.0), (89, -19.0), (92, -18.5), (95, -18.1), (98, -17.2), (101, -17.0), (104, -16.2), (107, -15.8)],
    'glock': [(77, -27.8), (80, -27.7), (83, -27.7), (86, -27.6), (89, -27.6), (92, -27.5), (95, -27.5), (98, -27.0), (101, -26.6), (104, -26.0), (107, -25.4)],
    'celesta': [(60, -23.7), (63, -23.3), (66, -22.7), (69, -22.6), (72, -21.9), (75, -21.7), (78, -21.3), (81, -21.3), (84, -21.1), (87, -21.1), (90, -21.4), (93, -21.5), (96, -21.6), (99, -21.6), (102, -21.8)],
    'musicbox': [(60, -25.2), (63, -24.5), (66, -24.3), (69, -23.9), (72, -23.3), (75, -22.5), (78, -22.5), (81, -22.1), (84, -21.8), (87, -21.9), (90, -21.9), (93, -22.5), (96, -22.9), (99, -22.1)],
    'kalimba': [(48, -17.6), (54, -17.6), (60, -17.5), (66, -17.0), (72, -16.2), (78, -15.3), (84, -14.2), (88, -13.4)],
    'vibes': [(53, -19.6), (59, -18.7), (65, -18.4), (71, -18.3), (77, -17.1), (83, -16.5), (89, -17.1)],
    'bells': [(60, -24.3), (62, -24.2), (64, -24.2), (66, -24.0), (68, -23.7), (70, -23.5), (72, -23.2), (74, -23.0), (76, -22.6), (78, -21.9)],
    'piano': [(24, -53.9), (28, -53.2), (32, -47.6), (36, -47.7), (40, -46.8), (44, -46.4), (48, -45.3), (52, -44.0), (56, -44.5), (60, -42.1), (64, -41.3), (68, -40.5), (72, -37.1), (76, -37.0), (80, -35.4), (84, -31.3), (88, -31.9), (92, -31.1), (96, -27.0), (100, -22.3), (103, -17.0)],
}
