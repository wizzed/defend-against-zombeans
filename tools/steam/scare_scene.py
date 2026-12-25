"""The jump scare for the Steam page: a Zombean has jumped at the camera and sticks to the screen.
  blender -b --factory-startup -t 6 -P tools/steam/scare_scene.py -- <repo> <out folder> <shot,shot|all> [samples] [scale]
Usually started by scare.py, which also puts the title on. The horde behind is the game's own models. The one on the glass is the
game's Shambler (same bean profile, colors, belt, patch, face) built again with enough polygons for a close-up.
The camera stands at +Y and looks along -Y, so left in the picture is +X. The glass is the plane y = 0."""
import bpy, sys, os, math, random
import numpy as np
from mathutils import Vector, Matrix, noise
A = sys.argv[sys.argv.index("--") + 1:]; ROOT, OUT, WANT = os.path.abspath(A[0]), os.path.abspath(A[1]), A[2]; SAMPLES = int(A[3]) if len(A) > 3 else 64; SCALE = float(A[4]) if len(A) > 4 else 1.0
R = math.radians; rnd = random.Random(8)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
def lin(h, k=1.0): return tuple(min(1, k * (int(h[i:i + 2], 16) / 255) ** 2.2) for i in (1, 3, 5)) + (1.0,)
LIME, LIME_D, WOOD, CLOTH, WHITE, INK, TONGUE = "#8fd14f", "#4f8a34", "#7d4b2a", "#e8dcc0", "#fbf5ea", "#1b1216", "#d93a60"
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- materials
def material(name, rough=.45, coat=.0, sss=0.0, bump=0.0, scale=60, spec=.5):
    """Color comes from the mesh ("Color"), where it touches the glass ("touch") it is wet."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree; b = n.nodes["Principled BSDF"]; c = n.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Color"
    n.links.new(c.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough; b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = .12; b.inputs["Specular IOR Level"].default_value = spec
    if sss: b.inputs["Subsurface Weight"].default_value = sss; b.inputs["Subsurface Radius"].default_value = (.6, 1.0, .25); b.inputs["Subsurface Scale"].default_value = .05
    if bump:
        a = n.nodes.new("ShaderNodeAttribute"); a.attribute_name = "rest"; t = n.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = scale; t.inputs["Detail"].default_value = 3
        u = n.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value = bump; u.inputs["Distance"].default_value = .01
        n.links.new(a.outputs["Vector"], t.inputs["Vector"]); n.links.new(t.outputs["Fac"], u.inputs["Height"]); n.links.new(u.outputs["Normal"], b.inputs["Normal"])
    return m
SKIN = material("skin", .42, .22, .25, .10, 38); WET = material("wet", .38, .3, .2, .06, 50); TOOTH = material("tooth", .22, .6, .1); PLAIN = material("plain", .8, 0, 0, .5, 90)

def eye_material(name, gaze, size, iris):
    """White ball, a dark pupil where the gaze goes. The pattern sits on the shape before the squash ("rest")."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree; b = n.nodes["Principled BSDF"]; L = n.links.new
    a = n.nodes.new("ShaderNodeAttribute"); a.attribute_name = "rest"; nn = n.nodes.new("ShaderNodeVectorMath"); nn.operation = "NORMALIZE"; d = n.nodes.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"; d.inputs[1].default_value = Vector(gaze).normalized()
    L(a.outputs["Vector"], nn.inputs[0]); L(nn.outputs[0], d.inputs[0]); ac = n.nodes.new("ShaderNodeMath"); ac.operation = "ARCCOSINE"; L(d.outputs["Value"], ac.inputs[0])
    r = n.nodes.new("ShaderNodeValToRGB"); e = r.color_ramp.elements; mr = n.nodes.new("ShaderNodeMath"); mr.operation = "DIVIDE"; mr.inputs[1].default_value = 1.6; L(ac.outputs[0], mr.inputs[0]); L(mr.outputs[0], r.inputs["Fac"])
    k = size / 1.6; e[0].position = 0; e[0].color = lin("#0d090c"); e[1].position = 1; e[1].color = lin("#e9e2c4")
    for p, c in ((k * .97, "#0d090c"), (k * 1.03, iris), (k * 1.03 + .03, iris), (k * 1.03 + .045, "#fffdf2"), (.62, "#fffbe8")): q = e.new(min(p, .99)); q.color = lin(c)
    col = r.outputs["Color"]
    for off, w in (((.30, 0, .36), .15), ((-.20, 0, -.24), .065)):  # catch lights, they belong to a cartoon eye
        d2 = n.nodes.new("ShaderNodeVectorMath"); d2.operation = "DOT_PRODUCT"; d2.inputs[1].default_value = (Vector(gaze).normalized() + Vector(off) * size / .5).normalized(); L(nn.outputs[0], d2.inputs[0])
        s = n.nodes.new("ShaderNodeMapRange"); s.inputs["From Min"].default_value = math.cos(w * size / .5 + .012); s.inputs["From Max"].default_value = math.cos(w * size / .5 - .012); L(d2.outputs["Value"], s.inputs["Value"]); mx = n.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; L(s.outputs[0], mx.inputs["Factor"]); L(col, mx.inputs[6]); mx.inputs[7].default_value = (1, 1, 1, 1); col = mx.outputs[2]
    L(col, b.inputs["Base Color"]); L(col, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .22
    b.inputs["Roughness"].default_value = .12; b.inputs["Coat Weight"].default_value = 1.0; b.inputs["Coat Roughness"].default_value = .03; return m

# ---------------------------------------------------------------- shapes
def obj(name, vs, fs, m=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); me.update(); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    if m: me.materials.append(m)
    return o
def ball(name, r, loc, rot=(0, 0, 0), seg=96, fn=None):
    vs = []; fs = []; n = seg // 2
    for i in range(n + 1):
        t = math.pi * i / n
        for j in range(seg): p = 2 * math.pi * j / seg; vs.append((math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t)))
    for i in range(n):
        for j in range(seg): fs.append((i * seg + j, (i + 1) * seg + j, (i + 1) * seg + (j + 1) % seg, i * seg + (j + 1) % seg))
    r = (r, r, r) if not hasattr(r, "__len__") else r; M = Matrix.Translation(loc) @ Matrix.Rotation(R(rot[2]), 4, "Z") @ Matrix.Rotation(R(rot[1]), 4, "Y") @ Matrix.Rotation(R(rot[0]), 4, "X")
    q = []
    for v in vs:
        v = fn(Vector(v)) if fn else Vector(v); q.append(M @ Vector((v.x * r[0], v.y * r[1], v.z * r[2])))
    return obj(name, q, fs)
PROFILE = [(0.0, 0.0), (0.42, 0.012), (0.70, 0.055), (0.90, 0.14), (0.99, 0.25), (1.0, 0.36), (0.965, 0.50), (0.90, 0.64), (0.82, 0.76), (0.68, 0.87), (0.48, 0.945), (0.25, 0.985), (0.0, 1.0)]
def radius(z, H=1.54, r=.5, B=.13):
    """The house bean of omz.py, run through a soft spline."""
    t = (z - B) / H
    if t <= 0 or t >= 1: return 0.0
    return r * float(np.interp(t, FT, FR))
_a = np.array(PROFILE); _s = np.linspace(0, 1, 13); _p = _a.copy()
for _ in range(5):  # corner cutting: a clean dome
    _q = [_p[0]]
    for a, b in zip(_p, _p[1:]): _q += [a * .75 + b * .25, a * .25 + b * .75]
    _p = np.array(_q + [_p[-1]])
FT, FR = _p[:, 1], _p[:, 0]; _o = np.argsort(FT, kind="stable"); FT, FR = FT[_o], FR[_o]
def lathe(name, prof, seg=160):
    vs = [(r * math.cos(2 * math.pi * j / seg), r * math.sin(2 * math.pi * j / seg), z) for r, z in prof for j in range(seg)]
    return obj(name, vs, [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(len(prof) - 1) for j in range(seg)])
def ring(name, c, r, thick, normal, seg=64, sides=20):
    """r: (sideways, up). A torus around the normal."""
    q = Vector(normal).to_track_quat("Z", "Y").to_matrix(); vs = []
    for i in range(seg):
        a = 2 * math.pi * i / seg; d = Vector((math.cos(a) * r[0], math.sin(a) * r[1], 0)); u = d.normalized()
        for k in range(sides): b = 2 * math.pi * k / sides; vs.append(Vector(c) + q @ (d + u * math.cos(b) * thick + Vector((0, 0, math.sin(b) * thick))))
    return obj(name, vs, [(i * sides + k, ((i + 1) % seg) * sides + k, ((i + 1) % seg) * sides + (k + 1) % sides, i * sides + (k + 1) % sides) for i in range(seg) for k in range(sides)])
def join(obs, name):
    vs = []; fs = []
    for o in obs: n = len(vs); vs += [v.co.copy() for v in o.data.vertices]; fs += [tuple(n + i for i in p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o)
    return obj(name, vs, fs)
def melt(o, voxel, times, cut=None, again=None):
    """Melts overlapping shapes into one skin, cuts a hole with a soft lip."""
    def mod(k, **a):
        x = o.modifiers.new(k, k)
        for p, v in a.items(): setattr(x, p, v)
    mod("REMESH", mode="VOXEL", voxel_size=voxel); mod("SMOOTH", factor=.5, iterations=times)
    if cut: mod("BOOLEAN", operation="DIFFERENCE", object=cut, solver="EXACT"); mod("REMESH", mode="VOXEL", voxel_size=again or voxel); mod("SMOOTH", factor=.5, iterations=14)
    d = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(d)); o.modifiers.clear(); o.data = me
    if cut: bpy.data.objects.remove(cut)
    return o
def coords(o): a = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("co", a); return a.reshape(-1, 3).astype(np.float64)
def finish(o, m, P, color, rest=None, touch=None):
    """P: final places, color: rgb per vertex."""
    me = o.data; me.vertices.foreach_set("co", P.astype(np.float32).ravel()); c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.hstack([np.clip(color, 0, 1), np.ones((len(P), 1))]).astype(np.float32).ravel())
    a = me.attributes.new("rest", "FLOAT_VECTOR", "POINT"); a.data.foreach_set("vector", (P if rest is None else rest).astype(np.float32).ravel())
    me.materials.clear(); me.materials.append(m); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.update(); HERO.append(o); return o
HERO = []
def rgb(h, k=1.0): return np.array(lin(h, k)[:3])
def blend(a, b, t): t = np.asarray(t)[:, None]; return a * (1 - t) + b * t
def press(P, at, soft=.014, wide=.10, reach=.12, c=None):
    """Flattens what is in front of y = at and pushes it outward. Returns places and how firmly each point sits on the glass."""
    P = P.copy(); y = P[:, 1] - at; c = np.array(c if c is not None else P[y > -.02][:, [0, 2]].mean(0) if (y > -.02).any() else (0, 0)); k = 1 + wide * np.exp(-(np.minimum(y, 0) / reach) ** 2)
    if (y > 0).any(): P[:, 0] = c[0] + (P[:, 0] - c[0]) * k; P[:, 2] = c[1] + (P[:, 2] - c[1]) * k
    P[:, 1] = at - soft * np.log1p(np.exp(-np.clip(y / soft, -60, 60))); far = y < -soft * 50; P[far, 1] = at + y[far]
    return P, smooth(-.006, .010, y)

# ---------------------------------------------------------------- the Zombean
def zombean(M, hands, eyes, mouth, glass=True, tongue=None, teeth=(), hand_r=(.165, .13, .18), elbow=-.03):
    """M: from his own space (feet at 0, face to +Y) to the world. hands: world places of the two palms.
    eyes: (x, z, radius, gaze, pupil). mouth: (x, z, half width, half height, how flat the upper lip is)."""
    at = lambda x, z, d=0.0: Vector((x, math.sqrt(max(0, radius(z) ** 2 - x * x)) + d, z)); T3 = np.array(M.to_3x3()); T = np.array(M.translation); world = lambda P: P @ T3.T + T
    zs = np.linspace(.13, 1.67, 150); zs = np.concatenate([[.1302], zs[1:-1], [1.6698]]); body = [lathe("b", [(max(radius(z), .002), z) for z in zs])]
    for x, z, r, g, p in eyes: c = at(x, z, -r * .30); body.append(ring("lid", c + Vector((0, r * .16, 0)), (r * .97, r * .97), r * .17, (x * .9, 1, .12))); body.append(ball("socket", r * 1.0, c - Vector((0, r * .10, 0)), seg=48))
    mx, mz, mw, mh, flat = mouth; mc = at(mx, mz, -.05)
    lips = lambda v: Vector((v.x, v.y, (v.z * flat if v.z > 0 else v.z) + .34 * v.x * v.x * (1 if v.z > -.9 else .6)))
    cut = ball("cut", (mw, .26, mh), mc, (0, 6, 0), 96, lips)
    o = melt(join(body, "body"), .012, 5, cut, .0075); L = coords(o); x, y, z = L.T
    col = blend(rgb(LIME, .80), rgb(LIME, 1.04), smooth(.62, 1.15, z)); low = blend(rgb(LIME_D, .45), rgb(LIME_D, .95), smooth(.12, .7, z)); col = np.where((z < .70)[:, None], low, col)
    mott = np.array([noise.noise(Vector(p) * 5.5) for p in L]); col *= (1 + .16 * mott)[:, None]
    for sx, sz, sr in ((.03, 1.56, .034), (.10, 1.60, .030), (-.07, 1.60, .026), (-.36, 1.12, .042), (-.40, 1.02, .026), (-.33, .90, .034), (.40, 1.14, .026)):  # spots, he has been dead for a while
        d = np.sqrt((x - sx) ** 2 + (y - math.sqrt(max(0, radius(sz) ** 2 - sx * sx))) ** 2 + (z - sz) ** 2); col = blend(col, rgb(LIME_D, 1.0), .62 * smooth(sr * 1.12, sr * .86, d))
    # inside of the mouth: how deep below the bean's own skin
    rad = np.interp(np.clip((z - .13) / 1.54, 0, 1), FT, FR) * .5; deep = rad - np.hypot(x, y); box = (np.abs(x - mx) < mw * 1.25) & (z > mz - mh * 1.4) & (z < mz + mh * 1.3) & (y > 0)
    lip = np.where(box, smooth(.004, .03, deep), 0); col = blend(col, rgb("#a63a4a"), lip * .92); col = blend(col, rgb("#25070f"), np.where(box, smooth(.05, .17, deep), 0))
    for ex, ez, er, g, p in eyes: d = np.hypot(x - ex, z - ez); col = blend(col, rgb(LIME_D, .8), np.where(y > 0, .55 * np.exp(-((d - er * 1.02) / (er * .16)) ** 2), 0))
    for sx, k in ((-.33, .05), (.33, .05)): d = np.hypot(x - sx, (z - (mz + .03)) * 1.2); col = blend(col, rgb("#e88a5a"), np.where(y > 0, .30 * np.exp(-(d / .075) ** 2), 0))
    W = world(L); W, t = press(W, -.02) if glass else (W, np.zeros(len(L))); t = t * (1 - lip); col = blend(col, rgb(LIME_D, .85), np.exp(-((t - .22) / .16) ** 2) * (1 - lip) * .55); col = blend(col, rgb("#b9ea6e"), smooth(.4, 1, t) * .5); finish(o, SKIN, W, col, L)
    # belt and patch, as in the game
    o = lathe("belt", [(radius(.70) + a, h) for a, h in ((-.02, .635), (.035, .65), (.05, .70), (.035, .75), (-.02, .765))]); L = coords(o); W = world(L); finish(o, PLAIN, press(W, -.02)[0] if glass else W, np.tile(rgb(WOOD), (len(L), 1)), L)
    n = 24; G = [(a / n * 2 - 1, b / n * 2 - 1) for b in range(n + 1) for a in range(n + 1)]; ca, sa = math.cos(R(9)), math.sin(R(9)); fr = lambda u, v: (.315 + .098 * (u * ca - v * sa) * (1 + .06 * v), .895 + .098 * (u * sa + v * ca))
    o = obj("patch", [at(*fr(u, v), .012 + .012 * (1 - max(abs(u), abs(v)) ** 6)) for u, v in G], [(b * (n + 1) + a, b * (n + 1) + a + 1, (b + 1) * (n + 1) + a + 1, (b + 1) * (n + 1) + a) for b in range(n) for a in range(n)]); L = coords(o); W = world(L); finish(o, PLAIN, press(W, -.012)[0] if glass else W, np.tile(rgb("#c9b68c", .85), (len(L), 1)), L * 3)
    for u, v, a in ((-.55, 1, 90), (.1, 1, 90), (.7, 1, 90), (-1, .4, 0), (-1, -.35, 0), (1, .3, 0), (1, -.45, 0), (-.4, -1, 90), (.35, -1, 90)):  # stitches
        o = ball("stitch", (.026, .009, .0075), at(*fr(u, v), .020), (0, a - 9, 0), 16); L = coords(o); W = world(L); finish(o, PLAIN, press(W, -.006)[0] if glass else W, np.tile(rgb("#4a2f22"), (len(L), 1)), L)
    # eyes
    for i, (ex, ez, r, g, p) in enumerate(eyes):
        o = ball("eye", r, (0, 0, 0), seg=128); L = coords(o); W = world(L + np.array(at(ex, ez, -r * .30))); W[:, 1] -= .035; W = press(W, -.010, .012, .06, .08)[0] if glass else W
        finish(o, eye_material(f"eye{i}", g, p, "#b9a21c"), W, np.ones((len(L), 3)), L)
    # teeth: rounded slabs that hang from the upper lip (or stand on the lower one)
    for tx, tz, w, h, rot in teeth:
        f = lambda v: Vector([math.copysign(abs(a) ** .42, a) for a in v]); c = at(tx, tz, -.080); o = ball("tooth", (w, .035, h), c, (0, rot, -math.degrees(math.asin(max(-1, min(1, tx / .5)))) * .8), 64, f); L = coords(o); W = world(L); W = press(W, -.030)[0] if glass else W
        finish(o, TOOTH, W, blend(rgb("#d9c488"), rgb(WHITE), smooth(-h, h * .4, (c.z - L[:, 2]) * (1 if tz > mz else -1))), L)
    if tongue:  # (path of (x, z, out of the mouth), radii)
        path, rs = tongue; parts = []; pts = [at(a, b, c) for a, b, c in path]; N = 26
        for k in range(N + 1):
            s = k / N * (len(pts) - 1); i = min(int(s), len(pts) - 2); f = s - i; q = lambda j: pts[max(0, min(len(pts) - 1, j))]
            p = .5 * (2 * q(i) + (q(i + 1) - q(i - 1)) * f + (2 * q(i - 1) - 5 * q(i) + 4 * q(i + 1) - q(i + 2)) * f * f + (3 * q(i) - q(i - 1) - 3 * q(i + 1) + q(i + 2)) * f ** 3); r = float(np.interp(s, range(len(rs)), rs)); parts.append(ball("t", (r, r * .55, r), p, seg=32))
        o = melt(join(parts, "tongue"), .008, 12); L = coords(o); W = world(L); W, t = press(W, -.006, .012, .14) if glass else (W, np.zeros(len(L)))
        px = np.interp(L[:, 2], [p.z for p in pts][::-1], [p.x for p in pts][::-1]); groove = np.exp(-((L[:, 0] - px) / .016) ** 2) * smooth(pts[-1].z - rs[-1] * .4, pts[-1].z + rs[-1] * .5, L[:, 2])
        c = np.tile(rgb(TONGUE), (len(L), 1)); c = blend(c, rgb("#8e1f45"), groove * .6); c = blend(c, rgb("#f48aa0"), t * .5); finish(o, WET, W, c, L)
    # arms: from the shoulder to the glass, round hands without fingers
    for sx, h in zip((1, -1), hands):
        if h is None: continue
        a = M @ Vector((sx * .43, .02, .93)); h = Vector(h); parts = []; mid = (a + h) / 2 + Vector((sx * .13, elbow, -.05))
        for k in range(31): t = k / 30; p = a * (1 - t) ** 2 + mid * 2 * t * (1 - t) + (h - Vector((0, .07, 0))) * t * t; r = .115 + .015 * t; parts.append(ball("a", r, p, seg=32))
        parts.append(ball("h", hand_r, h + Vector((0, -.055, 0)), (0, sx * -14, 0), 64)); o = melt(join(parts, "arm"), .010, 14); W = coords(o); L = W.copy(); W, t = press(W, -.004, .014, .10, .10) if glass else (W, np.zeros(len(W)))
        d = np.sqrt(((L - np.array(a)) ** 2).sum(1)); c = blend(rgb(LIME, .72), rgb(LIME, 1.02), smooth(.1, .5, d)); c *= (1 + .14 * np.array([noise.noise(Vector(p) * 6) for p in L]))[:, None]; c = blend(c, rgb(LIME_D, .85), np.exp(-((t - .22) / .16) ** 2) * .55); c = blend(c, rgb("#b9ea6e"), smooth(.4, 1, t) * .6); finish(o, SKIN, W, c, L)
    for sx in (1, -1):  # feet, kicking behind him
        f = ball("foot", (.17, .25, .11), (sx * .22, .06, .10), (20, 0, -sx * 12)); L = coords(f); finish(f, SKIN, world(L), np.tile(rgb(LIME_D, .7), (len(L), 1)), L)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "scare_night.py"), encoding="utf8").read())
