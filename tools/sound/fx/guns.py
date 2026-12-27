"""The player's guns, round three: soft, because they never stop shooting.
Every gun is still one word said with the mouth, but said quietly. Built the same way each time:
  knock (a round falling tone) + air (a puff of noise under a closing lid), both spoken through a vowel (mouth)
  -> soften (hardly any press, few highs) -> yard (one short shared space) + part (the mechanism, late, small and dull).
    python tools/sound/fx/guns.py [filter]      writes build/sound/out/sfx"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *

# ---------------------------------------------------------------- the bench
def fall(d, f0, f1, tau, late=0.0):
    """A pitch that drops from f0 and lands on f1. late: it sinks that share further by the end."""
    t = T(d); return (f1 + (f0 - f1) * np.exp(-t / tau)) * (1 - late * t / d)
def tone(f, tri=.25): p = 2 * np.pi * np.cumsum(f) / R; return np.sin(p) - tri * np.sin(3 * p) / 3 + tri * .5 * np.sin(2 * p)
def stay(d, hold, rel, a=.0004, sag=.25):
    """The toon envelope: full at once, stays fat for hold, then gone. sag: how far it sinks while it holds."""
    t = T(d); e = np.minimum(1, t / a) * (1 - sag * np.minimum(1, t / max(hold, 1e-4))); return e * np.where(t > hold, np.exp(-((np.maximum(0, t - hold)) / rel) ** 1.3), 1)
def body(d, f0, f1, tau, hold, rel, drive=2.5, tri=.25, late=0.0): return tube(tone(fall(d, f0, f1, tau, late), tri) * stay(d, hold, rel), drive, .18)
def throat(f, e, bright=.75, n=9):
    """The same falling tone with a stack of harmonics, each weaker by bright: raw stuff for mouth(). Never used naked."""
    p = 2 * np.pi * np.cumsum(f) / R; return sum(bright ** k * np.sin((k + 1) * p + .7 * k * k) * (f * (k + 1) < 5000) for k in range(n)) * e * .6
def snap(g, ms=3.0, lo=700, hi=9500, tail=.25):
    """Powder: a front as steep as one sample, a few ms of dense noise, a little spray after it."""
    d = .05; t = T(d); x = white(d, g) * 3; e = np.exp(-t / (ms / 1000)) + tail * np.exp(-t / (ms / 1000 * 4)); e[0] = 1; x[:12] = np.abs(x[:12]).clip(.8, 1.6) * np.linspace(1, .4, 12)
    return tube(lp(hp(x * e, lo, 2), hi, 2), 1.6)
def breath(g, d, c0, c1, tau, hold, rel, q=.9, lo=120):
    """The blast itself: noise whose lid closes from c0 to c1 Hz."""
    x = hp(white(d, g) * .6 + pink(d, g) * .9, lo, 1); return svf(x, fall(d, c0, c1, tau), q) * stay(d, hold, rel, sag=.35)
def mouth(x, path, mix=.6, q=5.0, tilt=(1.0, .8, .3)):
    """Speak it: three resonances that travel. path = [(seconds, F1, F2, F3), ...]."""
    n = len(x); tt = T(n / R)[:n]; ts = [p[0] for p in path]; y = np.zeros(n)
    for k, a in enumerate(tilt): y += svf(x, np.interp(tt, ts, [p[k + 1] for p in path]), q * (1 + .25 * k), "band") * a * 2.2
    return x * (1 - mix) + y * mix
def metal(g, freqs, t60, d=.09, ms=.5, bounce=(), hard=.6, tick=.35):
    """A steel part that lands: inharmonic, short, and it bounces if told: ((seconds, how hard), ...)."""
    f = np.array(freqs) * g.uniform(.985, 1.015); hit = np.zeros(int(d * R)); 
    for s, a in ((0, 1.0),) + tuple(bounce): m = mallet(ms, hard, g); i = int(s * g.uniform(.93, 1.07) * R); hit[i:i + len(m)] += m * a
    k = np.arange(len(f)); y = modal(hit, f, t60 * (f[0] / f) ** .6, (.8 ** k) * g.uniform(.85, 1.15, len(f)), d); y /= np.abs(y).max() + 1e-9; m = min(len(y), int(.012 * R)); y[:m] += snap(g, .5, 2600, 12000, .3)[:m] * tick
    return fade(tube(y * 1.2, 2.0), .0001, .012)
def clunk(g, f0=420, f1=190, d=.05, hard=.5):
    """Weight under a piece of metal: a tiny drum, so that a click becomes a chunk."""
    return body(d, f0, f1, .006, d * .2, d * .3, 1.8) * .8 + fade(lp(white(d, g), 1800) * perc(d, .0003, .03) * hard * 2, .0002, .01)
def chunk(g, freqs, t60=.05, low=(420, 190), w=.8, ring=1.0, **k): return layer((0, clunk(g, *low), w), (.0004, metal(g, freqs, t60, **k), ring * .75))
STEEL = (1180, 1730, 2290, 3420, 7100, 8650); SMALL = (1620, 2210, 7300, 9100); HEAVY = (610, 940, 1390, 2050, 3300, 7000); TIN = (760, 1130, 1490, 2380, 7600)
_yards = {}
def yard(x, mix=.15, size=1.0, d=.2, dark=2600):
    """The one place where all guns are fired: walls of the village yard, near ones first, each echo darker than the last."""
    key = (size, d, dark)
    if key not in _yards:
        g = rng(77); n = int(d * R); t = np.arange(n) / R; h = np.zeros(n)
        for ms, a in ((11, .8), (19, -.6), (31, .55), (47, -.4), (68, .3), (97, .22)):
            i = int(ms * size * R / 1000)
            if i < n: h[i] += a
        y = svf(h * 6 + white(d, g) * 1.1 * np.clip(t / (.02 * size), 0, 1) * 10 ** (-3 * t / d), dark * np.exp(-t / d * 1.6) + 250, .6); _yards[key] = hp(y, 110) / np.sqrt((y ** 2).sum())
    w = fftconvolve(x, _yards[key]); w[:len(x)] = w[:len(x)] * mix + x; w[len(x):] *= mix; return w
def norm(x, p=1.0): return x / (np.abs(x).max() + 1e-9) * p
def weigh(x):
    """Share of the energy below 250, 250 to 2000 and above 2000 Hz."""
    p = np.abs(np.fft.rfft(x, 32768)) ** 2; f = np.fft.rfftfreq(32768, 1 / R); s = p.sum() + 1e-20; return p[f < 250].sum() / s, p[(f >= 250) & (f < 2000)].sum() / s, p[f >= 2000].sum() / s
def cut(x, d, b=.012): return fade(pad(x, int(d * R)), .0002, b)
def near(g, v, by=.015): return v * g.uniform(1 - by, 1 + by)

# ---------------------------------------------------------------- the soft bench: guns are heard thousands of times, so nothing here has an edge
def swell(d, hold, rel, a=.0035, sag=.5):
    """A push instead of a hit: it swells in a few ms, sinks while it holds, then lets go."""
    t = T(d); return np.sin(np.pi / 2 * np.minimum(1, t / a)) ** 2 * (1 - sag * np.minimum(1, t / hold)) * np.where(t > hold, np.exp(-(np.maximum(0, t - hold) / rel) ** 1.2), 1)
def knock(d, f0, f1, tau, hold, rel, a=.0035, harm=(1, .3, .1), late=0.0):
    """The round body: few partials, and the pitch never stands still long enough to whistle."""
    p = 2 * np.pi * np.cumsum(fall(d, f0, f1, tau, late)) / R; return norm(sum(h * np.sin((k + 1) * p + .4) for k, h in enumerate(harm)) * swell(d, hold, rel, a))
def air(g, d, c0, c1, tau, hold, rel, a=.004, lo=140):
    """The puff: noise under a closing lid."""
    return norm(lp(svf(hp(white(d, g) * .6 + pink(d, g) * .9, lo, 1), fall(d, c0, c1, tau), .6), 8000, 1) * swell(d, hold, rel, a))
def part(g, freqs, low, w=.9, top=2600, d=.07, t60=.03, **k):
    """The mechanism, heard through a glove."""
    return fade(lp(chunk(g, freqs, t60, low, w, .55, d=d, tick=.1, hard=.3, **k), top, 2), .002, .015)
def soften(x, lo=.4, hi=.035, drive=1.2, bottom=65):
    """Barely any press, no limiter: two shelves turn until lo and hi (shares of the energy below 250 and above 2000 Hz) are met, so all takes have one colour."""
    x = eq(hp(tube(norm(x), drive, .05), bottom, 2), "peak", 3700, -4, .7); a = b = 0.0; mid = 1 - lo - hi
    for _ in range(12):
        y = eq(eq(x, "low", 230, a, .7), "high", 2300, b, .6); l, m, h = weigh(y)
        a = np.clip(a + 7 * np.log10(lo / mid * m / (l + 1e-9)), -9, 9); b = np.clip(b + 7 * np.log10(hi / mid * m / (h + 1e-9)), -15, 14)
    return norm(y)
def done_soft(x, d, b=.04, a=.0025): return fade(pad(x, int(d * R)), a, b)
def step_up(g, k, n, by=.014): """Each take sits a little higher or lower, so that no single note stands in the air."""; return 1 + ((k * 3) % n - (n - 1) / 2) * by * 2 / (n - 1) + g.uniform(-.004, .004)

# ---------------------------------------------------------------- the guns
def pistol(g, k):
    """ "bop-tk": lips open, a round o, lips shut, and far behind it the slide."""
    d = .13; p = step_up(g, k, 6, 0.03); x = knock(d, 350 * p, 145 * p, .018, .030, .026) + air(g, d, 2600, 520, .018, .022, .026) * .75
    x = soften(mouth(x, [(0, 560, 1050, 2200), (.03, 540, 960, 2100), (.065, 330, 700, 1900)], .4, 3), 0.42, 0.038)
    return done_soft(layer((0, yard(x, .10, .8, .12, 1600)), (near(g, .082, .04), part(g, SMALL, (640, 380)), .055)), .18)
def revolvers(g, k):
    """ "pow": a wide a that closes to ow. The pitch falls all the way."""
    d = .22; p = step_up(g, k, 6, 0.03); x = knock(d, 430 * p, 105 * p, .045, .055, .050, .0035, (1, .4, .18, .07), .15) + air(g, d, 3000, 380, .035, .035, .045) * .75
    x = soften(mouth(x, [(0, 800, 1350, 2300), (.05, 720, 1120, 2200), (.15, 360, 700, 1900)], .5, 3.5), 0.33, 0.046)
    return done_soft(yard(x, .11, 1.1, .16, 1600), .25, .05)
def magnum(g, k):
    """ "boomm-ka": a big o behind closed lips, then the drum turns with a soft clunk."""
    d = .32; p = step_up(g, k, 4); x = knock(d, 270 * p, 78 * p, .045, .080, .065, .0045, (1, .45, .2, .08), .12) + air(g, d, 2600, 280, .035, .050, .060, .0045) * .9
    x = soften(mouth(x, [(0, 640, 1000, 2100), (.05, 500, 820, 2000), (.16, 280, 560, 1800)], .4, 3), 0.50, 0.050)
    return done_soft(layer((0, yard(x, .13, 1.5, .24, 1400)), (near(g, .260, .03), part(g, HEAVY, (380, 170), d=.09, t60=.045), .10)), .40, .06)
def autopistol(g, k):
    """ "pup": small and flat, three in one breath: pu-pu-pup."""
    d = .09; p = step_up(g, k, 6, 0.05); x = knock(d, 500 * p, 215 * p, .012, .018, .018, .003) + air(g, d, 2700, 700, .012, .012, .018, .003) * .7
    x = soften(mouth(x, [(0, 760, 1250, 2300), (.03, 700, 1130, 2200), (.05, 480, 900, 2000)], .45, 3), 0.22, 0.040)
    return done_soft(yard(x, .08, .7, .08, 1500), .115, .035)
def pump(g, k):
    """ "choom ... ka-chak": a soft sh in front, a long round oo; the slide goes back at 0.20 s and home at 0.38 s, as the hands do."""
    d = .24; p = step_up(g, k, 5); x = knock(d, 235 * p, 84 * p, .032, .035, .052, .004, (1, .4, .16)) * .9 + air(g, d, 3600, 380, .032, .035, .045, .0035) * 1.25
    x = soften(mouth(x, [(0, 480, 1350, 2200), (.03, 430, 950, 2100), (.12, 320, 680, 1900)], .4, 3), 0.40, 0.062)
    slide = lambda up: norm(svf(white(.08, g), curve([(0, 700 if up else 1300), (.08, 1400 if up else 700)], .08), 1.5, "band") * np.sin(np.linspace(0, np.pi, int(.08 * R))) ** 2)
    return done_soft(layer((0, yard(x, .13, 1.4, .22, 1500)), (.140, slide(True), .035), (near(g, .205, .02), part(g, HEAVY, (430, 230)), .11), (.310, slide(False), .035), (near(g, .375, .02), part(g, STEEL, (480, 180), 1.0, d=.09, t60=.04), .14)), .50, .05)
def doublebarrel(g, k):
    """ "bra-BOOM": two barrels a blink apart, the second far bigger: the widest puff and the deepest fall."""
    d = .40; p = step_up(g, k, 5); gap = near(g, .024, .04)
    bra = soften(mouth(knock(.07, 420 * p, 180 * p, .014, .016, .013) + air(g, .07, 3400, 800, .02, .014, .014) * .9, [(0, 760, 1300, 2300), (.07, 700, 1200, 2200)], .4, 3), .3, .05)
    x = knock(d, 290 * p, 66 * p, .045, .030, .072, .004, (1, .5, .25, .1), .12) + air(g, d, 3600, 270, .045, .030, .060, .004) * 1.2
    x = soften(mouth(x, [(0, 680, 1100, 2200), (.06, 540, 880, 2100), (.2, 300, 600, 1900)], .4, 3), .52, .06)
    return done_soft(yard(layer((0, bra, .42), (gap, x)), .15, 1.9, .30, 1400), .54, .10)
def autoflak(g, k):
    """ "doonk": a cork in a pipe full of cloth. Hollow, but it sinks and is gone before the note can ring."""
    d = .2; p = step_up(g, k, 5, .025); x = knock(d, 265 * p, 132 * p, .040, .045, .034, .004, (1, .12, .35, .05, .1)) + air(g, d, 2000, 380, .022, .035, .035) * .8
    x = soften(mouth(x, [(0, 420, 900, 2000), (.05, 340, 760, 1900), (.12, 300, 640, 1800)], .4, 3.5), 0.46, 0.022)
    return done_soft(layer((0, yard(x, .10, 1.2, .16, 1300)), (near(g, .120, .03), part(g, HEAVY, (560, 300)), .09)), .24, .05)
def scrapsmg(g, k):
    """ "b-dup": a tin can with a motor in it. A knock and its small, higher shadow: the only gun that climbs. It used to be three hard knocks a shot."""
    p = step_up(g, k, 8, 0.05); d = .10
    x = knock(d, 300 * p, 165 * p, .012, .016, .014, .003, (1, .35, .2)) + air(g, d, 2400, 700, .012, .012, .015, .003) * .7
    y = knock(.06, 380 * p, 240 * p, .012, .012, .012, .004, (1, .35, .2)) + air(g, .06, 2200, 900, .012, .010, .012) * .6
    x = mouth(layer((0, x), (near(g, .027, .03), y, .42)), [(0, 620, 1150, 2200), (.03, 720, 1300, 2300), (.10, 640, 1150, 2200)], .45, 3.5)
    return done_soft(layer((0, yard(soften(x, 0.28, 0.040), .08, .7, .08, 1500)), (.002, lp(part(g, TIN, (420, 300), .3), 2200), .05)), .115, .035)
def vector(g, k):
    """ "fip": a zipper tooth in a pocket: the puff runs up a little while the small body runs down."""
    d = .07; p = step_up(g, k, 8, 0.055); c = curve([(0, 600), (.008, 700), (.034, 1500), (d, 1600)], d) * p
    up = norm(svf(white(d, g) * 2, c, 1.3, "band") * np.interp(T(d), [0, .005, .020, .036, d], [0, .7, 1, .25, 0]))
    x = knock(d, 430 * p, 215 * p, .012, .012, .012, .003, (1, .25, .08)) + air(g, d, 2200, 800, .01, .010, .012, .003) * .4 + up * .38
    return done_soft(yard(soften(x, 0.20, 0.040), .07, .6, .07, 1500), .085, .03)
def carbine(g, k):
    """ "tok-tuk": dry and square, then the bolt a fifth lower."""
    d = .11; p = step_up(g, k, 8, 0.05); x = knock(d, 390 * p, 125 * p, .015, .022, .019, .003, (1, .45, .22, .1)) + air(g, d, 3000, 650, .013, .018, .018, .003) * .85
    x = soften(mouth(x, [(0, 820, 1450, 2300), (.03, 740, 1280, 2200), (.06, 480, 950, 2000)], .45, 3), 0.32, 0.047)
    return done_soft(layer((0, yard(x, .09, .8, .10, 1500)), (near(g, .062, .03), part(g, HEAVY, (330, 165), 1.0, d=.05), .11)), .145, .04)
def marksman(g, k):
    """ "tock-ohhh": a round knock, and a breath of ow that slides away behind it."""
    d = .36; p = step_up(g, k, 4); t = T(d); x = knock(d, 500 * p, 108 * p, .024, .040, .034, .0032, (1, .4, .2, .08)) + air(g, d, 3400, 600, .018, .028, .028, .0035) * .95
    x = soften(mouth(x, [(0, 820, 1400, 2300), (.05, 700, 1150, 2200), (.1, 460, 850, 2000)], .42, 3), 0.44, 0.055)
    e = np.clip((t - .02) / .05, 0, 1) * 10 ** (-3 * t / .50); ow = mouth(throat(fall(d, 400 * p, 130 * p, .13), e, .6, 6) * .35 + breath(g, d, 1500, 380, .12, .1, .15) * e * 1.6, [(0, 800, 1200, 2200), (.12, 600, 920, 2100), (.35, 320, 620, 1900)], .6, 3)
    return done_soft(yard(layer((0, x), (0, norm(ow), .13)), .14, 1.7, .28, 1600), .42, .10)
def sniper(g, k):
    """ "KROOMM-oooomm": a chest full of o, and the shot rolls away between the canyon walls, dull and far."""
    d = .45; p = step_up(g, k, 4); L = .98; n = int(L * R); x = knock(d, 340 * p, 62 * p, .055, .050, .085, .0045, (1, .5, .28, .12, .05), .1) + air(g, d, 4200, 320, .040, .035, .060, .004) * 1.15
    x = soften(mouth(x, [(0, 820, 1400, 2300), (.06, 700, 1080, 2200), (.2, 380, 720, 1900)], .42, 3), .48, .065, 1.4)
    src = lp(x[:int(.14 * R)], 1000, 2); roll = np.zeros(n)
    for s, a, c in ((.18, 1.0, 900), (.36, .60, 650), (.55, .34, 480), (.74, .18, 380)):
        w = lp(fftconvolve(src, white(.12, g) * np.hanning(int(.12 * R)) * .06), c, 2); i = int(near(g, s, .02) * R); m = min(n - i, len(w)); roll[i:i + m] += (norm(w) * a)[:m]
    return done_soft(layer((0, yard(x, .14, 2.2, .36, 1300)), (0, roll, .20)), L, .25)

# ---------------------------------------------------------------- seasoning under every gun
def crack(g, k):
    """ "tp": a finger on a cardboard box: a dry edge for a shot, without the needle."""
    p = step_up(g, k, 4); d = .042; return done_soft(soften(air(g, d, 2600, 1100, .008, .006, .009, .003, 400) + knock(d, 900 * p, 520 * p, .006, .005, .007, .003) * .35, .08, .05), d, .015, .003)
def thump(g, k):
    """ "bmp": a fist on a mattress."""
    p = step_up(g, k, 4); return done_soft(soften(knock(.22, 200 * p, 80 * p, .022, .045, .045, .0045, (1, .35, .12)) + air(g, .22, 900, 250, .02, .03, .035, .0045) * .4, .72, .002), .23, .06)
def sub(g, k):
    """ "bhoomm": the floor sinks. Rounded, with an octave on top so that a laptop hears it too."""
    p = step_up(g, k, 3); d = .5; return done_soft(soften(knock(d, 140 * p, 51 * p, .06, .10, .15, .005, (1, .5, .22, .1)) + air(g, d, 700, 160, .05, .07, .08, .005, 60) * .35, .78, .0003, 1.4, 42), .54, .15)
def gbody(g, k):
    """ "bup": the plain middle of a shot, for whoever wants to put one under something."""
    d = .14; p = step_up(g, k, 4); x = mouth(knock(d, 300 * p, 125 * p, .020, .035, .028) + air(g, d, 1900, 450, .02, .025, .028) * .7, [(0, 480, 950, 2100), (.09, 340, 700, 1900)], .4, 3)
    return done_soft(yard(soften(x, 0.42, 0.030), .08, .8, .1, 1500), .165, .04)
def ricochet(g, k):
    """ "tk-pheww": a chip off a stone, then a small thing tumbles away: more wind than whistle."""
    d = .22; t = T(d); f0 = [980, 880, 1080, 800][k % 4]; f = f0 * np.exp(-t / .16) * (1 + .10 * np.exp(-t / .02)); ph = 2 * np.pi * np.cumsum(38 - 50 * t) / R
    y = norm(svf(white(d, g), f, 3.0, "band")) + tone(f * (1 + .04 * np.sin(ph)), .1) * .16; y = y * (.78 + .22 * np.sin(ph)) * np.sin(np.pi / 2 * np.clip(t / .008, 0, 1)) ** 2 * 10 ** (-3 * t / .26)
    return done_soft(yard(soften(layer((.005, lp(y, 2600), .8), (0, part(g, SMALL, (760, 460), .7, d=.04, t60=.015), .45)), .06, .008), .10, 1.0, .10, 1500), .25, .06)

# ---------------------------------------------------------------- hands
MAG = (840, 1270, 1810, 2300, 7200)
def rub(g, d, f0, f1, q=2.0): return norm(svf(white(d, g) * (1 + 1.5 * (wander(d, 90, g) ** 2)), curve([(0, f0), (d, f1)], d), q, "band") * np.sin(np.linspace(0, np.pi, int(round(d * R)))) ** 1.5)
def step(g, kind):
    """The words of a reload. Each has its own pitch, so that the hands can be followed without looking."""
    if kind == "out": return layer((0, chunk(g, SMALL, .03, (700, 420), .4, .9), .8), (.012, rub(g, .10, 1900, 750), .40), (.09, clunk(g, 300, 200), .3))
    if kind == "in": return layer((0, rub(g, .06, 700, 1500), .30), (.055, chunk(g, MAG, .055, (420, 165), 1.1, .9, bounce=((.012, .5),)), 1.0))
    if kind == "slap": return layer((0, fade(lp(white(.04, g), 1500) * perc(.04, .0004, .03), .0002, .01), 2.2), (0, clunk(g, 300, 140), .9))
    if kind == "back": return layer((0, rub(g, .05, 900, 1800), .35), (.045, chunk(g, STEEL, .04, (520, 290), .7, 1.0), .85))
    if kind == "home": return layer((0, rub(g, .03, 1700, 900), .3), (.022, chunk(g, STEEL, .07, (460, 155), 1.2, 1.0, bounce=((.014, .55),)), 1.1))
    if kind == "shell": return layer((0, rub(g, .035, 1000, 1700), .25), (.03, body(.06, 640, 360, .008, .014, .012, 1.8), .6), (.032, metal(g, (1010, 1540, 2120, 7400), .05, .07, .4), .5))
def stretch(x, k): return np.interp(np.arange(int(len(x) * k)) / k, np.arange(len(x)), x)
def story(g, d, steps, size=1.0, press=2.0):
    """Clear steps with room between them. steps = [(when it lands, word, how loud), ...]. size: big parts sound lower."""
    lead = {"out": 0, "in": .055, "slap": 0, "back": .045, "home": .022, "shell": .03}; x = layer((d - .001, np.zeros(48)), *[(max(0, near(g, s, .008) - lead[w] * size), stretch(step(g, w), size), a) for s, w, a in steps])
    return cut(yard(limit(eq(tube(norm(x), press), "high", 2300, 6, .7), -1.5, .001, .04), .10, .9, .12), d, .05)
def reload_smg(g, k):
    """ "tk-shh ... CHOK ... ka-CHAK". Lands with the hands: out at 0.16 of the way, in at 0.63, the bolt at 0.76 and 0.85."""
    return story(g, 1.05, [(.165, "out", .75), (.665, "in", 1.0), (.80, "back", .7), (.893, "home", 1.0)], .86)
def reload_rifle(g, k):
    """The same story, longer arms: a slap under the magazine before the bolt."""
    return story(g, 1.3, [(.20, "out", .8), (.815, "in", 1.0), (.905, "slap", .7), (1.0, "back", .75), (1.105, "home", 1.1)], 1.12)
def reload_shotgun(g, k):
    """ "tup .. tup .. tup .. ka-CHAK": three shells, each a little higher, then the slide."""
    x = [(s, "shell", a) for s, a in ((.288, .75), (.564, .82), (.84, .9))]; return story(g, 1.2, x + [(.965, "back", .75), (1.055, "home", 1.1)])
def reload_sidearm(g, k): """ "tk-shh . CHOK . tchk": small and quick."""; return story(g, .95, [(.12, "out", .7), (.50, "in", .95), (.70, "home", .9)], .74)
def done(g, k):
    """ "chk-ting": ready. A bolt and one small A over it, the note the whole game leans on."""
    ring = modal(mallet(.7, .2, g), [880, 1760, 2420, 7050], [.28, .14, .07, .05], [1, .35, .2, .12], .3)
    return cut(yard(layer((0, chunk(g, STEEL, .04, (480, 200), .9, .8, bounce=((.012, .4),))), (.03, norm(ring), .40)), .10, .9, .12), .32, .08)
def dry(g, k):
    """ "tik-k": the hammer falls on nothing."""
    return cut(layer((0, metal(g, SMALL, .022, .05, .3), .8), (0, clunk(g, 900, 520, .025), .6), (.026, metal(g, STEEL, .02, .04, .3), .3)), .085, .015)
def swap(g, k):
    """ "fwp-chk": cloth and strap, then it sits in the hand."""
    return cut(yard(layer((0, rub(g, .11, 500, 1500, 1.2), .55), (.012, rub(g, .08, 260, 420, 1.5), .5), (.105, chunk(g, MAG, .035, (420, 220), 1.0, .8, bounce=((.018, .45),)), .9)), .08, .8, .1), .25, .05)

ALL = dict(fire_pistol=(pistol, 6), fire_revolvers=(revolvers, 6), fire_magnum=(magnum, 4), fire_autopistol=(autopistol, 6), fire_pump=(pump, 5), fire_doublebarrel=(doublebarrel, 5), fire_autoflak=(autoflak, 5),
    fire_scrapsmg=(scrapsmg, 8), fire_vector=(vector, 8), fire_carbine=(carbine, 8), fire_marksman=(marksman, 4), fire_sniper=(sniper, 4),
    gun_crack=(crack, 4), gun_thump=(thump, 4), gun_sub=(sub, 3), gun_body=(gbody, 4), gun_ricochet=(ricochet, 4),
    reload_smg=(reload_smg, 3), reload_rifle=(reload_rifle, 3), reload_shotgun=(reload_shotgun, 3), reload_sidearm=(reload_sidearm, 3), reload_done=(done, 1), dry_fire=(dry, 3), weapon_swap=(swap, 4))
if __name__ == "__main__":
    want = sys.argv[1] if len(sys.argv) > 1 else ""
    for name, (fn, n) in ALL.items():
        if want in name: takes(name, fn, n); print(name)
