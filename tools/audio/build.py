"""Build every sound:  python tools/audio/build.py [name-filter ...]
Deterministic: each sound seeds its own generator from its name."""
import sys, os, time, glob
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dsp, sfx, siren, music, gun_layers, battle, score, dawn

LONG = {**siren.REG, **music.REG, **score.REG, **dawn.REG}
PRES = -18.0   # loudest 50 ms allowed between 2.5 and 6 kHz
BUSY = ("explosion_", "fire_", "gun_", "hit_", "kill_", "turret_", "wall_", "footstep", "dread_shot", "dread_hit")


def one(job):
    kind, name, v = job
    if kind == "long":
        for path, x in LONG[name](): dsp.save(path, x)
        return name
    s = sfx.REG[name]; stem = name if s["n"] == 1 else "%s_%d" % (name, v + 1)
    x = s["fn"](dsp.rng_for(stem), v)
    if s["loop"]: x = dsp.master(dsp.loopf(lambda y: dsp.hp(y, 24, 1), x), s["lufs"], 0, s["ceil"])
    else:
        # Presence is tamed before the loudness is set, so a softened sound is as loud as it was, only kinder.
        x = dsp.master(dsp.finish(x), s["lufs"], .1, s["ceil"]); top = PRES
        for _ in range(4):
            over = dsp.loudness(dsp.bp(x, 2500, 6000), .05) - PRES
            if over < .2: break
            top -= over; x = dsp.tame(x, top)
        busy = name.startswith(BUSY)   # these arrive by the hundred: an inaudible tail still holds a voice
        x = dsp.limit(dsp.finish(dsp.master(x, s["lufs"], .1, s["ceil"]), -44 if busy else -52, .04 if busy else .03), s["ceil"])
    dsp.save("%s/%s" % (s["group"], stem), x)
    return stem


def main():
    want = sys.argv[1:]
    if not want:   # a full build starts clean, so renamed sounds leave nothing behind
        for f in glob.glob(dsp.OUT + "/**/*.wav", recursive=True): os.remove(f)
    ok = lambda n: not want or any(w in n for w in want)
    jobs = [("long", n, 0) for n in LONG if ok(n)]
    jobs += [("sfx", n, v) for n, s in sfx.REG.items() if ok(n) for v in range(s["n"])]
    t = time.time()
    with ProcessPoolExecutor(max(2, os.cpu_count() // 2)) as ex: done = list(ex.map(one, jobs))
    size = sum(os.path.getsize(f) for f in glob.glob(dsp.OUT + "/**/*.wav", recursive=True)) / 1e6
    print("%d sounds in %.0f s, folder is %.1f MB" % (len(done), time.time() - t, size))


if __name__ == "__main__": main()
