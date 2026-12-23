"""Character helpers on top of omz.py: bent beans, surface-hugging ink, cracked-stone tiles, posed previews."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
import random
from mathutils import noise

def mix(a, b, t):
    a = lin(a) if isinstance(a, str) else a; b = lin(b) if isinstance(b, str) else b; t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3)) + (1.0,)
def dim(c, k): c = lin(c) if isinstance(c, str) else c; return (min(1, c[0] * k), min(1, c[1] * k), min(1, c[2] * k), 1.0)
def step01(a, b, x): t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)

def prof_r(prof, z):
    """Radius of a (radius, z) profile at height z."""
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        if z0 <= z <= z1 and z1 > z0: return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return 0.0

def bean(h, r, base, belly=1.0, head=1.0, rings=(0, .035, .13, .26, .40, .54, .67, .78, .87, .94, .985, 1)):
    """The house bean resampled at chosen heights. belly and head scale the widths."""
    pr = bean_profile(1.0, 1.0, 0.0); out = []
    for t in rings:
        k = belly + (head - belly) * step01(0.25, 0.85, t)
        out.append((prof_r(pr, t) * r * k if 0 < t < 1 else 0.0, base + t * h))
    return out

def pill(h, r, base, hi=True):
    """Friendly bean from image.png: fuller dome than the zombies' house profile."""
    pr = [(0, 0), (.45, .008), (.72, .045), (.90, .12), (.985, .23), (1.0, .35), (.99, .47), (.955, .59), (.905, .69), (.835, .78), (.73, .86), (.58, .925), (.38, .972), (.18, .994), (0, 1)]
    if not hi: pr = [pr[i] for i in (0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12, 14)]
    if hi:  # one round of corner cutting: a clean dome up close
        q = [pr[0]]
        for (a, b), (c, d) in zip(pr, pr[1:]): q += [(a * .75 + c * .25, b * .75 + d * .25), (a * .25 + c * .75, b * .25 + d * .75)]
        pr = [q[0]] + q[2:-2] + [(q[-2][0], q[-2][1]), pr[-1]]
    return [(a * r, base + b * h) for a, b in pr]

class CMesh(Mesh):
    def tint(self, faces, fn, flat=False):
        """Recolor: fn(point) -> linear rgba. flat samples face centers, giving hard color edges."""
        for f in faces:
            c = f.calc_center_median()
            for l in f.loops: l[self.col] = fn(c if flat else l.vert.co)
        return faces
    def part_of(self, v): return int(v.link_loops[0][self.uv].uv.x * 16)
    def bend(self, keys, skip=(1, 2, 3, 4)):
        """Curl everything but the limbs along a spine. keys = [(z, forward lean in degrees)]."""
        def th(z):
            if z <= keys[0][0]: return math.radians(keys[0][1])
            for (z0, a0), (z1, a1) in zip(keys, keys[1:]):
                if z <= z1: return math.radians(a0 + (a1 - a0) * step01(z0, z1, z))
            return math.radians(keys[-1][1])
        N = 200; top = max(v.co.z for v in self.bm.verts) + 0.01; pos = [(0.0, 0.0)]; dz = top / N
        for i in range(N): a = th((i + .5) * dz); y, z = pos[-1]; pos.append((y + math.sin(a) * dz, z + math.cos(a) * dz))
        self.bend_at = lambda p: self._bent(p, th, pos, dz, N)
        for v in self.bm.verts:
            if self.part_of(v) not in skip: v.co = self.bend_at(v.co)
    @staticmethod
    def _bent(p, th, pos, dz, N):
        z = p.z; u = max(0.0, min(N - 1e-3, z / dz)); i = int(u); f = u - i
        y0 = pos[i][0] + (pos[i + 1][0] - pos[i][0]) * f; z0 = pos[i][1] + (pos[i + 1][1] - pos[i][1]) * f
        if z < 0: z0 = z
        a = th(z); return Vector((p.x, y0 + p.y * math.cos(a), z0 - p.y * math.sin(a)))
    def rock(self, r, m=Matrix(), seed=0, sub=2, rough=0.22, moss=0.0, color="stone_dark", moss_color="leaf_dark", vary=0.12, **k):
        """Chunky boulder. moss > 0 paints faces that look up."""
        def make():
            vs = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=r)["verts"]
            for v in vs: v.co *= 1 + rough * noise.noise(v.co / r * 1.3 + Vector((seed * 7.3, seed * 1.7, 0)))
        fs = self._add(make, m, **self._kw({"color": color, **k}, False)); rnd = random.Random(seed)
        for f in fs:
            f.normal_update(); c = dim(color, 1 + rnd.uniform(-vary, vary) + 0.18 * f.normal.z)
            if moss and f.normal.z > 1.0 - moss + rnd.uniform(-.12, .12): c = dim(moss_color, 1 + rnd.uniform(-.15, .2))
            for l in f.loops: l[self.col] = c
        return fs
    def tiles(self, prof, m=Matrix(), rows=8, cols=12, gap=0.12, depth=0.3, inset=0.25, sy=1.0, seed=1, color=None, skip=None, jitter=0.22, z0=None, z1=None, part=0, mat="M_vcol", smin=0):
        """Cracked-stone skin: staggered slabs laid over a lathe profile, gaps show whatever is below.
        color(p, normal, rnd) -> rgba, skip(p) -> bool, both in local space."""
        rnd = random.Random(seed); z0 = prof[0][1] if z0 is None else z0; z1 = prof[-1][1] if z1 is None else z1
        # Space rows by arc length so slabs near the top stay chunky instead of stretched.
        arc = [(0.0, z0)]; n = 80
        for i in range(n):
            a = z0 + (z1 - z0) * i / n; b = z0 + (z1 - z0) * (i + 1) / n
            arc.append((arc[-1][0] + math.hypot(b - a, prof_r(prof, min(b, z1 - 1e-4)) - prof_r(prof, max(a, z0 + 1e-4))), b))
        def zat(t):
            s = t * arc[-1][0]
            for (s0, a), (s1, b) in zip(arc, arc[1:]):
                if s <= s1: return a + (b - a) * (s - s0) / max(1e-6, s1 - s0)
            return z1
        cs = cols if hasattr(cols, "__len__") else [cols] * rows
        P2 = lambda u, z: Vector((prof_r(prof, max(z0 + 1e-4, min(z1 - 1e-4, z))) * math.cos(u), prof_r(prof, max(z0 + 1e-4, min(z1 - 1e-4, z))) * math.sin(u) * sy, z))
        jit = {}
        def pt(r, key, u):  # jitter shared by neighbours, so gaps stay even
            kk = (r, round(key, 3))
            if kk not in jit: jit[kk] = (rnd.uniform(-jitter, jitter), rnd.uniform(-jitter, jitter) if 0 < r < rows else 0)
            a, b = jit[kk]; h = 1.0 / rows; return (u + a * 2 * math.pi / cs[min(r, rows - 1)], min(1, max(0, (r + b) * h)))
        for r in range(rows):
            c = cs[r]; off = 0.5 * (r % 2)
            for i in range(c):
                raw = []
                for (dr, du) in ((0, 0), (0, .5), (0, 1), (1, 1), (1, .5), (1, 0)):
                    f = ((i + off + du) / c) % 1.0; raw.append((r + dr, f, 2 * math.pi * (i + off + du) / c))
                uv = [pt(a, b, u) for a, b, u in raw]; ring = [P2(u, zat(t)) for u, t in uv]
                cen = sum(ring, Vector()) / 6
                nrm = Vector((cen.x, cen.y / (sy * sy), 0)); nrm.normalize()
                e = P2(math.atan2(cen.y / sy, cen.x), cen.z + 0.02 * (z1 - z0)) - P2(math.atan2(cen.y / sy, cen.x), cen.z - 0.02 * (z1 - z0))
                t = Vector((-nrm.y, nrm.x, 0)); nn = t.cross(e); nn = nn.normalized() if nn.length > 1e-6 else Vector((0, 0, 1))
                if skip and skip(cen): continue
                d = depth * rnd.uniform(0.75, 1.3)
                w = max((p - cen).length for p in ring); k0 = max(0.3, 1 - gap / w); k1 = k0 * (1 - inset)
                def make():
                    lo = [self.bm.verts.new(cen + (p - cen) * k0 - nn * depth * 0.25) for p in ring]; hi = [self.bm.verts.new(cen + (p - cen) * k1 + nn * d) for p in ring]
                    self.bm.faces.new(hi)
                    for j in range(6): self.bm.faces.new((lo[j], lo[(j + 1) % 6], hi[(j + 1) % 6], hi[j]))
                col = color(cen, nn, rnd) if color else lin("stone_dark")
                fs = self._add(make, m, color=col, part=part, emit=0.0, mat=mat, smooth=False)
                for f in fs[1:] if len(fs[0].verts) == 6 else fs:
                    for l in f.loops:
                        if len(f.verts) == 4: q = l[self.col]; l[self.col] = (q[0] * .72, q[1] * .72, q[2] * .74, 1)
    def horn(self, pts, r, r_end, sides=7, **k):
        """Tapered tube with twist-free frames, for curls that omz's tube would kink."""
        pts = [Vector(p) for p in pts]; n = len(pts)
        def make():
            rings = []; a = None
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
                a = (Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 0, 1))) if a is None else a
                a = (a - d * a.dot(d)).normalized(); b = d.cross(a); rr = r + (r_end - r) * i / (n - 1)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * rr) for s in range(sides)])
            for a0, b0 in zip(rings, rings[1:]):
                for s in range(sides): self.bm.faces.new((a0[s], a0[(s + 1) % sides], b0[(s + 1) % sides], b0[s]))
            self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1])
        return self._add(make, Matrix(), **self._kw(k, False))
    def shell(self, prof, m=Matrix(), seg=16, sy=1.0, **k): return self.lathe(prof, m @ Matrix.Diagonal((1, sy, 1, 1)), seg=seg, **k)

class Ink:
    """Face drawing on any profile. Everything hugs the surface. x sideways, z height."""
    def __init__(self, mesh, prof, sy=1.0, out=0.012, part=0, m=Matrix(), cy=0.0):
        self.m = mesh; self.p = prof; self.sy = sy; self.out = out; self.part = part; self.mx = m; self.cy = cy; self.flip = 1
    def at(self, x, z, out=None):
        x *= self.flip; R = prof_r(self.p, z); return Vector((x, math.sqrt(max(0.0, R * R - x * x)) * self.sy + (self.out if out is None else out) + self.cy, z))
    def _faces(self, make, color, k):
        k = {"color": color, "part": self.part, **k}; fs = self.m._add(make, Matrix(), **self.m._kw(k, True))
        for f in fs: f.normal_update()
        if sum(f.normal.y * f.calc_area() for f in fs) < 0: bmesh.ops.reverse_faces(self.m.bm, faces=fs)
        if self.mx != Matrix():
            for v in {v for f in fs for v in f.verts}: v.co = self.mx @ v.co
        return fs
    def blob(self, x, z, w, h, color="ink", cut=0.0, tilt=0.0, seg=10, lift=0.0, dome=0.012, rot=0.0, **k):
        """Oval. cut 0..1 slices the top off, tilt slants the cut (positive = higher toward +x)."""
        t = math.radians(tilt); q = math.radians(rot); pts = []
        for i in range(seg):
            a = 2 * math.pi * i / seg; ex, ez = w * math.cos(a), h * math.sin(a)
            if cut: ez = min(ez, h * (1 - 2 * cut) + ex * math.tan(t))
            pts.append((ex * math.cos(q) - ez * math.sin(q), ex * math.sin(q) + ez * math.cos(q)))
        return self.fan(x, z, pts, color, lift, dome, **k)
    def fan(self, x, z, pts, color="ink", lift=0.0, dome=0.012, **k):
        bm = self.m.bm; cx = sum(a for a, _ in pts) / len(pts); cz = sum(b for _, b in pts) / len(pts)
        def make():
            c = bm.verts.new(self.at(x + cx, z + cz, self.out + lift + dome)); v = [bm.verts.new(self.at(x + a, z + b, self.out + lift)) for a, b in pts]
            for i in range(len(v)): bm.faces.new((c, v[i], v[(i + 1) % len(v)]))
        return self._faces(make, color, k)
    def band(self, x0, x1, top, bot, n=6, color="ink", lift=0.0, **k):
        """Area between two curves top(x), bot(x): mouths, tooth rows, visor slots."""
        bm = self.m.bm
        def make():
            xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
            a = [bm.verts.new(self.at(x, top(x), self.out + lift)) for x in xs]; b = [bm.verts.new(self.at(x, bot(x), self.out + lift)) for x in xs]
            for i in range(n):
                if (a[i].co - b[i].co).length < 1e-4: bm.faces.new((a[i], b[i + 1], a[i + 1]))
                elif (a[i + 1].co - b[i + 1].co).length < 1e-4: bm.faces.new((a[i], b[i], a[i + 1]))
                else: bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        return self._faces(make, color, k)
    def ribbon(self, pts, w=0.02, color="ink", taper=0.0, lift=0.0, **k):
        """Flat ink stroke, 2 triangles per segment. taper narrows the ends."""
        bm = self.m.bm; n = len(pts)
        def make():
            L = []; R = []
            for i, (x, z) in enumerate(pts):
                a = pts[max(0, i - 1)]; b = pts[min(n - 1, i + 1)]; dx, dz = b[0] - a[0], b[1] - a[1]; q = math.hypot(dx, dz) or 1
                e = abs(2 * i / (n - 1) - 1); ww = w * (1 - taper * e * e); nx, nz = -dz / q * ww, dx / q * ww
                L.append(bm.verts.new(self.at(x + nx, z + nz, self.out + lift))); R.append(bm.verts.new(self.at(x - nx, z - nz, self.out + lift)))
            for i in range(n - 1): bm.faces.new((L[i], L[i + 1], R[i + 1], R[i]))
        return self._faces(make, color, k)
    def stroke(self, pts, w=0.02, color="ink", sides=6, lift=0.004, sharp=False, **k):
        """Round raised stroke with ball ends, for close-up faces."""
        k = {"color": color, "part": self.part, **k}; q = [self.at(x, z, lift) for x, z in pts]
        if sharp:  # separate segments with ball joints, so corners do not pinch
            for a, b in zip(q, q[1:]): self.m.tube([a, b], w, m=self.mx, sides=sides, **k)
        else: self.m.tube(q, w, m=self.mx, sides=sides, **k)
        for p in (q if sharp else (q[0], q[-1])): self.m.ball(w, self.mx @ Matrix.Translation(p), seg=sides, rings=4, **k)
    @staticmethod
    def arc(x, z, w, d, n=7): return [(x + w * (2 * i / (n - 1) - 1), z - d * (1 - (2 * i / (n - 1) - 1) ** 2)) for i in range(n)]

# ---------------------------------------------------------------- previews
def studio(size, ortho, target, pitch=12, bg=(0.09, 0.07, 0.085), fov=None, dist=80, key=3.2):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); p = math.radians(pitch)
    if fov: cam.angle = math.radians(fov)
    else: cam.type = "ORTHO"; cam.ortho_scale = ortho
    cam.clip_end = 1000; co.location = Vector(target) + Vector((0, -dist * math.cos(p), dist * math.sin(p))); co.rotation_euler = (math.pi / 2 - p, 0, 0); sc.camera = co
    for e, rot in ((key, (50, 10, 30)), (1.0, (60, -20, -120))):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(o)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (*bg, 1); b.inputs[1].default_value = 2.5; sc.world = w
    sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = size

def fix_mats(uv_emit=False):
    for m in bpy.data.materials:
        if not (m.use_nodes and m.name.startswith("M_")): continue
        m.use_backface_culling = True; nt = m.node_tree; b = next((x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"), None)
        a = nt.nodes.new("ShaderNodeVertexColor"); nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
        if m.name.startswith("M_glow"): nt.links.new(a.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.6
        elif uv_emit:
            u = nt.nodes.new("ShaderNodeUVMap"); s = nt.nodes.new("ShaderNodeSeparateXYZ"); q = nt.nodes.new("ShaderNodeMath"); q.operation = "SUBTRACT"; q.inputs[0].default_value = 1.0
            nt.links.new(u.outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], q.inputs[1]); nt.links.new(q.outputs[0], b.inputs["Emission Strength"]); nt.links.new(a.outputs["Color"], b.inputs["Emission Color"])

ZD = None
def zinfo(zid):
    global ZD
    if ZD is None:
        import json; ZD = {t["id"]: t for t in json.load(open(os.path.join(ROOT, "data", "zombies.json")))["tiers"]}
    return ZD[zid]

def pose_zombie(o, zid, calm=False, gear=(), arm=1.35, step=0.35):
    """What zombie.gdshader does to the mesh, so previews show the in-game pose."""
    d = zinfo(zid); me = o.data; uv = me.uv_layers[0].data; part = {}
    for l in me.loops: part[l.vertex_index] = int(uv[l.index].uv.x * 16)
    a = 0.15 if calm else arm; piv = {}
    for v in me.vertices:
        p = part.get(v.index, 0); c = v.co
        if p in (1, 2):
            pz = d["height"] * .55; y, z = c.y, c.z - pz; v.co = (c.x, y * math.cos(a) - z * math.sin(a), pz + y * math.sin(a) + z * math.cos(a))
        elif p in (3, 4) and not calm:
            pz = .25; q = step * (-1 if p == 3 else 1); y, z = c.y, c.z - pz; v.co = (c.x, y * math.cos(q) - z * math.sin(q), pz + y * math.sin(q) + z * math.cos(q))
        elif (p == 5 and calm) or (p == 6 and not calm) or (p in (8, 9) and p not in gear): v.co = (0, 0, d["height"] * .5)

def load_glb(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, path + ".glb")); bpy.context.view_layer.update()
    return [o for o in bpy.data.objects if o not in before]

def zsheet(items, out, cell=3.0, cols=5, size=(1600, 900), rowh=None, pitch=10, yaw=0, tall=0.4):
    """items: (id, dict(calm, gear, yaw)). Posed like the game."""
    reset(); rows = math.ceil(len(items) / cols); rowh = rowh or cell
    for i, (zid, k) in enumerate(items):
        k = dict(k); y = k.pop("yaw", yaw); piv = empty("p%d" % i, loc=((i % cols - (cols - 1) / 2) * cell, 0, (rows - 1 - i // cols) * rowh))
        for o in load_glb("zombies/" + zid):
            if o.type == "MESH": pose_zombie(o, zid, **k)
            if o.parent is None: o.parent = piv
        piv.rotation_euler = (0, 0, math.radians(180 + y))
    fix_mats(True); studio(size, max(cols * cell, rows * rowh * size[0] / size[1]) * 1.02, (0, 0, (rows - 1) * rowh / 2 + rowh * tall), pitch)
    bpy.context.scene.render.filepath = out; bpy.ops.render.render(write_still=True)
