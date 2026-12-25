"""Winds and voices. Everything here is blown.

How it works: a vibrating thing (reed, lips, jet, vocal folds) makes a periodic wave whose harmonics are worked out 250 times a second
from the pressure at that moment, the register and the fixed resonances of the tube, bell or throat. So a swell opens the spectrum, an attack
starts dark and brightens, vibrato pushes every harmonic up and down the slopes of the resonances. The breath is real turbulence sent through
a small waveguide of the length of the pipe, puffing in time with the reed. The pitch is exact by construction; the player around it is not.

Every instrument: inst(m, d, v, g, k="", frm=None). Marks: ~ slides in from a nearby pitch, . short with a stopped end, ! accent, ? ghost.
"~." is a fall: the note drops off its end. "~!" is a big scoop. More marks per instrument in the docstrings.

legato(inst) makes a player who slurs: `song.player("cl", legato(clarinet))`. Then ~ ties a note to the next: the whole group is one breath with one pitch curve.
For melodies, one legato(...) per player. In legato ~ is only a slur; ~! on the first note still scoops into it, ~. at the end still falls."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import numpy as np
from numba import njit
from scipy.signal import sosfreqz, butter, freqz
from dsp import R, hz, amp, rng, stereo, pad, layer, fade, lp, hp, bp, eq, svf, modal, mallet, loud, over
HOP = 192   # one spectrum every 4 ms

# ---- the engine
@njit(cache=True)
def _osc(tab, f, z, js, ss, sub, p0, hop, R):
    """Reads a wave table that changes all the time. js, ss: every cycle is a little longer or stronger than the last. sub: every second cycle weaker."""
    F, N = tab.shape; n = (F - 1) * hop; y = np.empty(n); ph = np.empty(n); p = p0; c = 0; a = 0.0; b = 0.0; M = N - 1; nz = len(z) - 2
    for i in range(n):
        k = i // hop; u = (i - k * hop) / hop; fr = f[k] * (1 - u) + f[k + 1] * u; w = p - np.floor(p)
        a += .02 * (z[c % nz] - a); b += .02 * (z[(c * 7 + 3) % nz] - b); x = w * N; j = int(x); q = x - j; s = 0.0
        for e in range(2):
            r = tab[k + e]; m1 = r[(j - 1) & M]; m0 = r[j & M]; m2 = r[(j + 1) & M]; m3 = r[(j + 2) & M]
            s += (u if e else 1 - u) * (m0 + .5 * q * (m2 - m1 + q * (2 * m1 - 5 * m0 + 4 * m2 - m3 + q * (3 * (m0 - m2) + m3 - m1))))
        y[i] = s * (1 + ss * b) * (1 + sub * np.cos(np.pi * p)); ph[i] = w; q0 = np.floor(p); p += fr * (1 + js * a) / R
        if np.floor(p) != q0: c += 1
    return y, ph
@njit(cache=True)
def _bore(x, f, r, sign, damp, hop, R):
    """Breath in a pipe: a delay line as long as the pipe, with losses. sign -1: closed at one end, only odd resonances."""
    n = len(x); L = 4096; buf = np.zeros(L); y = np.empty(n); s = 0.0; h = 1.0 if sign > 0 else .5
    for i in range(n):
        k = i // hop; u = (i - k * hop) / hop; D = R / (f[k] * (1 - u) + f[k + 1] * u) * h - .5 * damp / (1 - damp + 1e-9) * .5; D = min(max(D, 2.0), L - 3.0); a = i - D; j = int(np.floor(a)); q = a - j
        v = buf[j & (L - 1)] * (1 - q) + buf[(j + 1) & (L - 1)] * q; s = (1 - damp) * v + damp * s; w = x[i] + sign * r * s; buf[i & (L - 1)] = w; y[i] = w
    return y
_kg = np.geomspace(10, 23900, 600)
_kw = np.log(np.maximum(1e-9, np.abs(freqz(*(lambda A, c, al, r: ([A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)], [(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r]))(10 ** .1, np.cos(2 * np.pi * 1500 / R), 0, 2 * np.sqrt(10 ** .1) * np.sin(2 * np.pi * 1500 / R) / 1.42), _kg, fs=R)[1] * sosfreqz(butter(2, 38, "high", fs=R, output="sos"), _kg, fs=R)[1])))
def _K(f): """The ear's weighting, as the loudness meter has it."""; return np.exp(np.interp(np.log(np.maximum(f, 10)), np.log(_kg), _kw))
def _wan(F, rate, g):
    """A slow random line around zero, about -1..1, one value per frame."""
    k = max(4, int(F * HOP / R * rate) + 4); y = g.uniform(-1, 1, k); x = np.linspace(0, k - 1.001, F) if F > 1 else np.zeros(1); x = np.minimum(np.arange(F) * HOP / R * rate + g.random(), k - 1.001); i = x.astype(int); u = x - i; u = u * u * (3 - 2 * u); return y[i] * (1 - u) + y[i + 1] * u
def _roll(f, fc, p): return -10 * np.log10(1 + (f / fc) ** (2 * p))              # flat, then falling 6p dB per octave
def _bump(f, fc, db, w): return db * np.exp(-(np.log2(f / fc) / w) ** 2)          # a resonance, w octaves wide
def _step(x, a, b): u = np.clip((x - a) / (b - a), 0, 1); return u * u * (3 - 2 * u)
_rip = {}
def _ripple(name, f, db):
    """The small bumps in the response of one particular instrument. Always the same for the same instrument."""
    if name not in _rip: _rip[name] = np.convolve(rng(sum(ord(c) * (i + 3) for i, c in enumerate(name))).standard_normal(72), [.25, .5, .25], "same")
    return np.interp(np.log2(np.maximum(f, 20) / 20) * 6, np.arange(72), _rip[name]) * db * 1.6
class Tone:
    """What a colour function sees: h harmonic numbers, f their frequencies, dy pressure 0..1 (all broadcast), t time, m pitch, v touch, k marks, tied: part of a slur; T time since the breath began."""
class _Line:
    """Several notes on one breath: pitches, starts (seconds), whole length, touch of each note, its level (dB), its marks."""
    def __init__(s, ms, at, d, vs, db, ks): s.ms, s.at, s.d, s.vs, s.db, s.ks = list(ms), np.asarray(at, float), float(d), np.asarray(vs, float), np.asarray(db, float), list(ks); s.ds = np.diff(np.append(s.at, s.d))
    def loose(s, g, sd):
        """The same line by another player: every change a little earlier or later."""
        w = np.minimum(.25 * np.minimum(s.ds[1:], s.ds[:-1]), 2 * sd); return _Line(s.ms, np.append(0, s.at[1:] + np.clip(g.normal(0, sd, len(w)), -w, w)), s.d, s.vs, s.db, s.ks)
_FINGER = (.006, .0006, .012, .09)   # how the pitch gets to a slurred note: seconds, more per semitone, at most, at most this part of the shorter note
def _glide(x, short, how): return max(.003, min(how[0] + how[1] * abs(x), how[2], how[3] * short))
def _vibrato(t, d, vib, vdelay, g, growing=False):
    """Late, uneven, sometimes hardly any. growing: the way whistlers do it, wider and wider up to the end of the note, and often not at all."""
    F = len(t); no = np.zeros(F)
    if not vib or d < .42 or (growing and g.random() < (.55 if d < .7 else .3 if d < 1.1 else .12)): return no, no
    rate, dep, am = vib; dl = min(vdelay * g.uniform(.7, 1.35), d * .55); up = np.clip((t - dl) / (max(.35, (d - dl) * .9) if growing else g.uniform(.3, .55)), 0, 1) ** (.9 if growing else 1.3)
    grow = up * g.uniform(.5 if growing else .55, 1.25) * (1 + .3 * _wan(F, 1.7, g)); q = rate * g.uniform(.93, 1.07) * (g.uniform(.9, 1.1) if growing else 1) * (1 + .07 * _wan(F, 1.3, g) + .05 * np.clip((t - dl) / 1.5, 0, 1))
    q = np.cumsum(q); w = np.sin(2 * np.pi * (q - q[min(F - 1, np.searchsorted(t, dl))]) * HOP / R); w = w + .12 * w * w - .06; return dep * grow * w, am * grow * w * (.6 + .4 * g.random())
def _blow(m, d, v, g, k, colour, name, frm=None, att=.03, rel=.07, over_=.12, vib=(5.3, 12, .1), vdelay=.35, drift=3.0, slide=1.2, slidet=.09, onset=0.0, air=-30, airband=(700, 7000), airq=.6, odd=False, puff=.5,
          chiff=0.0, jit=.0012, shim=.03, wob=1.0, ripple=1.5, lag=.0, sub=0.0, swell=.24, flutter=0.0, falls=5.0, off=0.0, taper=.3, top=18000, ph=None, maxh=220, growth=0.0, cal=0.0, steady=False, p0=None, ont=.022, sag=(14, 0),
          glide=_FINGER, lips=False, airdyn=0.0, hiss=None):
    """One player, one note, or with frm a _Line all the notes of a slur in one go: one breath, one unbroken wave, one pitch curve. See the instruments below for what the numbers mean in practice.
    lips: a whistling mouth, which looks for the pitch, chirps and leaks air. airdyn: dB more breath noise when blown harder. hiss: (dB, low, high) a second, wide noise."""
    L = frm if isinstance(frm, _Line) else None; frm = None if L else frm; end = L.ks[-1] if L else k; ms, at, vs, ks = (L.ms, L.at, L.vs, L.ks) if L else ([m], np.zeros(1), np.array([v]), [k])
    if L: d = L.d; v = vs[0]
    ds = np.diff(np.append(at, d)); short, acc, ghost, sl = "." in end, "!" in k, "?" in k, "~" in k; tied = frm is not None; fall = short and "~" in end
    if sl and not short and not L: d = d + .02
    rl = .026 if "_" in k else rel * (.6 if short and not fall else 1.0); ft = min(.32, max(.14, ds[-1] * .8)) if fall else 0.0
    if fall: d = d + ft * .8
    mood = g.random() if lips and not (tied or sl or acc) else 1.0   # how this whistled phrase begins: with a chirp, with air, or simply
    F = int(np.ceil((d + rl * 1.6 + .012) * R / HOP)) + 1; t = np.arange(F) * HOP / R; J = [0] + [int(np.ceil(a * R / HOP)) for a in at[1:]] + [F]; step = [0] + [ms[i] - ms[i - 1] for i in range(1, len(ms))]; gl = [0] + [_glide(step[i], min(ds[i - 1], ds[i]), glide) for i in range(1, len(ms))]
    # the pressure in the mouth
    a = att * (1.55 - .85 * v) * (.55 if acc else 1) * (1.4 if ghost else 1) * g.uniform(.85, 1.2) * (1.35 if .4 < mood < .72 else 1); a = min(a, max(.006, .55 * ds[0]))
    if tied: a = .02
    e = 1 - np.exp(-3.2 * (t / a) ** 1.7); o = (over_ + (.3 if acc else 0)) * (0 if tied else 1) * g.uniform(.6, 1.3)
    e = e * (1 + o * np.exp(-np.maximum(0, t - a) / .085)) / (1 + o * .25)
    if d > .4 and not steady: e = e * (1 + swell * (.7 if L else 1) * g.uniform(.3, 1.3) * (np.sin(np.pi * np.clip(t / d, 0, 1) ** g.uniform(.6, 1.1)) - .55))
    if not steady and "_" not in k: e = e * (1 - taper * (.35 if L else 1) * g.uniform(.5, 1.2) * np.clip(t / max(d, .08), 0, 1) ** 2.2)   # nobody holds a note like a ruler
    e = e * (1 + _wan(F, 5.5, g) * (.012 if steady else .045))
    if lips: e = e * (1 + .13 * _wan(F, .8, g))
    if fall: e = e * (1 - .75 * np.clip((t - d + ft) / ft, 0, 1))
    e = e * np.exp(-np.maximum(0, t - d) / rl * 4.2)
    c = np.zeros(F); va = np.zeros(F); V = np.full(F, float(v)); lev = np.ones(F)
    for i in range(len(ms)):
        q = slice(J[i], J[i + 1]); tt = t[q] - at[i]; last = i == len(ms) - 1
        if len(tt) and not (last and fall): x, y = _vibrato(tt, ds[i], vib, vdelay, g, lips); z = 1 if last else np.clip((ds[i] - tt) / .06, 0, 1); c[q] += x * z; va[q] = y * z
        if i and "!" in ks[i]: e = e * (1 + .22 * np.clip((t - at[i] + .012) / .024, 0, 1) * np.exp(-np.maximum(0, t - at[i] - .012) / .09))
    if L:   # from note to note the breath leans, it does not start again
        x = np.concatenate([[p - w, p + w] for p, w in zip(at[1:], np.minimum(.022, .3 * np.minimum(ds[1:], ds[:-1])))]) if len(ms) > 1 else np.zeros(0); V = np.interp(t, x, np.repeat(vs, 2)[1:-1]) if len(x) else V; lev = amp(.3 + np.interp(t, x, np.repeat(L.db, 2)[1:-1])) if len(x) else lev
    e = np.maximum(0, e * (1 + va))
    if flutter: e = e * (1 - flutter * (.5 + .5 * np.sin(2 * np.pi * (np.cumsum(26 * (1 + .12 * _wan(F, 5, g))) * HOP / R))))
    # the pitch
    c += drift * _wan(F, 2.2, g) + off
    for i in range(1, len(ms)):
        x, w = step[i], gl[i]; c += 100 * x * _step(t, at[i] - .5 * w, at[i] + .5 * w)
        if lips and x and ds[i] > .12:   # too far and back, or not quite there and creeping in
            q = t - at[i] - .5 * w; u = np.clip(q / .012, 0, 1) * np.exp(-np.maximum(0, q) / g.uniform(.025, .05)); z = g.random(); c += (np.sign(x) * min(45, 100 * abs(x) * g.uniform(.05, .14)) if z < .45 else -np.sign(x) * g.uniform(12, 40) if z < .7 else 0) * u
    if tied: x = np.clip((frm - m), -13, 13); c += 100 * x * (1 - _step(t, .002, .002 + _glide(x, d, glide)))
    elif sl and slide: x = slide * g.uniform(.75, 1.2) * (2.6 if acc else 1); tt = min(slidet * g.uniform(.85, 1.25) * (1.7 if acc else 1), ds[0] * .5); c -= 100 * x * (1 - _step(t, .1 * tt, tt * 1.1))
    elif mood < .4: c -= g.uniform(160, 420) * np.exp(-t / g.uniform(.012, .02))
    elif onset: c += onset * g.uniform(.3, 1.4) * np.exp(-t / ont)
    if fall: c -= 100 * falls * g.uniform(.8, 1.2) * np.clip((t - d + ft) / ft, 0, 1) ** 1.6
    elif lips and "_" not in k and g.random() < .35: c += g.choice([-1, 1, 1]) * g.uniform(90, 260) * np.clip((t - d + .012) / rl, 0, 1) ** 1.3   # lets go with a flick
    c -= sag[0] * np.clip((t - d + min(sag[1], d * .3)) / (rl + min(sag[1], d * .3)), 0, 1) ** 1.5 * (0 if steady else 1)
    f = hz(m) * 2.0 ** (c / 1200)
    # the spectrum, frame by frame
    dy = V * e; dc = dy.copy()
    if lag:
        q = 1 - np.exp(-HOP / R / lag); s = 0.0
        for i in range(F): s += q * (dc[i] - s) if dc[i] > s else .5 * (dc[i] - s); dc[i] = s
    H = int(np.clip(top / hz(min(ms)), 2, maxh)); N = 256
    while N < 8 * H: N *= 2
    h = np.arange(1, H + 1)
    nn = max(4, int(F * HOP / R * 7) + 3); W = g.standard_normal((nn, H)); x = np.minimum(np.arange(F) * HOP / R * 7, nn - 1.001); i = x.astype(int); u = (x - i)[:, None]; W = W[i] * (1 - u) + W[i + 1] * u; parts = []
    for i, n in enumerate(ms):   # every note of a slur has its own colour and is equally loud to the ear
        q = slice(J[i], J[i + 1]); S = Tone(); B = Tone(); S.h = B.h = h[None]; S.m = B.m = n; S.v = B.v = vs[i]; S.k = B.k = ks[i]; S.tied = B.tied = len(ms) > 1; S.d = B.d = ds[i] if L else d
        S.f = f[q, None] * h[None]; S.dy = np.clip(dc[q], 1e-3, 1.25)[:, None]; S.T = t[q, None]; S.t = S.T - at[i]; B.f = hz(n) * h[None] * 1.0; B.dy = np.array([[vs[i]]]); B.t = np.array([[min(.12, S.d * .5)]]); B.T = B.t + at[i]
        own = rng(int(n * 16) * 131 + len(name) * 7).normal(0, .9, H) * np.minimum(1, h / 3); fix = lambda s: colour(s) + (_ripple(name, s.f, ripple) if ripple else 0) + own * (1 if ripple else .3)
        A0 = 10 ** (fix(B) / 20) * (B.f < 20000); parts.append(10 ** ((fix(S) + W[q] * wob * np.minimum(2.2, .35 + .13 * h)) / 20) * np.clip((21500 - S.f) / 2500, 0, 1) * (h <= max(2, top / hz(n))) / np.sqrt(((A0 * _K(B.f)) ** 2).sum()))
    A = np.concatenate(parts)
    for i in range(1, len(ms)):   # and the colours melt into each other
        x, y = max(0, J[i] - max(2, int(gl[i] * R / HOP / 2))), min(F - 1, J[i] + max(1, int(gl[i] * R / HOP / 2)))
        if y > x + 1: u = (np.arange(x, y + 1) - x)[:, None] / (y - x); A[x:y + 1] = A[x] * (1 - u) + A[y] * u
    if growth: A = A * (1 - np.exp(-t[:, None] / (growth * (1 + .12 * (h - 1)))))
    A *= (amp(-19.3 + cal) * lev * (dy / .7) ** 1.25 * np.where(dy > 0, 1, 0))[:, None]
    ph = rng(len(name) * 17 + 5).uniform(-.9, .9, H) + .05 * h ** 1.2 if ph is None else ph[:H]; X = np.zeros((F, N // 2 + 1), complex); X[:, 1:H + 1] = A * np.exp(1j * (ph - np.pi / 2)) * N / 2
    y, p = _osc(np.fft.irfft(X, N, axis=1), f, g.standard_normal(4099), jit * 3, shim * 3, sub, g.random() if p0 is None else p0, HOP, float(R)); n = len(y)
    # the breath
    if air > -80:
        ea = V * (1 - np.exp(-(t + .002) / max(.004, a * (.12 if lips else .35)))) * np.exp(-np.maximum(0, t - d) / (rl * 1.15) * 3.2) * (1.0 + chiff * (3 if .4 < mood < .72 else 1) * np.exp(-((t - .4 * a) / max(.012, a * .55)) ** 2) * (0 if tied else 1)) * (1 + .22 * _wan(F, 9, g)) * (1 + 1.2 * va) * lev
        if airdyn: ea = ea * amp(airdyn * np.clip((V * np.minimum(e, 1.3) - .6) / .5, -1, 1) + .25 * airdyn * _wan(F, 1.6, g))
        ea = np.interp(np.arange(n), np.arange(F) * HOP, ea) / .7 * .0765 * amp(cal + (5 if ghost else 0))
        if airband == "mouth": b = svf(g.standard_normal(n), np.interp(np.arange(n), np.arange(F) * HOP, f), 2.0, "band")   # a small round mouth, tuned to the note
        else: b = bp(g.standard_normal(n), airband[0], airband[1], 1)
        if airq: b = _bore(b, f, airq, -1.0 if odd else 1.0, .25, HOP, float(R))
        b /= np.sqrt((b * b).mean()) + 1e-9; y += b * ea * amp(air) * (1 - puff + puff * 2 * np.sin(np.pi * p) ** 2)
        if hiss: b = bp(g.standard_normal(n), hiss[1], hiss[2], 1); y += b / (np.sqrt((b * b).mean()) + 1e-9) * ea * amp(hiss[0])
    return fade(_knee(y), .0015, .008)
def _knee(y): a = np.abs(y); return y if a.max() < .72 else np.where(a > .7, np.sign(y) * (.7 + .24 * np.tanh((a - .7) / .24)), y)
def _put(n, parts):
    """Several players on a small stage: [(sound, delay seconds, pan, gain)] to stereo, equal loudness in mono."""
    n = max(n, max(int(dl * R) + len(x) for x, dl, _, _ in parts)); out = np.zeros((n, 2)); q = 1 / np.sqrt(sum(p[3] ** 2 for p in parts))
    for x, dl, pan, a in parts: i = int(dl * R); out[i:i + len(x)] += stereo(x, pan) * a * q
    return _knee(out)
def _spread(n, sd, g): x = g.normal(0, sd, n); return x - x.mean()
_LINES = {"clarinet", "bassclarinet", "melodica", "harmonica", "flute", "whistle", "whistling", "trumpet", "mutetrumpet", "trombone", "tuba", "horns", "jug", "hum", "kazoo", "choir", "choir_oh"}
def _ahead(f, m, k):
    """What the player is about to do: the notes on the stand from this one on, read (never changed) from Player.play, which is calling. None when somebody else calls."""
    q = f.f_locals
    if f.f_code.co_name != "play" or not all(n in q for n in ("s", "notes", "b", "ms", "arc")): return None
    s, notes, b, ms = q["s"], q["notes"], q["b"], q["ms"]
    if not isinstance(notes, (list, tuple)) or not hasattr(s, "song"): return None
    i = next((i for i, n in enumerate(notes) if n[0] == b and n[1] is ms and n[4] == k), None); return None if i is None else (s, notes, i, q["arc"])
def legato(inst):
    """A player who slurs: notes marked ~ run into the next one. The whole group, up to and including the first note without ~, is blown as one breath with one pitch curve, so nothing dips or starts again at the joins.
    Fingered instruments change pitch in 3 to 12 ms, faster in fast runs; whistling, trombone, jug and voices glide, longer over wider steps. ! inside a slur leans on the note. A rest ends the breath. Use one per player, for melodies.
    (With accordion, organ and other instruments without such lines the notes are only joined closely.)"""
    seen = [None, -1, -1, None]   # the page being read, where the present slur ends, the next note in it, the old pitch
    def play(m, d, v, g, k=""):
        look = _ahead(sys._getframe(1), m, k) if inst.__name__ in _LINES else None
        if look:
            s, notes, i, arc = look
            if seen[0] is notes and i == seen[2] <= seen[1]: seen[2] += 1; return np.zeros(8)   # already in the breath of the note before
            j = i
            while "~" in notes[j][4] and "." not in notes[j][4] and j + 1 < len(notes) and len(notes[j][1]) == len(notes[j + 1][1]) == 1 and abs(notes[j + 1][0] - notes[j][0] - notes[j][2]) < .06: j += 1
            seen[:] = [notes, j, i + 1, None]
            if j > i:
                q = notes[i:j + 1]; T0 = s.song.at(q[0][0]); at = np.array([s.song.at(n[0]) - T0 for n in q]); end = max(at[-1] + .03, s.song.at(q[-1][0] + q[-1][2]) - T0); gap = np.diff(np.append(at, end)); w = .2 * np.minimum(gap[1:], gap[:-1])
                at[1:] += np.clip(g.normal(0, s.loose * .5, len(w)), -w, w); touch = v - q[0][3] - arc[i] * .018; vs = [v] + [float(np.clip(n[3] + db * .018 + touch + g.normal(0, .012), .05, 1)) for n, db in zip(q[1:], arc[i + 1:j + 1])]
                return inst(m, end, v, g, k if "!" in k else k.replace("~", ""), frm=_Line([n[1][0] for n in q], at, end, vs, np.array(arc[i:j + 1], float) - arc[i], [n[4] if a == len(q) - 1 else n[4].replace("~", "") for a, n in enumerate(q)]))
            return inst(m, d, v, g, k if "!" in k or "." in k else k.replace("~", ""))
        was = seen[3]; on = "~" in k and "." not in k; seen[:] = [None, -1, -1, m if on else None]; return inst(m, d + .01 * on, v, g, (k if (was is None and "!" in k) or "." in k else k.replace("~", "")) + "_" * on, frm=was)   # note by note, blind
    play.__name__ = inst.__name__; return play

# ---- reeds
def _clar(s, cut, brk, odd=0.0):
    reg = _step(s.m, brk - 4, brk + 3); top = _step(s.m, brk + 14, brk + 22); even = s.h % 2 == 0
    x = -(4.2 + 8 * (1 - s.dy) + 3 * reg + 4 * top) * np.log2(s.h) + _roll(s.f, cut * (1 + .5 * s.dy), 1.6 + 2.2 * (1 - s.dy)) + _bump(s.f, 3200, 3 * s.dy, .5)
    x = x + odd * (1 - _step(s.m, brk + 11, brk + 20)) * np.select([s.h == 3, s.h == 5, s.h == 7], [1, .6, .3], 0)
    return x - even * (25 - 13 * reg - 5 * top) * (1 - .8 * _step(np.log2(s.f), np.log2(cut * .8), np.log2(cut * 2.2)))
def clarinet(m, d, v, g, k="", frm=None):
    """Clarinet. 50 to 91. Below 66 the dark, hollow, woody chalumeau (odd harmonics only); 69 and up clear and singing; above 82 the squeaky klezmer top.
    ~ glides up into the note like a klezmer player, ~! a long wailing scoop, ~. falls off, ! bites and chirps in from above, . dry and tongued, ? mostly air."""
    hi = _step(m, 76, 88)
    return _blow(m, d, v, g, k, lambda s: _clar(s, 1500, 68, 5.0), "clarinet", frm, att=.03 - .008 * hi, rel=.055, vib=(5.4, 13 + 11 * hi, .08), vdelay=.4, slide=1.6, slidet=.12, onset=(140 * hi + 30) if "!" in k else -12, air=-31, airband=(900, 6500), airq=.8, odd=True, chiff=2.2, jit=.0009, shim=.02, lag=.006, falls=4)
def bassclarinet(m, d, v, g, k="", frm=None):
    """Bass clarinet. 34 to 67. Sneaking, night, comedy tiptoe (staccato .). Round and hollow when soft, reedy growl when hard. ~ slides, ~. falls."""
    return _blow(m, d, v, g, k, lambda s: _clar(s, 850, 56) + _bump(s.f, 1300, 5 * s.dy, .6), "bassclarinet", frm, att=.04, rel=.07, vib=(4.8, 6, .05), slide=1.5, slidet=.13, onset=-15, air=-33, airband=(500, 4500), airq=.8, odd=True, chiff=2.6, jit=.0011, shim=.025, lag=.01, falls=5)
def _free(s, duty, fc, soft):
    """A free reed: air is cut off once per swing, so a pulse; harmonics near 1/duty are weak."""
    x = s.h * duty; return 20 * np.log10(np.abs(np.sinc(x)) + .09) - (1.2 + 3.5 * (1 - s.dy)) * np.log2(s.h) + _roll(s.f, fc * (.55 + .7 * s.dy), soft)
_REEDPH = np.cumsum(np.linspace(0, .5, 400)) * .12
def _click(g, f, a, ms=1.2):
    return modal(mallet(ms * g.uniform(.8, 1.3), .6, g), np.array([1, 2.3, 3.9, 6.1]) * f * g.uniform(.95, 1.06), [.035, .022, .014, .008], [1, .6, .5, .3], .07) * a * g.uniform(.6, 1.3)
def accordion(m, d, v, g, k="", frm=None):
    """Accordion, two reeds per note tuned a little apart (musette, slow beating) and key clicks. 41 to 93, made for chords. Stereo, narrow.
    ! a push of the bellows, . short and dry for the pah of oom-pah, ~ the bellows swell slowly into the note, ? hardly any pressure. Below 53 a lower octave reed joins."""
    sp = 5.5 + 2.0 * _step(76 - m, 0, 20) + g.uniform(-.6, .6); parts = []; ks = k.replace("~", "") if "." not in k else "."; sw = .35 if "~" in k else .1; av = .11 if "~" in k else .02 + .012 * _step(60 - m, 0, 15)
    tone = lambda s: _free(s, .23, 5200, 2.2) + _bump(s.f, 900, 4, .7) + _bump(s.f, 2700, 3, .4)
    for o, a, pan in ((-sp, 1, -.28), (sp, .92, .28)) + (((0, .8, 0),) if m < 53 else ()):
        x = _blow(m + (12 if m < 53 and o == 0 else 0), d, v, g, ks, tone, "accordion" + ("b" if o > 0 else ""), None, att=av * g.uniform(.9, 1.15), rel=.035, over_=.05, vib=None, drift=.8, onset=-8, air=-41, airband=(900, 6000), airq=.4, jit=.0003, shim=.006, wob=.5, swell=sw, taper=.12, off=o, ph=_REEDPH + (o > 0) * 1.3, steady="~" not in k); parts.append((x, g.uniform(0, .004), pan, a))
    parts += [(_click(g, 620, .016 + .02 * v), 0, .1, 1), (_click(g, 480, .012 + .008 * v), d + .004, .1, 1)]; q = sum(p[3] ** 2 for p in parts); y = _put(0, parts) * np.sqrt(q / (q - 2)); return y
def melodica(m, d, v, g, k="", frm=None):
    """Melodica: one small reed, breath behind it, childlike, lonely, reggae. 53 to 89. ~ sags in from below, ! a push of breath, . short puffs."""
    return layer((0, _blow(m, d, v, g, k, lambda s: _free(s, .31, 3300, 2.0) + _bump(s.f, 1500, 5, .5) + _bump(s.f, 500, 2, .6), "melodica", frm, att=.026, rel=.045, vib=(4.9, 5, .16), vdelay=.3, drift=3.5, slide=.7, slidet=.08, onset=-28, air=-34, airband=(1200, 8000), airq=.3, chiff=1.2, jit=.0006, shim=.012, wob=.7, ph=_REEDPH, falls=2)), *((a, _click(g, 900, .012 + .01 * v)) for a in (frm.at if isinstance(frm, _Line) else [0.0])))
def harmonica(m, d, v, g, k="", frm=None):
    """Blues harp in cupped hands. 55 to 91, single notes and pairs. ~ a real bend: starts a good semitone flat and climbs; ~! the long wail; ~. bends down at the end; long notes get hand tremolo (wah)."""
    wr, wp = g.uniform(4.6, 5.8), g.uniform(0, 6); dl = .3 * g.uniform(.7, 1.3)
    def tone(s):
        w = _step(s.t, dl, dl + .4) * (.5 + .5 * np.sin(2 * np.pi * wr * s.t + wp)) if s.d > .5 else 0.0
        return _free(s, .18, 5600, 2.0) + _bump(s.f, 1900 - 500 * w, 7, .45) + _bump(s.f, 650, 3, .5) - 5 * w * _step(np.log2(s.f), 10.3, 12)
    return _blow(m, d, v, g, k, tone, "harmonica", frm, att=.034 + .02 * _step(67 - m, 0, 12), rel=.05, vib=(wr, 7, .2), vdelay=.28, drift=3, slide=1.15, slidet=.15, onset=-22, air=-32, airband=(1500, 9000), airq=.3, chiff=1.0, jit=.0009, shim=.02, ph=_REEDPH, falls=1.6)

# ---- air jets
def flute(m, d, v, g, k="", frm=None):
    """Wooden flute. 60 to 96. Low notes breathy and warm, high ones clear. Vibrato is in the breath more than in the pitch.
    ~ rolls in from below, ! a spoken attack with chiff, ? whispers (air more than tone), . short, light."""
    low = 1 - _step(m, 64, 80)
    def tone(s): low = 1 - _step(s.m, 64, 80); return -(13 - 5.5 * s.dy - 3.2 * low) * (s.h - 1) ** .88 + (s.h == 2) * low * 9 * s.dy + (s.h == 3) * 3 * s.dy + _roll(s.f, 4200, 1.8)
    return _blow(m, d, v, g, k, tone, "flute", frm, att=.05, rel=.08, vib=(5.2, 8, .2), vdelay=.3, slide=.7, slidet=.08, onset=-35, air=-22 - 3 * v + 3 * low, airband=(700, 9000), airq=.86, chiff=2.4, jit=.0012, shim=.03, puff=.25, wob=1.3, falls=3)
def whistle(m, d, v, g, k="", frm=None):
    """Tin whistle. 74 to 98. Bright, cheeky, a chiff on every note. ! starts with a cut (a flick to the note above), ~ slides up in,
    !~ a roll on notes longer than a third of a second (cut above, tap below). ? soft and airy."""
    def tone(s): return np.select([s.h == 1, s.h == 2, s.h == 3], [0, -21 + 11 * s.dy, -23 + 10 * s.dy], -20 - 5.5 * (s.h - 3) + 9 * s.dy) + _roll(s.f, 9000, 2)
    kw = dict(att=.017, rel=.04, vib=(5.6, 11, .13), vdelay=.32, slide=1.3, slidet=.09, air=-25, airband=(1800, 11000), airq=.8, chiff=3.5, jit=.0013, shim=.03, puff=.2, wob=1.2, falls=3)
    L = frm if isinstance(frm, _Line) else _Line([m], [0.0], d, [v], [0.0], [k]); q = []   # the ornaments are fingers too: they go into the line
    for i, (n, a, l, w, db, c) in enumerate(zip(L.ms, L.at, L.ds, L.vs, L.db, L.ks)):
        roll = "!" in c and "~" in (k if i == 0 else c) and "." not in c and l > .33; z = min(.17, l * .3); b = c.replace("!", "") if i == len(L.ms) - 1 and "." in c else c.replace("~", "").replace("!", "")
        if "!" not in c or l < .1: q.append((n, a, w, db, b))
        elif roll: q += [(n, a, w, db, b), (n + 3, a + z, w, db, ""), (n, a + z + .028, w, db, ""), (n - 2, a + 2 * z + .028, w, db, ""), (n, a + 2 * z + .052, w, db, "")]
        else: q += [(n + 2, a, w, db, ""), (n, a + .026, w, db, b)]
    if len(q) == 1: return _blow(m, d, v, g, k, tone, "whistle", frm if frm is not L else None, **kw)
    return _blow(q[0][0], L.d, v, g, k.replace("~", "").replace("!", "") if "!" in k else k, tone, "whistle", _Line([x[0] for x in q], [x[1] for x in q], L.d, [x[2] for x in q], [x[3] for x in q], [x[4] for x in q]), cal=-.5, **kw)
def whistling(m, d, v, g, k="", frm=None):
    """Someone whistling, close by: lips, breath, not quite steady. 72 to 98. Mostly one partial, but never clean: the air rushes around the pitch, the pitch is searched for and found.
    The voice of the bean motif. Best with legato(whistling) and ~ between the notes. ~ alone scoops in, ? half breath."""
    tone = lambda s: np.select([s.h == 1, s.h == 2, s.h == 3], [0, -27 + 9 * s.dy, -38 + 11 * s.dy], -50.0 - 4 * s.h)
    return _blow(m, d, v, g, k, tone, "whistling", frm, att=.045, rel=.06, vib=(5.7, 30, .12), vdelay=.38, drift=4, slide=1.4, slidet=.1, onset=-60, ont=.03, air=-15.0, airband="mouth", airq=0, chiff=.8, jit=.0035, shim=.035, puff=0, wob=1.5, falls=4,
                 glide=(.036, .004, .065, .3), lips=True, airdyn=6.0, hiss=(-21.5 + (4 if "?" in k else 0), 2200, 9500))

# ---- lips
def _brass(s, lo, hi, bell, up, p0=5.0, p1=1.7):
    """The bell lets highs out and keeps lows in. Loud waves steepen inside the tube: the slope above the cutoff goes from steep to shallow."""
    q = np.clip(s.dy, 0, 1.1); return up * np.minimum(0, np.log2(s.f / bell)) + _roll(s.f, lo + (hi - lo) * q ** 1.3, p0 - (p0 - p1) * q ** .75) + _bump(s.f, bell, 2.5, .5)
_LIP = .022 * np.minimum(np.arange(400), 34) ** 2 + 1.5 * np.maximum(0, np.arange(400) - 34)   # the pulse is smeared on its way through the bell
def trumpet(m, d, v, g, k="", frm=None):
    """Trumpet, open. 54 to 86. Soft is round and flugelhorn-like, loud is brass that cuts. The sound opens during the attack.
    ! hard tongue, ~ scoops up, ~! long rip up from below, ~. fall, . short, ? half-valve ghost. For muted use mutetrumpet."""
    return _blow(m, d, v, g, k, lambda s: _brass(s, 1000, 3000, 1200, 3.8), "trumpet", frm, att=.026, rel=.06, over_=.14, vib=(5.5, 15, .08), vdelay=.36, slide=1.3, slidet=.1, onset=-45, air=-40, airband=(1000, 7000), airq=.5, chiff=5, jit=.0012, shim=.03, lag=.018, ph=_LIP, falls=7)
def mutetrumpet(m, d, v, g, k="", frm=None):
    """Trumpet with a wah mute, the hand opens and closes over it. 54 to 86. Thin, nasal, cheeky, talks. Plain notes say wa; ! WAH wide open; ~ wa-wa-wa on long notes (with a small scoop); . and ? stay closed, tight and far away."""
    sp = g.uniform(3.2, 4.2); r = g.uniform(.07, .1)
    def op(s):
        k = s.k; shut = "." in k or "?" in k; big = "!" in k
        if shut: return 0.08 + 0 * s.t
        if "~" in k and s.d > .45: return .5 - .5 * np.cos(2 * np.pi * np.minimum(sp * s.t, np.floor(max(1, sp * s.d) + .5) - .5 if s.d > .6 else 9))
        o = _step(s.t, .015, .015 + r); o = o * (1 if big else .65) * (1 - .75 * _step(s.t, max(.16, s.d - .16), max(.26, s.d + .02))); return np.maximum(o, .33) if s.tied else o
    def tone(s): o = op(s); return _brass(s, 1500, 3400, 1400, 6, 4.2, 1.7) + _bump(s.f, 620 * 2 ** (1.15 * o), 13, .33) + _bump(s.f, 2100 * 2 ** (.3 * o), 9, .3) + _bump(s.f, 5200, 5, .4) + 5 * o - 4
    return _blow(m, d, v, g, k, tone, "mutetrumpet", frm, att=.026, rel=.05, over_=.1, vib=(5.4, 14, .07), slide=.9, slidet=.09, onset=-40, air=-36, airband=(1500, 8000), airq=.5, chiff=3, jit=.0013, shim=.03, lag=.01, ph=_LIP, falls=5, cal=1.0)
def trombone(m, d, v, g, k="", frm=None):
    """Trombone. 40 to 72. Warm when soft, brazen when loud. ~ is the slide: in from about two semitones below, ~! from five, ~. falls away. With legato(trombone) and ~ it smears from note to note."""
    return _blow(m, d, v, g, k, lambda s: _brass(s, 480, 1900, 560, 3.0, 4.4, 1.6), "trombone", frm, att=.036, rel=.07, over_=.14, vib=(5.0, 14, .06), vdelay=.4, slide=2.1, slidet=.17, onset=-40, air=-41, airband=(600, 5000), airq=.5, chiff=4, jit=.0013, shim=.03, lag=.022, ph=_LIP, falls=8, glide=(.05, .007, .11, .4))
def tuba(m, d, v, g, k="", frm=None):
    """Tuba, the oom of oom-pah. 28 to 60. Carries the low end: strong first four partials, also heard on small speakers. . short and round, ! a fat blat, ~ slides, ~. droops (sad)."""
    return _blow(m, d, v, g, k, lambda s: _brass(s, 210, 760, 240, 1.6, 3.8, 1.9) + (s.h == 1) * 2.0, "tuba", frm, att=.036, rel=.085, over_=.22, vib=(4.6, 8, .05), vdelay=.5, slide=1.6, slidet=.14, onset=-50, air=-38, airband=(250, 2600), airq=.6, chiff=4, jit=.0016, shim=.03, lag=.02, ph=_LIP, falls=6)
def _horn(m, d, v, g, k, off, frm, kw): return _blow(m, d, v, g, k, lambda s: _brass(s, 380, 1300, 420, 2.4, 4.6, 1.9), "horn", frm, off=off, ph=_LIP, **kw)
def horns(m, d, v, g, k="", frm=None):
    """A village brass section in unison, three or four people, nearly together. 43 to 79, stereo. High notes get trumpets, low ones trombones, a horn in between.
    Chords and stabs (.), shouts (!), ~ they all scoop, ~. they all fall. One note per call; write chords with +."""
    n = 3 if m < 72 else 3; de = _spread(n, 5.0, g); parts = []; kinds = ("t", "t", "h") if m >= 65 else (("t", "b", "h") if m >= 56 else ("b", "b", "h"))
    for i, w in enumerate(kinds):
        kw = dict(rel=.065 * g.uniform(.85, 1.3), over_=.14, vib=(5.2 + g.uniform(-.5, .5), 10, .05), vdelay=.4, slide=1.4 * g.uniform(.7, 1.3), slidet=.12, onset=-45, air=-44, airband=(800, 6000), airq=.4, chiff=4, jit=.0014, shim=.03, lag=.02, falls=6, drift=5)
        vi = float(np.clip(v * g.uniform(.88, 1.08), .05, 1)); di = max(.04, d + g.normal(0, .014)); o = de[i]; own = frm.loose(g, .005) if isinstance(frm, _Line) else None
        if w == "h": x = _horn(m, di, vi, g, k, o, own, dict(kw, att=.036))
        else: x = _blow(m, di, vi, g, k, (lambda s: _brass(s, 1000, 2900, 1150, 3.6)) if w == "t" else (lambda s: _brass(s, 480, 1900, 560, 3.0, 4.4, 1.6)), "sec%d" % i, own, off=o, att=.03, ph=_LIP + i, **kw)
        parts.append((x, 0 if i == 0 else abs(g.normal(0, .009)), (-.55, .5, .05)[i], (1, .95, .8)[i]))
    return _put(0, parts)
def jug(m, d, v, g, k="", frm=None):
    """Blown jug: buzzing lips over a big stoneware jug. 31 to 55. The funny bass. Every note swoops a little: boop, bwoop. ~ a big swoop, ~. drops, . a short bup, ! spits."""
    r = g.uniform(.93, 1.07); up = .045 + .03 * g.random()
    def tone(s): o = _step(s.t, 0, .09) * (1 - .6 * _step(s.t, .12, max(.2, s.d))); return -(3 + 5 * (1 - s.dy)) * np.log2(s.h) + _bump(s.f, 128 * r, 5, .5) + _bump(s.f, (330 + 260 * o) * r, 11, .38) + _bump(s.f, 1250 * r, 4, .4) + _roll(s.f, 700 + 700 * s.dy, 2.6)
    y = _blow(m, d, v, g, k, tone, "jug", frm, att=.026, rel=.06, over_=.4, vib=(4.6, 12, .12), slide=4, slidet=.13, onset=-260, ont=.045, air=-24, airband=(200, 2600), airq=.0, chiff=3, jit=.002, shim=.08, puff=.8, wob=1.6, drift=3.5, falls=7, ph=_LIP, lag=.008, glide=(.04, .004, .07, .35))
    pot = bp(np.concatenate([g.standard_normal(int(.012 * R)), np.zeros(int(.2 * R))]), 90, 2200, 1); return layer((0, y), (0, modal(pot * .02 * v, [128 * r, 392 * r, 810 * r, 1430 * r], [.12, .07, .05, .03], [.05, .05, .05, .04], .22)))

# ---- throats
_V = {   # formants of sung vowels: frequency, level dB, width. men, women
    "a": (((640, 0, 85), (1080, -5, 95), (2500, -13, 130), (2850, -14, 150), (3350, -22, 180)), ((800, 0, 90), (1180, -5, 100), (2850, -20, 150), (3700, -22, 180), (4900, -34, 220))),
    "o": (((420, 0, 60), (790, -8, 85), (2450, -21, 120), (2800, -21, 140), (3200, -30, 170)), ((460, 0, 70), (830, -9, 90), (2800, -27, 140), (3700, -29, 170), (4900, -44, 220))),
    "u": (((330, 0, 55), (640, -15, 75), (2400, -30, 110), (2750, -30, 130), (3200, -40, 170)), ((370, 0, 60), (720, -16, 80), (2700, -36, 130), (3700, -38, 170), (4900, -52, 220))),
    "e": (((520, 0, 75), (1720, -8, 100), (2500, -11, 130), (3300, -15, 160), (3800, -24, 200)), ((620, 0, 80), (2000, -9, 110), (2850, -13, 140), (3900, -18, 180), (4900, -32, 220))),
    "i": (((300, 0, 60), (2050, -13, 100), (2750, -14, 130), (3350, -18, 160), (3900, -28, 200)), ((330, 0, 65), (2500, -15, 110), (3100, -17, 140), (4000, -22, 180), (4900, -36, 220))),
    "m": (((250, 0, 70), (950, -26, 160), (2150, -33, 220), (2850, -38, 240), (3500, -46, 260)), ((270, 0, 75), (1050, -27, 170), (2350, -34, 230), (3100, -39, 250), (3900, -48, 280)))}
def _throat(path, size, woman, f0, ring=4.0):
    """path: [(seconds, vowel)], the mouth moves between them. size: length of the throat (0.9 child, 1.1 bear). woman 0..1."""
    ts = [p[0] for p in path]; tb = np.array([[(np.log(a[0] * (1 - woman) + b[0] * woman), a[1] * (1 - woman) + b[1] * woman, a[2] * (1 - woman) + b[2] * woman) for a, b in zip(*_V[p[1]])] for p in path])
    def tone(s):
        t = s.T[:, 0]; x = 0
        for i in range(5):
            F = np.exp(np.interp(t, ts, tb[:, i, 0])) / size; L = np.interp(t, ts, tb[:, i, 1]); bw = np.interp(t, ts, tb[:, i, 2])
            if i == 0: F = np.maximum(F, (f0 or hz(s.m)) * 1.03)
            if 1 < i < 4: L = L + ring * (s.dy[:, 0] - .6)
            x = x + (10 ** (L / 20))[:, None] / np.sqrt(1 + ((s.f - F[:, None]) / (.55 * bw[:, None] + .012 * F[:, None])) ** 2)
        return 20 * np.log10(x + 1e-6) - (.5 + 8.5 * (1 - s.dy)) * np.maximum(0, np.log2(s.f / 450)) + (s.h == 1) * 3 * (1 - s.dy)
    return tone
_GLOT = np.arange(400) * .55
def _sing(m, d, v, g, k, path, size, woman, name, frm=None, **kw):
    a = dict(att=.07, rel=.1, over_=.03, vib=(5.5, 32, .05), vdelay=.38, drift=6, slide=1.1, slidet=.13, onset=-70, ont=.04, air=-33, airband=(900, 6500), airq=0, chiff=.8, puff=.6, jit=.0035, shim=.045, wob=.9, ripple=1.2, top=9000, ph=_GLOT, falls=5, glide=(.045, .004, .08, .4)); a.update(kw)
    return _blow(m, d, v, g, k, _throat(path, size, woman, None), name, frm, **a)
def _group(m, d, v, g, k, vowel, n, frm=None, spread=.03, det=6.0, wide=.75, **kw):
    de = _spread(n, det, g); w = _step(m, 52, 66); parts = []; pans = np.linspace(-wide, wide, n)[g.permutation(n)] if n > 1 else [0]
    for i in range(n):
        wo = 1.0 if (i + .5) / n < w else 0.0; sz = g.uniform(.94, 1.07); s = abs(g.normal(0, spread)) * (.5 if "!" in k or "." in k else 1); r = g.uniform(.9, 1.15)
        if "." in k: path = [(0, "m"), (.035, vowel), (d + .1, "o")]
        elif "?" in k: path = [(0, "m"), (d + .2, "m")]
        elif "~" in k: path = [(0, "u"), (min(.5, d * .6) * r, vowel), (max(.6, d) + .2, vowel)]
        else: path = [(0, "m" if "!" in k else "o"), ((.05 if "!" in k else .11) * r, vowel), (max(.15, d), vowel), (max(.15, d) + .15, "o")]
        kk = k.replace("~", "") if "." not in k else k.replace("~", ""); x = _sing(m, max(.04, d + g.normal(0, .03) * min(1, d)), float(np.clip(v * g.uniform(.85, 1.1), .05, 1)), g, kk, path, sz, wo, "singer%d" % i, frm.loose(g, .012) if isinstance(frm, _Line) else None, off=de[i], vib=(g.uniform(4.9, 6.3), g.uniform(16, 42), .05), vdelay=g.uniform(.2, .6), att=(.035 if "!" in k or "." in k else .09) * g.uniform(.8, 1.4), **kw); parts.append((x, s if i else 0, pans[i], g.uniform(.75, 1.1)))
    return _put(0, parts)
def choir(m, d, v, g, k="", frm=None):
    """Eight people singing ah: men below 55, women above 66, mixed between. 43 to 81, stereo. Pads and big moments; best with notes of a second or more and a room.
    ~ the mouth opens slowly from oo to ah, ! bah!, . bap, ? humming with closed lips."""
    return _group(m, d, v, g, k, "a", 8, frm)
def choir_oh(m, d, v, g, k="", frm=None):
    """The same eight on oh: rounder, darker, more in the background. 43 to 79."""
    return _group(m, d, v, g, k, "o", 8, frm)
def groan(m, d, v, g, k="", frm=None):
    """Five dopey zombie beans singing long low vowels: uuuooaaah. 34 to 60, stereo. They slide in from far below, sag at the end, wobble, creak, but hold the note in between.
    Give them a second or more. ! they start on the note with a grunt, . a short uh, ~ an even longer slide in, ? muttering."""
    n = 5; de = _spread(n, 6, g); parts = []; pans = (-.7, .65, -.3, .35, 0)
    for i in range(n):
        a, b = min(.5, d * .4) * g.uniform(.7, 1.2), d * g.uniform(.6, .85); vo = ["uoa", "uao", "oau", "uou", "oao"][int(g.integers(5))]; path = [(0, "m"), (.09, vo[0]), (a + .12, vo[1]), (b + .2, vo[2]), (d + .35, "u")] if "." not in k else [(0, "m"), (.05, "a"), (d + .12, "u")]
        lazy = "!" not in k and "." not in k; x = _sing(m, max(.05, d + g.normal(0, .06) * min(1, d)), float(np.clip(v * g.uniform(.8, 1.1), .05, 1)), g, ("~" if lazy else "") + ("!" if "!" in k and not lazy else "") + ("?" if "?" in k else ""), path, g.uniform(1.0, 1.22), 0, "bean%d" % i, off=de[i], att=.12 if lazy else .04, rel=.16, slide=(4.5 if "~" in k else 2.6) * g.uniform(.6, 1.3), slidet=min(.32, d * .28) * g.uniform(.7, 1.2), vib=(g.uniform(3.4, 4.8), g.uniform(18, 45), .12), vdelay=.5, sub=g.uniform(.05, .3), jit=.006, shim=.09, drift=8, air=-27, wob=1.4, sag=(170, .18), cal=-1.6)
        parts.append((x, abs(g.normal(0, .045)) if i else 0, pans[i], g.uniform(.75, 1.1)))
    return _put(0, parts)
def hey(m, d, v, g, k="", frm=None):
    """Seven villagers shout hey! 55 to 74 sets how high they shout (they do not agree on a pitch), stereo. d hardly matters: 0.2 to 0.5 s. Off-beats, ends of phrases. ~ a longer heeey that slides up, ? from far back, . clipped."""
    n = 7; parts = []; L = float(np.clip(d, .16, .3)) * (.8 if "." in k else 1) + (.25 if "~" in k else 0); pans = (0, -.7, .7, -.4, .45, -.15, .25)
    for i in range(n):
        wo = float(i % 2); mm = m + (3 if wo else -6) + g.normal(0, 1.3); l = L * g.uniform(.85, 1.2); sz = g.uniform(.92, 1.08); f0 = hz(mm)
        # h: breath through the shape of the mouth, then the voice jumps in
        nb = int(.09 * R); h = g.standard_normal(nb) * np.interp(np.arange(nb) / R, [0, .012, .035, .09], [0, 1, .55, 0]); h = bp(h, 480 / sz, 900 / sz, 1) * .5 + bp(h, 1600 / sz, 2300 / sz, 1) * 1.1 + bp(h, 2500 / sz, 4200 / sz, 1) * .9
        x = _sing(mm, l, float(np.clip(v * g.uniform(.85, 1.1) + .1, .05, 1)), g, "!" + ("~" if "~" in k else ""), [(0, "e"), (l * .45, "e"), (l + .08, "i")], sz, wo, "vill%d" % i, att=.022, rel=.07, over_=.25, vib=None, onset=-260, slide=2.5, slidet=.14, jit=.007, shim=.09, air=-24, chiff=1, sub=g.uniform(0, .12), ripple=2, cal=-5.0, falls=4, top=11000, ont=.03, sag=(330, .2))
        t = np.arange(len(x)) / R; x = layer((0, h * .03 * v), (.016, x)); parts.append((x, abs(g.normal(0, .014)) if i else 0, pans[i], g.uniform(.7, 1.1)))
    y = _put(0, parts); p = np.abs(y).max(); return y if p < .9 else y * .9 / p
def hum(m, d, v, g, k="", frm=None):
    """One person humming with closed lips, close, absent-minded. 43 to 72. Lullabies, doubling the whistle an octave or two below. ~ slides, legato(hum) works well, ! opens the mouth a little."""
    path = [(0, "m"), (.1, "m"), (.2, "u"), (d, "u"), (d + .1, "m")] if "!" in k else [(0, "m"), (1, "m")]
    return _sing(m, d, v, g, k, path, g.uniform(.98, 1.02), _step(m, 56, 64), "hum", frm, att=.06, rel=.09, vib=(5.2, 22, .06), air=-34, airband=(700, 4000), jit=.0025, drift=4)
def kazoo(m, d, v, g, k="", frm=None):
    """A kazoo: somebody sings doo into it and a paper skin rattles. 50 to 79. Silly solos, mock fanfares. ~ slides like a voice, ~. falls, ! TOOT, . short. A little goes a long way."""
    x = _sing(m, d, v, g, k, [(0, "u"), (.05, "o"), (max(.1, d), "o"), (max(.1, d) + .1, "u")], 1.0, _step(m, 56, 66), "kazoo", frm, att=.026, rel=.05, vib=(5.6, 30, .06), onset=-120, air=-34, jit=.0035, shim=.04, drift=5)
    q = np.abs(x).max() + 1e-9; dr = 1.6 + 3.2 * v; n = len(x); z = lp(g.standard_normal(n), 3500, 1)
    def skin(u): u = u * dr + .35; return np.where(u > 0, np.tanh(u * 1.3), .35 * np.tanh(u * 2.5)) - np.maximum(0, u - .9) * .25
    y = over(skin, x / q); y = np.diff(y, prepend=y[0]) * 6 + .16 * y; e = lp(np.abs(x) / q, 60, 1); y = y * (1 + .3 * z) + z * .03 * np.maximum(0, e); y = eq(eq(eq(eq(hp(y, 180), "peak", 750, 5, 1.2), "peak", 2300, 7, 1.6), "peak", 3700, 5, 2.0), "high", 6000, -13)
    y = lp(y, 9000, 2) + 0; i, j = int(.03 * R), max(int(.08 * R), int(d * R)); r = eq(y[i:j], "high", 1500, 4, .71); r = np.sqrt((r * r).mean()) + 1e-9; y = y / r * .0765 * (v / .7) ** 1.3 * .97
    if isinstance(frm, _Line): y = y * np.sqrt((frm.ds * (amp(frm.db) * (frm.vs / v) ** 1.3) ** 2).sum() / frm.d)   # the swell of the phrase is kept
    return fade(np.clip(y, -.95, .95), .002, .008)

# ---- pipes
_ZERO = np.zeros(400)   # pipes standing close together pull each other into step
def _pipe(m, d, v, g, k, name, o, kind, cal=0.0, off=0.0, slow=1.0):
    p = m + o; big = _step(72 - p, 0, 36)
    if kind == "principal": tone = lambda s: -(5.2 + 2.0 * (1 - s.v)) * np.log2(s.h) * (1 + .05 * s.h) + (s.h == 2) * 2 + _roll(s.f, 5200, 1.6)
    elif kind == "flute": tone = lambda s: -np.where(s.h % 2 == 0, 27, 19) - 5.5 * (s.h - 2) + (s.h == 1) * 19 - (s.h == 1) * 5.5
    else: tone = lambda s: _free(s, .13, 1900, 1.8) + _bump(s.f, 520, 5, .6)
    return _blow(p, d, v, g, "", tone, name, None, att=(.028 + .07 * big) * slow, rel=.06 + .06 * big, over_=0, vib=None, drift=0 if o in (0, 12, -12) else .25, onset=0 if o in (0, 12, -12) else 35, air=-33 if kind != "reed" else -46, airband=(max(300, hz(p) * 1.5), 7500), airq=.75, chiff=5.5 if kind != "reed" else 0, jit=.0002, shim=.004, puff=.1, wob=.35, growth=.0, off=off, cal=cal, steady=True, maxh=120, p0=0.0, ph=_ZERO)
def organ(m, d, v, g, k="", frm=None):
    """A small village organ with real wind: principal 8' and 4', a flute, chiff on every pipe. 36 to 91, stereo. Organs have no touch: v pulls more stops (above .75 a bright 2' and a fifth) and is a swell box.
    . short, ! all stops, ? only the flute, soft. Chords are fine. Below 48 the 16' joins."""
    full = "!" in k or v > .75; r = [(0, "flute", 1.0, .0)] if "?" in k else [(0, "principal", 1.0, -.15), (0, "flute", .7, .1), (12, "principal", .5, .2)]
    if full: r += [(24, "principal", .32, -.25)] if m + 24 < 110 else []; r += [(19, "principal", .24, .25)] if m + 19 < 106 else []
    if m < 48: r += [(-12, "flute", .8, 0)]
    side = .35 if int(m) % 2 else -.35; parts = [(_pipe(m, d, v, g, k, "pipe%d%s" % (o, w[0]), o, w, off=0 if o in (0, 12, -12) else g.normal(0, .8)), 0, pn + side * .6, a) for o, w, a, pn in r]; return _put(0, parts) * .75
def pedal(m, d, v, g, k="", frm=None):
    """The organ's feet: 16' stopped wood and 8', slow to speak, you feel it more than hear it. 24 to 50 (sounds an octave deeper too). Menace, long held notes. ! adds the snarling 16' reed."""
    r = [(0, "flute", 1.0, 0), (12, "principal", .32, .1)] + ([(-12, "flute", .75, 0)] if m >= 36 else [])
    if "!" in k: r += [(0, "reed", .9, -.05)]
    return _put(0, [(_pipe(m, d, v, g, k, "ped%d%s" % (o, w[0]), o, w, off=0, slow=1.3), 0, pn, a) for o, w, a, pn in r])

RANGE = {"clarinet": (50, 91), "bassclarinet": (34, 67), "flute": (60, 96), "whistle": (74, 98), "whistling": (72, 98), "trumpet": (54, 86), "mutetrumpet": (54, 86), "trombone": (40, 72), "tuba": (28, 60), "horns": (43, 79),
         "accordion": (41, 93), "melodica": (53, 89), "harmonica": (55, 91), "jug": (31, 55), "kazoo": (50, 79), "choir": (43, 81), "choir_oh": (43, 79), "groan": (34, 60), "hey": (55, 74), "hum": (43, 72), "organ": (36, 91), "pedal": (24, 50)}
__all__ = list(RANGE) + ["RANGE", "legato"]
