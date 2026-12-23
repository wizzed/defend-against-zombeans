"""Music for the five acts. Every layer sits on the siren's grid and chords (90 BPM, D minor, 8 bars), so the game can
stack and swap them on any downbeat. Levels per act live in AudioManager.ACTS.
music_thin   act 1, thin and nervous: a held breath, a clock, a music box that is slightly out of tune
music_drive  act 3, the base as a machine: four to the floor, anvils, sixteenths that never stop
music_hero   act 4, second verse of the anthem in dawn.py: long notes, everybody singing
"""
from dsp import *
from inst import *
import siren
from music import chord, PROG8

REG = {}
def L(fn): REG[fn.__name__] = fn; return fn
def _low(ms, top=40): m = ms[0] - 12; return m - 12 if m > top else m


@L
def music_thin():
    b = siren.BEAT; bar = 4 * b; s = b / SR; r = rng_for("thin"); tr = Track(siren.LEN)
    high = ["A5", "A5", "Bb5", "A5", "G5", "Bb5", "A5", "G#5"]
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar; d = 4.2 * s
        for m, g in ((note(high[i]), 1), (note(high[i]) - 12, .6)):   # tremolo, breathing in and out
            x = strings(m, d, .5, .9, .9, 2400, r) * (1 - .45 * (.5 + .5 * sine(np.full(N(d), 12.)))) * (.55 + .45 * np.sin(np.pi * T(d) / d))
            tr.add(x, at, .20 * g, .35 if g == 1 else -.3)
        for k in range(8):
            if (i * 8 + k) % 7 != 5: tr.add(lp(tick(r, 1250 if k % 2 else 950, .5 if k % 2 else .8), 2200), at + k * .5 * b, .10, .5)
        for bt, m, g in ((0, _low(ms), 1), (2.5, _low(ms) + 7, .5)) if i % 2 == 0 else ((0, _low(ms), .9), (3.5, _low(ms) + 1, .55)):
            tr.add(pluck(m + 12, g, .9, .7, .985, 900, r), at + bt * b, .55)
        for o, g in ((0, .7), (.3, .4)): tr.add(lp(taiko(r, 48, .5, g, .1), 300), at + o * b, .4)
        if i % 2 == 1:
            for k, nt in enumerate((("D6", "F6", "E6"), ("D6", "Bb5", "C#6"), ("G5", "Bb5", "A5"), ("E6", "C#6", "Bb5"))[i // 2]): tr.add(musicbox(note(nt) - .18, .7), at + (1 + k * .75) * b, .16, -.5)
    tr.room(1.7, .34, 3000, r)
    yield "music/music_thin", tr.out(-24.5, 1.1)


@L
def music_drive():
    b = siren.BEAT; bar = 4 * b; s = b / SR; r = rng_for("drive"); tr = Track(siren.LEN)
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar; low = _low(ms)
        for bt in range(4): tr.add(taiko(r, 52, .5, 1.1, .8), at + bt * b, .55)
        for bt in (1, 3): tr.add(tin(r, 540, .22, .5), at + bt * b, .30, .3); tr.add(lp(snare(r, .2, .9), 3600), at + bt * b, .28)
        for bt in (.75, 2.75, 3.5): tr.add(tin(r, 820, .1, .4), at + bt * b, .14, -.4)
        for k in range(16):
            tr.add(bass(low + (12 if k % 8 in (3, 6) else 0), 1 if k % 4 == 0 else .72, .14, 6), at + k * .25 * b, .40)
            tr.add(strings(ms[(0, 1, 2, 1, 0, 2, 1, 2)[k % 8] % len(ms)] + 12, .15, .9 if k % 4 == 0 else .6, .006, .05, 2100, r), at + k * .25 * b, .17, -.5 if k % 2 else .5)
        if i % 2 == 1:
            for bt in (2.5, 3, 3.5):
                for m in ms[:3]: tr.add(brass(m, .28 * s, .9, cut=1500), at + bt * b, .15, .2)
        up = [m + 12 for m in ms[:3]] + [ms[0] + 24]
        for k in range(4): tr.add(pluck(up[k] if i % 4 != 3 else up[3 - k], .8, .4, .5, .975, 2600, r), at + (k * .75 + .25) * b, .17, .5)
    for k in range(8): tr.add(tom(r, 82 + k * 9, .3, .5 + .06 * k), 7 * bar + (2 + k * .25) * b, .4, -.6 + .15 * k)
    tr.room(.8, .2, 2700, r)
    yield "music/music_drive", tr.out(-20.5, 1.4)


@L
def music_hero():
    b = siren.BEAT; bar = 4 * b; s = b / SR; r = rng_for("hero"); tr = Track(siren.LEN)
    mel = [[("A4", 0, 2), ("D5", 2, 1), ("E5", 3, 1)], [("F5", 0, 3), ("E5", 3, .5), ("F5", 3.5, .5)], [("D5", 0, 2), ("F5", 2, 1), ("G5", 3, 1)], [("F5", 0, 2), ("Bb5", 2, 2)],
           [("Bb5", 0, 1.5), ("A5", 1.5, .5), ("G5", 2, 2)], [("D5", 0, 1), ("G5", 1, 1), ("Bb5", 2, 2)], [("A5", 0, 3), ("G5", 3, .5), ("F5", 3.5, .5)], [("E5", 0, 1), ("A5", 1, 1), ("C#6", 2, 2)]]
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar; low = _low(ms)
        for bt, g in ((0, 1.2), (1.5, .7), (2, 1.1), (3, .8), (3.5, .7)): tr.add(taiko(r, 52 if g > 1 else 70, .8, g, .5), at + bt * b, .5, r.uniform(-.2, .2))
        for bt, g in ((0, .5), (.5, .3), (.75, .4), (1, 1), (1.5, .4), (1.75, .5), (2, .5), (2.5, .35), (2.75, .5), (3, 1), (3.25, .5), (3.5, .7), (3.75, .8)): tr.add(lp(snare(r, .15, g), 4200), at + bt * b, .26, .1)
        for k in range(8): tr.add(bass(low + (7 if k % 4 == 3 else 12 if k % 4 == 2 else 0), .95 if k % 2 == 0 else .7, .3, 4), at + k * .5 * b, .34)
        for k in range(8): tr.add(strings(([ms[0], ms[1], ms[2], ms[0] + 12] * 2)[k] + 12, .3, .8, .01, .1, 2300, r), at + k * .5 * b, .16, .5)
        for m in ms[:3]: tr.add(brass(m, 3.7 * s, .8, .06, .3, 1300, -.5), at, .13, -.35)
        for nt, bt, ln in mel[i]:
            m = note(nt)
            for o, g in ((0, .34), (-12, .26)): tr.add(brass(m + o, ln * s * .96, 1, .03, .12, 2300, -.8), at + bt * b, g, .1)
            tr.add(choir([m], ln * s + .15, [(0, "a"), (ln * s, "o")], .08, .2, r), at + bt * b, .32)
            tr.add(musicbox(m + 12, .7), at + bt * b, .10, .5)
        if i % 4 == 0: tr.add(noise(r, N(1.6), -.5, 1500, 7000) * dec(1.6, 1.5, .004), at, .10)   # crash cymbal, kept soft
    tr.room(1.3, .26, 3100, r)
    yield "music/music_hero", tr.out(-19, 1.4)
