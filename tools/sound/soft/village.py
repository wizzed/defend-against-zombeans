"""The soft pass for the village: menus, money, feet, drones, warnings and jingles. The rules are in tools/sound/SOFT.md.

    python tools/sound/soft/village.py [filter ...]      writes build/sound/soft/<ui|sfx>/, the same files every time

One hand for everything: a felt finger on wood, a round bar, a breath. Short things are made anew here. The jingles, the feet, the hup and the
real siren come from their makers in tools/sound/fx, played softer; the finished files in assets are never read, so shipping them does not soften them twice."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, ".."), os.path.join(HERE, "..", "fx")]
from desk import *
SOFT = os.path.join(ROOT, "build", "sound", "soft")
A3, C4, D4, F4, G4, A4, C5, D5, F5, G5, A5, C6, D6 = (float(hz(m)) for m in (57, 60, 62, 65, 67, 69, 72, 74, 77, 79, 81, 84, 86))
# name: (loudness of the loudest 100 ms, most % of energy from 2 to 6 kHz, first ms that rise)
WANT = dict(ui_hover=(-33, 2, 2), ui_slider=(-32, 2, 2), ui_click=(-29, 2, 2), ui_open=(-28, 2, 3), ui_close=(-28, 2, 3), ui_deny=(-27, 2, 4), ui_buy=(-26, 2, 3), ui_unlock=(-24, 3, 3),
    coin=(-29, 2, 2), coin_shimmer=(-34, 2, 0), scrap=(-28, 2, 2), harvest=(-26, 2, 3), shop_ping=(-25, 2, 3), ping=(-23.5, 3, 3), footstep=(-32, 1, 4), jump=(-28, 2, 4), land=(-28, 2, 4), dash=(-26, 2, 5), throw=(-28, 2, 5),
    drone_grab=(-29, 2, 4), drone_deliver=(-28, 2, 4), alarm_breach=(-20.5, 3, 5), siren_start=(-22, 1, 6), siren_shift=(-26, 1, 4), siren_relax=(-23, 1, 6), siren_jammed=(-24, 1, 5),
    act_rise=(-21.5, 3, 5), defeat=(-21.5, 3, 5), front_lost=(-21.5, 3, 5), front_push=(-21.5, 3, 5), milestone=(-21.5, 3, 5), victory=(-21, 3, 5), dawn_horn=(-20.5, 3, 6))

# ---- the finish
def share(x, lo, hi): p = np.abs(np.fft.rfft(mono(x))) ** 2; f = np.fft.rfftfreq(len(x), 1 / R); return 100 * p[(f >= lo) & (f < hi)].sum() / (p.sum() + 1e-20)
def finish(name, stem, x, end=.03):
    """Closes the top until the 2 to 6 kHz rule holds, rounds the edge, sets the level."""
    t = TARGETS[name]; level, most, rise = WANT[name]; x = np.asarray(x, float); x = mono(x) if t["channels"] == 1 else x; y = x
    for fc in (7000, 5500, 4500, 3700, 3000, 2500, 2100, 1800, 1500, 1250):
        y = np.concatenate([x[-R:], x]) if t["loop"] else x; y = lp(y, fc, 2)[-len(x):]
        if share(y, 2000, 6000) < most: break
    if not t["loop"]: y = fade(y - y.mean(0), rise / 1000, end)
    y = y * amp(level - (loud if t["loop"] else short_loud)(y)); assert np.isfinite(y).all() and truepeak(y) < -3, stem
    p = os.path.join(SOFT, t["dir"], stem + ".wav"); os.makedirs(os.path.dirname(p), exist_ok=True)
    wavfile.write(p, R, np.round((y + np.random.default_rng(1).uniform(-1, 1, y.shape) / 32768 * (np.abs(y) > 1e-5)) * 32767).astype(np.int16))
def dice(name, k): """The same dice as desk.takes throws."""; return rng(sum(map(ord, name)) * 100 + 7919 + k)

# ---- the hand
def rise(n, a): return np.sin(np.minimum(1, np.arange(n) / max(1, a * R)) * np.pi / 2) ** 2
def glide(pts, d): return np.exp(curve([(t, np.log(f)) for t, f in pts], d))
def tone(f, t60, a=.003, parts=((1, 1, 1), (2, .14, .5)), d=None):
    """A round note. f in Hz or a curve; parts: (ratio, weight, share of the ring)."""
    n = len(f) if np.ndim(f) else int((d or t60 * 1.1) * R); p = 2 * np.pi * np.cumsum(np.broadcast_to(f, (n,))) / R; t = np.arange(n) / R
    return sum(w * np.sin(r * p) * 10 ** (-3 * t / (t60 * s)) for r, w, s in parts) * rise(n, a)
def tap(f, t60, g, a=.002, touch=.10):
    """A felt finger on wood: three crooked partials and the skin that lands first."""
    w = g.uniform(.8, 1.2, 2); return layer((0, tone(f, t60, a, ((1, 1, 1), (2.41, .20 * w[0], .5), (4.1, .035 * w[1], .3)))), (0, breath(.025, g, 900, .7, a, .02), touch))
def bar(f, t60, g, a=.004): """A wooden bar with a tube under it."""; return tone(f * (1 + .0008 * g.uniform(-1, 1)), t60, a, ((1, 1, 1), (2, .10, .45), (3.93, .05, .16), (.5, .10, .5)))
def breath(d, g, f, q=.8, a=.01, t60=.2): """Moving air. f may be a curve."""; n = int(d * R); x = svf(pink(d, g), f, q, "band"); x = lp(x, 3000, 1); return x / (np.sqrt((x ** 2).mean()) + 1e-9) * .35 * rise(n, a) * 10 ** (-3 * np.maximum(0, T(d) - a) / t60)
def fall(hi, lo, t60, d, a=.003): t = T(d); return tone(lo + (hi - lo) * np.exp(-t / .022), t60, a, ((1, 1, 1), (2, .25, .7), (3, .08, .5)))
def fit(x, d): return pad(mono(x), int(d * R))

# ---- the interface
def ui_hover(g, k): return fit(tap(520 * (1 + .03 * (k - 1)), .035, g, .002, .16), .05)   # "p"
def ui_slider(g, k): return fit(tap(610 * (1 + .025 * (k - 1)), .045, g, .002, .14), .055)   # "tk", one tooth
def ui_click(g, k): f = 1 + .03 * (k - 1); return fit(layer((0, tap(440 * f, .075, g, .002, .16)), (0, fall(300 * f, 190 * f, .06, .07), .35)), .085)   # "tok"
def ui_open(g, k): return fit(layer((0, tap(D4, .13, g), 1), (.055, bar(A4, .30, g), .50)), .42)   # "to-dum", up a fifth
def ui_close(g, k): return fit(layer((0, tap(A4, .10, g), 1), (.050, tap(D4, .16, g), .60)), .34)   # and down again
def ui_deny(g, k): return fit(layer((0, tap(F4, .12, g, .004, .10), 1), (.110, tap(D4, .15, g, .004, .10), .85)), .36)   # "tup-tup", a head that shakes
def ui_buy(g, k): return fit(layer((0, tap(A4, .16, g, .003), 1), (0, fall(240, 150, .10, .12), .35), (.060, bar(D5, .42, g), .62), (.120, bar(F5, .40, g), .30)), .95)   # "tok-ding"
def ui_unlock(g, k): return fit(layer((0, bar(D4, .5, g), 1), (0, tap(D4, .12, g), .3), *[(.075 * (i + 1), bar(f, .55 + .12 * i, g), v) for i, (f, v) in enumerate(((G4, .62), (A4, .62), (D5, .72)))]), 1.25)   # four steps up on wood

# ---- money. The coin sits on D5: the game's ladder lifts it by up to an octave, and D5 to D6 is warm where D6 to D7 was glitter
def coin(g, k): v = (0, .05, .10, .15)[k % 4]; return fit(layer((0, tone(D5, .15, .002, ((1, 1, 1), (2, .20 + v, .55), (2.76, .05 + .05 * (k % 2), .3)))), (0, breath(.03, g, 700 + 150 * k, .8, .002, .03), .22), (.022 + .004 * k, tone(D5, .09, .003), .16)), .3)
def coin_shimmer(g, k):   # small wooden coins that roll by, for as long as it takes. What rings past the end is at the start already
    n = 8 * R; y = np.zeros(n); at = 0.0
    while at < 8 - .03: c = tone((D5, F5, G5, A5, C6, D6)[g.choice(6, p=(.26, .22, .2, .18, .08, .06))] * (1 + g.uniform(-.004, .004)), .22, .004) * g.uniform(.6, 1); i = int(at * R); y[(i + np.arange(len(c))) % n] += c; at += .062 * g.uniform(.7, 1.3)
    return y
def scrap(g, k): f = 1 + .03 * (k - 1.5); return fit(layer((0, tone(470 * f, .10, .002, ((1, 1, 1), (1.51, .5, .8), (2.74, .10, .5)))), (0, breath(.03, g, 800, .8, .002, .03), .25), (.040 + .004 * k, tone(610 * f, .07, .002, ((1, 1, 1), (1.51, .4, .8))), .32)), .2)   # "tnk-k"
def harvest(g, k): f = 1 + .02 * (k - 1.5); return fit(layer((0, tone(glide([(0, 230 * f), (.05, 400 * f), (.12, 430 * f)], .12), .11, .003), 1), (0, breath(.05, g, 600, .8, .003, .05), .2), (.055, bar(A4, .24, g), .45), (.105 + .004 * k, bar(D5, .26, g), .40)), .42)   # "pop-lin"
def shop_ping(g, k): return fit(layer((0, bar(A4, .42, g), 1), (0, tap(A4, .06, g), .2 + .2 * k), (.150 + .008 * k, bar(F4, .46, g), .85 - .12 * k)), .68)   # "ding-dong"
def ping(g, k): return fit(layer((0, bar(A4, .36, g, .003), 1), (0, tap(A4, .08, g), .3), (.105, bar(D5, .46, g), .80)), .78)   # "da-ding": here

# ---- feet and arms
def footstep(g, k): import voices; return voices.footstep(g, k)
def jump(g, k):   # cloth and a small push, the old "hup" far behind it
    import voices; p = 1 + .03 * g.uniform(-1, 1) + .02 * (k % 3 - 1); v = lp(mono(voices.jump(g, k)), 1300, 2); v = v / np.abs(v).max()
    return fit(layer((0, tone(glide([(0, 210 * p), (.09, 330 * p)], .13), .12, .005), .8), (0, breath(.15, g, glide([(0, 450), (.15, 900)], .15), .8, .008, .13), .7), (0, pad(v, int(.13 * R)) * np.interp(T(.13), [0, .08, .13], [1, .7, 0]), .30)), .19)
def land(g, k): p = 1 + .03 * g.uniform(-1, 1); return fit(layer((0, fall(230 * p, 125 * p, .14, .19, .004), 1), (0, breath(.14, g, 520, .7, .005, .10), .55), (.020, fall(260 * p, 150 * p, .08, .1, .004), .3)), .2)   # "fup"
def dash(g, k): p = 1 + .04 * g.uniform(-1, 1); f = glide([(0, 700 * p), (.04, 900 * p), (.38, 300 * p)], .38); return fit(layer((0, breath(.38, g, f, 1.1, .016, .42), 1), (0, breath(.38, g, f * .5, 1.4, .016, .34), .8), (0, fall(190 * p, 130 * p, .10, .12, .008), .35)), .38)   # "fwoo"
def throw(g, k): p = 1 + .05 * g.uniform(-1, 1); f = glide([(0, 620 * p), (.03, 800 * p), (.32, 380 * p)], .32); return fit(layer((0, breath(.32, g, f, 1.0, .015, .28), 1), (0, breath(.32, g, f * .5, 1.2, .015, .22), .6)), .32)   # "hff"

# ---- drones
def drone_grab(g, k): f = 1 + .03 * (k - 1); return fit(layer((0, tone(glide([(0, 330 * f), (.05, 520 * f), (.1, 540 * f)], .1), .085, .004)), (0, breath(.03, g, 700, .8, .003, .03), .12)), .115)   # "bip"
def drone_deliver(g, k):   # "plup", and it hums away
    f = 1 + .03 * (k - .5); d = .40; t = T(d); hum = tone(glide([(0, 170 * f), (d, 290 * f)], d), 9, .05, ((1, 1, 1), (2, .3, 1))) * (.7 + .3 * np.sin(2 * np.pi * 19 * t)) * np.exp(-t / .13)
    return fit(layer((0, tone(glide([(0, 280 * f), (.05, 430 * f), (.12, 450 * f)], .12), .11, .004)), (.055, bar(A4, .22, g), .30), (.08, hum, .20)), .54)

# ---- warnings
def alarm_breach(g, k):
    """bom-bom-baaam. A mellow wall horn over a big wooden bar, three times and done: the beat and the bare fifth say hurry, not the edge."""
    out = []
    for i, (at, d) in enumerate(((0, .17), (.28, .17), (.56, .60))):
        n = int((d + .15) * R); t = np.arange(n) / R; e = rise(n, .010) * np.where(t < d, 1 - .25 * t / d, .75 * np.exp(-(t - d) / .035)); blow = lambda f: sum(w * np.sin(2 * np.pi * h * np.cumsum(f * (1 - .03 * np.exp(-t / .015))) / R + h * h * .7) for h, w in ((1, 1), (2, .55), (3, .32), (4, .12), (5, .05)))
        out += [(at, (blow(D4) + .75 * blow(A4)) * e, .5), (at, bar(D5, .35, g), .45)]
    return pad(layer(*out), int(1.75 * R))
def siren_start(g, k): import airraid; return lp(airraid.start(g, k), 1900, 1) * np.interp(T(5.2), [0, .3, 2.4, 5.2], [.55, .6, 1, 1])   # the approved one, its lid half closed
def siren_relax(g, k): import airraid; return lp(airraid.relax(g, k), 1700, 1)
def siren_shift(g, k): import airraid; return lp(airraid.shift(g, k), 1300, 1)
def siren_jammed(g, k): import airraid; return lp(airraid.jammed(g, k), 1300, 1)

# ---- the band plays the same tunes with mutes in: less breath in the brass, the drums and cymbals behind it
BACK = dict(s=-7, c=-10, t=-3, k=-4, y=-9, g=-5, w=-4, j=-5)
def band(name):
    import siren
    got = []; old = siren.tune, siren.save
    def quieter(bpm, beats, parts, d, **kw):
        q = []
        for p in parts: drum = p[1].__name__ in ("taiko", "kick", "timpani", "snare", "crash", "tin"); down = BACK.get(p[0], 0) if drum or p[0] in "tyg" and p[1].__name__ != "trombone" else 0; q.append(p[:3] + (p[3] + down, p[4], p[5] * .75) + tuple(p[6:]))
        return old[0](bpm, beats, q, d, **kw)
    siren.tune, siren.save = quieter, lambda stem, x, trim=0.0: got.append(x)
    try: siren.DO[name](name)
    finally: siren.tune, siren.save = old
    return lp(eq(got[0], "high", 1500, -4), 5000, 1)
JINGLES = ("act_rise", "defeat", "front_lost", "front_push", "milestone", "victory", "dawn_horn")
END = dict(ui_hover=.015, ui_slider=.015, ui_click=.025, ui_open=.08, ui_close=.07, ui_buy=.2, ui_unlock=.3, shop_ping=.15, ping=.2, harvest=.1, dash=.08, throw=.1, footstep=.04, siren_start=.9, siren_relax=1.2, siren_jammed=.1, siren_shift=.08, act_rise=.5, defeat=.8, front_lost=.35, front_push=.35, milestone=.35, victory=1.2, dawn_horn=1.4, alarm_breach=.2)
COUNT = dict(footstep=16, jump=5, land=4, dash=4, throw=4)   # as many as the game has now, where targets.json still tells the older number
def make(name):
    n = COUNT.get(name, TARGETS[name]["n"])
    for k in range(n): finish(name, name if n == 1 else "%s_%d" % (name, k + 1), band(name) if name in JINGLES else globals()[name](dice(name, k), k), END.get(name, .03))
if __name__ == "__main__":
    for name in WANT:
        if len(sys.argv) < 2 or any(w in name for w in sys.argv[1:]): make(name); print(name, flush=True)
