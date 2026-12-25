"""Ears for those who have none: python tools/sound/listen.py file [file ...] draws a picture of each sound and prints what is wrong with it.
In code: look(name, x) and facts(x)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, cv2
from scipy.signal import stft
from dsp import *
def facts(x):
    m = mono(x); p = np.abs(np.fft.rfft(m * np.hanning(len(m)))) ** 2; f = np.fft.rfftfreq(len(m), 1 / R); tot = p.sum() + 1e-20; band = lambda a, b: 100 * p[(f >= a) & (f < b)].sum() / tot
    e = np.sqrt(np.convolve(m ** 2, np.ones(480) / 480, "same")); pk = int(np.argmax(e)); d = 20 * np.log10(e / (e.max() + 1e-12) + 1e-6); on = np.nonzero(d > -40)[0]; rms = np.sqrt((m ** 2).mean()); w = 1.0
    if x.ndim == 2: l, r = x[:, 0], x[:, 1]; w = float((l * r).sum() / (np.sqrt((l ** 2).sum() * (r ** 2).sum()) + 1e-12))
    return dict(sec=round(len(m) / R, 3), lufs=round(loud(x), 1), peak=round(truepeak(x), 1), crest=round(20 * np.log10(np.abs(m).max() / (rms + 1e-12) + 1e-9), 1), centroid=int((f * p).sum() / tot), sub=round(band(0, 60), 1), low=round(band(60, 250), 1), mid=round(band(250, 2000), 1), pres=round(band(2000, 6000), 1), air=round(band(6000, 24000), 1), flat=round(float(np.exp(np.log(p[(f > 80) & (f < 12000)] + 1e-20).mean()) / (p[(f > 80) & (f < 12000)].mean() + 1e-20)), 3), start_ms=round(1000 * on[0] / R, 1), peak_ms=round(1000 * pk / R, 1), end_ms=round(1000 * on[-1] / R, 1), first=round(float(np.abs(m[0])), 3), last=round(float(np.abs(m[-1])), 3), dc=round(float(m.mean()), 4), stereo_corr=round(w, 2))
def look(name, x, wmax=1500):
    """Waveform on top, spectrogram below (log pitch 40 Hz to 20 kHz, lines at 100, 1000, 10000). Saved in shots/audio."""
    m = mono(x); n = 2048 if len(m) > R else 1024; hop = max(32, len(m) // wmax); f, t, z = stft(np.pad(m, n // 2), R, nperseg=n, noverlap=max(0, n - hop) if hop < n else 0, nfft=8192); s = 20 * np.log10(np.abs(z) + 1e-9); s = np.clip((s - s.max()) / 80 + 1, 0, 1); fy = np.geomspace(20000, 40, 420); s = s[np.searchsorted(f, fy).clip(0, len(f) - 1)]; W = int(np.clip(s.shape[1], 500, wmax)); im = cv2.applyColorMap((cv2.resize(s, (W, 420)) * 255).astype(np.uint8), cv2.COLORMAP_INFERNO)
    for q in (100, 1000, 10000): y = int(np.argmin(np.abs(fy - q))); im[y] = im[y] // 2 + 60; cv2.putText(im, str(q), (4, y - 3), 0, .4, (255, 255, 255), 1)
    wv = np.full((130, W, 3), 24, np.uint8); k = np.linspace(0, len(m), W + 1).astype(int); pk = np.abs(m).max() + 1e-9
    for i in range(W): c = m[k[i]:max(k[i] + 1, k[i + 1])] / pk; cv2.line(wv, (i, int(65 - 60 * c.max())), (i, int(65 - 60 * c.min())), (150, 220, 120), 1)
    cv2.putText(wv, "%s  %.2f s" % (name, len(m) / R), (6, 14), 0, .45, (255, 255, 255), 1); os.makedirs(LOOK, exist_ok=True); p = os.path.join(LOOK, name + ".png"); cv2.imwrite(p, np.vstack([wv, im])); return p
def sheet(name, items, cols=4):
    """Many sounds on one picture: items = [(label, x), ...]."""
    t = "_t%d" % os.getpid(); ims = [cv2.resize(cv2.imread(look(t, x)), (440, 300)) for _, x in items]; os.remove(os.path.join(LOOK, t + ".png"))
    for im, (l, _) in zip(ims, items): cv2.rectangle(im, (0, 0), (440, 18), (0, 0, 0), -1); cv2.putText(im, l, (5, 13), 0, .42, (255, 255, 255), 1)
    while len(ims) % cols: ims.append(np.zeros_like(ims[0]))
    p = os.path.join(LOOK, name + ".png"); cv2.imwrite(p, np.vstack([np.hstack(ims[i:i + cols]) for i in range(0, len(ims), cols)])); return p
def pitch(x, lo=50, hi=2000):
    """The pitch of a steady tone in Hz, and how clear it is (0 to 1). Check the tuning of every instrument with it."""
    m = mono(x); m = m[len(m) // 6: len(m) // 6 + min(len(m) // 2, R // 2)]; m = m - m.mean(); n = len(m); F = np.fft.rfft(m, 2 * n); a = np.fft.irfft(np.abs(F) ** 2)[:n]; a = a / (a[0] + 1e-12) * n / np.maximum(1, n - np.arange(n)); i0, i1 = int(R / hi), min(n * 2 // 3, int(R / lo)); s = a[i0:i1]; pk = [i for i in range(1, len(s) - 1) if s[i] > s[i - 1] and s[i] >= s[i + 1] and s[i] > .88 * s.max()]; i = (pk[0] if pk else int(np.argmax(s))) + i0; y0, y1, y2 = a[i - 1], a[i], a[i + 1]; return R / (i + .5 * (y0 - y2) / (y0 - 2 * y1 + y2 + 1e-12)), float(a[i])
def cents(x, m, **k): f, c = pitch(x, **k); return round(1200 * np.log2(f / hz(m)), 1), round(c, 2)
def seam(x, ms=30):
    """Is the loop point smooth? Compares the jump at the seam with ordinary jumps, and the loudness on both sides."""
    m = mono(x); n = int(ms * R / 1000); j = abs(m[0] - m[-1]) / (np.percentile(np.abs(np.diff(m)), 99.5) + 1e-9); return dict(jump=round(float(j), 2), before=round(float(20 * np.log10(np.sqrt((m[-n * 8:] ** 2).mean()) + 1e-9)), 1), after=round(float(20 * np.log10(np.sqrt((m[:n * 8] ** 2).mean()) + 1e-9)), 1))
if __name__ == "__main__":
    for p in sys.argv[1:]: x = load(p); n = os.path.splitext(os.path.basename(p))[0]; print(n, facts(x), look(n, x))
