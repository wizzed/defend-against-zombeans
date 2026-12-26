"""What a gun wears once it is upgraded: weapons/<id>_mk3.glb and _mk5.glb, bolted on by WeaponKit at the gun's origin.
  blender -b --factory-startup -P tools/blender/weapon_kits.py -- [ids...] [--nosheet]

Mk III: gold bands that follow the gun's real outline, a muzzle collar, lit pips along the shoulder.
Mk V (worn on top of Mk III): a flared muzzle crown, swept wings at the shoulders, and `Halo`, a broken ring the
game spins around the barrel. Color comes from "glow" in data/weapons.json. Nothing rises above the sights.
"""
import sys, os, json, tempfile; sys.path.insert(0, os.path.dirname(__file__))
from weapons import *
from mathutils.bvhtree import BVHTree

DATA = {g["id"]: g for g in json.load(open(os.path.join(ROOT, "data", "weapons.json"), encoding="utf-8"))["guns"]}

class Probe:
    """The finished gun, to be felt from outside."""
    def __init__(self, gid):
        bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, "weapons", gid + ".glb")); bpy.context.view_layer.update()
        vs, fs = [], []; self.marks = {}
        for o in bpy.data.objects:
            if o.type == "MESH":
                n = len(vs); vs += [o.matrix_world @ v.co for v in o.data.vertices]; fs += [[i + n for i in p.vertices] for p in o.data.polygons]
            else: self.marks[o.name.split(".")[0]] = o.matrix_world.translation.copy()
        self.tree = BVHTree.FromPolygons(vs, fs); self.muzzle = self.marks["Muzzle"]
        self.back = min(v.y for v in vs); self.front = max(v.y for v in vs)
    def hit(self, y, a, zc, far=0.6):
        """Surface point at angle a (0 = right, 90 = up) around the axis (0, y, zc)."""
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))); c = Vector((0, y, zc))
        p, n, _, _ = self.tree.ray_cast(c + d * far, -d, far)
        return (p, d) if p else (None, d)
    def outline(self, y, zc, n=18, out=0.004):
        pts = []
        for k in range(n):
            p, d = self.hit(y, 360 * k / n, zc)
            if p is None or (p - Vector((0, y, zc))).length < 0.012: return None
            pts.append(p + d * out)
        return pts
    def radius(self, y, zc):
        o = self.outline(y, zc, 12, 0)
        return sum((p - Vector((0, y, zc))).length for p in o) / len(o) if o else 0.045

def strap(m, pts, r, **k):
    """A closed band through outline points, smoothed so it does not follow every bolt."""
    n = len(pts); s = [(pts[i - 1] + pts[i] * 2 + pts[(i + 1) % n]) / 4 for i in range(n)]
    m.tube(s + [s[0], s[1]], r, sides=5, **k)

def kit(gid, p):
    glow = DATA[gid]["up"]["glow"]; mz = p.muzzle; L = mz.y; zc = mz.z; heavy = gid in ("rocketpod", "minigun", "laserchain", "railgun", "arccannon", "sniper")
    rim = min(0.15, max(0.034, p.radius(mz.y - 0.035, zc)))
    if gid == "rocketpod":                  # one crown around all four tubes
        tubes = [p.marks["Muzzle%d" % k] for k in range(2, 6)]; mz = sum(tubes, Vector()) / 4; zc = mz.z; rim = 0.15
    ys = [y for y in (L * 0.30, L * 0.58, L * 0.80) if y > 0.1]
    if gid in ("minigun", "laserchain"): ys = ys[:1]        # the rest of it spins
    # ---- Mk III
    m = W("mk3")
    m.ring(mz.y - 0.03, rim + 0.007, 0.012, z=zc, x=mz.x, seg=18, color="gold", mat="M_metal")
    m.ring(mz.y - 0.052, rim + 0.005, 0.0075, z=zc, x=mz.x, seg=18, color=glow, mat="M_glow")
    for y in ys:
        o = p.outline(y, zc)
        if o: strap(m, o, 0.0095 if heavy else 0.0075, color="gold", mat="M_metal")
        o = p.outline(y + 0.022, zc)
        if o: strap(m, o, 0.005, color=glow, mat="M_glow")
    # Pips on the left shoulder: the side the player looks at.
    lo = max(p.back * 0.5, -0.12); hi = L * 0.74; n = 5 if hi - lo > 0.4 else 4
    for k in range(n):
        y = lo + (hi - lo) * (k + 0.5) / n
        for a in (138, 42):
            q, d = p.hit(y, a, zc)
            if q is not None: m.dot(q + d * 0.002, (0.009, 0.021, 0.009), seg=8, rings=5, color=glow, mat="M_glow")
    m.finish(); export("weapons/%s_mk3" % gid)
    # ---- Mk V
    for o in list(bpy.data.objects):
        if o.name.startswith("mk3"): bpy.data.objects.remove(o)
    m = W("mk5"); six = 6 if rim < 0.09 else 8
    m.ring(mz.y - 0.012, rim + 0.016, 0.014, z=zc, x=mz.x, seg=18, color="gold", mat="M_metal")
    for k in range(six):
        a = 360 / six * (k + 0.5)
        if 60 < a < 120: continue            # keep the line of sight clear
        R = T(mz.x, mz.y - 0.02, zc, ry=-a)
        # Prongs lean out like petals and end in a lit tip.
        m.box(0.022, 0.06, 0.036, R @ T(rim + 0.02, 0.026, -0.018, rz=-22), bevel=0.009, color="gold", mat="M_metal")
        m.dot(R @ Vector((rim + 0.034, 0.058, 0)), 0.0175, seg=8, rings=5, color=glow, mat="M_glow")
    for i, y in enumerate((L * 0.12, L * 0.24, L * 0.36) if L > 0.45 else (L * 0.2, L * 0.42)):
        for side in (1, -1):
            q, d = p.hit(y, 90 - side * 52, zc)
            if q is None: continue
            s = (1.0 - 0.18 * i) * (1.35 if heavy else 1.0)
            # Wing: a swept blade in the gun's color, gold root.
            M = Matrix.Translation(q) @ Matrix.Rotation(math.radians(side * 58), 4, "Y")
            m.plate([(0.045 * s, -0.012), (0.012 * s, 0.03 * s), (-0.085 * s, 0.062 * s), (-0.05 * s, 0.012 * s), (-0.05 * s, -0.012)], 0.011, bevel=0.003, m=M, color=glow, mat="M_glow")
            m.plate([(0.055 * s, -0.014), (0.02 * s, 0.014 * s), (-0.055 * s, 0.02 * s), (-0.06 * s, -0.014)], 0.02, bevel=0.005, m=M, color="gold", mat="M_metal")
    m.finish()
    h = W("Halo"); R = rim + (0.05 if rim < 0.09 else 0.035)
    for k in range(3):
        pts = [(math.cos(math.radians(k * 120 + a)) * R, 0, math.sin(math.radians(k * 120 + a)) * R) for a in range(0, 81, 16)]
        h.tube(pts, 0.011, sides=6, color=glow, mat="M_glow"); h.dot(pts[-1], 0.02, seg=8, rings=5, color="gold", mat="M_metal")
    h.finish(loc=(mz.x, mz.y - 0.12, zc)); export("weapons/%s_mk5" % gid)

if __name__ == "__main__":
    ids = [a for a in argv() if not a.startswith("--")] or list(DATA); tmp = tempfile.gettempdir(); made = []
    for gid in ids:
        reset(); p = Probe(gid); base = list(bpy.data.objects)
        for o in base: bpy.data.objects.remove(o)
        kit(gid, p)
        if "--nosheet" in argv(): continue
        reset()
        for f in (gid, gid + "_mk3", gid + "_mk5"): bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, "weapons", f + ".glb"))
        made.append(export(os.path.join(tmp, "omz_kit_" + gid))[:-4])
    if made:
        sheet(made, os.path.join(ROOT, "shots", "wpn_kits.png"), cols=min(5, len(made)), cell=1.25, size=(2000, 1500), yaw=62, pitch=24)
        for f in made: os.remove(f + ".glb")
