"""Are the two really two people, and does each stay the same? Compares the average voice colour (mel cepstrum, without loudness) of every line. Smaller 'same' and bigger 'other' is better. Also pitch per line."""
import glob, json, numpy as np, soundfile as sf
def mel(r, n, m=40):
    f = np.linspace(0, r / 2, n // 2 + 1); e = 700 * (10 ** (np.linspace(2595 * np.log10(1 + 80 / 700), 2595 * np.log10(1 + 8000 / 700), m + 2) / 2595) - 1); return np.array([np.clip(np.minimum((f - a) / (b - a), (c - f) / (c - b)), 0, None) for a, b, c in zip(e, e[1:], e[2:])])
D = np.cos(np.pi / 40 * (np.arange(40) + .5)[None] * np.arange(1, 20)[:, None])
def colour(x, r):
    n = 1024; F = np.stack([x[i:i + n] * np.hanning(n) for i in range(0, len(x) - n, 256)]); P = abs(np.fft.rfft(F)) ** 2; e = P.sum(1); P = P[e > np.percentile(e, 45)]; return (np.log(P @ mel(r, n).T + 1e-7) @ D.T).mean(0) / 6
