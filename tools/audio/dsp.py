"""Small synthesis toolkit shared by every sound script. numpy + scipy.signal only.

All signals are float64 mono arrays (n,) or stereo (n, 2) at SR.
"""
import os, wave, zlib
import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d

SR = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")
TAU = 2 * np.pi


def rng_for(name): return np.random.default_rng(zlib.crc32(name.encode()))
def N(d): return max(1, int(round(d * SR)))
def T(d): return np.arange(N(d)) / SR
def db(x): return 10 ** (x / 20)
def midi(m): return 440.0 * 2 ** ((np.asarray(m, float) - 69) / 12)


NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def note(s):
    """'F#4' -> midi number"""
    k = NOTE[s[0]] + s.count("#") - s[1:].count("b")
    return k + 12 * (int(s[-1]) + 1)


# ---------------------------------------------------------------- envelopes
def dec(d, t60, attack=0.001):
    """Percussive envelope: raised-cosine attack, exponential decay reaching -60 dB at t60."""
    t = T(d)
    e = np.exp(-6.91 * np.maximum(t - attack, 0) / t60)
    a = N(attack)
    if a > 1: e[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)[: len(e)]
    return e

def adsr(d, a, dc, s, r):
    n = N(d); t = np.arange(n) / SR
    e = np.where(t < a, 0.5 - 0.5 * np.cos(np.pi * np.minimum(t / max(a, 1e-4), 1)),
                 s + (1 - s) * np.exp(-4 * np.maximum(t - a, 0) / max(dc, 1e-4)))
    rel = np.clip((d - t) / max(r, 1e-4), 0, 1)
    return e * (0.5 - 0.5 * np.cos(np.pi * rel))

def curve(d, pts):
    """Piecewise-linear automation: pts = [(time, value), ...]"""
    return np.interp(T(d), [p[0] for p in pts], [p[1] for p in pts])

def xcurve(d, pts):
    """Same, interpolated in log space (frequencies)."""
    return np.exp(np.interp(T(d), [p[0] for p in pts], [np.log(p[1]) for p in pts]))

def fall(d, f0, f1, tau): return f1 + (f0 - f1) * np.exp(-T(d) / tau)


# ---------------------------------------------------------------- oscillators
def phase(f, n=None):
    f = np.full(n, float(f)) if np.isscalar(f) else np.asarray(f, float)
    return np.concatenate([[0.0], np.cumsum(f)[:-1]]) / SR

def sine(f, d=None, ph=0.0): return np.sin(TAU * (phase(f, N(d) if d else None) + ph))

def _blep(p, dt):
    out = np.zeros_like(p)
    a = p < dt; x = p[a] / dt[a]; out[a] = x + x - x * x - 1
    b = p > 1 - dt; x = (p[b] - 1) / dt[b]; out[b] = x * x + x + x + 1
    return out

def saw(f, d=None, ph=0.0):
    f = np.full(N(d), float(f)) if np.isscalar(f) else np.asarray(f, float)
    p = (phase(f) + ph) % 1.0
    return 2 * p - 1 - _blep(p, np.maximum(f / SR, 1e-7))

def pulse(f, d=None, width=0.5, ph=0.0):
    f = np.full(N(d), float(f)) if np.isscalar(f) else np.asarray(f, float)
    return 0.5 * (saw(f, ph=ph) - saw(f, ph=ph + width))

def tri(f, d=None):
    p = phase(f, N(d) if d else None) % 1.0
    return 4 * np.abs(p - 0.5) - 1

def fm(fc, ratio, index, d=None):
    """Two-operator FM. index may be an array envelope."""
    n = N(d) if d else len(fc)
    pc = phase(fc, n)
    return np.sin(TAU * pc + index * np.sin(TAU * pc * ratio))

def modal(d, freqs, amps, t60s, r=None):
    """Struck-object resonances: wood, tin, bells, tines."""
    t = T(d); out = np.zeros(len(t))
    for f, a, q in zip(freqs, amps, t60s):
        if f > 17000: continue
        ph = 0 if r is None else r.uniform(0, 0.6)
        out += a * np.sin(TAU * f * t + ph) * np.exp(-6.91 * t / q)
    k = min(N(0.0006), len(out)); out[:k] *= np.linspace(0, 1, k)
    k = max(2, len(out) // 5); out[-k:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(k) / k)   # never cut a ringing note
    return out


# ---------------------------------------------------------------- noise
def white(r, n): return r.uniform(-1, 1, n)

def noise(r, n, slope=0.0, lo=20.0, hi=18000.0):
    """Coloured noise with `slope` dB/octave. Built in the FFT domain, so it is periodic:
    any noise bed made this way loops without a seam."""
    f = np.fft.rfftfreq(n, 1 / SR); f[0] = 1
    m = (f / 1000.0) ** (slope / 6.02)
    m *= 1 / np.sqrt(1 + (lo / f) ** 6) / np.sqrt(1 + (f / hi) ** 6)
    m[0] = 0
    x = np.fft.irfft(m * np.exp(1j * r.uniform(0, TAU, len(f))), n)
    return x / (np.std(x) + 1e-12) * 0.33

def lfo(r, n, lo=1, hi=8, amt=1.0):
    """Smooth periodic wander in [1-amt, 1]: integer harmonics of the buffer length."""
    p = np.arange(n) / n; x = np.zeros(n)
    for k in range(lo, hi + 1): x += np.sin(TAU * (k * p + r.uniform())) / np.sqrt(k)
    x = (x - x.min()) / (np.ptp(x) + 1e-12)
    return 1 - amt + amt * x


# ---------------------------------------------------------------- filters
def _sos(kind, f, order): return signal.butter(order, np.clip(np.asarray(f, float), 12, SR * 0.47), kind, fs=SR, output="sos")
def lp(x, f, order=2): return signal.sosfilt(_sos("low", f, order), x, axis=0)
def hp(x, f, order=2): return signal.sosfilt(_sos("high", f, order), x, axis=0)
def bp(x, lo, hi, order=2): return signal.sosfilt(_sos("band", [lo, hi], order), x, axis=0)

def reson(x, f, q):
    b, a = signal.iirpeak(min(f, SR * 0.46), q, fs=SR)
    return signal.lfilter(b, a, x, axis=0)

def shelf(x, f, gain_db, high=True):
    """First-order tilt: x plus a scaled high- or low-passed copy."""
    side = hp(x, f, 1) if high else lp(x, f, 1)
    return x + (db(gain_db) - 1) * side

def loopf(fn, x):
    """Run a causal effect on a loop so that its start already contains its own tail."""
    return fn(np.concatenate([x, x], axis=0))[len(x):]

def sweep_filter(x, cutoff, q=0.7, mode="lp"):
    """State-variable filter with a moving cutoff (scalar loop: keep it to short sounds)."""
    n = len(x); c = np.broadcast_to(cutoff, (n,))
    g = np.tan(np.pi * np.clip(c, 15, SR * 0.45) / SR); k = 1.0 / q
    a1 = (1 / (1 + g * (g + k))).tolist(); gl = g.tolist(); xs = x.tolist()
    s1 = s2 = 0.0; out = [0.0] * n; m = {"lp": 0, "bp": 1, "hp": 2}[mode]
    for i in range(n):
        gi = gl[i]; v3 = xs[i] - s2; v1 = a1[i] * (s1 + gi * v3); v2 = s2 + gi * v1
        s1 = 2 * v1 - s1; s2 = 2 * v2 - s2
        out[i] = v2 if m == 0 else (v1 * k if m == 1 else xs[i] - k * v1 - v2)
    return np.array(out)

def comb(x, f, g=0.9, damp=0.5):
    """Karplus-style resonator tuned to f."""
    n = max(2, int(round(SR / f)))
    a = np.zeros(n + 2); a[0] = 1; a[n] = -g * (1 - damp); a[n + 1] = -g * damp
    return signal.lfilter([1.0], a, x)


# ---------------------------------------------------------------- dynamics and space
def sat(x, drive=1.5, bias=0.0):
    """Soft tube-like clip. A little bias adds warm even harmonics (DC is removed at export)."""
    return (np.tanh(x * drive + bias) - np.tanh(bias)) / np.tanh(drive)

def punch(x, amt=0.8, tau=0.005):
    """Lift the first milliseconds so a saturated hit still snaps."""
    return x * (1 + amt * np.exp(-np.arange(len(x)) / SR / tau))

def norm(x, peak=1.0): return x * (peak / (np.max(np.abs(x)) + 1e-12))

def room(x, size=0.25, wet=0.25, bright=4500.0, r=None, pre=0.004, taps=7):
    """Short room: a few early reflections, then a decaying diffuse tail. size = RT60 seconds."""
    r = r or np.random.default_rng(5)
    n = N(size * 1.1 + pre + 0.02)
    chans = 1 if x.ndim == 1 else 2
    outs = []
    for c in range(chans):
        ir = r.normal(0, 1, n) * np.exp(-6.91 * np.arange(n) / SR / size)
        k = N(pre + 0.012); ir[:k] *= np.linspace(0, 1, k) ** 2
        ir *= 0.5 / (np.sqrt(np.sum(ir ** 2)) + 1e-12)
        for _ in range(taps):
            ti = int(SR * (pre + r.uniform(0.002, 0.018 + 0.05 * size)))
            if ti < n: ir[ti] += r.choice([-1, 1]) * r.uniform(0.15, 0.4)
        ir = hp(lp(ir, bright, 1), 160, 1)
        src = x if chans == 1 else 0.75 * x[:, c] + 0.25 * x[:, 1 - c]
        outs.append(signal.fftconvolve(src, ir))
    w = outs[0] if chans == 1 else np.stack(outs, 1)
    pad = np.zeros((len(w) - len(x),) + x.shape[1:])
    return np.concatenate([x, pad]) + wet * w

def wrap(x, n):
    """Fold a rendered tail back onto the start of an n-sample loop."""
    out = np.zeros((n,) + x.shape[1:])
    for i in range(0, len(x), n):
        seg = x[i:i + n]; out[: len(seg)] += seg
    return out

def echo(x, times, gains, cut=2500.0):
    n = len(x) + N(max(times) + 0.02); out = np.zeros(n); out[: len(x)] = x; y = x
    for t, g in zip(times, gains):
        y = lp(x, cut, 1); i = N(t); out[i:i + len(y)] += g * y; cut *= 0.8
    return out

def mix(d, *layers):
    """layers: (signal, start_seconds, gain)"""
    n = N(d); out = np.zeros(n)
    for x, at, g in layers:
        i = N(at) if at > 0 else 0; m = min(len(x), n - i)
        if m > 0: out[i:i + m] += g * x[:m]
    return out

def pan(x, p):
    a = (np.clip(p, -1, 1) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1)

def limit(x, ceil_db=-1.0, look=0.0025):
    c = db(ceil_db); m = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), 1)
    if m.max() <= c: return x
    w = N(look)
    g = np.minimum(1.0, c / np.maximum(maximum_filter1d(m, 2 * w + 1, mode="wrap"), 1e-9))
    g = uniform_filter1d(g, w, mode="wrap")
    y = x * (g if x.ndim == 1 else g[:, None])
    return np.clip(y, -c, c)


# ---------------------------------------------------------------- loudness
_KS = None
def kweight(x):
    """Approximate BS.1770 weighting: +4 dB above 1.6 kHz, high-pass at 38 Hz."""
    return shelf(hp(x, 38, 2), 1600, 4.0)

def loudness(x, win=0.1):
    """Loudest `win`-second stretch, in LUFS-like dB. win=0 measures the whole file."""
    if x.ndim == 1: p = kweight(x) ** 2
    else: p = np.sum(kweight(x) ** 2, 1)
    if win and len(p) > N(win): p = np.convolve(p, np.ones(N(win)) / N(win), "valid")
    elif win: p = np.array([p.sum() / N(win)])
    else: p = np.array([p.mean()])
    return -0.691 + 10 * np.log10(p.max() + 1e-12)

def master(x, lufs, win=0.1, ceil_db=-1.0):
    """Gain to a loudness target through the limiter. Never pushes the limiter past 5 dB."""
    x = norm(x)
    for _ in range(4):
        g = lufs - loudness(x, win)
        pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
        x = limit(x * db(min(g, ceil_db - pk + 5.0)), ceil_db)
    return x

def tame(x, top, lo=2500, hi=6000, win=0.05):
    """De-esser: wherever the painful band alone is louder than `top`, turn down that band and nothing else."""
    if len(x) < 64: return x
    b = signal.sosfiltfilt(_sos("band", [lo, hi], 1), x); w = min(N(win), len(x))
    p = np.convolve(kweight(b) ** 2, np.ones(w) / w, "same"); lv = -0.691 + 10 * np.log10(p + 1e-12)
    g = np.minimum(1.0, db(top - lv)); return x + (uniform_filter1d(g, max(8, w // 4)) - 1) * b

def finish(x, floor_db=-62.0, fade=0.012):
    """One-shots: remove DC, trim the silent tail, fade the end."""
    x = hp(x, 24, 1)
    m = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), 1)
    on = np.nonzero(m > m.max() * db(floor_db))[0]
    x = x[: min(len(x), on[-1] + N(0.01))].copy()
    f = min(N(fade), len(x) // 3); w = (0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f))
    x[-f:] *= w if x.ndim == 1 else w[:, None]
    k = min(N(0.0004), len(x)); e = np.linspace(0, 1, k); x[:k] *= e if x.ndim == 1 else e[:, None]
    return x

HALF_RATE = ("siren_t", "siren_pulse", "storm", "crimson", "horde_", "thunder", "music_tense_1", "colossus_step", "stampede", "dread_loop", "dread_groan", "music_thin")   # nothing above 8 kHz in these: half the size, same sound

def save(path, x):
    half = os.path.basename(path).startswith(HALF_RATE)
    if half: x = np.clip(signal.resample(x[: len(x) // 2 * 2], len(x) // 2, axis=0), -.95, .95)   # FFT resampling is periodic, so loops stay exact
    r = np.random.default_rng(1)
    full = os.path.join(OUT, path + ".wav"); os.makedirs(os.path.dirname(full), exist_ok=True)
    d = r.uniform(-0.5, 0.5, x.shape) + r.uniform(-0.5, 0.5, x.shape)
    i = np.clip(np.round(x * 32767 + d), -32767, 32767).astype("<i2")
    with wave.open(full, "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(SR // 2 if half else SR); w.writeframes(i.tobytes())

def load(full):
    with wave.open(full, "rb") as w:
        c = w.getnchannels(); x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0
        rate = w.getframerate()
    x = x if c == 1 else x.reshape(-1, 2)
    return x if rate == SR else signal.resample(x, len(x) * 2, axis=0)


# ---------------------------------------------------------------- shared building blocks
def click(r, bright=6000, d=0.006): return lp(white(r, N(d)), bright, 1) * dec(d, d * 1.2, 0.0002)

def bubble(f, d=0.06, rise=1.6, t60=None):
    """One wet blip: a sine whose pitch climbs as it closes."""
    t = T(d); return np.sin(TAU * phase(f * (1 + (rise - 1) * (t / d) ** 1.3))) * dec(d, t60 or d * 1.3, 0.003)

def bubbles(r, d, rate, flo, fhi, dmin=0.02, dmax=0.07, periodic=False):
    n = N(d); out = np.zeros(n + N(dmax) + 8)
    for _ in range(r.poisson(rate * d)):
        i = r.integers(0, n); b = bubble(np.exp(r.uniform(np.log(flo), np.log(fhi))), r.uniform(dmin, dmax), r.uniform(1.1, 2.0))
        out[i:i + len(b)] += b * r.uniform(0.2, 1) ** 1.5
    return wrap(out, n) if periodic else out[:n]

def grains(r, d, rate, lo, hi, dmin=0.002, dmax=0.012, periodic=False, env=None):
    """Crackle, splinters, debris: short filtered noise ticks."""
    n = N(d); out = np.zeros(n + N(dmax) + 8)
    for _ in range(r.poisson(rate * d)):
        i = r.integers(0, n); gd = r.uniform(dmin, dmax)
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        g = np.sin(TAU * f * T(gd) + r.uniform(0, 6)) * 0.6 + white(r, N(gd)) * 0.4
        a = r.uniform(0.15, 1) ** 2 * (1 if env is None else env[i])
        out[i:i + len(g)] += g * dec(gd, gd, 0.0003) * a
    return wrap(out, n) if periodic else out[:n]

def whoosh(r, d, pts, q=1.4, shape=None):
    """Air moving past: band-passed noise with a moving centre."""
    x = sweep_filter(noise(r, N(d), -2), xcurve(d, pts), q, "bp")
    return x * (np.sin(np.pi * T(d) / d) ** 1.5 if shape is None else shape)

def wood(r, f, d=0.2, bright=1.0):
    q = d * r.uniform(0.85, 1.1)
    return modal(d, f * np.array([1, 1.58, 2.41, 3.9, 5.6]) * r.uniform(0.98, 1.02, 5),
                 [1, .5, .35 * bright, .2 * bright, .1 * bright], [q, q * .6, q * .4, q * .22, q * .15], r) + 0.35 * mix(d, (click(r, 3500 * bright), 0, 1))

def tin(r, f, d=0.25, bright=1.0):
    k = np.array([1, 1.47, 2.09, 2.76, 3.45, 4.63, 6.1]) * r.uniform(0.97, 1.03, 7)
    return modal(d, f * k, np.array([.8, .7, .6, .45, .35, .2, .12]) * np.array([1, 1, 1, bright, bright, bright, bright]),
                 d * r.uniform(0.3, 1.0, 7), r) * 0.5 + 0.3 * mix(d, (click(r, 7000), 0, 1))


VOWEL = {  # formant (freq, gain, bandwidth) for a small round head
    "a": [(780, 1, 110), (1250, .6, 130), (2700, .25, 220), (3600, .12, 300)],
    "e": [(480, 1, 90), (1900, .5, 160), (2650, .3, 220), (3600, .12, 300)],
    "o": [(480, 1, 90), (880, .7, 110), (2500, .12, 220), (3400, .06, 300)],
    "u": [(330, 1, 80), (720, .45, 100), (2300, .06, 220), (3300, .04, 300)],
    "r": [(420, 1, 90), (1150, .6, 120), (1600, .4, 160), (3000, .08, 300)],
    "n": [(270, 1, 70), (1050, .12, 160), (2200, .05, 250), (3000, .03, 300)],
}
def voice(r, d, f0, vowels, size=1.0, breath=0.12, growl=0.0, growl_hz=28.0, jitter=0.012, tense=0.5):
    """A creature voice. f0: pitch array. vowels: [(time, letter)...] crossfaded. size>1 is a bigger head."""
    n = N(d); f0 = np.broadcast_to(f0, (n,))
    wob = lp(r.normal(0, 1, n), 14, 1); f = f0 * (1 + jitter * wob / (np.std(wob) + 1e-9))
    w = 0.32 + 0.2 * (1 - tense)
    src = 0.6 * saw(f) + 0.5 * pulse(f, width=w); src = lp(src, 1800 + 3500 * tense, 1)
    if growl > 0:
        g = growl_hz * (1 + 0.25 * lp(r.normal(0, 1, n), 6, 1) * 20)
        src *= 1 - growl * (0.5 + 0.5 * np.sin(TAU * phase(np.abs(g))))
        src += growl * 0.5 * saw(f * 0.5)
    src = src + breath * noise(r, n, -3) * 1.6
    out = np.zeros(n); ts = [v[0] for v in vowels]; t = T(d)
    for i, (_, v) in enumerate(vowels):
        y = np.zeros(n)
        for ff, g, bw in VOWEL[v]:
            y += g * reson(src, ff / size, max(1.0, ff / bw))
        w = np.interp(t, ts, np.eye(len(ts))[i]) if len(ts) > 1 else 1.0
        out += y * w
    return out + 0.12 * lp(src, 400 / size, 2)
