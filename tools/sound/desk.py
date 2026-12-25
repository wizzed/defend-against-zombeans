"""Where finished sounds go. The game's own desk (scripts/autoload/audio_manager.gd) balances sounds against each other and trusts that
every file has the loudness it always had, so a new take must land on the same mark. targets.json holds that mark for every sound.

    from desk import *
    takes("fire_pistol", fn)            fn(g, k) -> sound; makes every take (as many as targets.json says, or n=)
    save("horde_roar_2", x)             one file
    save_long("music_calm", x)          a loop of music, siren or ambience: an ogg, level left alone unless lufs= is given
    python tools/sound/desk.py [filter] checks everything that waits in build/sound/out"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.io import wavfile
from dsp import *
TARGETS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "targets.json"), encoding="utf8"))
def family(stem): return stem if stem in TARGETS else re.sub(r"_\d+$", "", stem)
def short_loud(x): """The meter for one-shots: the loudest 100 ms, K-weighted."""; return loud(pad(mono(x), int(.1 * R)) if len(x) < .1 * R else mono(x)[:]) if len(x) <= .8 * R else max(loud(mono(x)[i:i + int(.4 * R)]) for i in range(0, len(x) - int(.4 * R) + 1, int(.1 * R)))
def seamless(x, over=.25):
    """Make a texture loop: its end is melted into its start (equal power)."""
    n = int(over * R); w = np.sqrt(np.linspace(0, 1, n)); w = w if x.ndim == 1 else w[:, None]; y = x[:-n].copy(); y[:n] = x[:n] * w + x[-n:] * w[::-1]; return y
def save(stem, x, trim=0.0):
    """Mono unless the sound is an interface sound or a loop bed that was stereo. Loudness from targets.json, trim adds dB if there is a reason."""
    t = TARGETS[family(stem)]; x = np.asarray(x, float); assert np.isfinite(x).all(), stem
    if t["channels"] == 1: x = mono(x)
    x = x - x.mean(0); m = loud if t["loop"] else short_loud
    for _ in range(4):   # limiting eats loudness: go round until it sits
        x = x * amp(t["lufs"] + trim - m(x)); x = limit(x, -1.2) if truepeak(x) > -1.2 else x
        if abs(m(x) - t["lufs"] - trim) < .3: break
    p = os.path.join(OUT, t["dir"], stem + ".wav"); os.makedirs(os.path.dirname(p), exist_ok=True); g = np.random.default_rng(1).uniform(-1, 1, x.shape) / 32768
    wavfile.write(p, R, (np.clip(x + g * (np.abs(x) > 1e-5), -1, 1) * 32767).astype(np.int16)); return x
def takes(name, fn, n=None, seed=1, trim=0.0):
    n = n or TARGETS[name]["n"]; return [save(name if n == 1 else "%s_%d" % (name, k + 1), fn(rng(sum(map(ord, name)) * 100 + seed * 7919 + k), k), trim) for k in range(n)]
def save_long(stem, x, lufs=None):
    t = TARGETS[stem]; x = np.asarray(x, float); x = x if lufs is None else x * amp(lufs - loud(x)); x = mono(x) if t["channels"] == 1 else x
    p = os.path.join(OUT, t["dir"], stem + ".ogg"); save_ogg(p, x, 5 if t["channels"] == 1 else 6); return x
def check(want=""):
    import glob, listen; bad = 0; done = set()
    for p in sorted(glob.glob(OUT + "/*/*.*")):
        stem = os.path.splitext(os.path.basename(p))[0]
        if want and want not in stem: continue
        f = family(stem); done.add(f)
        if f not in TARGETS: print("%-24s nobody knows this name" % stem); bad += 1; continue
        t = TARGETS[f]; x = load(p); x = mono(x) if t["channels"] == 1 else x; q = listen.facts(x); o = []; long = p.endswith(".ogg"); lv = loud(x) if t["loop"] else short_loud(x)
        if not long and abs(lv - t["lufs"]) > 1.2: o.append("loudness %.1f, wanted %.1f" % (lv, t["lufs"]))
        if q["peak"] > -.4: o.append("peak %.1f" % q["peak"])
        if abs(q["dc"]) > .004: o.append("dc")
        if t["loop"]: s = listen.seam(x); o += ["seam %.1f" % s["jump"]] if s["jump"] > 1.6 else []; o += ["loop level %.0f to %.0f" % (s["before"], s["after"])] if abs(s["before"] - s["after"]) > 7 and not long else []
        else:
            if q["first"] > .03 or q["last"] > .01: o.append("edge click")
            if q["sec"] > t["sec"] * 1.6 + .15: o.append("long %.1f, was %.1f" % (q["sec"], t["sec"]))
            if t["fast"] and q["peak_ms"] > 30: o.append("slow start, loudest at %d ms" % q["peak_ms"])
        if o: bad += 1; print("%-24s %5.2fs %6.1f  %s" % (stem, q["sec"], lv, ", ".join(o)))
    print("%d families there, %d remarks%s" % (len(done), bad, "" if want else "; missing: " + " ".join(sorted(set(TARGETS) - done))))
if __name__ == "__main__": check(sys.argv[1] if len(sys.argv) > 1 else "")
