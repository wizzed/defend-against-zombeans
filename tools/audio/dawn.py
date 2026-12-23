"""The Dawn Engine's voice:  python tools/audio/dawn.py
sfx/dawn_horn    the village answers the Siren: a rising D major call on every horn it owns
sfx/dawn_beam    six seconds of daylight, charge-up included
music/music_dawn same grid and chords as the siren stems (90 BPM, D minor), but it marches
"""
from dsp import *
from inst import *
import siren, sfx
from music import chord, PROG8


def horn():
    r = rng_for("dawn_horn"); d = 7.5; x = np.zeros(N(d))
    for at, ln, ms in ((0, .55, (50, 57)), (.6, .55, (54, 62)), (1.2, .55, (57, 66)), (1.8, 3.9, (50, 57, 62, 66, 69, 74))):
        for m in ms: x += mix(d, (brass(m, ln, 1, .05, .25, 1500 + 500 * (at > 1), -2), at, .42), (brass(m - 12, ln, .9, .06, .3, 900, -1), at, .3))
        x += mix(d, (taiko(r, 50, 1.1, 1.2), at, .9))
    c = choir([62, 66, 69, 74], 3.9, [(0, "o"), (.8, "a"), (3.5, "o")], .3, .9, r).sum(1)
    x += mix(d, (c, 1.8, .7), (sub(36, 2.5, 2.2), 1.8, .8))
    for i, m in enumerate((74, 78, 81, 86, 90, 93, 98)): x += mix(d, (musicbox(m, .9, 2), 2.0 + i * .09, .25))
    return room(sat(norm(x), 1.5), 1.6, .35, 3600, r)


def beam():
    r = rng_for("dawn_beam"); d = 7.0; t = T(d)
    e = curve(d, [(0, 0), (.8, .12), (.92, 1), (5.9, .85), (d, 0)])
    x =  sum(saw(np.full(N(d), midi(m) * (1 + q))) for m in (38, 45, 50, 54, 57) for q in (-.004, .005)) * .14
    x = sweep_filter(x, xcurve(d, [(0, 300), (.9, 3600), (1.6, 1900), (5.8, 2300), (d, 250)]), 1.0)
    x += .7 * sine(np.full(N(d), 36.7)) + .6 * noise(r, N(d), -3, 60, 2600) * (1 + .35 * np.sin(TAU * 7 * t))
    x += .5 * choir([62, 66, 69], d, [(0, "u"), (1, "a"), (6, "o")], .9, .8, r).sum(1)
    rise = curve(d, [(0, 0), (.85, 1), (.93, 0)]) * sine(xcurve(d, [(0, 147), (.9, 1175), (d, 1175)]))
    return room(sat(mix(d, (x * e, 0, .8), (rise, 0, .35), (sfx.boom(r, 1.7, 200, 36, .9, 7000, 140, .11, .85, 3, .3, .8, .3), .88, .9)), 1.8), 1.2, .3, 3200, r)


def song():
    b = siren.BEAT; bar = 4 * b; s = b / SR; r = rng_for("dawn"); tr = Track(siren.LEN)
    mel = [("D5", "F5", "A5", "D6"), ("C6", "A5", "F5", "A5"), ("Bb5", "D6", "F6", "D6"), ("C6", "Bb5", "A5", "F5"), ("G5", "Bb5", "D6", "G6"), ("F6", "D6", "Bb5", "D6"), ("E6", "C#6", "A5", "C#6"), ("E6", "G6", "E6", "C#6")]
    for i, c in enumerate(PROG8):
        ms = chord(c); at = i * bar; low = ms[0] - 12; low -= 12 if low > 40 else 0
        for bt, g in ((0, 1.2), (.75, .6), (1, .8), (1.5, .8), (2, 1.1), (2.75, .6), (3, .9), (3.5, .8)): tr.add(taiko(r, 55 if g >= 1 else 73.4, .7, g, .6), at + bt * b, .5, r.uniform(-.25, .25))
        for k in range(8): tr.add(lp(snare(r, .18, .95 if k % 2 else .35), 4600), at + k * .5 * b, .28)
        for k in range(16): tr.add(bass(low + (12 if k % 4 == 2 else 0), 1 if k % 4 == 0 else .7, .15, 6), at + k * .25 * b, .32)
        for k in range(16): tr.add(strings(ms[(0, 1, 2, 1)[k % 4]] + 12, .16, .95 if k % 4 == 0 else .65, .008, .05, 2500, r), at + k * .25 * b, .17, -.45)
        for bt, ln in ((0, 1.4), (1.5, .4), (2, 1.8)):
            for m in ms[:3]: tr.add(brass(m, ln * s, 1, cut=1800, bend=-1), at + bt * b, .17, .3)
        for k, nt in enumerate(mel[i]):
            m = note(nt); tr.add(brass(m - 12, .95 * s, 1, cut=2300, bend=-.7), at + k * b, .34, .1); tr.add(musicbox(m, .8), at + k * b, .10, .5); tr.add(toypiano(m, .8), at + k * b, .10, -.4)
        if i % 2 == 0: tr.add(choir([ms[0] + 12, ms[1] + 12, ms[2] + 12], 7.8 * s, [(0, "a"), (2.5, "o"), (5, "a")], .2, .6, r), at, .5)
    for k in range(8): tr.add(tom(r, 160 - k * 11, .3, .7 + .05 * k), 7 * bar + (2 + k * .25) * b, .36, .6 - .15 * k)
    tr.room(1.1, .24, 3200, r)
    return tr.out(-19, 1.4)


def shot(x, lufs): return limit(finish(master(finish(x), lufs, .1, -1.0), -52, .03), -1.0)

def sounds():
    yield "sfx/dawn_horn", shot(tame(shot(horn(), -12), -18), -12)
    yield "sfx/dawn_beam", shot(tame(shot(beam(), -12.5), -18), -12.5)
    yield "music/music_dawn", song()
REG = {"dawn_sounds": sounds}   # build.py picks this up

if __name__ == "__main__":
    for path, x in sounds(): save(path, x)
    print("dawn sounds done")
