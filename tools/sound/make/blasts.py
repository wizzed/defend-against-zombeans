"""Turrets, explosions and the building site.   python tools/sound/make/blasts.py [filter]

Built from what happens, not from what a synthesizer has: a pressure front (Friedlander wave) and its bounce off the ground, a fireball that is
turbulent noise losing its highs, ground and timber and tin as banks of ringing modes, bubbles by Minnaert's formula, sparks as single impulses,
bending waves in wire and ice (highs arrive first), wood that breaks fibre by fibre, and pieces that land and bounce one after another."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from desk import *
from scipy.ndimage import map_coordinates
from instruments import struck as S, winds as W
REG = {}
def snd(name, **k):
    def deco(fn): REG[name] = (fn, k); return fn
    return deco

# ================================================================ tools of this workshop
def N(d): return int(round(d * R))
def j(g, x, a=.05): return x * float(np.exp(np.clip(g.normal(0, a), -2.2 * a, 2.2 * a)))
def nrm(x): return x / (np.abs(x).max() + 1e-12)
def mix(d, *parts):
    """mix(seconds, (start, sound, gain), ...): every sound is brought to peak 1 first, so gains can be compared. Mono."""
    out = np.zeros(N(d))
    for at, x, a in parts:
        x = nrm(mono(x)) * a; i = max(0, N(at)); k = min(len(x), len(out) - i)
        if k > 0: out[i:i + k] += x[:k]
    return out
def ring(x, f, t60, a, d, bend=None):
    """Modes struck by x; bend multiplies all pitches, one value a millisecond."""
    return pad(S.ring(x, f, t60, a, d + .001, 0.0, bend)[:, 0], N(d))
def drop(d, amount, tau): return 1 + amount * np.exp(-np.arange(int(d * 1000) + 2) / 1000 / tau)   # a bend for ring
def air(x, name, amount): return mono(inroom(x, name, amount))
def done(x, d, out=.05, mids=-4.0, low=28, top=None, tilt=0.0, hot=0.0, lane=0.0):
    """Length, the painful band a little back, rumble nobody hears away, quiet end. tilt: dB more above 700 Hz.
    hot: the very tips are rounded by about that many dB, as tape does, so the desk need not. lane: dB at 750 Hz, where the bullets knock."""
    x = eq(hp(pad(mono(x), N(d)), low), "peak", 3900, mids - tilt * .8, .75); x = eq(x, "high", 700, tilt, .6) if tilt else x; x = lp(x, top, 2) if top else x; x = eq(x, "peak", 750, lane, .6) if lane else x
    x = over(lambda v: np.tanh(v * amp(hot)), hp(nrm(x), 25, 1)) if hot else x; x = fade(x, .0002, out); w = np.hanning(len(x)); return x - w * x.sum() / w.sum()   # no offset, or the desk would leave a step at the end
def speed(x, rate):
    """Tape speed as a curve: pitch and time move together, as with anything that spins up or runs down."""
    r = np.interp(np.linspace(0, 1, int(len(x) / np.mean(rate)) + 1), np.linspace(0, 1, len(rate)), rate); p = np.cumsum(r); p = p[p < len(x) - 2]; return map_coordinates(x, [p], order=3)

def front(ms, g, rough=.2):
    """The pressure of a blast: a jump, a fall below normal pressure, a slow return. ms is how long it pushes: 1 a cracker, 12 a big shell."""
    n = int(ms * R / 1000 * 7); u = np.arange(n) / (ms * R / 1000); p = (1 - u) * np.exp(-u); return fade(p * (1 + rough * lp(g.standard_normal(n), 3000, 1) * 2), .00006, ms / 1000)
def ground(ms, f0, t60, d, g, fall=.5):
    """The earth answers: a handful of heavily damped modes. The ones at 2 to 6 times f0 are the partner for small speakers."""
    r = np.array([1, 1.52, 2.17, 2.93, 3.9, 5.2, 6.9]) * np.exp(g.normal(0, .035, 7)); a = np.array([1, .8, .85, .7, .5, .36, .24]) * g.uniform(.75, 1.3, 7); return ring(S.blow(ms, g, .3), f0 * r, t60 / r ** .75, a, d, drop(d, fall, .022))
def fire(d, hi, lo, tau, t60, g, lumps=.55):
    """Fireball: turbulence whose spectrum falls as it cools, in lumps of several sizes."""
    t = T(d); c = (lo + (hi - lo) * np.exp(-t / tau)) * np.exp(wander(d, 22, g, .35)); x = svf(pink(d, g), c, .6)
    return x * perc(d, .0015, t60) * (1 + .8 * np.exp(-t / .05)) * np.maximum(.05, 1 + lumps * wander(d, 11, g) + lumps * .7 * wander(d, 38, g))
WOOD = np.array([1, 1.56, 2.21, 2.93, 3.87, 5.1, 6.8])
def piece(kind, g, size=1.0, v=1.0):
    """One thing hits something once. kind: stone wood tin ice glass earth ember bolt."""
    k = lambda n, a=.06: np.exp(g.normal(0, a, n))
    if kind == "wood": f = 330 / size * WOOD * k(7); return ring(S.blow(.7 * size ** .5 / v ** .3, g, .3), f, 48 / f * k(7, .2), np.array([1, .9, .8, .55, .4, .22, .12]) * k(7, .35), .28 * max(1, size ** .5))
    if kind == "stone": f = 840 / size * np.array([1, 1.37, 1.83, 2.52, 3.3, 8.7]) * k(6, .1); return ring(S.blow(.3 * size ** .6, g, .5), f, 26 / f, np.array([1, 1, .7, .45, .25, .2]) * k(6, .3), .12)
    if kind == "tin": f = np.array([430, 612, 634, 903, 941, 1386, 1421, 1978, 2030, 7100, 9000]) / size * k(11, .03); return ring(S.blow(.3 / v ** .3, g, .3), f, .15 / (1 + f / 3000), np.array([.7, .6, .6, .9, .8, .9, .7, .55, .5, .14, .1]) * k(11, .3), .25)
    if kind in ("ice", "glass"): q = 1 if kind == "ice" else 2.4; f = 1250 / size * np.array([1, 1.19, 1.53, 1.94, 6.1, 7.4, 9.2]) * k(7, .07); return ring(S.blow(.12, g, .4), f, q * np.array([.075, .06, .05, .04, .03, .022, .016]), np.array([1, .8, .7, .4, .45, .4, .3]) * k(7, .4), .13 * q)
    if kind == "bolt": f = 980 / size * np.array([1, 1.62, 2.33, 7.4, 9.8]) * k(5, .08); return ring(S.blow(.14, g, .3), f, np.array([.045, .035, .025, .016, .01]), np.array([1, .8, .5, .22, .15]) * k(5, .3), .09)
    if kind == "ember": f = np.array([820, 1450, 2100, 7900]) * k(4, .25); return ring(S.blow(.2, g, .6), f, .008, [1, .9, .5, .4], .025)
    return lp(white(.09, g), 420 / size, 2) * perc(.09, .002, .06 * size)
def bits(d, n, t0, spread, kinds, g, size=(.7, 1.5), bounce=2, big_first=False):
    """n pieces rain down between t0 and t0 + spread; each hops a few times, lower and quicker each time."""
    out = np.zeros(N(d) + R // 2); ts = np.sort(t0 + spread * g.beta(1.2, 1.9, n))
    for i, t in enumerate(ts):
        s = float(np.exp(g.uniform(np.log(size[0]), np.log(size[1])))); a = min(1.6, float(np.exp(g.normal(-.7, .55)))) * s ** .4; gap = g.uniform(.045, .1) * s ** .3; kd = kinds[int(g.integers(len(kinds)))]
        for _ in range(1 + int(g.integers(0, bounce + 1))):
            k = N(t)
            if k >= N(d): break
            p = nrm(piece(kd, g, s, max(.15, a))) * a; out[k:k + len(p)] += p[:len(out) - k]; t += gap; gap *= .62; a *= .42
    return out[:N(d)]
def canyon(x, g, walls, d):
    """The walls answer: each echo is later, darker and smeared, for rock is rough. walls: (seconds, gain, highest Hz)."""
    out = np.zeros(N(d))
    for t, a, c in walls:
        s = g.standard_normal(N(.05)) * np.exp(-np.arange(N(.05)) / R / .016); s[0] = 3; s /= np.sqrt((s ** 2).sum()); y = lp(fftconvolve(x, s), c, 2)[:max(0, len(out) - N(t))] * a; out[N(t):N(t) + len(y)] += y
    return out
def bubble(f, g, v=1.0, rise=.12):
    """A gas bubble closing in thick soup: Minnaert pitch f, damped by heat and sound, the pitch climbs as it nears the surface."""
    b = .043 * f + .0014 * f ** 1.5; d = min(.3, 5.5 / b); t = T(d); return v * np.sin(2 * np.pi * f * t * (1 + rise * b * t / 2)) * np.exp(-b * t) * np.minimum(1, t * f * 2)
def boil(d, rate, lo, hi, g, rise=.12):
    out = np.zeros(N(d) + R // 2); n = np.broadcast_to(np.asarray(rate, float), (N(d),)); hits = np.nonzero(g.random(N(d)) < n / R)[0]
    for i in hits: f = float(np.exp(g.uniform(np.log(lo), np.log(hi)))); b = bubble(f, g, (lo / f) ** .45 * g.uniform(.25, 1), rise * g.uniform(.5, 2)); out[i:i + len(b)] += b[:len(out) - i]
    return out[:N(d)]
def wire(d, D, g, lo=150, hi=5000, trips=6, loss=.62):
    """A knock running along a taut wire, a rail or a sheet of ice and back: in stiff things the highs run ahead. D: 1000 Hz arrives after D/31.6 s."""
    n = N(d) * 2; f = np.fft.rfftfreq(n, 1 / R); w = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4); H = sum((loss ** k) * (-1) ** k * np.exp(-1j * 4 * np.pi * D * (2 * k + 1) * np.sqrt(f) * j(g, 1, .004)) / (1 + f * k / 4000) for k in range(trips)); return np.fft.irfft(H * w, n)[:N(d)]
def sparks(d, rate, g, jit=.12, gate=None):
    """Discharges: each a single needle; rate per second (number or curve), never quite even."""
    r = np.broadcast_to(np.asarray(rate, float), (N(d),)); ph = np.cumsum(r / R); k = np.arange(1, int(ph[-1]) + 1); i = np.searchsorted(ph, k + g.normal(0, jit, len(k))).clip(0, N(d) - 1); x = np.zeros(N(d)); np.add.at(x, i, np.exp(g.normal(0, .5, len(k))) * g.choice([-1, 1, 1], len(k))); return x if gate is None else x * gate
def arcs(d, rate, g, gate=None, f=(430, 790, 1270, 1880, 7600), t60=(.011, .009, .007, .005, .003), a=(1, .9, .8, .6, .5)):
    """An electric arc: needles heard through hot air and the can it jumps from."""
    return ring(fftconvolve(sparks(d, rate, g, .2, gate), S.blow(.09, g, .3))[:N(d)], np.array(f) * j(g, 1, .06), t60, a, d)
def crack(d, g, body, dens=900, tau=.012, sharp=1.0):
    """Wood giving way: hundreds of fibres, most of them small, crowded round one moment; body = modes of the timber."""
    n = int(dens * d); t = np.abs(g.normal(0, tau, n)) * np.where(g.random(n) < .25, 3, 1); a = np.minimum(8, g.pareto(1.5, n) + .1); x = S.pulses(N(d), t, a * g.choice([-1, 1], n), .1); f = body * WOOD * np.exp(g.normal(0, .05, 7)); return nrm(ring(x, f, 40 / f, [1, .9, .9, .8, .6, .45, .3], d)) + sharp * .5 * nrm(bp(x, 600, 2400, 1))
def creak(d, rate, body, g, hard=.25):
    """Stick and slip: a hinge or a beam grabs, lets go, grabs; the pulses drive the wood."""
    x = fftconvolve(sparks(d, rate, g, .07), S.blow(hard, g, .3))[:N(d)]; f = body * WOOD; return ring(np.abs(x) if len(x) else x, f, 30 / f, [.7, 1, 1, .8, .6, .3, .15], d)
def rubbed(d, f, t60, a, g, force=None):
    """Glass or metal kept ringing by rubbing or hot air: alive, for the push is never even."""
    x = g.standard_normal(N(d)) * (1 if force is None else force); return ring(x, f, t60, np.asarray(a, float) * np.sqrt(np.asarray(f, float) / 300), d)
def gust(d, path, g, q=1.2, body=.5):
    """Moving air: noise in a moving opening, with flutter."""
    f = curve(path, d) * np.exp(wander(d, 9, g, .12)); return (svf(pink(d, g), f, q, "band") + body * svf(pink(d, g), f * .55, .6)) * (1 + .3 * wander(d, 17, g))
def bean(g, m, d, path, v=.8, size=.74, k="!", rate=None):
    """A small bean's throat. path: vowels (a o u e i m) in time; rate bends the whole take like a tape."""
    x = mono(W._sing(m, d, v, g, k, path, size, 1.0, "vill%d" % int(g.integers(7)), None, att=.012, rel=.05, vib=None, jit=.008, shim=.09, air=-22, top=7000)); return x if rate is None else speed(x, rate)
def loop(x, over=.25): return seamless(x, over)

# ================================================================ explosions
def blast(g, d, ms, f0, hi, lo, tau, t60, drive=2.0, bite=.4, thump=.9, t_thump=.3, fireball=.8, lumps=.55):
    """The blow itself: front, its bounce off the ground, a dry crack in the air, the earth, the fireball."""
    x = mix(d, (0, front(ms, g), 1), (ms * .0007 + .0012, lp(front(ms * .7, g), 1800, 1), .5), (0, bp(white(.03, g), 650, 2300, 1) * perc(.03, .0003, .025), bite), (0, hp(white(.006, g), 7000, 1) * perc(.006, .0002, .005), bite * .25), (.0005, ground(ms * .8, f0, t_thump, d, g), thump), (0, fire(d, hi, lo, tau, t60, g, lumps), fireball))
    return tube(x * .8, drive)
@snd("explosion_small")
def _(g, k):   # a biscuit tin of powder: one push, a handful of gravel, over
    d = j(g, .42, .06); x = mix(d, (0, blast(g, d, j(g, 2.6, .15), j(g, 76, .1), 7000, 480, j(g, .045, .15), .24, 2.0, .6, .75, .15, 1.0), 1), (0, bits(d, 5, .1, .24, ["stone", "earth", "stone", "wood"], g, (.6, 1.6), 1), .13))
    return done(air(x, "porch", .07), d, .1, -6, hot=7, lane=-4)
@snd("explosion_medium")
def _(g, k):
    d = j(g, 1.02, .05); b = blast(g, d, j(g, 5, .12), j(g, 52, .08), 8000, 380, j(g, .08, .15), .62, 2.3, .6, .85, .26, 1.25)
    x = b + mix(d, (0, bits(d, 12, .16, .62, ["stone", "wood", "earth", "stone", "tin"], g, (.6, 2.2)), .3)) + canyon(b, g, [(j(g, .17), .2, 1300), (j(g, .29), .13, 800)], d)
    return done(air(x, "porch", .08), d, .25, -6, hot=4, lane=-4)
@snd("explosion_big")
def _(g, k):   # the sum of a shell, the field it hit and the canyon behind
    d = j(g, 1.75, .04); b = blast(g, d, j(g, 9, .1), j(g, 39, .06), 9000, 300, j(g, .13, .12), 1.15, 2.7, .6, .95, .42, 1.5, .5)
    b2 = mix(d, (j(g, .055, .2), lp(blast(g, .7, 6, 60, 2600, 160, .07, .4, 1.8, .15), 2200), .4))   # the ground heaves: a second, duller push
    x = b + b2 + mix(d, (0, bits(d, 24, .2, 1.2, ["stone", "stone", "wood", "earth", "tin"], g, (.6, 3.2)), .36)) + canyon(b, g, [(j(g, .21), .26, 1500), (j(g, .37), .2, 950), (j(g, .6), .15, 600)], d)
    return done(air(x, "cave", .06), d, .5, -6, 24, hot=6)
@snd("explosion_acid")
def _(g, k):   # somebody drops a boulder in a boiling pot of soup
    d = j(g, .72, .04); t = T(d); b = blast(g, d, 2.6, j(g, 88), 1900, 260, .03, .16, 1.8, .2, .9, .17, .7)
    glug = boil(d, 85 * np.exp(-t / .2) + 9, 170, 560, g, .09); fizz = boil(d, 900 * np.exp(-t / .3), 800, 2300, g, .06) ; hiss = hp(dust(d, 2600 * np.exp(-t / .22), g), 7200, 2)
    splash = svf(white(d, g), 500 + 1500 * np.exp(-t / .05), .9, "band") * perc(d, .003, .22) * (1 + .7 * wander(d, 60, g))
    return done(air(mix(d, (0, b, .9), (.004, splash, .75), (.012, glug, .6), (.02, fizz, .5), (.02, hiss, .3)), "porch", .07), d, .16, -5)
@snd("explosion_frost")
def _(g, k):   # water freezes at once, the sheet cracks, the pieces fall
    d = j(g, .56, .04); t = T(d); b = blast(g, d, 1.8, j(g, 120), 2400, 420, .02, .11, 1.6, .45, .6, .09, .7)
    x = S.pulses(N(d), g.exponential(.045, 170), np.minimum(6, g.pareto(1.6, 170) + .15) * g.choice([-1, 1], 170), .09); f = np.array([860, 1130, 1490, 1870, 2260, 7300, 9100, 11800]) * j(g, 1, .06); ice = ring(x, f, [.03, .026, .022, .018, .014, .008, .006, .005], [.8, 1, 1, .7, .4, .5, .45, .35], d)
    zing = wire(.3, j(g, .55, .2), g, 500, 2300, 3, .5)   # what a frozen lake does
    return done(air(mix(d, (0, b, 1), (0, ice, .8), (.006, zing, .3), (0, bits(d, 13, .07, .36, ["ice", "ice", "glass"], g, (.65, 1.7), 2), .34), (0, hp(white(d, g), 7500) * perc(d, .004, .3), .07)), "ice", .05), d, .14, -6, hot=6)
@snd("explosion_emp")
def _(g, k):   # the capacitors let go, arcs run over the tin, the transformer dies
    d = j(g, .86, .04); t = T(d); b = blast(g, d, 2.2, j(g, 82), 4500, 500, .03, .16, 2.0, .6, .8, .16, .8)
    f0 = j(g, 104, .04) * (.36 + .64 * np.exp(-t / .3)); ph = 2 * np.pi * np.cumsum(f0) / R + .5 * wander(d, 30, g); core = np.maximum(0, np.sin(ph)) ** 3 - .55 * np.maximum(0, np.sin(ph + 2.4)) ** 5   # iron sheets pulled together twice a turn
    hum = ring(core * (1 + .5 * lp(white(d, g), 900)), np.array([190, 312, 455, 640, 930, 1350]) * j(g, 1, .04), [.05, .05, .04, .03, .02, .015], [1, 1, .9, .8, .6, .4], d) * np.interp(t, [0, .03, .2, .55, d], [0, .7, 1, .45, 0]) * (1 - .55 * (wander(d, 19, g) > .35))
    gate = (wander(d, 26, g) > -.1) * np.interp(t, [0, .05, .45, d], [1, 1, .4, 0])
    return done(air(mix(d, (0, b, 1), (0, np.tanh(4 * nrm(arcs(d, 170, g, gate))), .5), (.01, hp(tube(hum, 1.6), 160), .2), (j(g, .5), piece("bolt", g, 1.8), .16), (j(g, .62), piece("tin", g, 1.3), .1)), "porch", .1), d, .15, -6, tilt=2, hot=6)
@snd("explosion_holy")
def _(g, k):   # the blast knocks the church bell, and the choir breathes in and out once
    d = 1.3; t = T(d); b = blast(g, d, 3.2, j(g, 70), 6000, 450, .05, .28, 1.9, .5, .8, .2, .9); m = (62, 65)[k % 2]
    bell = S.bells(m, 1.3, .75, g) ; bell2 = S.bells(m + (7 if k % 2 == 0 else 4), 1.3, .55, g)
    ch = mix(d, (0, W.choir(m, .8, .7, g, "."), 1), (0, W.choir(m + (7 if k % 2 == 0 else 4), .8, .6, g, "~"), .8), (0, W.choir(m + 12, .8, .5, g, "~"), .55))
    br = sum(svf(pink(d, g), f * (1 + .06 * wander(d, 4, g)), 6, "band") * a for f, a in ((720, 1), (1180, .7), (7800, .25))) * np.interp(t, [0, .12, .4, 1.1, d], [0, .8, 1, .2, 0])
    return done(air(mix(d, (0, b, 1), (.002, bell, .55), (.02, bell2, .32), (0, ch, .5), (.02, br, .2), (0, bits(d, 5, .25, .5, ["stone", "earth"], g), .07)), "hall", .16), d, .45, -4)

# ================================================================ turrets: wood, cork and tin, half as big as the player's guns
@snd("turret_bullet")
def _(g, k):   # a peg on a cigar box with a paper cork in front: tock
    d = .085; f0 = (425, 484, 450, 520, 402, 498)[k % 6]; f = f0 * WOOD[:5] * np.exp(g.normal(0, .03, 5)); box = ring(S.blow(j(g, .7, .12), g, .25), f, [.045, .042, .034, .024, .014], np.array([1, .95, .8, .5, .2]) * np.exp(g.normal(0, .25, 5)), d, drop(d, .18, .006))
    puff = bp(white(d, g), 300, j(g, 1300, .12), 1) * perc(d, .0012, .03); peg = ring(S.blow(.22, g, .3), j(g, 1, .06) * np.array([1480, 1980, 2380]), [.012, .009, .006], [1, .9, .5], d); return done(mix(d, (0, box, 1), (.0008, peg, .5), (0, puff, .35), (j(g, .017, .1), piece("tin", g, .75, .4), .14)), d, .03, -4, 110, 8000, 2.5, hot=6)
@snd("turret_heavy")
def _(g, k):   # a bung hammered out of a barrel, then the chain takes the next
    d = j(g, .15, .05); f0 = (148, 163, 139, 172)[k % 4]; f = f0 * np.array([1, 1.62, 2.3, 3.15, 4.4, 5.9]) * np.exp(g.normal(0, .03, 6)); tub = ring(S.blow(j(g, 1.9, .1), g, .3), f, [.11, .085, .06, .045, .03, .02], np.array([1, .95, .75, .5, .32, .16]) * np.exp(g.normal(0, .2, 6)), d, drop(d, .35, .01))
    x = mix(d, (0, tub, 1), (0, front(.9, g), .4), (0, lp(white(d, g), 1300, 2) * perc(d, .001, .05), .5), (j(g, .055, .08), piece("bolt", g, 1.3, .5), .08), (j(g, .078, .08), piece("tin", g, 1.1, .4), .09)); return done(tube(x, 1.6), d, .05, -5, 75, 8000, 2.5, hot=4)
@snd("turret_shell")
def _(g, k):   # a stovepipe: the air column speaks when the shell leaves (closed pipe: 1, 3, 5), then the pipe rocks on its boards
    d = j(g, .42, .04); f0 = j(g, 94, .05); f = f0 * np.array([1, 2.93, 4.8, 6.6, 8.3]); push = S.blow(j(g, 2.2, .1), g, .5); pipe = ring(np.concatenate([push, .12 * white(.05, g) * push.max()]), f, [.17, .17, .13, .1, .06], [.7, 1.2, 1.1, .8, .5], d, 1.0 - .22 * np.exp(-np.arange(int(d * 1000) + 2) / 28))
    x = tube(mix(d, (0, pipe, 1), (0, front(3, g), .7), (.001, ground(5, j(g, 62), .15, d, g), .4), (0, fire(d, 4000, 420, .05, .22, g), .8)), 2.2); return done(air(mix(d, (0, x, 1), (j(g, .13), piece("wood", g, 2.1), .12), (j(g, .2), piece("wood", g, 1.7), .07), (j(g, .15), piece("tin", g, 1.8, .5), .08)), "porch", .1), d, .12, -5, 42, None, 3, hot=5)
@snd("turret_rail")
def _(g, k):   # two iron rails slap together and the knock runs off along them
    d = j(g, .46, .04); s = j(g, 1, .05); rail = ring(S.blow(.35, g, .3), np.array([212, 337, 584, 941, 1146, 1893]) * s, [.3, .24, .18, .13, .1, .06], [.8, 1, 1, .7, .55, .3], d)
    x = tube(mix(d, (0, front(1.3, g), .8), (0, ground(2.0, j(g, 108), .12, d, g), .7), (0, fire(d, 5000, 500, .03, .12, g), .7)), 2.0); return done(air(mix(d, (0, x, 1), (0, rail, .7), (.002, wire(d, j(g, .8, .1), g, 260, 2300, 5, .6), .45), (0, hp(white(.04, g), 7500) * perc(.04, .001, .03), .08)), "porch", .1), d, .14, -6, hot=6)
@snd("turret_arc")
def _(g, k):   # a coil in a biscuit tin: three or four quick licks
    d = j(g, .25, .04); t = T(d); gate = np.zeros(N(d)); at = 0.0
    while at < d - .03: w = g.uniform(.02, .05); gate[N(at):N(at + w)] = np.exp(-at / .09); at += w + g.uniform(.008, .03)
    x = arcs(d, j(g, 135, .12) * (1 + .3 * np.exp(-t / .03)), g, gate, (340, 620, 1010, 1540, 2250, 2850, 7800, 10300), (.009, .008, .007, .005, .004, .0035, .003, .002), (.7, .8, .9, .9, 1.6, 1.6, 3.2, 2.0)); return done(air(mix(d, (0, x, 1), (0, piece("tin", g, 1.5), .4), (0, ground(1.2, j(g, 165), .05, d, g), .5)), "booth", .12), d, .06, -1, 120, None, 4, hot=6)
@snd("turret_flame")
def _(g, k):   # whoomp: gas catches at the mouth, rolls out and tears
    d = j(g, .56, .04); t = T(d); roar = fire(d, 3500, 520, .12, .7, g, .6); lick = bp(pink(d, g), 300, 1300, 1) * np.maximum(0, wander(d, 16, g) + .25) * perc(d, .02, .45)
    x = mix(d, (0, ground(6, j(g, 86), .1, d, g), .45), (0, roar, 1), (0, lick, .6), (.02, bits(d, 14, .02, .4, ["ember"], g, (.7, 1.5), 0), .16)); return done(tube(x, 1.5), d, .2, -6, 85, 9000)
@snd("turret_flame_loop")
def _(g, k):
    d = 2.75; roar = svf(pink(d, g), 900 * np.exp(wander(d, 9, g, .45)), .6) * (1 + .4 * wander(d, 13, g) + .3 * wander(d, 41, g)); lick = bp(pink(d, g), 420, 1500, 1) * np.maximum(0, wander(d, 14, g) + .2); low = svf(pink(d, g), 210 * np.exp(wander(d, 5, g, .2)), 1.5, "band")
    return loop(eq(tube(hp(mix(d, (0, roar, 1), (0, lick, .8), (0, low, .4), (0, bits(d, 60, 0, d * 1.4, ["ember"], g, (.7, 1.5), 0), .3)), 95), 1.4), "peak", 3900, -6, .7))
@snd("turret_frost")
def _(g, k):   # a cold sneeze: gas, and the wet air turning to crystals
    d = j(g, .5, .04); t = T(d); gas = svf(white(d, g), 550 + 1000 * np.exp(-t / .07), .8, "band") * perc(d, .003, .3) * (1 + .4 * wander(d, 30, g)); n = 60; x = S.pulses(N(d), g.exponential(.1, n), np.minimum(4, g.pareto(1.7, n) + .1), .1)
    rime = ring(x, np.array([1010, 1370, 1790, 2150, 7900, 10400]) * j(g, 1, .06), [.045, .04, .03, .024, .01, .008], [1, 1, .7, .4, .35, .3], d); return done(air(mix(d, (0, piece("wood", g, 1.4), .7), (0, gas, .9), (0, hp(white(d, g), 8000) * perc(d, .003, .22), .1), (.01, rime, .45), (0, bits(d, 4, .1, .25, ["ice"], g, (.8, 1.4), 1), .2)), "ice", .04), d, .15, -12, 110)
GLASS = np.array([1, 1.003, 2.32, 2.326, 4.02, 6.4])
def glow(d, g, f0, force=None, t60=.3):
    """A glass prism with sunlight stuck in it: rubbed glass, the hum of what feeds it, hot air. The hum is a third of D (97.9 Hz), or it beats against the glass."""
    gl = rubbed(d, np.concatenate([f0 * GLASS, 1.498 * f0 * GLASS[:4]]), t60 * np.array([1, 1, .7, .7, .4, .25, .9, .9, .6, .6]), [1, .8, .42, .36, .1, .08, .55, .5, .2, .2], g, force)
    h = np.maximum(0, np.sin(2 * np.pi * hz(62) / 3 * T(d) + .8 * wander(d, 3, g))) ** 4; hum = ring(h * (1 + .7 * white(d, g)), [196, 294, 490, 685, 1077], .02, [1, .9, .7, .5, .3], d); hot = hp(pink(d, g), 6500) * (1 + .6 * wander(d, 40, g)); return gl, hum, hot
@snd("turret_laser")
def _(g, k):
    d = j(g, .38, .03); t = T(d); gl, hum, hot = glow(d, g, hz((62, 62, 57, 65)[k % 4]) * j(g, 1, .004), 18 * np.exp(-t / .002) + 1.6 * np.exp(-t / .05) + .35 * (t < d * .6), .16); e = np.interp(t, [0, .006, d * .5, d], [0, 1, .8, 0]); return done(air(mix(d, (0, piece("glass", g, 1.7), .32), (0, gl * e, 1), (0, hp(hum, 180) * e, .25), (0, hot * e, .13)), "booth", .15), d, .1, -5, 80)
@snd("turret_laser_loop")
def _(g, k):
    d = 2.6; gl, hum, hot = glow(d + .5, g, hz(62), None, .22); return loop(eq(mix(d, (0, comp(gl[N(.5):], -14, 3, .02, .15), 1), (0, hp(hum[N(.5):], 180) * (1 + .15 * wander(d, 4, g)), .22), (0, hot[N(.5):], .08), (0, bits(d, 22, 0, d * 1.4, ["ember"], g, (.6, 1.2), 0), .1)), "peak", 3900, -5, .6), .3)

# ================================================================ from the sky
@snd("artillery_whistle")
def _(g, k):   # fins sing in the wind, the pitch sags, the shell tumbles a little; the rush of air grows
    d = 1.75; t = T(d); f = np.interp(t, [0, .5, 1.45, d], [1420, 1330, 760, 560]) * (1.0, .9)[k % 2] * (1 + .012 * np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, d], [6, 13])) / R)) * np.exp(wander(d, 5, g, .015)); e = np.interp(t, [0, .3, .9, 1.42, 1.6, d], [.02, .14, .42, 1, .55, 0]); w = white(d, g)
    x = svf(w, f, 45, "band") * 5 + svf(w, f * 1.012, 40, "band") * 4 + svf(white(d, g), f * 2.02, 25, "band") * 1.2; tumble = 1 + .35 * np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, d], [9, 21])) / R + 1); rush = svf(pink(d, g), np.interp(t, [0, 1.4, d], [380, 1500, 500]), .7) * (1 + .4 * wander(d, 24, g)); return done(air(mix(d, (0, x * tumble * e, 1), (0, rush * e ** 1.5, .5)), "cave", .06), d, .15, -4, 90)
def drone_chord(d, ms, g, t60=.35): return rubbed(d, np.concatenate([hz(ms) * q for q in (.9985, 1.0015, 2.002, 3.003)]), np.concatenate([np.full(len(ms), t60 * q) for q in (1, 1, .6, .4)]), np.concatenate([np.full(len(ms), q) for q in (1, 1, .5, .25)]), g)
@snd("orbital_beam")
def _(g, k):   # .6 s: it takes aim (FXManager.ORBITAL_CHARGE), six seconds of a furnace standing on its head, then the field crackles
    d = 6.9; t = T(d); on = .6; off = 6.3; e = np.interp(t, [0, on, on + .02, on + .5, off, off + .3, d], [0, 0, 1, .8, .85, .2, 0]); ch = np.interp(t, [0, .05, on - .02, on + .02, d], [0, .15, 1, 0, 0])
    up = speed(mono(rubbed(1.4, hz(np.array([50, 57, 62, 65, 69])), .3, [1, 1, .9, .8, .7], g)), np.linspace(.8, 3.2, 400) ** 1.1); suck = svf(pink(d, g), np.interp(t, [0, on, d], [250, 2100, 2100]), 1.6, "band")
    roar = svf(pink(d, g), np.interp(t, [0, on, on + .6, off, d], [3000, 3400, 1200, 1400, 200]) * np.exp(wander(d, 9, g, .3)), .6) * (1 + .35 * wander(d, 8, g) + .3 * wander(d, 34, g)); low = svf(pink(d, g), 68 * np.exp(wander(d, 3, g, .15)), 2.5, "band") + .7 * svf(pink(d, g), 165 * np.exp(wander(d, 4, g, .15)), 2.5, "band")
    ch2 = comp(drone_chord(d, np.array([38, 45, 50, 57, 62, 65]), g), -16, 3, .02, .2); b = blast(g, 1.8, 10, 40, 6000, 120, .12, 1.0, 2.6, .45, 1.1, .5, 1, .7)
    x = mix(d, (0, pad(up, N(.62)) * np.linspace(0, 1, N(.62)) ** 1.5, .3), (0, suck * ch ** 2, .4), (on, b, 1.0), (0, roar * e, .62), (0, low * e, .4), (0, ch2 * e, .5), (0, arcs(d, 60, g, (wander(d, 11, g) > .3) * e), .16), (on + .1, bits(5.9, 90, 0, 8, ["stone", "earth", "ember", "stone"], g, (.7, 2.4)), .16)); x += canyon(mix(d, (on, b, 1)), g, [(.25, .25, 1200), (.46, .16, 700)], d)
    return done(air(tube(x, 1.5), "cave", .08), d, .5, -5, 30, None, 3)
@snd("dawn_beam")
def _(g, k):   # the village fires the sun: .9 s to open the shutters (DawnEngine.WINDUP), five seconds of light, then warm stone
    d = 7.6; t = T(d); on = .9; off = 5.9; e = np.interp(t, [0, on, on + .03, 2, off, off + .5, d], [0, 0, 1, .8, .9, .22, 0]); b = blast(g, 1.8, 8, 44, 5200, 130, .1, .9, 2.4, .4, 1, .45, .9, .6)
    roar = svf(pink(d, g), np.interp(t, [0, on, on + .7, off, d], [2500, 3000, 1000, 1300, 200]) * np.exp(wander(d, 7, g, .25)), .6) * (1 + .3 * wander(d, 7, g) + .25 * wander(d, 27, g)); low = svf(pink(d, g), 74 * np.exp(wander(d, 3, g, .1)), 3, "band") + .8 * svf(pink(d, g), 147 * np.exp(wander(d, 3, g, .1)), 3, "band")
    ch = mix(d, *[(on - .12 + g.uniform(0, .04), W.choir(m, 2.55, .85, g, "!"), a) for m, a in ((50, .8), (57, .8), (62, 1), (67, .8), (74, .6))], *[(on + 2.35, W.choir(m, 2.6, .95, g), a) for m, a in ((50, .8), (57, .8), (65, 1), (69, .8), (74, .7), (77, .45))])
    br = mix(d, *[(on, W.horns(m, 2.45, .9, g, "!"), a) for m, a in ((50, 1), (57, .8), (62, .8), (67, .6))], *[(on + 2.42, W.horns(m, 2.6, 1, g, "!"), a) for m, a in ((50, 1), (57, .8), (65, .8), (69, .6))]); up = mix(d, *[(i * .11, W.choir(m, on - i * .11, .4 + .08 * i, g, "~"), .6 + .08 * i) for i, m in enumerate((50, 57, 62, 69))])
    gears = mix(d, *[(q, piece("wood" if i % 2 else "bolt", g, 1.6), .4 + .1 * i) for i, q in enumerate((.02, .2, .36, .5, .62, .72, .8))])
    x = mix(d, (0, up, .3), (0, gears, .2), (on, b, 1), (0, roar * e, .4), (0, low * e, .4), (0, ch, .62), (0, br, .5), (on, S.bells(62, 5, .9, g), .3), (on + .01, S.bells(69, 5, .7, g), .2), (on + 2.4, S.bells(65, 4, .8, g), .2), (off, bits(1.6, 16, 0, 1.6, ["stone", "ember", "wood"], g), .06)) + canyon(mix(d, (on, b, 1)), g, [(.27, .22, 1200), (.5, .14, 700)], d)
    return done(air(tube(x, 1.35), "hall", .14), d, .9, -4, 26)
@snd("thunder")
def _(g, k):
    """A real channel: a crooked line five kilometres long, every part of it bangs at once, and the parts are heard in the order of their distance."""
    d = 4.0; seg = 1500; p = np.cumsum(np.stack([g.normal((5.5, 7.5)[k % 2], 7, seg), g.normal(3, 7, seg), g.normal(2.2, 4, seg)], 1) * .42 + np.repeat(g.normal(0, 4, (seg // 30, 3)), 30, 0), 0) + np.array([(500, 900)[k % 2], 200, 60]); r = np.sqrt((p ** 2).sum(1)); at = (r - r.min()) / 340 + .01
    dirn = np.gradient(p, axis=0); dirn /= np.linalg.norm(dirn, axis=1)[:, None]; side = 1 - np.abs((dirn * p).sum(1) / r) ** 2; x = np.zeros(N(d) + R)   # a stretch seen from the side claps, one pointing at you only rolls
    for tt, rr, s in zip(at, r, side):
        if tt > d - .3: continue
        w = N(.0025 + .004 * rr / 3000 + g.uniform(0, .002)); n = np.linspace(1, -1, w) * np.hanning(w) ** .25; i = N(tt); x[i:i + w] += n * (r.min() / rr) ** 2.2 * (.15 + s) * g.uniform(.5, 1.2)
    x = lp(x[:N(d)], (2600, 1300)[k % 2], 1); x = tube(nrm(x), 2.2); x = mix(d, (0, x, 1), (0, fire(d, 700, 220, .8, 3.2, g, .9), .3)); return done(air(x + canyon(x, g, [(.33, .35, 600), (.62, .25, 420)], d), "cave", .16), d, 1.2, -5, 30)

# ================================================================ the dread gate: iron heads that spit
def iron(g, d, s=1.0): return ring(S.blow(.8, g, .3), np.array([147, 156, 262, 391, 415, 640, 905, 1310]) * s, [.4, .4, .28, .2, .2, .13, .09, .06], [.8, .8, 1, .8, .7, .5, .35, .2], d)   # two halves a semitone apart
@snd("dread_charge")
def _(g, k):   # .75 s of breath drawn in through an iron throat (DreadGate.AIM), and the teeth start to buzz
    d = 1.08; t = T(d); e = np.interp(t, [0, .1, .74, .82, d], [0, .12, 1, .35, 0]) ** 1.2; a, b = W.groan(38 + k % 2, 1.3, .9, g, "!"), W.groan(39 + k % 2, 1.3, .8, g, "!"); n = min(len(a), len(b)); v = speed(mono(a[:n]) + mono(b[:n]), np.linspace(.7, 2.1, 300) ** 1.2)
    buzz = arcs(d, np.interp(t, [0, .75, d], [14, 85, 85]), g, None, (300, 560, 930, 1500, 7400)); draw = svf(pink(d, g), np.interp(t, [0, .75, d], [220, 1250, 300]) * j(g, 1), 2.2, "band"); rail = rubbed(d, np.array([147, 156, 262, 391, 415]) * np.sqrt(2), .3, [1, 1, .7, .5, .5], g); flut = 1 - .4 * (.5 + .5 * np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .8, d], [8, 30, 30])) / R))
    return done(air(tube(mix(d, (0, pad(v, N(d)) * e * flut, 1), (0, draw * e, .6), (0, rail * e * flut, .4), (0, buzz * e, .32)), 1.6), "cave", .07), d, .2, -5, 40)
@snd("dread_shot")
def _(g, k):   # a cannon that hates you: iron pot, a short bark from the throat, sparks
    d = j(g, .56, .03); t = T(d); b = blast(g, d, 4.5, j(g, 58), 5000, 420, .05, .3, 2.4, .5, .85, .22, 1.0); v = speed(mono(W.groan(48 + k % 3, .5, 1, g, "!."))[N(.03):], np.linspace(1.5, .62, 200))
    return done(air(tube(mix(d, (0, b, 1), (0, iron(g, d, j(g, .9)), .5), (.004, v * np.exp(-np.arange(len(v)) / R / .16), .55), (.01, arcs(d, 90, g, np.exp(-t / .1)), .2)), 1.5), "cave", .07), d, .2, -5)
@snd("dread_hit")
def _(g, k):
    d = j(g, .95, .03); b = blast(g, d, 5, j(g, 54), 5500, 380, .07, .45, 2.4, .45, .85, .26, 1.2); embers = bits(d, 34, .06, .85, ["ember", "ember", "stone"], g, (.7, 1.8), 1)
    return done(air(b + mix(d, (0, iron(g, d, j(g, .72)), .28), (0, embers, .32)) + canyon(b, g, [(j(g, .19), .18, 900)], d), "cave", .05), d, .28, -5)

# ================================================================ machines and domes
@snd("grinder_loop")
def _(g, k):   # saw blades in a slot in the floor: an old motor, thin discs that ring, and something always in the teeth
    d = 2.05 + .3; t = T(d); w = 1 + .02 * wander(d, 5, g); ph = 2 * np.pi * np.cumsum(96 * w) / R; mot = np.maximum(0, np.sin(ph)) ** 3 + .5 * np.maximum(0, np.sin(ph * 1.5 + 1)) ** 4; load = 1 + .4 * wander(d, 6, g); mot = ring(mot * (1 + .5 * white(d, g)), [104, 215, 330, 505, 790, 1150], .025, [1, 1, .9, .7, .5, .3], d) * load
    teeth = np.maximum(0, np.sin(2 * np.pi * np.cumsum(47 * w) / R + 1.2 * wander(d, 11, g))) ** 2; chew = svf(pink(d, g), 700 * np.exp(wander(d, 12, g, .4)), .8, "band") * (.25 + teeth * np.maximum(0, wander(d, 9, g) + .6)); disc = rubbed(d, [640, 655, 1130, 1580, 2210, 7400], [.06, .06, .05, .04, .03, .01], [1, .9, .8, .5, .25, .12], g, .3 + teeth)
    return loop(eq(tube(mix(d, (0, hp(mot, 220), .5), (0, chew, 1), (0, disc, .9), (0, bits(d, 16, 0, d * 1.4, ["bolt", "wood", "stone"], g, (.8, 1.6), 0), .2)), 1.4), "peak", 3900, -6, .6), .3)
@snd("sapper_fuse")
def _(g, k):   # a wet fuse and a cheap alarm clock, eight ticks a round, laid on the ring so that no tick is cut
    n = N(1.28); d = n / R; x = np.zeros(n)
    for i in range(8): p = nrm(ring(S.blow(.3, g, .3), np.array([1180, 1760, 2300, 640]) * (1, .84)[i % 2], [.03, .02, .012, .045], [1, .7, .35, .8], .08)); np.add.at(x, (N(i * d / 8 + g.normal(0, .0015)) + np.arange(len(p))) % n, p * g.uniform(.85, 1))
    f = bp(pink(d + .25, g), 700, 2400, 1) * (1 + .6 * wander(d + .25, 28, g)) + .1 * hp(white(d + .25, g), 7500) * (1 + .6 * wander(d + .25, 35, g)); s = bits(d + .25, 26, 0, (d + .25) * 1.4, ["ember"], g, (.6, 1.3), 0); return eq(x + nrm(loop(mix(d + .25, (0, f, 1), (0, s, .7))))[:n] * .42, "peak", 3900, -5, .6)
@snd("shield_hit")
def _(g, k):   # a fist on a big glass dome: soft, round, in D minor pentatonic
    d = .42; f0 = hz((62, 65, 67, 69)[k % 4]); x = ring(S.blow(1.1, g, .25), f0 * np.array([.5, .71, 1, 1.008, 1.62, 2.32, 2.34, 3.2, 4.1]), [.16, .1, .34, .3, .2, .24, .22, .12, .07], [.7, .5, .9, .8, .7, .9, .8, .5, .4], d); return done(air(mix(d, (0, x, 1), (0, lp(white(.05, g), 700) * perc(.05, .001, .04), .5), (.004, hp(white(d, g), 7500) * perc(d, .003, .12), .04)), "plate", .1), d, .16, -5, 80)
@snd("shield_break")
def _(g, k):   # the dome bursts: a glass bell as big as a house, then it rains
    d = 1.3; t = T(d); b = blast(g, d, 3.5, 66, 5000, 420, .04, .22, 1.9, .5, .7, .2, .8); x = S.pulses(N(d), g.exponential(.03, 260), np.minimum(7, g.pareto(1.5, 260) + .1) * g.choice([-1, 1], 260), .09); sh = ring(x, [610, 790, 1070, 1390, 1810, 2240, 2700, 3350, 7100, 8900, 11500], [.09, .08, .06, .05, .045, .04, .035, .03, .03, .022, .016], [.6, .7, .8, .9, .9, 1.1, 1.2, 1, 1.5, 1.4, 1.2], d)
    hum = speed(rubbed(1.6, hz(62) * np.array([.5, 1, 1.004, 2.32, 1.5]), .25, [1, 1, .9, .4, .6], g), np.linspace(1.15, .35, 300)); return done(air(mix(d, (0, b, 1), (0, sh, 1), (0, pad(hum, N(d)) * np.exp(-t / .3), .4), (0, bits(d, 34, .1, .95, ["glass", "glass", "ice"], g, (.4, 1.9), 2), .6), (0, hp(bits(d, 40, .02, .95, ["glass", "ice"], g, (.35, .7), 2), 2000), .4)), "plate", .08), d, .35, 0)
@snd("shield_up")
def _(g, k):   # wet fingers on five glasses, one after another; the dome closes with a soft knock
    d = 1.6; t = T(d); x = mix(d, *[(i * .13, rubbed(d - i * .13, hz(m) * GLASS[:4], [.5, .5, .3, .3], [1, .9, .3, .25], g) * np.interp(T(d - i * .13), [0, .16, .8 - i * .08, d - i * .13], [0, 1, .7, 0]), a) for i, (m, a) in enumerate(((50, .9), (57, .9), (62, 1), (65, .8), (69, .7)))])
    return done(air(mix(d, (0, x, 1), (0, gust(d, [(0, 220), (.7, 1500), (1.6, 700)], g, 1.4) * np.interp(t, [0, .65, 1.1, d], [0, 1, .2, 0]), .35), (.66, ring(S.blow(1.6, g, .2), hz(74) * np.array([.25, .5, 1, 2.32]), [.3, .6, .5, .2], [1, 1, .7, .2], .9), .4), (.66, S.celesta(81, .5, .5, g), .15)), "plate", .14), d, .45, -4)

# ================================================================ walls
@snd("wall_hit")
def _(g, k):
    """Fists on the wall: 1, 2 and 5 planks with a loose nail, 3 stone, 4 a sheet of tin."""
    d = .29; fist = S.blow(j(g, 1.9, .15), g, .5); thud = ground(5, j(g, 84), .13, d, g, .3)
    if k % 5 == 2: x = mix(d, (0, lp(white(.06, g), 520, 2) * perc(.06, .002, .05), .8), (0, thud, 1), (.001, piece("stone", g, 2.6), .5), (0, bits(d, 7, .03, .2, ["stone"], g, (.7, 1.3), 1), .22))
    elif k % 5 == 3: f = np.array([118, 187, 243, 341, 420, 566, 731, 984, 1320, 1750]) * j(g, 1); x = mix(d, (0, ring(fist, f, 60 / (f + 150), [.4, .6, .8, 1, 1, .9, .8, .6, .4, .25], d, 1 + .05 * np.sin(np.arange(292) / 9)), 1), (0, thud, .6), (.028, piece("tin", g, 1.7), .22), (.07, piece("tin", g, 1.6), .1))
    else: f = j(g, (150, 178, 1, 1, 134)[k % 5], .04) * WOOD * np.exp(g.normal(0, .04, 7)); x = mix(d, (0, ring(fist, f, 27 / f, [.7, 1.1, 1.1, .9, .7, .5, .3], d), 1), (0, thud, .5), (.0, lp(white(.04, g), 900) * perc(.04, .002, .03), .35), (j(g, .035, .2), piece("wood", g, 1.0, .5), .22), (j(g, .066, .2), piece("wood", g, .9, .4), .12), (j(g, .05, .3), piece("bolt", g, 1.2, .4), .07))
    return done(air(tube(x, 1.4), "booth", .1), d, .08, -5, 80, None, 5, lane=-4)
@snd("wall_break")
def _(g, k):   # it groans for a moment nobody has, the beam snaps, boards come down, dust
    d = j(g, 1.22, .03); t = T(d); snaps = [(0, crack(.35, g, j(g, 150), 1500, .008, 2), 1), (j(g, .045, .2), crack(.3, g, j(g, 240), 900, .012, 2), .7), (j(g, .13, .2), crack(.3, g, j(g, 190), 900, .014, 2), .6), (j(g, .27, .2), crack(.25, g, j(g, 310), 700, .01, 2), .4)]
    beams = [(j(g, q, .12), ring(S.blow(2.6, g, .5), j(g, f) * WOOD, 40 / (f * WOOD), [.7, 1, 1.1, .9, .7, .4, .25], .4), a) for q, f, a in ((.17, 128, .6), (.34, 176, .55), (.47, 112, .5), (.68, 205, .34))]; heap = [(j(g, q, .1), ground(9, j(g, 58), .2, .5, g, .3), a) for q, a in ((.002, .95), (.18, .6), (.48, .45))]
    dst = svf(pink(d, g), 420 + 900 * np.exp(-t / .2), .7) * np.interp(t, [0, .05, .3, d], [0, .8, 1, 0]) * (1 + .4 * wander(d, 13, g)); x = tube(mix(d, *snaps, *beams, *[(q, y, a * .55) for q, y, a in heap]), 1.8)
    return done(air(mix(d, (0, x, 1), (0, creak(.3, np.linspace(70, 25, N(.3)), 230, g), .3), (0, bits(d, 22, .12, .95, ["wood", "wood", "wood", "stone", "bolt"], g, (.5, 1.7), 2), .62), (0, dst, .3), (0, hp(dust(d, 900 * np.exp(-t / .25), g), 7000), .12)), "porch", .1), d, .3, -5, 40, None, 6)

# ================================================================ the building site
def nail(g, k, v=1.0):
    """A hammer on a nail in a plank: each blow the free end is shorter and rings higher."""
    s = 1.13 ** k; return mix(.16, (0, ring(S.blow(.35, g, .2), np.array([1090, 1720, 7200]) * s, [.035, .025, .012], [1, .6, .3], .1), .5), (0, piece("wood", g, 1.15 / 1.03 ** k), 1))
def ratchet(n, d, g, size=1.0, up=1.0): return mix(d + .1, *[(d * (i / n) ** up + g.normal(0, .002), piece("bolt", g, size / 1.03 ** i, .6), .6 + .4 * i / n) for i in range(n)])
def ding(m, g, d=.6): f = hz(m) * np.array([1, 1.004, 2.74, 5.2]); return ring(S.blow(.12, g, .2), f, [d, d * .9, d * .3, d * .08], [1, .7, .4, .15], d)   # the bell of a till
@snd("build_place")
def _(g, k):
    """It lands on the earth, then somebody fastens it. 1 two nails, 2 mallet and peg, 3 ratchet, 4 tin and nail."""
    d = .72; k %= 4; land = mix(.5, (0, ring(S.blow(2.2, g, .4), j(g, (138, 122, 150, 160)[k]) * WOOD, .42 / WOOD ** 1.1 * .6, [1, 1, .8, .6, .35, .2, .1], .4), 1), (0, ground(5, j(g, 78), .13, .4, g, .25), .5), (.001, lp(white(.12, g), 1300) * perc(.12, .003, .09), .5), (0, piece("tin", g, 2.2), .35 if k == 3 else 0)); a, b = j(g, .2), j(g, .35)
    fix = {0: [(a, nail(g, 0), .5), (b, nail(g, 1), .6)], 1: [(a, piece("wood", g, 1.5), .5), (b, piece("wood", g, 1.3), .6), (b + .1, piece("wood", g, .8), .2)], 2: [(a, ratchet(6, .2, g, 1.2), .3), (a + .25, piece("wood", g, 1.2), .4)], 3: [(a, piece("tin", g, 1.3), .32), (b, nail(g, 1), .55)]}[k]
    return done(air(mix(d, (0, land, 1), (0, bits(d, 4, .06, .25, ["earth", "stone"], g, (.6, 1.2), 1), .1), *fix), "porch", .08), d, .15, -5, 60, None, 4)
@snd("build_deny")
def _(g, k):   # a foreman who shakes his head: "mm-mm", two knocks on wood, nobody is angry
    d = .32; a, b = ((57, 53), (55, 50))[k % 2]; h = lambda m, v: bean(g, m, .05, [(0, "m"), (.2, "m")], v, 1.0, ""); return done(air(mix(d, (0, h(a, .7), .9), (.13, h(b, .6), .8), (0, piece("wood", g, 1.15), .55), (.13, piece("wood", g, 1.45), .6)), "booth", .12), d, .07, -6, 80, 6000)
@snd("build_sell")
def _(g, k):   # the till: key down, bell, the drawer shoots out, coins slide against the wood
    d = .6; m = (81, 84)[k % 2]; slide = svf(pink(.16, g), np.linspace(500, 1100, N(.16)), .8, "band") * np.hanning(N(.16)); return done(air(mix(d, (0, piece("wood", g, 1.2), .8), (.004, piece("bolt", g, 1.5), .3), (.03, ding(m, g, .55), .55), (.05, slide, .3), (.2, piece("wood", g, 1.8), .75), (.2, piece("tin", g, 1.6), .2), *[(.21 + .035 * i + g.uniform(0, .015), ding(m + q, g, .16), .16) for i, q in enumerate(((12, 8, 15, 12), (12, 9, 5, 12))[k % 2])]), "booth", .14), d, .2, -5, 70)
@snd("build_upgrade")
def _(g, k):   # wind it up, one last blow, and it is better than before. Only D and A: the game steps it up a minor ladder
    d = 1.25; tune = ((57, 62, 69, 74), (62, 69, 74, 81))[k % 2]; x = [(0, piece("wood", g, 1.3), .5), (.0, ratchet(6, .17, g, 1.25, .85), .38), (.2, nail(g, 1), .8), (.2, ground(5, 82, .15, .3, g, .25), .6)]
    x += [(.2 + .075 * i + g.normal(0, .004), S.pots(m, .5, .6 + .06 * i, g), .42 + .06 * i) for i, m in enumerate(tune)] + [(.2 + .075 * i + g.normal(0, .004), S.glock(m + (12 if m > 64 else 24), .5, .5, g, "?"), .12) for i, m in enumerate(tune)]; h, h2 = ((62, 57), (69, 62))[k % 2]
    return done(air(mix(d, *x, (.425, mono(W.horns(h, .28, .8, g)), .34), (.425, mono(W.horns(h2, .28, .7, g)), .24)), "porch", .14), d, .4, -4, 55)
@snd("upgrade")
def _(g, k):   # the smith is done: anvil, and the band's horns stand up for four notes
    d = 1.25; t0 = (0, .1, .2, .33); x = [(0, S.anvil(84, .5, .8, g, "."), .5), (0, piece("wood", g, 1.8), .8), (0, ground(5, 78, .18, .4, g, .3), .7)]; x += [(q, mono(W.horns(m, .1 if i < 3 else .42, .85 + .04 * i, g, "!" if i == 3 else ".")), .6 + .1 * i) for i, (q, m) in enumerate(zip(t0, (62, 65, 69, 74)))] + [(.33, mono(W.horns(m, .42, .85, g)), .5) for m in (62, 69)]
    return done(air(mix(d, *x, *[(q, S.pots(m + 12, .5, .7, g), .3) for q, m in zip(t0, (62, 65, 69, 74))], (.33, S.glock(86, .5, .7, g), .22), (.33, S.anvil(86, .5, .5, g), .12), (.33, ground(5, 74, .2, .4, g, .3), .5)), "club", .12), d, .4, -10, 60)
@snd("repair")
def _(g, k):   # tap, and a quarter turn of the wrench
    d = .23; k %= 4; a = (nail(g, 0), piece("tin", g, 1.4), nail(g, 2), piece("wood", g, 1.2))[k]; return done(air(mix(d, (0, a, 1), (0, piece("bolt", g, 1.7, .6), .3), (j(g, .085), ratchet((3, 4, 2, 3)[k], .055, g, 1.1), .26)), "booth", .12), d, .07, -6, 110)
@snd("scrap")
def _(g, k):   # a handful of tin and a screw
    d = .2; return done(air(mix(d, (0, piece("tin", g, j(g, 1.2, .1), .7), 1), (j(g, .03, .2), piece("bolt", g, j(g, 1.2, .1)), .45), (j(g, .062, .2), piece("tin", g, j(g, .95, .1), .5), .5), (j(g, .1, .2), piece("bolt", g, 1.0), .2)), "booth", .1), d, .07, -6, 150)
@snd("harvest")
def _(g, k):   # torn out of the ground: earth, a clank, and it is worth something
    d = .38; m = (74, 77, 79, 81)[k % 4]; tear = svf(pink(.16, g), np.linspace(1500, 500, N(.16)), .8, "band") * perc(.16, .003, .14) * (1 + .8 * wander(.16, 70, g)); return done(air(mix(d, (0, piece("wood", g, 1.35), .75), (0, ground(4, 96, .08, .2, g), .4), (0, tear, .8), (.012, piece("tin", g, 1.4), .45), (.07, ding(m, g, .3), .3), (.115, ding(m + (5 if k % 4 != 1 else 7), g, .26), .24), (0, bits(d, 5, .08, .2, ["earth", "stone"], g, (.6, 1.1), 1), .16)), "booth", .1), d, .12, -5, 60)
@snd("gate")
def _(g, k):   # latch, iron hinge that wants oil, the leaf meets the post
    d = .68; hinge = creak(.42, np.interp(T(.42), [0, .2, .42], [(55, 38, 70)[k % 3], (120, 95, 105)[k % 3], 48]) * np.exp(wander(.42, 9, g, .15)), j(g, 430), g, .14) * np.interp(T(.42), [0, .05, .3, .42], [0, 1, .7, 0]); return done(air(mix(d, (0, piece("bolt", g, 2.0), .5), (.006, piece("wood", g, 1.4), .5), (.05, hinge, .8), (.47, ring(S.blow(3, g, .3), j(g, 146) * WOOD, 30 / (146 * WOOD), [.8, 1, 1, .5, .3, .15, .1], .3), 1), (.47, ground(5, 84, .1, .2, g), .3), (.49, piece("tin", g, 1.9, .4), .16), (.53, piece("bolt", g, 1.7, .4), .14)), "porch", .1), d, .1, -6, 70, None, 5)
@snd("rib_open")
def _(g, k):   # nine ribs let go one after another, the chest swings open at .9 s, and inside something glows
    d = 3.0; t = T(d); x = []
    for i in range(9): q = .02 + .92 * (i / 9) ** .8 + g.normal(0, .008); x += [(q, crack(.3, g, j(g, 92 * 1.07 ** i, .04), 900, .007, .8), .55 + .045 * i), (q, ground(5, 64 + 4 * i, .14, .3, g), .4)]
    gr = creak(1.2, np.interp(T(1.2), [0, .9, 1.2], [18, 62, 30]) * np.exp(wander(1.2, 7, g, .2)), 125, g, .5) * np.interp(T(1.2), [0, .1, .9, 1.2], [.2, .8, 1, 0]); b = blast(g, 1.6, 6, 54, 4000, 320, .1, .7, 2.0, .3, .8, .35, 1.1)
    breath = gust(2.0, [(0, 900), (.4, 500), (2.0, 240)], g, 1.0) * np.interp(T(2.0), [0, .06, .5, 2.0], [0, 1, .5, 0]); inside = mix(d, *[(.93, W.choir_oh(m, 1.35, .9, g, "!"), a) for m, a in ((50, 1), (57, .8), (62, .7), (65, .5))], (.95, S.bells(62, 2, .7, g), .5), *[(1.05 + .09 * i, S.celesta(m, .8, .5, g), .18) for i, m in enumerate((74, 77, 81, 86))])
    return done(air(tube(mix(d, *x, (0, gr, .3), (.93, b, 1.1), (.94, breath, .35), (0, inside, .5), (.95, bits(1.8, 14, .1, 1.1, ["wood", "stone", "earth"], g, (.8, 2.6)), .2)), 1.5), "cave", .12), d, .8, -5, 32, None, 5)

# ================================================================ getting about
@snd("jump_pad")
def _(g, k):   # catch off, a bed spring as thick as an arm, planks slap, you are in the air
    d = .85; n = int(d * 1000) + 2; q = np.arange(n) / 1000; rise = (1 + .9 * (1 - np.exp(-q / .16))) * (1 + .13 * np.exp(-q / .2) * np.sin(2 * np.pi * (17 + 3 * k) * q)); f = j(g, 172) * np.array([1, 2.03, 3.1, 4.2, 5.4, 6.7]); boing = ring(S.blow(1.4, g, .3), f, [.95, .8, .65, .5, .35, .25], [.8, 1, 1, .8, .6, .4], d, rise)
    return done(air(tube(mix(d, (0, boing, 1), (0, ground(6, 78, .14, .4, g), .5), (0, piece("wood", g, 1.7), .5), (.012, piece("tin", g, 1.8), .25), (.002, wire(.6, .9, g, 200, 1700, 8, .72), .3), (.01, gust(d, [(0, 350), (.18, 1500), (d, 600)], g) * np.interp(T(d), [0, .08, .3, d], [0, 1, .4, 0]), .2)), 1.4), "porch", .1), d, .25, -5, 45)
@snd("zip")
def _(g, k):   # hook on, the pulley sings its way up the wire, wind, let go
    d = .95; t = T(d); sp = np.interp(t, [0, .3, .7, d], [.35, 1, .95, .6]) * (1, 1.08)[k % 2]; balls = fftconvolve(sparks(d, 150 * sp, g, .05), S.blow(.25, g, .2))[:N(d)]; wheel = ring(balls, [520, 810, 1240, 1830], .012, [1, 1, .7, .4], d); sing = svf(balls + .1 * white(d, g), 760 * sp, 14, "band") + .5 * svf(balls + .1 * white(d, g), 1530 * sp, 14, "band"); e = np.interp(t, [0, .06, .35, .75, d], [.1, .5, 1, .8, 0])
    return done(air(mix(d, (0, piece("bolt", g, 1.9), .7), (0, piece("wood", g, 1.3), .5), (.003, wire(.6, 1.1, g, 200, 2200, 6, .65), .5), (0, wheel * e, .6), (0, sing * e, .85), (0, hp(gust(d, [(0, 400), (.4, 1700), (d, 600)], g, 1.4, .15), 300) * e, .5), (.8, piece("tin", g, 1.5), .16)), "porch", .08), d, .2, -5, 80)
@snd("portal")
def _(g, k):   # the air is pulled through a keyhole, turns round, and lets you out with a pop
    d = 1.6; t = T(d); e = np.interp(t, [0, .05, .62, .72, d], [0, .3, 1, .45, 0]); path = [(0, 260), (.65, 1900), (.8, 700), (d, 300)]; turn = 1 + .55 * np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .65, d], [4, 15, 5])) / R); x = gust(d, path, g, 2.6) * e * turn; mouth = svf(pink(d, g), np.interp(t, [0, .65, d], [700, 2300, 800]), 5, "band") * e * (2 - turn)
    notes = ((62, 69, 74, 77, 81), (57, 65, 69, 74, 79))[k % 2]; chime = [(.06 + .1 * i, rubbed(.9, hz(m) * GLASS[:4], .35, [1, .8, .3, .3], g, np.exp(-T(.9) / .06) + .1) * perc(.9, .02, .8), .42) for i, m in enumerate(notes)]; b = bubble(240, g, 1, .16)
    return done(air(mix(d, (0, hp(x, 220), .75), (0, mouth, .55), *chime, (.66, b, .6), (.66, ground(4, 90, .2, .4, g), .6), (0, piece("wood", g, 1.6), .25)), "plate", .16), d, .5, -4, 60)

# ================================================================ small folk
@snd("drone_grab")
def _(g, k): d = .12; return done(mix(d, (0, piece("bolt", g, 1.25, .5), .5), (0, piece("wood", g, .62, .7), .9), (.004, bubble(j(g, 520), g, 1, .15), .35), (.034, piece("wood", g, .5, .5), .55), (.036, piece("bolt", g, 1.0, .5), .25)), d, .04, -5, 150)
@snd("drone_deliver")
def _(g, k):   # four paper propellers, a crate set down, "there you go"
    d = .56; t = T(d); r = np.maximum(0, np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .2, d], [86, 74, 112])) / R)) ** 3; prop = ring(r * (1 + white(d, g)), [230, 410, 700], .015, [1, .9, .5], d) * np.interp(t, [0, .04, .15, d], [0, 1, .5, 0]); a, b = ((69, 74), (72, 77))[k % 2]
    return done(air(mix(d, (0, piece("wood", g, 1.1), 1), (.03, piece("wood", g, .9), .4), (0, prop, .4), (.07, S.kalimba(a, .4, .6, g), .7), (.16, S.kalimba(b, .4, .7, g), .8)), "booth", .15), d, .18, -5, 110)
@snd("soldier_spawn")
def _(g, k):   # "hup-hup!" and two heels
    d = .42; m = (69, 71, 67)[k % 3]; h = lambda q, v: bean(g, q, .07, [(0, "a"), (.05, "a"), (.1, "u")], v, .74 + .03 * (k % 3)); return done(air(mix(d, (0, h(m, .8), .9), (.17, h(m + 3, .95), 1), (.0, piece("wood", g, 1.5), .45), (.17, piece("wood", g, 1.3), .5), (.19, piece("tin", g, 1.0, .5), .1)), "booth", .14), d, .1, -9, 110)
@snd("soldier_down")
def _(g, k):   # a small "waaoh", he sits down, the helmet needs a moment longer
    d = .62; m = (71, 68, 73)[k % 3]; v = bean(g, m, .26, [(0, "a"), (.1, "a"), (.2, "o"), (.3, "u")], .85, .74, "!", np.interp(np.linspace(0, 1, 100), [0, .2, 1], [1, 1.16, .58])); a = j(g, .33); return done(air(mix(d, (0, v, 1), (a, lp(white(.1, g), 480) * perc(.1, .003, .07), .5), (a, piece("wood", g, 1.8), .35), (a + .05, piece("tin", g, 1.25), .4), (a + .13, piece("tin", g, 1.2, .5), .22), (a + .18, piece("tin", g, 1.18, .4), .13), (a + .21, piece("tin", g, 1.17, .3), .08)), "booth", .14), d, .1, -10, 110)

def make(want=""):
    import time
    for name, (fn, k) in REG.items():
        if want in name: t = time.time(); r = takes(name, fn, **k); print("%-20s %d takes  %.2f s long  %.1f s" % (name, len(r), len(r[0]) / R, time.time() - t), flush=True)
if __name__ == "__main__": make(sys.argv[1] if len(sys.argv) > 1 else "")
