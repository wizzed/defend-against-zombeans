"""Music and ambience beds. Everything is written into a circular Track, so loops are exact.

music_calm    75 BPM, D major, 16 bars: kalimba, music box, soft bass, cozy village
music_tense_1 90 BPM, D minor, 8 bars, same grid and chords as the siren stems: bass and drums
music_tense_2 the intensity layer: hats, driving octaves, strings, toy-piano alarm
music_boss    120 BPM, D minor, 16 bars: war drums, brass, bean choir
"""
from dsp import *
from inst import *
import siren

REG = {}
def L(fn): REG[fn.__name__] = fn; return fn
CH = {"D": "D3 F#3 A3", "A/C#": "C#3 E3 A3", "Bm": "B2 D3 F#3", "Bm7": "B2 D3 F#3 A3", "G": "G2 B2 D3", "D/F#": "F#2 A2 D3", "Em7": "E2 G2 B2 D3",
      "A": "A2 C#3 E3", "A7": "A2 C#3 E3 G3", "F#m": "F#2 A2 C#3", "Gmaj": "G2 B2 D3 F#3", "Dadd9": "D3 F#3 A3 E4",
      "Dm": "D3 F3 A3", "Bb": "Bb2 D3 F3", "Gm": "G2 Bb2 D3", "Eb": "Eb3 G3 Bb3", "Am": "A2 C3 E3"}
def chord(s): return [note(x) for x in CH[s].split()]


@L
def music_calm():
    r = rng_for("calm"); b = 35280; bar = 4 * b; tr = Track(16 * bar); s = b / SR
    prog = ["D", "A/C#", "Bm7", "Gmaj", "D/F#", "Em7", "Gmaj", "A7", "D", "F#m", "Bm", "G", "Em7", "A7", "Dadd9", "Gmaj"]
    # melody per bar: (beat, note, length-ish velocity)
    mel = [[(0, "F#5", 1), (1.5, "E5", .7), (2, "D5", .9), (3, "A5", .8)], [(0, "C#5", .9), (2, "E5", .8), (3.5, "D5", .5)],
           [(0, "D5", 1), (1.5, "F#5", .7), (2, "B5", .9)], [(0, "A5", .9), (1, "F#5", .7), (2.5, "D5", .7)],
           [(0, "A5", 1), (1.5, "B5", .7), (2, "A5", .8), (3, "F#5", .8)], [(0, "G5", .9), (1.5, "F#5", .6), (2, "E5", .8)],
           [(0, "D5", .8), (1, "E5", .7), (2, "F#5", .8), (3, "B5", .8)], [(0, "A5", .9), (2, "G5", .6), (3, "E5", .6)],
           [(0, "F#5", 1), (1.5, "A5", .8), (2, "D6", .9), (3.5, "C#6", .5)], [(0, "C#6", .9), (1.5, "A5", .7), (2.5, "F#5", .7)],
           [(0, "B5", .9), (1, "D6", .8), (2, "F#5", .8), (3, "E5", .6)], [(0, "D5", .9), (1.5, "B5", .8), (3, "A5", .6)],
           [(0, "G5", .9), (1, "A5", .7), (2, "B5", .8), (3, "G5", .6)], [(0, "E5", .9), (1.5, "F#5", .6), (2, "G5", .8), (3, "C#5", .6)],
           [(0, "D5", 1), (2, "F#5", .5), (2.5, "A5", .5), (3, "D6", .6)], []]
    pat = [0, 1, 2, 3, 2, 1, 2, 3]
    sw = lambda i: (i // 2) * b + (i % 2) * b * .54   # a hair of swing
    hum = lambda k=300: r.normal(0, k)
    for i, c in enumerate(prog):
        ms = chord(c); at = i * bar; arp = [m + 12 for m in ms]; arp = (arp + [arp[0] + 12, arp[1] + 12])[:4]
        tr.add(pad(ms, 4.6 * s, 1.1, 1.6, 750, r), at - .3 * b, .20)
        for k in range(8):
            tr.add(kalimba(arp[pat[k]], (.62 if k % 4 else .85) * r.uniform(.85, 1.1), r), at + sw(k) + abs(hum()), .30, -.35 + .2 * (k % 4))
        for bt, vel, ln in ((0, .9, 1.7), (2.5, .55, .9)):
            m = ms[0] - (12 if ms[0] > 45 else 0); d = ln * s
            tr.add((sine(midi(m), d) + .3 * tri(midi(m) * 2, d) * dec(d, .5)) * adsr(d, .012, .8, .5, .25), at + bt * b, .34 * vel)
        for bt, nt, vel in mel[i]:
            tr.add(musicbox(note(nt) + (12 if i >= 8 and i % 4 == 3 else 0), vel * .9), at + bt * b + hum(), .24, .3)
            if i >= 8: tr.add(kalimba(note(nt) - 12, vel, r), at + bt * b + hum(), .17, .1)
        if i >= 4:
            for k in range(8): tr.add(shaker(r, .08, .5 if k % 2 else .28), at + sw(k), .10, .5)
            tr.add(wood(r, 520, .09, .6), at + 1 * b, .07, -.5); tr.add(wood(r, 430, .09, .6), at + 3 * b, .08, -.5)
        if i % 4 == 3:
            for k, m in enumerate((86, 90, 93, 98)): tr.add(musicbox(m, .5), at + (2.5 + k * .25) * b, .08, .6)
    tr.room(1.5, .30, 3600, r)
    yield "music/music_calm", tr.out(-21, 1.05)


PROG8 = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A7"]
@L
def music_tense():
    b = siren.BEAT; bar = 4 * b; s = b / SR
    r = rng_for("tense1"); tr = Track(siren.LEN)
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar; root = ms[0] - 12
        if root > 40: root -= 12
        for bt, off, ln, g in ((0, 0, .45, 1), (.75, 0, .2, .7), (1.5, 12, .2, .6), (2, 0, .4, .9), (2.75, 7, .2, .6), (3.25, 0, .2, .7), (3.5, {"D": 10, "B": 9, "G": 10, "A": 13}[c[0]], .3, .6)):
            tr.add(bass(root + off, g, ln * s * 1.3, 4), at + bt * b, .42)
        for bt, g in ((0, 1), (1.75, .5), (2.5, .75)): tr.add(taiko(r, 55, .8, g, .5), at + bt * b, .55)
        for bt in (1, 3): tr.add(lp(snare(r, .2, .8), 3800), at + bt * b, .26, .1)
        for k in range(8): tr.add(wood(r, 900 if k % 2 else 1150, .05, .5), at + k * .5 * b, .07 if k % 2 else .11, -.4 if k % 2 else .4)
        tr.add(pad([m + 12 for m in ms[:3]], 4.4 * s, .9, 1.0, 600, r), at - .1 * b, .20)
        for k, (bt, j_) in enumerate(((.5, 0), (1.25, 1), (2.25, 2), (3.0, 1))): tr.add(pluck(ms[j_] + 12, .7, .5, .6, .97, 1800, r), at + bt * b, .16, .5 - .3 * k)
    for k, f in enumerate((130, 110, 92, 78)): tr.add(tom(r, f, .35, .9), 7 * bar + (3 + k * .25) * b, .4, .5 - .3 * k)
    tr.room(.8, .22, 2600, r)
    yield "music/music_tense_1", tr.out(-20.5, 1.3)

    r = rng_for("tense2"); tr = Track(siren.LEN)
    mel = [("D5", "F5", "E5", "D5"), ("A4", "D5", "F5", "E5"), ("D5", "Bb4", "F5", "D5"), ("Bb4", "D5", "F5", "G5"), ("G5", "F5", "D5", "Bb4"), ("G4", "Bb4", "D5", "G5"), ("A5", "G5", "E5", "C#5"), ("E5", "C#5", "A4", "C#5")]
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar
        for k in range(16):
            tr.add(hp(white(r, N(.045)), 5200, 1) * dec(.045, .035), at + k * .25 * b, (.16, .06, .10, .07)[k % 4], .35 if k % 2 else -.2)
            if k % 4 != 0: tr.add(bass(ms[0] - (0 if ms[0] < 48 else 12), .8, .13, 7), at + k * .25 * b, .22)
        for k in range(8):
            tr.add(strings(ms[k % 3] + 12, .24, .9 if k % 2 == 0 else .7, .01, .06, 2000, r), at + k * .5 * b, .20, -.5 if k % 2 else -.2)
        for k, nt in enumerate(mel[i]): tr.add(toypiano(note(nt), .8), at + k * b + (.5 * b if k == 3 else 0), .13, .45)
        for bt, g in ((0, 1), (.5, .5), (1.5, .7), (2, .9), (2.75, .6), (3.5, .7)): tr.add(tom(r, 73.4 if bt % 1 == 0 else 110, .3, g), at + bt * b, .32, .2)
        if i % 2 == 1:
            for k in range(8): tr.add(lp(snare(r, .1, .3 + .6 * k / 8), 4500), at + (3 + k * .125) * b, .16)
            tr.add(brass(ms[0], .5 * s, 1, cut=1500), at + 3.5 * b, .22)
        if i % 2 == 0:
            for m in ms[:3]: tr.add(brass(m, 1.1 * s, .9, cut=1300, bend=-1), at, .16, .2)
    tr.room(.7, .2, 3000, r)
    yield "music/music_tense_2", tr.out(-21.5, 1.3)


@L
def music_boss():
    b = 22050; bar = 4 * b; s = .5; r = rng_for("boss"); tr = Track(16 * bar)
    prog = ["Dm", "Dm", "Bb", "A", "Dm", "Dm", "Eb", "A", "Gm", "Dm", "Bb", "A", "Dm", "Bb", "Eb", "A7"]
    for i, c in enumerate(prog):
        ms = chord(c); at = i * bar; low = ms[0] - 12; low -= 12 if low > 39 else 0; hot = i >= 8
        for bt, g in ((0, 1.2), (.75, .6), (1.5, .8), (2, 1), (2.75, .6), (3, .8), (3.5, .8)): tr.add(taiko(r, 55 if g >= 1 else 73.4, .8, g, .6), at + bt * b, .5, r.uniform(-.2, .2))
        for bt in (1, 3): tr.add(lp(snare(r, .24, 1), 4200), at + bt * b, .32)
        for k in range(8): tr.add(bass(low + (12 if k % 4 == 3 else 0), 1 if k % 2 == 0 else .75, .22, 6), at + k * .5 * b, .40)
        for k in range(16 if hot else 8):
            st = .25 if hot else .5; q = [0, 1, 2, 1, 0, 2, 1, 2][k % 8]
            tr.add(strings(ms[q] + 12, st * s * 1.1, .95 if k % 4 == 0 else .7, .008, .05, 2300, r), at + k * st * b, .19, -.45)
        if i % 2 == 0 or hot:
            for m in ms[:3]: tr.add(brass(m, .55 * s * 2, 1, cut=1700, bend=-1.5), at, .19, .3)
            tr.add(brass(ms[0] - 12, 1.5 * s * 2, 1, cut=900), at, .3)
        for bt, ln in ((2.5, .3), (3.25, .5)) if i % 4 == 3 else ():
            for m in ms[:3]: tr.add(brass(m + 12, ln, .9, cut=1900), at + bt * b, .15, .3)
        if i % 4 == 0: tr.add(choir([ms[0] + 12, ms[1] + 12, ms[2] + 12], 8 * s * (1.0 if not hot else .98), [(0, "o"), (2, "a"), (4 * s * 2, "u")] if not hot else [(0, "a"), (3.5, "o")], .3, .6, r), at, .55 if hot else .42)
        if i % 4 == 2: tr.add(choir([ms[0] + 12, ms[2] + 12], 8 * s, [(0, "a"), (4, "o")], .3, .6, r), at, .5 if hot else .38)
        lead = [["D5", "F5", "A5", "G5"], ["F5", "E5", "D5", "A4"], ["Bb4", "D5", "F5", "D5"], ["E5", "C#5", "A4", "C#5"]][i % 4]
        if c == "Eb": lead = ["Bb4", "Eb5", "G5", "Eb5"]
        for k, nt in enumerate(lead): tr.add(toypiano(note(nt) + (12 if hot else 0), .9), at + k * b, .15, .5); tr.add(musicbox(note(nt) + 12, .6), at + k * b, .06, .6)
        if i % 4 == 3:
            for k in range(8): tr.add(tom(r, 150 - k * 11, .3, .6 + .05 * k), at + (2 + k * .25) * b, .36, .6 - .15 * k)
    tr.room(1.1, .24, 2800, r)
    yield "music/music_boss", tr.out(-18.5, 1.45)


# ---------------------------------------------------------------- ambience
def _wind(r, n, lo, hi, slope, a, b, amt):
    """Decorrelated stereo gusts that drift from side to side."""
    g = lfo(r, n, a, b, amt); p = lfo(r, n, 1, 3, 1.0) * 1.2 - .6
    l, q = noise(r, n, slope, lo, hi), noise(r, n, slope, lo, hi); m = noise(r, n, slope, lo, hi)
    ang = (p + 1) * np.pi / 4
    return np.stack([(.7 * m + .5 * l) * np.cos(ang), (.7 * m + .5 * q) * np.sin(ang)], 1) * g[:, None] * 1.4

def _birds(r, tr, n, count):
    sp = [lambda: [(r.uniform(3000, 3400), r.uniform(2500, 2800), .09)] * r.integers(2, 5),            # chiffchaff: two-note
          lambda: [(2300, 2700, .12), (2700, 2150, .18)],                                                  # chickadee
          lambda: [(r.uniform(3300, 4300), r.uniform(3000, 4600), .045) for _ in range(r.integers(6, 12))],   # wren trill
          lambda: [(r.uniform(1700, 2100), r.uniform(1900, 2500), .14) for _ in range(r.integers(2, 4))],     # blackbird
          lambda: [(640, 610, .2), (520, 500, .32)]]                                                         # cuckoo, far away
    for i in range(count):
        k = r.choice(5, p=[.25, .2, .25, .2, .1]); at = n * (i + r.uniform(0, .8)) / count; p = r.uniform(-.9, .9); g = r.uniform(.25, 1) * (.8 if k != 4 else .5); t = 0
        for f0, f1, d in sp[k]():
            x = sine(xcurve(d, [(0, f0), (d * .4, max(f0, f1) * 1.05), (d, f1)])) * np.sin(np.pi * T(d) / d) ** 1.2
            tr.add(x, at + t * SR, g, p); t += d + r.uniform(.03, .09)

@L
def ambience():
    r = rng_for("relax"); n = N(22); tr = Track(n)
    _birds(r, tr, n, 21)
    for k in range(7):   # wind chimes on somebody's porch
        tr.add(musicbox(r.choice([81, 86, 88, 90, 93]), .6), n * (k + r.uniform()) / 7, .10, -.5)
    tr.room(1.8, .5, 3200, r); birds = norm(tr.a)
    x = .55 * _wind(r, n, 120, 1100, -4, 1, 6, .7) + .10 * _wind(r, n, 1500, 5000, -3, 2, 9, .85) + .42 * birds
    yield "ambience/relax", master(x, -27, 0, -3)

    r = rng_for("storm"); n = N(15); x = 1.0 * _wind(r, n, 70, 700, -4, 2, 9, .6) + .35 * _wind(r, n, 500, 2600, -3, 3, 14, .8)
    m = noise(r, n, -2)     # wind whistling through the fence, tuned to the siren's D and A
    for f, q in ((146.8, 25), (220, 30), (293.7, 35), (440, 40)):
        w = loopf(lambda y: reson(y, f, q), m); x += pan(norm(w) * lfo(r, n, 1, 6, 1.0) ** 2, r.uniform(-.6, .6)) * .28
    x += .12 * loopf(lambda y: lp(y, 400), np.stack([sum(saw(np.full(n, round(f * 15 + q) / 15)) for f in (73.4, 110)) for q in (0, 1)], 1))
    yield "ambience/storm", master(sat(norm(x), 1.2), -25, 0, -3)

    r = rng_for("crimson"); n = N(18); x = 1.2 * _wind(r, n, 45, 420, -5, 2, 8, .5) + .3 * _wind(r, n, 400, 1900, -3, 3, 16, .85)
    tr = Track(n)
    for k in range(3):      # thunder over the ridge
        d = r.uniform(3, 4.5); e = np.abs(lp(r.normal(0, 1, N(d)), 5, 1)); e = e / e.max() * curve(d, [(0, 0), (.15, 1), (1, .6), (d, 0)])
        tr.add(3 * lp(noise(r, N(d), -4, 25, 700), 380, 1) * e, n * (k + r.uniform(0, .6)) / 3, r.uniform(.5, 1), r.uniform(-.7, .7))
    for k in range(9):     # a slow heartbeat under the ground
        for o, g in ((0, 1), (.28, .6)): tr.add(sine(fall(.6, 80, 38, .03)) * dec(.6, .4, .01), (k * 2 + o) * SR, .4 * g)
    tr.room(1.6, .35, 700, r)
    dr = np.stack([sum(saw(np.full(n, round(f * 18 + q) / 18)) for f in (36.7, 55, 58.3)) for q in (0, 2)], 1)
    x += tr.a + .16 * loopf(lambda y: lp(y, 260), dr)
    yield "ambience/crimson", master(sat(norm(x), 1.4), -23, 0, -3)
