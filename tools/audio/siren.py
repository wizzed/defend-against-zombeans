"""The Master Siren: five horn stems that are one song.

90 BPM, D minor, 8 bars (940,800 samples). Same length, same grid, so any mix stays in time.
Each stem owns a register and a place in the bar, and leaves silence for the others:
  beat      1    .    2    .    3    .    4    .
  T1 crank  swell-----          swell-----           147-220 Hz
  T2 wail   rise------peak------fall-----            220-466 Hz
  T3 fog                        BOOOO-ohhh-----      58-110 Hz + reed harmonics
  T4 klax             HONK honk           HONK       290-700 Hz, damped
  T5 doom   LUB  dub                 DUB             29-37 Hz + warm harmonics
Chords: Dm Dm Bb Bb Gm Gm A A  (i VI iv V)
"""
from dsp import *
from inst import *

BEAT = 29400; BARS = 8; LEN = BEAT * 4 * BARS
B = BEAT / SR
REG = {}


def crank():
    r = rng_for("crank"); tr = Track(LEN)
    notes = ["D3", "A3", "D3", "F3", "Bb2", "F3", "Bb2", "D3", "G3", "D3", "G3", "Bb3", "A3", "E3", "A3", "C#3"]
    for i, s in enumerate(notes):
        d = 1.8 * B; f0 = midi(note(s))
        f = f0 * xcurve(d, [(0, .88), (.3 * d, 1), (.65 * d, 1.004), (d, .9)])   # the arm speeds up, then coasts
        e = np.sin(np.pi * (T(d) / d) ** .75) ** 1.4
        x = .55 * tri(f) + .35 * lp(saw(f), 700) + .35 * sine(f * .5) + .12 * sine(f * 3)
        x *= e * (1 - .22 * (.5 + .5 * sine(f / 24)))      # the rotor beating against its housing
        x += .10 * noise(r, len(x), -2, 200, 1600) * e
        tr.add(sat(x, 1.5), i * 2 * BEAT, .8 if i % 2 else 1.0)
        for k in range(4): tr.add(tin(r, 1050 + 60 * (k % 2), .05, .4), (i * 2 + k * .5) * BEAT, .06)   # ratchet
    return tr.room(.9, .28, 1800, r)

def wail():
    r = rng_for("wail"); tr = Track(LEN)
    for bar, s in enumerate(["D4", "F4", "F4", "D4", "G4", "Bb4", "A4", "E4"]):
        d = 3.7 * B; f0 = midi(note(s))
        f = f0 * xcurve(d, [(0, .5), (.42 * d, .985), (.52 * d, 1), (.62 * d, .985), (d, .56)])
        e = curve(d, [(0, 0), (.18 * d, .45), (.45 * d, 1), (.62 * d, .9), (d, 0)]) ** 1.2
        x = saw(f) * .5 + saw(f * 1.1892, ph=.4) * .3 + .5 * sine(f)           # two rotors a minor third apart
        x = lp(sweep_filter(x, 350 + 1100 * e, .8), 1700, 1) * e
        tr.add(sat(x * (1 - .12 * (.5 + .5 * sine(6.2, d)[: len(x)])), 1.5), bar * 4 * BEAT, 1)
    return tr.room(1.6, .34, 1700, r)

def foghorn():
    r = rng_for("foghorn"); tr = Track(LEN)
    for bar, (a, b) in enumerate([("D2", "A1"), ("D2", "C2"), ("Bb1", "F1"), ("Bb1", "A1"), ("G1", "D2"), ("G1", "Bb1"), ("A1", "E2"), ("A1", "C#2")]):
        d = 2.1 * B; fa, fb = midi(note(a)), midi(note(b)); c = 1.25 * B
        f = np.exp(np.interp(T(d), [0, .05, c, c + .09, d], np.log([fa * .93, fa, fa, fb, fb * .97])))
        e = curve(d, [(0, 0), (.07, 1), (c - .03, .9), (c + .04, .55), (c + .12, .75), (d - .25, .6), (d, 0)])
        x = pulse(f, width=.22) + .6 * saw(f * 1.003)
        x = .8 * lp(x, 420, 1) + 1.1 * reson(x, 235, 3) + .7 * reson(x, 520, 4) + .6 * sine(f)
        x *= 1 - .3 * (.5 + .5 * sine(f * .25))                                   # reed flutter
        tr.add(sat(lp(x, 1100) * e, 1.9), (bar * 4 + 2) * BEAT, 1)
    y = tr.room(1.8, .42, 1100, r)
    n = int(1.5 * BEAT); y.a += .2 * loopf(lambda q: lp(q, 600, 1), np.roll(y.a, n, 0))   # the valley answers
    return y

def klaxon():
    r = rng_for("klaxon"); tr = Track(LEN)
    dy = [("A3", "D4"), ("A3", "F4"), ("Bb3", "D4"), ("Bb3", "F4"), ("Bb3", "D4"), ("Bb3", "G4"), ("A3", "C#4"), ("A3", "E4")]
    for bar, pair in enumerate(dy):
        for at, ln, g in ((1, .42, 1), (1.5, .3, .6), (3, .55, .9)):
            d = ln * B * 1.5; x = np.zeros(N(d))
            for s in pair:
                f = midi(note(s)) * xcurve(d, [(0, .9), (.04, 1), (d * .8, 1), (d, .93)])
                x += pulse(f, width=.16) * .7 + saw(f * 1.006) * .25
            x = .7 * lp(x, 1500) + .8 * reson(x, 640, 2.5) + .4 * reson(x, 1180, 4)  # steel horn throat
            x = sat(x * adsr(d, .008, .12, .75, .06), 2.0)
            tr.add(lp(x, 2300), (bar * 4 + at) * BEAT, g * .8)
            tr.add(tin(r, 410, .16, .5), (bar * 4 + at) * BEAT, .35 * g)
    return tr.room(.7, .3, 1700, r)

def doom():
    r = rng_for("doom"); tr = Track(LEN)
    for bar, s in enumerate(["D1", "D1", "Bb0", "Bb0", "G1", "G1", "A0", "A0"]):
        f0 = midi(note(s))
        for at, g, q in ((0, 1, .95), (.75, .6, .55), (2.5, .8, .8)):
            d = 1.15; f = fall(d, f0 * 2.2, f0, .016); e = dec(d, q, .006)
            x = sine(f) + .45 * sine(2 * f) * dec(d, q * .8) + .22 * sine(3 * f) * dec(d, q * .6)   # harmonics carry it on small speakers
            x = sat(x * e, 2.6) + .5 * lp(white(r, N(d)), 320) * dec(d, .12, .003)
            tr.add(x, (bar * 4 + at) * BEAT, g)
    return tr.room(.9, .25, 500, r)

def build():
    # Mono: the tower is a point in the world. All stems hit the same loudness, so the mix share is honest.
    for i, fn in enumerate((crank, wail, foghorn, klaxon, doom)):
        x = fn().a.sum(1); x = loopf(lambda y: hp(y, 26, 1), x)
        yield "siren/siren_t%d" % (i + 1), master(sat(norm(x) * .9, 1.2), [-18, -18.5, -18, -19, -17.5][i], 0, -1.5)

REG["siren_stems"] = build
