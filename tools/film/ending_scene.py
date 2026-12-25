"""The trailer's ending, moving: a small Zombean in the dark sees you, runs and hits the screen, as on the Steam picture.
  blender -b --factory-startup -t 4 -P tools/film/ending_scene.py -- <repo> <out folder> <frames: 0-389 or 0-389:8 or 140,147> [samples] [scale]
Started by ending.py. The Zombean, the night and the glass come from tools/steam/scare_scene.py; here he only learns to move.
His meshes are built once, in the pose of the picture. Every frame then bends them: his own space -> the world -> flat on the glass."""
import sys, os, math, time
_a = sys.argv[sys.argv.index("--") + 1:]; REPO = os.path.abspath(_a[0]); FOUT = os.path.abspath(_a[1]); FRAMES = _a[2]; SPP = _a[3] if len(_a) > 3 else "64"; FSCALE = float(_a[4]) if len(_a) > 4 else 1.0; os.makedirs(FOUT, exist_ok=True)
sys.argv = ["blender", "--", REPO, FOUT, "none", SPP]; _src = REPO + "/tools/steam/scare_scene.py"
__file__ = _src; exec(compile(open(_src, encoding="utf8").read(), _src, "exec"))
sc.render.threads = 4; sc.render.use_persistent_data = True; sc.cycles.seed = 0

# ---------------------------------------------------------------- time, in seconds
FPS = 60; HIT = 165 / FPS; SEES = 1.06; RUN = 1.46   # HIT is a whole frame: the first one on the glass
def ease(a, b, t): t = min(1, max(0, (t - a) / (b - a))); return t * t * (3 - 2 * t)
def keys(ks, t, dur=.07):
    """ks: [(time, value or tuple)]. Holds each value, moves to the next one quickly."""
    v = ks[0][1]
    for a, w in ks[1:]:
        k = ease(a, a + dur, t); v = tuple(x + (y - x) * k for x, y in zip(v, w)) if hasattr(v, "__len__") else v + (w - v) * k
    return v
def bump(t, a, up, down): return ease(a, a + up, t) * (1 - ease(a + up, a + up + down, t))
def spring(t, f=5.2, d=7.0): return math.exp(-d * t) * math.cos(2 * math.pi * f * t) if t >= 0 else 0.0

# ---------------------------------------------------------------- build him once: every part before it is pressed, and its colors with and without the glass
REC = []; _press = press; _finish = finish; _last = [None]; COLORS = []
def press(P, at, soft=.014, wide=.10, reach=.12, c=None):
    y = P[:, 1] - at; near = P[y > -.02]; _last[0] = dict(P=P.copy(), at=at, soft=soft, wide=wide, reach=reach, c=near[:, [0, 2]].mean(0) if len(near) else np.zeros(2)); Q, t = _press(P, at, soft, wide, reach, c); return Q, (t if ON_GLASS else np.zeros(len(P)))
def finish(o, m, P, color, rest=None, touch=None):
    o = _finish(o, m, P, color, rest); r = _last[0]; _last[0] = None
    REC.append(dict(o=o, name=o.name.split(".")[0], col=np.clip(color, 0, 1), rest=np.array(rest), P=P.copy() if r is None else r["P"], pr=r)); return o
ON_GLASS = False; pose_glass(); FREE = [r["col"] for r in REC]
for o in [o for o in bpy.data.objects if o in HERO or o.name.startswith("breath")]: bpy.data.objects.remove(o)
HERO.clear(); REC.clear(); ON_GLASS = True; pose_glass()
M0 = stand((0, .095, 0), (0, .47, 1.17), 15, 5, 8); M0i = np.array(M0.inverted()); HANDS0 = (Vector((.62, 0, .13)), Vector((-.63, 0, .24)))
def app(M, P): M = np.array(M); return P @ M[:3, :3].T + M[:3, 3]
def arm_curve(a, h, sx, elbow, n=161):
    mid = (a + h) / 2 + Vector((sx * .13, elbow, -.05)); e = h - Vector((0, .07, 0)); t = np.linspace(0, 1, n)[:, None]; a, mid, e = map(np.array, (a, mid, e)); p = a * (1 - t) ** 2 + mid * 2 * t * (1 - t) + e * t * t; d = np.gradient(p, axis=0); return p, d / np.linalg.norm(d, axis=1)[:, None]
arms = 0; eyes = 0
for r, f in zip(REC, FREE):
    assert len(f) == len(r["col"]), "the two builds differ"; r["free"] = f; r["L"] = app(M0i, r["P"])
    if r["name"] == "arm":
        r["sx"] = sx = (1, -1)[arms]; r["i"] = arms; arms += 1; p, d = arm_curve(M0 @ Vector((sx * .43, .02, .93)), HANDS0[r["i"]], sx, -.03); k = np.concatenate([((q[:, None] - p[None]) ** 2).sum(2).argmin(1) for q in np.array_split(r["P"], 40)]); r["k"] = k; r["off"] = r["P"] - p[k]; r["d0"] = d
    if r["name"] == "eye": r["i"] = eyes; eyes += 1; r["c"] = r["L"].mean(0)
    if r["name"] == "foot": r["sx"] = 1 if r["L"][:, 0].mean() > 0 else -1
    r["o"].data.shade_smooth()
def turn_between(a, b):
    """The smallest turn that brings each direction a to b, as matrices."""
    v = np.cross(a, b); c = (a * b).sum(1); K = np.zeros((len(a), 3, 3)); K[:, 0, 1], K[:, 0, 2], K[:, 1, 0], K[:, 1, 2], K[:, 2, 0], K[:, 2, 1] = -v[:, 2], v[:, 1], v[:, 2], -v[:, 0], -v[:, 1], v[:, 0]; return np.eye(3) + K + (K @ K) / (1 + np.maximum(c, -.98))[:, None, None]

# ---- eyelids: a shell on each eye ball that rolls down
EYES = ((.185, 1.33, .172), (-.185, 1.355, .128)); LN, LM = 40, 18; LIDS = []
for i in range(2):
    o = obj("lid", [(0, 0, 0)] * ((LN + 1) * (LM + 1)), [(b * (LN + 1) + a, b * (LN + 1) + a + 1, (b + 1) * (LN + 1) + a + 1, (b + 1) * (LN + 1) + a) for b in range(LM) for a in range(LN)], SKIN)
    n = len(o.data.vertices); c = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.tile(np.array(lin("#8fd14f", .92)), (n, 1)).astype(np.float32).ravel()); o.data.attributes.new("rest", "FLOAT_VECTOR", "POINT"); o.data.shade_smooth(); HERO.append(o); LIDS.append(o)
def lid_points(i, shut):
    """0 open: all of it tucked away behind the brow. 1: closed."""
    r = EYES[i][2] * 1.07; ph = np.linspace(-math.pi / 2, math.pi / 2, LN + 1); a = np.radians(np.linspace(128, 128 - 14 - 172 * shut, LM + 1)); P = np.stack([np.tile(np.sin(ph), (LM + 1, 1)), np.cos(ph)[None] * np.cos(a)[:, None], np.cos(ph)[None] * np.sin(a)[:, None]], 2).reshape(-1, 3) * r
    return P + np.array(REC_EYE[i]["c"])
REC_EYE = [r for r in REC if r["name"] == "eye"]
def gaze_nodes(m): return [n for n in m.node_tree.nodes if n.type == "VECT_MATH" and n.operation == "DOT_PRODUCT"]
OFFS = (None, (.30, 0, .36), (-.20, 0, -.24)); PUPIL = (.42, .40)
def look(i, g, wide):
    m = REC_EYE[i]["o"].data.materials[0]; g = Vector(g).normalized()
    for n in gaze_nodes(m):
        j = GAZE_ID[(i, n.name)]; n.inputs[1].default_value = g if j == 0 else (g + Vector(OFFS[j]) * PUPIL[i] * wide / .5).normalized()
    next(n for n in m.node_tree.nodes if n.type == "MATH" and n.operation == "DIVIDE").inputs[1].default_value = 1.6 * wide
GAZE_ID = {(i, n.name): j for i in (0, 1) for j, n in enumerate(gaze_nodes(REC_EYE[i]["o"].data.materials[0]))}

# ---------------------------------------------------------------- the horde: eyes that open one after the other, and a lane for him
wake = []; lane = lambda y: 2.35 * min(1, max(0, -y / 9.5))
import bmesh
SPLIT = {}
def split(me):
    """Takes the shining eyes out of a horde mesh, one mesh per eye, around its own middle."""
    if me.name in SPLIT: return SPLIT[me.name]
    lit = next(i for i, m in enumerate(me.materials) if m.name.startswith("ng")); bm = bmesh.new(); bm.from_mesh(me); fs = [f for f in bm.faces if f.material_index == lit and f.calc_center_median().y > 0]; out = []
    for sg in (1, -1):
        ids = {f.index for f in fs if f.calc_center_median().x * sg > 0}
        if not ids: continue
        b2 = bmesh.new(); b2.from_mesh(me); b2.faces.ensure_lookup_table(); bmesh.ops.delete(b2, geom=[f for f in b2.faces if f.index not in ids], context="FACES"); vs = [v.co for v in b2.verts]; c = sum(vs, Vector()) / len(vs)
        for v in b2.verts: v.co -= c
        m2 = bpy.data.meshes.new("eyes"); b2.to_mesh(m2); b2.free()
        for m in me.materials: m2.materials.append(m)
        out.append((m2, c))
    bmesh.ops.delete(bm, geom=fs, context="FACES"); bm.to_mesh(me); bm.free(); SPLIT[me.name] = out; return out
er = random.Random(4); shown = [o for o in bpy.data.objects if o.name.startswith("horde")]
for o in shown:
    x, y, z = o.location
    if abs(x - lane(y)) < (1.15 if y > -9 else 1.6) and y > -12.5: o.hide_render = True; continue
    half = max(abs(c[0]) for c in o.bound_box) * o.scale.x
    for q in range(9):                                            # who would hide him from the camera steps aside
        hy = -9.5 * (1 - q / 9); hd, d = 1.25 - hy, 1.25 - y
        if y < hy - 1.0: continue
        mid = lane(hy) / hd * d; room = half + .80 / hd * d
        if abs(o.location.x - mid) < room: o.location.x = mid + math.copysign(room, x - mid)
    t0 = er.choice((.10, .24, .36, .46, .58, .70, .80, .92, 1.02)) + er.uniform(-.04, .04); t1 = er.uniform(.9, 2.2)
    for me, c in split(o.data): e = bpy.data.objects.new("eyes", me); sc.collection.objects.link(e); e.parent = o; e.location = c; wake.append((e, t0, t1))
def horde(t):
    for e, a, b in wake: v = ease(a, a + .10, t) * (1 - .97 * bump(t, b, .05, .08)) * (1 - .97 * bump(t, b + 2.7, .05, .08)); e.scale.z = max(.02, v); e.hide_render = v < .03

# ---- the horde stands on a slope (see crowd() in scare_night.py), he runs down it
SLOPE = lambda y: GROUND + .17 * max(0, -y - 4)
_n = 30; _v = [(x, -4 - 14 * k / _n, SLOPE(-4 - 14 * k / _n) - .004) for k in range(_n + 1) for x in (-40, 40)] + [(-40, -60, SLOPE(-18) - .8), (40, -60, SLOPE(-18) - .8)]
hill = obj("Plane.hill", _v, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(_n + 1)], next(o for o in bpy.data.objects if o.name == "Plane").data.materials[0]); hill.data.shade_smooth(); _c = hill.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); _c.data.foreach_set("color", [.03, .06, .05, 1] * len(_v))

# ---------------------------------------------------------------- light: dark first, his own little moonbeam, and the torch goes on at the hit
SCENE_L = [(o, o.data.energy) for o in bpy.data.objects if o.type == "LIGHT"]; coll = bpy.data.collections.new("him"); only = bpy.data.collections.new("him, not the ground"); sc.collection.children.link(coll); sc.collection.children.link(only)
for o in HERO + [o for o in bpy.data.objects if o.name.startswith("Plane")]: coll.objects.link(o)
for o in HERO: only.objects.link(o)
moon = area((0, 0, 2), (0, 0, 0), .5, 60, (.93, 1, .80)); moon.data.type = "SPOT"; moon.data.spot_size = R(30); moon.data.spot_blend = .9; moon.data.shadow_soft_size = .12; back = area((0, 0, 2), (0, 0, 0), .6, 60, (.45, .55, 1))
moon.light_linking.receiver_collection = coll; back.light_linking.receiver_collection = only; moon.light_linking.blocker_collection = only; back.light_linking.blocker_collection = only   # the others do not stand in his light
BREATH = [(o, next(n for n in o.data.materials[0].node_tree.nodes if n.type == "MAP_RANGE"), next(n for n in o.data.materials[0].node_tree.nodes if n.type == "MAP_RANGE").inputs["To Max"].default_value) for o in bpy.data.objects if o.name.startswith("breath")]
crack(*SHOTS["main"][8]); CR = [o for o in bpy.data.objects if o.name.startswith("crack")]; CC = SHOTS["main"][8][0]
_, _, _, EYE, AT, LENS, SX, SY, _ = SHOTS["main"]; co.location = EYE; co.rotation_euler = (Vector(AT) - Vector(EYE)).to_track_quat("-Z", "Y").to_euler(); ROT0 = co.rotation_euler.copy(); cam.lens = LENS; cam.sensor_fit = "HORIZONTAL"

# ---------------------------------------------------------------- the acting
OWN = Vector((0, .47, 1.17)); X0, Y0 = 2.25, -9.5
def run_u(t): return min(1, max(0, (t - RUN) / (HIT - RUN)))
def step_phase(t):
    """How many steps he has run: 5 a second at first, 8 at the end. Faster ones only look like shivering."""
    s = max(0, min(t, HIT) - RUN); return 5 * s + (8 - 5) * s * s / (2 * (HIT - RUN))
FAR, NEAR = 10.75, 1.25                                           # metres from the camera, at the start and on the glass
def run_go(u):
    """How much of the way is behind him. He grows on the screen by the same factor in the same time, a little more towards the end:
    even steps over the ground would keep him small for ages and then fill the picture within three frames."""
    return 1 - (FAR * (NEAR / FAR) ** (u ** 1.45) - NEAR) / (FAR - NEAR)
SLIPS = ((3.85, .040, .20), (4.60, .055, .28), (5.45, .070, .36))   # when he slides down the glass, how far, how long (ending.py squeaks at the same times)
def slide(t): return sum(d * ease(a, a + l, t) for a, d, l in SLIPS)
def body(t):
    """Where he is: matrix, how far he is pushed into the glass, stretch along his height."""
    u = run_u(t); go = run_go(u); ph = step_phase(t); r = ease(RUN - .02, RUN + .15, t)
    hop = abs(math.sin(math.pi * ph)) * .075 * r; crouch = bump(t, RUN - .13, .10, .10); jumpy = bump(t, SEES, .05, .12)
    yaw = keys([(0, 0), (.42, 38), (.74, -40), (SEES - .06, 0)], t, .13) + 12 * (1 - go); tilt = keys([(0, 0), (.42, -4), (.74, 5), (SEES, 0), (SEES + .16, 17), (RUN - .16, 0)], t, .10) + 1.6 * r * math.sin(math.pi * ph)
    lean = -6 * crouch + 17 * r; feet = Vector((X0 * (1 - go), Y0 * (1 - go) + .0, SLOPE(Y0 * (1 - go)) + hop + .10 * jumpy)); Q = Matrix.Rotation(R(tilt), 4, "Y") @ Matrix.Rotation(R(-yaw), 4, "Z") @ Matrix.Rotation(R(-lean), 4, "X")
    leap = ease(HIT - .24, HIT - .01, t); own = OWN; at = feet + (Q.to_3x3() @ own); at.y = feet.y + .30 * (1 - go); push = 0.0
    k = t - HIT
    if k >= 0: push = .15 * spring(k + .012, 4.6, 8.5) + .012 * math.sin(1.7 * k) * ease(.8, 1.4, k)
    end = Vector((0, .095, 0)); at = at.lerp(Vector((0, min(0, feet.y) + .095, .02)), leap)
    if k >= 0: at = end + Vector((0, push, -slide(t)))
    mix = leap if k < 0 else 1.0; tl = tilt * (1 - mix) + 8 * mix; yw = -yaw * (1 - mix) + 5 * mix; ln = lean * (1 - mix) + 15 * mix
    if k >= 0: tl += -5 * spring(k, 3.2, 6) + 5 + 0 - 5 + 1.6 * slide(t) / .165 * 2.2; yw += 0
    sq = 1 - .20 * crouch + .07 * jumpy + .025 * r * math.sin(2 * math.pi * ph) + .10 * leap * (k < 0)
    if k >= 0: sq = 1 - .17 * spring(k, 4.6, 8.5)
    return stand(at, own, ln, yw, tl), sq, k
def frame(t):
    M, sq, k = body(t); on = k >= 0; push = .15 * spring(k + .012, 4.6, 8.5) if on else 0; deep = min(1, max(0, push / .15)); ph = step_phase(t); r = ease(RUN - .02, RUN + .12, t) * (0 if on else 1); u = run_u(t)
    gasp = ease(SEES, SEES + .06, t); open_ = keys([(0, .10), (SEES, .42), (SEES + .22, .16), (RUN - .02, 1.12)], t, .09)
    if on: open_ = 1 + .25 * spring(k, 4.6, 8)
    out = ease(RUN, RUN + .16, t); flap = math.sin(2 * math.pi * ph * .5 + .6) * 20 * r; wide = 1 + .55 * (0 if on else 0)
    def own(L):
        """Everything that happens in his own space: mouth, stretch."""
        L = L.copy(); w = np.exp(-(((L[:, 0]) / .36) ** 2 + ((L[:, 2] - 1.02) / .25) ** 2) ** 2) * (L[:, 1] > 0); L[:, 2] += w * (1.085 - L[:, 2]) * (1 - open_)
        s = 1 / math.sqrt(sq); L[:, 0] *= s; L[:, 1] *= s; L[:, 2] *= sq; return L
    dz = np.array((0, 0, -slide(t))); pop = .066 * (ease(0, .08, -push) if on else 1)   # off the glass his eyes bulge out of their sockets
    def flat(P, pr, extra=0.0):
        if pr is None: return P
        at = pr["at"] + (.016 * deep if pr["at"] == -.030 else 0); y = P[:, 1] - at; soft = pr["soft"] * (1 + 2.2 * deep)
        if on: g = 1 + (pr["wide"] + .35 * max(0, spring(k, 4.6, 8.5))) * np.exp(-(np.minimum(y, 0) / pr["reach"]) ** 2); c = pr["c"] + dz[[0, 2]]; P = P.copy(); P[:, 0] = c[0] + (P[:, 0] - c[0]) * g; P[:, 2] = c[1] + (P[:, 2] - c[1]) * g
        else: P = P.copy()
        P[:, 1] = at - soft * np.log1p(np.exp(-np.clip(y / soft, -60, 60))); far = y < -soft * 50; P[far, 1] = at + y[far]; return P
    for q in REC:
        n = q["name"]; L = q["L"]
        if n == "arm":
            sx, i = q["sx"], q["i"]; a = M @ Vector((sx * .43, .02, .93 * sq)); calm = Vector((sx * .66, .12, .50)); up = Vector((sx * (.62 + .05 * math.sin(2 * math.pi * ph * .5 + i * 2)), .34, 1.50 + .10 * math.sin(2 * math.pi * ph * .5 + i * math.pi))); gs = Vector((sx * .58, .40, 1.12))
            h = calm.lerp(gs, gasp * .55 * (1 - ease(SEES + .15, SEES + .3, t))); h = M @ h.lerp(up, ease(RUN - .06, RUN + .10, t)); g = HANDS0[i] + Vector((0, 0, -slide(t) * (1.7 if i else .15)))
            h = h.lerp(Vector((g.x, h.y, g.z)), ease(HIT - .16, HIT, t)); h = h.lerp(g, ease(HIT - .05, HIT, t)) if not on else g + Vector((0, .05 * max(0, spring(k, 5, 9)), 0))
            p, d = arm_curve(a, h, sx, -.03 if on else -.03); T = turn_between(q["d0"], d); kk = q["k"]; P = p[kk] + np.einsum("nij,nj->ni", T[kk], q["off"]); pr = dict(q["pr"]); pr["c"] = pr["c"] + np.array((0, g.z - HANDS0[i].z)) - dz[[0, 2]]; P = flat(P, pr)
        else:
            if n == "foot":
                s = math.sin(math.pi * ph + (0 if q["sx"] > 0 else math.pi)); c = math.cos(math.pi * ph + (0 if q["sx"] > 0 else math.pi)); A = app(Matrix.Rotation(R(-20), 4, "X"), L - L.mean(0)) + L.mean(0) + np.array((0, .06, .0)); A[:, 1] += .30 * s * r; A[:, 2] += .20 * max(0, c) * r; mx = ease(HIT - .2, HIT, t); L = A * (1 - mx) + L * mx
                if on: L = L + np.array((0, .10 * math.sin(9 * k + q["sx"]) * math.exp(-1.2 * k), .05 * math.sin(11 * k + 2 * q["sx"]) * math.exp(-.9 * k)))
            if n == "tongue":
                L = L.copy(); w = np.clip((.93 - L[:, 2]) / .22, 0, 1); L[:, 1] -= .30 * (1 - out); L[:, 2] += .10 * (1 - out)
                a = np.radians(flap) * w; x, z = L[:, 0] - .04, L[:, 2] - .92; L[:, 0] = .04 + x * np.cos(a) - z * np.sin(a); L[:, 2] = .92 + x * np.sin(a) + z * np.cos(a); L[:, 1] += .10 * w * r
                if on: s_ = slide(t); lag = s_ - .55 * s_; L[:, 2] += w * lag * .9 + .035 * w * spring(k, 3.4, 5); L[:, 0] += .02 * w * math.sin(2.3 * k) * ease(.5, 1, k)
            if n == "eye": L = L + np.array((0, pop, 0))
            P = app(M, own(L)); P = flat(P, q["pr"])
        me = q["o"].data; me.vertices.foreach_set("co", P.astype(np.float32).ravel()); me.update()
        if q.get("state") != on: q["state"] = on; me.color_attributes["Color"].data.foreach_set("color", np.hstack([q["col"] if on else q["free"], np.ones((len(P), 1))]).astype(np.float32).ravel())
    # eyes: where they look, how far the lids are down
    G0, G1 = (-.12, 1, -.03), (.07, 1, -.10); T_ = HIT
    both = keys([(0, (0, 1, 0, 0, 1, 0)), (.38, (.12, 1, .05, .12, 1, .05)), (.68, (-.14, 1, .10, -.14, 1, .10)), (SEES - .06, (-.03, 1, .05, .03, 1, .05)), (T_ - .02, G0 + G1), (T_ + .85, (.42, 1, -.38, .07, 1, -.10)), (T_ + 1.25, (.42, 1, -.38, .50, 1, -.42)), (T_ + 1.95, (-.12, 1, .34, .45, 1, -.30)), (T_ + 2.55, (.45, 1, .10, -.48, 1, .12)), (T_ + 3.15, (-.10, 1, .0, .06, 1, -.02))], t, .07)
    dizzy = .35 * bump(k, .05, .05, .6) if on else 0
    small = keys([(0, 1), (SEES, .62), (RUN, .80), (T_ - .01, .55), (T_ + .16, 1)], t, .06)
    for i in (0, 1):
        g = both[:3] if i == 0 else both[3:]; w = 16 * k + i * 2.4; look(i, (g[0] + dizzy * math.cos(w), 1, g[2] + dizzy * math.sin(w)), small)
        s = max(bump(t, .60, .05, .07), bump(t, SEES + .27, .05, .08), .35 * bump(t, RUN - .15, .1, .1), bump(t, T_ + 1.62 + .05 * i, .07, .10), bump(t, T_ + 2.95, .06, .09) if i == 0 else bump(t, T_ + 3.32, .06, .09)); s = max(s, .16 * ease(T_ + .3, T_ + .6, t) * (1 if i else 0))
        L = own(lid_points(i, s) + np.array((0, pop, 0))); P = app(M, L); pr = dict(REC_EYE[i]["pr"]); pr["at"] = -.007; P = flat(P, pr); LIDS[i].data.vertices.foreach_set("co", P.astype(np.float32).ravel()); LIDS[i].data.update(); LIDS[i].hide_render = s < .02
    # light, glass, camera
    horde(t); dawn = ease(0, .7, t); flash = 1.0 + .45 * math.exp(-k * 16) if on else 0
    for o, e in SCENE_L: o.data.energy = e * (flash if on else .10 + .16 * dawn + .25 * u ** 5)
    sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .10 + .45 * dawn + (.45 if on else .25 * u)
    p = M @ OWN; near = 1 - .75 * u ** 3
    for l, off, e in ((moon, Vector((.7, 1.9, 2.5)), 560), (back, Vector((-1.0, -1.5, 1.6)), 120)): l.location = p + off; l.rotation_euler = (p - Vector((0, .25, .45)) * (l is moon) - l.location).to_track_quat("-Z", "Y").to_euler(); l.data.energy = 0 if on else e * ease(.18, .60, t) * near; l.hide_render = on
    for i, (o, n, v) in enumerate(BREATH): o.hide_render = not on; n.inputs["To Max"].default_value = v * (ease(.0, .5, k) if i > 1 else ease(0, .10, k)) * (1 + (.55 * math.sin(4.2 * k) if i > 1 else 0))
    g = min(1, .25 + .75 * ease(-.017, .085, k)) if on else 0
    for o in CR: o.hide_render = not on; o.scale = (max(g, .01), 1, max(g, .01)); o.location = (CC[0] * (1 - g), 0, CC[1] * (1 - g))
    q = math.exp(-k * 9) if on else 0; thump = .0015 * abs(math.sin(math.pi * ph)) * u ** 3 * (0 if on else 1); f = round(k * FPS); a = (1, -.8, .7, -1, .5, -.6, .4, -.3)[f % 8] if on else 0; b = (-.6, 1, -.9, .5, .8, -.5, -.3, .4)[f % 8] if on else 0
    cam.shift_x = -SX + .024 * q * a; cam.shift_y = -SY + .020 * q * b + thump; co.rotation_euler = ROT0; co.rotation_euler.rotate_axis("Z", R(2.2 * q * b)); cam.dof.focus_distance = max(1.35, EYE[1] - p.y + .05) if not on else EYE[1] + .1; cam.dof.aperture_fstop = .55 + .95 * ease(0, 1, u) if not on else 1.5

want = []
for s in FRAMES.split(","):
    a, _, st = s.partition(":"); a, _, b = a.partition("-"); want += list(range(int(a), int(b or a) + 1, int(st or 1)))
sc.render.resolution_x, sc.render.resolution_y = int(1920 * FSCALE), int(1080 * FSCALE); sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGB"; sc.render.image_settings.compression = 15
SUB = int(os.environ.get("SUB", "6"))
for f in want:
    n = SUB if RUN * FPS <= f < HIT * FPS else 1; t0 = time.time()     # the rush is blurred: several moments per frame, ending.py lays them over each other
    for j in range(n):
        path = f"{FOUT}/f{f:04d}_{j}.png"
        if os.path.exists(path) and os.environ.get("KEEP"): continue
        frame((f + ((j + .5) / n - .5) * .65) / FPS if n > 1 else f / FPS); sc.cycles.samples = max(16, SAMPLES // (2 if n > 1 else 1)); sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    print("FRAME", f, "%.1f s" % (time.time() - t0), flush=True)
