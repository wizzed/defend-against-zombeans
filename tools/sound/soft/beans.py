"""The soft pass for everything that has a mouth, a heart or big feet: python tools/sound/soft/beans.py [filter]   -> build/sound/soft/sfx
Zombeans keep the words and the voices of fx/cute.py (same dice, same takes), said shorter and with the lips nearly closed. The player's bean and the
soldiers keep the words of fx/voices.py, said by a relaxed throat: no growl, no rattle, no push. Bosses and steps are new: a huge friendly bean that hums."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.dirname(HERE), os.path.join(os.path.dirname(HERE), "fx")]
import dsp
import cute, voices, village
from desk import *
WHERE = os.path.join(dsp.ROOT, "build", "sound", "soft", "sfx")

# ================================================================ the desk of the soft pass
def share(x, a, b): p = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / R); return p[(f >= a) & (f < b)].sum() / (p.sum() + 1e-20)
def tame(x, top, most):
    """Darker above `top`, then a shelf that sinks until 2 to 6 kHz holds less than `most` of the energy. A dull take is left alone."""
    x = lp(x, top, 1); y = x
    for db in range(0, -31, -2):
        y = eq(x, "high", 1700, db, .7) if db else x
        if share(y, 2000, 6000) < most * .85: break
    return y
def put(stem, x, lv, top=3600, most=.03, a=.005, b=.04, loop=False):
    x = mono(np.asarray(x, float)); assert np.isfinite(x).all(), stem
    if loop: x = lp(np.concatenate([x, x, x]), top, 1)[len(x):2 * len(x)]; x = x - x.mean()   # filtered as if it had always been playing
    else: x = fade(tame(hp(x, 45), top, most), a, b)
    x = x * amp(lv - short_loud(x)); assert truepeak(x) < -3, stem; g = np.random.default_rng(1).uniform(-1, 1, x.shape) / 32768
    os.makedirs(WHERE, exist_ok=True); wavfile.write(os.path.join(WHERE, stem + ".wav"), R, (np.clip(x + g * (np.abs(x) > 1e-5), -1, 1) * 32767).astype(np.int16))
def dice(name, k): return rng(sum(map(ord, name)) * 100 + 7919 + k)   # the same as desk.takes: the takes of the game, not new ones

# ================================================================ zombeans: the same words, smaller
_word = cute.word
def brisk(fn, q):
    def f(g, k):
        cute.word = lambda w, p, g, size=1.0, slow=1.0, vib=.0: _word(w, p, g, size, slow * q, vib)
        try: return fn(g, k)
        finally: cute.word = _word
    return f
def howl(g, k):   # four far friends: yoo-hoo. No answer: it comes every few seconds
    w = cute.pick(k, "yoohoo", "ooh", "yoohoo", "wow", "yoohoo", "ooh"); p = cute.pick(k, 300, 330, 270, 300, 320, 285); return cute.air(cute.end(cute.crowd(g, 1.7, 4, [w], p, 0, .05, 0, (1.3, 1.4), same=(1, 1.25, 1.5, .75))), .22)
def close(g, k):   # the warning: a few say uh-oh together, one giggles
    x = cute.crowd(g, 1.6, 5, ["uhoh"], cute.pick(k, 300, 320, 285), 0, .03, 0, (1.2, 1.25), same=cute.CHORD) + .3 * cute.crowd(g, 1.6, 1, ["hehe"], 360, 410, .1, .75); return cute.air(cute.end(x), .10)
def cheer(g, k):   # a dozen, not an army: "wooow", in a chord
    x = .6 * cute.crowd(g, 2.1, 7, ["wow", "ooh"], 240, 400, .3, 0, (1.6, 2.1)) + cute.crowd(g, 2.1, 5, [cute.pick(k, "wow", "ooh", "wow")], cute.pick(k, 280, 300, 262), 0, .05, .04, (2.2, 2.4), same=cute.CHORD); return cute.air(cute.end(x), .15)
def bed(name, d, over=1.0):
    g = rng(sum(map(ord, name))); n = d + over
    if name == "horde_far": x = cute.air(cute.crowd(g, n, 40, ["mmm", "ooh", "bubu", "yoohoo", "wow"], 220, 380, n - .2, 0, (1.2, 2.0)), .35)
    elif name == "horde_loop": x = cute.crowd(g, n, 52, ["bubu", "bwuh", "mmm", "uhoh", "ooh"], 220, 390, n - .2, 0, (1.1, 1.6))
    else:   # many soft little feet and now and then a whee
        p = cute.lay(n, *[(g.uniform(0, n - .1), fade(cute.pop(g.uniform(170, 330), .6, g.uniform(.04, .07)), .004, .01), g.uniform(.4, 1)) for _ in range(int(n * 70))]); x = p / np.abs(p).max() + .16 * cute.crowd(g, n, 16, ["ooh", "wee", "wow"], 290, 420, n - .2)
    x = pad(x, n * R)
    if name != "stampede_loop": e = np.sqrt(lp(np.r_[x, x, x] ** 2, 1.2, 1)[len(x):2 * len(x)].clip(1e-9)); x = x / e ** .7   # a bed lies still: slow swells are ironed out
    return seamless(comp(x / np.abs(x).max(), -22, 3, .03, .3), over)

# ================================================================ your bean, the soldiers, spitter and leaper: the same words, a relaxed throat
_say, _glue, _vpop, _vair, _clay = voices.say, voices.glue, voices.pop, voices.air, voices.clay
def _ease(v, k): return [(t, q * k) for t, q in v] if isinstance(v, list) else v * k
def _say2(g, d, f0, mouth, **o):
    rd = o.get("rd", 1.0); o.update(sub=0.0, growl=0.0, trill=0.0, jit=.004, shim=.02, rd=[(t, max(1.3, q * 1.3)) for t, q in rd] if isinstance(rd, list) else max(1.3, rd * 1.3), breath=_ease(o.get("breath", .08), .45)); return _say(g, d, f0, mouth, **o)
def _glue2(x, drive=1.8, low=0.0, mid=0.0, fm=1300, edge=12.0, fe=1500, cut=60, end=.02, **o): return fade(comp(voices.nrm(hp(x, cut)), -14, 2, .01, .1), .003, max(end, .03))
def relaxed(fn, lips=.35, puff=.4, takes=(1,)):
    """takes: how much higher or lower each take speaks."""
    def f(g, k):
        h = takes[k % len(takes)]; voices.clay = lambda *a, **o: _clay(*a, **o) * .45; voices.say, voices.glue, voices.pop, voices.air = lambda g, d, f0, m, **o: _say2(g, d, _ease(f0, h), m, **o), _glue2, lambda *a, **o: _vpop(*a, **o) * lips, lambda *a, **o: lp(_vair(*a, **o), 1800) * puff
        try: return fn(g, k)
        finally: voices.say, voices.glue, voices.pop, voices.air = _say, _glue, _vpop, _vair; voices.clay = _clay
    return f
def early(fn, fall=.16):
    """What answers a blow is loudest at once and then lets go."""
    def f(g, k): x = fn(g, k); e = np.sqrt(np.convolve(x ** 2, np.hanning(960) / 480, "same")); x = x * np.minimum(6, e.max() / (e + .12 * e.max())) ** .6; return x * np.exp(-np.arange(len(x)) / R / fall)
    return f
def spit_land(g, k):   # "plop-blup": a spoon of porridge, and two bubbles
    p = 1 + .06 * g.uniform(-1, 1); x = layer((0, voices.drop(360 * p, 170 * p, .15, .004)), (0, lp(pink(.12, g), 1100) * perc(.12, .004, .12), .5)); u = .13
    for i in range(2): x = layer((0, x), (u, fade(cute.pop(g.uniform(300, 380) * p * (1 + .25 * i), 1.8, .07), .004, .01), .34 * .7 ** i)); u += g.uniform(.08, .11)
    return pad(x, .40 * R)
def heartbeat(g, k):   # "b-dum" through a pillow
    h = lambda f, to, d: voices.drop(f, to, d, .010, .3); return pad(lp(layer((0, h(150, 88, .14)), (0, h(300, 190, .10), .30), (.145, h(165, 98, .12), .62), (.145, h(330, 210, .09), .18)), 700), .28 * R)
def critical(g, k):   # one round beat and a warm fifth that goes away, no gasp, no shiver
    r = sum(a * np.sin(2 * np.pi * f * T(1.1)) * perc(1.1, .03, t) for f, t, a in ((146.8, 1.1, .8), (220, 1.0, .7), (293.7, .8, .4), (440, .5, .12))); b = layer((0, voices.drop(240, 110, .3, .005, .15)), (0, voices.drop(420, 220, .18, .005, .15), .35)); return cute.air(layer((0, b), (0, r, .30), (.42, voices.drop(170, 100, .2, .01, .3), .35)), .08)[:int(1.2 * R)]
def heal(g, k): return village.heal(g, k)
def horn(g, k):   # "boo-dooo": a little wooden horn on D and up to the fifth
    up = cute.pick(k, 220., 174.6, 196.); d = cute.pick(k, 1.25, 1.1, 1.35); t = T(d); f = np.interp(t, [0, .15, .20, .9, d], [146.8, 146.8, up, up, up * .97]) * (1 + .004 * np.sin(2 * np.pi * 5 * t) * np.clip(t - .5, 0, .4) / .4)
    e = np.interp(t, [0, .03, .13, .17, .24, .7, d], [0, .75, .6, .12, 1, .75, 0]); ph = 2 * np.pi * np.cumsum(f) / R; x = sum(np.sin(h * ph) * q * e ** (1 + .18 * h) for h, q in enumerate((1, .62, .5, .24, .13, .06), 1))
    return cute.air(layer((0, x), (0, lp(hp(pink(d, g), 300), 1200) * e, .06)), .16)[:int(1.75 * R)]

# ================================================================ the big ones: a bean as large as a house, in a good mood
def hum(g, d, steps, size, top):
    """One throat, one pitch: two notes that nearly agree would beat, and a beat is an engine. steps as in cute.bean, sized to last d seconds."""
    s = d / sum(q[0] for q in steps); x = cute.bean([(q[0] * s, q[1], q[2], q[3] * (1.7 if q[1] in cute.SHUT else 1)) for q in steps], size, 0, .012, g); return fade(lp(x, top, 2), .05, min(.5, .3 * d))   # closed lips hum nearly as loud as open ones, and the breath runs out slowly
def place(x, d, mix=.07): return fade(pad(mono(inroom(x, "hall", mix)), d * R), .012, .5)   # little room: a gliding note beats against its own echo
def grumble(kind):
    def f(g, k):
        p = (1, .92, 1.06)[k % 3]; q = lambda *v: [(t, w, h * p, a) for t, w, h, a in v]
        if kind == "colossus": return place(hum(g, 3.1, q((.25, "m", 118, .7), (.5, "o", 150, 1), (.7, "o", 178, .95), (.5, "oo", 140, .8), (.35, "o", 156, .75), (.8, "m", 112, .8)), 1.9, 900), 5.0, .09)          # hmm-OOOh, wo-hommm
        if kind == "hulk": return place(hum(g, 1.7, q((.12, "b", 130, .6), (.5, "o", 185, 1), (.35, "u", 160, .85), (.5, "m", 122, .8)), 1.6, 1100), 2.9)                                                        # bwoo-uhm
        if kind == "broodmother": return place(hum(g, 1.7, q((.2, "m", 215, .8), (.35, "oo", 262, 1), (.2, "o", 225, .7), (.5, "oo", 290, .95), (.4, "m", 220, .7)), 1.35, 1500), 2.8)                         # mm-hoo-ooh, a hen on her eggs
        if kind == "burrower":                                                                                                                                                                              # mumble mumble, and crumbs of earth
            x = hum(g, 1.8, q((.3, "m", 122, .9), (.35, "u", 150, 1), (.25, "m", 128, .8), (.4, "o", 142, .9), (.45, "m", 112, .8)), 1.75, 900); return place(layer((0, x), *[(g.uniform(.1, 1.5), fade(cute.pop(g.uniform(190, 360), .7, .06), .004, .01), g.uniform(.03, .10)) for _ in range(9)]), 3.0)
        if kind == "dreadnought":                                                                                                                                                                          # the same bean with a pot on its head
            x = hum(g, 1.9, q((.2, "w", 120, .7), (.6, "o", 160, 1), (.45, "oo", 135, .9), (.55, "m", 114, .8)), 1.8, 1000); r = modal(x * .02, [207, 333, 490], [.18, .15, .12], [1, .7, .4], len(x) / R + .2); return place(layer((0, x), (0, r / np.abs(r).max(), .25)), 3.0)
        if kind == "juggler": return place(hum(g, 1.55, q((.1, "w", 190, .7), (.3, "o", 270, 1), (.2, "oo", 215, .7), (.35, "a", 300, .9), (.4, "o", 205, .8)), 1.35, 1500), 2.7)                                # wo-ho-wah-oh
        return place(hum(g, 1.6, q((.45, "m", 150, 1), (.2, "m", 135, .5), (.3, "o", 165, .95), (.45, "m", 205, .85)), 1.55, 1200), 2.8)                                                                      # hmmm ... hm-hmm? he has good cards
    return f
def colossus_hurt(g, k):   # "OOF-oh!": a stubbed toe the size of a cart
    p = (1, 1.06, .94, 1.03, .97)[k % 5]; x = hum(g, .92, [(.16, "u", 205 * p, 1), (.22, "o", 175 * p, .6), (.1, "m", 135 * p, .15), (.16, "o", 165 * p, .55), (.28, "oo", 120 * p, .4)], 1.6, 1300); return place(layer((0, x), (0, voices.drop(260, 130, .12, .006), .3)), 1.65, .07)
def colossus_step(g, k):   # "bwomp": a sofa is put down, and the dust settles
    p = (1, .95, 1.06, .97, 1.03)[k % 5]; x = layer((0, voices.drop(210 * p, 92 * p, .42, .007, .22)), (0, voices.drop(400 * p, 230 * p, .16, .006, .2), .3), (0, lp(hp(pink(.5, g), 120), 700) * perc(.5, .012, .35), .4)); x = layer((0, x), *[(g.uniform(.12, .5), fade(cute.pop(g.uniform(220, 420), .7, .04), .004, .01), g.uniform(.02, .06)) for _ in range(6)]); return place(x, 1.3, .10)

# ================================================================ what is made: name: (maker, takes, loudness, dark above, most of 2 to 6 kHz)
C = cute; V = voices
JOBS = {"groan_shambler": (brisk(C.groan_shambler, .88), 6, -28), "groan_runner": (brisk(C.groan_runner, .9), 6, -28), "groan_heavy": (brisk(C.groan_heavy, .88), 6, -27), "groan_bloater": (brisk(C.groan_bloater, .88), 6, -27.5), "groan_apex": (brisk(C.groan_apex, .9), 5, -26.5),
    "zombie_alert": (brisk(C.zombie_alert, .92), 6, -27.5), "zombie_attack": (C.zombie_attack, 6, -28), "zombie_calm": (brisk(C.zombie_calm, .95), 6, -31),
    "horde_howl": (howl, 6, -27), "horde_close": (close, 3, -24), "horde_roar": (cheer, 3, -24),
    "leaper": (relaxed(V.leaper, takes=(1, .93, 1.06, .97)), 4, -26), "spitter": (relaxed(V.spitter, takes=(1, 1.08, .94, 1.13)), 4, -26), "spit_land": (spit_land, 5, -26),
    "hurt": (early(relaxed(V.hurt)), 8, -25), "heartbeat": (heartbeat, 1, -28), "critical": (critical, 1, -22), "downed": (relaxed(V.downed), 1, -22), "revive": (relaxed(V.revive), 1, -22, 4500, .06), "heal": (heal, 2, -26),
    "herald_horn": (horn, 3, -22), "emote": (relaxed(V.emote), 6, -25, 4500, .06), "soldier_spawn": (relaxed(V.soldier_spawn), 8, -26), "soldier_down": (relaxed(V.soldier_down, takes=(1, .96, 1.04, 1.07, 1.02, .94)), 6, -26),
    "colossus_roar": (grumble("colossus"), 3, -20.5), "colossus_hurt": (colossus_hurt, 5, -21.5), "colossus_step": (colossus_step, 5, -23)}
JOBS.update({"miniboss_roar_" + q: (grumble(q), 2, -21) for q in ("hulk", "broodmother", "burrower", "dreadnought", "juggler", "poker")})
LOOPS = {"horde_far": (10.0, -34, 1500), "horde_loop": (7.0, -32, 2000), "stampede_loop": (7.0, -31, 1500)}
if __name__ == "__main__":
    want = sys.argv[1] if len(sys.argv) > 1 else ""
    for n, (f, c, lv, *o) in JOBS.items():
        if want in n:
            for k in range(c): put(n if c == 1 else "%s_%d" % (n, k + 1), f(dice(n, k), k), lv, *o)
            print(n, c, flush=True)
    for n, (d, lv, top) in LOOPS.items():
        if want in n: put(n, bed(n, d), lv, top, loop=True); print(n, flush=True)
