"""The beans' talk: one short sound for every letter and syllable, all computed here, nothing recorded or copied.
python tools/sound/voice/letters.py -> assets/audio/voice/bean_talk.tres (read by scripts/net/bean_voice.gd)
and build/voice/index.html, the page to try them on."""
import numpy as np, os, wave, base64, json
from scipy.signal import butter, sosfilt
SR = 32000; rng = np.random.default_rng(3); HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..", ".."); OUT = os.path.join(ROOT, "build", "voice"); os.makedirs(os.path.join(OUT, "wav"), exist_ok=True); WIDE = 6720; pack = []
UH = (600, 1350, 2600)
V = {"a": ((800, 1250, 2700), (760, 1200, 2700)), "e": ((580, 1900, 2700), (560, 1950, 2700)), "i": ((400, 2150, 2850), (360, 2300, 2950)),
     "o": ((580, 950, 2550), (420, 780, 2500)), "u": ((560, 1250, 2550), (520, 1150, 2500)), "ee": ((300, 2450, 3100), (280, 2550, 3200)), "oo": ((340, 850, 2350), (310, 750, 2300))}
def noise(n, lo, hi): return sosfilt(butter(3, [lo, min(hi, SR * .48)], "bandpass", fs=SR, output="sos"), rng.standard_normal(n + 400))[400:]
def env(n, pts): t = np.arange(n) / SR; return np.interp(t, [p[0] for p in pts], [p[1] for p in pts])
def voice(n, F, amp, f0=215):
    """F: [(time, (f1, f2, f3))]. A buzz, shaped by three moving mouth resonances."""
    t = np.arange(n) / SR; f = f0 * (1 + .05 * np.exp(-t * 14) - .10 * t / t[-1]); ph = 2 * np.pi * np.cumsum(f) / SR
    fs = [np.interp(t, [a for a, _ in F], [b[k] for _, b in F]) for k in range(3)] + [np.full(n, 3900.), np.full(n, 5000.)]; out = np.zeros(n)
    for k in range(1, 44):
        h = k * f; g = k ** -.72 * (h < SR * .45)
        for c, bw in zip(fs, (90, 120, 170, 280, 380)): g = g * c * c / np.sqrt((c * c - h * h) ** 2 + (bw * h) ** 2)
        out += g * np.sin(k * ph + k * k * .15)
    return out / (np.abs(out).max() + 1e-9) * env(n, amp)
def add(x, at, y, k): i = int(at * SR); y = y[:len(x) - i]; x[i:i + len(y)] += k * y
def burst(x, at, d, lo, hi, k, rise=.004):
    n = int(d * SR); y = noise(n, lo, hi); y /= np.abs(y).max(); add(x, at, y * env(n, [(0, 0), (rise, 1), (d * .55, .7), (d, 0)]), k)
def make(c, into=None):
    """into: the vowel the mouth opens to. None: the letter alone."""
    TO = V[into][0] if into else UH
    if c in V:
        a, b = V[c]; n = int(.20 * SR); return voice(n, [(0, a), (.12, b)], [(0, 0), (.014, 1), (.10, .9), (.20, 0)])
    n = int(.21 * SR); x = np.zeros(n)
    def say(start, von, t1, amp=1.0, hold=0.0, to=None, murmur=0.0):
        """The mouth goes from the consonant's shape to 'uh'. von: when the voice sets in."""
        to = to or TO
        A = [(0, murmur), (von, murmur), (von + .012, amp), (von + .06, amp * .85), (.205, 0)] if von else [(0, 0), (.01, murmur or .55), (max(hold, .011), murmur or .6), (hold + .03, amp), (hold + .08, amp * .8), (.205, 0)]
        add(x, 0, voice(n, [(0, start), (max(von, hold), start), (max(von, hold) + t1, to), (.19, V[into][1] if into else to)], A), 1)
    # Held sounds. Alone the mouth stays where it is: nnn, mmm, lll, rrr. Before a vowel it opens, see below.
    HELD = {"n": ((260, 1550, 2600), 2300), "m": ((240, 1000, 2200), 1300), "l": ((360, 1150, 2900), 3400), "r": ((330, 1100, 1550), 2600)}
    if into is None and c in HELD:
        shape, top = HELD[c]; y = voice(n, [(0, shape), (.2, shape)], [(0, 0), (.018, 1), (.13, .9), (.20, 0)]); return sosfilt(butter(2, top, "lowpass", fs=SR, output="sos"), y)
    if into is None and c in ("p", "t"):   # a tap and a breath of "uh"
        if c == "p": burst(x, .003, .014, 700, 2200, .085, .006); shape = (420, 1000, 2400)
        else: burst(x, .003, .012, 2600, 6000, .10); shape = (430, 1750, 2750)
        add(x, 0, voice(n, [(0, shape), (.05, UH)], [(0, 0), (.016, 0), (.028, .30), (.05, .20), (.095, 0)]), 1); return x
    if into is None and c == "g":   # as p and t, but the voice hums along from the start
        burst(x, .010, .016, 1500, 2800, .09); add(x, 0, voice(n, [(0, (280, 2100, 2450)), (.012, (280, 2100, 2450)), (.055, UH)], [(0, 0), (.006, .10), (.014, .12), (.028, .30), (.05, .20), (.095, 0)]), 1); return x
    if c == "b": say((250, 850, 2300), .024, .03, murmur=.16); burst(x, .022, .010, 600, 1800, .10)
    if c == "d": say((280, 1850, 2850), .022, .035, murmur=.13); burst(x, .020, .012, 2800, 6500, .15)
    if c == "g": say((280, 2150, 2450), .024, .045, murmur=.12); burst(x, .020, .018, 1500, 3000, .16)
    # Soft: more a tap than a spit.
    if c == "p": burst(x, .003, .012, 700, 2200, .055, .005); burst(x, .010, .016, 600, 2600, .035); say((400, 950, 2350), .022, .025)
    if c == "t": burst(x, .003, .010, 2600, 6000, .09); burst(x, .011, .016, 2200, 5500, .035); say((420, 1800, 2800), .024, .03)
    if c in ("k", "c"): burst(x, .003, .014, 1400, 2700, .12); burst(x, .014, .016, 1300, 3200, .035); say((420, 2050, 2450), .027, .035)
    if c == "q": burst(x, .003, .012, 1100, 2200, .08); say((310, 700, 2300), .018, .055)
    if c == "v": burst(x, 0, .070, 1800, 9000, .10, .02); say((280, 1050, 2350), 0, .03, hold=.055, murmur=.35)
    if c == "z": burst(x, 0, .085, 4600, 10500, .26, .015); say((270, 1700, 2650), 0, .03, hold=.07, murmur=.32)
    if c == "j": burst(x, .014, .045, 2300, 6000, .24, .006); say((270, 1950, 2650), .034, .035, murmur=.16)
    # The hisses. Alone they are nothing but air: ssss, shhh, fff.
    air = {"s": (4600, 10500, .30), "sh": (2200, 5800, .32), "ch": (2300, 6200, .34), "th": (1400, 8500, .17), "f": (1400, 8500, .17)}
    if c in air:
        lo, hi, k = air[c]
        if into is None: burst(x, 0, .19 if c != "ch" else .13, lo, hi, k, .025 if c != "ch" else .010)
        else: burst(x, 0, .072 if c != "ch" else .050, lo, hi, k, .014 if c != "ch" else .010); say((330, 1750, 2700), .058 if c != "ch" else .042, .03)
    if c == "x":
        burst(x, .003, .012, 1400, 2700, .16); burst(x, .022, .15 if into is None else .06, 4600, 10500, .28, .008)
        if into: say((350, 1750, 2700), .074, .03)
    if c == "h":   # only breath, in the shape of the vowel that follows
        shape = V[into or "a"][0]
        for f, k in zip(shape, (.055, .06, .03)): burst(x, 0, .060 if into else .17, f * .7, f * 1.35, k, .02 if into else .035)
        if into: say(shape, .040, .02)
    if c == "l": say((370, 1150, 2900), 0, .028, hold=.062, murmur=.55)
    if c == "r": say((340, 1080, 1550), 0, .055, hold=.045, murmur=.6)
    if c == "m": say((250, 950, 2200), 0, .022, hold=.075, murmur=.42)
    if c == "n": say((260, 1600, 2600), 0, .025, hold=.070, murmur=.40)
    if c == "w": say((310, 620, 2300), 0, .065, hold=.030, murmur=.6)
    if c == "y": say((280, 2450, 3100), 0, .070, hold=.035, murmur=.65)
    return x
EAR = butter(2, [500, 9000], "bandpass", fs=SR, output="sos")
VOW = ["a", "e", "i", "o", "u", "ee", "oo"]; CON = [c for c in "bcdfghjklmnpqrstvwxyz"] + ["sh", "ch", "th"]; data = {}
for c, v in [(c, None) for c in list("abcdefghijklmnopqrstuvwxyz") + ["sh", "ch", "th", "ee", "oo"]] + [(c, v) for c in CON for v in VOW]:
    x = make(c, v); rms = lambda y: np.sqrt(np.convolve(y * y, np.ones(800) / 800, "same").max()); loud = rms(x) ** .6 * (1.25 * rms(sosfilt(EAR, x))) ** .4;   # part of the way toward what the ear hears
    air = v is None and c in ("s", "sh", "ch", "th", "x", "f"); tap = v is None and c in ("p", "t", "g")
    x = np.tanh(x * (.055 if v is None and c == "h" else .07 if air else .115 if v is None and c in "mn" else .11 if tap else .17 if v is None and c in "nmlr" else .26) / loud * 1.1) * .9; m = int(.004 * SR); x[-m:] *= np.linspace(1, 0, m); x[:32] *= np.linspace(0, 1, 32); name = c + ("_" + v if v else "")
    assert np.isfinite(x).all() and np.abs(x).max() > .05, name
    b = (x * 32767).astype("<i2").tobytes(); w = wave.open(os.path.join(OUT, "wav", name + ".wav"), "wb"); w.setparams((1, 2, SR, 0, "NONE", "")); w.writeframes(b); w.close(); assert len(x) <= WIDE; pack.append(b.ljust(WIDE * 2, b"\0")); data[name] = base64.b64encode(b).decode()
with open(os.path.join(ROOT, "assets", "audio", "voice", "bean_talk.tres"), "w", encoding="utf8", newline="\n") as f:
    f.write('[gd_resource type="AudioStreamWAV" format=4]\n\n[resource]\ndata = PackedByteArray("%s")\nformat = 1\nmix_rate = %d\nmetadata/wide = %d\nmetadata/names = PackedStringArray(%s)\n' % (base64.b64encode(b"".join(pack)).decode(), SR, WIDE, ", ".join('"%s"' % n for n in data)))
html = open(os.path.join(HERE, "page.html"), encoding="utf8").read().replace("/*DATA*/", json.dumps(data)); open(os.path.join(OUT, "index.html"), "w", encoding="utf8").write(html); print(len(data), "sounds")
