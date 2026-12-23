"""The friendly beans: player, first-person hand, barracks soldiers, drones, emote symbols."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from char_kit import *

FACES = ("happy", "excited", "surprised", "winking", "smug", "sad", "angry", "confused", "sleepy", "dizzy")
SKIN = "#f9d29c"

def spiral(x, z, r, turns=2.1, n=20, sgn=1):
    return [(x + sgn * r * (i / n) * math.cos(i / n * turns * 2 * math.pi), z + r * (i / n) * math.sin(i / n * turns * 2 * math.pi)) for i in range(n + 1)]

def draw_face(f, name, ez, mz, k=1.0, hi=True):
    """Ten expressions straight from image.png. ez/mz are eye and mouth heights, k scales everything."""
    sd = 6 if hi else 4; w = .0165 * k; ex = .155 * k; seg = 16 if hi else 10
    S = lambda pts, ww=w, c="ink": f.stroke([(x * k, z * k + 0) for x, z in pts], ww, c, sides=sd)
    A = lambda x, z, ww, d, n=7: S([(p[0] / k, p[1] / k) for p in f.arc(x, z, ww, d, n)])
    def dot(x, z, ew=.069, eh=.079, **q):
        f.blob(x, z, ew * k, eh * k, seg=seg, dome=.016 * k, **q)
    def shine(x, z): f.blob(x + .022 * k, z + .03 * k, .017 * k, .02 * k, "white", seg=7, lift=.02 * k, dome=.003)
    def raw(pts, sharp=False): f.stroke(pts, w, "ink", sides=sd, sharp=sharp)
    def mouth(x, z, ww, h, tongue=True, top=0.0):
        f.band(x - ww, x + ww, lambda q: z + top * ((q - x) / ww) ** 2, lambda q: z - h * math.sqrt(max(0, 1 - ((q - x) / ww) ** 2)) + top * ((q - x) / ww) ** 2, 8, "ink", lift=.002)
        if tongue: f.blob(x, z - h * .66, ww * .56, h * .3, "mouth", seg=9, lift=.008 * k, dome=.006 * k)
    L, R = -ex, ex
    if name == "happy": dot(L, ez); dot(R, ez + .014 * k); shine(L, ez); shine(R, ez + .014 * k); raw(f.arc(0, mz + .02 * k, .074 * k, .055 * k))
    elif name == "excited":
        raw([(L - .06 * k, ez + .05 * k), (L + .055 * k, ez), (L - .05 * k, ez - .05 * k)], True); raw([(R + .06 * k, ez + .06 * k), (R - .055 * k, ez + .01 * k), (R + .05 * k, ez - .04 * k)], True)
        mouth(0, mz + .035 * k, .085 * k, .10 * k, top=.012 * k); raw([(-.085 * k, mz + .047 * k), (0, mz + .035 * k), (.085 * k, mz + .047 * k)])
    elif name == "surprised": dot(L, ez, .074, .085); dot(R, ez + .03 * k, .07, .082); shine(L, ez); shine(R, ez + .03 * k); f.blob(0, mz - .01 * k, .042 * k, .052 * k, seg=seg)
    elif name == "winking":
        dot(L, ez); shine(L, ez); raw([(R + .06 * k, ez + .06 * k), (R - .055 * k, ez + .01 * k), (R + .05 * k, ez - .04 * k)], True); raw(f.arc(0, mz + .02 * k, .074 * k, .055 * k))
    elif name == "smug":
        for x, t in ((L, -7), (R, 7)):
            dot(x, ez, .072, .07, cut=.45, tilt=t); raw([(x - .082 * k, ez + (.007 - .082 * math.tan(math.radians(t))) * k), (x + .082 * k, ez + (.007 + .082 * math.tan(math.radians(t))) * k)])
        raw([(-.055 * k, mz + .012 * k), (-.02 * k, mz - .012 * k), (.025 * k, mz - .01 * k), (.075 * k, mz + .032 * k)])
    elif name == "sad":
        for x, t in ((L, 24), (R, -24)):
            dot(x, ez, .07, .076, cut=.32, tilt=t); q = math.tan(math.radians(t)); raw([(x - .078 * k, ez + (.027 - .078 * q) * k), (x + .078 * k, ez + (.027 + .078 * q) * k)])
        raw(f.arc(0, mz - .035 * k, .07 * k, -.05 * k))
    elif name == "angry":
        for x, t in ((L, -24), (R, 24)):
            dot(x, ez, .072, .078, cut=.34, tilt=t); q = math.tan(math.radians(t)); raw([(x - .082 * k, ez + (.025 - .082 * q) * k), (x + .082 * k, ez + (.025 + .082 * q) * k)])
        raw(f.arc(0, mz - .035 * k, .062 * k, -.045 * k))
    elif name == "confused": dot(L, ez - .01 * k); dot(R, ez + .045 * k, .062, .074); shine(L, ez - .01 * k); shine(R, ez + .045 * k); raw([(-.03 * k, mz - .022 * k), (.005 * k, mz + .002 * k), (.03 * k, mz + .008 * k), (.052 * k, mz + .004 * k)])
    elif name == "sleepy":
        raw(f.arc(L, ez + .01 * k, .068 * k, .045 * k)); raw(f.arc(R, ez + .035 * k, .062 * k, .042 * k)); f.blob(0, mz - .01 * k, .052 * k, .058 * k, seg=seg); f.blob(0, mz - .043 * k, .032 * k, .018 * k, "mouth", seg=8, lift=.012 * k, dome=.004)
    elif name == "dizzy":
        for x, z, s in ((L, ez, 1), (R, ez + .02 * k, -1)): f.stroke(spiral(x, z, .078 * k, n=22 if hi else 13, sgn=s), .0105 * k, "ink", sides=sd)
        raw([(-.09 * k, mz - .02 * k), (-.055 * k, mz + .012 * k), (-.018 * k, mz - .015 * k), (.02 * k, mz + .014 * k), (.055 * k, mz - .012 * k), (.09 * k, mz + .014 * k)], True)

def faces(parent, prof, ez, mz, k=1.0, hi=True, mx=Matrix()):
    for n in FACES:
        m = CMesh("Face_" + n); f = Ink(m, prof, out=.007, m=mx); f.flip = -1; draw_face(f, n, ez, mz, k, hi); m.finish(parent)

def skin(p, h): return mix(mix(SKIN, "bean_dark", .45), SKIN, step01(0.05, .55 * h, p.z))

def body(h, r, base, seg=30, color=None, hi=True):
    m = CMesh("Body"); pr = pill(h, r, base, hi)
    m.tint(m.lathe(pr, seg=seg), color or (lambda p: skin(p, h))); return m, pr

def hand(name, s, loc, thick=.105, length=.2, rot=(0, 0, 0), color=SKIN, seg=14):
    """Stubby arm, pivot at the shoulder, hanging along -Z."""
    m = CMesh(name); pts = [(0, -length * 1.02), (thick * .62, -length * .95), (thick * .98, -length * .7), (thick, -length * .42), (thick * .74, -length * .05), (thick * .42, .05), (0, .075)]
    m.tint(m.lathe(pts, T(s=(1, 1.15, 1)), seg=seg), lambda p: mix("bean_dark", color, .55 + .45 * step01(-length, -length * .2, p.z))); return m.finish(loc=loc, rot=rot)

def foot(name, s, x, w=.135, l=.185, h=.085, color=SKIN, seg=14):
    m = CMesh(name); pts = [(0, 0), (.8, .02), (.98, .25), (1.0, .5), (.85, 1.15), (.5, 1.7), (0, 1.9)]
    m.tint(m.lathe(pts, T(0, l * .3, -h, s=(w, l, h)), seg=seg), lambda p: mix("bean_dark", color, .45 + .55 * step01(-h, h * .6, p.z))); return m.finish(loc=(s * x, 0, h), rot=(0, 0, -s * 10))

def scarf(parent, pr, z, color="red", dark="roof_dark", seg=22, r=.06, tail=.42):
    m = CMesh("Scarf"); R = prof_r(pr, z)
    m.torus(R * 1.0, r, T(0, 0, z, rx=-3, s=(1, 1, 1.15)), seg=seg, sides=8, color=color); m.torus(R * .985, r * .82, T(0, 0, z - r * 1.25, rx=3, ry=3), seg=seg, sides=7, color=dark)
    m.ball(r * 1.35, T(R * .72, -R * .72, z - .02, s=(1, 1, 1.1)), seg=8, rings=6, color=color)
    for a, l, c in ((12, tail, color), (62, tail * .8, dark)):
        q = math.radians(a); d = Vector((math.sin(q) * .75, -math.cos(q), 0)); s0 = Vector((R * .72, -R * .72, z - .03)); n = 4; sd = Vector((d.y, -d.x, 0)) * -1
        P0 = [s0 + d * (l * i / n) + Vector((0, 0, -.17 * (i / n) ** .7 + .06 * math.sin(i * 1.7))) for i in range(n + 1)]
        def make():
            rows = [[m.bm.verts.new(p + Vector((0, 0, 1)) * (w * e) + sd * o) for e, o in ((-1, -.014), (1, -.014), (1, .014), (-1, .014))] for p, w in zip(P0, (.055, .09, .11, .125, .12))]
            for a0, b0 in zip(rows, rows[1:]):
                for j in range(4): m.bm.faces.new((a0[j], a0[(j + 1) % 4], b0[(j + 1) % 4], b0[j]))
            m.bm.faces.new(rows[-1])
        fs = m._add(make, Matrix(), **m._kw({"color": c}, True)); bmesh.ops.recalc_face_normals(m.bm, faces=fs)
    return m.finish(parent)

def player():
    reset(); H, R, B = 1.62, .46, .08; m, pr = body(H, R, B); f = Ink(m, pr)
    for x in (-.27, .275): f.blob(x, 1.17, .05, .03, mix(SKIN, "pink", .55), seg=10, dome=.002, lift=-.004)
    b = m.finish(); faces(b, pr, 1.31, 1.155, 1.0); scarf(b, pr, .90)
    for n, s in (("HandL", -1), ("HandR", 1)): hand(n, s, (s * .425, 0, .86), thick=.112, length=.33, rot=(0, -s * 17, 0))
    for n, s in (("FootL", -1), ("FootR", 1)): foot(n, s, .205)
    empty("WeaponMount", b, (.24, .5, .74)); empty("Top", b, (0, 0, 1.9)); export("characters/player")

def fp_hand():
    reset(); m = CMesh("Hand")
    # A plain ball, no thumb. Fine enough to stay round right in front of the camera.
    fs = m.ball(.11, T(0, 0, 0), seg=32, rings=20)
    m.tint(fs, lambda p: mix(mix(SKIN, "bean_dark", .55), SKIN, step01(-.1, .05, p.z)))
    m.finish(); export("characters/hand")

# ---------------------------------------------------------------- soldiers
def soldier(kind):
    reset(); H, R, B = 1.36, .41, .08; pal = dict(rifle="blue", breacher="blue_dark", rocketeer="blue")[kind]
    def col(p): return skin(p, H)
    m, pr = body(H, R, B, seg=18, color=col, hi=False)
    vest = [(0, .085)] + [(prof_r(pr, z) + .022, z) for z in (.11, .2, .33, .47, .62, .74)] + [(prof_r(pr, .76) - .01, .765)]
    vest[1] = (prof_r(pr, .11) + .01, .10)
    m.tint(m.lathe(vest, seg=18), lambda p: mix(dim(pal, .55), pal, step01(.1, .6, p.z)))
    m.torus(prof_r(pr, .42) + .02, .032, T(0, 0, .42), seg=18, sides=5, color="leather"); m.box(.11, .05, .1, T(0, R + .015, .37), color="brass", bevel=.012)
    for x in (-.2, .2): m.box(.13, .08, .12, T(x, .36, .34, rz=-x * 130), color="leather", bevel=.02)
    # Helmet: too big, tipped back, with a chin strap and unit badge.
    M = T(0, -.015, 1.17, rx=7); hp = [(.385, -.02), (.42, .0), (.41, .035), (.345, .05), (.335, .13), (.28, .23), (.16, .30), (0, .32)]
    m.lathe(hp, M, seg=18, color=pal, shade=.25); m.lathe([(.31, .05), (.385, -.02)], M, seg=18, color="blue_dark")
    m.lathe([(.347, .055), (.362, .07), (.345, .10)], M, seg=18, color="white")
    if kind == "rifle": m.box(.035, .22, .09, M @ T(0, -.02, .27), color="white", bevel=.015)
    if kind == "breacher": m.box(.5, .05, .15, M @ T(0, .325, .06, rx=-12), color="metal_dark", bevel=.02); m.box(.42, .03, .09, M @ T(0, .35, .085, rx=-12), color="cyan", bevel=.01)
    if kind == "rocketeer":
        for x in (-.12, .12): m.cyl(.075, .06, M @ T(x, .30, .13, rx=-68), seg=10, color="brass"); m.cyl(.055, .07, M @ T(x, .30, .13, rx=-68), seg=10, color="cyan")
        for i, x in enumerate((-.13, .02, .16)): m.cyl(.065, .34, T(x, -.42, .42 + .04 * i, rx=6), seg=8, color="orange"); m.lathe([(.065, 0), (0, .13)], T(x, -.455, .76 + .04 * i, rx=6), seg=8, color="red")
        m.box(.48, .2, .3, T(0, -.42, .33), color="leather", bevel=.04)
    b = m.finish(); faces(b, pr, 1.045, .915, .88, hi=False)
    for n, s in (("FootL", -1), ("FootR", 1)): foot(n, s, .18, w=.13, l=.18, h=.085, color="leather", seg=10)
    # Rest pose already holds the weapon; hands still pivot at the shoulder.
    pose = dict(rifle=((66, 0, -46), (64, 0, 6)), breacher=((62, 0, -4), (62, 0, 4)), rocketeer=((70, -30, 0), (140, 0, -8)))[kind]
    for (n, s), r in zip((("HandL", -1), ("HandR", 1)), pose): hand(n, s, (s * .375, .02, .74), thick=.1, length=dict(rifle=.44, breacher=.38, rocketeer=.36)[kind], rot=r, seg=10)
    g = CMesh("Gun"); mk = dict(mat="M_metal")
    if kind == "rifle":
        g.box(.09, .42, .13, T(0, .04, -.02), color="blue_dark", bevel=.025); g.box(.075, .2, .15, T(0, -.24, -.08, rx=8), color="wood", bevel=.025)
        g.cyl(.036, .34, T(0, .22, .055, rx=-90), seg=8, color="gun", **mk); g.cyl(.055, .1, T(0, .5, .055, rx=-90), seg=8, color="metal_dark", **mk)
        g.box(.06, .09, .2, T(0, .1, -.2, rx=-10), color="yellow", bevel=.015); g.box(.035, .14, .06, T(0, .02, .11), color="gun", bevel=.012); loc, mz = (.31, .43, .60), (0, .61, .055)
    elif kind == "breacher":
        g.box(.1, .3, .13, T(0, -.02, -.03), color="gun", bevel=.025, **mk); g.box(.075, .16, .13, T(0, -.2, -.09, rx=12), color="wood", bevel=.025)
        for x in (-.036, .036): g.cyl(.04, .3, T(x, .12, .045, rx=-90), seg=8, color="metal", **mk)
        g.box(.13, .13, .09, T(0, .2, -.035), color="wood_light", bevel=.025); loc, mz = (.36, .38, .60), (0, .43, .045)
    else:
        g.cyl(.105, .82, T(0, -.42, 0, rx=-90), seg=12, color="leaf_dark"); g.lathe([(.105, 0), (.16, .1), (.17, .14), (.13, .13), (.08, .04)], T(0, .38, 0, rx=-90), seg=12, color="metal_dark", smooth=False)
        g.lathe([(.1, 0), (.17, .14), (.12, .13), (.08, .02)], T(0, -.4, 0, rx=90), seg=12, color="metal_dark", smooth=False)
        for y in (-.18, .16): g.cyl(.115, .06, T(0, y, 0, rx=-90), seg=12, color="yellow")
        g.lathe([(.1, 0), (.085, .1), (0, .2)], T(0, .42, 0, rx=-90), seg=10, color="red"); g.box(.05, .06, .15, T(0, .06, -.23), color="wood", bevel=.015); g.box(.05, .09, .09, T(-.12, .12, .05), color="gun", bevel=.015); loc, mz = (.53, .10, 1.03), (0, .66, 0)
    gun = g.finish(loc=loc); empty("Muzzle", gun, mz)
    if kind == "breacher":  # Riot shield with a window, dents and a painted smile.
        s = CMesh("Shield"); n = 6; W, Hh = .33, 1.0
        def make():
            rows = []
            for j, (z, k) in enumerate(((0, .82), (.06, 1), (Hh - .08, 1), (Hh, .8))):
                rows.append([s.bm.verts.new((W * k * (2 * i / n - 1), -.16 * (2 * i / n - 1) ** 2, z)) for i in range(n + 1)])
            for a, c in zip(rows, rows[1:]):
                for i in range(n): s.bm.faces.new((a[i + 1], a[i], c[i], c[i + 1]))
        fs = s._add(make, Matrix(), color="blue", part=0, emit=0, mat="M_vcol", smooth=True, shade=.3)
        r = bmesh.ops.solidify(s.bm, geom=fs, thickness=.045)
        for f in s.bm.faces: f.smooth = False
        s.bm.normal_update(); bmesh.ops.recalc_face_normals(s.bm, faces=s.bm.faces[:])
        for f in s.bm.faces:
            for l in f.loops:
                if l[s.col][3] == 0 or sum(l[s.col][:3]) == 0: l[s.col] = lin("blue_dark")
                l[s.uv].uv = (.03, 1)
        s.box(.42, .05, .17, T(0, .005, .73), color="ink", bevel=.015); s.box(.36, .05, .115, T(0, .02, .757), color="cyan", bevel=.012)
        q = lambda x, z: Vector((x, .012 - .16 * (x / W) ** 2, z))
        for x in (-.1, .1): s.ball(.038, T(x, q(x, 0).y, .53, s=(1, .5, 1.2)), seg=10, rings=6, color="white")
        s.tube([q(x, .38 + 2.6 * x * x) for x in (-.14, -.07, 0, .07, .14)], .02, sides=5, color="white")
        for z in (.05, .9):
            for x in (-.25, .25): s.ball(.026, T(x, q(x, 0).y, z), seg=6, rings=4, color="metal_light")
        s.finish(loc=(-.34, .50, .15), rot=(0, 0, 14))
    empty("Top", b, (0, 0, 1.6)); export("characters/soldier_" + kind)

# ---------------------------------------------------------------- drones
def rotor(name, parent, loc, r, c):
    m = CMesh(name); m.lathe([(0, -.02), (.045, -.02), (.04, .05), (0, .065)], seg=8, color="gun")
    for i in range(3): m.box(r, .085, .016, T(rz=120 * i) @ T(r * .52, 0, .015, rx=16), color=c, bevel=.007)
    return m.finish(parent, loc)

def drone_scavenger():
    reset(); m = CMesh("Body"); pr = bean(.44, .3, -.22, belly=1.0, head=1.12)
    m.tint(m.lathe(pr, T(s=(1, 1.15, 1)), seg=18), lambda p: mix("amber", "yellow", step01(-.2, .1, p.z)))
    m.torus(.3, .032, T(0, 0, -.075, s=(1, 1.15, 1)), seg=18, sides=5, color="gun")
    # One huge curious eye and a cheeky grin.
    m.cyl(.155, .07, T(0, .27, .055, rx=-84), seg=16, color="gun", bevel=.015); m.ball(.13, T(0, .325, .06, rx=-84, s=(1, 1, .35)), seg=16, rings=8, color="white")
    m.ball(.075, T(.012, .36, .062, rx=-84, s=(1, 1, .3)), seg=12, rings=6, color="ink"); m.ball(.022, T(.04, .385, .095), seg=8, rings=5, color="white")
    f = Ink(m, pr, sy=1.15, out=.004); f.stroke(f.arc(.0, -.105, .1, .035, 7), .013, sides=5)
    for s in (-1, 1): m.tube([(s * .22, -.02, .1), (s * .36, -.02, .19), (s * .5, -.02, .2)], .035, sides=6, color="amber_dark"); m.torus(.215, .022, T(s * .5, -.02, .235), seg=16, sides=5, color="gun")
    m.tube([(0, -.3, .0), (0, -.46, .06), (0, -.56, .2)], .04, r_end=.02, sides=6, color="amber_dark"); m.box(.03, .16, .17, T(0, -.55, .14), color="red", bevel=.012)
    m.tube([(.1, -.1, .2), (.12, -.13, .38)], .011, sides=4, color="gun"); b = m.finish()
    g = CMesh("Glow"); g.ball(.034, T(.12, -.13, .4), seg=8, rings=6, color="red", mat="M_glow"); g.finish(b)
    rotor("Spin", b, (-.5, -.02, .235), .19, "white"); rotor("Spin2", b, (.5, -.02, .235), .19, "white")
    c = CMesh("Claw"); c.cyl(.028, .16, T(0, 0, -.16), seg=6, color="gun"); c.ball(.055, T(0, 0, -.17), seg=8, rings=6, color="metal_dark")
    for i in range(3): c.tube([(0, .03, -.18), (0, .12, -.22), (0, .125, -.31), (0, .05, -.37)], .026, T(rz=120 * i + 60), r_end=.014, sides=5, color="metal_light")
    c.finish(b, (0, 0, -.2)); empty("Carry", b, (0, 0, -.6)); export("characters/drone_scavenger")

def drone_repair():
    reset(); m = CMesh("Body"); pr = bean(.5, .29, -.25)
    m.tint(m.lathe(pr, seg=18), lambda p: mix("cloth", "white", step01(-.2, .15, p.z)))
    m.lathe([(prof_r(pr, z) + e, z) for z, e in ((-.135, .0), (-.12, .02), (-.03, .02), (-.015, .0))], seg=18, color="leaf")
    f = Ink(m, pr, out=.006)  # caring eyes, soft smile, green cross
    for x in (-.095, .1): f.blob(x, .10, .046, .055, seg=12); f.blob(x + .015, .122, .013, .015, "white", seg=6, lift=.016, dome=.002)
    f.stroke(f.arc(0, .035, .05, .03, 7), .011, sides=5)
    for w, h in ((.03, .085), (.085, .03)): m.box(w * 2, .02, h * 2, T(0, prof_r(pr, -.08) + .022, -.075 - h), color="white", bevel=.006)
    m.lathe([(.18, .16), (.2, .175), (.15, .245), (0, .285)], seg=16, color="leaf")
    m.tube([(0, 0, .26), (0, 0, .36)], .03, sides=6, color="gun")
    for s in (-1, 1): m.tube([(s * .15, 0, .2), (s * .34, 0, .27), (s * .43, 0, .27)], .032, sides=6, color="leaf_dark"); m.torus(.19, .024, T(s * .45, 0, .3), seg=16, sides=5, color="leaf")
    m.box(.2, .12, .22, T(0, -.31, -.14), color="leaf_dark", bevel=.03)
    b = m.finish(); g = CMesh("Glow"); g.ball(.04, T(0, 0, .39), seg=8, rings=6, color="lime", mat="M_glow"); g.finish(b)
    rotor("Spin", b, (-.45, 0, .3), .165, "leaf_light"); rotor("Spin2", b, (.45, 0, .3), .165, "leaf_light")
    w = CMesh("Wrench"); w.tube([(0, 0, 0), (.05, .1, -.05), (.05, .22, -.02)], .034, sides=6, color="leaf_dark"); w.ball(.05, T(.05, .22, -.02), seg=8, rings=6, color="gun")
    M = T(.05, .24, -.02, rx=-62); w.box(.05, .035, .24, M, color="metal_light", bevel=.01, mat="M_metal")
    w.poly([(-.035, .2), (.035, .2), (.09, .27), (.085, .38), (.035, .36), (.035, .30), (-.035, .30), (-.035, .36), (-.085, .38), (-.09, .27)], .05, M @ T(0, -.025, 0), color="metal_light", mat="M_metal")
    w.finish(b, (.3, .02, -.06), rot=(0, 0, -25)); empty("Tip", w_obj("Wrench"), (.05, .55, .13)); export("characters/drone_repair")
def w_obj(n): return bpy.data.objects[n]

# ---------------------------------------------------------------- emotes, about 0.35 m, centred on the origin
def emote(name):
    reset(); m = CMesh("Emote"); g = dict(mat="M_glow"); Y = "#e8a81c"
    def bang(x, z, rot, h=.2, w=.05, dot=True):
        M = T(x, 0, z, ry=rot); m.box(w * 1.1, .05, h, M @ T(0, 0, .02), color=Y, bevel=.018, seg=2, taper=1.7, **g)
        if dot: m.ball(.036, M @ T(0, 0, -.045), seg=10, rings=7, color=Y, **g)
    def star(x, z, r0, r1, n, M=Matrix(), d=.04, rot=0): m.poly([((r0 if i % 2 == 0 else r1) * math.sin(math.pi * i / n + rot), (r0 if i % 2 == 0 else r1) * math.cos(math.pi * i / n + rot)) for i in range(2 * n)][::-1], d, M @ T(x, -d / 2, z), color=Y, **g)
    if name == "excited": bang(-.08, -.06, 14, .2, .055, False); bang(.05, -.13, 58, .17, .05, False)
    elif name == "surprised": bang(-.07, -.06, 8, .22); bang(.08, -.1, 32, .19, .045)
    elif name == "smug":
        star(0, 0, .2, .05, 4, d=.05)
    elif name == "angry":
        for i in range(4):
            M = T(ry=90 * i + 12); m.tube([M @ Vector(p) for p in ((.045, 0, .17), (.05, 0, .09), (.09, 0, .05), (.17, 0, .045))], .024, sides=7, color="#d8281e", **g)
    elif name == "confused":
        c = "#c9b8a4"; m.tube([(-.085, 0, .1), (-.06, 0, .16), (0, 0, .19), (.065, 0, .165), (.09, 0, .1), (.055, 0, .04), (.005, 0, .0), (0, 0, -.06)], .03, sides=8, color=c, **g); m.ball(.03, T(-.085, 0, .1), seg=8, rings=6, color=c, **g); m.ball(.03, T(0, 0, -.06), seg=8, rings=6, color=c, **g); m.ball(.036, T(0, 0, -.15), seg=10, rings=7, color=c, **g)
    elif name == "sleepy":
        for x, z, s in ((-.15, -.15, .042), (-.02, -.01, .053), (.13, .16, .067)): 
            q = [(x - s, 0, z + s), (x + s, 0, z + s), (x - s, 0, z - s), (x + s, 0, z - s)]
            for a, b in zip(q, q[1:]): m.tube([a, b], s * .3, sides=6, color="#c0a8c8", **g)
            for a in q: m.ball(s * .3, T(*a), seg=6, rings=4, color="#c0a8c8", **g)
    elif name == "dizzy":  # Halo sits around the head: origin at its centre, spin it.
        for k, a0 in ((1, 0), (.86, 1.2)): m.tube([(.36 * k * math.cos(a), .36 * k * math.sin(a), .02 * math.sin(3 * a)) for a in [a0 + 5.0 * i / 20 for i in range(21)]], .011, sides=5, color=Y, **g)
        for a in (.4, 2.5, 4.6): star(0, 0, .095, .042, 5, T(.36 * math.cos(a), .36 * math.sin(a), 0, rz=math.degrees(a) + 90), .035)
    m.finish(); export("characters/emote_" + name)

EMOTES = ("excited", "surprised", "smug", "angry", "confused", "sleepy", "dizzy")
def view(items, out, cell, cols, size=(1600, 900), rowh=None, pitch=6, tall=.4):
    """items: (glb, face or None, yaw, emote)."""
    reset(); rows = math.ceil(len(items) / cols); rowh = rowh or cell
    for i, (g, face, yaw, em) in enumerate(items):
        piv = empty("p%d" % i, loc=((i % cols - (cols - 1) / 2) * cell, 0, (rows - 1 - i // cols) * rowh)); new = load_glb(g)
        for o in new:
            if o.parent is None: o.parent = piv
            if o.name.startswith("Face_") and o.name.split(".")[0] != "Face_%s" % face: o.hide_render = True
        if em:
            for o in load_glb("characters/emote_" + em):
                o.parent = piv; o.location = (0, 0, 1.72) if em == "dizzy" else (-.5, 0, 1.68)
                if em != "dizzy": o.rotation_mode = "XYZ"; o.rotation_euler = (0, 0, math.pi - math.radians(yaw))
        piv.rotation_euler = (0, 0, math.radians(180 + yaw))
    fix_mats(); studio(size, max(cols * cell, rows * rowh * size[0] / size[1]) * 1.02, (0, 0, (rows - 1) * rowh / 2 + rowh * tall), pitch)
    bpy.context.scene.render.filepath = out; bpy.ops.render.render(write_still=True)

def main(what=None):
    S = lambda n: os.path.join(ROOT, "shots", n); what = what or ("player", "soldiers", "drones", "emotes")
    if list(what) == ["hand"]: fp_hand(); return
    if "player" in what: player(); fp_hand()
    if "emotes" in what: [emote(e) for e in EMOTES]
    if "soldiers" in what: [soldier(k) for k in ("rifle", "breacher", "rocketeer")]
    if "drones" in what: drone_scavenger(); drone_repair()
    view([("characters/player", f, 14, f if f in EMOTES else None) for f in FACES], S("char_player.png"), 1.75, 5, rowh=2.15, tall=.45)
    C = "characters/"; view([(C + "soldier_rifle", "happy", 25, None), (C + "soldier_breacher", "angry", 25, None), (C + "soldier_rocketeer", "excited", 25, None), (C + "drone_scavenger", None, 25, None), (C + "drone_repair", None, 25, None),
        (C + "soldier_rifle", "happy", -60, None), (C + "soldier_breacher", "smug", -60, None), (C + "soldier_rocketeer", "happy", 150, None), (C + "player", "happy", 150, None), (C + "hand", None, 25, None)], S("char_units.png"), 1.75, 5, rowh=2.0, tall=.4)
if __name__ == "__main__": main(argv())
