"""Every gun in the player's hands, the layers the game stacks on each shot, and the noises of the machines around them.

    python tools/sound/make/guns.py [filter]          makes them (build/sound/out/sfx)
    python tools/sound/make/guns.py --burst [filter]  fires each gun at its real rate with all its layers, as weapon_controller._bang does,
                                                      measures the sum and draws it (shots/sound/guns_burst_*.png)
    python tools/sound/make/guns.py --blind           can the guns be told apart with closed eyes?

How a shot is built: a pressure pulse (blast), the gas that rushes out behind it (gas), the tube it came from (pipe, cork: guns made of
plumbing), the iron that moves (clack, slide, brass), then the ground, the village walls and the canyon (field), then the ear giving way (glue).
Lightning guns have no gas: a spark is a thunderclap in small (spark, sparks), a coil rings and sings (coil)."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
from scipy.signal import fftconvolve

def N(d): return int(round(d * R))
def j(g, v, by=.04): return v * np.exp(g.normal(0, by))                       # nothing is twice the same
def unit(x): return x / (np.abs(x).max() + 1e-12)
def mix(d, *parts):
    """mix(length, (start, sound, gain), ...) cut to length."""
    o = np.zeros(N(d))
    for at, x, a in parts:
        i = N(at); m = min(len(x), len(o) - i)
        if m > 0: o[i:i + m] += x[:m] * a
    return o

# ================================================================ powder
TONK = .62      # how much toy is in the guns: every pipe and cork below is scaled by it
def blast(T, d, b=1.0):
    """Friedlander's pulse: a wall of pressure, T milliseconds long, then a longer, shallower pull."""
    t = np.arange(N(d)) / R * 1000; return unit(lp((1 - t / T) * np.exp(-b * t / T), 13000, 1))
def nwave(ms, d=.004):
    """A bullet faster than sound: up, straight down, up again."""
    n = max(4, int(ms * R / 1000)); x = np.zeros(N(d)); x[:n] = np.linspace(1, -1, n); return lp(x, 15000, 1)
def gas(g, d, f0, f1, tf, a, n=2.4, rough=.5, low=140, q=.6):
    """Turbulent gas: big eddies break into small ones, so it starts bright and darkens (f0 to f1 within tf s). It dies like a jet, by a power
    of time (a s, power n), not like a string. rough: how much it tears."""
    t = T(d); x = g.standard_normal(len(t)); x = np.sign(x) * np.abs(x) ** 1.25
    y = svf(x, 1.5 * f1 + (f0 - 1.5 * f1) * np.exp(-t / (1.6 * tf)), q); y = hp(y, low); a *= 1.35
    z = bp(x, 1100, 2600, 1) * .55 + hp(x, 6500, 1) * .30                  # the torn edge of the jet: bright, and over sooner
    tear = np.exp(rough * (wander(d, 420, g) + .8 * wander(d, 90, g))); e = (1 + t / a) ** -n
    return unit((y + z * min(1, f0 / 6000) * (1 + t / (.7 * a)) ** -1.2) * tear * np.minimum(1, t / .0005) * e)
def pipe(g, hit, f, t60, d, n=5, shut=True, dark=.8):
    """A tube blown by the shot. shut at one end: odd partials (a barrel); open: all of them. Real tubes are never quite in tune."""
    k = np.arange(1, n + 1); r = (2 * k - 1 if shut else k) * np.exp(g.normal(0, .012, n)); r[0] = 1
    return unit(modal(hit, f * r, t60 / r ** .7, r ** -dark * g.uniform(.7, 1.2, n) * np.where(k % 2, 1, -1), d)) * TONK
def cork(g, hit, f0, f1, tf, t60, d, air=.12):
    """The round tonk: air in a bottle whose mouth opens as the cork leaves, so its note rises from f0 to f1 while it dies."""
    t = T(d); f = f1 + (f0 - f1) * np.exp(-t / tf); x = pad(hit, len(t)) + air * g.standard_normal(len(t)) * np.exp(-t / .006)
    y = svf(x, f, np.maximum(1.5, f * t60 / 2.2), "band"); y2 = svf(x, f * 2.03, np.maximum(1.5, f * t60 / 2.6), "band")
    return unit(unit(y) + .28 * unit(y2)) * TONK

# ================================================================ iron
BAR = np.array([1, 2.756, 5.404, 8.933])
def clack(g, f, t60, d=.12, hard=.7, ms=.35, plate=5):
    """Steel on steel: the bar's own notes, the sheet metal around it, the scrape of the touch, and a second touch right after."""
    m = np.concatenate([f * BAR, f * np.sort(g.uniform(1.2, 7.5, plate))]) * np.exp(g.normal(0, .02, 4 + plate)); hit = mallet(j(g, ms, .15), hard, g)
    a = (m / f) ** -.55 * g.uniform(.4, 1.1, len(m)) * g.choice([-1, 1], len(m)) / (1 + (m / 5200) ** 4); a[0] = 1
    x = modal(hit, m, t60 * (f / m) ** .6 * g.uniform(.6, 1.2, len(m)), a, d); x = unit(x); i = N(j(g, .0042, .25)); x[i:] += x[:-i] * g.uniform(.2, .45)
    s = g.standard_normal(N(.004)) * np.exp(-T(.004) / .0007); x[:len(s)] += .12 * hard * s; return unit(x)
def slide(g, d, f, pull=1.0):
    """Metal running over metal: small teeth, faster in the middle of the stroke, heard through the gun's shell."""
    t = T(d); v = np.sin(np.pi * np.clip(t / d, 0, 1)) ** .8; x = dust(d, 300 + 2600 * v, g) + .25 * white(d, g) * v
    y = svf(x, f * (.7 + .6 * v * pull), 2.2, "band") + .6 * bp(x, f * 1.7, f * 3.2, 1); return unit(y * v)
def brass(g, d, f=4300, at=(.0, .055), a=(1, .4)):
    """An empty case on stone: a tiny tube, struck a few times."""
    o = np.zeros(N(d)); f = j(g, f, .06)
    for s, v in zip(at, a):
        s = max(0, s * g.uniform(.85, 1.15)); hit = mallet(.12, .3, g); m = f * np.array([1, 1.48, 2.31, 2.9]); n = d - s
        if n > .01: x = modal(hit, m, np.array([.05, .04, .03, .02]) * g.uniform(.7, 1.2), g.uniform(.3, 1, 4), n); o[N(s):N(s) + len(x)] += (unit(x) * v)[:len(o) - N(s)]
    return o
def spring(g, d, f, t60):
    """A coil spring let go: many close partials that arrive high first."""
    k = np.arange(1, 11); return unit(modal(mallet(.5, .3, g), f * k * (1 + .012 * k * k) ** .5 * np.exp(g.normal(0, .01, 10)), t60 / k ** .5, k ** -.7 * g.choice([-1, 1], 10), d))

# ================================================================ lightning
def spark(g, d, T=.5, size=4, spread=.0012):
    """One discharge. The channel is crooked, so its parts reach the ear one after the other: a torn click, thunder in small."""
    o = np.zeros(N(d))
    for i in range(size):
        s = 0 if i == 0 else abs(g.normal(0, spread)); w = blast(T * g.uniform(.5, 1.3), min(.012, d)); k = N(s); m = min(len(w), len(o) - k)
        if m > 0: o[k:k + m] += w[:m] * (1 if i == 0 else g.uniform(.2, .8) * g.choice([1, 1, -1]))
    return unit(o)
def crackle(x, a): """Sparks as they reach the ear in the open: no body, all tear, with 3 to 6 kHz kept down."""; return a * unit(eq(hp(x, 1000), "peak", 4000, -7, .7))
def sparks(g, d, rate, a, T=.3, wild=.35, size=3):
    """Discharges in a row, rate a second (number or function of time), loudness a(t). wild: how unevenly they come."""
    o = np.zeros(N(d) + 600); t = 0.0; r = rate if callable(rate) else (lambda _: rate); a = a if callable(a) else (lambda _, v=a: v)
    while t < d:
        s = spark(g, .008, T * g.uniform(.6, 1.5), size, .0007) * a(t) * g.uniform(.35, 1); i = N(t); m = min(len(s), len(o) - i); o[i:i + m] += s[:m]; t += max(.0008, g.normal(1, wild)) / r(t)
    return o[:N(d)]
def coil(g, d, f, t60=None, k=(1, 2, 3, 5), dirt=.35):
    """A coil under current: the core is squeezed twice a turn, plates buzz against each other. f may be a curve. Rough, never a clean tone."""
    n = N(d); f = np.broadcast_to(np.asarray(f, float), (n,)); ph = np.cumsum(f * (1 + .004 * wander(d, 60, g))) / R * 2 * np.pi; o = np.zeros(n); nz = lp(g.standard_normal(n), 900) * 2.2
    for i, h in enumerate(k): o += np.sin(h * ph + g.uniform(0, 6) + dirt * nz) * h ** -.75 * (1 + .5 * wander(d, 45, g)) * (1 if t60 is None else 10 ** (-3 * T(d) * h ** .5 / t60))
    return unit(over(lambda v: np.tanh(1.6 * v + .3) - np.tanh(.3), o))

# ================================================================ out of doors
def field(g, x, d, near=.22, walls=(), tail=.1, t60=.3, dark=1800):
    """Ground, walls, canyon. near: the ground's answer 3 to 6 ms later (this is what makes a shot sit in a place). walls: (s, gain, Hz).
    tail: the canyon, a mass of far echoes whose highs are eaten by the air."""
    n = N(d); ir = np.zeros(n); ir[0] = 1; o = pad(x, n); s = j(g, .0043, .18); y = lp(o, 3800, 1); i = N(s); o = o.copy(); dry = pad(x, n)
    o[i:] += near * y[:-i]
    for s, a, f in walls:
        s = j(g, s, .06); i = N(s)
        if i >= n: continue
        w = np.zeros(N(.02)); w[g.integers(0, len(w), 7)] = g.uniform(.2, .7, 7) * g.choice([-1, 1, 1], 7); w[0] = 1; w /= np.sqrt((w ** 2).sum()); e = lp(fftconvolve(dry, w)[:n], f, 1); o[i:] += a * e[:n - i]
    if tail > 0:
        t = np.arange(n) / R; h = np.zeros(n)
        for lo, hi, k, a in ((110, 420, 1.15, 1), (420, 1100, .85, .8), (1100, max(1400, dark), .5, .45)): h += a * bp(g.standard_normal(n), lo, hi, 1) * 10 ** (-3 * t / (t60 * k))
        h *= np.clip((t - .006) / .02, 0, 1) * (1 + .5 * wander(d, 14, g)); h /= np.sqrt((h ** 2).sum()) + 1e-12; o += tail * lp(fftconvolve(dry, h)[:n], dark, 1) * .55
    return o
def glue(x, drive=1.6, soft=-3.0, bite=0.0, air=2.0, low=0.0, end=.02, rise=.0004, punch=.6, edge=None, top=None, press=0.0):
    """The ear and the air give way under a bang: everything becomes one thing. soft: how far 3.8 kHz is turned down (it hurts).
    punch: the first six milliseconds stand out of the rest, as they do before any ear or microphone has given way."""
    x = hp(tube(unit(hp(x, 32)), drive, .08), 30); x = eq(x, "peak", 3800, soft, .7); t = np.arange(len(x)) / R; x = x * (1 + punch * np.exp(-(t / .007) ** 2))
    if bite: x = eq(x, "peak", 1500, bite, .9)
    if air: x = eq(x, "high", 8000, air)
    if low: x = eq(x, "low", 150, low)
    if edge:   # (g, gain, a): the bright skin of the jet, laid over the bang afterwards; inside it the low push would swallow it
        g, v, a = edge; d = len(x) / R; w = g.standard_normal(len(x)); w = np.sign(w) * np.abs(w) ** 1.2; x = unit(x) + v * unit((bp(w, 950, 2500, 1) + .55 * hp(w, 7000, 2) * (1 + t / a) ** -1) * np.exp(.6 * wander(d, 300, g) + .5 * wander(d, 60, g)) * np.minimum(1, t / .0004) * (1 + t / a) ** -2.3)
    if top is not None: x = unit(x) + pad(top, len(x))   # sparks: they are not in the bang, they are in the air around it
    if press: x = hp(over(lambda v: np.tanh(press * v) / np.tanh(press), unit(x)), 30)   # the very front is squashed as by an eardrum: loud, not spiky
    return fade(x, rise, end)

def aside(x, cut, air=2.0, fall=100.0, f=1650):
    """A fast gun fires into a crowd of coins, hits and turrets, which speak at 1 to 2.5 kHz: step aside there (cut, dB), keep a little air on
    top, and once the shot is said (28 ms) get out of the way: fall dB a second faster than the room would."""
    y = eq(eq(x, "peak", f, -cut, .8), "high", 7500, air); return y * amp(-fall * np.maximum(0, T(len(x) / R)[:len(x)] - .028))

# ================================================================ the guns
GUNS = {}
def make(name, n=None, trim=0.0):
    def deco(fn): GUNS[name] = (fn, n, trim); return fn
    return deco

@make("fire_pistol", 6)
def pistol(g, k):
    """Rusty Pistol: a dry snap, a small tonk, a rusty slide that goes back and home."""
    d = .2; T0 = j(g, 1.15, .07); b = blast(T0, d); h = b[:N(.012)]; back, home = j(g, .021, .06), j(g, .056, .05)
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 7500, 650, j(g, .006), j(g, .010, .1), 2.6), .62), (.0004, cork(g, h, j(g, 330), j(g, 455), .012, .085, d), .62), (.0003, pipe(g, h, j(g, 196, .02), .06, d, 4), .45),
        (back, clack(g, j(g, 1050), .035, .08, .9), .17), (home, clack(g, j(g, 1420), .045, .1, .7), .2), (back, slide(g, .034, 1700), .05), (.12, brass(g, .08), .022))
    return glue(field(g, x, d, .25, [(.031, .11, 1800)], .16, .16), 2.0, -3, 1.5, punch=0.5, press=0.9, edge=(g, 0.34, 0.010))

@make("fire_revolvers", 6)
def revolvers(g, k):
    """Twin Revolvers: rounder and older, a long hammer, the drum clicking on to the next round."""
    d = .27; b = blast(j(g, 1.6, .07), d); h = b[:N(.014)]; turn = j(g, .105, .05)
    x = mix(d, (0, b, 1.0), (.0003, gas(g, d, 5600, 480, .008, j(g, .014, .1), 2.4), .55), (.0004, cork(g, h, j(g, 235), j(g, 318), .016, .13, d), .75), (.0004, pipe(g, h, j(g, 152, .02), .08, d, 4), .5),
        (.0006, clack(g, j(g, 690, .02), .12, .2, .3, .7, 2), .10), (turn, clack(g, j(g, 1650), .03, .06, .5), .10), (turn + j(g, .022), clack(g, j(g, 1180), .05, .08, .5), .12), (.03, spring(g, .15, 410, .1), .035))
    return glue(field(g, x, d, .25, [(.036, .13, 1600), (.071, .07, 1100)], .13, .22), 2.0, -3, 1, punch=0.45, press=1.3, edge=(g, 0.36, 0.012))

@make("fire_magnum", 5)
def magnum(g, k):
    """Heavy Magnum: the blast is twice as long, the whole frame rings, the walls answer."""
    d = .5; b = blast(j(g, 2.5, .06), d); h = b[:N(.02)]
    x = mix(d, (0, b, 1.0), (.0002, nwave(.35), .25), (.0004, gas(g, d, 5200, 330, .012, j(g, .024, .1), 2.4, .6, 90), 1.0), (.0004, cork(g, h, j(g, 142), j(g, 196), .02, .15, d), .5), (.0004, pipe(g, h, j(g, 98, .02), .12, d, 5), .5),
        (.0008, clack(g, j(g, 587, .015), .30, .42, .4, .5, 2), .19), (j(g, .17), clack(g, j(g, 900), .05, .1, .6), .08), (j(g, .2), clack(g, j(g, 1250), .04, .1, .5), .06))
    return glue(field(g, x, d, .3, [(.034, .2, 1500), (.083, .13, 1000), (.15, .08, 700)], .22, .45, 1500), 2.0, -3, 1, 3, punch=0.5, press=2.6, edge=(g, 0.70, 0.022))

@make("fire_autopistol", 6)
def autopistol(g, k):
    """Burst Autopistol: three in a row, light and high, the slide chattering in between."""
    d = .15; b = blast(j(g, .95, .08), d); h = b[:N(.01)]
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 8000, 800, .004, j(g, .006, .1), 2.8), .55), (.0003, cork(g, h, j(g, 430), j(g, 600), .008, .05, d), .62), (.0003, pipe(g, h, j(g, 236, .025), .042, d, 3), .5),
        (j(g, .017), clack(g, j(g, 1300), .022, .05, .8), .2), (j(g, .042), clack(g, j(g, 1750), .025, .06, .6), .2))
    return aside(glue(field(g, x, d, .22, [(.024, .13, 2000), (.048, .08, 1300)], .38, .17), 1.9, -3, 2, end=.05, punch=.15, edge=(g, 0.36, 0.007)), 4.0, 1.5, 130)

@make("fire_pump", 5)
def pump(g, k):
    """Pump Shotgun: the kick, then chk-chunk. The hand on screen pulls from .10 to .21 s and pushes from .27 to .40 s."""
    d = .62; b = blast(j(g, 3.1, .06), d); h = b[:N(.025)]
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 4600, 300, .016, j(g, .026, .1), 2.5, .7, 80), .95), (.0005, cork(g, h, j(g, 124), j(g, 172), .024, .15, d), .7), (.0004, pipe(g, h, j(g, 82, .02), .12, d, 6), .5))
    x = field(g, x, d, .32, [(.037, .2, 1300), (.09, .11, 800)], .16, .34, 1400); s0, s1 = j(g, .118, .03), j(g, .285, .02)
    r = mix(d, (s0, slide(g, .085, 900), .30), (s0 + .083, clack(g, j(g, 560), .07, .14, .9, .6), .85), (s0 + .090, clack(g, j(g, 1210), .05, .1, .8), .4), (s0 + .084, cork(g, h, 300, 240, .02, .05, .1), .4),
        (s1, slide(g, .09, 1150), .30), (s1 + .092, clack(g, j(g, 430), .08, .16, .9, .7), 1.0), (s1 + .096, clack(g, j(g, 980), .05, .1, .8), .5), (s1 + .092, cork(g, h, 220, 190, .02, .07, .1), .6), (s1 + .13, brass(g, .1, 2600, (.0, .04)), .05))
    x = glue(x, 2.1, -3, 1, 3, end=.05, punch=0.5, press=1.9, edge=(g, 0.60, 0.026)); return fade(x + unit(eq(r, "peak", 3800, -4, .7)) * .30, .0004, .04)

@make("fire_doublebarrel", 5)
def doublebarrel(g, k):
    """Double-Barrel Coach: no machinery at all. A door slammed in the sky, two tubes beating against each other, the walnut stock."""
    d = .66; b = blast(j(g, 4.2, .06), d); h = b[:N(.03)]; f = j(g, 88, .02)
    x = mix(d, (0, b, 1.0), (0, blast(1.1, .02), .45), (.0002, gas(g, d, 4200, 230, .022, j(g, .042, .1), 2.3, .8, 60), 1.05), (.0005, pipe(g, h, f, .26, d, 6), .55), (.0011, pipe(g, h, f * 1.065, .24, d, 6), .5), (.0005, cork(g, h, j(g, 112), j(g, 150), .03, .2, d), .65),
        (.004, clack(g, j(g, 245), .06, .15, .3, 1.8, 3), .25))
    return glue(field(g, x, d, .35, [(.041, .24, 1300), (.095, .18, 900), (.17, .12, 600), (.29, .07, 450)], .24, .62, 1500), 2.2, -3, 1, 3, end=.1, punch=0.6, press=2.5, edge=(g, 0.66, 0.040))

@make("fire_autoflak", 5)
def autoflak(g, k):
    """Auto-Flak: a shotgun with an engine. The bolt slams twice, the drum of shells rattles, scrap whistles away."""
    d = .33; b = blast(j(g, 2.1, .07), d); h = b[:N(.02)]; back, home = j(g, .048, .04), j(g, .118, .04)
    fizz = sum(svf(g.standard_normal(N(d)), curve([(0, g.uniform(2000, 3000)), (d, g.uniform(900, 1400))]), 9, "band") * perc(d, .02, g.uniform(.12, .22)) for _ in range(3))
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 6500, 380, .011, j(g, .018, .1), 2.5, .8, 90), .9), (.0004, cork(g, h, j(g, 205), j(g, 285), .014, .09, d), .6), (.0004, pipe(g, h, j(g, 106, .02), .08, d, 5), .5), (.004, unit(fizz), .20),
        (back, clack(g, j(g, 620), .06, .12, .9, .6), .34), (home, clack(g, j(g, 440), .08, .14, .9, .7), .42), (home + .007, clack(g, j(g, 1500), .04, .08, .7), .26), (home + .03, clack(g, j(g, 830), .05, .09, .5), .10))
    return glue(field(g, x, d, .3, [(.035, .16, 1500), (.08, .08, 900)], .12, .25, 1500), 2.3, -3, 1, end=.05, punch=0.4, press=1.4, edge=(g, 0.50, 0.020))

@make("fire_scrapsmg", 7)
def scrapsmg(g, k):
    """Scrap SMG: more tin than gun. Everything on it is loose."""
    d = .135; b = blast(j(g, 1.05, .1), d); h = b[:N(.01)]; loose = [(j(g, .012 + .013 * i, .18), clack(g, j(g, [820, 1460, 1080, 1900, 1250][i], .06), .028, .05, 1.0, .3, 7), g.uniform(.22, .42)) for i in range(5)]
    x = mix(d, (0, b, .95), (.0002, gas(g, d, 6500, 900, .004, j(g, .006, .12), 2.6), .5), (.0003, cork(g, h, j(g, 360), j(g, 440), .009, .04, d), .55), (.0003, pipe(g, h, j(g, 208, .03), .04, d, 3), .5), (.0008, clack(g, j(g, 760, .05), .05, .09, .8, .5, 8), .40), *loose)
    return aside(glue(field(g, x, d, .2, [(.022, .12, 1800), (.045, .07, 1200)], .33, .16), 1.8, -4.5, 1.5, end=.05, punch=.15, edge=(g, 0.32, 0.008)), 8.0, 2.0, 220)

@make("fire_vector", 7)
def vector(g, k):
    """Vector Shredder: a sewing machine for lead. Tight, damped, gone before the next."""
    d = .1; b = blast(j(g, .85, .07), d); h = b[:N(.008)]
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 7500, 1100, .0025, j(g, .0035, .1), 2.8), .5), (.0003, cork(g, h, j(g, 520), j(g, 690), .006, .028, d), .6), (.0003, pipe(g, h, j(g, 262, .03), .032, d, 3), .55), (j(g, .015, .08), clack(g, j(g, 1500), .014, .04, .5, .4, 3), .17), (j(g, .031, .06), clack(g, j(g, 1150), .014, .03, .4, .5, 3), .13))
    return aside(glue(field(g, x, d, .2, [(.017, .14, 1900), (.034, .09, 1300)], .38, .13), 1.7, -3.5, 1.5, end=.04, punch=0, edge=(g, 0.32, 0.005)), 2.5, 1.5, 60)

@make("fire_carbine", 7)
def carbine(g, k):
    """Assault Carbine: bark, bolt, bark. A gas tube that pings, a heavy bolt running on a long spring."""
    d = .175; b = blast(j(g, 1.5, .07), d); h = b[:N(.014)]
    x = mix(d, (0, b, 1.0), (.0001, nwave(.28), .3), (.0002, gas(g, d, 7500, 560, .006, j(g, .011, .1), 2.6, .6), .72), (.0004, cork(g, h, j(g, 262), j(g, 335), .011, .07, d), .55), (.0004, pipe(g, h, j(g, 158, .02), .065, d, 5), .55), (.001, clack(g, j(g, 1130, .02), .06, .1, .2, .4, 1), .08),
        (j(g, .026), clack(g, j(g, 760), .035, .08, .8, .5), .22), (j(g, .060), clack(g, j(g, 960), .045, .09, .8, .45), .25), (.028, spring(g, .1, 330, .06), .03))
    return aside(glue(field(g, x, d, .25, [(.030, .12, 1700), (.066, .05, 1000)], .22, .16), 2.1, -3, 1.5, end=.05, punch=0.3, press=1.8, edge=(g, 0.42, 0.011)), 7.0, 2.0, 120)

@make("fire_marksman", 5)
def marksman(g, k):
    """Marksman Rifle: the bullet's crack first, the bang right behind it, a clean answer from the canyon."""
    d = .46; b = blast(j(g, 1.9, .06), d); h = b[:N(.016)]; gap = j(g, .0032, .1)
    x = mix(d, (0, nwave(.42), .8), (gap, b, 1.0), (gap, gas(g, d - gap, 7800, 420, .008, j(g, .015, .1), 2.5, .5), .75), (gap, cork(g, h, j(g, 208), j(g, 262), .015, .11, d - gap), .5), (gap, pipe(g, h, j(g, 128, .02), .1, d - gap, 6), .55),
        (j(g, .055), clack(g, j(g, 820), .05, .1, .7), .13), (j(g, .098), clack(g, j(g, 1090), .06, .1, .7), .14), (.0015, clack(g, 1620, .11, .2, .2, .3, 1), .05))
    return glue(field(g, x, d, .25, [(.043, .16, 2200), (.118, .15, 1500), (.205, .10, 1000)], .22, .42, 1700), 2.2, -3, 1.5, end=.08, punch=0.35, press=1.9, edge=(g, 0.56, 0.018))

@make("fire_sniper", 5)
def sniper(g, k):
    """Anti-Materiel Sniper: a whip crack, a blow to the chest, then the valley rolls it from wall to wall."""
    d = .98; b = blast(j(g, 3.6, .05), d); h = b[:N(.026)]; gap = j(g, .0042, .1)
    x = mix(d, (0, nwave(.6), 1.0), (.0009, nwave(.35), -.35), (gap, b, 1.05), (gap, gas(g, d - gap, 6800, 260, .015, j(g, .032, .1), 2.4, .7, 60), 1.0), (gap, cork(g, h, j(g, 118), j(g, 158), .024, .16, d - gap), .5), (gap, pipe(g, h, j(g, 78, .02), .16, d - gap, 7), .5),
        (.002, clack(g, j(g, 372, .02), .3, .4, .2, .9, 2), .10), (j(g, .15), clack(g, j(g, 480), .08, .15, .7, .7), .10))
    roll = [(.047, .20, 2300), (.125, .24, 1900), (.215, .27, 1500), (.33, .20, 1150), (.47, .16, 900), (.62, .10, 650)]
    return glue(field(g, x, d, .32, roll, .42, 1.3, 1900), 2.3, -2.5, 1.5, 3, end=.25, punch=0.6, press=3.0, edge=(g, 0.85, 0.034))

@make("fire_grenadelauncher", 5)
def grenadelauncher(g, k):
    """Grenade Launcher: hardly any powder, a great deal of pipe. Toonk."""
    d = .34; b = blast(j(g, 1.8, .06), d); h = b[:N(.02)]; f = j(g, 124, .025)
    x = mix(d, (0, b, .75), (.0003, gas(g, d, 2600, 380, .012, j(g, .020, .1), 2.6, .4), .30), (.0003, cork(g, h, f, f * 1.38, .030, .26, d, .3), 1.0), (.0003, pipe(g, h, f * 1.38, .2, d, 6, True, .3), .95), (.0005, clack(g, j(g, 640), .05, .1, .5, .6), .32),
        (.0, clack(g, j(g, 1750), .02, .04, .6), .10), (j(g, .12), spring(g, .2, 290, .13), .05), (j(g, .15), clack(g, j(g, 720), .06, .12, .7), .13))
    return glue(field(g, x, d, .3, [(.038, .15, 1200), (.092, .1, 800)], .14, .3, 1200), 1.6, -3, 2, 3, end=.06, punch=0.7, press=1.4, edge=(g, 0.45, 0.016))

@make("fire_minigun", 8)
def minigun(g, k):
    """Rotary Minigun: eighteen heavy rounds a second. Each is short and low, with an iron tooth on it: a zipper made of anvils."""
    d = .11; b = blast(j(g, 1.9, .09), d); h = b[:N(.014)]
    x = mix(d, (0, b, 1.0), (.0002, gas(g, d, 5200, 620, .005, j(g, .007, .12), 2.7, .7), .62), (.0003, cork(g, h, j(g, 188), j(g, 246), .010, .048, d), .55), (.0003, pipe(g, h, j(g, 122, .03), .05, d, 4), .6), (.0006, clack(g, j(g, 545, .05), .045, .08, .7, .5, 4), .22),
        (j(g, .019, .1), clack(g, j(g, 930, .05), .022, .05, .8, .4), .32), (j(g, .035, .08), clack(g, j(g, 1380, .06), .018, .04, .6, .35), .24))
    return aside(glue(field(g, x, d, .25, [(.026, .09, 1400)], .20, .12, 1500), 2.0, -3.5, 1.5, end=.04, punch=0.1, press=1.9, edge=(g, 0.40, 0.008)), 5.0, 1.5, 60)

@make("fire_rocketpod", 4)
def rocketpod(g, k):
    """Quad Rocket Pod: a cap pops, the tube coughs, then the motor roars out of it and away over the crowd."""
    d = 1.3; t = T(d); b = blast(j(g, 3.2, .06), d); h = b[:N(.024)]; f = j(g, 150, .03)
    x = g.standard_normal(len(t)); jet = np.maximum(x, -.6) ** 3 * .3 + x     # a rocket's crackle: pressure has steep peaks and shallow valleys
    c = np.interp(t, [0, .05, .18, .5, d], [500, 900, 1500, 820, 330]) * np.exp(.25 * wander(d, 9, g)); roar = svf(jet, c, 1.1) + .5 * svf(jet, c * 1.9, 2.0, "band"); roar = hp(roar, 70)
    a = np.interp(t, [0, .012, .06, .16, .30, .6, d], [0, .35, .8, 1, .62, .2, .0]) * np.exp(.30 * wander(d, 28, g) + .25 * wander(d, 7, g)); hiss = bp(x, 6500, 14000, 1) * np.interp(t, [0, .1, .4, .8, d], [.2, .5, .16, .02, 0])
    x = mix(d, (0, b, 1.0), (.0003, gas(g, .5, 4200, 320, .014, j(g, .024, .1), 2.4, .6, 80), .75), (.0004, cork(g, h, f * .82, f * 1.15, .03, .2, .5), .65), (.0004, pipe(g, h, f * .66, .16, .5, 6, False), .4), (.002, clack(g, j(g, 700), .08, .15, .6), .12))
    m = unit(roar * a) * .5 + unit(hiss) * .05; m[N(.0):] += .25 * fftconvolve(m, unit(pipe(g, mallet(.3), f * 2, .02, .05, 5, False)) * .04)[:len(m)]
    x = field(g, x + m, d, .28, [(.045, .15, 1400), (.12, .12, 900), (.26, .08, 600)], .18, .8, 1400); return lp(glue(x, 2.0, -3, 1, 3, end=.25, punch=0.8, press=1.8, edge=(g, 0.45, 0.050)), 13000, 1)

@make("fire_arccannon", 6)
def arccannon(g, k):
    """Arc Tesla Cannon: a thunderclap the size of a man, and the torn train of discharges that follows it down the streamers."""
    d = .27; hum = j(g, 104, .03); b = spark(g, d, 1.6, 6, .0022); h = b[:N(.014)]
    tr = sparks(g, d, lambda t: 190 * np.exp(-t / .22) + 60, lambda t: (1 + t / .05) ** -1.6, .2, .45, 5)
    core = coil(g, d, hum * np.exp(-T(d) / .9), .24, (1, 2, 3, 4), .3)
    x = mix(d, (0, b, 1.0), (.0005, tr, .9), (.0004, bp(gas(g, d, 9000, 1400, .02, .02, 2.2, 1.2), 900, 14000, 1), .4), (.0003, core * perc(d, .003, .3), .32), (.0004, pipe(g, h, j(g, 172, .03), .1, d, 5, False, .6), .55), (.0006, clack(g, j(g, 610, .03), .16, .25, .2, .6, 3), .12))
    return glue(field(g, x, d, .22, [(.033, .16, 2200), (.077, .08, 1300)], .12, .22, 2000), 1.9, -4, 1.5, 4, end=.05, punch=0.3, press=1.5, edge=(g, 0.22, 0.020), top=crackle(tr, .75))

@make("fire_plasmasmgs", 7)
def plasmasmgs(g, k):
    """Akimbo Plasma SMGs: a small capacitor thrown across a gap, eighteen times a second. Tick, and the coil rings: left hand lower than right."""
    d = .12; f = j(g, (395, 470)[k % 2], .025); t = T(d); b = spark(g, d, .75, 4, .0009); h = b[:N(.008)]; p = f * (1 + .35 * np.exp(-t / .005))
    zap = sparks(g, d, 560, lambda t: np.exp(-t / .016), .14, .5, 4)
    x = mix(d, (0, b, 1.0), (.0002, coil(g, d, p, .085, (1, 2, 3), .5), .40), (.0003, cork(g, h, f * 1.0, f * .8, .01, .05, d), .4), (.0003, pipe(g, h, f * .5, .05, d, 3), .45), (.001, zap, .42), (.0005, hp(gas(g, d, 12000, 3000, .01, .008, 2.4, 1.0), 1200), .16))
    return aside(glue(field(g, x, d, .18, [(.021, .10, 2200)], .22, .12, 2200), 1.8, -4.5, 1.5, 3, end=.05, punch=.15, edge=(g, 0.15, 0.007), top=crackle(zap, .42)), 4.5, 1.0, 60)

@make("fire_pulsedmr", 6)
def pulsedmr(g, k):
    """Hyper-Pulse DMR: a bank of capacitors lets go: iron core jumps (tunk), the coil swings out, and the charger already whines up again."""
    d = .3; t = T(d); f = j(g, 262, .02); b = spark(g, d, 1.9, 3, .0012); h = b[:N(.016)]
    swing = coil(g, d, f * (1 + .55 * np.exp(-t / .012)) * (1 - .12 * t / d), .22, (1, 2, 3, 5), .28) * (1 + .4 * np.sin(2 * np.pi * 47 * t) * np.exp(-t / .06))
    zap = sparks(g, d, 420, lambda t: np.exp(-t / .026), .15, .5, 5)
    up = coil(g, .22, curve([(0, 330), (.22, 860)]) , None, (1, 2, 3), .5) * np.interp(T(.22), [0, .06, .16, .22], [0, .7, 1, 0])
    x = mix(d, (0, b, 1.0), (.0003, swing, .46), (.0003, cork(g, h, j(g, 176), j(g, 132), .02, .13, d), .75), (.0006, clack(g, j(g, 880, .02), .13, .2, .3, .5, 3), .15), (.001, zap, .5), (.0004, gas(g, d, 7000, 900, .01, .009, 2.3, .9), .35), (.075, up, .055))
    return glue(field(g, x, d, .24, [(.037, .14, 2000), (.088, .08, 1200)], .12, .25, 1900), 1.9, -3.5, 1.5, 4, end=.05, punch=0.5, press=1.6, edge=(g, 0.20, 0.012), top=crackle(zap, .42))

@make("fire_railgun", 4)
def railgun(g, k):
    """Singularity Railgun: the rails are thrown apart (a bridge struck by a hammer), the air behind the slug burns and spits, the valley shakes."""
    d = 1.05; t = T(d); b = blast(j(g, 3.4, .05), d); h = b[:N(.02)]; f = j(g, 146.8, .008)
    rail = modal(mallet(.9, .6, g), f * np.array([1, 2.0, 2.76, 3.02, 4.1, 5.40, 7.2, 8.93]) * np.exp(g.normal(0, .006, 8)), np.array([.6, .5, .55, .42, .36, .3, .22, .16]), np.array([1, .6, .8, .4, .45, .4, .25, .15]) * g.uniform(.7, 1.2, 8), d)
    burn = sparks(g, d, lambda t: 700 * np.exp(-t / .16) + 45, lambda t: (1 + t / .09) ** -1.7, .17, .5, 6); down = coil(g, d, 60 + 170 * np.exp(-t / .10), .75, (1, 2, 3, 4, 5), .3)
    x = mix(d, (0, spark(g, .03, .9, 7, .0012), 1.0), (.0005, nwave(.6), .5), (.0022, b, 1.0), (.0008, burn, .95), (.0022, gas(g, d - .01, 8000, 300, .02, j(g, .034, .08), 2.3, .9, 60), .85), (.001, unit(rail), .42), (.001, down * perc(d, .004, .8), .36), (.0025, cork(g, h, j(g, 150), j(g, 104), .03, .2, d - .01), .5))
    return glue(field(g, x, d, .3, [(.05, .2, 2000), (.14, .2, 1400), (.27, .20, 950), (.44, .13, 650)], .28, 1.0, 1900), 2.2, -3.5, 1.5, 4, end=.25, punch=0.6, press=2.5, edge=(g, 0.45, 0.050), top=crackle(burn, .62))

# ================================================================ sprays: loops
def flicker(g, d, rate, sharp=.25):
    """Puffs: flames and pumps do not wobble like a sine, they gulp. Fast in, slow out, unevenly spaced."""
    o = np.zeros(N(d)); t = -.2; tt = T(d)
    while t < d:
        w = g.uniform(.6, 1.5) / rate; o += g.uniform(.3, 1) * np.where(tt > t, np.clip((tt - t) / (w * sharp), 0, 1) * np.exp(-np.maximum(0, tt - t - w * sharp) / (w * .6)), 0); t += g.exponential(.45 / rate) + .55 / rate
    return o / o.mean()
LOOP = 3.1; OVER = .3
@make("fire_flamethrower")
def flamethrower(g, k):
    """A roaring jet: rumble of the flame's belly, the tearing middle, hiss at the nozzle, fuel that spits."""
    d = LOOP + OVER; x = pink(d, g); y = pink(d, g); p = flicker(g, d, 11); s = np.exp(.35 * wander(d, 2.2, g) + .3 * wander(d, 17, g)); rag = np.exp(.5 * wander(d, 140, g))
    belly = lp(hp(x, 80), 230) * (.35 + .65 * p) * 1.6; mid = svf(y, 420 + 520 * p * s, 1.2) * (.45 + .55 * p) * rag; tear = bp(white(d, g), 900, 2300, 1) * p ** 1.4 * rag * .8; hiss = bp(white(d, g), 7000, 14000, 1) * (.7 + .3 * s) * .22
    nozzle = modal(x * .05, [212, 431, 655], [.03, .025, .02], [1, .6, .4], d); spit = modal(dust(d, 26, g) + dust(d, 60, g) * .3, [620, 1130, 1840], [.012, .009, .006], [1, .9, .7], d)
    m = belly + mid * 1.5 + tear * .8 + hiss + .35 * unit(nozzle) + .5 * unit(spit); return seamless(hp(tube(eq(m / np.std(m) * .18, "peak", 3800, -5, .6), 1.6, 0), 55), OVER)
@make("fire_cryo")
def cryo(g, k):
    """Gas so cold it freezes the nozzle: a wide hiss with a throat in it, frost creaking and snapping on the metal."""
    d = LOOP + OVER; w = white(d, g); s = np.exp(.25 * wander(d, 6, g) + .2 * wander(d, 45, g)); choke = svf(white(d, g), 1500 * np.exp(.18 * wander(d, 3, g)), 2.4, "band") * np.exp(.3 * wander(d, 22, g))
    s = s * np.exp(.35 * wander(d, 1.6, g)); hiss = bp(w, 6800, 15000, 1) * s; body = bp(pink(d, g), 210, 760, 1) * np.exp(.35 * wander(d, 9, g)); whist = svf(white(d, g), 2050 * np.exp(.07 * wander(d, 2.5, g)), 28, "band") * np.exp(.8 * wander(d, 4, g) - .6)
    ice = np.zeros(N(d))
    for _ in range(int(d * 15)):
        f = g.uniform(1500, 2500) * g.choice([1, 1, 1, 3.4]); q = modal(mallet(.12, .5, g), f * np.array([1, 1.58, 2.24, 2.92]), g.uniform(.012, .06) * np.array([1, .7, .5, .35]), g.uniform(.2, 1, 4) * [1, .6, .3, .3], .09); i = g.integers(0, len(ice) - len(q)); ice[i:i + len(q)] += unit(q) * g.uniform(.08, 1) ** 2
    creak = modal(dust(d, 40 + 90 * np.clip(wander(d, 2.4, g), 0, 1), g), [340, 710, 1220, 1690], [.02, .018, .012, .01], [1, .9, .8, .5], d)
    fill = bp(white(d, g), 2500, 4100, 1) * s
    m = hiss * .275 + fill * .30 + unit(choke) * .55 + body * 1.25 + unit(whist) * .10 + ice * .75 + unit(creak) * .55; return seamless(tube(eq(m / np.std(m) * .22, "peak", 4600, -3, .7), 1.3), OVER)
def bubbles(g, d, rate, lo, hi, a=1.0):
    """Air caught in liquid (Minnaert): every bubble rings at the note of its size and rises as it nears the surface."""
    o = np.zeros(N(d) + N(.12));
    for _ in range(int(d * rate)):
        f = lo * (hi / lo) ** g.random() ** 1.3; dur = min(.11, 9 / f + .012); t = T(dur); r = g.uniform(1, 7); i = g.integers(0, N(d)); o[i:i + len(t)] += np.sin(2 * np.pi * f * (t + r * t * t)) * np.exp(-t * 4.5 / dur) * np.minimum(1, t / .0012) * g.uniform(.1, 1) ** 1.6 * (lo / f) ** .25
    return o[:N(d)] * a
@make("fire_acidhose")
def acidhose(g, k):
    """Corrosive Acid Hose: thick liquid under pressure, a pump that gulps, and it fizzes where it lands."""
    d = LOOP + OVER; p = flicker(g, d, 6.5, .35); s = np.exp(.4 * wander(d, 13, g)); jet = svf(pink(d, g), (520 + 480 * p) * s, 2.0, "band") * (.5 + .5 * p); thick = lp(hp(pink(d, g), 95), 330) * (.3 + .7 * p); spray = bp(white(d, g), 1300, 2400, 1) * (.5 + .5 * p) * np.exp(.4 * wander(d, 70, g))
    big = bubbles(g, d, 26, 190, 520); small = bubbles(g, d, 75, 520, 1700); fizz = hp(dust(d, 1500, g), 7000) + .25 * bp(white(d, g), 7500, 14000, 1)
    m = jet * 1.4 + thick * 1.3 + spray * .35 + unit(big) * 1.0 + unit(small) * .85 + fizz * .22; return seamless(tube(eq(m / np.std(m) * .2, "peak", 3800, -5, .6), 1.5), OVER)

# ================================================================ the layers under every shot
@make("gun_crack", 6)
def gun_crack(g, k):
    """The snap on top: the shock front alone, and the first torn gas. Bite at 1 to 2.5 kHz, air above 7, little between."""
    d = .05; w = hp(g.standard_normal(N(d)), 6500, 1) * np.minimum(1, T(d) / .0003) * (1 + T(d) / .009) ** -3; x = mix(d, (.0001, unit(w), .38), (0, nwave(j(g, .34, .1)), 1.0), (.0001, hp(blast(j(g, .45, .1), d), 500), .5), (.0002, gas(g, d, 12000, 1900, .0035, j(g, .008, .1), 2.4, .8, 900), 1.1), (.0004, clack(g, j(g, 1650, .05), .012, .03, .6, .2, 3), .22))
    return fade(eq(eq(hp(tube(unit(hp(x, 650)), 3.6, 0), 500), "peak", 3900, -5, .7), "peak", 1700, 2, .9), .0002, .02)
@make("gun_body", 5)
def gun_body(g, k):
    """A tube in two hands: wood and pipe, the middle of a shot."""
    d = .17; b = blast(j(g, 2.0, .06), d); h = b[:N(.014)]; x = mix(d, (0, b, .7), (.0003, cork(g, h, j(g, 196, .08), j(g, 250, .08), .014, j(g, .1, .2), d), .9), (.0003, pipe(g, h, j(g, 128, .06), .1, d, 5), .6), (.0005, clack(g, j(g, 540, .08), .05, .1, .3, .9, 3), .30), (.0002, gas(g, d, 2600, 420, .008, .01, 2.6), .2))
    return glue(field(g, x, d, .25, [(.034, .12, 1200)], .08, .15, 1200), 1.6, -4, end=.04, punch=.9)
@make("gun_thump", 5)
def gun_thump(g, k):
    """The chest: a long slow push. It starts upwards like every blast here, so it adds to the shot instead of eating it. The second skin at 150 to 300 Hz is for small speakers."""
    d = .32; t = T(d); f = j(g, 47, .04) + j(g, 74, .05) * np.exp(-t / .026); ph = 2 * np.pi * np.cumsum(f) / R; a = np.minimum(1, t / .0016) * 10 ** (-3 * t / j(g, .30, .06)); b = blast(4.2, d); h = b[:N(.03)]
    x = np.sin(ph + .45) * a; x = x + .40 * np.sin(2 * ph + .5) * a ** 1.4 + .24 * np.sin(3 * ph) * a ** 2
    skin = modal(h, j(g, 142, .04) * np.array([1, 1.59, 2.14, 2.65]), [.11, .08, .06, .05], [1, .7, .5, .4], d); puff = lp(gas(g, d, 1500, 200, .02, .03, 2.4, .6, 60), 900)
    return glue(field(g, mix(d, (0, x, 1.0), (0, b, .5), (.0003, unit(skin), .75), (0, puff, .40)), d, .2, [(.04, .10, 500)], .08, .25, 700), 1.8, -4, end=.08, punch=.6)
@make("gun_sub", 4)
def gun_sub(g, k):
    """The floor: the ground itself moves and comes back, with a mutter of far rock."""
    d = .66; t = T(d); f = j(g, 34, .04) + 46 * np.exp(-t / .05); ph = 2 * np.pi * np.cumsum(f) / R; a = np.minimum(1, t / .003) * 10 ** (-3 * t / j(g, .62, .06)); x = np.sin(ph + .95) * a + .42 * np.sin(2 * ph + .4) * a ** 1.5 + .32 * np.sin(3 * ph + .2) * a ** 1.9 + .12 * np.sin(5 * ph) * a ** 2.4
    rock = lp(hp(pink(d, g), 90), 380, 1) * np.exp(.6 * wander(d, 18, g)) * perc(d, .012, .5); b = blast(6.0, d)
    return glue(field(g, mix(d, (0, x, 1.0), (0, b, .7), (0, unit(rock), .34)), d, .15, [(.06, .14, 400), (.16, .10, 300)], .10, .5, 500), 1.8, -4, end=.2, punch=.5)
@make("gun_ricochet", 6)
def gun_ricochet(g, k):
    """A bullet knocked sideways: the strike, then a bent bit of lead tumbling through the air, its hum chopped by every turn and falling as it leaves."""
    d = j(g, .24, .06); t = T(d); f0 = j(g, (1500, 1950, 1250, 1700, 2150, 1380)[k % 6], .05); f = f0 * (.52 + .55 * np.exp(-t / .075)); spin = np.cumsum(j(g, 125, .15) * (1 - .45 * t / d)) / R * 2 * np.pi
    hum = svf(g.standard_normal(len(t)), f, 26, "band") + .5 * svf(g.standard_normal(len(t)), f * 1.93, 20, "band"); hum = unit(hum) * (.55 + .45 * np.sin(spin + .6 * np.sin(spin))) * np.minimum(1, t / .006) * 10 ** (-3 * t / .27)
    x = mix(d, (0, clack(g, j(g, 880), .035, .08, 1.0, .3), .75), (0, blast(.5, .02), .5), (.0005, gas(g, .09, 5000, 1200, .008, .007, 2.4), .4), (.004, hum, .75)); return fade(eq(field(g, x, d, .15, [(.03, .15, 2500), (.07, .1, 1800)], .12, .3, 2200), "peak", 3800, -4, .7), .0003, .05)

# ================================================================ the minigun's motor. One recipe for getting up, staying and falling asleep.
TEETH = 8; TOP = 27.5        # barrels passing a second at full speed, 33 of them in the 1.2 s loop. So the bearing hums at 110 Hz and the gears at 220: an A, at home in D minor
def motor(g, v, ring=False):
    """v: speed curve 0..1. Six barrels in a loose bearing, a geared electric motor. ring: everything comes round exactly, for the loop."""
    n = len(v); d = n / R; f = TOP * v; ph = 2 * np.pi * np.cumsum(f) / R; t = np.arange(n) / R
    if ring: ph = 2 * np.pi * round(TOP * d) * t / d
    slow = lambda a, q: a * sum(np.sin(2 * np.pi * i * t / d + g.uniform(0, 6)) * g.uniform(.4, 1) for i in range(1, q)) / q ** .5 if ring else wander(d, q / d, g, a)
    z = np.fft.rfft(g.standard_normal(n)); fr = np.fft.rfftfreq(n, 1 / R); band = lambda lo, hi, p=1.0: unit(np.fft.irfft(z * np.exp(1j * g.uniform(0, 6, len(z))) * (fr > 1) * (np.maximum(fr, 1) / 300.) ** -p / np.sqrt((1 + (lo / np.maximum(fr, 1)) ** 4) * (1 + (fr / hi) ** 4)), n))
    rub = band(20, 160, 0) * 2.4       # worn teeth: the mesh never repeats exactly, so its notes are fuzzy
    whine = sum(a * np.sin(TEETH * k * ph + slow(.7, 5) + rub * k ** .5 + (.35 / k) * np.sin(ph) * k) * (1 + slow(.25, 6)) for k, a in ((1, .8), (2, .8), (3, .55), (4, .3), (5, .22), (7, .12)))
    iron = sum(a * np.sin(k * ph + g.uniform(0, 6)) for k, a in ((1, .15), (2, .4), (3, .5), (4, .55), (5, .35), (6, .2), (7, .2))); chop = np.clip(.5 + .5 * np.sin(ph), 0, 1) ** 2
    air = band(260, 1300, .3) * (.45 + .75 * chop); teeth = np.zeros(n); b = np.nonzero(np.diff(np.floor(ph / (2 * np.pi))) > 0)[0]
    for i in b:
        q = clack(g, j(g, 700, .05), .018, .03, .5, .5, 3) * g.uniform(.6, 1); m = np.arange(i, i + len(q)); keep = m < n; m = m % n if ring else m[keep]; np.add.at(teeth, m, q[:len(m)])
    w = v ** 1.2; x = (whine * .26 * v ** .9 + iron * .26 * w + air * .42 * w * v + teeth * .22 * v ** .5); return hp(np.concatenate([x, x]), 70)[n:] if ring else hp(x, 70)     # a loop has no beginning, not even for a filter
@make("minigun_spin")
def minigun_spin(g, k):
    x = motor(g, np.ones(N(1.2)), True) * .7; n = len(x); x = tube(np.tile(x, 3), 1.3)[n:2 * n]; i = np.argmin(np.abs(x) + 9 * np.abs(x - np.roll(x, 1))); return np.roll(x, -i)      # cut where it is quiet
@make("minigun_spinup")
def minigun_spinup(g, k):
    d = .44; v = 1 - np.exp(-T(d) / .13); v = np.minimum(1, v / v[-1] * 1.0); x = motor(g, v) * np.interp(T(d), [0, .02, d], [.3, .55, 1])
    return fade(tube(x + mix(d, (0, clack(g, 420, .06, .12, .8, .7), .42), (.002, cork(g, mallet(2), 150, 120, .02, .1, .2), .35), (.018, clack(g, 980, .03, .06), .15)), 1.3), .001, .05)
@make("minigun_spindown")
def minigun_spindown(g, k):
    d = .86; t = T(d); v = np.maximum(.10, np.exp(-t / .36) * (1 - .25 * (t / d) ** 2)); x = motor(g, v) * np.interp(t, [0, .5, d], [1, .9, .3])
    return fade(tube(x + mix(d, (0, clack(g, 620, .05, .1, .7), .25), (.70, clack(g, 380, .07, .14, .7, .8), .20), (.735, clack(g, 760, .04, .1, .5), .1)), 1.3), .002, .08)

# ================================================================ machines
def steam(g, d, a, f=1500, wet_=.3):
    """A valve lets go: choked flow with a throat note, never quite steady."""
    x = white(d, g); th = svf(x, f * np.exp(.12 * wander(d, 5, g)), 2.0, "band"); hi = bp(white(d, g), 6800, 14000, 1); lo = bp(pink(d, g), 260, 900, 1); return (unit(th) * .6 + unit(hi) * .28 + unit(lo) * .5) * np.exp(wet_ * (wander(d, 24, g) + wander(d, 90, g))) * a
@make("overheat")
def overheat(g, k):
    """The cannon gives up: breaker drops, coil dies, steam, then the hot tin ticks as it shrinks."""
    d = 1.4; t = T(d); down = coil(g, .6, 90 + 420 * np.exp(-T(.6) / .16), .7, (1, 2, 3, 4), .4); a = np.interp(t, [0, .03, .09, .35, .8, d], [0, .25, 1, .55, .2, 0])
    ticks = [(s, clack(g, j(g, f, .02), .07, .12, .2, .25, 1), v) for s, f, v in zip(np.cumsum(g.uniform(.05, .17, 9)) + .32, (1175, 1397, 1175, 1568, 1319, 1175, 1397, 1047, 1175), np.linspace(.22, .09, 9))]
    x = mix(d, (0, clack(g, 310, .1, .2, .9, .9), .9), (.0, cork(g, mallet(2), 210, 150, .02, .1, .2), .6), (.024, clack(g, 690, .05, .1, .8), .35), (0, spark(g, .03, .6, 5), .5), (.004, sparks(g, .3, 160, lambda t: np.exp(-t / .09), .3), .3), (.003, down * perc(.6, .004, .6), .38), (.02, steam(g, d - .02, a[N(.02):]), .62), *ticks)
    return fade(eq(tube(field(g, x, d, .2, [(.05, .1, 1500)], .08, .4), 1.4), "peak", 3900, -5, .7), .0005, .12)
@make("flare")
def flare(g, k):
    """A flare: the cap is struck, it pops and catches, then burns with a fat uneven hiss and spits."""
    d = 1.6; t = T(d); b = blast(2.0, d); p = flicker(g, d, 16, .2); a = np.interp(t, [0, .02, .10, .22, .9, d], [0, .25, .85, 1, .6, 0])
    burn = (svf(pink(d, g), 700 + 700 * p, 1.6, "band") * 1.6 + bp(white(d, g), 1100, 2300, 1) * .6 + bp(white(d, g), 2400, 4100, 1) * .16 + bp(white(d, g), 7000, 14000, 1) * .20) * (.4 + .6 * p) * np.exp(.4 * wander(d, 150, g))
    spit = modal(dust(d, 34, g), [560, 980, 1710, 7300], [.014, .01, .008, .004], [1, 1, .8, .3], d); x = mix(d, (0, b, .9), (.0003, gas(g, .3, 5000, 600, .01, .018, 2.4), .6), (.0004, cork(g, b[:N(.015)], 250, 380, .014, .1, .3), .7), (.012, slide(g, .05, 1500), .15), (.01, unit(burn * a) , .62), (.05, unit(spit) * a[:len(spit)], .35))
    return fade(eq(tube(field(g, x, d, .2, [(.045, .12, 1600), (.12, .07, 1000)], .1, .5), 1.7), "peak", 4400, -4, .7), .0004, .2)

def siren(g, f, d, ports=(10, 12), breath=1.0):
    """A real siren: two rotors chop air, 10 and 12 windows, so they sing a minor third (D and F) and climb together. f: curve of the lower note."""
    n = N(d); f = pad(f, n); o = np.zeros(n); up = np.clip(f / 293.7, 0, 1.2)
    for q in ports:
        ph = 2 * np.pi * np.cumsum(f * q / ports[0] * (1 + .0025 * wander(d, 7, g))) / R; w = .5 + .5 * np.tanh(4.0 * np.sin(ph) + .5 + .25 * np.sin(ph / q)); o += (w - .5) * (1 + .35 * lp(g.standard_normal(n), 2500)) + .35 * w * bp(g.standard_normal(n), 500, 2400, 1) * breath
    h = .55 * lp(o, 900, 1) + .9 * bp(o, 420, 950, 1) + .5 * bp(o, 1200, 2100, 1); return hp(h, 90) * up ** 1.3
@make("overdrive_on")
def overdrive_on(g, k):
    """The horn tower is let off its chain: switch, rotors wind up to D and F, a boiler plate jumps, brass and siren stand on the chord. The top comes at .95 s."""
    from instruments.winds import trombone, tuba
    d = 2.75; t = T(d); top = .95; f = np.where(t < top, 293.66 * (1 - np.exp(-t / .38)) / (1 - np.exp(-top / .38)), 293.66 * (1 + .012 * np.sin(2 * np.pi * 5.2 * (t - top)) * np.clip((t - top) / .3, 0, 1))); f = np.where(t > 2.0, f * 2 ** (-(t - 2.0) * 1.1), f); f = np.maximum(f, 25)
    s = siren(g, f, d) * np.interp(t, [0, .1, .9, 1.0, 1.9, d], [.15, .35, .8, 1, .55, 0]); b = blast(5.0, .5); h = b[:N(.03)]
    x = mix(d, (0, clack(g, 260, .12, .25, .9, 1.0), .5), (.0, cork(g, mallet(3), 130, 95, .03, .15, .3), .5), (.03, clack(g, 640, .06, .1), .2), (0, unit(s), .55), (.1, coil(g, .88, curve([(0, 48), (.88, 146.8)]), None, (1, 2, 3, 4), .4) * np.linspace(.1, 1, N(.88)) ** 1.5, .2),
        (top, b, .9), (top, gas(g, .9, 4500, 260, .03, .06, 2.0, .7, 60), .55), (top, pipe(g, h, 73.4, .8, 1.2, 7, False), .55), (top, modal(mallet(1.2, .4, g), 293.7 * np.array([1, 1.19, 1.5, 2.0, 2.76, 3.4]), [.9, .7, .6, .5, .4, .3], [1, .5, .6, .5, .3, .2], 1.4), .16), (top + .25, steam(g, 1.3, perc(1.3, .06, 1.6)), .16))
    x = x + mix(d, *[(top - .02, mono(fn(m, 1.05, .95, g, "!")), a) for fn, m, a in ((tuba, 38, .30), (trombone, 50, .28), (trombone, 57, .22), (trombone, 62, .22), (trombone, 65, .18))])
    x = mono(inroom(x, "hall", .10, False)); return fade(eq(tube(x * .8, 1.9), "peak", 3800, -3, .7), .001, .35)
@make("overdrive_off")
def overdrive_off(g, k):
    """The switch falls, the rotors run down through two octaves, the horn lets its last steam go."""
    d = 1.25; t = T(d); f = 293.66 * np.exp(-t / .62); s = siren(g, f, d) / np.maximum(.25, (f / 293.7) ** .7) * np.interp(t, [0, .02, .8, d], [.6, 1, .45, 0])
    x = mix(d, (0, clack(g, 300, .1, .2, .9, .9), .55), (0, cork(g, mallet(3), 170, 110, .03, .12, .3), .55), (.026, clack(g, 720, .05, .1), .2), (0, unit(s), .6), (.55, steam(g, .7, perc(.7, .05, .7)), .16), (.93, clack(g, 230, .1, .2, .7, 1.2), .3), (.93, cork(g, mallet(3), 120, 90, .03, .12, .25), .3))
    return fade(eq(tube(mono(inroom(x, "club", .10, False)), 1.5), "peak", 3800, -3, .7), .0006, .2)

# ================================================================ ears
HEFT = {"pistol": .30, "revolvers": .42, "magnum": .80, "autopistol": .28, "pump": .85, "doublebarrel": 1.0, "autoflak": .80, "scrapsmg": .24, "vector": .22, "plasmasmgs": .28, "carbine": .40, "marksman": .62, "sniper": 1.0, "pulsedmr": .55, "grenadelauncher": .80, "minigun": .50, "rocketpod": 1.0, "arccannon": .60, "railgun": 1.0}
RATE = {"pistol": 4.5, "revolvers": 3.2, "magnum": 2.1, "autopistol": 10, "pump": 1.5, "doublebarrel": 2.4, "autoflak": 3.2, "scrapsmg": 11, "vector": 16, "plasmasmgs": 18, "carbine": 8.5, "marksman": 3, "sniper": 1.1, "pulsedmr": 5.2, "grenadelauncher": 1.8, "minigun": 18, "rocketpod": 2.2, "arccannon": 6, "railgun": 1.45}
def _bank(name):
    import glob, re; return [wavfile.read(p)[1] / 32768. for p in sorted(glob.glob(os.path.join(OUT, "sfx", name + "*.wav"))) if re.fullmatch(name + r"(_\d+)?\.wav", os.path.basename(p))]
def burst(gun, n=10, seed=5, layers=True, frame=60.0, rate=None):
    """n shots as the game plays them: random takes, pitch, 60 frames a second, crack, thump and sub by weight, a voice limit, the Guns bus."""
    g = rng(seed); h = HEFT[gun]; r = rate or RATE[gun]; le = lambda a, b, k: a + (b - a) * k; o = np.zeros(N(n / r + 1.6)); last = {}; starts = []
    def play(name, at, db, p, jit):
        b = _bank(name); v = g.integers(len(b)); v = (v + 1) % len(b) if len(b) > 1 and v == last.get(name) else v; last[name] = v; x = b[v]; p *= 1 + g.uniform(-jit, jit); m = int(len(x) / p); x = np.interp(np.arange(m) * p, np.arange(len(x)), x); i = N(at); o[i:i + m] += (x * amp(db))[:len(o) - i]
    t = 0.0; cool = 0.0
    for i in range(n):
        at = np.ceil((.05 + i / r) * frame) / frame; starts.append(at); play("fire_" + gun, at, 0, g.uniform(.97, 1.05), .02)
        if not layers: continue
        play("gun_crack", at, le(-15, -6, h), le(1.18, .9, h), .03)
        if h >= .3: play("gun_thump", at, le(-13, 0, h), le(1.3, .82, h), .03)
        if h >= .8: play("gun_sub", at, le(-14, -5, (h - .8) * 5), le(1.15, .95, (h - .8) * 5), .02)
    if gun == "minigun": s = np.tile(_bank("minigun_spin")[0], 4)[:len(o)]; o[:len(s)] += s * np.interp(np.arange(len(s)) / R, [0, .05, n / r + .3, n / r + .5], [0, 1, 1, 0])
    return limit(comp(o, -12, 2.0, .004, .09, 4.0), -3.0, .002, .06), np.array(starts)
def burst_facts(x, starts):
    """dip: how far the level falls between shots (mush below 6 dB). alike: how much one shot resembles the next (a buzz saw near 1). whine: how far
    the strongest lines at multiples of the rate stand above the rest between 150 Hz and 2 kHz."""
    e = np.sqrt(np.convolve(x ** 2, np.ones(192) / 192, "same")) + 1e-6; dips = []; w = []; gap = np.diff(starts).min()
    for a, b in zip(starts[:-1], starts[1:]):
        s = e[N(a):N(b)]; pk = s[:N(min(.02, gap / 2))].max(); dips.append(20 * np.log10(pk / np.sort(s)[max(1, len(s) // 10)])); w.append(x[N(a):N(a) + N(min(gap, .09))])
    c = []
    for a, b in zip(w[:-1], w[1:]): k = np.correlate(a, b[96:-96], "valid"); c.append(np.abs(k).max() / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-12))
    return dict(dip=round(float(np.median(dips)), 1), alike=round(float(np.median(c)), 2))
def bursts(want=""):
    import listen; items = []
    for gun in RATE:
        if want not in gun or not _bank("fire_" + gun): continue
        x, s = burst(gun); q = listen.facts(x); f = burst_facts(x, s); print("%-16s %4.1f/s  dip %5.1f dB  alike %.2f  lufs %5.1f crest %4.1f  sub %4.1f low %4.1f mid %4.1f pres %4.1f air %4.1f" % (gun, RATE[gun], f["dip"], f["alike"], q["lufs"], q["crest"], q["sub"], q["low"], q["mid"], q["pres"], q["air"])); items.append((gun + " %.1f/s" % RATE[gun], x[:N(s[-1] + .4)]))
    for i in range(0, len(items), 10): print(listen.sheet("guns_burst_%d" % (i // 10), items[i:i + 10], 4))
def blind(want="fire_"):
    """Could one tell the guns apart with closed eyes? Each take is compared with the mean of every gun (24 bands, 12 moments, levels in dB, its own
    take left out) and must land at home. Prints wrong guesses and each gun's nearest neighbour: margin 1 means twins, above 1.5 is safe."""
    def face(x):
        x = pad(x, N(.36)); x = x / np.sqrt((x ** 2).sum()); fr = np.geomspace(70, 15000, 25); ts = np.array([0, .004, .009, .016, .026, .04, .06, .085, .12, .165, .22, .28, .36]); c = np.cumsum(np.stack([bp(x, a, b, 2) ** 2 for a, b in zip(fr[:-1], fr[1:])]), 1)
        return np.maximum(10 * np.log10((c[:, np.minimum((ts[1:] * R).astype(int), c.shape[1] - 1)] - c[:, (ts[:-1] * R).astype(int)]) / np.diff(ts) + 1e-3), -22).ravel()
    F = {n: np.array([face(x) for x in _bank("fire_" + n)]) for n in RATE}; bad = 0; tot = 0
    for n, f in F.items():
        m = []
        for i, x in enumerate(f):
            D = {q: np.linalg.norm(x - (np.delete(v, i, 0) if q == n else v).mean(0)) for q, v in F.items()}; home = D.pop(n); o = min(D, key=D.get); m.append((D[o] / home, o)); bad += D[o] < home; tot += 1
        print("%-16s nearest %-16s margin %.2f" % (n, min(m)[1], min(m)[0]))
    print("%d of %d takes mistaken for another gun" % (bad, tot))
def main(want=""):
    for name, (fn, n, trim) in GUNS.items():
        if want not in name: continue
        n = max(n or 1, TARGETS[name]["n"])
        for k, y in enumerate(takes(name, fn, n, trim=trim)):      # a limiter looks at samples, the ear at what is between them: keep that under -1 dBFS too
            over = truepeak(y) + 1.15; t = trim
            while over > 0 and t > trim - 1.2:
                t -= over + .05; y = save(name if n == 1 else "%s_%d" % (name, k + 1), y, t); over = truepeak(y) + 1.15
        print(name, flush=True)
if __name__ == "__main__":
    a = [v for v in sys.argv[1:] if not v.startswith("--")]; a = a[0] if a else ""
    blind() if "--blind" in sys.argv else bursts(a) if "--burst" in sys.argv else main(a)
