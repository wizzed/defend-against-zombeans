"""The Siren: an air raid siren and nothing else.

    python tools/sound/fx/airraid.py [filter ...]        python tools/sound/fx/airraid.py curve   (prints the numbers for audio_manager.gd)

One clear note that never sits still. A drum with holes turns in front of a ring with holes, so the note is the speed of the drum: the motor pulls it up, quickly at first, it holds,
the power goes and it slides down. Measured on a recording of a real one: 250 Hz to 390 Hz, two seconds up, five on top, four down, the first overtone 8 dB under the note, the second 7,
then 13, 17, 20, 26, and 9 dB softer at the bottom than on top. Ours is the cartoon of that: the same tone, wails half as long, a swoop of a whole octave that shoots a little over the top.
No tune, no hiccups, no mouth, no second note that quarrels with the first. Then the cliffs answer (some of it here, the rest lives on the Siren bus of audio_manager.gd).
Five sirens, one for each kind of zombean on the dial, each in its own time, so several at once sound like a whole town of them."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE)); sys.path.insert(0, HERE)
import numpy as np
from scipy.ndimage import gaussian_filter1d
from score import *
from desk import takes, save_long, TARGETS
from siren import spin, clunk, glue, cut, _blow, metal, thud, RED
LOOP = 64 * R
# name: top note in Hz, wails in 64 s, seconds up, seconds on top (the rest is the way down), how deep it falls, rasp, where in its wail it begins
SIRENS = {"siren_t1": (392, 10, 1.5, 2.1, .50, 0., 0.), "siren_t2": (466, 12, 1.3, 1.5, .50, .08, .3), "siren_t3": (294, 8, 1.9, 2.8, .52, .15, .12), "siren_t4": (523, 16, 1.0, 1.1, .50, .15, .1), "siren_t5": (587, 24, .75, .65, .50, .35, 0.)}
TONE = [0, -8, -7, -13, -17, -20, -26, -29, -32, -35, -38]
def curve(name, n=4000):
    """One wail, 0..1 of the top note, that ends as it began."""
    top, c, up, hold, low, _, ph = SIRENS[name]; P = 64 / c; t = np.arange(n) / n * P; k = up / 3.2; down = P - up - hold
    rise = low + (1 - low) * (1 - np.exp(-t / k)) / (1 - np.exp(-(up + hold) / k)); u = np.clip((t - up - hold) / down, 0, 1); y = np.where(t < up + hold, rise, 1 - (1 - low) * (u * .75 + .25 * (1 - (1 - u) ** 2)))
    y *= 1 + .045 * np.exp(-((t - up * .92) / (up * .28)) ** 2)   # the little leap over the top
    return np.roll(gaussian_filter1d(y, .055 / P * n, mode="wrap"), -int(ph * n))
def machine(f, g, rasp=0.0, power=1.8, growl=.03, top=None):
    """f: the note in Hz, sample by sample. The tone, the breath in it, a little of the motor. rasp: a second row of holes, 6 to 5, for the angry ones."""
    n = len(f); top = top or f.max(); ph = np.cumsum(f) / R; a = np.minimum(1, f / top) ** power; N = 8192; q = 2 * np.pi * np.arange(N) / N
    tab = sum(amp(d) * np.sin((k + 1) * q + g.uniform(-.4, .4) * k) for k, d in enumerate(TONE)); y = spin(tab, ph)
    if rasp: y = y + rasp * spin(tab, ph * 1.2)
    air = bp(white(n / R + .01, g)[:n], 700, 5000, 1) * (.5 + .5 * np.sin(2 * np.pi * ph)) * .10; motor = bp(white(n / R + .01, g)[:n], 110, 700, 1) * (.5 + .5 * np.sin(2 * np.pi * ph / 5)) * growl
    x = (y + air) * a; x = eq(x, "peak", 1100, 3, .8); return lp(tube(x * .5, 1.4, .06), 5200, 2) + motor * np.sqrt(np.minimum(1, f / top))
def valley(seed=5, tail=6.5):
    """What comes back: cliffs left, right and behind, each later, softer and duller, and the long roll of the whole valley."""
    g = rng(seed); n = int(tail * R); t = np.arange(n) / R; ir = np.zeros(n); ir[0] = 1.0
    for at, db, dark in ((.24, -15, 3000), (.52, -14, 2400), (.86, -17, 2000), (1.30, -19, 1600), (1.9, -22, 1300)):
        for k in range(4):   # a cliff is rough: a handful of stones, not a mirror
            i = int((at + abs(g.normal(0, .010))) * R); p = np.zeros(2400); p[1200] = 1; p = lp(p, dark * g.uniform(.8, 1.2), 2); ir[i:i + 2400] += p * amp(db) * g.uniform(.3, .75) * g.choice([-1, 1])
    roll = lp(g.standard_normal(n), 1700, 1) * np.exp(-t * 6.9 / 5.5) * np.clip(t / .25, 0, 1); roll += lp(g.standard_normal(n), 700, 2) * np.exp(-t * 6.9 / 7.5) * np.clip(t / .5, 0, 1) * 1.5
    return ir + roll / np.sqrt((roll ** 2).sum()) * amp(-13)
def ring(x, ir):
    """The valley round a loop: what rings past the end is there at the start already."""
    h = np.zeros(len(x)); h[:len(ir)] = ir; return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h), len(x))
def echo(x, ir, more=3.0, db=0.0): from scipy.signal import fftconvolve; e = ir.copy(); e[1:] *= amp(db); return fftconvolve(pad(x, len(x) + int(more * R)), e)[:len(x) + int(more * R)]
def speed(name):
    top, c, *_ = SIRENS[name]; u = np.arange(LOOP) / LOOP * c % 1 * 4000; w = curve(name); i = u.astype(int); f = w[i] + (w[(i + 1) % 4000] - w[i]) * (u - i)
    g = rng(int(top)); slow = sum(np.sin(2 * np.pi * (k * np.arange(LOOP) / LOOP + g.random())) * .03 for k in (7, 11, 17)); f = top * gaussian_filter1d(f, .02 * R, mode="wrap", truncate=3) * 2 ** (slow / 12)
    return f * np.round(np.sum(f / 5) / R) / (np.sum(f / 5) / R)   # whole turns, so the end meets the start
def loop(name):
    f = speed(name); x = machine(np.concatenate([f[-R:], f]), rng(int(SIRENS[name][0])), SIRENS[name][5])[R:]
    x = ring(x, valley()); x = hp(np.concatenate([x[-R:], x]), 80)[R:]; x = x * amp(TARGETS[name]["lufs"] - loud(x)); return save_long(name, limit(np.concatenate([x, x]), -1.5)[LOOP:])
def one(name, fn): takes(name, fn)
TOP = SIRENS["siren_t1"][0]
def run_up(d, top): t = np.arange(int(d * R)) / R; return top * (1 - np.exp(-t / d * 3.4)) / (1 - np.exp(-3.4)) * (1 + .045 * np.exp(-((t - d * .92) / (d * .2)) ** 2))
def run_down(d, top, low=.12): u = np.arange(int(d * R)) / R / d; return top * (1 - (1 - low) * (u * .6 + .4 * (1 - (1 - u) ** 2)))
def start(g, k):
    """clunk, rrrrooooOOOOAAAAH: from nothing to the top in 2.4 s, holds, and lets the song take over."""
    f = np.concatenate([run_up(2.4, TOP), np.full(int(1.6 * R), TOP * 1.)]); f = gaussian_filter1d(f, .02 * R, mode="nearest"); x = machine(np.maximum(f, 5), g, 0, 1.1, .10, TOP); x *= np.interp(np.arange(len(x)) / R, [0, .08, 2.6, 4.0], [0, 1, 1, 0])
    return cut(glue(layer((0, clunk(g, 300), .4), (0, echo(x, valley(), 1.5), 1.0)), 1.15, -12, 2), 5.2, .9)
def relax(g, k):
    """AAAAaaaoooouuuurrrr. The power is off: it slides all the way down to nothing."""
    f = run_down(4.2, TOP, .10); x = machine(f, g, 0, 1.1, .10, TOP); x *= np.interp(np.arange(len(x)) / R, [0, .08, 2.8, 4.2], [0, 1, .85, 0]); return cut(glue(echo(x, valley(), 1.8), 1.1, -12, 2), 5.8, 1.2)
def jammed(g, k):
    """ka-TONK, wuuUUuh. It tries once and gives up."""
    f = np.concatenate([run_up(.32, 262), run_down(.5, 262, .45)]); x = machine(np.maximum(f, 20), g, .3, .8, .10, 262); x *= np.interp(np.arange(len(x)) / R, [0, .03, .4, .82], [0, 1, 1, 0]); return cut(glue(layer((0, clunk(g, 290, .3), 1.0), (.09, x, .8)), 1.6), .95, .1)
def shift(g, k): return cut(glue(layer((0, clunk(g, 380 * g.uniform(.95, 1.05), .25), 1.0), (.09, metal(g, 560 * g.uniform(.95, 1.05), .08, .15), .4)), 1.5), .42, .08)
def explode(g, k):
    """The drum runs away: rrrOOOOAAAAIIIIIII, and at REDLINE_TIME it is gone."""
    n = int((RED - .05) * R); u = np.linspace(0, 1, n); f = TOP * 2 ** (1.5 * u ** 1.3) * (1 + .02 * u * np.sin(2 * np.pi * np.cumsum(9 + 14 * u) / R)); x = machine(f, g, .35, .5, .05, f.max()); return cut(layer((0, fade(glue(x, 1.6), .03, .012), .5), (RED, _blow(g, 3.8))), 5.5, .15)
ONES = {"siren_start": start, "siren_relax": relax, "siren_jammed": jammed, "siren_shift": shift, "siren_explode": explode}
def main():
    want = sys.argv[1:]
    if want == ["curve"]:
        for n, (top, c, *_) in SIRENS.items(): print(n, top, c, [round(float(curve(n)[i * 250]), 2) for i in range(16)])
        return
    for n in list(SIRENS) + list(ONES):
        if not want or any(w in n for w in want): loop(n) if n in SIRENS else one(n, ONES[n]); print(n, flush=True)
if __name__ == "__main__": main()
