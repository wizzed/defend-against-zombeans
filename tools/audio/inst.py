"""Toy orchestra used by the music, jingles and pickups. Each returns one mono note."""
import numpy as np
from dsp import *

def kalimba(m, vel=1.0, r=None, d=1.8):
    f = midi(m); q = np.clip(1.7 * (400 / f) ** 0.35, .5, 2.4)
    x = modal(d, [f, 2 * f, 3.01 * f, 5.4 * f, 8.9 * f], [1, .16, .05 * vel, .10 * vel, .035 * vel], [q, q * .5, q * .3, .09, .04])
    r = r or np.random.default_rng(int(m))
    k = bp(white(r, N(.02)), 300, 2200) * dec(.02, .02)
    x[: len(k)] += .22 * k
    return x * vel * dec(d, q * 1.2, .0015)

def musicbox(m, vel=1.0, d=2.2):
    f = midi(m); q = np.clip(1.6 * (900 / f) ** .4, .5, 2.4)
    x = modal(d, [f, f * 1.003, 2.0 * f, 3.98 * f, 6.7 * f], [.7, .35, .12, .14 * vel, .05 * vel], [q, q, q * .5, .22, .08])
    return x * vel * .8

def toypiano(m, vel=1.0, d=1.1):
    f = midi(m)
    x = modal(d, [f, 2.02 * f, 3.1 * f, 5.2 * f, 7.6 * f], [1, .45, .25 * vel, .14 * vel, .06 * vel], [.8, .5, .28, .12, .06])
    return sat(x * vel, 1.2) * .7

def pluck(m, vel=1.0, d=.9, damp=.5, g=.985, bright=3500, r=None):
    f = midi(m); r = r or np.random.default_rng(int(m) + 77)
    ex = np.zeros(N(d)); k = max(4, int(SR / f)); ex[:k] = lp(white(r, k), bright * (.5 + .5 * vel), 1)
    x = comb(ex, f, g, damp)
    return hp(norm(x), 40) * vel * dec(d, d * 1.1, .001)

def bass(m, vel=1.0, d=.6, bright=5.0):
    f = midi(m); n = N(d)
    x = .55 * saw(f, d) + .4 * pulse(f * 1.004, d, .4)
    x = sweep_filter(x, f * (1.5 + bright * np.exp(-T(d) / .09)), .9)
    x = x * .7 + .6 * sine(f, d)
    return sat(x * adsr(d, .004, .5, .45, min(.08, d * .3)), 1.4) * vel

def pad(ms, d, a=.8, rel=1.2, cut=900, r=None, vel=1.0):
    """Warm stereo chord."""
    r = r or np.random.default_rng(3); L = np.zeros((N(d), 2))
    for m in ms:
        f = midi(m)
        for det, p in ((-.0032, -.7), (.0008, 0), (.0035, .7)):
            L += pan(saw(f * (1 + det), d, r.uniform()) * .3 + .35 * sine(f * (1 + det), d, r.uniform()), p)
    return lp(L, cut, 2) * adsr(d, a, d, .85, rel)[:, None] * vel / max(1, len(ms)) ** .6

def strings(m, d, vel=1.0, a=.03, rel=.08, cut=2200, r=None):
    r = r or np.random.default_rng(int(m)); f = midi(m); x = np.zeros(N(d))
    v = 1 + .003 * np.sin(TAU * 5.4 * T(d) + r.uniform(0, 6)) * np.clip(T(d) / .3, 0, 1)
    for det in (-.004, 0, .0045): x += saw(f * (1 + det) * v, ph=r.uniform())
    x += .25 * noise(r, len(x), -3)
    return lp(hp(x, f * .8, 1), cut * (.6 + .4 * vel), 2) * adsr(d, a, .3, .7, rel) * vel * .4

def brass(m, d, vel=1.0, a=.035, rel=.1, cut=1500, bend=0.0):
    f = midi(m) * 2 ** (bend * np.exp(-T(d) / .05) / 12)
    x = saw(f) + saw(f * 1.004, ph=.3) + .7 * pulse(f * .5, width=.45)
    e = adsr(d, a, .35, .72, rel)
    return sat(sweep_filter(x * .4, 220 + cut * vel * e ** 1.5, .8) * e, 1.8) * vel

def choir(ms, d, vowels, a=.25, rel=.5, r=None, vel=1.0, size=1.15):
    """A choir of beans."""
    r = r or np.random.default_rng(9); L = np.zeros((N(d), 2)); e = adsr(d, a, d, .9, rel)
    for i, m in enumerate(ms):
        for p in (-.6, .6):
            f = midi(m) * (1 + .006 * np.sin(TAU * r.uniform(4.6, 5.8) * T(d) + r.uniform(0, 6))) * (1 + r.uniform(-.004, .004))
            L += pan(voice(r, d, f, vowels, size, .1, tense=.25, jitter=.004) * e, p + r.uniform(-.2, .2))
    return L * vel / len(ms) ** .6

def taiko(r, f=62, d=.9, vel=1.0, slap=.5):
    x = sine(fall(d, f * 2.4, f, .022)) * dec(d, .75 * (62 / f) ** .3, .001)
    x += .35 * sine(fall(d, f * 3.6, f * 1.6, .02)) * dec(d, .3)
    s = bp(white(r, N(d)), 180, 1800) * dec(d, .07) * slap
    return sat(x + s, 1.5) * vel

def tom(r, f, d=.4, vel=1.0): return taiko(r, f, d, vel, .35)

def snare(r, d=.22, vel=1.0):
    x = sine(fall(d, 330, 180, .012)) * dec(d, .1) * .7 + bp(white(r, N(d)), 700, 6500, 1) * dec(d, .15) * .8
    return sat(x, 1.4) * vel

def shaker(r, d=.07, vel=1.0): return bp(white(r, N(d)), 4200, 9000, 1) * dec(d, .06, .012) * vel * .6
def tick(r, f=1900, vel=1.0): return wood(r, f, .05, .8) * vel
def sub(f, d, t60): return sat(sine(fall(d, f * 1.8, f, .03)) * dec(d, t60, .004), 1.6)

class Track:
    """Loop canvas: notes falling off the end wrap onto the start, so the loop has no seam."""
    def __init__(self, n): self.n = n; self.a = np.zeros((n, 2))
    def add(self, x, at, gain=1.0, p=0.0):
        """at: sample index"""
        if x.ndim == 1: x = pan(x, p)
        i = int(round(at)) % self.n; k = 0
        while k < len(x):
            m = min(len(x) - k, self.n - i); self.a[i:i + m] += x[k:k + m] * gain; k += m; i = 0
    def room(self, size, wet, bright=4000, r=None):
        self.a = loopf(lambda y: room(y, size, wet, bright, r)[: len(y)], self.a); return self
    def out(self, lufs, drive=1.2):
        x = loopf(lambda y: hp(y, 28, 1), self.a)
        return master(sat(norm(x) * .9, drive), lufs, 0, -2.0)
