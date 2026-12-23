"""Shared modelling kit for Defend against Zombeans. Run scripts with:
  blender -b --factory-startup -P tools/blender/<script>.py -- [args]

Conventions: 1 unit = 1 m, Z up, models FACE +Y (Godot -Z), origin at ground center.
Color lives in the vertex color layer "Col" (never textures). UV.x holds the part id used by
zombie.gdshader, UV.y holds emission. Materials by name: M_vcol (matte), M_metal, M_glow, M_glass.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MESHES = os.path.join(ROOT, "assets", "meshes")

# One palette for the whole game. Warm, creamy, slightly dusty. Bean cream comes from image.png.
P = dict(
    bean="#f3cf9e", bean_dark="#d9a874", ink="#33211c", mouth="#e07a6a", tongue="#f09a88",
    lime="#8fd14f", lime_dark="#4f8a34", amber="#ffb62e", amber_dark="#b8701a",
    purple="#a94fe0", purple_dark="#5c2a86", steel="#5b8fd6", steel_dark="#34517f",
    crimson="#e0263c", crimson_dark="#5a1220", acid="#b6ff3a",
    wood="#b5763f", wood_dark="#7d4b2a", wood_light="#d99f5f", plank="#c88a4e",
    stone="#a79f97", stone_dark="#6f6a69", plaster="#f2e2c4", roof="#d5533f", roof_dark="#9c3630",
    metal="#8b95a3", metal_dark="#4a5160", metal_light="#c9d1da", gun="#3b404c", brass="#e2b04a",
    blue="#3f7fe0", blue_dark="#27509a", yellow="#ffd23f", orange="#ff8a2b", red="#e8423a",
    white="#fbf5ea", black="#221d22", rope="#d8c08c", cloth="#e8dcc0", leather="#8a5636",
    leaf="#5fa04a", leaf_dark="#3c7440", leaf_light="#93c45a", grass="#7cb44f", dirt="#8f6a48",
    ice="#a8e6ff", cyan="#4fe3ff", lava="#ff5a1f", gold="#ffc93c", pink="#ff8fb0", heart="#ff3557",
)

def lin(c, k=1.0):
    """Hex (or palette name) to linear RGB, k multiplies brightness."""
    h = P.get(c, c).lstrip("#")
    out = []
    for i in (0, 2, 4):
        v = int(h[i:i + 2], 16) / 255.0
        v = v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
        out.append(min(1.0, v * k))
    return (*out, 1.0)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def T(x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1.0):
    """Transform: scale, then rotate (degrees, XYZ), then move."""
    sc = s if hasattr(s, "__len__") else (s, s, s)
    return Matrix.Translation((x, y, z)) @ Euler([math.radians(a) for a in (rx, ry, rz)]).to_matrix().to_4x4() @ Matrix.Diagonal((*sc, 1))

class Mesh:
    """Accumulates colored primitives into one mesh with up to four materials."""
    def __init__(self, name):
        self.name = name; self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Col")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []
    def _slot(self, mat):
        if mat not in self.mats: self.mats.append(mat)
        return self.mats.index(mat)
    def _paint(self, faces, color, part, emit, mat, smooth, shade=0.0, zr=None):
        """shade darkens toward the bottom of the primitive (cheap fake AO)."""
        a = lin(color) if isinstance(color, str) else color
        m = self._slot(mat)
        if shade and zr is None:
            zs = [v.co.z for f in faces for v in f.verts]; zr = (min(zs), max(zs))
        for f in faces:
            f.material_index = m; f.smooth = smooth
            for l in f.loops:
                k = 1.0
                if shade: k = 1.0 - shade * (1.0 - (l.vert.co.z - zr[0]) / max(1e-5, zr[1] - zr[0]))
                l[self.col] = (a[0] * k, a[1] * k, a[2] * k, 1.0)
                l[self.uv].uv = ((part + 0.5) / 16.0, 1.0 - emit)  # exporter flips V
    def _add(self, make, m, **kw):
        before = set(self.bm.faces); make()
        faces = [f for f in self.bm.faces if f not in before]
        verts = {v for f in faces for v in f.verts}
        for v in verts: v.co = m @ v.co
        if m.determinant() < 0: bmesh.ops.reverse_faces(self.bm, faces=faces)
        self._paint(faces, **kw)
        return faces
    @staticmethod
    def _kw(k, smooth):
        return dict(color=k.get("color", "white"), part=k.get("part", 0), emit=k.get("emit", 0.0),
                    mat=k.get("mat", "M_vcol"), smooth=k.get("smooth", smooth), shade=k.get("shade", 0.0))
    def box(self, sx, sy, sz, m=Matrix(), bevel=0.0, seg=1, taper=1.0, **k):
        """Box standing on z=0. bevel rounds edges, taper scales the top."""
        def make():
            r = bmesh.ops.create_cube(self.bm, size=1.0); vs = r["verts"]
            for v in vs:
                t = taper if v.co.z > 0 else 1.0
                v.co = Vector((v.co.x * sx * t, v.co.y * sy * t, (v.co.z + 0.5) * sz))
            if bevel > 0:
                es = list({e for v in vs for e in v.link_edges})
                bmesh.ops.bevel(self.bm, geom=es, offset=bevel, segments=seg, affect="EDGES", profile=0.5)
        return self._add(make, m, **self._kw(k, False))
    def cyl(self, r, h, m=Matrix(), r2=None, seg=12, bevel=0.0, **k):
        """Cylinder or cone standing on z=0. r2 is the top radius."""
        r2 = r if r2 is None else r2
        prof = [(0, 0), (r, 0), (r2, h), (0, h)] if bevel <= 0 else [(0, 0), (r - bevel, 0), (r, bevel), (r2, h - bevel), (max(0, r2 - bevel), h), (0, h)]
        return self.lathe(prof, m, seg=seg, **{"smooth": k.pop("smooth", False), **k})
    def lathe(self, prof, m=Matrix(), seg=16, **k):
        """Spin a (radius, z) profile, bottom to top, around Z."""
        def make():
            rings = []
            for r, z in prof:
                if r <= 1e-5: rings.append([self.bm.verts.new((0, 0, z))])
                else: rings.append([self.bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)])
            for a, b in zip(rings, rings[1:]):
                for i in range(seg):
                    j = (i + 1) % seg
                    if len(a) == 1 and len(b) == 1: continue
                    if len(a) == 1: self.bm.faces.new((a[0], b[j], b[i]))
                    elif len(b) == 1: self.bm.faces.new((a[i], a[j], b[0]))
                    else: self.bm.faces.new((a[i], a[j], b[j], b[i]))
        return self._add(make, m, **self._kw(k, True))
    def ball(self, r=1.0, m=Matrix(), seg=12, rings=8, **k):
        prof = [(r * math.sin(math.pi * i / rings), -r * math.cos(math.pi * i / rings)) for i in range(rings + 1)]
        return self.lathe(prof, m, seg=seg, **k)
    def torus(self, R, r, m=Matrix(), seg=16, sides=6, **k):
        def make():
            g = [[self.bm.verts.new(((R + r * math.cos(2 * math.pi * j / sides)) * math.cos(2 * math.pi * i / seg), (R + r * math.cos(2 * math.pi * j / sides)) * math.sin(2 * math.pi * i / seg), r * math.sin(2 * math.pi * j / sides))) for j in range(sides)] for i in range(seg)]
            for i in range(seg):
                for j in range(sides):
                    self.bm.faces.new((g[i][j], g[(i + 1) % seg][j], g[(i + 1) % seg][(j + 1) % sides], g[i][(j + 1) % sides]))
        return self._add(make, m, **self._kw(k, True))
    def tube(self, pts, r, m=Matrix(), sides=6, r_end=None, **k):
        """Round tube along points, capped. Used for mouths, cables, pipes, horns."""
        pts = [Vector(p) for p in pts]; n = len(pts); r_end = r if r_end is None else r_end
        def make():
            rings = []; up = Vector((0, 0, 1))
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
                ref = up if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0))
                a = d.cross(ref).normalized(); b = d.cross(a).normalized(); rr = r + (r_end - r) * i / max(1, n - 1)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * rr) for s in range(sides)])
            for a, b in zip(rings, rings[1:]):
                for s in range(sides): self.bm.faces.new((a[s], b[s], b[(s + 1) % sides], a[(s + 1) % sides]))
            self.bm.faces.new(rings[0]); self.bm.faces.new(list(reversed(rings[-1])))
        f = self._add(make, m, **self._kw(k, True))
        bmesh.ops.recalc_face_normals(self.bm, faces=f)
        return f
    def poly(self, pts2d, depth, m=Matrix(), **k):
        """Extrude a 2D outline (XZ plane, counter-clockwise seen from -Y) by depth along +Y."""
        def make():
            a = [self.bm.verts.new((x, 0, z)) for x, z in pts2d]; b = [self.bm.verts.new((x, depth, z)) for x, z in pts2d]; n = len(a)
            self.bm.faces.new(a); self.bm.faces.new(list(reversed(b)))
            for i in range(n): self.bm.faces.new((a[(i + 1) % n], a[i], b[i], b[(i + 1) % n]))
        f = self._add(make, m, **self._kw(k, False))
        bmesh.ops.recalc_face_normals(self.bm, faces=f)
        return f
    def tris(self): return sum(len(f.verts) - 2 for f in self.bm.faces)
    def finish(self, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
        """Make the object. Give animated pieces their own Mesh, pivoted at their local origin."""
        me = bpy.data.meshes.new(self.name); self.bm.to_mesh(me); self.bm.free()
        for n in self.mats: me.materials.append(material(n))
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        o.location = loc; o.rotation_euler = [math.radians(a) for a in rot]
        if parent: o.parent = parent
        return o

def empty(name, parent=None, loc=(0, 0, 0)):
    """Marker node: Muzzle, Muzzle2, Yaw, Pitch, Tip ... survives export as a Node3D."""
    o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o); o.location = loc
    if parent: o.parent = parent
    return o

def material(name):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
    nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.38 if name == "M_metal" else 0.8
    b.inputs["Metallic"].default_value = 0.65 if name == "M_metal" else 0.0
    if name == "M_glow":
        nt.links.new(a.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 2.0
    if name == "M_glass": b.inputs["Alpha"].default_value = 0.45
    return m

# ---------------------------------------------------------------- beans (image.png)

def bean_profile(h=1.5, r=0.5, base=0.12):
    """The house silhouette: narrow dome on top, wide low belly, tucked bottom."""
    pts = [(0.0, 0.0), (0.42, 0.012), (0.70, 0.055), (0.90, 0.14), (0.99, 0.25), (1.0, 0.36), (0.965, 0.50), (0.90, 0.64), (0.82, 0.76), (0.68, 0.87), (0.48, 0.945), (0.25, 0.985), (0.0, 1.0)]
    return [(x * r, base + z * h) for x, z in pts]

def bean_radius(z, h=1.5, r=0.5, base=0.12):
    pr = bean_profile(h, r, base)
    for (r0, z0), (r1, z1) in zip(pr, pr[1:]):
        if z0 <= z <= z1: return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return 0.0

class Face:
    """Draws ink features that hug a bean's surface. x is sideways, z is height."""
    def __init__(self, mesh, h=1.5, r=0.5, base=0.12, sy=1.0, out=0.012):
        self.m = mesh; self.a = (h, r, base); self.sy = sy; self.out = out
    def at(self, x, z, out=None):
        R = bean_radius(z, *self.a); y = math.sqrt(max(0.0, R * R - x * x)) * self.sy
        return Vector((x, y + (self.out if out is None else out), z))
    def eye(self, x, z, w=0.075, h=0.1, color="ink", cut=0.0, tilt=0.0, seg=10, **k):
        """Oval eye. cut 0..1 slices the top off (angry, smug, sad), tilt rotates the cut in degrees."""
        t = math.radians(tilt); pts = []
        for i in range(seg):
            a = 2 * math.pi * i / seg; ex = w * math.cos(a); ez = h * math.sin(a)
            lim = h * (1 - 2 * cut) + ex * math.tan(t)
            pts.append((ex, min(ez, lim) if cut > 0 else ez))
        self._decal(x, z, pts, color, **k)
    def _decal(self, x, z, pts, color, **k):
        bm = self.m.bm
        def make():
            c = bm.verts.new(self.at(x, z, self.out + 0.012)); vs = [bm.verts.new(self.at(x + a, z + b)) for a, b in pts]
            for i in range(len(vs)): bm.faces.new((c, vs[(i + 1) % len(vs)], vs[i]))
        self.m._add(make, Matrix(), **self.m._kw({"color": color, **k}, True))
    def line(self, pts, w=0.018, color="ink", sides=5, **k):
        """Mouths, brows, > < eyes. pts are (x, z)."""
        self.m.tube([self.at(x, z, 0.004) for x, z in pts], w, sides=sides, color=color, **k)
    def smile(self, x, z, w=0.12, d=0.06, n=7, **k):
        """d > 0 smiles, d < 0 frowns."""
        self.line([(x + w * (2 * i / (n - 1) - 1), z - d * (1 - (2 * i / (n - 1) - 1) ** 2)) for i in range(n)], **k)

# ---------------------------------------------------------------- output

def export(path):
    """Export the whole scene to assets/meshes/<path>.glb"""
    full = os.path.join(MESHES, path + ".glb"); os.makedirs(os.path.dirname(full), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=full, export_format="GLB", export_yup=True, export_apply=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False,
        export_cameras=False, export_lights=False, export_texcoords=True, export_normals=True, export_tangents=False)
    t = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("EXPORT %s tris=%d objects=%d" % (path, t, len(bpy.data.objects)))
    return full

def sheet(glbs, out, cols=5, cell=4.0, size=(1600, 900), yaw=25, pitch=18):
    """Render a contact sheet of GLBs (paths under assets/meshes) so you can look at your work."""
    reset(); sc = bpy.context.scene; n = len(glbs); rows = math.ceil(n / cols)
    for i, g in enumerate(glbs):
        before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, g + ".glb"))
        new = [o for o in bpy.data.objects if o not in before]
        piv = empty("p%d" % i, loc=((i % cols - (cols - 1) / 2) * cell, 0, (rows - 1 - i // cols) * cell))
        for o in new:
            if o.parent is None: o.parent = piv
        piv.rotation_euler = (0, 0, math.radians(180 + yaw))
    for m in bpy.data.materials:
        if m.use_nodes and m.name.startswith("M_"):
            b = next((x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
            if b and not b.inputs["Base Color"].is_linked:
                a = m.node_tree.nodes.new("ShaderNodeVertexColor"); m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = max(cols * cell, rows * cell * size[0] / size[1]) * 1.02
    co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); p = math.radians(pitch); mid = (rows - 1) * cell / 2 + cell * 0.4
    co.location = (0, -80 * math.cos(p), mid + 80 * math.sin(p)); co.rotation_euler = (math.pi / 2 - p, 0, 0); sc.camera = co
    for e, rot in ((3.2, (50, 10, 30)), (1.0, (60, -20, -120))):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(o)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.07, 0.085, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 2.5; sc.world = w
    sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = size; sc.render.filepath = os.path.abspath(out)
    bpy.ops.render.render(write_still=True); print("SHEET", out)

def argv(): return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
