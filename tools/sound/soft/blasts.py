"""The soft pass (see ../SOFT.md): blasts, turrets, walls, building, travel. python tools/sound/soft/blasts.py [filter ...]
Made anew from three things only: a felt blow (sines that die), a round falling body, and a breath (noise with the top taken off).
A few long, musical ones are the old recordings, calmed. Output: build/sound/soft/sfx, same names, takes, lengths and channels as assets/audio/sfx."""
import glob, os, re, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from desk import *
from builtins import zip as pairs   # one of the sounds is called zip
OLD = os.path.join(ROOT, "assets", "audio", "sfx"); NEW = os.path.join(ROOT, "build", "sound", "soft", "sfx"); TAU = 2 * np.pi

# ---------------------------------------------------------------- the kit
def u(x): return x / (np.abs(x).max() + 1e-12)
def near(g, c=.03): return 1 + g.uniform(-c, c)
def rise(n, a): """A round start: a seconds of sine squared."""; k = np.ones(n); i = min(n, max(2, int(a * R))); k[:i] = np.sin(np.linspace(0, np.pi / 2, i)) ** 2; return k
def die(d, a, t60): """Round start, then an even decay."""; t = T(d); return rise(len(t), a) * 10 ** (-3 * np.maximum(0, t - a) / t60)
def glide(pts, d): """Pitch, straight lines in octaves."""; return np.exp(curve([(t, np.log(f)) for t, f in pts], d))
def env(pts, d): """Loudness in dB, but rounded so there is no corner in it."""; e = amp(curve(pts, d)); n = 2 * int(.004 * R) + 1; w = np.hanning(n); return np.convolve(np.pad(e, n // 2, "edge"), w / w.sum(), "valid")
def sing(f, harm=(1,), ph=0.0): p = TAU * np.cumsum(f) / R + ph; return sum(a * np.sin(k * p) for k, a in enumerate(harm, 1))
def body(d, f0, f1, tau, t60, a=.004, harm=(1, .22, .06)): """A blow with a pillow round it: a tone that falls."""; return sing(f1 + (f0 - f1) * np.exp(-T(d) / tau), harm) * die(d, a, t60)
def felt(d, f, ratios, t60s, gains, a=.003, g=None):
    """Something struck with a felt mallet. The higher a mode, the slower and the shorter it speaks."""
    y = np.zeros(int(round(d * R)))
    for i, (r, t, w) in enumerate(pairs(ratios, t60s, gains)): r = r * (1 if g is None or i == 0 else near(g, .012)); y += w * np.sin(TAU * f * r * T(d)) * die(d, a, t)
    return y if g is None else y + .16 * kiss(d, g, a)
def wood(d, f, t=.09, a=.003, g=None): return felt(d, f, (1, 2.41, 4.1), (t, t * .5, t * .3), (1, .22, .05), a, g)
def bar(d, f, t=.4, a=.004, g=None): """Marimba, kalimba."""; return felt(d, f, (1, 2, 3.98), (t, t * .4, t * .2), (1, .14, .07), a, g)
def glass(d, f, t=.35, a=.005): """Two sines that beat slowly."""; return felt(d, f, (1, 1.0035, 2.32), (t, t, t * .3), (.55, .45, .06), a)
def breath(d, g, f, q=.6, mode="band"): """Air. The top is always gone."""; x = svf(pink(d + .02, g), np.r_[np.full(960, np.ravel(f)[0]), np.broadcast_to(f, (int(round(d * R)),))], q, mode)[960:]; return x / .33
def kiss(d, g, a=.0025, f=1900, t60=.03): """The moment two things touch, so it stays clear and not only dull. Always quiet."""; return breath(d, g, f * near(g, .1), .7) * die(d, a, t60)
def whoomp(g, d, f, tau, t60, air, air_tau, air60, a=.010, mix=.55, roll=.25):
    """The one shape of every blast: a round body that sinks a little, wrapped in air that closes like a door."""
    v = near(g, .045); w = near(g, .12); hi, lo = air; t = T(d); b = body(d, f[0] * v, f[1] * v, tau, t60, a, (1, .30, .10))
    n = hp(breath(d, g, lo + (hi * w - lo) * np.exp(-t / air_tau), .55, "low"), 95) * die(d, a * 1.15, air60 * near(g, .1)) * (1 + roll * wander(d, 7, g) * np.minimum(1, t / .12))
    return (b + mix * 2.6 * n + .8 * mix * kiss(d, g, a * .7, 1700, .07)) * (1 + .6 * np.exp(-t / .02))   # the loudest moment is the first one
def ring(n, g, lo, hi, tilt=.5): """Noise on a circle of n samples: it has no beginning, so a loop of it has no seam."""; f = np.fft.rfftfreq(n, 1 / R); k = np.where(f > 0, np.maximum(f, 1e-9) ** -tilt, 0) / np.sqrt((1 + (lo / np.maximum(f, 1e-3)) ** 6) * (1 + (f / hi) ** 6)); x = np.fft.irfft(k * np.exp(1j * g.uniform(0, TAU, len(f))), n); return x / x.std() * .33
def sway(n, g, lo, hi, dep): return np.clip(1 + dep * ring(n, g, lo, hi, 0) / .33 * .6, .2, 2)
def on_ring(n, *parts):
    y = np.zeros(n)
    for at, x, a in parts: np.add.at(y, (int(at * R) + np.arange(len(x))) % n, x * a)
    return y
def lap(fn, x): """A loop goes round three times and the middle lap is kept."""; return fn(np.concatenate([x, x, x]))[len(x):2 * len(x)]
def calm(x, amount=.6, fast=.004, slow=.12):
    """Presses the edges back into the sound: where the quick loudness stands above the slow one, it is turned down."""
    e = np.abs(mono(x)); q = lambda t: _smooth(e, t); a, b = q(fast), q(slow); return x * np.minimum(1, ((b + 1e-4) / (a + 1e-4))) ** amount
def _smooth(e, t): from scipy.ndimage import gaussian_filter1d; return gaussian_filter1d(e, t * R)
def share(x, a, b): p = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / R); return p[(f >= a) & (f < b)].sum() / p.sum()
def old(stem): r, x = wavfile.read(os.path.join(OLD, stem + ".wav")); assert r == R; return x / 32768.

def finish(x, n, loud_, a, sub, pres, end, loop):
    """The desk: too much below 80 Hz or above 2 kHz is leaned out with wide shelves, the start and the end are rounded, the level is set."""
    def lean(y):
        y = hp(y, 45, 2)
        for _ in range(24):
            lo, hi, top = share(y, 0, 80) > sub, share(y, 2000, 6000) > pres, share(y, 6000, 24000) > .012
            if not (lo or hi or top): break
            y = eq(y, "low", 95, -1.5, .7) if lo else y; y = eq(y, "high", 1900, -1.5, .6) if hi else y; y = eq(y, "high", 5500, -2.5, .6) if top else y
        return y
    x = lap(lean, x) if loop else fade(pad(lean(x), n), a, end); return x * amp(loud_ - short_loud(x))

# ---------------------------------------------------------------- turrets: thirty of them all night long
def turret_bullet(g, k):   # "pok", a cork, far away
    d = .085; v = 1 + .035 * ((k * 3) % 8 - 3.5) / 2; return body(d, 430 * v, 265 * v, .011, .080, .003, (1, .16)) + .22 * breath(d, g, 900 * near(g, .15)) * die(d, .003, .03) + .22 * kiss(d, g)
def turret_heavy(g, k):   # "bomp", a big drum under a blanket
    d = .36; v = 1 + .04 * (k - 1.5); return .22 * kiss(d, g, .004) + body(d, 250 * v, 128 * v, .035, .20, .005, (1, .34, .12)) + .5 * breath(d, g, glide([(0, 800), (.1, 300), (d, 250)], d)) * die(d, .006, .13)
def turret_shell(g, k):   # "foomp", a cork from a drainpipe
    d = .42; v = 1 + .035 * (k - 1.5); return .2 * kiss(d, g, .004) + sing(glide([(0, 240 * v), (.05, 185 * v), (d, 155 * v)], d), (1, .05, .30)) * die(d, .007, .23) + .8 * breath(d, g, glide([(0, 750 * v), (.09, 380), (d, 300)], d), .9) * die(d, .008, .18)
def turret_arc(g, k):   # "p-tk-tk", three crumbs of a spark
    d = .24; v = near(g, .05); x = .55 * body(d, 370 * v, 230 * v, .02, .08, .003, (1, .2)); at = 0.0
    for i in range(4): L = .05; x += pad(layer((at, (sing(glide([(0, 620 * v * near(g, .15)), (L, 880 * v)], L), (1, .25)) * .6 + .8 * breath(L, g, 1150, 1.2)) * die(L, .0025, .035), .8 * .72 ** i)), len(x)); at += g.uniform(.017, .029)
    return x
def turret_rail(g, k):   # "tunng", a ruler on the edge of a school desk
    d = .46; v = 1 + .045 * (k - 1.5); f = hz(62) * v * (1 + .025 * np.sin(TAU * 13 * T(d)) * np.exp(-T(d) / .12)); return sing(f, (1, .22, .10)) * die(d, .003, .27) + .4 * sing(f * 1.498, (1, .1)) * die(d, .005, .17) + .55 * body(d, 230 * v, 130 * v, .02, .12, .004) + .2 * kiss(d, g)
def turret_frost(g, k):   # "pff-ting", a cold breath and two drops of glass
    d = .54; a, b = ((81, 74), (77, 72), (74, 79), (79, 74))[k % 4]; return .8 * breath(d, g, glide([(0, 1050), (.12, 520), (d, 420)], d), .7) * die(d, .006, .17) + .30 * body(d, 280, 190, .03, .10) + .30 * glass(d, hz(a), .26) + .24 * pad(layer((.07, glass(d - .07, hz(b), .26))), int(d * R))
def turret_flame(g, k):   # "fwuff", gas lighting in a stove
    d = .5; return breath(d, g, glide([(0, 420), (.03, 700 * near(g, .1)), (.2, 380), (d, 240)], d), .55) * die(d, .016, .30) * (1 + .2 * wander(d, 14, g)) + .25 * body(d, 190, 135, .05, .16, .014)
def turret_laser(g, k):   # "vwomm", a finger round the rim of a jar
    d = .46; t = T(d); v = 1 + .004 * (k - 1.5); f = hz(50) * v * (1 + .3 * np.exp(-t / .018)); return (sing(f, (1, .30, .14, .05)) + .55 * sing(f * 1.5, (1, .15), k) + .30 * sing(f * 2.004, (1,), 2 * k)) * die(d, .014, .55) + .10 * breath(d, g, 900) * die(d, .012, .25)
def turret_flame_loop(g, k):   # "hhhooo", the pilot light
    n = 3 * R; return ring(n, g, 130, 480, .5) * sway(n, g, .6, 3, .16) + .45 * ring(n, g, 350, 1100, .7) * sway(n, g, 2, 7, .28)
def turret_laser_loop(g, k):   # "mmmm", glass that hums a fifth. Every tone fits the two seconds exactly
    n = 2 * R; t = np.arange(n) / R; return sum(a * np.sin(TAU * f * t + i) for i, (f, a) in enumerate(((147, 1), (220.5, .6), (294, .42), (294.5, .25), (441, .16), (588, .06)))) * sway(n, g, .5, 2, .07) + .30 * ring(n, g, 350, 1000, .6)

# ---------------------------------------------------------------- explosions: one door, seven rooms
def explosion_small(g, k): return whoomp(g, .52, (225, 118), .035, .30, (1050, 280), .07, .34, .006, .55)
def explosion_medium(g, k): return whoomp(g, 1.05, (205, 98), .055, .60, (1000, 240), .13, .75, .009, .60, .35)
def explosion_big(g, k):   # the door is a barn door, and the yard answers once
    d = 1.75; return whoomp(g, d, (180, 84), .085, .85, (900, 200), .16, .95, .013, .62, .4) + .26 * pad(layer((.20 + g.uniform(0, .05), whoomp(g, 1.45, (120, 92), .1, .8, (420, 180), .2, 1.0, .06, .9, .5))), int(d * R))
def explosion_acid(g, k):   # "fwoop-blub-blub"
    d = .85; x = whoomp(g, d, (235, 125), .035, .24, (900, 300), .05, .22, .007, .5); at = .07
    for i in range(6): L = g.uniform(.05, .085); f = g.uniform(250, 520); x += pad(layer((at, sing(glide([(0, f), (L, f * g.uniform(1.5, 1.9))], L), (1, .08)) * np.sin(np.linspace(0, np.pi, int(round(L * R)))) ** 1.5, .42 * .80 ** i)), len(x)); at += g.uniform(.045, .075)
    return x + .10 * breath(d, g, 1500, .7) * env([(0, -30), (.10, -4), (.2, -2), (d, -34)], d)
def explosion_frost(g, k):   # "foof ... ti-ling": a snowball, then a few drops of ice
    d = .72; x = whoomp(g, d, (240, 128), .032, .24, (1300, 380), .07, .26, .006, .65)
    for i, m in enumerate(((86, 81, 77, 74), (81, 84, 77, 72), (89, 81, 74, 77))[k % 3]): at = .035 + .075 * i + g.uniform(0, .015); x += pad(layer((at, glass(.6, hz(m), .36), .20 * .9 ** i)), len(x))
    return x
def explosion_emp(g, k):   # "vwowm ... wom": the light goes out, and swings twice while it does
    d = .95; t = T(d); f = 92 + 190 * near(g, .05) * np.exp(-t / .16); w = 1 + .28 * np.cos(TAU * np.cumsum(9 * np.exp(-t / .4)) / R); return whoomp(g, d, (220, 110), .035, .26, (800, 260), .05, .20, .007, .5) * .7 + 1.1 * (sing(f, (1, .35, .16, .06)) + .4 * sing(f * 1.503, (1, .2))) * die(d, .010, .75) * w
def explosion_holy(g, k):   # "bommm" and a warm open fifth stands up out of it
    d = 1.5; t = T(d); x = whoomp(g, d, (215, 110), .04, .42, (800, 260), .08, .36, .010, .45); s = env([(0, -30), (.10, -6), (.30, 0), (.7, -7), (d, -34)], d)
    for i, (m, a) in enumerate(((50, .5), (57, .5), (62, .55), (69, .32), (74, .2))): x += .42 * a * s * (sing(np.full(len(t), hz(m) * .9985), (1, .2, .05), i) + sing(hz(m) * (1.0015 + .002 * np.sin(TAU * 5 * t)), (1, .2, .05), 2 * i))
    for i, m in enumerate(((81, 86, 89), (86, 81, 93))[k % 2]): x += pad(layer((.10 + .10 * i, glass(1.1, hz(m), .6), .13)), len(x))
    return x
def thunder(g, k):   # somebody moves a sofa, two valleys away
    d = 4.0; x = np.zeros(int(d * R)); first = 1.0 if k == 0 else .7
    for at, a, L in ((.0, first, 1.6), (.55 + g.uniform(-.08, .08), .85, 1.6), (1.15 + g.uniform(-.1, .1), .6, 1.7), (1.9 + g.uniform(-.1, .1), .36, 1.9)): x += pad(layer((at, hp(breath(L, g, glide([(0, 620 * a + 150), (.3, 300), (L, 190)], L), .6, "low"), 80) * die(L, .045 if at == 0 else .14, 1.5) * (1 + .45 * wander(L, 6, g)), a), (at, body(L, 135, 96, .2, .9, .05), .20 * a)), len(x))
    return x
def artillery_whistle(g, k):   # "pheeeooo", blown across a bottle, falling
    d = 2.3; p = (1, .94)[k % 2]; f = glide([(0, 1080 * p), (.35, 1060 * p), (1.0, 830 * p), (1.6, 560 * p), (d, 300 * p)], d) * (1 + .006 * np.sin(TAU * 5.5 * T(d)) + .003 * wander(d, 5, g)); e = env([(0, -34), (.3, -14), (1.1, -6), (1.9, 0), (2.12, -2), (d, -34)], d); return sing(f, (1, .10, .02)) * e * (1 + .10 * wander(d, 9, g)) + .45 * breath(d, g, f, 4) * e + .15 * breath(d, g, 420) * e
def dread_shot(g, k):   # "dwomm", an iron pot, far below
    d = .6; v = 1 + .035 * (k - 1.5); return .3 * kiss(d, g, .005) + body(d, 275 * v, 118 * v, .05, .32, .007, (1, .35, .14)) + .30 * felt(d, 185 * v, (1, 1.19, 2.09), (.45, .4, .2), (1, .7, .2), .008, g) + .45 * breath(d, g, glide([(0, 700), (.15, 300), (d, 250)], d)) * die(d, .008, .22)
def dread_hit(g, k):   # "whoommm", deeper than ours, and it groans a little
    d = 1.0; v = 1 + .03 * (k - 1.5); return whoomp(g, d, (195 * v, 90 * v), .07, .50, (850, 220), .10, .50, .010, .60, .4) + .28 * sing(glide([(0, 175 * v), (.14, 150 * v), (.3, 165 * v), (d, 105 * v)], d), (1, .4, .2, .08)) * env([(0, -20), (.05, -2), (.25, -3), (d, -40)], d)
def dread_charge(g, k):   # "mmmmoooOOO-tk", a jar fills up; full at .98 s
    d = 1.12; v = 1 + .02 * (k - 1); e = env([(0, -26), (.1, -15), (.6, -7), (.96, 0), (1.01, -14), (d, -40)], d); f = hz(45) * v * 2 ** curve([(0, 0), (.3, .12), (.98, 1.5), (d, 1.5)], d); return (sing(f, (1, .4, .18, .06)) + .5 * sing(f * 1.503, (1, .2), 1)) * e + .45 * breath(d, g, f * 3, 1.5) * e + pad(layer((.98, wood(.14, 262 * v, .10, .004, g), .5)), int(d * R))
def flare(g, k):   # "pop-fssshhh", a match, not a rocket
    d = 1.5; return .8 * body(d, 300, 170, .025, .11, .004) + .75 * breath(d, g, glide([(0, 520), (.3, 900), (d, 1250)], d), .8) * env([(0, -24), (.05, -7), (.2, -2), (.7, -9), (d, -40)], d) * (1 + .25 * wander(d, 12, g)) + .05 * sing(glide([(0, 440), (1.2, 880), (d, 880)], d)) * env([(0, -30), (.3, 0), (d, -36)], d)

# ---------------------------------------------------------------- small things on the ground
def grenade_bounce(g, k): v = (1, .93, 1.08, .97)[k % 4]; return felt(.12, 415 * v, (1, 1.73, 2.9), (.085, .05, .03), (1, .3, .08), .0025, g) + .45 * body(.12, 250 * v, 150 * v, .015, .06, .003)   # "tonk"
def mine_arm(g, k):   # "tk, doo-dee-deep"
    d = .6; n = lambda m, L: sing(np.full(int(L * R), hz(m)), (1, .10)) * die(L, .006, L * .95); return pad(layer((0, wood(.1, 300, .07, .003, g), .8), (.13, n(69, .14), .5), (.24, n(74, .14), .5), (.35, n(81, .24), .45), (.35, n(74, .24), .25)), int(d * R))
def sapper_fuse(g, k):   # "sssfsss", a cord that burns; now and then it spits
    n = 3 * R; x = ring(n, g, 650, 1500, .6) * sway(n, g, 5, 14, .35) + .30 * ring(n, g, 220, 520, .5) * sway(n, g, 4, 10, .3); ev = [(g.uniform(0, 3), breath(.03, g, g.uniform(700, 1500), 1.0) * die(.03, .003, .025), g.uniform(.2, .9)) for _ in range(42)]; return x + on_ring(n, *ev) * .9
def grinder_loop(g, k):   # "brrm-tok-rrm-tok", a wooden mill that turns
    n = int(3.2 * R); ev = [((i + g.uniform(-.28, .28)) * 3.2 / 19 + 3.2, wood(.16, g.uniform(170, 300), g.uniform(.07, .11), .004, g), g.uniform(.35, .8)) for i in range(19)]; return ring(n, g, 130, 420, .4) * sway(n, g, 1, 5, .3) + .4 * ring(n, g, 350, 950, .6) * sway(n, g, 4, 11, .4) + .62 * on_ring(n, *ev)

# ---------------------------------------------------------------- the glass dome
def shield_hit(g, k):   # "dwing", a fingertip on a big bowl
    d = .42; m = (74, 77, 69, 72)[k % 4]; return glass(d, hz(m), .22, .003) + .45 * body(d, hz(m) * .62, hz(m - 12), .012, .16, .003) + .10 * glass(d, hz(m + 12), .16, .004)
def shield_break(g, k):   # "foomp ... ting-ting-ting ... wmmm"
    d = 1.35; x = .8 * whoomp(g, d, (235, 115), .04, .30, (1200, 300), .07, .30, .007, .6) + .42 * sing(glide([(0, 440), (.1, 415), (.8, 130), (d, 110)], d), (1, .3, .1)) * die(d, .012, 1.0)
    for i, m in enumerate((86, 81, 84, 77, 79, 74, 72, 69)): x += pad(layer((.02 + .72 * (i / 8) ** 1.2 + g.uniform(0, .015), glass(.6, hz(m), .42), .26 * .92 ** i)), len(x))
    return x
def shield_up(g, k):   # "vwoooop-ting", closes at .61 s
    d = 1.55; n = .62; f = glide([(0, hz(50)), (.12, hz(51)), (n, hz(69)), (d, hz(69))], d); e = env([(0, -28), (.1, -12), (.58, -3), (.66, -22), (d, -60)], d); x = (sing(f, (1, .35, .12)) + .4 * breath(d, g, f * 3, 1.5)) * e + pad(layer((.605, body(.5, 220, 130, .03, .22, .006), .55)), int(d * R))
    for i, m in enumerate((62, 69, 74, 81)): x += pad(layer((.605 + .022 * i, glass(.9, hz(m), .85, .008), .40 * .8 ** i)), len(x))
    return x

# ---------------------------------------------------------------- walls, gate, hammer
def wall_hit(g, k):   # "dok", a fist in a mitten on planks
    d = .31; v = 1 + .05 * ((k * 2) % 5 - 2); return felt(d, 168 * v, (1, 1.62, 2.45, 3.7), (.15, .10, .06, .03), (1, .5, .22, .05), .004, g) + .30 * breath(d, g, 500) * die(d, .004, .06) + pad(layer((.07 + g.uniform(0, .02), wood(.1, g.uniform(380, 520), .05, .003, g), .10)), int(d * R))
def wall_break(g, k):   # "krumpf-dok-dok-dk", a stack of crates sits down
    d = 1.2; x = whoomp(g, d, (225, 108), .04, .34, (1000, 280), .08, .34, .006, .6, .3); at = .12
    for i in range(6): f = g.uniform(130, 210) if i < 3 else g.uniform(230, 340); x += pad(layer((at, wood(.2, f, .13, .005, g), .50 * .80 ** i)), len(x)); at += g.uniform(.065, .115)
    return x
def gate(g, k):   # "tk-rrrr-tomp"; it sits at .39 s
    d = .68; v = near(g); p = [(0, wood(.1, 420 * v, .06, .003, g), .35)] + [(.06 + .052 * i + g.uniform(-.004, .004), wood(.07, (300 + 16 * i) * v, .045, .004, g), .20) for i in range(6)]; return pad(layer(*p, (.39, felt(.28, 132 * v, (1, 1.83, 2.76), (.18, .10, .05), (1, .4, .12), .005, g), 1.0), (.39, breath(.28, g, 380) * die(.28, .005, .09), .3), (.47, wood(.1, 270 * v, .06, .004, g), .14)), int(d * R))
def repair(g, k):   # "tink", a small hammer in a sock; two and a half a second
    v = 1 + .045 * ((k * 3) % 4 - 1.5); return wood(.24, 440 * v, .07, .003, g) + .35 * bar(.24, hz(81) * v, .11, .003) + .4 * body(.24, 260 * v, 170 * v, .012, .07, .003)
def build_place(g, k):   # "thup-boing", then two taps
    d = .66; v = 1 + .025 * (k - 1.5); t = T(.42); bo = sing(205 * v * (1 + .10 * np.exp(-t / .12) * np.sin(TAU * 12 * t)), (1, .3, .1)) * die(.42, .02, .26); return pad(layer((0, wood(.1, 330 * v, .05, .003, g), .25), (.016, body(.5, 205 * v, 112 * v, .03, .22, .005, (1, .3, .1)), 1.0), (.016, breath(.2, g, 520) * die(.2, .006, .10), .5), (.055, bo, .30), (.155, wood(.1, 480 * v, .06, .003, g), .26), (.23, wood(.1, 540 * v, .06, .003, g), .22)), int(d * R))
def build_upgrade(g, k):   # "dum-dum-dum-DING", up the stairs in socks
    d = .92; p = []; q = near(g, .06)
    for i, m in enumerate((62, 65, 69, 74)): at = .070 * i; p += [(at, bar(.7, hz(m), .60 if i == 3 else .28, .004, g), .95 if i == 3 else .7), (at, body(.2, (190 + 14 * i) * q, (125 + 8 * i) * q, .02, .11, .004), .40 * near(g, .3))]
    return pad(layer(*p, (.23 + .012 * k, glass(.6, hz((81, 86)[k % 2]), .42), .18)), int(d * R))
def build_sell(g, k):   # "clunk-clunk-lunk ... ting-ting"
    d = .6; v = 1 + .09 * (k - .5); return pad(layer((0, body(.25, 220 * v, 125 * v, .02, .14, .004), .9), (0, wood(.2, 380 * v, .09, .003, g), .4), (.075, wood(.2, 300 * v, .09, .003, g), .55), (.15, wood(.2, 245 * v, .10, .003, g), .5), (.250, bar(.35, hz(74), .28, .003), .5), (.305, bar(.29, hz(81), .30, .003), .45)), int(d * R))
def build_deny(g, k): v = 1 + .06 * (k - .5); n = lambda f: wood(.18, f, .11, .004, g) + .4 * body(.18, f * .75, f * .5, .012, .08, .004); return pad(layer((0, n(311 * v)), (.125, n(233 * v), .95)), int(.32 * R))   # "dup-dup"
def upgrade(g, k):   # "tk-tk-whomp, da-daaa", the wrench turns and the gun smiles
    d = 1.05; p = [(0, wood(.1, 380, .06, .003, g), .35), (.075, wood(.1, 430, .06, .003, g), .38), (.155, whoomp(g, .6, (210, 110), .035, .30, (800, 260), .06, .24, .006, .45), .75)]
    for m, a in ((50, .5), (57, .5), (62, .6), (65, .35), (69, .35)): f = np.full(int(.78 * R), hz(m)); p.append((.250, sing(f * (1 + .003 * np.sin(TAU * 5.5 * T(.78))), (1, .4, .18, .07), m) * env([(0, -26), (.05, -2), (.12, 0), (.34, -6), (.78, -40)], .78), a * .42))
    return pad(layer(*p, *[(.250 + .055 * i, bar(.75, hz(m), .50, .004, g), .40) for i, m in enumerate((62, 69, 74, 77))]), int(d * R))

# ---------------------------------------------------------------- travel
def portal(g, k):   # "hwooo-plop", breathed in here, put down there at .80 s. No swirl, no motor
    d = 1.2; v = 1 + .03 * (k - .5); f = glide([(0, 147 * v), (.12, 165 * v), (.72, 392 * v), (.8, 440 * v), (d, 440 * v)], d); e = env([(0, -26), (.10, -12), (.50, -3), (.74, 0), (.82, -22), (d, -60)], d); x = (.55 * sing(f, (1, .18, .04)) + .28 * sing(f * 1.498, (1, .08), 1) + .8 * breath(d, g, 2.2 * f, 1.0)) * e + .30 * body(d, 210, 140, .03, .14, .008)
    return x + pad(layer((.80, body(.3, 330 * v, 150 * v, .022, .15, .005), .75), (.80, bar(.4, hz(74) * v, .30, .005), .22), (.86, bar(.34, hz(81) * v, .28, .005), .16)), len(x))
def jump_pad(g, k):   # "bwoing", a rubber band, round and short
    d = .85; v = 1 + .03 * (k - .5); t = T(d); f = glide([(0, 120 * v), (.09, 225 * v), (.30, 262 * v), (d, 294 * v)], d) * (1 + .11 * np.exp(-t / .22) * np.sin(TAU * np.cumsum(curve([(0, 7.5), (d, 13)], d)) / R)); return .7 * body(d, 225 * v, 128 * v, .025, .18, .006) + .2 * kiss(d, g, .004) + .85 * sing(f, (1, .35, .16, .05)) * env([(0, -26), (.018, -1), (.12, 0), (.4, -14), (d, -50)], d) + .4 * breath(d, g, 700) * die(d, .012, .22)
def zip(g, k):   # "fffwwwiii-tup", a coat in the wind; feet down at .80 s
    d = 1.0; v = 1 + .03 * (k - .5); e = env([(0, -18), (.06, -9), (.45, -1), (.62, 0), (.77, -10), (.84, -45), (d, -60)], d); f = glide([(0, 165 * v), (.48, 440 * v), (.6, 450 * v), (d, 300 * v)], d); return (.9 * breath(d, g, glide([(0, 420), (.5, 1000 * v), (.8, 650), (d, 500)], d), .9) * (1 + .15 * wander(d, 9, g)) + .32 * sing(f, (1, .2, .06))) * e + .4 * wood(d, 360 * v, .08, .003, g) + pad(layer((.80, body(.2, 225 * v, 118 * v, .02, .15, .005), .95), (.80, breath(.2, g, 450) * die(.2, .005, .07), .3)), int(d * R))

# ---------------------------------------------------------------- the rare ones
def rib_open(g, k):   # a xylophone of ribs goes up, "shloop", then the heart: two soft double beats, on the old marks
    d = 3.5; p = [(0, whoomp(g, 1.0, (190, 95), .06, .45, (800, 230), .1, .45, .010, .55), .8)]
    for t, m in ((.0, 50), (.16, 53), (.27, 55), (.37, 57), (.46, 60), (.54, 62), (.61, 65), (.67, 67), (.72, 69)): p.append((t + g.uniform(-.004, .004) * (t > 0), felt(.4, hz(m + 5), (1, 2.41, 4.1), (.24, .10, .05), (1, .2, .05), .005, g), .55))
    L = .85; p.append((.70, (sing(glide([(0, 130), (.45, 250), (L, 120)], L), (1, .4, .15)) * .5 + .6 * breath(L, g, glide([(0, 320), (.5, 950), (L, 320)], L), 1.6)) * env([(0, -34), (.4, 0), (.6, -4), (L, -40)], L), .42))
    for t in (1.95, 2.6): p += [(t, body(.4, 140, 92, .04, .26, .014), .42), (t + .17, body(.5, 165, 98, .05, .32, .014), .58)]
    return pad(layer(*p), int(d * R))
def orbital_beam(g, k): return calm(eq(eq(old("orbital_beam"), "high", 2200, -7, .6), "low", 90, -3), .7, .006, .15)
def dawn_beam(g, k): return calm(eq(eq(old("dawn_beam"), "high", 2200, -6, .6), "low", 90, -4), .7, .006, .15)
def siren_explode(g, k): return calm(eq(eq(old("siren_explode"), "high", 1700, -7, .6), "low", 90, -5), .85, .008, .22)
def overdrive_on(g, k): return calm(eq(old("overdrive_on"), "high", 1500, -7, .6), .6, .005, .12)
def overdrive_off(g, k): return calm(eq(old("overdrive_off"), "high", 1500, -6, .6), .6, .005, .12)
def decoy_music(g, k): return lap(lambda v: calm(lp(eq(v, "high", 1500, -7, .6), 5000, 1), .6, .005, .12), old("decoy_music"))

# ---------------------------------------------------------------- name: (loudness, start in ms, most below 80 Hz, most from 2 to 6 kHz, end fade in s)
OFTEN, REST = .025, .05
DESK = {"turret_bullet": (-32, 2.5, .2, .02, .02), "turret_heavy": (-28, 4, .2, OFTEN, .08), "turret_shell": (-28, 5, .2, OFTEN, .1), "turret_arc": (-30, 2.5, .2, OFTEN, .05), "turret_rail": (-28.5, 3, .2, OFTEN, .1), "turret_frost": (-30, 4, .2, OFTEN, .15), "turret_flame": (-30, 8, .2, OFTEN, .15), "turret_laser": (-31, 8, .2, OFTEN, .15), "turret_flame_loop": (-33, 0, .2, OFTEN, 0), "turret_laser_loop": (-34, 0, .2, OFTEN, 0),
        "explosion_small": (-25, 5, .2, .03, .12), "explosion_medium": (-23.5, 8, .22, .03, .25), "explosion_big": (-21, 12, .24, .03, .45), "explosion_acid": (-24, 6, .2, REST, .2), "explosion_frost": (-24.5, 5, .2, REST, .2), "explosion_emp": (-24, 6, .2, REST, .25), "explosion_holy": (-23.5, 8, .2, REST, .35), "thunder": (-23, 15, .24, .03, 1.0), "artillery_whistle": (-26, 30, .2, .03, .05),
        "dread_shot": (-24, 6, .2, .03, .2), "dread_hit": (-22.5, 9, .22, .03, .25), "dread_charge": (-26, 20, .2, .03, .06), "flare": (-26, 4, .2, REST, .3), "grenade_bounce": (-28, 2.5, .2, OFTEN, .04), "mine_arm": (-27, 3, .2, .03, .08), "sapper_fuse": (-31, 0, .2, REST, 0), "grinder_loop": (-32, 0, .2, OFTEN, 0),
        "shield_hit": (-28.5, 3, .2, OFTEN, .12), "shield_break": (-22, 6, .2, REST, .3), "shield_up": (-24, 15, .2, .03, .35), "wall_hit": (-28, 4, .2, OFTEN, .1), "wall_break": (-24, 5, .2, .03, .25), "gate": (-28, 3, .2, .03, .12), "repair": (-31, 2.5, .2, OFTEN, .06),
        "build_place": (-25, 3, .2, .03, .12), "build_upgrade": (-24.5, 4, .2, .03, .25), "build_sell": (-25.5, 4, .2, .03, .12), "build_deny": (-27, 4, .2, .03, .05), "upgrade": (-22, 3, .2, .03, .25), "portal": (-24, 10, .2, .03, .2), "jump_pad": (-24.5, 6, .2, .03, .2), "zip": (-25.5, 5, .2, .03, .08),
        "rib_open": (-21.5, 10, .24, .03, .4), "orbital_beam": (-20.5, 15, .24, .03, .3), "dawn_beam": (-20.5, 15, .22, .03, .5), "siren_explode": (-20.5, 12, .24, .03, .4), "overdrive_on": (-21, 10, .2, .03, .15), "overdrive_off": (-24, 10, .2, .03, .15), "decoy_music": (-30.5, 0, .2, .04, 0)}
LOOPS = ("turret_flame_loop", "turret_laser_loop", "sapper_fuse", "grinder_loop", "decoy_music")

def make(name):
    level, a, sub, pres, end = DESK[name]; files = sorted(p for p in glob.glob(os.path.join(OLD, name + "*.wav")) if re.fullmatch(re.escape(name) + r"(_\d+)?\.wav", os.path.basename(p)))
    for k, p in enumerate(files):
        r, was = wavfile.read(p); assert r == R and was.ndim == 1 and was.dtype == np.int16, p
        x = finish(globals()[name](rng(sum(map(ord, name)) * 1000 + k), k), len(was), level, a / 1000, sub, pres, end, name in LOOPS); assert len(x) == len(was) and np.isfinite(x).all() and truepeak(x) < -3, (p, len(x), len(was), truepeak(x))
        d = np.random.default_rng(1).uniform(-1, 1, x.shape) / 32768 * (np.abs(x) > 1e-5); os.makedirs(NEW, exist_ok=True); wavfile.write(os.path.join(NEW, os.path.basename(p)), R, np.round((x + d) * 32767).astype(np.int16))
    return len(files)
if __name__ == "__main__":
    want = sys.argv[1:]
    for n in DESK:
        if not want or any(w in n for w in want): print(n, make(n), flush=True)
