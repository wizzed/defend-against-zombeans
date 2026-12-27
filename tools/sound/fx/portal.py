"""A soft magic portal for Defend against Zombeans, played by the band of Survive: kalimba, marimba, celesta, glass and a small humming bean.
Everything is C major with an added D and A, nothing plays below G4 (392 Hz) except one marimba C4. Made by the Survive Against Zombeans session, because the
old growl sounded like an engine being started (owner, December 2026). Run: python tools/sound/fx/portal.py, then copy build/sound/portal/*.wav to assets/audio/sfx."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, ".."))
PORTAL = os.path.join(HERE, "..", "..", "..", "build", "sound", "portal"); os.makedirs(PORTAL, exist_ok=True)
import numpy as np
from dsp import *
from scipy.io import wavfile
from scipy.signal import hilbert
from instruments.struck import kalimba, marimba, celesta
C4, G4, A4, C5, D5, E5, G5, A5, C6, D6, E6, G6 = 60, 67, 69, 72, 74, 76, 79, 81, 84, 86, 88, 91
def n(ins, m, v, g, d=1.2, k="?"): return mono(ins(m, d, v, g, k))
def glass(notes, env, g):
    """Wet fingers on glasses: nearly pure tones that swell in and out very slowly, never in step."""
    t = np.arange(len(env)) / R; y = np.zeros(len(env))
    for i, m in enumerate(notes): f = float(hz(m)); y += (np.sin(2 * np.pi * f * t + g.uniform(0, 6.28)) + .10 * np.sin(2 * np.pi * 2 * f * t + g.uniform(0, 6.28))) * .8 ** i
    return y * env
def hum(pts, d, v=1.0):
    """The bean behind the door: a small round 'oo'. pts: (seconds, midi)."""
    f = hz(curve(pts, d)); ph = 2 * np.pi * np.cumsum(f) / R; y = np.sin(ph) + .22 * np.sin(2 * ph) + .07 * np.sin(3 * ph); e = np.interp(T(d), [0, d * .22, d * .6, d], [0, 1, .85, 0]) ** 1.5
    return y * e * v
def sparkle(d, a, b, g):   # air that opens or closes, no hiss at the start
    x = svf(white(d, g), curve([(0, a), (d, b)], d), 1.2, "band"); return x * np.sin(np.pi * np.linspace(0, 1, len(x))) ** 2
def out(name, x, lufs, mix=.22, d=None, room_="hall"):
    x = mono(inroom(x, room_, mix)); x = hp(hp(x, 170, 4), 150, 2); x = pad(x, int(d * R)); x = fade(x, .004, min(.5, d * .3)); return write(name, x, lufs)
def write(name, x, lufs):
    x = x - x.mean(); x = x * amp(lufs - loud(x)); x = limit(x, -3.0) if dbfs(x) > -3 else x; wavfile.write(os.path.join(PORTAL, name + ".wav"), R, (np.clip(x, -1, 1) * 32767).astype(np.int16)); return x

def opening(g):
    run = [(0.00, G4, .30), (.17, C5, .34), (.33, D5, .38), (.50, E5, .42), (.70, G5, .46)]
    parts = [(at, n(kalimba, m, v, g)) for at, m, v in run] + [(.02, n(marimba, C4, .30, g), .5), (.72, n(marimba, C5, .3, g), .6), (.95, n(celesta, C6, .26, g), .5), (1.18, n(celesta, E6, .20, g), .4)]
    d = 2.6; e = np.interp(T(d), [0, .9, 1.3, 2.6], [0, 1, .9, 0]) ** 1.6
    return out("dread_open", layer(*parts, (.1, glass([C5, G5, D6], e, g), .035), (.2, sparkle(1.5, 1800, 6000, g), .05)), -21, .3, 2.8)
def closing(g):
    run = [(0.00, G5, .36), (.13, E5, .34), (.27, D5, .32), (.43, C5, .34)]
    return out("dread_close", layer(*[(at, n(kalimba, m, v, g)) for at, m, v in run], (.45, n(marimba, C5, .3, g), .7), (.5, hum([(0, C5), (.5, G4)], .55), .05), (0, sparkle(.8, 5000, 1500, g), .04)), -22, .2, 1.45)
CALLS = [([(0, G4), (.16, C5), (.55, E5)], [C5, E5, G5]), ([(0, C5), (.2, A4), (.55, D5)], [A5, D5, A5]), ([(0, A4), (.25, C5), (.55, C5)], [E5, G5, C6]), ([(0, E5), (.2, C5), (.55, G5)], [G5, C5, D5])]
def call(k, g):   # somebody answers from inside: "oo?", then three drops
    h, notes = CALLS[k]; at = [.42, .56, .74]
    return out("dread_groan_%d" % (k + 1), layer((0, hum(h, .55), .17), *[(a + g.uniform(-.01, .01), n(kalimba if k % 2 == 0 else marimba, m, .36, g)) for a, m in zip(at, notes)]), -20, .22, 1.5)
def wake(g):   # "uh-oh!" G down to E, and a small giggle on the bars afterwards
    return out("dread_wake", layer((0, hum([(0, G5), (.16, G5)], .17), .17), (0, n(marimba, G5, .5, g, .3)), (.30, hum([(0, E5), (.1, E5), (.34, D5)], .36), .19), (.30, n(marimba, E5, .5, g, .3)),
        *[(.92 + .11 * i, n(kalimba, m, .3 + .03 * i, g)) for i, m in enumerate([C5, E5, G5, C6])]), -19, .18, 2.0)
def shimmer(g, L=10.0):
    """Everything in here fits a whole number of times into the loop, swells included, and the room goes round as well: there is no seam."""
    N = int(L * R); t = np.arange(N) / R; y = np.zeros(N)
    for m, w in ((C5, .55), (G5, .8), (D6, .6), (E6, .5), (A5, .45), (G6, .3), (C6 + 12, .16)):
        f = round(float(hz(m)) * L) / L; a = sum(g.uniform(.4, 1) * np.sin(2 * np.pi * q * t / L + g.uniform(0, 6.28)) for q in (1, 2, 3)); a = np.clip(.42 + .33 * a, 0, None) ** 1.5; y += w * a * np.sin(2 * np.pi * f * t + g.uniform(0, 6.28))
    y *= .05
    for at, m, v in ((.9, G5, .14), (3.1, D6, .12), (4.4, E6, .10), (6.7, C6, .13), (8.6, A5, .11)):   # a drop now and then, never on a beat
        s = n(celesta, m, v, g); i = (int(at * R) + np.arange(len(s))) % N; np.add.at(y, i, s * .30)
    ir = mono(room("hall")); z = np.zeros(N); k = min(len(ir), N); z[:k] = ir[:k]; w = np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(z), N); y = y + .35 * w
    F = np.fft.rfft(y); fr = np.fft.rfftfreq(N, 1 / R); F *= np.clip((fr - 150) / 120, 0, 1); return write("dread_loop", np.fft.irfft(F, N), -34)

if __name__ == "__main__":
    opening(rng(11)); closing(rng(12)); wake(rng(13)); shimmer(rng(14))
    for k in range(4): call(k, rng(20 + k))
