"""The studio: filters, resonators, rooms, dynamics, meters and files. Everything is float64 at 48 kHz, mono (n,) or stereo (n, 2)."""
import os, subprocess, tempfile
import numpy as np
from numba import njit
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly, lfilter
R = 48000
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "build", "sound", "out")   # finished work waits here until the critics are done, then ship.py puts it in the game
LOOK = os.path.join(ROOT, "shots", "sound")

# ---- basics
def T(d): return np.arange(int(round(d * R))) / R
def hz(m): return 440.0 * 2.0 ** ((np.asarray(m, float) - 69.0) / 12.0)
def amp(db): return 10.0 ** (np.asarray(db, float) / 20.0)
def dbfs(x): return 20 * np.log10(max(1e-9, float(np.abs(x).max())))
def rng(seed): return np.random.default_rng(seed)
def stereo(x, pan=0.0):
    """Mono to stereo with an equal-power pan (-1 left, 1 right). Stereo in: balance."""
    a = (pan + 1) * np.pi / 4; l, r = np.cos(a) * np.sqrt(2), np.sin(a) * np.sqrt(2)
    return np.stack([x * l, x * r], 1) if x.ndim == 1 else x * [min(1, l), min(1, r)]
def mono(x): return x if x.ndim == 1 else x.mean(1)
def pad(x, n): n = int(n); return x[:n] if len(x) >= n else np.concatenate([x, np.zeros((n - len(x),) + x.shape[1:])])
def layer(*parts):
    """layer((start_seconds, sound), (start, sound, gain), ...) lays sounds over each other."""
    ps = [(int(round(p[0] * R)), p[1], p[2] if len(p) > 2 else 1.0) for p in parts]; st = any(p[1].ndim == 2 for p in ps)
    n = max(i + len(x) for i, x, _ in ps); out = np.zeros((n, 2) if st else n)
    for i, x, g in ps: out[i:i + len(x)] += (stereo(x) if st and x.ndim == 1 else x) * g
    return out
def fade(x, a=0.001, b=0.01):
    """Always end with this: no clicks."""
    x = x.copy(); i, j = min(len(x), max(1, int(a * R))), min(len(x), max(1, int(b * R))); f = np.sin(np.linspace(0, np.pi / 2, i)) ** 2; g = np.cos(np.linspace(0, np.pi / 2, j)) ** 2
    x[:i] = (x[:i].T * f).T; x[-j:] = (x[-j:].T * g).T; return x
def curve(points, d=None):
    """curve([(t, v), ...]) a line through points, in samples. Good for pitch, filter and loudness gestures."""
    t, v = zip(*points); return np.interp(T(d or t[-1]), t, v)
def perc(d, a=0.001, t60=0.3): t = T(d); return np.minimum(1, t / max(a, 1e-5)) * 10.0 ** (-3 * np.maximum(0, t - a) / t60)
def adsr(d, a=0.01, dec=0.1, s=0.7, rel=0.05):
    """d is how long the note is held; the release rings after it."""
    t = T(d + rel); e = np.where(t < a, t / max(a, 1e-5), s + (1 - s) * np.exp(-(t - a) / max(dec, 1e-5) * 3)); h = np.interp(d, t, e); return np.where(t < d, e, h * np.exp(-(t - d) / max(rel, 1e-5) * 5)) * np.minimum(1, (t[-1] - t) / 0.003)

# ---- noise, never the same twice for different seeds
def white(d, g): return g.standard_normal(int(round(d * R))) * 0.33
def pink(d, g):
    n = int(round(d * R)); f = np.fft.rfft(g.standard_normal(n + 2048)); k = np.arange(len(f)); f[1:] /= np.sqrt(k[1:]); f[0] = 0; x = np.fft.irfft(f)[:n]; return x / (np.std(x) + 1e-12) * 0.33
def dust(d, rate, g):
    """Random single clicks, rate per second (number or curve), heights random: crackle, gravel, fire, rain."""
    n = int(round(d * R)); p = np.broadcast_to(np.asarray(rate, float) / R, (n,)); return (g.random(n) < p) * g.uniform(0.2, 1, n) ** 2 * g.choice([-1, 1], n)
def wander(d, rate, g, depth=1.0):
    """A slow random curve in -depth..depth, rate in Hz. The cure for lifeless steady tones."""
    n = int(round(d * R)); k = max(4, int(d * rate) + 4); x = np.linspace(0, k - 1, n); y = g.uniform(-1, 1, k); i = np.minimum(x.astype(int), k - 2); u = x - i; u = u * u * (3 - 2 * u); return (y[i] * (1 - u) + y[i + 1] * u) * depth

# ---- filters
def _f(f): return np.clip(np.asarray(f, float), 8, R * 0.49)
def lp(x, f, o=2): return sosfilt(butter(o, _f(f), "low", fs=R, output="sos"), x, axis=0)
def hp(x, f, o=2): return sosfilt(butter(o, _f(f), "high", fs=R, output="sos"), x, axis=0)
def bp(x, a, b, o=2): return sosfilt(butter(o, [_f(a), _f(b)], "band", fs=R, output="sos"), x, axis=0)
def eq(x, kind, f, db, q=0.8):
    """kind: peak, low (shelf), high (shelf)."""
    A = 10 ** (db / 40); w = 2 * np.pi * min(f, R * .47) / R; c, s = np.cos(w), np.sin(w); al = s / (2 * q); r = 2 * np.sqrt(A) * al
    if kind == "peak": b = [1 + al * A, -2 * c, 1 - al * A]; a = [1 + al / A, -2 * c, 1 - al / A]
    elif kind == "low": b = [A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r)]; a = [(A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r]
    else: b = [A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)]; a = [(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r]
    return lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)
@njit(cache=True)
def _svf(x, f, q, mode, R):
    a = 0.0; b = 0.0; y = np.empty_like(x)
    for i in range(len(x)):
        g = np.tan(np.pi * min(f[i], R * 0.45) / R); k = 1.0 / q[i]; a1 = 1.0 / (1.0 + g * (g + k)); a2 = g * a1; a3 = g * a2
        v3 = x[i] - b; v1 = a1 * a + a2 * v3; v2 = b + a2 * a + a3 * v3; a = 2 * v1 - a; b = 2 * v2 - b
        y[i] = v2 if mode == 0 else (v1 * k if mode == 1 else x[i] - k * v1 - v2)
    return y
def svf(x, f, q=0.7, mode="low"):
    """A filter that may move: f and q can be curves as long as x. mode low, band, high. Mono."""
    n = len(x); return _svf(np.ascontiguousarray(x, dtype=np.float64), np.broadcast_to(np.maximum(8.0, np.asarray(f, float)), (n,)).copy(), np.broadcast_to(np.asarray(q, float), (n,)).copy(), {"low": 0, "band": 1, "high": 2}[mode], float(R))

# ---- things that ring
@njit(cache=True)
def _modal(x, f, t60, g, R, n):
    y = np.zeros(n)
    for m in range(len(f)):
        if f[m] >= R * 0.48 or f[m] <= 0: continue
        r = 10.0 ** (-3.0 / (t60[m] * R)); w = 2 * np.pi * f[m] / R; a1 = 2 * r * np.cos(w); a2 = -r * r; b = g[m] * np.sin(w); y1 = 0.0; y2 = 0.0
        for i in range(n):
            v = (b * x[i] if i < len(x) else 0.0) + a1 * y1 + a2 * y2; y2 = y1; y1 = v; y[i] += v
    return y
def modal(hit, freqs, t60s, gains, d):
    """A struck object: every mode rings at its own pitch (Hz), dies in its own time (s, -60 dB) and has its own weight.
    hit is what strikes it (see mallet). Bars, bells, glass, wood, stone, drum skins, bodies of instruments."""
    f, t, g = (np.broadcast_to(np.asarray(v, float), np.shape(freqs)).copy() for v in (freqs, t60s, gains)); return _modal(np.asarray(hit, float), f, np.maximum(t, 1e-3), g, float(R), int(round(d * R)))
def mallet(ms=1.0, hard=0.5, g=None):
    """The blow: a short push. Longer is softer. hard adds scrape noise."""
    n = max(3, int(ms * R / 1000)); h = np.sin(np.linspace(0, np.pi, n)) ** 2; h = h / h.sum()
    return h + (g.standard_normal(n) * h * hard if g is not None else 0)

# ---- colour
def over(fn, x, k=4): return resample_poly(fn(resample_poly(x, k, 1, axis=0)), 1, k, axis=0)[:len(x)]
def tube(x, drive=1.5, bias=0.12): """Warm, uneven clipping."""; return over(lambda v: (np.tanh(drive * v + bias) - np.tanh(bias)) / np.tanh(drive), x)
def tape(x, drive=1.2): """Soft, round, a little darker."""; return lp(over(lambda v: np.tanh(v * drive) / np.tanh(drive), eq(x, "low", 90, 1.0)), 15500, 1)
@njit(cache=True)
def _follow(e, a, r):
    y = np.empty_like(e); s = 0.0
    for i in range(len(e)): c = a if e[i] > s else r; s = c * s + (1 - c) * e[i]; y[i] = s
    return y
def comp(x, thr=-18, ratio=3.0, att=0.008, rel=0.12, makeup=0.0, key=None):
    """Compressor; key is another signal to duck under."""
    k = np.abs(key if key is not None else x); k = k if k.ndim == 1 else k.max(1); k = pad(k, len(x)); e = _follow(k.astype(np.float64), np.exp(-1 / (att * R)), np.exp(-1 / (rel * R))); g = amp(np.minimum(0, (thr - 20 * np.log10(e + 1e-9)) * (1 - 1 / ratio)) + makeup); return (x.T * g).T
def limit(x, ceil=-1.0, look=0.003, rel=0.08):
    """Transparent peak limiter with look-ahead."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    c = amp(ceil); p = np.abs(x) if x.ndim == 1 else np.abs(x).max(1); g = np.minimum(1, c / (p + 1e-12)); n = int(look * R) * 2 + 1; g = minimum_filter1d(g, n); g = 1 - _follow(1 - g, 0.0, np.exp(-1 / (rel * R))); g = uniform_filter1d(g, n); return (x.T * g).T

# ---- rooms. Built once per process.
_rooms = {}
ROOMS = {"booth": (.18, .55, .003, 5500, 200), "porch": (.45, .5, .009, 5200, 180), "club": (.8, .7, .012, 6500, 140), "hall": (1.9, .85, .022, 6800, 120), "cave": (2.8, .9, .03, 3200, 70), "ice": (2.3, 1.0, .018, 11000, 260), "plate": (1.4, 1.0, .004, 9500, 220)}
def room(name):
    """A stereo impulse response: early bounces, then a thick tail whose highs die first."""
    if name not in _rooms:
        t60, wide, pre, bright, low = ROOMS[name]; g = rng(sum(map(ord, name))); n = int((t60 * 1.15 + pre) * R); t = np.arange(n) / R; out = np.zeros((n, 2))
        for c in range(2):
            for lo, hi, k in ((low, 500, 1.1), (500, 2000, 1.0), (2000, bright * .7, .72), (bright * .7, min(bright * 1.6, 20000), .42)): out[:, c] += bp(g.standard_normal(n), lo, hi, 1) * 10 ** (-3 * t / (t60 * k)) * np.clip((t - pre) / .012, 0, 1)
        out[:, 1] = out[:, 1] * wide + out[:, 0] * (1 - wide); out /= np.sqrt((out ** 2).sum(0)).mean()
        for _ in range(9): i = int((pre + g.random() ** 1.5 * .035) * R); out[i, :] += g.uniform(.05, .22) * g.choice([-1, 1]) * np.array([1, 1 - g.random() * wide])[:: g.choice([-1, 1])]
        _rooms[name] = out
    return _rooms[name]
def wet(x, name): """Only the room, stereo, ringing past the end."""; ir = room(name); s = stereo(x) if x.ndim == 1 else x; return np.stack([fftconvolve(s[:, c], ir[:, c]) for c in range(2)], 1)
def inroom(x, name, mix=.2, tail=True): w = wet(x, name) * mix; w[:len(x)] += stereo(x) if x.ndim == 1 else x; return w if tail else w[:len(x)]

# ---- meters
def loud(x):
    """Loudness in LUFS (BS.1770, gated). Very short sounds: loudest 100 ms, K-weighted."""
    s = stereo(x) if x.ndim == 1 else x; k = hp(eq(s, "high", 1500, 4.0, .71), 38, 2); b = int((.4 if len(s) > .8 * R else min(.1, len(s) / R)) * R); h = max(1, b // 4)
    p = (np.cumsum(np.vstack([np.zeros((1, 2)), k ** 2]), 0)); q = np.array([(p[i + b] - p[i]).sum() / b for i in range(0, max(1, len(s) - b + 1), h)]); 
    if len(s) <= .8 * R: return -0.691 + 10 * np.log10(q.max() + 1e-12)
    q = q[q > 10 ** ((-70 + .691) / 10)]
    if not len(q): return -99.0
    q = q[q > q.mean() * .1]; return -0.691 + 10 * np.log10(q.mean())
def truepeak(x): return dbfs(resample_poly(x, 4, 1, axis=0))

# ---- files
def save_ogg(path, x, q=6):
    tmp = tempfile.mktemp(suffix=".wav"); wavfile.write(tmp, R, (np.clip(x, -1, 1)).astype(np.float32)); os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), path], check=True); os.remove(tmp)
def load(path):
    # Asked for stereo, ffmpeg makes a mono file 3 dB quieter. So take the channels as they are and double one ourselves.
    n = int(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries", "stream=channels", "-of", "csv=p=0", path], capture_output=True, check=True, text=True).stdout.strip().strip(","))
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(R), "-"], capture_output=True, check=True).stdout; x = np.frombuffer(p, np.float32).reshape(-1, n).astype(float)
    return np.repeat(x, 2, 1) if n == 1 else x[:, :2]
