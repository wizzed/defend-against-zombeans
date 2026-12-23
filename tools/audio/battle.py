"""The new battlefield: the Dread Gate, the stampede, the Evil Towers, the moving front line, and low gun layers.
Registered in sfx.REG, built with the rest:  python tools/audio/build.py dread_ stampede horde_ front_ act_rise gun_body gun_sub"""
from sfx import *

def creak(r, d, pts, f=170, g=.86):
    """Stick-slip: a dry hinge catching and letting go, ringing in a big wooden board."""
    wob = lp(r.normal(0, 1, N(d)), 5, 1); k = np.maximum(0, saw(xcurve(d, pts) * (1 + .12 * wob / (np.std(wob) + 1e-9)))) ** 8 * r.uniform(.6, 1, N(d))
    return norm(.6 * comb(k, f, g, .35) + .4 * comb(k, f * 1.62, g, .4))

def moan(r, d, pts, vw=((0, "u"), (1, "o"))):
    """The hill itself: far too low for a throat."""
    f = xcurve(d, pts); return norm(norm(voice(r, d, f, [(a * d, v) for a, v in vw], 2.4, .3, .5, 11, tense=.5)) + .8 * sine(f) + .5 * sine(f * 1.503))

def swell(d, a, rl): return curve(d, [(0, 0), (a, 1), (d - rl, .8), (d, 0)])

# ---------------------------------------------------------------- the gate
@S("dread_open", 1, -14)
def _(r, v):
    d = 5.6; x = mix(d, (clunk(r, 105, 1.2, .4), 0, 1), (tin(r, 190, .7, .5), .01, .5), (clunk(r, 90, 1, .4), .38, .9), (sub(40, .7, .5), .38, .7))
    x += mix(d, (creak(r, 3.1, [(0, 13), (1.4, 26), (2.4, 19), (3.1, 34)]) * swell(3.1, .5, .5), .6, .55))
    x += mix(d, (moan(r, 3.8, [(0, 41), (1.6, 58), (3.8, 49)], ((0, "u"), (.45, "o"), (1, "a"))) * swell(3.8, 1.2, 1.0), .7, .8))
    x += mix(d, (2 * whoosh(r, 3.4, [(0, 140), (2.4, 900), (3.4, 260)], 1.2), 1.0, .9), (boom(r, 1.3, 130, 33, .8, 1800, 120, .08, .5, 2.4, .25, .8, .3, .3), 3.7, .95))
    return lp(room(sat(x, 1.7), 1.9, .42, 1700, r), 3800, 1)
@S("dread_groan", 3, -17)
def _(r, v):
    d = [2.4, 2.9, 2.6][v]; b = [47, 41, 52][v]
    x = .5 * creak(r, d, [(0, 18), (d * .5, [30, 14, 24][v]), (d, 12)], [170, 140, 195][v]) * swell(d, .4, .8) + .9 * moan(r, d, [(0, b), (d * .4, b * 1.3), (d, b * .8)]) * swell(d, .5, 1.1)
    return lp(room(sat(x, 1.7), 1.7, .42, 1500, r), 3400, 1)
@S("dread_close", 1, -14)
def _(r, v):
    d = 3.0; x = mix(d, (creak(r, 1.3, [(0, 34), (1.3, 15)]) * swell(1.3, .1, .2), 0, .5), (moan(r, 1.6, [(0, 60), (1.6, 34)]) * swell(1.6, .2, .6), 0, .6))
    x += mix(d, (boom(r, 1.2, 150, 34, .8, 2200, 120, .07, .45, 2.6, .3, .8, .3, .4), 1.25, 1.1), (tin(r, 170, .9, .4), 1.27, .5), (clunk(r, 120, 1, .3), 1.62, .6))
    return lp(room(sat(x, 1.7), 1.8, .4, 1700, r), 3800, 1)
@S("dread_loop", 1, -24, True)
def _(r, v):
    d = 6.0; n = N(d); x = .8 * sine(np.full(n, 37.)) + .5 * sine(np.full(n, 55.5)) * lfo(r, n, 1, 4, .7) + .4 * sine(np.full(n, 39.)) * lfo(r, n, 1, 5, .8)
    x += loopf(lambda y: lp(y, 420), sum(saw(np.full(n, f), ph=r.uniform()) for f in (73.5, 74., 110.5))) * .22 * lfo(r, n, 2, 7, .6)
    return sat(x + .9 * noise(r, n, -4, 60, 800) * lfo(r, n, 1, 5, .85) + .3 * noise(r, n, -3, 700, 2600) * lfo(r, n, 2, 9, .9) ** 2, 1.4)

# ---------------------------------------------------------------- the horde, by distance
@S("stampede_loop", 1, -20, True)
def _(r, v):
    d = 6.0; n = N(d); tr = Track(n)
    for i in range(420):   # feet: small speakers get the slap, big ones the ground
        f = r.uniform(48, 115); k = .22
        tr.add(sine(fall(k, f * 1.9, f, .015)) * dec(k, .15, .003) + .55 * lp(white(r, N(k)), r.uniform(260, 700)) * dec(k, .07, .003), n * (i + r.uniform(0, 1.6)) / 420, r.uniform(.25, 1) ** 1.5)
    x = norm(tr.a.sum(1)) + .55 * noise(r, n, -4, 32, 190) * lfo(r, n, 3, 14, .45) + .10 * noise(r, n, -2, 500, 2200) * lfo(r, n, 4, 20, .6)
    return sat(loopf(lambda y: room(y, .7, .3, 1200, r)[: len(y)], x), 1.6)
@S("horde_far", 1, -25, True)
def _(r, v):
    d = 9.0; n = N(d); tr = Track(n)   # a stadium of beans on the far side of the hill
    for i in range(70):
        k = r.uniform(1.2, 2.6); b = r.uniform(80, 210)
        tr.add(voice(r, k, xcurve(k, [(0, b * .85), (k * .35, b * r.uniform(1.1, 1.5)), (k, b * .75)]), [(0, "u"), (k * .4, r.choice(list("oa"))), (k, "u")], r.uniform(1, 1.6), .3, .4) * adsr(k, .4, k, .9, .7), r.integers(0, n), r.uniform(.15, .6))
    x = norm(tr.a.sum(1)) * (.6 + .4 * lfo(r, n, 1, 4, 1.0)) + .3 * noise(r, n, -5, 40, 300) * lfo(r, n, 1, 6, .5)
    return sat(loopf(lambda y: lp(room(y, 2.4, .8, 800, r)[: len(y)], 620, 2), x), 1.3)
@S("horde_howl", 5, -21)
def _(r, v):   # one lost voice from the crowd, and the valley answering
    d = r.uniform(1.3, 2.0); b = j(r, [150, 118, 185, 100, 210][v], .06)
    f = xcurve(d, [(0, b * .7), (d * .3, b * [1.5, 1.35, 1.7, 1.25, 1.45][v]), (d * .7, b * 1.35), (d, b * .8)]) * (1 + .012 * sine(4.6, d))
    x = norm(voice(r, d, f, [(0, "u"), (d * .4, "o"), (d, "u")], 1.2, .2, growl=.2, tense=.35)) * adsr(d, .15, d, .9, .5)
    return lp(room(echo(x, [.42, .47], [.34, .3], 1100), 2.2, .5, 1300, r), 1900, 1)
@S("horde_close", 2, -15.5)
def _(r, v):   # they are here: three drums from their side of the wall and a snarl
    d = 2.4; x = np.zeros(N(d))
    for at, g in ((0, .8), (.22, .7), (.44, 1.2)): x += mix(d, (taiko(r, 48, 1.0, g, .7), at, .9), (wood(r, 190, .12, .8), at, .35 * g))
    x += mix(d, (norm(voice(r, 1.3, xcurve(1.3, [(0, 90 + 14 * v), (.3, 150), (1.3, 78)]), [(0, "r"), (.3, "a"), (1.3, "o")], 1.6, .3, .7, 24, tense=.7)) * adsr(1.3, .05, 1.3, .85, .6), .42, .55))
    return room(sat(x, 1.7), .9, .32, 2400, r)

# ---------------------------------------------------------------- evil towers
@S("dread_charge", 3, -20)
def _(r, v):   # a minor second: it wants to hurt you
    d = .82; f = xcurve(d, [(0, j(r, 130, .02)), (d * .85, 520), (d, 560)]); e = curve(d, [(0, 0), (d * .85, 1), (d, 0)]) ** 1.6
    x = (lp(saw(f), 1800) * .5 + lp(saw(f * 1.0595), 1800) * .4 + .5 * sine(f * .5)) * (1 - .35 * (.5 + .5 * sine(xcurve(d, [(0, 9), (d, 34)])))) + .3 * arcnoise(r, d, rate=70)
    return lp(room(sat(x * e, 1.7), .5, .3, 2600, r), 5200, 1)
@S("dread_shot", 4, -14.5)
def _(r, v):
    d = .9; x = zap(r, d, j(r, 620), 64, .07, 3.0, 1.0595, .34, 1.0) + .9 * sub(44, d, .5)
    s = norm(voice(r, .7, xcurve(.7, [(0, 420), (.1, 330), (.7, 96)]), [(0, "a"), (.7, "o")], 1.6, .3, .5, 40)) * dec(.7, .6, .004)
    return lp(room(punch(sat(x + mix(d, (s, 0, .5), (arcnoise(r, .4) * dec(.4, .3), 0, .3)), 2.2)), .9, .34, 2300, r), 5600, 1)
@S("dread_hit", 4, -13.5)
def _(r, v):
    d = 1.1; x = mix(d, (boom(r, .9, 210, 46, .45, 4200, 200, .06, .34, 2.5, .35, .5, .3, .5), 0, 1), (zap(r, .5, 500, 90, .06, 2.6, 1.0595, .3, .4), 0, .45))
    x += .4 * grains(r, d, 55, 500, 2400, .004, .02, env=dec(d, .9, .05))   # embers
    return lp(room(sat(x, 1.6), .6, .28, 2200, r), 5600, 1)
@S("dread_wake", 1, -15)
def _(r, v):   # four stone heads turn to look at you
    d = 3.0; g = noise(r, N(1.4), -3, 60, 1400) * (.4 + .6 * np.maximum(0, saw(np.full(N(1.4), 17.)))) * swell(1.4, .15, .3)
    x = mix(d, (norm(g), 0, .6), (clunk(r, 110, 1, .3), 1.35, .9))
    for i, m in enumerate((38, 39, 44, 50)): x += mix(d, (brass(m, 1.7, .9, .25, .8, 900, -1), .9 + i * .03, .42))
    x += mix(d, (moan(r, 1.8, [(0, 62), (.5, 82), (1.8, 58)]) * swell(1.8, .3, .9), .9, .4))
    return lp(room(sat(x, 1.6), 1.4, .36, 2000, r), 4200, 1)

# ---------------------------------------------------------------- the front line
@S("front_push", 1, -14.5, group="ui")
def _(r, v):   # up the D major chord on a march: the ground is yours
    d = 4.4; b = .19; x = np.zeros(N(d))
    for i in range(6): x += mix(d, (snare(r, .16, .35 + .11 * i), i * b * .5, .3))
    for at, ln, ms in ((3, .9, (50, 57, 62)), (4, .9, (54, 62, 66)), (5, .9, (57, 64, 69)), (6, 9, (50, 57, 62, 66, 74))):
        for m in ms: x += mix(d, (brass(m, b * ln, .9, .02, .1 if ln < 1 else .8, 1900, -1), at * b, .34))
        x += mix(d, (taiko(r, 58, 1, 1.1 if at == 6 else .7), at * b, .9))
    for i, m in enumerate((74, 78, 81, 86, 90)): x += mix(d, (musicbox(m, .8, 1.6), 6 * b + i * .06, .24), (kalimba(m - 12, .8, r, 1.4), 6 * b + i * .06, .25))
    for k in range(2): x += mix(d, (snare(r, .2, .8), (6 + 2 * k) * b, .3))
    return room(sat(x, 1.4), 1.0, .28, 3300, r)
@S("front_lost", 1, -15, group="ui")
def _(r, v):   # the same chord, letting go
    d = 4.2; x = np.zeros(N(d))
    for at, ln, ms in ((0, .42, (50, 57, 65)), (.46, .42, (48, 55, 63)), (.92, 2.4, (45, 50, 53, 57))):
        for m in ms:
            f = midi(m) * (np.ones(N(ln)) if ln < 1 else xcurve(ln, [(0, 1), (.5, 1), (ln, .84)]))
            x += mix(d, (lp((saw(f) + .6 * pulse(f * .5, width=.45)) * adsr(ln, .04, .4, .7, .15 if ln < 1 else 1.4), 1100), at, .24))
        x += mix(d, (taiko(r, 46, 1.2, 1), at, .85))
    for i in range(3): x += mix(d, (modal(1.6, midi(62) * np.array([1, 2.0, 2.76, 4.1]), [.8, .5, .25, .1], [1.4, .9, .5, .2], r), .92 + i * .75, .38 * .75 ** i))   # a bell nobody wants to hear
    x += mix(d, (whoosh(r, 2.0, [(0, 900), (2, 160)]), .9, 1.0))
    return lp(room(sat(x, 1.4), 1.4, .34, 2200, r), 5000, 1)
@S("act_rise", 1, -17, group="ui")
def _(r, v):   # the story turns a page
    d = 3.2; x = np.zeros(N(d))
    for i in range(12): x += mix(d, (taiko(r, 62, .4, .2 + .07 * i, .3), i * .083, .5))
    for m in (38, 50, 57, 62): x += mix(d, (brass(m, 1.4, .95, .03, .9, 1500, -1.5), 1.0, .4))
    return room(sat(x + mix(d, (taiko(r, 50, 1.2, 1.3), 1.0, 1), (strings(74, 1.0, .8, .8, .1), 0, .3), (whoosh(r, 1.0, [(0, 300), (1, 2600)], 1.2, np.linspace(0, 1, N(1.)) ** 2), 0, .9)), 1.5), 1.3, .3, 2800, r)

# ---------------------------------------------------------------- low layers for guns (see docs/CONTRACTS.md)
@S("gun_body", 4, -17)
def _(r, v):   # the shove: air and wood between the snap and the thump, 120 to 450 Hz
    d = .3; x = sine(fall(d, j(r, 330), j(r, 125), .024)) * dec(d, .17, .0012) + .8 * bp(white(r, N(d)), 140, 620, 1) * dec(d, .1, .001)
    return lp(room(sat(x, 2.4), .16, .18, 1600, r), 1700, 1)
@S("gun_sub", 3, -15)
def _(r, v):   # for the very big ones: the floor drops, with enough second harmonic to survive a laptop
    d = .95; f = fall(d, j(r, 88), j(r, 33), .06)
    return lp(room(sat((sine(f) + .4 * sine(2 * f) + .15 * sine(3 * f)) * dec(d, .75, .003), 2.2), .5, .16, 700, r), 420, 1)
