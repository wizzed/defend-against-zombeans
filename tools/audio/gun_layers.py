"""Layers the weapon code plays on top of each gun's own shot, plus kill and upgrade cues.
Registered in sfx.REG, built with the rest:  python tools/audio/build.py gun_ kill_confirm upgrade"""
from sfx import *

@S("gun_crack", 4, -19)
def _(r, v):   # the snap: over in 40 ms
    d = .12
    return hp(mix(d, (click(r, 11000, .003), 0, 1), (noise(r, N(.05), -.6, 1800, 9000) * dec(.05, j(r, .035, .1), .0003), 0, .7)), 900, 1)

@S("gun_thump", 4, -15)
def _(r, v):   # the chest: a falling sine with a soft skin on it
    d = .42
    x = sine(fall(d, j(r, 128), j(r, 41), .038)) * dec(d, .34, .002)
    return lp(room(sat(x + .25 * wood(r, j(r, 95), d, .4)[:N(d)], 2.4), .25, .14, 1400, r), 900, 1)

@S("gun_ricochet", 4, -23)
def _(r, v):
    d = .34; f = j(r, [2300, 2900, 1900, 2600][v % 4], .06)
    return room(sine(xcurve(d, [(0, f), (.05, f * 1.25), (d, f * .55)])) * dec(d, .26, .001) * .7 + mix(d, (tin(r, f * .6, .09, .9), 0, .7)), .2, .25, 5000, r)

@S("kill_confirm", 3, -20)
def _(r, v):   # a dry wooden tick with a hint of a bell: reads under any amount of fire
    d = .13
    return mix(d, (wood(r, j(r, 1050, .02), .06, .9), 0, 1), (sine(np.full(N(.1), 2100.)) * dec(.1, .07, .001), .002, .35), (click(r, 8000, .003), 0, .5))

@S("upgrade", 1, -14)
def _(r, v):   # press comes down, then the gun rings with it
    return room(mix(1.5, (clunk(r, 240, 1.3, .2), 0, 1), (sub(58, .4, .22), .01, .9), (tin(r, 900, .3, .9), .02, .5), (slide(r, .16), .16, .5), (clunk(r, 520, 1, .1), .32, .8),
        *((kalimba(m, .9, r, .4), .34 + i * .07, .6) for i, m in enumerate((69, 74, 78, 81, 86)))), .5, .25, 4500, r)

@S("kill_crowd", 3, -14)
def _(r, v):   # a whole row goes down at once: a low crunch, wet on top
    d = .5
    x = sine(fall(d, j(r, 105), j(r, 36), .06)) * dec(d, .3, .002)
    y = mix(d, *((wood(r, j(r, 210 - 22 * i, .15), .12, .5), .012 * i + abs(r.normal(0, .004)), .5) for i in range(5)))
    return lp(room(sat(x * 1.1 + y + mix(d, (noise(r, N(.16), -1.2, 200, 2600) * dec(.16, .1, .001), .004, .6)), 2.2), .3, .16, 1800, r), 2600, 1)

@S("kill_streak", 1, -17)
def _(r, v):   # one bright bar over the ticking; the game tunes it up the scale
    return room(mix(.9, (musicbox(86, .8, .8), 0, .6), (kalimba(74, .9, r, .7), 0, .7), (wood(r, 1050, .05, .8), 0, .4)), .25, .3, 5000, r)

@S("heartbeat", 1, -16)
def _(r, v):   # lub, dub: under everything, felt more than heard
    d = .5; b = lambda f0, f1, t: sine(fall(t, f0, f1, .03)) * dec(t, t * .6, .004)
    return lp(sat(mix(d, (b(92, 46, .2), 0, 1), (b(78, 42, .22), .17, .75)), 2.0), 700, 1)

@S("critical", 1, -13)
def _(r, v):   # the blow that nearly did it: a dull hit, then two falling bells
    return room(mix(1.2, (sub(52, .5, .3), 0, 1), (clunk(r, 180, 1.1, .14), 0, .8), (musicbox(77, .9, .8), .05, .5), (musicbox(70, .9, 1.), .2, .55)), .3, .3, 4200, r)
