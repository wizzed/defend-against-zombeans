"""Mini-bosses and The Colossus. Separate pivoted objects, animated by code.
Hierarchy (all bosses): Body (origin at the hips) > Head, ArmL/R > ForeL/R, Chest, Heart, RibL/R, Horn ...;
LegL/R (origin at the hip) > KneeL/R, ShinL/R. Head > Eyes, Crown."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from char_kit import *
import json
HI = False  # char_hi.py builds the same bosses with many more polygons, and with what only shows up close.

def surf(prof, a, z, sy=1.0, out=0.0):
    """Point on a lathe surface. a in degrees, 90 = front (+Y)."""
    r = prof_r(prof, z) + out; q = math.radians(a); return Vector((r * math.cos(q), r * math.sin(q) * sy, z))
def aim(p, d, up=(0, 0, 1), s=1.0):
    """Matrix putting local +Z along d at p."""
    return Matrix.Translation(p) @ Vector(d).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Scale(s, 4)
def stone(base, dark, moss=None, amount=0.0, lo=0.0, hi=10.0, warm=None, moss2="leaf_dark"):
    """Slab colors: value jitter, darker low down, moss where it would settle."""
    def fn(p, n, rnd):
        c = mix(dark, base, step01(lo, hi, p.z) * .75 + rnd.uniform(0, .25)); c = dim(c, rnd.uniform(.82, 1.16))
        if warm and rnd.random() < .16: c = mix(c, warm, .5)
        if moss and rnd.random() < amount * (.35 + 1.5 * max(0, n.z)) * (.4 + .9 * step01(lo, hi, p.z)): c = dim(moss if rnd.random() < .65 else moss2, rnd.uniform(.75, 1.1))
        return c
    return fn
def densify(prof, n):
    z0, z1 = prof[0][1], prof[-1][1]; return [(0, z0)] + [(prof_r(prof, z0 + (z1 - z0) * i / n), z0 + (z1 - z0) * i / n) for i in range(1, n)] + [(0, z1)]
def flip_prof(pr): return [(r, -z) for r, z in reversed(pr)]

def limb(name, prof, color, seams, parent, loc, rows, cols, depth, gap, seed, rot=(0, 0, 0), extra=None, sy=1.0, seg=8):
    """Stone-clad limb hanging down from its pivot. prof runs bottom (negative z) to top."""
    m = CMesh(name); m.shell([(a * .9, b) for a, b in prof[::2] if prof[::2][-1] == prof[-1]] or [(a * .9, b) for a, b in prof], seg=seg, sy=sy, color=seams, mat="M_glow"); m.tiles(prof, rows=rows, cols=cols, depth=depth, gap=gap, seed=seed, color=color, sy=sy)
    if extra: extra(m)
    return m.finish(parent, loc, rot)

def iron_limb(name, prof, parent, loc, rot=(0, 0, 0), extra=None, seg=9, seed=0, bands=()):
    """Riveted plate limb: faceted lathe, each plate a slightly different steel."""
    m = CMesh(name); rnd = random.Random(seed); lo, hi = prof[0][1], prof[-1][1]
    if HI:
        m.lathe([(a * .95, z) for a, z in prof], seg=seg, color="#14161d")
        m.tiles(prof, rows=max(3, round((hi - lo) / .8)), cols=6, depth=.09, gap=.05, inset=.07, jitter=.03, seed=seed + 1, color=lambda p, n, q: dim(mix("#2f3444", "#6d7689", step01(lo, hi, p.z)), q.uniform(.85, 1.15)))
    for f in [] if HI else m.lathe(prof, seg=seg, smooth=False):
        c = dim(mix("#2f3444", "#6d7689", step01(lo, hi, f.calc_center_median().z)), rnd.uniform(.82, 1.18))
        for l in f.loops: l[m.col] = c
    for z, h, c in bands: a = prof_r(prof, z); m.lathe([(a, z - h), (a + .14, z - h * .6), (a + .14, z + h * .6), (a, z + h)], seg=seg, color=c, smooth=False); HI and studs(m, prof, z, 12, .055, 1, .15, "brass")
    if extra: extra(m)
    return m.finish(parent, loc, rot)

def studs(m, prof, z, n, r=.08, sy=1.0, out=.1, color="metal_light", start=0.0, M=Matrix(), skip=None):
    """A row of rivets around a lathe surface."""
    for i in range(n):
        a = start + 360 * i / n
        if skip and skip(a % 360): continue
        p = surf(prof, a, z, sy, out); m.ball(r, M @ Matrix.Translation(p), seg=8, rings=5, color=color)
def stitches(m, pts, w=.1, r=.022, color="cloth", n=10):
    """Short cross stitches along a line of points."""
    pts = [Vector(p) for p in pts]
    for i in range(n):
        t = (i + .5) / n * (len(pts) - 1); k = min(int(t), len(pts) - 2); a, b = pts[k], pts[k + 1]; c = a.lerp(b, t - k); d = (b - a).normalized(); s = d.cross(Vector((c.x, c.y, 0)).normalized()) * w
        m.tube([c - s, c + Vector((c.x, c.y, 0)).normalized() * r, c + s], r, sides=5, color=color)
def fur(m, prof, n, rnd, lo, hi, size, color, skip, sy=1.0, base=Matrix(), rx=-14):
    """Small combed tufts, everywhere but where skip(angle, z) says no."""
    for _ in range(n):
        a = rnd.uniform(0, 360); z = rnd.uniform(lo, hi)
        if skip(a, z): continue
        p = surf(prof, a, z, sy, .015); k = size * rnd.uniform(.7, 1.3); q = base @ T(p.x, p.y, p.z, rz=a - 90 + rnd.uniform(-14, 14), rx=rx)
        Mesh.lathe(m, [(0, -k), (k * .16, -k * .62), (k * .3, -k * .15), (k * .2, k * .12), (0, k * .25)], q @ T(s=(1, .5, 1)), 6, color=dim(color(p), rnd.uniform(.72, 1.22)), smooth=True)

def pine(m, p, h, seed=0):
    r = random.Random(seed); M = T(*p, rx=r.uniform(-8, 8), ry=r.uniform(-8, 8)); m.cyl(h * .06, h * .3, M, seg=5, color="wood_dark")
    for i, (z, w) in enumerate(((.2, .3), (.45, .23), (.68, .15))): m.lathe([(0, h * z), (h * w, h * z), (0, h * (z + .38))], M, seg=6, color=dim("leaf_dark", .8 + .16 * i), smooth=False)

def siren_horn(m, M, l=1.0, r=1.0, color="red", broken=False, seg=9, rim="brass", glow=None):
    """Megaphone bell along +Z."""
    e = .68 if broken else 1.0
    m.lathe([(.0, 0), (.24 * r, 0), (.26 * r, l * .3), (.42 * r, l * .62), (.42 * r + (.33 * r) * (e - .62) / .38, l * e)] + ([] if broken else [(r, l * 1.12), (r * .9, l * 1.1)]) + [(.38 * r, l * .6), (0, l * .55)], M, seg=seg, color=color, smooth=False)
    m.lathe([(.27 * r, l * .26), (.34 * r, l * .3), (.28 * r, l * .36)], M, seg=seg, color=rim, smooth=False)
    if glow: m.ball(.3 * r, M @ T(0, 0, l * .62, s=(1, 1, .4)), seg=8, rings=4, color=glow, mat="M_glow")

# ---------------------------------------------------------------- The Colossus, 32 m
class Slabs:
    """Numbers the slabs of the Colossus while he is built, so the game can take them off one by one: scripts/boss/slabs.gd.
    A slab's number sits in the UV of its corners, and in that of the ember shell below it, which glows once the slab is gone."""
    MOST = 512; HIGHEST = {"Body": 11.0, "Head": 3.6}   # above that he carries trees, grass and his crown
    def __enter__(self):
        self.K = K = CMesh; self.n = 0; self.out = []; self.was = K.tiles, K.finish; tiles, finish = self.was; me = self
        def numbered(m, *a, **k):
            before = set(m.bm.faces); shell = [f for f in before if len(m.mats) and m.mats[f.material_index] == "M_glow"]; tiles(m, *a, **k); new = [f for f in m.bm.faces if f not in before]; seen = set(); mine = []
            for f0 in new:
                if f0 in seen: continue
                todo = [f0]; piece = []; seen.add(f0)
                while todo:
                    f = todo.pop(); piece.append(f)
                    for v in f.verts:
                        for g in v.link_faces:
                            if g not in seen: seen.add(g); todo.append(g)
                vs = {v for f in piece for v in f.verts}; c = sum((v.co for v in vs), Vector()) / len(vs); r = max((v.co - c).length for v in vs)
                if c.z > me.HIGHEST.get(m.name, 99): continue
                assert me.n < me.MOST; u = .5 + (me.n + .5) / (2 * me.MOST)
                for f in piece:
                    for l in f.loops: l[m.uv].uv = (u, .5)
                mine.append((c, r, u)); me.out.append([m.name, round(c.x, 3), round(c.z, 3), round(-c.y, 3), round(r, 3)]); me.n += 1
            for f in shell:
                for l in f.loops:
                    d, u = min((((l.vert.co - c).length / r, u) for c, r, u in mine), default=(9, 0))
                    if d < 1.5: l[m.uv].uv = (u, .5)
        K.tiles = numbered; return self
    def __exit__(self, *e):
        self.K.tiles = self.was[0]
        if e[0]: return
        p = os.path.join(ROOT, "data", "colossus_slabs.json"); s = "[\n" + ",\n".join(json.dumps(q) for q in self.out) + "\n]\n"; old = open(p).read() if os.path.exists(p) else ""
        if HI: assert [q[0] for q in json.loads(old)] == [q[0] for q in self.out], "build the light one first: the two must have the same slabs"
        else: open(p, "w").write(s)
        print("SLABS", self.n)
def colossus():
    with Slabs(): _colossus()
def _colossus():
    reset(); HIP = 10.6; SY = .86; ST, SD = "#a39a9e", "#4e4854"; MOSS = "leaf"
    bp = [(0, -2.3), (3.6, -2.1), (6.3, -.6), (7.7, 1.9), (8.2, 4.6), (8.0, 7.5), (7.5, 10.2), (6.7, 12.6), (5.5, 14.6), (3.6, 16.0), (0, 16.6)]
    CX, CZ, CW, CH = 0, 7.6, 3.5, 3.9
    ell = lambda p, k=1.0: math.hypot((p.x - CX) / (CW * k), (p.z - CZ) / (CH * k)) if p.y > 0 else 9
    b = CMesh("Body"); fs = b.shell(densify(bp, 16), seg=30, sy=SY, color="black", mat="M_glow")
    for v in {v for f in fs for v in f.verts}:
        e = ell(v.co); v.co.y -= 3.6 * (1 - step01(.72, 1.0, e))
    def seam(p):
        e = ell(p)
        if e < 1.02 and p.y < 6.2: return mix("#3a0610", "#c01830", (1 - step01(.2, 1.0, e)) * .8)
        return mix("#ff4a1c", "#120b10", step01(.95, 1.9, e) ** .6) if e < 1.9 else lin("#120b10")
    b.tint(fs, seam)
    col = stone(ST, SD, MOSS, .5, -2, 13, warm="#8a6a5c")
    b.tiles(bp, rows=8, cols=[7, 11, 13, 14, 14, 12, 10, 7], depth=.62, gap=.24, seed=4, color=col, sy=SY, skip=lambda p: ell(p, 1.13) < 1)
    for i in range(13):  # stone lip around the chest
        a = 2 * math.pi * i / 13; x, z = CW * 1.09 * math.cos(a), CZ + CH * 1.09 * math.sin(a); y = math.sqrt(max(0, prof_r(bp, z) ** 2 - x * x)) * SY
        b.rock(.95, T(x, y + .1, z, ry=-math.degrees(a), s=(.8, .9, 1.15)), seed=i, sub=1, rough=.4, color=dim(ST, .8), moss=.35 if z > CZ + 2 else 0)
    if HI:
        rc = random.Random(12)
        for _ in range(60):  # grass and flowers where the wind left some earth
            a = rc.uniform(0, 360); z = rc.uniform(11.5, 15.2); p = surf(bp, a, z, SY, .6)
            for k in range(3): Mesh.lathe(b, [(.07, 0), (.05, .35), (0, .8)], T(p.x + rc.uniform(-.25, .25), p.y + rc.uniform(-.25, .25), p.z, rx=rc.uniform(-24, 24), ry=rc.uniform(-24, 24)), 5, color=dim("leaf_light", rc.uniform(.7, 1.1)), smooth=True)
            if rc.random() < .4: b.ball(.14, T(p.x, p.y, p.z + .75), seg=8, rings=5, color=rc.choice(("yellow", "white", "pink")))
        for _ in range(26):  # pebbles stuck in the joints
            a = rc.uniform(0, 360); z = rc.uniform(0, 12); p = surf(bp, a, z, SY, .12)
            if ell(p) > 1.35: b.rock(rc.uniform(.18, .36), Matrix.Translation(p), seed=rc.randrange(99), sub=1, rough=.4, color=dim(ST, rc.uniform(.7, 1.1)))
    # A whole landscape lives on his shoulders.
    for x, y, z, h, s in ((-5.0, -1.0, 14.6, 3.6, 1), (-6.4, .8, 12.9, 2.6, 2), (-3.9, -3.2, 14.6, 2.9, 3), (6.2, -2.2, 12.6, 2.8, 4), (2.4, -4.6, 14.2, 3.3, 5)): pine(b, (x, y, z), h, s)
    C = T(5.5, .6, 14.1, rz=14, ry=9)  # a chapel nobody evacuated
    b.box(1.9, 2.4, 1.7, C, color="plaster"); b.poly([(-1.25, 0), (1.25, 0), (0, 1.3)], 2.8, C @ T(0, -1.4, 1.65), color="roof"); b.box(.8, .8, 3.0, C @ T(0, .9, 0), color="plaster"); b.lathe([(.75, 0), (0, 1.5)], C @ T(0, .9, 3.0, rz=45), seg=4, color="roof_dark", smooth=False)
    for x, z in ((-.6, .7), (.6, .7), (0, 2.1)): b.box(.34, .08, .5, C @ T(x, 1.2 if x else 1.31, z), color="yellow", mat="M_glow")
    for a, z, l in ((200, 11.6, 4.2), (330, 10.4, 5.0), (150, 12.4, 3.2), (20, 12, 3.4), (262, 11.5, 5.6)):  # hanging vines
        b.tube([surf(bp, a + 3 * math.sin(i * 2), z - l * i / 4, SY, .75) for i in range(5)], .22, r_end=.1, sides=4, color="leaf_dark")
    for x, y, z, rx, ry in ((-2.4, -6.2, 9.5, 48, -18), (1.6, -6.6, 6.5, 62, 14)):  # telephone poles stuck in his back
        P = T(x, y, z, rx=rx, ry=ry); b.cyl(.2, 6, P, seg=5, color="wood_dark"); b.box(2.6, .22, .24, P @ T(0, 0, 5.1), color="wood"); b.box(1.9, .22, .24, P @ T(0, 0, 4.2), color="wood")
    body = b.finish(loc=(0, 0, HIP))

    # Heart and the rib doors.
    empty("Chest", body, (0, prof_r(bp, CZ) * SY, CZ))
    h = CMesh("Heart"); fs = h.rock(1.8, T(), seed=3, sub=3, rough=.05, color="#d01835", vary=.3, mat="M_glow")
    for v in {v for f in fs for v in f.verts}:  # squash the ball into a storybook heart
        x, y, z = v.co / 1.8; v.co = Vector((x * 1.12, y * (.72 + .12 * z), z * .95 + .62 * abs(x) ** .8 * (1 if z > -.2 else .75) - .3)) * 1.8
    for x, z, a in ((-.35, 1.0, -22), (.45, 1.1, 18)): h.tube([(x, 0, z - .4), (x * 1.3, -.1, z + .5), (x * 1.9, -.6, z + 1.2)], .42, r_end=.3, sides=6, color="#7a1020", mat="M_glow")
    h.finish(body, (0, 3.35, CZ - .1))
    for n, s in (("RibL", -1), ("RibR", 1)):
        m = CMesh(n); hy = math.sqrt(prof_r(bp, CZ) ** 2 - 3.7 ** 2) * SY; dy = prof_r(bp, CZ) * SY - hy
        for i, z in enumerate((2.75, 1.35, -.05, -1.45, -2.75)):
            w = 3.62 * math.sqrt(max(.1, 1 - (z / 4.6) ** 2)); st = 3.62 - w
            pts = [(-s * (st * .8 + (w + st * .2) * t), .35 + (dy + .75) * math.sin(t * math.pi / 2), z + .35 - .75 * t * t) for t in (0, .22, .45, .68, .88, 1)]
            m.tube(pts, .56, r_end=.34, sides=6, color=mix("#d9cbb4", ST, .12 * i), smooth=False)
        m.tube([(-s * .1, .1, 3.5), (0, .35, 1.6), (0, .35, -1.6), (-s * .1, .1, -3.3)], .55, sides=6, color=dim(ST, .7), smooth=False)
        for z in (2.2, -2.2): m.cyl(.72, .7, T(0, .3, z - .35), seg=7, color="metal_dark")
        m.finish(body, (s * 3.7, hy, CZ))

    # Head: the bean dome, a bit too small for him, with bushy moss brows.
    hp = [(0, -1.6), (4.2, -1.4), (4.75, .2), (4.7, 1.8), (4.4, 3.3), (3.8, 4.7), (2.8, 5.8), (1.5, 6.45), (0, 6.65)]
    hd = CMesh("Head"); hd.shell(densify(hp, 7), seg=14, color="#140c10", mat="M_glow", sy=.95)
    eyes = ((1.75, 2.55), (-1.75, 2.55)); mz = .2
    def face_skip(p): return p.y > 0 and (any(math.hypot((p.x - x) / 1.45, (p.z - z) / 1.25) < 1 for x, z in eyes) or (abs(p.x) < 2.6 and abs(p.z - mz) < .55))
    hd.tiles(hp, rows=6, cols=[8, 11, 11, 10, 8, 5], depth=.5, gap=.2, seed=11, color=stone(dim(ST, 1.08), SD, MOSS, .55, -4, 5), sy=.95, skip=face_skip)
    f = Ink(hd, hp, sy=.95, out=.42)
    for x, z in eyes: f.blob(x, z, 1.32, 1.18, "#0c0709", seg=10, dome=-.35)
    f.band(-2.55, 2.55, lambda x: mz + .5 - .09 * x * x + .12 * math.sin(x * 5), lambda x: mz - .55 - .13 * x * x, 8, "#1c0708", lift=.05)
    for s in (-1, 1):
        a, c = f.at(s * .45, 3.35, .7), f.at(s * 3.2, 4.2, .6); mid = (a + c) / 2 + Vector((0, .45, .05)); hd.tube([a, mid, c], .62, r_end=.42, sides=6, color=dim(ST, .8), smooth=False)
        for k in range(4): t = k / 3; p = a.lerp(c, t) + Vector((0, .35, .35)); hd.rock(.62 - .08 * k, T(*p, s=(1.1, .8, .8)), seed=20 + k, sub=1, rough=.5, color="leaf", vary=.2)
    hd.rock(.62, T(0, f.at(0, 1.55).y + .1, 1.55, s=(.9, .9, 1.1)), seed=9, sub=1, color=ST)
    for x, z, l in ((-2.6, -.6, 1.9), (-1.2, -.9, 2.6), (.2, -.95, 3.1), (1.5, -.9, 2.3), (2.7, -.6, 1.7)):  # moss beard
        p = f.at(x, max(z, -1.2), .4); hd.lathe([(0, -l), (.38, -l * .45), (.52, 0), (0, .3)], T(p.x, p.y, z), seg=5, color=dim("leaf_dark" if x * 3 % 2 < 1 else "leaf", .95), smooth=False)
    head = hd.finish(body, (0, .5, 14.9)); head.scale = (1.12,) * 3
    e = CMesh("Eyes"); fe = Ink(e, hp, sy=.95, out=.5)
    for x, z in eyes:
        fe.blob(x, z - .12, .92, .84, "#ff9a1f", cut=.22, tilt=22 if x > 0 else -22, seg=12, dome=.25, mat="M_glow"); fe.blob(x * .93, z - .22, .4, .42, "#fff0b0", seg=8, lift=.24, dome=.08, mat="M_glow")
    e.finish(head)
    c = CMesh("Crown"); c.lathe([(3.55, -.45), (4.0, -.35), (4.05, .35), (3.5, .5), (3.2, .3)], T(s=(1, .95, 1)), seg=14, color="metal_dark", smooth=False)
    for i in range(8):
        a = 90 + 45 * i + (6 if i % 2 else -4); q = math.radians(a); big = i % 2 == 0; br = i in (3, 6); d = Vector((math.cos(q) * .62, math.sin(q) * .6, .8 if big else .62))
        siren_horn(c, aim((3.55 * math.cos(q), 3.4 * math.sin(q), .1), d), 4.6 if big else 3.1, 1.5 if big else 1.0, "roof" if big else "roof_dark", br, seg=8, glow=None if br else "#ff3a1c")
        c.cyl(.2, .3, T(3.95 * math.cos(q + .39), 3.8 * math.sin(q + .39), -.1), seg=5, color="brass")
    c.finish(head, (0, 0, 4.75), (-4, 5, 0))

    # Arms: long, heavy, knuckles near the ground.
    for n, s in (("L", -1), ("R", 1)):
        up = [(0, -7.2), (1.7, -7.0), (2.1, -5.4), (2.35, -3.0), (2.7, -.6), (2.5, 1.0), (1.4, 2.1), (0, 2.4)]
        a = limb("Arm" + n, up, stone(ST, SD, MOSS, .45, -11, 0), "#140c10", body, (s * 8.0, 0, 11.8), 4, [6, 7, 7, 6], .5, .2, 30 + s, (0, -s * 9, 0),
            lambda m: [m.rock(1.15, T(s * 1.3, y, 1.3 + z, s=(1.2, 1, .9)), seed=int(y * 3) + 50, sub=1, rough=.4, color=ST, moss=.6) for y, z in ((-1.4, 0), (1.3, .1), (0, 1.0))])
        fo = [(0, -8.4), (1.9, -8.2), (3.0, -6.9), (3.1, -5.5), (2.5, -4.2), (2.0, -3.0), (2.15, -1.2), (1.6, .4), (0, .8)]
        def fist(m):
            for k in range(4): m.rock(1.05, T(-1.7 * s + s * 1.1 * k, 2.1 - .25 * abs(k - 1.5), -7.3, s=(.95, 1, 1.15)), seed=60 + k, sub=1, rough=.3, color=dim(ST, .9))
            m.rock(1.0, T(-s * 2.6, 1.2, -5.9, s=(.9, 1.1, 1.3)), seed=66, sub=1, rough=.3, color=dim(ST, .85))
            m.torus(2.2, .28, T(0, 0, -1.9, rx=6), seg=10, sides=4, color="metal_dark", smooth=False)
            m.tube([(s * 2.1, .4, -2.0), (s * 2.7, .6, -3.6), (s * 2.5, .5, -5.0)], .2, sides=4, color="metal_dark")
        g = limb("Fore" + n, fo, stone(ST, SD, MOSS, .25, -12, 2), "#140c10", a, (0, 0, -6.6), 3, [7, 7, 6], .5, .2, 40 + s, (12, s * 7, 0), fist); empty("Fist" + n, g, (0, 0, -8.2))
    # Legs: thigh, amber knee, shin with a wide bean foot.
    for n, s in (("L", -1), ("R", 1)):
        th = [(0, -5.2), (2.0, -5.0), (2.6, -3.6), (3.1, -1.6), (3.0, .4), (2.0, 1.8), (0, 2.2)]
        l = limb("Leg" + n, th, stone(ST, SD, MOSS, .2, -9, 3), "#140c10", None, (s * 4.0, 0, HIP - .4), 3, [7, 8, 7], .5, .2, 70 + s)
        k = CMesh("Knee" + n); k.rock(2.35, T(s=(1.05, 1.0, .98)), seed=5, sub=2, rough=.12, color="#ff9a1c", vary=.25, mat="M_glow")
        for i in range(5): q = math.radians(72 * i + 18); k.rock(.75, T(2.1 * math.cos(q), 1.25, 2.0 * math.sin(q), s=(1, .8, 1)), seed=i, sub=1, rough=.4, color=dim(SD, 1.3))
        k.finish(l, (0, 1.35, -4.75))
        sh = [(0, -5.1), (2.9, -5.0), (3.2, -4.0), (2.8, -2.6), (2.5, -1.2), (1.9, .3), (0, .8)]
        def toes(m):
            fs = m.ball(1, T(0, 1.5, -4.05, s=(3.2, 3.9, 1.35)), seg=12, rings=6, color=dim(SD, 1.2), smooth=False)
            for x in (-1.9, 0, 1.9): m.rock(1.15, T(x, 4.5 - .18 * x * x, -4.2, s=(.95, 1, .85)), seed=int(x) + 80, sub=1, rough=.3, color=ST, moss=.3)
        limb("Shin" + n, sh, stone(ST, SD, MOSS, .3, -9, 2), "#140c10", l, (0, 0, -5.0), 3, [8, 8, 7], .5, .2, 80 + s, extra=toes)
    empty("Top", body, (0, 0, 23)); counts(); export("boss/colossus")

# ---------------------------------------------------------------- Dreadnought, 12 m: the iron rehearsal for him
def dreadnought():
    reset(); HIP = 3.9; IR, ID = "#6d7689", "#272b38"; A = "#ff8a1c"
    bp = [(0, -.8), (1.5, -.7), (2.5, -.1), (3.0, 1.0), (3.1, 2.3), (2.95, 3.7), (2.5, 4.9), (1.7, 5.6), (0, 5.9)]
    b = CMesh("Body"); b.shell([(a * .97, z) for a, z in bp], seg=14, sy=.88, color="#1a0d0c", mat="M_glow")
    b.lathe([(0, -.95), (1.75, -.85), (2.75, -.1), (3.2, .7)], T(s=(1, .9, 1)), seg=14, color="metal_dark", smooth=False, shade=.35)
    b.tiles(bp, z0=.9, rows=4, cols=[9, 10, 9, 7], depth=.2, gap=.07, inset=.12, jitter=.06, seed=2, sy=.88, color=stone(IR, ID, "#a0563a", .22, -1, 4, warm="roof_dark", moss2="#7c4632"))
    b.lathe([(3.05, .55), (3.4, .65), (3.4, 1.25), (3.05, 1.35)], T(s=(1, .9, 1)), seg=16, color="leather", smooth=False); b.poly([(-.62, -.35), (.62, -.35), (.72, .4), (0, .8), (-.72, .4)], .3, T(0, 2.95, .95), color="brass")
    fb = Ink(b, bp, sy=.88, out=.3)
    for z in (2.35, 2.9, 3.45): fb.ribbon([(-.95, z), (0, z - .06), (.95, z)], .15, A, mat="M_glow"); fb.ribbon([(-1.15, z + .27), (0, z + .21), (1.15, z + .27)], .13, ID, lift=.12)
    if HI:
        for z, n in ((1.75, 18), (2.65, 18), (3.62, 16), (4.5, 12)): studs(b, bp, z, n, .065, .88, .2, "metal_light", 9, skip=lambda a: 62 < a < 118 and z < 4)
        studs(b, [(3.4, 0), (3.4, 2)], .95, 22, .07, .9, .02, "brass", skip=lambda a: 74 < a < 106)
        for x in (-1, 1): b.tube([(x * 1.2, -2.6, 1.6), (x * 1.75, -2.95, 2.6), (x * 1.5, -2.75, 3.8), (x * .9, -2.45, 4.6)], .13, sides=7, color="brass")
        b.torus(.42, .07, T(0, -2.85, 2.6, rx=90), seg=12, color="brass"); b.ball(.38, T(0, -2.78, 2.6, s=(1, .35, 1)), seg=12, color="cloth"); b.box(.05, .05, .3, T(0, -2.95, 2.6, ry=40), color="red")
    for x, h in ((-1.3, 2.6), (-.35, 3.2), (.6, 2.4)): b.lathe([(.34, 0), (.3, h * .8), (.42, h * .84), (.42, h), (.28, h), (.24, h * .7)], T(x, -2.2, 4.1, rx=14), seg=8, color="metal_dark", smooth=False); b.lathe([(.35, h * .3), (.4, h * .36), (.34, h * .42)], T(x, -2.2, 4.1, rx=14), seg=8, color="yellow")
    body = b.finish(loc=(0, 0, HIP)); empty("Chest", body, (0, 2.8, 2.9))
    # War-horn: absurdly large, slung over the right shoulder, bell forward.
    h = CMesh("Horn"); M = T(rx=-82)
    h.tube([M @ Vector(p) for p in ((0, -1.5, -3.3), (0, -.75, -2.6), (0, -.1, -1.4), (0, 0, 0))], .3, r_end=.55, sides=9, color="brass", smooth=False)
    h.lathe([(.5, -.2), (.62, 1.0), (.95, 2.0), (1.75, 2.8), (1.95, 2.85), (1.95, 3.0), (1.65, 2.98), (.8, 2.1), (0, 1.8)], M, seg=14, color="red", smooth=False)
    h.lathe([(1.72, 2.72), (2.05, 2.82), (2.05, 3.05), (1.7, 3.02)], M, seg=14, color="brass", smooth=False); h.ball(.72, M @ T(0, 0, 2.05, s=(1, 1, .35)), seg=10, rings=5, color=A, mat="M_glow")
    for z in (-.1, .95): h.lathe([(.6, z), (.8, z + .1), (.6, z + .3)], M, seg=10, color="brass", smooth=False)
    ho = h.finish(body, (3.0, -.2, 6.35), (0, 0, -8)); empty("HornMuzzle", ho, (0, 3.2, .45))
    hp = [(0, -.7), (1.6, -.6), (1.78, .2), (1.7, 1.0), (1.42, 1.75), (.9, 2.25), (0, 2.45)]
    hd = CMesh("Head"); hd.shell([(a * .96, z) for a, z in hp], seg=12, color="#1a0d0c", mat="M_glow"); f = Ink(hd, hp, out=.17)
    for fc in hd.lathe([(1.62, -.6), (1.92, .1), (1.86, .42), (1.5, .42)], seg=12, color="metal_dark", smooth=False) + hd.lathe([(1.86, 1.5), (1.5, 2.05), (.9, 2.45), (0, 2.6)], seg=12, color="steel_dark", smooth=False):
        k = 1.35 + .35 * math.sin(fc.calc_center_median().x * 9 + fc.calc_center_median().y * 7)
        for lp in fc.loops: lp[hd.col] = dim("metal_dark", k)
    f.band(-1.3, 1.3, lambda x: 1.28, lambda x: .42, 7, "#0c0709")
    hd.lathe([(1.5, 1.25), (1.98, 1.3), (1.98, 1.55), (1.45, 1.75)], seg=14, color="metal_dark", smooth=False)
    if HI:
        studs(hd, [(1.98, 0), (1.98, 3)], 1.42, 18, .055, 1, .02, "metal_light"); hd.tube([(0, y, z) for y, z in ((-1.75, 1.6), (-1.35, 2.2), (-.7, 2.5), (0, 2.62), (.7, 2.5), (1.35, 2.18), (1.75, 1.62))], .11, sides=6, color="metal")
    for i in range(6):  # grille teeth
        x = -.85 + .34 * i; p = f.at(x, .0, .2); hd.box(.24, .2, .62, T(p.x, p.y, -.42), color="metal_light", taper=.7)
    siren_horn(hd, T(0, -.1, 2.2, rx=8), 1.5, .72, "roof", False, seg=9, glow="#ff3a1c")
    for s in (-1, 1): hd.tube([(s * 1.5, 0, 1.5), (s * 2.2, .1, 1.8), (s * 2.35, .3, 2.7)], .3, r_end=.05, sides=6, color="cloth")
    head = hd.finish(body, (0, .5, 5.35)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.22)
    for s in (-1, 1): fe.blob(s * .62, .84, .4, .34, A, cut=.3, tilt=s * 24, seg=10, dome=.08, mat="M_glow"); fe.blob(s * .58, .78, .16, .15, "#fff0b0", seg=7, lift=.09, dome=.03, mat="M_glow")
    e.finish(head)
    for n, s in (("L", -1), ("R", 1)):
        up = [(0, -2.6), (.65, -2.5), (.8, -1.6), (.95, -.3), (.8, .5), (0, .8)]
        def pad(m): m.lathe([(1.5, -.35), (1.6, -.15), (1.35, .6), (.7, 1.1), (0, 1.2)], T(s * .2, 0, .15, ry=s * 22), seg=10, color="roof_dark", smooth=False); m.lathe([(1.52, -.42), (1.72, -.3), (1.6, -.1)], T(s * .2, 0, .15, ry=s * 22), seg=10, color="brass", smooth=False); m.lathe([(.3, 0), (0, .95)], T(s * .65, 0, 1.15, ry=s * 22), seg=6, color="metal_light", smooth=False); HI and studs(m, [(1.52, -1), (1.52, 1)], .06, 14, .07, 1, .03, "brass", M=T(s * .2, 0, .15, ry=s * 22))
        a = iron_limb("Arm" + n, up, body, (s * 3.15, 0, 4.35), (0, -s * 10, 0), pad, seed=9, bands=((-1.75, .22, "metal_dark"),))
        fo = [(0, -3.2), (.9, -3.1), (1.25, -2.4), (1.15, -1.6), (.8, -1.0), (.75, 0), (0, .35)]
        def fist(m):
            for k in range(4): m.rock(.42, T(s * (-.66 + .44 * k), .85, -2.75, s=(.95, 1, 1.15)), seed=k, sub=1, rough=.15, color="metal")
            m.rock(.42, T(-s * 1.05, .5, -2.1, s=(.9, 1, 1.3)), seed=8, sub=1, rough=.15, color="metal"); m.lathe([(.86, -.95), (1.05, -.85), (1.05, -.5), (.86, -.4)], seg=10, color="brass", smooth=False)
        g = iron_limb("Fore" + n, fo, a, (0, 0, -2.3), (14, s * 8, 0), fist, seed=12); empty("Fist" + n, g, (0, 0, -3.1))
        th = [(0, -1.9), (.75, -1.8), (1.05, -1.0), (1.15, -.2), (.8, .5), (0, .8)]
        l = iron_limb("Leg" + n, th, None, (s * 1.5, 0, HIP - .1), seed=15, bands=((-.75, .25, "roof_dark"),))
        k = CMesh("Knee" + n); k.ball(.78, seg=10, rings=7, color=A, mat="M_glow", smooth=False); k.torus(.86, .16, T(0, .25, 0, rx=90), seg=10, sides=4, color="brass", smooth=False); k.finish(l, (0, .2, -1.8))
        sh = [(0, -2.0), (1.15, -1.95), (1.2, -1.5), (.95, -.8), (.75, .1), (0, .4)]
        iron_limb("Shin" + n, sh, l, (0, 0, -1.8), seed=18, extra=lambda m: (m.ball(1, T(0, .65, -1.5, s=(1.25, 1.65, .55)), seg=10, rings=6, color=dim(ID, 1.3), smooth=False), m.ball(1, T(0, 1.4, -1.55, s=(1.12, 1.1, .5)), seg=9, rings=5, color="metal", smooth=False)))
    empty("Top", body, (0, 0, 9)); counts(); export("boss/dreadnought")

# ---------------------------------------------------------------- Siege Hulk, 7 m
GUN, RUST = "#5a6067", "#a9532c"  # Never blue or gold: those are the player's colours.
def hulk():
    reset(); HIP = 1.7; m = CMesh("Body")
    bp = [(0, -.75), (1.2, -.68), (2.0, -.2), (2.35, .7), (2.45, 1.6), (2.4, 2.6), (2.1, 3.5), (1.5, 4.2), (.8, 4.55), (0, 4.65)]
    fs = m.lathe(bp, T(s=(1, .92, 1)), seg=20); m.tint(fs, lambda p: mix("#1d2026", GUN, step01(-.3, 2.6, p.z)))
    # Bolted armor bands, slightly crooked.
    for z, h, c, rx in ((.35, .55, RUST, 0), (2.75, .5, "#8d8f8e", 3)):
        r0, r1 = prof_r(bp, z - h / 2) + .05, prof_r(bp, z + h / 2) + .05
        m.lathe([(r0, z - h / 2), (r0 + .14, z - h / 2 + .06), (r1 + .14, z + h / 2 - .06), (r1, z + h / 2)], T(rx=rx, s=(1, .92, 1)), seg=20, color=c, smooth=False)
        for i in range(10): p = surf(bp, 36 * i + 18, z, .92, .2); m.ball(.1, T(rx=rx) @ Matrix.Translation(p), seg=6, rings=4, color=RUST)
    m.box(1.15, .28, .85, T(0, 2.28, -.05), color=RUST, bevel=.1); m.box(.55, .12, .4, T(0, 2.45, .17), color="metal_dark", bevel=.05)
    if HI:
        for a in (28, 152, 205, 335): m.tube([surf(bp, a + 2 * math.sin(i * 2.3), .75 + .3 * i, .92, .015) for i in range(6)], .035, sides=6, color="#767b82")  # welds
        for a, z in ((60, 1.5), (118, 2.05), (12, 1.9), (170, 1.3), (232, 3.3), (300, 2.2)):  # patched more than once
            p = surf(bp, a, z, .92, .03); Q = T(p.x, p.y, p.z, rz=a - 90) ; m.box(.62, .09, .48, Q @ T(0, 0, -.24, ry=a % 17 - 8), color=mix(GUN, RUST, .25 + .5 * (a % 3) / 2), bevel=.035)
            for i in (-1, 1):
                for j in (-1, 1): m.ball(.04, Q @ T(i * .23, .06, j * .16), seg=6, rings=4, color="metal_light")
        m.tube([(.9, -2.0, 1.2), (1.6, -1.9, 1.6), (1.75, -1.55, 2.4), (1.2, -1.5, 3.1)], .12, sides=7, color="metal"); m.tube([(-.9, -2.1, 2.5), (-1.5, -1.85, 2.3), (-1.75, -1.6, 1.4)], .1, sides=7, color=RUST)
        m.torus(.3, .06, T(.05, -3.0, 2.35, rx=80), seg=12, color=RUST); m.ball(.28, T(.05, -2.98, 2.35, rx=-10, s=(1, .3, 1)), seg=12, color="cloth"); m.box(.035, .04, .22, T(.05, -3.08, 2.35, ry=-50), color="red")
        for q in range(10): m.ball(.05, T(rx=-10) @ T(math.cos(q * .628) * .98, -2.3 + math.sin(q * .628) * .98, 1.95), seg=6, rings=4, color="metal_light")
    # Boiler on the back: chugs, glows, puffs.
    m.cyl(.95, 2.3, T(0, -2.2, .8, rx=-10), seg=12, color="metal_dark", bevel=.15)
    for z in (1.3, 2.4): m.torus(.97, .09, T(0, -2.15 + .17 * (z - .8), z, rx=-10), seg=12, sides=5, color=RUST)
    for x, h in ((-.5, 1.9), (.45, 2.5)): m.lathe([(.24, 0), (.22, h * .8), (.36, h * .86), (.36, h), (.22, h)], T(x, -1.85, 2.9, rx=9), seg=8, color="metal", smooth=False)
    m.bend([(.5, 0), (3.2, 26), (4.6, 30)])
    body = m.finish(loc=(0, 0, HIP)); g = CMesh("Glow")
    for z in (0, .22, .44): g.box(.8, .1, .12, T(0, 0, z), color="#ff7a1c", mat="M_glow")
    g.finish(body, (0, -3.12, 1.35), (-10, 0, 0))
    # Head: a bean wearing the front half of a castle gate.
    hp = [(0, -.95), (1.2, -.85), (1.6, -.2), (1.58, .5), (1.3, 1.15), (.75, 1.6), (0, 1.75)]
    h = CMesh("Head"); fs = h.lathe(hp, seg=16); h.tint(fs, lambda p: mix("#2b2f37", GUN, step01(-1, .8, p.z)))
    h.tint(h.lathe([(1.62, .52), (1.78, .56), (1.5, 1.25), (.9, 1.8), (0, 1.98)], seg=14, color="metal", smooth=False), lambda p: mix(RUST, "#9c9b97", step01(.5, .95 + .15 * math.sin(p.x * 5 + p.y * 4), p.z)))
    R = T(0, 1.15, 1.42, rx=-76) @ Matrix.Scale(.86, 4)  # the ram: stubby striped log with an iron snout
    h.lathe([(0, -.9), (.78, -.9), (.82, .5), (0, .5)], R, seg=12, color="wood", smooth=False)
    for z, c in ((-.5, RUST), (0.0, "black")): h.lathe([(.8, z), (.9, z + .05), (.9, z + .3), (.8, z + .35)], R, seg=12, color=c, smooth=False)
    h.lathe([(.82, .4), (1.02, .45), (1.08, .8), (.8, 1.25), (.4, 1.5), (0, 1.55)], R, seg=12, color="metal_light", smooth=False)
    for i in range(6): q = math.radians(60 * i); h.lathe([(.15, 0), (0, .38)], R @ T(.62 * math.cos(q), .62 * math.sin(q), 1.2), seg=5, color="metal_dark", smooth=False)
    if HI:
        for z in (-.25, .32): studs(h, [(.9, -1), (.9, 1)], z - .06 if z > 0 else z - .08, 10, .05, 1, .01, "metal_light", M=R)
        studs(h, [(1.78, .5), (1.6, 1.0)], .72, 14, .055, 1, .0, RUST, skip=lambda a: 60 < a < 120)
    for s in (-1, 1):  # curled ram horns
        pts = [(s * (1.35 + .5 * t), -.15 + .95 * math.sin(.5 + t * 4.9) * (1 - .35 * t), .75 + .95 * math.cos(.5 + t * 4.9) * (1 - .35 * t)) for t in [i / 11 for i in range(12)]]
        h.horn(pts, .44, .07, sides=7, color="cloth")
        if HI:  # growth rings
            for i in range(1, 10): t = Vector(pts[i + 1]) - Vector(pts[i - 1]); h.torus((.44 - .37 * i / 11) * .97, .04, aim(pts[i], t), seg=8, color=dim("cloth", .72))
    f = Ink(h, hp, out=.03)
    f.stroke([(-.62, -.6), (-.3, -.47), (.0, -.52), (.3, -.47), (.62, -.6)], .06, sides=5)
    for s in (-1, 1): h.lathe([(.12, 0), (.1, .2), (0, .42)], Matrix.Translation(f.at(s * .5, -.57, -.02)), seg=6, color="white", smooth=False)
    for s in (-1, 1): f.blob(s * .62, .02, .42, .38, "#150b0e", seg=12)
    head = h.finish(body, (0, 1.75, 3.55), (-6, 0, 0)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.07)
    for s in (-1, 1): fe.blob(s * .6, .0, .34, .31, "#ffc02a", cut=.32, tilt=s * 26, seg=11, dome=.05, mat="M_glow"); fe.blob(s * .54, -.06, .09, .1, "ink", seg=7, lift=.07)
    e.finish(head); empty("RamTip", head, (0, 3.1, 1.2))
    for n, s in (("L", -1), ("R", 1)):
        a = CMesh("Arm" + n); pr = [(0, -3.45), (.62, -3.35), (.95, -2.8), (.92, -2.2), (.68, -1.6), (.62, -.8), (.7, -.1), (.5, .4), (0, .6)]
        a.tint(a.lathe(pr, seg=12), lambda p: mix("#3a3d43", GUN, step01(-2.6, -1.2, p.z)))
        a.lathe([(.7, -2.0), (.9, -1.9), (.85, -1.3), (.68, -1.2)], seg=12, color="metal", smooth=False)
        for k in range(3): a.ball(.36, T(s * (-.5 + .5 * k), .72, -2.95, s=(.9, 1, 1)), seg=8, rings=6, color="metal")
        P = T(s * .15, 0, .1, ry=s * 24); a.lathe([(1.15, -.35), (1.22, -.1), (1.0, .55), (.5, .95), (0, 1.0)], P, seg=12, color="metal_light", smooth=False); a.lathe([(1.17, -.4), (1.32, -.25), (1.2, -.02)], P, seg=12, color=RUST, smooth=False)
        if HI: studs(a, [(1.2, -1), (1.2, 1)], .12, 12, .06, 1, .0, RUST, M=P); studs(a, [(.89, -3), (.89, 0)], -1.6, 9, .055, 1, .01, RUST)
        a.finish(body, (s * 2.45, 1.0, 2.75), (10, -s * 12, 0)); empty("Fist" + n, bpy.data.objects["Arm" + n], (0, .3, -3.3))
        l = CMesh("Leg" + n); l.tint(l.lathe([(0, -1.2), (.7, -1.15), (.78, -.6), (.8, .1), (0, .6)], seg=10), lambda p: dim("#2f333b", 1.0)); l.ball(1, T(0, .35, -1.22, s=(.85, 1.2, .46)), seg=12, rings=6, color="metal_dark"); l.ball(1, T(0, .85, -1.24, s=(.8, .85, .42)), seg=10, rings=6, color="metal", smooth=False)
        l.finish(None, (s * 1.15, 0, HIP - .02))
    empty("Top", body, (0, 0, 6)); export("boss/hulk")

# ---------------------------------------------------------------- Acid Broodmother, 6 m wide. She loves every one of them.
def broodmother():
    reset(); HIP = .9; m = CMesh("Body"); Q = mix("purple", "purple_dark", .3)
    bp = [(0, -.7), (1.6, -.62), (2.5, -.2), (2.95, .6), (2.95, 1.4), (2.6, 2.3), (1.9, 3.0), (1.0, 3.4), (0, 3.5)]
    fs = m.lathe(bp, T(0, -.5, 0, s=(1, 1.12, 1)), seg=22)
    m.tint(fs, lambda p: mix(mix("purple_dark", "purple", step01(-.4, 2.4, p.z)), mix("pink", "purple", .3), (1 - step01(.5, 2.1, math.hypot(p.x, (p.z - 1.0) * 1.2))) if p.y > 0 else 0))
    # Knitted shawl with a fringe.
    m.lathe([(1.55, 2.3), (1.95, 2.35), (1.75, 2.75), (1.3, 3.05)], T(0, .75, .1, rx=-14, s=(1, .95, 1)), seg=16, color="acid", smooth=False)
    for i in range(13): a = math.radians(360 * i / 13); m.lathe([(0, -.42), (.2, 0), (0, .12)], T(0, .75, .1, rx=-14) @ T(1.88 * math.cos(a), 1.8 * math.sin(a), 2.36), seg=5, color=dim("acid", .75), smooth=False)
    if HI:
        W = T(0, .75, .1, rx=-14, s=(1, .95, 1))
        for i, (rr, z) in enumerate(((1.78, 2.33), (1.95, 2.42), (1.9, 2.58), (1.76, 2.75), (1.55, 2.92))):  # it is knitted
            for j in range(30): a = 2 * math.pi * (j + .5 * (i % 2)) / 30; m.ball(.1, W @ T(rr * math.cos(a), rr * math.sin(a), z, rz=math.degrees(a), ry=35, s=(.55, 1.5, 1)), seg=8, rings=5, color=dim("acid", .82 + .2 * (j % 2)))
        rs = random.Random(9)
        for _ in range(46):  # freckles that glow a little when the light is right
            a = rs.uniform(-30, 210); z = rs.uniform(.2, 2.9)
            if 35 < a < 145: continue
            p = surf(bp, a, z, 1.12, .0) + Vector((0, -.5, 0)); m.ball(rs.uniform(.05, .15), Matrix.Translation(p) @ T(rz=a, s=(.3, 1, 1)), seg=8, rings=5, color=mix("purple_dark", "pink", rs.uniform(.1, .5)))
    f = Ink(m, bp, sy=1.12, out=.03, cy=-.5); f.stroke([(-.14, .5), (0, .4), (.14, .5)], .045, "purple_dark", sides=5)
    body = m.finish(loc=(0, 0, HIP))
    # Egg sacs: glowing jelly with someone asleep inside each.
    s = CMesh("Sacs"); rnd = random.Random(4)
    for i, (x, y, z, r) in enumerate(((-1.9, -1.7, 2.1, .95), (0, -2.4, 2.75, 1.15), (1.95, -1.6, 2.2, .9), (-1.0, -3.2, 1.3, .9), (1.15, -3.1, 1.35, .95), (-2.6, -.5, 1.0, .62), (2.65, -.4, 1.05, .6), (0, -1.1, 3.45, .7))):
        s.ball(r, T(x, y, z), seg=10, rings=7, color=mix("acid", "lime", .3), mat="M_glass"); s.lathe([(r * .75, -r * .8), (r * 1.03, -r * .42), (r * .98, -.3 * r)], T(x, y, z), seg=10, color="purple_dark", smooth=False)
        k = r * .8; d = Vector((x, y * .7 - .4, .15)).normalized(); M = Matrix.Translation((x, y, z - r * .52)) @ T(rz=math.degrees(math.atan2(d.y, d.x)) - 90)
        bpz = bean(1.7, .62, 0, rings=(0, .1, .3, .55, .8, .94, 1)); Mk = M @ Matrix.Scale(k, 4); s.lathe(bpz, Mk, seg=8, color="#6fc21a", mat="M_glow")
        fi = Ink(s, bpz, m=Mk, out=.03)
        for q in (-.2, .2): fi.ribbon(fi.arc(q, 1.2, .12, .08, 5), .035)
        fi.blob(0, .98, .06, .07, seg=6)
        if HI:  # what holds them on
            for j in range(6): a = 2 * math.pi * j / 6 + i; s.tube([(x + r * 1.02 * math.cos(a) * math.cos(u), y + r * 1.02 * math.sin(a) * math.cos(u), z + r * 1.02 * math.sin(u)) for u in (-.5, -.2, .05 + .15 * (j % 3))], .05 * r + .015, r_end=.012, sides=5, color=mix("purple_dark", "purple", .4))
    so = s.finish(body); empty("Spawn", body, (0, -3.6, .2))
    # Head: beehive hairdo, bow, long lashes, extra eyes.
    hp = [(0, -.7), (.9, -.62), (1.22, -.1), (1.25, .5), (1.12, 1.1), (.85, 1.6), (.45, 1.9), (0, 2.0)]
    h = CMesh("Head"); h.tint(h.lathe(hp, seg=18), lambda p: mix("purple", mix("purple", "white", .18), step01(-.5, 1.5, p.z)))
    for z, r in ((1.35, 1.12), (1.85, 1.05), (2.32, .86), (2.72, .6)): h.torus(r * .72, r * .42, T(0, -.18 - .06 * z, z, rx=8), seg=12, sides=6, color=mix("lime_dark", "acid", (z - 1.2) / 2.2))
    if HI:  # strands, pinned by somebody with eight hands
        for z, r in ((1.35, 1.12), (1.85, 1.05), (2.32, .86), (2.72, .6)):
            M = T(0, -.18 - .06 * z, z, rx=8); c0 = mix("lime_dark", "acid", (z - 1.2) / 2.2)
            for j in range(22): a = 2 * math.pi * j / 22; h.tube([M @ Vector((r * (.72 + .425 * math.cos(u)) * math.cos(a + u * .28), r * (.72 + .425 * math.cos(u)) * math.sin(a + u * .28), r * .425 * math.sin(u))) for u in (-1.0, -.4, .2, .8, 1.3)], .035, r_end=.02, sides=5, color=dim(c0, .72 if j % 2 else 1.3))
        for q in (-1, 1): h.tube([(q * .5, -.9, 2.5), (q * 1.25, -.2, 1.75)], .035, sides=6, color="gold"); h.ball(.09, T(q * 1.27, -.18, 1.73), seg=8, color="red")
    h.ball(.42, T(0, -.38, 3.05), seg=10, rings=6, color="acid")
    for q in (-1, 1): h.lathe([(0, 0), (.36, .5), (.3, .62), (0, .58)], T(.55, .75, 1.95, ry=q * 74 - 14, rx=-10), seg=6, color="red", smooth=False)
    h.ball(.17, T(.55, .78, 1.95), seg=8, rings=6, color="roof_dark"); f = Ink(h, hp, out=.02)
    f.band(-.46, .46, lambda x: -.02 + .5 * x * x, lambda x: -.28 + 1.55 * x * x, 8, "ink"); f.stroke([(x, -.02 + .5 * x * x) for x in (-.46, -.25, 0, .25, .46)], .055, "red", sides=5); f.stroke([(x, -.29 + 1.5 * x * x) for x in (-.46, -.25, 0, .25, .46)], .065, "red", sides=5)
    for x in (-.24, .24): f.fan(x, .0, [(-.075, .0), (0, -.17), (.075, .0)], "white", lift=.03)
    for x in (-.78, .78): f.blob(x, .12, .16, .1, "pink", seg=9, dome=.005)
    for q in (-1, 1):
        for i in range(3): a = f.at(q * (.62 + .1 * i), .98 - .05 * i, .05); h.tube([a, a + Vector((q * (.1 + .07 * i), .12, .19 - .05 * i))], .04, r_end=.012, sides=4, color="ink")
        h.torus(.1, .035, Matrix.Translation(f.at(q * 1.16, -.05, .02)) @ T(rx=0, ry=90), seg=8, sides=4, color="gold")
    head = h.finish(body, (0, 1.4, 3.2)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.03)
    for q in (-1, 1):
        fe.blob(q * .42, .66, .27, .3, "#c8f03a", seg=14, cut=.16, tilt=q * -8, dome=.06, mat="M_glow"); fe.blob(q * .40, .63, .12, .17, "ink", seg=10, lift=.07, dome=.02); fe.blob(q * .40 + .04, .71, .035, .045, "white", seg=6, lift=.1, dome=.005)
        for x, z, r in ((.82, 1.06, .1), (.3, 1.2, .085)): fe.blob(q * x, z, r, r, "#c8f03a", seg=8, dome=.04, mat="M_glow"); fe.blob(q * x, z, r * .4, r * .55, "ink", seg=6, lift=.045)
    e.finish(head); empty("Spit", head, (0, 1.6, -.1))
    for n, q in (("L", -1), ("R", 1)):
        a = CMesh("Arm" + n); a.tint(a.lathe([(0, -1.9), (.36, -1.82), (.46, -1.45), (.36, -1.0), (.3, -.4), (.34, 0), (0, .32)], seg=10), lambda p: mix("purple_dark", "purple", step01(-1.8, -.7, p.z)))
        for k in (-1, 0, 1): a.lathe([(.1, 0), (0, .34)], T(k * .2, .22, -1.78, rx=-150), seg=5, color="acid", smooth=False)
        a.torus(.34, .08, T(0, 0, -1.0), seg=10, sides=5, color="gold"); a.finish(body, (q * 1.9, 1.35, 2.25), (38, -q * 20, 0))
        l = CMesh("Leg" + n)
        for i, (x, y) in enumerate(((0, 1.55), (.75, .1), (.45, -1.6))):
            l.lathe([(0, -.65), (.42, -.6), (.44, -.1), (0, .3)], T(q * x, y, -.05), seg=8, color="purple_dark"); l.ball(1, T(q * x, y + .22, -.68, rz=-q * 14 * i, s=(.46, .66, .24)), seg=9, rings=5, color=dim("purple_dark", .8))
        l.finish(None, (q * 1.35, 0, HIP))
    empty("Top", body, (0, 0, 6)); export("boss/broodmother")

# ---------------------------------------------------------------- Tunnel Digger, 6 m: a mole who never clocked out
def burrower():
    reset(); HIP = 1.1; m = CMesh("Body"); FUR, FD, SKIN = "#7b5a4a", "#33231f", "#d99a86"
    bp = [(0, -.85), (1.5, -.78), (2.4, -.3), (2.85, .5), (2.92, 1.3), (2.72, 2.1), (2.2, 2.85), (1.4, 3.35), (0, 3.55)]
    belly = lambda p: (1 - step01(.75, 1.0, math.hypot(p.x / 1.75, (p.z - 1.05) / 1.5))) if p.y > 0 else 0
    fs = m.lathe(densify(bp, 14), seg=26); m.tint(fs, lambda p: mix(mix(FD, FUR, step01(-.6, 2.4, p.z)), mix(SKIN, "#f0cdb4", step01(-.2, 2, p.z)), belly(p)))
    rnd = random.Random(7)
    for i in range(34):  # tufts, combed down
        a = rnd.uniform(110, 430); z = rnd.uniform(.3, 2.9)
        if 40 < a % 360 < 140: continue
        p = surf(bp, a, z, 1, .02); q = math.radians(a); m.lathe([(0, -.42), (.17, -.05), (0, .14)], T(p.x, p.y, p.z, rz=a - 90, rx=-14), seg=5, color=dim(FUR, rnd.uniform(.6, 1.1)), smooth=False)
    if HI:
        fur(m, bp, 520, rnd, -.1, 3.1, .34, lambda p: mix(FD, FUR, step01(-.6, 2.4, p.z)), lambda a, z: math.hypot(prof_r(bp, z) * math.cos(math.radians(a)) / 2.0, (z - 1.05) / 1.75) < 1 and a < 180 or -.05 < z < .62)
        for s in (-1, 1): stitches(m, [Ink(m, bp).at(s * x, z, .1) for x, z in ((1.95, .7), (1.75, 1.2), (1.42, 2.1), (1.02, 2.8))], .1, .018, "cloth", 9); m.ball(.13, Matrix.Translation(Ink(m, bp).at(s * 1.9, .68, .12)), seg=9, color="brass")
        for a in range(0, 360, 18):
            if not 70 < a < 110: p = surf([(3.03, 0), (3.05, 1)], a, .3, 1, .02); m.ball(.05, Matrix.Translation(p), seg=7, rings=5, color="brass")
        for x in (-1.36, 1.36): m.torus(.34, .07, T(x, -2.75, 2.35, ry=90), seg=12, color=dim("cloth", .7)); m.torus(.15, .05, T(x, -2.75, 2.35, ry=90), seg=10, color=dim("cloth", .7))
    # Braces, a belt with a buckle, and what the shift needs on his back.
    f = Ink(m, bp, out=.07)
    for s in (-1, 1): f.ribbon([(s * 1.95, .35), (s * 1.75, 1.2), (s * 1.42, 2.1), (s * 1.0, 2.85)], .2, "leather")
    m.lathe([(2.72, .02), (3.0, .1), (3.05, .5), (2.86, .58)], seg=24, color="leather", smooth=False); m.box(.95, .22, .62, T(0, 2.92, .0), color="metal_light", bevel=.08); m.box(.5, .1, .28, T(0, 3.05, .17), color="metal_dark", bevel=.04)
    m.cyl(.62, 2.7, T(-1.35, -2.75, 2.35, ry=90), seg=10, color="cloth", bevel=.12)  # bed roll
    for x in (-.8, .8): m.torus(.64, .08, T(x, -2.75, 2.35, ry=90), seg=10, sides=4, color="leather")
    P = T(.2, -3.15, .1, ry=28); m.cyl(.13, 3.9, P, seg=6, color="wood"); m.tube([P @ Vector(q) for q in ((-1.15, 0, 3.0), (-.55, 0, 3.5), (0, 0, 3.65), (.55, 0, 3.5), (1.15, 0, 3.0))], .17, r_end=.05, sides=5, color="metal", smooth=False)
    body = m.finish(loc=(0, 0, HIP))
    hp = [(0, -.95), (1.25, -.85), (1.72, -.2), (1.72, .5), (1.45, 1.15), (.85, 1.6), (0, 1.75)]
    h = CMesh("Head"); h.tint(h.lathe(densify(hp, 9), seg=18), lambda p: mix(FD, FUR, step01(-1.1, .9, p.z)))
    S = T(0, 1.2, -.12, rx=-84); h.tint(h.lathe([(1.12, -.3), (1.02, .3), (.78, .85), (.52, 1.2), (0, 1.35)], S, seg=14), lambda p: mix(FUR, SKIN, step01(1.3, 2.3, p.y)))
    h.ball(.42, T(0, 2.62, .06, s=(1.2, .85, .95)), seg=12, rings=8, color="#ff7f98")
    for x in (-.15, .15): h.ball(.09, T(x, 2.95, .0), seg=6, rings=4, color="#5a1826")
    for x in (-.21, .21): h.box(.38, .16, .62, T(x, 1.95, -1.28, rx=-4), color="white", bevel=.05, taper=1.1)
    for s in (-1, 1):
        for i in range(3): h.tube([(s * .5, 2.2, -.1 - .1 * i), (s * 1.2, 2.35, .12 - .24 * i), (s * 1.75, 2.25, .1 - .36 * i)], .035, r_end=.012, sides=4, color="ink")
        h.ball(.42, T(s * 1.68, -.15, .3, s=(.4, .9, 1)), seg=9, rings=6, color=SKIN)
    # A helmet that has met the ceiling before.
    h.tint(h.lathe([(1.76, .66), (1.86, .7), (1.72, 1.15), (1.35, 1.65), (.75, 2.0), (0, 2.12)], seg=16, smooth=False), lambda p: mix("#8a3a22", "#b9552f", step01(.6, .9 + .2 * math.sin(p.x * 5 + p.y * 3), p.z)))
    h.lathe([(1.7, .6), (2.06, .62), (2.1, .74), (1.8, .8)], T(rx=-3), seg=18, color="#7c3220", smooth=False); h.tube([(0, y, z) for y, z in ((-1.72, .95), (-1.38, 1.62), (-.76, 2.02), (0, 2.14), (.76, 2.02), (1.3, 1.7))], .15, sides=5, color="#7c3220", smooth=False)
    if HI:
        fur(h, hp, 260, rnd, -.75, .6, .24, lambda p: mix(FD, FUR, step01(-1.1, .9, p.z)), lambda a, z: 28 < a < 152)
        studs(h, [(1.86, .5), (1.8, 1.1)], .9, 16, .055, 1, .0, "metal_light", skip=lambda a: 70 < a < 110); h.tube([(1.2, 1.2, 1.42), (1.35, .55, 1.6), (1.3, -.3, 1.62), (1.0, -1.1, 1.52)], .045, sides=6, color="black")
        for x, y, z in ((-1.05, .9, 1.55), (.9, -.8, 1.72)): h.ball(.22, T(x, y, z, s=(1, 1, .35)), seg=10, color="#7c3220")
    f = Ink(h, hp, out=.02)
    for s in (-1, 1): f.blob(s * 1.0, .22, .4, .34, "#150b0e", seg=12)
    head = h.finish(body, (0, .75, 3.05), (-4, 0, 0)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.06)
    for s in (-1, 1): fe.blob(s * .99, .21, .32, .27, "#ffd23f", cut=.28, tilt=s * 20, seg=11, dome=.06, mat="M_glow"); fe.blob(s * .95, .17, .09, .11, "ink", seg=7, lift=.08)
    e.finish(head)
    l = CMesh("Lamp"); L = T(rx=-80); l.lathe([(0, -.35), (.36, -.3), (.6, .1), (.66, .42), (.52, .44)], L, seg=14, color="metal_dark", smooth=False); l.lathe([(.55, .3), (.74, .34), (.74, .5), (.55, .5)], L, seg=14, color="metal_light", smooth=False); l.ball(.54, L @ T(0, 0, .34, s=(1, 1, .5)), seg=12, rings=6, color="#fff3b8", mat="M_glow")
    l.finish(head, (0, 1.72, 1.35)); empty("Snout", head, (0, 3.0, 0))
    for n, s in (("L", -1), ("R", 1)):
        a = CMesh("Arm" + n); a.tint(a.lathe([(0, -2.3), (.62, -2.2), (.82, -1.6), (.78, -.8), (.8, -.1), (.55, .45), (0, .62)], seg=12), lambda p: mix(FD, FUR, step01(-2.4, -.4, p.z)))
        a.lathe([(.8, -1.55), (.95, -1.45), (.93, -1.05), (.78, -.95)], seg=12, color="leather", smooth=False)
        a.ball(1, T(0, .25, -2.45, s=(1.12, .72, .95)), seg=12, rings=8, color=SKIN)
        if HI:
            ap = [(0, -2.3), (.62, -2.2), (.82, -1.6), (.78, -.8), (.8, -.1), (.55, .45), (0, .62)]; fur(a, ap, 150, rnd, -.95, .4, .28, lambda p: mix(FD, FUR, step01(-2.4, -.4, p.z)), lambda q, z: False); fur(a, ap, 60, rnd, -2.1, -1.6, .26, lambda p: mix(FD, FUR, .2), lambda q, z: False)
            stitches(a, [(math.cos(q) * .95, math.sin(q) * .95, -1.25) for q in [i * math.pi / 8 for i in range(17)]], .12, .018, "cloth", 18)
            for x in (-.5, 0, .5): a.ball(.3, T(x, .1, -3.0, s=(1, .9, .6)), seg=10, color=dim("#d99a86", .82))
        for k in range(5):  # shovels, really
            x = -.92 + .46 * k; w = 1 - .12 * abs(k - 2); a.horn([(x, .55, -2.7), (x * 1.15, .95, -3.2 * w - .3), (x * 1.22, 1.3, -3.75 * w - .2), (x * 1.2, 1.85, -4.5 * w - .1)], .36, .07, sides=6, color="#efe2c4")
        a.finish(body, (s * 2.55, .7, 2.25), (24, -s * 20, 0)); empty("Fist" + n, bpy.data.objects["Arm" + n], (0, .6, -3.2))
        g = CMesh("Leg" + n); g.tint(g.lathe([(0, -.75), (.78, -.7), (.85, -.2), (.8, .3), (0, .7)], seg=10), lambda p: lin(FD)); g.ball(1, T(0, .45, -.8, s=(.85, 1.35, .32)), seg=12, rings=6, color=SKIN)
        for x in (-.45, 0, .45): g.lathe([(.16, 0), (0, .5)], T(x, 1.55, -.82, rx=-95), seg=5, color="#efe2c4", smooth=False)
        g.finish(None, (s * 1.35, 0, HIP))
    empty("Top", body, (0, 0, 6)); export("boss/burrower")
def mound():
    """What shows of him while he is below."""
    reset(); m = CMesh("Mound"); rnd = random.Random(3); D, L = "#4a3226", "#8a6244"
    fs = m.lathe([(0, 1.25), (.7, 1.12), (1.5, .72), (2.3, .3), (3.1, -.1)][::-1], seg=20, smooth=False)
    for v in {v for f in fs for v in f.verts}: v.co += Vector((rnd.uniform(-.16, .16), rnd.uniform(-.16, .16), rnd.uniform(-.1, .14)))
    m.tint(fs, lambda p: dim(mix(D, L, step01(0, 1.2, p.z)), rnd.uniform(.85, 1.15)), True)
    for i in range(22): a = rnd.uniform(0, 6.283); r = rnd.uniform(.4, 2.8); m.rock(rnd.uniform(.16, .42), T(r * math.cos(a), r * math.sin(a), 1.12 * (1 - r / 3.0) + .05), seed=i, sub=1, rough=.4, color=mix(D, L, rnd.random()) if i % 4 else "stone")
    m.finish(); export("boss/mound")

# ---------------------------------------------------------------- Bomb Jester, 9 m: the circus left without him
def diamond(w, h): return [(w * q[0] * (1 - t) + w * n[0] * t, h * q[1] * (1 - t) + h * n[1] * t) for q, n in zip([(0, 1), (1, 0), (0, -1), (-1, 0)], [(1, 0), (0, -1), (-1, 0), (0, 1)]) for t in (0, .33, .67)]
def juggler():
    reset(); HIP = 2.75; A, B, INKY, GOLD = "#c9343c", "#2d56a8", "#1d2547", "#e0a73c"   # a court jester: red, blue and gold
    bp = [(0, -.55), (.95, -.48), (1.5, -.05), (1.72, .7), (1.68, 1.5), (1.48, 2.4), (1.2, 3.2), (.8, 3.75), (0, 3.95)]
    m = CMesh("Body"); fs = m.lathe(densify(bp, 12), seg=24, smooth=False)
    m.tint(fs, lambda p: dim(A if p.x < 0 else B, .78 + .22 * step01(-.4, 2.4, p.z)), True)
    for back in (0, 1):  # half red, half blue, with diamonds the other way round
        fb = Ink(m, bp, out=.03, m=Matrix.Rotation(math.pi * back, 4, "Z"))
        for x, z in ((.44, .85), (.44, 1.95), (.44, 2.95), (.95, 1.4), (.92, 2.45)):
            for q in (-1, 1): fb.fan(q * x, z, diamond(.27 if x < .9 else .24, .46), B if (q < 0) != bool(back) else A if z != 1.95 else GOLD, 0 if HI else .035, .012)
    if HI:
        for a in (90, 270): stitches(m, [surf(bp, a, .3 + .3 * i, 1, .02) for i in range(10)], .055, .015, GOLD, 16)
        for i in range(20): a = 18 * i; p = surf([(1.86, 0), (1.86, 1)], a, .26, 1, .02); m.ball(.045, Matrix.Translation(p), seg=7, rings=5, color="brass")
        m.box(.44, .12, .36, T(0, 1.86, .06), color="brass", bevel=.04)
    for z in (.55, 1.25, 1.95): m.ball(.17, T(0, prof_r(bp, z) + .06, z), seg=9, rings=6, color="brass")
    for i in range(10):  # a collar with points and bells
        a = 2 * math.pi * (i + .5) / 10; c = lambda q, z: (q * math.cos(a), q * math.sin(a), z); m.horn([c(.8, 3.2), c(1.32, 3.16), c(1.74, 2.92), c(1.96, 2.52)], .36, .06, sides=6, color=(A, GOLD)[i % 2] if math.cos(a) > 0 else (B, GOLD)[i % 2]); m.ball(.13, T(*c(1.98, 2.42)), seg=7, rings=5, color="brass")
    m.lathe([(1.66, .05), (1.86, .1), (1.86, .42), (1.7, .46)], seg=20, color="leather", smooth=False)
    M = T(1.2, 1.4, -.08, ry=16, rx=-10); m.cyl(.07, 1.5, M @ T(0, 0, .45), seg=7, color="wood"); m.ball(.27, M @ T(0, 0, 1.35), seg=10, rings=7, color="#cfe0a0")   # his little friend on a stick
    for q in (-1, 1): m.horn([M @ Vector((q * .06, 0, 1.5)), M @ Vector((q * .3, 0, 1.78)), M @ Vector((q * .5, 0, 1.6))], .19, .05, sides=6, color=A if q > 0 else B); m.ball(.08, M @ T(q * .52, 0, 1.52), seg=6, rings=5, color="brass"); m.ball(.045, M @ T(q * .1, .25, 1.4), seg=6, rings=5, color="black")
    for a in (160, 215, 270, 325):  # spare ones, just in case
        p = surf(bp, a, .1, 1, .36); m.ball(.4, Matrix.Translation(p), seg=10, rings=7, color="#23212b"); m.cyl(.14, .18, Matrix.Translation(p + Vector((0, 0, .34))), seg=6, color="brass")
    body = m.finish(loc=(0, 0, HIP))
    hp = [(0, -.75), (1.02, -.66), (1.4, -.1), (1.42, .55), (1.18, 1.2), (.68, 1.62), (0, 1.76)]; h = CMesh("Head")
    h.tint(h.lathe(densify(hp, 9), seg=20), lambda p: mix("#8fae6a", "#cfe0a0", step01(-.8, 1.2, p.z))); f = Ink(h, hp, out=.02)
    # The make-up of a jester, and a grin that knows something: open, crooked, no teeth.
    for q, c in ((-1, B), (1, A)): f.fan(q * .5, .5, diamond(.4, .78), c, .0 if HI else .03, .012)
    sm = lambda x: -.24 + .52 * x * x + .14 * x; lo = lambda x: -.5 + 1.17 * x * x + .14 * x
    f.band(-.62, .62, sm, lo, 12, "#6a2338", lift=.02 if HI else .05); f.blob(.02, -.42, .2, .075, "#ff8f9f", seg=10, lift=.045 if HI else .075, dome=.02)
    f.stroke([(-.76, .04), (-.68, -.03)] + [(x, sm(x)) for x in (-.6, -.4, -.2, 0, .2, .4, .6)] + [(.7, .1), (.76, .2)], .04, "#4a1a28", lift=.03 if HI else .05)
    for q in (-1, 1): f.blob(q * .98, -.12, .17, .12, "#ff9db0", seg=12, dome=.01); f.blob(q * .5, .55, .35, .4, "#fff6ea", seg=16, lift=.03 if HI else .055)
    if HI:
        for s in (-1, 1): h.torus(1.5, .05, T(0, 0, .86 if s < 0 else 1.2), seg=20, color="brass")
        for s, c in ((-1, A), (1, B)): stitches(h, [(s * 1.05, -.05, 3.02), (s * 1.6, -.02, 3.1), (s * 2.1, 0, 2.95)], .09, .018, GOLD, 7)
        for x, y in ((-2.72, .1), (2.72, .1), (0, -2.38)): h.torus(.27, .025, T(x, y, 1.4), seg=10, color="#8a6420"); h.ball(.05, T(x, y + .2, 1.24), seg=7, color="black")
    # Cap and bells.
    h.lathe([(1.36, .82), (1.52, .86), (1.52, 1.2), (1.3, 1.26)], seg=18, color="#fbf3e2", smooth=False)
    for back in (0, 1):
        fh = Ink(h, [(1.52, 0), (1.52, 2)], out=.02, m=Matrix.Rotation(math.pi * back, 4, "Z"))
        for q, k in ((-1.2, GOLD), (-.72, A), (-.24, B), (.24, A), (.72, B), (1.2, GOLD)): fh.fan(q, 1.03, diamond(.13, .15), k, 0 if HI else .03, .01)
    h.lathe([(1.34, 1.05), (1.18, 1.5), (.7, 1.9), (0, 2.0)], seg=16, color=INKY, smooth=False)
    for s, c in ((-1, B), (1, A)): h.horn([(s * .35, -.05, 1.45), (s * 1.05, -.05, 2.35), (s * 1.9, 0, 2.6), (s * 2.5, .05, 2.2), (s * 2.7, .1, 1.6)], .78, .16, sides=9, color=c); h.ball(.27, T(s * 2.72, .1, 1.4), seg=9, rings=6, color="brass")
    h.horn([(0, -.3, 1.5), (0, -1.2, 2.3), (0, -2.0, 2.2), (0, -2.35, 1.6)], .74, .15, sides=9, color=GOLD); h.ball(.27, T(0, -2.38, 1.4), seg=9, rings=6, color="brass")
    head = h.finish(body, (0, .25, 3.95)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.06)
    for s in (-1, 1): fe.blob(s * .5, .55, .27, .32, "#ffe9b8", seg=16, dome=.06, mat="M_glow"); fe.blob(s * .47, .53, .17, .22, "ink", seg=14, lift=.075, dome=.02); fe.blob(s * .47 + .06, .62, .055, .065, "white", seg=9, lift=.11, dome=.01); fe.blob(s * .47 - .05, .45, .028, .034, "white", seg=7, lift=.11, dome=.005)
    e.finish(head)
    for n, s in (("L", -1), ("R", 1)):
        c, d = (A, B) if s < 0 else (B, A)
        a = CMesh("Arm" + n); a.tint(a.lathe([(0, -1.95), (.36, -1.9), (.46, -1.2), (.58, -.4), (.5, .2), (0, .42)], seg=10, smooth=False), lambda p: lin(c)); a.ball(.62, T(0, 0, .02, s=(1, 1, .85)), seg=10, rings=6, color=d); a.finish(body, (s * 1.28, .1, 2.85), (14, -s * 26, 0))
        g = CMesh("Fore" + n); g.lathe([(0, -1.75), (.34, -1.7), (.4, -.9), (.36, 0), (0, .3)], seg=10, color=d, smooth=False); g.lathe([(.36, -1.5), (.62, -1.55), (.55, -1.25), (.38, -1.2)], seg=10, color="white", smooth=False)
        g.ball(.5, T(0, .05, -2.0, s=(1, .8, 1.05)), seg=10, rings=7, color="white")
        for k in range(3): g.ball(.19, T(-.26 + .26 * k, .2, -2.45, s=(.9, .9, 1.5)), seg=7, rings=5, color="white")
        g.ball(.19, T(-s * .5, .1, -1.95, s=(1.3, .9, 1)), seg=7, rings=5, color="white"); fo = g.finish(bpy.data.objects["Arm" + n], (0, 0, -1.8), (30, 0, 0)); empty("Fist" + n, fo, (0, .3, -2.5))
        l = CMesh("Leg" + n); fs = l.lathe(densify([(0, -2.55), (.42, -2.5), (.45, -1.2), (.62, 0), (0, .5)], 9), seg=10, smooth=False); l.tint(fs, lambda p: lin(d if int(math.floor(p.z * 2.6 + 20)) % 2 else c), True)
        l.ball(1, T(0, .4, -2.5, s=(.62, 1.15, .27)), seg=12, rings=6, color=INKY); l.horn([(0, 1.2, -2.5), (0, 1.75, -2.35), (0, 1.85, -1.9), (0, 1.5, -1.75)], .27, .1, sides=7, color=INKY); l.ball(.2, T(0, 1.4, -1.7), seg=8, rings=5, color="brass")
        l.finish(None, (s * .82, 0, HIP))
    empty("Top", body, (0, 0, 7)); export("boss/juggler")
def bomb():
    reset(); m = CMesh("Bomb"); m.ball(.72, seg=16, rings=10, color="#262430"); m.lathe([(.7, -.12), (.77, -.1), (.77, .1), (.7, .12)], seg=16, color="#ff3b3b", mat="M_glow", smooth=False)
    m.cyl(.27, .22, T(0, 0, .64), seg=9, color="brass"); m.tube([(0, 0, .82), (.06, 0, 1.0), (.2, 0, 1.12), (.36, 0, 1.12)], .06, sides=5, color="cloth"); m.ball(.13, T(.42, 0, 1.12), seg=7, rings=5, color="#fff0a0", mat="M_glow"); m.ball(.13, T(-.3, .42, .42, s=(1, 1, 1)), seg=7, rings=5, color="#8a879c")
    if HI: studs(m, [(.72, -1), (.72, 1)], .0, 12, .05, 1, .06, "brass"); m.torus(.27, .035, T(0, 0, .84), seg=10, color="#8a6420")
    m.finish(); export("boss/bomb")

def heart(r, up=1): return [(r * math.sin(t) ** 3, up * r * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 15) for t in (2 * math.pi * i / 18 for i in range(18))]
def suit(m, M, k, r, d=.04, c=None):
    """One of the four of a pack of cards, standing out toward +Y."""
    c = c or ("#d2303a" if k in "hd" else "#1f1a28"); f = M @ T(0, d, 0, rz=180)
    if k == "d": m.poly(diamond(r * .75, r * 1.1), d, f, color=c)
    if k in "hs": m.poly(heart(r, 1 if k == "h" else -1), d, f @ T(0, 0, r * .1), color=c)
    if k == "c": [m.cyl(r * .48, d, f @ T(a * r, d * .5, b * r, rx=90), seg=9, color=c) for a, b in ((0, .5), (-.5, -.15), (.5, -.15))]
    if k in "sc": m.poly([(0, r * .3), (r * .4, -r * 1.0), (-r * .4, -r * 1.0)], d, f, color=c)
DECK = "AKQJTH"  # ace of spades, king and queen of hearts, jack of spades, ten of diamonds, ace of hearts; then the back. As in tools/cards/atlas.py.
def card(m, M, k="A", s=1.0):
    """A real playing card on its lower edge, its face toward +Y."""
    m.box(.82 * s, .05 * s, 1.23 * s, M, color="#fbf6ea", bevel=.02 * s)
    for cell, y in ((DECK.index(k), .031), (6, -.031)):
        q = 1 if y > 0 else -1
        def make():
            v = [m.bm.verts.new((x * .4 * s, y * s, z * s)) for x, z in ((q, .015), (q, 1.215), (-q, 1.215), (-q, .015))]; m.bm.faces.new(v if q > 0 else v)
        fs = m._add(make, M, **m._kw({"mat": "M_card"}, False)); out = M.to_3x3() @ Vector((0, q, 0))
        for f in fs:
            f.normal_update()
            if f.normal.dot(out) < 0: bmesh.ops.reverse_faces(m.bm, faces=[f])
            back = M.inverted()
            for l in f.loops: p = back @ l.vert.co; u = .5 - q * p.x / (.8 * s); t = (p.z / s - .015) / 1.2; l[m.uv].uv = ((cell % 4 + u) / 4, 1 - (cell // 4 + 1 - t) / 2)
def chip(m, M, r=.4, c="#d2303a", h=.13):
    m.cyl(r, h, M, seg=16, color=c); m.cyl(r * .62, h * 1.12, M, seg=14, color="#fbf3e2")
    for i in range(6): m.box(r * .3, r * .16, h * 1.06, M @ T(r * .93 * math.cos(i * math.pi / 3), r * .93 * math.sin(i * math.pi / 3), 0, rz=60 * i + 90), color="#fbf3e2")
def visor(m, z, r, s=1.0, band="#fbf3e2", felt="#1f9a5b"):
    m.lathe([(r * .98, z - .12 * s), (r * 1.06, z - .1 * s), (r * 1.05, z + .16 * s), (r * .96, z + .18 * s)], seg=20, color=band, smooth=False)
    pts = [(r * 1.04 * math.sin(a), r * 1.04 * math.cos(a)) for a in (math.radians(q) for q in range(-78, 79, 12))]; out = [(r * 1.12 * math.sin(a), r * 1.04 * math.cos(a) + r * .82 * math.cos(a * 1.05) ** .7) for a in (math.radians(q) for q in range(78, -79, -12))]
    m.poly(pts + out, .1 * s, T(0, 0, z + .02 * s, rx=-100), color=felt)
def poker():
    reset(); HIP = 2.45; SHIRT, VEST, GOLD, FELT, RED = "#f6efe2", "#22303d", "#e0a73c", "#1f9a5b", "#d2303a"
    bp = [(0, -.6), (1.05, -.52), (1.62, -.05), (1.86, .7), (1.82, 1.5), (1.6, 2.35), (1.25, 3.1), (.82, 3.6), (0, 3.8)]
    m = CMesh("Body"); fs = m.lathe(densify(bp, 12), seg=28, smooth=False)
    # A waistcoat that leaves a wedge of the shirt.
    m.tint(fs, lambda p: dim(SHIRT if p.z > 2.95 else VEST, .8 + .2 * step01(-.4, 2.4, p.z)), True)
    f = Ink(m, bp, out=.03); cuts = [(.05, .16), (.7, .16), (1.3, .16), (1.7, .33), (2.1, .5), (2.5, .69), (2.8, .84), (3.0, .92)]
    for (z0, w0), (z1, w1) in zip(cuts, cuts[1:]): f.fan(0, 0, [(-w0, z0), (w0, z0), (w1, z1), (-w1, z1)], SHIRT, .0 if HI else .02, .0)
    for q in (-1, 1):
        f.stroke([(q * .16, .2), (q * .16, 1.3), (q * .5, 2.1), (q * .86, 2.85)], .05, GOLD)
        for z, k in ((.75, "h" if q < 0 else "s"), (1.75, "c" if q < 0 else "d")): p = Vector((q * 1.0, math.sqrt(prof_r(bp, z) ** 2 - 1.0), z)); suit(m, T(p.x, p.y, p.z, rz=-q * 33), k, .3, .05, None if k in "hd" else GOLD)
    for z in (.35, .85, 1.35): m.ball(.13, T(0, prof_r(bp, z) + .04, z), seg=9, rings=6, color="brass")
    for q in (-1, 1): m.lathe([(0, 0), (.36, .1), (.44, .62), (0, .7)], T(q * .06, 1.2, 2.98, ry=q * 90), seg=8, sy=.55, color=RED) if False else m.horn([(q * .08, 1.24, 2.98), (q * .4, 1.24, 3.02), (q * .74, 1.14, 3.04)], .13, .34, sides=8, color=RED)
    m.ball(.2, T(0, 1.3, 2.98), seg=9, rings=6, color="#a81f2a")
    m.tube([(-.95, 1.52, .95), (-.6, 1.86, .62), (-.15, 1.95, .55), (.0, 1.92, .85)], .045, sides=5, color="brass")   # the watch chain
    m.lathe([(1.76, .0), (1.98, .05), (1.98, .34), (1.82, .38)], seg=22, color="leather", smooth=False)
    for i, a in enumerate((25, 150, 205, 250, 290, 335)):   # his winnings, in stacks around the belt
        p = surf(bp, a, .12, 1, .42)
        for j in range(2 + (i * 5) % 3): chip(m, T(p.x, p.y, p.z + .15 * j, rz=17 * j), .38, (RED, "#2d56a8", FELT, "#1f1a28")[(i + j) % 4])
    chip(m, T(0, -1.86, 1.55, rx=90), .95, RED, .16); suit(m, T(0, -1.93, 1.55, rz=180), "s", .36, .06)
    body = m.finish(loc=(0, 0, HIP))
    hp = [(0, -.72), (1.0, -.64), (1.4, -.1), (1.44, .55), (1.22, 1.25), (.72, 1.72), (0, 1.88)]; h = CMesh("Head")
    h.tint(h.lathe(densify(hp, 9), seg=20), lambda p: mix("#7fa35c", "#c6d994", step01(-.8, 1.3, p.z))); f = Ink(h, hp, out=.02)
    # The poker face: a flat line that gives nothing away, but for one corner.
    f.stroke([(-.42, -.3), (-.15, -.32), (.15, -.31), (.4, -.24), (.54, -.1)], .055, "#3a4a24", lift=.02)
    for q in (-1, 1): f.blob(q * .98, -.05, .16, .11, "#ff9db0", seg=12, dome=.01)
    visor(h, 1.2, 1.24)
    pin = T(0, 0, 0, rz=40) @ T(0, 1.4, 1.36, rx=7)   # outside the band, on top of the brim, all in one plane
    for q, k in enumerate("HA"): card(h, pin @ T(.16 - .3 * q, .08 * q, .07, ry=11 - 19 * q), k, .92)
    h.box(.5, .07, .2, pin @ T(0, .16, .02), color=GOLD, bevel=.03)
    head = h.finish(body, (0, .22, 3.8)); e = CMesh("Eyes"); fe = Ink(e, hp, out=.1)
    # Dark glasses. What glows on them is what he would rather not show.
    for q in (-1, 1):
        fe.blob(q * .48, .56, .42, .34, "#17131f", seg=16, dome=.07, cut=.16); fe.blob(q * .48, .52, .26, .17, "#ffd65a", seg=14, lift=.08, dome=.03, mat="M_glow"); fe.blob(q * .48 - .13, .66, .07, .05, "white", seg=9, lift=.1, dome=.01)
        e.tube([(q * .86, 1.2, .6), (q * 1.22, .86, .62), (q * 1.45, .3, .64), (q * 1.47, -.1, .6)], .05, sides=5, color="#17131f")
    fe.stroke([(-.14, .66), (0, .7), (.14, .66)], .05, "#17131f", lift=.05); e.finish(head)
    for n, s in (("L", -1), ("R", 1)):
        a = CMesh("Arm" + n); a.lathe([(0, -1.9), (.4, -1.85), (.52, -1.2), (.64, -.4), (.55, .2), (0, .44)], seg=11, color=SHIRT, smooth=False); a.lathe([(.55, -1.0), (.64, -.98), (.66, -.74), (.58, -.72)], seg=11, color=RED, smooth=False); a.finish(body, (s * 1.4, .1, 2.65), (14, -s * 27, 0))
        g = CMesh("Fore" + n); g.lathe([(0, -1.6), (.38, -1.55), (.45, -.9), (.4, 0), (0, .3)], seg=11, color=SHIRT, smooth=False); g.lathe([(.4, -1.38), (.52, -1.42), (.5, -1.12), (.4, -1.08)], seg=11, color=VEST, smooth=False); g.ball(.09, T(s * .5, .1, -1.26), seg=7, rings=5, color="brass")
        g.ball(.54, T(0, .05, -1.95), seg=11, rings=8, color="#a9c178")
        if s < 0:   # the hand he holds, close to his chest
            for i, k in enumerate("TJQKA"): card(g, T(0, .68, -2.0, rx=-12) @ T((i - 2) * .3, .08 * i, -.06 * (i - 2) ** 2, ry=(i - 2) * 15) @ T(rz=180), k, 1.05)   # his own to look at: we get the backs. One plane, a gap between any two
        else: chip(g, T(0, .61, -1.95, rx=-90), .46, "#2d56a8", .13)
        fo = g.finish(bpy.data.objects["Arm" + n], (0, 0, -1.75), (34, 0, 0)); empty("Fist" + n, fo, (0, .3, -2.4))
        l = CMesh("Leg" + n); l.lathe(densify([(0, -2.2), (.52, -2.15), (.55, -1.0), (.72, 0), (0, .5)], 7), seg=11, color="#1d2833", smooth=False); l.ball(1, T(0, .34, -2.18, s=(.62, 1.0, .3)), seg=12, rings=6, color="#1f1a28"); l.ball(1, T(0, .72, -2.12, s=(.46, .5, .26)), seg=10, rings=6, color="#fbf3e2")
        l.finish(None, (s * .88, 0, HIP))
    empty("Top", body, (0, 0, 6.6)); export("boss/poker")
def pokerkit():
    """What makes an ordinary little one his: a visor and a card to hide behind. Feet at 0, 1.7 m tall, drawn over the body."""
    reset(); m = CMesh("Kit"); visor(m, 1.42, .42, .32); card(m, T(0, .56, .1), "K", .84); card(m, T(0, -.54, .1), "A", .84)
    for q in (-1, 1): m.tube([(q * .26, .5, 1.04), (q * .42, .2, 1.2), (q * .42, -.2, 1.2), (q * .26, -.48, 1.04)], .035, sides=5, color="leather")
    m.finish(); export("boss/pokerkit")
def pokercard():
    reset(); m = CMesh("Card"); card(m, T(0, 0, -.98), "A", 1.6); m.finish(); export("boss/pokercard")
def counts(): print("NOTE", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH"})
def sheet_boss(items, out, cell, size=(1600, 900), pitch=6, tall=.42, open_ribs=0):
    reset(); n = len(items)
    for i, (g, yaw) in enumerate(items):
        piv = empty("p%d" % i, loc=((i - (n - 1) / 2) * cell, 0, 0))
        for o in load_glb(g):
            if o.parent is None: o.parent = piv
            if open_ribs and i % 2 and o.name.startswith("Rib"): o.rotation_mode = "XYZ"; o.rotation_euler.z += math.radians(open_ribs * (1 if "RibL" in o.name else -1))
        piv.rotation_euler = (0, 0, math.radians(180 + yaw))
    fix_mats(); studio(size, max(n * cell, cell * size[0] / size[1]) * 1.0, (0, 0, cell * tall), pitch, dist=200); bpy.context.scene.render.filepath = out; bpy.ops.render.render(write_still=True)

ALL = dict(hulk=hulk, broodmother=broodmother, burrower=burrower, juggler=juggler, dreadnought=dreadnought, colossus=colossus, mound=mound, bomb=bomb, poker=poker, pokerkit=pokerkit, pokercard=pokercard)
CELL = dict(hulk=9.5, broodmother=8.5, burrower=9, juggler=11, mound=7, bomb=2.2, poker=10, pokerkit=2.6, pokercard=3, dreadnought=14, colossus=37)
def main(names=None):
    for k in (names or ALL): ALL[k](); n = 3; sheet_boss([("boss/" + k, y) for y in (28, -20, 150)], os.path.join(ROOT, "shots", "char_%s.png" % k), CELL[k], (1800, 900 if k in ("hulk", "broodmother", "burrower", "juggler", "poker") else 760), open_ribs=95 if k == "colossus" else 0)
if __name__ == "__main__": main([a for a in argv() if a in ALL])
