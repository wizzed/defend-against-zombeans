"""Big guns, energy guns, sprayers, turrets and the sky beam. Every sound starts as a word said with the mouth.
    python tools/sound/fx/heavy.py [filter]        makes the sounds
    python tools/sound/fx/heavy.py table [filter]  measures them beside what they should measure
    python tools/sound/fx/heavy.py stack           the same sounds at the rate the game plays them"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from desk import *
import listen
TAU = 2 * np.pi
D2, A2, D3, A3, D4, F4, G4, A4, C5, D5, F5, G5, A5, C6, D6, F6, G6, A6, C7, D7 = hz([38, 45, 50, 57, 62, 65, 67, 69, 72, 74, 77, 79, 81, 84, 86, 89, 91, 93, 96, 98])

# ---- raw material
def go(pts, d=None): """A pitch gesture: straight lines on a piano, not in Hz."""; return np.exp(curve([(t, np.log(v)) for t, v in pts], d))
def db(pts, d=None): """An envelope drawn in dB."""; return amp(curve(pts, d))
def unit(x): return x / (np.abs(x).max() + 1e-9)
def osc(f, harm=(1,), ph=0.0):
    p = TAU * np.cumsum(f) / R + ph; return sum(a * np.sin(k * p) * np.clip((15000 - k * f) / 3000, 0, 1) for k, a in enumerate(harm, 1) if a)
def reed(f, n=24, tilt=1.2):
    """A throat, a horn, a spark gap: all harmonics, softer upwards. Their phases are spread, so it is a thick wave and not a row of needles."""
    p = TAU * np.cumsum(f) / R; return sum(k ** -tilt * np.sin(k * p + np.pi * k * k / n) * np.clip((15000 - k * f) / 3000, 0, 1) for k in range(1, n + 1))
def drop(a, b, t, d, dec, harm=(1, .35, .15)): """The body of a blow: a tone that falls from a to b in t seconds and is gone after dec."""; return osc(go([(0, a), (t, b)], d), harm, .4) * perc(d, .0012, dec)
def puff(d, g, f, q=.8, mode="band"): return svf(white(d, g), f, q, mode)
def blast(g, d, bright=9000, dark=450, close=.05, dec=.06):
    """The wedge: everything at once, and the top goes first."""
    x = svf(tube(white(d, g) * 2.2, 2), go([(0, bright), (close * .4, (bright * dark) ** .5), (close, dark), (max(d, close + .001), dark * .7)], d), .9) * perc(d, .0006, dec); return unit(x)
def ting(g, freqs, t60, gains, d, ms=.5, hard=.2): return modal(mallet(ms, hard, g), freqs, t60, gains, d)

# ---- the desk
def shares(x):
    p = np.abs(np.fft.rfft(mono(x), max(len(x), 4800))) ** 2; f = np.fft.rfftfreq(max(len(x), 4800), 1 / R); s = p.sum() + 1e-20
    return np.array([p[f < 45].sum(), p[(f >= 45) & (f < 250)].sum(), p[(f >= 250) & (f < 2000)].sum(), p[(f >= 2000) & (f < 6000)].sum(), p[f >= 6000].sum()]) / s
def balance(x, low, high, most=9.0):
    """Two shelves turned until the shares below 250 Hz and above 2 kHz are what the word asks for."""
    a = b = 0.0; y = x
    for _ in range(9):
        s = shares(y); a = np.clip(a + 6 * np.log10(low / (s[1] + 1e-6)), -most, most); b = np.clip(b + 6 * np.log10(high / (s[3] + s[4] + 1e-6)), -most, most)
        y = eq(eq(x, "low", 250, a, .7), "high", 2000, b, .7)
    return y
def glue(x, drive=2.2, thr=-15, ratio=4.0, rel=.05, low=.45, high=.12, floor=48, ouch=-3.0, push=4.0):
    """Squeeze the layers into one thing."""
    y = tube(unit(x), drive); y = comp(unit(y), thr, ratio, .003, rel); y = eq(hp(y, floor), "peak", 3700, ouch, .8); return unit(limit(unit(balance(y, low, high)) * amp(push), 0, .0015, .03))
def first(x, t=.04, less=3.0): """The start is the loudest thing, always: what comes after steps back by so many dB."""; return x * pad(db([(0, 0), (t * .5, 0), (t, -less), (9, -less)]), len(x))
def cut(x, d, b=.02, a=.0004): return fade(pad(x, int(d * R)), a, b)
def outside(x, mix=.12, where="porch"): """What an open yard adds."""; return mono(inroom(x, where, mix))

# ---- loops: everything in them goes round by itself, so there is no seam to hide
def ring(n, g, lo, hi, tilt=0.0):
    f = np.fft.rfftfreq(n, 1 / R); m = np.where(f > 0, np.maximum(f, 1) ** (-tilt), 0) / (1 + (lo / np.maximum(f, .1)) ** 4) / (1 + (f / hi) ** 4)
    x = np.fft.irfft(m * (g.standard_normal(len(f)) + 1j * g.standard_normal(len(f))), n); return x / x.std() * .3
def sway(n, g, lo, hi): """A random curve that goes round, -1 to 1."""; x = ring(n, g, lo, hi); return np.tanh(x / x.std())
def turn(fn, *xs): """Send a loop round three times and keep the middle lap: filters and compressors arrive settled."""; n = len(xs[0]); return fn(*[np.concatenate([x, x, x]) for x in xs])[n:2 * n]
def drip(n, events):
    y = np.zeros(n)
    for i, x in events: np.add.at(y, (int(i) + np.arange(len(x))) % n, x)
    return y
def settle(x, drive=1.6, low=.4, high=.12, ouch=-3.0): return unit(turn(lambda v: balance(eq(hp(comp(tube(unit(v), drive), -16, 2.5, .01, .12), 45), "peak", 3700, ouch, .8), low, high), x))

# ==== big guns
def fire_minigun(g, k):
    """tup-tup-tup-tup. One soft, round knock a shot and nothing inside it, so eighteen a second purr. It used to be five hard knocks a shot, ninety a second: a drill in the ear."""
    d = .22; p = 1 + (k - 3.5) * .018 + g.uniform(-.006, .006)     # every take a little higher or lower, so no single note stands in the air
    body = osc(go([(0, 270 * p), (.02, 196 * p), (d, 180 * p)], d), (1, .15), .4) * perc(d, .006, .13)
    x = layer((0, unit(body), .55), (0, unit(lp(puff(.2, g, 480, .5), 1500) * perc(.2, .007, .17)), .75))
    return cut(unit(hp(x, 110)), d, .07, .004)
def motor(f, g, load=1.0, air=None):
    """One electric motor: hum, gear teeth, and six barrels going by. f is its pitch, D3 when it runs."""
    p = TAU * np.cumsum(f) / R; barrels = .5 + .5 * np.cos(p * 18 / 147 + 1.0); x = sum(a * np.sin(h * p + h) for h, a in ((1, .6), (2, 1), (3, .5), (4, .42), (5, .14), (6, .26), (8, .12)))
    x = x * (.72 + .28 * barrels); w = air if air is not None else bp(white(len(f) / R, g), 500, 1700, 1); return x * load + w * (.55 + .9 * barrels ** 2) * (f / 147)
def minigun_spin(g, k):
    n = R; x = motor(np.full(n, 147.0), g, 1, ring(n, g, 500, 1700, .3) * 1.2); return turn(lambda v: balance(eq(tube(unit(v), 1.8), "peak", 3700, -4), .34, .05), x)
def minigun_spinup(g, k):
    """wwwWHIRR"""
    d = .45; f = go([(0, 34), (.09, 66), (.2, 112), (.3, 140), (.36, 147), (d, 147)]); x = motor(f, g) * db([(0, -16), (.12, -7), (.33, 0), (.38, 0), (d, -9)])
    x = layer((0, x), (0, .7 * ting(g, [310, 720, 1330, 2050], [.07, .05, .04, .03], [1, .8, .5, .25], .12, .8))); return cut(balance(eq(tube(unit(x), 1.8), "peak", 3700, -4), .34, .06), d, .05, .002)
def minigun_spindown(g, k):
    """WHIRRrrr, tk, tk .. tk"""
    d = 1.0; f = go([(0, 147), (.25, 112), (.55, 66), (.8, 38), (d, 26)]); x = motor(f, g) * db([(0, -1), (.05, 0), (.5, -7), (.8, -20), (d, -44)]); p = np.cumsum(f) / R * 18 / 147
    for m in range(4, 60):
        i = int(np.searchsorted(p, m * 1.0))
        if i / R > d - .05: break
        if i / R > .28: x = layer((0, x), (i / R, ting(g, np.array([840, 1390, 2100]) * g.uniform(.97, 1.03), [.03, .025, .02], [1, .7, .4], .05, .6), .6 * (1 - .5 * i / R)))
    return cut(balance(eq(tube(unit(x), 1.8), "peak", 3700, -4), .34, .06), d, .08, .002)
def fire_grenadelauncher(g, k):
    """thoomp. A cork leaves a drain pipe, heard from behind the pipe: OO, and a soft knock when the breech falls back."""
    d = .3; p = 1 + (k - 2) * .018 + g.uniform(-.006, .006); f = go([(0, 300 * p), (.03, 205 * p), (.1, 150 * p), (d, 132 * p)])
    oo = osc(f, (1, .1, .22, .02, .05), .3) * perc(d, .007, .22); th = lp(puff(.12, g, 520, .6), 1500) * perc(.12, .006, .11)
    nk = lp(ting(g, np.array([330, 610, 930]) * p, [.07, .05, .04], [1, .5, .25], .13, 2.5, .1), 1600)
    x = layer((0, unit(oo), 1), (0, unit(th), .5), (.092 + g.uniform(-.005, .005), unit(nk), .16)); return cut(unit(hp(x, 90)), d, .08, .004)
def fire_rocketpod(g, k):
    """foomp-fwoohhh. A round push, then a breath of fire that leaves. No scream, no growl: four a salvo, all day."""
    d = 1.1; p = 1 + (k - 1.5) * .025 + g.uniform(-.008, .008); up = .12 + g.uniform(-.015, .015)
    away = db([(0, -26), (.04, -12), (up, 0), (.3, -5), (.55, -16), (.85, -32), (d, -52)]); f = go([(0, 300), (up, 720 * p), (.35, 560 * p), (.8, 320), (d, 240)])
    w = lp(puff(d, g, f, .8) + 1.1 * puff(d, g, f * .4, .9), 2200) * (1 + .15 * wander(d, 9, g)) * away
    x = layer((0, unit(drop(215 * p, 92, .06, .3, .24, (1, .4, .12)) * pad(np.minimum(1, T(.3) / .008), int(.3 * R))), 1), (0, unit(lp(puff(.14, g, 500, .6), 1500) * perc(.14, .007, .13)), .5), (0, unit(w), .85))
    return cut(unit(hp(x, 70)), d, .2, .004)
# ==== energy guns
def fire_plasmasmgs(g, k):
    """bwup. A soap bubble leaves a rubber hose: a small round hump of a note, eighteen a second, with a little breath around it."""
    d = .13; p = 1 + (k - 3.5) * .024 + g.uniform(-.006, .006); f = go([(0, 400 * p), (.014, 560 * p), (.045, 400 * p), (.09, 290 * p), (d, 260 * p)])
    x = layer((0, unit(osc(f, (1, .14, .03)) * perc(d, .005, .1)), .7), (0, unit(osc(f * .5, (1, .15)) * perc(d, .006, .12)), .6), (0, unit(lp(puff(.09, g, 700, .6), 1800) * perc(.09, .004, .08)), .4))
    return cut(unit(hp(x, 120)), d, .05, .004)
def fire_laserchain(g, k):
    """pyu-pyu-pyu. A small round note that slides down, twenty a second: light enough to hold for a minute, with nothing sharp on top and no growl inside."""
    d = .24; p = 1 + (k - 3.5) * .022 + g.uniform(-.006, .006); f = go([(0, 1020 * p), (.02, 760 * p), (.06, 470 * p), (d, 350 * p)])
    note = osc(f, (1, .22, .05)) * perc(d, .004, .16); under = osc(f * .5, (1, .1)) * perc(d, .006, .2)
    x = layer((0, unit(note), .8), (0, unit(under), .5), (0, unit(lp(puff(.08, g, 900, .6), 2600) * perc(.08, .003, .06)), .22))
    return cut(unit(hp(x, 140)), d, .07, .003)
def fire_pulsedmr(g, k):
    """pum. A soft round push of energy: a low note that sinks a little, its fifth glowing faintly inside, and air. It used to be a fat zap through a closing mouth, five a second: tiring."""
    d = .2; p = 1 + (k - 2.5) * .02 + g.uniform(-.006, .006); f = go([(0, 310 * p), (.03, 238 * p), (.09, 210 * p), (d, 200 * p)])
    body = osc(f, (1, .16, .03), .4) * perc(d, .007, .16); glow = osc(f * 1.5, (1, .1)) * perc(d, .012, .12)
    x = layer((0, unit(body), .7), (0, unit(glow), .34), (0, unit(lp(puff(.17, g, 560, .5), 1500) * perc(.17, .007, .14)), .6))
    return cut(unit(hp(x, 100)), d, .07, .004)
def fire_railgun(g, k):
    """dooommm. A heavy rail, struck with felt: a round push and a warm low ring that goes quickly, then a breath as the coils fill."""
    d = .72; p = 1 + (k - 1) * .02 + g.uniform(-.006, .006); fr = np.array([D3, D3 * 1.012, D4, D4 * 1.006, A4 * 1.01, 622, 834, 1046]) * p
    rail = ting(g, fr, [.9, .9, .8, .8, .6, .4, .3, .2], [.3, .27, .6, .5, .6, .4, .26, .14], d, 2.5, .05)
    x = layer((0, unit(rail), 1), (0, unit(drop(230 * p, 88, .08, .4, .3, (1, .4, .12)) * np.minimum(1, T(.4) / .008)), .9), (0, unit(lp(puff(.26, g, go([(0, 900), (.26, 350)]), .6), 1900) * perc(.26, .007, .22)), .6))
    air = puff(.4, g, go([(0, 300), (.33, 800), (.4, 760)]), 1.2) * np.sin(np.linspace(0, np.pi, int(.4 * R))) ** 2
    return cut(unit(hp(layer((0, x), (.27, unit(air), .045)), 70)), d, .15, .004)
def spark(d, g, rate, seed_f, wide=1.0):
    """A torn arc: a buzz whose every tooth is a different spark."""
    n = int(round(d * R)); y = np.zeros(n); t = 0.0
    while t < d - .004:
        m = min(int(.02 * R), n - int(t * R)); f = seed_f * g.uniform(.7, 1.5); s = (osc(np.full(m, f), (1, .5, .3), g.uniform(0, 6)) + 1.4 * bp(white(m / R + .001, g), 600, 2600, 1)[:m]) * 10 ** (-3 * np.arange(m) / R / g.uniform(.007, .016)); y[int(t * R):int(t * R) + m] += s * g.uniform(.45, 1); t += g.uniform(1 - .22 * wide, 1 + .22 * wide) / rate
    return y
def fire_arccannon(g, k):
    """fzzup. A handful of torn sparks behind a curtain, never in step, so nothing hums, on top of a soft push."""
    d = .23; p = 1 + (k - 2.5) * .022 + g.uniform(-.008, .008)
    zz = lp(unit(spark(.15, g, 85 * p, 560 * p, 3)), 1700) * db([(0, -14), (.012, -2), (.05, 0), (.1, -9), (.15, -40)])
    x = layer((0, unit(drop(250 * p, 125, .035, .2, .15, (1, .3, .08)) * np.minimum(1, T(.2) / .007)), .8), (0, unit(lp(puff(.16, g, 750, .5), 1800) * perc(.16, .006, .12)), .5), (0, unit(zz), .8))
    return cut(unit(hp(x, 100)), d, .07, .004)
# ==== sprayers
def burner(n, g, deep=1.0, licks=9):
    flut = sway(n, g, 7, 15); lip = sway(n, g, 18, 34); slow = sway(n, g, .5, 2.5); roar = ring(n, g, 55, 230, .3) * (1 + .4 * flut + .3 * lip) * 1.5 * deep; hoot = (ring(n, g, 118, 134) * .8 + ring(n, g, 205, 235) * .55) * (1 + .4 * slow + .35 * lip)
    f = 620 * 2 ** (.7 * flut + .5 * slow); mid = turn(lambda v, c: svf(v, c, 1.3, "band"), ring(n, g, 150, 4000, .35), f) * (1 + .5 * lip) * 1.5; ev = []
    for i in range(licks):
        L = g.uniform(.16, .3); c = go([(0, 260), (L * .4, g.uniform(700, 1100)), (L, 300)]); ev.append(((i + g.uniform(-.35, .35)) / licks * n, puff(L, g, c, 1.4) * np.sin(np.linspace(0, np.pi, int(round(L * R)))) ** 1.5 * g.uniform(1.2, 2.6)))
    pops = [(g.integers(n), ting(g, [g.uniform(500, 1500)], [.02], [1], .03, .6) * g.uniform(.1, .5)) for _ in range(int(7 * n / R))]; return roar + hoot + mid + drip(n, ev) + drip(n, pops) * .8 + ring(n, g, 5500, 12000) * .12 * (1 + .6 * flut)
def fire_flamethrower(g, k):
    """hoooohhh. A gas flame in a big stove: low, broad and steady, licking a little."""
    n = int(3.2 * R); lick = sway(n, g, 3, 9); slow = sway(n, g, .5, 2)
    x = ring(n, g, 75, 260, .3) * (1 + .1 * lick) * 1.3 + turn(lambda v, c: svf(v, c, .7, "band"), ring(n, g, 150, 3000, .35), 560 * 2 ** (.22 * lick + .15 * slow)) * 1.5 + ring(n, g, 5500, 11000) * .03
    return settle(x, 1.1, .42, .035)
def turret_flame_loop(g, k): return settle(burner(int(3 * R), g, .7, 10), 1.5, .34, .07)
def fire_cryo(g, k):
    """fshhhhh. Snow blown through a scarf. Now and then a grain of ice rings, far inside it, in D minor."""
    n = int(3.2 * R); flut = sway(n, g, 3, 8); slow = sway(n, g, .4, 2); jet = turn(lambda v, c: svf(v, c, .7, "band"), ring(n, g, 200, 5000, .3), 1000 * 2 ** (.12 * flut + .14 * slow)) * 1.7
    notes = [D5, A5, F5, G5, C6, D6]; ev = [((i + g.uniform(-.9, .9)) / 14 * n, ting(g, [f, f * 2.76], [.25, .05], [1, .05], .3, 2.5, .1) * g.uniform(.4, 1)) for i in range(14) for f in [notes[i * 5 % 6] * g.uniform(.997, 1.003)]]
    return settle(jet + ring(n, g, 170, 420, .2) * .5 + ring(n, g, 6500, 11000) * .1 + unit(drip(n, ev)) * .3, 1.1, .13, .08, -4)
def bubble(g, f, d=.06): """A bubble in thick stuff sings upwards as it closes."""; return osc(go([(0, f), (d * .3, f * 1.1), (d, f * g.uniform(1.5, 2.1))]), (1, .25)) * np.sin(np.linspace(0, np.pi, int(round(d * R)))) ** .6 * db([(0, 0), (d, -20)])
def fire_acidhose(g, k):
    """shhl-blub-shhl. A garden hose with small bubbles in it, under water more than in the air."""
    n = int(3.2 * R); gur = sway(n, g, 3, 8); f = 520 * 2 ** (.25 * gur)
    jet = turn(lambda v, c: svf(v, c, 1.1, "band"), ring(n, g, 100, 4000, .4), f) * 2 + turn(lambda v, c: svf(v, c, 1.3, "band"), ring(n, g, 100, 4000, .4), f * 2.2) * .8
    ev = [((i + g.uniform(-.8, .8)) / 110 * n, bubble(g, 190 * 2 ** g.uniform(0, 1.9), g.uniform(.04, .085)) * g.uniform(.3, 1)) for i in range(110)]
    return settle(jet + ring(n, g, 80, 230, .2) * 1.1 + unit(drip(n, ev)) * .9, 1.15, .33, .017)
# ==== turrets: the same people, across the yard
def turret_bullet(g, k):
    """pok. A cork out of a bottle: one round knock, nothing under it, nothing over it."""
    d = .085; p = 1 + g.uniform(-.03, .03); x = drop(490 * p, 226 * p, .018, d, .078, (1, .3, .1)) + .5 * ting(g, np.array([655, 1080]) * p, [.035, .022], [1, .45], d, 1.2, .1) + .35 * lp(puff(d, g, 1100, .9), 2600) * perc(d, .001, .016)
    return cut(lp(balance(tube(unit(x), 1.5), .4, .012), 5200), d, .03, .0008)
def turret_heavy(g, k):
    """BOMMP. The battery's howitzer (only the artillery uses this name): a barrel as big as a cow, heard from the yard."""
    d = .36; p = 1 + g.uniform(-.03, .03); x = layer((0, drop(290 * p, 66, .075, d, .3, (1, .55, .3, .12)), 1.7), (0, blast(g, .12, 6000, 260, .05, .08), 1.0), (0, ting(g, np.array([196, 331, 512, 797]) * p, [.12, .1, .07, .05], [1, .8, .6, .3], .2, 1.5), .5), (.02, lp(white(.3, g), 420) * perc(.3, .02, .2), .8))
    return cut(outside(glue(x, 2.8, -15, 4, .06, .5, .08), .2), d, .1)
def turret_shell(g, k):
    """FOOMP-fip. The mortar: a pot lid of air, then the shell goes up and out of hearing."""
    d = .42; p = 1 + g.uniform(-.03, .03); f = go([(0, 205 * p), (.03, 150 * p), (.12, 104 * p), (.3, 92 * p)]); oom = osc(f, (1, .12, .42, .05, .16), .3) * db([(0, -30), (.005, 0), (.07, -2), (.15, -14), (.3, -50)])
    up = puff(.34, g, go([(0, 420), (.2, 1300 * p), (.34, 1700)]), 3.5) * db([(0, -30), (.05, -6), (.12, 0), (.34, -34)]); x = layer((0, oom, 1.3), (0, puff(.08, g, go([(0, 1500), (.08, 380)]), .7) * perc(.08, .0015, .07), 2.6), (0, drop(150, 66, .05, .2, .16), .7), (.05, unit(up), .17))
    return cut(outside(glue(x, 2, -15, 3.5, .06, .5, .07), .16), d, .12)
def turret_arc(g, k):
    """bzzt-ip. The big arc's little brother."""
    d = .24; p = 1 + g.uniform(-.03, .03); e = .1; zz = unit(spark(e + .02, g, 146 * p, 560)) * db([(0, 0), (e, -7), (e + .02, -36)]); buzz = svf(reed(np.full(int(.16 * R), 146.8 * p), 24, .8), go([(0, 1900), (.16, 420)]), 2) * db([(0, -3), (e, -8), (.16, -46)])
    ip = osc(go([(0, 520 * p), (.05, 1040 * p)], .06), (1, .2)) * perc(.06, .004, .05)
    x = layer((0, zz, .9), (0, unit(buzz), 1.0), (0, puff(.03, g, 1500, .8) * perc(.03, .001, .025), 1.7), (0, drop(290 * p, 125, .03, .1, .085), 1.1), (e, ip, .32), (0, blast(g, .05, 8000, 700, .025, .035), .5))
    return cut(outside(glue(x, 1.8, -15, 3.5, .05, .3, .09, 70, -5), .12), d, .06)
def turret_rail(g, k):
    """TANGG-yoyoyoww. A steel ruler twanged on the edge of a barn door: it flaps faster as it runs out."""
    d = .46; p = 1 + g.uniform(-.025, .025); tang = ting(g, np.array([D4, D4 * 1.011, A4, 698, 1046, 1420, 1985]) * p, [.3, .3, .26, .2, .15, .1, .07], [1.1, 1, .9, .6, .45, .25, .1], .4, .9, .3); flap = np.sin(TAU * np.cumsum(go([(0, 15), (.38, 30)])) / R); yow = svf(reed(go([(0, 440 * p), (.1, 294 * p), (.38, 220 * p)]) * 2 ** (.16 * flap), 14, 1.0), 1300 * 2 ** (.8 * flap), 1.5) * db([(0, -4), (.05, 0), (.2, -8), (.38, -38)])
    x = layer((0, tube(unit(tang), 1.8), 1.0), (0, unit(yow), .8), (0, drop(260 * p, 82, .05, .2, .16), 1.3), (0, blast(g, .12, 10000, 700, .05, .08), 1.3)); return cut(outside(glue(x, 2.2, -16, 4, .06, .42, .09), .18), d, .12)
def turret_frost(g, k):
    """pfff-ti-ting. Cold breath and two icicles."""
    d = .54; p = 1 + g.uniform(-.02, .02); br = puff(.36, g, go([(0, 1500 * p), (.06, 900), (.36, 420)]), 1.1) * db([(0, -30), (.008, 0), (.07, -4), (.2, -17), (.36, -46)]); a, b = [(D6, A5), (F6, C6), (A5, D6), (C6, G5)][k % 4]
    ice = lambda f: ting(g, [f, f * 1.003, f * 2.76], [.42, .42, .09], [.6, .5, .13], .45, .5, .1)
    x = layer((0, unit(br), 1), (0, drop(310 * p, 150, .04, .14, .12), .9), (.0, unit(ice(a)), .6), (.075 + g.uniform(-.008, .008), unit(ice(b)), .55), (0, puff(.2, g, 8000, .7) * perc(.2, .004, .16), .25)); return cut(outside(glue(x, 1.4, -14, 2.5, .08, .26, .08, 80, -4), .14), d, .16)
def turret_flame(g, k):
    """fwuff. A dragon's hiccup; seven a second lie over each other and make one fire."""
    d = .5; p = 1 + g.uniform(-.05, .05); e = db([(0, -30), (.016, 0), (.09, -3.5), (.22, -16), (d, -52)]); f = go([(0, 700 * p), (.05, 820 * p), (.2, 460 * p), (d, 240)]); lip = 1 + .3 * wander(d, 26, g)
    x = puff(d, g, f, 1.2) * e * lip * 1.4 + lp(hp(white(d, g), 110), 300) * e * lip * 1.7 + .5 * osc(go([(0, 200 * p), (.1, 134 * p), (d, 105)]) * (1 + .06 * wander(d, 30, g)), (1, .3)) * e * .5; return cut(glue(x, 1.5, -14, 2.5, .08, .36, .05, 75, push=1), d, .2, .002)
def beam(f, g, d):
    """vwommm: a warm fifth that a filter opens and closes."""
    return osc(f, (1, .5, .3, .2, .1, .06)) + .7 * osc(f * 1.4983 * 1.002, (1, .4, .2, .08)) + .6 * osc(f * 1.0035, (1, .5, .25, .12), 2.0)
def turret_laser(g, k):
    """vwomm. Starts again every 0.3 s while the beam burns, so it is a wave, not a zap."""
    d = .46; p = 1 + g.uniform(-.004, .004); f = go([(0, D4 * p), (.05, D3 * p), (d, D3 * p)]); x = svf(beam(f, g, d), go([(0, 1500), (.06, 1050), (.2, 720), (d, 330)]), 1.6) * db([(0, -22), (.012, 0), (.06, -2), (.16, -5), (.3, -14), (d, -46)])
    x = unit(x) + .1 * unit(puff(d, g, 1300, 2)) * perc(d, .01, .22); return cut(balance(tube(unit(x), 1.5), .4, .015), d, .16, .003)
def turret_laser_loop(g, k):
    n = 2 * R; t = np.arange(n) / R; x = sum(a * np.sin(TAU * round(f * 2) / 2 * t + p) for f, a, p in ((147, 1, 0), (147.5, .8, 1), (220, .8, 2), (220.5, .6, .3), (294, .5, 1), (440, .3, 2), (441, .25, .5), (588, .2, 1), (735, .12, 2), (882, .1, .7)))
    x = turn(lambda v, c: svf(v, c, 1.2), x, 720 * 2 ** (.5 * sway(n, g, .5, 3))) + ring(n, g, 700, 1800) * .25 * (1 + .5 * sway(n, g, 4, 12)); return turn(lambda v: balance(tube(unit(v), 1.5), .4, .02), x)

# ==== the sky
def choir(notes, d, g, open_, glide):
    """People, not a pad: each has their own vibrato, their own idea of the pitch, and a mouth. open_ 0 is "oo", 1 is "ah"."""
    y = np.zeros(int(round(d * R)))
    for f, a, n in notes:
        for _ in range(n):
            vib = np.sin(TAU * np.cumsum(5.3 + .7 * wander(d, 2, g) + g.uniform(-.5, .5)) / R + g.uniform(0, 6)) * np.clip(T(d) / 1.2, .25, 1); c = 7 * wander(d, 3, g) + g.uniform(-8, 8) + 18 * vib
            y += a / n * osc(f * glide * 2 ** (c / 1200), [1 / h ** 1.05 for h in range(1, min(26, int(5000 / f) + 2))], g.uniform(0, 6)) * (1 + .15 * wander(d, 6, g))
    F = lambda lo, hi: lo * (hi / lo) ** open_
    return svf(y, F(330, 760), 5, "band") * 1.0 + svf(y, F(760, 1180), 7, "band") * .8 + svf(y, 2650, 8, "band") * .16 + svf(y, 300, .7, "low") * .3
def orbital_beam(g, k):
    """hoooOOAAAAHH - KWOMMMM - aaaah. The strike charges 0.6 s, burns until 6.6 s, and the sky closes again."""
    d, hit, end = 7.3, .6, 6.6; t = T(d); slide = go([(0, .5), (.18, .56), (hit, 1), (end, 1), (d, .75)]); mouth = curve([(0, 0), (.3, .25), (hit, 1), (4.6, .9), (end, .35), (d, 0)])
    sky = choir([(D3, .8, 3), (A3, .9, 3), (D4, 1, 4), (A4, .85, 4), (D5, .7, 4), (F5, .3, 2), (A5, .3, 2)], d, g, mouth, slide) * db([(0, -34), (.25, -15), (hit - .05, -5), (hit, -3), (hit + .5, -5), (2, -2), (3.6, 1.5), (5.2, 2), (end, -1), (d, -40)])
    for more, a, b in (([(A4, .6, 3), (F5, .7, 3), (A5, .8, 3)], 1.9, 2.9), ([(D5, .5, 2), (A5, .7, 3), (D6, .9, 4)], 3.9, 5.0)): sky = sky + .85 * choir(more, d, g, mouth, slide) * db([(0, -80), (a, -60), (a + .3, -18), (b, 0), (end, 0), (d, -44)])   # twice the sky opens further
    f = go([(0, D2 * .5), (hit, D2 * .5), (hit + .1, D2), (end - .1, D2), (d, D2 * .5)]); on = db([(0, -70), (hit - .01, -70), (hit + .006, 0), (1.0, -5), (2.2, -5), (4.2, -2), (5.9, 0), (end, -4), (d, -50)]); src = reed(f, 40, .8) + .8 * reed(f * 1.004, 40, .8) + .6 * reed(f * 1.5, 26, .9)
    col = svf(src, 420 * 2 ** (1.5 * np.sin(TAU * t / 2.7 - 1) + .35 * wander(d, 5, g)) + 1500 * np.exp(-np.maximum(0, t - hit) * 5) * (t > hit), 1.8) * (1 + .22 * np.sin(TAU * 7.7 * t)) * on
    n1 = puff(d, g, 520 * 2 ** (.8 * wander(d, 3, g)), .9) * (1 + .4 * wander(d, 18, g)) * on; low = lp(white(d, g), 130) * on; air = puff(d, g, 8500, .6) * on * (1 + .5 * wander(d, 8, g))
    rise = puff(hit, g, go([(0, 250), (hit, 2600)]), 2.2) * db([(0, -40), (hit - .03, 0), (hit, -14)]); star = np.zeros(int(d * R)); notes = [D5, F5, A5, C6, D6, F6, A6]
    for s in np.arange(hit + .3, end - .1, .11): f1 = notes[g.integers(7)]; i = int((s + g.uniform(-.04, .04)) * R); q = ting(g, [f1, f1 * 1.004], [.7, .7], [.5, .5], .7, .8, .1); star[i:i + len(q)] += q[:len(star) - i] * g.uniform(.2, 1)
    boom = layer((0, drop(260, 44, .16, 1.0, .9, (1, .5, .25, .1)), 1.6), (0, puff(.4, g, go([(0, 2800), (.4, 260)]), .7) * perc(.4, .001, .34), 2.4), (.0, lp(white(.9, g), 300) * perc(.9, .004, .8), 1.8))
    fire = tube(unit(layer((0, unit(col), 1.1), (0, unit(n1), .32), (0, unit(low), .38), (0, unit(air), .2), (hit, unit(boom), 2.6))), 1.9)
    x = layer((0, unit(sky), 1.15), (0, unit(fire), .95), (0, unit(rise), .3), (0, unit(star), .3)); x = comp(unit(tube(unit(x), 1.5)), -12, 2.2, .012, .2)
    return cut(balance(eq(hp(mono(inroom(x, "hall", .16, False)), 42), "peak", 3700, -3), .4, .13), d, .3, .01)
def artillery_whistle(g, k):
    """pheeeeeEEOOOOoooww. The bomb of every cartoon, with wind in it. It falls through D minor and stops just short of the ground."""
    d = 2.3; p = [1, .944][k % 2]; f = go([(0, 1420 * p), (.35, 1400 * p), (1.0, 1080 * p), (1.6, 700 * p), (d, 340 * p)]) * 2 ** (wander(d, 5, g, 12) / 1200 + .022 * np.sin(TAU * np.cumsum(go([(0, 5), (d, 9)])) / R))
    e = db([(0, -36), (.25, -15), (1.1, -6), (1.9, 0), (2.15, -1), (d, -34)]); w = osc(f, (1, .3, .1)) + .35 * osc(f * .5, (1, .2)); br = puff(d, g, f, 7) * 2.4 + puff(d, g, f * .5, 2) * .7
    x = (w * (1 + .22 * wander(d, 22, g)) + br) * e + lp(hp(white(d, g), 90), 380) * e ** 1.6 * .9; return cut(mono(inroom(eq(tube(unit(x), 1.5), "peak", 3400, -5), "hall", .12)), d, .16, .02)

# ==== hands and handling
def lump(g, w=1.0, bright=1.0): """A heavy part meets a heavy part: w 1 is a drum magazine, .5 a latch."""; p = g.uniform(.97, 1.03) / w ** .5; return layer((0, ting(g, np.array([225, 410, 690, 1120, 1730, 2480]) * p, [.1, .08, .07, .05, .04, .03], [1, .9, .8, .5 * bright, .3 * bright, .12 * bright], .18, 1.0, .5), 1), (0, drop(210 * p, 92, .02, .1, .07), .55 * w), (0, puff(.02, g, 1700, .8) * perc(.02, .0005, .012), .8 * bright))
def click(g, p=1.0): return ting(g, np.array([980, 1560, 2300]) * p * g.uniform(.97, 1.03), [.035, .028, .02], [1, .7, .4], .06, .5, .5)
def scrape(g, d, a, b): return puff(d, g, go([(0, a), (d, b)]), 2.2) * np.sin(np.linspace(0, np.pi, int(round(d * R)))) * (1 + .5 * wander(d, 60, g))
def handled(x, low=.3, high=.1, drive=1.6): return limit(unit(balance(eq(comp(tube(unit(x), drive), -20, 3, .003, .08), "peak", 3700, -3), low, high)) * 1.7, 0, .0015, .03)
def grab(g): return .5 * lump(g, .5, .6)[:int(.12 * R)] + puff(.12, g, 700, 1) * np.sin(np.linspace(0, np.pi, int(.12 * R)))
def reload_heavy(g, k):
    """ka-chunk .. whup .. CHOONK, kLACK. On the marks of the "drum" animation: open .23, out .43, in 1.19, lock 1.53."""
    j = lambda t: t + g.uniform(-.008, .008); x = layer((.01, grab(g), .45), (j(.2), click(g, .8), .7), (j(.25), lump(g, .8), .7), (j(.36), scrape(g, .16, 420, 760), .8), (j(.9), scrape(g, .2, 300, 480), .35), (j(1.08), scrape(g, .1, 700, 420), .7), (j(1.185), lump(g, 1.5), 1.25), (j(1.225), lump(g, .7), .45), (j(1.4), scrape(g, .1, 600, 1000), .55), (j(1.53), lump(g, 1.0, 1.3), 1.1), (j(1.565), click(g, 1.1), .5))
    return cut(outside(handled(x, .36), .12, "booth"), 1.84, .1)
def reload_spray(g, k):
    """skwik-PSSHH .. donk .. skwik-skwik, glug. On the marks of the "tank" animation: valve .26, off .40, on 1.17, turn 1.37."""
    j = lambda t: t + g.uniform(-.008, .008); sq = lambda f, d=.07: osc(go([(0, f), (d * .5, f * 1.3), (d, f * 1.12)]) * (1 + .03 * wander(d, 90, g)), (1, .5, .25, .1)) * np.sin(np.linspace(0, np.pi, int(round(d * R)))); tank = lambda: ting(g, np.array([172, 318, 505, 811, 1240]) * g.uniform(.98, 1.02), [.2, .17, .12, .08, .05], [1, .9, .6, .35, .15], .3, 1.6, .3)
    his = puff(.3, g, go([(0, 1900), (.3, 700)]), .9) * db([(0, -20), (.01, 0), (.1, -5), (.3, -40)]) + .4 * puff(.3, g, 8000, .7) * perc(.3, .004, .16)
    x = layer((.01, grab(g), .45), (j(.13), sq(560), .3), (j(.25), unit(his), .6), (j(.4), unit(tank()), .45), (j(1.16), unit(tank()), 1.0), (j(1.165), lump(g, 1.1), .8), (j(1.29), sq(600), .33), (j(1.38), sq(720), .35), (j(1.45), click(g), .4), *[(j(1.47 + .07 * i), bubble(g, 210 * 1.25 ** i, .075), .34 - .06 * i) for i in range(3)])
    return cut(outside(handled(x, .34), .12, "booth"), 1.78, .1)
def reload_energy(g, k):
    """k-dwoooom .. shk-TOK .. wooOOIP. On the marks of the "cell" animation: out .30, in 1.03, awake 1.25."""
    j = lambda t: t + g.uniform(-.006, .006); die = svf(osc(go([(0, D4), (.3, D3 * .75)]), (1, .5, .3, .15)), go([(0, 1500), (.3, 260)]), 1.5) * db([(0, -20), (.02, 0), (.3, -36)])
    up = svf(osc(go([(0, D3), (.2, D4 * 1.02), (.3, D4)]) * (1 + .004 * wander(.42, 9, g))[:int(round(.3 * R))], (1, .6, .35, .2, .1)), go([(0, 350), (.2, 1900), (.3, 900)]), 2) * db([(0, -30), (.18, 0), (.24, -3), (.3, -30)])
    x = layer((.01, grab(g), .45), (j(.22), click(g), .7), (j(.235), unit(die), .6), (j(.38), scrape(g, .13, 600, 1100), .5), (j(.95), scrape(g, .08, 1000, 600), .5), (j(1.03), lump(g, .8, 1.1), 1.1), (j(1.07), unit(up), .55), (j(1.3), ting(g, [D5, D5 * 1.003, A5], [.18, .18, .12], [.5, .5, .4], .2, .8, .1), .55))
    return cut(outside(handled(x, .32), .12, "booth"), 1.52, .08)
def overheat(g, k):
    """BWOOooow, pssSSHHHhh, tink, tink .. tink. The arc cannon has had enough."""
    d = 1.4; sad = svf(reed(go([(0, D4), (.1, D4 * 1.04), (.5, D3), (.7, D3 * .7)]) * (1 + .02 * np.sin(TAU * 7 * T(.7))), 24, .9), go([(0, 1900), (.3, 900), (.7, 250)]), 2.4) * db([(0, -24), (.012, 0), (.25, -4), (.7, -40)])
    st = puff(1.25, g, go([(0, 900), (.15, 1900), (1.25, 900)]), .8) * db([(0, -30), (.06, -5), (.16, 0), (.6, -9), (1.25, -44)]) * (1 + .3 * wander(1.25, 24, g)); air = puff(1.25, g, 8500, .7) * db([(0, -30), (.16, 0), (1.25, -44)]) * .4
    x = layer((0, unit(sad), 1), (.05, unit(st + air), .75), (0, lump(g, .9), .8), *[(s, ting(g, [f, f * 2.7], [.09, .03], [1, .2], .12, .4), v) for s, f, v in ((.62, A5, .3), (.82, C6, .24), (1.1, A5, .2))]); return cut(outside(handled(x, .26, .14), .1, "booth"), d, .12, .002)
def throw(g, k):
    """hwup. Sleeve and arm."""
    d = .32; p = 1 + g.uniform(-.06, .06); e = db([(0, -26), (.09, 0), (.15, -4), (d, -44)]); x = puff(d, g, go([(0, 330 * p), (.1, 1150 * p), (d, 420)]), 2.2) * e * 1.5 + puff(d, g, go([(0, 230), (.1, 520 * p), (d, 260)]), 1.2) * e * .5 + .25 * hp(dust(d, 500, g), 1500) * db([(0, -4), (.06, 0), (.12, -40), (d, -60)])
    return cut(balance(tube(unit(x), 1.4), .05, .13), d, .1, .004)
def grenade_bounce(g, k):
    """tonk. A tin of beans on clay."""
    d = .12; p = [1, .93, 1.08][k % 3] * g.uniform(.985, 1.015); x = layer((0, ting(g, np.array([430, 745, 1290, 1985]) * p, [.15, .12, .08, .04], [1, .85, .5, .2], d, .9, .4)), (0, drop(260 * p, 130, .015, .07, .05), .6), (0, puff(.02, g, 1200, .8) * perc(.02, .0006, .014), .6)); return cut(handled(x, .28, .06), d, .04)
def mine_arm(g, k):
    """k-chk, doo-dee-DEEP. A toy that means it."""
    d = .6; b = lambda f, L: (osc(np.full(int(L * R), f), (1, .22, .16, .05)) * perc(L, .004, L * .9) + .3 * ting(g, [f, f * 3.9], [.12, .03], [1, .3], L, .8, .2)); x = layer((0, lump(g, .55), .9), (.05, click(g), .5), (.13, b(D5, .12), .5), (.24, b(A5, .12), .5), (.35, b(D6, .24), .5), (.35, b(D5, .24), .35)); return cut(outside(handled(x, .16, .05, 1.4), .12), d, .1)
def flare(g, k):
    """POK-fsssshhooooo. A firework that only makes smoke."""
    d = 1.5; e = db([(0, -20), (.05, -5), (.25, 0), (.8, -8), (d, -40)]); f = go([(0, 600), (d, 2100)]); x = (puff(d, g, f, 1.1) * 1.5 + puff(d, g, f * .3, 1.4) * 1.2 + .25 * puff(d, g, 8500, .7)) * e * (.35 + .65 * np.maximum(0, np.sin(TAU * np.cumsum(go([(0, 9), (d, 26)])) / R)) ** .7 * (1 + .4 * wander(d, 30, g))); sing = osc(go([(0, 440), (d * .8, 1175), (d, 1175)]) * (1 + .01 * wander(d, 12, g)), (1, .3)) * e * .12
    y = layer((0, unit(x), .9), (0, sing), (0, drop(330, 95, .03, .16, .13), 1.3), (0, puff(.03, g, 1500, .7) * perc(.03, .0008, .025), 1.8), (0, bp(dust(d, 160, g), 700, 7000, 1) * e, .7)); return cut(outside(glue(y, 1.8, -16, 3, .08, .3, .15), .1), d, .3)

ALL = [n for n in TARGETS if callable(globals().get(n))]          # every sound that has a recipe in this file
MORE = {"fire_minigun": 8, "fire_laserchain": 8, "fire_plasmasmgs": 8, "fire_pulsedmr": 6, "turret_bullet": 8, "turret_flame": 6, "turret_arc": 6, "grenade_bounce": 4, "throw": 4, "fire_grenadelauncher": 5, "fire_rocketpod": 4, "fire_arccannon": 6}
def make(want=""):
    for n in ALL:
        if want in n: takes(n, globals()[n], MORE.get(n)); print(n, end=" ", flush=True)
    print()

# ==== ears for the deaf: what the real or well known thing measures, and what ours does
# name: (ms to -10 dB, ms to -20 dB, centre of the tone at the start, share 45-250 Hz %, share over 2 kHz %, beats per second or 0, what it is held against)
SHOULD = {
    "fire_minigun": ((25, 80), (45, 140), (100, 900), (30, 70), (0, 5), 0, "a soft puff: round, low, no growl inside it"),
    "fire_laserchain": ((20, 80), (40, 140), (400, 1200), (0, 45), (0, 8), 0, "a toy ray gun: round, short, sliding down"),
    "fire_grenadelauncher": ((35, 130), (80, 220), (150, 600), (35, 80), (0, 5), 0, "a cork from a pipe: a tube note of 150 to 300 Hz, dead in 0.2 s"),
    "fire_rocketpod": ((60, 600), (150, 900), (150, 800), (35, 80), (0, 5), 0, "a round thump, then a breath that opens and goes"),
    "fire_plasmasmgs": ((20, 80), (35, 120), (250, 900), (10, 60), (0, 5), 0, "a bubble: a small hump of a note, gone in 100 ms"),
    "fire_pulsedmr": ((30, 110), (55, 170), (150, 700), (10, 80), (0, 4), 0, "a soft pum: round, low, nothing sweeping or buzzing"),
    "fire_railgun": ((60, 300), (130, 500), (150, 800), (35, 80), (0, 5), 0, "a rail struck with felt: a warm ring under 1 kHz"),
    "fire_arccannon": ((30, 150), (60, 210), (200, 1000), (25, 70), (0, 5), 0, "loose sparks behind a curtain, no steady buzz"),
    "turret_bullet": ((20, 60), (35, 80), (260, 800), (10, 40), (0, 4), 0, "wood block or cork: 300 to 700 Hz, gone in 60 ms"),
    "turret_heavy": ((60, 200), (120, 330), (100, 900), (40, 62), (3, 12), 0, "howitzer from 100 m: 60 to 200 Hz"),
    "turret_shell": ((60, 200), (120, 300), (100, 900), (40, 62), (3, 12), 0, "mortar: foomp at 100 to 200 Hz"),
    "turret_arc": ((60, 160), (90, 230), (300, 1800), (20, 45), (3, 14), (130, 165), "small transformer spark"),
    "turret_rail": ((60, 250), (120, 400), (300, 1800), (20, 50), (3, 14), 0, "twanged ruler"),
    "turret_frost": ((40, 300), (150, 480), (300, 1800), (10, 40), (3, 14), 0, "a breath and two glasses"),
    "turret_flame": ((90, 260), (180, 480), (150, 900), (25, 50), (1, 9), 0, "gas lighting up")}
def far(x):
    e = np.sqrt(np.convolve(mono(x) ** 2, np.ones(384) / 384, "same")); e = 20 * np.log10(e / e.max() + 1e-6); i = int(e.argmax()); return [int(1000 * (np.nonzero(e > v)[0][-1]) / R) for v in (-10, -20)] + [int(1000 * i / R)]
def centre(x, a, b): y = mono(x)[int(a * R):int(b * R)]; y = pad(y * np.hanning(len(y)), 8192); p = np.abs(np.fft.rfft(y)) ** 2; f = np.fft.rfftfreq(8192, 1 / R); m = (f > 40) & (f < 16000); return int((f * p)[m].sum() / (p[m].sum() + 1e-12))
def beats(x, lo=30, hi=200):
    """How many times a second it growls, and how deep (dB between hill and valley)."""
    e = lp(np.abs(hp(mono(x), 250)), 260); e = e - lp(e, 20); p = np.abs(np.fft.rfft(e * np.hanning(len(e)), 65536)); f = np.fft.rfftfreq(65536, 1 / R); m = (f > lo) & (f < hi); return round(float(f[m][p[m].argmax()]), 1)
def ready(n): import glob; t = TARGETS[n]; return [load(q)[:, 0] for q in sorted(glob.glob(os.path.join(OUT, t["dir"], n + ".wav")) + glob.glob(os.path.join(OUT, t["dir"], n + "_[0-9].wav")))]
def table(want=""):
    print("%-21s %2s %5s %5s %5s %4s | %5s %5s %5s | %3s %3s %3s %3s %3s | %s" % ("", "n", "sec", "-10ms", "-20ms", "peak", "c0", "c60", "c200", "sub", "low", "mid", "2-6", "air", "growl"))
    for n in ALL:
        if want not in n: continue
        xs = ready(n); x = xs[0]; a, b, pk = far(x); s = 100 * np.mean([shares(y) for y in xs], 0); c = [centre(x, 0, .03), centre(x, .05, .09), centre(x, .18, .26) if len(x) > .26 * R else 0]; bt = beats(x); w = SHOULD.get(n); o = []
        if w:
            for nm, v, lim in (("-10", a, w[0]), ("-20", b, w[1]), ("start", c[0], w[2]), ("low", s[1], w[3]), ("high", s[3] + s[4], w[4])) + ((("growl", bt, w[5]),) if w[5] else ()):
                if not lim[0] <= v <= lim[1]: o.append("%s %.0f not in %d-%d" % (nm, v, *lim))
        print("%-21s %2d %5.2f %5d %5d %4d | %5d %5d %5d | %3.0f %3.0f %3.0f %3.0f %3.0f | %5.0f %s" % (n, len(xs), len(x) / R, a, b, pk, *c, *s, bt, ("OK  " + w[6] if not o else "!! " + ", ".join(o)) if w else ""))
def crowd(n, rate, sec=2.0, gap=.0, seed=5, frame=1 / 60, jit=.05, cap=5, wob=(.97, 1.05)):
    """The game's own way of playing it: whole frames, random takes and pitches, no more voices than allowed."""
    g = rng(seed); xs = ready(n); y = np.zeros(int((sec + 1.5) * R)); t = 0.0; ends = []; last = -1; heard = -9.0; m = 0
    while t < sec:
        at = np.ceil(t / frame) * frame; t += 1 / rate if rate < 900 else frame
        if at - heard < gap - 1e-6: continue
        heard = at; ends = [e for e in ends if e > at]
        if len(ends) >= cap: ends.pop(0)
        k = g.integers(len(xs)); k = (k + 1) % len(xs) if k == last else k; last = k; p = g.uniform(*wob) * (1 + g.uniform(-jit, jit)); x = xs[k]; q = np.interp(np.arange(0, len(x) - 1, p), np.arange(len(x)), x); i = int(at * R); q = q[:len(y) - i]; y[i:i + len(q)] += q; ends.append(at + len(q) / R); m += 1
    return y[:int((sec + .3) * R)], m / sec
def depth(y, a=.4, b=1.8): """Hill to valley of the loudness, 10 ms steps."""; e = np.sqrt(np.convolve(y ** 2, np.ones(480) / 480, "same"))[int(a * R):int(b * R)]; return 20 * np.log10(np.percentile(e, 95) / (np.percentile(e, 5) + 1e-9))
PLAY = {"fire_minigun": (18, 0, .02), "fire_laserchain": (20, 0, .02), "fire_plasmasmgs": (18, 0, .02), "fire_pulsedmr": (5.2, 0, .02), "fire_arccannon": (6, 0, .02), "fire_railgun": (1.45, 0, .02), "fire_rocketpod": (2.2, 0, .02), "fire_grenadelauncher": (1.8, 0, .02),
    "turret_bullet": (999, .06, .05), "turret_flame": (999, .15, .05), "turret_arc": (999, .06, .05), "turret_frost": (999, .06, .05), "turret_laser": (999, .3, .05), "turret_shell": (12, .07, .05), "turret_rail": (999, .06, .04)}
def stack(want=""):
    print("%-21s %5s %6s %6s %6s | %4s %4s %4s | %s" % ("played as in the game", "per s", "one", "crowd", "peak", "<150", "2-6k", ">6k", "hill to valley dB, growl"))
    for n, (rate, gap, jit) in PLAY.items():
        if want not in n: continue
        y, m = crowd(n, rate, gap=gap, jit=jit, cap=3 if n in ("turret_shell", "turret_rail") else 5, wob=(.97, 1.05) if n[0] == "f" else (.94, 1.07)); f = np.fft.rfftfreq(len(y), 1 / R); p = np.abs(np.fft.rfft(y)) ** 2; s = lambda a, b: 100 * p[(f >= a) & (f < b)].sum() / p.sum()
        print("%-21s %5.1f %6.1f %6.1f %6.1f | %4.0f %4.0f %4.1f | %.1f, %.0f" % (n, m, short_loud(ready(n)[0]), loud(y[:2 * R]), dbfs(y), s(0, 150), s(2000, 6000), s(6000, 24000), depth(y), beats(y, 55, 200)))
def ear(x):
    """What is left of a sound in a crowded head: 24 bands by 14 moments."""
    x = mono(x) / (np.abs(x).max() + 1e-9); f, t, z = listen.stft(np.pad(x, 512), R, nperseg=1024, noverlap=768, nfft=2048); p = np.abs(z) ** 2; e = np.geomspace(60, 14000, 25); b = np.array([p[(f >= u) & (f < max(v, u + 24))].sum(0) for u, v in zip(e, e[1:])]); w = np.array([0, 8, 16, 28, 44, 64, 90, 120, 160, 210, 280, 400, 600, 900]) / 1000
    b = np.array([np.interp(w, t, r, right=0) for r in b]); return np.clip(10 * np.log10(b / b.max() + 1e-6), -45, 0).ravel()
def blind():
    """Every take is taken out and has to be recognised by its brothers. Then the two families that are nearest to each other."""
    F = {n: [ear(x) for x in ready(n)] for n in ALL if TARGETS[n]["n"] > 1}; ok = tot = 0; rms = lambda a, b: np.sqrt(((a - b) ** 2).mean())
    for n in F:
        for i, a in enumerate(F[n]):
            who = min(((rms(a, b), m) for m in F for j, b in enumerate(F[m]) if (m, j) != (n, i)))[1]; tot += 1; ok += who == n
            if who != n: print("   %s_%d taken for %s" % (n, i + 1, who))
    print("blind test: %d of %d takes named right" % (ok, tot)); one = {n: np.mean(F[n], 0) for n in F}; near = sorted((rms(one[a], one[b]), a, b) for a in one for b in one if a < b)[:5]; own = np.mean([rms(a, one[n]) for n in F for a in F[n]]); print("nearest pairs (dB apart; takes of one family are %.1f): " % own + "; ".join("%s ~ %s %.1f" % (a, b, d) for d, a, b in near))
def seams():
    for n in ALL:
        if TARGETS[n]["loop"]:
            x = ready(n)[0]; e = np.array([np.sqrt((x[i:i + R // 10] ** 2).mean()) for i in range(0, len(x) - R // 10 + 1, R // 10)]); z = np.concatenate([x, x])[len(x) - 24000:len(x) + 24000]; q = np.abs(np.diff(z)); print("%-20s %.1f s, seam %s, step over the seam %.2f of the usual largest, loudness moves %.1f dB, crest %.1f" % (n, len(x) / R, listen.seam(x), q[23990:24010].max() / np.percentile(q, 99.9), 20 * np.log10(e.max() / e.min()), 20 * np.log10(np.abs(x).max() / x.std())))
if __name__ == "__main__":
    a = sys.argv[1:] + [""]
    if a[0] == "table": table(a[1])
    elif a[0] == "stack": stack(a[1]); seams(); blind()
    else: make(a[0])
