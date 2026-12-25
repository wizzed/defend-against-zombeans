"""The village: buttons, money, building, drones, travel. One material world: tin plate, wood, rubber.
Every sound is a word first; the word stands beside it. python tools/sound/fx/village.py [filter]"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
D4, F4, G4, A4, C5, D5, F5, G5, A5, C6, D6, F6, G6, A6, C7, D7 = (float(hz(m)) for m in (62, 65, 67, 69, 72, 74, 77, 79, 81, 84, 86, 89, 91, 93, 96, 98))

# ---- the workshop
def glide(pts, d): """A pitch gesture: straight lines in octaves."""; return np.exp(curve([(t, np.log(f)) for t, f in pts], d))
def turn(f): return 2 * np.pi * np.cumsum(f) / R
def fit(x, d, a=.0004, b=.03): return fade(pad(mono(x), int(d * R)), a, b)
def vowel(f, forms): """How much a mouth (or a tin box) lets through at pitch f. forms: (centre, width, weight), each may be a curve."""; return sum(w / (1 + ((f - c) / b) ** 2) for c, b, w in forms)
def sing(f, forms, tilt=1.0, top=5200, soft=0.0):
    """A sound with a pitch and a mouth: harmonics of a moving f weighted by moving vowels. tilt 1 = reed, 2 = rubber."""
    y = np.zeros(len(f)); p = turn(f)
    for k in range(1, int(top / f.min()) + 1): fk = k * f; y += np.sin(k * p + k * k * .7) * vowel(fk, forms) * k ** -tilt * np.clip((top - fk) / 900, 0, 1)
    return fade(y / (np.abs(y).max() + 1e-9), .0005, .02)
def thud(f0, f1, tau, t60, d, drive=2.5): """The cartoon body: a falling pitch, driven until small speakers can play it."""; t = T(d); return tube(np.sin(turn(f1 + (f0 - f1) * np.exp(-t / tau))) * perc(d, .0012, t60), drive)
def ring(f, ratios, t60s, gains, d, g, ms=.6, hard=.4, beat=.0016):
    """Something struck. Every mode is a close pair, as in all real metal: it shivers instead of whistling."""
    q = np.array(ratios) * f; r = q * (1 + beat * g.uniform(.6, 1.4, len(q))); w = np.array(gains, float); return modal(mallet(ms, hard, g), np.r_[q, r], np.r_[t60s, np.array(t60s) * .8], np.r_[w * .62, w * .38], d)
def tin(f, d, g, t=.12, ms=.35): return ring(f, (1, 1.51, 2.11, 2.74, 3.63), (t, t * .8, t * .55, t * .4, t * .25), (1, .85, .75, .45, .5), d, g, ms, .8)
def wood(f, d, g, t=.06, ms=.6): return ring(f, (1, 2.41, 4.1), (t, t * .5, t * .3), (1, .34, .12), d, g, ms, .6)
def bar(f, d, g, t=.6, ms=.4): """A chime bar over its tube."""; return ring(f, (.5, 1, 2, 2.756, 5.404), (t * .5, t, t * .4, t * .2, t * .08), (.18, 1, .34, .20, .22), d, g, ms, .2, .001)
def tick(lo, hi, ms, g):
    """The first contact: bite in lo..hi and a breath of air above 7 kHz, with the tender place between them left alone."""
    n = int(ms * R / 1000 * 6) + 48; e = np.exp(-np.arange(n) / (ms * R / 1000)); w = lambda: g.standard_normal(n) * e; return fade(norm(bp(w(), lo, hi, 2)) + .75 * norm(bp(w(), 7000, 12500, 2)), .00005, .0008)
def air(d, g, f, q, env): return svf(pink(d, g), f, q, "band") * env
def norm(x): return x / (np.abs(x).max() + 1e-9)
def glue(x, drive=1.8, thr=-14, ratio=3.0, rel=.05, shine=8.0):
    """Squeeze the layers into one thing, then light on it: a shelf from 1.6 kHz with a dip where it would hurt."""
    y = comp(tube(norm(x), drive, .08), thr, ratio, .002, rel, 3); return limit(hp(eq(eq(y, "high", 1700, shine, .7), "peak", 3900, -shine * .45, .9), 60), -1.5)
def space(x, mix, name="booth"): return mono(inroom(x, name, mix))

# ---- the interface
def ui_hover(g, k):   # "tp"
    f = 640 * (1 + .03 * (k - 1)); return fit(layer((0, wood(f, .05, g, .03, 1.6)), (0, tick(1200, 2600, .8, g), .10)), .05, .001, .015)
def ui_slider(g, k):   # "trk", one tooth of a wooden ratchet lifts and drops; at 0.7 to 0.85 speed it has to carry build_rotate and the countdown
    f = 760 * (1 + .025 * (k - 1)); return fit(glue(layer((0, wood(f * 1.22, .05, g, .02, .5), .6), (.012, wood(f, .045, g, .04, .7)), (.012, tin(f * 2.1, .04, g, .02), .35), (0, tick(1500, 3200, .7, g), .22)), 1.5), .055, .0004, .015)
def ui_click(g, k):   # "tok", the tin button goes in and its rubber catches it
    f = 1 + .03 * (k - 1); d = .1
    return fit(glue(layer((0, thud(980 * f, 430 * f, .007, .055, d, 1.8)), (0, wood(870 * f, d, g, .045, .7), .55), (0, tin(1330 * f, d, g, .05, .5), .28), (0, tick(1600, 3600, .7, g), .25), (.034, wood(1170 * f, .06, g, .025, .8), .17)), 1.7), .085, .0004, .025)
def _lid(g, up):
    a, b = (D4, D5) if up else (D5, D4); w = .13 if up else .10; d = .22; t = T(d); f = glide([(0, a), (w, b), (d, b)], d); m = curve([(0, 420 if up else 1500), (w, 1500 if up else 420), (d, 1500 if up else 420)], d)
    return sing(f, [(m, 260, 1.0), (400, 300, .5)], 1.2, 3800) * np.minimum(1, t / .008) * np.where(t < w, 1, np.exp(-(t - w) / .018))
def ui_open(g, k):   # "k-bwip-TIN!"
    return fit(space(glue(layer((0, tin(900, .1, g, .05), .55), (0, tick(1400, 3200, 1, g), .3), (.014, _lid(g, True), .42), (.135, bar(A5, .4, g, .30), .55), (.135, tin(1180, .2, g, .11), .35), (.135, wood(520, .1, g, .05), .5)), 1.5), .08), .42, .0005, .08)
def ui_close(g, k):   # "bwup-TOK", the same lid coming down
    return fit(space(glue(layer((0, tin(1180, .1, g, .05), .35), (.004, _lid(g, False), .42), (.105, thud(420, 190, .012, .09, .15, 1.8), .75), (.105, wood(520, .1, g, .06), .6), (.105, tin(900, .15, g, .08), .4), (.105, tick(1400, 3200, 1, g), .25)), 1.5), .08), .34, .0005, .07)
def ui_deny(g, k):   # "uh-uh", a small rubber man shakes his head
    def uh(f, w):
        d = w + .05; t = T(d); p = glide([(0, f * 1.10), (.03, f), (d, f * .90)], d) * (1 + .008 * wander(d, 25, g)); e = np.minimum(1, t / .006) * np.where(t < w, 1 - .3 * t / w, .7 * np.exp(-(t - w) / .012)); return sing(p, [(610, 130, 1.0), (1180, 170, .55), (2350, 260, .10)], .9, 3600) * e + tick(500, 1400, 2, g).sum() * 0
    return fit(space(glue(layer((0, uh(C5 / 2, .085)), (0, wood(330, .1, g, .05), .35), (.15, uh(A4 / 2, .12), .95), (.15, wood(262, .1, g, .05), .35)), 1.6), .05), .36, .0008, .05)
def ui_buy(g, k):   # "ka-CHING!" the drawer springs out, two bells, coins settle
    j = [(.20 + .055 * i + g.uniform(0, .02), ring(f, (1, 2.0, 5.1), (.14, .07, .04), (1, .35, .35), .2, g, .25), .24 - .03 * i) for i, f in enumerate((F6, A6, D6, G6))]
    return fit(space(glue(layer((0, thud(330, 150, .012, .08, .15, 2.2), .8), (0, tin(620, .15, g, .07), .5), (0, tick(1300, 3400, 1.2, g), .35), (.052, wood(700, .1, g, .04), .45), (.095, bar(D6, .8, g, .75, .5), .85), (.095, bar(A5, .8, g, .6, .6), .55), (.107, bar(F6, .7, g, .5, .5), .38), (.095, thud(260, 130, .015, .1, .2, 2.0), .5), (.095, tin(1050, .2, g, .1), .3), *j), 1.5, -12, 2.5), .10), .95, .0005, .2)
def ui_unlock(g, k):   # "klik... da-da-da-LIIING", a tin music box opens
    d = 1.25; t = T(d); up = [(.055 + .068 * i, bar(f, .9, g, .45 + .1 * i, .9), .45 + .09 * i) for i, f in enumerate((D5, G5, A5, C6))]
    glow = sum(np.sin(turn(np.full(len(t), f * (1 + .0018 * s)))) for f in (D5, A5, D6) for s in (-1, 1)) * np.clip((t - .30) / .12, 0, 1) * np.exp(-np.maximum(0, t - .42) / .20) * (1 + .25 * np.sin(2 * np.pi * 6.2 * t)); dust_ = [(.40 + .062 * i + g.uniform(-.01, .01), ring(f, (1, 2.0), (.22, .1), (1, .1), .4, g, .5), .10) for i, f in enumerate((A6, F6, C7, G6, A6, D7))]
    return fit(space(glue(layer((0, tin(840, .12, g, .06), .6), (0, wood(430, .1, g, .05), .7), (0, tick(1300, 3200, 1, g), .3), *up, (.328, bar(D6, .9, g, .9, .8), 1.0), (.328, bar(F5, .9, g, .7, 1.0), .5), (.328, thud(300, 147, .02, .16, .3, 1.8), .4), (0, glow, .05), *dust_), 1.4, -13, 2.5), .16, "porch"), d, .0005, .3)

# ---- money
def _coin(f, d, g, warm=.2): return ring(f, (.5, 1, 2, 2.76, 4.07), (.24, .42, .30, .15, .09), (warm, 1, .42, .22, .30), d, g, .25, .25, .0011)
def coin(g, k):   # "tling", two gold rims kiss: an octave flick into D6, the note the ladder starts from. Takes never differ in pitch
    d = .3; w = .019 + .002 * (k % 3); return fit(tube(norm(layer((0, ring(D5, (1, 2, 5.1 + .3 * k), (.09, .06, .02), (1, .5, .10), d, g, .7), .55), (w, _coin(D6, d, g, .16 + .03 * (k % 2)), 1.0), (w, tick(1300, 2400, .5, g), .22), (0, tick(1200, 2400, .5, g), .16))), 1.15, .05), d, .0004, .07)
def coin_shimmer(g, k):   # "shlingalingaling", a purse poured out, without beginning or end
    d = 8.0; n = int(d * R); y = np.zeros(n); notes = (D6, F6, G6, A6, C7, D7); at = 0.0
    while at < d - .012:
        i = int(at * R); c = _coin(notes[g.choice(6, p=(.25, .2, .18, .18, .11, .08))] * (1 + g.uniform(-.006, .006)), .4, g, .16) * perc(.4, .0002, .5) * g.uniform(.6, 1); y[(i + np.arange(len(c))) % n] += c; at += .024 * g.uniform(.6, 1.4)
    s = hp(pink(d + .5, g), 5500, 1) * (1 + .5 * wander(d + .5, 9, g)); y = norm(y); return y + seamless(s, .5)[:n] * .035
def scrap(g, k):   # "klink-lk", two bits of tin in the hand
    f = 1 + .03 * (k - 1.5); return fit(glue(layer((0, tin(790 * f, .18, g, .10), 1), (0, thud(380 * f, 210, .008, .05, .1, 1.8), .55), (0, tick(1300, 3000, 1.2, g), .2), (.048 + .006 * (k % 3), tin(1120 * f, .14, g, .08), .42), (.085 + .005 * k, tin(960 * f, .1, g, .05), .28)), 1.6), .2, .0004, .05)
def harvest(g, k):   # "POP-tlilling!" the lump pops into gold
    f = 1 + .025 * (k - 1.5); d = .13; t = T(d); pop = np.sin(turn(glide([(0, 210 * f), (.045, 620 * f), (d, 700 * f)], d))) * perc(d, .001, .09)
    return fit(space(glue(layer((0, tube(pop, 2.4), 1), (0, thud(240 * f, 98, .02, .18, .25, 2.6), 1.2), (0, air(.1, g, 1500, .8, perc(.1, .001, .06)), .9), *[(.050 + .036 * i + g.uniform(0, .004), _coin(c, .32, g), .34) for i, c in enumerate((A5, D6, F6, A6))]), 1.8), .07), .42, .0004, .1)

# ---- building
def build_place(g, k):   # "ka-THUNK-boing", then two nails
    f = 1 + .025 * (k - 1.5); d = .5; t = T(d); wob = np.exp(-t / .18); p = glide([(0, 150 * f), (.07, 205 * f), (d, 165 * f)], d) * (1 + .20 * wob * np.sin(2 * np.pi * (11 * t + 8 * t * t)))
    boing = sing(p, [(480 + 330 * np.sin(2 * np.pi * (11 * t + 8 * t * t)) * wob, 140, 1.0), (1350, 260, .45)], .8, 2600) * np.minimum(1, t / .012) * np.exp(-t / .095)
    nail = lambda q: layer((0, tin(1250 * q * f, .1, g, .055, .6), .8), (0, wood(560 * q * f, .1, g, .04), .8), (0, tick(1500, 3200, .8, g), .2))
    return fit(space(glue(layer((0, wood(610 * f, .06, g, .03), .40), (.018, thud(215 * f, 78, .032, .38, .45, 3.0), 1.5), (.018, wood(255 * f, .2, g, .09, 1.6), .7), (.018, tin(410 * f, .2, g, .07, 1.2), .28), (.018, air(.16, g, curve([(0, 2600), (.12, 500)], .16), .6, perc(.16, .001, .11)), 1.5), (.055, boing, .95), (.150, nail(1.0), .34), (.225 + g.uniform(0, .008), nail(1.09), .30)), 2.4, -16, 4, .055, 6), .08, "porch"), .66, .0004, .12)
def build_upgrade(g, k):   # "ta-ka-ti-TING!" four blows, each one storey higher
    y = []
    for i, f in enumerate((D5, F5, A5, D6)):
        at = .070 * i + (g.uniform(-.003, .003) if i else 0); last = i == 3; q = f / D5
        y += [(at, thud(270 * q ** .4, 118 * q ** .4, .014, .16, .25, 2.4), .8), (at, bar(f, .8, g, .75 if last else .30, .4), .95 if last else .85), (at, wood(430 * q ** .5, .1, g, .05), .5), (at, tick(1300, 3200, 1, g), .22)]
    d = .3; t = T(d); whoop = sing(glide([(0, D4 / 2), (.21, D4), (d, D4 * 1.02)], d), [(curve([(0, 350), (.21, 1200), (d, 1200)], d), 260, 1)], 1.0, 3200) * np.minimum(1, t / .03) * np.where(t < .21, 1, np.exp(-(t - .21) / .03))
    return fit(space(glue(layer(*y, (0, whoop, .30), (.21, bar(A5, .7, g, .5), .35), (.26 + .01 * k, bar(A6, .4, g, .25, .5), .12)), 1.8, -14, 3), .12, "porch"), .92, .0004, .25)
def build_sell(g, k):   # "clack-clunk-clatter... tling!" bolts out, plates down, money
    f = 1 + .03 * (k - .5); parts = [(0, tin(760 * f, .2, g, .10), .8), (0, thud(270, 112, .015, .17, .25, 2.4), 1.1), (0, tick(1300, 3000, 1.2, g), .3), (.062, wood(470 * f, .15, g, .07), .9), (.112, tin(610 * f, .2, g, .09), .6), (.112, thud(230, 105, .015, .14, .2, 2.2), .8), (.158, wood(350 * f, .15, g, .07), .75), (.192, tin(500 * f, .15, g, .07), .4)]
    return fit(space(glue(layer(*parts, (.250, _coin(A5, .35, g), .62), (.305, _coin(D6, .35, g), .85)), 1.7), .08, "porch"), .60, .0004, .13)
def build_deny(g, k):   # "donk-donk", a mallet on a hollow log, the second one lower
    f = 1 + .02 * (k - .5); knock = lambda p: layer((0, wood(p, .2, g, .10, 1.8), 1), (0, thud(p * 1.25, p * .5, .010, .08, .15, 2.0), .7), (0, tick(700, 1800, 1.2, g), .2))
    return fit(space(glue(layer((0, knock(349 * f)), (.125, knock(262 * f), .95)), 1.8), .05), .32, .0004, .05)
def repair(g, k):   # "TINK-ding", hammer on a bolt, two and a half times a second for minutes
    f = 1 + .02 * (k - 1.5); return fit(glue(layer((0, thud(420 * f, 170, .010, .09, .15, 2.2), .85), (0, ring(A5 * f, (1, 1.5, 2.32, 3.1, 8.3), (.24, .19, .09, .05, .03), (1, .7, .5, .18, .3), .26, g, .3, .5), .9), (0, wood(500 * f, .1, g, .04), .5), (0, tick(1200, 2800, 1, g), .22), (.058 + .004 * (k % 3), ring(A5 * f, (1, 1.5), (.12, .09), (1, .5), .15, g, .8), .16)), 1.6), .24, .0004, .07)

# ---- drones
def _prop(f, d, g): """A small propeller: two paper blades, so a soft purr and a flutter at half its pitch."""; t = T(d); p = turn(f); return (sing(f, [(520, 260, 1), (1300, 350, .35)], 1.1, 3000) + air(d, g, 1500, .7, 1) * 1.1) * (.25 + .75 * np.sin(p / 12) ** 2)
def drone_grab(g, k):   # "bwip!"
    f = 1 + .03 * (k - 1); d = .1; t = T(d); b = np.sin(turn(glide([(0, 430 * f), (.055, 860 * f), (d, 900 * f)], d))) * perc(d, .003, .09)
    return fit(glue(layer((0, tube(b, 1.8), .9), (0, tin(1250 * f, .06, g, .035), .4), (.01, _prop(np.full(int(.09 * R), 230.0 * f), .09, g) * perc(.09, .01, .12), .30)), 1.4), .115, .0008, .03)
def drone_deliver(g, k):   # "plup-tling-brrrrip", it drops the bag and hops away
    f = 1 + .03 * (k - .5); d = .42; t = T(d); fly = _prop(glide([(0, 120 * f), (.12, 150 * f), (d, 290 * f)], d), d, g) * np.minimum(1, t / .05) * np.exp(-np.maximum(0, t - .16) / .09)
    pl = np.sin(turn(glide([(0, 300 * f), (.05, 520 * f), (.1, 560 * f)], .1))) * perc(.1, .002, .08)
    return fit(glue(layer((0, tube(pl, 2.0), .9), (0, thud(210, 120, .01, .07, .12, 2.0), .5), (.055, _coin(A5, .3, g), .40), (.088, _coin(D6, .3, g), .34), (.10, fly, .55)), 1.5), .54, .0008, .08)

# ---- travel and friends
def portal(g, k):   # "vwoOOOp!" swallowed here, spat out there
    f = 1 + .03 * (k - .5); d = 1.0; t = T(d); w = curve([(0, 0), (.10, .35), (.42, 1), (.70, .55), (.80, 0), (d, 0)], d); p = glide([(0, 98 * f), (.12, 130 * f), (.45, 294 * f), (.72, 392 * f), (.80, 620 * f), (d, 640 * f)], d); sw = 2 * np.pi * np.cumsum(curve([(0, 5), (.75, 15), (d, 15)], d)) / R
    body = sum(sing(p * q, [(300 + 620 * w + 170 * np.sin(sw), 130, 1.0), (750 + 750 * w + 380 * np.sin(sw + 1), 190, .6), (2300, 350, .07)], .8, 4200) for q in (1, 1.007, .5, .5)) / 2.2
    wind = air(d, g, 350 + 1500 * w + 250 * np.sin(sw), 3.0, .25 + w) * .55; e = np.minimum(1, t / .035) * np.where(t < .77, .55 + .45 * w, 1) * np.where(t < .80, 1, np.exp(-(t - .80) / .008))
    return fit(space(glue(layer((0, thud(200, 92, .03, .24, .4, 2.6), .9), (0, (body + wind) * e * (.72 + .28 * np.sin(sw)), 1.0), (.800, thud(520 * f, 130, .016, .17, .25, 2.4), 1.0), (.800, tick(800, 2400, 2, g), .25)), 2.0, -16, 3.5), .22, "porch"), 1.2, .003, .25)
def zip(g, k):   # "zzzwwwIIIP-tup" up the wire and over, feet down after 0.8 s
    f = 1 + .03 * (k - .5); d = .80; t = T(d); r = glide([(0, 26), (.45, 150), (.62, 160), (d, 95)], d) * f; u = curve([(0, 0), (.45, 1), (.60, 1), (d, .45)], d)
    teeth = sing(r, [(500 + 900 * u, 260, 1.0), (1250 + 900 * u, 320, .5)], .35, 3600); wire = sing(glide([(0, 147 * f), (.48, 587 * f), (.60, 600 * f), (d, 330 * f)], d) * (1 + .012 * wander(d, 18, g)), [(500 + 700 * u, 350, 1)], 1.2, 3600); teeth_ = lp(np.exp(-3.0 * (turn(r / 4) / (2 * np.pi) % 1.0)), 130, 2); rush = lp(air(d, g, 450 + 900 * u, 1.3, .3 + u), 2600, 2) * 1.8
    e = np.minimum(1, t / .01) * (.55 + .45 * u) * np.minimum(1, (d - t) / .035)
    return fit(space(glue(layer((0, tin(880 * f, .15, g, .08), .6), (0, thud(300, 140, .012, .09, .2, 2.2), .7), (0, (.40 * teeth + .8 * wire + rush * 1.1) * e * (.18 + .82 * teeth_), .8), (.80, thud(260 * f, 95, .02, .19, .25, 2.6), 1.15), (.80, wood(420 * f, .1, g, .05), .45)), 2.0, -16, 3.5), .10, "porch"), 1.0, .0006, .1)
def jump_pad(g, k):   # "bwoOOOing!" the big bed spring under the plate lets go
    f = 1 + .03 * (k - .5); d = .78; t = T(d); a = np.exp(-t / .42); v = 2 * np.pi * np.cumsum(curve([(0, 7.5), (d, 15)], d)) / R; p = glide([(0, 105 * f), (.10, 220 * f), (.30, 262 * f), (d, 294 * f)], d) * (1 + .17 * a * np.sin(v) * np.clip(t / .08, 0, 1))
    m = curve([(0, 330), (.12, 850), (.30, 620), (d, 380)], d) * (1 + .48 * a * np.sin(v)); m2 = curve([(0, 700), (.12, 1250), (.45, 2000), (d, 2200)], d)
    spring = sing(p, [(m, 140, 1.0), (m2, 190, .38), (260, 200, .35)], .7, 3800) * np.minimum(1, t / .010) * np.exp(-np.maximum(0, t - .12) / .20)
    return fit(space(glue(layer((0, thud(260 * f, 88, .025, .30, .4, 2.8), 1.5), (0, tin(520 * f, .25, g, .10, 1.0), .40), (0, tick(1000, 2800, 1.5, g), .3), (.012, spring, .95), (.02, air(.3, g, curve([(0, 500), (.12, 2200), (.3, 900)], .3), .8, perc(.3, .04, .25)), .8)), 2.2, -15, 3), .10, "porch"), .85, .0004, .16)
def ping(g, k):   # "pa-DING!" a bulb horn and a bicycle bell: here!
    def toot(f, w): d = w + .06; t = T(d); return sing(glide([(0, f * .93), (.018, f), (d, f * .985)], d), [(820, 260, 1.0), (1650, 300, .45), (f, 120, .6)], .55, 3600) * np.minimum(1, t / .005) * np.where(t < w, 1, np.exp(-(t - w) / .018))
    return fit(space(glue(layer((0, toot(A4, .070), .60), (0, wood(640, .1, g, .04), .5), (.105, toot(D5, .15), .62), (.105, bar(D6, .7, g, .7, .6), .85), (.105, tin(1175 * .5, .2, g, .1), .3), (.165, bar(D6, .6, g, .6, .6), .40), (.105, tick(1300, 3000, 1, g), .25)), 1.7, -14, 3, shine=11), .14, "porch"), .78, .0005, .2)
def shop_ping(g, k):   # "ding-dong", the bell over the shop door
    s = .004 * k; return fit(space(glue(layer((0, bar(A5, .7, g, .5, .9), .9), (0, tin(1240, .16, g, .10), .32), (0, wood(500, .1, g, .05), .4), (.150 + s, bar(F5, .6, g, .65, 1.0), 1.0), (.150 + s, wood(390, .1, g, .05), .4), (.150, tin(1130, .16, g, .10), .28)), 1.4, -13, 2.5, shine=12), .10), .68, .0005, .18)
def upgrade(g, k):   # "chk-chk-WHOMP ta-DAAA!", the wrench turns twice and the gun grins
    def horns(notes, w):   # tin horns: they scoop up into the note, open their mouths and end in a wobble
        d = w + .16; t = T(d); o = np.clip(t / .06, 0, 1) * np.exp(-np.maximum(0, t - .06) / .30); e = np.minimum(1, t / .008) * (.45 + .55 * np.exp(-t / .12)) * np.where(t < w, 1, np.exp(-(t - w) / .04)); wob = 1 + .016 * np.clip((t - .10) / .15, 0, 1) * np.sin(2 * np.pi * 6.5 * t)
        return sum(sing(glide([(0, f * .80), (.050, f), (d, f)], d) * wob * (1 + .003 * wander(d, 7, g)), [(380 + 900 * o, 280, 1.0), (1400 + 500 * o, 330, .40)], .85, 4000) * v for f, v in notes) * e
    chk = lambda q: layer((0, tin(700 * q, .1, g, .045), .7), (0, wood(480 * q, .1, g, .04), .8), (0, thud(300 * q, 150, .008, .05, .1, 2.0), .6), (0, tick(1300, 3200, 1.2, g), .4))
    return fit(space(glue(layer((0, chk(1.0), .8), (.075, chk(1.12), .85), (.155, thud(250, 80, .03, .42, .5, 2.8), 1.5), (.155, horns(((A4 / 2, .8), (D4, 1.0)), .05), .5), (.250, horns(((D4 / 2, .7), (A4 / 2, .7), (D4, 1.0), (F4, .7), (A4, .7)), .34), .42), *[(.250 + .055 * i, bar(f, .7, g, .5, .4), .55) for i, f in enumerate((D5, A5, D6, F6))]), 2.4, -16, 4, .05, 7), .14, "porch"), 1.05, .0004, .25)
def heal(g, k):   # "mmmAAAhh", a warm hand and a little light
    d = .74; t = T(d); o = np.sin(np.pi * np.clip(t / .62, 0, 1)) ** .8; hum = sum(sing(glide([(0, a * .97), (.16, b), (d, b)], d) * (1 + .006 * np.sin(2 * np.pi * 5.3 * t + i)), [(300 + 420 * o, 170, 1.0), (1050 + 150 * o, 200, .4), (2500, 350, .05)], 1.0, 3400) for i, (a, b) in enumerate(((A4 / 2, D4), (D4, F4 * (1 + .002)), (D4 / 2, A4 / 2))))
    return fit(space(glue(layer((0, hum * np.minimum(1, t / .05) * (.25 + .75 * o) * np.minimum(1, (d - t) / .12), .30), (0, air(d, g, 900 + 900 * o, .9, o), .09), *[(.06 + .085 * i + .006 * k, bar(f, .6, g, .5, 1.6), .26) for i, f in enumerate((D5, F5, A5))]), 1.4, -14, 2.5), .16, "porch"), .85, .006, .25)

NAMES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "teams.json"), encoding="utf8"))["village"]
if __name__ == "__main__":
    want = sys.argv[1:] or [""]
    for n in NAMES:
        if any(w in n for w in want): takes(n, globals()[n]); print(n, flush=True)
