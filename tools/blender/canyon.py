"""The canyon and the village that grows in it: wall dressing, bridges, landmarks, blight, stalls, villagers.
  blender -b --factory-startup -P tools/blender/canyon.py -- [ids or groups...] [--nosheet]

Wall pieces have their back to the rock (-Y) and their origin on the ledge. Spans run along X, wall to wall,
origin in the middle at deck height. Villager arms are parts 1 and 2 (UV.x), raised by villager.gdshader.
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from props import *
ROCKS = ("#c2a283", "#a98a72", "#d2b592"); DARK, DARK2, FLESH, HOT = "#3a2b45", "#241a2e", "#6d2f5c", "#ff3d74"
HALF = 55.0

# ================================================================ far scenery: cheap, seen by the hundred
def far_pine():
    m = D("far_pine"); m.cyl(0.4, 1.6, T(z=-0.6), seg=5, color=BARK_D)
    for z, r, h in ((0.8, 2.3, 3.6), (3.0, 1.7, 3.4), (5.0, 1.1, 3.2)): m.cyl(r, h, T(z=z, rz=z * 30), r2=0.0, seg=7, color="leaf_dark" if z < 3 else "#4b8a4c", shade=0.45)
    m.finish()
def far_round():
    m = D("far_round"); m.cyl(0.4, 2.0, T(z=-0.6), seg=5, color=BARK)
    m.puff((0, 0, 3.4), (2.3, 2.2, 2.1), seg=7, rings=5, color="leaf", hi="#a9d65c"); m.puff((1.4, 0.6, 2.6), (1.4, 1.3, 1.2), seg=6, rings=4, color="leaf", hi="leaf_light"); m.finish()
def far_dead():
    m = D("far_dead"); c = "#3d3038"
    m.tube([(0, 0, -0.6), (0.2, 0, 2.4), (-0.2, 0, 5.8)], 0.42, r_end=0.04, sides=5, color=c)
    for s, z in ((1, 2.0), (-1, 3.0), (1, 3.9)): m.tube([(0, 0, z), (s * 1.1, 0.2, z + 0.7), (s * 1.5, 0.2, z + 2.0)], 0.2, r_end=0.03, sides=4, color=c)
    m.finish()
def spire(name, cols, top, seed):
    """Hoodoo: a stack of worn blocks with a wide hat."""
    m = D(name, seed); z = -3.0
    for k, (w, h) in enumerate(((6.5, 7), (5.2, 4.5), (4.2, 4.5), (5.6, 2.4))):
        m.block((m.r.uniform(-0.4, 0.4), m.r.uniform(-0.4, 0.4), z), (w, w * 0.9, h), jit=0.09, bevel=0.5, color=cols[k % len(cols)], shade=0.35, top=top if k == 3 else None); z += h * 0.96
    m.finish()
def spire_a(): spire("spire_a", ROCKS, "#86b552", 1)
def spire_b(): spire("spire_b", (DARK, DARK2, "#4c3a50"), "#6a5a60", 2)

# ================================================================ on the walls
def vine():
    m = D("vine", 4)
    for i in range(5):
        x = (i - 2) * 0.95 + m.r.uniform(-0.2, 0.2); L = m.r.uniform(2.6, 6.2); n = max(3, int(L / 1.15))
        for k in range(n):
            t = k / n; s = 0.72 * (1 - 0.6 * t); m.puff((x + m.r.uniform(-0.12, 0.12), 0.35 - 0.2 * t, 0.15 - L * t), (s, 0.34, 0.8), seg=5, rings=3, color="leaf_dark", hi="leaf" if k % 2 else "leaf_light")
    for i in range(4): m.dot((m.r.uniform(-1.9, 1.9), 0.72, m.r.uniform(-1.6, 0.3)), 0.2, seg=5, rings=3, color=("pink", "white", "yellow", "pink")[i])
    m.finish()
def vine_dead():
    m = D("vine_dead", 2)
    for i in range(5):
        x = (i - 2) * 0.9; L = m.r.uniform(3.0, 7.5)
        m.tube([(x, 0.1, 0.3), (x + 0.25, 0.55, -0.2), (x - 0.2, 0.4, -L * 0.5), (x + 0.15, 0.35, -L)], 0.24, r_end=0.03, sides=4, color=DARK2 if i % 2 else FLESH)
        if i % 2: m.dot((x + 0.15, 0.35, -L), 0.26, seg=6, rings=4, color=HOT, mat="M_glow")
    m.finish()
def roof(m, w, d, z, h, color="roof", over=0.4):
    m.poly([(-w / 2 - over, 0), (w / 2 + over, 0), (0, h)], d + over * 2, T(0, -d / 2 - over, z), color=color, shade=0.25)
    m.poly([(-w / 2 - over - 0.15, -0.25), (-w / 2 - over + 0.25, -0.25), (0, h - 0.2), (w / 2 + over - 0.25, -0.25), (w / 2 + over + 0.15, -0.25), (0, h + 0.22)], 0.3, T(0, d / 2 + over - 0.05, z), color="roof_dark")
def window(m, x, y, z, w=0.9, h=1.1):
    m.b((x, y, z), (w + 0.3, 0.16, h + 0.3), color="wood_dark"); m.b((x, y + 0.06, z), (w, 0.14, h), color="amber", mat="M_glow")
    m.b((x, y + 0.13, z), (0.1, 0.1, h), color="wood_dark", bevel=0); m.b((x, y + 0.13, z), (w, 0.1, 0.1), color="wood_dark", bevel=0)
def deck(m, w, y0, y1, z=0.0, rail=True):
    n = int(w / 0.8)
    for i in range(n): m.b((-w / 2 + (i + 0.5) * w / n, (y0 + y1) / 2, z - 0.1), (w / n - 0.06, y1 - y0, 0.22), color=("wood", "plank", "wood_light")[i % 3])
    for s in (-1, 1): m.beam((s * (w / 2 - 0.4), y1 - 0.4, z - 0.2), (s * (w / 2 - 0.6), y0 - 0.6, z - 3.0), 0.32, color="wood_dark")
    if rail:
        for i in range(4): x = -w / 2 + 0.15 + i * (w - 0.3) / 3; m.b((x, y1 - 0.12, z + 0.5), (0.18, 0.18, 1.1), color="wood_dark")
        m.b((0, y1 - 0.12, z + 1.05), (w, 0.2, 0.16), color="wood_light")
def cliff_house_a():
    m = D("cliff_house_a"); deck(m, 7.4, -3.0, 3.2); m.b((0, -0.6, 1.75), (5.4, 4.4, 3.5), 0.12, color="plaster", shade=0.2)
    for x in (-2.7, 0, 2.7): m.b((x, 1.62, 1.75), (0.28, 0.16, 3.5), color="wood_dark")
    m.b((0, 1.62, 3.4), (5.6, 0.2, 0.3), color="wood_dark"); roof(m, 5.4, 4.6, 3.5, 2.9)
    window(m, -1.35, 1.66, 2.0); m.b((1.35, 1.66, 1.1), (1.2, 0.2, 2.2), 0.08, color="blue"); m.dot((1.75, 1.8, 1.1), 0.09, seg=6, rings=4, color="gold"); window(m, 0, 1.95, 4.5, 0.8, 0.8)
    m.b((1.7, -1.2, 5.6), (0.8, 0.8, 2.4), 0.06, color="stone", shade=0.3); m.b((-1.35, 1.95, 1.2), (1.5, 0.5, 0.35), color="wood")
    for i in range(4): m.dot((-1.9 + i * 0.37, 2.0, 1.5), 0.2, seg=6, rings=4, color=("red", "yellow", "pink", "white")[i])
    m.finish()
def cliff_house_b():
    """Round tower house with a pointed hat."""
    m = D("cliff_house_b"); deck(m, 6.0, -3.0, 3.0); m.cyl(2.2, 5.0, T(0, -0.5, 0), r2=2.0, seg=10, color="plaster", shade=0.2, smooth=True); m.cyl(2.3, 0.5, T(0, -0.5, 0), seg=10, color="stone")
    m.torus(2.1, 0.14, T(0, -0.5, 2.7), seg=10, sides=5, color="wood_dark"); m.cyl(3.0, 3.8, T(0, -0.5, 4.9), r2=0.05, seg=10, color="blue", shade=0.3); m.dot((0, -0.5, 8.8), 0.28, seg=7, rings=5, color="gold")
    window(m, 0, 1.55, 3.7, 0.8, 1.0); window(m, -1.0, 1.42, 1.5, 0.7, 0.9); m.b((0.7, 1.5, 1.0), (1.0, 0.3, 2.0), 0.08, color="roof")
    m.finish()
def watchpost():
    m = D("watchpost"); deck(m, 5.2, -2.6, 2.6)
    for x in (-1.7, 1.7):
        for y in (-1.6, 1.3): m.b((x, y, 1.5), (0.26, 0.26, 3.0), color="wood_dark")
    m.cyl(3.0, 1.8, T(0, -0.15, 2.9, rz=45), r2=0.1, seg=4, color="roof", shade=0.3); m.b((0, -1.6, 1.0), (3.4, 0.2, 2.0), color="plank")
    m.beam((2.3, 2.2, 0), (2.3, 2.2, 6.4), 0.16, color="wood_dark"); m.poly([(0, 0), (-2.2, -0.15), (-1.6, -0.65), (-2.2, -1.2), (0, -1.3)], 0.08, T(2.25, 2.2, 6.3), color="red")
    m.cyl(0.24, 0.45, T(-1.7, 1.55, 2.1), seg=7, color="amber", mat="M_glow"); m.finish()

# ================================================================ spans: how far you have pushed
def pier(m, s, top=1.0, cols=("#b9a18b", "#9d8675")):
    for k in range(5): m.block((s * (HALF + 1.4), 0, -20 + k * 4.2), (7.0 - k * 0.35, 6.4 - k * 0.3, 4.5 if k < 4 else 3.2 + top), jit=0.04, bevel=0.35, color=cols[k % 2], shade=0.3, top="#86b552" if k == 4 else None, lo=0.9)
def span_rope():
    """The old rope bridge: first gate out of the meadow."""
    m = D("span_rope"); z = lambda x: -4.2 * (1 - (x / HALF) ** 2); X = HALF - 1.5
    for s in (-1, 1):
        pier(m, s, 0.8)
        for y in (-1.6, 1.6): m.b((s * X, y, 2.4), (0.6, 0.6, 5.4), 0.08, color="wood_dark", shade=0.2)
        m.b((s * X, 0, 5.0), (0.7, 4.8, 0.6), 0.1, color="wood"); m.dot((s * X, 0, 4.0), (0.35, 0.35, 0.5), seg=7, rings=5, color="amber", mat="M_glow")
    n = 64
    for i in range(n):
        if i in (19, 20, 41): continue                                   # a few planks went missing
        x = -X + (i + 0.5) * 2 * X / n; m.b((x, m.r.uniform(-0.1, 0.1), z(x)), (1.35, 2.7, 0.2), 0, rot=(m.r.uniform(-4, 4), -math.degrees(math.atan(8.4 * x / HALF ** 2)), 0), color=("wood", "plank", "wood_light", "wood_dark")[m.r.randrange(4)])
    P = [-X + i * 2 * X / 16 for i in range(17)]; hand = lambda x: z(x) + 1.5 + 1.6 * (abs(x) / HALF) ** 2
    for y in (-1.45, 1.45):
        m.tube([(x, y, hand(x)) for x in P], 0.13, sides=4, color="rope"); m.tube([(x, y, z(x) - 0.12) for x in P], 0.13, sides=4, color="rope")
        for x in P[1:-1]: m.beam((x, y, z(x)), (x, y, hand(x)), 0.09, color="rope", bevel=0)
    for i in range(26): x = -X + (i + 1) * 2 * X / 27; m.poly([(-0.55, 0), (0.55, 0), (0, -1.7)], 0.07, T(x, -1.6, z(x) - 0.1), color=("red", "white", "gold", "lime")[i % 4])
    for x in (-36, -18, 0, 18, 36): m.beam((x, 0, z(x) - 0.1), (x, 0, z(x) - 0.9), 0.07, color="gun", bevel=0); m.cyl(0.32, 0.7, T(x, 0, z(x) - 1.6), seg=7, color="amber", mat="M_glow"); m.cyl(0.42, 0.25, T(x, 0, z(x) - 0.95), r2=0.1, seg=7, color="gun")
    m.finish()
def span_rail():
    """A railway that stops in mid-air: you are in the scrap yard now."""
    m = D("span_rail"); R, R2 = "#a5502f", "#6e3a2c"
    for s, end in ((-1, 17.0), (1, 30.0)):
        pier(m, s, -1.2, ("#8f8078", "#776a66")); n = int((HALF - end) / 4.2); e = HALF - n * 4.2
        for y in (-1.7, 1.7):
            for k in range(n):
                a, b = s * (HALF - k * 4.2), s * (HALF - (k + 1) * 4.2); m.beam((a, y, -2.6), (b, y, -2.6), 0.36, color=R); m.beam((a, y, 0), (b, y, 0), 0.36, color=R)
                m.beam((a, y, -2.6 if k % 2 else 0), (b, y, 0 if k % 2 else -2.6), 0.26, color=R2); m.beam((b, y, -2.6), (b, y, 0), 0.26, color=R2)
            m.beam((s * HALF, y * 0.6, 0.45), (s * (e - 2.5), y * 0.6, 0.45 - (0.9 if s < 0 else 0)), 0.2, color="metal")
            m.tube([(s * e, y, 0), (s * (e - 1.6), y, -0.5), (s * (e - 2.4), y, -2.0 - y * 0.4)], 0.2, r_end=0.12, sides=4, color=R)
        for k in range(int((HALF - e) / 1.6)): m.b((s * (HALF - k * 1.6), 0, 0.22), (0.5, 4.4, 0.22), 0.03, color="wood_dark")
    # The last wagon never made it.
    M = T(-19.6, 0, -1.6, ry=58); m.box(7.0, 3.0, 2.7, M @ T(0, 0, 0.7), bevel=0.2, color="#3f8f96", shade=0.3); m.box(7.3, 3.3, 0.3, M @ T(0, 0, 3.3), bevel=0.1, color="#2c5f68"); m.box(7.2, 2.4, 0.4, M @ T(0, 0, 0.35), color="gun")
    for x in (-2.0, 0, 2.0): m.box(1.1, 3.1, 0.9, M @ T(x, 0, 1.9), color="amber" if x else "black", mat="M_glow" if x else "M_vcol")
    for x in (-2.4, 2.4):
        for y in (-1.3, 1.3): m.cyl(0.62, 0.3, M @ T(x, y - 0.15, 0.3, rx=-90), seg=8, color="metal_dark")
    m.box(3.4, 0.2, 2.2, T(31.5, -2.1, -2.6), bevel=0.05, color="yellow"); m.box(0.4, 0.24, 1.0, T(31.5, -2.14, -1.7), color="ink"); m.box(0.4, 0.24, 0.3, T(31.5, -2.14, -2.3), color="ink")
    m.finish()
def span_bones():
    """Something enormous died here, and somebody hung lamps on it."""
    m = D("span_bones"); B, B2 = "#e6d9bd", "#c4ad8e"
    for s in (-1, 1):
        for k, (y, r, top, reach) in enumerate(((0, 1.7, 12.0, 6.0), (-5.0, 1.2, 8.5, 20.0), (5.0, 1.2, 9.5, 17.0))):
            m.tube(smooth([(s * 58, y, -17), (s * 55, y, -3), (s * 46, y, top * 0.62), (s * (reach + 16), y, top * 0.96), (s * reach, y, top * 0.8)], 3), r, r_end=0.12, sides=7, color=B if k == 0 else B2, shade=0.4)
        for i, (x, L) in enumerate(((40, 4.5), (28, 6.5), (16, 5.0))):
            zz = 8.8 + i * 1.3; m.tube([(s * x, 0, zz), (s * x, 0, zz - L)], 0.12, sides=4, color="gun")
            for k in range(int(L / 0.9)): m.b((s * x, 0, zz - 0.5 - k * 0.9), (0.5, 0.16, 0.5) if k % 2 else (0.16, 0.5, 0.5), 0, color="metal_dark")
            m.ball(0.95, T(s * x, 0, zz - L - 0.7, s=(1, 0.95, 1.05)), seg=8, rings=6, color=B, shade=0.3); m.box(1.0, 0.8, 0.6, T(s * x, 0.0, zz - L - 1.9), bevel=0.1, color=B)
            for e in (-1, 1):
                for f in (-1, 1): m.dot((s * x + e * 0.36, f * 0.86, zz - L - 0.65), (0.24, 0.16, 0.3), seg=6, rings=4, color=HOT, mat="M_glow")
    m.finish()
def guardian():
    """Stone bean the size of a church. Its lantern lights when the land in front of it is yours again."""
    root = empty("Guardian"); m = D("Body", 3); S = "#b3a493"
    for k, (w, h) in enumerate(((11, 2.0), (9.4, 1.4))): m.block((0, 0, -2.4 + k * 1.9), (w, w * 0.8, h), jit=0.03, bevel=0.3, color=ROCKS[k], shade=0.3, top="#86b552", lo=0.92)
    m.lathe(bean_profile(14.5, 4.3, 0.9), seg=16, color=S, shade=0.35); m.lathe([(4.15, 5.0), (4.45, 5.4), (4.4, 6.3), (4.05, 6.7)], seg=16, color="#7f9a5c")
    f = Face(m, 14.5, 4.3, 0.9, out=0.06); f.smile(0, 9.1, 0.9, 0.35, color="#5b4d47")
    for s in (-1, 1): m.dot((s * 3.9, 1.6, 6.2), (1.1, 1.4, 2.0), rot=(-38, 0, s * 10), seg=10, rings=6, color=S, shade=0.25); m.dot((s * 1.9, 1.9, 0.9), (1.5, 2.0, 0.8), seg=10, rings=5, color=S, shade=0.3)
    m.puff((0.4, -0.2, 15.2), (2.4, 2.4, 0.9), seg=9, rings=5, color="leaf", hi="leaf_light"); m.puff((-2.9, 0.4, 12.2), (1.1, 1.2, 0.8), seg=7, rings=4, color="leaf_dark", hi="leaf")
    m.beam((0, 5.2, 0.4), (0, 5.2, 7.5), 0.42, color="wood_dark"); m.cyl(1.0, 0.8, T(0, 5.2, 9.7), r2=0.2, seg=8, color="gun"); m.cyl(0.9, 0.3, T(0, 5.2, 7.5), seg=8, color="gun"); m.cyl(0.55, 2.0, T(0, 5.2, 7.75), seg=8, color="#6a5a48")
    for s in (-1, 1): f.eye(s * 1.15, 10.7, 0.42, 0.62, color="#5b4d47")
    m.finish(root); g = D("Glow"); g.cyl(0.72, 1.95, T(0, 5.2, 7.77), r2=0.85, seg=8, color="amber", mat="M_glow"); e = Face(g, 14.5, 4.3, 0.9, out=0.1)
    for s in (-1, 1): e.eye(s * 1.15, 10.7, 0.46, 0.66, color="#ffe28a", mat="M_glow")
    g.finish(root)

# ================================================================ the front
def pole_flag(name, cloth, trim, foe):
    m = D(name); M = T(ry=6 if foe else 0); pole = DARK2 if foe else "wood_dark"; m.lump((0, 0, 0), (0.5, 0.5, 0.35), n=9, bevel=0.06, color=DARK2 if foe else "stone")
    m.box(0.22, 0.22, 6.2, M @ T(z=-0.4), bevel=0.04, color=pole); m.box(2.3, 0.18, 0.18, M @ T(0.9, 0, 5.3), color=pole)
    pts = [(0, 0), (1.8, 0), (1.8, -2.9), (1.35, -2.3), (0.9, -3.4), (0.45, -2.5), (0, -3.1)] if foe else [(0, 0), (1.8, 0), (1.8, -2.6), (0.9, -3.2), (0, -2.6)]
    m.poly(pts, 0.09, M @ T(0.15, -0.045, 5.3), color=cloth); m.poly([(0, 0), (1.8, 0), (1.8, -0.35), (0, -0.35)], 0.13, M @ T(0.15, -0.065, 5.3), color=trim)
    for s in (-1, 1):
        if foe:
            m.ball(1, M @ T(1.05, s * 0.05, 4.1, s=(0.5, 0.07, 0.46)), seg=8, rings=5, color=BONE); m.box(0.5, 0.12, 0.35, M @ T(1.05, s * 0.05, 3.45), color=BONE)
            for e in (-0.19, 0.19): m.ball(0.12, M @ T(1.05 + e, s * 0.11, 4.08), seg=6, rings=4, color=DARK2)
        else:
            m.box(0.75, 0.1, 0.6, M @ T(1.05, s * 0.05, 3.5), color="white"); m.poly([(-0.6, 0), (0.6, 0), (0, 0.55)], 0.1, M @ T(1.05, s * 0.05 - 0.05, 4.1), color="roof")
    m.ball(0.24, M @ T(z=5.9), seg=7, rings=5, color=HOT if foe else "gold", mat="M_glow" if foe else "M_metal"); m.finish()
def flag_home(): pole_flag("flag_home", "lime_dark", "gold", False)
def flag_foe(): pole_flag("flag_foe", "crimson_dark", "crimson", True)
def thorn(name, arms, seed):
    m = D(name, seed)
    for (a, L, h, r) in arms:
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); P = smooth([(0, 0, -0.3), (c * L * 0.3, s * L * 0.3, h), (c * L * 0.75, s * L * 0.75, h * 0.75), (c * L, s * L, h * 0.15), (c * L * 0.9, s * L * 0.9 + 0.3, 0.05)], 2)
        m.tube(P, r, r_end=0.05, sides=5, color=DARK, shade=0.3)
        for p in P[2:-2:2]: m.cyl(r * 0.55, r * 3.0, Matrix.Translation(p) @ T(rx=m.r.uniform(-35, 35), ry=m.r.uniform(-35, 35)), r2=0.01, seg=4, color=FLESH)
    m.dot((0, 0, 0.1), (0.55, 0.55, 0.4), seg=7, rings=5, color=FLESH); m.dot((0, 0, 0.45), 0.24, seg=6, rings=4, color=HOT, mat="M_glow"); m.finish()
def thorn_a(): thorn("thorn_a", ((20, 2.6, 2.2, 0.3), (150, 2.2, 1.6, 0.26), (265, 2.4, 2.7, 0.28)), 1)
def thorn_b(): thorn("thorn_b", ((0, 2.6, 0.5, 0.22), (80, 2.0, 0.35, 0.2), (170, 2.8, 0.45, 0.22), (260, 2.1, 0.4, 0.2)), 2)
def ash_heap():
    m = D("ash_heap"); m.lump((0, 0, 0), (1.7, 1.4, 0.6), n=12, bevel=0.12, color="#4a4048", shade=0.3, top="#8d8188"); m.lump((1.2, 0.6, 0), (0.8, 0.7, 0.4), n=9, bevel=0.08, color="#3b323a", top="#7a6f76")
    for x, y in ((0.2, 0.9), (-0.8, 0.4), (0.9, -0.5)): m.dot((x, y, 0.32), (0.22, 0.16, 0.12), seg=6, rings=4, color="lava", mat="M_glow")
    m.finish()
def bloom():
    """What comes back when the land is yours."""
    m = D("bloom", 5); m.puff((0, 0, 0.05), (1.2, 1.0, 0.35), seg=8, rings=4, color="leaf", hi="leaf_light")
    for i in range(9):
        a = i * 2.4; r = 0.25 + 0.1 * i; x, y = math.cos(a) * r, math.sin(a) * r * 0.85; h = 0.55 + 0.25 * m.r.random()
        m.beam((x, y, 0.1), (x, y, h), 0.05, color="leaf_dark", bevel=0); m.dot((x, y, h), (0.19, 0.19, 0.1), seg=6, rings=3, color=("white", "pink", "yellow", "red", LILAC)[i % 5]); m.dot((x, y, h + 0.09), 0.07, seg=5, rings=3, color="gold")
    m.finish()

# ================================================================ the village
def stall(name, a, b, goods):
    m = D(name)
    for x in (-1.5, 1.5): m.b((x, -0.9, 1.35), (0.18, 0.18, 2.9), color="wood_dark"); m.b((x, 0.9, 1.1), (0.18, 0.18, 2.4), color="wood_dark")
    m.b((0, 0.7, 0.55), (3.2, 0.9, 1.1), 0.05, color="wood", shade=0.3); m.b((0, 0.72, 1.12), (3.5, 1.1, 0.14), color="wood_light")
    for i in range(6): x = -1.75 + (i + 0.5) * 3.5 / 6; c = a if i % 2 else b; m.box(3.5 / 6, 2.6, 0.12, T(x, 0.1, 2.55, rx=-13), color=c); m.poly([(-0.29, 0), (0.29, 0), (0.29, -0.3), (0, -0.48), (-0.29, -0.3)], 0.08, T(x, 1.36, 2.28), color=c)
    for i in range(3):
        x = -1.1 + i * 1.1; m.b((x, 0.72, 1.3), (0.85, 0.7, 0.24), 0.03, color="plank")
        for k in range(5): m.dot((x - 0.26 + (k % 3) * 0.26, 0.58 + (k // 3) * 0.26, 1.47), 0.15, seg=6, rings=4, color=goods[i])
    m.finish()
def stall_a(): stall("stall_a", "red", "white", ("red", "orange", "lime"))
def stall_b(): stall("stall_b", "blue", "white", ("gold", "pink", "purple"))
def bunting():
    m = D("bunting"); z = lambda x: 3.7 - 0.9 * (1 - (x / 4) ** 2)
    for s in (-1, 1): m.b((s * 4, 0, 1.75), (0.2, 0.2, 4.3), color="wood_dark", shade=0.2); m.dot((s * 4, 0, 3.98), 0.2, seg=7, rings=5, color="gold")
    m.tube([(-4 + i, 0, z(-4 + i)) for i in range(9)], 0.045, sides=4, color="rope")
    for i in range(11): x = -3.6 + i * 0.72; m.poly([(-0.27, 0), (0.27, 0), (0, -0.62)], 0.05, T(x, -0.025, z(x)), color=("red", "gold", "lime", "blue", "pink")[i % 5])
    m.finish()
def banner():
    m = D("banner"); m.lump((0, 0, 0), (0.4, 0.4, 0.25), n=9, bevel=0.05, color="stone"); m.b((0, 0, 2.4), (0.2, 0.2, 5.2), color="wood_dark"); m.b((0, 0.14, 4.6), (1.7, 0.14, 0.14), color="wood_light")
    m.poly([(-0.7, 0), (0.7, 0), (0.7, -2.5), (0, -3.1), (-0.7, -2.5)], 0.08, T(0, 0.12, 4.55), color="red"); m.poly([(-0.7, 0), (0.7, 0), (0.7, -0.3), (-0.7, -0.3)], 0.12, T(0, 0.1, 4.55), color="gold")
    heart(m, 0.46, T(0, 0.16, 3.15, s=(1, 0.4, 1)), color="white", hi="white", mat="M_vcol", n=14)
    m.dot((0, 0, 5.1), 0.22, seg=7, rings=5, color="gold"); m.finish()
def planter():
    m = D("planter"); m.cyl(0.62, 0.62, r2=0.72, seg=8, color="wood", shade=0.3); m.torus(0.7, 0.07, T(z=0.5), seg=8, sides=4, color="gun")
    m.puff((0, 0, 0.78), (0.66, 0.62, 0.36), seg=8, rings=4, color="leaf", hi="leaf_light")
    for i in range(7): a = i * 0.9; m.dot((math.cos(a) * 0.42, math.sin(a) * 0.42, 1.02 + 0.06 * (i % 2)), 0.15, seg=6, rings=4, color=("red", "yellow", "pink")[i % 3])
    m.finish()
def bench():
    m = D("bench")
    for x in (-0.75, 0.75): m.b((x, 0, 0.22), (0.18, 0.6, 0.6), color="stone")
    for y in (-0.18, 0.12): m.b((0, y, 0.55), (2.0, 0.26, 0.1), color="wood_light")
    m.b((0, -0.34, 0.95), (2.0, 0.1, 0.36), color="wood", rot=(10, 0, 0)); m.finish()
def fountain():
    m = D("fountain"); m.lathe([(0, -0.3), (2.0, -0.3), (2.1, 0.5), (2.0, 0.65), (1.75, 0.65), (1.7, 0.35)], seg=14, color="stone", shade=0.3)
    m.cyl(1.72, 0.06, T(z=0.38), seg=14, color="#4fb3e0"); m.cyl(0.4, 1.5, r2=0.28, seg=8, color="stone"); m.lathe([(0, 1.4), (0.5, 1.45), (0.95, 1.75), (0.88, 1.8), (0, 1.7)], seg=12, color="stone")
    m.lathe(bean_profile(1.0, 0.33, 1.75), seg=10, color="#c9bfae", shade=0.2)
    for i in range(6): a = i * math.pi / 3; m.tube([(math.cos(a) * 0.85, math.sin(a) * 0.85, 1.75), (math.cos(a) * 1.15, math.sin(a) * 1.15, 1.6), (math.cos(a) * 1.35, math.sin(a) * 1.35, 0.42)], 0.09, r_end=0.13, sides=5, color="ice")
    m.finish()
def statue_gold():
    m = D("statue_gold"); m.b((0, 0, 0.6), (2.6, 2.6, 1.8), 0.15, color="stone", shade=0.3); m.b((0, 0, 1.55), (2.9, 2.9, 0.3), 0.08, color="#c9bfae"); G = dict(color="gold", mat="M_metal")
    m.lathe(bean_profile(2.9, 1.0, 1.75), seg=14, shade=0.2, **G); f = Face(m, 2.9, 1.0, 1.75, out=0.03)
    for s in (-1, 1): f.eye(s * 0.3, 3.75, 0.11, 0.17, color="#7a4c12"); m.dot((s * 0.45, 0.3, 1.85), (0.35, 0.48, 0.2), seg=8, rings=4, **G)
    f.smile(0, 3.4, 0.24, 0.12, color="#7a4c12"); m.dot((-1.0, 0.2, 3.0), (0.26, 0.28, 0.5), rot=(0, 20, 0), seg=8, rings=5, **G); m.tube([(0.85, 0.1, 3.2), (1.3, 0.2, 4.0), (1.35, 0.2, 4.6)], 0.26, r_end=0.2, sides=7, **G)
    m.beam((1.35, 0.2, 4.2), (1.35, 0.2, 6.4), 0.13, color="wood_dark"); m.poly([(0, 0), (1.5, -0.4), (0, -0.95)], 0.08, T(1.4, 0.16, 6.3), color="red"); m.finish()
def villager(name, k, shirt, hat, hatc):
    """Bean folk in work clothes. Arms are their own parts, so they can be thrown in the air."""
    m = D(name); h, r = 1.35 * k, 0.45 * k; m.lathe(bean_profile(h, r, 0.12), seg=12, color="bean", shade=0.18)
    m.lathe([(x + 0.02, z) for x, z in bean_profile(h, r, 0.12) if 0.12 + h * 0.05 <= z <= 0.12 + h * 0.55], seg=12, color=shirt, shade=0.2)
    f = Face(m, h, r, 0.12)
    for s in (-1, 1): f.eye(s * 0.15 * k, 0.12 + h * 0.74, 0.05 * k, 0.075 * k); m.dot((s * 0.2 * k, 0.05, 0.08), (0.16 * k, 0.22 * k, 0.1), seg=7, rings=4, color="leather")
    f.smile(0, 0.12 + h * 0.65, 0.1 * k, 0.06 * k)
    for i, s in ((1, -1), (2, 1)): m.dot((s * (r + 0.05), 0.03, 0.12 + h * 0.40), (0.1 * k, 0.12 * k, 0.22 * k), rot=(0, -s * 14, 0), seg=7, rings=5, color="bean", part=i)
    z = 0.12 + h * 0.9
    if hat == "straw": m.cyl(0.55 * k, 0.05, T(z=z, rx=-6), seg=10, color=hatc); m.lathe([(0.29 * k, 0), (0.25 * k, 0.2 * k), (0, 0.25 * k)], T(z=z, rx=-6), seg=9, color=hatc)
    elif hat == "scarf": m.lathe([(r * 0.90, h * 0.86), (r * 0.78, h * 0.97), (r * 0.42, h * 1.08), (0, h * 1.13)], T(0, -0.03, 0), seg=10, color=hatc); m.dot((0, -r * 0.8, h * 0.84), (0.12, 0.12, 0.14), seg=6, rings=4, color=hatc)
    else: m.ball(0.34 * k, T(z=z - 0.02, s=(1, 1, 0.7)), seg=9, rings=5, color=hatc); m.box(0.4 * k, 0.3 * k, 0.05, T(0, 0.34 * k, z), bevel=0.02, color=hatc)
    m.finish()
def villager_a(): villager("villager_a", 1.0, "#4f8a8a", "straw", "yellow")
def villager_b(): villager("villager_b", 0.95, "#c9574a", "scarf", "white")
def villager_c(): villager("villager_c", 0.68, "gold", "cap", "blue")

GROUPS = {"far": ([far_pine, far_round, far_dead, spire_a, spire_b], 5, 15.0), "wall": ([vine, vine_dead, cliff_house_a, cliff_house_b, watchpost], 5, 10.0),
    "spans": ([span_rope, span_rail, span_bones], 1, 36.0), "statue": ([guardian], 1, 22.0),
    "front": ([flag_home, flag_foe, thorn_a, thorn_b, ash_heap, bloom], 6, 6.5),
    "town": ([stall_a, stall_b, bunting, banner, planter, bench, fountain, statue_gold, villager_a, villager_b, villager_c], 6, 8.0)}
if __name__ == "__main__":
    args = [a for a in argv() if not a.startswith("--")]
    for g, (fs, cols, cell) in GROUPS.items():
        hit = [f for f in fs if not args or g in args or f.__name__ in args]
        for f in hit: reset(); f(); export("props/" + f.__name__)
        if hit and "--nosheet" not in argv(): sheet(["props/" + f.__name__ for f in fs], os.path.join(ROOT, "shots", "canyon_%s.png" % g), cols=cols, cell=cell, size=(1500, 800), yaw=8 if g == "spans" else 25, pitch=10)
