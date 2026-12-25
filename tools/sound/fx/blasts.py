"""Blasts, impacts and the feedback of the game, round two. python tools/sound/fx/blasts.py [filter]
Every sound starts from a word one can say. Three or four clear layers (transient, body with a pitch gesture, texture, tail), then glue()."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import numpy as np
from desk import *

# ---------------------------------------------------------------- tools of this shop
def u(x): return x / (np.abs(x).max() + 1e-12)
def near(g, c=.03): return 1 + g.uniform(-c, c)
def dive(d, a, b, tau): """Pitch that falls (or climbs) from a to b Hz."""; return b + (a - b) * np.exp(-T(d) / tau)
def osc(f, kind="sin", ph=0.0):
    """Raw material, never naked. sin, tri, or reed (all harmonics, band limited)."""
    p = 2 * np.pi * np.cumsum(f) / R + ph
    if kind == "sin": return np.sin(p)
    if kind == "tri": return sum((-1) ** i * np.sin((2 * i + 1) * p) / (2 * i + 1) ** 2 for i in range(4))
    return sum(np.sin(k * p) / k * np.clip((14000 - k * f) / 3000, 0, 1) for k in range(1, 25)) * .6
def db(points, d): """A loudness gesture in dB."""; return amp(curve(points, d))
def shape(x, *points): return x * db(points, len(x) / R + .001)[:len(x)]
BANDS = (0, 60, 250, 2000, 6000, 24000)
def fat(x, crest):
    """Shave the spikes until the peak stands only so many dB above the loudest 50 ms: weight instead of needles."""
    m = lambda y: dbfs(y) - 10 * np.log10(np.convolve(y ** 2, np.ones(2400) / 2400).max() + 1e-12); x = u(x); a, b = 1.0, 24.0
    if m(x) <= crest: return x
    for _ in range(9): k = np.sqrt(a * b); a, b = (k, b) if m(over(lambda v: np.tanh(k * v), x)) > crest else (a, k)
    return u(over(lambda v: np.tanh(b * v), x))
def tone(x, *want, most=9.0, crest=7.5):
    """The mastering desk: smooth equaliser that brings the energy (percent below 60, 60-250, 250-2k, 2-6k, above) to what is wanted, at most so many dB."""
    n = len(x); m = n + 4096; f = np.fft.rfftfreq(m, 1 / R); w = np.array(want, float) / sum(want); X0 = np.fft.rfft(x, m); G = np.zeros(5); mid = np.log2([38, 125, 750, 3500, 10000]); lf = np.log2(np.maximum(f, 20)); X = X0
    for _ in range(12):
        p = np.abs(X) ** 2; e = np.array([p[(f >= a) & (f < b)].sum() for a, b in zip(BANDS[:-1], BANDS[1:])]); e = e / e.sum(); G += 5 * np.log10((w + 1e-4) / (e + 1e-5)); G = np.clip(G - np.average(G, weights=w), -most, most); X = X0 * amp(np.interp(lf, mid, G))
    return fat(np.fft.irfft(X, m)[:n], crest)
def glue(x, drive=2.0, thr=-14, ratio=5, rel=.05, att=.002):
    """Everything into one lump: drive it, squeeze it, take the ends off."""
    x = u(tube(u(x), drive)); return hp(u(comp(x, thr, ratio, att, rel)), 36)
def snap(g, ms=2.0, lo=900, hi=2600): """The first millisecond: a short push of air with a grain."""; d = ms * 5 / 1000; return u(bp(white(d, g) * perc(d, .0003, ms * 2.2 / 1000), lo, hi, 1))
def front(g, ms=3.0):
    """A shock front: pressure jumps up, falls through zero, sucks back. Grain on top."""
    n = int(ms * R / 1000); k = np.linspace(0, 1, n); w = np.concatenate([(1 - 2 * k), -np.exp(-np.linspace(0, 5, 3 * n)) * 1.0]); w = lp(pad(w, len(w) + 600), 5200, 1); d = len(w) / R
    return u(w + bp(white(d, g), 700, 2500, 1) * perc(d, .0003, ms * 5 / 1000) * 2.2 + hp(white(d, g), 7000) * perc(d, .0003, ms * 3 / 1000) * .7)
def bubble(f, d, up=1.7): """A drop closing in water: a round chirp upwards."""; t = T(d); return osc(f * (1 + (up - 1) * (t / d) ** 1.5)) * perc(d, .002, d * .9)
def knock(g, f, d=.18, kind="wood", hard=.4):
    """One solid piece taking a blow."""
    r, t = {"wood": ([1, 1.83, 2.76, 4.1, 5.6], [.11, .08, .055, .035, .02]), "stone": ([1, 1.47, 2.32, 3.6, 6.1], [.06, .05, .035, .022, .014]), "clay": ([1, 2.05, 3.3, 4.7], [.14, .09, .05, .03])}[kind]
    r = np.array(r) * (1 + g.uniform(-.03, .03, len(r))); return u(modal(mallet(1.1 if kind == "stone" else 1.6, hard, g), f * r, t, [1, .75, .55, .4, .3][:len(r)], d))
def glass(g, f, t60=.2, d=.3): """A shard of glass or ice."""; return u(modal(mallet(.25, .3, g), f * np.array([1, 2.32 * near(g, .02), 6.1]), np.array([1, .6, .25]) * t60, [1, .35, .3], d))
def space(x, name, mix, d):
    """The room, mono, cut to length. One room per family."""
    return pad(mono(inroom(x, name, mix)), int(d * R))
def loop(fn, L):
    """fn gets everything as long as the loop; it is played three times through the machines and the middle one is kept, so there is no seam."""
    n = int(L * R); return lambda x: fn(np.tile(x[:n], 3))[n:2 * n]
def ring(n, *parts):
    """Lay sounds on a circle of n samples."""
    y = np.zeros(n)
    for at, x, a in parts: i = (int(at * R) + np.arange(len(x))) % n; np.add.at(y, i, x * a)
    return y

# ---------------------------------------------------------------- explosions: one family, three sizes
SIZE = dict(small=dict(d=.52, f=(340, 82, .030), ka=.005, front=2.0, body=.34, fire=(4200, 420, .075, .30), roll=22, bits=2, bitf=(420, 800), room=.10, want=(5, 45, 36, 9, 5)),
            medium=dict(d=1.05, f=(285, 66, .050), ka=.010, front=3.0, body=.70, fire=(4600, 300, .13, .75), roll=15, bits=4, bitf=(300, 640), room=.16, want=(8, 48, 33, 7, 4)),
            big=dict(d=1.75, f=(240, 50, .078), ka=.016, front=4.2, body=1.25, fire=(5000, 230, .20, 1.35), roll=11, bits=6, bitf=(210, 520), room=.22, want=(12, 48, 31, 6, 3)))
def boom(g, size):
    """small "p-TOOM", medium "ka-BOOMM", big "KA-BOOOOOM"."""
    s = SIZE[size]; d = s["d"]; v = near(g); a, b, tau = s["f"]; f = dive(d, a * v, b * v, tau); t = T(d)
    body = np.tanh(2.2 * (osc(f) + .45 * osc(2 * f, "tri") * np.exp(-t / (tau * 4)))) * perc(d, .004, s["body"])
    mouth = svf(osc(f * 1.5, "reed") + .8 * osc(f * 2.02, "reed", 1), 270 + 1050 * np.exp(-t / (tau * 2.2)), 2.8) * np.minimum(1, t / .006) * 10 ** (-3 * t / (s["body"] * 1.5))
    hi, lo, ft, fd = s["fire"]; n = pink(d, g) + white(d, g) * .5; roll = .5 + .5 * np.sin(2 * np.pi * np.cumsum(s["roll"] * np.exp(-t / d * .9)) / R + g.uniform(-.5, .5)) + wander(d, 9, g, .15)
    fire = svf(n, lo + (hi - lo) * np.exp(-t / ft), .8) * np.minimum(1, t / .02) * 10 ** (-3 * t / fd) * np.clip(roll, .1, 1.3)
    parts = [(0, front(g, s["front"]), 1.0), (s["ka"], body, 1.0), (s["ka"], u(mouth), 1.0), (s["ka"], u(fire), .9)]
    for k in range(s["bits"]):   # debris lands after the blast, big pieces first, each one a thing you could point at
        at = d * (.30 + .42 * (k + g.uniform(0, .45)) / s["bits"]); parts.append((at, knock(g, g.uniform(*s["bitf"]), .16, "wood" if k % 2 else "stone"), .36 * .88 ** k))
    x = space(layer(*parts), "hall", s["room"], d); x = glue(x, 2.4, -15, 5, .07); x = tone(x, *s["want"], crest=6.5)
    return fade(shape(x, (0, 0), (.028, 0), (.028 + tau * 1.3, -2.5), (d * .55, -5), (d, -20)), .0003, d * .22)

def acid(g, k):
    """ "SPLOORSH-fzzz": a bag of soup bursts, then the floor fizzes."""
    d = .85; v = near(g); t = T(d); f = dive(.3, 300 * v, 85 * v, .035); body = np.tanh(2 * osc(f)) * perc(.3, .003, .24)
    mouth = curve([(0, 420), (.035, 1500), (.11, 620), (.3, 330), (d, 260)]) * v; splat = svf(white(d, g), mouth, 3.2, "band") * db([(0, -8), (.012, 0), (.06, -3), (.16, -12), (.4, -40), (d, -60)], d + .001)[:len(t)]
    parts = [(0, snap(g, 3, 500, 2200), .7), (.001, body, .7), (0, u(splat), 2.0)]
    for i in range(7): at = .07 + .052 * i + g.uniform(0, .02); parts.append((at, bubble(g.uniform(260, 620) * (1 + .06 * i), g.uniform(.045, .08), g.uniform(1.6, 2.3)), .42 * .87 ** i))
    fz = hp(white(d, g), 6500) * (.35 + 2.5 * lp(np.abs(dust(d, 260, g)), 90, 1) / .02 * .12) * db([(0, -30), (.05, -8), (.18, 0), (d, -30)], d + .001)[:len(t)]; parts.append((0, u(fz), .10))
    return fade(shape(tone(glue(layer(*parts), 2, -15, 4, .05), 3, 36, 47, 6, 8), (0, 0), (.03, 0), (.12, -4), (.45, -10), (d, -24)), .0003, .15)

def frost(g, k):
    """ "TOOFF-krrsh-tililing": a cold thud, and a chandelier of ice comes down."""
    d = .72; v = near(g, .02); body = np.tanh(2 * osc(dive(.24, 260 * v, 88 * v, .03))) * perc(.24, .002, .2); parts = [(0, front(g, 1.6), .8), (0, body, 1.0)]
    crush = bp(white(.2, g), 1100, 2300, 1) * perc(.2, .001, .11) * (.4 + .6 * (np.sin(2 * np.pi * 70 * T(.2)) > -.2)); parts.append((.004, u(crush), .55))
    notes = [86, 93, 89, 98, 91, 86, 96, 81, 89, 84, 81, 86]   # D minor pentatonic, falling as the pieces do
    for i, m in enumerate(notes): at = .006 + .5 * (i / len(notes)) ** 1.25 + g.uniform(0, .012); parts.append((at, glass(g, hz(m) * near(g, .006), .26, .3), (.62 if i < 4 else .5) * .94 ** i))
    parts.append((.0, u(hp(white(d, g), 7500) * db([(0, -4), (.05, -8), (d, -40)], d + .001)[:int(d * R)]), .16)); x = space(layer(*parts), "ice", .10, d)
    return fade(shape(tone(glue(x, 1.7, -14, 4, .05), 2, 30, 53, 7, 8), (0, 0), (.025, 0), (.1, -4), (.4, -8), (d, -20)), .0003, .18)

def emp(g, k):
    """ "dzBWOWOwowm": a slap of current, and all the power runs out of the world."""
    d = .95; v = near(g, .02); t = T(d); f = 58 + (294 * v - 58) * np.exp(-t / .22); rate = 17 * np.exp(-t / .5); wow = .5 + .5 * np.cos(2 * np.pi * np.cumsum(rate) / R)
    x = osc(f, "reed") + .7 * osc(f * 1.006 + .7, "reed", 1.0); x = svf(x, np.clip(f * (1.5 + 8 * wow * np.exp(-t / .6)), 60, 6000), 3.2) * (.3 + .7 * wow) * perc(d, .003, 1.0)
    zap = bp(white(.12, g), 900, 2400, 1) * (np.sin(2 * np.pi * 147 * T(.12)) > .1) * perc(.12, .0005, .09); suck = svf(pink(d, g), curve([(0, 2600), (.5, 300), (d, 90)]), 1.6, "band") * db([(0, -14), (.12, -6), (.6, -12), (d, -40)], d + .001)[:len(t)]
    x = layer((0, front(g, 2), .8), (0, u(x), 1.0), (0, u(zap), .7), (0, u(suck), .05))
    return fade(shape(tone(glue(x, 2, -14, 4, .06), 6, 43, 42, 6, 3), (0, 0), (.028, 0), (.1, -2.5), (.6, -7), (d, -26)), .0003, .2)

def choir(g, notes, d, a=.05, vow=((640, 1.0), (1080, .7), (2450, .16))):
    """Warm open "aah": three singers on each note, throat through three formants."""
    y = np.zeros(int(d * R)); t = T(d)
    for m, w in notes:
        for _ in range(3): vib = 1 + .006 * np.sin(2 * np.pi * g.uniform(4.6, 5.8) * t + g.uniform(0, 6)) * np.minimum(1, t / .25) + g.uniform(-.004, .004); y += lp(osc(hz(m) * vib, "reed", g.uniform(0, 6)), 1800, 1) * w
    return u(sum(bp(y, c * .84, c * 1.19, 1) * k for c, k in vow) + lp(y, 420, 1) * .35) * np.minimum(1, t / a)
def holy(g, k):
    """ "BOMM-aaAAAaah": a warm bell-boom opens into a choir and gold dust."""
    d = 1.5; f = dive(.5, 300, 73.4 * 2 ** (0 * k), .04); body = np.tanh(1.8 * osc(f)) * perc(.5, .004, .5); bell = modal(mallet(1.2, .3, g), hz(62) * np.array([1, 2, 2.4, 3, 4.02, 5.35]), [1.2, .9, .7, .6, .4, .25], [1, .8, .35, .45, .3, .15], d)
    ch = choir(g, [(50, .7), (57, .8), (62, 1), (65, .75), (69, .8), (74, .45)], d, .07); parts = [(0, front(g, 2.5), .55), (0, body, 1.0), (0, u(bell), .75), (.012, ch * db([(0, -5), (.22, 0), (.7, -4), (d, -30)], d + .001)[:len(ch)], 1.0)]
    for i, m in enumerate([86, 89, 93, 98, 93, 98]): parts.append((.10 + .075 * i + g.uniform(0, .015), glass(g, hz(m), .35, .4), .10))
    x = space(layer(*parts), "plate", .16, d); return fade(shape(tone(glue(x, 1.7, -14, 4, .09), 2, 33, 57, 5, 3), (0, 0), (.028, 0), (.08, -3), (.35, -3.5), (.8, -8), (d, -26)), .0004, .3)

# ---------------------------------------------------------------- the feedback: heard all the time
def pop(g, k):
    """ "pwop!": a cork out of a wet balloon. The pitch hops up in 20 ms and falls back; a wet smack around it."""
    d = .15; v = near(g, .045); wet_, sq_ = g.uniform(.12, .34), g.uniform(.12, .32); t = T(d); f = v * curve([(0, 340), (.004, 410), (g.uniform(.017, .024), 790 * near(g, .05)), (.040, 700), (.085, 480), (d, 410)]); e = perc(d, .0022, .115)
    x = osc(f) + .30 * osc(2 * f) * np.exp(-t / .02) + .12 * osc(3 * f) * np.exp(-t / .012); x = np.tanh(1.5 * x) * e
    sq = osc(v * curve([(0, 1050), (.02, 1750), (.05, 1450), (d, 1400)]), "tri") * perc(d, .003, .045); wet = svf(white(d, g), curve([(0, 2200), (.03, 900), (d, 500)]), 1.4, "band") * perc(d, .001, .05)
    chest = osc(v * curve([(0, 210), (.05, 130), (d, 120)])) * perc(d, .003, .08)
    x = layer((0, x, 1.0), (0, sq, sq_), (0, u(wet), wet_), (0, chest, .32), (0, snap(g, 1.0, 900, 2200), .22), (g.uniform(.030, .052), bubble(860 * near(g, .15), .035, 1.6), g.uniform(.10, .22))); return fade(tone(glue(x, 1.5, -12, 3, .03), .3, 14, 81, 3.5, 1.2), .0004, .03)
def pop_big(g, k):
    """ "BLOWP-glorp": a fat bean goes, and its filling lands."""
    d = .36; v = near(g, .03); t = T(d); f = v * curve([(0, 125), (.008, 150), (.036, 330), (.07, 260), (.16, 140), (d, 110)]); x = np.tanh(2 * (osc(f) + .4 * osc(2 * f) * np.exp(-t / .03))) * perc(d, .003, .25)
    wet = svf(white(d, g), curve([(0, 1900), (.03, 800), (.08, 1300), (.18, 400), (d, 300)]), 2, "band") * db([(0, 0), (.04, -4), (.08, -5), (.2, -20), (d, -50)], d + .001)[:len(t)]
    parts = [(0, x, 1.0), (0, u(wet), .5), (0, snap(g, 1.6, 600, 2000), .35)]
    for i, h in enumerate((330, 260, 420, 300)): parts.append((.085 + .048 * i + g.uniform(0, .014), bubble(h * near(g, .1), .065, 1.8), .45 * .82 ** i))
    return fade(shape(tone(glue(layer(*parts), 2, -14, 4, .04), 2, 48, 45, 3.5, 1.5), (0, 0), (.04, 0), (.1, -4), (d, -14)), .0004, .08)
def flesh(g, k):
    """ "thup": a thumb into dough."""
    d = .095; v = near(g, .04); x = np.tanh(1.6 * osc(dive(d, 390 * v, 150 * v, .014))) * perc(d, .0015, .07); n = svf(white(d, g), dive(d, 1900, 350, .012), .8) * perc(d, .0008, .035)
    return fade(tone(glue(layer((0, x, 1.0), (0, u(n), g.uniform(.6, .95)), (0, snap(g, .9, 700, 1900), .22), (.022 + g.uniform(0, .008), u(lp(white(.04, g), 700)) * perc(.04, .003, .03), .28)), 1.6, -12, 3, .02), 1, 40, 55, 3, 1), .0003, .025)
def head(g, k):
    """ "tonk!": a wooden coconut on D, a small bell above it that changes its note from take to take."""
    d = .2; t = T(d); f = 587.33 * (1 + .55 * np.exp(-t / .0035)); x = (osc(f) + .35 * osc(f * 2.01) * np.exp(-t / .012)) * perc(d, .001, .115); wood = modal(mallet(.8, .5, g), np.array([587, 1010, 1590, 2230]) * near(g, .008), [.07, .035, .022, .014], [1, .7, .5, .3], d)
    b = hz([86, 81, 89, 86, 93][k % 5]); bell = modal(mallet(.4, .2, g), [b, b * 2.0], [.24, .08], [1, .12], d); thump = osc(dive(.06, 330, 180, .01)) * perc(.06, .001, .045)
    x = layer((0, np.tanh(1.4 * x), 1.0), (0, u(wood), .6), (0, u(bell), .20), (0, thump, .5), (0, snap(g, .7, 1100, 2400), .4)); return fade(tone(glue(x, 1.6, -12, 3, .03), .2, 8, 84, 6, 1.8), .0003, .05)
def armor(g, k):
    """ "k-TANGg": a dented tin pot. Two modes close together make it wobble."""
    d = .36; f = 392 * near(g, .035); r = np.array([1, 1.035, 1.72, 2.41, 2.47, 3.38, 4.45, 18.0]); r = r * (1 + g.uniform(-.012, .012, 8)); ping = modal(mallet(.7, .6, g), f * r, [.44, .41, .36, .3, .28, .16, .08, .03], [.8, .6, 1, .8, .6, .35, .2, .15], d)
    bend = osc(dive(.09, 300, 165, .014)) * perc(.09, .001, .07); lid = modal(mallet(.6, .8, g), f * np.array([2.9, 4.1]), [.05, .03], [1, .6], .1); x = layer((0, u(ping), 1.0), (0, bend, .6), (0, snap(g, 1, 900, 2300), .45), (.034 + g.uniform(0, .01), u(lid), .25), (.071 + g.uniform(0, .012), u(lid), .12))
    return fade(shape(tone(glue(x, 2.2, -14, 4, .04), .3, 14, 74, 8.5, 3), (0, 0), (.05, -2), (d, -14)), .0003, .1)
def confirm(g, k):
    """ "tik": a clave the size of a match, on F, which is where TICKS in audio_manager.gd counts from."""
    d = .06; F = 698.46; x = modal(mallet(.45, .25, g), [F, F * 2, F * 3], [.045, .030, .008], [1, .55, .06], d); return fade(tone(u(x) + pad(snap(g, .5, 1200, 2200), len(x)) * .22, .1, 1, 94, 4, 1, most=5, crest=9), .0003, .02)
def streak(g, k):
    """ "ba-da-DINGG": F, C, F on a toy glockenspiel with a brass smile under it. Fifths and octaves only: the code moves it up the ladder and it must fit there too."""
    d = .85; parts = []
    for i, (at, m, a) in enumerate(((0, 65, .75), (.075, 72, .8), (.15, 77, 1.0))):
        L = .16 if i < 2 else .68; b = modal(mallet(.7, .2, g), hz(m) * np.array([1, 2, 2.76, 4]), np.array([1, .7, .35, .3]) * (.3 if i < 2 else .75), [1, .5, .18, .16], L); t = T(L)
        br = svf(osc(hz(m) * (1 + .004 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t / .2)), "reed"), hz(m) * (1.5 + 3.5 * np.exp(-t / .09)), .9) * np.minimum(1, t / .006) * 10 ** (-3 * t / (.22 if i < 2 else .6)); parts += [(at, u(b), a), (at, u(br), a * .5), (at, u(knock(g, hz(m) * .5, .06, "wood")), a * .3)]
    x = space(layer(*parts), "plate", .10, d); return fade(tone(glue(x, 1.5, -13, 3, .08), .1, 5, 88, 5.5, 1.5, most=6), .0005, .25)
def crowd(g, k):
    """ "brr-KRUMP!": a whole row goes under the boot: one fat stamp, five pops crushed into it."""
    d = .34; v = near(g, .03); x = np.tanh(2.6 * (osc(dive(d, 270 * v, 66 * v, .032)))) * perc(d, .003, .27); cr = svf(pink(d, g), dive(d, 2600, 260, .04), 1.0) * perc(d, .002, .16); parts = [(0, front(g, 2), .6), (0, x, 1.0), (0, u(cr), .55)]
    for i in range(5): h = (420, 520, 360, 610, 470)[i] * near(g, .05); L = .06; parts.append((.012 + .023 * i + g.uniform(0, .006), osc(h * curve([(0, .55), (.016, 1.15), (L, .8)])) * perc(L, .002, .05), .55 * .88 ** i))
    return fade(shape(tone(glue(layer(*parts), 2.4, -15, 5, .05), 5, 46, 41, 5.5, 2.5), (0, 0), (.05, 0), (.14, -5), (d, -16)), .0003, .09)

# ---------------------------------------------------------------- walls, gate
def wallhit(g, k):
    """ "DOKk-tk": a fist on planks with stone behind."""
    d = .31; f = 172 * near(g, .035); x = layer((0, u(modal(mallet(2.2, .5, g), f * np.array([1, 1.62, 2.45, 3.7, 5.9]) * (1 + g.uniform(-.02, .02, 5)), [.16, .12, .08, .05, .03], [1, .8, .6, .4, .25], d)), 1.0), (0, osc(dive(.16, 210, 92, .02)) * perc(.16, .002, .13), .8), (0, snap(g, 2, 600, 2000), .4),
              (.055 + g.uniform(0, .02), knock(g, g.uniform(520, 700), .08, "stone"), .22), (.115 + g.uniform(0, .03), knock(g, g.uniform(620, 860), .08, "stone"), .14))
    return fade(shape(tone(glue(x, 2.2, -14, 4, .04), 3, 48, 43, 4.5, 1.5), (0, 0), (.05, -1), (d, -14)), .0003, .1)
def wallbreak(g, k):
    """ "KRRAKK-doddo-dok": the beam snaps in two bites, the wall comes down in blocks, dust."""
    d = 1.2; v = near(g); t = T(d); body = np.tanh(2.2 * osc(dive(.55, 230 * v, 62 * v, .05))) * perc(.55, .003, .45); parts = [(.022, body, 1.0)]
    for at, a, h in ((0, .9, 330), (.022, 1.0, 250), (.048, .55, 410)): parts += [(at, front(g, 1.4), a * .6), (at, knock(g, h * near(g, .05), .2, "wood", 1.2), a * .7)]
    tear = svf(white(.2, g), curve([(0, 2300), (.2, 700)]), 1.6, "band") * (np.sin(2 * np.pi * np.cumsum(curve([(0, 120), (.2, 45)])) / R) > .3) * perc(.2, .002, .18); parts.append((.004, u(lp(tear, 5000)), .4))
    at = .15
    for i in range(9):   # blocks: heavy ones first, then the small ones hop to a stop
        big = i < 5; h = g.uniform(105, 190) if big else g.uniform(260, 480); a = (.85 if big else .5) * .92 ** i; L = .2; parts += [(at, knock(g, h, L, "stone" if i % 3 else "wood", .8), a), (at, osc(dive(.09, h * 1.3, h * .7, .015)) * perc(.09, .002, .08), a * .9)]; at += g.uniform(.055, .1) * (1.0 if big else .8)
    parts.append((.05, u(svf(pink(d, g), curve([(0, 1500), (.3, 700), (d, 300)]), .7) * db([(0, -12), (.12, 0), (.5, -14), (d, -40)], d + .001)[:len(t)]), .16)); x = space(layer(*parts), "porch", .08, d)
    return fade(shape(tone(glue(x, 2.2, -15, 4, .05), 5, 47, 40, 5.5, 2.5), (0, 0), (.06, 0), (.18, -3), (.7, -7), (d, -20)), .0003, .25)
def gate(g, k):
    """ "klk-rrrrrr-TOMP": latch, ratchet, and the timber sits."""
    d = .68; v = near(g); parts = [(0, knock(g, 620 * v, .08, "wood"), .55), (.012, knock(g, 900 * v, .05, "stone"), .3)]; at = .05
    for i in range(10): parts.append((at, knock(g, (430 + 22 * i) * v * near(g, .02), .06, "wood", .15), .42 + .02 * i)); at += .031 + g.uniform(-.002, .002)
    parts.append((.04, u(bp(pink(.36, g), 110, 420, 1) * curve([(0, 0), (.06, 1), (.3, 1), (.36, 0)])), .10)); hit = .39; parts += [(hit, knock(g, 128 * v, .28, "wood", .8), 1.0), (hit, osc(dive(.2, 190 * v, 88 * v, .02)) * perc(.2, .002, .17), .9), (hit + .09, knock(g, 300 * v, .1, "wood"), .22)]
    return fade(tone(glue(space(layer(*parts), "porch", .05, d), 1.5, -10, 3, .05), 3, 45, 46, 4.5, 1.5), .0005, .15)

# ---------------------------------------------------------------- shield: glass that is alive
def glow(d, notes, g, shimmer=9.0, top=2200):
    """Humming glass: sines in pairs that beat, an octave of breath on them."""
    t = T(d); y = np.zeros(len(t))
    for m, a in notes: f = hz(m); y += a * (osc(np.full(len(t), f), ph=g.uniform(0, 6)) + .7 * osc(np.full(len(t), f + shimmer * .5), ph=g.uniform(0, 6)) + .25 * osc(np.full(len(t), 2 * f + 1.7), ph=g.uniform(0, 6)))
    return lp(np.tanh(y * .6), top, 1)
def shieldhit(g, k):
    """ "dwinng": a finger on a big glass bowl full of current."""
    d = .42; m = 74; top = [86, 89, 93, 86][k % 4]; t = T(d); f = hz(m) * (1 + .06 * np.exp(-t / .02)); hum = osc(f * .5) * .8 + osc(f + 40 * np.sin(2 * np.pi * 38 * t) * np.exp(-t / .06)); x = layer((0, hum * perc(d, .002, .32), .8), (0, u(modal(mallet(.5, .2, g), hz(m) * np.array([1, 2.32, 4.25 * .5]), [.4, .22, .3], [1, .5, .5], d)), .8), (0, snap(g, 1, 1000, 2400), .35), (0, u(hp(white(d, g), 7500) * perc(d, .001, .12)), .12), (.004, glass(g, hz(top), .3, .4), .22), (0, osc(dive(.1, 280, 150, .02)) * perc(.1, .002, .08), .45))
    return fade(shape(tone(glue(x, 1.6, -13, 3, .05), .3, 10, 81, 6, 2.7), (0, 0), (.06, -2), (d, -12)), .0004, .12)
def shieldbreak(g, k):
    """ "KSHANNG-tinkle-wwoommm": the dome cracks, falls, and its hum dies."""
    d = 1.35; t = T(d); f = curve([(0, 587), (.08, 560), (.75, 92), (d, 73)]); die = svf(osc(f, "reed") + .6 * osc(f * 1.5, "tri"), np.clip(f * 3.2, 150, 2000), 1.4) * (.7 + .3 * np.sin(2 * np.pi * np.cumsum(curve([(0, 26), (d, 5)])) / R)) * perc(d, .004, 1.25)
    parts = [(0, front(g, 2.5), 1.0), (0, np.tanh(2 * osc(dive(.3, 290, 80, .035))) * perc(.3, .003, .26), .9), (0, u(die), .7), (.003, u(bp(white(.3, g), 1000, 2400, 1) * perc(.3, .001, .16)), .55), (.003, u(hp(white(.5, g), 7000) * perc(.5, .001, .4)), .2)]
    for i, m in enumerate([93, 98, 89, 86, 96, 91, 93, 84, 89, 81, 86, 79, 81, 74]): parts.append((.004 + .85 * (i / 14) ** 1.4 + g.uniform(0, .015), glass(g, hz(m) * near(g, .008), .34, .38), .55 * .95 ** i))
    return fade(shape(tone(glue(space(layer(*parts), "ice", .12, d), 1.9, -15, 4, .06), 2, 33, 52, 7.5, 5.5), (0, 0), (.04, 0), (.2, -3), (.8, -9), (d, -24)), .0003, .3)
def shieldup(g, k):
    """ "vwoooOOOP-tinng": power climbs from D to D, the dome closes with a chime, a warm hum stays a moment."""
    d = 1.55; n = .62; c = curve([(0, 50), (.12, 51), (n, 74)]); t = T(n); f = hz(c); rise = svf(osc(f, "reed") + .6 * osc(f * 1.004, "reed", 2), np.clip(f * curve([(0, 1.5), (n, 3.4)]), 80, 2300), 2.2) * db([(0, -16), (.1, -7), (n - .03, 0), (n, -12)], n + .001)[:len(t)]; air = svf(white(n, g), curve([(0, 300), (n, 2200)]), 1.5, "band") * db([(0, -30), (n - .02, 0), (n, -20)], n + .001)[:len(t)]
    L = d - n; hum = glow(L, [(50, .6), (62, 1), (69, .8), (74, .5)], g, 7, 1500) * perc(L, .012, .95); parts = [(0, u(rise), .85), (0, u(air), .3), (n - .01, u(hum), .75), (n - .01, np.tanh(1.8 * osc(dive(.2, 260, 110, .02))) * perc(.2, .003, .18), .7), (n - .01, snap(g, 1.4, 900, 2300), .4)]
    for i, m in enumerate((74, 81, 86, 93)): parts.append((n - .01 + .022 * i, glass(g, hz(m), .7, .8), .42 * .85 ** i))
    return fade(shape(tone(glue(space(layer(*parts), "ice", .08, d), 1.7, -14, 3.5, .08), 1, 26, 66, 5, 2), (0, 0), (n + .1, 0), (d, -14)), .01, .35)

# ---------------------------------------------------------------- the evil towers' artillery
def growl(f, g, rough=28.0, deep=.45):
    """A throat that is a machine: reed with an octave under it, torn by a slow flutter."""
    n = len(f); r = np.broadcast_to(rough, (n,)); m = 1 - deep + deep * np.sin(2 * np.pi * np.cumsum(r * (1 + wander(n / R, 7, g, .2)[:n])) / R); return np.tanh(1.6 * (osc(f, "reed") + .6 * osc(f * .5, "reed", 1) + .35 * osc(f * 1.19, "reed", 2))) * m
def dcharge(g, k):
    """ "grrrrRROOOOWWIP": something bad breathes in and lights up."""
    d = 1.12; v = near(g, .02); t = T(d); e = .98; f = v * 73.4 * 2 ** curve([(0, 0), (.3, .15), (e, 2.0), (d, 2.0)]); x = svf(growl(f, g, curve([(0, 15), (e, 48), (d, 48)])), curve([(0, 260), (.5, 600), (e, 2100), (d, 500)]), 2.0) * db([(0, -18), (.08, -10), (.6, -5), (e, 0), (e + .03, -14), (d, -40)], d + .001)[:len(t)]
    air = svf(white(d, g), curve([(0, 350), (e, 1900), (d, 1900)]), 2.4, "band") * db([(0, -34), (e, 0), (e + .02, -30), (d, -60)], d + .001)[:len(t)]; lock = knock(g, 294 * v, .12, "clay")
    return fade(tone(glue(layer((0, u(x), 1.0), (0, u(air), .35), (e, lock, .5)), 2, -14, 3, .06), 2, 30, 59, 7, 2), .01, .05)
def dshot(g, k):
    """ "DJOWWMM": a rotten iron cannon. Falls through a minor third with a growl in it."""
    d = .6; v = near(g); t = T(d); f = dive(d, 520 * v, 73 * v, .055); x = np.tanh(2.2 * osc(f)) * perc(d, .003, .22); gr = svf(growl(f * .55 + 55, g, 30, .5), dive(d, 2300, 520, .10), 2.8) * perc(d, .004, .62); iron = modal(mallet(1.5, .7, g), 208 * v * np.array([1, 1.19, 2.09, 2.83, 4.3]), [.7, .7, .5, .3, .15], [1, .95, .7, .5, .3], d)
    return fade(shape(tone(glue(space(layer((0, front(g, 3), .9), (.004, x, .8), (.004, u(gr), 1.0), (0, u(iron), 1.0)), "cave", .05, d), 2.4, -15, 5, .05), 5, 44, 43, 5.5, 2.5), (0, 0), (.03, 0), (.12, -3), (d, -20)), .0003, .18)
def dhit(g, k):
    """ "KRROAAWWmm-hhh": the ground is bitten: a blast with a throat in it, embers after."""
    d = 1.0; v = near(g); t = T(d); f = v * curve([(0, 330), (.04, 170), (.12, 118), (.24, 138), (.6, 62), (d, 52)]); x = svf(growl(f, g, curve([(0, 44), (.5, 24), (d, 18)]), .4), curve([(0, 1800), (.1, 800), (.2, 1250), (.5, 420), (d, 200)]), 2.2) * perc(d, .004, .85); body = np.tanh(2.2 * osc(dive(.6, 260 * v, 58 * v, .05))) * perc(.6, .003, .5)
    fire = svf(pink(d, g) + white(d, g) * .4, dive(d, 3800, 300, .09), .8) * perc(d, .003, .5); emb = bp(dust(d, curve([(0, 0), (.2, 60), (d, 25)]), g), 900, 2300, 1) * db([(0, -20), (.25, 0), (d, -24)], d + .001)[:len(t)]
    return fade(shape(tone(glue(space(layer((0, front(g, 3), 1.0), (.008, body, .9), (.008, u(x), 1.5), (.004, u(fire), .3), (0, u(emb), .12)), "cave", .05, d), 2.4, -15, 5, .06), 6, 45, 41, 5.5, 2.5), (0, 0), (.03, 0), (.2, -3), (.6, -9), (d, -24)), .0003, .25)

# ---------------------------------------------------------------- weather and loops
def thunder(g, k):
    """ "KRAKK-ka-BOOMM-rrrommm-romm": the sky tears, then furniture is moved up there."""
    d = 4.0; t = T(d); near_ = k == 0; parts = []; at = .0
    for i in range(6 if near_ else 3): parts.append((at, front(g, 2.5 + i * .5), (.9 - .1 * i) * (1 if near_ else .55))); at += g.uniform(.022, .05)
    for at, a, f0, f1, L in ((.10, 1.0, 190, 58, 1.0), (.62 + g.uniform(-.06, .06), .75, 140, 60, .9), (1.15 + g.uniform(-.08, .08), .62, 150, 66, 1.0), (1.85 + g.uniform(-.1, .1), .45, 125, 60, 1.1), (2.6 + g.uniform(-.1, .1), .28, 115, 62, 1.0)):
        n = svf(pink(L, g), dive(L, 1500 * a + 300, 190, .16), .9) * np.minimum(1, T(L) / .03) * 10 ** (-3 * T(L) / (L * .95)) * (1 + .5 * np.sin(2 * np.pi * np.cumsum(dive(L, 17, 8, .4)) / R)); parts += [(at, u(n), a), (at, np.tanh(1.8 * osc(dive(L, f0, f1, .12) * (1 + wander(L, 8, g, .08)))) * np.minimum(1, T(L) / .02) * 10 ** (-3 * T(L) / (L * .8)), a * .55)]
    x = space(layer(*parts), "cave", .3, d); return fade(shape(tone(glue(x, 2, -16, 3, .15, .006), 4, 58, 32, 4, 2), (0, 0), (.5, -1), (2, -5), (d, -20)), .0005, 1.0)
def fuse(g, k):
    """ "tssSSsskrktsss": a burning cord that spits, with a nervous teakettle in it."""
    L = 3.0; n = int(L * R); w = lambda r, dep: 1 + dep * np.interp(np.arange(n), np.linspace(0, n, int(L * r) + 1), np.append(q := g.uniform(-1, 1, int(L * r)), q[0]))
    noise = g.standard_normal(n) * .3; hiss = loop(lambda x: bp(x, 1100, 2300, 1) + .45 * hp(x, 7000), L)(noise) * w(23, .65); body = loop(lambda x: bp(x, 260, 620, 1), L)(g.standard_normal(n) * .3) * w(16, .5)
    sp = [(g.uniform(0, L), snap(g, g.uniform(.8, 2.2), 700, 2300), g.uniform(.25, .9) ** 1.5) for _ in range(150)]; spit = [(i * L / 7 + g.uniform(-.12, .12) + L, u(bp(white(.09, g), 900, 2100, 1) * perc(.09, .008, .08)), g.uniform(.5, .9)) for i in range(7)]
    ph = 2 * np.pi * np.cumsum(fq := (lambda q: q * round(q.sum() / R) / (q.sum() / R))(587 * (w(9, .035)))) / R; kettle = (np.sin(ph) + .3 * np.sin(2 * ph)) * w(11, .5)
    x = u(hiss) * .8 + u(body) * .22 + ring(n, *sp) * 1.5 + ring(n, *spit) * .9 + kettle * .022; return loop(lambda y: tone(tube(u(y), 1.6), .2, 6, 78, 8, 7.8), L)(x)
def grinder(g, k):
    """ "grrKRUNKrrRUNKrr": a happy meat mincer made of gears."""
    L = 3.2; n = int(L * R); t = np.arange(n) / R; f0 = round(73.42 * L) / L; lfo = np.sin(2 * np.pi * 5 / L * t) + .6 * np.sin(2 * np.pi * 8 / L * t + 1); ph = 2 * np.pi * (f0 * t) + .9 * lfo; motor = sum(np.sin(h * ph + h) / h ** .8 * (.45 if h == 1 else 1) for h in range(1, 13)); teeth = 22
    cog = .55 + .45 * np.sin(2 * np.pi * teeth * t + .8 * lfo); rub = loop(lambda x: bp(x, 300, 1300, 1), L)(g.standard_normal(n) * .3) * cog ** 2; ev = []; m = 27
    for i in range(m): at = (i + g.uniform(-.22, .22)) * L / m + L; a = g.uniform(.45, 1); h = g.uniform(150, 260); ev += [(at, knock(g, h, .13, "wood" if g.random() < .6 else "stone", 1.0), a), (at + .012, u(svf(white(.07, g), dive(.07, 1700, 500, .02), 1.5, "band") * perc(.07, .002, .06)), a * .5)]
    x = u(motor * (.8 + .2 * cog)) * .30 + u(rub) * .40 + ring(n, *ev) * 1.25; return loop(lambda y: tone(comp(tube(u(y), 2.0), -16, 3, .004, .06), 3, 45, 45, 5, 2), L)(x)

ALL = {"explosion_small": lambda g, k: boom(g, "small"), "explosion_medium": lambda g, k: boom(g, "medium"), "explosion_big": lambda g, k: boom(g, "big"), "explosion_acid": acid, "explosion_frost": frost, "explosion_emp": emp, "explosion_holy": holy,
       "kill_pop": pop, "kill_pop_big": pop_big, "hit_flesh": flesh, "hit_head": head, "hit_armor": armor, "kill_confirm": confirm, "kill_streak": streak, "kill_crowd": crowd, "wall_hit": wallhit, "wall_break": wallbreak, "gate": gate,
       "shield_hit": shieldhit, "shield_break": shieldbreak, "shield_up": shieldup, "dread_charge": dcharge, "dread_shot": dshot, "dread_hit": dhit, "thunder": thunder, "sapper_fuse": fuse, "grinder_loop": grinder}
if __name__ == "__main__":
    want = sys.argv[1:]
    for name, fn in ALL.items():
        if not want or any(w in name for w in want): takes(name, fn); print(name, flush=True)
