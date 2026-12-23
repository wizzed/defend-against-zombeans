"""The horde from further off: <id>_low (about 100 triangles, from 25-35 m) and <id>_far (a dozen, a flat doll that zombie_far.gdshader turns
to the camera). <id>_ball and <id>_ball_far: the lowest quality, a ball and two hands. Same silhouettes, colours and part ids as char_zombies.py; change both together. blender -b --factory-startup -P tools/blender/char_zombies_low.py [-- shambler ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from char_kit import *
from char_zombies import tally

def fat(pr, seg): k = math.sqrt(math.pi / (seg / 2 * math.sin(2 * math.pi / seg))); return [(r * k, z) for r, z in pr]  # Fewer corners cover less: as wide as the round one.
def gem(m, r, M, seg=4, **k): return m.lathe([(0, -1.15), (r * 1.12, .05), (0, 1.15)], M, seg=seg, **k)
def quad(m, f, x, z, w, h, color, lift=.02, **k):
    c = [f.at(x + a, z + b, f.out + lift) for a, b in ((-w, -h), (w, -h), (w, h), (-w, h))]
    def make(): m.bm.faces.new([m.bm.verts.new(p) for p in c][::-1])
    fs = m._add(make, Matrix(), **m._kw({"color": color, "part": f.part, **k}, True))
    for g in fs:
        g.normal_update()
        if g.normal.y < 0: bmesh.ops.reverse_faces(m.bm, faces=[g])
def limbs(m, d, arm, foot, arm_c, foot_c, tilt=12, fx=None, hand_c=None, inn=0.0, rings=3):
    sx0, sz = d["radius"] * .95, d["height"] * .55; fx = d["radius"] * .42 if fx is None else fx
    for part, s in ((1, -1), (2, 1)):
        M = T(s * (sx0 - inn + math.sin(math.radians(tilt)) * arm[2] * .5), 0, sz - arm[2] * .86, ry=-s * tilt, s=(arm[0] * 1.12, arm[1] * 1.12, arm[2]))
        fs = m.lathe([(0, -1), (1, -.45), (.95, .5), (0, 1)] if rings > 2 else [(0, -1.1), (1.12, -.1), (0, 1.1)], M, seg=4 if rings > 2 else 4, part=part); lo = sz - arm[2] * 1.8
        m.tint(fs, lambda p: mix(hand_c or arm_c, arm_c, step01(lo + arm[2] * .5, lo + arm[2] * 1.1, p.z)))
    for part, s in ((3, -1), (4, 1)): m.lathe([(1.1, -.8), (.8, .55), (0, 1)], T(s * fx, foot[1] * .28, foot[2] * .92, rz=-s * 8 + 45, s=foot), seg=4, color=foot_c, part=part, shade=.35)

def shambler():
    m = CMesh("shambler_low"); d = zinfo("shambler"); pr = bean(1.54, .5, .13, rings=(0, .06, .34, .46, .74, .93, 1)); full = bean(1.54, .5, .13)
    fs = m.lathe(fat(pr, 6), seg=6); m.tint(fs, lambda p: mix(dim("lime_dark", .35), dim("lime_dark", .75), step01(.12, .7, p.z)) if p.z < .72 else mix(dim("lime", .72), "lime", step01(.6, 1.1, p.z)))
    f = Ink(m, full, out=.05); limbs(m, d, (.13, .15, .27), (.17, .25, .11), "lime", dim("lime_dark", .9), rings=2)
    f.part = 5; quad(m, f, -.17, 1.29, .085, .1, "yellow", emit=.9); quad(m, f, .19, 1.31, .068, .08, "yellow", emit=.9); quad(m, f, .02, 1.06, .12, .07, "ink")
    f.part = 6; quad(m, f, .02, 1.27, .24, .02, "ink"); return m

def runner():
    m = CMesh("runner_low"); d = zinfo("runner"); full = bean(1.42, .43, .17, belly=.86); pr = bean(1.42, .43, .17, belly=.86, rings=(0, .07, .4, .78, .95, 1))
    fs = m.lathe(fat(pr, 6), seg=6); m.tint(fs, lambda p: mix(dim("wood_dark", .45), dim("wood_dark", .9), step01(.15, .6, p.z)) if p.z < .5 else mix("amber", mix("amber", "yellow", .55), step01(.6, 1.2, p.z)))
    zb = 1.36; r = prof_r(full, zb) * 1.08; m.lathe([(r + .02, zb - .05), (r + .0, zb + .05)], seg=6, color="red")
    for s, l, up in ((-1, .95, .14), (1, .72, .04)):
        def make():
            q = [(s * .03, -.27, zb - .06), (s * .2, -.27 - l, zb + up - .06), (s * .2, -.27 - l, zb + up + .1), (s * .03, -.27, zb + .08)]
            m.bm.faces.new([m.bm.verts.new(p) for p in q]); m.bm.faces.new([m.bm.verts.new(p) for p in q[::-1]])
        m._add(make, Matrix(), **m._kw({"color": "red"}, False))
    f = Ink(m, full, out=.045); limbs(m, d, (.105, .12, .31), (.13, .3, .09), mix("amber", "yellow", .4), dim("amber_dark", .8), tilt=6, hand_c="amber_dark", fx=.19, inn=.05, rings=2)
    f.part = 5; quad(m, f, -.15, 1.17, .1, .11, "white", emit=.35); quad(m, f, .165, 1.19, .08, .09, "white", emit=.35); quad(m, f, 0, .93, .19, .06, mix("ink", "white", .25))
    f.part = 6; quad(m, f, 0, 1.17, .2, .02, "ink"); quad(m, f, 0, .95, .08, .05, "ink"); f.part = 0
    m.bend([(.3, 0), (.75, 34), (1.05, 24), (1.3, 8)])
    for s in (-1, 1):
        m.lathe([(.36, 0), (.26, .2), (0, .2)], T(s * .19, .1, 0, rz=45, s=.8), seg=4, color="red", part=8, smooth=False)
        m.lathe([(.17, .2), (.17, .46)], T(s * .19, -.05, 0), seg=3, color="metal_light", part=8, smooth=False)
    return m

def bloater():
    m = CMesh("bloater_low"); d = zinfo("bloater"); full = [(0, .16), (.42, .19), (.76, .36), (.95, .66), (.99, .92), (.88, 1.2), (.66, 1.42), (.53, 1.58), (.52, 1.74), (.47, 1.94), (.33, 2.1), (.15, 2.18), (0, 2.2)]
    fs = m.lathe(fat([(0, .16), (.76, .34), (1.0, .85), (.60, 1.5), (.46, 1.98), (0, 2.24)], 7), seg=7)
    m.tint(fs, lambda p: mix(mix(mix("purple_dark", "purple", step01(.2, 1.2, p.z)), mix("purple", "white", .10), step01(1.4, 2.1, p.z)), mix("pink", "purple", .35), (1 - step01(.25, .85, math.hypot(p.x, (p.z - .8) * .95))) if p.y > 0 else 0))
    for x, y, z, r in ((-.78, .34, .9, .27), (.62, .62, .62, .22), (.8, -.1, 1.02, .25), (.2, -.82, 1.1, .3), (-.42, -.76, .8, .25)):
        n = Vector((x, y, (z - .9) * .5)).normalized(); m.lathe([(r, 0), (0, r * 1.05)], T(x, y, z) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4(), seg=4, part=7, emit=.5, color="#86e01a")
    limbs(m, d, (.17, .19, .30), (.2, .26, .13), "purple", "purple_dark", tilt=26, fx=.34, rings=2); f = Ink(m, full, out=.05)
    f.part = 5; quad(m, f, -.2, 1.83, .12, .1, "yellow", emit=.6); quad(m, f, .21, 1.83, .1, .09, "yellow", emit=.6); quad(m, f, 0, 1.6, .2, .035, "ink")
    f.part = 6; quad(m, f, 0, 1.83, .3, .025, "ink"); f.part = 0
    M = T(0, .40, 1.55, rx=-74) @ Matrix.Scale(.86, 4)
    m.lathe([(.16, 0), (.52, .7), (0, .62)], M, seg=5, color="brass", part=8, smooth=False); m.lathe([(.36, .72), (0, .73)], M, seg=5, color="#86e01a", part=8, emit=.45)
    B = T(0, -.92, .95, rx=8); m.lathe([(.42, 0), (.5, .55), (.4, 1.1), (0, 1.1)], B, seg=5, color="red", part=9, smooth=False)
    m.lathe([(.3, 1.08), (.24, 1.7), (0, 1.7)], B, seg=4, color="orange", part=9, smooth=False); m.lathe([(0, 0), (.2, .2), (0, .4)], T(.3, -1.08, 2.85), seg=3, color="yellow", part=9, emit=1.0)
    return m

def heavy():
    m = CMesh("heavy_low"); d = zinfo("heavy")
    fs = m.lathe(fat([(0, .16), (.76, .34), (.86, .74), (.86, .92), (.76, 1.5)], 6), seg=6); m.tint(fs, lambda p: mix("#596068", "#a4502a", .45) if .7 < p.z < .95 else mix("#20242b", "#596068", step01(.4, 1.3, p.z)))
    B = T(0, .02, 1.5, rx=4, ry=-4); bp = [(.80, 0), (.84, .03), (.84, .12), (.76, .15), (.66, .86), (.60, .92), (.0, .95)]
    m.tint(m.lathe(fat([(.84, .0), (.80, .14), (.66, .86), (0, .95)], 7), B, seg=7), lambda p: mix("#a4502a", "#a3a39f", step01(1.5, 1.95, p.z)))
    f = Ink(m, bp, m=B, out=.05)
    for a in (-1, 1): f.fan(a * .25, .46, [(-.25, -.13), (.25, -.13), (.25, .13), (-.25, .13)], "black", dome=.03)
    f.part = 5
    for a in (-1, 1): f.blob(a * .23, .44, .11, .08, "yellow", lift=.05, emit=1.0, seg=3)
    f.part = 6
    for a in (-1, 1): f.blob(a * .22, .45, .1, .03, "yellow", lift=.05, emit=.6, seg=3)
    f.part = 0; limbs(m, d, (.21, .24, .42), (.27, .38, .17), "#596068", "#3a3d43", tilt=10, hand_c="#3a3d43", rings=2)
    for s in (-1, 1): m.lathe([(.5, 0), (0, .5)], T(s * .93, 0, 1.36, ry=s * 24), seg=4, color="#a4502a", smooth=False)
    S = T(-1.0, .22, .66, rx=-125); m.lathe([(.62, .03), (0, .24)], S, seg=7, color="#b9b6ae", part=1, smooth=False); m.lathe([(0, .0), (.62, .02)], S, seg=7, color="metal_dark", part=1)
    m.lathe([(.07, .8), (.07, 4.5), (0, 4.75)], T(0, -.9, 0), seg=3, color="wood", part=8)
    q = [(-.75, 4.22), (-.7, 2.75), (0, 2.65), (.7, 2.75), (.75, 4.22)]; e = [(-.36, 3.2), (.36, 3.2), (.4, 3.75), (0, 4.02), (-.4, 3.75)]
    for y, pts, c, em in ((-.98, q, "red", 0), (-1.03, e, "gold", .42)):
        for side in (0, 1):
            def make(): m.bm.faces.new([m.bm.verts.new((x, y if side == 0 else -1.9 - y + .02, z)) for x, z in (pts if side == 0 else pts[::-1])])
            m._add(make, Matrix(), **m._kw({"color": c, "part": 8, "emit": em}, False))
    return m

def apex():
    m = CMesh("apex_low"); d = zinfo("apex"); full = [(0, .3), (.45, .32), (.78, .5), (.95, .85), (1.12, 1.35), (1.24, 1.85), (1.17, 2.2), (.93, 2.48), (.78, 2.72), (.72, 2.98), (.54, 3.2), (.28, 3.32), (0, 3.35)]
    fs = m.lathe(fat([(0, .3), (.76, .48), (1.12, 1.35), (1.24, 1.92), (.9, 2.5), (.70, 3.0), (0, 3.38)], 7), seg=7); m.tint(fs, lambda p: mix(dim("crimson_dark", .28), mix("crimson_dark", "crimson", .85), step01(.8, 2.6, p.z)))
    f = Ink(m, full, out=.07)
    for x, z, h in ((-.13, 1.4, .5), (.38, 1.62, .4), (-.58, 1.62, .27)): f.part = 7; quad(m, f, x, z, .055, h, "orange", emit=1.0)
    f.part = 0; limbs(m, d, (.34, .38, .74), (.4, .56, .24), mix("crimson_dark", "crimson", .7), dim("crimson_dark", .45), tilt=8, hand_c=dim("crimson_dark", .35), fx=.5, rings=2)
    for part, s in ((1, -1), (2, 1)): m.lathe([(.26, 0), (0, .3)], T(s * 1.31, .22, .84, rx=-160), seg=3, color="cloth", part=part, smooth=False)
    for s in (-1, 1):
        m.tube([(s * .5, .05, 2.92), (s * 1.28, .10, 3.2), (s * 1.18, .48, 4.05)], .23, r_end=.04, sides=3, color="cloth")
        m.lathe([(.12, 0), (0, .46)], T(s * .36, .86, 2.5, rx=-6, ry=s * 10), seg=3, color="white", smooth=False)
    for y, z, h in ((-1.0, 2.3, .5), (-1.1, 1.6, .6)): m.lathe([(.24, 0), (0, h)], T(0, y, z, rx=62), seg=3, color="black", smooth=False)
    m.lathe([(0, -1), (1.1, 0), (0, 1)], T(0, .66, 2.42, rx=6, s=(.62, .34, .24)), seg=5, color=mix("crimson_dark", "crimson", .6))
    f.part = 5
    for s in (-1, 1): quad(m, f, s * .3, 2.86, .17, .1, "yellow", emit=1.0)
    f.part = 6; quad(m, f, 0, 2.86, .42, .03, "ink"); f.part = 0; m.bend([(.8, 0), (1.9, 15), (2.6, 4)]); return m

# ---------------------------------------------------------------- the flat doll: x sideways, z height, y the order of layers
def doll(name, levels, arm, arm_c, extra=()):
    """levels: [(half width, z, colour)] bottom to top. arm: (shoulder x, z, half thickness, length)."""
    m = CMesh(name + "_far")
    def strip(pts, part=0, y=0.0, emit=0.0):
        def make():
            v = [(m.bm.verts.new((-w, y, z)), m.bm.verts.new((w, y, z))) if w > .001 else (m.bm.verts.new((0, y, z)),) for w, z, _ in pts]
            for a, b in zip(v, v[1:]): m.bm.faces.new([a[0], *a[1:], *b[::-1]][::-1])
        fs = m._add(make, Matrix(), **m._kw({"part": part, "emit": emit}, True)); cs = [(z, lin(c) if isinstance(c, str) else c) for _, z, c in pts]
        m.tint(fs, lambda p: min(cs, key=lambda q: abs(q[0] - p.z))[1])
    strip(levels); x, z, w, l = arm
    for part, s in ((1, -1), (2, 1)):
        def make(): m.bm.faces.new([m.bm.verts.new((s * a, .02, b)) for a, b in ((x - w, z), (x + w * .6, z + w), (x + w * 1.6, z - l * .7), (x, z - l))][::s])
        m._add(make, Matrix(), **m._kw({"color": arm_c, "part": part}, True))
    for pts, part, y, e in extra: strip(pts, part, y, e)
    return m
L = lambda c, k=1.0: dim(c, k)
FAR = dict(
    shambler=lambda: doll("shambler", [(.24, 0, L("lime_dark", .6)), (.50, .42, L("lime_dark", .6)), (.49, .74, L("lime", .85)), (.40, 1.25, "lime"), (.17, 1.66, "lime")], (.52, .98, .12, .5), "lime"),
    runner=lambda: doll("runner", [(.2, 0, L("wood_dark", .7)), (.38, .5, L("wood_dark", .8)), (.37, .76, "amber"), (.31, 1.2, mix("amber", "yellow", .4)), (.24, 1.42, L("red", .9)), (.13, 1.57, mix("amber", "yellow", .5))], (.47, .88, .1, .55), mix("amber", "yellow", .2), [([(.36, 0, "red"), (.3, .3, "red")], 8, .03, 0)]),
    bloater=lambda: doll("bloater", [(.42, 0, "purple_dark"), (.98, .7, mix("purple", "pink", .3)), (.92, 1.1, "purple"), (.52, 1.58, "purple"), (.46, 1.95, mix("purple", "white", .1)), (.24, 2.18, "purple")], (.95, 1.2, .16, .55), "purple",
        [([(.2, .75, "#86e01a"), (.0, 1.05, "#86e01a")], 7, .03, .5), ([(.3, 1.4, "brass"), (.42, 1.75, "brass")], 8, .04, .2), ([(.42, 1.7, "red"), (.3, 2.7, "orange"), (0, 3.1, "yellow")], 9, -.04, .2)]),
    heavy=lambda: doll("heavy", [(.5, 0, "#2a2e35"), (.86, .7, "#6a4a3a"), (.88, 1.35, "#665850"), (.82, 1.62, "#a06a50"), (.68, 2.36, "#a3a39f"), (.6, 2.44, "#a3a39f")], (1.0, 1.5, .24, .95), "#6a5a52",
        [([(.5, 1.84, "black"), (.5, 2.08, "black")], 0, .03, .08), ([(.05, 2.3, "wood"), (.05, 2.7, "wood")], 8, -.03, 0), ([(.7, 2.7, "red"), (.4, 3.1, "gold"), (.4, 3.8, "gold"), (.75, 4.3, "red")], 8, -.03, .2)]),
    apex=lambda: doll("apex", [(.6, 0, L("crimson_dark", .35)), (1.0, .95, L("crimson_dark", .4)), (1.25, 1.9, mix("crimson_dark", "crimson", .5)), (.85, 2.6, mix("crimson_dark", "crimson", .85)), (.68, 3.05, mix("crimson_dark", "crimson", .85)), (.3, 3.32, "crimson")], (1.3, 2.1, .32, 1.5), mix("crimson_dark", "crimson", .5),
        [([(.13, .9, "orange"), (.05, 1.9, "orange")], 7, .03, .9)]))
def horns(m):
    for s in (-1, 1):
        for q in (((.55, 2.8), (1.36, 3.2), (.6, 3.12)), ((1.36, 3.2), (1.2, 4.0), (1.0, 3.18))):
            def make(): m.bm.faces.new([m.bm.verts.new((s * a, -.02, b)) for a, b in q][::-s])
            m._add(make, Matrix(), **m._kw({"color": "cloth"}, True))

# ---------------------------------------------------------------- lowest quality: a ball and two hands
# half width, top, width of the ball's shoulder and foot against its middle, colours below and above, hand size
BALL = dict(shambler=(.56, 1.62, .78, .74, dim("lime", .7), "lime", .19), runner=(.44, 1.62, .70, .72, dim("amber", .75), mix("amber", "yellow", .35), .16),
    bloater=(1.0, 2.05, .66, .84, mix("purple_dark", "purple", .6), "purple", .24), heavy=(.92, 2.4, .92, .80, "#3a3f46", "#9a9fa8", .33), apex=(1.22, 3.35, .82, .70, "crimson_dark", "crimson", .45))
def ball(k):
    m = CMesh(k + "_ball"); d = zinfo(k); w, top, sh, ft, c0, c1, hand = BALL[k]; f = Ink(m, [(w * .5, 0), (w, top * .4), (w * (sh + .06), top * .75), (0, top)])
    m.tint(m.lathe(fat([(w * ft * .8, 0), (w, top * .36), (w * (sh + .06), top * .72), (w * sh * .56, top * .93), (0, top)], 7), seg=7), lambda p: mix(c0, c1, step01(0, top * .6, p.z)))
    for part, s in ((1, -1), (2, 1)): m.lathe([(0, -1), (1, 0), (0, 1)], T(s * (w + hand * .5), 0, d["height"] * .55 - hand * 2.0, s=hand * 1.15), seg=5, color=c1, part=part)
    f.part = 5
    for a in (-1, 1): quad(m, f, a * w * .36, top * .70, w * .14, top * .05, "white" if k == "runner" else "yellow", lift=.05 + w * .06, emit=.9)
    f.part = 6; quad(m, f, 0, top * .70, w * .5, top * .012, "ink", lift=.06 + w * .06)
    lump = lambda r, x, y, z, c, part, e=0.0, h=1.0: m.lathe([(0, -h), (1, 0), (0, h)], T(x, y, z, s=r), seg=4, color=c, part=part, emit=e, smooth=False)
    if k == "runner": lump(.62, 0, 0, .12, "red", 8, h=.4)
    if k == "bloater": lump(.36, 0, .85, 1.45, "#86e01a", 8, .45); lump(.6, 0, -.95, 1.7, "red", 9); lump(.2, 0, -.95, 2.75, "yellow", 9, 1.0)
    if k == "heavy":
        m.lathe([(.07, 1.5), (.07, 3.2), (0, 3.2)], T(0, -.6, 0), seg=3, color="wood", part=8); lump(.75, 0, -.6, 3.7, "red", 8); lump(.4, 0, -.6, 4.55, "gold", 8, .6)
    if k == "apex":
        for a in (-1, 1): m.lathe([(.28, 0), (0, 1.15)], T(a * .72, 0, 2.8, ry=a * 32), seg=3, color="cloth", smooth=False)
    return m
def ball_far(k):
    w, top, sh, ft, c0, c1, hand = BALL[k]; ex = {"runner": [([(.42, 0, "red"), (.36, .3, "red")], 8, .03, 0)], "bloater": [([(.34, 1.3, "#86e01a"), (.0, 1.75, "#86e01a")], 8, .03, .45), ([(.5, 1.6, "red"), (.4, 2.5, "orange"), (0, 2.9, "yellow")], 9, -.04, .2)],
        "heavy": [([(.7, 2.7, "red"), (.4, 3.5, "gold"), (.75, 4.3, "red")], 8, -.03, .2)]}.get(k, [])
    m = doll(k, [(w * ft * .8, 0, c0), (w, top * .36, mix(c0, c1, .7)), (w * sh, top * .76, c1), (w * .3, top * .98, c1)], (w * 1.02, zinfo(k)["height"] * .55 - hand, hand * .9, hand * 1.6), c1, ex); m.name = k + "_ball_far"
    if k == "apex": horns(m)
    return m

LOW = dict(shambler=shambler, runner=runner, bloater=bloater, heavy=heavy, apex=apex)
def main(names=None):
    for k in names or LOW:
        reset(); m = LOW[k](); print("LOW", k, tally(m)); m.finish(); export("zombies/%s_low" % k)
        reset(); m = ball(k); print("BALL", k, tally(m)); m.finish(); export("zombies/%s_ball" % k)
        for tail in ("far", "ball_far"):
            reset(); m = ball_far(k) if tail != "far" else FAR[k]()
            if k == "apex" and tail == "far": horns(m)
            for f in m.bm.faces:  # All of it looks at the camera, which is +Y here.
                f.normal_update()
                if f.normal.y < 0: f.normal_flip()
            print(tail.upper(), k, tally(m)); m.finish(); export("zombies/%s_%s" % (k, tail))
    S = lambda n: os.path.join(ROOT, "shots", n); global zinfo
    import char_kit; full = char_kit.zinfo; char_kit.zinfo = lambda i: full(i.split("_")[0])
    zsheet([(k, dict(yaw=22)) for k in LOW] + [(k + "_low", dict(yaw=22)) for k in LOW] + [(k + "_far", dict(yaw=0, arm=0)) for k in LOW], S("char_zombies_low.png"), cell=3.3, rowh=4.6)
    zsheet([(k + "_ball", dict(yaw=22)) for k in LOW] + [(k + "_ball_far", dict(arm=0)) for k in LOW] + [("shambler_ball", dict(calm=True)), ("runner_ball", dict(gear=(8,), yaw=35)), ("bloater_ball", dict(gear=(8,), yaw=35)), ("bloater_ball", dict(gear=(9,), yaw=150)), ("heavy_ball", dict(gear=(8,), yaw=25))], S("char_zombies_ball.png"), cell=3.3, rowh=4.9)
    zsheet([("runner", dict(gear=(8,), yaw=35)), ("bloater", dict(gear=(8,), yaw=35)), ("bloater", dict(gear=(9,), yaw=150)), ("heavy", dict(gear=(8,), yaw=25)), ("apex", dict(yaw=160, calm=True)),
            ("runner_low", dict(gear=(8,), yaw=35)), ("bloater_low", dict(gear=(8,), yaw=35)), ("bloater_low", dict(gear=(9,), yaw=150)), ("heavy_low", dict(gear=(8,), yaw=25)), ("apex_low", dict(yaw=160, calm=True)),
            ("runner_far", dict(gear=(8,), arm=0)), ("bloater_far", dict(gear=(8,), arm=0)), ("bloater_far", dict(gear=(9,), arm=0)), ("heavy_far", dict(gear=(8,), arm=0)), ("shambler_low", dict(calm=True))], S("char_variants_low.png"), cell=3.4, rowh=4.9)
if __name__ == "__main__": main([a for a in argv() if a in LOW])
