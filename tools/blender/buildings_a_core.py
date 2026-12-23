"""Category 1: town_hall, armory, armory_link, ammo_crate, refinery."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_a_kit import *

def sides(hx, hy, z=0):
    """Wall planes of a box: (matrix, width) for front, left(-X), right(+X), back."""
    return dict(front=(T(0, hy, z), hx * 2), left=(T(-hx, 0, z, rz=90), hy * 2), right=(T(hx, 0, z, rz=-90), hy * 2), back=(T(0, -hy, z, rz=180), hx * 2))

# ---------------------------------------------------------------- town hall

def round_tower(m, x, y, r, h, brass=False, flag="red"):
    """Stone tower with a jettied timber top and a witch-hat roof. Returns the roof tip height."""
    f = m.lathe([(r * 1.18, -.6), (r * 1.12, .5), (r * .98, .8), (r * .9, h - 1.9)], T(x, y), seg=10, color="stone", smooth=False)
    m.vary(f, .12); m.ramp(f, 0, h * .7, .55)
    for i in range(16):   # proud stones
        a, z = u(0, 360), u(.7, h - 2.5); p = polar(r * .93, a, z)
        m.pad(u(.35, .55), u(.22, .32), .1, T(x + p.x, y + p.y, z, rz=a - 90), color=mix("stone_dark", "white", u(.1, .6)))
    z = h - 1.95
    for i in range(10):
        a = 36 * i; p = polar(r * .9, a, 0); q = polar(r * 1.17, a, 0)
        m.beam((x + p.x, y + p.y, z - .45), (x + q.x, y + q.y, z + .1), .13, color="wood_dark")
    m.cyl(r * 1.26, .2, T(x, y, z), seg=10, color="brass" if brass else "wood_dark", mat="M_metal" if brass else "M_vcol")
    f = m.lathe([(r * 1.14, z + .2), (r * 1.2, h)], T(x, y), seg=10, color="plaster", smooth=False); m.ramp(f, z, h, .8)
    for i in range(10):
        p = polar(r * 1.15, 36 * i, 0); q = polar(r * 1.21, 36 * i, 0)
        m.beam((x + p.x, y + p.y, z + .2), (x + q.x, y + q.y, h), .14, color="wood_dark")
    for a in (54, 126, -18, 198, 270):
        p = polar(r * 1.13, a, 0); m.window(T(x + p.x, y + p.y, z + .62, rz=a - 90), .42, .75, arch=False)
    rr = r * 1.62; ht = r * 3.0
    m.cone_roof(T(x, y, h - .15), [(rr, -.12), (rr * .74, ht * .22), (rr * .47, ht * .5), (rr * .22, ht * .78), (0, ht * 1.08)], seg=10, color="roof", dark="roof_dark")
    tip = h - .15 + ht * 1.08
    if brass: m.lathe([(rr * .3, tip - ht * .33), (rr * .12, tip - ht * .12), (0, tip + .1)], T(x, y), seg=8, color="brass", mat="M_metal")
    m.rod((x, y, tip - .3), (x, y, tip + 1.0), .05, seg=6, color="brass" if brass else "wood_dark"); m.ball(.13, T(x, y, tip + 1.02), seg=8, rings=5, color="gold", mat="M_metal")
    m.flag(T(x, y, tip + .68, rz=200), 1.1, .6, flag)
    return tip

def town_hall(lv):
    reset(); seed(40); m = K("town_hall"); HX, HY = 2.75, 2.55; brass = lv >= 4
    W = lambda p: Vector((p.x + .2 * math.sin(max(0, p.z - 1) * .62), p.y + .07 * math.sin(p.z), p.z)) if p.z > 1 else Vector(p)
    # footing
    m.box(HX * 2 + .7, HY * 2 + .7, 1.0, T(z=-.6), bevel=.12, color="stone_dark", shade=.4)
    skirt = {1: .55, 2: 1.25, 3: 1.3, 4: 1.5}[lv]; zt = 3.05
    f = m.box(HX * 2, HY * 2, zt - .3, T(z=.3), taper=1.05, color="plaster"); m.ramp(f, .3, 2.6, .72)
    for name, (M, w) in sides(HX, HY).items():
        m.stones(M @ T(y=-.02, z=.35), w + .3, skirt, max(1, round(skirt / .42)), 6, d=.2)
        if lv >= 2: m.box(w + .5, .5, .12, M @ T(y=.02, z=.35 + skirt), color=mix("stone", "white", .35), bevel=.03)
        zs = .35 + skirt
        m.box(w + .3, .2, .22, M @ T(0, .1, zt - .15), color="wood_dark"); m.box(w, .12, .16, M @ T(0, .05, 1.92, ry=u(-1, 1)), color="wood_dark")
        xs = (-1.05, 1.05) if name == "front" else (0,)
        for x in xs: m.box(.2, .14, zt - zs, M @ T(x, .06, zs), color="wood")
    for sx in (-1, 1):
        for sy in (-1, 1): m.beam((sx * HX, sy * HY, .35), (sx * HX * 1.05, sy * HY * 1.05, zt + .1), .34, color="wood", bevel=.05)
    # front: windows, big door, porch
    F = T(0, HY + .04, 0); fr = "brass" if brass else "wood_dark"
    for x in ((-1.93, 1.93) if lv < 2 else (1.93,)):
        m.window(F @ T(x, .04, 1.45 + (.25 if lv > 1 else 0)), .75, .95, shutter=None, box=True)
    for s in ("left", "right"):
        M, w = sides(HX * 1.03, HY)[s]
        for x in (-1.25, 1.25):
            if (s == "left" and lv >= 2 and x > 0) or (s == "right" and brass and x > 0): continue
            m.window(M @ T(x, .02, 1.62), .85, .95, shutter="blue" if lv < 3 else "blue_dark", box=lv > 1)
    M, w = sides(HX, HY)["back"]
    for x in (-1.4, 1.4): m.window(M @ T(x, .05, 1.62), .85, .95, shutter="blue", box=True)
    for i, (dw, dy) in enumerate(((2.5, 1.15), (2.1, .8), (1.75, .5))): m.box(dw, dy, .16, F @ T(u(-.04, .04), dy / 2 + .1, -.02 + .15 * i), color=mix("stone", "white", .1 + .15 * i), bevel=.04)
    n = 6; dp = [(-.72, 0), (.72, 0), (.72, 1.45)] + [(.72 * math.cos(math.pi * i / n), 1.45 + .62 * math.sin(math.pi * i / n)) for i in range(1, n)] + [(-.72, 1.45)]
    m.poly([(x * 1.25, z * 1.09) for x, z in dp], .22, F @ T(0, 0, .42), color="stone" if lv > 1 else "wood_dark"); m.poly(dp, .28, F @ T(0, 0, .42), color="wood_dark")
    for i in range(4): m.pad(.32, (1.5, 1.92, 1.92, 1.5)[i], .08, F @ T(-.51 + .34 * i, .26, .44), color=mix("roof_dark", "roof", u(.1, .6)), ch=.03)
    for z in (.8, 1.65): m.box(1.36, .06, .13, F @ T(0, .34, z), color="brass" if lv > 2 else "metal_dark", mat="M_metal")
    m.ball(.08, F @ T(-.12, .4, 1.3), seg=6, rings=4, color="gold", mat="M_metal")
    for sx in (-1, 1):
        m.beam(F @ Vector((sx * 1.12, 1.0, .1)), F @ Vector((sx * 1.05, .95, 2.5)), .2, color="wood", bevel=.03); m.box(.34, .34, .3, F @ T(sx * 1.12, 1.0, 0), color="stone", taper=.8)
        m.lantern((sx * 1.42, HY + .32, 1.75), 1.0); m.beam((sx * 1.42, HY, 2.12), (sx * 1.42, HY + .36, 2.12), .06, color="metal_dark")
    m.gable(T(0, HY + .55, 0), .95, [(1.5, 2.42), (.8, 2.75), (0, 3.45)], 2, over=.16, th=.13, wall="wood")
    # great roof
    prof = [(3.62, 2.72), (2.9, 3.3), (2.02, 4.2), (1.08, 5.3), (0, 6.5)]
    m.gable(T(), HY * 2 + .1, prof, 6, sag=.22, over=.5, th=.2)
    # gable timbers and clock
    G = T(0, HY + .06, 0)
    m.box(.2, .12, 2.6, G @ T(0, .04, 3.1), color="wood"); m.box(3.9, .14, .2, G @ T(0, .05, 3.85), color="wood_dark")
    for sx in (-1, 1): m.beam(G @ Vector((sx * 1.9, .08, 3.15)), G @ Vector((sx * .5, .08, 4.0)), .16, .14, color="wood")
    cz, cr = 4.62, .82; C = G @ T(0, .1, cz, rx=-90)
    m.cyl(cr * 1.2, .26, C, seg=16, color="brass" if lv > 2 else "wood_dark", mat="M_metal" if lv > 2 else "M_vcol", bevel=.05)
    m.cyl(cr, .3, C, seg=16, color="#ffe9b0" if not brass else "#e8b45a", mat="M_glow" if brass else "M_vcol")
    for i in range(12):
        a = 30 * i; p = polar(cr * .8, a); L = .2 if i % 3 == 0 else .1
        m.box(L, .07 if L > .1 else .05, .33, C @ T(p.x, p.y, 0, rz=a), color="ink")
    m.cyl(.09, .42, C, seg=8, color="red")
    # dormers
    if lv >= 2:
        for sx in (-1, 1):
            D = T(sx * 2.05, -.7, 3.45, rz=-90 * sx); m.box(1.2, 1.5, 1.0, D @ T(0, -.15, 0), color="plaster", shade=.3)
            m.window(D @ T(0, .61, .28), .6, .62); m.gable(D @ T(0, -.35, 0), 1.75, [(.95, .85), (.5, 1.15), (0, 1.75)], 2, over=.15, th=.12, wall="plaster")
    # crooked chimney
    c = [(1.75, -1.5, 3.2), (1.8, -1.55, 5.3), (1.62, -1.5, 6.3), (1.68, -1.5, 6.9)]
    for a, b, w in zip(c, c[1:], (.8, .72, .66)): m.beam(a, b, w, color=mix("roof_dark", "stone", .5), bevel=.05, ext=.04)
    m.box(.95, .95, .2, T(1.68, -1.5, 6.85, ry=-4), color="stone_dark", bevel=.05); m.cyl(.2, .4, T(1.68, -1.5, 7.0), r2=.26, seg=8, color="roof")
    # belfry
    by, bz, bw, bh = .55, 5.9, .72, 1.75
    if lv >= 2: bz, bh, bw = 6.1, 2.0, .82
    m.box(bw * 2.1, bw * 2.1, .85, T(0, by, bz - .15), color="wood", taper=.92, shade=.35); m.box(bw * 2.3, bw * 2.3, .16, T(0, by, bz + .66), color="wood_dark", bevel=.04)
    for sx in (-1, 1):
        for sy in (-1, 1): m.box(.2, .2, bh - .65, T(sx * bw * .82, by + sy * bw * .82, bz + .75), color="wood")
    for sx in (-1, 1): m.box(bw * 1.9, .14, .16, T(0, by + sx * bw * .82, bz + bh - .05), color="wood_dark"); m.box(.14, bw * 1.9, .16, T(sx * bw * .82, by, bz + bh - .05), color="wood_dark")
    rt = [(bw * 1.75, 0), (bw * 1.1, .42), (bw * .5, 1.0), (0, 1.75)]
    m.cone_roof(T(0, by, bz + bh, rz=45), rt, seg=4, lip=.12); tip = bz + bh + 1.7
    top = Vector((0, by, tip))
    # level extras
    if lv >= 2:
        m.banner(T(2.42, HY + .3, 3.0), .62, 1.75, "red" if lv < 4 else "crimson"); m.banner(T(HX * 1.05 + .16, 0, 3.0, rz=-90), .62, 1.75, "red" if lv < 4 else "crimson"); m.banner(T(-HX * 1.05 - .16, 0, 3.0, rz=90), .62, 1.75, "blue")
    if lv == 2:   # the stub of what becomes the big corner tower
        m.vary(m.lathe([(1.2, -.6), (1.12, .5), (.98, .8), (.95, 3.9)], T(-2.72, 2.2), seg=10, color="stone", smooth=False, shade=.3), .1)
        m.cyl(1.12, .2, T(-2.72, 2.2, 3.8), seg=10, color="wood_dark"); m.cone_roof(T(-2.72, 2.2, 3.95), [(1.45, 0), (.85, .6), (.35, 1.4), (0, 2.1)], seg=10); m.ball(.13, T(-2.72, 2.2, 6.1), seg=8, rings=5, color="gold", mat="M_metal")
        m.window(T(-2.72, 3.17, 2.5), .5, .8)
    if lv >= 3: round_tower(m, -2.72, 2.2, 1.12, 6.9 if lv == 3 else 7.6, brass)
    if lv >= 4:
        round_tower(m, 2.75, -2.3, 1.2, 8.9, True, "yellow")
        for M, w in (sides(3.75, 3.75)["right"], sides(3.75, 3.75)["back"], sides(3.75, 3.75)["left"]):   # curtain wall with merlons
            m.box(w, .4, 1.5, M @ T(0, -.22, -.6), color="stone_dark", shade=.3); m.stones(M @ T(z=.1, y=-.03), w, .8, 2, 6, d=.12)
            for i in range(6): m.box(.7, .5, .5, M @ T((i - 2.5) * 1.3, -.22, .9), color=mix("stone", "white", u(0, .3)), bevel=.06)
        for sx in (-1, 1): m.lantern((sx * 1.12, HY + 1.35, 2.0), 1.1)
        for y in (-3, 3.05): m.lathe([(.16, 0), (.3, .12), (.1, .3), (.14, .5), (0, .85)], T(0, y, 6.72), seg=8, color="gold", mat="M_metal")
    m.warp(W); o = m.finish()
    # moving pieces
    b = K("Bell"); b.lathe([(.42, -.62), (.36, -.5), (.27, -.2), (.2, -.04), (0, .04)], seg=10, color="brass", mat="M_metal"); b.lathe([(0, -.2), (.36, -.58)][::-1], seg=10, color="wood_dark"); b.ball(.1, T(z=-.66), seg=6, rings=4, color="metal_dark"); b.torus(.41, .04, T(z=-.6), seg=10, sides=4, color="gold", mat="M_metal")
    b.finish(loc=W(Vector((0, by, bz + bh - .08))))
    s = K("Spin"); s.rod((0, 0, -.35), (0, 0, .75), .05, seg=6, color="metal_dark"); s.ball(.12, T(z=.1), seg=8, rings=5, color="gold", mat="M_metal")   # weathervane: a bean chasing an arrow
    s.box(1.3, .06, .08, T(z=.42), color="gold", mat="M_metal"); s.poly([(.5, .28), (.95, .46), (.5, .64)], .07, T(y=-.035), color="gold", mat="M_metal"); s.poly([(-.75, .3), (-.45, .4), (-.45, .52), (-.75, .66)], .07, T(y=-.035), color="gold", mat="M_metal")
    s.poly([(.16 * a, .72 + .2 * c) for a, c in ((-1, -1), (1, -1), (1.25, -.3), (1, .5), (.5, 1.1), (-.5, 1.1), (-1, .5), (-1.25, -.3))], .08, T(y=-.04, x=-.1), color="gold", mat="M_metal")
    s.finish(loc=W(top)); empty("Top", loc=W(top + Vector((0, 0, .9))))
    for nm, L, w, a in (("HandHour", .4, .1, 60), ("HandMin", .62, .07, -50)):
        h = K(nm); h.box(w, .05, L + .1, T(z=-.1), color="ink"); h.finish(loc=W(Vector((0, HY + .5 + (.02 if L > .5 else 0), cz))), rot=(0, a, 0))
    export("buildings/town_hall_l%d" % lv)

# ---------------------------------------------------------------- armory

def gun(m, M, kind=0):
    """Chunky toy gun lying in the local XZ plane, muzzle to +X, facing +Y."""
    if kind == 0:   # pump
        m.box(.5, .12, .2, M @ T(0, .06, -.1), color="gun", bevel=.03); m.box(.75, .1, .09, M @ T(.55, .06, .0), color="metal", mat="M_metal"); m.box(.3, .15, .12, M @ T(.55, .06, -.11), color="orange")
        m.box(.42, .11, .18, M @ T(-.42, .06, -.17, ry=-14), color="wood"); m.box(.12, .1, .22, M @ T(-.14, .06, -.28, ry=-15), color="wood_dark")
    elif kind == 1:  # rifle
        m.box(.72, .13, .2, M @ T(0, .06, -.08), color="steel_dark", bevel=.03); m.box(.6, .08, .08, M @ T(.6, .06, .0), color="gun"); m.box(.16, .11, .34, M @ T(.12, .06, -.38, ry=12), color="yellow")
        m.box(.3, .11, .24, M @ T(-.48, .06, -.14), color="steel_dark"); m.box(.3, .1, .09, M @ T(.0, .06, .14), color="cyan"); m.box(.12, .1, .2, M @ T(-.2, .06, -.26, ry=-15), color="gun")
    else:           # big launcher
        m.cyl(.16, 1.2, M @ T(-.6, .14, 0, ry=90), seg=8, color="leaf_dark"); m.cyl(.23, .22, M @ T(.55, .14, 0, ry=90), seg=8, color="red"); m.cyl(.21, .16, M @ T(-.68, .14, 0, ry=90), seg=8, color="gun"); m.box(.12, .1, .26, M @ T(-.05, .12, -.36), color="wood_dark"); m.box(.16, .14, .16, M @ T(.1, .14, .12), color="gun")

def anvil(m, M, s=1.0):
    M = M @ T(s=s)
    m.cyl(.36, .5, M, r2=.32, seg=10, color="wood", shade=.35); m.cyl(.3, .03, M @ T(z=.5), seg=10, color="wood_light"); m.torus(.36, .035, M @ T(z=.36), seg=10, sides=4, color="metal_dark")
    k = dict(color="metal_dark", mat="M_metal"); m.box(.56, .36, .14, M @ T(z=.52), bevel=.03, **k); m.box(.3, .24, .2, M @ T(z=.64), **k); m.box(.72, .36, .2, M @ T(x=-.02, z=.82), bevel=.04, color="metal", mat="M_metal")
    m.rod(M @ Vector((.3, 0, .93)), M @ Vector((.78, 0, .97)), .13 * s, .02, seg=8, color="metal", mat="M_metal")

def hammer(m, M):
    m.box(.09, .09, .7, M, color="wood_light"); m.box(.46, .22, .22, M @ T(z=.66), color="metal_dark", mat="M_metal", bevel=.04)

def forge(m, M, w=1.35, d=1.5, h=1.9, chim=5.0):
    """Fat stone furnace, mouth on +Y, chimney above."""
    m.box(w, d, h + .5, M @ T(z=-.5), taper=.84, color="stone_dark", shade=.45, bevel=.08)
    for rz, ww in ((0, w), (-90, d), (90, d)):
        N = M @ T(rz=rz) @ T(0, (d if rz == 0 else w) / 2 - .02, 0, rx=-4); m.stones(N @ T(z=.05), ww * .92, h * .95, 5, 3, d=.11)
    m.box(w * .95, d * .95, .2, M @ T(z=h - .05), color=mix("stone", "white", .3), bevel=.05)
    F = M @ T(0, d / 2 + .03, .55); n = 6; r = w * .29
    a = lambda k: [(-r * k, 0), (r * k, 0)] + [(r * k * math.cos(math.pi * i / n), .35 + r * k * math.sin(math.pi * i / n)) for i in range(n + 1)]
    m.poly(a(1.45), .16, F, color="metal_dark"); m.poly(a(1), .2, F, color="lava", mat="M_glow"); m.poly([(x * .6, z * .6 + .02) for x, z in a(1)], .22, F, color="yellow", mat="M_glow")
    m.box(w * .95, .36, .12, F @ T(0, .16, -.13), color="stone", bevel=.03)
    top = Vector((0, -.1, chim))
    p = [M @ Vector(v) for v in ((0, -.1, h), (.1, -.1, h + (chim - h) * .5), (-.06, -.1, chim))]
    for q, s, k in zip(p, p[1:], (.74, .62)): f = m.beam(q, s, k, color=mix("roof_dark", "stone", .35), bevel=.05, ext=.05); m.vary(f, .15)
    m.box(.9, .9, .22, Matrix.Translation(p[2]) @ T(z=-.06, ry=4), color="stone_dark", bevel=.05); m.box(.62, .62, .03, Matrix.Translation(p[2]) @ T(z=.15, ry=4), color="ink"); m.box(.34, .34, .05, Matrix.Translation(p[2]) @ T(z=.15, ry=4), color="lava", mat="M_glow")
    return p[2]

def armory():
    reset(); seed(7); m = K("armory")
    m.box(4.8, 4.7, .95, T(0, 0, -.6), color="stone_dark", bevel=.1, shade=.3)
    for i in range(7): m.box(.62, 2.3, .07, T(-2.0 + i * .66, 1.05, .34), color=mix("wood", "wood_light", u(0, .8)))
    # back room
    f = m.box(4.3, 2.0, 2.3, T(0, -1.15, .35), color="plaster"); m.ramp(f, .3, 2.5, .7)
    for s, (M, w) in sides(2.15, 1.0).items():
        if s == "front": continue
        M = T(0, -1.15, .35) @ M; m.stones(M, w + .1, .8, 2, 5 if s == "back" else 3, d=.16); m.box(w, .12, .16, M @ T(0, .05, 1.45), color="wood_dark")
        if s != "back": m.window(M @ T(0, .04, 1.0), .7, .75)
        else:
            for x in (-1.1, 1.1): m.window(M @ T(x, .04, 1.0), .8, .75, shutter="orange")
    # gun wall
    for i in range(7): m.pad(.59, 2.25, .1, T(-1.86 + i * .6 - .3 + .3, -.16, .38), color=mix("plank", "wood_light", u(0, .9)), ch=.03)
    for z in (1.05, 1.85): m.box(3.3, .1, .09, T(-.45, -.04, z - .3), color="wood_dark")
    for (x, z, k, r) in ((-1.35, 2.12, 1, 0), (.1, 2.1, 0, 0), (-1.3, 1.42, 2, 0), (.15, 1.42, 1, 4)): gun(m, T(x, -.04, z, ry=r) @ T(s=1.15), k)
    for x, y in ((-2.2, 1.75), (.62, 1.75), (2.2, 1.85)): m.beam((x, y, .3), (x * .99, y - .04, 2.5), .24, color="wood", bevel=.04)
    for x in (-1.95, .4): m.beam((x + (-.2 if x < 0 else .2), 1.75, 1.95), (x + (.25 if x < 0 else -.3), 1.75, 2.42), .14, color="wood_dark")
    m.beam((-2.35, 1.75, 2.42), (2.35, 1.75, 2.42), .22, color="wood_dark")
    # counter
    m.box(2.9, .62, .8, T(-.85, 1.5, .3), color="wood_dark", shade=.3)
    for i in range(5): m.pad(.54, .72, .08, T(-2.0 + i * .575, 1.8, .34), color=mix("steel_dark", "steel", u(.3, 1)), ch=.03)
    m.box(3.15, .9, .14, T(-.85, 1.52, 1.08), color="wood_light", bevel=.04)
    m.box(.52, .36, .3, T(-1.75, 1.5, 1.22, rz=12), color="leaf_dark", bevel=.03); m.box(.54, .1, .08, T(-1.75, 1.5, 1.36, rz=12), color="yellow")
    for i in range(3): m.cyl(.07, .26, T(-1.15 + i * .18, 1.62, 1.22), seg=6, color="brass", mat="M_metal"); m.cyl(.07, .14, T(-1.15 + i * .18, 1.62, 1.48), r2=.01, seg=6, color="red")
    hammer(m, T(-.2, 1.25, 1.3, ry=90, rz=20)); m.lantern((.3, 1.72, 1.72), 1.0)
    # forge, anvil, barrel
    forge(m, T(1.5, .85, .3), 1.5, 1.7, 1.75, 4.75)
    anvil(m, T(.75, 2.15, .1, rz=15), 1.0)
    m.lathe([(0, -.6), (.3, -.6), (.32, .1), (.38, .45), (.31, .85), (0, .85)], T(-2.35, 2.2), seg=10, color="wood", shade=.3); m.cyl(.27, .02, T(-2.35, 2.2, .86), seg=10, color="blue")
    for z in (.2, .68): m.torus(.36, .03, T(-2.35, 2.2, z), seg=10, sides=4, color="metal_dark")
    # roof: ridge along X, long porch in front
    m.gable(T(0, .05, 0, rz=90), 4.4, [(2.6, 2.3), (1.85, 2.72), (.95, 3.35), (0, 4.0)], 6, color=SLATE, dark=SLATE_D, over=.3, sag=.12, th=.17, wall="plank")
    # sign: a huge crossed-guns shield standing on the roof
    S = T(-.75, 1.0, 2.95, rx=4, ry=-3)
    for sx in (-1, 1): m.beam(S @ Vector((sx * .5, -.1, -.35)), S @ Vector((sx * .5, -.1, .4)), .12, color="wood_dark")
    sh = [(-.95, .25), (-.75, 0), (.75, 0), (.95, .25), (.95, 1.0), (.75, 1.25), (-.75, 1.25), (-.95, 1.0)]
    m.poly([(x * 1.1, (z - .62) * 1.13 + .62) for x, z in sh], .12, S, color="wood_dark"); m.poly(sh, .18, S, color="red", shade=.2)
    for sx in (-1, 1): gun(m, S @ T(0, .18, .62, rz=0) @ (T() if sx > 0 else Matrix.Diagonal((-1, 1, 1, 1))) @ T(.02, 0, .07, ry=-30, s=(.86, 1, .95)) , 0)
    m.finish(); empty("Top", loc=(1.45, .75, 5.0)); export("buildings/armory_l1")

def armory_link():
    reset(); seed(9); m = K("armory_link")
    m.box(2.7, 2.6, .85, T(z=-.6), color="stone_dark", bevel=.08, shade=.3)
    for i in range(5): m.box(.5, 2.4, .07, T(-1.04 + i * .52, 0, .23), color=mix("wood", "wood_light", u(0, .8)))
    m.box(2.4, .3, 1.95, T(0, -.95, .25), color="wood", shade=.3)
    for i in range(4): m.pad(.57, 1.85, .08, T(-.87 + i * .58, -.8, .3), color=mix("plank", "wood_light", u(0, .9)), ch=.03)
    gun(m, T(.0, -.68, 1.95), 1); gun(m, T(-.05, -.68, 1.4) @ T(s=1.1), 2)
    for sx in (-1, 1):
        m.box(.18, 2.0, .7, T(sx * 1.14, -.05, .25), color=SLATE, shade=.3); m.beam((sx * 1.14, 1.0, .2), (sx * 1.18, 1.05, 2.05), .18, color="wood", bevel=.03); m.beam((sx * 1.14, -.95, .2), (sx * 1.14, -.95, 2.5), .2, color="wood", bevel=.03)
    m.box(2.3, .55, .72, T(0, .95, .25), color=SLATE_D, shade=.3)
    for i in range(4): m.pad(.54, .62, .07, T(-.84 + i * .56, 1.22, .3), color=mix(SLATE_D, SLATE, u(.3, 1)), ch=.03)
    m.box(2.6, .75, .12, T(0, .98, .96), color="wood_light", bevel=.04)
    m.box(.44, .32, .26, T(.75, .95, 1.08, rz=-10), color="leaf_dark", bevel=.03); m.box(.46, .1, .07, T(.75, .95, 1.2, rz=-10), color="yellow")
    for i in range(3): m.cyl(.065, .24, T(-.85 + i * .17, 1.0, 1.08), seg=6, color="brass", mat="M_metal"); m.cyl(.065, .13, T(-.85 + i * .17, 1.0, 1.32), r2=.01, seg=6, color="red")
    # striped awning with scalloped lip
    n = 6
    for i in range(n):
        x = -1.25 + (i + .5) * 2.5 / n; c = "white" if i % 2 else SLATE
        a, b = Vector((x, -1.15, 2.72)), Vector((x, 1.32, 2.08)); m.beam(a, b, 2.5 / n, .12, color=c)
        m.cyl(1.25 / n, .1, T(x, 1.3, 2.08, rx=-90), seg=8, color=c)
    m.beam((-1.35, -1.12, 2.72), (1.35, -1.12, 2.72), .2, color="wood_dark"); m.lantern((0, .9, 1.7), .8)
    A = T(0, -.35, 2.5, rx=-12); m.box(1.1, .1, .66, A @ T(z=.1), color="wood_dark", bevel=.03); m.box(.98, .16, .54, A @ T(z=.16), color="red"); gun(m, A @ T(-.03, .08, .44, s=.68), 0)
    m.finish(); empty("Top", loc=(0, 0, 3.0)); export("buildings/armory_link_l1")

def ammo_crate(lv=1):
    reset(); seed(3); m = K("ammo_crate"); G, GD = "leaf", "leaf_dark"
    m.box(1.75, 1.45, .75, T(z=-.6), color="wood_dark", bevel=.06)
    for sy in (-1, 1): m.box(1.7, .22, .12, T(0, sy * .5, .1), color="wood")
    B = T(0, 0, .2, rz=4)
    m.box(1.5, 1.12, .62, B, color=GD, shade=.4)
    for rz, w, d in ((0, 1.5, 1.12), (180, 1.5, 1.12), (90, 1.12, 1.5), (-90, 1.12, 1.5)):
        N = B @ T(rz=rz) @ T(0, d / 2, 0)
        for z in (0.02, .33): m.pad(w, .28, .08, N @ T(z=z), color=mix(GD, G, u(.5, 1)), ch=.03)
        for sx in (-1, 1): m.box(.17, .13, .66, N @ T(sx * w * .5, .05, 0), color="wood_light", bevel=.02)
    m.pad(.62, .34, .05, B @ T(0, .63, .14), color="yellow", ch=.02)
    for i in range(3): m.box(.09, .04, .14, B @ T(-.17 + .17 * i, .69, .19), color="ink"); m.poly([(-.045, 0), (.045, 0), (0, .09)], .04, B @ T(-.17 + .17 * i, .67, .33), color="ink")
    m.box(1.3, .95, .1, B @ T(z=.58), color="ink")
    for i, (x, y, h, t) in enumerate(((-.42, .2, .5, 6), (-.1, .26, .56, -5), (.24, .18, .5, 8), (-.3, -.2, .62, -8), (.05, -.16, .7, 4), (.42, -.22, .58, 10))):
        N = B @ T(x, y, .55, ry=t, rx=t * .5); m.cyl(.145, h * .72, N, seg=8, color="brass", mat="M_metal"); m.lathe([(.145, h * .72), (.13, h * .86), (.07, h * 1.04), (0, h * 1.1)], N, seg=8, color="red" if i % 2 else "orange"); m.torus(.15, .02, N @ T(z=h * .2), seg=8, sides=4, color="amber_dark")
    m.box(1.55, .1, 1.1, B @ T(0, -.64, .55, rx=14), color=G, bevel=.03); m.box(1.2, .06, .12, B @ T(0, -.72, 1.0, rx=14), color="wood_light")
    N = T(.62, .72, .2); m.ball(.19, N @ T(z=.1, s=(1, 1, 1.15)), seg=8, rings=6, color="gun"); m.cyl(.07, .12, N @ T(z=.3), seg=6, color="metal"); m.torus(.07, .02, N @ T(.1, 0, .4, rx=90), seg=8, sides=4, color="gold")
    # Every level is a bigger dump: a signpost and a spare box, then a tall mast with a lamp and gold straps.
    if lv >= 2:
        P = T(-.8, -.66, 0); h = 2.3 if lv < 3 else 3.3
        m.cyl(.08, h, P, seg=7, color="wood_dark"); S = P @ T(.12, .06, h - .42, ry=0, rz=4)
        m.box(.86, .09, .6, S @ T(.2, .04), color="wood_light", bevel=.03); m.cyl(.11, .26, S @ T(.2, .12, .12), seg=8, color="brass", mat="M_metal"); m.lathe([(.11, .38), (.09, .46), (0, .56)], S @ T(.2, .12, 0), seg=8, color="red")
        C = T(.62, -.42, .82, rz=-14); m.box(.62, .5, .42, C, color=G, bevel=.04); m.box(.66, .12, .1, C @ T(0, 0, .4), color="wood_light"); m.box(.12, .54, .46, C @ T(.12), color="wood_light", bevel=.02)
    if lv >= 3:
        for sx in (-.45, .45): m.box(.12, 1.2, .68, B @ T(sx, 0, -.01), color="gold", mat="M_metal", bevel=.02)
        m.lantern((-.8, -.3, 2.95), .8); m.beam((-.8, -.66, 3.2), (-.8, -.2, 3.2), .1, color="wood_dark")
        D = C @ T(.02, 0, .46, rz=20); m.box(.46, .4, .3, D, color="red", bevel=.04); m.box(.5, .1, .08, D @ T(0, 0, .28), color="gold", mat="M_metal")
    m.finish(); empty("Top", loc=(0, 0, 1.4 if lv < 2 else 2.4 if lv < 3 else 3.4)); export("buildings/ammo_crate_l%d" % lv)

# ---------------------------------------------------------------- refinery

def gear(name, r, n, th=.22, color="brass", loc=(0, 0, 0), rz=0):
    """Cog turning about local X."""
    g = K(name); M = T(ry=90)
    g.cyl(r * .82, th, M @ T(z=-th / 2), seg=n * 2, color=color, mat="M_metal"); g.cyl(r * .55, th * 1.25, M @ T(z=-th * .62), seg=12, color="wood_dark"); g.cyl(r * .22, th * 1.9, M @ T(z=-th * .95), seg=8, color="metal_light", mat="M_metal")
    for i in range(n): p = polar(r * .9, 360 * i / n); g.box(r * .3, r * .3, th * .95, M @ T(p.x, p.y, -th / 2, rz=360 * i / n), color=color, mat="M_metal", taper=.92)
    for i in range(3): p = polar(r * .4, 120 * i); g.cyl(r * .1, th * 1.5, M @ T(p.x, p.y, -th * .75), seg=6, color="gold", mat="M_metal")
    return g.finish(loc=loc, rot=(0, 0, rz))

def refinery(lv):
    reset(); seed(21); m = K("refinery"); cu = "orange"
    m.box(3.8, 3.8, .95, T(z=-.6), color="stone_dark", bevel=.12, shade=.3)
    for s, (M, w) in sides(1.88, 1.88, 0).items(): m.stones(M @ T(y=-.02), w * .97, .32, 1, 6, d=.1)
    for i in range(6): m.box(.6, 3.5, .06, T(-1.55 + i * .62, 0, .33), color=mix("stone", CONC, u(0, 1)))
    # pot-bellied furnace
    F = T(.55, -.2, .35); h = 2.6
    f = m.lathe([(1.0, 0), (1.12, .1), (1.22, .55), (1.24, 1.1), (1.1, 1.75), (.8, 2.3), (.55, 2.6), (.5, 2.75)], F, seg=14, color=mix("orange", RUST, .5)); m.ramp(f, .3, 1.9, .5)
    for z, r in ((.3, 1.2), (1.35, 1.2)): m.torus(r, .08, F @ T(z=z), seg=14, sides=4, color="metal_dark", mat="M_metal")
    for i in range(10): p = polar(1.24, 36 * i, .8); m.rivet(F @ T(p.x, p.y, p.z, rz=36 * i) @ T(ry=90), .07, seg=5)
    N = F @ T(0, 1.12, .28); n = 6; a = lambda k: [(-.42 * k, 0), (.42 * k, 0)] + [(.42 * k * math.cos(math.pi * i / n), .38 + .42 * k * math.sin(math.pi * i / n)) for i in range(n + 1)]
    m.poly(a(1.35), .26, N, color="metal_dark")
    # stack with cap
    m.cyl(.3, 1.5, F @ T(z=2.7), seg=10, color="metal_dark", r2=.27, shade=.2); m.torus(.33, .07, F @ T(z=3.1), seg=10, sides=4, color="brass", mat="M_metal"); m.lathe([(.28, 4.15), (.46, 4.3), (.46, 4.4), (0, 4.62)], F, seg=10, color=RUST, smooth=False)
    # hopper feeding from the left
    H = T(-1.05, -.75, .35)
    for sx in (-1, 1):
        for sy in (-1, 1): m.beam(H @ Vector((sx * .5, sy * .5, 0)), H @ Vector((sx * .42, sy * .42, 1.9)), .15, color="wood")
    m.box(.5, .5, .9, H @ T(z=1.35), taper=2.3, color="yellow", shade=.35); m.box(1.3, 1.3, .14, H @ T(z=2.2), color="metal_dark", bevel=.03)
    for i in range(6): m.box(.38, .38, .34, H @ T(u(-.35, .35), u(-.35, .35), 2.2, rx=u(-25, 25), ry=u(-25, 25), rz=u(0, 90)), color=RND.choice(["metal", "steel", "red", "metal_light", RUST]))
    m.beam(H @ Vector((0, 0, 1.5)), F @ Vector((-.7, 0, 1.0)), .42, color="metal_dark")
    # product: conveyor with neat gold ingot cubes toward the front left
    C = T(-.95, .95, .35); m.box(1.0, 1.7, .4, C, color="gun", bevel=.05); m.box(.74, 1.74, .05, C @ T(z=.4), color="ink")
    for sx in (-1, 1): m.box(.12, 1.76, .16, C @ T(sx * .45, 0, .36), color="yellow")
    for i, y in enumerate((-.5, .05, .6)): m.box(.4, .4, .32, C @ T(u(-.05, .05), y, .45, rz=u(-10, 10)), color=("gold", "cyan", "gold")[i], bevel=.05, taper=.85, mat="M_metal" if i != 1 else "M_glow")
    m.tube([F @ Vector(p) for p in ((-.6, .9, 1.6), (-1.0, 1.1, 1.65), (-1.35, 1.05, 1.4), (-1.42, .8, .55))], .15, sides=8, color="brass", mat="M_metal")
    def tank(x, y, r, h, col, lid):
        f = m.lathe([(r, 0), (r * 1.03, .1), (r * 1.03, h * .8), (r * .8, h * .95), (0, h)], T(x, y, .35), seg=12, color=col); m.ramp(f, .3, h, .6)
        for z in (.25, .75): m.torus(r * 1.04, .06, T(x, y, .35 + h * z), seg=12, sides=4, color="metal_dark")
        m.box(r * .5, .1, h * .36, T(x, y + r, .35 + h * .32), color="acid", mat="M_glow"); m.box(r * .72, .07, h * .44, T(x, y + r, .35 + h * .28), color="metal_dark"); m.cyl(.14, .3, T(x, y, .3 + h), seg=8, color=lid)
        m.tube([(x, y, h + .5), (x, y, h + .85), (x * .75 + .14, y * .75 - .05, h + .9), (.75, -.4, min(h + .5, 2.75))], .1, sides=6, color="brass", mat="M_metal")
    if lv >= 2: tank(1.42, 1.38, .42, 1.9 if lv < 3 else 2.3, TEAL, "brass")
    if lv >= 3:
        m.cyl(.42, 3.0, T(1.4, -1.3, .35), seg=10, color=mix("roof_dark", "stone", .3), r2=.28, shade=.3); m.cyl(.4, .3, T(1.4, -1.3, 5.2), seg=10, color="stone_dark"); m.cyl(.3, 1.0, T(1.4, -1.3, 3.3), seg=10, color="red"); m.cyl(.3, 1.0, T(1.4, -1.3, 4.3), seg=10, color="white"); m.cyl(.3, .06, T(1.4, -1.3, 5.47), seg=10, color="lava", mat="M_glow")
        m.lathe([(.62, 2.45), (.85, 2.3), (.9, 2.5), (.6, 2.78)], F, seg=14, color="gold", mat="M_metal")
        for z in (.85,): m.torus(1.26, .07, F @ T(z=z + .95), seg=14, sides=4, color="gold", mat="M_metal")
    m.finish()
    g = K("Glow"); g.poly(a(1), .1, color="lava", mat="M_glow"); g.poly([(x * .6, z * .62) for x, z in a(1)], .13, color="yellow", mat="M_glow"); g.finish(loc=(.55, -.2 + 1.32, .63))
    # cogs on the furnace side, turned so they face the front corner
    gear("Roll", .82, 9, loc=(1.88, -.2, 1.75) if lv < 2 else (1.9, -.35, 1.9))
    if lv >= 2: gear("Roll2", .5, 7, color="metal_light", loc=(1.9, -.35 - .95, 1.05) if lv > 2 else (1.9, -1.3, 1.05))
    empty("Top", loc=(.55, -.2, 5.0)); export("buildings/refinery_l%d" % lv)

def build(want):
    if want("town_hall"): [town_hall(i) for i in (1, 2, 3, 4)]; row(["buildings/town_hall_l%d" % i for i in (1, 2, 3, 4)], SHOTS + "/bld_a_townhall.png", gap=9.5, h=11, size=(2000, 900))
    if want("armory"): armory(); armory_link(); ammo_crate(); row(["buildings/armory_l1", "buildings/armory_link_l1", "buildings/ammo_crate_l1"], SHOTS + "/bld_a_armory.png", gap=5.4, h=5, ortho=17.5); shot([("buildings/armory_l1", 0, 0, 0)], SHOTS + "/bld_a_armory_eye.png", size=(1400, 900), target=(0, 0, 1.75), dist=7.6, yaw=8, pitch=0, persp=30)
    if want("ammo"): [ammo_crate(i) for i in (1, 2, 3)]; row(["buildings/ammo_crate_l%d" % i for i in (1, 2, 3)], SHOTS + "/bld_a_ammo.png", gap=3.2, h=3.4)
    if want("refinery"): [refinery(i) for i in (1, 2, 3)]; row(["buildings/refinery_l%d" % i for i in (1, 2, 3)], SHOTS + "/bld_a_refinery.png", gap=5.2, h=4.6)
