"""Hits, kills and hands: what a bullet does to a bean, and what fingers do to a gun.
    python tools/sound/make/hands.py [filter]     rebuilds the sounds of this file
    python tools/sound/make/hands.py crowd        five seconds of battle (20 pops and 10 hits a second): picture and numbers

How it is made. Things are plates, bars, pots and shells of a given size and material (metres in, modes out) and stay the same from take to take;
what changes is where, how hard and for how long they are touched. Three ways to touch: knock (a push, with its bounces), rub (stick and slip: asperities
let go one after the other, so speed is heard as a rate, not as noise) and squeal (the regular kind). Beans are a skin that tears (an avalanche of small
snaps), air that leaves through a growing hole (a resonance that climbs), mash (heavily damped, soft contact), bubbles and bits that land."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from desk import *

# ================================================================ things
MAT = {  # speed of sound / sqrt(12), loss factor when held, how long the lowest modes may ring
    "steel": (1530, .011, .20), "tin": (1480, .005, .52), "brass": (1000, .009, .26), "alu": (1500, .013, .16),
    "wood": (1150, .035, .11), "plastic": (560, .06, .07), "iron": (1300, .022, .14), "glass": (1580, .006, .20)}
class Thing:
    def __init__(s, f, mat="steel", a=None, held=1.0, low=350, seed=1, top=11000):
        """f: modes in Hz. held > 1: more hand on it, dies sooner. low: below this it is too small to push air."""
        g = rng(seed); f = np.asarray(f, float); o = np.argsort(f); f = f[o]; a = np.ones(len(f)) if a is None else np.asarray(a, float)[o]; ok = (f > 40) & (f < top); f, a = f[ok][:48], a[ok][:48]; assert len(f) > 1, "this thing has no voice"
        _, loss, cap = MAT[mat]; s.f = f * (1 + g.normal(0, .012, len(f))); s.t = 1 / (1 / cap + f * loss * held / 2.2 + (held - 1) * 6); s.a = a * (f / 900) ** -.35 * f ** 2 / (f ** 2 + low ** 2); s.k = np.arange(len(f)) * 1.7 + g.uniform(0, 3, len(f)); s.p = g.uniform(0, 6.3, len(f))
    def ring(s, push, d, pos=.3, tune=1.0, damp=1.0): return modal(push, s.f * tune, s.t / damp, s.a * np.cos(s.k * pos + s.p), d)
def plate(a, b, h, mat="steel", n=9, **k):
    m, q = np.meshgrid(np.arange(1, n), np.arange(1, n)); return Thing((np.pi / 2 * MAT[mat][0] * h * ((m / a) ** 2 + (q / b) ** 2)).ravel(), mat, (1 / np.sqrt(m * q)).ravel(), **k)
def bar(l, h, mat="steel", **k): r = np.array([1, 2.757, 5.404, 8.933, 13.34, 18.6]); return Thing(3.561 * MAT[mat][0] * h / l ** 2 * r, mat, r ** -.4, **k)
def pot(rad, h, mat="tin", n=16, **k):
    """A round tin: the rim bends in 2, 3, 4 ... waves, the bottom like a drum of metal."""
    q = np.arange(2, n); f = MAT[mat][0] * h / (2 * np.pi * rad ** 2) * q * (q * q - 1) / np.sqrt(q * q + 1); c = 1.627 * MAT[mat][0] * h / rad ** 2 * np.array([1, 2.08, 3.41, 3.89, 4.99, 5.95, 6.82]); return Thing(np.r_[f, f * 1.013, c], mat, np.r_[q ** -.3, .6 * q ** -.3, np.array([1, .8, .6, .5, .4, .35, .3])], **k)

# ================================================================ touching
def push(ms):
    """A push of any length in ms with area 1, quick in, slower out."""
    n = max(2.2, ms * R / 1000); i = np.arange(int(np.ceil(n)) + 1); h = np.where(i < n, np.sin(np.pi * np.minimum(i / n, 1) ** .75) ** 1.5, 0); return h / h.sum()
def hits(ts, vs, ms, d):
    """Several pushes at times ts with weights vs. Weak ones touch longer (Hertz)."""
    x = np.zeros(int(d * R) + 1)
    for t, v in zip(ts, vs):
        p = push(ms * max(v, .05) ** -.2) * v; i = int(t * R)
        if 0 <= i < len(x) - len(p): x[i:i + len(p)] += p
    return x
def bounces(g, gap=.012, n=4, back=.5):
    """What is dropped or slapped comes back, sooner and weaker each time."""
    t, v = [0.0], [1.0]
    for _ in range(n - 1): t.append(t[-1] + gap); v.append(v[-1] * back * g.uniform(.6, 1.15)); gap *= back ** .5 * g.uniform(.75, 1.1)
    return t, v
def click(p, gain=1.0): """What the contact itself radiates: the change of force."""; return np.diff(p, prepend=0) * gain * 9
def knock(o, g, ms=.35, d=.25, n=1, gap=.012, back=.45, pos=None, bite=.25, tune=1.0, damp=1.0):
    t, v = bounces(g, gap, n, back); p = hits(t, v, ms * g.uniform(.88, 1.14), d); y = o.ring(p, d, g.uniform(.1, .9) if pos is None else pos + g.uniform(-.05, .05), tune * g.uniform(.99, 1.01), damp); return y + pad(click(p, bite), len(y))
def slips(d, speed, step, g, jit=.45, ms=.16):
    """Stick and slip: speed (m/s, number or points over 0..1) over a surface with a bump every step (m)."""
    n = int(d * R); sp = np.interp(np.linspace(0, 1, n), *zip(*speed)) if not np.isscalar(speed) else np.full(n, float(speed)); sp = np.maximum(0, sp) * (1 + wander(d, 38, g, .3)[:n]); ph = np.cumsum(sp) / step / R; k = int(ph[-1])
    if k < 1: return np.zeros(n)
    at = np.interp(np.arange(k) + 1 + g.uniform(-jit, jit, k), ph, np.arange(n)); i = at.astype(int).clip(0, n - 2); u = at - i; h = np.exp(g.normal(0, .25 + jit, k)) * (sp[i] / (sp.max() + 1e-9)) ** .8 * np.where(g.random(k) < .85, 1, -.6)
    x = np.zeros(n); np.add.at(x, i, h * (1 - u)); np.add.at(x, i + 1, h * u); return fftconvolve(x, push(ms))[:n]
def rub(o, g, d, speed=((0, .1), (.4, 1), (1, .1)), step=.0009, pos=.4, jit=.45, ms=.16, bite=.12, tail=.12):
    p = slips(d, speed, step, g, jit, ms); y = o.ring(p, d + tail, pos); return y + pad(click(p, bite), len(y))
def cloth(g, d, speed=((0, 0), (.4, 1), (1, 0))):
    """Sleeve and glove: threads catching, thousands of tiny soft ones. Broad and dull."""
    p = slips(d, speed, .00022, g, .9, .3); y = Thing([260, 420, 700, 1100, 1650, 2300, 7600, 9200], "plastic", [1, .9, .8, .6, .45, .3, .35, .3], held=2, seed=4).ring(p, d + .03, .2); return y * (1 + wander(d + .03, 26, g, .6)[:len(y)])
def bubble(r, g, rise=.25):
    """A bubble of radius r (mm) closing in mash: 3.26 m/s over the radius, gone after a few swings, climbing as it nears the skin."""
    f = 3260 / r; tau = 3.2 / f; d = min(.05, tau * 6); t = T(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + rise * t / d)) / R) * np.exp(-t / tau) * np.minimum(1, t / .0006)
def hiss(g, d, press, f=2400, q=.9, flutter=.35):
    """A gas jet: turbulence as strong as the pressure behind it, coloured by the neck it leaves through; it flutters."""
    n = int(d * R); p = np.interp(np.linspace(0, 1, n), *zip(*press)); x = g.standard_normal(n) * p ** 1.5 * (1 + wander(d, 55, g, flutter)[:n]); y = svf(x, f * (.55 + .45 * p), q, "band") + .35 * svf(x, 620 * (.8 + .2 * p), 2.5, "band") + .16 * hp(x, 7500, 1); return y * .5
def close(x, wetness=.10, dip=-4.0, name="booth"):
    """The small space around the hands, and less of what hurts (2.5 to 6 kHz)."""
    y = mono(inroom(x, name, wetness)); return eq(y, "peak", 3700, dip, .75)
def end(x, d, tail=.03, firm=1.0, low=55):
    """No rumble, the very first spike rounded as a microphone's own transformer would (firm: how much), no click at the end."""
    x = hp(pad(x, int((d + .02) * R)), low, 2); x = x / (np.abs(x).max() + 1e-12); x = over(lambda v: np.tanh(v * firm) / np.tanh(firm), x) if firm > 0 else x; x = hp(x, low * .7, 1); return fade(pad(x, int(d * R)), .00015, tail)
def level(x, v=1.0): """By energy of the loudest 30 ms, so that a scale of layers means something."""; e = fftconvolve(x ** 2, np.ones(1440) / 1440).max(); return x * v / (np.sqrt(e) + 1e-12)

# ================================================================ beans
MASH = Thing([118, 171, 236, 318, 420, 560, 760], "plastic", [1, .95, .85, .7, .5, .32, .2], held=2.4, low=90, seed=11)      # bready inside: every mode dies in 20 to 40 ms
SKIN = Thing([640, 910, 1240, 1530, 1960, 2380, 7400, 9100], "plastic", [1, .95, .9, .75, .6, .35, .5, .4], held=1.6, low=200, seed=12)    # a tight thin peel
DIRT = Thing([210, 340, 520, 760, 1080, 1500], "plastic", [1, .9, .7, .5, .35, .2], held=2.6, low=120, seed=13)
def tear(g, d, n, first=1.0, ms=.28, pos=.3, tune=1.0):
    """Skin giving way: one big snap, then an avalanche of smaller ones that thins out."""
    t = np.r_[0, np.sort(d * g.random(n) ** 1.8)]; v = np.r_[first, .5 * g.pareto(2.2, n).clip(0, 1.6) * np.exp(-t[1:] / d)]; p = hits(t + .0002, v, ms, d + .004); y = SKIN.ring(p, d + .05, pos, tune); return y + pad(click(p, .2), len(y))
def puff(g, d, tau, f0, f1, q=6.5, noise=.5):
    """Air leaving a bean: the pressure step rings the hollow, whose note climbs while the hole grows."""
    t = T(d); p = np.exp(-t / tau) * np.minimum(1, t / .0008); hole = 1 - np.exp(-t / (tau * 1.1)); f = f0 + (f1 - f0) * hole; x = np.diff(p, prepend=0) * 9 + g.standard_normal(len(t)) * noise * p * (.3 + hole) * .75; y = svf(x, f, q, "band"); return y + .30 * svf(x, f * 2.35, q * .7, "band") + .035 * hp(x * p, 7000, 2)
def thud(g, f, ms=3.5, d=.12, pos=.2): """A dent in dough."""; return MASH.ring(push(ms), d, pos, f / 171.)
def bit(g, size=1.0):
    """A crumb lands: soft on dirt, a little sticky."""
    p = hits(*bounces(g, .009, 2, .3), 1.1 * size ** .5, .05); y = DIRT.ring(p, .06, g.random(), g.uniform(1.0, 2.1) / size ** .7); return y + pad(bubble(g.uniform(2.0, 3.6) * size ** .4, g) * .10, len(y))
def splat(g, d, n, r=(2.0, 5.0), thick=1.0):
    """Wet: mash slapping down in many small films, each closing over a bubble."""
    y = np.zeros(int((d + .07) * R)); w = np.sort(d * g.random(n) ** 1.5)
    for t in w: b = bubble(g.uniform(*r), g, g.uniform(-.1, .5)) * g.uniform(.25, 1) * np.exp(-1.4 * t / d); i = int(t * R); y[i:i + len(b)] += b
    p = hits(w, g.uniform(.2, 1, n) * np.exp(-1.5 * w / d), .8, d + .002); return y * .6 + pad(DIRT.ring(p, d + .06, .6, 1.5), len(y)) * thick

# name of the take: note of the hollow (Hz), how far it climbs, softness of the puff (s), rip (s, snaps), dough, bits, splat, second pop after (s)
POPS = [("round", 262, 1.9, .016, .004, 5, .75, 3, .25, 0), ("tight", 392, 1.7, .010, .003, 3, .45, 2, .15, 0), ("rip", 294, 1.6, .018, .016, 22, .55, 4, .30, 0), ("wet", 220, 1.7, .020, .006, 7, .70, 2, .75, 0),
        ("double", 330, 1.8, .010, .004, 4, .50, 3, .20, .024), ("cork", 349, 2.3, .013, .002, 1, .40, 1, .10, 0), ("dull", 185, 1.6, .022, .003, 3, 1.1, 3, .30, 0), ("crumbs", 311, 1.7, .012, .005, 6, .50, 8, .15, 0),
        ("squash", 247, .72, .024, .008, 10, .80, 2, .60, 0), ("small", 466, 1.6, .008, .003, 3, .35, 2, .20, 0), ("burp", 208, 2.2, .030, .010, 9, .60, 2, .35, 0), ("twin", 277, 1.9, .012, .005, 6, .60, 4, .30, .038)]
def pop(g, r, size=1.0):
    _, f, up, soft, rip, n, dough, crumbs, wetness, again = r; f = f * g.uniform(.97, 1.03) / size; s = size ** .5
    ls = [(0, level(tear(g, rip * s, n, pos=g.random(), tune=1 / s ** .6), .62)), (.0004, level(puff(g, .13 * s, soft * s, f, f * up), 1.0)), (.0002, level(thud(g, f * .62, 2.4 * s, .12 * s, g.random()), dough))]
    if again: ls += [(again, level(tear(g, .003, 3, pos=g.random()), .3)), (again, level(puff(g, .09, soft * .8, f * 1.32, f * 1.32 * up), .62))]
    if wetness: ls.append((.012 + .5 * soft, level(splat(g, .045 * s, int(9 * s) + 2), wetness * .62)))
    for k in range(crumbs): ls.append((.035 * s + (.075 * s) * (k + g.random()) / crumbs, level(bit(g, g.uniform(.5, 1.2)), .24 * g.uniform(.3, 1) * (1 - .4 * k / crumbs))))
    return layer(*ls)
def kill_pop(g, k): return end(lp(close(pop(g, POPS[k % len(POPS)]), .05, -7), 10000, 1), .165, .04, 1.9, 85)
def kill_pop_big(g, k):
    """A fat one: the belly goes, then it rains. The belly (90 to 180 Hz) is what carries it through a siege."""
    f = [104, 88, 118, 96, 110][k % 5]; r = ("fat", f * 1.7, [1.7, 1.5, 2.0, 1.6, 1.8][k % 5], .030, [.012, .022, .007, .016, .03][k % 5], [14, 26, 8, 16, 34][k % 5], .9, 0, .5, [0, 0, .045, 0, .03][k % 5]); body = Thing([f * .72, f, f * 1.58, f * 2.2, f * 2.9, f * 3.8], "plastic", [.75, 1, .9, .7, .5, .3], held=1.3, low=50, seed=31).ring(push(5.5), .3, g.random())
    rain = [(.07 + .27 * ((q + g.random()) / 15) ** 1.15, level(bit(g, g.uniform(.6, 2.4)), .30 * g.uniform(.3, 1) * (1 - .5 * q / 15))) for q in range(15)]
    x = layer((0, level(body, 1.25)), (0, pop(g, r, 1.25), .8), (.035, level(splat(g, .12, 26, (2.5, 8)), .5)), *rain); x = eq(x, "peak", 126, 12.0, .8); return end(lp(close(x, .10, -6, "porch"), 9500, 1), .40, .07, 2.0, 48)
def kill_crowd(g, k):
    """A whole row: skins one after the other within a blink, bellies under them, crusts cracking, and the first bits down."""
    ls = [(0, level(Thing([58, 84, 123, 172, 240, 330], "plastic", [.7, 1, 1, .8, .6, .45], held=1.2, low=40, seed=33).ring(push(6), .28, g.random()), 1.7))]; t = 0.0
    for q in range(9): r = list(POPS[g.integers(len(POPS))]); r[7] = 1; r[9] = 0; ls.append((t, pop(g, r, g.uniform(1.0, 1.9)), .8 * g.uniform(.5, 1) * (1 if q < 3 else .75))); t += g.exponential(.013) + .003
    ls.append((.004, level(tear(g, .07, 60, .6, .4, tune=.7), .55))); ls.append((.05, level(splat(g, .12, 30, (2.5, 8)), .5))); return end(lp(close(layer(*ls), .08, -6, "porch"), 8500, 1), .31, .07, 2.0, 42)
def hit_flesh(g, k):
    """A bullet into dough: the peel slaps, the dough gives, a wet edge. No air leaves: it still stands."""
    f = [172, 205, 150, 230, 188, 162, 214, 140][k % 8]; m = [.45, .2, .6, .3, .8, .25, .5, .35][k % 8]
    x = layer((0, level(SKIN.ring(push(.55), .06, g.random(), g.uniform(.72, .95)), .34)), (0, level(thud(g, f, g.uniform(2.2, 3.4), .1, g.random()), 1.0)), (.0005, level(puff(g, .05, .006, f * 2.6, f * 2.1, 2.2, .3), .42)), (.009, level(splat(g, .028, 7, (2.2, 4.5)), m * .55)), (.05, level(bit(g, .8), .10 if k % 2 else .0)))
    return end(lp(close(x, .03, -8), 7500, 1), .10, .03, 1.8, 80)
NUT = {"D": 1174.7, "C": 1046.5, "F": 1396.9, "A": 880.0}
def hit_head(g, k):
    """A coconut: the tick of the bullet, then the hollow knock of a hard round shell. Its loudest mode is a note of D minor pentatonic, its hollow sits an octave or a fifth below."""
    f = NUT["DCDFA"[k % 5]]; hollow = f * [.5, .5, .75, .5, .667][k % 5]; o = np.array([1, 1.5, 2.02, 2.76, 3.9, 6.6]); shell = Thing(f * o, "wood", [1, .42, .2, .16, .05, .06], held=.55, seed=21); shell.f = f * o; shell.p = np.zeros(6); p = hits([.0003, .0052 + .001 * g.random()], [1, .34], .30, .03)
    y = modal(p, f * o, [.085, .06, .042, .026, .014, .008], [1, .40 * g.uniform(.7, 1.2), .24 * g.uniform(.6, 1.2), .13, .05, .10], .15)
    x = layer((0, level(y, 1.0)), (.0002, level(modal(push(.9), [hollow, hollow * 1.52], [.07, .035], [1, .35], .12), .62)), (0, level(click(p), .30)), (.001, level(thud(g, 240, 2, .06, g.random()), .32)), (.012, level(splat(g, .02, 4, (1.8, 3)), .07)))
    return end(close(x, .06, -5), .15, .05, 1.7, 110)
POT = [pot(.078, .0011, held=1.03, low=1500, seed=41), pot(.088, .0013, held=1.05, low=1500, seed=42), pot(.070, .0010, held=1.08, low=1500, seed=43)]
def hit_armor(g, k):
    """A bullet on a cooking pot with a bean in it: lead flattens, the pot rings, the lid chatters, and every third one a splinter leaves whirring."""
    o = POT[k % 3]; y = knock(o, g, .30, .36, 1, pos=[.15, .4, .7, .25, .55, .85][k % 6], bite=.18); lid = knock(plate(.12, .12, .0009, "tin", held=2.2, seed=44), g, .4, .2, 4, g.uniform(.011, .02), .55)
    x = layer((0, level(y, 1.0)), (.0002, level(thud(g, 250, 1.6, .08, g.random()), .38)), (.006, level(lid, .26 if k % 2 else .16)))
    if k % 3 == 2:
        d = .27; t = T(d); spin = 1 + .5 * np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, d], [74, 41])) / R + g.uniform(0, 6)); w = svf(g.standard_normal(len(t)), np.interp(t, [0, d], [2050 * g.uniform(.9, 1.1), 1050]) * (1 + .02 * spin), 16, "band"); x = layer((0, x), (.012, level(w * spin * np.interp(t, [0, .03, d], [0, 1, 0]) ** 1.3, .24)))
    return end(lp(close(x, .10, -8), 8500, 1), .36, .10, 1.7, 100)
def kill_confirm(g, k):
    """Two fingers of hard wood, tapped once. Narrow and high in the gap that gunfire leaves (F6 and C7, C in front: fire and hits cover F), over at once.
    The game steps it from F by 0 2 4 7 9 12: both notes stay in D minor."""
    v = [(.6, 1, .032), (.7, 1, .028), (.5, 1, .036)][k % 3]; p = hits([0, .0026 + .0005 * k], [1, .14 * k], .22, .02); y = modal(p, [1396.9, 2093, 3850, 7900, 9700], [v[2], .034, .012, .009, .007], [v[0], v[1], .08, .22, .18], .06); return end(layer((0, level(y, 1)), (0, level(click(p), .34))), .058, .02, 1.7, 250)

# ================================================================ hands on metal. The guns: a sheet steel shell, a wooden or plastic grip, a hand around it.
SHELL = {"small": plate(.17, .060, .0012, held=2.2, seed=61), "mid": plate(.24, .05, .0014, held=2.0, seed=62), "long": plate(.32, .06, .0016, held=1.8, seed=63), "big": plate(.42, .12, .0022, "iron", held=1.5, seed=64)}
GRIP = {"small": Thing([310, 520, 840, 1290], "wood", [1, .8, .5, .3], held=1.6, seed=65), "mid": Thing([245, 410, 660, 1010, 1500], "wood", [1, .85, .6, .4, .2], held=1.5, seed=66), "long": Thing([176, 298, 470, 720, 1130], "wood", [1, .9, .7, .45, .25], held=1.2, seed=67), "big": Thing([112, 178, 262, 395, 610, 930], "wood", [.9, 1, .9, .7, .45, .3], held=1.1, low=90, seed=68)}
MAG = {"small": plate(.11, .044, .0009, held=1.8, seed=71), "mid": plate(.19, .038, .0008, held=1.6, seed=72), "long": plate(.17, .062, .0009, held=1.6, seed=73)}
LATCH = Thing([1450, 2280, 3900, 7400, 9600], "steel", [1, .8, .25, .5, .35], held=1.7, seed=74); BOLT = Thing([760, 1180, 1740, 2350, 3300, 6900, 8800], "steel", [.5, 1, .95, .7, .2, .35, .25], held=1.5, seed=75); PALM = Thing([150, 240, 390, 620, 1000], "plastic", [1, .9, .6, .35, .2], held=2.2, low=100, seed=76)
def coil(f0, seed=77, d=.13): k = np.arange(1, 22); return Thing(f0 * k * (1 + .002 * k * k), "steel", k ** -.3, held=.8, low=500, seed=seed)
SPRING = coil(94)
def slap(g, v=1.0): """The heel of a hand."""; return PALM.ring(push(2.2), .10, g.random()) * v
FILINGS = Thing([6900, 8300, 9700, 10800], "steel", [1, .9, .8, .6], held=2.2, low=100, seed=78)
def glint(g, n=7, d=.007):
    """Metal never meets metal once: a few hair-thin edges touch first. Only air above 6.5 kHz."""
    t = np.sort(d * g.random(n) ** 1.6); return hp(FILINGS.ring(hits(t, g.uniform(.2, 1, n) * np.exp(-t / d), .055, .03), .04, g.random()), 6200, 2)
CORNER = Thing([2620, 3050, 3480, 4350, 5600, 7100, 8900], "steel", [1, .95, .7, .5, .45, .5, .4], held=2.6, low=100, seed=79)
def edge(g, v=1.0):
    """The bite of a click: two hard corners meet for a tenth of a millisecond, slip and meet again. Over in 10 ms, only where metal lands, never in the rustle."""
    return level(hp(CORNER.ring(hits([0, g.uniform(.0012, .0024)], [1, g.uniform(.25, .5)], .10, .02), .03, g.random(), g.uniform(.96, 1.04)), 2300, 2), v)
def seat(g, kind, metal, v=1.0, ms=.45, bite=.78):
    """Something heavy arrives in the gun: metal on metal, the grip and the arm under it take the blow."""
    return layer((0, level(knock(metal, g, ms, .24, 3, .009, .4), .60 * v)), (.0004, level(knock(SHELL[kind], g, ms * 1.3, .24, 2, .013, .35), .50 * v)), (.0003, level(GRIP[kind].ring(push(1.5), .22, g.random()), .85 * v)), (0, level(glint(g), .16 * v)), *([(0, edge(g, bite * v))] if bite else []))
def snick(g, v=1.0, bite=.78): """A small catch springing over."""; return layer((0, level(knock(LATCH, g, .30, .08, 2, .006, .4, bite=.10), .55 * v)), (.0004, level(knock(BOLT, g, .38, .08, 1, bite=.10), .5 * v)), (.0006, level(GRIP["small"].ring(push(.8), .1, g.random()), .5 * v)), (0, level(glint(g, 4, .003), .11 * v)), (0, edge(g, bite * v)))
def slide(g, kind, d, v=1.0, step=.0011, speed=((0, .2), (.5, .9), (1, .5)), spring=.35):
    """A bolt or a slide on its rails, with the spring talking."""
    y = level(rub(SHELL[kind], g, d, speed, step, g.random(), .4), .30 * v); return layer((0, y), (0, level(hp(rub(FILINGS, g, d, speed, step * .7, .5, .6, .06), 6200, 2), .035 * v)), (0, level(rub(BOLT, g, d, speed, step * 1.6, .3, .3), .16 * v)), (0, level(rub(SPRING, g, d, speed, .004, .5, .25), spring * .3 * v)))
def bolt(g, kind, pull, v=1.0):
    """Back over the rails to the stop; let go, and home with a crack. Zero is the start, home comes at pull + 0.03."""
    return layer((0, slide(g, kind, pull, .9 * v)), (pull - .012, level(knock(BOLT, g, .4, .15, 2, .008, .4), .45 * v)), (pull - .012, edge(g, .34 * v)), (pull, slide(g, kind, .03, .7 * v, .0011, ((0, .5), (1, 3)))), (pull + .03, seat(g, kind, BOLT, 1.05 * v, .32)), (pull + .032, level(knock(SPRING, g, .5, .16, 1), .16 * v)))
def done(ls, d, g, wetness=.10):
    """A reload as a microphone near the hands hears it: the quiet work (cloth, scrape) comes forward, the blows do not stick out."""
    x = close(layer(*ls), wetness, -8); x = x / np.abs(x).max(); return end(comp(x, -26, 1.6, .0008, .07), d, .05, 2.0, 60)
def mag_reload(g, kind, D, heavy=1.0, tap=False):
    """In the order and at the moments of the hands on screen (round_hands_rig.gd, track mag): out at .14 to .24, in at .63, bolt .76 to .85 of the whole time D."""
    j = lambda: g.uniform(-.006, .006); m = MAG[kind]
    ls = [(0, level(cloth(g, .11), .16)), (.004, level(slap(g), .22)), (.125 * D + j(), snick(g, .55)), (.145 * D, level(rub(m, g, .085 * D, ((0, .3), (.7, 1.1), (1, .5)), .0012, g.random()), .26)), (.235 * D, level(knock(m, g, .5, .2, 3, .019, .5), .34)), (.235 * D, edge(g, .16)),
          (.33 * D, level(cloth(g, .16 * D), .15)), (.47 * D + j(), level(knock(m, g, .6, .14, 2, .016, .4), .13)), (.565 * D + j(), level(knock(m, g, .5, .1, 2, .010, .4), .28)), (.575 * D, level(rub(m, g, .05 * D, ((0, .4), (1, 1.4)), .0012, g.random()), .30)),
          (.63 * D, seat(g, kind, m, .85 * heavy)), (.63 * D + .004, snick(g, .5)), (.63 * D, level(slap(g), .5 * heavy))]
    if tap: ls += [(.695 * D + j(), level(slap(g), .28)), (.695 * D + .002, level(knock(m, g, .8, .1), .16))]
    pull = .075 * D; ls += [(.755 * D, level(cloth(g, .06), .08)), (.85 * D - pull - .03, bolt(g, kind, pull, .95 * heavy)), (.93 * D, level(cloth(g, .05 * D), .07))]; return ls
def reload_sidearm(g, k): return done(mag_reload(g, "small", 1.27, .9), 1.20, g)
def reload_smg(g, k): return done(mag_reload(g, "mid", 1.05, .95, k % 2 == 0), 1.05, g)
def reload_rifle(g, k): return done(mag_reload(g, "long", 1.30, 1.1, k % 2 == 1), 1.32, g, .12)
HULL = Thing([680, 1130, 1720, 2300], "plastic", [1, .8, .5, .3], held=1.0, seed=81); BRASS = pot(.0105, .0006, "brass", 7, held=2.0, low=900, seed=82); TUBE = Thing([390, 985, 1810, 2700, 7100], "steel", [1, .9, .6, .25, .2], held=1.3, seed=83)
def shell(g, v=1.0):
    """One shell: brass touches the gate, hull slides in against the spring, the catch lets it by and snaps behind it."""
    return layer((0, level(knock(BRASS, g, .35, .1, 2, .008, .4), .20 * v)), (.010, level(rub(HULL, g, .045, ((0, .3), (1, 1.2)), .0011, g.random()), .22 * v)), (.012, level(rub(SPRING, g, .05, ((0, .2), (1, .9)), .004, .4, .25), .09 * v)), (.060, snick(g, .75 * v)), (.061, level(GRIP["long"].ring(push(1.3), .18, g.random()), .62 * v)), (.063, level(knock(SHELL["long"], g, .5, .18, 2, .011, .4), .30 * v)), (.055, level(slap(g), .22 * v)))
def reload_shotgun(g, k):
    D = 1.2; ls = [(0, level(cloth(g, .13), .14)), (.004, level(knock(GRIP["long"], g, 1.5, .12), .28)), (.10, level(knock(BRASS, g, .3, .12, 3, .021, .7), .12))]
    for f, v in ((.24, .85), (.47, .95), (.70, 1.0)): ls += [(f * D - .060 + g.uniform(-.005, .005), shell(g, v * g.uniform(.93, 1.05))), (f * D + .05, level(cloth(g, .09), .10))]
    b = .88 * D; ls += [(b, slide(g, "long", .075, 1.0, .0013, ((0, .3), (.6, 1.4), (1, 1)), .2)), (b + .075, seat(g, "long", BOLT, .85, .5)), (b + .118, slide(g, "long", .06, 1.0, .0013, ((0, .4), (1, 1.8)), .2)), (b + .178, seat(g, "long", BOLT, 1.1, .38)), (b + .18, level(knock(TUBE, g, .5, .15), .16))]; return done(ls, 1.36, g, .13)
LID = plate(.30, .14, .0016, held=1.1, low=250, seed=91); DRUM = pot(.075, .0013, "steel", 12, held=1.8, low=250, seed=92); LINK = pot(.0128, .0008, "brass", 6, held=1.6, low=1100, seed=93)
def link(g, v=1.0): return layer((0, level(knock(LINK, g, .3, .07, 2, g.uniform(.004, .009), .5), .30 * v)), (.001, level(knock(BOLT, g, .4, .06), .20 * v)), (0, level(knock(DRUM, g, .7, .08), .20 * v)), (0, level(glint(g, 3, .002), .05 * v)), (0, edge(g, .12 * v)))
def belt(g, d, n, v=1.0): t = d * (np.arange(n) + g.uniform(-.28, .28, n)) / n; return layer(*[(max(0, q), link(g, v * g.uniform(.45, 1))) for q in t])
def reload_heavy(g, k):
    """Lid up, old drum off, new one hung in, the belt laid over, lid down (track drum: .24 off, .66 in, .85 shut)."""
    D = 1.8; creak = rub(LID, g, .10, ((0, .35), (.5, .8), (1, .4)), .0042, .3, .10, .5, .03, .15)
    ls = [(0, level(cloth(g, .12), .12)), (.003, level(slap(g), .28)), (.055, snick(g, .8)), (.075, level(creak, .15)), (.185, level(knock(LID, g, .9, .35, 3, .026, .4), .50)), (.186, level(GRIP["big"].ring(push(2), .25, g.random()), .55)),
          (.24 * D - .05, level(rub(DRUM, g, .11, ((0, .4), (.6, 1), (1, .4)), .0016, .5), .28)), (.27 * D, belt(g, .15, 5, .7)), (.40 * D, level(cloth(g, .2), .13)), (.56 * D, level(knock(DRUM, g, .9, .25, 2, .02, .4), .30)), (.60 * D, level(rub(DRUM, g, .09, ((0, .3), (1, 1.1)), .0016, .3), .28)),
          (.66 * D, seat(g, "big", DRUM, 1.1, .9)), (.66 * D + .01, snick(g, .6)), (.70 * D, belt(g, .20, 8, .9)), (.822 * D, level(creak[::1], .09)), (.85 * D, seat(g, "big", LID, 1.3, .7)), (.85 * D + .001, level(slap(g), .5)), (.85 * D + .035, snick(g, .8))]; return done(ls, 1.82, g, .14)
CELL = Thing([395, 690, 1180, 1760, 2250], "glass", [1, .8, .6, .35, .2], held=2.2, seed=101); CORE = Thing([520, 980, 1450, 1980, 2400, 7200], "alu", [.8, 1, .9, .6, .4, .12], held=1.2, seed=102); NEEDLE = bar(.045, .0009, "brass", held=1.2, low=900, seed=103)
def sparks(g, d, n): """Small arcs at a plug: crackle in bursts."""; t = np.sort(d * g.random(n) ** 1.4); p = hits(t, g.pareto(1.8, n).clip(.1, 3) * g.choice([-1, 1], n), .09, d + .01); return bp(click(p, .5), 900, 9500, 1) + .6 * CORE.ring(p, d + .05, .3)[:len(p)]
def charge(g, d, f0=230, f1=960):
    """A capacitor filling up: a small transformer knocked once per cycle, faster and faster, then evenly; its core and lid colour it, and the mains breathes through."""
    t = T(d); f = f1 - (f1 - f0) * np.exp(-3.0 * t / d); f = f * (1 + wander(d, 9, g, .012)[:len(t)]); u = np.linspace(0, 1, 40); p = slips(d, list(zip(u, np.interp(u * d, t, f) / 1000)), .001, g, .035, .5); y = CORE.ring(p, d, .35); y = y / (np.sqrt(fftconvolve(y ** 2, np.ones(2400) / 2400, "same")) + 1e-3 * np.abs(y).max()); return y * np.interp(t, [0, .06 * d, .7 * d, .86 * d, d], [0, .55, 1, .6, 0]) * (1 + .16 * np.sin(2 * np.pi * 100 * t + 1) + wander(d, 14, g, .2)[:len(t)])
def reload_energy(g, k):
    """Plug out with a spark, old cell up, new one down on its contacts, relay, the capacitor fills, the needle comes to its pin (track cell: .26 out, .69 in)."""
    D = 1.5; ls = [(0, level(cloth(g, .11), .12)), (.003, level(slap(g), .24)), (.13 * D, snick(g, .7)), (.155 * D, level(sparks(g, .05, 13), .22)), (.165 * D, level(rub(CELL, g, .10, ((0, .3), (.7, 1.1), (1, .5)), .0013), .28)), (.25 * D, level(knock(CELL, g, .7, .2, 2, .02, .4), .42)), (.35 * D, level(cloth(g, .2), .13)),
          (.59 * D, level(knock(CELL, g, .6, .16, 2, .015, .4), .30)), (.60 * D, level(rub(CELL, g, .12, ((0, .3), (1, 1.2)), .0013), .28)), (.69 * D, seat(g, "mid", CELL, 1.05, .6)), (.69 * D + .001, level(slap(g), .42)), (.69 * D + .006, level(sparks(g, .03, 8), .16)), (.735 * D, snick(g, .55)), (.745 * D, level(charge(g, .30, 230 + 25 * (k % 2), 960 - 80 * (k % 2)), .34)), (.93 * D, snick(g, .75)), (.945 * D, level(knock(NEEDLE, g, .3, .1, 4, .014, .6), .12))]; return done(ls, 1.50, g)
TANK = Thing([148, 236, 352, 505, 690, 930, 1240, 1700, 2300], "steel", [.8, 1, .9, .8, .6, .5, .35, .2, .1], held=1.0, low=110, seed=111); VALVE = Thing([690, 1130, 1590, 2280, 7300], "brass", [.6, 1, .9, .5, .2], held=1.6, seed=112)
def squeal(g, d, f, v=1.0):
    """A dry thread turned a quarter: regular stick and slip, in two pushes of the wrist."""
    y = np.zeros(int((d + .1) * R))
    for a, b in ((0, .46), (.54, .46)): n = d * b; p = slips(n, ((0, f * .75e-3), (.35, f * 1e-3), (1, f * .82e-3)), .001, g, .06, .45); z = 2 * VALVE.ring(p * np.sin(np.pi * np.linspace(0, 1, len(p))) ** .6, n + .05, .4) + .35 * TANK.ring(p, n + .05, .7); i = int(a * d * R); y[i:i + len(z)] += z
    return level(y, v)
def slosh(g, d, n):
    """What is left in the tank runs to the other side: large slow bubbles in a hollow."""
    y = np.zeros(int((d + .06) * R))
    for t in np.sort(d * g.beta(2, 2.4, n)): b = bubble(g.uniform(4.5, 11), g, .35) * g.uniform(.3, 1); i = int(t * R); y[i:i + len(b)] += b
    return y + .5 * svf(y, 330, 3, "band")
def reload_spray(g, k):
    """Valve shut, coupling off with a spit, empty tank away (it rings), a full one hung in (it does not), valve open, the hose fills, the gauge settles (track tank: .23 off, .67 in, .78 valve)."""
    D = 1.75; ls = [(0, level(cloth(g, .12), .12)), (.003, level(slap(g), .22)), (.045, squeal(g, .16, 520, .26)), (.225 * D, snick(g, .7)), (.226 * D, level(hiss(g, .24, ((0, 1), (.12, .8), (.5, .25), (1, 0)), 1900), .42)), (.25 * D, level(knock(TANK, g, .9, .35, 3, .03, .45), .50)), (.36 * D, level(slosh(g, .16, 6), .16)), (.42 * D, level(cloth(g, .2), .12)),
          (.53 * D, level(slosh(g, .24, 15), .30)), (.60 * D, level(rub(TANK, g, .10, ((0, .3), (1, .9)), .0017), .22)), (.67 * D, level(TANK.ring(push(2.6), .3, g.random(), .80, 2.4), .95)), (.67 * D, seat(g, "big", VALVE, .85, .8)), (.67 * D + .002, level(slap(g), .4)), (.68 * D, level(slosh(g, .13, 8), .24)), (.715 * D, snick(g, .55)),
          (.755 * D, squeal(g, .13, 610, .28)), (.80 * D, level(hiss(g, .27, ((0, .1), (.15, 1), (.5, .5), (1, 0)), 1500, 1.4), .20)), (.93 * D, level(knock(NEEDLE, g, .3, .1, 5, .012, .65), .15)), (.93 * D, snick(g, .4))]; return done(ls, 1.76, g)
def note(m, v=1.0, d=.4, ring=.35, ms=.5):
    """A short steel tongue, tuned: a music box tooth screwed to the gun. Second mode at 6.27, as it should be."""
    f = hz(m); return level(modal(push(ms), [f, f * 1.003, f * 6.27, f * .5], [ring, ring * .8, ring * .12, ring * .25], [1, .35, .10, .30], d), v)
def reload_done(g, k):
    """Ready: the catch goes home and the gun hums a fifth, D over A."""
    return end(close(layer((0, snick(g, .9, .34)), (0, level(GRIP["mid"].ring(push(1.2), .15, .3), .6)), (.004, note(74, .42, .32, .24)), (.030, note(81, .40, .30, .22))), .10), .33, .10, 2.0, 90)
def dry_fire(g, k):
    """The hammer falls on nothing: trigger, sear, a small dead clack in an empty gun."""
    a = [.008, .006, .010, .007][k % 4]; return end(close(layer((0, level(knock(LATCH, g, .25, .06, 1), .30)), (0, level(GRIP["small"].ring(push(.9), .06, g.random()), .35)), (a, level(knock(BOLT, g, .30, .09, 2, .006, .3, bite=.12), .75)), (a + .0003, level(GRIP["small"].ring(push(1.0), .09, g.random()), .85)), (a, level(knock(SPRING, g, .4, .08), .12)), (a, level(glint(g, 4, .002), .10)), (0, edge(g, .16)), (a, edge(g, .78))), .05, -7), .095, .03, 2.2, 120)
def weapon_swap(g, k):
    """One gun goes under the arm, the other comes up: cloth, a strap, then the hand closes round wood (models change at .09 s, up at .27)."""
    b = [.150, .138, .160, .145][k % 4]; kind = ["mid", "long", "small", "mid"][k % 4]
    return end(close(layer((0, level(knock(GRIP["mid"], g, 1.6, .08), .28)), (0, level(cloth(g, .13, ((0, .4), (.4, 1), (1, .2))), .32)), (.085, level(cloth(g, .10, ((0, .1), (.6, 1), (1, .2))), .30)), (.07 + .02 * g.random(), level(knock(LATCH, g, .3, .06, 3, .011, .6), .10)), (b, level(slap(g), .60)), (b + .001, level(GRIP[kind].ring(push(1.8), .16, g.random()), .85)), (b + .004, level(knock(SHELL[kind], g, .6, .16, 3, .012, .5), .40)), (b + .03, level(knock(LATCH, g, .3, .06, 2, .01, .5), .10)), (b + .004, edge(g, .42)), (b + .03, edge(g, .28))), .08), .30, .06, 1.9, 70)
CAN = pot(.031, .0016, "iron", 9, held=1.5, low=500, seed=121)
def grenade_bounce(g, k):
    """A small iron can with a loose lever on trodden earth: earth gives, iron answers, lever rattles."""
    return end(close(layer((0, level(knock(CAN, g, .45, .14, 1, bite=.15), .62)), (0, level(DIRT.ring(push(2.4), .09, g.random(), .8), .85)), (.004, level(knock(LATCH, g, .3, .10, 4, g.uniform(.009, .015), .6), .22)), (.003, level(glint(g, 6, .03), .07)), (.020, level(rub(DIRT, g, .035, ((0, 1), (1, .1)), .0018), .14))), .07, -6), .13, .04, 1.9, 80)
def throw(g, k):
    """The pin pings, then arm and sleeve through the air: wind behind a round thing follows the speed of the hand (top at about .12 s)."""
    d = .34; t = T(d); top = [.115, .105, .125, .11][k % 4]; v = np.interp(t, [0, top * .5, top, top + .07, d], [.12, .55, 1, .42, 0]); v = lp(np.r_[np.full(2000, .12), v], 18)[2000:].clip(0); w = g.standard_normal(len(t)) * (1 + wander(d, 30, g, .25)[:len(t)]); f = [820, 700, 930, 760][k % 4]; air = (svf(w, f * v + 120, 1.5, "band") + .30 * svf(w, f * 2.1 * v + 150, 1.6, "band")) * v ** 2.2 + .05 * hp(w, 7500, 1) * v ** 4
    return end(close(layer((0, level(air, 1.0)), (0, level(cloth(g, .2, ((0, .5), (.5, 1), (1, .1))), .28)), (0, level(knock(NEEDLE, g, .25, .12, 2, .017, .5), .20)), (0, level(knock(LATCH, g, .3, .06), .22)), (top + .012, level(PALM.ring(push(3), .08, .4), .20))), .06, -7), .335, .08, 1.3, 90)
def mine_arm(g, k):
    """Heel on the plate, the clockwork is wound four teeth, and its bell says A, D: do not stand here."""
    teeth = [(.105 + .034 * q + g.uniform(-.002, .002), level(layer((0, knock(LATCH, g, .25, .06, 1)), (0, knock(DRUM, g, .4, .08) * .6)), .26 + .05 * q)) for q in range(4)]
    return end(close(layer((0, seat(g, "small", DRUM, .9, .7, 0)), (0, level(PALM.ring(push(2.5), .1, .3), .45)), *teeth, (.255, note(81, .55, .4, .30, .35)), (.345, note(86, .60, .35, .32, .35)), (.255, level(knock(LATCH, g, .3, .05), .15)), (.345, level(knock(LATCH, g, .3, .05), .15))), .10), .66, .14, 1.9, 80)

MORE = {"kill_pop": 12, "hit_flesh": 8, "kill_pop_big": 5, "kill_crowd": 4, "dry_fire": 4, "weapon_swap": 4, "grenade_bounce": 4, "throw": 4}
for _k in ("smg", "rifle", "shotgun", "heavy", "energy", "spray", "sidearm"): MORE["reload_" + _k] = 3
NAMES = "hit_flesh hit_head hit_armor kill_pop kill_pop_big kill_confirm kill_crowd dry_fire reload_sidearm reload_smg reload_rifle reload_shotgun reload_heavy reload_energy reload_spray reload_done weapon_swap grenade_bounce throw mine_arm".split()
TRIM = {"kill_confirm": 1.0}   # it has to stand over the boss as well
def make(want=""): return {n: takes(n, globals()[n], MORE.get(n), trim=TRIM.get(n, 0.0)) for n in NAMES if want in n}
def crowd(d=5.0, pops=20, flesh=10, seed=5):
    """The battle as one hears it: random times, the game's own spread of pitch and distance. Prints what the sum measures."""
    import listen; from scipy.signal import resample; g = rng(seed); y = np.zeros(int((d + .5) * R)); P = [kill_pop(rng(900 + k), k) for k in range(12)]; F = [hit_flesh(rng(950 + k), k) for k in range(8)]
    for lib, rate, lufs in ((P, pops, TARGETS["kill_pop"]["lufs"] - 5), (F, flesh, TARGETS["hit_flesh"]["lufs"] - 4)):
        for t in d * g.random(int(rate * d)): x = lib[g.integers(len(lib))]; x = x * amp(lufs - short_loud(x) - g.uniform(0, 7)); x = resample(x, int(len(x) / g.uniform(.93, 1.07))); i = int(t * R); y[i:i + len(x)] += x
    y = y[:int(d * R)]; q = listen.facts(y); p = np.abs(np.fft.rfft(y)) ** 2; f = np.fft.rfftfreq(len(y), 1 / R); band = lambda a, b: 10 * np.log10(p[(f >= a) & (f < b)].sum() / p.sum()); e = np.sqrt(np.convolve(y ** 2, np.ones(480) / 480, "same"))[::240]; dbs = 20 * np.log10(e + 1e-6)
    print("crowd %.0f+%.0f a second: loud %.1f LUFS, crest %.1f dB, 2.5 to 6 kHz %.1f dB under the whole, 60 to 250 %.1f, 250 to 1000 %.1f, 1 to 2.5k %.1f, over 7k %.1f; 10 ms level spread p10 to p90 %.1f dB; flatness %.3f" % (pops, flesh, q["lufs"], q["crest"], band(2500, 6000), band(60, 250), band(250, 1000), band(1000, 2500), band(7000, 24000), np.percentile(dbs, 90) - np.percentile(dbs, 10), q["flat"])); listen.look("hands_crowd_%d" % pops, y); return y
if __name__ == "__main__":
    a = sys.argv[1] if len(sys.argv) > 1 else ""
    if a == "crowd": crowd(); crowd(pops=8, flesh=4)
    else:
        for n, xs in make(a).items(): print("%-16s %d takes, %.2f s" % (n, len(xs), len(xs[0]) / R))
