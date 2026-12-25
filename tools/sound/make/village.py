"""The player bean, the rewards and the menus.   python tools/sound/make/village.py [filter]
The body: a small bean on dry canyon earth, its throat, its heart. The rewards: coins in a leather purse, glass, bells, a wooden chest.
The menus: a brass-and-wood machine in the village hall. Nothing here is a bare tone: something strikes, something rings, something damps it.
Rewards ring in D minor pentatonic (D F G A C); the bean motif A D F E D is in chest and revive, its first three notes in unlock."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from desk import *
from numba import njit
from instruments.struck import ring as _ring, blow, pulses, kalimba, celesta, glock, bells, vibes, marimba
from instruments.winds import horns, trumpet, accordion

# The game multiplies the pitch of "coin" with the ladder PENTA in audio_manager.gd. D needs the MINOR ladder [0, 3, 5, 7, 10, 12] there.
# With the major ladder [0, 2, 4, 7, 9, 12] set this to 89 (F6): F G A C D is the same five notes.
COIN = 86
PENTA_D = [86, 89, 91, 93, 96, 98]
BOOK = {}
def S(name, n=None):
    def keep(fn): BOOK[name] = (fn, n); return fn
    return keep

# ------------------------------------------------------------------ tools
def N(d): return int(round(d * R))
def ring(x, f, t60, a, d): return mono(_ring(x, np.asarray(f, float), t60, a, d))
def end(x, d, out=.02, a=.0003, low=45): return fade(hp(pad(mono(x), N(d)), low), a, out)
def near(x, name="porch", mix=.12):
    """A little of the place around it, in mono, never longer than the caller cuts it."""
    return mono(inroom(mono(x), name, mix))
def norm(x): return x / (np.abs(x).max() + 1e-12)
def hits(n, t, a, ms=.2): return pulses(n, np.atleast_1d(np.asarray(t, float)), np.atleast_1d(np.asarray(a, float)), ms)
def wood(g, f0, d=.15, ms=.5, loss=.045, v=1.0, spread=.03):
    """A piece of wood that is screwed or held somewhere: modes of a stubby block, highs die first (constant loss per cycle)."""
    f = f0 * np.array([1, 1.51, 2.12, 2.74, 3.58, 4.7, 6.2]) * np.exp(g.normal(0, spread, 7) * np.array([.25, 1, 1, 1, 1, 1, 1])); a = np.array([1, .7, .75, .5, .36, .22, .12]) * g.uniform(.65, 1.3, 7)
    return hp(ring(blow(ms, g, .25), f, 2.2 / (loss * f), a, d), f0 * .55) * v
def brass(g, f0, d=.3, ms=.25, t60=.18, v=1.0):
    """A small brass part (catch, wheel, flap): thin plate, close pairs of modes, screwed down so it only half rings."""
    f = f0 * np.array([1, 1.013, 1.68, 2.31, 2.36, 3.12, 4.05, 5.3]) * np.exp(g.normal(0, .006, 8)); a = np.array([1, .5, .7, .6, .35, .32, .2, .12]) * g.uniform(.6, 1.3, 8)
    return hp(ring(blow(ms, g, .2), f, t60 / (1 + f / 3500), a, d), f0 * .6) * v
def grit(g, d, times, amps, lo=700, hi=5200, ms=.35, damp=.006):
    """Grains that crack and roll under a sole: each lot of grains has its own size, so its own short, dull ring."""
    n = N(d); y = np.zeros(n); K = 9; which = g.integers(0, K, len(times)); fs = np.geomspace(lo, hi, K) * g.uniform(.88, 1.13, K)
    for i in range(K):
        m = which == i
        if m.any(): y += ring(hits(n, times[m], amps[m], ms), [fs[i], fs[i] * 1.63], [damp * 1.4, damp], np.array([1, .45]) / (1 + (fs[i] / 3200) ** 1.1), d)
    return hp(y, 380) + .3 * hp(white(d, g)[:n], 6500) * lp(np.abs(y), 90, 1)
def crumbs(g, k, at, spread, size=1.0):
    """When and how hard k grains break: many tiny ones, a few that crack."""
    return np.clip(at + g.gamma(1.6, spread / 1.6, k), 0, None), g.standard_exponential(k) ** 1.1 * g.choice([-1, 1], k) * .3 * size
def cloth(g, d, pts, lo=450, hi=2600, flap=0.0):
    """Trousers and pouch rubbing: noise whose grain and colour move with the speed of the limb. flap: beats of loose cloth a second."""
    n = N(d); e = np.interp(np.arange(n) / R, *zip(*pts)); c = np.interp(np.arange(n) / R, *zip(*pts)) / (max(p[1] for p in pts) + 1e-9)
    x = svf(pink(d, g)[:n], lo + (hi - lo) * c ** .8 * (1 + .25 * wander(d, 30, g)[:n]), .8, "band") * e * (1 + .5 * wander(d, 55, g)[:n])
    if flap: ph = np.cumsum(flap * (.7 + .6 * c) * (1 + .25 * wander(d, 12, g)[:n])) / R; x = x * (.45 + .9 * np.abs(np.sin(np.pi * ph)) ** 3)
    return x
def thud(g, f0, d=.25, ms=6, sag=.25, v=1.0, loss=.33):
    """A soft weight on ground or chest: low modes, half of the sound between 120 and 400 Hz so that small speakers have it too."""
    f = f0 * np.array([1, 1.72, 2.6, 3.7, 5.2]) * np.exp(g.normal(0, .035, 5)); t = T(d); b = 1 + sag * np.exp(-t[::48] / .018)
    return mono(_ring(blow(ms, g, .12), f, 2.2 / (loss * f) * np.array([1, 1, 1.1, 1.2, 1.2]), np.array([1, .8, .62, .4, .22]) * g.uniform(.8, 1.2, 5), d, 0, b)) * v

# ------------------------------------------------------------------ the bean's throat
_VOW = {"a": ((800, 0, 90), (1250, -3, 110), (2850, -17, 190)), "o": ((480, 0, 80), (860, -5, 95), (2750, -26, 190)), "u": ((360, 0, 70), (740, -6, 100), (2650, -24, 180)),
    "e": ((600, 0, 85), (1900, -7, 130), (2800, -13, 190)), "i": ((330, 0, 75), (2350, -7, 150), (3050, -11, 190)), "m": ((270, 0, 90), (1000, -15, 220), (2300, -25, 280)), "x": ((680, 0, 90), (1350, -5, 120), (2700, -18, 190))}
@njit(cache=True)
def _folds(f, oq, jit, shim, sub, z, R):
    """Vocal folds, cycle by cycle: open slowly, slap shut, rest. Every cycle is a little longer or stronger than the last; sub: every second one is weak (a voice that breaks)."""
    n = len(f); y = np.zeros(n); air = np.zeros(n); p = 0.0; c = 0; fj = 1.0; am = 1.0
    for i in range(n):
        o = oq[i]; r = o * .66
        if p < r: y[i] = .5 * np.sin(np.pi * p / r) * am * (r ** -1) * .5; air[i] = .5 - .5 * np.cos(np.pi * p / r)
        elif p < o: u = (p - r) / (o - r); y[i] = -np.sin(.5 * np.pi * u) * am / (o - r) * .5; air[i] = np.cos(.5 * np.pi * u)
        p += f[i] * fj / R
        if p >= 1: p -= 1; c += 1; fj = 1 + jit * z[c % len(z)]; am = (1 + shim * z[(c * 7 + 3) % len(z)]) * (1 - (sub[i] if c % 2 else 0.0))
    return y, air
def bean(g, d, pitch, mouth, loudness, size=.76, oq=.55, breath=.08, jit=.012, shim=.1, crack=None, dark=9500):
    """One noise from a bean's throat. pitch [(s, Hz)], mouth [(s, vowel)], loudness [(s, 0..1)]. size: throat length against a grown woman (small: a child, a bean).
    oq: how long the folds stay open (.4 pressed, .75 breathy). crack [(s, 0..1)]: where the voice breaks."""
    k = 3; n = N(d); m = n * k; t = np.arange(m) / (R * k); w = np.hanning(int(.026 * R * k)); f = np.exp(np.interp(np.arange(-len(w), m + len(w)) / (R * k), [p[0] for p in pitch], np.log([p[1] for p in pitch]))); f = fftconvolve(f, w / w.sum(), 'same')[len(w):-len(w)] * (1 + .012 * np.interp(t, np.arange(n) / R, wander(d, 9, g)[:n]))
    amt = np.interp(t, *zip(*loudness)); sub = np.interp(t, *zip(*crack)) if crack else np.zeros(m); o = np.clip(oq + .2 * (1 - amt), .3, .9)
    y, a = _folds(f, o, jit, shim, sub, g.normal(0, 1, 997), float(R * k)); src = resample_poly(np.stack([y, a], 1), 1, k, axis=0)[:n]; e = np.interp(np.arange(n) / R, *zip(*loudness))
    s = src[:, 0] * .34 + hp(white(d, g)[:n], 700, 1) * (.3 + 1.1 * src[:, 1]) * breath * 4; s = svf(s * e, 1500 + 8000 * np.clip(e, 0, 1) ** .7, .6)   # soft voices are dark
    ts = [p[0] for p in mouth]; out = np.zeros(n); tt = np.arange(n) / R
    for i in range(3):
        F = np.exp(np.interp(tt, ts, [np.log(_VOW[p[1]][i][0] / size) for p in mouth])); L = np.interp(tt, ts, [_VOW[p[1]][i][1] for p in mouth]); B = np.interp(tt, ts, [_VOW[p[1]][i][2] for p in mouth]) * 1.3 / size
        if i == 0: q = np.interp(tt, t, f); L = L - 9 * np.clip((q / F - .6) / .4, 0, 1); F = np.maximum(F, q * 1.02)       # a screaming mouth opens until its first resonance is above the pitch; the held back level keeps it from whistling
        out += svf(svf(s, F, F / B, "band"), F, .9, "band") * 10 ** (L / 20) * (-1) ** i * (1.6 if i else 1)
    return lp(out + .05 * s, dark, 1)
def puff(g, d, pts, mouth="o", size=.76, top=6500):
    """Breath without voice through the same mouth."""
    n = N(d); e = np.interp(np.arange(n) / R, *zip(*pts)); x = pink(d, g)[:n] * e * (1 + .35 * wander(d, 40, g)[:n]); y = np.zeros(n)
    for F, L, B in _VOW[mouth]: y += bp(x, F / size * .75, min(F / size * 1.3, 20000), 1) * 10 ** (L / 40)
    return lp(y + .15 * bp(x, 2500, 9000, 1), top, 1)

# ------------------------------------------------------------------ the bean's feet
@S("footstep", 16)
def footstep(g, k):
    """Heel, sole, toe. Twelve on dry earth, four (every fourth) on a dusty board. All soft: this runs for an hour."""
    d = .24; n = N(d); board = k % 4 == 3; roll = g.uniform(.055, .085); w = g.uniform(.85, 1.15)
    x = thud(g, g.uniform(88, 118), d, g.uniform(4.5, 7), .3, .62 * w, .42) + thud(g, g.uniform(140, 185), d, 7, .1, .2, .5)[:n]
    t1, a1 = crumbs(g, int(g.integers(60, 95)), .001, .015, .6); t2, a2 = crumbs(g, int(g.integers(30, 55)), roll, .018, .36 * g.uniform(.6, 1.2)); y = grit(g, d, np.r_[t1, t2], np.r_[a1, a2], 620, 6200, .3, .004)
    if board:
        f = g.uniform(168, 226); b = wood(g, f, d, 2.4, .17, .55, .06) + layer((0, np.zeros(n)), (roll, wood(g, f * 1.06, d - .1, 2.0, .18, .22, .05))); x = .55 * x + b; y *= .5
    s = cloth(g, d, [(0, .1), (.02, .22), (roll, .1), (roll + .03, g.uniform(.12, .24)), (d, 0)], 500, 2100)
    if k % 5 == 2: t3, a3 = crumbs(g, 5, roll + .04, .02, .3); y += grit(g, d, t3, a3, 900, 2600, .5, .008)   # a pebble hops away
    return end(eq(near(x * 1.05 + y * 1.2 + s * .34, "booth", .07), "peak", 3600, -4, .7), d, .05, .0005)
@S("jump", 6)
def jump(g, k):
    d = .3; n = N(d); x = thud(g, g.uniform(120, 150), d, 4, -.2, .55, .4); t, a = crumbs(g, 40, .002, .02, 1.0)
    y = grit(g, d, t, a, 600, 4200, .4, .005); c = cloth(g, d, [(0, .25), (.05, .8), (.12, .5), (d, 0)], 500, 2400, 22)
    f = g.uniform(330, 390); v = bean(g, .17, [(0, f * .86), (.05, f * 1.18), (.17, f * 1.36)], [(0, "u"), (.06, "x" if k % 2 else "o"), (.17, "m")], [(0, 0), (.012, .8), (.07, .7), (.15, 0), (.17, 0)], oq=.68, breath=.2)
    pouch = brass(g, g.uniform(1500, 1900), .2, .5, .05, .1)
    return end(near(layer((0, pad(x + y * .5 + c * .5, n)), (.008, norm(v) * (.34 if k % 3 else .2)), (.07, pouch * .5)), "porch", .08), d, .06)
@S("land", 5)
def land(g, k):
    d = .32; n = N(d); gap = g.uniform(.008, .022); x = thud(g, g.uniform(72, 84), d, 7, .45, 1.0, .3) + layer((0, np.zeros(n)), (gap, thud(g, g.uniform(98, 118), d - .03, 6, .35, .6, .34)))
    t, a = crumbs(g, 70, .002, .022, 1.2); y = grit(g, d, t, a, 480, 4000, .5, .006); c = cloth(g, d, [(0, .4), (.03, .9), (.1, .3), (d, 0)], 420, 1900, 0)
    f = g.uniform(250, 300); v = bean(g, .13, [(0, f * 1.15), (.13, f * .72)], [(0, "x"), (.13, "u")], [(0, 0), (.015, .7), (.05, .5), (.12, 0), (.13, 0)], oq=.72, breath=.3)
    gear = sum(layer((0, np.zeros(n)), (s, brass(g, f1, .14, .4, .06, .16))) for s, f1 in ((.03, g.uniform(1150, 1400)), (.052, g.uniform(1600, 2000))))
    return end(near(tube(layer((0, x * .9 + y * .55 + c * .35 + gear * .5), (.02, norm(v) * .22)) * .8, 1.3), "porch", .1), d, .07)
@S("dash", 4)
def dash(g, k):
    """A foot digs in, then cloth and air rush past the ear; the crest is early so that it feels quick."""
    d = .46; n = N(d); pk = g.uniform(.085, .115); t, a = crumbs(g, 60, .001, .03, 1.2); dig = grit(g, d, t, a, 600, 4300, .4, .006) * .7 + thud(g, 105, d, 5, .3, .7, .36)
    e = np.interp(np.arange(n) / R, [0, .02, pk, pk + .09, d - .03, d], [.05, .3, 1, .5, .04, 0]); c = np.interp(np.arange(n) / R, [0, pk, d], [420, g.uniform(1250, 2100), g.uniform(330, 520)]) * (1 + .12 * wander(d, 14, g)[:n])
    q = pink(d, g)[:n]; wind = svf(q, c, 2.0, "band") * 1.7 + svf(q, c * .5, 1.3, "band") * .6 + svf(white(d, g)[:n], c * 4.6, .8, "band") * .1
    flap = cloth(g, d, [(0, .2), (pk, 1), (.28, .35), (d, 0)], 380, 1700, g.uniform(21, 34)); br = puff(g, .16, [(0, 0), (.02, 1), (.08, .5), (.16, 0)], "x")
    return end(near(layer((0, dig * .5 + wind * e * 1.9 + flap * .9), (.004, br * .8)), "porch", .1), d, .1, .001)

# ------------------------------------------------------------------ pain and relief
_CRY = [  # length, pitch, mouth, how hard, folds, breath, voice break, puff at the end (start, strength)
    ("ow", .3, [(0, 430), (.045, 590), (.13, 520), (.3, 290)], [(0, "a"), (.1, "a"), (.24, "u")], [(0, 0), (.007, 1), (.12, .9), (.3, 0)], .45, .06, [(0, .35), (.05, 0)], None),
    ("oof", .22, [(0, 400), (.03, 440), (.22, 215)], [(0, "o"), (.08, "u"), (.22, "u")], [(0, 0), (.006, 1), (.09, .8), (.17, .1), (.22, 0)], .5, .14, None, (.11, .75)),
    ("ah!", .24, [(0, 520), (.03, 700), (.1, 640), (.24, 430)], [(0, "a"), (.24, "x")], [(0, 0), (.005, 1), (.1, .85), (.24, 0)], .4, .08, [(0, 0), (.1, 0), (.16, .5)], None),
    ("ugh", .25, [(0, 300), (.04, 350), (.25, 190)], [(0, "x"), (.12, "x"), (.25, "o")], [(0, 0), (.006, 1), (.12, .75), (.25, 0)], .42, .12, [(0, .6), (.25, .4)], None),
    ("ouh", .32, [(0, 360), (.06, 510), (.17, 470), (.32, 250)], [(0, "o"), (.07, "a"), (.2, "o"), (.32, "u")], [(0, 0), (.007, .9), (.06, 1), (.18, .7), (.32, 0)], .47, .09, None, None),
    ("eh!", .2, [(0, 560), (.025, 620), (.2, 400)], [(0, "e"), (.12, "x"), (.2, "x")], [(0, 0), (.005, 1), (.08, .8), (.2, 0)], .43, .1, [(0, .25), (.2, 0)], None),
    ("hff-ow", .33, [(0, 380), (.07, 420), (.12, 560), (.33, 270)], [(0, "x"), (.1, "a"), (.3, "u")], [(0, 0), (.007, .75), (.05, .4), (.09, 1), (.2, .75), (.33, 0)], .48, .16, [(.2, 0), (.3, .4)], None),
    ("waa", .34, [(0, 330), (.05, 480), (.12, 610), (.2, 480), (.34, 330)], [(0, "u"), (.05, "a"), (.34, "x")], [(0, 0), (.006, .85), (.07, 1), (.2, .7), (.34, 0)], .46, .07, [(0, 0), (.2, .3), (.34, .5)], None)]
@S("hurt", 8)
def hurt(g, k):
    """The slap on the belly comes first, the throat 6 ms later. Bite sits at 1 to 2 kHz, where the first two resonances of so small a mouth are."""
    _, d, p, m, a, oq, br, cr, pf = _CRY[k % len(_CRY)]; r = g.uniform(.95, 1.06); v = norm(bean(g, d, [(t, f * r) for t, f in p], m, a, g.uniform(.72, .79), oq, br, .016, .13, cr))
    v = v * (1 + .7 * np.exp(-T(len(v) / R)[:len(v)] / .035)); x = tube(norm(v) * .95, 1.9, .15); slap = thud(g, g.uniform(135, 165), .16, 3, .4, .8, .3) + ring(blow(.8, g, .4), [640, 1150, 1830], [.02, .014, .009], [.3, .3, .2], .16); parts = [(0, slap * 1.15), (.006, x)]
    if pf: parts.append((pf[0], puff(g, .16, [(0, 0), (.02, pf[1]), (.16, 0)], "o") * 2.2))
    return end(eq(near(layer(*parts), "porch", .13), "peak", 1500, 2.5, .7), d + .07, .06)
@S("downed", 2)
def downed(g, k):
    """The blow, the wind goes out, the bean hits the ground, and then the ears close: the room, the heart and one far bell through a wall."""
    d = 1.85; n = N(d); fall = .5 + .04 * k
    a = thud(g, 92, .4, 5, .5, 1.1, .24) + pad(ring(blow(.8, g, .4), [560, 980, 1500], [.03, .02, .012], [.4, .35, .2], .2), N(.4))
    v = norm(bean(g, .5, [(0, 470), (.04, 540), (.16, 380), (.5, 165)], [(0, "x"), (.1, "o"), (.4, "u")], [(0, 0), (.008, 1), (.12, .75), (.28, .3), (.5, 0)], .78, .56, .2, .02, .18, [(0, .3), (.1, 0), (.3, .5), (.5, .7)]))
    p = puff(g, .55, [(0, 0), (.03, .7), (.12, 1), (.3, .4), (.55, 0)], "o") * 1.5; t, q = crumbs(g, 80, .002, .05, 1.0)
    floor = thud(g, 68, .4, 8, .4, 1.2, .24) + grit(g, .4, t, q, 420, 3000, .5, .007) * .6 + pad(brass(g, 1250, .3, .5, .1, .12), N(.4))
    near_ = pad(near(layer((0, a), (.007, tube(v, 1.7) * .95), (.04, p), (fall, floor), (fall + .11, thud(g, 105, .25, 8, .2, .5, .33))), "porch", .15), n)
    far = np.zeros(n)     # what is left of the world
    for s, vv in ((.86, .9), (1.46, .6)): far += layer((0, np.zeros(n)), (s, lubdub(g, vv * .7, .17)))[:n]
    far += pad(layer((0, np.zeros(n)), (.8, mono(bells(62, 1, .5, g)) * .7), (.8, mono(bells(69, 1, .4, g)) * .35)), n); rumble = lp(pink(d, g)[:n], 260) * np.interp(T(d)[:n], [0, .5, .85, 1.4, d], [0, .1, .32, .2, 0])
    cut = np.interp(T(d)[:n], [0, fall, fall + .18, 1.0, d], [15000, 9000, 1300, 520, 330]); x = svf(svf(near_, cut, .7), cut * 1.4, .7) + svf(mono(inroom(far, "hall", .5))[:n] * .9, np.interp(T(d)[:n], [0, .9, d], [700, 700, 380]), .8) * .85 + rumble * .4
    return end(x, d, .3)
def bubble(g, f, d=.09, rise=.35, v=1.0):
    """An air bubble in soup: it rings at the pitch of its size and climbs as it nears the surface."""
    t = T(d); fr = f * (1 + rise * (t / d) ** 1.5); ph = 2 * np.pi * np.cumsum(fr) / R; e = np.minimum(1, t / .002) * np.exp(-t / (d * .24)); return (np.sin(ph) + .16 * np.sin(2.02 * ph) * np.exp(-t / .01)) * e * v
@S("heal", 3)
def heal(g, k):
    """Two gulps of broth and a warm kalimba underneath."""
    d = .68; lo, hi = ((74, 81), (77, 81), (72, 77))[k]; f = g.uniform(300, 350); cork = wood(g, 760, .07, .7, .12, .4)
    gulps = layer((0, bubble(g, f * 1.35, .07, .3, .5)), (.012, thud(g, 150, .1, 6, .2, .35)), (.085, bubble(g, f, .1, .8, .7)), (.135, bubble(g, f * 1.6, .06, .5, .3)), (.17, bubble(g, f * 1.25, .08, .7, .28)))
    x = layer((0, cork), (0, gulps * .55), (.006, mono(kalimba(lo, .4, .6, g)) * 1.1), (.115, mono(kalimba(hi, .5, .72, g)) * 1.25), (.115, mono(vibes(lo, .4, .4, g)) * .5), (.02, mono(marimba(lo - 12, .4, .45, g)) * .6))
    return end(near(x, "club", .13), d, .2)
def lubdub(g, v=1.0, gap=.17):
    """The two valves: lub is long and low, dub short and a little higher. Heard through your own bones, so nothing above 600 Hz."""
    x = layer((0, thud(g, 52, .3, 8, .35, .62, .22)), (0, thud(g, 126, .2, 4.5, .25, 1.3, .24)), (.01, thud(g, 205, .16, 3.5, .1, 1.1, .26)), (gap, thud(g, 68, .22, 7, .25, .3, .24)), (gap, thud(g, 158, .15, 4, .15, 1.0, .25)), (gap, thud(g, 262, .1, 3, .1, .5, .3)))
    return lp(tube(x * v * 1.5, 1.7, .2), 760, 1)
@S("heart", 3)
def heart(g, k):
    """A heart picked up: it beats twice in the hand, then opens into a chord."""
    d = 1.08; notes = ((62, 69, 74, 77), (62, 65, 69, 74), (65, 69, 74, 81))[k]; x = [(0, lubdub(g, .8, .16) * .75)]
    for i, m in enumerate(notes): s = .06 + i * .062 + g.normal(0, .004); x += [(s, mono(kalimba(m, .7, .55 + .08 * i, g)) * .95), (s + .004, mono(celesta(m + 12, .5, .4 + .05 * i, g)) * .34)]
    x += [(.05, mono(vibes(notes[0], .6, .5, g)) * .6), (.25, mono(vibes(notes[2], .6, .42, g)) * .45)]
    return end(near(layer(*x), "hall", .13), d, .32)
RIBS = 2.2
@S("heartbeat", 3)
def heartbeat(g, k):
    d = .4; n = N(d); rush = svf(pink(d, g)[:n], 330, .8, "band") * np.interp(T(d)[:n], [0, .04, .12, .2, .27, d], [0, .5, .15, .3, .1, 0]); gap = g.uniform(.158, .172)
    ribs = lp(tube(layer((0, np.zeros(n)), *[(s + .004, thud(g, f, .14, ms, .08, v, .2)) for s, f, ms, v in ((0, 208, 2.6, 1.0), (0, 287, 2.0, .8), (gap, 236, 2.4, .7), (gap, 318, 1.8, .55))])[:n] * RIBS, 1.5, .15), 900, 1)     # the rib cage answers at 200 to 320 Hz: all that a small speaker can play
    return end(pad(lubdub(g, .52, gap), n) + ribs + rush * .3, d, .08, .001, 32)
@S("critical")
def critical(g, k):
    """The body's own alarm: the heart slams twice, blood rushes in the ears, a sharp breath in, a thin whistle in the ear that fades."""
    d = 1.25; n = N(d); t = T(d)[:n]; b = pad(layer((0, lubdub(g, 1.25, .175) * 1.0), (.56, lubdub(g, 1.0, .17) * .8)), n); hit = pad(thud(g, 150, .3, 4, .5, 1.0, .2) + ring(blow(1, g, .3), [430, 720, 1080], [.07, .05, .03], [.5, .45, .3], .3), n)
    rush = (svf(pink(d, g)[:n], 420 + 260 * wander(d, 5, g)[:n], 1.0, "band") + .5 * svf(pink(d, g)[:n], 900, 1.2, "band")) * np.interp(t, [0, .05, .3, .5, .63, .85, d], [.2, .9, .35, .3, .7, .25, 0])
    gasp = np.zeros(n); s = N(.2); q = puff(g, .34, [(0, 0), (.12, .55), (.24, 1), (.28, .3), (.34, 0)], "x", .7); q = q * 1.9; vo = norm(bean(g, .16, [(0, 520), (.16, 690)], [(0, "x"), (.16, "a")], [(0, 0), (.05, .5), (.12, .35), (.16, 0)], .76, .75, .5, .03, .2)); gasp[s:s + len(q)] += q; gasp[s + N(.13):s + N(.13) + len(vo)] += vo * .2
    ear = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + .0012 * wander(d, 6, g)[:n])) / R) * a * (1 + .3 * wander(d, 9, g)[:n]) for f, a in ((1760, 1), (1766.5, .6), (2349, .3))) * np.interp(t, [0, .03, .3, d], [0, 1, .5, 0]) ** 1.5
    return end(tube(comp(b * 1.0 + hit * .7 + rush * 1.0 + gasp * 1.0 + ear * .05, -16, 3, .01, .09, 4), 1.6, .1), d, .3, .0005, 35)
MOTIF = ((-5, 0, .55), (0, 1, .62), (3, 2, .9), (2, 4.3, .6), (0, 5.3, .78))     # step from D, when (in short notes), how strong
@S("revive")
def revive(g, k):
    """Air comes back in, the bean says hah!, and the motif stands up with it."""
    d = 1.25; u = .088; x = [(0, thud(g, 118, .2, 5, .3, .55)), (0, puff(g, .24, [(0, .15), (.1, .5), (.19, 1), (.24, 0)], "x", .72) * .9)]
    f = 340; x.append((.235, norm(bean(g, .24, [(0, f), (.07, f * 1.5), (.24, f * 1.3)], [(0, "u"), (.05, "a"), (.24, "a")], [(0, 0), (.012, .9), (.1, .8), (.24, 0)], .74, .58, .14)) * .3))
    for st, b, v in MOTIF: s = .012 + b * u + g.normal(0, .004); x += [(s, mono(kalimba(74 + st, .5, v, g)) * 1.0), (s, mono(marimba(62 + st, .5, v, g)) * .8), (s + .003, mono(glock(86 + st, .4, v * .55, g)) * .16)]
    x += [(.012 + 2 * u - .03, mono(accordion(m, .62, .5, g)) * .3) for m in (62, 65, 69)]
    return end(near(layer(*x), "hall", .16), d, .35)
_SAY = [  # a bean chats: hm? / yee! / ho-ho / eh-oh / wuh? / nana
    (.4, [(0, 330), (.1, 300), (.3, 480), (.4, 500)], [(0, "m"), (.12, "m"), (.3, "u")], [(0, 0), (.02, .8), (.3, .9), (.4, 0)]),
    (.42, [(0, 420), (.1, 620), (.25, 700), (.42, 520)], [(0, "i"), (.1, "i"), (.42, "e")], [(0, 0), (.02, .8), (.12, 1), (.42, 0)]),
    (.42, [(0, 380), (.12, 330), (.2, 420), (.42, 290)], [(0, "o"), (.42, "o")], [(0, 0), (.015, .9), (.12, .5), (.16, .03), (.2, 1), (.3, .6), (.42, 0)]),
    (.44, [(0, 470), (.12, 440), (.2, 340), (.44, 310)], [(0, "e"), (.14, "e"), (.24, "o"), (.44, "u")], [(0, 0), (.015, 1), (.13, .7), (.18, .4), (.24, .9), (.44, 0)]),
    (.4, [(0, 290), (.12, 340), (.4, 560)], [(0, "u"), (.12, "x"), (.4, "a")], [(0, 0), (.02, .8), (.2, 1), (.4, 0)]),
    (.46, [(0, 440), (.1, 460), (.17, 390), (.27, 550), (.46, 430)], [(0, "m"), (.05, "a"), (.13, "a"), (.18, "m"), (.23, "a"), (.46, "x")], [(0, 0), (.02, .5), (.06, 1), (.13, .8), (.18, .45), (.24, 1), (.46, 0)])]
@S("emote", 6)
def emote(g, k):
    d, p, m, a = _SAY[k]; r = g.uniform(.96, 1.05); x = norm(bean(g, d, [(t, f * r) for t, f in p], m, a, .74, .58, .1, .01, .08)); x = x + .5 * layer((0, np.zeros(len(x))), (.0, puff(g, .05, [(0, 0), (.008, .8), (.05, 0)], "o")))[:len(x)]
    return end(near(tube(x, 1.3), "porch", .14), d + .08, .07)

# ------------------------------------------------------------------ gold
def coin_hit(g, f0, d=.3, v=1.0, ring_=.26, soft=.3, rich=(1, 1, 1, 1, 1, 1, 1, 1)):
    """A thick gold coin struck on its edge. The modes of a free disc are 1 : 1.73 : 2.33 : 3.91 : 4.11 : 6.3; a raised rim stiffens it a little,
    here just enough that the second and third fall on a seventh and a tenth (1.78, 2.38): a real disc, but a friendly one. Never quite round, so its modes come in pairs that beat."""
    r = np.array([1, 1 + g.uniform(.005, .014), 1.782, 2.378, 2.378 * (1 + g.uniform(.003, .009)), 4.0, 4.12, 6.3]); f = f0 * r * np.exp(g.normal(0, .0011, 8)); a = np.array([1, .45, .27, .33, .16, .13, .08, .04]) * g.uniform(.65, 1.35, 8) * rich   # rich: weight of every mode, for a coin heard alone
    return hp(ring(blow(soft, g, .1), f, ring_ * np.array([1, .9, .55, .5, .45, .25, .22, .12]) * g.uniform(.85, 1.15, 8), a, d), f0 * .6) * v
def purse(g, d=.1, v=1.0):
    """Leather with coins in it gives way: a soft low bump and a few dull edges sliding."""
    n = N(d); x = pad(thud(g, g.uniform(215, 270), d, 4, .15, .5, .3), n); t = np.sort(g.uniform(.002, .05, 5)); return (x + ring(hits(n, t, g.uniform(.1, .35, 5), .4), [1480, 2210, 3300], [.012, .009, .006], [.4, .3, .1], d) + lp(pink(d, g)[:n], 1500) * np.exp(-T(d)[:n] / .014) * .12) * v
COIN_RICH, COIN_OTHER = (1, 2.0, 2.1, 1.15, 1.15, .8, .8, 2), .66     # a strong twin that beats 6 to 16 times a second, and more metal above; most of it is gone after 60 ms (the .996 in coin puts D in the middle of the pair)
@S("coin", 8)
def coin(g, k):
    """It rings at once, 35 ms later it has settled against another coin (a fourth lower) and the leather, and is quiet soon after."""
    d = .29; f = float(hz(COIN)) * .996; land_ = g.uniform(.028, .046); other = coin_hit(g, f * 2 ** ((-5, -7, -5, -12)[k % 4] / 12) * g.uniform(.998, 1.002), .16, COIN_OTHER, .13, .4, COIN_RICH)
    x = layer((0, coin_hit(g, f, d, 1.0, g.uniform(.19, .3), g.uniform(.2, .34), COIN_RICH)), (land_, other), (land_ - .01, purse(g, .12, .3)))
    return end(lp(near(x, "booth", .06), 9500, 1), d, .09, .0004, 120)
@S("coin_shimmer")
def coin_shimmer(g, k):
    """A rain of single coins, 46 a second, all different, laid round a ring of 9 s so there is no seam. None stands out, so the ear finds no landmark."""
    d = 9.0; n = N(d); out = np.zeros(n + N(.5)); M = int(46 * d); bank = [[(coin_hit(g, float(hz(m)), .32, 1.0, g.uniform(.1, .24), g.uniform(.3, .55))) for _ in range(5)] for m in PENTA_D + [81, 84]]; w = np.array([1, .9, .8, .9, .55, .35, .9, .8]); w /= w.sum()
    for i in range(M):
        s = int((i + g.uniform(-.9, .9)) / M * n) % n; x = bank[g.choice(8, p=w)][g.integers(5)] * g.uniform(.35, .9); out[s:s + len(x)] += x
        if i % 5 == 0: x = purse(g, .1, g.uniform(.15, .35)); out[s:s + len(x)] += x
    y = out[:n]; y[:len(out) - n] += out[n:]; w3 = np.concatenate([y, y, y]); w3 = lp(hp(near(w3, "porch", .16)[:3 * n], 150), 8500, 1); return w3[n:2 * n]     # treated three times round, the middle is kept: still a ring
def glass(g, f0, d, v=1.0, t60=.7):
    """A blown glass ball tapped with a knuckle: modes go up with the square of their number."""
    r = np.array([1, 1.004, 2.32, 2.34, 4.25, 6.63]); return ring(blow(.33, g, .1), f0 * r * np.exp(g.normal(0, .001, 6)), t60 * np.array([1, .95, .5, .48, .25, .14]), np.array([1, .5, .55, .3, .24, .1]) * g.uniform(.7, 1.3, 6), d) * v
@S("core", 4)
def core(g, k):
    """A humming glass heart of a machine caught in the hand: thump of the palm, three glass notes, a brass cage that rattles."""
    d = .76; notes = ((74, 81, 86), (77, 84, 89), (69, 74, 81), (74, 79, 84))[k]; x = [(0, thud(g, 165, .14, 4, .2, .4)), (.004, brass(g, 1320, .2, .4, .08, .13)), (.03, brass(g, 1490, .2, .4, .07, .07))]
    for i, m in enumerate(notes): x += [(i * .058, glass(g, float(hz(m)), d - .1, (.6, .7, .8)[i], .62)), (i * .058, mono(vibes(m - 12 if m > 80 else m, .4, .5, g)) * .55)]
    return end(near(layer(*x), "plate", .12), d, .25)
def hinge(g, d, r0, r1, v=1.0):
    """A dry hinge sticks and slips; the lid is the soundboard. It speeds up as the lid swings."""
    n = N(d); rate = np.interp(np.arange(n) / R, [0, d * .5, d], [r0, (r0 + r1) * .6, r1]) * (1 + .22 * wander(d, 18, g)[:n]); ph = np.cumsum(rate) / R; t = np.nonzero(np.diff(np.floor(ph)) > 0)[0] / R; e = np.interp(t, [0, d * .3, d * .8, d], [.3, 1, .7, .1]) * g.uniform(.5, 1.1, len(t))
    return ring(hits(n, t, e, .5), [310, 520, 830, 1240, 1710, 2300], [.03, .025, .02, .014, .01, .008], [.7, .8, 1, .7, .45, .2], d + .05) * v
@S("chest", 2)
def chest(g, k):
    d = 1.8; x = [(0, wood(g, 330, .15, .7, .06, .55)), (.002, brass(g, 1080, .25, .35, .13, .3)), (.045, thud(g, 125, .2, 5, .2, .6)), (.05, hinge(g, .25, 38, 120, .4)), (.315, thud(g, 104, .3, 5, .3, .8)), (.315, wood(g, 236, .25, 2.0, .06, .6)), (.33, brass(g, 1400, .2, .4, .09, .12))]
    for i in range(16): s = .33 + g.gamma(2.0, .1); x.append((s, coin_hit(g, float(hz(g.choice([81, 84, 86, 89, 91]))), .3, g.uniform(.05, .17), .18, .4)))
    for j in range(4): x.append((.34 + .07 * j, purse(g, .1, .35)))
    u = .092
    for st, b, v in MOTIF: s = .37 + b * u + g.normal(0, .004); x += [(s, mono(celesta(74 + st, .7, v, g)) * 1.0), (s + .002, mono(glock(86 + st, .5, v * .7, g)) * .22), (s, mono(kalimba(62 + st, .6, v, g)) * .6)]
    x += [(.37 + 5.3 * u, mono(vibes(m, .7, .45, g)) * .4) for m in (62, 69, 77)]
    return end(near(layer(*x), "hall", .13), d, .45)

# ------------------------------------------------------------------ bells and calls
def doorbell(g, f0, d, v=1.0, t60=.8):
    """The little brass bell over a shop door. Cast bells have a minor third in them, so it sits in D minor by nature."""
    r = np.array([.5, 1, 1.004, 1.19, 1.5, 2.0, 2.51, 2.98, 4.02]); return ring(blow(.35, g, .15), f0 * r * np.exp(g.normal(0, .0008, 9)), t60 * np.array([1.1, 1, .9, .7, .45, .5, .3, .22, .12]), np.array([.35, 1, .4, .3, .16, .5, .14, .12, .04]) * g.uniform(.75, 1.25, 9), d) * v
@S("shop_ping", 3)
def shop_ping(g, k):
    d = .68; a, b = ((81, 86), (77, 84), (79, 86))[k]; gap = .088; x = layer((0, wood(g, 520, .1, .6, .08, .22)), (0, doorbell(g, float(hz(a)), .55, .55, .45)), (gap, doorbell(g, float(hz(b)), .55, .75, .6)), (gap + .002, mono(kalimba(b - 12, .4, .6, g)) * .8))
    return end(near(lp(x, 9000, 1), "club", .12), d, .22)
@S("ping", 2)
def ping(g, k):
    """Look here: a knock on a hollow post and a glass tapped twice, the second like an answer from over there."""
    d = .84; x = layer((0, wood(g, 610, .15, .5, .05, .8)), (0, thud(g, 190, .12, 4, .2, .35)), (.004, glass(g, float(hz(86)), .7, .7, .55)), (.004, mono(marimba(74, .4, .7, g)) * .8), (.17, lp(glass(g, float(hz(86)), .6, .33, .5) + pad(wood(g, 610, .12, .8, .06, .2), N(.6)), 3500, 1)), (.17, mono(marimba(81, .4, .4, g)) * .4))
    return end(near(x, "hall", .16), d, .3)

# ------------------------------------------------------------------ the machine in the village hall
def button(g, f0, d, v=1.0, up=.036, back=.35):
    """A turned wooden button in a brass collar: it bottoms out on felt and wood, the spring brings it back."""
    x = wood(g, f0, .06, .75, .085, 1.0) + pad(thud(g, f0 * .42, .05, 2.2, .1, .35, .22), N(.06)) + brass(g, 1750, .06, .4, .025, .07)
    return pad(layer((0, x), (up, wood(g, f0 * 1.33, .05, .6, .1, back))), N(d)) * v
@S("ui_click", 6)
def ui_click(g, k): return end(near(button(g, g.uniform(500, 545), .085, 1, g.uniform(.03, .038), .32), "booth", .05), .085, .025, .0003, 130)
@S("ui_hover", 6)
def ui_hover(g, k):
    """A fingertip passing over the edge of a wooden key."""
    return end(lp(wood(g, g.uniform(780, 900), .045, .8, .11, 1.0), 2600, 1), .045, .018, .0003, 240)
@S("ui_slider", 6)
def ui_slider(g, k):
    """One tooth of a ratchet: a wooden pawl drops off, a brass wheel answers dully."""
    return end(lp(layer((0, wood(g, g.uniform(700, 760), .04, .6, .12, .9)), (.0015, brass(g, 1620, .04, .5, .018, .28)), (.011, wood(g, 1040, .025, .7, .14, .22))), 5000, 1), .042, .016, .0003, 200)
@S("ui_count", 5)
def ui_count(g, k):
    """One coin more on the heap: edge on edge, already held by its neighbours."""
    f = float(hz((86, 89, 86, 84, 91)[k])); return end(lp(layer((0, coin_hit(g, f, .05, 1, .045, .5)), (.0, purse(g, .045, .55)), (.009, coin_hit(g, f * .749, .035, .25, .03, .5))), 7000, 1), .05, .018, .0004, 120)
def ratchet(g, times, f=820, v=1.0): return layer(*[(t, layer((0, wood(g, f * (1 + .05 * i), .05, .6, .11, .8)), (.0015, brass(g, 1500, .05, .5, .025, .2))), v * g.uniform(.75, 1.1)) for i, t in enumerate(times)])
@S("ui_open")
def ui_open(g, k):
    """A lever, four teeth of a wheel, leather sliding, a tin flap that stands up."""
    d = .46; x = layer((0, button(g, 430, .1, .45, .03, 0)), (.02, ratchet(g, (.02, .056, .087, .113), 640, .3)), (.0, cloth(g, .3, [(0, .1), (.12, .6), (.3, 0)], 420, 1900) * .5), (.165, wood(g, 610, .15, .7, .06, .55)), (.166, brass(g, 1174.7, .28, .4, .16, .3)), (.165, mono(kalimba(74, .3, .45, g)) * .5), (.09, mono(kalimba(69, .3, .38, g)) * .4))
    return end(near(x, "porch", .1), d, .13)
@S("ui_close")
def ui_close(g, k):
    """The flap falls, a book of leather shuts."""
    d = .32; x = layer((0, wood(g, 560, .1, .8, .08, .45)), (.0, brass(g, 1046, .16, .5, .07, .16)), (.0, cloth(g, .12, [(0, .5), (.05, .5), (.12, 0)], 420, 1500) * .5), (.068, wood(g, 350, .2, 1.3, .07, .9)), (.068, thud(g, 140, .18, 5, .25, .6)), (.07, puff(g, .1, [(0, .5), (.1, 0)], "o") * .25))
    return end(near(x, "porch", .09), d, .1)
@S("ui_deny", 2)
def ui_deny(g, k):
    """Nuh-uh: two knocks on a hollow box, the second lower, and a bean that hums along with closed lips."""
    d = .36; f = 330; a, b = .0, .135; box = lambda f, v: wood(g, f, .16, 1.6, .055, v, .02) + pad(thud(g, f * .5, .14, 5, .05, .5 * v, .2), N(.16))
    v = norm(bean(g, .3, [(0, 330), (.09, 325), (.14, 262), (.3, 235)], [(0, "m"), (.03, "x"), (.08, "m"), (.15, "m"), (.18, "x"), (.3, "m")], [(0, 0), (.012, .9), (.08, .5), (.115, 0), (.135, .05), (.15, 1), (.22, .6), (.3, 0)], .8, .62, .06, .008, .06))
    return end(near(lp(layer((a, box(f * 1.12, .8)), (b, box(f * .89, 1.0)), (.004, v * .42)), 5200, 1), "porch", .09), d, .09)
@S("ui_buy", 2)
def ui_buy(g, k):
    """The till: key down, the drawer runs out on its rail, the bell, coins thrown in."""
    d = 1.0; x = [(0, button(g, 400, .12, .8, .04, .2)), (.002, brass(g, 940, .2, .4, .09, .2)), (.03, ratchet(g, (0, .024, .046), 700, .22)), (.05, cloth(g, .14, [(0, .2), (.09, .8), (.14, .3)], 300, 1300) * .55), (.165, wood(g, 250, .2, 1.5, .06, .8)), (.165, thud(g, 120, .2, 5, .25, .55)), (.075, doorbell(g, float(hz(86)), .85, .62, .75)), (.077, mono(kalimba(74, .5, .6, g)) * .6)]
    for i, m in enumerate((81, 86, 84, 89, 93)[: 4 + k]): s = .2 + .052 * i + g.normal(0, .006); x += [(s, coin_hit(g, float(hz(m)), .3, .36 + .03 * i, .2, .4)), (s + .02, purse(g, .1, .22))]
    return end(near(layer(*x), "club", .1), d, .3)
@S("ui_unlock")
def ui_unlock(g, k):
    """A small ceremony: the bolt springs back, the church bell, and three of the brigade's horns play the head of the motif: A, D, F."""
    d = 1.36; x = [(0, wood(g, 360, .15, 1.2, .06, .26)), (.001, brass(g, 1175, .25, .5, .14, .1)), (.03, thud(g, 130, .2, 5, .3, .4)), (.03, mono(bells(74, 1.0, .62, g)) * .8), (.03, mono(bells(62, 1.0, .45, g)) * .4)]
    for m, s, l, v in ((69, .04, .09, .62), (74, .155, .09, .7), (77, .27, .52, .82)): x += [(s - .012, mono(trumpet(m, l, v, g, "" if l > .3 else ".")) * .85), (s, mono(glock(m + 12, .4, v * .7, g)) * .24)]
    for m in (57, 62, 65): x.append((.255, mono(horns(m, .52, .62, g)) * .42))
    for i in range(7): x.append((.3 + .045 * i + g.normal(0, .008), coin_hit(g, float(hz(PENTA_D[[0, 2, 1, 3, 4, 3, 5][i]])), .3, .08, .2, .4)))
    return end(near(layer(*x), "hall", .15), d, .4)

if __name__ == "__main__":
    want = sys.argv[1] if len(sys.argv) > 1 else ""
    for name, (fn, n) in BOOK.items():
        if want in name: takes(name, fn, n); print(name, n or TARGETS[name]["n"], flush=True)
