"""Two questions the files alone cannot answer:  python tools/audio/mixcheck.py
1. The five acts: how loud and how full is each stack of music layers (levels copied from AudioManager.ACTS)?
2. The worst second of the game: every sound family at its voice cap at once, through the same bus chain. Does it hurt?
The bus chain is an approximation of Godot's compressor and limiter; trust it to about 1 dB."""
import sys, os, re, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *

AM = open(os.path.join(ROOT, "scripts", "autoload", "audio_manager.gd"), encoding="utf8").read()
LAYERS = ["music_tense_1", "music_tense_2", "music_thin", "music_drive", "music_dawn"]
def f(n): return load(glob.glob(OUT + "/*/%s.wav" % n)[0])
def comp(x, th, ratio, gain, att, rel, key=None):
    """Feed-forward peak compressor, one sample per 1 ms. key: another signal to listen to (sidechain)."""
    k = np.abs(x if key is None else key); h = SR // 1000; n = -(-len(k) // h); p = np.array([k[i * h:(i + 1) * h].max(initial=0) for i in range(n)])
    lv = np.maximum(0, 20 * np.log10(p + 1e-9) - th) * (1 - 1 / ratio); g = np.zeros(n); a, r_ = np.exp(-1 / att), np.exp(-1 / rel); s = 0
    for i in range(n): c = a if lv[i] > s else r_; s = lv[i] + (s - lv[i]) * c; g[i] = s
    return x * db(gain - np.interp(np.arange(len(x)), np.arange(n) * h, g)), g

def acts():
    x = [f(n) for n in LAYERS]; h = f("music_hero"); n = min(len(y) for y in x)
    print("act   loudness  low<250  presence")
    for i, row in enumerate(re.findall(r"^\t\[([\d., ]+)\],\s+# act", AM, re.M)):
        g = [float(v) for v in row.split(",")]
        for tag, y in (("", x),) if g[4] == 0 else (("a", x), ("b", x[:4] + [h])):
            m = sum(a * b[:n] for a, b in zip(g, y)); print("%d%-2s %9.1f %9.1f %9.1f" % (i + 1, tag, loudness(m, 0), loudness(lp(m, 250), 0), loudness(bp(m, 2500, 6000), 0)))

def stack():
    r = np.random.default_rng(4); d = 6.0; n = N(d); fam = {}
    for p in glob.glob(OUT + "/sfx/*.wav"): fam.setdefault(re.sub(r"_\d+$", "", os.path.basename(p)[:-4]), []).append(load(p))
    # family: [voices, ms between starts, level at the ear]: caps from RULES, distances of a wall under siege
    crowd = {"kill_pop": (7, 20, -5), "kill_pop_big": (3, 60, -5), "turret_bullet": (5, 36, -5), "turret_heavy": (5, 36, -5), "turret_arc": (5, 60, -6), "turret_shell": (3, 70, -6), "explosion_big": (4, 70, -4), "explosion_medium": (4, 60, -4),
             "explosion_small": (4, 50, -4), "wall_hit": (4, 60, -4), "groan_shambler": (3, 140, -4), "zombie_attack": (4, 110, -4), "coin": (5, 42, -4), "dread_hit": (4, 60, -6), "hit_flesh": (4, 38, -8)}
    def lay(spec, a=0.0, b=d):
        y = np.zeros(n)
        for name, (cap, gap, g) in spec.items():
            v = fam[name]; ln = np.mean([len(q) for q in v]) / SR; t = a; step = max(gap / 1000, ln / cap)
            while t < b: q = v[r.integers(len(v))]; i = N(t); m = min(len(q), n - i); y[i:i + m] += q[:m] * db(g); t += step * r.uniform(.8, 1.3)
        return y
    c = lay(crowd); st = fam["stampede_loop"][0]; c += np.resize(st, n) * db(1); gun = lay({"fire_carbine": (5, 120, 0), "gun_crack": (4, 120, -10), "gun_thump": (4, 120, -8), "hit_head": (4, 240, -4)}, 2, 4.5); al = np.zeros(n); q = fam["alarm_breach"][0]; al[N(4.6):N(4.6) + len(q)][:] = q[: n - N(4.6)]
    s, g1 = comp(c, -11, 3, 3.5, 1.5, 140); s, g2 = comp(s, -20, 1.6, 0, 2, 160, gun); s, g3 = comp(s, -26, 2, 0, 5, 400, al); s = limit(s, -5); gun, _ = comp(gun, -12, 2, 4, 4, 90); gun = limit(gun, -3); out = limit(s + gun + al, -.8)
    print("\nworst case raw sum peaks at %+.1f dB; crowd compressor holds %.1f dB; the gun pushes the crowd down %.1f dB, the alarm %.1f dB" % (20 * np.log10(np.abs(c).max()), np.median(g1), g2.max(), g3.max()))
    for tag, a, b in (("crowd only", .5, 1.9), ("crowd + your gun", 2.1, 4.4), ("crowd + breach alarm", 4.6, 5.8)):
        i, k = N(a), N(b); print("%-22s %6.1f LUFS  presence %6.1f  peak %5.1f" % (tag, loudness(out[i:k], 0), loudness(bp(out[i:k], 2500, 6000), 0), 20 * np.log10(np.abs(out[i:k]).max())))
    i, k = N(2.1), N(4.4); print("gun over crowd while firing: %+.1f dB;" % (loudness(gun[i:k], 0) - loudness(s[i:k], 0)), "alarm over crowd: %+.1f dB" % (loudness(al[N(4.6):N(5.8)], 0) - loudness(s[N(4.6):N(5.8)], 0)))

if __name__ == "__main__": acts(); stack()
