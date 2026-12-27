"""The soft pass, group guns: everything the player's own hands and hits say. See tools/sound/SOFT.md for the rule.
Every shot is one round knock and one puff of air, and nothing else unless the gun needs it to be known (the pump's slide, the sniper's echo).
Guns fall in pitch, kills rise: so the two can be told apart when both happen seventeen times a second.
    python tools/sound/soft/guns.py [filter]       writes build/sound/soft/sfx
    python tools/sound/soft/guns.py check [filter] game files and new files side by side, in numbers
    python tools/sound/soft/guns.py who            how far every gun is from its nearest neighbour
    python tools/sound/soft/guns.py stack          seconds of real fire, before and after"""
import glob, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
import listen
from fx import guns as G, heavy as H
NEW = os.path.join(ROOT, "build", "sound", "soft", "sfx"); OLD = os.path.join(ROOT, "assets", "audio", "sfx")

# ---------------------------------------------------------------- the finish: one rule for all
def share(x, a, b):
    n = max(len(x), 65536); p = np.abs(np.fft.rfft(x, n)) ** 2; f = np.fft.rfftfreq(n, 1 / R); return p[(f >= a) & (f < b)].sum() / (p.sum() + 1e-20)
def env(x): return np.sqrt(np.convolve(x ** 2, np.ones(240) / 240, "same"))
def gone(x): """Seconds until it stays 20 dB under its loudest."""; e = env(x); return np.nonzero(e > e.max() * .1)[0][-1] / R
def colour(x, top=.02, low=.12):
    """Turn a shelf down until the share of 2 to 6 kHz, and one until the share below 80 Hz, is small enough."""
    y = x
    for db in np.arange(0, -30, -1.5):
        y = eq(x, "high", 1700, db, .6)
        if share(y, 2000, 6000) <= top: break
    x = lp(y, 7000, 1)
    for f in np.arange(40, 130, 6):
        y = hp(x, f, 2)
        if share(y, 0, 80) <= low: break
    return y
def shorter(x, t20):
    """Let it die sooner, without a corner: a steeper and steeper fade from the loudest moment on."""
    t = np.arange(len(x)) / R; t0 = np.argmax(env(x)) / R; y = x
    for s in range(0, 400, 4):
        y = x * amp(-s * 5 * np.maximum(0, t - t0) / (1 + .01 / np.maximum(1e-6, t - t0)))
        if gone(y) <= t20: break
    return y
def finish(x, d, t20=None, a=.004, top=.02, low=.12):
    x = colour(mono(x), top, low); x = shorter(x, t20) if t20 else x; return fade(pad(x, int(round(d * R))), a, min(.06, d * .3))
def laps(fn, x): """A loop, filtered without a seam: three laps, keep the middle one."""; n = len(x); return fn(np.concatenate([x, x, x]))[n:2 * n]

# ---------------------------------------------------------------- the shot
def shot(g, d, f, tau, hold, rel, lid, wind=.6, harm=(1, .25, .08), a=.004):
    """f: the pitch falls from, to. lid: the puff closes from, to (Hz). wind: how much puff."""
    return G.knock(d, f[0], f[1], tau, hold, rel, a, harm) + wind * G.air(g, d, lid[0] * 1.5, lid[1] * 1.15, tau, hold * .8, rel, a)
def step(g, k, n, by):
    """Each take at its own height, evenly spread and out of order. (step_up of fx/guns.py gives 3 and 6 takes only one or two heights.)"""
    m = {3: 2, 4: 3, 5: 2, 6: 5, 8: 3}[n]; return 1 + ((k * m) % n - (n - 1) / 2) * by * 2 / (n - 1) + g.uniform(-.004, .004)
def tok(g, freqs, t60, gains, d, ms=4):
    """Something small, struck with felt: pure tones that swell in a few ms and die. (A modelled mallet leaves a shove in front of it that is only a click.)"""
    return G.norm(sum(a * np.sin(2 * np.pi * f * T(d) + g.uniform(-.5, .5)) * np.sin(np.pi / 2 * np.minimum(1, T(d) * 1000 / ms)) ** 2 * 10 ** (-3 * T(d) / t) for f, t, a in zip(freqs, t60, gains)))
def chunk(g, f, d=.09): """A gloved hand puts a heavy part home."""; return G.norm(shot(g, d, (f * 1.5, f * .8), .010, .010, .016, (1500, 500), .7))

def pistol(g, k): p = step(g, k, 6, .03); return shot(g, .13, (340 * p, 155 * p), .018, .026, .024, (1700, 480))
def revolvers(g, k): p = step(g, k, 6, .03); return shot(g, .2, (400 * p, 118 * p), .040, .040, .040, (1900, 400), .65, (1, .35, .14))
def magnum(g, k): p = step(g, k, 4, .02); return shot(g, .3, (265 * p, 96 * p), .042, .055, .052, (1700, 300), .75, (1, .4, .16))
def autopistol(g, k): p = step(g, k, 6, .045); return shot(g, .1, (460 * p, 235 * p), .014, .018, .018, (1600, 600), .6)
def pump(g, k):
    """A wide soft "choom", then the hands: back at 0.205 s, home at 0.375 s, on the marks of the animation."""
    p = step(g, k, 5, .02); x = G.norm(shot(g, .3, (235 * p, 92 * p), .034, .036, .046, (2100, 320), 1.1, (1, .35, .12)))
    return layer((0, x), (G.near(g, .205, .02), chunk(g, 330), .13), (G.near(g, .375, .02), chunk(g, 235), .17))
def doublebarrel(g, k):
    """Two barrels a blink apart; the second is the big one."""
    p = step(g, k, 5, .02); return layer((0, G.norm(shot(g, .07, (380 * p, 190 * p), .014, .012, .013, (1800, 700), .7)), .6), (.006, G.norm(shot(g, .34, (235 * p, 86 * p), .042, .026, .070, (1900, 330), 1.7, (1, .42, .18)))))
def autoflak(g, k): p = step(g, k, 5, .025); return shot(g, .2, (262 * p, 138 * p), .040, .048, .036, (1200, 380), .5, (1, .1, .3, .03, .07))
def scrapsmg(g, k):
    """A knock and its small, higher shadow: "b-dup"."""
    p = step(g, k, 8, .045); return layer((0, G.norm(shot(g, .1, (320 * p, 195 * p), .012, .013, .013, (2000, 750), .7, (1, .45, .25)))), (G.near(g, .026, .03), G.norm(shot(g, .06, (400 * p, 270 * p), .012, .010, .011, (1800, 900), .5)), .5))
def vector(g, k): """Mostly air: a small puff with a small body."""; p = step(g, k, 8, .05); return shot(g, .08, (400 * p, 225 * p), .014, .016, .016, (1700, 850), 1.25, (1, .18, .04))
def carbine(g, k):
    p = step(g, k, 8, .045); return layer((0, G.norm(shot(g, .11, (370 * p, 142 * p), .015, .018, .018, (1900, 550), .7, (1, .38, .16)))), (G.near(g, .058, .03), chunk(g, 200, .05), .10))
def marksman(g, k):
    """A round knock, and a breath that slides away behind it."""
    p = step(g, k, 4, .02); d = .38; e = np.clip((T(d) - .02) / .05, 0, 1) * 10 ** (-3 * T(d) / .45)
    return layer((0, G.norm(shot(g, d, (440 * p, 116 * p), .025, .034, .034, (2000, 480), .75, (1, .36, .15)))), (0, G.norm(svf(white(d, g), G.fall(d, 1000, 330, .12), .8, "band") * e), .12))
def sniper(g, k):
    """The deepest fall of all, and two dull answers from the canyon."""
    p = step(g, k, 4, .02); L = .96; x = G.norm(shot(g, .42, (340 * p, 80 * p), .055, .046, .074, (2300, 260), .7, (1, .42, .2, .07)))
    src = lp(x[:int(.14 * R)], 800, 2); echo = lambda s: G.norm(fftconvolve(src, white(.14, g) * np.hanning(int(.14 * R))))
    return pad(layer((0, x), (G.near(g, .17, .02), echo(0), .16), (G.near(g, .36, .02), lp(echo(1), 500), .07)), L * R)
def minigun(g, k): p = step(g, k, 8, .045); return shot(g, .2, (285 * p, 200 * p), .018, .014, .028, (1300, 520), 1.05, (1, .12, .02), .006)
def laserchain(g, k):
    """The old "pyu", a third lower, with less of the whistle on top."""
    d = .22; p = step(g, k, 8, .06); f = H.go([(0, 760 * p), (.02, 590 * p), (.06, 390 * p), (d, 300 * p)]); return H.unit(H.osc(f, (1, .14, .02)) * perc(d, .005, .12)) + .6 * H.unit(H.osc(f * .5, (1, .1)) * perc(d, .006, .15)) + .15 * G.air(g, d, 1100, 600, .02, .02, .02)

# ---------------------------------------------------------------- under every shot
def crack(g, k): p = step(g, k, 4, .03); return G.air(g, .042, 1500, 800, .008, .006, .008, .003, 300) + .5 * G.knock(.042, 620 * p, 420 * p, .006, .006, .007, .003)
def thump(g, k): p = step(g, k, 4, .02); return shot(g, .2, (200 * p, 108 * p), .020, .028, .032, (700, 250), .3, (1, .4, .15))
def sub(g, k): p = step(g, k, 3, .02); return shot(g, .4, (165 * p, 88 * p), .030, .036, .036, (500, 200), .25, (1, .5, .2, .08), .006)
def gbody(g, k): p = step(g, k, 4, .025); return shot(g, .15, (290 * p, 140 * p), .020, .028, .024, (1300, 420), .55)

# ---------------------------------------------------------------- what the shot does over there
def flesh(g, k): """ "pat": a hand on a cushion."""; p = step(g, k, 6, .05); return shot(g, .09, (290 * p, 165 * p), .014, .015, .017, (1100, 450), .9, (1, .2, .05), .003)
def armor(g, k):
    """A pot under a blanket: it says no, but quietly."""
    p = step(g, k, 6, .05); d = .32; return .8 * tok(g, np.array([402, 684, 962]) * p * g.uniform(.98, 1.02, 3), [.19, .13, .08], np.array([1, .5, .2]) * g.uniform(.6, 1.4, 3), d) + .5 * G.norm(shot(g, d, (260 * p, 160 * p), .012, .012, .015, (1200, 500), .6, a=.003))
def head(g, k):
    """A woodblock on D, the note of the whole game."""
    d = .2; p = 1 + (k - 2) * .002; return tok(g, np.array([587.3, 587.3 * (2.0, 1.5, 1.99, 1.51, 2.01)[k % 5]]) * p, [.18, .08], [1, .22], d) + .4 * G.norm(shot(g, d, (330, 210), .010, .008, .012, (1400, 600), .5, a=.003))
def confirm(g, k): """ "tk" on F: the game itself moves it up the scale, so every take has exactly this note."""; return tok(g, [698.5, 1397], [.11, .04], [1, .10 + .06 * k], .06) + (.12 + .05 * k) * G.air(g, .06, 900, 500, .01, .006, .008, .003)
def bubble(d, f0, f1, tau, hold, rel, a=.004, h=.12): return G.knock(d, f0, f1, tau, hold, rel, a, (1, h, .02))
def kpop(g, k): """ "bip": a bubble. It goes up where the guns go down."""; p = step(g, k, 8, .10); return bubble(.14, 330 * p, 590 * p, .030, .018, .018) + .3 * G.air(g, .14, 1000, 500, .012, .008, .012)
def kbig(g, k): """ "bwop": a big one, with a small one after it."""; p = step(g, k, 4, .06); return layer((0, bubble(.34, 165 * p, 330 * p, .060, .050, .045, .005, .25) + .35 * G.air(g, .34, 900, 300, .03, .03, .04)), (G.near(g, .085, .1), bubble(.12, 330 * p, 560 * p, .03, .016, .018), .22))
def kcrowd(g, k): """A handful of beans at once: one soft pat and a spill of bubbles."""; p = step(g, k, 3, .03); return layer((0, G.norm(shot(g, .34, (230 * p, 120 * p), .030, .036, .036, (1000, 300), .6))), *[(.012 + .020 * i + g.uniform(0, .010), bubble(.1, f * p, f * 1.7 * p, .03, .014, .016), .34 * .86 ** i) for i, f in enumerate(g.permutation([260, 300, 345, 400, 460]))])
def streak(g, k): """F, C, F: three soft wooden notes, the last one stays."""; n = lambda f, t: tok(g, [f, 2 * f, 3.9 * f], [t, t * .35, .04], [1, .12, .03], .7); return layer((0, n(349.2, .22), 1), (.05, n(523.3, .22), .5), (.15, n(698.5, .75), .62))

# ---------------------------------------------------------------- hands
def rdone(g, k): """Home, and a small A over it: ready."""; return layer((0, chunk(g, 240)), (.03, tok(g, [880, 1760], [.26, .08], [1, .1], .28), .30))
def dry(g, k): """ "tk-k": wood on wood, nothing in it."""; p = step(g, k, 3, .05); return layer((0, tok(g, np.array([560, 1040]) * p, [.05, .03], [1, .3], .08, 3)), (.026, tok(g, np.array([430, 800]) * p, [.04, .025], [1, .3], .05, 3), .35))
def swap(g, k): """The hand closes at once, the strap follows, then it sits."""; p = step(g, k, 4, .05); return layer((0, G.norm(shot(g, .1, (300 * p, 190 * p), .014, .014, .018, (1300, 500), 1.1))), (.02, G.rub(g, .10, 420, 900, 1.0), .22), (.105, chunk(g, 270 * p), .45))
def over_hot(g, k):
    """It sighs, breathes out, and ticks twice while it cools."""
    d = 1.4; f = H.go([(0, 294), (.1, 303), (.5, 165), (.7, 130)]); sigh = H.osc(f, (1, .4, .16, .06)) * H.db([(0, -20), (.012, 0), (.25, -4), (.7, -42)]); st = lp(H.puff(1.2, g, H.go([(0, 700), (.2, 1100), (1.2, 500)]), .7), 1800) * H.db([(0, -30), (.10, -3), (.18, 0), (.6, -9), (1.2, -44)])
    return layer((0, H.unit(sigh)), (.04, H.unit(st), .42), (.62, tok(g, [587, 1174], [.09, .03], [1, .1], .12), .13), (.86, tok(g, [698, 1397], [.09, .03], [1, .1], .12), .09), (d - .001, np.zeros(48)))

# ---------------------------------------------------------------- loops and the minigun's motor
def motor(f, air):
    """A fan more than an engine: a hum of few partials, and the barrels only shade it."""
    p = 2 * np.pi * np.cumsum(f) / R; x = sum(a * np.sin(h * p + h) for h, a in ((1, .7), (2, 1), (3, .35), (4, .16), (6, .05))); return x * (.92 + .08 * np.cos(p * 18 / 147)) + air * f / 147
def spin(g, k): return motor(np.full(R, 147.0), H.ring(R, g, 350, 1100, .3) * 1.5)
def spinup(g, k): d = .45; f = H.go([(0, 74), (.09, 95), (.2, 122), (.3, 142), (.36, 147), (d, 147)]); return motor(f, bp(white(d, g), 350, 1100, 1) * 2) * H.db([(0, -14), (.10, -6), (.30, 0), (.38, 0), (d, -9)])
def spindown(g, k): d = 1.0; f = H.go([(0, 147), (.25, 126), (.55, 98), (.8, 82), (d, 74)]); return motor(f, bp(white(d, g), 350, 1100, 1) * 2) * H.db([(0, -1), (.03, 0), (.5, -9), (.8, -24), (d, -46)])

# name: maker, takes, seconds of the file, ceiling for -20 dB, loudness, more for finish()
ONE = {
    "fire_vector": (vector, 8, .085, .055, -32), "fire_minigun": (minigun, 8, .22, .065, -32), "fire_plasmasmgs": (H.fire_plasmasmgs, 8, .13, .05, -32), "fire_laserchain": (laserchain, 8, .24, .06, -32),
    "fire_autopistol": (autopistol, 6, .115, .06, -31.2), "fire_scrapsmg": (scrapsmg, 8, .115, .065, -31.2), "fire_carbine": (carbine, 8, .145, .08, -31),
    "fire_arccannon": (H.fire_arccannon, 6, .23, .10, -30.6), "fire_pulsedmr": (H.fire_pulsedmr, 6, .20, .075, -30.6), "fire_pistol": (pistol, 6, .18, .085, -30.4), "fire_revolvers": (revolvers, 6, .25, .115, -30.4),
    "fire_autoflak": (autoflak, 5, .24, .115, -28.5), "fire_marksman": (marksman, 4, .42, .13, -28.5), "fire_magnum": (magnum, 4, .40, .17, -27.2), "fire_pump": (pump, 5, .50, .40, -27), "fire_doublebarrel": (doublebarrel, 5, .54, .2, -26.6),
    "fire_grenadelauncher": (H.fire_grenadelauncher, 5, .30, .10, -27), "fire_rocketpod": (H.fire_rocketpod, 4, 1.1, .32, -27), "fire_railgun": (H.fire_railgun, 3, .72, .16, -26.6), "fire_sniper": (sniper, 4, .98, .3, -26.4),
    "gun_crack": (crack, 4, .042, .025, -32, dict(a=.0025)), "gun_thump": (thump, 4, .23, .11, -31), "gun_sub": (sub, 3, .54, .118, -31, dict(a=.006, low=.2)), "gun_body": (gbody, 4, .165, .09, -30.6), "gun_ricochet": (G.ricochet, 4, .25, .10, -32),
    "hit_flesh": (flesh, 6, .095, .045, -31, dict(a=.0025)), "hit_armor": (armor, 6, .36, .11, -30.4, dict(a=.0025)), "hit_head": (head, 5, .20, .075, -27, dict(a=.0025)),
    "kill_pop": (kpop, 8, .15, .06, -32.5), "kill_pop_big": (kbig, 4, .36, .16, -27), "kill_confirm": (confirm, 3, .06, .035, -28, dict(a=.002)), "kill_crowd": (kcrowd, 3, .34, .14, -25), "kill_streak": (streak, 1, .85, .46, -25, dict(a=.0025)),
    "reload_done": (rdone, 1, .32, .104, -27), "dry_fire": (dry, 3, .085, .032, -28, dict(a=.002)), "weapon_swap": (swap, 4, .25, .146, -27.5), "overheat": (over_hot, 1, 1.4, 1.1, -25),
    "minigun_spinup": (spinup, 1, .45, None, -30.4, dict(a=.006)), "minigun_spindown": (spindown, 1, 1.0, None, -30.4, dict(a=.006))}
LOOPS = {"fire_flamethrower": (H.fire_flamethrower, 1500, -31), "fire_cryo": (H.fire_cryo, 1900, -31), "fire_acidhose": (H.fire_acidhose, 1700, -31), "minigun_spin": (spin, 1500, -33)}

def write(stem, x, lufs):
    x = x - x.mean() if stem in LOOPS else x; x = x * amp(lufs - short_loud(x)); assert np.isfinite(x).all() and dbfs(x) < -3, stem
    os.makedirs(NEW, exist_ok=True); g = np.random.default_rng(1).uniform(-1, 1, len(x)) / 32768; wavfile.write(os.path.join(NEW, stem + ".wav"), R, np.round((x + g * (np.abs(x) > 1e-5)) * 32767).astype(np.int16))
def make(want=""):
    for name, (fn, n, d, t20, lufs, *more) in ONE.items():
        if want in name:
            for k in range(n): write(name if n == 1 else "%s_%d" % (name, k + 1), finish(fn(rng(sum(map(ord, name)) * 100 + 7919 + k), k), d, t20, **(more[0] if more else {})), lufs)
    for name, (fn, lid, lufs) in LOOPS.items():
        if want in name:
            x = fn(rng(sum(map(ord, name)) * 100 + 7919), 0); write(name, laps(lambda v: colour(lp(v, lid, 1)), x), lufs)

# ---------------------------------------------------------------- numbers
def read(p): r, x = wavfile.read(p); assert r == R and x.ndim == 1; return x / 32768.
def files(folder, name): n = TARGETS[name]["n"]; return [read(os.path.join(folder, (name if n == 1 else "%s_%d" % (name, k + 1)) + ".wav")) for k in range(n)]
def alike(xs):
    """The most alike two takes: 1 is the same sound twice."""
    m = 0
    for i in range(len(xs)):
        for j in range(i): c = np.fft.irfft(np.fft.rfft(xs[i], 1 << 16) * np.conj(np.fft.rfft(xs[j], 1 << 16))); m = max(m, np.abs(c).max() / np.sqrt((xs[i] ** 2).sum() * (xs[j] ** 2).sum()))
    return m
def check(want=""):
    print("%-21s %-15s %-13s %-13s %-11s %-13s %-12s %-10s %s" % ("old > new", "loud", "2-6k %", "<80 %", "peak ms", "-20 dB ms", "spread dB", "alike", "peak dB"))
    for name in list(ONE) + list(LOOPS):
        if want not in name: continue
        o = []
        for f in (OLD, NEW):
            xs = files(f, name); l = [short_loud(x) for x in xs]; o.append((max(l), 100 * max(share(x, 2000, 6000) for x in xs), 100 * max(share(x, 0, 80) for x in xs), 1000 * max(np.argmax(env(x)) for x in xs) / R, 1000 * max(gone(x) for x in xs), max(l) - min(l), alike(xs), max(dbfs(x) for x in xs), len(xs[0]) / R, xs[0]))
        a, b = o; print("%-21s %5.1f > %5.1f  %4.1f > %4.1f  %4.1f > %4.1f  %3d > %3d  %4d > %4d  %.1f > %.1f  %.2f > %.2f  %.1f" % ((name,) + tuple(v for i in range(7) for v in (a[i], b[i])) + (b[7],)) + ("" if abs(a[8] - b[8]) < .001 else "  LENGTH %.3f > %.3f" % (a[8], b[8])) + ("  seam %s > %s" % (listen.seam(a[9]), listen.seam(b[9])) if name in LOOPS else ""))
def who():
    """Can the guns be told apart? For every gun: its centre of gravity, its length, and its nearest neighbour (dB between their spectra over time, louder or softer does not count)."""
    names = [n for n in ONE if n.startswith("fire_")]; edges = np.geomspace(90, 6000, 19)
    def face(x):
        x = pad(x, int(.3 * R)); m = []
        for a, b in ((0, .02), (.01, .05), (.04, .1), (.08, .3)): q = pad(x[int(a * R):int(b * R)] * np.hanning(int(b * R) - int(a * R)), 16384); P = np.abs(np.fft.rfft(q)) ** 2; f = np.fft.rfftfreq(16384, 1 / R); m.append([P[(f >= u) & (f < v)].sum() for u, v in zip(edges, edges[1:])])
        m = 10 * np.log10(np.array(m) / np.max(m) + 1e-4); return m
    for label, folder in (("old", OLD), ("new", NEW)):
        F = {n: np.mean([face(x) for x in files(folder, n)], 0) for n in names}; o = []
        for n in names:
            d, q = min((np.sqrt(((F[n] - F[v]) ** 2).mean()), v) for v in names if v != n); x = files(folder, n)[0]; P = np.abs(np.fft.rfft(x, 65536)) ** 2; f = np.fft.rfftfreq(65536, 1 / R); o.append("%-21s centre %4d Hz  %3d ms  nearest %-21s %.1f dB" % (n, (f * P).sum() / P.sum(), 1000 * gone(x), q, d))
        print(label, *o, sep="\n")
def stack():
    """Raw: every file as it is. Game: with the volumes of weapon_controller.gd (crack by heft, confirm -8, hits -4)."""
    KILLS = [("kill_pop", 17, 0), ("kill_confirm", 5, -8), ("hit_flesh", 4, -4)]
    for label, guns in (("minigun", [("fire_minigun", 18, 0), ("gun_crack", 18, -22), ("minigun_spin", 1, -4)]), ("vector", [("fire_vector", 16, 0), ("gun_crack", 16, -24)]), ("laserchain", [("fire_laserchain", 20, 0)]), ("carbine", [("fire_carbine", 8.5, 0), ("gun_crack", 8.5, -22)]), ("doublebarrel", [("fire_doublebarrel", 1.7, 0), ("gun_crack", 1.7, -17), ("gun_thump", 1.7, -15), ("gun_sub", 1.7, -13)])):
        for mode in ("raw", "game"):
            r = []
            for f in (OLD, NEW):
                for ks in ([], KILLS):
                    x = np.zeros(4 * R); g = rng(5)
                    for name, rate, vol in guns + ks:
                        xs = files(f, name); at = 0.0
                        while at < 3.9: y = xs[g.integers(len(xs))]; i = int(at * R); y = y[:len(x) - i]; x[i:i + len(y)] += y * amp(vol if mode == "game" else 0); at += (1 / rate) * (1 if name.startswith(("fire", "gun", "mini")) else g.uniform(.5, 1.5))
                    m = x[R:3 * R]; r.append("%5.1f LUFS peak %5.1f  2-6k %3.1f%%  <80 %3.1f%%" % (loud(m), dbfs(m), 100 * share(m, 2000, 6000), 100 * share(m, 0, 80)))
            print("%-12s %-4s gun alone  %s  >  %s\n%-17s with kills %s  >  %s" % (label, mode, r[0], r[2], "", r[1], r[3]))
if __name__ == "__main__":
    a = sys.argv[1:]; {"check": lambda: check(*a[1:2]), "stack": stack, "who": who}.get(a[0] if a else "", lambda: make(*a[:1]))()
