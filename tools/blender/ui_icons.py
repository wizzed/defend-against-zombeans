"""The interface's symbols as little toys: blender -b --factory-startup -P tools/blender/ui_icons.py -- <glyphs.json> <out dir> [name,name] [k/n]
glyphs.json holds the code-drawn shapes (scripts/tests/dump_glyphs.gd). Most symbols are those shapes blown up like enamel pins in
real colors, the ones people see most are modelled by hand. Then tools/ui/finish_icons.py puts the ink line around them.
Symbols whose color means something (players, tiers, flags, stars) come in two pictures: <name>_t, white and tinted by the game, and <name> on top."""
import sys, os, json; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
A = sys.argv[sys.argv.index("--") + 1:]; G = json.load(open(A[0])); OUT = A[1]
ONLY = [x for x in (A[2] if len(A) > 2 else "").split(",") if x]; PART = [int(x) for x in A[3].split("/")] if len(A) > 3 else [0, 1]
INK = "#33242c"; CREAM = "#fbf5ea"; RED = "#ee4438"; RED2 = "#a92a2c"; GOLD = "#ffc531"; GOLD2 = "#d8871c"; GREEN = "#86d13f"; GREEN2 = "#4c8a2c"
BLUE = "#4f92ea"; BLUE2 = "#2c5aa6"; PURPLE = "#b562f0"; PURPLE2 = "#6d32a8"; ORANGE = "#ff8a2b"; STEEL = "#b3c0cf"; STEEL2 = "#6d7b90"; WOOD = "#c98a4c"; WOOD2 = "#875230"; ICE = "#a5e6ff"; PINK = "#ff8fb0"
# name: a (main), b (its dark side), c (light), w (cream parts)
PAL = {
 "usd": (GOLD, GOLD2, "#ffe58a"), "scr": (STEEL, STEEL2, "#e6eef6"), "cor": (PURPLE, PURPLE2, "#ecc4ff"), "hrt": (RED, RED2, "#ffb0a8"), "heart": (RED, RED2, "#ffb0a8"),
 "shield": (BLUE, CREAM, "#9cc4ff"), "bolt": (GOLD, GOLD2), "house": (RED, BLUE2), "horn": (RED, RED2, CREAM), "horn_off": (STEEL, STEEL2, CREAM, RED), "skull": (CREAM, "#cdbca6"),
 "horns": (RED, RED2), "lock": (GOLD, STEEL2), "clock": (RED, RED2), "crown": (GOLD, GOLD2, None, RED), "warn": (GOLD, GOLD2), "steam": (BLUE, BLUE2),
 "cat3": (GOLD, STEEL2), "cat4": (ORANGE, WOOD2), "cat5": (GREEN, GREEN2), "cat6": (BLUE, BLUE2, None, GOLD), "cat7": (RED, STEEL2), "cat8": (GOLD, GOLD2),
 "sidearm": (RED, STEEL2), "shotgun": (STEEL, WOOD), "smg": (BLUE, STEEL2), "rifle": (GREEN2, WOOD), "spray": (ORANGE, RED, GOLD), "heavy": (GREEN, GREEN2), "energy": (PURPLE, BLUE, "#8ff2ff"), "wrench": (STEEL, RED),
 "frag": (GREEN, GREEN2, "#d7f7a8", GOLD), "decoy": (PINK, PURPLE), "flare": (RED, CREAM, GOLD), "cryomine": (BLUE, BLUE2), "orbital": (RED, STEEL2, "#ff9a8a"), "vest": (BLUE, BLUE2), "boots": (RED, INK), "magnet": (RED, RED2, None, STEEL),
 "gloves": (RED, CREAM, "#ff9a8a"), "gear": (STEEL, STEEL2), "hammer": (STEEL, WOOD), "bag": (WOOD, WOOD2, GOLD), "play": (GREEN, GREEN2), "portal": (PURPLE, BLUE2), "nails": (STEEL, STEEL2), "target": (RED, RED2), "bounce": (GREEN, STEEL2),
 "flame": (ORANGE, RED, GOLD), "flake": (ICE, BLUE, "#ffffff"), "pop": (ORANGE, RED), "shell": (GOLD, RED), "spikes": (STEEL, WOOD2), "thorns": (RED, RED2, PINK, GREEN), "seed": (GOLD, GREEN2, "#ffe79a", GREEN), "leaf": (GREEN, GREEN2, "#c8f09a"),
 "blob": (GREEN, GREEN2), "sock": (RED, RED2, GOLD), "shock": (GOLD, GOLD2, None, ICE), "sale": (GREEN, GREEN2), "spring": (STEEL, RED, None, RED), "cactus": (GREEN, WOOD), "sun": (GOLD, ORANGE, "#fff0b0"),
}
TINT = ["bean", "bean_down", "zed", "chase", "flee", "flag", "star"]
SAME = {"cat1": "house", "cat2": "horn"}
MATS = {}
def mat(c, rough=0.42, metal=0.0, emit=0.0):
    k = (c, rough, metal, emit)
    if k in MATS: return MATS[k]
    m = bpy.data.materials.new("i"); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(c); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = 0.35; b.inputs["Coat Roughness"].default_value = 0.2
    if emit: b.inputs["Emission Color"].default_value = lin(c); b.inputs["Emission Strength"].default_value = emit
    MATS[k] = m; return m
def fade(o, top, low, rough=0.4):
    """Colors a thing from top to bottom, for the soft look of light from above."""
    m = mat(top, rough=rough, metal=0.001 * len(MATS)); nt = m.node_tree; b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"); b.inputs["Metallic"].default_value = 0; b.inputs["Coat Weight"].default_value = 0
    g = nt.nodes.new("ShaderNodeTexCoord"); q = nt.nodes.new("ShaderNodeSeparateXYZ"); w = nt.nodes.new("ShaderNodeValToRGB"); w.color_ramp.elements[0].color = lin(low); w.color_ramp.elements[0].position = 0.15; w.color_ramp.elements[1].color = lin(top); w.color_ramp.elements[1].position = 0.95
    nt.links.new(g.outputs["Generated"], q.inputs[0]); nt.links.new(q.outputs["Z"], w.inputs[0]); nt.links.new(w.outputs[0], b.inputs["Base Color"]); o.data.materials.clear(); o.data.materials.append(m); return o
def put(data, c, name="i", **k):
    o = bpy.data.objects.new(name, data); bpy.context.scene.collection.objects.link(o); data.materials.append(mat(c, **k)); return o
def puff(pts, c, y=0.0, d=0.12, b=0.07, tint=False, **k):
    """A flat shape (x right, y down) as a soft plate. y grows toward the eye, d is half its thickness, b how round its edge is."""
    cu = bpy.data.curves.new("i", "CURVE"); cu.dimensions = "2D"; cu.fill_mode = "BOTH"; s = cu.splines.new("POLY"); s.points.add(len(pts) - 1)
    for q, p in zip(s.points, pts): q.co = (p[0], -p[1], 0, 1)
    s.use_cyclic_u = True; cu.extrude = max(0.0, d - b); cu.bevel_depth = b; cu.bevel_resolution = 5; cu.offset = -b
    o = put(cu, c, **k); o.rotation_euler = (math.radians(90), 0, 0); o.location.y = -y; o["tint"] = tint; return o
def kit(build, tint=False, **k):
    """Something from the shared modelling kit, one color a call: build(mesh)."""
    out = []
    def add(c, f, sub=0, tint=tint, **kk):
        m = Mesh("i"); f(m); bm = m.bm; me = bpy.data.meshes.new("i"); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me)
        for p in me.polygons: p.use_smooth = True
        o = put(me, c, **kk); o["tint"] = tint
        w = o.modifiers.new("b", "BEVEL"); w.width = 0.035; w.segments = 3; w.limit_method = "ANGLE"; w.angle_limit = math.radians(38)
        if sub: x = o.modifiers.new("s", "SUBSURF"); x.levels = x.render_levels = sub
        out.append(o)
    build(add); return out
def pipe(pts, r, c, r_end=None, tint=False, **k):
    """Round tube along points, tapering to r_end. A curve: the kit's tube twists where a path turns past the vertical."""
    cu = bpy.data.curves.new("i", "CURVE"); cu.dimensions = "3D"; s = cu.splines.new("POLY"); s.points.add(len(pts) - 1); e = r if r_end is None else r_end
    for i, (q, p) in enumerate(zip(s.points, pts)): q.co = (*p, 1); q.radius = (r + (e - r) * i / max(1, len(pts) - 1)) / r
    s.use_smooth = True; cu.bevel_depth = r; cu.bevel_resolution = 6; cu.use_fill_caps = True; o = put(cu, c, **k); o["tint"] = tint; return o
def plump(pts, c, d, y=0.0, tint=False, **k):
    """A flat shape (x right, y down) blown up like a cushion, d deep at its middle. For hearts, seeds and leaves."""
    n = len(pts); cx = sum(p[0] for p in pts) / n; cy = sum(p[1] for p in pts) / n; v = []; f = []; R = 14
    for side in (-1, 1):
        for i in range(R):
            t = math.pi / 2 * i / R; q = math.cos(t); z = math.sin(t) * d * side
            for a, b in pts: v.append((cx + (a - cx) * q, z - y, -(cy + (b - cy) * q)))
        v.append((cx, d * side - y, -cy)); base = (R * n + 1) * (0 if side < 0 else 1)
        for i in range(R):
            for j in range(n):
                h = (j + 1) % n
                f.append((base + i * n + j, base + i * n + h, base + (i + 1) * n + h, base + (i + 1) * n + j) if i < R - 1 else (base + i * n + j, base + i * n + h, base + R * n))
    me = bpy.data.meshes.new("i"); me.from_pydata(v, [], f); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me)
    for g in me.polygons: g.use_smooth = True
    o = put(me, c, **k); o["tint"] = tint; return o

def coin(add):
    add(GOLD2, lambda m: m.cyl(0.94, 0.30, T(0, 0.15, 0, rx=90), seg=48, bevel=0.07), metal=0.15)
    add(GOLD, lambda m: m.torus(0.78, 0.13, T(0, -0.16, 0, rx=90), seg=48, sides=14), metal=0.15)
    add("#ffdc66", lambda m: m.cyl(0.68, 0.06, T(0, -0.13, 0, rx=90), seg=48))
    puff([(-0.42, -0.36), (0.42, -0.36), (0.42, -0.14), (0.14, -0.14), (0.14, 0.46), (-0.14, 0.46), (-0.14, -0.14), (-0.42, -0.14)] if False else star_pts(5, 0.50, 0.25), GOLD2, 0.24, 0.09, 0.05)
def star_pts(n, r0, r1, turn=-90.0):
    return [(math.cos(math.radians(turn) + math.pi * i / n) * (r0 if i % 2 == 0 else r1), math.sin(math.radians(turn) + math.pi * i / n) * (r0 if i % 2 == 0 else r1)) for i in range(n * 2)]
def nut(add):
    pts = []
    for i in range(8):
        a = 2 * math.pi * i / 8
        for q, r in ((-0.27, 0.66), (-0.17, 0.98), (0.17, 0.98), (0.27, 0.66)): pts.append((math.cos(a + q * math.pi / 4) * r, math.sin(a + q * math.pi / 4) * r))
    return pts
def gear(main, dark, hub):
    def f(add):
        puff(nut(add), dark, 0.0, 0.2, 0.05, metal=0.25); puff([(x * 0.94, y * 0.94) for x, y in nut(add)], main, 0.12, 0.14, 0.06, metal=0.25)
        add(main, lambda m: m.torus(0.42, 0.13, T(0, -0.24, 0, rx=90), seg=36, sides=12), metal=0.25); add(hub, lambda m: m.cyl(0.32, 0.1, T(0, -0.18, 0, rx=90), seg=32))
    return f
def gem(add):
    ring = lambda r, z, n=6, o=0.0: [(r * math.sin(o + 2 * math.pi * i / n), z, r * math.cos(o + 2 * math.pi * i / n)) for i in range(n)]
    me = bpy.data.meshes.new("i"); v = ring(0.98, 0.0) + ring(0.98, -0.12) + ring(0.60, -0.46); f = []
    for a in (0, 6):
        for i in range(6): f.append((a + i, a + (i + 1) % 6, a + 6 + (i + 1) % 6, a + 6 + i))
    f += [tuple(range(12, 18)), tuple(range(5, -1, -1))]; me.from_pydata(v, [], f); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me)
    for k, c in enumerate((PURPLE, PURPLE2, "#d08cff", "#e4b4ff", "#9a48dc")): me.materials.append(mat(c, rough=0.18))
    for i, p in enumerate(me.polygons): p.material_index = 1 if i < 6 else (3 if i == 12 else [2, 0, 4, 1, 4, 0][(i - 6) % 6] if i < 12 else 1)
    o = bpy.data.objects.new("i", me); bpy.context.scene.collection.objects.link(o)
def horn(face=GOLD, dark=RED):
    def f(add):
        X = T(-0.05, 0, 0.06, ry=78)
        add(face, lambda m: m.lathe([(0.0, -0.55), (0.2, -0.55), (0.24, -0.5), (0.28, -0.1), (0.42, 0.32), (0.72, 0.74), (0.78, 0.8), (0.72, 0.82), (0.36, 0.3), (0.0, 0.2)], X, seg=36))
        add(CREAM, lambda m: m.torus(0.75, 0.075, X @ T(0, 0, 0.8), seg=36, sides=12)); add(CREAM, lambda m: m.torus(0.27, 0.055, X @ T(0, 0, -0.16), seg=32, sides=10))
        add(RED if face == GOLD else GOLD, lambda m: m.ball(0.2, X @ T(0, 0, 0.62), seg=24, rings=14)); add(INK, lambda m: m.cyl(0.24, 0.22, X @ T(0, 0, -0.76), seg=28, bevel=0.05))
        add(dark, lambda m: m.box(0.2, 0.22, 0.62, T(-0.22, 0.0, -0.86, ry=8), bevel=0.06, seg=2))
    return f
def house(add):
    add(CREAM, lambda m: m.box(1.16, 0.8, 0.92, T(0, 0, -0.92), bevel=0.05, seg=2))
    add(RED, lambda m: m.poly([(-0.92, -0.06), (0.92, -0.06), (0.98, 0.08), (0.08, 0.92), (-0.08, 0.92), (-0.98, 0.08)], 1.1, T(0, -0.6, 0)))
    add(CREAM, lambda m: m.poly([(-0.5, 0.06), (0.5, 0.06), (0, 0.55)], 0.06, T(0, -0.64, 0)))
    add(WOOD2, lambda m: m.box(0.36, 0.12, 0.62, T(0, -0.42, -0.92), bevel=0.05, seg=2)); add(GOLD, lambda m: m.ball(0.05, T(0.1, -0.5, -0.62), seg=12, rings=8))
    for x in (-0.38, 0.38): add(BLUE, lambda m: m.box(0.22, 0.1, 0.26, T(x, -0.42, -0.5), bevel=0.03))
    add(STEEL2, lambda m: m.box(0.2, 0.22, 0.5, T(0.55, 0.1, 0.36), bevel=0.04))
def dice(add):
    add(CREAM, lambda m: m.box(1.24, 1.24, 1.24, T(0, 0, -0.62), bevel=0.2, seg=5))
    e = 0.625; d = 0.31
    def pip(c, x, y, z, **r): add(c, lambda m: m.cyl(0.125, 0.03, T(x, y, z, **r) @ T(0, 0, -0.015), seg=24, bevel=0.008))
    for x, z in ((-d, -d), (d, -d), (0, 0), (-d, d), (d, d)): pip(RED, x, -e, z, rx=90)
    for x, y in ((-d, -d), (0, 0), (d, d)): pip(INK, x, y, e)
    for y, z in ((-d, d), (d, -d)): pip(INK, e, y, z, ry=90); pip(INK, -e, y, z, ry=90)
def clock(add):
    add(RED2, lambda m: m.cyl(0.9, 0.34, T(0, 0.17, 0, rx=90), seg=48, bevel=0.08)); add(RED, lambda m: m.torus(0.8, 0.14, T(0, -0.18, 0, rx=90), seg=48, sides=14)); add(CREAM, lambda m: m.cyl(0.72, 0.06, T(0, -0.14, 0, rx=90), seg=48))
    for i in range(12): add(INK if i % 3 == 0 else STEEL2, lambda m: m.box(0.07, 0.05, 0.15 if i % 3 == 0 else 0.08, T(0, -0.22, 0) @ T(ry=i * 30) @ T(0, 0, 0.47)))
    add(INK, lambda m: m.box(0.13, 0.07, 0.5, T(0, -0.25, 0), bevel=0.04)); add(INK, lambda m: m.box(0.13, 0.07, 0.36, T(0, -0.27, 0, ry=118), bevel=0.04)); add(GOLD, lambda m: m.ball(0.12, T(0, -0.3, 0), seg=20, rings=12))
def lock(add):
    pipe([(-0.4, 0, -0.1), (-0.4, 0, 0.36)] + [(-0.4 * math.cos(math.pi * i / 16), 0, 0.4 + 0.42 * math.sin(math.pi * i / 16)) for i in range(17)] + [(0.4, 0, 0.36), (0.4, 0, -0.1)], 0.14, STEEL, metal=0.3)
    add(GOLD, lambda m: m.box(1.4, 0.62, 1.02, T(0, 0, -0.94), bevel=0.16, seg=4)); add(GOLD2, lambda m: m.box(1.1, 0.1, 0.1, T(0, -0.32, -0.16), bevel=0.04)); add(INK, lambda m: m.cyl(0.17, 0.1, T(0, -0.27, -0.34, rx=90), seg=24)); add(INK, lambda m: m.box(0.14, 0.1, 0.3, T(0, -0.32, -0.7), bevel=0.03))
def crown(add):
    n = 5
    def ring(m):
        pts = []; k = 60
        def make():
            lo = []; hi = []; lo2 = []; hi2 = []
            for i in range(k):
                a = 2 * math.pi * i / k; p = abs(((i * n / k) % 1.0) - 0.5) * 2; h = 0.05 + 0.72 * p ** 1.25; r = 0.74 + 0.1 * p
                for L, rr, z in ((lo, 0.74, -0.62), (hi, r, h), (lo2, 0.64, -0.62), (hi2, r - 0.09, h - 0.02)): L.append(m.bm.verts.new((rr * math.sin(a), -rr * math.cos(a), z)))
            for i in range(k):
                j = (i + 1) % k
                for f in ((lo[i], lo[j], hi[j], hi[i]), (hi[i], hi[j], hi2[j], hi2[i]), (hi2[i], hi2[j], lo2[j], lo2[i]), (lo2[i], lo2[j], lo[j], lo[i])): m.bm.faces.new(f)
        m._add(make, T(rx=-12), **m._kw({}, True))
    add(GOLD, ring, metal=0.15); add(GOLD2, lambda m: m.torus(0.74, 0.1, T(rx=-12) @ T(0, 0, -0.56), seg=48, sides=12), metal=0.15)
    for i in range(n):
        a = 2 * math.pi * (i + 0.0) / n; add([RED, BLUE, GREEN, BLUE, RED][i] if False else RED, lambda m: m.ball(0.13, T(rx=-12) @ T(0.84 * math.sin(a), -0.84 * math.cos(a), 0.82), seg=18, rings=12))
    for x, c in ((-0.42, BLUE), (0, RED), (0.42, BLUE)): add(c, lambda m: m.ball(0.13, T(rx=-12) @ T(x, -math.sqrt(max(0, 0.75 ** 2 - x * x)) - 0.02, -0.22), seg=16, rings=10), rough=0.15)
def bag(add):
    add(WOOD, lambda m: m.lathe([(0, -0.92), (0.5, -0.9), (0.78, -0.6), (0.8, -0.28), (0.6, 0.12), (0.3, 0.42), (0.26, 0.5), (0.36, 0.74), (0.42, 0.84), (0.3, 0.8), (0, 0.7)], seg=32), sub=1)
    add(RED, lambda m: m.torus(0.29, 0.085, T(0, 0, 0.45), seg=28, sides=12)); add(GOLD, lambda m: m.cyl(0.36, 0.1, T(0, -0.68, -0.32, rx=82), seg=32, bevel=0.03)); puff([(x * 0.42, y * 0.42 + 0.33) for x, y in star_pts(5, 0.6, 0.3)], GOLD2, 0.8, 0.05, 0.02)
def hammer(add):
    X = T(0.02, 0, -0.02, ry=38)
    add(WOOD, lambda m: m.cyl(0.13, 1.7, X @ T(0, 0, -1.0), seg=20, r2=0.11, bevel=0.03)); add(RED, lambda m: m.cyl(0.165, 0.5, X @ T(0, 0, -1.02), seg=20, bevel=0.04))
    add(STEEL2, lambda m: m.box(0.5, 0.44, 0.42, X @ T(-0.02, 0, 0.48), bevel=0.05, seg=2), metal=0.25); add(STEEL, lambda m: m.cyl(0.29, 0.34, X @ T(0.2, 0, 0.69, ry=90), seg=28, bevel=0.06), metal=0.25)
    add(STEEL, lambda m: m.box(0.44, 0.4, 0.4, X @ T(-0.44, 0, 0.49, ry=0), bevel=0.05, taper=0.8), metal=0.25)
def play(add): puff([(-0.52, -0.82), (-0.34, -0.9), (0.78, -0.16), (0.86, 0.0), (0.78, 0.16), (-0.34, 0.9), (-0.52, 0.82)], GREEN2, 0.0, 0.26, 0.12); puff([(-0.36, -0.58), (-0.26, -0.62), (0.52, -0.08), (0.56, 0.0), (0.52, 0.08), (-0.26, 0.62), (-0.36, 0.58)], "#a5e85c", 0.24, 0.1, 0.09)
def heart_pts(s, dy=0.0): return [(16 * math.sin(t) ** 3 / 17 * s, -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17 * s + dy) for t in (2 * math.pi * i / 72 for i in range(72))]
def heart(broken):
    def f(add):
        plump(heart_pts(1.04, 0.0), RED, 0.46, rough=0.25); add("#ffc2ba", lambda m: m.ball(1, T(-0.5, -0.36, 0.4, ry=-38, s=(0.17, 0.06, 0.09)), seg=20, rings=12), rough=0.2)
        if broken: puff([(-0.02, -0.66), (0.2, -0.24), (-0.04, 0.04), (0.18, 0.4), (0.02, 0.78), (0.03, 0.4), (-0.22, 0.02), (0.04, -0.24)], INK, 0.44, 0.08, 0.02)
    return f
def body(add, tint): add("#d6d6d6", lambda m: m.lathe([(0, -0.95), (0.34, -0.92), (0.58, -0.72), (0.66, -0.4), (0.62, 0.0), (0.54, 0.42), (0.4, 0.76), (0.2, 0.93), (0, 0.97)], seg=36), sub=1, tint=tint, rough=0.35)
def eye(add, x, z, r, look=(0, 0)):
    y = -math.sqrt(max(0.05, 0.56 ** 2 - x * x)); add("#ffffff", lambda m: m.ball(r, T(x, y, z, s=(1, 0.55, 1)), seg=24, rings=14), rough=0.15); add(INK, lambda m: m.ball(r * 0.5, T(x + look[0], y - r * 0.42, z + look[1], s=(1, 0.5, 1)), seg=18, rings=10), rough=0.15)
def zed(add):
    body(add, True); eye(add, -0.2, 0.36, 0.19, (0.02, -0.03)); eye(add, 0.24, 0.38, 0.16, (0.0, -0.02)); puff([(-0.2, 0.02), (0.26, -0.03), (0.28, 0.14), (0.14, 0.3), (-0.08, 0.32), (-0.22, 0.18)], INK, 0.60, 0.05, 0.03)
    for x, w in ((-0.09, 0.09), (0.12, 0.08)): add(CREAM, lambda m: m.box(w, 0.08, 0.12, T(x, -0.68, -0.13), bevel=0.02))
def bean(add):
    body(add, True)
    for x, z in ((-0.2, 0.34), (0.22, 0.36)): add(INK, lambda m: m.ball(0.12, T(x, -0.53, z, s=(1, 0.5, 1.15)), seg=20, rings=12), rough=0.12); add("#ffffff", lambda m: m.ball(0.04, T(x - 0.03, -0.60, z + 0.06, s=(1, 0.5, 1)), seg=12, rings=8), emit=0.6)
    add(INK, lambda m: m.tube([(0.02 + 0.17 * math.cos(a), -0.6 - 0.02 * math.sin(-a), 0.16 + 0.15 * math.sin(a)) for a in (math.radians(200 + i * 14) for i in range(11))], 0.042, sides=10))
    for x in (-0.4, 0.42): add(PINK, lambda m: m.ball(0.1, T(x, -0.42, 0.16, s=(1, 0.35, 0.7)), seg=16, rings=10))
# The two of the loading screen: both run to the right, one after the other's skin.
def chase(add):
    body(add, True); eye(add, -0.21, 0.4, 0.2, (0.0, -0.01)); eye(add, 0.22, 0.42, 0.18, (0.0, -0.01))
    puff([(-0.27, -0.1), (0.29, -0.13), (0.31, 0.12), (0.18, 0.36), (-0.06, 0.39), (-0.25, 0.2)], INK, 0.60, 0.06, 0.03)
    for x, z in ((-0.12, 0.04), (0.14, 0.06), (0.04, -0.3)): add(CREAM, lambda m: m.box(0.1, 0.08, 0.12, T(x, -0.69, z), bevel=0.02))
    for x, z in ((-0.5, -0.36), (0.5, 0.1)): pipe([(x * 0.9, -0.2, z - 0.1), (x, -0.55, z), (x * 0.9, -0.84, z + 0.06)], 0.13, "#d6d6d6", tint=True, rough=0.35); add("#d6d6d6", lambda m: m.ball(0.19, T(x * 0.9, -0.9, z + 0.06), seg=20, rings=12), tint=True, rough=0.35)
def flee(add):
    body(add, True); eye(add, -0.22, 0.4, 0.23, (-0.09, 0.0)); eye(add, 0.22, 0.42, 0.23, (-0.09, 0.0))
    for x, a in ((-0.26, -26), (0.26, 26)): add(INK, lambda m: m.box(0.26, 0.07, 0.065, T(x, -0.46, 0.75, ry=a), bevel=0.025))
    for x, z, q in ((-0.86, 0.98, 0.1), (-1.0, 0.1, 0.085)): add(ICE, lambda m: m.ball(q, T(x, -0.3, z, s=(0.8, 0.8, 1.25)), seg=18, rings=12), rough=0.1)
    puff([(-0.17, 0.02), (0.0, -0.05), (0.18, 0.01), (0.22, 0.2), (0.12, 0.38), (-0.1, 0.38), (-0.2, 0.2)], INK, 0.60, 0.06, 0.04); puff([(-0.1, 0.26), (0.02, 0.2), (0.12, 0.26), (0.08, 0.34), (-0.06, 0.34)], RED, 0.66, 0.03, 0.02)
    for x in (-0.6, 0.6): pipe([(x * 0.88, -0.1, 0.0), (x * 1.18, -0.14, 0.24), (x * 1.22, -0.2, 0.52)], 0.12, "#d6d6d6", tint=True, rough=0.35); add("#d6d6d6", lambda m: m.ball(0.18, T(x * 1.22, -0.2, 0.6), seg=20, rings=12), tint=True, rough=0.35)
def bean_down(add):
    body(add, True)
    for x in (-0.22, 0.22):
        for r in (45, -45): add(INK, lambda m: m.box(0.08, 0.08, 0.32, T(x, -0.56, 0.36, ry=r) @ T(0, 0, -0.16), bevel=0.03))
    add(INK, lambda m: m.tube([(0.17 * math.cos(a), -0.62, -0.1 + 0.14 * math.sin(a)) for a in (math.radians(20 + i * 14) for i in range(11))], 0.042, sides=10))
def star(add): puff(star_pts(5, 1.02, 0.52), "#d6d6d6", 0.0, 0.3, 0.17, tint=True, rough=0.25)
def flag(add):
    add(WOOD, lambda m: m.cyl(0.09, 1.86, T(-0.56, 0, -0.95), seg=18, bevel=0.02)); add(GOLD, lambda m: m.ball(0.14, T(-0.56, 0, 0.9), seg=18, rings=12))
    top = [(-0.48 + 1.36 * i / 10, -0.82 + 0.1 * math.sin(i * 0.7)) for i in range(11)]; low = [(-0.48 + 1.36 * i / 10, 0.14 + 0.1 * math.sin(i * 0.7)) for i in range(11)]
    puff(top + [(0.6, -0.3)] + low[::-1], "#d6d6d6", 0.02, 0.07, 0.04, tint=True)
def skull(add):
    add(CREAM, lambda m: m.ball(0.8, T(0, 0, 0.2, s=(1, 0.8, 0.92)), seg=32, rings=20)); add(CREAM, lambda m: m.box(0.8, 0.6, 0.56, T(0, -0.1, -0.86), bevel=0.14, seg=3))
    for x in (-0.31, 0.31): add(INK, lambda m: m.ball(0.23, T(x, -0.6, 0.12, s=(1, 0.42, 1.05)), seg=24, rings=14))
    puff([(0, 0.1), (0.11, 0.3), (-0.11, 0.3)], INK, 0.62, 0.06, 0.02)
    for x in (-0.2, 0, 0.2): add(INK, lambda m: m.box(0.05, 0.08, 0.26, T(x, -0.42, -0.84), bevel=0.01))
def horns(add):
    add(RED, lambda m: m.ball(0.7, T(0, 0, -0.26, s=(1, 0.85, 0.94)), seg=36, rings=22))
    for s in (-1, 1):
        # Short and thick, rooted in the head, turning up and a little in.
        pipe([(s * x, 0, z) for x, z in ((0.34, 0.08), (0.46, 0.18), (0.58, 0.29), (0.66, 0.42), (0.69, 0.56), (0.67, 0.7), (0.6, 0.84), (0.5, 0.95))], 0.21, CREAM, r_end=0.02)
        add(RED2, lambda m: m.torus(0.2, 0.06, T(s * 0.40, 0, 0.13, ry=s * 48), seg=28, sides=10))
        add(GOLD, lambda m: m.ball(0.17, T(s * 0.27, -0.52, -0.2, s=(1, 0.5, 0.86)), seg=20, rings=12), emit=0.6); add(INK, lambda m: m.ball(0.065, T(s * 0.24, -0.61, -0.22, s=(1, 0.5, 1.3)), seg=14, rings=8))
        # Low at the nose, high outside: angry.
        puff([(s * 0.06, 0.12), (s * 0.5, -0.12), (s * 0.54, 0.02), (s * 0.1, 0.26)][:: s], INK, 0.62, 0.07, 0.03)
    puff([(-0.3, 0.48), (-0.16, 0.55), (0.16, 0.55), (0.3, 0.48), (0.22, 0.7), (-0.22, 0.7)], INK, 0.52, 0.07, 0.03)
    for x in (-0.15, 0.15): puff([(x - 0.06, 0.53), (x + 0.06, 0.53), (x, 0.66)], CREAM, 0.6, 0.05, 0.015)
def flake(add):
    # Six arms, each exactly the same: a stem and two pairs of barbs.
    for k in range(6):
        u = (math.sin(math.radians(60 * k)), math.cos(math.radians(60 * k))); v = (-u[1], u[0]); at = lambda a, b: (u[0] * a + v[0] * b, 0, u[1] * a + v[1] * b)
        pipe([at(0, 0), at(0.94, 0)], 0.105, ICE, rough=0.2); add(ICE, lambda m: m.ball(0.105, T(*at(0.94, 0)), seg=18, rings=12), rough=0.2)
        for far, long in ((0.42, 0.26), (0.68, 0.24)):
            for side in (-1, 1): pipe([at(far, 0), at(far + long * 0.72, side * long * 0.72)], 0.078, ICE, rough=0.2); add(ICE, lambda m: m.ball(0.078, T(*at(far + long * 0.72, side * long * 0.72)), seg=14, rings=10), rough=0.2)
    add("#6fc4ff", lambda m: m.cyl(0.25, 0.3, T(0, 0.15, 0, rx=90) @ T(rz=30), seg=6, bevel=0.04), rough=0.2)
def gamepad(add):
    b = [(-0.5, -0.5), (-0.2, -0.42), (0.2, -0.42), (0.5, -0.5), (0.78, -0.36), (0.94, 0.1), (0.98, 0.5), (0.82, 0.68), (0.62, 0.56), (0.4, 0.26), (-0.4, 0.26), (-0.62, 0.56), (-0.82, 0.68), (-0.98, 0.5), (-0.94, 0.1), (-0.78, -0.36)]
    puff(b, BLUE, 0.0, 0.24, 0.14); puff([(x * 0.22 - 0.46, y * 0.22 - 0.1) for x, y in ((-0.33, -1), (0.33, -1), (0.33, -0.33), (1, -0.33), (1, 0.33), (0.33, 0.33), (0.33, 1), (-0.33, 1), (-0.33, 0.33), (-1, 0.33), (-1, -0.33), (-0.33, -0.33))], CREAM, 0.22, 0.08, 0.03)
    for x, z, c in ((0.46, 0.26, GOLD), (0.46, -0.06, GREEN), (0.3, 0.1, PURPLE), (0.62, 0.1, RED)): add(c, lambda m: m.ball(0.092, T(x, -0.26, z, s=(1, 0.7, 1)), seg=18, rings=12))
def screen(add):
    add(STEEL2, lambda m: m.box(0.2, 0.2, 0.4, T(0, 0, -0.82), bevel=0.04)); add(STEEL2, lambda m: m.box(0.86, 0.42, 0.14, T(0, 0, -0.94), bevel=0.05, seg=2))
    add(ORANGE, lambda m: m.box(1.9, 0.3, 1.36, T(0, 0, -0.52), bevel=0.1, seg=3)); add("#8fd8ff", lambda m: m.box(1.58, 0.06, 1.04, T(0, -0.16, -0.36), bevel=0.02), emit=0.12)
    puff([(-0.76, 0.32), (-0.3, -0.16), (0.02, 0.12), (0.3, -0.06), (0.76, 0.32)], GREEN, 0.2, 0.03, 0.01); add(GOLD, lambda m: m.ball(0.13, T(0.42, -0.2, 0.42, s=(1, 0.4, 1)), seg=20, rings=12))
def keyboard(add):
    add(STEEL2, lambda m: m.box(1.92, 0.3, 1.1, T(0, 0, -0.55), bevel=0.12, seg=3))
    for row, n in ((0.28, 4), (-0.04, 4)):
        for i in range(n): add(RED if (row, i) == (0.28, 1) or (row == -0.04 and i < 3) else CREAM, lambda m: m.box(0.34, 0.16, 0.25, T(-0.63 + i * 0.42, -0.2, row - 0.12), bevel=0.05, seg=2))
    add(CREAM, lambda m: m.box(1.18, 0.16, 0.22, T(0, -0.2, -0.45), bevel=0.05, seg=2))
def smooth(k, n=6):
    """A round closed line through the points (Catmull-Rom)."""
    out = []
    for q in range(len(k)):
        a, b, c, d = (k[(q + o) % len(k)] for o in (-1, 0, 1, 2))
        for i in range(n):
            t = i / n; out.append(tuple(0.5 * (2 * b[x] + (c[x] - a[x]) * t + (2 * a[x] - 5 * b[x] + 4 * c[x] - d[x]) * t * t + (3 * b[x] - a[x] - 3 * c[x] + d[x]) * t ** 3) for x in (0, 1)))
    return out
def gloves(add):
    # A boxing glove: a wide mitt that narrows to the wrist, the thumb tucked behind it, a plain cuff. No lines and no painted
    # shine on it: the parts are told apart by their own shading.
    mitt = smooth([(-0.60, -0.38), (-0.55, -0.70), (-0.34, -0.91), (0.06, -0.99), (0.50, -0.93), (0.79, -0.70), (0.88, -0.38), (0.84, 0.05), (0.70, 0.50), (0.56, 0.84), (0.16, 0.94), (-0.24, 0.84), (-0.38, 0.50), (-0.53, 0.05)], 8)
    thumb = smooth([(-0.46, -0.42), (-0.74, -0.42), (-0.92, -0.18), (-0.86, 0.16), (-0.66, 0.42), (-0.36, 0.64), (-0.1, 0.5), (-0.2, -0.1)], 8)
    fade(plump(thumb, RED, 0.30, -0.16), "#e2342f", "#7c0b11", 0.5); fade(plump(mitt, RED, 0.50, 0.14), "#f4453d", "#a81219", 0.42)
    # The cuff: as wide as the wrist where they meet, all corners round.
    def corner(cx, cy, r, a0): return [(cx + r * math.cos(math.radians(a0 + 9 * q)), cy + r * math.sin(math.radians(a0 + 9 * q))) for q in range(11)]
    puff(corner(0.60, 0.88, 0.10, 0) + corner(-0.27, 0.88, 0.10, 90) + corner(-0.32, 0.63, 0.05, 180) + corner(0.65, 0.63, 0.05, 270), CREAM, 0.22, 0.42, 0.045, rough=0.5)
def shock(add):
    # Half fire, half ice.
    puff([(-0.04, -0.96), (-0.04, 0.94), (-0.42, 0.82), (-0.74, 0.5), (-0.78, 0.1), (-0.6, -0.26), (-0.4, 0.0), (-0.3, -0.5)], RED, 0.0, 0.2, 0.09); puff([(-0.06, -0.2), (-0.06, 0.8), (-0.32, 0.68), (-0.46, 0.42), (-0.4, 0.14), (-0.26, 0.24)], GOLD, 0.16, 0.12, 0.07)
    for a in (90, 30, -30, -90): 
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a)); pipe([(0.12, -0.04, 0), (0.12 + 0.84 * c, -0.04, 0.9 * q)], 0.105, ICE)
        for t in (0.55, ):
            for e in (42, -42):
                c2, q2 = math.cos(math.radians(a + e)), math.sin(math.radians(a + e)); bx, bz = 0.12 + 0.84 * t * c, 0.9 * t * q
                if bx + 0.26 * c2 > 0.1: pipe([(bx, -0.06, bz), (bx + 0.27 * c2, -0.06, bz + 0.27 * q2)], 0.075, "#ffffff")
def orbital(add):
    add(STEEL2, lambda m: m.cyl(0.86, 0.16, T(0, 0, -0.92), seg=44, bevel=0.05), metal=0.2); add(RED, lambda m: m.torus(0.62, 0.09, T(0, 0, -0.74), seg=40, sides=12)); add(CREAM, lambda m: m.torus(0.34, 0.07, T(0, 0, -0.74), seg=32, sides=12))
    add("#8ff2ff", lambda m: m.cyl(0.24, 1.7, T(0, 0, -0.78), seg=28, r2=0.24), emit=0.5); add("#ffffff", lambda m: m.cyl(0.11, 1.74, T(0, -0.16, -0.77), seg=20), emit=0.8)
    for z in (0.5, 0.05): add(GOLD, lambda m: m.torus(0.42, 0.06, T(0, 0, z), seg=36, sides=10))
def blob(add):
    # What is left of a Bloater's lunch.
    body = [(0.86 * math.cos(a) * (1 + 0.06 * math.sin(3 * a)), 0.04 + 0.8 * math.sin(a) * (1 + 0.05 * math.cos(2 * a))) for a in (2 * math.pi * q / 48 for q in range(48))]
    plump(body, PURPLE, 0.56, rough=0.25)
    for x, z, r in ((-0.3, 0.3, 0.17), (0.3, 0.34, 0.14)): add("#ffffff", lambda m: m.ball(r, T(x, -0.46, z, s=(1, 0.5, 1)), seg=22, rings=12)); add(INK, lambda m: m.ball(r * 0.5, T(x + 0.02, -0.55, z - 0.03, s=(1, 0.5, 1)), seg=16, rings=10))
    add(INK, lambda m: m.ball(1, T(0.0, -0.5, -0.14, s=(0.3, 0.1, 0.2)), seg=26, rings=14)); add(GREEN, lambda m: m.ball(1, T(0.02, -0.56, -0.24, s=(0.2, 0.09, 0.1)), seg=20, rings=12)); pipe([(0.06, -0.62, -0.26), (0.08, -0.64, -0.5), (0.08, -0.62, -0.72)], 0.085, GREEN, r_end=0.11)
def sock(add):
    puff([(-0.4, -0.7), (0.28, -0.7), (0.3, 0.0), (0.42, 0.18), (0.76, 0.36), (0.86, 0.6), (0.72, 0.84), (0.36, 0.88), (-0.06, 0.66), (-0.38, 0.32)], RED, 0.0, 0.26, 0.16); puff([(-0.5, -0.96), (0.38, -0.96), (0.38, -0.62), (-0.5, -0.62)], CREAM, 0.0, 0.32, 0.12); puff([(0.52, 0.3), (0.8, 0.4), (0.88, 0.62), (0.74, 0.86), (0.5, 0.88), (0.44, 0.56)], GOLD, 0.06, 0.24, 0.14)
    for x, y, k in ((-0.72, 0.1, 1.0), (-0.5, 0.62, 0.8), (-0.88, 0.62, 0.6)): plump([(x + k * 0.17 * math.sin(a) * (1 - 0.6 * max(0, math.cos(a))), y - k * 0.25 * math.cos(a)) for a in (2 * math.pi * q / 32 for q in range(32))], BLUE, 0.12, rough=0.2)
def leaf(add):
    add(GREEN2, lambda m: m.tube([(0.05, 0, -0.8), (0.0, 0, -0.45), (-0.04, 0, -0.1), (0.0, 0, 0.12)], 0.085, sides=14))
    for s, k in ((-1, 0.86), (1, 1.0)):
        pts = [(0, 0), (0.18, -0.28), (0.5, -0.46), (0.86, -0.44), (0.98, -0.36), (0.9, -0.1), (0.66, 0.14), (0.3, 0.16)]; o = puff([(s * x * k, y * k - 0.1 - (0.12 if s > 0 else 0)) for x, y in (pts if s < 0 else pts)][:: s], GREEN if s > 0 else "#74c034", 0.03, 0.13, 0.1); o.rotation_euler.y = 0
        add("#d2f59f", lambda m: m.tube([(s * 0.1 * k, -0.15, 0.13 * k + 0.1 + (0.12 if s > 0 else 0)), (s * 0.46 * k, -0.17, 0.2 * k + 0.1 + (0.12 if s > 0 else 0)), (s * 0.78 * k, -0.16, 0.32 * k + 0.1 + (0.12 if s > 0 else 0))], 0.035, sides=8))
    add(WOOD2, lambda m: m.ball(0.5, T(0, 0, -0.86, s=(1.2, 0.9, 0.36)), seg=28, rings=14))
def seed(add):
    def drop(k): return [(k * 0.62 * math.sin(a) * (1 - 0.38 * max(0.0, math.cos(a)) ** 1.5) * 1.12 + 0.02, 0.26 - 0.72 * math.cos(a) * (1.0 if math.cos(a) > 0 else 0.92)) for a in (2 * math.pi * q / 64 for q in range(64))]
    plump(drop(1.0), "#4a3340", 0.42, rough=0.3)
    for x, w in ((-0.36, 0.06), (0.0, 0.085), (0.36, 0.06)):
        pts = []
        for q in range(13):
            t = -0.8 + 1.6 * q / 12; z = 0.72 * t; pinch = math.sqrt(max(0.0, 1 - t * t)) * (1 - 0.38 * max(0.0, t) ** 1.5); xx = x * pinch * 1.5; pts.append((xx + 0.02, -0.42 * math.sqrt(max(0.02, 1 - t * t - (xx / 0.7) ** 2 / max(0.05, pinch ** 2) * (1 - t * t) * 0.8)) - 0.01, z - 0.26))
        pipe(pts, w, "#ffe9c2")
    pipe([(0.02, 0, 0.3), (0.05, 0, 0.45), (0.14, 0, 0.6)], 0.08, GREEN2)
    puff([(0.12, -0.56), (0.24, -0.86), (0.54, -1.0), (0.86, -0.9), (0.72, -0.64), (0.42, -0.5)], GREEN, 0.0, 0.1, 0.08); puff([(0.14, -0.54), (-0.04, -0.8), (-0.32, -0.86), (-0.5, -0.74), (-0.32, -0.54), (-0.06, -0.48)], "#6fbf30", 0.0, 0.1, 0.08)
def warn(add): puff([(0, -0.92), (0.14, -0.84), (0.98, 0.66), (0.86, 0.84), (-0.86, 0.84), (-0.98, 0.66), (-0.14, -0.84)], GOLD, 0.0, 0.24, 0.12); puff([(-0.13, -0.38), (0.13, -0.38), (0.08, 0.28), (-0.08, 0.28)], INK, 0.26, 0.06, 0.03); add(INK, lambda m: m.ball(0.13, T(0, -0.26, -0.52, s=(1, 0.5, 1)), seg=20, rings=12))
def bolt(add): puff([(0.26, -1.0), (-0.64, 0.16), (-0.1, 0.16), (-0.28, 1.0), (0.66, -0.26), (0.1, -0.26)], GOLD, 0.0, 0.26, 0.09, rough=0.25)
def shield(add):
    sh = lambda k: [(-0.8 * k, -0.66 * k), (-0.4 * k, -0.76 * k), (0, -0.96 * k), (0.4 * k, -0.76 * k), (0.8 * k, -0.66 * k), (0.78 * k, 0.05 * k), (0.52 * k, 0.6 * k), (0, 0.98 * k), (-0.52 * k, 0.6 * k), (-0.78 * k, 0.05 * k)]
    puff(sh(1.0), CREAM, 0.0, 0.2, 0.08); puff(sh(0.78), BLUE, 0.16, 0.12, 0.08); puff([(-0.13, -0.42), (0.13, -0.42), (0.13, -0.12), (0.4, -0.12), (0.4, 0.12), (0.13, 0.12), (0.13, 0.42), (-0.13, 0.42), (-0.13, 0.12), (-0.4, 0.12), (-0.4, -0.12), (-0.13, -0.12)], CREAM, 0.3, 0.07, 0.04)
def frag(add):
    add(GREEN2, lambda m: m.ball(0.68, T(0, 0, -0.24, s=(0.95, 0.95, 1.02)), seg=32, rings=20))
    for z, r in ((-0.52, 0.6), (-0.2, 0.68), (0.1, 0.57)): add(GREEN, lambda m: m.torus(r * 0.96, 0.05, T(0, 0, z), seg=36, sides=10))
    add(STEEL, lambda m: m.cyl(0.24, 0.26, T(0, 0, 0.4), seg=24, bevel=0.04), metal=0.3); add(GOLD, lambda m: m.torus(0.22, 0.055, T(0.42, -0.05, 0.62, rx=90), seg=28, sides=10), metal=0.3); pipe([(-0.05, 0, 0.72), (-0.28, 0, 0.7), (-0.48, 0, 0.58), (-0.62, 0, 0.36), (-0.7, 0, 0.1), (-0.73, 0, -0.14)], 0.1, RED)
def sun(add):
    puff(star_pts(12, 1.02, 0.7), ORANGE, 0.0, 0.12, 0.06); add(GOLD, lambda m: m.ball(0.6, T(0, -0.05, 0, s=(1, 0.65, 1)), seg=36, rings=22), rough=0.25, emit=0.25); add("#fff4c4", lambda m: m.ball(0.13, T(-0.22, -0.38, 0.24, ry=-40, s=(1.4, 0.4, 0.8)), seg=16, rings=10), emit=0.4)
def magnet(add):
    arc = [(-0.56, 0, -0.35)] + [(-0.56 * math.cos(math.pi * i / 14), 0, 0.1 + 0.6 * math.sin(math.pi * i / 14)) for i in range(15)] + [(0.56, 0, -0.35)]
    pipe(arc, 0.25, RED)
    for x in (-0.56, 0.56): add(STEEL, lambda m: m.cyl(0.26, 0.42, T(x, 0, -0.76), seg=26, bevel=0.05), metal=0.35)
def boots(add):
    puff([(-0.44, -0.86), (0.22, -0.86), (0.26, 0.02), (0.6, 0.12), (0.9, 0.34), (0.9, 0.62), (-0.46, 0.62)], RED, 0.0, 0.36, 0.16); puff([(-0.52, 0.56), (0.96, 0.56), (0.96, 0.84), (-0.52, 0.84)], INK, 0.0, 0.4, 0.08); puff([(-0.54, -0.98), (0.32, -0.98), (0.32, -0.7), (-0.54, -0.7)], CREAM, 0.0, 0.42, 0.12)
    for k in range(3): puff([(0.02, -0.5 + k * 0.22), (0.3, -0.46 + k * 0.22), (0.3, -0.38 + k * 0.22), (0.02, -0.42 + k * 0.22)], GOLD, 0.38, 0.04, 0.02)
def cat5(add):
    add(WOOD, lambda m: m.cyl(0.62, 0.8, T(0, 0, -0.95), seg=28, r2=0.44, bevel=0.05)); add(GOLD, lambda m: m.torus(0.5, 0.06, T(0, 0, -0.42), seg=32, sides=10)); add(BLUE, lambda m: m.ball(0.52, T(-0.12, 0, 0.12, s=(1, 0.9, 0.8)), seg=30, rings=18))
    X = T(0.2, -0.2, 0.16, ry=78, rz=-24)
    add(STEEL2, lambda m: m.cyl(0.17, 0.72, X, seg=24, bevel=0.03), metal=0.25); add(RED, lambda m: m.cyl(0.24, 0.2, X @ T(0, 0, 0.62), seg=24, bevel=0.05)); add(CREAM, lambda m: m.torus(0.5, 0.06, T(-0.12, 0, 0.12), seg=32, sides=10))
def drop(add):
    plump([(0.02 + 0.66 * math.sin(q) * (1 - 0.62 * max(0.0, math.cos(q)) ** 1.3), 0.24 - (1.16 if math.cos(q) > 0 else 0.66) * math.cos(q)) for q in (2 * math.pi * k / 64 for k in range(64))], "#a6dc2e", 0.46, rough=0.18)
    add("#f3ffc4", lambda m: m.ball(0.13, T(-0.24, -0.42, -0.22, ry=24, s=(0.8, 0.4, 1.7)), seg=20, rings=12), rough=0.15)
    for x, z, r in ((0.7, 0.42, 0.16), (-0.74, 0.16, 0.11)): add("#8cc21c", lambda m: m.ball(r, T(x, 0, z), seg=20, rings=12), rough=0.18)
def wind(add):
    # Three gusts, each curling up at its end.
    for z, x0, x1, r, up in ((0.34, -0.92, 0.36, 0.3, 1), (-0.04, -0.7, 0.6, 0.0, 1), (-0.36, -0.86, 0.2, 0.26, -1)):
        if r == 0.0: r = 0.24; x1 = 0.62; up = 1; z = 0.0
        pts = [(x0, 0, z), ((x0 + x1) / 2, 0, z)] + [(x1 + r * math.sin(q), 0, z + up * (r - r * math.cos(q))) for q in (math.radians(d) for d in range(0, 251, 14))]
        pipe(pts, 0.105, "#e9fffa" if z else "#8fe9d6", rough=0.3)
        for e in (pts[0], pts[-1]): add("#e9fffa" if z else "#8fe9d6", lambda m: m.ball(0.105, T(*e), seg=16, rings=10), rough=0.3)
def rock(add):
    plump([(-0.94, 0.62), (-0.8, 0.0), (-0.44, -0.62), (0.06, -0.86), (0.5, -0.52), (0.86, 0.08), (0.96, 0.62), (0.7, 0.8), (-0.72, 0.8)], "#b98a5a", 0.5, rough=0.75)
    puff([(-0.4, -0.56), (0.06, -0.8), (0.22, -0.4), (-0.1, -0.1), (-0.5, -0.12)], "#dcb285", 0.42, 0.05, 0.03); puff([(0.3, 0.02), (0.62, -0.14), (0.8, 0.3), (0.42, 0.42)], "#8f6438", 0.42, 0.05, 0.03)
    add(GREEN, lambda m: m.ball(0.2, T(-0.62, -0.42, -0.6, s=(1.4, 0.7, 0.7)), seg=20, rings=12)); add(GREEN, lambda m: m.ball(0.15, T(0.66, -0.42, -0.66, s=(1.5, 0.7, 0.7)), seg=20, rings=12))
HAND = {"drop": drop, "wind": wind, "rock": rock, "usd": coin, "scr": gear(STEEL, STEEL2, INK), "gear": gear(ORANGE, "#b4541a", CREAM), "cor": gem, "hrt": heart(True), "heart": heart(False), "horn": horn(), "horn_off": horn(STEEL, STEEL2), "house": house, "clock": clock, "dice": dice, "lock": lock, "crown": crown,
 "bag": bag, "hammer": hammer, "play": play, "zed": zed, "bean": bean, "bean_down": bean_down, "chase": chase, "flee": flee, "star": star, "flag": flag, "skull": skull, "horns": horns, "leaf": leaf, "seed": seed, "warn": warn, "bolt": bolt, "shield": shield, "frag": frag, "sun": sun, "magnet": magnet, "boots": boots, "cat5": cat5, "gloves": gloves, "flake": flake, "gamepad": gamepad, "screen": screen, "keyboard": keyboard, "shock": shock, "orbital": orbital, "blob": blob, "sock": sock}

def flat(n):
    p = list(PAL[n]) + [None] * 4; a, b = p[0], p[1]; role = {"a": a, "b": b, "c": p[2] or "#ffffff", "w": p[3] or CREAM, "k": INK}
    parts = G[n]; y = 0.0; k = 1.0 / max(1.0, max(max(abs(q[0]), abs(q[1])) for pts, r in parts for q in pts)); parts = [[[[q[0] * k, q[1] * k] for q in pts], r] for pts, r in parts]
    for i, (pts, r) in enumerate(parts):
        xs = [q[0] for q in pts]; ys = [q[1] for q in pts]; thin = min(max(xs) - min(xs), max(ys) - min(ys)); big = thin > 0.7
        d = 0.2 if i == 0 else 0.13 if big else 0.1; bv = min(0.1 if big else 0.055, thin * 0.24)
        if i: y += 0.05 if not big else 0.09
        puff(pts, role[r], y + (0.0 if i == 0 else 0.06), d, bv, metal=0.2 if role[r] in (STEEL, STEEL2) else 0.0)

def scene():
    sc = bpy.context.scene; cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 2.5; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); co.location = (0, -10, 0); co.rotation_euler = (math.radians(90), 0, 0); sc.camera = co
    for e, rot, c, ang in ((2.7, (50, -24, 0), "#fff0d8", 10), (0.8, (70, 60, 0), "#cfe0ff", 40), (1.3, (150, 0, 0), "#ffd9f2", 60)):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = lin(c)[:3]; l.angle = math.radians(ang); q = bpy.data.objects.new("s", l); q.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(q)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[1].default_value = 0.62; b.inputs[0].default_value = (0.86, 0.84, 0.92, 1); sc.world = w
    sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 384; sc.render.image_settings.color_mode = "RGBA"; sc.eevee.taa_render_samples = 32
def shoot(name):
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True)
# How far each is turned: thick models show a side, flat pins only a hint of one.
TURN = {"dice": (26, -32), "chase": (5, 52), "flee": (5, 30), "house": (12, -24), "horn": (4, -14), "horn_off": (4, -14), "bag": (8, -12), "lock": (8, -20), "cat5": (12, 0), "crown": (6, 0), "gloves": (0, 0), "flake": (0, 0), "keyboard": (14, -8), "screen": (4, -16), "play": (6, -18), "hammer": (6, -10), "frag": (6, -10)}
names = [n for n in list(G) + [h for h in HAND if h not in G] if (n in HAND or n in PAL) and (not ONLY or n in ONLY)]
for n in names[PART[0]::PART[1]]:
    reset(); MATS.clear(); scene(); before = set(bpy.data.objects)
    if n in HAND: kit(HAND[n])
    else: flat(n)
    new = [o for o in bpy.data.objects if o not in before]; piv = empty("p"); rx, rz = TURN.get(n, (7, -16)); piv.rotation_euler = (math.radians(rx), 0, math.radians(rz))
    for o in new: o.parent = piv
    if n in TINT:
        shoot(n + "_all")
        for o in new: o.is_holdout = not o.get("tint")
        shoot(n + "_t")
        for o in new: o.is_holdout = bool(o.get("tint"))
    shoot(n)
print("ICONS3D", len(names[PART[0]::PART[1]]))
