"""The enemy's end of the canyon: Evil Towers and the Dread Gate. -> assets/meshes/dread/*.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
import random
ROCK, ROCK2, BONE, EYE = "#3a2b45", "#241a2e", "#e6d9bd", "#ff2d5e"

def horn(m, base, out, r=0.5, h=4.0, color=BONE, **k):
    x, y, z = base; m.tube([(x, y, z), (x + out * 0.55 * h, y, z + 0.12 * h), (x + out * 0.8 * h, y, z + 0.5 * h), (x + out * 0.62 * h, y, z + h)], r, r_end=0.05, sides=7, color=color, shade=0.25, **k)

def tower():
    reset(); random.seed(4); root = empty("EvilTower"); m = Mesh("Body")
    # Roots grip the ground, the trunk twists as it climbs.
    for i in range(7):
        a = i * 2 * math.pi / 7; c, s = math.cos(a), math.sin(a)
        m.tube([(c * 4.2, s * 4.2, -0.6), (c * 3.0, s * 3.0, 0.9), (c * 1.9, s * 1.9, 2.6), (c * 1.4, s * 1.4, 5.0)], 0.75, r_end=0.35, sides=6, color=ROCK2, shade=0.4)
    z = 0.0
    for i, (r, h) in enumerate([(2.7, 2.6), (2.3, 2.6), (1.95, 2.6), (1.7, 2.6), (1.55, 1.8)]):
        m.cyl(r, h + 0.25, T(z=z, rz=i * 19), r2=r * 0.86, seg=7, color=ROCK if i % 2 else ROCK2, shade=0.3)
        m.cyl(r * 1.02, 0.35, T(z=z + h - 0.15, rz=i * 19 + 10), seg=7, color="#5a4168")
        z += h
    # Glowing cracks.
    for i in range(9):
        a = random.uniform(0, 6.28); zz = random.uniform(1.5, 10.5); r = 2.75 - zz * 0.105
        m.box(0.16, 0.2, random.uniform(0.8, 1.7), T(math.cos(a) * r, math.sin(a) * r, zz, rz=math.degrees(a), ry=random.uniform(-14, 14)), color=EYE, mat="M_glow", emit=1.0)
    for i in range(6):
        a = i * math.pi / 3 + 0.3; m.cyl(0.42, 2.6, T(math.cos(a) * 1.7, math.sin(a) * 1.7, z - 0.4, rx=-math.degrees(math.sin(a)) * 0.35, ry=math.degrees(math.cos(a)) * 0.35), r2=0.02, seg=5, color=ROCK2)
    m.finish(root)
    # The head turns to look at you.
    head = empty("Head", root, (0, 0, z + 2.0)); h = Mesh("Skull")
    h.ball(2.0, T(z=0.3, s=(1.05, 0.95, 0.95)), seg=12, rings=8, color=BONE, shade=0.3)
    h.box(2.0, 1.5, 1.3, T(0, 0.75, -1.75), bevel=0.25, taper=1.12, color=BONE, shade=0.35)
    for x in (-0.66, -0.22, 0.22, 0.66): h.box(0.34, 0.3, 0.62, T(x, 1.42, -2.1), bevel=0.06, color="#fff4dc")
    for s in (-1, 1):
        h.ball(0.62, T(0.8 * s, 1.5, 0.25, s=(1, 0.6, 1.1)), seg=10, rings=6, color="#150d18")
        horn(h, (1.35 * s, 0, 1.1), s, 0.62, 4.2)
        h.box(1.15, 0.5, 0.34, T(0.8 * s, 1.74, 0.92, ry=-26 * s), bevel=0.1, color=ROCK2)
    h.poly([(-0.22, -0.55), (0.22, -0.55), (0, -0.05)], 0.3, T(0, 1.72, 0), color="#150d18")
    h.finish(head)
    g = Mesh("Eye")
    for s in (-1, 1): g.ball(0.36, T(0.8 * s, 1.82, 0.22), seg=10, rings=6, color=EYE, mat="M_glow", emit=1.0)
    g.finish(head); empty("Muzzle", head, (0, 2.3, 0.2)); export("dread/evil_tower")

def gate():
    """One 33 m bay of the fortress wall with an arch; the game places three side by side."""
    reset(); random.seed(9); root = empty("DreadGate"); m = Mesh("Wall"); W = 16.7
    for s in (-1, 1):
        for k in range(4):  # Piers of stacked slabs.
            w = 7.4 - k * 0.35; m.box(w, 7.0 - k * 0.5, 4.3, T((W - 3.6) * s, 0, k * 4.1 - 0.8, rz=random.uniform(-2, 2)), bevel=0.35, color=ROCK if k % 2 else ROCK2, shade=0.3)
        for k in range(3): m.cyl(0.75, random.uniform(3.5, 5.5), T((W - 1.4 - k * 2.3) * s, random.uniform(-1, 1), 15.2), r2=0.03, seg=5, color=ROCK2)
        horn(m, (8.4 * s, 3.2, 12.0), -s * 0.0 + s * 0.5, 0.95, 8.0)
        for z in (3.0, 7.0): m.tube([(9.4 * s, 3.4, z), (9.0 * s, 4.6, z + 0.7), (8.7 * s, 5.6, z + 2.2)], 0.45, r_end=0.03, sides=6, color=BONE)
        m.box(0.3, 0.4, 5.0, T((W - 3.6) * s, 3.55, 4.5, ry=9 * s), color=EYE, mat="M_glow", emit=1.0)
    # Arch, teeth and keystone skull.
    pts = [(9.3 * math.cos(a), 5.0 + 8.2 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2; ang = math.degrees(math.atan2(mz - 5.0, mx)) - 90
        m.box(3.4, 6.0, 3.6, T(mx, 0, mz, ry=-ang), bevel=0.3, color=ROCK if int(mx) % 2 else "#4a3658", shade=0.2)
    for i in range(1, 10):
        a = math.pi * i / 10; m.cyl(0.55, 2.4, T(8.4 * math.cos(a), 2.4, 5.0 + 7.4 * math.sin(a), ry=math.degrees(-a) - 90), r2=0.02, seg=6, color=BONE)
    m.ball(2.3, T(0, 2.6, 15.2), seg=12, rings=8, color=BONE, shade=0.3); m.box(2.3, 1.6, 1.5, T(0, 3.6, 12.6), bevel=0.25, color=BONE)
    for s in (-1, 1):
        m.ball(0.75, T(0.92 * s, 4.4, 15.3, s=(1, 0.6, 1.1)), seg=10, rings=6, color="#150d18"); m.ball(0.42, T(0.92 * s, 4.85, 15.3), seg=8, rings=6, color=EYE, mat="M_glow", emit=1.0)
        horn(m, (1.7 * s, 2.4, 16.4), s, 0.7, 5.4)
    m.finish(root)
    p = Mesh("Portal"); p.poly([(9.0 * math.cos(a), max(-0.5, 5.0 + 7.6 * math.sin(a)) if 0 <= a <= math.pi else -0.5) for a in [math.pi * i / 16 for i in range(17)]] + [(-9.0, -0.5), (9.0, -0.5)], 0.2, T(0, -0.6, 0), color="#8a1f6a", mat="M_glow", emit=1.0)
    p.finish(root); export("dread/dread_gate")

tower(); gate()
sheet(["dread/evil_tower", "dread/dread_gate"], os.path.join(ROOT, "shots", "dread.png"), cols=2, cell=36, size=(1600, 900), yaw=20, pitch=10)
