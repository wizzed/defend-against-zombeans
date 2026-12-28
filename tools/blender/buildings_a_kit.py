"""Extra modelling helpers for buildings_a_*.py (categories 1 to 4). Built on omz.py, which stays shared."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
import random

RND = random.Random(1)
def seed(s): RND.seed(s)
def u(a, b): return RND.uniform(a, b)

RUST = "#a4512c"; RUST_D = "#6e3520"; GLOWWIN = "#ffc65c"; CONC = "#b9b0a4"; TEAL = "#3fa39a"; TEAL_D = "#25665f"
SLATE = "#4d6b93"; SLATE_D = "#34486a"

def mix(a, b, t):
    a = lin(a) if isinstance(a, str) else a; b = lin(b) if isinstance(b, str) else b
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3)) + (1.0,)

def aim(p0, p1, roll=0):
    """Matrix at p0 whose local Z points at p1."""
    d = Vector(p1) - Vector(p0); q = d.to_track_quat("Z", "Y")
    return Matrix.Translation(p0) @ q.to_matrix().to_4x4() @ T(rz=roll), d.length

def polar(r, a, z=0.0):
    a = math.radians(a); return Vector((r * math.cos(a), r * math.sin(a), z))

class K(Mesh):
    """Mesh plus cheap chunky building blocks."""
    def pad(self, w, h, d, m=Matrix(), ch=0.05, **k):
        """Chamfered slab on the wall plane y=0, bulging to +Y, standing on z=0. No back face. 18 tris."""
        def make():
            V = self.bm.verts.new; c = min(ch, w * .45, h * .45, d * .9); x = w / 2
            a = [V(p) for p in ((-x, 0, 0), (x, 0, 0), (x, 0, h), (-x, 0, h))]
            b = [V(p) for p in ((-x, d - c, 0), (x, d - c, 0), (x, d - c, h), (-x, d - c, h))]
            f = [V(p) for p in ((-x + c, d, c), (x - c, d, c), (x - c, d, h - c), (-x + c, d, h - c))]
            self.bm.faces.new(f[::-1])
            for p, q in ((a, b), (b, f)):
                for i in range(4): j = (i + 1) % 4; self.bm.faces.new((p[j], p[i], q[i], q[j]))
        return self._add(make, m, **self._kw(k, False))
    def beam(self, p0, p1, w, d=None, bevel=0.0, roll=0, ext=0.0, **k):
        """Box bar between two points. w is across, d is depth."""
        m, L = aim(p0, p1, roll)
        return self.box(w, d or w, L + 2 * ext, m @ T(z=-ext), bevel=bevel, **k)
    def rod(self, p0, p1, r, r2=None, seg=8, **k):
        m, L = aim(p0, p1); return self.cyl(r, L, m, r2=r2, seg=seg, **k)
    def tube(self, pts, r, m=Matrix(), sides=6, r_end=None, **k):
        """Same as omz.tube, but the ring frame is carried along the path so vertical bends never pinch."""
        pts = [Vector(p) for p in pts]; n = len(pts); r_end = r if r_end is None else r_end
        def make():
            rings = []; a = None
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
                if a is None: a = d.orthogonal().normalized()
                a = (a - d * a.dot(d)).normalized(); b = d.cross(a); rr = r + (r_end - r) * i / max(1, n - 1)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * rr) for s in range(sides)])
            for p, q in zip(rings, rings[1:]):
                for s in range(sides): self.bm.faces.new((p[s], p[(s + 1) % sides], q[(s + 1) % sides], q[s]))
            self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1])
        return self._add(make, m, **self._kw(k, True))
    def rivet(self, m, r=0.05, seg=6, **k):
        """Dome bump whose base sits on local z=0."""
        k.setdefault("color", "metal_light"); return self.lathe([(r, 0), (r * .75, r * .6), (0, r * .8)], m, seg=seg, **k)
    def hole(self, x0, x1, z0, z1):
        """Takes everything between these four planes out, right through the wall. Works on open slabs too."""
        bm = self.bm; e = 1e-4
        def near():
            out = set()
            for f in bm.faces:
                xs = [v.co.x for v in f.verts]; zs = [v.co.z for v in f.verts]
                if max(xs) > x0 + e and min(xs) < x1 - e and max(zs) > z0 + e and min(zs) < z1 - e: out.add(f); out.update(f.edges); out.update(f.verts)
            return list(out)
        for co, no in (((x0, 0, 0), (1, 0, 0)), ((x1, 0, 0), (1, 0, 0)), ((0, 0, z0), (0, 0, 1)), ((0, 0, z1), (0, 0, 1))): bmesh.ops.bisect_plane(bm, geom=near(), dist=1e-5, plane_co=co, plane_no=no)
        gone = [f for f in bm.faces if x0 < f.calc_center_median().x < x1 and z0 < f.calc_center_median().z < z1]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
    def ports(self, ay, top, d, color, lip, mat="M_metal", open_top=False, x=(.36, 1.56), h=0):
        """A gun port per 2 m square: from 0.8 m up to top (meters in the game, ay is the height scale there). d is half the depth of
        the frame, h the height of the wall when the port is open at the top."""
        z0 = .8 / ay; z1 = top / ay; t = .09
        for sx in (-1, 1):
            a, b = sorted((sx * x[0], sx * x[1])); self.hole(a, b, z0, 99 if open_top else z1); zt = h if open_top else z1; w = b - a
            for px in (a + t / 2, b - t / 2): self.box(t, d * 2, zt - z0, T(px, 0, z0), color=color, mat=mat)
            self.box(w, d * 2 + .06, t * 1.5, T((a + b) / 2, 0, z0), color=lip, mat=mat)
            if not open_top: self.box(w, d * 2 + .06, t * 1.5, T((a + b) / 2, 0, z1 - t * 1.5), color=lip, mat=mat)
    def vary(self, faces, a=0.12):
        """Random brightness per face, so big surfaces look hand painted."""
        for f in faces:
            k = 1 + u(-a, a)
            for l in f.loops: c = l[self.col]; l[self.col] = (c[0] * k, c[1] * k, c[2] * k, 1)
        return faces
    def ramp(self, faces, z0, z1, k0, k1=1.0):
        """Multiply color by a vertical gradient over world height: contact shadow, soot, grime."""
        for f in faces:
            for l in f.loops:
                t = max(0, min(1, (l.vert.co.z - z0) / (z1 - z0))); k = k0 + (k1 - k0) * t; c = l[self.col]
                l[self.col] = (c[0] * k, c[1] * k, c[2] * k, 1)
        return faces
    def rust(self, faces, amt=0.35, col=RUST):
        for f in faces:
            if RND.random() < amt:
                t = u(.4, .9)
                for l in f.loops: l[self.col] = mix(tuple(l[self.col]), col, t)
        return faces
    def ringpaint(self, faces, seg, table):
        """Recolor lathe faces by ring index: {ring: color}."""
        for i, f in enumerate(faces):
            c = table.get(i // seg)
            if c:
                c = lin(c) if isinstance(c, str) else c
                for l in f.loops: l[self.col] = c
        return faces
    def warp(self, fn):
        for v in self.bm.verts: v.co = fn(v.co)
    # ---- architecture
    def window(self, m, w=.8, h=1.0, frame="wood_dark", shutter=None, arch=False, box=False, glass=GLOWWIN):
        """Local x right, +Y out of the wall, origin at the sill center."""
        t = .11
        if arch:
            n = 6; top = [(w / 2 * math.cos(math.pi * i / n), h - w / 2 + w / 2 * math.sin(math.pi * i / n)) for i in range(n + 1)]
            self.poly([(-w / 2, 0), (w / 2, 0)] + top, .05, m, color=glass, mat="M_glow")
            pts = [(w / 2, 0)] + top + [(-w / 2, 0)]
            for a, b in zip(pts, pts[1:]): self.beam(m @ Vector((a[0], .05, a[1])), m @ Vector((b[0], .05, b[1])), t, .2, ext=.02, color=frame, roll=0)
        else:
            self.box(w, .05, h, m @ T(y=.025), color=glass, mat="M_glow")
            for sx in (-1, 1): self.box(t, .16, h + t, m @ T(sx * w / 2, .06, -t / 2), color=frame)
            self.box(w + t * 2.4, .2, t, m @ T(0, .06, h, ry=u(-2, 2)), color=frame)
        self.box(w + .34, .26, .1, m @ T(0, .1, -.1, ry=u(-1.5, 1.5)), color=lin(frame, 1.35))
        self.box(.06, .09, h - .04, m @ T(0, .05, 0), color=frame); self.box(w, .09, .06, m @ T(0, .05, h * .5), color=frame)
        if shutter:
            for sx in (-1, 1):
                self.pad(w * .5, h + .06, .09, m @ T(sx * (w * .76 + .05), .03, -.03, ry=u(-3, 3), rz=sx * 6), color=shutter, shade=.25, ch=.04)
        if box:
            self.box(w + .3, .32, .24, m @ T(0, .2, -.32), color="wood", shade=.4)
            for i in range(3):
                x = (i - 1) * (w + .1) / 3
                self.ball(.18, m @ T(x, .22, -.05, s=(1, 1, .9)), seg=5, rings=3, color="leaf", shade=.4)
                self.ball(.1, m @ T(x + u(-.05, .05), .32, .04), seg=4, rings=2, color=RND.choice(["pink", "yellow", "white", "red"]))
    def gable(self, m, L, prof, cols, color="roof", dark="roof_dark", wall="plaster", th=.16, ridge="wood_dark", sag=.0, over=.45, inset=.0):
        """Shingled gable roof. Ridge runs along local Y, prof is [(half width, z)] from eave to ridge.
        L is the wall length, the roof overhangs it by `over` at both ends."""
        fs = []; F = L / 2 + over
        # gable end walls follow the inside of the profile
        inn = [(x - .06, z - .02) for x, z in prof[:-1]] + [(0, prof[-1][1] - .05)]
        pts = [(x, z) for x, z in inn] + [(-x, z) for x, z in inn[-2::-1]]
        self.poly(pts, L, m @ T(y=-L / 2), color=wall, shade=.12)
        for sx in (-1, 1):
            for r, (a, b) in enumerate(zip(prof, prof[1:])):
                pa = Vector((sx * a[0], 0, a[1])); pb = Vector((sx * b[0], 0, b[1])); d = pb - pa; ln = d.length
                ang = math.degrees(math.atan2(d.z, abs(d.x)))
                n = cols + (r % 2); w = 2 * F / n
                for i in range(n):
                    y = -F + (i + .5) * w
                    k = mix(dark, color, min(1, u(.35, 1.15)))
                    mm = m @ Matrix.Translation(pa + Vector((0, y, 0))) @ (T() if sx < 0 else T(rz=180)) @ T(ry=-ang + u(-1.5, 1.5) + 4)
                    fs += self.box(ln * 1.2, w * .97, th * u(.85, 1.2), mm @ T(x=ln * .5 - .05, z=.0), color=k)
        # barge boards and ridge
        for y in (-F - .02, F + .02):
            for sx in (-1, 1):
                for a, b in zip(prof, prof[1:]):
                    fs += self.beam(m @ Vector((sx * a[0], y, a[1] + .02)), m @ Vector((sx * b[0], y, b[1] + .02)), .14, .3, ext=.05, roll=0, color=ridge)
        n = 5
        for i in range(n):
            y = -F + (i + .5) * 2 * F / n
            fs += self.box(.42, 2 * F / n + .04, .24, m @ T(0, y, prof[-1][1] + .02, rz=u(-2, 2)), color=mix(ridge, "wood", u(0, .3)), taper=.6)
        if sag:
            inv = m.inverted()
            for v in {v for f in fs for v in f.verts}:
                q = inv @ v.co; q.z -= sag * math.cos(q.y / F * math.pi / 2) - sag * .4; v.co = m @ q
        return fs
    def cone_roof(self, m, prof, seg=8, color="roof", dark="roof_dark", lip=.09, **k):
        """Layered turret roof from [(radius, z)] eave to tip."""
        p = [(prof[0][0] * .8, prof[0][1] + .02), (prof[0][0], prof[0][1])]
        for a, b in zip(prof, prof[1:]):
            last = b is prof[-1]
            p += [(b[0], b[1])] if last else [(b[0] + .01, b[1]), (b[0] + lip, b[1] - lip * .7)]
        fs = self.lathe(p, m, seg=seg, color=color, smooth=False)
        for f in fs:
            k = mix(dark, color, min(1, u(.4, 1.15)))
            for l in f.loops: l[self.col] = k
        return fs
    def stones(self, m, w, h, rows, n, d=.12, color="stone", dark="stone_dark", ch=.05):
        """Rows of chunky blocks on the wall plane y=0."""
        for r in range(rows):
            hh = h / rows; xs = [0.0]
            cuts = sorted([(i + (0.5 if r % 2 else 0) + u(-.18, .18)) / n for i in range(1, n)])
            xs = [0] + [max(.08, min(.92, c)) for c in cuts] + [1]
            for a, b in zip(xs, xs[1:]):
                ww = (b - a) * w
                if ww < .12: continue
                k = 1 - .3 * (1 - (r + .5) / rows)
                c = mix(dark, color, u(.35, 1.0)); c = tuple(x * k for x in c[:3]) + (1,)
                self.pad(ww - .035, hh - .035, d * u(.8, 1.35), m @ T((a + b) / 2 * w - w / 2, 0, r * hh + .015, ry=u(-1, 1)), ch=ch, color=c)
    def lantern(self, p, s=1.0, col=GLOWWIN):
        x, y, z = p
        self.box(.2 * s, .2 * s, .26 * s, T(x, y, z), color=col, mat="M_glow", taper=1.15)
        self.box(.28 * s, .28 * s, .06 * s, T(x, y, z - .05 * s), color="metal_dark"); self.box(.34 * s, .34 * s, .16 * s, T(x, y, z + .26 * s), color="metal_dark", taper=.25)
    def flag(self, m, w=.9, h=.55, color="red", n=5):
        """Waving pennant along local +X, both sides solid."""
        for i in range(n):
            x0 = i / n * w; x1 = (i + 1) / n * w; y = lambda x: .1 * math.sin(x / w * 5.5) * (x / w + .2); hh = lambda x: h * (1 - .55 * x / w)
            def make(x0=x0, x1=x1):
                V = self.bm.verts.new
                a, b, c, d = [(x0, y(x0), -hh(x0) / 2), (x1, y(x1), -hh(x1) / 2), (x1, y(x1), hh(x1) / 2), (x0, y(x0), hh(x0) / 2)]
                for o, fl in ((.025, 1), (-.025, 0)):
                    q = [V((p[0], p[1] - o, p[2])) for p in (a, b, c, d)]; self.bm.faces.new(q if fl else q[::-1])
            self._add(make, m, **self._kw({"color": lin(color, .85 + .3 * (i % 2))}, False))
    def banner(self, m, w=.8, h=2.0, color="red", trim="gold", icon=True):
        """Hanging banner on a wall plane, origin at top center, +Y out."""
        pts = [(-w / 2, 0), (-w / 2, -h), (0, -h + w * .35), (w / 2, -h), (w / 2, 0)]
        self.poly(pts, .06, m @ T(y=.06), color=color, shade=.25)
        self.poly([(x * 1.14, z * 1.03) for x, z in pts], .05, m @ T(y=.03), color=trim)
        self.rod(m @ Vector((-w * .65, .1, 0)), m @ Vector((w * .65, .1, 0)), .05, seg=6, color="wood_dark")
        if icon:  # bean silhouette: the town's crest
            c = [(0.17 * w * a, -h * .42 + b * w * .3) for a, b in ((-1.05, -1), (1.05, -1), (1.3, -.4), (1.1, .3), (.7, .85), (0, 1.1), (-.7, .85), (-1.1, .3), (-1.3, -.4))]
            self.poly(c, .03, m @ T(y=.115), color=trim)
    def horn(self, m, L=1.6, Rr=.9, paint="red", band="white", lip="white", inner="crimson_dark", core="brass", seg=14, glow=False, drum="metal_dark"):
        """Megaphone along local +Y, throat at the origin, big mouth at y=L."""
        M = m @ T(rx=-90)
        p = [(.2 * Rr, 0), (.23 * Rr, .22 * L), (.33 * Rr, .46 * L), (.5 * Rr, .68 * L), (.76 * Rr, .88 * L), (1.0 * Rr, 1.0 * L)]
        f = self.lathe(p, M, seg=seg, color=paint); self.ringpaint(f, seg, {2: band}); self.ramp(f, min(v.co.z for q in f for v in q.verts), max(v.co.z for q in f for v in q.verts), .6)
        q = [(.96 * Rr, .985 * L), (.72 * Rr, .85 * L), (.46 * Rr, .66 * L), (.26 * Rr, .42 * L), (0, .36 * L)]
        g = self.lathe(q, M, seg=seg, color=inner, mat="M_glow" if glow else "M_vcol")
        self.ringpaint(g, seg, {0: lin(inner, 1.5), 1: lin(inner, 1.0), 2: lin(inner, .6 if not glow else 1.6), 3: lin(inner, .35 if not glow else 2.4)})
        self.torus(Rr, .085 * Rr, M @ T(z=L), seg=seg, sides=4, color=lip)
        self.lathe([(0, .34 * L), (.13 * Rr, .4 * L), (.17 * Rr, .62 * L), (.1 * Rr, .76 * L), (0, .8 * L)], M, seg=8, color=core, mat="M_glow" if glow else "M_metal")
        self.lathe([(0, -.36 * L), (.3 * Rr, -.36 * L), (.38 * Rr, -.29 * L), (.38 * Rr, -.03 * L), (.27 * Rr, .06 * L), (.2 * Rr, .06 * L)], M, seg=8, color=drum, smooth=False, shade=.3)
        self.torus(.385 * Rr, .045 * Rr, M @ T(z=-.16 * L), seg=8, sides=3, color="brass", mat="M_metal")

def bean(m, M, h=1.5, col="bean", hat=None):
    """Townsfolk for scale in review renders only."""
    m.lathe([(r, z) for r, z in bean_profile(h * .92, h * .3, .1)], M, seg=12, color=col)
    for sx in (-1, 1):
        m.ball(1, M @ T(sx * h * .16, .05, .07, s=(.13, .19, .08)), seg=7, rings=4, color="bean_dark"); m.ball(1, M @ T(sx * h * .32, 0, h * .42, s=(.09, .1, .2)), seg=7, rings=4, color=col)

# ---------------------------------------------------------------- review renders

def shot(place, out, size=(1600, 900), target=(0, 0, 2), dist=30, yaw=25, pitch=20, ortho=10.0, ground=True, beans=(), persp=None):
    """Render GLBs like the game shows them (glow glows, grass below). place: [(path, x, y, rz)].
    Camera stands at +Y (the models' front) turned by yaw."""
    reset(); sc = bpy.context.scene
    for i, (g, x, y, rz) in enumerate(place):
        before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, g + ".glb"))
        piv = empty("p%d" % i, loc=(x, y, 0)); piv.rotation_euler = (0, 0, math.radians(rz))
        for o in [o for o in bpy.data.objects if o not in before and o is not piv]:
            if o.parent is None: o.parent = piv
    for o in bpy.data.objects:
        if o.type == "MESH":
            for s in o.material_slots:
                n = s.material.name.split(".")[0]
                if n.startswith("M_"): s.material = fixed(n)
    if beans:
        b = Mesh("beans")
        for x, y in beans: bean(b, T(x, y, 0))
        b.finish()
    if ground:
        g = Mesh("ground"); g.box(400, 400, .1, T(z=-.1), color="grass"); g.finish()
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    p, a = math.radians(pitch), math.radians(yaw); t = Vector(target)
    co.location = t + Vector((math.sin(a) * math.cos(p), math.cos(a) * math.cos(p), math.sin(p))) * dist
    co.rotation_euler = (t - co.location).to_track_quat("-Z", "Y").to_euler()
    if persp: cam.lens = persp
    else: cam.type = "ORTHO"; cam.ortho_scale = ortho
    for e, rot in ((3.4, (48, 0, 150)), (.8, (60, 0, -60))):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.angle = .05; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(q) for q in rot]; sc.collection.objects.link(o)
        l.color = (1, .95, .85) if e > 1 else (.75, .85, 1)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .62, .78, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75; sc.world = w
    sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = size; sc.render.filepath = os.path.abspath(out)
    bpy.ops.render.render(write_still=True); print("SHOT", out)

def fixed(n):
    k = "R" + n[1:]; m = bpy.data.materials.get(k)
    if m: return m
    m = material(n + "_x"); m.name = k; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); a = next(x for x in m.node_tree.nodes if x.type == "VERTEX_COLOR"); a.layer_name = ""  # imported GLBs rename the layer: use the active one
    if n == "M_glow": m.node_tree.links.new(a.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.3
    if n == "M_metal": b.inputs["Metallic"].default_value = .4; b.inputs["Roughness"].default_value = .4
    if n == "M_glass": b.inputs["Alpha"].default_value = .45
    return m

def row(paths, out, gap=6, size=(1600, 900), ortho=None, h=3, yaw=22, pitch=16, beans=True):
    """Line of models, side by side, with a bean for scale beside each."""
    n = len(paths); a = math.radians(yaw)
    # step along the camera's right axis so that spacing on screen is even
    pl = [(p, -(i - (n - 1) / 2) * gap * math.cos(a), (i - (n - 1) / 2) * gap * math.sin(a), 0) for i, p in enumerate(paths)]
    bs = [(x - gap * .42 * math.cos(a), y + gap * .42 * math.sin(a) + .5) for _, x, y, _ in pl] if beans else ()
    shot(pl, out, size=size, target=(0, 0, h / 2), dist=80, yaw=yaw, pitch=pitch, ortho=ortho or n * gap * 1.03, beans=bs)

SHOTS = os.path.join(ROOT, "shots")
