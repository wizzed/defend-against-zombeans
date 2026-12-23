"""Everything in the valley that is not a building or a creature.
  blender -b --factory-startup -P tools/blender/props.py -- [ids...] [--nosheet]

Each prop is ONE mesh at the origin (safe for ModelLib.mesh and MultiMesh), except the salvage nodes that
need a living part: core_fissure and titan_altar keep it in a `Glow` child so code can pulse or remove it.
Fronts face +Y. Roots go 0.3 m or more below ground so slopes never show a gap.
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from weapons import *
import random

BARK, BARK_D, MOSS, SAND, CONC = "#8a5d3b", "#5d3d2b", "#7fae4a", "#cdb58c", "#bdb4a8"
SCORCH, SCORCH_D, BONE, BONE_D = "#7d6877", "#54434f", "#f3e6c8", "#d3bd94"

def mix(a, b, t):
    a, b = (lin(c) if isinstance(c, str) else c for c in (a, b)); return tuple(a[i] + (b[i] - a[i]) * t for i in range(3)) + (1.0,)

class D(W):
    """Prop kit: rocks, foliage, junk."""
    def __init__(self, name, seed=1):
        super().__init__(name); self.r = random.Random(name + str(seed))
    def hull(self, pts, bevel=0.1, m=Matrix(), top=None, lo=0.72, **k):
        """Chunky stone: convex hull of a point cloud, flats merged, edges rounded. top paints upward faces."""
        def make():
            vs = [self.bm.verts.new(p) for p in pts]
            g = bmesh.ops.convex_hull(self.bm, input=vs)
            dead = {v for key in ("geom_interior", "geom_unused") for v in g[key] if isinstance(v, bmesh.types.BMVert)}
            bmesh.ops.delete(self.bm, geom=list(dead), context="VERTS")
            vs = [v for v in vs if v.is_valid]; es = list({e for v in vs for e in v.link_edges})
            bmesh.ops.dissolve_limit(self.bm, angle_limit=math.radians(14), verts=vs, edges=es)
            vs = [v for v in vs if v.is_valid]; es = list({e for v in vs for e in v.link_edges})
            if bevel: bmesh.ops.bevel(self.bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
        f = self._add(make, m, **self._kw(k, True))
        if top: self.tint(f, top, lo)
        return f
    def tint(self, faces, color, lo=0.6, hi=0.12):
        """Grass, moss, snow, soot: recolor faces that look up."""
        c = lin(color) if isinstance(color, str) else color
        for f in faces:
            f.normal_update()
            t = min(1.0, max(0.0, (f.normal.z - lo) / hi))
            if t:
                for l in f.loops: l[self.col] = mix(tuple(l[self.col]), c, t)
    def lump(self, c, s, jit=0.18, n=14, bevel=0.12, **k):
        """Random boulder by center and radii."""
        pts = []
        for i in range(n):
            z = 1 - 2 * (i + 0.5) / n; a = i * 2.399 + self.r.uniform(-0.3, 0.3); q = math.sqrt(1 - z * z); j = 1 + self.r.uniform(-jit, jit)
            pts.append((c[0] + s[0] * q * math.cos(a) * j, c[1] + s[1] * q * math.sin(a) * j, c[2] + s[2] * z * j))
        return self.hull(pts, bevel, **k)
    def block(self, c, s, jit=0.12, bevel=0.1, taper=0.9, **k):
        """Roughly cubic stone by base center and size, corners pushed around."""
        pts = []
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (0, 1):
                    t = taper if z else 1
                    pts.append((c[0] + x * s[0] / 2 * t + self.r.uniform(-1, 1) * s[0] * jit, c[1] + y * s[1] / 2 * t + self.r.uniform(-1, 1) * s[1] * jit, c[2] + z * s[2] + self.r.uniform(-1, 1) * s[2] * jit * 0.6))
        return self.hull(pts, bevel, **k)
    def skirt(self, r, h, m, seg=10, color="leaf", tip="leaf_light", drop=0.16):
        """One tier of a storybook pine: a cone with a scalloped, drooping hem."""
        def make():
            rings = []
            for k, (q, z) in enumerate(((0.35, 0.16), (1.0, 0.0), (0.62, 0.36), (0.26, 0.74))):
                ring = []
                for i in range(seg):
                    a = 2 * math.pi * i / seg; odd = i % 2; rr = r * q * (0.84 if odd and k == 1 else 1); zz = z * h + (drop * h if odd and k == 1 else 0)
                    ring.append(self.bm.verts.new((rr * math.cos(a), rr * math.sin(a), zz)))
                rings.append(ring)
            t = self.bm.verts.new((0, 0, h))
            self.bm.faces.new(list(reversed(rings[0])))
            for a, b in zip(rings, rings[1:]):
                for i in range(seg): self.bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
            for i in range(seg): self.bm.faces.new((rings[-1][i], rings[-1][(i + 1) % seg], t))
        # Dark core, bright hem: reads as needles catching the sun.
        f = self._add(make, Matrix(), color=color, part=0, emit=0, mat="M_vcol", smooth=True); vs = {v for g in f for v in g.verts}
        for g in f:
            for l in g.loops:
                rr = math.hypot(l.vert.co.x, l.vert.co.y) / r
                l[self.col] = mix(color, tip, max(0, rr - 0.3) * 0.9) if g.normal.z > -0.2 else lin(color, 0.5)
        for v in vs: v.co = m @ v.co
    def puff(self, c, s, seg=9, rings=6, color="leaf", hi=None, **k):
        """Leaf ball, lighter on top."""
        f = self.dot(c, s, seg=seg, rings=rings, rot=(self.r.uniform(-20, 20), self.r.uniform(-20, 20), self.r.uniform(0, 90)), color=color, shade=k.pop("shade", 0.0), **k)
        zs = [v.co.z for g in f for v in g.verts]; a, b = min(zs), max(zs)
        for g in f:
            for l in g.loops: l[self.col] = mix(lin(color, 0.6), hi or color, (l.vert.co.z - a) / (b - a))
        return f
    def beam(self, a, b, w, d=None, color="wood", bevel=0.03, roll=0, **k):
        """Plank or girder between two points."""
        a, b = Vector(a), Vector(b); v = b - a
        q = v.to_track_quat("Z", "Y").to_matrix().to_4x4()
        return self.box(w, d or w, v.length, Matrix.Translation(a) @ q @ T(rz=roll), bevel=min(bevel, w * 0.4, (d or w) * 0.4), color=color, **k)
    def wheel(self, c, r, w=0.24, tire="black", hub="metal_light", rot=(0, 90, 0)):
        M = T(*c, *rot)
        self.lathe([(r * 0.5, -w * 0.4), (r * 0.9, -w / 2), (r, -w * 0.25), (r, w * 0.25), (r * 0.9, w / 2), (r * 0.5, w * 0.4)], M, seg=12, color=tire)
        for s in (-1, 1): self.cyl(r * 0.55, w * 0.2, M @ T(z=-w * 0.1 + s * w * 0.34), seg=8, color=hub)
    def gear(self, r, w, M, teeth=8, color="brass", mat="M_metal"):
        pts = []
        for i in range(teeth):
            for da, q in ((-0.34, 0.78), (-0.2, 1), (0.2, 1), (0.34, 0.78)):
                a = 2 * math.pi * (i + da) / teeth; pts.append((r * q * math.cos(a), r * q * math.sin(a)))
        self.poly(pts, w, M @ T(rx=0), color=color, mat=mat); self.cyl(r * 0.3, w * 1.4, M @ T(0, -w * 0.2, 0, rx=-90), seg=8, color="gun")
    def truss(self, a, b, w, n, color, r=0.12, brace=None):
        """Chunky square lattice between two points."""
        a, b = Vector(a), Vector(b); L = (b - a).length; M = Matrix.Translation(a) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4(); h = w / 2
        C = [Vector(c) for c in ((-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0))]
        for c in C: self.beam(M @ c, M @ (c + Vector((0, 0, L))), r * 2, color=color, bevel=0)
        for i in range(n):
            for j in range(4):
                p, q = C[j], C[(j + 1) % 4]
                if i % 2: p, q = q, p
                self.beam(M @ (p + Vector((0, 0, L * i / n))), M @ (q + Vector((0, 0, L * (i + 1) / n))), r * 1.3, color=brace or color, bevel=0)

def heart_pts(r, n=18):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n; out.append((r * 16 * math.sin(t) ** 3 / 17, r * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17))
    return out

def heart(m, r, M, color="heart", hi="pink", mat="M_glow", n=18):
    """Puffy heart, no edges to cut yourself on."""
    pts = heart_pts(r, n)
    def make():
        rings = [[m.bm.verts.new((x * q, y, z * q + r * 0.05)) for x, z in pts] for q, y in ((0.72, -r * 0.36), (1, -r * 0.14), (1, r * 0.14), (0.72, r * 0.36))]
        a, b = m.bm.verts.new((0, -r * 0.46, r * 0.1)), m.bm.verts.new((0, r * 0.46, r * 0.1))
        fs = []
        for p, q in zip(rings, rings[1:]):
            for i in range(n): fs.append(m.bm.faces.new((p[i], p[(i + 1) % n], q[(i + 1) % n], q[i])))
        for i in range(n): fs.append(m.bm.faces.new((a, rings[0][(i + 1) % n], rings[0][i]))); fs.append(m.bm.faces.new((b, rings[-1][i], rings[-1][(i + 1) % n])))
        bmesh.ops.recalc_face_normals(m.bm, faces=fs)
    f = m._add(make, M, **m._kw(dict(color=color, mat=mat), True))
    zs = [v.co.z for g in f for v in g.verts]; lo, up = min(zs), max(zs)
    for g in f:
        for l in g.loops: l[m.col] = mix(color, hi, max(0, (l.vert.co.z - lo) / (up - lo) - 0.55) * 1.1)

# ================================================================ projectiles and loot

def grenade():
    m = D("grenade"); m.cy(-0.12, 0.05, 0.085, seg=12, bevel=0.012, color="gold", mat="M_metal"); m.dot((0, 0.05, 0), (0.085, 0.12, 0.085), seg=12, rings=8, color="orange"); m.ring(-0.03, 0.086, 0.014, seg=12, color="gun"); m.finish()

def rocket():
    m = D("rocket")
    m.cy(-0.34, 0.2, 0.085, seg=12, color="white", shade=0.2); m.lathe([(0.088, 0), (0.08, 0.06), (0.055, 0.13), (0.02, 0.18), (0, 0.185)], T(0, 0.19, 0, rx=-90), seg=12, color="red")
    m.ring(0.19, 0.086, 0.012, seg=12, color="gun"); m.cy(-0.2, -0.13, 0.09, seg=12, color="red")
    for i in range(4): m.plate([(-0.2, 0.07), (-0.3, 0.19), (-0.42, 0.2), (-0.36, 0.07)], 0.024, bevel=0.006, m=T(ry=i * 90 + 45), color="red")
    for s in (-1, 1): m.dot((s * 0.035, 0.29, 0.045), (0.014, 0.02, 0.018), seg=6, rings=5, color="ink")
    m.cy(-0.4, -0.34, 0.05, r2=0.062, seg=10, color="gun"); m.lathe([(0, 0), (0.05, 0.02), (0.06, 0.07), (0.03, 0.16), (0, 0.26)], T(0, -0.39, 0, rx=90), seg=8, color="amber", mat="M_glow"); m.finish()

def shell():
    m = D("shell"); m.lathe([(0, 0), (0.12, 0), (0.15, 0.03), (0.15, 0.3), (0.13, 0.42), (0.075, 0.55), (0, 0.6)], T(0, -0.3, 0, rx=-90), seg=12, color="gun", mat="M_metal", shade=0.2)
    for y in (-0.22, -0.02): m.ring(y, 0.15, 0.018, seg=12, color="gold", mat="M_metal")
    m.lathe([(0.129, 0), (0.085, 0.11), (0, 0.18)], T(0, 0.125, 0, rx=-90), seg=12, color="red"); m.finish()

def acid_orb():
    m = D("acid_orb"); m.dot((0, 0, 0), (0.2, 0.22, 0.2), seg=10, rings=6, color="acid", mat="M_glow")
    for p, r in (((0.13, -0.1, 0.12), 0.09), ((-0.14, -0.12, 0.04), 0.075), ((0.03, -0.24, -0.06), 0.1), ((-0.03, -0.36, 0.02), 0.06), ((0.08, 0.1, -0.13), 0.07)): m.dot(p, r, seg=6, rings=4, color="acid", mat="M_glow")
    for p in ((0.06, 0.17, 0.09), (-0.08, 0.14, 0.12)): m.dot(p, 0.045, seg=6, rings=4, color="lime_dark")
    m.finish()

def coin_disc(m, M, r=0.3, w=0.09, seg=14, plain=False):
    if plain: return m.lathe([(0, 0), (r * 0.88, 0), (r, w * 0.22), (r, w * 0.78), (r * 0.88, w), (0, w)], M, seg=seg, color="gold", shade=0.25)
    m.lathe([(0, 0), (r * 0.7, 0), (r * 0.74, -0.012), (r * 0.94, -0.012), (r, w * 0.2), (r, w * 0.8), (r * 0.94, w + 0.012), (r * 0.74, w + 0.012), (r * 0.7, w), (0, w)], M, seg=seg, color="gold")

def coin():
    """Stands on edge, spins nicely, readable from 20 m. A Z for zombie, naturally."""
    m = D("coin"); coin_disc(m, T(0, -0.045, 0.34, rx=-90), 0.32)
    for s in (0, 180):
        for a, b in (((-0.1, 0.44), (0.1, 0.44)), ((-0.1, 0.44), (0.1, 0.24)), ((-0.1, 0.24), (0.1, 0.24))):
            q = [T(0, 0, 0, rz=s) @ Vector((x, 0.05, z)) for x, z in (a, b)]; m.beam(q[0], q[1], 0.06, 0.05, color="#a86c12", bevel=0)
    m.finish()

def coin_stack():
    m = D("coin_stack"); z = 0.012
    for i in range(5): coin_disc(m, T(m.r.uniform(-0.03, 0.03), m.r.uniform(-0.03, 0.03), z, rz=i * 17), 0.27, 0.1, 10, i < 4); z += 0.112
    z = 0.012
    for i in range(2): coin_disc(m, T(0.42 + 0.03 * i, 0.12, z), 0.24, 0.1, 10, i < 1); z += 0.112
    coin_disc(m, T(-0.3, 0.27, 0.05, rx=-62, rz=25), 0.24, 0.08, 10); m.finish()

def scrap():
    m = D("scrap"); m.gear(0.3, 0.1, T(0, -0.05, 0.34, ry=12), 7, "metal_light")
    m.cyl(0.13, 0.12, T(0.24, 0.08, 0.03, rx=8), seg=6, color="orange"); m.cyl(0.065, 0.16, T(0.24, 0.085, 0.01, rx=8), seg=6, color="black")
    m.beam((-0.34, 0.1, 0.05), (0.02, 0.2, 0.12), 0.09, color="blue", mat="M_metal"); m.finish()

def core():
    m = D("core")
    for i, (t, a, l, r) in enumerate(((0, 0, 0.8, 0.17), (28, 20, 0.52, 0.12), (30, 145, 0.55, 0.12), (26, 265, 0.46, 0.11))):
        m.lathe([(0, 0), (r * 0.8, l * 0.1), (r, l * 0.62), (0, l)], T(0, 0, 0.02, rz=a) @ T(rx=-t), seg=6, smooth=False, color=("#c86bff", "purple", "purple", "#d98bff")[i], mat="M_glow")
    m.lump((0, 0, 0.05), (0.24, 0.24, 0.12), bevel=0.03, n=10, color="purple_dark"); m.finish(angle=30)

def heart_loot():
    m = D("heart"); heart(m, 0.42, T(z=0.46)); m.torus(0.5, 0.03, T(z=0.42, rx=68, ry=16), seg=18, sides=5, color="gold", mat="M_metal"); m.finish()

# ================================================================ plants

def trunk(m, h, r, bend=(0, 0), color=BARK, r2=0.6):
    m.lathe([(r * 1.5, -0.4), (r * 1.35, 0.05), (r * 1.02, 0.35), (r * 0.9, h * 0.5), (r * r2, h)], seg=8, color=color, shade=0.35)

def pine(name, h, r, n, lean, c, tip):
    # Bare below: a zombie walks past the trunk, not behind the branches. Its top is as high as it ever was.
    m = D(name); trunk(m, h * 0.62, r * 0.17); z = h * (0.46 if h < 8 else 0.38); q = 1.0
    for i in range(n):
        t = i / (n - 1); rr = r * (1 - 0.62 * t); hh = (h - z) * (0.52 if i < n - 1 else 1.0)
        m.skirt(rr, hh, T(lean * z * 0.25 + m.r.uniform(-0.05, 0.05) * r, 0, z, rx=m.r.uniform(-4, 4), ry=lean * 6 + m.r.uniform(-4, 4), rz=m.r.uniform(0, 60)), seg=12 if i == 0 else 10, color=c, tip=tip); z += hh * 0.5
    m.finish()
def pine_a(): pine("pine_a", 7.0, 2.1, 4, 0.15, "leaf_dark", "leaf_light")
def pine_b(): pine("pine_b", 9.5, 2.0, 5, -0.2, "#2f6a4c", "#79bd77")
def pine_c(): pine("pine_c", 5.4, 1.6, 3, 0.4, "leaf", "#b4d96a")

def tree_round_a():
    m = D("tree_round_a"); trunk(m, 2.8, 0.34); m.tube([(0, 0, 1.7), (0.6, 0, 2.3), (0.95, 0.1, 3.0)], 0.17, r_end=0.1, color=BARK)
    for c, s in (((0, 0, 4.0), (1.75, 1.65, 1.45)), ((1.2, 0.25, 3.35), (1.05, 1.0, 0.9)), ((-1.2, -0.2, 3.5), (1.1, 1.05, 0.95)), ((0.2, -0.95, 3.4), (1.1, 0.95, 0.9)), ((-0.1, 0.95, 3.35), (1.05, 0.9, 0.85))): m.puff(c, s, color="leaf", hi="#a9d65c")
    for p in ((0.75, 1.35, 3.9), (-0.7, 1.6, 3.6), (1.95, 0.75, 3.5), (-1.55, 0.75, 3.75), (0.1, 1.55, 4.4)): m.dot(p, 0.16, seg=7, rings=5, color="red")
    m.finish()

def tree_round_b():
    m = D("tree_round_b"); trunk(m, 3.4, 0.3); m.tube([(0, 0, 2.2), (-0.55, 0, 2.8), (-1.0, 0, 3.4)], 0.15, r_end=0.09, color=BARK)
    for c, s in (((0.1, 0, 5.4), (1.2, 1.15, 1.2)), ((0, 0, 4.2), (1.6, 1.5, 1.1)), ((-1.2, 0.1, 3.75), (0.85, 0.8, 0.65)), ((1.05, 0.25, 3.7), (0.9, 0.85, 0.7))): m.puff(c, s, color="#e08a34", hi="#ffcf5a")
    m.finish()

def tree_dead_a():
    """Reaches for you a little."""
    m = D("tree_dead_a"); c = "#6f5a55"
    m.tube(smooth([(0, 0, -0.4), (0.05, 0, 0.8), (-0.15, 0, 2.0), (0.2, 0, 3.2), (0.1, 0, 4.4)], 2), 0.44, sides=8, r_end=0.12, color=c, shade=0.45)
    for pts, r in (([(-0.05, 0, 1.9), (-0.9, 0.1, 2.5), (-1.3, 0.1, 3.4), (-1.9, 0.1, 3.7)], 0.2), ([(0.15, 0, 2.7), (0.95, 0, 3.1), (1.5, -0.1, 4.0), (1.4, -0.1, 4.7)], 0.17), ([(-1.25, 0.1, 3.2), (-1.0, 0.1, 4.0), (-1.2, 0.1, 4.5)], 0.1), ([(1.1, 0, 3.3), (1.9, 0.1, 3.4), (2.2, 0.1, 3.0)], 0.09), ([(0.15, 0, 3.8), (-0.4, 0, 4.6), (-0.3, 0, 5.2)], 0.12)): m.tube(pts, r, sides=6, r_end=0.035, color=c)
    for x, z, s in ((-0.17, 1.42, 1), (0.15, 1.46, 1), (-0.02, 1.02, 1.5)): m.dot((x, 0.33, z), (0.09 * s, 0.07, 0.13), seg=8, rings=5, color="ink")
    for a in (20, 140, 250): m.tube([(0, 0, 0.35), (math.cos(math.radians(a)) * 0.6, math.sin(math.radians(a)) * 0.6, 0.06), (math.cos(math.radians(a)) * 0.95, math.sin(math.radians(a)) * 0.95, -0.2)], 0.2, sides=6, r_end=0.06, color=c)
    m.finish()

def tree_dead_b():
    m = D("tree_dead_b"); c = "#7d655a"
    m.lathe([(0.75, -0.4), (0.62, 0.1), (0.47, 0.6), (0.43, 1.5), (0.46, 2.2)], seg=9, color=c, shade=0.4); m.cyl(0.45, 0.05, T(z=2.15), seg=9, color="wood_light")
    for i in range(6): a = math.radians(i * 60 + 10); m.cyl(0.14, 0.35 + 0.3 * m.r.random(), T(math.cos(a) * 0.33, math.sin(a) * 0.33, 2.1), r2=0.02, seg=5, color=c)
    m.tube([(0.35, 0, 1.4), (0.95, 0, 1.7), (1.15, 0, 2.3)], 0.15, r_end=0.05, color=c); m.tube([(-0.35, 0, 1.7), (-0.85, 0.05, 1.85), (-1.05, 0.05, 1.6)], 0.12, r_end=0.05, color=c)
    m.dot((0, 0.4, 1.2), (0.17, 0.1, 0.26), seg=9, rings=6, color="ink")
    for x in (-0.06, 0.07): m.dot((x, 0.49, 1.26), 0.033, seg=6, rings=4, color="yellow", mat="M_glow")               # somebody lives here
    for z, a in ((0.55, 60), (0.8, 85), (0.5, 100)): m.cyl(0.17, 0.07, T(math.cos(math.radians(a - 60)) * 0.5, math.sin(math.radians(a - 60)) * 0.5, z), r2=0.1, seg=8, bevel=0.02, smooth=True, color="orange")
    m.finish()

def bush(name, blobs, c, hi, dots):
    m = D(name)
    for p, s in blobs: m.puff(p, s, seg=8, rings=5, color=c, hi=hi)
    for p, col in dots: m.dot(p, 0.075, seg=6, rings=4, color=col)
    m.finish()
def bush_a(): bush("bush_a", [((0, 0, 0.5), (0.75, 0.7, 0.68)), ((0.62, 0.1, 0.35), (0.52, 0.5, 0.48)), ((-0.6, 0.12, 0.3), (0.5, 0.48, 0.42))], "leaf", "leaf_light", [((0.15, 0.66, 0.68), "red"), ((-0.25, 0.63, 0.55), "red"), ((0.75, 0.55, 0.45), "red"), ((-0.65, 0.55, 0.42), "red"), ((0.0, 0.5, 1.0), "red")])
def bush_b(): bush("bush_b", [((-0.3, 0, 0.42), (0.6, 0.55, 0.55)), ((0.42, -0.05, 0.6), (0.6, 0.55, 0.75)), ((0.05, 0.38, 0.28), (0.5, 0.42, 0.36))], "leaf_dark", "#7dbb62", [((0.45, 0.45, 0.85), "pink"), ((-0.35, 0.5, 0.62), "pink"), ((0.12, 0.74, 0.42), "white"), ((0.7, 0.38, 0.6), "white")])

def blades(m, n, h, r, at=(0, 0), base="leaf_dark", tip="leaf_light", w=0.05):
    for i in range(n):
        a = 2 * math.pi * i / n + m.r.uniform(-0.3, 0.3); q = r * (0.25 + 0.75 * (i % 3) / 2); hh = h * m.r.uniform(0.7, 1.1); x, y = at[0] + q * math.cos(a), at[1] + q * math.sin(a); lean = 0.45 * hh
        def make():
            b = [m.bm.verts.new((x + w * math.cos(a + k), y + w * math.sin(a + k), -0.04)) for k in (0, 2.1, 4.2)]; t = m.bm.verts.new((x + lean * math.cos(a), y + lean * math.sin(a), hh))
            for j in range(3): m.bm.faces.new((b[j], b[(j + 1) % 3], t))
        for f in m._add(make, Matrix(), **m._kw(dict(color=base), True)):
            for l in f.loops: l[m.col] = lin(tip if l.vert.co.z > 0.05 else base)

def grass_tuft(): m = D("grass_tuft"); blades(m, 11, 0.42, 0.17, base="#5c9440", tip="#a8d65a"); m.finish()

def flower_a():
    """Daisies."""
    m = D("flower_a"); blades(m, 4, 0.2, 0.12)
    for x, y, h, s in ((0, 0, 0.5, 1), (0.22, 0.1, 0.36, 0.8), (-0.18, 0.12, 0.3, 0.75)):
        m.tube([(x * 0.5, y * 0.5, -0.03), (x, y, h)], 0.018, sides=4, color="leaf"); M = T(x, y, h, rx=-35, ry=x * 60)
        for i in range(6): m.box(0.085 * s, 0.13 * s, 0.03, M @ T(rz=i * 60) @ T(0, 0.1 * s, 0), bevel=0, color="white")
        m.ball(0.065 * s, M @ T(z=0.02, s=(1, 1, 0.7)), seg=7, rings=4, color="yellow")
    m.finish()

def flower_b():
    """Tulips that glow a little pink."""
    m = D("flower_b"); blades(m, 5, 0.32, 0.12)
    for x, y, h, c in ((0, 0, 0.52, "pink"), (0.2, 0.08, 0.4, "purple"), (-0.18, 0.1, 0.36, "orange")):
        m.tube([(x * 0.5, y * 0.5, -0.03), (x, y, h)], 0.018, sides=4, color="leaf"); m.lathe([(0, 0), (0.07, 0.02), (0.085, 0.08), (0.06, 0.15), (0.03, 0.11), (0, 0.1)], T(x, y, h - 0.02, ry=x * 50, rx=-10), seg=7, color=c)
    m.finish()

def mushroom_a():
    m = D("mushroom_a")
    for x, y, s in ((0, 0, 1), (0.42, 0.16, 0.55), (-0.32, 0.22, 0.42)):
        M = T(x, y, 0, ry=x * 18, s=s)
        m.lathe([(0.15, -0.1), (0.17, 0.05), (0.12, 0.3), (0.13, 0.42)], M, seg=9, color="white", shade=0.25); m.lathe([(0.1, 0.4), (0.32, 0.36), (0.36, 0.42), (0.3, 0.58), (0.17, 0.7), (0, 0.74)], M, seg=11, color="red", shade=0.15)
        for a, z, q in ((90, 0.6, 0.27), (30, 0.52, 0.32), (155, 0.53, 0.32), (250, 0.58, 0.28), (320, 0.63, 0.22))[:5 if s == 1 else 3]: m.ball(0.06, M @ T(math.cos(math.radians(a)) * q, math.sin(math.radians(a)) * q, z, s=(1, 1, 0.7)), seg=6, rings=4, color="white")
    for sx in (-1, 1): m.dot((sx * 0.05, 0.135, 0.24), (0.018, 0.012, 0.026), seg=6, rings=4, color="ink")
    m.tube([(-0.03, 0.142, 0.18), (0, 0.146, 0.168), (0.03, 0.142, 0.18)], 0.009, sides=4, color="ink"); m.finish()

# ================================================================ stone

def rock_a(): m = D("rock_a", 3); m.lump((0, 0, 0.45), (0.95, 0.8, 0.75), color="stone", shade=0.4, top="leaf_light", lo=0.8); m.lump((0.85, 0.35, 0.15), (0.4, 0.38, 0.35), n=10, bevel=0.07, color="stone", shade=0.4); m.finish()
def rock_b(): m = D("rock_b", 2); m.lump((-0.4, 0, 0.8), (1.5, 1.2, 1.3), bevel=0.18, color="#a99b8c", shade=0.45, top=MOSS); m.lump((1.2, 0.3, 0.4), (0.9, 0.8, 0.75), bevel=0.12, color="stone", shade=0.4, top=MOSS); m.lump((0.5, 1.15, 0.1), (0.45, 0.4, 0.35), n=10, bevel=0.07, color="#b5aa9e", shade=0.3); m.finish()
def rock_c():
    m = D("rock_c", 5); m.block((0, 0, -0.5), (1.9, 1.6, 2.4), bevel=0.2, color="stone", shade=0.4); m.block((0.15, -0.05, 1.7), (1.5, 1.3, 1.5), bevel=0.18, color="#b3a698", shade=0.25); m.block((-0.05, 0.05, 3.0), (1.75, 1.4, 0.7), bevel=0.16, taper=0.8, color="stone", shade=0.2, top=MOSS); m.lump((1.0, 0.6, 0.15), (0.6, 0.5, 0.5), n=10, color="stone_dark", shade=0.3); m.finish()
def rock_d():
    m = D("rock_d", 4)
    for x, y, h, w, t in ((0, 0, 2.3, 1.2, 8), (-0.95, 0.2, 1.5, 1.0, -14), (0.95, 0.25, 1.3, 0.9, 18), (0.2, 0.9, 0.7, 0.8, 4)): m.hull([T(x, y, -0.4, ry=t) @ Vector(p) for p in ((-w / 2, -w / 2, 0), (w / 2, -w / 2, 0), (w / 2, w / 2, 0), (-w / 2, w / 2, 0), (-w * 0.38, -w * 0.3, h * 0.85), (w * 0.35, -w * 0.35, h * 1.05), (w * 0.25, w * 0.3, h), (-w * 0.3, w * 0.33, h * 0.75))], 0.12, color="stone", shade=0.45, top=MOSS, lo=0.7)
    m.finish()

def bricks(m, x, y, z, seq, ry=0):
    """Loose blocks poking out of a wall, so a flat plate reads as masonry."""
    for dx, dz, w, c in seq: m.b((x + dx, y, z + dz), (w, 0.72, 0.34), 0.05, (0, m.r.uniform(-2, 2), 0), color=c)

def stone_ruin_a():
    """Corner of a chapel, window still standing."""
    m = D("stone_ruin_a"); Q = T(rz=90)
    wall = [(-2.4, -0.5), (2.4, -0.5), (2.4, 1.3), (1.9, 1.35), (1.85, 1.9), (1.3, 2.0), (1.25, 3.3), (0.75, 3.4), (0.4, 3.95), (-0.3, 3.8), (-0.75, 3.3), (-0.8, 2.75), (-1.35, 2.7), (-1.4, 4.4), (-1.9, 4.5), (-2.4, 4.1)]
    m.plate(wall, 0.6, bevel=0.07, m=Q, color="stone", shade=0.35)
    m.plate([(-2.3, -0.5), (-0.6, -0.5), (-0.65, 0.7), (-1.1, 0.75), (-1.15, 1.6), (-1.7, 1.7), (-1.75, 2.9), (-2.3, 3.0)], 0.6, x=2.1, bevel=0.07, color="#b3a698", shade=0.35)
    # Arched window: dark, framed in pale stone.
    arch = lambda r, z0: [(-r, z0), (r, z0)] + [(r * math.cos(a), 2.2 + r * math.sin(a)) for a in (0.0, 0.52, 1.05, 1.57, 2.09, 2.62, 3.14)]
    m.plate([(y + 0.25, z) for y, z in arch(0.62, 1.05)], 0.72, bevel=0.05, m=Q, color=SAND); m.plate([(y + 0.25, z) for y, z in arch(0.42, 1.2)], 0.76, bevel=0.0, m=Q, color=SCORCH_D)
    m.b((-0.25, 0, 1.75), (0.09, 0.8, 1.3), 0.02, color=SAND); m.b((-0.25, 0, 1.9), (0.9, 0.8, 0.09), 0.02, color=SAND)
    bricks(m, 0, 0, 0, [(1.7, 0.5, 0.7, "#8f8780"), (-1.7, 0.4, 0.65, "#c2b7a8"), (1.75, 2.6, 0.6, "#c2b7a8"), (-1.6, 1.15, 0.7, "#8f8780"), (-1.1, 0.75, 0.55, "stone_dark")])
    for x, y, s in ((-1.6, 1.0, 0.55), (0.6, 0.9, 0.4), (-0.6, 1.3, 0.35)): m.block((x, y, -0.15), (s * 1.3, s, s), bevel=0.05, color="stone", shade=0.3, top=MOSS)
    m.puff((1.75, 0.35, 0.2), (0.55, 0.4, 0.45), seg=8, rings=5, hi="leaf_light"); m.finish()

def stone_ruin_b():
    """Two columns, one lintel, one that gave up."""
    m = D("stone_ruin_b"); c = SAND
    m.block((0, 0, -0.5), (6.2, 2.2, 0.8), jit=0.02, bevel=0.1, color="stone", shade=0.3, top=MOSS, lo=0.9)
    for x, h in ((-1.9, 3.4), (0.6, 3.4), (2.4, 1.3)):
        m.b((x, 0, 0.42), (1.15, 1.15, 0.34), 0.06, color=c)
        for i in range(max(1, round(h / 1.1))): m.cyl(0.43, 1.04, T(x + m.r.uniform(-0.04, 0.04), 0, 0.58 + i * 1.06, rz=i * 13), r2=0.4, seg=10, bevel=0.05, smooth=True, color=c, shade=0.2)
        if h > 2: m.b((x, 0, 3.92), (1.15, 1.1, 0.3), 0.06, color=c)
    m.b((-0.65, 0, 4.32), (4.0, 1.0, 0.55), 0.09, (0, 2, 0), color="#c2b08a"); m.b((-1.3, 0, 4.75), (1.6, 0.9, 0.4), 0.08, (0, -5, 0), color="stone")
    m.cyl(0.42, 1.5, T(1.9, 1.7, 0.36, ry=90, rz=25), seg=10, bevel=0.05, smooth=True, color=c, shade=0.25); m.block((0.2, 1.6, -0.1), (0.7, 0.6, 0.5), bevel=0.06, color=c)
    m.puff((-1.95, 0.4, 4.15), (0.4, 0.3, 0.25), seg=7, rings=5, hi="leaf_light"); m.tube([(-2.3, 0.45, 4.1), (-2.36, 0.52, 3.2), (-2.25, 0.5, 2.3)], 0.07, sides=5, r_end=0.03, color="leaf"); m.finish()

def well():
    m = D("well"); m.lathe([(1.12, -0.4), (1.1, 0.75), (1.02, 0.85), (0.72, 0.85), (0.7, 0.35), (0, 0.35)], seg=14, color="stone", shade=0.3)
    m.lathe([(0.7, 0.5), (0, 0.51)], seg=14, color="blue_dark")
    for i in range(7): m.box(0.44, 0.2, 0.26, T(rz=i * 51.4) @ T(0, 1.04, 0.1 + 0.36 * (i % 2)), bevel=0.05, color=("#c2b7a8", "stone_dark", "#b3a698")[i % 3])
    for s in (-1, 1): m.b((s * 0.95, 0, 1.5), (0.18, 0.2, 1.9), 0.04, (0, s * -2, 0), color="wood"); m.b((0, s * 0.52, 2.7), (2.6, 1.4, 0.14), 0.05, (s * -38, 0, 0), color="roof", shade=0.2)
    m.b((0, 0, 3.12), (2.7, 0.22, 0.16), 0.05, color="roof_dark"); m.cyl(0.11, 1.9, T(-0.95, 0, 1.95, ry=90), seg=8, color="wood_dark"); m.cyl(0.18, 0.55, T(-0.27, 0, 1.95, ry=90), seg=9, color="rope")
    m.tube([(0.95, 0, 1.95), (1.25, 0, 1.95), (1.25, 0, 1.65), (1.45, 0, 1.65)], 0.05, color="metal_dark"); m.tube([(0.1, 0.1, 1.85), (0.1, 0.1, 1.35)], 0.03, sides=4, color="rope")
    m.cyl(0.17, 0.32, T(0.1, 0.1, 1.05), r2=0.22, seg=9, color="wood_light"); m.torus(0.21, 0.025, T(0.1, 0.1, 1.28), seg=9, sides=4, color="metal_dark"); m.finish()

def tombstone():
    m = D("tombstone"); arch = [(-0.42, -0.4), (0.42, -0.4), (0.42, 0.75)] + [(0.42 * math.cos(a), 0.75 + 0.42 * math.sin(a)) for a in (0.52, 1.05, 1.57, 2.09, 2.62)] + [(-0.42, 0.75)]
    m.plate(arch, 0.26, bevel=0.05, m=T(rz=90, rx=0), color="#b1aab0", shade=0.35); m.b((0, 0, 0.04), (1.1, 0.5, 0.24), 0.05, color="stone_dark")
    # Asleep, not dead. Do not play a siren near it.
    for s in (-1, 1): m.tube([(s * 0.17 + x, 0.14, 0.86 - 0.05 * (1 - (x / 0.08) ** 2)) for x in (-0.08, -0.04, 0, 0.04, 0.08)], 0.019, sides=4, color="ink")
    m.dot((0, 0.135, 0.66), (0.045, 0.02, 0.055), seg=8, rings=4, color="ink"); m.lump((-0.42, 0.22, 0.1), (0.2, 0.16, 0.14), n=8, bevel=0.03, color="stone")
    m.bake(T(ry=5, rx=4)); blades(m, 6, 0.34, 0.13, (0.42, 0.34)); m.finish()

# ================================================================ village and road

def fence_post(m, x, h=1.25, lean=0): m.box(0.2, 0.2, h + 0.4, T(x, 0, -0.4, ry=lean), bevel=0.04, color="wood", shade=0.3); m.box(0.26, 0.26, 0.09, T(x, 0, -0.4, ry=lean) @ T(z=h + 0.38), bevel=0.03, color="wood_light")
def fence():
    m = D("fence")
    for x, l in ((-1.35, -2), (0, 2), (1.35, -1)): fence_post(m, x, lean=l)
    for z, a in ((0.45, 1.2), (0.92, -1.6)): m.b((0, 0.13, z), (3.06, 0.08, 0.2), 0.03, (0, a, 0), color="plank")
    m.finish()
def fence_broken():
    m = D("fence_broken"); fence_post(m, -1.35, lean=-6); fence_post(m, 0.1, 0.7, 16); fence_post(m, 1.4, lean=11)
    m.b((-0.75, 0.14, 0.86), (1.5, 0.08, 0.2), 0.03, (0, 9, 0), color="plank"); m.b((-0.5, 0.14, 0.4), (1.9, 0.08, 0.2), 0.03, (0, -4, 0), color="plank"); m.b((1.0, 0.16, 0.42), (1.35, 0.08, 0.2), 0.03, (0, 28, 0), color="wood_light"); m.b((0.6, 0.75, 0.06), (1.3, 0.2, 0.08), 0.03, (0, 0, 24), color="plank"); m.finish()

def lantern_post():
    m = D("lantern_post"); m.lump((0, 0, 0), (0.42, 0.42, 0.26), n=10, bevel=0.06, color="stone", shade=0.3)
    m.tube(smooth([(0, 0, -0.3), (0.05, 0, 1.4), (-0.04, 0, 2.6), (0.12, 0, 3.25), (0.55, 0, 3.4), (0.85, 0, 3.2)], 2), 0.13, sides=7, r_end=0.075, color="wood_dark", shade=0.2); m.tube([(0.84, 0, 3.2), (0.84, 0, 2.98)], 0.025, sides=4, color="metal_dark")
    m.cyl(0.24, 0.16, T(0.84, 0, 2.86), r2=0.07, seg=8, color="gun"); m.cyl(0.15, 0.4, T(0.84, 0, 2.46), r2=0.19, seg=8, color="amber", mat="M_glow"); m.cyl(0.2, 0.07, T(0.84, 0, 2.4), seg=8, color="gun")
    for i in range(4): a = math.radians(i * 90 + 45); m.beam((0.84 + 0.17 * math.cos(a), 0.17 * math.sin(a), 2.44), (0.84 + 0.2 * math.cos(a), 0.2 * math.sin(a), 2.88), 0.035, color="gun", bevel=0)
    m.finish()

def cart_wheel(m, x, y, z, r, rx=0):
    M = T(x, y, z, ry=90, rx=rx); m.torus(r, 0.075, M, seg=14, sides=5, color="wood_dark"); m.cyl(0.12, 0.2, M @ T(z=-0.1), seg=8, color="metal_dark")
    for i in range(4): m.box(r * 2, 0.08, 0.07, M @ T(rz=i * 45, z=-0.035), color="wood_light")
def cart():
    m = D("cart")
    for i in range(3): m.b((-0.5 + i * 0.5, -0.1, 0.92), (0.47, 2.3, 0.12), 0.03, (0, 0, m.r.uniform(-1, 1)), color="plank" if i % 2 else "wood")
    for s in (-1, 1): m.b((s * 0.8, -0.1, 1.2), (0.1, 2.3, 0.44), 0.03, (0, s * 9, 0), color="wood"); m.beam((s * 0.55, 0.9, 0.88), (s * 0.4, 2.6, 0.35), 0.11, color="wood_dark"); cart_wheel(m, s * 0.98, -0.3, 0.62, 0.6)
    m.b((0, -1.24, 1.2), (1.6, 0.1, 0.44), 0.03, color="wood"); m.b((0, 1.04, 1.12), (1.5, 0.1, 0.3), 0.03, color="wood"); m.cyl(0.08, 2.0, T(-1.0, -0.3, 0.62, ry=90), seg=6, color="metal_dark")
    for x, y, r, c in ((-0.35, -0.6, 0.36, "orange"), (0.35, -0.75, 0.3, "#e8792a"), (0.2, 0.1, 0.38, "orange"), (-0.42, 0.25, 0.27, "#f0a040")):
        m.dot((x, y, 1.0 + r * 0.7), (r, r, r * 0.78), seg=9, rings=6, color=c, shade=0.35); m.cyl(0.05, 0.14, T(x, y, 1.0 + r * 1.4, rx=12), r2=0.03, seg=5, color="leaf_dark")
    m.finish()

def hay_bale():
    m = D("hay_bale"); M = T(0, 0, 0.72, ry=90); m.cyl(0.78, 1.5, M @ T(z=-0.75), seg=14, bevel=0.08, smooth=True, color="#e8c25a", shade=0.3)
    for s in (-1, 1):
        for r in (0.55, 0.3): m.torus(r, 0.035, M @ T(z=s * 0.755), seg=12, sides=4, color="#c4963a")
        m.torus(0.785, 0.035, M @ T(z=s * 0.36), seg=14, sides=4, color="roof")
    for i in range(7): a = m.r.uniform(0, 6.28); m.cyl(0.035, 0.36, T(m.r.uniform(-0.6, 0.6), math.sin(a) * 0.75, 0.72 + math.cos(a) * 0.75, rx=-math.degrees(a) + m.r.uniform(-30, 30)), r2=0.0, seg=3, color="#f4d77c")
    m.finish()

def arrow(L, h): return [(-L * 0.4, -h / 2), (L * 0.35, -h / 2), (L * 0.55, 0), (L * 0.35, h / 2), (-L * 0.4, h / 2)]
def signpost():
    m = D("signpost"); m.box(0.2, 0.2, 2.9, T(0, 0, -0.4, ry=3), bevel=0.05, color="wood_dark", shade=0.3); m.lump((0.05, 0, 0), (0.36, 0.34, 0.2), n=9, bevel=0.05, color="stone")
    for z, L, a, rz, c in ((2.1, 1.3, 5, 12, "wood_light"), (1.62, 1.15, -6, 190, "plank"), (1.15, 1.0, 8, -22, "wood_light")):
        M = T(0.09, 0, z, rz=rz, ry=a) @ T(0, 0.12, 0); m.poly(arrow(L, 0.36), 0.09, M, color=c)
        for i in range(3): m.box(0.14 if i else 0.2, 0.02, 0.05, M @ T(-0.2 + i * 0.2, 0.098 if abs(rz) < 90 else -0.008, -0.03), color="ink")
    m.finish()

def road_sign():
    """Zombie crossing."""
    m = D("road_sign"); m.cyl(0.06, 2.6, T(0, 0, -0.4), seg=7, color="metal", mat="M_metal"); M = T(0, 0.07, 2.25, ry=4)
    dia = lambda r: [(0, -r), (r, 0), (0, r), (-r, 0)]
    m.poly(dia(0.72), 0.05, M, color="ink"); m.poly(dia(0.64), 0.05, M @ T(y=0.02), color="yellow")
    m.lathe([(0, -0.02), (0.15, 0.0), (0.21, 0.09), (0.2, 0.2), (0.13, 0.36), (0, 0.42)], M @ T(0, 0.075, -0.2, s=(1, 0.12, 1)), seg=10, color="ink")
    for s in (-1, 1): m.box(0.24, 0.022, 0.08, M @ T(s * 0.08 + 0.12, 0.085, 0.0 + s * 0.03, ry=-12), bevel=0, color="ink"); m.ball(0.035, M @ T(s * 0.065 + 0.02, 0.1, 0.1, s=(1, 0.4, 1)), seg=6, rings=4, color="yellow"); m.box(0.09, 0.022, 0.12, M @ T(s * 0.1, 0.085, -0.3), color="ink")
    for x, z in ((0.3, 0.25), (-0.38, -0.06)): m.ball(0.045, M @ T(x, 0.075, z, s=(1, 0.3, 1)), seg=6, rings=4, color=SCORCH)
    m.bake(T(ry=-7, rx=3)); m.lump((0, 0, -0.05), (0.3, 0.3, 0.2), n=9, bevel=0.04, color="dirt"); m.finish()

def rust(m, spots):
    for c, s in spots: m.dot(c, s, seg=7, rings=4, color=RUST_D)

def car_wreck_a():
    """A sad little bubble car. The bumper is a mouth, one headlight has had enough."""
    m = D("car_wreck_a"); c = "#6fb3b8"
    m.plate([(-1.75, 0.38), (1.75, 0.38), (1.88, 0.62), (1.7, 0.98), (0.95, 1.12), (-1.0, 1.12), (-1.75, 0.95), (-1.88, 0.6)], 1.7, bevel=0.17, color=c, shade=0.4)
    m.plate([(-1.35, 1.0), (0.95, 1.0), (0.45, 1.62), (0.2, 1.74), (-0.65, 1.74), (-0.95, 1.6)], 1.4, bevel=0.16, color=c)
    m.plate([(-1.1, 1.1), (0.7, 1.1), (0.33, 1.56), (-0.75, 1.56)], 1.44, bevel=0.05, color=NIGHT); m.b((0, -0.12, 1.32), (1.46, 0.12, 0.5), 0.03, color=c)
    m.b((0, 0.66, 1.34), (1.1, 0.07, 0.42), 0.03, (39, 0, 0), color=NIGHT); m.b((0, -1.13, 1.33), (1.05, 0.07, 0.4), 0.03, (-34, 0, 0), color=NIGHT)
    m.b((0.05, 1.12, 1.36), (1.25, 0.95, 0.08), 0.035, (32, 0, 5), color=RUST, shade=0.2)                    # popped hood
    m.b((0, 1.3, 1.08), (0.8, 0.6, 0.2), 0.04, color="gun")
    for s in (-1, 1):
        m.dot((s * 0.8, 1.15, 0.6), (0.2, 0.55, 0.42), color=c, seg=9); m.dot((s * 0.8, -1.12, 0.6), (0.2, 0.55, 0.42), color=c, seg=9)
    m.wheel((0.86, 1.15, 0.38), 0.4); m.wheel((-0.86, -1.12, 0.38), 0.4); m.wheel((0.86, -1.12, 0.36), 0.4); m.wheel((-1.35, 1.75, 0.12), 0.4, rot=(4, 6, 0))    # one wandered off
    m.b((-0.85, 1.15, 0.12), (0.42, 0.42, 0.3), 0.05, (0, 0, 12), color="roof")                                 # so it stands on a brick
    m.cyl(0.19, 0.12, T(-0.52, 1.76, 0.86, rx=-90), seg=10, bevel=0.03, smooth=True, color="metal_light"); m.cyl(0.14, 0.05, T(-0.52, 1.86, 0.86, rx=-90), seg=10, color="white")
    m.tube([(0.52, 1.75, 0.86), (0.54, 1.98, 0.76), (0.54, 2.02, 0.6)], 0.03, sides=4, color="ink"); m.cyl(0.17, 0.12, T(0.54, 1.98, 0.5, rx=-120), seg=10, bevel=0.03, smooth=True, color="white")
    m.tube([(-0.85, 1.8, 0.42), (-0.4, 1.96, 0.56), (0.1, 1.98, 0.57), (0.5, 1.94, 0.46), (0.9, 1.86, 0.24)], 0.075, sides=6, color="metal_light", mat="M_metal")
    rust(m, (((-0.85, 0.2, 0.75), (0.03, 0.28, 0.16)), ((0.85, -0.3, 0.85), (0.03, 0.3, 0.14)), ((0.2, -0.3, 1.74), (0.3, 0.22, 0.03)), ((-0.85, -0.5, 0.92), (0.03, 0.14, 0.09))))
    m.puff((-0.35, -0.45, 1.74), (0.4, 0.35, 0.14), seg=7, rings=5, color="leaf", hi="leaf_light"); m.bake(T(ry=-2.5, rx=1)); m.finish()

def car_wreck_b():
    """Ice cream van. The most tragic object in the valley."""
    m = D("car_wreck_b"); c = "#ffd9e2"
    m.plate([(-2.3, 0.4), (2.25, 0.4), (2.4, 0.7), (2.3, 1.2), (1.75, 1.35), (1.4, 2.25), (1.15, 2.45), (-2.2, 2.45), (-2.35, 2.25)], 1.95, bevel=0.14, color=c, shade=0.25)
    m.plate([(-2.36, 0.55), (2.42, 0.55), (2.38, 0.95), (-2.38, 0.95)], 2.0, bevel=0.08, color="#6fc7b8", shade=0.3)
    m.b((0, 1.62, 1.78), (1.6, 0.08, 0.78), 0.04, (22, 0, 0), color=NIGHT)
    for s in (-1, 1): m.plate([(0.65, 1.3), (1.45, 1.3), (1.2, 2.05), (0.65, 2.05)], 0.05, x=s * 0.97, bevel=0.02, color=NIGHT)
    m.b((0.97, -0.75, 1.6), (0.08, 1.7, 0.8), 0.03, color=NIGHT); m.b((-0.97, -0.75, 1.6), (0.08, 1.7, 0.8), 0.03, color=NIGHT)
    for s in (-1, 1):
        for i in range(6): m.b((s * 1.25, -1.5 + i * 0.3, 2.06 - 0.02 * (i % 3)), (0.66, 0.3, 0.06), 0, (0, s * 24, 0), color="roof" if i % 2 else "white")      # awning
    # Waffle cone on the roof, half melted and tipping.
    K = T(0, -0.6, 2.4, ry=14, rx=-8); m.cyl(0.12, 0.95, K, r2=0.46, seg=9, color="wood_light", smooth=True); m.ball(0.5, K @ T(z=1.05, s=(1, 1, 0.85)), seg=10, rings=7, color="pink"); m.ball(0.36, K @ T(0.05, 0, 1.52), seg=9, rings=6, color="white"); m.ball(0.1, K @ T(0.07, 0, 1.9), seg=7, rings=5, color="red")
    for a, l in ((20, 0.5), (140, 0.65), (250, 0.42)): m.tube([K @ Vector((math.cos(math.radians(a)) * 0.45, math.sin(math.radians(a)) * 0.45, 1.0)), K @ Vector((math.cos(math.radians(a)) * 0.42, math.sin(math.radians(a)) * 0.42, 1.0 - l))], 0.09, sides=6, r_end=0.06, color="pink")
    m.wheel((0.95, 1.4, 0.36), 0.42); m.wheel((-0.95, 1.4, 0.36), 0.42); m.wheel((-0.95, -1.5, 0.36), 0.42); m.wheel((1.0, -1.5, 0.22), 0.42, rot=(0, 62, 0))
    for s in (-1, 1): m.cyl(0.2, 0.1, T(s * 0.62, 2.3, 0.95, rx=-90), seg=10, bevel=0.03, smooth=True, color="white"); m.dot((s * 0.6, 2.42, 0.92), (0.08, 0.03, 0.09), seg=8, rings=4, color="ink"); m.b((s * 0.62, 2.38, 1.19), (0.46, 0.1, 0.08), 0.03, (0, s * 16, 0), color="#6fc7b8")
    m.b((0, 2.45, 0.42), (1.9, 0.16, 0.18), 0.05, (0, -5, 0), color="metal_light", mat="M_metal"); rust(m, (((-0.99, 0.3, 1.1), (0.03, 0.25, 0.14)), ((0.99, 1.9, 0.8), (0.03, 0.25, 0.17)), ((0.4, 0.6, 2.45), (0.4, 0.3, 0.03)))); m.bake(T(ry=4)); m.finish()

def bus_wreck():
    m = D("bus_wreck"); c = "#f2b83a"; w = 2.5
    m.plate([(-4.6, 0.5), (3.0, 0.5), (3.0, 2.95), (2.7, 3.2), (-4.3, 3.2), (-4.65, 2.9)], w, bevel=0.2, color=c, shade=0.35)
    m.plate([(2.8, 0.5), (4.35, 0.5), (4.55, 0.8), (4.45, 1.55), (4.1, 1.8), (2.8, 1.9)], w * 0.86, bevel=0.16, color=c, shade=0.35)
    m.b((0, -0.8, 3.22), (w * 0.72, 6.6, 0.14), 0.05, color="white")
    for z in (1.0, 1.42): m.b((0, -0.8, z), (w + 0.05, 7.4, 0.1), 0.02, color="ink")
    for s in (-1, 1):
        for i in range(6):
            y = -3.95 + i * 1.12
            if s < 0 and i == 5: m.b((s * w / 2, 2.35, 1.6), (0.08, 0.95, 2.1), 0.03, color=NIGHT); continue      # door hanging open
            m.b((s * w / 2, y, 2.25), (0.08, 0.9, 0.85), 0.03, color=NIGHT)
            if (i + s) % 4 == 0:
                for k in (-1, 1): m.b((s * (w / 2 + 0.06), y, 2.25 + k * 0.2), (0.07, 1.15, 0.22), 0.02, (k * 11 + 4, 0, 0), color="plank")
    m.b((-1.7, 2.75, 1.45), (0.95, 0.08, 1.95), 0.03, (0, 4, 18), color=c)
    m.b((0, 3.03, 2.5), (2.0, 0.08, 0.75), 0.03, color=NIGHT); m.b((0, 3.04, 3.05), (1.5, 0.1, 0.24), 0.03, color="white")
    m.b((0, 4.5, 1.15), (1.2, 0.1, 0.55), 0.04, color="gun")
    for i in range(3): m.b((0, 4.56, 0.98 + i * 0.17), (1.1, 0.05, 0.06), 0.01, color="metal_light")
    for s in (-1, 1): m.cyl(0.24, 0.12, T(s * 0.86, 4.42, 1.2, rx=-90), seg=10, bevel=0.03, smooth=True, color="white"); m.dot((s * 0.6, 3.0, 3.2), 0.13, seg=8, rings=5, color="red")
    m.b((0, 4.44, 0.6), (2.5, 0.24, 0.3), 0.06, (0, 6, 0), color="gun")
    for s in (-1, 1): m.wheel((s * 1.12, 3.3, 0.5), 0.56, 0.34); m.wheel((s * 1.12, -2.9, 0.5), 0.56, 0.34)
    rust(m, (((1.25, 0.6, 1.0), (0.03, 0.5, 0.2)), ((-1.25, -1.4, 1.05), (0.03, 0.6, 0.22)), ((-1.26, -4.0, 1.25), (0.03, 0.35, 0.3)), ((0.4, 4.0, 1.83), (0.5, 0.3, 0.05))))
    m.b((0.15, -2.2, 3.4), (1.5, 0.9, 0.55), 0.07, (0, 0, 14), color="leather"); m.b((-0.3, -0.7, 3.42), (0.9, 0.7, 0.45), 0.06, (0, 0, -12), color="blue"); m.puff((0.4, 1.3, 3.25), (0.7, 0.6, 0.22), seg=8, rings=5, hi="leaf_light")
    m.bake(T(0, 0, -0.22, ry=5, rx=-2)); m.finish()

# ================================================================ industry (Ring 3)

def pipe_big():
    m = D("pipe_big"); M = T(-2.1, 0, 1.12, ry=90); m.lathe([(1.02, 0), (1.3, 0), (1.38, 0.08), (1.38, 0.38), (1.25, 0.45), (1.25, 3.75), (1.38, 3.82), (1.38, 4.12), (1.3, 4.2), (1.02, 4.2)], M, seg=16, color=CONC, shade=0.35)
    m.lathe([(1.02, 0), (1.02, 4.2)], M, seg=16, color=SCORCH_D); [f.normal_flip() for f in m.bm.faces if all(abs(math.hypot(v.co.y, v.co.z - 1.12) - 1.02) < 0.01 for v in f.verts)]
    m.puff((0.3, 0.1, 2.3), (0.9, 0.6, 0.2), color="leaf", hi="leaf_light"); m.puff((-0.6, -0.2, 2.28), (0.5, 0.4, 0.16), color="leaf", hi="leaf_light"); m.tube([(0.5, 0.95, 2.1), (0.55, 1.25, 1.4), (0.5, 1.28, 0.7)], 0.1, sides=6, r_end=0.05, color="acid", mat="M_glow"); m.dot((0.5, 1.45, 0.03), (0.55, 0.45, 0.06), seg=10, rings=4, color="acid", mat="M_glow")
    for x in (-1.2, 1.4): m.block((x, -1.1, -0.2), (0.6, 0.6, 0.65), bevel=0.06, color="stone"); m.block((x, 1.05, -0.2), (0.6, 0.6, 0.65), bevel=0.06, color="stone")
    m.finish()

def crane_wreck():
    """Bent tower crane: the thing you steer by in Ring 3."""
    m = D("crane_wreck"); c, d = "#f0a92e", "#c97a28"
    m.block((0, 0, -0.8), (4.6, 4.6, 1.8), jit=0.03, bevel=0.2, color=CONC, shade=0.35)
    m.truss((0, 0, 0.8), (1.0, 0, 12.6), 2.0, 7, c, 0.17, d); m.b((1.05, 0, 13.0), (2.7, 2.7, 0.7), 0.15, (0, 5, 0), color="gun")
    m.b((1.15, 1.75, 14.0), (1.7, 1.7, 1.9), 0.2, (0, 5, 0), color="red", shade=0.3); m.b((1.17, 2.55, 14.2), (1.4, 0.2, 1.0), 0.06, (0, 5, 0), color=NIGHT); m.b((0.28, 1.85, 14.2), (0.12, 1.2, 1.0), 0.05, (0, 5, 0), color=NIGHT)
    m.truss((1.1, 0, 13.3), (1.5, 0, 17.8), 1.1, 3, c, 0.14, d); m.dot((1.52, 0, 18.05), 0.3, seg=8, rings=6, color="red", mat="M_glow")
    m.truss((0.4, 0, 13.9), (-6.2, 0, 14.6), 1.2, 5, c, 0.14, d); m.truss((-6.2, 0, 14.5), (-9.4, 0.4, 8.2), 1.1, 4, c, 0.14, d)      # jib, snapped
    m.truss((2.0, 0, 13.9), (5.6, 0, 13.3), 1.2, 3, c, 0.14, d); m.b((5.0, 0, 12.6), (1.7, 1.9, 1.9), 0.2, (0, 8, 0), color=CONC, shade=0.3)
    for a, b in (((1.5, 0, 17.7), (-5.6, 0, 15.2)), ((1.5, 0, 17.7), (5.3, 0, 14.0)), ((-3.6, 0, 14.0), (-3.7, 0, 6.6))): m.tube([a, b], 0.075, sides=5, color="gun")
    m.b((-3.7, 0, 6.4), (0.7, 0.5, 0.8), 0.12, color="yellow"); m.tube(smooth([(-3.7, 0, 6.1), (-3.7, 0, 5.5), (-3.3, 0, 5.0), (-3.75, 0, 4.6), (-4.25, 0, 5.05)], 2), 0.15, sides=6, r_end=0.08, color="metal_dark")
    for i in range(5): m.lump((m.r.uniform(-4, 4), m.r.uniform(1.8, 3.6) * (1 if i % 2 else -1), 0.1), (0.7, 0.6, 0.55), n=9, bevel=0.08, color=CONC, shade=0.3)
    m.finish()

def container(name, c, dark, opened):
    m = D(name); L, w, h = 6.0, 2.4, 2.6
    m.b((0, 0, h / 2), (L - 0.12, w - 0.12, h - 0.1), 0.04, color=c, shade=0.35)
    for s in (-1, 1):
        for i in range(9): m.b((-2.52 + i * 0.63, s * (w / 2 - 0.05), h / 2), (0.32, 0.12, h - 0.5), 0, color=c, shade=0.35)
        for t in (-1, 1): m.b((s * (L / 2 - 0.08), t * (w / 2 - 0.08), h / 2), (0.2, 0.2, h), 0.04, color=dark); m.b((0, s * (w / 2 - 0.08), h / 2 + t * (h / 2 - 0.08)), (L, 0.2, 0.18), 0.04, color=dark)
    for i in range(6): m.b((-2.3 + i * 0.92, 0, h - 0.03), (0.5, w - 0.4, 0.06), 0, color=c)
    x = L / 2
    if opened:
        m.b((x - 0.01, 0, h / 2), (0.12, w - 0.4, h - 0.35), 0, color=SCORCH_D)
        for s, a in ((-1, -28), (1, 62)):
            M = T(x, s * (w / 2 - 0.05), h / 2, rz=a if s > 0 else -100); m.box(w / 2 - 0.05, 0.1, h - 0.3, M @ T(w / 4, 0, -(h - 0.3) / 2), bevel=0.03, color=c, shade=0.3); m.box(0.07, 0.16, h - 0.5, M @ T(w / 4 + 0.2, 0, -(h - 0.5) / 2), color="metal_light")
        m.b((x + 0.25, 0.1, 0.3), (0.75, 0.75, 0.6), 0.05, (0, 0, 16), color="wood"); m.b((x + 0.95, 0.5, 0.22), (0.5, 0.5, 0.45), 0.05, (0, 0, -20), color="plank")
    else:
        for s in (-1, 1): m.b((x - 0.02, s * w / 4, h / 2), (0.12, w / 2 - 0.12, h - 0.32), 0.04, color=c, shade=0.3); m.tube([(x + 0.07, s * 0.35, 0.25), (x + 0.07, s * 0.35, h - 0.25)], 0.04, sides=5, color="metal_light"); m.b((x + 0.1, s * 0.35 , 1.1), (0.08, 0.36, 0.1), 0.02, color="metal_light")
        # Someone painted a face on it years ago.
        for sx in (-1, 1): m.dot((sx * 0.5 - 0.6, w / 2 + 0.04, 1.75), (0.17, 0.03, 0.24), seg=9, rings=4, color="white")
        m.tube([(-0.6 + a, w / 2 + 0.05, 1.05 + 0.25 * (a / 0.7) ** 2) for a in (-0.7, -0.45, -0.2, 0, 0.2, 0.45, 0.7)], 0.055, sides=5, color="white")
    for px, pz, r in ((1.9, 0.5, 0.35), (-2.3, 2.1, 0.25), (2.4, 2.0, 0.2)): m.dot((px, w / 2 + 0.01, pz), (r * 1.3, 0.03, r), seg=7, rings=4, color=RUST_D)
    m.bake(T(z=-0.05)); m.b((0, 0, -0.2), (L - 0.4, w - 0.4, 0.5), 0.05, color="dirt"); m.finish()
def container_a(): container("container_a", "blue", "blue_dark", False)
def container_b(): container("container_b", "#d8593a", "roof_dark", True)

def bridge_broken():
    """Stone span that stops being a bridge halfway. Runs along Y, the broken end faces +Y. Walkable deck at 3.2 m."""
    m = D("bridge_broken"); w = 5.0
    side = [(-9, -1.0), (-5.8, -1.0), (-5.6, 0.6), (-4.9, 1.7), (-3.6, 2.3), (-2.2, 1.9), (-1.4, 0.8), (-1.2, -1.0), (1.4, -1.0), (1.5, 0.9), (2.3, 2.0), (3.6, 2.45), (4.6, 2.4), (5.2, 2.75), (4.7, 3.2), (-9, 3.2)]
    m.plate(side, w, bevel=0.12, color="stone", shade=0.35); m.plate([(-9, 3.12), (4.3, 3.12), (4.0, 3.3), (-9, 3.3)], w - 0.7, bevel=0.04, color=SAND)
    for s in (-1, 1):
        x = s * (w / 2 - 0.2); m.plate([(-9, 3.1), (4.4, 3.1), (4.2, 3.45), (2.9, 3.5), (2.8, 4.0), (1.0, 4.05), (0.9, 3.55), (0.1, 3.5), (0, 4.05), (-9, 4.05)], 0.45, x=x, bevel=0.07, color="#b3a698", shade=0.2)
        for y in (-8.6, -4.4, -0.4): m.b((x, y, 3.8), (0.75, 0.8, 1.5), 0.1, color=SAND, shade=0.2); m.b((x, y, 4.6), (0.9, 0.95, 0.2), 0.06, color="stone")
        for y0, z0 in ((-3.6, 0.7), (3.7, 0.85)):
            for i in range(6):
                a = math.radians(12 + i * 30 if y0 < 0 else 90 + i * 30)
                if i > 2 and y0 > 0: continue
                m.box(0.16, 0.96, 0.46, T(s * w / 2, y0 + 2.0 * math.cos(a) * 1.05, z0 + 1.75 * math.sin(a)) @ T(rx=math.degrees(a) - 90) @ T(x=-s * 0.02, z=-0.1), bevel=0.05, color=SAND)
    for p, s in (((1.2, 6.3, -0.2), 1.3), ((-1.3, 7.2, -0.3), 1.1), ((0.2, 8.4, -0.3), 0.9), ((-2.0, 5.6, -0.2), 0.8)): m.block(p, (s * 1.4, s, s), bevel=0.1, color="stone", shade=0.3, top=MOSS)
    [m.puff(c, s, seg=8, rings=5, hi="leaf_light") for c, s in (((-1.6, -2.6, 3.3), (0.6, 1.1, 0.22)), ((1.5, 1.6, 3.3), (0.7, 0.8, 0.26)), ((0.6, -6.8, 3.3), (0.9, 0.7, 0.16)))]; m.finish()

def scrap_pile():
    m = D("scrap_pile"); m.lump((0, 0, 0.1), (1.5, 1.3, 0.75), n=12, bevel=0.12, color="#7d5a4a", shade=0.4)
    for i, c in enumerate(("metal", "yellow", "roof", "steel", "metal_dark", "orange", TEAL, "metal_light", "#8a5a3c")):
        a = i * 0.7 + 0.2; q = 1.25 - 0.25 * (i % 3); m.b((math.cos(a) * q, math.sin(a) * q * 0.9, 0.22 + 0.22 * (i % 3)), (m.r.uniform(0.4, 0.75), m.r.uniform(0.3, 0.5), 0.2 + 0.12 * (i % 2)), 0.04, (m.r.uniform(-35, 35), m.r.uniform(-35, 35), math.degrees(a)), color=c)
    m.gear(0.62, 0.18, T(-0.45, 0.72, 0.95, rx=-18, ry=10), 8, "brass"); m.gear(0.4, 0.16, T(0.75, 0.95, 0.5, rx=-30, rz=-20), 7, "metal_light"); m.wheel((0.55, 0.1, 0.98), 0.45, 0.26, rot=(25, 25, 0))
    m.beam((-1.3, -0.1, 0.2), (0.1, -0.5, 1.75), 0.24, 0.24, color="#d8593a", bevel=0.05); m.beam((0.3, -0.4, 0.6), (1.3, -0.7, 1.55), 0.16, color="blue", bevel=0.03)
    m.b((-0.95, 0.35, 0.5), (0.62, 0.5, 0.5), 0.07, (12, 18, 30), color=TEAL);
    m.tube(smooth([(0.2, 0.9, 0.35), (0.45, 1.3, 0.75), (0.75, 1.15, 0.3)], 3), 0.07, color="red")
    for i in range(6): a = i * 1.05; m.torus(0.14, 0.032, T(-0.1, 0.25, 1.1 + i * 0.075, rx=8, ry=14), seg=9, sides=4, color="metal_light", mat="M_metal") if i < 5 else m.dot((0.02, 0.2, 1.52), 0.1, seg=8, rings=5, color="yellow")
    m.finish()

def scrap_crate():
    m = D("scrap_crate"); m.b((0, 0, 0.55), (1.35, 1.15, 1.05), 0.03, color="wood_dark")
    for z in (0.22, 0.56, 0.9): m.b((0, 0, z), (1.42, 1.22, 0.29), 0.035, (0, m.r.uniform(-1, 1), 0), color="plank", shade=0.15)
    for x in (-1, 1):
        for y in (-1, 1): m.b((x * 0.68, y * 0.58, 0.55), (0.2, 0.2, 1.18), 0.04, color="metal", mat="M_metal")
    m.beam((-0.55, 0.64, 0.15), (0.55, 0.64, 0.97), 0.17, 0.08, color="wood_light", roll=90); m.b((-0.1, -0.35, 1.32), (1.45, 0.95, 0.1), 0.03, (-28, 4, 8), color="wood")
    m.gear(0.4, 0.14, T(0.15, 0.25, 1.22, rx=-14, ry=8), 8, "brass"); m.gear(0.27, 0.12, T(-0.38, 0.35, 1.13, rx=-24), 7, "metal_light"); m.tube([(0.45, 0.1, 1.0), (0.58, 0.2, 1.6)], 0.075, sides=7, color="orange"); m.cyl(0.13, 0.12, T(0.58, 0.2, 1.55, ry=8), seg=6, color="metal_light", mat="M_metal"); m.finish()

# ================================================================ the wrong places (Rings 3 and 4)

def crystal(m, x, y, l, r, tilt, a, c="purple", mat="M_glow", z=-0.1):
    m.lathe([(r * 0.75, 0), (r, l * 0.62), (0, l)], T(x, y, z, rz=a) @ T(rx=-tilt), seg=6, color=c, mat=mat)

def core_fissure():
    m = D("core_fissure"); zig = [(-2.6, 0.1), (-1.7, -0.25), (-0.9, 0.3), (0.0, -0.1), (0.9, 0.35), (1.7, -0.15), (2.6, 0.15)]; wd = [0.05, 0.3, 0.46, 0.66, 0.48, 0.32, 0.05]
    for i, ((x, y), w) in enumerate(zip(zig, wd)):                                              # heaved-up slabs on both lips
        for s in (-1, 1):
            if 0 < i < 6: m.hull([T(x + m.r.uniform(-0.08, 0.08), y + s * w, 0.05, rx=s * m.r.uniform(-12, -5), rz=m.r.uniform(-14, 14)) @ Vector((px * m.r.uniform(0.42, 0.62), s * py * m.r.uniform(0.85, 1.15), pz)) for px in (-1, 0, 1) for py in (0.0, 1.15) for pz in (-0.5, 0.17)], 0.06, color=SCORCH if i % 2 else "#6b5763", shade=0.35)
    m.finish(); g = D("Glow")
    a = [(x, y + w) for (x, y), w in zip(zig, wd)]; b = [(x, y - w) for (x, y), w in zip(zig, wd)]
    def make():
        A = [g.bm.verts.new((x, y, 0.12)) for x, y in a]; B = [g.bm.verts.new((x, y, 0.12)) for x, y in b]
        for i in range(6): g.bm.faces.new((A[i], B[i], B[i + 1], A[i + 1]))
    g._add(make, Matrix(), **g._kw(dict(color="#c86bff", mat="M_glow"), True))
    for q in (((-1.7, 0.1), (-2.0, 1.0), (-1.7, 1.9)), ((0.9, 0.6), (1.3, 1.4), (1.0, 2.2)), ((0.0, -0.6), (-0.5, -1.4), (-0.2, -2.3)), ((1.7, -0.3), (2.1, -1.1), (1.9, -1.7))): g.tube([(x, y, 0.02) for x, y in q], 0.09, sides=5, r_end=0.02, color="purple", mat="M_glow")
    for x, y, l, r, t, rz in ((0, 0, 1.75, 0.26, 4, 20), (0.35, 0.2, 1.15, 0.19, 24, -60), (-0.4, 0.05, 1.3, 0.21, 22, 80), (-1.2, 0.05, 0.85, 0.15, 18, 40), (1.2, 0.15, 0.95, 0.16, 20, -100), (0.05, -0.3, 0.8, 0.15, 32, 170)): crystal(g, x, y, l * 1.4, r * 1.35, t, rz, "purple" if l < 1.2 else "#c86bff")
    g.finish(angle=30)

def titan_altar():
    """Heart shrine. The heart is `Glow`: hide it once it is taken."""
    m = D("titan_altar")
    for r, z, h, c in ((2.6, -0.6, 0.95, SCORCH), (2.0, 0.3, 0.4, "#6d5a68")): m.cyl(r, h, T(z=z), r2=r * 0.95, seg=10, bevel=0.1, color=c, shade=0.3)
    m.torus(1.55, 0.07, T(z=0.71), seg=20, sides=4, color="heart", mat="M_glow"); m.cyl(0.62, 0.95, T(z=0.65), r2=0.45, seg=8, bevel=0.06, color=SCORCH_D); m.cyl(0.45, 0.22, T(z=1.55), r2=0.78, seg=8, bevel=0.05, color="gold", mat="M_metal")
    for i in range(5):
        M = T(rz=i * 72 + 36); m.tube([M @ Vector(p) for p in smooth([(0, 2.15, 0.2), (0, 2.55, 1.3), (0, 2.35, 2.6), (0, 1.55, 3.7)], 2)], 0.3, sides=7, r_end=0.05, color=BONE, shade=0.25); m.cyl(0.42, 0.35, M @ T(0, 2.17, 0.2), r2=0.36, seg=8, bevel=0.05, color="crimson_dark")
    for a in (0, 72, 144, 216, 288): m.cyl(0.09, 0.3, T(rz=a) @ T(0, 1.55, 0.68), seg=7, color="white"); m.lathe([(0, 0), (0.05, 0.04), (0, 0.17)], T(rz=a) @ T(0, 1.55, 1.0), seg=6, color="amber", mat="M_glow")
    m.finish(); g = D("Glow"); heart(g, 0.72, Matrix(), n=20); g.finish(loc=(0, 0, 2.6))

def crater_spike():
    m = D("crater_spike"); m.lump((0, 0, 0), (1.9, 1.7, 0.5), n=12, bevel=0.12, color=SCORCH, shade=0.3)
    for x, y, h, r, t, a in ((0, 0, 5.4, 0.85, 9, -20), (0.95, 0.3, 3.2, 0.55, 26, -80), (-0.95, 0.25, 3.7, 0.6, 22, 70), (0.1, 0.95, 2.0, 0.42, 30, 5)):
        M = T(x, y, -0.3, rz=a) @ T(rx=-t); f = m.tube([M @ Vector(p) for p in ((0, 0, 0), (0, 0.02 * h, h * 0.35), (0, 0.1 * h, h * 0.7), (0, 0.24 * h, h))], r, sides=6, r_end=0.03, color=SCORCH_D)
        for g in f:
            for l in g.loops: l[m.col] = mix("lava", SCORCH_D, min(1, max(0, l.vert.co.z + 0.1) / 1.1)) if l.vert.co.z < 1 else mix(SCORCH_D, "#8a6f86", min(1, l.vert.co.z / 6))
    for a, l in ((40, 1.6), (150, 1.5), (265, 1.7), (330, 1.4)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); m.tube([(c * 0.6, s * 0.6, 0.47), (c * 1.0 - s * 0.15, s * 1.0 + c * 0.15, 0.42), (c * l, s * l, 0.2)], 0.09, sides=5, r_end=0.03, color="lava", mat="M_glow")
    m.finish(angle=35)

def bone_giant():
    """Ribs of something that was probably very polite. You can walk under it, along Y."""
    m = D("bone_giant"); n = 5
    m.tube(smooth([(0, -5.6, 5.6), (0, -3, 7.2), (0, 0, 7.8), (0, 3, 7.3), (0, 5.4, 6.0)], 2), 0.42, sides=8, color=BONE, shade=0.2)
    for i in range(n):
        y = -4.4 + i * 2.2; q = 1 - 0.09 * abs(i - 2) ** 1.5; zt = 7.7 - 0.27 * abs(i - 2) ** 1.9; m.dot((0, y, zt + 0.12), (0.62, 0.5, 0.66), seg=8, rings=6, color=BONE)
        for s in (-1, 1):
            if i == 3 and s > 0: m.tube([(0, y, zt), (2.0, y, zt - 0.5), (3.1, y + 0.1, zt - 2.0)], 0.36, sides=7, r_end=0.26, color=BONE, shade=0.15); continue      # one is missing
            m.tube([Vector((s * a * q, y + b, zt + (c - 7.7) * (zt + 0.8) / 8.5)) for a, b, c in smooth([(0, 0, 7.7), (2.1, 0, 7.2), (3.6, 0.1, 5.2), (3.9, 0.25, 2.8), (3.1, 0.4, 0.6), (2.75, 0.45, -0.8)], 2)], 0.36, sides=7, r_end=0.22, color=BONE, shade=0.3)
    m.tube([(3.5, 3.4, 0.2), (4.6, 2.4, 0.35), (5.4, 1.2, 0.15)], 0.28, sides=7, r_end=0.2, color=BONE_D)
    for s in (-1, 1): m.puff((s * 3.1, -4.2, 0.1), (0.8, 0.6, 0.45), seg=8, rings=5, color="leaf", hi="leaf_light")
    m.tube(smooth([(-0.3, 0.2, 7.3), (-0.2, 0.2, 6.2), (-0.35, 0.2, 5.4)], 2), 0.07, sides=5, color="leaf"); m.puff((-0.35, 0.2, 5.2), (0.28, 0.28, 0.35), seg=7, rings=5, color="pink", hi="white"); m.finish()

def cliff(name, H, plan, seed, trees):
    """30 m of valley wall. Fat strata, grassy shelves, back side left plain. Overlap neighbors by about 2 m."""
    m = D(name, seed); C = ["#a08a78", "#b59d85", "#917c70", "#c2ab8e"]; tops = []
    for k, (z0, z1, y, cols) in enumerate(plan):
        x = -16.5; ws = [m.r.uniform(0.8, 1.25) for _ in range(cols)]; tot = sum(ws)
        for i, w in enumerate(ws):
            w = w / tot * 33; h = (z1 - z0) * H * m.r.uniform(0.92, 1.12); d = 11 + m.r.uniform(-1, 1.5); yy = y + m.r.uniform(-1.2, 1.2); zb = z0 * H - (5 if k == 0 else 2)
            m.block((x + w / 2, yy - d / 2, zb), (w * 1.12, d, h + z0 * H - zb), jit=0.07, bevel=0.85, taper=0.9, color=C[(i + k * 2 + seed) % 4], shade=0.38, top="#86b552", lo=0.78); tops.append((x + w / 2, yy - 2.2, z0 * H + h)); x += w
    for i in range(4): m.lump((m.r.uniform(-14, 14), m.r.uniform(2.0, 4.0), 0.4), (2.2, 1.7, 1.7), n=10, bevel=0.25, color=C[i], shade=0.35, top="#86b552")
    for i in trees:
        x, y, z = tops[i]
        for dx, s in ((-1.2, 1), (1.3, 0.75)):
            for t in range(2): m.skirt(2.0 * s * (1 - 0.35 * t), 3.6 * s, T(x + dx, y, z - 0.6 + t * 1.9 * s, rz=40 * t), seg=8, color="leaf_dark", tip="leaf")
    m.finish()
def cliff_a(): cliff("cliff_a", 28, ((0, 0.42, 0, 3), (0.4, 0.75, -2.6, 4), (0.73, 1.0, -5.0, 3)), 1, (4, 8))
def cliff_b(): cliff("cliff_b", 38, ((0, 0.3, 0.6, 4), (0.28, 0.6, -2.2, 3), (0.58, 0.85, -4.2, 3), (0.8, 1.0, -6.5, 2)), 2, (5, 10))
def cliff_c(): cliff("cliff_c", 25, ((0, 0.55, 0, 4), (0.5, 1.0, -3.6, 3)), 6, (0, 5))

def cloud(name, blobs):
    m = D(name)
    for (x, z), r in blobs:
        f = m.dot((x, m.r.uniform(-0.8, 0.8), z), (r, r * 0.8, r * 0.85), seg=11, rings=7, color="white")
        for g in f:
            for l in g.loops: l.vert.co.z = max(l.vert.co.z, -0.2); l[m.col] = mix("#cfc3d6", "white", min(1, max(0, l.vert.co.z / 2.2)))
    m.finish()
def cloud_a(): cloud("cloud_a", [((0, 1.4), 2.6), ((-2.8, 0.8), 1.8), ((2.7, 0.9), 2.0), ((4.6, 0.4), 1.2), ((-4.4, 0.3), 1.1)])
def cloud_b(): cloud("cloud_b", [((-1.2, 1.3), 2.1), ((1.4, 1.8), 2.4), ((3.6, 0.6), 1.5), ((-3.3, 0.5), 1.3)])

GROUPS = {  # sheet name: (props, columns, cell size)
    "loot": ([grenade, rocket, shell, acid_orb, coin, coin_stack, scrap, core, heart_loot], 5, 1.35),
    "plants": ([bush_a, bush_b, grass_tuft, flower_a, flower_b, mushroom_a, tombstone], 4, 2.4),
    "trees": ([pine_a, pine_b, pine_c, tree_round_a, tree_round_b, tree_dead_a, tree_dead_b], 4, 9.0),
    "stone": ([rock_a, rock_b, rock_c, rock_d, stone_ruin_a, stone_ruin_b], 3, 6.4),
    "village": ([fence, fence_broken, well, lantern_post, cart, hay_bale, signpost, road_sign, scrap_pile, scrap_crate], 5, 4.0),
    "wrecks": ([car_wreck_a, car_wreck_b, bus_wreck, pipe_big, container_a, container_b], 3, 8.6),
    "weird": ([core_fissure, titan_altar, crater_spike, bone_giant], 2, 11.0),
    "huge": ([crane_wreck, bridge_broken], 2, 20.0),
    "cliffs": ([cliff_a, cliff_b, cliff_c, cloud_a, cloud_b], 3, 42.0)}
pid = lambda f: "heart" if f is heart_loot else f.__name__

if __name__ == "__main__":
    args = [a for a in argv() if not a.startswith("--")]; done = set()
    for g, (fs, cols, cell) in GROUPS.items():
        if args and g not in args and not any(pid(f) in args for f in fs): continue
        for f in fs:
            if not args or g in args or pid(f) in args: reset(); f(); export("props/" + pid(f))
        if "--nosheet" not in argv(): sheet(["props/" + pid(f) for f in fs], os.path.join(ROOT, "shots", "prop_%s.png" % g), cols=cols, cell=cell, size=(1800, 1050), pitch=16)
