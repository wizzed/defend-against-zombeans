"""The zombeans' voices, small, round and silly (owner's rule, December 2026: nothing scary): python tools/sound/fx/cute.py [filter] [--ship]
Every voice is a smooth hum of a few harmonics through a tiny mouth that opens and closes on real vowels, with a pitch that hops.
No growl, no breath of a beast, no minor howl. Crowds are many such beans, each with its own size and its own moment.
Made in build/sound/cute; --ship puts them in the game in place of the old takes."""
import glob, os, re, shutil, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import dsp
dsp.OUT = os.path.join(dsp.ROOT, "build", "sound", "cute")
from desk import *
VOWEL = {"a": (800, 1300, 2750), "o": (560, 900, 2500), "oo": (340, 780, 2350), "e": (560, 1900, 2700), "ee": (310, 2450, 3200), "u": (600, 1200, 2550),
    "m": (260, 950, 2200), "n": (270, 1600, 2600), "w": (300, 620, 2300), "y": (290, 2400, 3100), "b": (260, 800, 2300)}
SHUT = ("m", "n", "b")

def bean(steps, size=1.0, vib=0.0, air=0.02, g=None):
    """steps: [(seconds, sound, pitch in Hz, loudness)], glided through. size: 1 a small bean, 1.6 a big one (a longer mouth)."""
    d = sum(s[0] for s in steps); t = T(d + .06); at = np.cumsum([0] + [s[0] for s in steps]); mid = [0.0]; key = [steps[0]]
    for s, a in zip(steps, at): mid += [a + s[0] * .35, a + s[0] * .8]; key += [s, s]
    f = np.exp(np.interp(t, mid, [np.log(k[2]) for k in key])) * (1 + vib * np.sin(2 * np.pi * 6.2 * t) * np.clip(t / .25 - .4, 0, 1))
    if g is not None: f = f * (1 + .012 * np.interp(t, np.linspace(0, d + .06, 12), g.standard_normal(12)))
    ph = 2 * np.pi * np.cumsum(f) / R; F = [np.interp(t, mid, [VOWEL[k[1]][j] * 1.12 / size for k in key]) for j in range(3)] + [np.full(len(t), 3900. / size)]
    gate = np.interp(t, mid, [k[3] * (.4 if k[1] in SHUT else 1) for k in key]); gate = gate * np.clip(t / .014, 0, 1) * np.clip((d + .03 - t) / .06, 0, 1); x = np.zeros(len(t))
    for h in range(1, 26):
        q = h * f; a = h ** -.55 * np.clip((9000 - q) / 2500, 0, 1)
        if a.max() <= 0: break
        for c, bw in zip(F, (110, 140, 200, 320)): a = a * c * c / np.sqrt((c * c - q * q) ** 2 + (bw * q) ** 2)
        x += a * np.sin(h * ph)
    x /= np.abs(x).max() + 1e-9
    if g is not None and air: x += air * bp(white(len(t) / R, g)[:len(t)], 1500, 6000) * 3
    return x * gate

def pop(f=700, up=1.8, d=.07):
    """A lip or a bubble."""
    t = T(d); return np.sin(2 * np.pi * np.cumsum(f * up ** (t / d)) / R) * np.exp(-t / d * 4) * np.clip(t / .002, 0, 1)
def lay(d, *parts):
    x = np.zeros(int(d * R))
    for at, y, k in parts: i = int(at * R); y = y[:max(0, len(x) - i)]; x[i:i + len(y)] += y * k
    return x
def end(x): return fade(x, .002, .03)
def air(x, mix=.2): return fade(pad(mono(inroom(x, "hall", mix)), len(x) + .6 * R), 0, .5)

# ---------------------------------------------------------------- what one bean says: words(pitch, dice) -> steps
SAY = {
    "bwuh": lambda p, g: [(.05, "b", p * .8, .7), (.16, "u", p * 1.05, 1), (.12, "u", p * 1.3, .7)],
    "uhoh": lambda p, g: [(.14, "u", p * 1.2, 1), (.07, "m", p * 1.1, .02), (.24, "o", p * .9, .95)],
    "nyeh": lambda p, g: [(.05, "n", p, .8), (.05, "y", p * 1.1, .9), (.18, "e", p * 1.2, 1), (.08, "e", p, .6)],
    "bubu": lambda p, g: [(.04, "b", p, .5), (.09, "u", p * 1.1, 1), (.04, "b", p, .4), (.09, "u", p * 1.25, 1), (.04, "b", p, .4), (.15, "oo", p * .95, .9)],
    "ooh": lambda p, g: [(.08, "oo", p * .9, .8), (.22, "oo", p * 1.35, 1), (.14, "o", p * 1.15, .7)],
    "mmm": lambda p, g: [(.18, "m", p, 1), (.2, "m", p * 1.12, 1), (.22, "m", p * .94, .8)],
    "wee": lambda p, g: [(.05, "w", p * .8, .8), (.14, "ee", p * 1.25, 1), (.16, "ee", p * 1.6, .8)],
    "yip": lambda p, g: [(.04, "y", p, .8), (.08, "a", p * 1.5, 1), (.05, "m", p * 1.3, .02), (.04, "y", p * 1.1, .8), (.09, "a", p * 1.7, 1)],
    "hehe": lambda p, g: [s for i in range(3) for s in ((.08, "e", p * (1.35 - .1 * i), 1), (.05, "e", p * (1.15 - .1 * i), .08))],
    "yoohoo": lambda p, g: [(.05, "y", p, .8), (.2, "oo", p * 1.335, 1), (.05, "oo", p * 1.3, .15), (.34, "oo", p, .95)],
    "wow": lambda p, g: [(.07, "w", p * .85, .7), (.2, "a", p * 1.3, 1), (.14, "w", p * .9, .6)]}
def word(w, p, g, size=1.0, slow=1.0, vib=.0): return bean([(s[0] * slow * g.uniform(.92, 1.08), s[1], s[2] * g.uniform(.97, 1.03), s[3]) for s in SAY[w](p, g)], size, vib, .02, g)
def pick(k, *w): return w[k % len(w)]

def groan_shambler(g, k): return end(word(pick(k, "bwuh", "uhoh", "bubu", "ooh", "nyeh", "mmm"), g.uniform(300, 355), g, 1.0, 1.35))
def groan_runner(g, k): return end(word(pick(k, "wee", "yip", "hehe", "nyeh", "wee", "yip"), g.uniform(420, 490), g, .85, 1.1))
def groan_heavy(g, k): return end(word(pick(k, "bwuh", "bubu", "mmm", "uhoh", "wow", "ooh"), g.uniform(205, 235), g, 1.25, 1.6))
def groan_bloater(g, k):   # a tummy full of bubbles
    x = word(pick(k, "ooh", "bubu", "bwuh", "wow", "mmm", "uhoh"), g.uniform(240, 275), g, 1.15, 1.4); return end(lay(len(x) / R + .3, (0, x, 1), *[(g.uniform(.05, len(x) / R + .15), pop(g.uniform(330, 800), 1.9, .08), g.uniform(.2, .45)) for _ in range(6)]))
def groan_apex(g, k): return end(word(pick(k, "wow", "bwuh", "bubu", "ooh", "uhoh"), g.uniform(155, 178), g, 1.45, 2.3, .015))
def zombie_alert(g, k): return end(word(pick(k, "ooh", "uhoh", "yip", "wow", "bwuh", "hehe"), g.uniform(360, 420), g, .92, .95))
def zombie_attack(g, k):   # nom
    p = g.uniform(380, 450); y = bean([(.03, "a", p * 1.25, 1), (.05, "o", p, .8), (.1, "m", p * .85, .9)], .95, 0, .02, g); return end(lay(.34, (0, pop(520, 1.7, .05), 1.0), (.004, y, 1), (.2, pop(620, 1.5, .04), .3)))
def zombie_calm(g, k):   # asleep: a hum, or a snore that ends in a little whistle
    p = g.uniform(270, 315)
    if k % 2: return end(word("mmm", p, g, 1.0, 1.7))
    t = T(.5); w = np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .3, .5], [900, 1250, 1050])) / R) * np.interp(t, [0, .08, .4, .5], [0, .13, .1, 0]); z = bean([(.3, "m", p * .75, .8), (.25, "n", p * .95, 1)], 1.1, .05, .03, g); return end(lay(1.25, (0, z, 1), (.68, w, 1)))

def crowd(g, d, n, words, lo, hi, spread, first=0.0, slow=(1, 1.3), size=(.85, 1.25), same=None):
    """n beans. same: they sing it together, on these steps of a major chord."""
    x = np.zeros(int(d * R))
    for i in range(n):
        p = g.uniform(lo, hi) if same is None else lo * same[i % len(same)] * g.uniform(.988, 1.012); y = word(words[i % len(words)], p, g, g.uniform(*size), g.uniform(*slow), .012); y = lp(y, g.uniform(2500, 7000), 1)
        at = int((first + g.uniform(0, spread)) * R); y = y[:max(0, len(x) - at)]; x[at:at + len(y)] += y * g.uniform(.4, 1)
    return x
CHORD = (1, 1.25, 1.5, 2, .75)
def horde_howl(g, k):   # far friends: yoo-hoo, and one answers
    w = pick(k, "yoohoo", "ooh", "yoohoo", "wow", "yoohoo", "wee"); x = crowd(g, 2.6, 7, [w], 300, 0, .06, 0, (1.5, 1.6), same=CHORD) + .5 * crowd(g, 2.6, 3, [pick(k + 1, "hehe", "yip", "ooh")], 330, 420, .25, 1.35); return end(air(x, mix=.3))
def horde_close(g, k):   # the warning: uh-oh, all together, then giggles
    x = crowd(g, 1.8, 9, ["uhoh"], pick(k, 300, 320, 285), 0, .03, 0, (1.2, 1.25), same=CHORD) + .55 * crowd(g, 1.8, 5, ["hehe", "yip"], 340, 460, .5, .6); return end(air(x, mix=.12))
def horde_roar(g, k):   # everybody cheers
    x = crowd(g, 2.5, 26, ["wow", "wee", "ooh", "yip"], 230, 440, .5, 0, (1.6, 2.4)) + crowd(g, 2.5, 8, ["wee" if k % 2 else "wow"], 290, 0, .08, .05, (2.4, 2.6), same=CHORD); return end(air(x, mix=.2))
def loop(name, d, over=1.0):
    g = rng(sum(map(ord, name))); n = d + over
    if name == "horde_far": x = air(lp(crowd(g, n, 46, ["mmm", "ooh", "bubu", "yoohoo", "hehe", "wow"], 220, 420, n - .2, 0, (1.1, 1.9)), 2600, 1), mix=.35)
    elif name == "horde_loop": x = crowd(g, n, 60, ["bubu", "bwuh", "nyeh", "mmm", "hehe", "uhoh"], 220, 420, n - .2, 0, (1, 1.5))
    else:   # little feet, pit-a-pat, and somebody goes whee
        feet = lay(n, *[(g.uniform(0, n - .1), lp(pop(g.uniform(150, 330), .55, g.uniform(.03, .06)), 3000, 1), g.uniform(.25, 1)) for _ in range(int(n * 75))]); x = feet / np.abs(feet).max() + .22 * crowd(g, n, 26, ["wee", "yip", "hehe"], 300, 460, n - .2)
    return seamless(comp(pad(x, n * R), -20, 2.5, .02, .2), over)

ONE = {f.__name__: (f, n) for f, n in ((groan_shambler, 6), (groan_runner, 6), (groan_heavy, 6), (groan_bloater, 6), (groan_apex, 5), (zombie_alert, 6), (zombie_attack, 6), (zombie_calm, 6), (horde_howl, 6), (horde_close, 3), (horde_roar, 3))}
SOFTER = {"horde_howl": -3.0, "horde_close": -3.0, "horde_roar": -3.0}   # nobody has to jump
LOOPS = {"horde_far": 10.0, "horde_loop": 7.0, "stampede_loop": 7.0}
if __name__ == "__main__":
    want = next((a for a in sys.argv[1:] if a[0] != "-"), "")
    for n, (f, c) in ONE.items():
        if want in n: takes(n, f, c, trim=SOFTER.get(n, 0.0))
    for n, d in LOOPS.items():
        if want in n: save(n, loop(n, d))
    if "--ship" in sys.argv:
        game = os.path.join(dsp.ROOT, "assets", "audio", "sfx"); put = 0
        for n in list(ONE) + list(LOOPS):
            new = glob.glob(os.path.join(dsp.OUT, "sfx", n + ".wav")) + glob.glob(os.path.join(dsp.OUT, "sfx", n + "_[0-9]*.wav")); assert new, n
            for p in glob.glob(os.path.join(game, n + "*.wav")):
                if re.fullmatch(n + r"(_\d+)?\.wav", os.path.basename(p)): os.remove(p)
            for p in new: shutil.copyfile(p, os.path.join(game, os.path.basename(p))); put += 1
        print(put, "files in the game")
