"""Reference zombie: the T1 Shambler. Copy this structure for the other tiers."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *

def shambler():
    reset(); m = Mesh("shambler"); H, R, B = 1.52, 0.5, 0.14
    # Part 0: body. Lime head melting into a dark, clean torso so tiers read at a distance.
    fs = m.lathe(bean_profile(H, R, B), seg=14, color="lime")
    for f in fs:
        for l in f.loops:
            t = max(0.0, min(1.0, (l.vert.co.z - 0.62) / 0.35)); a = lin("lime_dark", 0.55); b = lin("lime")
            l[m.col] = tuple(a[i] + (b[i] - a[i]) * t for i in range(3)) + (1.0,)
    m.torus(R * 0.985, 0.045, T(0, 0, 0.66), seg=14, sides=5, color="wood_dark")            # rope belt
    m.box(0.2, 0.05, 0.2, T(0.2, 0.42, 0.72, rx=-6, ry=14), color="cloth", bevel=0.015)       # patch
    # Parts 1-2: stubby arms, hanging down from the shoulder. The shader lifts them.
    for part, sx in ((1, -1), (2, 1)):
        m.ball(1, T(sx * 0.53, 0.0, 0.70, ry=sx * -14, s=(0.13, 0.15, 0.27)), seg=8, rings=6, color="lime", part=part)
    # Parts 3-4: feet.
    for part, sx in ((3, -1), (4, 1)):
        m.ball(1, T(sx * 0.21, 0.07, 0.09, s=(0.17, 0.24, 0.1)), seg=8, rings=5, color="lime_dark", part=part)
    f = Face(m, H, R, B)
    # Part 5: hunting face. Part 6: Relax Mode face (sleepy, from the art sheet).
    f.eye(-0.17, 1.27, 0.085, 0.1, color="yellow", part=5, emit=0.9); f.eye(0.19, 1.29, 0.07, 0.085, color="yellow", part=5, emit=0.9)
    f.eye(-0.16, 1.26, 0.032, 0.04, part=5); f.eye(0.2, 1.28, 0.028, 0.035, part=5)
    f.eye(0.02, 1.02, 0.13, 0.085, part=5)
    for x in (-0.05, 0.07): m.box(0.05, 0.03, 0.06, T(x, f.at(x, 1.07).y - 0.005, 1.04), color="white", part=5)
    f.smile(-0.17, 1.27, 0.08, 0.05, part=6); f.smile(0.19, 1.29, 0.08, 0.05, part=6)
    f.eye(0.02, 1.08, 0.045, 0.055, part=6)
    m.finish()  # Reference only: characters.py exports the shipped Shambler.

if __name__ == "__main__":
    shambler()
    print("Reference only. Run characters.py to build zombies.")
