"""Every one-shot and short gameplay loop. Each function builds one variation: fn(r, v) -> mono signal."""
from dsp import *
from inst import *

REG = {}   # name -> dict(fn, n, lufs, loop, group)
def S(name, n=1, lufs=-18.0, loop=False, group="sfx", ceil=-1.6):   # -1.6 on samples stays under -1 between them
    def deco(fn):
        REG[name] = dict(fn=fn, n=n, lufs=lufs, loop=loop, group=group, ceil=ceil); return fn
    return deco

def j(r, x, a=.04): return x * r.uniform(1 - a, 1 + a)

# ================================================================ guns
def gun(r, d=.5, body=(300, 85, .022, .16), pop=(520, .35), nz=(7500, 450, .035, .16), crack=.5,
        tail=(.28, .3, 3200), drive=2.2, metal=None, low=0.0, top=9500):
    """Cork-gun recipe: click transient, corky pop, pitch-dropping body, closing noise blast, room."""
    f0, f1, tau, t60 = body
    x = sine(fall(d, j(r, f0), j(r, f1), tau)) * dec(d, t60, .0006)
    p, pg = pop
    x += pg * sine(xcurve(d, [(0, j(r, p)), (.018, p * 1.7), (.05, p * 1.9)])) * dec(d, .055, .001)
    c0, c1, ct, n60 = nz
    x += .75 * sweep_filter(noise(r, N(d), -1.5) * 2.2, c1 + (c0 - c1) * np.exp(-T(d) / ct), .8) * dec(d, j(r, n60, .08), .0004)
    if low: x += low * sub(j(r, f1 * .55), d, t60 * 1.9)
    x += mix(d, (hp(click(r, 9000, .004), 1500, 1), 0, crack))
    x = punch(sat(x, drive))
    if metal:
        mf, mg, at = metal
        for a in np.atleast_1d(at): x += mix(d, (tin(r, j(r, mf), .12, .8), a, mg))
    return lp(room(x, tail[0], tail[1], tail[2], r), top, 1)

S("fire_pistol", 4, -16)(lambda r, v: gun(r, .4, (360, 115, .016, .11), (620, .45), (6500, 500, .025, .10), .5, (.2, .28, 3200), metal=(1500, .10, .035)))
S("fire_revolvers", 4, -15)(lambda r, v: gun(r, .55, (285, 74, .025, .2), (400, .45), (5600, 360, .045, .18), .55, (.36, .34, 2700), metal=(1150, .16, [.05, .085])))
S("fire_magnum", 3, -13)(lambda r, v: gun(r, .8, (260, 58, .03, .3), (380, .35), (8000, 300, .06, .28), .7, (.55, .4, 2600), 2.8, (850, .10, .06), .5))
S("fire_autopistol", 4, -16)(lambda r, v: gun(r, .3, (420, 130, .013, .085), (760, .4), (7500, 700, .018, .075), .6, (.14, .22, 3800), metal=(1900, .09, .028)))
def _rack(r, at, g=1.0):
    a = mix(.2, (wood(r, 420, .09, .7), 0, .6), (tin(r, 780, .1, .7), .004, .5), (noise(r, N(.07), -1, 700, 4500) * np.hanning(N(.07)), .0, .35))
    b = mix(.2, (wood(r, 300, .11, .8), 0, .8), (tin(r, 620, .12, .7), .003, .6))
    return mix(at + .5, (a, at, g), (b, at + .13, g * 1.1))
@S("fire_pump", 4, -13)
def _(r, v):
    x = gun(r, .7, (210, 56, .03, .26), (330, .4), (6500, 280, .06, .26), .6, (.38, .36, 2600), 2.7, None, .45)
    return mix(1.0, (x, 0, 1), (_rack(r, .30), 0, .32))
S("fire_doublebarrel", 4, -12)(lambda r, v: gun(r, .9, (190, 46, .036, .36), (270, .4), (7000, 240, .075, .34), .7, (.6, .4, 2400), 3.0, None, .65))
@S("fire_autoflak", 4, -13.5)
def _(r, v):
    x = gun(r, .5, (230, 66, .024, .2), (420, .4), (6000, 350, .04, .17), .6, (.25, .28, 2800), 2.5, (520, .12, .06), .35)
    e = curve(.5, [(0, 0), (.05, 1), (.22, .25), (.4, 0)])
    return mix(.8, (x, 0, 1), (sat(grains(r, .5, 130, 900, 5200, .003, .014, env=e), 2), 0, .45))
S("fire_scrapsmg", 5, -17)(lambda r, v: gun(r, .28, (340, 125, .012, .075), (560, .35), (6000, 700, .016, .07), .5, (.12, .22, 3800), 2.4, (1050, .22, [.006, .045])))
S("fire_vector", 5, -17)(lambda r, v: gun(r, .2, (480, 150, .009, .055), (880, .5), (8000, 900, .012, .05), .6, (.09, .18, 4200), 2.2, (2300, .06, .022)))
S("fire_carbine", 5, -15.5)(lambda r, v: gun(r, .4, (330, 98, .016, .12), (540, .32), (8500, 500, .028, .12), .75, (.26, .3, 3200), 2.6, (1350, .10, .04), .15))
@S("fire_marksman", 3, -14)
def _(r, v):
    x = gun(r, .7, (380, 82, .019, .18), (610, .3), (10000, 420, .04, .18), .9, (.6, .38, 2800), 2.7, (980, .10, .07), .3)
    return echo(x, [.19], [.16], 1800)
@S("fire_sniper", 3, -11.5)
def _(r, v):
    x = gun(r, 1.1, (300, 44, .03, .42), (420, .3), (11000, 260, .08, .4), 1.0, (.9, .4, 2400), 3.2, None, .7)
    return mix(2.0, (echo(x, [.24, .31], [.26, .3], 1800), 0, 1), (_rack(r, .55), 0, .16))

def zap(r, d, f0, f1, tau, idx=2.0, ratio=1.51, t60=.16, body=.5):
    """Toy ray gun: falling FM chirp over a soft thump."""
    f = fall(d, j(r, f0), j(r, f1), tau)
    x = fm(f, ratio, idx * np.exp(-T(d) / (tau * 1.6))) * dec(d, t60, .0012)
    x += body * sine(fall(d, 280, 90, .02)) * dec(d, t60 * .7)
    return x + .22 * hp(white(r, N(d)), 2500, 1) * dec(d, .03)
S("fire_plasmasmgs", 5, -17)(lambda r, v: lp(room(sat(zap(r, .24, 1250, 290, .035, 1.8, 1.51, .11), 1.8), .14, .25, 3800, r), 7500, 1))
@S("fire_pulsedmr", 4, -14.5)
def _(r, v):
    x = zap(r, .5, 1050, 190, .045, 2.6, .502, .22, .9) + .5 * sub(48, .5, .3)
    x += .16 * mix(.5, (modal(.5, midi([74, 81, 86]), [1, .7, .5], [.35, .3, .25], r), .02, 1))
    return lp(room(sat(x, 2.2), .4, .32, 3600, r), 8000, 1)
@S("fire_grenadelauncher", 4, -14)
def _(r, v):
    f = j(r, 132); d = .6
    x = sine(xcurve(d, [(0, f * 2.2), (.02, f), (.09, f * 1.25), (.3, f * 1.3)])) * dec(d, .24, .002)
    tube = modal(d, f * np.array([1.5, 2.55, 3.6, 4.7]), [.6, .4, .25, .12], [.2, .14, .1, .06], r)
    x += tube + .5 * lp(white(r, N(d)), 1600) * dec(d, .06)
    return room(sat(x, 1.9), .3, .3, 2400, r)
S("fire_minigun", 6, -16)(lambda r, v: gun(r, .22, (290, 105, .011, .07), (460, .4), (7000, 600, .015, .065), .7, (.12, .2, 3200), 2.8, (1250, .08, .02), .3))
@S("fire_rocketpod", 3, -13)
def _(r, v):
    d = 1.25
    th = gun(r, .5, (200, 58, .03, .22), (320, .3), (5000, 300, .05, .2), .4, (.3, .3, 2400), 2.4, None, .4)
    w = sweep_filter(noise(r, N(d), -2) * 2.5, xcurve(d, [(0, 500), (.12, 2600), (.5, 1300), (d, 350)]), .9) * curve(d, [(0, 0), (.05, 1), (.35, .7), (d, 0)])
    w += .25 * saw(xcurve(d, [(0, 90), (.2, 150), (d, 70)])) * curve(d, [(0, 0), (.08, 1), (d, 0)])
    return room(mix(d, (th, 0, 1), (sat(lp(w, 4500), 1.8), .02, .75)), .4, .22, 2600, r)
def arcnoise(r, d, periodic=False, rate=55):
    """Electric crackle: buzzing saw broken up by random gates."""
    n = N(d); g = np.zeros(n)
    for _ in range(int(rate * d)):
        i = r.integers(0, n); k = N(r.uniform(.003, .022)); g[np.arange(i, i + k) % n if periodic else slice(i, min(n, i + k))] = r.uniform(.4, 1)
    g = np.abs(loopf(lambda y: lp(y, 260, 1), g)) if periodic else lp(g, 260, 1)
    f = np.round(118 * d) / d; x = saw(np.full(n, f)) + .7 * saw(np.full(n, f * 2), ph=.2) + noise(r, n, 0, 900, 7500) * 1.5
    return x * g
@S("fire_arccannon", 5, -15)
def _(r, v):
    d = .42; x = arcnoise(r, d, rate=80) * dec(d, .3) * .9 + zap(r, d, 900, 160, .05, 3.2, 2.03, .16, .8)
    x = bp(x, 90, 5200, 1) + .3 * sub(58, d, .2)
    return room(sat(x, 2.2), .3, .3, 3600, r)
@S("fire_railgun", 3, -12)
def _(r, v):
    d = 1.5
    pre = sine(xcurve(.03, [(0, 500), (.03, 1700)])) * np.linspace(0, .5, N(.03))
    b = zap(r, d, 2100, 58, .085, 3.0, .501, .7, 1.0) + .8 * sub(36, d, .8)
    b += .5 * sweep_filter(noise(r, N(d), -1) * 2, xcurve(d, [(0, 9000), (.15, 1500), (d, 200)]), 1.2) * dec(d, .6)
    b += .18 * modal(d, midi([62, 69, 74, 77, 81]) * 1.001, [1, .8, .7, .5, .4], [1.3, 1.1, 1, .8, .7], r)
    return lp(room(mix(d + .03, (pre, 0, .5), (punch(sat(b, 2.5)), .028, 1)), 1.1, .35, 3000, r), 9000, 1)

# spray weapons are loops; the noise is periodic so the seam is exact
@S("fire_flamethrower", 1, -18, True)
def _(r, v):
    n = N(2.4); rum = noise(r, n, -4, 60, 900) * lfo(r, n, 6, 40, .55)
    mid = loopf(lambda x: bp(x, 350, 2200, 1), noise(r, n, -2)) * lfo(r, n, 10, 60, .6)
    air = noise(r, n, -2, 1800, 6000) * lfo(r, n, 3, 20, .5)
    return sat(1.5 * rum + 1.1 * mid + .35 * air + .45 * grains(r, 2.4, 34, 500, 2600, .004, .02, True), 1.8)
@S("fire_cryo", 1, -20, True)
def _(r, v):
    n = N(2.4); x = noise(r, n, -1.5, 900, 5200) * lfo(r, n, 6, 36, .4) + .5 * noise(r, n, -3, 180, 900) * lfo(r, n, 3, 12, .5)
    tr = Track(n)
    for _ in range(26): tr.add(musicbox(r.choice([86, 88, 90, 93, 95, 98]), .8, .5), r.integers(0, n), r.uniform(.03, .12))
    return sat(x, 1.2) + tr.a.sum(1)
@S("fire_acidhose", 1, -18.5, True)
def _(r, v):
    n = N(2.4); x = noise(r, n, -2.5, 250, 3200) * lfo(r, n, 8, 50, .6)
    return sat(.9 * x + .9 * bubbles(r, 2.4, 60, 220, 1500, .02, .08, True), 1.5)
@S("minigun_spin", 1, -23, True)
def _(r, v):
    d = 1.0; n = N(d); x = np.zeros(n)
    for k, a in ((1, .5), (2, .7), (3, .35), (4, .3), (6, .12)): x += a * sine(np.full(n, 96. * k), ph=r.uniform())
    x += .35 * loopf(lambda y: lp(y, 1500), saw(np.full(n, 192.))) * (0.7 + .3 * sine(np.full(n, 32.)))
    tk = np.zeros(n + N(.05))
    for i in range(32): c = tin(r, 1300, .03, .5); a = int(i * n / 32); tk[a:a + len(c)] += c * .22
    return sat(x + .25 * noise(r, n, -2, 300, 3000), 1.3) + wrap(tk, n)
@S("minigun_spinup", 1, -22)
def _(r, v):
    d = .42; f = xcurve(d, [(0, 28), (d, 96)]); x = sum(a * sine(f * k) for k, a in ((1, .5), (2, .7), (3, .35), (4, .3)))
    return sat(x + .3 * lp(saw(f * 2), 1500) + .2 * noise(r, N(d), -2, 300, 3000), 1.3) * curve(d, [(0, .1), (d * .8, 1), (d, .6)])
@S("minigun_spindown", 1, -23)
def _(r, v):
    d = .8; f = xcurve(d, [(0, 96), (d, 20)]); x = sum(a * sine(f * k) for k, a in ((1, .5), (2, .7), (3, .35), (4, .3)))
    return sat(x + .3 * lp(saw(f * 2), 1200), 1.3) * curve(d, [(0, 1), (d, 0)])

# ================================================================ handling
def clunk(r, f, g=1.0, d=.16): return (.7 * wood(r, f, d, .8) + .5 * tin(r, f * 2.1, d, .6)) * g
def slide(r, d, lo=500, hi=3500): return noise(r, N(d), -1.5, lo, hi) * np.sin(np.pi * T(d) / d) ** .7
def rel(name, total, events, n=2, lufs=-22):
    @S(name, n, lufs)
    def _(r, v):
        ls = []
        for at, kind, f in events:
            at = max(0, at * r.uniform(.96, 1.04))
            if kind == "clunk": ls.append((clunk(r, j(r, f)), at, .8))
            elif kind == "snap": ls += [(clunk(r, j(r, f), 1, .1), at, 1), (tin(r, f * 3.3, .07, 1), at + .004, .45)]
            elif kind == "slide": ls.append((slide(r, .12, f, f * 6), at, .4))
            elif kind == "tick": ls.append((tin(r, j(r, f), .06, .8), at, .6))
            elif kind == "hiss": ls.append((noise(r, N(.35), -1, 1200, 6000) * dec(.35, .33, .02), at, .4))
            elif kind == "glug": ls.append((bubbles(r, .3, 40, 200, 700, .03, .08), at, .7))
            elif kind == "hum": ls.append((sine(xcurve(.4, [(0, f), (.4, f * 2.5)])) * np.sin(np.pi * T(.4) / .4), at, .35))
        return room(mix(total, *ls), .12, .2, 3500, r)
rel("reload_sidearm", 1.0, [(0, "clunk", 420), (.05, "slide", 700), (.48, "snap", 520), (.78, "slide", 900), (.86, "snap", 680)])
rel("reload_shotgun", 1.3, [(0, "clunk", 300), (.28, "snap", 380), (.55, "snap", 400), (.82, "snap", 420), (1.05, "slide", 500), (1.15, "snap", 280)])
rel("reload_smg", 1.15, [(0, "clunk", 480), (.06, "slide", 800), (.5, "snap", 560), (.86, "tick", 1500), (.96, "snap", 720)])
rel("reload_rifle", 1.45, [(0, "clunk", 340), (.08, "slide", 600), (.62, "snap", 430), (1.08, "slide", 700), (1.22, "snap", 560)])
rel("reload_spray", 1.8, [(0, "clunk", 240), (.05, "hiss", 0), (.55, "glug", 0), (.8, "glug", 0), (1.2, "clunk", 290), (1.45, "snap", 360), (1.5, "hiss", 0)])
rel("reload_heavy", 2.1, [(0, "clunk", 190), (.1, "slide", 350), (.7, "clunk", 230), (1.05, "clunk", 250), (1.5, "slide", 400), (1.72, "snap", 210)], 2, -20)
rel("reload_energy", 1.7, [(0, "clunk", 360), (.04, "hiss", 0), (.5, "snap", 480), (.75, "hum", 160), (1.3, "tick", 2100), (1.38, "snap", 620)])
@S("reload_done", 1, -22)
def _(r, v): return room(mix(.3, (clunk(r, 640, 1, .09), 0, 1), (kalimba(81, .6, r, .3), .01, .25)), .1, .15, 4000, r)
@S("dry_fire", 3, -25)
def _(r, v): return room(mix(.15, (tin(r, j(r, 1700), .05, .8), 0, .8), (wood(r, j(r, 600), .06), .003, .6)), .08, .15, 4000, r)
@S("weapon_swap", 3, -24)
def _(r, v): return room(mix(.4, (whoosh(r, .2, [(0, 400), (.1, 1300), (.2, 700)]), 0, 1.6), (clunk(r, j(r, 460), 1, .1), .14, .6), (tin(r, j(r, 1300), .07), .17, .3)), .1, .15, 3500, r)
@S("overheat", 1, -19)
def _(r, v):
    d = 1.3; h = noise(r, N(d), -2, 500, 4500) * curve(d, [(0, 0), (.03, 1), (.4, .5), (d, 0)])
    return room(mix(d, (h, 0, .9), (sine(xcurve(d, [(0, 520), (d, 90)])) * dec(d, 1.0), 0, .4), (clunk(r, 260), 0, 1)), .3, .2, 3500, r)

# ================================================================ hits and pops
@S("hit_flesh", 6, -23)
def _(r, v):
    d = .11; f = j(r, 360, .14)
    x = sine(xcurve(d, [(0, f), (.03, f * 1.75), (.055, f * 1.5), (d, f * 1.25)])) * dec(d, .085, .002)
    x += .25 * sine(xcurve(d, [(0, f * 2.02), (.03, f * 3.5), (d, f * 2.6)])) * dec(d, .05, .002)
    return room(sat(x + .7 * lp(white(r, N(d)), 1100) * dec(d, .045), 1.3), .06, .12, 3000, r)
@S("hit_head", 5, -18)
def _(r, v):
    f = j(r, 1480, .03); d = .16
    x = modal(d, [f, f * 1.5, f * 2.76, f * 4.1], [1, .5, .35, .15], [.09, .07, .04, .02], r)
    x += .8 * sine(fall(d, 700, 300, .008)) * dec(d, .04) + .5 * mix(d, (hp(click(r, 9000, .004), 1200, 1), 0, 1))
    return room(sat(x, 1.5), .1, .14, 5000, r)
@S("hit_armor", 6, -20)
def _(r, v):
    d = .34; f = j(r, 980, .2); x = tin(r, f, d, .9)
    if v % 2 == 0:  # half of them ricochet away
        g = xcurve(d, [(0, j(r, 2500, .15)), (d, 1150)]) * (1 + .012 * sine(38, d))
        x += .4 * sine(g) * curve(d, [(0, 0), (.03, 1), (d, 0)]) ** 1.5
    return lp(room(sat(x + .5 * sine(fall(d, 420, 190, .01)) * dec(d, .06), 1.4), .2, .22, 4500, r), 7500, 1)
@S("kill_pop", 8, -20)
def _(r, v):
    d = .2; f = [262, 294, 330, 392, 440, 294, 349, 247][v] * r.uniform(.98, 1.02)
    x = sine(xcurve(d, [(0, f), (.045, f * 2.5), (.07, f * 2.9), (d, f * 3)])) * dec(d, .095, .003)
    x += .55 * sine(fall(d, 240, 95, .012)) * dec(d, .08) + .5 * lp(white(r, N(d)), 2600) * dec(d, .05, .002)
    x += .4 * mix(d, (bubble(f * 3.1, .04, 1.5), .05, 1), (bubble(f * 2.3, .035, 1.7), .085, .7))
    return room(sat(x, 1.4), .1, .16, 4200, r)
@S("kill_pop_big", 4, -15)
def _(r, v):
    d = .5; f = j(r, 130, .08)
    x = sine(xcurve(d, [(0, f), (.07, f * 2.6), (.11, f * 2.9), (d, f * 3)])) * dec(d, .18, .004)
    x += .9 * sine(fall(d, 180, 52, .022)) * dec(d, .26) + .7 * lp(white(r, N(d)), 1900) * dec(d, .11, .002)
    return room(sat(x + .5 * bubbles(r, d, 40, 260, 900) * dec(d, .4), 1.8), .25, .25, 3000, r)

# ================================================================ explosions
def boom(r, d, f0, f1, sub60, n0, n1, ntau, n60, drive=2.6, deb=.35, rt=.7, wet=.32, crack=.8):
    x = sub(j(r, f1), d, sub60) * 1.1 + .8 * sine(fall(d, j(r, f0), f1 * 1.6, .03)) * dec(d, sub60 * .5)
    x += 1.1 * sweep_filter(noise(r, N(d), -2) * 2.6, n1 + (n0 - n1) * np.exp(-T(d) / ntau), .8) * dec(d, n60, .001)
    x += mix(d, (click(r, 7000, .008), 0, crack), (click(r, 3000, .012), .011, crack * .6))
    x = punch(sat(x, drive), .5, .01)
    e = curve(d, [(0, 0), (.06, .5), (.18, 1), (d * .7, .25), (d, 0)])
    return room(x + deb * grains(r, d, 60, 260, 2400, .004, .022, env=e), rt, wet, 2400, r)
S("explosion_small", 4, -13)(lambda r, v: boom(r, .5, 260, 52, .3, 6000, 260, .05, .27, 2.4, .3, .22, .18))
S("explosion_big", 4, -9.5)(lambda r, v: boom(r, 1.7, 190, 34, .85, 7000, 130, .11, .85, 3.2, .45, 1.1, .36))
@S("explosion_acid", 3, -14)
def _(r, v):
    d = 1.0; x = .7 * mix(d, (boom(r, .6, 210, 56, .28, 3000, 260, .05, .26, 2.0, 0, .3, .2), 0, 1))
    x += .9 * bubbles(r, d, 70, 160, 1100, .03, .1) * dec(d, .9, .02)
    return room(x + .3 * noise(r, N(d), -1, 1500, 5000) * dec(d, .8, .05), .3, .2, 3000, r)
@S("explosion_frost", 3, -14.5)
def _(r, v):
    d = 1.2; x = mix(d, (boom(r, .6, 300, 70, .24, 8000, 700, .05, .3, 1.9, 0, .3, .2), 0, .8))
    for _ in range(16):
        f = r.uniform(1500, 4200); x += mix(d, (modal(.4, [f, f * 1.51, f * 2.3], [1, .4, .2], [.25, .15, .08], r), abs(r.normal(.05, .13)), r.uniform(.05, .16)))
    return lp(room(x, .7, .35, 5500, r), 9000, 1)
@S("explosion_emp", 3, -14)
def _(r, v):
    d = 1.1; x = zap(r, d, 1300, 42, .12, 3.5, .5, .6, 1.0) + .8 * sub(40, d, .5) + .5 * arcnoise(r, d) * dec(d, .9)
    x += .3 * sine(xcurve(d, [(0, 160), (.5, 620), (d, 700)])) * curve(d, [(0, 0), (.2, 1), (.7, 0)])
    return lp(room(sat(x, 2), .6, .3, 3500, r), 7000, 1)
@S("artillery_whistle", 2, -21)
def _(r, v):
    d = 1.6; f = xcurve(d, [(0, j(r, 1500)), (d, 520)]) * (1 + .006 * sine(7, d)); e = curve(d, [(0, 0), (.5, .4), (1.5, 1), (d, 0)])
    return room((.7 * sine(f) + .15 * sine(2 * f)) * e + 2.2 * sweep_filter(noise(r, N(d), -1), f, 5, "bp") * e, .4, .25, 2600, r)
@S("orbital_beam", 1, -11.5)
def _(r, v):
    d = 5.2; t = T(d); e = curve(d, [(0, 0), (.45, .15), (.5, 1), (4.3, .9), (d, 0)])
    ch = curve(d, [(0, 0), (.4, 1), (.48, 0)]) * sine(xcurve(d, [(0, 120), (.45, 1100), (d, 1100)]))
    dr = curve(d, [(0, 1), (4.2, 1), (d, .35)])
    x = sum(saw(midi(m) * dr * (1 + q)) for m in (38, 45, 50, 53) for q in (-.004, .005)) * .16
    x = sweep_filter(x, xcurve(d, [(0, 400), (.5, 3200), (1.2, 1600), (4.2, 1900), (d, 200)]), 1.0)
    x += .8 * sine(36.7 * dr) + .8 * noise(r, N(d), -3, 60, 2500) * (1 + .4 * np.sin(TAU * 11 * t)) + .3 * arcnoise(r, d)
    hit = boom(r, 1.7, 190, 34, .9, 7000, 130, .11, .85, 3, .3, .8, .3)
    return room(sat(mix(d, (x * e, 0, .75), (ch, 0, .4), (hit, .47, .8)), 1.9), 1.0, .3, 3000, r)
@S("explosion_holy", 2, -13)
def _(r, v):
    x = mix(2, (boom(r, .8, 260, 52, .35, 6000, 300, .05, .3, 2.0, .1, .4, .2), 0, .8))
    for i, m in enumerate((62, 69, 74, 78, 81)): x += mix(2, (musicbox(m, .8, 1.6), .02 + i * .012, .22))
    return room(x, .8, .3, 4000, r)

# ================================================================ turrets
S("turret_bullet", 6, -20)(lambda r, v: gun(r, .24, (320, 135, .011, .065), (700, .55), (5000, 700, .014, .055), .4, (.12, .2, 3000), 2.0, (1700, .05, .025), top=7000))
S("turret_heavy", 4, -17)(lambda r, v: gun(r, .3, (260, 90, .015, .1), (430, .4), (5500, 450, .022, .09), .5, (.18, .24, 2800), 2.4, (900, .08, .035), .2, 7500))
@S("turret_rail", 4, -15.5)
def _(r, v): return lp(room(sat(zap(r, .6, 1700, 105, .045, 2.4, .5, .28, .9) + .4 * sub(52, .6, .3), 2.2), .7, .32, 2800, r), 7500, 1)
@S("turret_arc", 5, -17)
def _(r, v):
    d = .36; return room(sat(bp(arcnoise(r, d, rate=90) * dec(d, .26), 160, 4800, 1) + .5 * zap(r, d, 700, 200, .04, 2.4, 2.03, .12, .6), 1.8), .22, .26, 3400, r)
@S("turret_flame", 4, -21)
def _(r, v):
    d = .55; e = np.sin(np.pi * (T(d) / d) ** .5) ** 1.2
    return room(sat((1.6 * noise(r, N(d), -4, 70, 900) + .8 * bp(noise(r, N(d), -2), 350, 2400, 1)) * e + .3 * grains(r, d, 30, 500, 2400) * e, 1.7), .15, .15, 2600, r)
@S("turret_frost", 4, -20)
def _(r, v):
    d = .5; x = noise(r, N(d), -1, 1000, 5500) * dec(d, .26, .012) * .7 + sine(fall(d, 640, 210, .03)) * dec(d, .12) * .8
    for _ in range(5): x += mix(d, (musicbox(r.choice([86, 90, 93, 98]), .7, .4), r.uniform(.02, .14), .12))
    return room(x, .25, .25, 5000, r)
@S("turret_shell", 4, -14.5)
def _(r, v):
    d = .9; f = j(r, 84); x = sine(xcurve(d, [(0, f * 2.6), (.03, f), (.12, f * 1.18), (d, f * 1.2)])) * dec(d, .36, .0015)
    x += .7 * modal(d, f * np.array([2.5, 3.7, 5.4]), [.6, .35, .2], [.26, .18, .1], r) + .7 * lp(white(r, N(d)), 1500) * dec(d, .1) + .5 * sub(46, d, .4)
    return room(sat(x, 2.3), .6, .3, 2000, r)
@S("turret_laser", 4, -22)
def _(r, v):
    d = .3; f = j(r, 294, .01); x = lp(saw(np.full(N(d), f)) + saw(np.full(N(d), f * 1.5 * 1.004)), 1900) * .5 + .4 * sine(f * 2, d)
    return room(x * np.sin(np.pi * T(d) / d) ** .8, .2, .2, 3500, r)
@S("turret_laser_loop", 1, -24, True)
def _(r, v):
    n = N(2.0); x = sum(saw(np.full(n, f), ph=r.uniform()) for f in (146.5, 147., 220., 220.5, 293.5)) * .25
    return sat(loopf(lambda y: lp(y, 1700), x) * lfo(r, n, 4, 24, .35) + .3 * sine(np.full(n, 588.)) * lfo(r, n, 2, 9, .7) + .12 * noise(r, n, -1, 1200, 5000), 1.3)
@S("turret_flame_loop", 1, -23, True)
def _(r, v):
    n = N(2.2); return sat(1.7 * noise(r, n, -4, 60, 800) * lfo(r, n, 5, 34, .55) + .7 * noise(r, n, -2, 400, 2200) * lfo(r, n, 8, 44, .6) + .4 * grains(r, 2.2, 26, 400, 2200, .004, .02, True), 1.6)

# ================================================================ pickups
@S("coin", 4, -22)
def _(r, v):
    f = midi(81) * r.uniform(.996, 1.004); d = .34
    a = modal(.12, [f, 2.01 * f, 3.9 * f], [1, .3, .15], [.12, .07, .03]); b = modal(.3, [f * 1.335, f * 2.67, f * 5.2], [1, .28, .1], [.27, .13, .04])
    return lp(room(mix(d, (a, 0, .7), (b, .045, 1), (tin(r, 2600, .04, .4), 0, .15)), .12, .16, 6000, r), 9000, 1)
@S("coin_shimmer", 1, -25, True)
def _(r, v):
    n = N(3.0); tr = Track(n); sc = [81, 83, 86, 88, 90, 93, 95, 98]
    for i in range(150):
        f = midi(r.choice(sc)); tr.add(modal(.3, [f, 2.01 * f, 3.9 * f], [1, .22, .08], [.24, .1, .03]), n * (i + r.uniform(0, 1)) / 150, r.uniform(.25, 1))
    return loopf(lambda y: lp(y, 7500, 1), tr.a.sum(1))
@S("scrap", 4, -23)
def _(r, v): return lp(room(mix(.3, (tin(r, j(r, 620, .1), .22, .7), 0, 1), (tin(r, j(r, 900, .1), .14, .7), .05, .6), (wood(r, 330, .08), 0, .5)), .12, .18, 4500, r), 7500, 1)
@S("core", 3, -21)
def _(r, v):
    x = np.zeros(N(.8))
    for i, m in enumerate((69, 76, 81)): x += mix(.8, (fm(np.full(N(.6), midi(m)), 2.0, 1.4 * dec(.6, .2)) * dec(.6, .5, .004), i * .055, .5), (musicbox(m + 12, .5, .6), i * .055, .15))
    return room(x, .4, .3, 5000, r)
@S("heart", 2, -19)
def _(r, v):
    x = mix(1.3, (sub(62, .3, .2), 0, .9), (sub(56, .35, .24), .16, .8))
    for i, m in enumerate((62, 66, 69, 74, 78, 81)): x += mix(1.3, (kalimba(m, .8, r, 1.), .05 + i * .05, .4), (musicbox(m + 12, .5, .8), .05 + i * .05, .12))
    return room(x, .5, .3, 4500, r)
@S("chest", 1, -19)
def _(r, v):
    x = mix(1.6, (clunk(r, 260), 0, .9), (slide(r, .25, 300, 1600), .03, .4))
    for i, m in enumerate((62, 69, 74, 78, 81, 86)): x += mix(1.6, (musicbox(m, .8, 1.2), .22 + i * .055, .35))
    return room(x, .5, .28, 4500, r)

# ================================================================ building
@S("build_place", 4, -17)
def _(r, v):
    d = .75; f = j(r, 250, .06)
    x = mix(d, (wood(r, f * 1.5, .1), 0, .55), (wood(r, f * 1.7, .1), .1, .6), (wood(r, f * .75, .25, .9), .22, 1.1), (sub(68, .4, .22), .22, .9))
    x += mix(d, (noise(r, N(.4), -2, 250, 2800) * dec(.4, .3, .01), .22, .35), (kalimba([62, 64, 66, 69][v], .8, r, .5), .22, .18))
    return room(sat(x, 1.5), .22, .22, 3200, r)
@S("build_deny", 2, -22)
def _(r, v):
    def h(f): return lp(pulse(np.full(N(.13), f), width=.4), 1100) * adsr(.13, .006, .1, .7, .05)
    return room(sat(mix(.4, (h(165), 0, 1), (h(131), .13, 1), (wood(r, 200, .1), .13, .5)), 1.4), .12, .18, 2200, r)
@S("build_sell", 2, -19)
def _(r, v):
    x = mix(.9, (wood(r, 330, .12), 0, .9), (wood(r, 240, .12), .07, .8), (whoosh(r, .25, [(0, 1600), (.25, 400)]), .02, 1.4))
    for i, m in enumerate((86, 81, 88, 93)): x += mix(.9, (modal(.3, midi(m) * np.array([1, 2.01, 3.9]), [1, .25, .1], [.25, .1, .03]), .14 + i * .06, .4))
    return lp(room(x, .2, .2, 5000, r), 9000, 1)
@S("build_upgrade", 2, -17)
def _(r, v):
    x = np.zeros(N(1.4))
    for i in range(4): x += mix(1.4, (tin(r, 1500 + i * 120, .04, .7), i * .045, .35))
    for i, m in enumerate((62, 66, 69, 74, 81)): x += mix(1.4, (kalimba(m, .9, r, 1.), .2 + i * .065, .5), (toypiano(m + 12, .6, .6), .2 + i * .065, .15))
    x += mix(1.4, (clunk(r, 280, 1, .2), .19, .9), (sub(60, .4, .25), .19, .8), (whoosh(r, .5, [(0, 500), (.5, 3200)]), .15, .7))
    return room(sat(x, 1.2), .4, .26, 4500, r)
@S("repair", 4, -21)
def _(r, v): return room(mix(.35, (tin(r, j(r, 720), .14, .8), 0, .9), (wood(r, j(r, 300), .1), 0, .8), (tin(r, j(r, 1700), .04, .7), .11, .3), (tin(r, j(r, 1800), .04, .7), .15, .3)), .15, .2, 4000, r)
@S("wall_hit", 5, -19)
def _(r, v): return room(sat(mix(.4, (wood(r, j(r, 170, .12), .2, .8), 0, 1), (sub(j(r, 72), .3, .15), 0, .9), (grains(r, .25, 60, 500, 2500, .003, .012), .01, .3)), 1.7), .2, .22, 2600, r)
@S("wall_break", 3, -12.5)
def _(r, v):
    d = 1.4; x = mix(d, (boom(r, .6, 180, 48, .3, 3500, 250, .05, .28, 2.2, 0, .3, .2), 0, .9))
    for _ in range(14): x += mix(d, (wood(r, r.uniform(150, 620), r.uniform(.08, .2)), abs(r.normal(.05, .28)), r.uniform(.2, .65)))
    return room(sat(x + .5 * grains(r, d, 80, 350, 2600, .004, .018, env=dec(d, 1.1, .03)), 1.8), .5, .28, 2800, r)
@S("alarm_breach", 1, -13)
def _(r, v):
    x = np.zeros(N(2.2))  # hand bell over a low horn: urgent, never shrill
    for i in range(6): f = midi(74 if i % 2 == 0 else 69); x += mix(2.2, (modal(.7, f * np.array([1, 2.0, 2.76, 4.1]), [1, .6, .3, .12], [.6, .4, .2, .1], r), i * .19, .7))
    for i in range(2): x += mix(2.2, (brass(50, .5, .9, cut=1300), i * .57, .7), (brass(56, .5, .7, cut=1100), i * .57, .4))
    return lp(room(sat(x, 1.4), .5, .28, 3500, r), 6500, 1)
@S("shield_hit", 4, -20)
def _(r, v): return room(modal(.6, j(r, 392) * np.array([1, 1.5, 2.02, 3.01]), [1, .6, .35, .15], [.45, .3, .2, .1], r) + .5 * mix(.6, (lp(white(r, N(.1)), 1500) * dec(.1, .08), 0, 1)), .4, .35, 4000, r)
@S("shield_break", 1, -13)
def _(r, v):
    d = 1.8; x = mix(d, (boom(r, .8, 260, 50, .4, 7000, 400, .06, .4, 2.0, 0, .4, .2), 0, .8))
    for _ in range(24): f = r.uniform(700, 3600); x += mix(d, (modal(.6, [f, 1.5 * f, 2.7 * f], [1, .4, .2], [.4, .2, .1], r), abs(r.normal(.04, .3)), r.uniform(.05, .22)))
    return lp(room(x, .8, .35, 4500, r), 8500, 1)
@S("grinder_loop", 1, -22, True)
def _(r, v):
    n = N(1.6); f = 95.; x = loopf(lambda y: lp(y, 1500), saw(np.full(n, f)) * .5 + saw(np.full(n, f * 1.5 + .0)) * .35)
    x = x * (.65 + .35 * sine(np.full(n, 20.))) + .5 * noise(r, n, -2, 350, 3200) * lfo(r, n, 12, 50, .6) + .5 * sine(np.full(n, 47.5))
    tr = Track(n)
    for i in range(16): tr.add(tin(r, 820, .06, .5), i * n / 16, .22)
    return sat(x + tr.a.sum(1), 1.5)
@S("jump_pad", 2, -16)
def _(r, v):
    d = .8; f = xcurve(d, [(0, 90), (.12, 420), (d, 780)]) * (1 + .1 * np.exp(-T(d) / .25) * sine(19, d))
    return room(sat(sine(f) * dec(d, .55, .004) + .3 * tri(f * 2) * dec(d, .3) + .7 * mix(d, (sub(60, .3, .2), 0, 1)) + 1.2 * whoosh(r, d, [(0, 400), (.2, 1900), (d, 900)]) , 1.5), .25, .22, 3600, r)
@S("portal", 2, -17)
def _(r, v):
    d = 1.3; x = 1.8 * whoosh(r, d, [(0, 300), (.5, 2400), (d, 500)], 2.2)
    for i, m in enumerate((74, 69, 66, 69, 74, 78, 81)): x += mix(d, (fm(np.full(N(.5), midi(m)), 1.003, 1.0) * dec(.5, .45, .02), i * .07, .22))
    return room(x, .8, .4, 4000, r)
@S("shop_ping", 2, -22)
def _(r, v): return room(mix(.6, (kalimba(74 + 7 * v, .8, r, .5), 0, .7), (kalimba(81 + 5 * v, .8, r, .5), .09, .7)), .25, .2, 4500, r)

# ================================================================ gadgets
@S("throw", 3, -23)
def _(r, v): return room(mix(.4, (whoosh(r, .3, [(0, 350), (.12, 1500), (.3, 600)]), 0, 1.6), (tin(r, 2100, .06), 0, .25)), .1, .1, 3500, r)
@S("grenade_bounce", 3, -23)
def _(r, v): return room(mix(.3, (tin(r, j(r, 1050), .1, .6), 0, .8), (wood(r, j(r, 360), .1), 0, .8)), .12, .16, 3500, r)
@S("decoy_music", 1, -19, True)
def _(r, v):
    b = SR * 60 // 140 // 2 * 1; n = b * 32; tr = Track(n)  # a tinny boombox playing its favourite song
    mel = [74, 0, 78, 0, 81, 81, 78, 0, 76, 0, 79, 0, 83, 81, 79, 76, 74, 0, 78, 81, 86, 0, 81, 0, 83, 81, 79, 76, 74, 0, 74, 0]
    bs = [38, 38, 45, 45, 43, 43, 45, 45, 38, 38, 45, 45, 43, 45, 38, 38]
    for i, m in enumerate(mel):
        if m: tr.add(lp(pulse(np.full(N(.16), midi(m)), width=.3), 4000) * adsr(.16, .004, .1, .6, .04), i * b, .3)
        tr.add(shaker(r, .05), i * b, .5 if i % 2 else .25)
        if i % 4 == 0: tr.add(taiko(r, 70, .25, 1, .5), i * b, .9)
        if i % 4 == 2: tr.add(snare(r, .15), i * b, .5)
    for i, m in enumerate(bs): tr.add(bass(m + 12, 1, .22), i * 2 * b, .5)
    return sat(loopf(lambda y: bp(y, 260, 4200, 1), tr.a.sum(1)), 2.2)
@S("mine_arm", 1, -22)
def _(r, v): return room(mix(.6, (clunk(r, 420), 0, .8), (kalimba(86, .8, r, .3), .16, .5), (kalimba(93, .8, r, .3), .28, .5)), .15, .2, 4500, r)
@S("flare", 1, -17)
def _(r, v): return mix(1.6, (gun(r, .4, (240, 90, .02, .14), (420, .5), (4000, 500, .03, .12)), 0, .8), (noise(r, N(1.4), -1, 900, 4500) * curve(1.4, [(0, 0), (.1, 1), (1.4, 0)]) * lfo(r, N(1.4), 10, 60, .5), .08, .5))

# ================================================================ player
@S("footstep", 8, -29)
def _(r, v):
    d = .17; x = lp(white(r, N(d)), j(r, 700, .2)) * dec(d, .06, .004) * 1.2 + .5 * sine(fall(d, 130, 70, .015)) * dec(d, .06)
    return x + .35 * grains(r, d, 130, 900, 3200, .003, .012, env=curve(d, [(0, .3), (.03, 1), (d, 0)]))
def boing(r, d, f0, f1, g=1.0): return sine(xcurve(d, [(0, f0), (d * .5, f1), (d, f1 * 1.1)])) * dec(d, d * 1.1, .006) * g
S("jump", 3, -24)(lambda r, v: room(mix(.3, (boing(r, .22, j(r, 190), 430), 0, .8), (whoosh(r, .25, [(0, 400), (.25, 1300)]), 0, .8)), .08, .12, 3000, r))
S("land", 3, -22)(lambda r, v: room(sat(mix(.35, (sub(j(r, 74), .28, .16), 0, 1), (lp(white(r, N(.2)), 1000) * dec(.2, .1, .003), 0, .9), (grains(r, .2, 90, 700, 2600), .01, .3)), 1.4), .1, .14, 2500, r))
S("dash", 3, -20)(lambda r, v: room(mix(.5, (whoosh(r, .38, [(0, 350), (.1, j(r, 2100)), (.38, 500)], 1.1), 0, 2), (boing(r, .2, 240, 520), 0, .3)), .15, .18, 3500, r))
@S("hurt", 4, -18)
def _(r, v):
    d = .3; f = xcurve(d, [(0, j(r, 270)), (.05, j(r, 340)), (d, 170)])
    x = voice(r, d, f, [(0, "o"), (.12, "u"), (d, "u")], .85, .15) * adsr(d, .008, .3, .6, .14)
    return room(sat(norm(x) + .7 * mix(d, (sub(80, .25, .13), 0, 1)), 1.4), .12, .16, 3500, r)
@S("downed", 1, -17)
def _(r, v):
    x = mix(1.8, (voice(r, .9, xcurve(.9, [(0, 330), (.15, 360), (.9, 110)]), [(0, "a"), (.4, "o"), (.9, "u")], .85, .15) * adsr(.9, .01, .6, .7, .3), 0, .9), (sub(56, .5, .35), .82, 1.2), (lp(white(r, N(.3)), 900) * dec(.3, .16), .82, .8))
    for i, m in enumerate((69, 65, 62)): x += mix(1.8, (toypiano(m, .7, .8), .9 + i * .16, .22))
    return room(sat(x, 1.4), .4, .25, 3000, r)
@S("revive", 1, -17)
def _(r, v):
    x = np.zeros(N(1.8))
    for i, m in enumerate((62, 66, 69, 74, 78, 81, 86)): x += mix(1.8, (kalimba(m, .9, r, 1.2), i * .06, .5), (musicbox(m + 12, .5, 1.), i * .06 + .02, .14))
    return room(x + mix(1.8, (whoosh(r, .7, [(0, 400), (.7, 3000)]), 0, .8), (voice(r, .3, xcurve(.3, [(0, 260), (.3, 420)]), [(0, "u"), (.3, "a")], .85) * adsr(.3, .02, .3, .8, .1), .5, .5)), .6, .3, 4500, r)
S("heal", 2, -23)(lambda r, v: room(mix(.8, (kalimba(74, .7, r, .6), 0, .5), (kalimba(78 + 3 * v, .7, r, .6), .08, .5)), .3, .3, 4000, r))
S("ping", 1, -20)(lambda r, v: room(mix(.8, (bubble(700, .07, 1.8), 0, .8), (musicbox(86, .9, .7), .05, .7)), .3, .25, 5000, r))
@S("emote", 4, -20)
def _(r, v):
    fs = [[(0, 260), (.1, 400), (.35, 300)], [(0, 300), (.12, 240), (.2, 420), (.35, 380)], [(0, 380), (.35, 210)], [(0, 230), (.35, 460)]][v]
    vw = [[(0, "u"), (.35, "a")], [(0, "e"), (.35, "o")], [(0, "a"), (.35, "u")], [(0, "o"), (.35, "e")]][v]
    return room(voice(r, .4, xcurve(.4, fs), vw, .85, .08) * adsr(.4, .015, .4, .8, .12), .15, .18, 4000, r)

# ================================================================ interface
def U(name, lufs, n=1): return S(name, n, lufs, group="ui")
U("ui_hover", -31, 3)(lambda r, v: mix(.07, (wood(r, j(r, 1250, .03), .045, .5), 0, 1)))
U("ui_click", -24, 3)(lambda r, v: room(mix(.14, (wood(r, j(r, 640, .03), .07, .8), 0, .9), (bubble(j(r, 520, .03), .05, 1.7), .004, .7)), .06, .1, 4000, r))
U("ui_slider", -31, 3)(lambda r, v: mix(.05, (tin(r, j(r, 1500, .05), .03, .4), 0, .5), (wood(r, 900, .03), 0, .7)))
U("ui_open", -23)(lambda r, v: room(mix(.45, (bubble(360, .06, 1.6), 0, .7), (bubble(540, .07, 1.7), .06, .8), (whoosh(r, .3, [(0, 500), (.3, 2400)]), 0, .8), (kalimba(81, .6, r, .3), .1, .3)), .12, .18, 4500, r))
U("ui_close", -24)(lambda r, v: room(mix(.4, (bubble(560, .06, .72), 0, .8), (bubble(400, .07, .65), .055, .8), (whoosh(r, .25, [(0, 2000), (.25, 450)]), 0, .7)), .12, .18, 4000, r))
U("ui_deny", -22)(lambda r, v: room(sat(mix(.35, (lp(pulse(np.full(N(.1), 196.), width=.4), 1200) * adsr(.1, .005, .1, .7, .04), 0, .8), (lp(pulse(np.full(N(.14), 155.), width=.4), 1000) * adsr(.14, .005, .1, .7, .06), .1, .9), (wood(r, 260, .08), 0, .4)), 1.3), .08, .12, 2500, r))
@U("ui_buy", -19)
def _(r, v):
    x = mix(1.1, (clunk(r, 340, 1, .12), 0, .9), (tin(r, 1500, .08), .07, .4))
    for i, m in enumerate((81, 86, 90, 93)): x += mix(1.1, (modal(.6, midi(m) * np.array([1, 2.01, 3.9]), [1, .25, .1], [.5, .2, .05]), .1 + i * .05, .4))
    return lp(room(x + mix(1.1, (kalimba(62, .9, r, .8), .1, .5), (kalimba(69, .9, r, .8), .1, .4)), .3, .25, 5000, r), 9000, 1)
U("ui_unlock", -18)(lambda r, v: room(sum(mix(1.6, (toypiano(m, .9, 1.), .08 * i, .4), (kalimba(m - 12, .9, r, 1.2), .08 * i, .4)) for i, m in enumerate((69, 74, 78, 81, 86))), .5, .28, 4500, r))
U("ui_count", -30, 2)(lambda r, v: mix(.06, (wood(r, [980, 1040][v], .035, .6), 0, 1)))

# ================================================================ zombies: goofy beans
def bean(r, d, f, vw, size, a=.05, rl=.2, room_=(.3, .22), drive=1.4, post=None, **k):
    x = norm(voice(r, d, f, vw, size, **k) * adsr(d, a, d, .85, rl))
    if post is not None: x = post(x)
    return room(sat(x, drive), room_[0], room_[1], 2600, r)
@S("groan_shambler", 5, -22)
def _(r, v):
    d = r.uniform(.8, 1.3); b = j(r, 125, .15)
    f = xcurve(d, [(0, b * .9), (d * .3, b * [1.25, 1.1, 1.4, 1, 1.2, 1.5][v]), (d * .7, b), (d, b * .75)]) * (1 + .02 * sine(5, d))
    vw = [[(0, "u"), (d * .5, "o"), (d, "u")], [(0, "n"), (d * .4, "a"), (d, "o")], [(0, "o"), (d * .5, "r"), (d, "u")]][v % 3]
    return bean(r, d, f, vw, 1.05, .08, .35, growl=.35, growl_hz=24, breath=.18)
@S("groan_runner", 5, -21)
def _(r, v):
    k = [3, 2, 4, 2, 3][v]; x = np.zeros(N(.17 * k + .3))  # yappy: eh-eh-EH!
    for i in range(k):
        d = r.uniform(.09, .14) * (1.7 if i == k - 1 else 1); b = j(r, 265, .06) * (1 + .1 * i)
        x += mix(len(x) / SR, (norm(voice(r, d, xcurve(d, [(0, b * .85), (d * .4, b * 1.25), (d, b * .9)]), [(0, "e"), (d, "a")], .85, .2, growl=.3, growl_hz=42)) * adsr(d, .01, d, .8, .05), i * .15 * r.uniform(.9, 1.1), .7 + .3 * i / k))
    return room(sat(x, 1.5), .22, .2, 3000, r)
@S("groan_bloater", 5, -20.5)
def _(r, v):
    d = r.uniform(1.0, 1.5); b = j(r, 78, .1); e = adsr(d, .1, d, .8, .3)
    f = xcurve(d, [(0, b), (d * .35, b * 1.3), (d, b * .7)])
    return bean(r, d, f, [(0, "o"), (d * .4, "u"), (d, "o")], 1.45, .1, .35, growl=.6, growl_hz=15, breath=.15, post=lambda x: x + .55 * bubbles(r, d, 24, 130, 480, .04, .11) * e)
@S("groan_heavy", 5, -20)
def _(r, v):
    d = r.uniform(.8, 1.2); b = j(r, 84, .1); f = xcurve(d, [(0, b), (d * .25, b * 1.2), (d, b * .8)])
    pipe = lambda x: norm(.5 * x + .5 * norm(comb(x, 187, .82, .35)) + .3 * norm(comb(x, 262, .75, .4)))  # voice inside a bucket
    return bean(r, d, f, [(0, "r"), (d * .5, "o"), (d, "u")], 1.3, .05, .25, growl=.5, growl_hz=30, post=pipe)
@S("groan_apex", 4, -17)
def _(r, v):
    d = r.uniform(1.4, 1.9); b = j(r, 56, .08); f = xcurve(d, [(0, b * .9), (d * .25, b * 1.5), (d * .6, b * 1.2), (d, b * .7)])
    return bean(r, d, f, [(0, "o"), (d * .3, "a"), (d, "u")], 1.8, .08, .4, (.7, .3), 2.4, growl=.7, growl_hz=22, breath=.3, tense=.8, post=lambda x: x + .5 * sine(f * .5) * adsr(d, .1, d, .9, .3))
@S("zombie_alert", 5, -21)
def _(r, v):
    d = .42; b = j(r, 200, .14); return bean(r, d, xcurve(d, [(0, b), (.12, b * 1.1), (.24, b * 1.9), (d, b * 1.5)]), [(0, "u"), (.2, "o"), (d, "a")], .95, .02, .12, breath=.15)
@S("zombie_attack", 5, -20)
def _(r, v):
    d = .32; b = j(r, 170, .14); x = norm(voice(r, d, xcurve(d, [(0, b * 1.5), (d, b * .7)]), [(0, "r"), (d, "a")], 1.05, .2, .5) * adsr(d, .01, d, .8, .12))
    return room(sat(x * .8 + mix(d, (wood(r, j(r, 210), .12), .07, .8), (sub(82, .2, .12), .07, .7)), 1.5), .15, .18, 3000, r)
@S("zombie_calm", 6, -25)
def _(r, v):
    ns = [(62, 66), (69, 66), (62, 64, 66), (66, 62), (69, 71, 69), (64, 62)][v]; x = np.zeros(N(.34 * len(ns) + .5))  # happy humming
    for i, m in enumerate(ns): x += mix(len(x) / SR, (voice(r, .38, np.full(N(.38), midi(m - 5)) * (1 + .012 * sine(5.5, .38)), [(0, "n"), (.15, "u"), (.38, "n")], .95, .05, tense=.15) * adsr(.38, .05, .4, .85, .14), i * .32, 1))
    return room(x, .3, .22, 2600, r)
@S("leaper", 4, -19)
def _(r, v):
    d = .6; b = j(r, 240, .08); w = norm(voice(r, d, xcurve(d, [(0, b), (.35, b * 2.3), (d, b * 1.9)]), [(0, "u"), (.3, "e"), (d, "e")], .85, .2) * adsr(d, .02, d, .85, .2))
    return room(mix(.8, (w, .06, .7), (boing(r, .35, 120, 560), 0, .9), (whoosh(r, .5, [(0, 400), (.5, 1800)]), .02, 1)), .22, .22, 3200, r)
@S("spitter", 4, -19)
def _(r, v):
    x = mix(.7, (norm(voice(r, .28, xcurve(.28, [(0, 95), (.28, 150)]), [(0, "r"), (.28, "o")], 1.3, .3, .7, 18)) * adsr(.28, .04, .3, .9, .04), 0, .6), (bubble(j(r, 300), .09, 3.0), .27, 1.1), (lp(white(r, N(.12)), 2600) * dec(.12, .09, .003), .28, .9), (bubbles(r, .3, 40, 350, 1200), .3, .5))
    return room(sat(x, 1.5), .15, .18, 3200, r)
S("spit_land", 3, -20)(lambda r, v: room(sat(mix(.5, (lp(white(r, N(.2)), 1700) * dec(.2, .11, .002), 0, 1), (sub(95, .2, .1), 0, .6), (bubbles(r, .45, 45, 250, 1300), .02, .8)), 1.4), .15, .18, 3200, r))
@S("sapper_fuse", 1, -19, True)
def _(r, v):
    n = N(1.0); tr = Track(n)
    for i in range(6): tr.add(wood(r, 900 if i % 2 else 1100, .05, .6), i * n / 6, .8)
    return .5 * noise(r, n, -2, 1100, 5000) * lfo(r, n, 12, 60, .7) + tr.a.sum(1)
@S("herald_horn", 2, -18)
def _(r, v): return room(mix(1.3, (brass(50 + v, .3, .9, cut=1400, bend=-3), 0, .8), (brass(57 + v, .75, 1, cut=1600, bend=-2), .3, .9)), .8, .3, 2600, r)
@S("horde_loop", 1, -24, True)
def _(r, v):
    d = 6.0; n = N(d); tr = Track(n)  # a crowd of beans shuffling and mumbling
    for i in range(44):
        k = r.uniform(.6, 1.4); b = r.uniform(85, 190)
        tr.add(voice(r, k, xcurve(k, [(0, b), (k * .4, b * r.uniform(1, 1.35)), (k, b * .8)]), [(0, r.choice(list("uon"))), (k, r.choice(list("oura")))], r.uniform(.95, 1.4), .15, .4) * adsr(k, .2, k, .9, .35), r.integers(0, n), r.uniform(.2, .6))
    for i in range(130): tr.add(lp(white(r, N(.14)), 420) * dec(.14, .1, .008), r.integers(0, n), r.uniform(.4, 1.3))
    return sat(loopf(lambda y: lp(room(y, .5, .3, 1800, r)[: len(y)], 2400, 1), norm(tr.a.sum(1))) + .35 * noise(r, n, -4, 40, 260), 1.3)

# ================================================================ bosses
def big_voice(r, d, pts, vw, growl=.6):
    f = xcurve(d, pts); a = norm(voice(r, d, f, vw, 2.1, .35, growl, 19, tense=.9)); b = norm(voice(r, d, f * .5, vw, 2.6, .3, .7, 13, tense=.7)); c = norm(voice(r, d, f * 1.51, vw, 1.5, .3, .5, 31, tense=.7))
    return sat(a + .8 * b + .35 * c + .7 * sine(f * .5) + .5 * noise(r, N(d), -4, 40, 700), 2.4)
@S("colossus_roar", 3, -10.5)
def _(r, v):
    d = [3.4, 2.9, 3.8][v]; x = big_voice(r, d, [(0, 60), (d * .18, 128 + 12 * v), (d * .5, 110), (d, 42)], [(0, "u"), (d * .2, "a"), (d * .6, "o"), (d, "u")]) * adsr(d, .16, d, .85, d * .4)
    return room(echo(x, [.33], [.22], 900), 1.6, .4, 2000, r)
@S("colossus_step", 4, -11)
def _(r, v):
    d = 1.3; x = 1.2 * sub(j(r, 33), d, .75) + .7 * sine(fall(d, 130, 50, .03)) * dec(d, .25) + 1.0 * lp(white(r, N(d)), 480) * dec(d, .3, .002)
    return room(sat(x, 2.6) + .4 * grains(r, d, 60, 160, 1500, .006, .03, env=curve(d, [(0, 0), (.1, 1), (d, 0)])), .9, .3, 1600, r)
@S("colossus_hurt", 4, -13)
def _(r, v):
    d = .95; b = j(r, 118, .08); return room(big_voice(r, d, [(0, b), (.12, b * 1.45), (d, b * .55)], [(0, "a"), (.3, "o"), (d, "u")], .4) * adsr(d, .02, d, .8, .45), 1.0, .32, 2200, r)
@S("rib_open", 1, -13)
def _(r, v):
    d = 2.8; x = np.zeros(N(d))  # a giant wooden toy chest creaks open and glows
    for i in range(9): x += mix(d, (wood(r, 130 * 2 ** (i * 2 / 12), .25, 1), .08 + i * .1 * (1 - i * .035), .75))
    cr = .4 * comb(np.maximum(0, saw(xcurve(1.0, [(0, 22), (1.0, 60)]))) ** 8 * r.uniform(.7, 1, N(1.0)), 310, .85, .3)
    x += mix(d, (norm(cr), 0, .35), (boom(r, .7, 190, 44, .4, 2500, 200, .05, .3, 2.2, .1, .4, .2), .88, .9))
    for i, m in enumerate((50, 57, 62, 65, 69)): x += mix(d, (lp(saw(np.full(N(1.7), midi(m))), 1300) * curve(1.7, [(0, 0), (.25, 1), (1.7, 0)]), .9, .16), (musicbox(m + 12, .8, 1.6), .95 + i * .05, .2))
    return room(sat(x, 1.5), 1.0, .32, 3000, r)
@S("boss_die", 1, -10.5)
def _(r, v):
    d = 6.5; x = mix(d, (big_voice(r, 3.0, [(0, 130), (.3, 165), (1.4, 100), (3.0, 30)], [(0, "a"), (1.2, "o"), (3.0, "u")]) * adsr(3.0, .05, 3, .85, .9), 0, .8))
    for at, g in ((.9, .5), (1.5, .55), (2.0, .6), (2.4, .65)): x += mix(d, (boom(r, .8, 240, 50, .35, 5000, 250, .05, .3), at, g))
    f = 95; pop = sine(xcurve(.6, [(0, f), (.16, f * 3), (.6, f * 3.4)])) * dec(.6, .3, .006)
    x += mix(d, (boom(r, 2.2, 190, 32, 1.1, 8000, 120, .14, 1.1, 3.2, .5, 1.2, .35), 3.05, 1.2), (pop, 3.0, 1))
    for i in range(42): m = r.choice([74, 78, 81, 86, 90, 93]); x += mix(d, (modal(.5, midi(m) * np.array([1, 2.01, 3.9]), [1, .25, .08], [.4, .15, .04]), 3.35 + abs(r.normal(0, 1.0)), r.uniform(.04, .16)))
    return room(sat(x, 1.5), 1.3, .3, 3000, r)
S("miniboss_die", 2, -12)(lambda r, v: room(mix(2.4, (big_voice(r, 1.1, [(0, 150), (.2, 190), (1.1, 60)], [(0, "a"), (1.1, "u")]) * adsr(1.1, .02, 1.1, .85, .3), 0, .7), (boom(r, 1.4, 200, 40, .7, 7000, 180, .09, .7), .85, 1.1)), .7, .25, 2800, r))
@S("miniboss_roar", 2, -13)
def _(r, v): d = 1.7; b = [105, 90, 120][v]; return room(big_voice(r, d, [(0, b * .7), (.35, b * 1.4), (d, b * .6)], [(0, "u"), (.3, "a"), (d, "o")]) * adsr(d, .08, d, .85, .6), .9, .3, 2400, r)
@S("miniboss_warn", 1, -13)
def _(r, v):
    x = np.zeros(N(3.2))
    for at, m in ((0, 38), (.667, 38), (1.333, 39)): x += mix(3.2, (brass(m, .6 if m == 38 else 1.4, 1, cut=1300), at, .9), (brass(m + 12, .6 if m == 38 else 1.4, .8, cut=1500), at, .5), (taiko(r, 55, 1), at, 1))
    return room(sat(x, 1.6), 1.2, .32, 2400, r)
def _redline(r, k):
    e = curve(k, [(0, .25), (.3, .7), (k * .9, 1), (k, .9)])
    f = xcurve(k, [(0, 220), (k * .5, 440), (k * .82, 640), (k, 780)]) * (1 + .03 * sine(xcurve(k, [(0, 5), (k, 26)])))  # past the redline
    w = sum(lp(saw(f * q), 1900) for q in (1, 1.189, .5)) * .35 * e
    return sat(w + .25 * arcnoise(r, k) * np.linspace(0, 1, N(k)) ** 2, 2)
def _blowout(r):
    d = 4.4; s = 2.6; g = xcurve(s, [(0, 420), (s, 38)]) * (1 + .05 * sine(xcurve(s, [(0, 11), (s, 2.5)])))
    x = mix(d, (boom(r, 2.2, 210, 33, 1.2, 9000, 130, .14, 1.1, 3.4, .5, 1.2, .35), 0, 1.25), (lp(saw(g) + saw(g * 1.19), 1000) * curve(s, [(0, .8), (s, 0)]), .25, .26), (arcnoise(r, 3.0) * curve(3.0, [(0, 1), (3, 0)]), .1, .3))
    for i in range(10): x += mix(d, (tin(r, r.uniform(240, 800), .4, .8), .3 + abs(r.normal(0, .8)), r.uniform(.1, .45)))
    return x
S("siren_redline", 1, -13)(lambda r, v: room(_redline(r, 2.2), 1.0, .3, 2600, r))
S("siren_blowout", 1, -10)(lambda r, v: room(sat(_blowout(r), 1.6), 1.4, .32, 2800, r))
S("siren_explode", 1, -10)(lambda r, v: room(sat(mix(6.1, (_redline(r, 1.7), 0, .7), (_blowout(r), 1.7, 1)), 1.6), 1.4, .32, 2800, r))
@S("siren_pulse", 3, -24)
def _(r, v):   # just moved air: no pitch, so it can land anywhere against the horn song
    d = .8; return room(lp(noise(r, N(d), -4, 45, 600), 380) * dec(d, .55, .05) + .4 * sine(fall(d, 70, 48, .08)) * dec(d, .4, .04), .8, .3, 900, r)
@S("siren_relax", 1, -17)
def _(r, v):
    x = mix(3.0, (lp(saw(xcurve(2.2, [(0, 200), (2.2, 48)])), 700) * curve(2.2, [(0, .7), (2.2, 0)]), 0, .3))
    for i, m in enumerate((74, 69, 66, 62)): x += mix(3.0, (musicbox(m, .8, 2), .5 + i * .22, .4), (kalimba(m - 12, .8, r, 1.6), .5 + i * .22, .35))
    return room(x, 1.2, .35, 3500, r)
@S("siren_start", 1, -15)
def _(r, v):
    x = mix(2.8, (clunk(r, 180, 1, .3), 0, 1), (clunk(r, 230, 1, .2), .12, .7))
    f = xcurve(2.4, [(0, 40), (1.6, 293), (2.0, 293), (2.4, 220)])
    return room(sat(x + mix(2.8, (lp(saw(f) + .7 * saw(f * 1.005), 1300) * curve(2.4, [(0, .1), (1.5, 1), (2.4, 0)]), .15, .45), (brass(38, 1.4, .9, cut=900), 1.2, .5)), 1.5), 1.2, .34, 2400, r)
@S("overdrive_on", 1, -13)
def _(r, v):
    x = mix(2.4, (whoosh(r, 1., [(0, 200), (1., 3500)], 1.2, np.linspace(0, 1, N(1.)) ** 2), 0, 2), (taiko(r, 50, 1.2, 1.2), .95, 1.2))
    for i in range(3): x += mix(2.4, (brass((50, 57, 62)[i], 1.2, 1, cut=2000), .95, .6))
    return room(sat(x, 1.8), .9, .3, 2800, r)
S("overdrive_off", 1, -19)(lambda r, v: room(lp(saw(xcurve(1.0, [(0, 293), (1.0, 73)])), 1100) * curve(1.0, [(0, 1), (1.0, 0)]) * .7 + mix(1.0, (clunk(r, 220), .7, .8)), .6, .25, 2500, r))
@S("siren_jammed", 1, -18)
def _(r, v): return room(sat(mix(.8, (clunk(r, 190, 1, .2), 0, 1), (tin(r, 420, .3, .6), .02, .6), (lp(pulse(np.full(N(.3), 110.), width=.3), 900) * adsr(.3, .01, .2, .7, .1), .12, .6), (clunk(r, 170, 1, .2), .3, .9)), 1.5), .3, .22, 2500, r)
@S("siren_shift", 3, -21)
def _(r, v): return room(mix(.5, (tin(r, 1300, .05, .6), 0, .5), (tin(r, 1450, .05, .6), .05, .5), (brass([50, 53, 57][v], .28, .7, cut=1100), .06, .6)), .3, .25, 2600, r)
@S("thunder", 2, -17)
def _(r, v):
    d = 3.6; e = np.abs(lp(r.normal(0, 1, N(d)), 4, 1)); e = e / e.max() * curve(d, [(0, 0), (.08, 1), (.8, .7), (d, 0)])
    return room(sat(3 * lp(noise(r, N(d), -4, 25, 900), 500, 1) * e, 1.8), 1.8, .4, 900, r)
S("chicken", 3, -26)(lambda r, v: bean(r, .3, xcurve(.3, [(0, 420), (.1, 620), (.3, 480)]), [(0, "o"), (.1, "e"), (.3, "o")], .6, .01, .1, breath=.1))

S("explosion_medium", 4, -11.5)(lambda r, v: boom(r, 1.1, 225, 42, .5, 6500, 190, .075, .5, 2.8, .4, .7, .32))
@S("horde_roar", 3, -14)
def _(r, v):   # a few hundred beans make up their minds at once
    d = 2.8; x = np.zeros(N(d))
    for i in range(34):
        k = r.uniform(1.0, 2.0); b = r.uniform(90, 260)
        x += mix(d, (voice(r, k, xcurve(k, [(0, b * .8), (k * .3, b * 1.5), (k, b)]), [(0, "u"), (k * .3, "a"), (k, "o")], r.uniform(.9, 1.5), .2, .5) * adsr(k, .2, k, .9, .5), r.uniform(0, .7), r.uniform(.3, 1)))
    return room(sat(norm(x) + .5 * noise(r, N(d), -4, 40, 500) * curve(d, [(0, 0), (.6, 1), (d, 0)]), 2), 1.2, .35, 2200, r)
@S("zip", 2, -17)
def _(r, v):
    d = .85; return room(2.2 * whoosh(r, d, [(0, 300), (.35, 3200), (d, 500)], 1.6) + .35 * sine(xcurve(d, [(0, 180), (.35, 900), (d, 420)])) * np.sin(np.pi * T(d) / d) ** 2, .3, .25, 3500, r)
@S("gate", 3, -22)
def _(r, v):
    x = mix(.8, (slide(r, .5, 160, 1300), .02, .9), (wood(r, j(r, 190), .2, .7), .46, 1), (wood(r, j(r, 240), .1), 0, .6))
    for i in range(7): x += mix(.8, (tin(r, j(r, 900), .05, .5), .04 + i * .062, .3))
    return room(sat(x, 1.4), .25, .22, 2600, r)
@S("shield_up", 1, -18)
def _(r, v):
    d = 1.3; x = 1.2 * whoosh(r, d, [(0, 250), (.7, 1900), (d, 1200)], 2)
    for i, m in enumerate((50, 57, 62, 66, 69)): x += mix(d, (sine(midi(m), 1.0) * adsr(1.0, .25, 1, .8, .5), i * .06, .22), (modal(.8, midi(m + 12) * np.array([1, 1.5, 2.02]), [1, .4, .2], [.7, .4, .2]), .3 + i * .05, .2))
    return room(x, .7, .35, 3600, r)
@S("harvest", 4, -20)
def _(r, v): return room(sat(mix(.5, (wood(r, j(r, 280, .1), .16), 0, 1), (grains(r, .3, 90, 900, 3800, .003, .014, env=curve(.3, [(0, 1), (.3, 0)])), .02, .5), (noise(r, N(.35), -2, 700, 4500) * dec(.35, .3, .02), .03, .4), (bubble(j(r, 420), .06, 1.7), .12, .5)), 1.3), .15, .2, 3500, r)
S("drone_grab", 3, -26)(lambda r, v: room(mix(.3, (bubble(j(r, 620, .08), .07, 1.8), 0, .8), (tin(r, 1500, .05, .5), .03, .2)), .12, .2, 3800, r))
S("drone_deliver", 2, -25)(lambda r, v: room(mix(.6, (wood(r, 420, .08), 0, .5), (kalimba([78, 81][v], .8, r, .45), .02, .5), (kalimba([81, 86][v], .8, r, .45), .1, .5)), .2, .22, 4200, r))
@S("soldier_down", 3, -21)
def _(r, v):
    d = .5; b = j(r, 330, .08); return bean(r, d, xcurve(d, [(0, b), (.08, b * 1.25), (d, b * .5)]), [(0, "a"), (.2, "o"), (d, "u")], .72, .01, .25, breath=.12)
@S("soldier_spawn", 3, -22)
def _(r, v):   # hup hup!
    b = j(r, 300, .06); q = lambda f: norm(voice(r, .13, xcurve(.13, [(0, f), (.04, f * 1.2), (.13, f * .9)]), [(0, "u"), (.13, "a")], .72, .15)) * adsr(.13, .01, .13, .8, .05)
    return room(mix(.6, (q(b), 0, .8), (q(b * 1.12), .18, .9), (wood(r, 260, .08), .02, .4), (wood(r, 260, .08), .2, .4)), .18, .2, 3400, r)

# ================================================================ jingles
def J(name, lufs): return S(name, 1, lufs, group="ui")
def _stack(d, r, rt=.9): 
    tr = Track(N(d)); return tr
@J("milestone", -15)
def _(r, v):
    x = mix(3.2, (taiko(r, 60, 1), 0, .9), (snare(r), .0, .3)); b = .16
    for i, (m, l) in enumerate(((62, 1), (62, 1), (62, 1), (69, 5))): x += mix(3.2, (brass(m, b * l * 1.1, .9, cut=1900), i * b, .5), (brass(m - 5 if i < 3 else 66, b * l * 1.1, .8, cut=1500), i * b, .35), (toypiano(m + 12, .9), i * b, .3))
    for i, m in enumerate((74, 78, 81, 86, 90)): x += mix(3.2, (musicbox(m, .8, 1.5), .5 + i * .07, .22))
    return room(sat(x + mix(3.2, (taiko(r, 60, 1.2), 3 * b, 1)), 1.4), .9, .28, 3500, r)
@J("victory", -14)
def _(r, v):
    d = 9.5; b = .25; x = np.zeros(N(d))
    ch = [(0, (50, 57, 62, 66)), (4, (55, 59, 62, 67)), (8, (57, 61, 64, 69)), (12, (58, 62, 65, 70)), (14, (60, 64, 67, 72)), (16, (50, 57, 62, 66, 74))]
    for k, (st, ms) in enumerate(ch):
        ln = ((ch[k + 1][0] if k < 5 else 28) - st) * b
        for m in ms: x += mix(d, (brass(m, ln * .95, .85, cut=1700), st * b, .26), (strings(m + 12, ln, .7), st * b, .3))
        x += mix(d, (bass(ms[0] - 12, 1, min(ln, 1.2)), st * b, .6), (taiko(r, 58, 1.2), st * b, .9))
    mel = [(0, 74), (1, 74), (2, 74), (3, 78), (4, 79), (6, 78), (7, 76), (8, 76), (9, 78), (10, 81), (12, 82), (13, 81), (14, 79), (15, 84), (16, 86)]
    for s, m in mel: x += mix(d, (toypiano(m, 1), s * b, .35), (musicbox(m + 12, .8), s * b, .18), (kalimba(m, .9, r), s * b, .35))
    for i, m in enumerate((62, 66, 69, 74, 78, 81, 86, 90, 93, 98)): x += mix(d, (musicbox(m, .9, 2), 4.3 + i * .07, .22))
    for i in range(16): x += mix(d, (snare(r, .15, .5 + .5 * i / 16), 3.0 + i * .0625, .22))
    return room(sat(x, 1.3), 1.4, .3, 3800, r)
@J("defeat", -16)
def _(r, v):
    d = 6.5; x = np.zeros(N(d))  # a music box winding down
    for i, (m, at) in enumerate(((74, 0), (72, .4), (69, .85), (65, 1.4), (64, 2.05), (62, 2.9))):
        x += mix(d, (musicbox(m - .12 * i, .9, 2.4), at, .55), (kalimba(m - 12 - .12 * i, .8, r, 2), at, .4))
    for at, ms in ((0, (50, 57, 65)), (1.4, (46, 53, 62)), (2.9, (38, 45, 53, 57))):
        for m in ms: x += mix(d, (strings(m, 2.6, .6, .3, 1.2, 1200), at, .28))
    x += mix(d, (taiko(r, 48, 1.5), 2.9, .8), (norm(voice(r, .8, xcurve(.8, [(0, 180), (.8, 110)]), [(0, "u"), (.8, "o")], 1.05) * adsr(.8, .1, .8, .8, .4)), 4.1, .18))
    return room(sat(x, 1.2), 1.6, .34, 2800, r)
