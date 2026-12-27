"""How loud a recorded fight is, bus by bus and part by part: python tools/sound/mix_facts.py shots/mix/before_ [shots/mix/after_]   (made by scripts/tests/hear_fight.gd)
Sections: calm 0-3 s, Siren 3-11, carbine -18, minigun -25, pump -32, grenades -39, boss -47, boss falls -52."""
import sys, os, wave, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy.signal import resample_poly
from dsp import loud, mono
PARTS = [("calm", 0, 3), ("siren", 3, 11), ("carbine", 11, 18), ("minigun", 18, 25), ("pump", 25, 32), ("grenade", 32, 39), ("boss", 39, 47), ("falls", 47, 52)]
def read(p):
    w = wave.open(p); r = w.getframerate(); x = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels()) / 32768; m = x.mean(1); return resample_poly(m, 160, 147) if r == 44100 else m
for pre in sys.argv[1:]:
    print(pre); print("%8s" % "", " ".join("%8s" % p[0] for p in PARTS), "   2-6 kHz  under 80")
    for b in ("master", "sfx", "guns", "alerts", "ui", "horn", "music"):
        f = pre + b + ".wav"
        if not os.path.exists(f): continue
        x = read(f); P = np.abs(np.fft.rfft(x)) ** 2; q = np.fft.rfftfreq(len(x), 1 / 48000); t = P.sum() + 1e-12
        print("%8s" % b, " ".join("%8.1f" % max(-70, loud(x[int(a * 48000):int(z * 48000)] + 1e-9)) for _, a, z in PARTS), "   %6.0f%% %8.0f%%" % (100 * P[(q > 2000) & (q < 6000)].sum() / t, 100 * P[q < 80].sum() / t))
