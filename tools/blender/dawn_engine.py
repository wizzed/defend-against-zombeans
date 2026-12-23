"""The Dawn Engine: the village builds its own sun, in five stages. -> assets/meshes/buildings/dawn_engine_l1..5.glb
Pieces driven by scripts/systems/dawn_engine.gd: Yaw (turns), Pitch (tilts), Halo (spins about its forward axis),
Petals (scaled open), Muzzle (where the beam starts), Spin/Spin2 (gears), Glow (pulses), Top.
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
import random
HUB = 14.6          # Height of the sun's axle.
R = 3.5             # Radius of the sun disc.

def cog(m, r, h, n, at, color, mat="M_metal"):
    m.cyl(r, h, at, seg=max(12, n), color=color, mat=mat)
    for i in range(n):
        a = 2 * math.pi * i / n
        m.box(r * .34, r * .3, h, at @ T(math.cos(a) * r * 1.08, math.sin(a) * r * 1.08, 0, rz=math.degrees(a)), color=color, mat=mat)

def plinth(m, l):
    m.cyl(4.9, 1.7, T(z=-.7), r2=4.5, seg=12, bevel=.18, color="stone", shade=.45)
    m.cyl(4.25, .8, T(z=.95), r2=4.0, seg=12, bevel=.12, color="stone_dark", shade=.3)
    for i in range(12):
        a = 2 * math.pi * i / 12 + .26; c, s = math.cos(a), math.sin(a)
        m.box(1.0, .55, .8, T(c * 4.62, s * 4.62, -.05, rz=math.degrees(a) + 90), bevel=.1, color="plaster" if i % 2 else "stone_dark", shade=.2)
    # The door the crew uses, on the village side.
    m.box(1.9, .5, 2.1, T(0, -4.3, .0), bevel=.12, color="wood_dark"); m.box(1.4, .3, 1.7, T(0, -4.55, .05), bevel=.1, color="red"); m.ball(.1, T(.45, -4.75, .9), seg=6, rings=4, color="gold")
    if l >= 3:  # Buttresses with brass feet: it has to hold a sun.
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2; c, s = math.cos(a), math.sin(a)
            m.tube([(c * 5.0, s * 5.0, -.5), (c * 4.6, s * 4.6, 2.2), (c * 3.3, s * 3.3, 5.6), (c * 2.4, s * 2.4, 8.4)], .55, r_end=.34, sides=7, color="metal_dark", mat="M_metal", shade=.2)
            m.ball(.8, T(c * 4.95, s * 4.95, -.1, s=(1, 1, .8)), seg=8, rings=6, color="brass", mat="M_metal")

def scaffold(m, h, lift=0.0):
    for sx in (-1, 1):
        for sy in (-1, 1): m.box(.22, .22, h, T(sx * 3.5, sy * 3.5, .4, rz=sx * sy * 2), color="wood", shade=.2)
    k = 2.6
    while k < h:
        for s in (-1, 1):
            m.box(7.5, .2, .2, T(0, s * 3.5, k), color="wood_light"); m.box(.2, 7.5, .2, T(s * 3.5, 0, k), color="wood_light")
            m.box(7.3, .16, .16, T(0, s * 3.62, k - 1.2, ry=19 * s), color="wood"); m.box(1.0, 7.0, .1, T(s * 3.1, 0, k + .15), color="plank")
        k += 2.7

def crane(m, z):
    m.tube([(2.9, -2.9, .5), (2.9, -2.9, z)], .2, sides=6, color="wood_dark"); m.tube([(2.9, -2.9, z - .3), (-.9, .6, z + 1.8)], .16, sides=6, color="wood")
    m.tube([(-.8, .5, z + 1.7), (-.8, .5, z - 1.2)], .05, sides=4, color="rope"); m.box(1.2, 1.2, .8, T(-.8, .5, z - 2.0, rz=20), bevel=.12, color="brass", mat="M_metal")

def tower(m, l):
    m.cyl(3.1, 3.4, T(z=1.7), r2=2.75, seg=12, bevel=.1, color="plaster", shade=.35)
    for i in range(6):
        a = i * math.pi / 3 + .5; m.box(.45, .3, 3.3, T(math.cos(a) * 2.95, math.sin(a) * 2.95, 1.75, rz=math.degrees(a) + 90, rx=0), color="wood_dark")
    m.cyl(3.2, .45, T(z=4.9), seg=12, bevel=.08, color="brass", mat="M_metal")
    m.cyl(2.55, 2.9, T(z=5.3), r2=2.15, seg=12, color="red", shade=.3)
    # A boiler belly with a warm window either side.
    for s in (-1, 1): m.ball(.75, T(s * 2.45, 0, 6.6, s=(.5, 1, 1)), seg=10, rings=6, color="gold" if l < 5 else "orange", mat="M_vcol" if l < 5 else "M_glow", emit=1.0 if l == 5 else 0)
    m.cyl(2.45, .4, T(z=8.1), seg=12, bevel=.08, color="brass", mat="M_metal")
    if l >= 3:
        m.cyl(1.9, 2.3, T(z=8.5), r2=1.5, seg=10, color="metal_dark", mat="M_metal", shade=.2); m.cyl(2.0, .4, T(z=10.6), seg=12, bevel=.08, color="brass", mat="M_metal")
        # Organ of horns facing the hill: the answer to the Siren.
        for i, (x, z, r) in enumerate(((-2.2, 6.0, .62), (2.2, 6.0, .62), (-1.15, 7.3, .5), (1.15, 7.3, .5), (0, 6.0, .85))):
            m.tube([(x * .7, 1.6, z - .8), (x, 2.9, z - .4), (x * 1.08, 4.0, z)], .2, r_end=.3, sides=8, color="brass", mat="M_metal")
            m.lathe([(.28, 0), (r * .6, .5), (r, .9), (r * 1.06, .95), (r * .75, .9), (0, .25)], T(x * 1.08, 3.9, z, rx=-86), seg=12, color="gold", mat="M_metal")

def gears(root, l):
    for i, (x, r, z) in enumerate(((3.05, 1.25, 3.3), (-3.05, 1.0, 3.0))):
        o = empty("Mount%d" % i, root, (x, .5, z)); o.rotation_euler = (0, math.radians(90 if x > 0 else -90), 0)
        g = Mesh("Spin" if i == 0 else "Spin2"); cog(g, r, .34, 10, T(z=-.1), "gold" if i == 0 else "orange"); g.cyl(r * .35, .5, T(z=-.1), seg=8, color="metal_dark"); g.finish(o)

def head(root, l):
    """The cradle turns, the sun tilts inside it."""
    yaw = empty("Yaw", root, (0, 0, HUB - 3.6)); c = Mesh("Cradle")
    c.cyl(1.75, .6, T(z=0), seg=14, bevel=.1, color="metal_dark", mat="M_metal")
    for s in (-1, 1):
        c.tube([(s * 1.2, 0, .3), (s * 3.3, -.2, .9), (s * 4.35, -.2, 2.3), (s * 4.25, 0, 3.6)], .42, r_end=.36, sides=8, color="metal", mat="M_metal"); c.cyl(.62, .8, T(s * 3.85, 0, 3.6, ry=s * 90), seg=10, bevel=.08, color="brass", mat="M_metal")
    c.finish(yaw)
    if l < 4: return
    pit = empty("Pitch", yaw, (0, 0, 3.6)); d = Mesh("Sun"); lit = l == 5
    face = T(rx=-90)    # Lathe axis along +Y: the sun looks at the hill.
    d.lathe([(0, -1.5), (1.4, -1.35), (2.7, -.8), (R, -.1), (R, .35), (R * .93, .5)], face, seg=24, color="brass", mat="M_metal")
    d.lathe([(R * .93, .5), (R * .8, .62), (R * .5, .8), (0, .92)], face, seg=24, color="gold" if lit else "#9b7a3e", mat="M_glow" if lit else "M_metal", emit=1.0 if lit else 0)
    for i in range(12): d.ball(.2, T(math.cos(i * math.pi / 6) * R * .97, .45, math.sin(i * math.pi / 6) * R * .97), seg=6, rings=4, color="metal_light", mat="M_metal")
    # Its face: stern, kind, done with being hunted.
    for s in (-1, 1):
        d.ball(.44, T(s * 1.12, .78, .45, s=(.8, .35, 1.15)), seg=10, rings=6, color="ink"); d.ball(.13, T(s * 1.12 + .13, .96, .72), seg=6, rings=4, color="white")
        d.tube([(s * .55, .98, 1.02), (s * 1.1, .92, 1.32), (s * 1.75, .8, 1.5)], .13, sides=6, color="ink"); d.ball(.42, T(s * 1.9, .55, -.5, s=(1, .3, .7)), seg=8, rings=5, color="mouth")
    d.tube([(-1.0, .86, -.8), (-.5, .93, -1.08), (0, .96, -1.16), (.5, .93, -1.08), (1.0, .86, -.8)], .13, sides=6, color="ink")
    d.finish(pit); empty("Muzzle", pit, (0, 2.0, 0))
    p = Mesh("Petals"); n = 14
    for i in range(n):
        a = 360 * i / n; big = i % 2 == 0; L = (3.0 if big else 2.2); w = .72 if big else .55
        out = [(-w * .7, 0), (w * .7, 0), (w, L * .45), (0, L), (-w, L * .45)]
        m2 = T(ry=a) @ T(0, .05, R - .1, rx=0 if lit else 58)
        p.poly(out, .22, m2, color=("yellow" if big else "orange") if lit else ("brass" if big else "metal"), mat="M_glow" if lit else "M_metal", emit=.8 if lit else 0)
    p.finish(pit)
    if lit:
        h = Mesh("Halo"); h.torus(6.9, .16, T(0, -.7, 0, rx=90), seg=40, sides=6, color="gold", mat="M_metal")
        for i in range(8):
            a = i * math.pi / 4; h.ball(.42, T(math.cos(a) * 6.9, -.7, math.sin(a) * 6.9), seg=8, rings=6, color="yellow", mat="M_glow", emit=1.0)
            h.tube([(math.cos(a) * 3.4, -.8, math.sin(a) * 3.4), (math.cos(a) * 6.9, -.7, math.sin(a) * 6.9)], .07, sides=5, color="brass", mat="M_metal")
        h.finish(pit)

def dress(m, l):
    random.seed(l)
    for i in range(5 if l < 5 else 2):
        a = random.uniform(-2.6, -.6); r = random.uniform(5.3, 5.9); m.box(.8, .8, .7, T(math.cos(a) * r, math.sin(a) * r, -.1, rz=random.uniform(0, 90)), bevel=.08, color=("wood", "plank", "brass")[i % 3])
    if l >= 4:  # Bunting: the whole village came to see.
        for s in (-1, 1):
            for i in range(7):
                t = i / 6; x = s * (3.2 + t * 1.8); z = 5.0 - 4.2 * t - math.sin(t * math.pi) * .8; m.poly([(-.22, 0), (.22, 0), (0, -.5)], .05, T(x, -3.0 - t * .8, z, rz=s * 20), color=("red", "gold", "white", "blue")[i % 4])

def engine(l):
    reset(); root = empty("DawnEngine"); m = Mesh("Base"); plinth(m, l)
    if l == 1: scaffold(m, 5.6); crane(m, 7.4); m.cyl(2.2, .5, T(z=1.75), seg=12, color="metal_dark", mat="M_metal")
    else: tower(m, l)
    if l == 2: scaffold(m, 11.4); crane(m, 12.4)
    if l == 3: crane(m, 14.0)
    dress(m, l); m.finish(root)
    if l >= 2: gears(root, l)
    if l >= 3: head(root, l)
    if l == 5:
        g = Mesh("Glow"); g.torus(2.62, .16, T(z=8.75), seg=20, sides=6, color="yellow", mat="M_glow", emit=1.0); g.torus(4.35, .14, T(z=1.05), seg=24, sides=6, color="orange", mat="M_glow", emit=1.0); g.finish(root)
    empty("Top", root, (0, 0, HUB if l >= 4 else [0, 6, 11, 12][l])); export("buildings/dawn_engine_l%d" % l)

def saw():
    """Thrown by the Mega Meat-Grinder: stands upright, rolls along +Y, spins about X."""
    reset(); m = Mesh("Saw"); f = T(ry=90)
    m.cyl(2.2, .3, f @ T(z=-.15), seg=20, bevel=.05, color="metal_light", mat="M_metal"); m.cyl(1.3, .5, f @ T(z=-.25), seg=14, bevel=.08, color="red"); m.cyl(.5, .8, f @ T(z=-.4), seg=10, bevel=.08, color="gold", mat="M_metal")
    for i in range(14):
        m.poly([(-.5, 0), (.5, 0), (.62, .95)], .26, T(rx=0) @ Matrix.Rotation(2 * math.pi * i / 14, 4, "X") @ T(.13, 0, 2.05, rz=90), color="orange" if i % 2 else "metal", mat="M_metal")
    m.finish(); export("props/mega_saw")

saw()
for l in range(1, 6): engine(l)
sheet(["buildings/dawn_engine_l%d" % l for l in range(1, 6)], os.path.join(ROOT, "shots", "dawn_engine.png"), cols=5, cell=16, size=(1900, 800), yaw=-28, pitch=10)
