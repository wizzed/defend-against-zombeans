"""Every hand-held thing in the game: 23 weapons and 6 gadgets.
  blender -b --factory-startup -P tools/blender/weapons.py -- [ids...] [--nosheet] [--fp]

Barrel toward +Y, origin at the main grip. Hands are 0.22 m balls that swallow the grip, so the
character of a gun has to live above z = 0.05, on its back and on its left side (what the player sees).
`Glow` bars pivot at their bottom edge: scale them on local Z (Godot Y) to show ammo or heat.
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *

RUST, RUST_D, OLIVE, TEAL, TAN = "#b8683c", "#7a3f2b", "#8b9440", "#2fa79b", "#d8b77c"
LILAC, MINT, CANDY, SKY, NIGHT = "#b48cf2", "#8ff0c8", "#ff6fae", "#7cc4ff", "#2c2740"

def smooth(pts, n=3):
    """Catmull-Rom through points, so hoses droop instead of folding."""
    p = [Vector(a) for a in pts]; p = [p[0]] + p + [p[-1]]; out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(n):
            t = i / n; out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-1]]

@bpy.app.handlers.persistent
def _true_glow(scene, *_):
    """The glTF importer drops vertex-colored emission. Relink it so sheets match the game shader."""
    for m in bpy.data.materials:
        if not (m.name.startswith("M_glow") and m.use_nodes): continue
        b = next((x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        if b and not b.inputs["Emission Color"].is_linked:
            a = m.node_tree.nodes.new("ShaderNodeVertexColor"); m.node_tree.links.new(a.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 2.2
bpy.app.handlers.render_init.append(_true_glow)

class W(Mesh):
    """Mesh plus gun-shaped helpers. Everything is described along the barrel axis, +Y."""
    def b(self, c, s, bevel=0.012, rot=(0, 0, 0), seg=1, **k):
        """Bevelled box by center and size."""
        return self.box(*s, T(*c, *rot) @ T(z=-s[2] / 2), bevel=min(bevel, min(s) * 0.45), seg=seg, **k)
    def cy(self, y0, y1, r, x=0, z=0, r2=None, seg=14, bevel=0.008, **k):
        return self.cyl(r, y1 - y0, T(x, y0, z, rx=-90), r2=r2, seg=seg, bevel=min(bevel, r * 0.45, (y1 - y0) * 0.45), smooth=True, **k)
    def barrel(self, y0, y1, r, ri, x=0, z=0, r2=None, seg=14, lip=0.008, depth=0.06, inner="black", imat="M_vcol", **k):
        """Tube with a real hole in the front."""
        r2 = r if r2 is None else r2; h = y1 - y0; m = T(x, y0, z, rx=-90)
        self.lathe([(0, 0), (r, 0), (r2, h - lip), (r2 - lip, h), (ri, h)], m, seg=seg, **k)
        self.lathe([(ri, h), (ri * 0.9, h - depth), (0, h - depth)], m, seg=seg, color=inner, mat=imat)
    def ring(self, y, R, r, x=0, z=0, seg=14, sides=5, **k):
        return self.torus(R, r, T(x, y, z, rx=90), seg=seg, sides=sides, **k)
    def plate(self, pts, w, x=0, bevel=0.012, m=Matrix(), **k):
        """Side silhouette as (y, z) points, extruded across X and bevelled all round."""
        def make():
            a = [self.bm.verts.new((x - w / 2, y, z)) for y, z in pts]; b = [self.bm.verts.new((x + w / 2, y, z)) for y, z in pts]; n = len(a)
            fs = [self.bm.faces.new(a), self.bm.faces.new(list(reversed(b)))]
            for i in range(n): fs.append(self.bm.faces.new((a[(i + 1) % n], a[i], b[i], b[(i + 1) % n])))
            bmesh.ops.recalc_face_normals(self.bm, faces=fs)
            if bevel > 0:
                es = list({e for f in fs for e in f.edges})
                bmesh.ops.bevel(self.bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
        return self._add(make, m, **self._kw(k, False))
    def dot(self, c, s, seg=10, rings=6, rot=(0, 0, 0), **k):
        """Ellipsoid by center and radii."""
        return self.ball(1, T(*c, *rot, s=s if hasattr(s, "__len__") else (s, s, s)), seg=seg, rings=rings, **k)
    def grip(self, color="gun", w=0.07, lean=0.03, z=0.07, **k):
        self.plate([(-0.045 - lean, -0.14), (0.035 - lean, -0.14), (0.05, z), (-0.05, z)], w, color=color, bevel=0.018, **k)
    def guard(self, y=0.09, z=0.03, color="gun", r=0.009):
        self.tube([(0, y - 0.05, z + 0.02), (0, y - 0.045, z - 0.045), (0, y + 0.02, z - 0.05), (0, y + 0.05, z + 0.02)], r, sides=5, color=color)
    def scope(self, y0, y1, z, r=0.045, color="gun", lens="cyan", band=None):
        """Toy telescope: fat bell in front, eyepiece the player looks at behind."""
        L = y1 - y0
        self.cy(y0 + L * 0.15, y1 - L * 0.25, r * 0.72, z=z, color=color, shade=0.3)
        self.barrel(y1 - L * 0.36, y1, r * 0.78, r * 0.95, z=z, r2=r * 1.2, depth=0.02, color=color, inner=lens, imat="M_glow", shade=0.3)
        self.cy(y0, y0 + L * 0.24, r, z=z, color=color, shade=0.3)
        self.ring(y0, r * 0.86, r * 0.2, z=z, color=band or color)
        self.cy(y0 - 0.004, y0 + 0.01, r * 0.74, z=z, color=lens, mat="M_glow")
        for a in (0, 90): self.b((0, y0 - 0.003, z), (r * 1.4, 0.006, r * 0.07), 0, (0, a, 0), color="ink")
        for t in (0.34, 0.62): self.b((0, y0 + L * t, z - r * 0.85), (r * 0.9, 0.03, r * 0.9), color=band or color)
        self.cyl(r * 0.42, r * 0.5, T(0, y0 + L * 0.46, z + r * 0.6), seg=10, bevel=0.005, smooth=True, color=band or color)
    def tube(self, pts, r, m=Matrix(), sides=6, r_end=None, **k):
        """Like Mesh.tube, but carries its frame along the path: no twist when a horn or hose turns vertical."""
        pts = [Vector(p) for p in pts]; n = len(pts); r_end = r if r_end is None else r_end
        def make():
            rings = []; a = None
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
                if a is None: a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0)))
                a = (a - d * a.dot(d)).normalized(); b = d.cross(a); rr = r + (r_end - r) * i / max(1, n - 1)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * rr) for s in range(sides)])
            fs = [self.bm.faces.new((p[s], q[s], q[(s + 1) % sides], p[(s + 1) % sides])) for p, q in zip(rings, rings[1:]) for s in range(sides)]
            fs += [self.bm.faces.new(rings[0]), self.bm.faces.new(rings[-1])]; bmesh.ops.recalc_face_normals(self.bm, faces=fs)
        return self._add(make, m, **self._kw(k, True))
    def bake(self, M):
        """Move everything built so far. MultiMesh users read the mesh only, so node transforms would be lost."""
        for v in self.bm.verts: v.co = M @ v.co
    def finish(self, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), angle=62):
        """Area-weighted normals make one-segment bevels read as soft moulded plastic."""
        # The game shader adds 2.2x emission on top of lit color. Deepen glow colors so they stay candy, not white.
        if "M_glow" in self.mats:
            g = self.mats.index("M_glow")
            for f in self.bm.faces:
                if f.material_index == g:
                    for l in f.loops: c = l[self.col]; l[self.col] = tuple(0.5 * max(0.0, x) ** 1.35 for x in c[:3]) + (1.0,)
        o = super().finish(parent, loc, rot)
        for p in o.data.polygons: p.use_smooth = True
        o.data.set_sharp_from_angle(angle=math.radians(angle))
        w = o.modifiers.new("wn", "WEIGHTED_NORMAL"); w.keep_sharp = True; w.weight = 60
        return o

def marks(muzzle, r=(0, -0.01, -0.06), l=None):
    empty("Muzzle", loc=muzzle); empty("HandR", loc=r); empty("HandL", loc=l or r)

def bar(m, y, z, h, color, w=0.04, x=0, ticks=3, frame="black"):
    """Ammo or heat gauge on the back of the gun. The lit part is its own object, filled bottom to top."""
    m.b((x, y + 0.014, z + h / 2), (w + 0.032, 0.036, h + 0.032), 0.012, color=frame)
    g = W("Glow"); g.box(w, 0.014, h, bevel=0.005, color=color, mat="M_glow"); g.finish(loc=(x, y - 0.008, z))
    for i in range(1, ticks + 1): m.b((x, y - 0.012, z + h * i / (ticks + 1)), (w + 0.012, 0.014, 0.007), 0.002, color=frame)

def bolt(m, x, y, z, r=0.012, color="metal_light"):
    m.dot((x, y, z), (r * 0.7, r, r), seg=6, rings=4, color=color, mat="M_metal")

# ================================================================ sidearms

def pistol():
    m = W("pistol")
    m.grip("wood_dark", w=0.066, shade=0.3)
    for i, z in enumerate((-0.11, -0.075, -0.04, 0.0)): m.b((0, -0.035 + i * 0.008, z), (0.078, 0.108, 0.026), 0.008, (8 - i * 5, 0, 0), color="cloth" if i % 2 else "rope")
    m.guard(0.085, 0.03, "metal_dark", 0.01)
    m.plate([(-0.08, 0.045), (0.2, 0.045), (0.215, 0.07), (0.2, 0.088), (-0.085, 0.088)], 0.074, color="metal_dark", shade=0.25)
    # The slide is one honest lump of rust, sagging a little toward the front.
    m.plate([(-0.095, 0.08), (0.225, 0.07), (0.235, 0.125), (0.2, 0.155), (-0.06, 0.168), (-0.1, 0.14)], 0.092, bevel=0.018, color=RUST, shade=0.35)
    for x, y, z, s in ((-0.046, 0.185, 0.095, 0.02), (-0.046, 0.155, 0.088, 0.011), (-0.046, 0.0, 0.1, 0.017), (-0.046, -0.03, 0.118, 0.009), (0.046, 0.14, 0.098, 0.021), (0.046, 0.1, 0.09, 0.012), (0.046, 0.165, 0.122, 0.009), (0.046, 0.0, 0.12, 0.015), (0.046, -0.035, 0.105, 0.01)):
        m.dot((x, y, z), (0.004, s * 1.25, s), seg=8, rings=4, rot=(y * 300, 0, 0), color=RUST_D)
    m.dot((0.022, -0.02, 0.166), (0.02, 0.03, 0.004), seg=7, rings=4, color=RUST_D)
    m.barrel(0.2, 0.3, 0.036, 0.02, z=0.1, r2=0.04, color="metal", mat="M_metal", shade=0.3)
    m.b((0, 0.24, 0.1), (0.088, 0.022, 0.088), 0.02, (4, 0, 6), color="blue")                       # rubber band
    # Band-aid: someone loves this gun.
    for a in (35, -35): m.b((0, 0.085, 0.163), (0.034, 0.125, 0.012), 0.005, (2, 0, a), color="pink")
    m.b((0, 0.085, 0.169), (0.03, 0.03, 0.007), 0.003, (2, 0, 0), color="white")
    for a in (35, -35): m.b((-0.0475, 0.085, 0.118), (0.008, 0.095, 0.026), 0.003, (a, 0, 0), color="pink")
    # Clothespin hammer and a thumbtack for a front sight.
    for s in (-1, 1): m.b((s * 0.013, -0.1, 0.165), (0.018, 0.034, 0.085), 0.006, (28 + s * 5, 0, 0), color="wood_light")
    m.ring(-0.098, 0.018, 0.005, z=0.158, seg=8, sides=4, color="metal_light")
    m.cyl(0.005, 0.02, T(0.004, 0.2, 0.15, ry=10), seg=5, color="metal_light"); m.dot((0.008, 0.2, 0.178), 0.016, color="red")
    m.finish(); marks((0, 0.31, 0.1), (0, -0.015, -0.065), (-0.105, 0.02, -0.085))

def revolvers():
    m = W("revolvers")
    m.plate([(-0.1, -0.15), (-0.02, -0.16), (0.02, -0.02), (0.045, 0.06), (-0.055, 0.075), (-0.06, 0.0)], 0.066, bevel=0.022, color="white", shade=0.25)
    m.b((0, -0.06, -0.152), (0.074, 0.09, 0.024), 0.01, (6, 0, 0), color="crimson")
    m.guard(0.085, 0.03, "brass", 0.01)
    m.plate([(-0.07, 0.03), (0.15, 0.03), (0.15, 0.07), (-0.03, 0.05), (-0.03, 0.155), (0.15, 0.155), (0.15, 0.182), (-0.05, 0.182), (-0.085, 0.13)], 0.056, bevel=0.01, color="brass", mat="M_metal")
    m.plate([(0.13, 0.04), (0.2, 0.06), (0.36, 0.085), (0.36, 0.11), (0.13, 0.11)], 0.04, color="brass", mat="M_metal")
    m.barrel(0.13, 0.4, 0.036, 0.022, z=0.135, color="steel_dark", mat="M_metal", shade=0.3)
    m.barrel(0.365, 0.415, 0.047, 0.024, z=0.135, color="brass", mat="M_metal")
    m.ring(0.17, 0.037, 0.009, z=0.135, color="brass", mat="M_metal")
    m.plate([(0.14, 0.165), (0.36, 0.165), (0.36, 0.178), (0.14, 0.184)], 0.018, bevel=0.004, color="steel_dark")
    m.plate([(0.345, 0.17), (0.39, 0.17), (0.375, 0.21), (0.36, 0.21)], 0.016, bevel=0.005, color="crimson")
    m.plate([(-0.07, 0.12), (-0.045, 0.15), (-0.075, 0.2), (-0.125, 0.215), (-0.12, 0.195), (-0.09, 0.17)], 0.03, bevel=0.007, color="crimson")
    for s in (-1, 1): m.cyl(0.02, 0.006, T(s * 0.03, -0.03, 0.035, ry=s * 90), seg=5, color="gold", mat="M_metal")
    m.finish()
    c = W("Cylinder")
    c.cy(-0.052, 0.052, 0.068, seg=18, bevel=0.012, color="steel", mat="M_metal", shade=0.2)
    for i in range(6):
        a = math.radians(60 * i + 30); x, z = math.cos(a), math.sin(a)
        c.cy(-0.058, -0.045, 0.017, x * 0.042, z * 0.042, seg=8, bevel=0.003, color="gold", mat="M_metal")
        c.cy(0.045, 0.054, 0.015, x * 0.042, z * 0.042, seg=8, bevel=0, color="black")
        a += math.radians(30); c.dot((math.cos(a) * 0.071, 0.02, math.sin(a) * 0.071), (0.012, 0.036, 0.012), seg=6, rings=5, color="steel_dark")
    c.finish(loc=(0, 0.045, 0.1)); marks((0, 0.425, 0.135), (0, -0.025, -0.07))

def magnum():
    m = W("magnum")
    m.grip("wood", w=0.082, shade=0.35)
    for s in (-1, 1): m.dot((s * 0.042, -0.02, -0.04), (0.012, 0.025, 0.045), color="gold", mat="M_metal")
    m.guard(0.1, 0.03, "gun", 0.013)
    m.plate([(-0.1, 0.04), (0.33, 0.04), (0.37, 0.075), (0.37, 0.1), (-0.1, 0.1)], 0.098, bevel=0.014, color="gun", shade=0.3)
    m.plate([(-0.12, 0.09), (0.4, 0.09), (0.4, 0.15), (0.35, 0.2), (-0.075, 0.2), (-0.125, 0.165)], 0.12, bevel=0.024, color="crimson", shade=0.35)
    m.b((0, 0.13, 0.205), (0.05, 0.44, 0.026), 0.008, color="metal_light", mat="M_metal")
    for i in range(4): m.b((0, -0.085 + i * 0.026, 0.145), (0.13, 0.012, 0.06), 0.004, (-14, 0, 0), color="crimson_dark")
    for i in range(3):
        for s in (-1, 1): m.dot((s * 0.058, 0.13 + i * 0.075, 0.15), (0.008, 0.026, 0.018), color="black")
    # Muzzle brake the size of a coffee mug.
    m.barrel(0.38, 0.52, 0.075, 0.036, z=0.13, seg=8, lip=0.016, color="metal_light", mat="M_metal", shade=0.35)
    for y in (0.42, 0.465): m.b((0, y, 0.13), (0.165, 0.022, 0.05), 0.006, color="black")
    m.ring(0.385, 0.075, 0.012, z=0.13, color="gold", mat="M_metal")
    m.plate([(0.4, 0.2), (0.47, 0.2), (0.44, 0.245), (0.42, 0.245)], 0.02, bevel=0.005, color="gold")
    for s in (-1, 1): m.b((s * 0.026, -0.085, 0.222), (0.024, 0.03, 0.034), 0.006, color="gold")
    m.b((0, -0.12, 0.17), (0.034, 0.04, 0.05), 0.01, (-25, 0, 0), color="gold", mat="M_metal")
    m.finish(); marks((0, 0.53, 0.13), (0, -0.015, -0.065), (-0.115, 0.03, -0.075))

def autopistol():
    m = W("autopistol")
    m.grip("gun", w=0.07)
    m.plate([(-0.06, -0.14), (0.02, -0.14), (0.005, -0.3), (-0.08, -0.285)], 0.05, color="yellow", shade=0.3)          # long magazine
    m.guard(0.09, 0.03, "gun", 0.011)
    m.plate([(-0.09, 0.04), (0.2, 0.03), (0.26, 0.06), (0.26, 0.1), (0.21, 0.185), (-0.06, 0.185), (-0.11, 0.13)], 0.098, bevel=0.02, color="blue", shade=0.35)
    m.plate([(-0.05, 0.07), (0.16, 0.06), (0.19, 0.09), (0.15, 0.13), (-0.06, 0.13)], 0.108, bevel=0.01, color="white")
    # One barrel for each round of the burst.
    for i, (x, z) in enumerate(((-0.034, 0.085), (0.034, 0.085), (0, 0.143))):
        m.barrel(0.2, 0.33, 0.031, 0.017, x, z, seg=12, color="metal_dark", mat="M_metal")
        m.barrel(0.3, 0.35, 0.036, 0.018, x, z, seg=12, color="yellow")
    m.b((0, 0.05, 0.195), (0.03, 0.22, 0.03), 0.008, color="gun")
    for i in range(3): m.dot((0, -0.105, 0.075 + i * 0.032), (0.012, 0.008, 0.012), seg=8, rings=5, color="yellow", mat="M_glow")
    m.b((0, -0.09, 0.107), (0.04, 0.03, 0.11), 0.01, color="black")
    for s in (-1, 1): m.b((s * 0.02, -0.04, 0.215), (0.016, 0.03, 0.024), 0.005, color="yellow")
    m.b((0, 0.15, 0.215), (0.014, 0.03, 0.024), 0.005, color="yellow")
    m.finish(); marks((0, 0.36, 0.105), (0, -0.015, -0.065), (-0.11, 0.02, -0.08))

# ================================================================ shotguns

def stock(m, color, y=-0.06, z=0.09, w=0.075, L=0.22, drop=0.05, pad="gun", **k):
    """Short chunky shoulder stock. Long ones would poke the camera."""
    m.plate([(y + 0.04, z - 0.055), (y + 0.04, z + 0.035), (y - L * 0.5, z + 0.03), (y - L, z + 0.035), (y - L, z - 0.075 - drop), (y - L * 0.72, z - 0.075 - drop)], w, bevel=0.022, color=color, shade=0.3, **k)
    if pad: m.b((0, y - L - 0.008, z - 0.02 - drop / 2), (w * 1.1, 0.034, 0.125 + drop), 0.014, color=pad)

def pump():
    m = W("pump_body")
    m.grip("wood", w=0.07, shade=0.3); m.guard(0.1, 0.03, "gun", 0.011)
    stock(m, "wood", pad="red")
    m.plate([(-0.09, 0.045), (0.27, 0.035), (0.27, 0.15), (0.22, 0.175), (-0.05, 0.175), (-0.1, 0.13)], 0.095, bevel=0.018, color="gun", shade=0.3)
    m.b((0.045, 0.1, 0.125), (0.014, 0.12, 0.05), 0.006, color="brass", mat="M_metal")
    m.barrel(0.24, 0.8, 0.043, 0.03, z=0.135, color="metal_dark", mat="M_metal", shade=0.3)
    m.barrel(0.74, 0.82, 0.053, 0.032, z=0.135, color="red")
    m.cy(0.24, 0.7, 0.03, z=0.06, color="metal", mat="M_metal"); m.cy(0.67, 0.73, 0.037, z=0.06, color="red")
    m.b((0, 0.7, 0.1), (0.034, 0.03, 0.1), 0.008, color="gun")
    m.dot((0, 0.785, 0.196), 0.014, color="gold", mat="M_metal")
    # Spare shells on the side the player sees.
    m.b((-0.052, 0.1, 0.1), (0.016, 0.24, 0.045), 0.006, color="leather")
    for i in range(4):
        y = 0.022 + i * 0.052
        m.cyl(0.02, 0.07, T(-0.068, y, 0.075), seg=10, bevel=0.005, smooth=True, color="red"); m.cyl(0.0215, 0.022, T(-0.068, y, 0.06), seg=10, bevel=0.004, smooth=True, color="gold", mat="M_metal")
    m.finish()
    p = W("Pump")
    p.cy(-0.1, 0.1, 0.056, seg=12, bevel=0.016, color="orange", shade=0.35)
    for i in range(5): p.cy(-0.077 + i * 0.034, -0.059 + i * 0.034, 0.064, seg=12, bevel=0.006, color="wood_light", shade=0.35)
    p.finish(loc=(0, 0.48, 0.062)); marks((0, 0.83, 0.135), (0, -0.015, -0.065), (-0.02, 0.48, -0.045))

def doublebarrel():
    m = W("doublebarrel")
    m.plate([(-0.11, -0.13), (-0.03, -0.15), (0.03, -0.01), (0.12, 0.03), (0.12, 0.1), (-0.06, 0.12), (-0.09, 0.02)], 0.085, bevel=0.024, color="wood_dark", shade=0.3)
    m.b((0, -0.07, -0.14), (0.094, 0.1, 0.022), 0.01, (-12, 0, 0), color="brass", mat="M_metal")
    m.guard(0.1, 0.02, "brass", 0.012)
    m.plate([(-0.08, 0.06), (0.16, 0.05), (0.16, 0.16), (-0.04, 0.17), (-0.09, 0.13)], 0.14, bevel=0.024, color="brass", mat="M_metal")
    for s in (-1, 1):
        x = s * 0.06
        m.barrel(0.14, 0.52, 0.056, 0.04, x, 0.13, color="gun", mat="M_metal", shade=0.3)
        m.barrel(0.5, 0.63, 0.057, 0.06, x * 1.32, 0.13, r2=0.079, depth=0.06, lip=0.012, color="brass", mat="M_metal")          # blunderbuss bells
        m.ring(0.5, 0.058, 0.012, x, 0.13, color="red")
        m.ring(0.2, 0.057, 0.01, x, 0.13, color="brass", mat="M_metal")
        m.plate([(-0.05, 0.15), (-0.02, 0.17), (-0.05, 0.22), (-0.1, 0.24), (-0.095, 0.215), (-0.07, 0.19)], 0.032, x=s * 0.038, bevel=0.008, color="red")
        # Hammers for horns, eyes to match: a grumpy little bull looks back at you.
        m.dot((s * 0.034, -0.088, 0.112), (0.02, 0.01, 0.024), color="white"); m.dot((s * 0.03, -0.096, 0.109), (0.009, 0.005, 0.012), seg=8, color="ink")
        m.b((s * 0.036, -0.093, 0.136), (0.052, 0.014, 0.014), 0.004, (0, s * -16, 0), color="wood_dark")
    m.plate([(0.14, 0.05), (0.42, 0.06), (0.44, 0.09), (0.4, 0.11), (0.14, 0.11)], 0.12, bevel=0.022, color="wood", shade=0.35)
    m.b((0, 0.32, 0.185), (0.02, 0.36, 0.016), 0.005, color="brass"); m.dot((0, 0.5, 0.2), 0.016, color="white")
    m.finish(); marks((0, 0.64, 0.13), (0, -0.03, -0.06), (-0.03, 0.31, -0.02))

def autoflak():
    m = W("autoflak")
    m.grip("gun", w=0.075); m.guard(0.1, 0.03, "gun", 0.012)
    m.plate([(-0.17, 0.03), (0.3, 0.03), (0.34, 0.08), (0.32, 0.17), (0.26, 0.2), (-0.13, 0.2), (-0.18, 0.15)], 0.13, bevel=0.024, color=OLIVE, shade=0.35)
    m.b((0, 0.1, 0.21), (0.05, 0.3, 0.03), 0.01, color="gun")
    # Drum magazine, fat as a cake tin.
    d = T(0, 0.2, -0.045, ry=90)
    m.cyl(0.125, 0.15, d @ T(z=-0.075), seg=18, bevel=0.02, smooth=True, color="gun", shade=0.3)
    for s in (-1, 1):
        m.cyl(0.085, 0.02, d @ T(z=s * 0.075 - 0.01), seg=16, bevel=0.007, smooth=True, color="orange")
        for i in range(6):
            a = math.radians(i * 60); m.dot((s * 0.085, 0.2 + math.cos(a) * 0.055, -0.045 + math.sin(a) * 0.055), (0.005, 0.014, 0.014), seg=6, rings=4, color="black")
    m.b((0, 0.2, 0.05), (0.11, 0.12, 0.08), 0.012, color="gun")
    # Perforated shroud with a wide chewing muzzle.
    m.barrel(0.3, 0.68, 0.068, 0.04, z=0.12, seg=12, color="metal_dark", mat="M_metal", shade=0.3)
    for y in (0.4, 0.47, 0.54):
        for a in range(-30, 211, 60): m.dot((math.cos(math.radians(a)) * 0.057, y, 0.12 + math.sin(math.radians(a)) * 0.057), (0.0145, 0.022, 0.0145), seg=6, rings=4, color="black")
    m.barrel(0.6, 0.74, 0.082, 0.05, z=0.12, r2=0.096, seg=12, lip=0.014, color="orange", shade=0.3)
    for i in range(6):
        a = math.radians(i * 60 + 30); m.b((math.cos(a) * 0.076, 0.745, 0.12 + math.sin(a) * 0.076), (0.034, 0.05, 0.034), 0.01, (0, -math.degrees(a), 0), color="gun")
    for i in range(3): m.b((0, -0.12 + i * 0.05, 0.115), (0.138, 0.022, 0.09), 0.004, (25, 0, 0), color="black" if i % 2 == 0 else "yellow")
    m.b((-0.09, 0.42, 0.03), (0.05, 0.09, 0.05), 0.014, color="gun")
    m.cy(0.34, 0.5, 0.034, z=0.02, color="gun")
    bar(m, -0.19, 0.075, 0.09, "orange", 0.05)
    m.finish(); marks((0, 0.78, 0.12), (0, -0.015, -0.065), (-0.04, 0.43, -0.03))

# ================================================================ smgs

def scrapsmg():
    m = W("scrapsmg")
    m.grip("wood_dark", w=0.066)
    for z in (-0.09, -0.03): m.b((0, -0.03, z), (0.078, 0.106, 0.03), 0.008, (8, 0, 0), color="metal_light")        # duct tape
    m.guard(0.09, 0.03, "metal", 0.01)
    m.plate([(-0.13, 0.04), (0.25, 0.045), (0.26, 0.15), (0.1, 0.17), (-0.12, 0.155)], 0.09, bevel=0.012, color="metal", mat="M_metal", shade=0.3)
    # Mismatched panels, each from a different dead appliance.
    m.b((-0.048, -0.03, 0.105), (0.012, 0.15, 0.09), 0.005, (3, 0, 0), color=TEAL); m.b((-0.05, 0.14, 0.1), (0.012, 0.15, 0.085), 0.005, (-4, 0, 0), color=RUST)
    m.b((0.048, 0.04, 0.1), (0.012, 0.25, 0.09), 0.005, (2, 0, 0), color="roof"); m.b((0, 0.02, 0.168), (0.082, 0.2, 0.014), 0.005, (-3, 0, 3), color="yellow")
    for y, z in ((-0.09, 0.14), (0.03, 0.07), (0.08, 0.135), (0.2, 0.065), (-0.09, 0.07), (0.2, 0.135)): bolt(m, -0.056, y, z)
    # Bean can suppressor on a water pipe.
    m.cy(0.24, 0.36, 0.028, z=0.105, color="brass", mat="M_metal"); m.ring(0.27, 0.03, 0.012, z=0.105, seg=8, color=RUST)
    m.barrel(0.34, 0.52, 0.058, 0.03, z=0.105, lip=0.005, depth=0.03, color="metal_light", mat="M_metal")
    m.cy(0.365, 0.495, 0.0605, z=0.105, bevel=0.002, color="red"); m.b((-0.058, 0.43, 0.112), (0.014, 0.07, 0.05), 0.02, color="white")
    for y in (0.345, 0.515): m.ring(y, 0.057, 0.006, z=0.105, color="metal_light", mat="M_metal")
    # Sardine-tin magazine.
    m.plate([(0.1, 0.05), (0.175, 0.05), (0.21, -0.1), (0.2, -0.2), (0.125, -0.185), (0.12, -0.08)], 0.056, bevel=0.012, color=RUST, shade=0.35)
    m.b((0, 0.155, -0.06), (0.07, 0.09, 0.03), 0.008, (8, 0, 0), color="metal_light")
    # Bent coat hanger stock.
    m.tube([(0, -0.12, 0.14), (0, -0.2, 0.15), (0, -0.27, 0.14), (0.005, -0.285, 0.06), (0, -0.27, -0.02), (0, -0.2, 0.02), (0, -0.12, 0.065)], 0.011, sides=6, color="metal_dark", mat="M_metal")
    m.b((0, -0.283, 0.06), (0.056, 0.04, 0.11), 0.018, color="cloth")
    m.b((0, 0.21, 0.185), (0.012, 0.03, 0.05), 0.004, (0, 12, 0), color="metal_dark"); m.ring(-0.09, 0.018, 0.006, z=0.188, seg=8, sides=5, color="metal_dark")
    m.finish(); marks((0, 0.53, 0.105), (0, -0.015, -0.065), (0, 0.16, -0.12))

def vector():
    m = W("vector")
    m.grip("gun", w=0.07, lean=0.02)
    # The magazine well drops down in front: a grinning shark.
    m.plate([(-0.18, 0.09), (-0.05, 0.05), (0.04, 0.05), (0.07, -0.05), (0.2, -0.05), (0.33, 0.055), (0.36, 0.11), (0.3, 0.17), (0.1, 0.205), (-0.12, 0.205), (-0.19, 0.17)], 0.105, bevel=0.022, color=TEAL, shade=0.35)
    m.plate([(0.09, -0.035), (0.2, -0.04), (0.32, 0.055), (0.25, 0.05), (0.13, 0.035)], 0.112, bevel=0.01, color="white")
    for s in (-1, 1):
        m.plate([(0.17, 0.045), (0.34, 0.07), (0.345, 0.1), (0.26, 0.095), (0.18, 0.075)], 0.012, x=s * 0.053, bevel=0.004, color="crimson_dark")
        for i in range(4):
            y = 0.198 + i * 0.036; z = 0.081 + i * 0.006
            m.poly([(-0.014, 0), (0.014, 0), (0, -0.024)], 0.006, T(s * 0.0585 + (0.006 if s > 0 else 0), y, z + 0.012, rz=90), color="white")
        m.dot((s * 0.052, 0.225, 0.135), (0.012, 0.026, 0.024), color="white"); m.dot((s * 0.06, 0.232, 0.132), (0.008, 0.012, 0.013), color="ink")
        m.b((s * 0.056, 0.228, 0.157), (0.014, 0.07, 0.016), 0.005, (-18, 0, 0), color="#1d6e68")
        for i in range(3): m.b((s * 0.053, 0.05 - i * 0.03, 0.12), (0.01, 0.01, 0.055), 0.003, (15, 0, 0), color="#1d6e68")
    m.plate([(-0.07, 0.195), (0.09, 0.2), (-0.0, 0.225), (-0.06, 0.29), (-0.09, 0.285)], 0.026, bevel=0.009, color=TEAL)      # dorsal fin
    m.plate([(0.08, -0.03), (0.17, -0.04), (0.185, -0.22), (0.095, -0.22)], 0.06, bevel=0.012, color="gun"); m.b((0, 0.14, -0.215), (0.07, 0.1, 0.03), 0.01, color="yellow")
    m.barrel(0.33, 0.47, 0.034, 0.02, z=0.105, color="gun", mat="M_metal"); m.barrel(0.43, 0.49, 0.043, 0.022, z=0.105, color="yellow")
    m.plate([(-0.17, 0.115), (-0.195, 0.12), (-0.23, 0.075), (-0.248, 0.082), (-0.225, 0.14), (-0.262, 0.212), (-0.24, 0.218), (-0.195, 0.17), (-0.17, 0.17)], 0.03, bevel=0.008, color=TEAL)     # tail
    for i in range(3): m.dot((0, -0.02 - i * 0.045, 0.206), (0.012, 0.014, 0.006), seg=6, rings=4, color="yellow")
    m.b((0, 0.2, 0.2), (0.016, 0.03, 0.03), 0.005, color="yellow")
    for s in (-1, 1): m.b((s * 0.028, -0.14, 0.215), (0.016, 0.03, 0.03), 0.005, color="yellow")
    m.finish(); marks((0, 0.5, 0.105), (0, -0.015, -0.065), (-0.03, 0.27, -0.045))

def plasmasmgs():
    m = W("plasmasmgs")
    m.grip("white", w=0.072); m.guard(0.09, 0.03, LILAC, 0.012)
    m.lathe([(0, -0.16), (0.055, -0.155), (0.08, -0.12), (0.086, -0.04), (0.078, 0.05), (0.055, 0.1), (0, 0.105)], T(0, 0.02, 0.12, rx=-90), seg=16, color="white", shade=0.25)
    m.b((0, -0.02, 0.19), (0.05, 0.16, 0.04), 0.018, color=CANDY)
    # Bubble chamber full of pink plasma.
    m.lathe([(0.03, 0), (0.06, 0.03), (0.07, 0.09), (0.06, 0.15), (0.03, 0.18)], T(0, 0.1, 0.12, rx=-90), seg=14, color="#ffd0ea", mat="M_glass")
    m.lathe([(0, 0), (0.034, 0.02), (0.046, 0.08), (0.034, 0.15), (0, 0.17)], T(0, 0.105, 0.12, rx=-90), seg=10, color=CANDY, mat="M_glow")
    for y in (0.115, 0.28): m.ring(y, 0.055, 0.017, z=0.12, color=LILAC)
    for a in (90, 210, 330): m.tube([(math.cos(math.radians(a)) * 0.066, y, 0.12 + math.sin(math.radians(a)) * 0.066) for y in (0.1, 0.2, 0.29)], 0.012, sides=6, color="white")
    m.barrel(0.27, 0.36, 0.05, 0.03, z=0.12, r2=0.036, color="white", inner="cyan", imat="M_glow", depth=0.03)
    for i in range(2): m.ring(0.315 + i * 0.04, 0.05 - i * 0.006, 0.011, z=0.12, color="cyan", mat="M_glow")
    m.plate([(0.1, 0.055), (0.17, 0.055), (0.155, -0.13), (0.09, -0.13)], 0.056, bevel=0.016, color=LILAC); m.b((0, 0.125, -0.04), (0.062, 0.03, 0.1), 0.01, (-3, 0, 0), color=CANDY, mat="M_glow")
    for s in (-1, 1):
        m.plate([(-0.12, 0.13), (0.03, 0.135), (-0.03, 0.17), (-0.16, 0.2)], 0.016, x=s * 0.084, bevel=0.006, color=LILAC)
    bar(m, -0.148, 0.075, 0.09, CANDY, 0.042, frame=NIGHT)
    m.finish(); marks((0, 0.375, 0.12), (0, -0.015, -0.065))

# ================================================================ rifles

def carbine():
    m = W("carbine")
    m.grip("gun", w=0.07); m.guard(0.09, 0.03, "gun", 0.011)
    stock(m, "white", L=0.2, w=0.08, pad="orange")
    m.plate([(-0.1, 0.04), (0.24, 0.04), (0.24, 0.17), (-0.07, 0.17), (-0.11, 0.13)], 0.095, bevel=0.018, color="blue", shade=0.35)
    m.b((0, 0.35, 0.105), (0.1, 0.26, 0.1), 0.024, color="white", shade=0.3)
    for s in (-1, 1):
        for i in range(3): m.b((s * 0.05, 0.28 + i * 0.065, 0.115), (0.012, 0.036, 0.03), 0.008, color="blue_dark")
    # Carry handle: the thing that makes it a carbine from fifty meters.
    m.plate([(-0.05, 0.165), (-0.02, 0.165), (0.0, 0.215), (0.14, 0.215), (0.17, 0.165), (0.2, 0.165), (0.17, 0.25), (-0.03, 0.25)], 0.04, bevel=0.009, color="gun")
    m.barrel(0.46, 0.66, 0.027, 0.016, z=0.115, color="metal_dark", mat="M_metal")
    m.barrel(0.6, 0.72, 0.044, 0.02, z=0.115, r2=0.038, color="orange")
    for y in (0.635, 0.67): m.ring(y, 0.042, 0.007, z=0.115, color="white")
    m.plate([(0.42, 0.15), (0.48, 0.15), (0.465, 0.225), (0.445, 0.225)], 0.02, bevel=0.006, color="orange")
    m.plate([(0.09, 0.05), (0.18, 0.05), (0.2, -0.06), (0.25, -0.16), (0.17, -0.2), (0.115, -0.1)], 0.06, bevel=0.014, color="orange", shade=0.35)
    m.b((0, 0.125, 0.04), (0.085, 0.12, 0.03), 0.01, color="blue_dark")
    m.b((-0.05, 0.05, 0.11), (0.012, 0.06, 0.06), 0.02, color="white"); m.poly([(math.cos(math.radians(90 + i * 36)) * (0.024 if i % 2 == 0 else 0.011), math.sin(math.radians(90 + i * 36)) * (0.024 if i % 2 == 0 else 0.011)) for i in range(10)], 0.006, T(-0.0555, 0.05, 0.11, rz=90), color="orange")
    m.finish(); marks((0, 0.73, 0.115), (0, -0.015, -0.065), (-0.03, 0.36, -0.01))

def marksman():
    m = W("marksman")
    m.plate([(-0.07, -0.13), (0.0, -0.14), (0.05, 0.05), (-0.05, 0.07)], 0.068, bevel=0.02, color="wood", shade=0.3)
    m.guard(0.09, 0.02, "brass", 0.01); stock(m, "wood", L=0.2, w=0.078, pad="brass")
    m.b((0, -0.17, 0.135), (0.06, 0.13, 0.04), 0.016, color="leaf_dark")
    m.plate([(-0.09, 0.05), (0.22, 0.04), (0.5, 0.06), (0.53, 0.09), (0.5, 0.12), (0.2, 0.15), (-0.09, 0.15)], 0.082, bevel=0.02, color="wood", shade=0.35)
    m.plate([(-0.08, 0.1), (0.2, 0.1), (0.24, 0.14), (0.2, 0.168), (-0.08, 0.168)], 0.088, bevel=0.014, color="leaf_dark", shade=0.25)
    m.barrel(0.2, 0.95, 0.025, 0.014, z=0.128, color="gun", mat="M_metal"); m.barrel(0.87, 0.98, 0.038, 0.017, z=0.128, color="brass", mat="M_metal")
    m.ring(0.55, 0.026, 0.012, z=0.128, color="brass", mat="M_metal")
    m.scope(-0.1, 0.27, 0.235, 0.05, color="leaf_dark", lens="cyan", band="brass")
    # Neckerchief tied around the fore-end.
    m.b((0, 0.44, 0.095), (0.094, 0.05, 0.088), 0.02, (0, 0, 4), color="red"); m.dot((-0.05, 0.44, 0.1), 0.02, color="red")
    m.plate([(0.43, 0.1), (0.46, 0.1), (0.42, 0.0), (0.37, 0.02)], 0.01, x=-0.056, bevel=0.003, color="red"); m.plate([(0.43, 0.1), (0.46, 0.1), (0.49, 0.03), (0.45, 0.01)], 0.01, x=-0.062, bevel=0.003, color="crimson")
    m.tube([(0.04, 0.02, 0.145), (0.08, 0.0, 0.14), (0.1, -0.02, 0.11)], 0.01, color="metal_light", mat="M_metal"); m.dot((0.105, -0.025, 0.1), 0.021, color="gun")
    m.b((0, 0.14, 0.02), (0.05, 0.09, 0.07), 0.012, color="gun")
    m.finish(); marks((0, 0.99, 0.128), (0, -0.015, -0.065), (-0.02, 0.36, -0.015))

def sniper():
    m = W("sniper")
    m.grip("gun", w=0.08); m.guard(0.1, 0.03, "gun", 0.013)
    stock(m, TAN, y=-0.09, z=0.1, L=0.2, w=0.1, drop=0.06, pad="gun")
    m.b((0, -0.2, 0.155), (0.07, 0.14, 0.05), 0.02, color="gun")
    m.plate([(-0.12, 0.035), (0.42, 0.035), (0.46, 0.08), (0.44, 0.15), (0.38, 0.19), (-0.1, 0.19), (-0.13, 0.15)], 0.13, bevel=0.024, color=TAN, shade=0.35)
    for i in range(3): m.b((0, 0.31 + i * 0.045, 0.113), (0.138, 0.02, 0.1), 0.004, (-25, 0, 0), color="crimson" if i % 2 == 0 else "white")
    m.barrel(0.42, 1.08, 0.04, 0.024, z=0.12, color="gun", mat="M_metal", shade=0.3)
    for i in range(5): m.cy(0.47 + i * 0.045, 0.495 + i * 0.045, 0.056, z=0.12, bevel=0.006, color="metal_dark", mat="M_metal")
    # A muzzle brake like an anvil.
    m.plate([(1.05, 0.085), (1.12, 0.05), (1.25, 0.05), (1.25, 0.19), (1.12, 0.19), (1.05, 0.155)], 0.15, bevel=0.02, color="crimson", shade=0.35)
    for y in (1.125, 1.18): m.b((0, y, 0.12), (0.16, 0.026, 0.075), 0.006, color="black")
    m.barrel(1.22, 1.27, 0.05, 0.03, z=0.12, color="gun", mat="M_metal")
    m.scope(-0.13, 0.36, 0.28, 0.066, color="gun", lens="red", band="crimson")
    m.b((0, 0.17, -0.03), (0.075, 0.14, 0.13), 0.016, (6, 0, 0), color="gun"); m.b((0, 0.177, -0.09), (0.085, 0.15, 0.03), 0.01, (6, 0, 0), color="crimson")
    for s in (-1, 1):                                              # folded bipod
        m.tube([(s * 0.05, 0.62, 0.075), (s * 0.075, 0.85, 0.045)], 0.015, color="metal_dark", mat="M_metal"); m.dot((s * 0.077, 0.87, 0.043), (0.025, 0.035, 0.025), color="crimson")
    m.b((0, 0.62, 0.085), (0.13, 0.05, 0.04), 0.012, color="gun")
    m.tube([(0.06, 0.0, 0.15), (0.11, -0.02, 0.15), (0.13, -0.05, 0.13)], 0.013, color="metal_light", mat="M_metal"); m.dot((0.135, -0.06, 0.12), 0.028, color="crimson")
    m.finish(); marks((0, 1.28, 0.12), (0, -0.015, -0.065), (-0.03, 0.36, -0.03))

def pulsedmr():
    m = W("pulsedmr")
    m.grip(NIGHT, w=0.072); m.guard(0.09, 0.03, "cyan", 0.012)
    m.plate([(-0.2, 0.05), (-0.06, 0.05), (0.2, 0.035), (0.36, 0.06), (0.4, 0.1), (0.36, 0.15), (0.1, 0.2), (-0.17, 0.2), (-0.22, 0.15)], 0.11, bevel=0.03, color="white", shade=0.3)
    m.plate([(-0.14, 0.085), (0.12, 0.075), (0.3, 0.095), (0.12, 0.13), (-0.14, 0.13)], 0.118, bevel=0.008, color=NIGHT)
    for i in range(4): m.b((0, -0.09 + i * 0.066, 0.105), (0.126, 0.04, 0.026), 0.008, color="cyan" if i < 3 else CANDY, mat="M_glow")     # every fourth shot
    # Four floating pulse rings around a light core.
    m.cy(0.36, 0.92, 0.019, z=0.11, seg=10, color="cyan", mat="M_glow")
    for z, s in ((0.165, 1), (0.055, 1)): m.b((0, 0.62, z), (0.036, 0.56, 0.03), 0.01, color="white", shade=0.2)
    for i in range(4): m.ring(0.46 + i * 0.12, 0.07 - i * 0.004, 0.018, z=0.11, seg=18, color=LILAC if i < 3 else CANDY)
    m.barrel(0.88, 0.96, 0.05, 0.028, z=0.11, r2=0.06, color="white", inner="cyan", imat="M_glow", depth=0.03)
    # Halo sight.
    m.b((0, 0.06, 0.21), (0.04, 0.08, 0.04), 0.012, color=NIGHT); m.ring(0.06, 0.044, 0.011, z=0.265, seg=16, color="white"); m.dot((0, 0.06, 0.265), 0.009, color="red", mat="M_glow")
    m.plate([(0.08, 0.05), (0.18, 0.045), (0.2, -0.1), (0.11, -0.12)], 0.062, bevel=0.016, color=LILAC, shade=0.2)
    bar(m, -0.225, 0.08, 0.09, "cyan", 0.046, frame=NIGHT)
    m.finish(); marks((0, 0.975, 0.11), (0, -0.015, -0.065), (-0.03, 0.31, -0.015))

# ================================================================ sprays

def tank(m, x, y0, y1, z, r, color, band, glass=False, **k):
    h = y1 - y0; e = r * 0.55
    m.lathe([(0, 0), (r * 0.6, e * 0.18), (r * 0.92, e * 0.6), (r, e), (r, h - e), (r * 0.92, h - e * 0.6), (r * 0.6, h - e * 0.18), (0, h)], T(x, y0, z, rx=-90), seg=14, color=color, mat="M_glass" if glass else "M_vcol", **k)
    if band:
        for t in (0.28, 0.72): m.ring(y0 + h * t, r, r * 0.13, x, z, seg=14, sides=5, color=band)

def flamethrower():
    m = W("flamethrower")
    m.grip("gun", w=0.075); m.guard(0.1, 0.03, "gun", 0.012)
    m.plate([(-0.12, 0.03), (0.36, 0.03), (0.4, 0.075), (0.36, 0.12), (-0.12, 0.12)], 0.11, bevel=0.022, color="gun", shade=0.3)
    for s in (-1, 1):
        tank(m, s * 0.072, -0.17, 0.25, 0.17, 0.07, "red", "brass", shade=0.35)
        m.cy(0.24, 0.275, 0.022, s * 0.072, 0.17, seg=10, color="brass", mat="M_metal")
        # Pressure dials on the tank ends, both well past sensible.
        m.cy(-0.19, -0.15, 0.048, s * 0.072, 0.17, seg=12, color="brass", mat="M_metal"); m.cy(-0.194, -0.18, 0.038, s * 0.072, 0.17, seg=12, bevel=0.003, color="white")
        m.b((s * 0.072 + 0.01, -0.196, 0.18), (0.036, 0.006, 0.009), 0, (0, -45, 0), color="red"); m.dot((s * 0.072, -0.196, 0.17), 0.008, seg=6, rings=4, color="ink")
        m.tube([(s * 0.072, 0.27, 0.17), (s * 0.07, 0.33, 0.17), (s * 0.04, 0.38, 0.14), (0, 0.42, 0.1)], 0.015, color="brass", mat="M_metal")
    m.b((0, 0.04, 0.24), (0.05, 0.16, 0.03), 0.012, color="gun")
    for y in (-0.03, 0.11): m.b((0, y, 0.22), (0.04, 0.03, 0.05), 0.01, color="gun")
    m.cy(0.36, 0.6, 0.033, z=0.085, color="metal", mat="M_metal")
    for i in range(3): m.ring(0.43 + i * 0.045, 0.035, 0.011, z=0.085, seg=12, color="brass", mat="M_metal")
    m.barrel(0.58, 0.76, 0.045, 0.074, z=0.085, r2=0.092, depth=0.13, lip=0.012, seg=16, color="orange", inner="black", shade=0.3)
    m.ring(0.745, 0.088, 0.012, z=0.085, seg=16, color="black")
    # Pilot light: a little candle that never goes out.
    m.tube([(0, 0.5, 0.05), (0, 0.6, -0.01), (0, 0.72, -0.015)], 0.012, color="metal_dark"); m.cy(0.71, 0.74, 0.018, z=-0.015, seg=8, color="brass")
    m.lathe([(0, 0), (0.02, 0.018), (0.018, 0.035), (0, 0.075)], T(0, 0.74, -0.015, rx=-70), seg=8, color="amber", mat="M_glow")
    m.poly([(0, -0.02), (0.028, -0.012), (0.03, 0.015), (0.012, 0.052), (0.008, 0.026), (-0.006, 0.066), (-0.03, 0.02), (-0.028, -0.012)], 0.034, T(-0.151, 0.04, 0.162, rz=-90), color="yellow")
    bar(m, -0.145, 0.05, 0.075, "orange", 0.034)
    m.finish(); marks((0, 0.77, 0.085), (0, -0.015, -0.065), (-0.02, 0.44, 0.005))

def snowflake(m, M, r, color="white", mat="M_vcol", w=0.2, d=0.012):
    """Six chunky arms in the XY plane of M."""
    for i in range(3): m.box(r * 2, r * w, d, M @ T(rz=i * 60), bevel=d * 0.3, color=color, mat=mat)
    for i in range(6):
        for s in (-1, 1): m.box(r * 0.36, r * w * 0.8, d, M @ T(rz=i * 60) @ T(r * 0.72, s * r * 0.12, 0, rz=s * 50), bevel=0, color=color, mat=mat)

def cryo():
    m = W("cryo")
    m.grip("blue_dark", w=0.075); m.guard(0.1, 0.03, "white", 0.012)
    m.plate([(-0.15, 0.03), (0.32, 0.03), (0.36, 0.08), (0.3, 0.13), (-0.15, 0.14)], 0.12, bevel=0.026, color="white", shade=0.3)
    # Snow globe tank.
    m.dot((0, 0.08, 0.225), (0.115, 0.115, 0.115), seg=16, rings=10, color="ice", mat="M_glass")
    m.torus(0.095, 0.022, T(0, 0.08, 0.15), seg=16, color="blue")
    m.dot((0, 0.08, 0.185), (0.09, 0.09, 0.045), seg=12, rings=6, color="white")
    snowflake(m, T(0, 0.08, 0.255, rx=90) @ T(z=-0.006), 0.055, "cyan", "M_glow", 0.24)
    for p in ((0.05, 0.12, 0.27), (-0.055, 0.05, 0.27), (0.03, 0.03, 0.3), (-0.03, 0.13, 0.3)): m.dot(p, 0.01, seg=6, rings=4, color="white")
    m.lathe([(0, 0.045), (0.03, 0.04), (0.05, 0.022), (0.06, -0.004)], T(0, 0.08, 0.333), seg=12, color="blue") ; m.dot((0, 0.08, 0.385), 0.018, color="white")
    m.tube(smooth([(0, -0.01, 0.17), (0, -0.075, 0.21), (0, -0.125, 0.185), (0, -0.13, 0.11)]), 0.019, color="blue")
    m.barrel(0.3, 0.56, 0.05, 0.03, z=0.085, color="blue", shade=0.3)
    for i in range(3): m.cy(0.35 + i * 0.055, 0.38 + i * 0.055, 0.066, z=0.085, bevel=0.01, color="white")
    m.barrel(0.54, 0.7, 0.05, 0.075, z=0.085, r2=0.095, depth=0.1, lip=0.014, seg=16, color="ice", inner="cyan", imat="M_glow", shade=0.2)
    for x, y, l in ((-0.06, 0.66, 0.09), (-0.02, 0.675, 0.13), (0.03, 0.67, 0.1), (0.068, 0.65, 0.07), (-0.04, 0.6, 0.06), (0.05, 0.58, 0.05)):
        m.cyl(0.0, l, T(x, y, 0.02 - l + 0.0 + abs(x) * 0.4), r2=0.018, seg=6, color="ice")                                  # icicles
    for x, y in ((-0.05, 0.6), (0.03, 0.62), (-0.005, 0.66)): m.dot((x, y, 0.085 + math.sqrt(max(0.0, 0.082 ** 2 - x * x))), (0.035, 0.045, 0.016), color="white")
    bar(m, -0.165, 0.05, 0.08, "cyan", 0.044, frame="blue_dark")
    m.finish(); marks((0, 0.72, 0.085), (0, -0.015, -0.065), (-0.03, 0.42, -0.02))

def acidhose():
    m = W("acidhose")
    m.grip("gun", w=0.075); m.guard(0.1, 0.03, "yellow", 0.012)
    m.plate([(-0.15, 0.03), (0.3, 0.03), (0.34, 0.075), (0.3, 0.12), (-0.15, 0.13)], 0.12, bevel=0.024, color="yellow", shade=0.35)
    for i in range(4): m.b((0, -0.09 + i * 0.09, 0.075), (0.127, 0.03, 0.07), 0.003, (28, 0, 0), color="black")
    # Pickle jar of acid, lid down, something bobbing inside.
    m.lathe([(0.06, 0), (0.105, 0.02), (0.115, 0.07), (0.115, 0.14), (0.085, 0.18), (0.0, 0.19)], T(0, 0.06, 0.15), seg=16, color="#e6ffb0", mat="M_glass")
    m.lathe([(0, 0.005), (0.09, 0.022), (0.1, 0.06), (0.098, 0.105), (0.05, 0.118), (0, 0.112)], T(0, 0.06, 0.15), seg=14, color="acid", mat="M_glow")
    m.cyl(0.1, 0.04, T(0, 0.06, 0.12), seg=16, bevel=0.01, smooth=True, color="purple", shade=0.2)
    for x, y, z, r in ((0.04, 0.09, 0.285, 0.018), (-0.03, 0.04, 0.29, 0.013), (-0.05, 0.1, 0.275, 0.011)): m.dot((x, y, z), r, seg=8, rings=5, color="acid", mat="M_glow")
    m.dot((-0.085, 0.03, 0.235), (0.02, 0.022, 0.022), color="white"); m.dot((-0.103, 0.03, 0.237), (0.006, 0.01, 0.012), color="ink")
    # Real garden hose, looped, and a brass nozzle.
    m.tube(smooth([(-0.08, 0.1, 0.14), (-0.115, 0.17, 0.16), (-0.1, 0.27, 0.15), (-0.03, 0.34, 0.15), (0.055, 0.365, 0.1), (0.03, 0.385, 0.025), (-0.05, 0.4, 0.045), (-0.055, 0.42, 0.12), (0.01, 0.445, 0.14), (0.02, 0.48, 0.09)]), 0.021, sides=7, color="leaf")
    m.cy(0.32, 0.6, 0.038, z=0.08, color="gun", mat="M_metal"); m.cy(0.46, 0.55, 0.054, z=0.08, seg=8, color="purple", bevel=0.012)
    m.barrel(0.58, 0.78, 0.056, 0.024, z=0.08, r2=0.036, color="brass", mat="M_metal", inner="acid", imat="M_glow", depth=0.02)
    m.ring(0.6, 0.056, 0.014, z=0.08, color="brass", mat="M_metal"); m.ring(0.77, 0.034, 0.012, z=0.08, color="purple")
    m.lathe([(0, 0), (0.018, 0.014), (0.017, 0.03), (0, 0.075)], T(0, 0.765, -0.02), seg=8, color="acid", mat="M_glow")               # drip
    bar(m, -0.165, 0.05, 0.08, "acid", 0.044)
    m.finish(); marks((0, 0.79, 0.08), (0, -0.015, -0.065), (-0.03, 0.31, -0.03))

# ================================================================ heavy

def grenadelauncher():
    m = W("grenadelauncher")
    m.grip("gun", w=0.08); m.guard(0.1, 0.02, "gun", 0.013)
    m.plate([(-0.2, 0.05), (-0.02, 0.03), (0.06, 0.03), (0.06, 0.23), (-0.12, 0.22), (-0.21, 0.17)], 0.13, bevel=0.026, color="orange", shade=0.35)
    m.b((0, 0.2, 0.255), (0.06, 0.34, 0.04), 0.014, color="gun"); m.b((0, 0.2, 0.02), (0.07, 0.34, 0.036), 0.012, color="gun")
    m.plate([(0.32, 0.01), (0.4, 0.03), (0.4, 0.23), (0.32, 0.27)], 0.12, bevel=0.022, color="orange", shade=0.35)
    # Tennis-ball bore.
    m.barrel(0.38, 0.62, 0.08, 0.058, z=0.185, seg=16, lip=0.012, depth=0.12, color="gun", mat="M_metal", shade=0.3)
    m.barrel(0.56, 0.65, 0.096, 0.062, z=0.185, seg=16, lip=0.016, depth=0.06, color="orange", shade=0.3)
    for i in range(3): m.ring(0.43 + i * 0.045, 0.08, 0.009, z=0.185, seg=16, sides=5, color="metal_dark")
    m.cy(0.38, 0.55, 0.042, z=0.07, color="wood", bevel=0.014, shade=0.3)
    m.plate([(0.52, 0.27), (0.56, 0.27), (0.56, 0.34), (0.54, 0.34)], 0.018, bevel=0.005, color="white"); m.ring(-0.03, 0.03, 0.009, z=0.28, seg=10, color="white")
    bar(m, -0.215, 0.075, 0.095, "yellow", 0.05, ticks=5)
    m.finish()
    c = W("Cylinder"); c.cy(-0.12, 0.12, 0.115, seg=18, bevel=0.02, color="metal_dark", mat="M_metal", shade=0.2)
    for i in range(6):
        a = math.radians(60 * i); x, z = math.cos(a) * 0.07, math.sin(a) * 0.07
        c.cy(-0.128, -0.1, 0.03, x, z, seg=10, bevel=0.005, color="gold", mat="M_metal"); c.dot((x, 0.115, z), (0.032, 0.026, 0.032), seg=10, rings=6, color="yellow")
        a += math.radians(30); c.dot((math.cos(a) * 0.12, 0.01, math.sin(a) * 0.12), (0.02, 0.085, 0.02), seg=6, rings=6, color="black")
    c.finish(loc=(0, 0.19, 0.135)); marks((0, 0.66, 0.185), (0, -0.015, -0.07), (-0.03, 0.46, -0.0))

def minigun():
    m = W("minigun")
    m.grip("gun", w=0.08); z0 = 0.13
    m.plate([(-0.22, 0.03), (0.2, 0.02), (0.24, 0.07), (0.24, 0.2), (0.18, 0.25), (-0.17, 0.25), (-0.23, 0.2)], 0.19, bevel=0.034, color="yellow", shade=0.35)
    for i in range(3): m.b((0, 0.05 + i * 0.055, 0.13), (0.198, 0.026, 0.19), 0.006, (24, 0, 0), color="black")
    m.cy(0.22, 0.34, 0.125, z=z0, seg=18, bevel=0.02, color="gun", mat="M_metal", shade=0.3); m.ring(0.335, 0.11, 0.018, z=z0, seg=18, color="yellow")
    # Suitcase handle on top, belt feeding from a lunchbox.
    m.tube([(0, -0.06, 0.23), (0, -0.05, 0.31), (0, 0.0, 0.345), (0, 0.1, 0.345), (0, 0.15, 0.31), (0, 0.16, 0.23)], 0.021, sides=8, color="gun"); m.cy(-0.0, 0.1, 0.031, z=0.345, seg=10, color="red", bevel=0.01)
    m.b((0.17, 0.05, 0.02), (0.14, 0.26, 0.2), 0.024, color="red", shade=0.35); m.b((0.17, 0.05, 0.125), (0.15, 0.27, 0.03), 0.012, color="crimson_dark")
    for i in range(6):
        t = i / 5; m.dot((0.17 - 0.07 * t, 0.05, 0.14 + 0.09 * math.sin(t * 2.6)), (0.016, 0.055, 0.016), seg=6, rings=5, color="gold", mat="M_metal")
    for s in (-1, 1): m.cy(-0.235, -0.215, 0.022, s * 0.062, 0.1, seg=10, color="gun")
    bar(m, -0.24, 0.07, 0.125, "amber", 0.05, ticks=4)
    m.finish()
    b = W("Barrels"); b.cy(0, 0.84, 0.026, seg=8, color="gun")
    for i in range(6):
        a = math.radians(60 * i); x, z = math.cos(a) * 0.07, math.sin(a) * 0.07
        b.barrel(0, 0.88, 0.027, 0.017, x, z, seg=8, lip=0.004, depth=0.04, color="metal_light" if i % 2 else "metal", mat="M_metal")
    for y in (0.16, 0.46, 0.76): b.cy(y, y + 0.05, 0.108, seg=16, bevel=0.012, color="yellow" if y > 0.7 else "gun")
    b.finish(loc=(0, 0.32, z0)); marks((0, 1.21, z0), (0, -0.015, -0.07), (-0.15, 0.2, 0.0))

def laserchain():
    """The Rotary Minigun's rich cousin: the same body, handle and six turning barrels, but white, with light where the bullets were."""
    m = W("laserchain"); HOT = "#ff3b5c"; z0 = 0.13
    m.grip(NIGHT, w=0.08)
    m.plate([(-0.22, 0.03), (0.2, 0.02), (0.24, 0.07), (0.24, 0.2), (0.18, 0.25), (-0.17, 0.25), (-0.23, 0.2)], 0.19, bevel=0.034, color="white", shade=0.3)
    m.plate([(-0.15, 0.08), (0.12, 0.075), (0.17, 0.135), (0.12, 0.19), (-0.15, 0.19)], 0.2, bevel=0.01, color=NIGHT)
    for i in range(3): m.b((0, -0.095 + i * 0.085, 0.133), (0.208, 0.05, 0.03), 0.01, color=HOT, mat="M_glow")
    m.cy(0.22, 0.34, 0.125, z=z0, seg=18, bevel=0.02, color=NIGHT, mat="M_metal", shade=0.3); m.ring(0.335, 0.11, 0.018, z=z0, seg=18, color=HOT, mat="M_glow")
    # The minigun's suitcase handle, and a glass power cell where its lunchbox of bullets hangs.
    m.tube([(0, -0.06, 0.23), (0, -0.05, 0.31), (0, 0.0, 0.345), (0, 0.1, 0.345), (0, 0.15, 0.31), (0, 0.16, 0.23)], 0.021, sides=8, color=NIGHT); m.cy(0.0, 0.1, 0.031, z=0.345, seg=10, color=HOT, bevel=0.01)
    for y in (-0.07, 0.15): m.cy(y, y + 0.045, 0.078, 0.175, 0.045, seg=14, bevel=0.014, color="white", shade=0.3)
    m.cy(-0.03, 0.155, 0.06, 0.175, 0.045, seg=14, color=HOT, mat="M_glow")
    for y in (0.02, 0.085): m.ring(y, 0.062, 0.008, x=0.175, z=0.045, seg=14, color="gold", mat="M_metal")
    m.tube(smooth([(0.175, 0.19, 0.06), (0.17, 0.25, 0.09), (0.13, 0.28, 0.15), (0.1, 0.27, 0.19)]), 0.014, sides=6, color=HOT, mat="M_glow")
    for s in (-1, 1): m.cy(-0.235, -0.215, 0.022, s * 0.062, 0.1, seg=10, color=NIGHT)
    bar(m, -0.24, 0.07, 0.125, "red", 0.05, ticks=4)
    m.finish()
    b = W("Barrels"); b.cy(0, 0.84, 0.03, seg=10, color=HOT, mat="M_glow")
    for i in range(6):
        a = math.radians(60 * i); x, z = math.cos(a) * 0.07, math.sin(a) * 0.07
        b.barrel(0, 0.86, 0.025, 0.016, x, z, seg=8, lip=0.004, depth=0.03, color="white" if i % 2 else "metal_light", mat="M_metal", inner=HOT, imat="M_glow")
        b.dot((x, 0.862, z), (0.018, 0.024, 0.018), seg=8, rings=6, color="pink", mat="M_glow")
    for y in (0.16, 0.46, 0.76): b.cy(y, y + 0.05, 0.108, seg=16, bevel=0.012, color="white" if y > 0.7 else NIGHT)
    for y in (0.235, 0.535, 0.735): b.ring(y, 0.1, 0.008, seg=16, color=HOT, mat="M_glow")
    b.finish(loc=(0, 0.32, z0)); marks((0, 1.21, z0), (0, -0.015, -0.07), (-0.15, 0.2, 0.0))

def rocketpod():
    m = W("rocketpod"); C = "#4aa06a"; zc = 0.175
    m.grip("gun", w=0.08); m.guard(0.1, 0.02, "gun", 0.013)
    m.plate([(-0.2, zc - 0.125), (0.56, zc - 0.125), (0.58, zc - 0.095), (0.58, zc + 0.095), (0.56, zc + 0.125), (-0.2, zc + 0.125), (-0.22, zc + 0.095), (-0.22, zc - 0.095)], 0.25, bevel=0.028, color=C, shade=0.35)
    for y in (-0.12, 0.2, 0.5): m.b((0, y, zc), (0.272, 0.05, 0.272), 0.024, color="white", shade=0.3)
    m.b((0, 0.36, zc), (0.256, 0.1, 0.1), 0.004, color="yellow")
    for s in (-1, 1):
        for i in range(3): m.b((s * 0.127, 0.325 + i * 0.035, zc), (0.008, 0.014, 0.1), 0.002, (25, 0, 0), color="black")
    for s in (-1, 1):
        for t in (-1, 1):
            m.barrel(0.55, 0.62, 0.059, 0.05, s * 0.062, zc + t * 0.062, seg=14, lip=0.007, depth=0.1, color="gun", mat="M_metal")
            m.cy(-0.245, -0.2, 0.04, s * 0.076, zc + t * 0.066, r2=0.05, seg=12, color="gun", mat="M_metal"); m.cy(-0.249, -0.24, 0.027, s * 0.076, zc + t * 0.066, seg=10, bevel=0.002, color="orange", mat="M_glow")
    m.b((-0.1, 0.05, zc + 0.155), (0.05, 0.12, 0.08), 0.014, color="gun"); m.cy(-0.02, 0.0, 0.026, -0.1, zc + 0.155, seg=10, color="cyan", mat="M_glow")
    m.tube([(0, 0.02, zc + 0.115), (0, 0.04, zc + 0.185), (0, 0.24, zc + 0.185), (0, 0.26, zc + 0.115)], 0.02, sides=8, color="gun")
    bar(m, -0.235, zc - 0.075, 0.15, "red", 0.044)
    m.finish()
    # One object per rocket so code can hide them as they leave.
    n = 1
    for t in (1, -1):
        for s in (-1, 1):
            r = W("Rocket%d" % n); n += 1
            r.lathe([(0.045, -0.1), (0.045, 0), (0.042, 0.03), (0.03, 0.062), (0.014, 0.085), (0, 0.09)], T(rx=-90), seg=12, color="red"); r.ring(-0.002, 0.044, 0.007, seg=10, sides=3, color="white")
            for e in (-1, 1): r.dot((e * 0.015, 0.042, 0.031), (0.009, 0.013, 0.012), seg=5, rings=4, color="ink")
            r.finish(loc=(s * 0.062, 0.6, zc + t * 0.062))
    marks((0, 0.72, zc), (0, -0.015, -0.055), (-0.13, 0.34, 0.03))
    for i, (s, t) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1))): empty("Muzzle%d" % (i + 2), loc=(s * 0.062, 0.72, zc + t * 0.062))

# ================================================================ energy

def arccannon():
    m = W("arccannon"); zc = 0.13
    m.grip(NIGHT, w=0.08); m.guard(0.1, 0.03, "brass", 0.013)
    m.lathe([(0, -0.24), (0.08, -0.235), (0.115, -0.19), (0.125, -0.08), (0.12, 0.05), (0.09, 0.12), (0, 0.13)], T(0, 0.02, zc, rx=-90), seg=18, color="purple", shade=0.35)
    for y in (-0.16, 0.06): m.ring(y, 0.12, 0.018, z=zc, seg=18, color="brass", mat="M_metal")
    # Copper-wound coil stack shrinking toward a big toroid.
    m.cy(0.12, 0.5, 0.055, z=zc, r2=0.045, color="white")
    for i in range(7): m.ring(0.165 + i * 0.043, 0.07 - i * 0.003, 0.019, z=zc, seg=12, color="#e08a4a", mat="M_metal")
    m.ring(0.52, 0.1, 0.042, z=zc, seg=16, sides=7, color="brass", mat="M_metal"); m.cy(0.48, 0.56, 0.065, z=zc, color=NIGHT)
    for a in (90, 210, 330):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        m.tube([(c * 0.1, 0.53, zc + s * 0.1), (c * 0.13, 0.62, zc + s * 0.13), (c * 0.09, 0.72, zc + s * 0.09)], 0.022, sides=6, r_end=0.012, color="white"); m.dot((c * 0.085, 0.735, zc + s * 0.085), 0.026, seg=8, rings=5, color="cyan", mat="M_glow")
    m.dot((0, 0.64, zc), 0.05, seg=12, rings=8, color="cyan", mat="M_glow")
    # Vacuum tubes on top, glowing like jars of fireflies.
    m.b((0, -0.05, zc + 0.118), (0.09, 0.2, 0.03), 0.012, color=NIGHT)
    for y in (-0.11, -0.04, 0.03):
        m.lathe([(0.026, 0), (0.032, 0.03), (0.026, 0.065), (0, 0.08)], T(0, y, zc + 0.13), seg=8, color="ice", mat="M_glass"); m.dot((0, y, zc + 0.158), (0.013, 0.013, 0.024), seg=6, rings=4, color="cyan", mat="M_glow"); m.torus(0.028, 0.008, T(0, y, zc + 0.134), seg=8, sides=4, color="brass", mat="M_metal")
    for s in (-1, 1): m.tube([(s * 0.1, -0.1, 0.07), (s * 0.16, 0.0, 0.05), (s * 0.15, 0.13, 0.06), (s * 0.06, 0.18, 0.1)], 0.016, color="cyan")
    m.cy(-0.225, -0.2, 0.088, z=zc, seg=16, color=NIGHT)
    bar(m, -0.23, zc - 0.055, 0.11, "cyan", 0.05, ticks=4, frame="brass")
    m.finish(); marks((0, 0.75, zc), (0, -0.015, -0.065), (-0.05, 0.28, -0.02))

def railgun():
    m = W("railgun"); zc = 0.14
    m.grip(NIGHT, w=0.08); m.guard(0.1, 0.03, "gold", 0.013)
    m.plate([(-0.24, 0.06), (-0.08, 0.03), (0.16, 0.03), (0.22, 0.07), (0.22, 0.21), (0.14, 0.25), (-0.18, 0.25), (-0.26, 0.2)], 0.15, bevel=0.034, color="white", shade=0.3)
    m.plate([(-0.18, 0.1), (0.1, 0.09), (0.15, 0.14), (0.1, 0.19), (-0.18, 0.19)], 0.16, bevel=0.01, color=NIGHT)
    for i in range(3): m.b((0, -0.12 + i * 0.075, 0.14), (0.168, 0.045, 0.03), 0.01, (0, 0, 0), color="purple", mat="M_glow")
    # Two huge tuning-fork rails around a caught black hole.
    for t in (-1, 1):
        z = lambda v: zc + t * v
        m.plate([(0.16, z(0.045)), (0.22, z(0.115)), (0.42, z(0.13)), (0.52, z(0.09)), (0.98, z(0.075)), (1.05, z(0.045)), (0.98, z(0.03)), (0.5, z(0.035)), (0.4, z(0.09)), (0.26, z(0.085)), (0.2, z(0.045))], 0.1, bevel=0.012, color="white", shade=0.2)
        m.b((0, 0.76, z(0.033)), (0.05, 0.5, 0.016), 0.005, color="purple", mat="M_glow")
        for y in (0.56, 0.72, 0.88): m.b((0, y, z(0.066)), (0.114, 0.045, 0.05), 0.012, color="gold", mat="M_metal")
    for y in (0.64, 0.8):
        for s in (-1, 1): m.b((s * 0.056, y, zc), (0.014, 0.05, 0.13), 0.006, color=NIGHT)
    m.b((0, -0.02, 0.268), (0.05, 0.22, 0.03), 0.01, color="gold", mat="M_metal"); m.ring(0.05, 0.04, 0.01, z=0.32, seg=14, color="gold", mat="M_metal"); m.dot((0, 0.05, 0.32), 0.009, color="pink", mat="M_glow")
    for s in (-1, 1): m.plate([(-0.2, 0.2), (0.02, 0.21), (-0.08, 0.25), (-0.24, 0.29)], 0.02, x=s * 0.08, bevel=0.007, color="gold")
    m.b((0, 0.3, 0.005), (0.07, 0.16, 0.05), 0.018, color=NIGHT)
    bar(m, -0.265, 0.08, 0.12, "purple", 0.056, ticks=3, frame="gold")
    m.finish()
    k = W("Core"); k.dot((0, 0, 0), 0.052, seg=16, rings=10, color="black"); k.torus(0.078, 0.012, T(rx=62, ry=18), seg=20, sides=5, color="purple", mat="M_glow"); k.torus(0.064, 0.007, T(rx=70, ry=14), seg=18, sides=4, color="pink", mat="M_glow")
    k.finish(loc=(0, 0.33, zc)); marks((0, 1.07, zc), (0, -0.015, -0.065), (-0.03, 0.3, -0.06))

# ================================================================ gadgets

def wrench():
    m = W("wrench")
    m.plate([(-0.12, -0.036), (0.26, -0.03), (0.26, 0.03), (-0.12, 0.036)], 0.052, bevel=0.016, color="metal_light", mat="M_metal")
    m.plate([(-0.13, -0.045), (0.09, -0.042), (0.09, 0.042), (-0.13, 0.045)], 0.066, bevel=0.018, color="red", shade=0.2)
    for i in range(3): m.b((0, -0.07 + i * 0.05, 0), (0.074, 0.018, 0.094), 0.006, color="crimson_dark")
    m.torus(0.032, 0.014, T(0, -0.15, 0, ry=90), seg=12, color="metal_light", mat="M_metal")
    # Jaws open upward like a duck about to speak.
    m.plate([(0.22, -0.055), (0.3, -0.1), (0.4, -0.105), (0.47, -0.07), (0.49, -0.02), (0.42, -0.035), (0.37, -0.02), (0.36, 0.025), (0.4, 0.05), (0.46, 0.06), (0.45, 0.1), (0.37, 0.12), (0.28, 0.095), (0.22, 0.05)], 0.082, bevel=0.018, color="metal_light", mat="M_metal", shade=0.2)
    m.cyl(0.03, 0.1, T(-0.05, 0.3, 0.0, ry=90), seg=12, bevel=0.008, smooth=True, color="yellow")
    for s in (-1, 1): m.dot((s * 0.052, 0.3, 0.0), (0.006, 0.012, 0.012), seg=6, rings=4, color="ink")
    m.bake(T(rx=58)); m.finish()                                     # held upright, or the hand hides it
    marks((0, 0.24, 0.42), (0, -0.01, -0.03), (-0.2, 0.02, -0.08))

def frag():
    m = W("frag")
    m.lathe([(0, 0), (0.05, 0.004), (0.085, 0.035), (0.098, 0.08), (0.092, 0.125), (0.065, 0.165), (0.035, 0.178), (0, 0.18)], T(z=-0.07), seg=16, color="leaf", shade=0.45)
    for z, r in ((-0.03, 0.093), (0.02, 0.099), (0.07, 0.085)): m.torus(r, 0.007, T(z=z), seg=16, sides=4, color="leaf_dark")
    for i in range(6):
        a = 60 * i + 15; m.box(0.012, 0.01, 0.12, T(rz=a) @ T(0, 0.096, -0.045), bevel=0.003, color="leaf_dark")
    m.cyl(0.036, 0.045, T(z=0.1), seg=12, bevel=0.008, smooth=True, color="metal_light", mat="M_metal")
    m.tube([(0, 0.02, 0.145), (0, 0.07, 0.14), (0, 0.105, 0.1), (0, 0.118, 0.03)], 0.014, color="red"); m.b((0, 0.01, 0.146), (0.036, 0.07, 0.018), 0.006, color="red")
    m.torus(0.034, 0.008, T(-0.062, -0.01, 0.13, ry=65), seg=14, sides=6, color="gold", mat="M_metal"); m.tube([(-0.036, -0.01, 0.12), (0.045, -0.01, 0.12)], 0.007, color="gold", mat="M_metal")
    m.finish(); marks((0, 0, 0.16), (0, -0.02, -0.13), (-0.17, -0.02, -0.12))

def decoy():
    m = W("decoy")
    m.b((0, 0, 0.12), (0.4, 0.13, 0.22), 0.035, color=CANDY, shade=0.3)
    m.b((0, 0, 0.215), (0.36, 0.1, 0.05), 0.016, color="yellow")
    # Same friendly face on both sides, so the player sees it too.
    for s in (-1, 1):
        R = T(rz=0 if s > 0 else 180)
        for x in (-0.12, 0.12):
            m.cyl(0.078, 0.03, R @ T(x, 0.05, 0.115, rx=-90), seg=16, bevel=0.01, smooth=True, color="white"); m.cyl(0.06, 0.01, R @ T(x, 0.076, 0.115, rx=-90), seg=14, bevel=0.003, smooth=True, color="ink")
            m.ball(0.024, R @ T(x + (0.016 if x < 0 else -0.016), 0.082, 0.13, s=(1, 0.5, 1)), seg=8, rings=5, color="cyan", mat="M_glow")
        m.box(0.07, 0.02, 0.05, R @ T(0, 0.062, 0.115), bevel=0.006, color=NIGHT)
        m.tube([R @ Vector((x, 0.072, 0.075 - 0.02 * (1 - (x / 0.04) ** 2))) for x in (-0.04, -0.02, 0, 0.02, 0.04)], 0.007, color="ink")
        for i in range(4): m.box(0.02, 0.012, 0.014 + 0.008 * (i % 3), R @ T(-0.036 + i * 0.024, 0.066, 0.17), color=("acid", "yellow", "orange", "cyan")[i], mat="M_glow")
    m.tube([(-0.16, 0, 0.22), (-0.15, 0, 0.3), (-0.1, 0, 0.32), (0.1, 0, 0.32), (0.15, 0, 0.3), (0.16, 0, 0.22)], 0.018, sides=8, color=TEAL)
    m.tube([(0.14, -0.03, 0.23), (0.23, -0.04, 0.42)], 0.007, color="metal_light", mat="M_metal"); m.dot((0.232, -0.04, 0.43), 0.02, color="red", mat="M_glow")
    for x in (-0.13, 0.13): m.dot((x, 0, 0.012), (0.035, 0.05, 0.022), color=TEAL)
    m.finish(); marks((0, 0.08, 0.15), (0.27, -0.02, 0.09), (-0.27, -0.02, 0.09))

def flare():
    m = W("flare")
    m.cyl(0.042, 0.3, T(z=-0.12), seg=14, bevel=0.01, smooth=True, color="red", shade=0.25)
    for z in (-0.115, 0.13): m.torus(0.042, 0.011, T(z=z), seg=14, color="gold", mat="M_metal")
    for z in (0.045, 0.085): m.cyl(0.0445, 0.022, T(z=z), seg=14, bevel=0.003, smooth=True, color="white")
    m.lathe([(0.05, 0), (0.054, 0.02), (0.046, 0.05), (0.03, 0.06)], T(z=0.17), seg=14, color="metal_dark")
    # A cartoon flame, three licks.
    for x, y, h, r, c in ((0, 0, 0.17, 0.045, "orange"), (0.026, 0.008, 0.11, 0.028, "red"), (-0.026, -0.006, 0.12, 0.03, "red"), (0, -0.018, 0.1, 0.03, "yellow"), (0, 0.018, 0.1, 0.03, "yellow")):
        m.lathe([(0, 0), (r * 0.8, h * 0.1), (r, h * 0.28), (r * 0.6, h * 0.6), (0, h)], T(x, y, 0.21, ry=x * 500), seg=10, color=c, mat="M_glow")
    m.finish(); marks((0, 0, 0.3), (0, 0, -0.03), (-0.14, 0.0, -0.08))

def cryomine():
    m = W("cryomine")
    m.lathe([(0, 0), (0.15, 0.0), (0.175, 0.022), (0.17, 0.05), (0.125, 0.075), (0, 0.08)], seg=18, color="white", shade=0.35)
    m.torus(0.168, 0.02, T(z=0.034), seg=18, color="blue")
    m.lathe([(0.1, 0.07), (0.092, 0.115), (0.06, 0.145), (0, 0.158)], seg=16, color="ice", mat="M_glass"); m.torus(0.102, 0.013, T(z=0.076), seg=16, color="blue_dark")
    m.dot((0, 0, 0.082), (0.07, 0.07, 0.04), seg=12, rings=6, color="cyan", mat="M_glow"); snowflake(m, T(0, 0, 0.12), 0.055, "white", w=0.26)
    for i in range(6):
        a = 60 * i; m.box(0.05, 0.075, 0.034, T(rz=a) @ T(0, 0.178, 0.0), bevel=0.01, taper=0.8, color="blue"); m.cyl(0.02, 0.055, T(rz=a + 30) @ T(0, 0.165, 0.04, rx=-55), r2=0.0, seg=6, color="ice")
    m.finish(); marks((0, 0, 0.16), (0.24, -0.04, -0.02), (-0.24, -0.04, -0.02))

def orbital():
    m = W("orbital")
    m.grip(NIGHT, w=0.075)
    m.plate([(-0.1, 0.03), (0.14, 0.03), (0.2, 0.08), (0.17, 0.15), (-0.06, 0.17), (-0.12, 0.12)], 0.12, bevel=0.028, color="white", shade=0.3)
    m.plate([(-0.06, 0.07), (0.1, 0.07), (0.13, 0.095), (0.09, 0.12), (-0.06, 0.12)], 0.128, bevel=0.008, color="gold", mat="M_metal")
    # Satellite dish that gossips with the sky.
    D = T(0, 0.2, 0.11, rx=-90)
    m.lathe([(0, 0), (0.05, 0.01), (0.1, 0.045), (0.135, 0.1), (0.128, 0.105), (0.092, 0.056), (0.045, 0.024), (0, 0.016)], D, seg=18, color="white"); m.ring(0.302, 0.132, 0.01, z=0.11, seg=18, color="gold", mat="M_metal")
    for a in (90, 210, 330): m.tube([(math.cos(math.radians(a)) * 0.1, 0.26, 0.11 + math.sin(math.radians(a)) * 0.1), (0, 0.36, 0.11)], 0.007, sides=5, color="gold")
    m.dot((0, 0.365, 0.11), 0.03, color="purple", mat="M_glow")
    m.dot((0, 0.0, 0.2), (0.04, 0.04, 0.045), seg=12, rings=8, color=LILAC, mat="M_glow"); m.torus(0.044, 0.012, T(0, 0, 0.17), seg=14, color="gold", mat="M_metal"); m.torus(0.066, 0.007, T(0, 0, 0.205, rx=20, ry=15), seg=18, sides=5, color="gold", mat="M_metal")
    for s in (-1, 1): m.b((s * 0.115, -0.01, 0.13), (0.12, 0.08, 0.012), 0.004, (0, s * -18, 0), color="blue"); m.b((s * 0.115, -0.01, 0.137), (0.1, 0.012, 0.006), 0.001, (0, s * -18, 0), color="ice")
    bar(m, -0.125, 0.06, 0.075, "purple", 0.05, frame=NIGHT)
    m.finish(); marks((0, 0.4, 0.11), (0, -0.015, -0.065), (-0.115, 0.03, -0.07))

GUNS = [pistol, revolvers, magnum, autopistol, pump, doublebarrel, autoflak, scrapsmg, vector, plasmasmgs, carbine, marksman, sniper, pulsedmr,
        flamethrower, cryo, acidhose, grenadelauncher, minigun, rocketpod, arccannon, laserchain, railgun]
GADGETS = [wrench, frag, decoy, flare, cryomine, orbital]
SMALL = {"pistol", "revolvers", "magnum", "autopistol", "scrapsmg", "vector", "plasmasmgs"}

def fp_view(ids, out, cols=5, w=1000, h=625, WW=480, H=400):
    """What the player really sees: camera at the eye, cream ball hands on HandR and HandL."""
    import numpy as np
    tiles = []
    for i in ids:
        reset(); sc = bpy.context.scene; bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, "weapons", i + ".glb"))
        new = list(bpy.data.objects); dual = i == "revolvers" or i == "plasmasmgs"
        root = empty("root", loc=(0.0 if i in ("decoy", "cryomine") else 0.2, 0.55, -0.26)); hands = {o.name: o.location.copy() for o in new if o.name.startswith("Hand")}
        for o in new:
            if o.parent is None: o.parent = root
        for n, p in hands.items():
            if dual and n == "HandL": continue
            b = W("hand"); b.dot(p, 0.11, seg=24, rings=16, color="bean"); b.finish(parent=root)
        cam = bpy.data.cameras.new("c"); cam.sensor_fit = "VERTICAL"; cam.angle = math.radians(65); cam.clip_start = 0.03
        co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); co.rotation_euler = (math.pi / 2, 0, 0); sc.camera = co
        for e, rot in ((3.2, (45, 10, 30)), (1.0, (60, -20, -120))):
            l = bpy.data.lights.new("s", "SUN"); l.energy = e; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(o)
        wd = bpy.data.worlds.new("w"); wd.use_nodes = True; n = wd.node_tree.nodes["Background"].inputs; n[0].default_value = (0.25, 0.3, 0.22, 1); n[1].default_value = 1.2; sc.world = wd
        for mt in bpy.data.materials:
            if mt.name.startswith("M_") and mt.use_nodes:
                b = next((x for x in mt.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
                if b and not b.inputs["Base Color"].is_linked:
                    a = mt.node_tree.nodes.new("ShaderNodeVertexColor"); mt.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
        sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = w, h
        p = os.path.join(os.environ.get("TEMP", "."), "omz_fp_%s.png" % i); sc.render.filepath = p; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(p); a = np.array(im.pixels[:]).reshape(h, w, -1)[::-1]; tiles.append(a[h - H:, w - WW:, :4] if i not in ("decoy", "cryomine") else a[h - H:, (w - WW) // 2:(w + WW) // 2, :4]); os.remove(p)
    w, h = WW, H; rows = math.ceil(len(tiles) / cols); big = np.zeros((rows * h, cols * w, 4)); big[..., 3] = 1
    for k, t in enumerate(tiles): big[k // cols * h:(k // cols + 1) * h, k % cols * w:(k % cols + 1) * w] = t
    im = bpy.data.images.new("fp", cols * w, rows * h); im.pixels = big[::-1].ravel().tolist(); im.filepath_raw = out; im.file_format = "PNG"; im.save(); print("FP", out)

if __name__ == "__main__":
    args = [a for a in argv() if not a.startswith("--")]; S = lambda n: os.path.join(ROOT, "shots", n + ".png")
    for f in GUNS + GADGETS:
        if args and f.__name__ not in args: continue
        reset(); f(); export("weapons/" + f.__name__)
    if "--nosheet" in argv(): sys.exit()
    P_ = lambda fs: ["weapons/" + f.__name__ for f in fs]
    if args:
        sheet(["weapons/" + a for a in args], S("wpn_wip"), cols=min(3, len(args)), cell=0.9, size=(1800, 1100), yaw=70); fp_view(args, S("wpn_wip_fp"), cols=min(3, len(args))); sys.exit()
    small = [f for f in GUNS if f.__name__ in SMALL]; big = [f for f in GUNS if f.__name__ not in SMALL]
    sheet(P_(small), S("wpn_small"), cols=4, cell=0.72, size=(1800, 900), yaw=70)
    sheet(P_(big[:8]), S("wpn_big1"), cols=3, cell=1.45, size=(1900, 1250), yaw=70)
    sheet(P_(big[8:]), S("wpn_big2"), cols=3, cell=1.45, size=(1900, 1250), yaw=70)
    sheet(P_(GADGETS), S("wpn_gadgets"), cols=3, cell=0.7, size=(1500, 1000), yaw=30)
    names = [f.__name__ for f in GUNS + GADGETS]
    fp_view(names[:14], S("wpn_fp1"), cols=4); fp_view(names[14:], S("wpn_fp2"), cols=4)
