"""The player's guns, round two. Real powder and real metal at the front, a cartoon gesture behind it.
Every gun is one word said with the mouth. Built the same way each time, like in a studio:
  snap (1 to 8 ms of powder) + body (a falling tone pushed into a tube) + breath (noise under a moving filter), both spoken through
  a vowel (mouth) + metal (the mechanism, late and separate) -> glue (saturate, squeeze, shape) -> yard (one short shared space).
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
def full(x, v=.42):
    """Turned up until its loudest 40 ms reach v (rms): what sticks out above is then shaved off by the tape."""
    n = min(len(x), int(.04 * R)); c = np.cumsum(np.concatenate([[0], x ** 2])); return x * v / (np.sqrt((c[n:] - c[:-n]).max() / n) + 1e-9)
def weigh(x):
    """Share of the energy below 250, 250 to 2000 and above 2000 Hz."""
    p = np.abs(np.fft.rfft(x, 32768)) ** 2; f = np.fft.rfftfreq(32768, 1 / R); s = p.sum() + 1e-20; return p[f < 250].sum() / s, p[(f >= 250) & (f < 2000)].sum() / s, p[f >= 2000].sum() / s
def glue(x, drive=2.2, lo=.45, hi=.12, thr=-16, ratio=5.0, rel=.05, soft=-5.0, bottom=48, most=12, fat=.42, lean=4.0):
    """The press: tube, squeeze, tone, limit. The two shelves turn themselves until lo and hi (shares of the energy below 250 and above
    2000 Hz) are met, so every take of a gun has the same colour. lean: dB it sinks in 100 ms, so that the front stays the loudest. soft takes 3 to 5 kHz down, where a thousand shots would hurt."""
    x = hp(norm(x), bottom, 2); x = tube(x, drive, .1); x = comp(x, thr, ratio, .002, rel, 5); x = eq(x, "peak", 3900, soft, .7); a = b = 0.0
    for _ in range(5):
        y = limit(tape(full(eq(eq(x, "low", 230, a, .7), "high", 2600, b, .6), fat), 1.4), -1.5, .001, .04) * amp(-lean * 10 * np.arange(len(x)) / R); l, m, h = weigh(y); mid = 1 - lo - hi
        a = np.clip(a + 8 * np.log10(lo / mid * m / (l + 1e-9)), -most, most); b = np.clip(b + 8 * np.log10(hi / mid * m / (h + 1e-9)), -most, most)
    return y
def cut(x, d, b=.012): return fade(pad(x, int(d * R)), .0002, b)
def near(g, v, by=.015): return v * g.uniform(1 - by, 1 + by)

# ---------------------------------------------------------------- the guns
def pistol(g, k):
    """ "BOP-tk": lips open, a round o, lips shut, and the slide says tk."""
    d = .13; p = near(g, 1.0); f = fall(d, 430 * p, 138 * p, .016); e = stay(d, .050, .013, sag=.1)
    x = body(d, 430 * p, 138 * p, .016, .050, .013, 2.6) + throat(f, e) * .8 + breath(g, d, 5200, 700, .014, .034, .016) * .9
    x = mouth(x, [(0, 560, 1050, 2300), (.03, 560, 980, 2200), (.065, 330, 700, 2000)], .62, 6)
    x = layer((0, x), (0, snap(g, 2.2), .8)); x = yard(glue(x, 2.4, .42, .13), .15, .8, .15)
    tk = metal(g, SMALL, .030, .06, .4, ((.011, .7),)) * .20 + pad(clunk(g, 700, 380, .03), int(.06 * R)) * .13
    return cut(layer((0, x), (near(g, .088, .04), tk)), .215, .04)
def revolvers(g, k):
    """ "KAPOW": a hard k, then a wide a that closes to ow. The pitch falls all the way."""
    d = .25; p = near(g, 1.0); f = fall(d, 520 * p, 98 * p, .045, .18)
    x = body(d, 520 * p, 98 * p, .045, .095, .040, 2.8, late=.18) * .9 + throat(f, stay(d, .11, .035), .82, 12) * 1.3 + breath(g, d, 7000, 420, .040, .05, .04) * .9
    x = mouth(x, [(0, 850, 1450, 2500), (.05, 780, 1200, 2400), (.15, 360, 700, 2100)], .72, 7)
    x = layer((.013, x), (.013, snap(g, 3.2), .9), (0, metal(g, STEEL, .02, .03, .4), .45), (0, snap(g, .8, 1200), .5))
    return cut(yard(glue(x, 2.6, .40, .13, lean=6.5), .15, 1.1, .2), .28, .03)
def magnum(g, k):
    """ "BOOMM-ka": a big o that hums behind closed lips, then the drum turns with a clunk."""
    d = .34; p = near(g, 1.0); f = fall(d, 300 * p, 72 * p, .045, .15)
    x = body(d, 300 * p, 72 * p, .045, .100, .065, 3.4, .35, late=.15) * 1.1 + throat(f, stay(d, .12, .06), .8, 12) * .8 + breath(g, d, 6500, 300, .035, .075, .055) * 1.3
    x = mouth(x, [(0, 680, 1050, 2300), (.05, 520, 850, 2200), (.16, 260, 560, 1900)], .55, 5)
    x = layer((0, x), (0, snap(g, 6.0, 500), 1.1)); x = yard(glue(x, 3.0, .50, .12, rel=.09), .16, 1.5, .26, 2000)
    ka = chunk(g, HEAVY, .06, (380, 170), .7, 1.0, bounce=((.016, .5),)) * .20
    return cut(layer((0, x), (near(g, .275, .03), ka)), .42, .04)
def autopistol(g, k):
    """ "pap": a tiny flat pistol, three in one breath: pa-pa-pap."""
    d = .09; p = near(g, 1.0); f = fall(d, 620 * p, 205 * p, .010)
    x = body(d, 620 * p, 205 * p, .010, .032, .009, 2.4) + throat(f, stay(d, .032, .008), .7) * .8 + breath(g, d, 6500, 1000, .010, .022, .010) * .9
    x = mouth(x, [(0, 850, 1400, 2500), (.03, 780, 1250, 2400), (.05, 480, 900, 2200)], .65, 6)
    x = layer((0, x), (0, snap(g, 1.6), .8)); return cut(yard(glue(x, 2.3, .34, .14), .16, .7, .12), .150, .04)
def pump(g, k):
    """ "CHOOM ... ka-chak": a sh in front, a long round oo; the slide goes back at 0.20 s and home at 0.38 s, as the hands do."""
    d = .24; p = near(g, 1.0); f = fall(d, 250 * p, 80 * p, .03)
    x = body(d, 250 * p, 80 * p, .030, .075, .040, 3.0, .3) + throat(f, stay(d, .08, .04), .7) * .6 + breath(g, d, 9000, 420, .035, .080, .035, .8) * 1.7
    x = mouth(x, [(0, 480, 1500, 2400), (.03, 430, 950, 2300), (.12, 320, 680, 2100)], .5, 5)
    x = layer((0, x), (0, snap(g, 9.0, 600), 1.2)); x = yard(glue(x, 2.9, .45, .16), .17, 1.4, .24, 2200)
    slide = lambda up: norm(svf(white(.07, g), curve([(0, 900 if up else 1700), (.07, 1900 if up else 900)], .07), 2.0, "band") * np.sin(np.linspace(0, np.pi, int(.07 * R))) ** 2)
    ka = chunk(g, HEAVY, .05, (430, 230), .7, .9); chak = chunk(g, STEEL, .06, (520, 180), 1.0, 1.0, bounce=((.013, .6),))
    return cut(layer((0, x), (.145, slide(True), .06), (near(g, .205, .02), ka, .24), (.315, slide(False), .06), (near(g, .375, .02), chak, .30)), .50, .04)
def doublebarrel(g, k):
    """ "KRA-BOOM": two barrels a blink apart, the second far bigger. The widest noise and the deepest fall."""
    d = .40; p = near(g, 1.0); gap = near(g, .033, .05); f = fall(d, 330 * p, 60 * p, .05, .15)
    kra = mouth(body(.06, 520 * p, 170 * p, .012, .020, .008, 2.6) + breath(g, .06, 8000, 1500, .02, .018, .009) * 1.4, [(0, 850, 1500, 2500), (.06, 800, 1400, 2500)], .6)
    x = body(d, 330 * p, 60 * p, .045, .090, .055, 3.6, .4, late=.15) * 1.15 + throat(f, stay(d, .1, .06), .82, 14) * .7 + breath(g, d, 8000, 300, .055, .10, .065, .8) * 1.8
    x = mouth(x, [(0, 740, 1200, 2400), (.06, 560, 920, 2300), (.2, 300, 600, 2000)], .5, 4)
    y = glue(x + pad(snap(g, 9.0, 450), len(x)) * 1.2, 3.2, .54, .15, rel=.08, lean=5.5); z = glue(kra + pad(snap(g, 3.0), len(kra)) * .8, 2.4, .3, .2)
    return cut(yard(layer((0, z), (gap, y, .78)), .20, 1.9, .32, 1900), .56, .09)
def autoflak(g, k):
    """ "DOONK": a cork in an iron pipe. One hollow note, almost no hiss, and a nk where the bolt closes."""
    d = .2; p = near(g, 1.0, .012); f = fall(d, 250 * p, 147 * p, .020)
    x = body(d, 250 * p, 147 * p, .020, .080, .022, 2.6, .5) * 1.1 + throat(f, stay(d, .08, .02), .6, 6) * .7 + breath(g, d, 3000, 420, .022, .05, .03) * .8
    pipe = modal(layer((0, mallet(1.5, .8, g)), (.0, fade(white(.012, g), .0002, .01), .02)), np.array([294, 587, 893, 1210]) * p, [.16, .12, .08, .05], [1, .8, .5, .3], d)
    x = mouth(x + norm(pipe) * .9, [(0, 420, 900, 2200), (.05, 330, 760, 2100), (.12, 300, 640, 2000)], .55, 6)
    x = layer((0, x), (0, snap(g, 4.0, 500, 7500), 1.0)); x = yard(glue(x, 2.6, .45, .08, soft=-6, lean=9), .12, 1.2, .18, 1700)
    nk = chunk(g, HEAVY, .05, (600, 300), .6, 1.0) * .24
    return cut(layer((0, x), (near(g, .120, .03), nk)), .27, .04)
def scrapsmg(g, k):
    """ "b-r-rap": a tin can with a motor in it. Three quick knocks 21 ms apart, each a step higher: the only gun that climbs."""
    p = near(g, 1.0, .012); parts = []
    for j, (s, f0, f1, a) in enumerate(((0, 330, 150, 1.0), (.021, 380, 185, .80), (.042, 520, 240, .85))):
        s = s and near(g, s, .03); d = .024 if j < 2 else .034; hold = .009 if j < 2 else .017
        x = body(d, f0 * p, f1 * p, .006, hold, .004, 2.8, .5) + throat(fall(d, f0 * p, f1 * p, .006), stay(d, hold, .004), .8, 9) * .8 + breath(g, d, 5200, 1300, .008, hold, .004) * .8
        x = mouth(x, [(0, 620 + 90 * j, 1150 + 120 * j, 2300), (d, 560 + 90 * j, 1100 + 120 * j, 2300)], .65, 6)
        parts.append((s, layer((0, x), (0, snap(g, 1.6 if j == 0 else .8, 800, 8000), .8 if j == 0 else .5), (0, metal(g, TIN, .020, .03, .4), .45)), a))
    y = glue(layer(*parts), 2.2, .38, .12, thr=-10, ratio=3, soft=-6, fat=.36)
    return cut(yard(y, .16, .7, .10), .135, .04)
def vector(g, k):
    """ "zip": a zipper tooth: the noise runs UP while the little body runs down, over before you know it."""
    d = .055; p = near(g, 1.0, .01); c = curve([(0, 650), (.008, 700), (.036, 2300), (.055, 2400)], d) * p
    up = svf(svf(white(d, g) * 2, c, 3.0, "band"), c, 2.0, "band") * np.interp(T(d), [0, .006, .030, .038, .055], [.15, .5, 1, .1, 0]); up = norm(up) * .62
    x = body(d, 480 * p, 200 * p, .007, .017, .007, 2.2); x = layer((0, x), (0, snap(g, 1.1, 900), .75))
    return cut(yard(layer((0, glue(x, 2.0, .42, .12, soft=-4)), (0, up)), .15, .6, .09), .095, .03)
def carbine(g, k):
    """ "TAK-tuk": dry and square, a flat a, then the bolt a fifth lower."""
    d = .11; p = near(g, 1.0); f = fall(d, 460 * p, 112 * p, .013)
    x = body(d, 460 * p, 112 * p, .013, .034, .010, 3.0, .35) + throat(f, stay(d, .034, .008), .8, 12) * .8 + breath(g, d, 9500, 1200, .012, .030, .009) * 1.3
    x = mouth(x, [(0, 900, 1650, 2600), (.03, 800, 1400, 2500), (.06, 500, 1000, 2300)], .6, 5)
    x = layer((0, x), (0, snap(g, 3.5, 600), 1.1)); x = yard(glue(x, 2.8, .40, .17), .13, .8, .13)
    tuk = chunk(g, HEAVY, .03, (330, 165), 1.0, .5, d=.05) * .30
    return cut(layer((0, x), (near(g, .064, .03), tuk)), .175, .04)
def marksman(g, k):
    """ "KRACK-owww": a whip, then a hollow ow that slides down behind it."""
    d = .42; p = near(g, 1.0); t = T(d)
    x = body(d, 640 * p, 104 * p, .020, .060, .025, 3.0, .3) * 1.2 + breath(g, d, 9500, 1100, .014, .035, .015) * 1.4
    x = mouth(x, [(0, 900, 1600, 2600), (.05, 800, 1300, 2500), (.1, 500, 900, 2300)], .5, 5)
    x = glue(layer((0, x), (0, snap(g, 4.5, 700, 11000), 1.25)), 2.8, .54, .16, rel=.05)
    f = fall(d, 520 * p, 147 * p, .13); e = np.clip((t - .015) / .035, 0, 1) * 10 ** (-3 * t / .62)
    ow = mouth(throat(f, e, .85, 14) + breath(g, d, 2600, 500, .12, .1, .15) * e * .5, [(0, 850, 1300, 2500), (.12, 640, 980, 2300), (.35, 320, 620, 2100)], .85, 7)
    return cut(yard(layer((0, x), (0, tube(norm(ow), 1.8), .31)), .18, 1.7, .32, 2600), .46, .08)
def sniper(g, k):
    """ "KRAAKK-oooomm": the whip, a chest full of o, and the shot rolls away between the canyon walls."""
    d = .5; p = near(g, 1.0); L = 1.05; n = int(L * R); f = fall(d, 420 * p, 56 * p, .055, .1)
    x = body(d, 420 * p, 56 * p, .055, .120, .075, 3.8, .4, late=.1) * 1.1 + throat(f, stay(d, .11, .06), .85, 16) * .8 + breath(g, d, 11000, 400, .050, .10, .06, .8) * 1.8
    x = mouth(x, [(0, 950, 1650, 2600), (.06, 780, 1200, 2400), (.2, 380, 720, 2100)], .5, 5)
    x = glue(layer((0, x), (0, snap(g, 10.0, 500, 11000), 1.4)), 3.2, .48, .16, rel=.08)
    src = lp(x[:int(.14 * R)], 1300, 2); roll = np.zeros(n)
    for s, a, c in ((.20, 1.0, 1200), (.38, .62, 850), (.58, .36, 600), (.79, .2, 450)):
        w = lp(fftconvolve(src, white(.10, g) * np.hanning(int(.10 * R)) * .06), c, 2); i = int(near(g, s, .02) * R); m = min(n - i, len(w)); roll[i:i + m] += (norm(w) * a)[:m]
    om = mouth(throat(fall(L, 170 * p, 73.4 * p, .2), np.clip(T(L) / .1, 0, 1) * 10 ** (-3 * T(L) / 1.3), .72, 8), [(0, 480, 800, 2200), (1.05, 280, 540, 2000)], .7, 6)
    return cut(layer((0, yard(x, .16, 2.2, .4, 2000)), (0, tube(roll * .8 + norm(om) * .35, 1.6), .40)), L, .25)

# ---------------------------------------------------------------- seasoning under every gun
def crack(g, k):
    """ "tk!": only a dry edge, no body: it sits on top of a shot."""
    return fade(eq(hp(tube(snap(g, 2.4, 1100, 9000, .22) + svf(snap(g, 5, 900, 5000, .1), 1500, 1.5, 'band') * .8, 5.0), 500), 'peak', 3900, -9, .6)[:int(.042 * R)], .0002, .012)
def thump(g, k):
    """ "bmp": a fist on a mattress."""
    p = near(g, 1.0); return cut(glue(layer((0, body(.2, 210 * p, 78 * p, .018, .05, .05, 2.6, .4)), (0, lp(snap(g, 4, 200, 1500), 900), .5)), 2.2), .24, .06)
def sub(g, k):
    """ "BHOOMM": the floor drops. Rounded, with an octave on top so that a laptop hears it too."""
    p = near(g, 1.0); d = .52; f = fall(d, 150 * p, 49 * p, .06); x = tube(tone(f, .2) * stay(d, .12, .17, .002) + .35 * tone(f * 2, .3) * stay(d, .1, .13, .002), 2.6)
    return cut(glue(layer((0, x), (0, breath(g, .3, 900, 160, .05, .08, .08), .5)), 2.0, bottom=40), .56, .15)
def gbody(g, k):
    """ "bup": the plain middle of a shot, for whoever wants to put one under something."""
    d = .14; p = near(g, 1.0); x = mouth(body(d, 330 * p, 120 * p, .018, .05, .025, 2.5) + breath(g, d, 2600, 500, .02, .035, .025) * .9, [(0, 480, 950, 2300), (.09, 340, 700, 2100)], .5)
    return cut(yard(glue(layer((0, x), (0, snap(g, 2, 500, 6000), .5)), 2.2), .1, .8, .1), .17, .04)
def ricochet(g, k):
    """ "tk-pyeww": a chip off a stone, then a small spinning thing flies away."""
    d = .24; t = T(d); up = k % 2; f0 = [1480, 1320, 1660, 1175][k % 4]; f = f0 * np.exp(-t / .20) * (1 + .10 * np.exp(-t / .02)); spin = 1 + .035 * np.sin(2 * np.pi * np.cumsum(46 - 60 * t) / R)
    y = tube(tone(f * spin, .2) * (.72 + .28 * np.sin(2 * np.pi * np.cumsum(46 - 60 * t) / R)), 1.5) * .5 + svf(white(d, g), f * 1.0, 7, "band") * 1.4
    y = y * np.clip(t / .006, 0, 1) * 10 ** (-3 * t / .30); return cut(yard(layer((.007, y, .8), (0, chunk(g, SMALL, .02, (900, 500), .4, 1.0, d=.04), .6)), .15, 1.0, .12), .27, .06)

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
