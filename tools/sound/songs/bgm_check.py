"""Numbers for the songs of bgm.py beside the game's own music: loudness over time, balance of the ranges, how smooth the loop closes."""
import os, sys, glob
_H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); sys.path[:0] = [_H]
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from score import *
from desk import load
import listen
def one(p):
    x = load(p); x = stereo(x) if x.ndim == 1 else x; n = len(x); k = 10
    parts = " ".join("%4.0f" % loud(x[i * n // k:(i + 1) * n // k]) for i in range(k)); m = x.mean(1); S = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(n, 1 / R)
    bands = " ".join("%4.0f" % (10 * np.log10(S[(f >= a) & (f < b)].sum() / S.sum() + 1e-9)) for a, b in ((20, 120), (120, 400), (400, 1500), (1500, 5000), (5000, 16000)))
    s = listen.seam(x); wide = np.std(x[:, 0] - x[:, 1]) / (np.std(x[:, 0] + x[:, 1]) + 1e-9)
    return "%-22s %5.1fs %6.1f | %s | %s | seam %.1f wide %.2f" % (os.path.basename(p)[:-4], n / R, loud(x), parts, bands, s["jump"], wide)
if __name__ == "__main__":
    print("%-22s %6s %6s | %-49s | %-24s |" % ("song", "", "LUFS", "loudness in tenths of the song", "bass low mid high air"))
    with ProcessPoolExecutor(4) as ex: print("\n".join(ex.map(one, sys.argv[1:])))
