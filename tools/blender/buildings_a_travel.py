"""Category 3: relay (a pocket lighthouse), citadel, jump_pad, portal."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_a_kit import *
from buildings_a_core import sides
from buildings_a_siren import deck, hub

def dish(s, M, r=.5, col="cloth", tip="red"):
    s.lathe([(0, 0), (r * .5, r * .1), (r, r * .42), (r * .95, r * .46), (r * .5, r * .18), (0, r * .1)], M, seg=12, color=col); s.rod(M @ Vector((0, 0, .03)), M @ Vector((0, 0, r * .8)), .035, seg=5, color="metal_dark"); s.ball(r * .16, M @ T(z=r * .85), seg=6, rings=4, color=tip)

def relay(lv):
    reset(); seed(50); m = K("relay"); h = {1: 3.5, 2: 4.1, 3: 4.7}[lv]; r0, r1 = (.98, .66) if lv < 3 else (1.05, .74)
    m.cyl(1.45, .9, T(z=-.6), seg=8, color="stone_dark", bevel=.12, shade=.3)
    for i in range(8): p = polar(1.32, 45 * i + 22.5, .0); m.pad(.95, .24, .14, T(p.x, p.y, .02, rz=45 * i - 67.5), color=mix("stone_dark", "stone", u(.3, 1.2) if lv < 3 else 1.2), ch=.04)
    # striped tower, a bit drunk
    n = 5; tilt = lambda z: .07 * math.sin(z * .9)
    for i in range(n):
        z0, z1 = .3 + (h - .3) * i / n, .3 + (h - .3) * (i + 1) / n; a, b = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        f = m.lathe([(a, z0), (b, z1)], seg=12, color="white" if i % 2 else "blue", smooth=False); m.vary(f, .06); m.ramp(f, .2, 2.2, .72)
    # door, windows
    N = T(0, r0 * .93, .3, rx=0); q = [(-.34, 0), (.34, 0), (.34, .8), (.2, 1.05), (0, 1.14), (-.2, 1.05), (-.34, .8)]
    m.poly([(x * 1.35, z * 1.1) for x, z in q], .16, N, color="wood_dark"); m.poly(q, .22, N, color="orange"); m.ball(.06, N @ T(-.18, .24, .5), seg=6, rings=4, color="gold", mat="M_metal")
    m.box(1.0, .5, .16, T(0, r0 + .28, .12), color="stone", bevel=.03)
    for a, z in ((52, 1.75), (100, 2.55), (200, 1.7)): R = r0 + (r1 - r0) * (z - .3) / (h - .3); p = polar(R * .95, a, z); m.window(Matrix.Translation(p) @ T(rz=a - 90), .32, .5)
    # gallery, lamp room, roof
    m.cyl(r1 * .95, .22, T(z=h - .2), r2=r1 * 1.5, seg=12, color="wood_dark"); m.cyl(r1 * 1.62, .16, T(z=h), seg=12, color="brass" if lv > 2 else "wood", bevel=.03, mat="M_metal" if lv > 2 else "M_vcol")
    for i in range(8): p = polar(r1 * 1.5, 45 * i, h + .15); e = polar(r1 * 1.5, 45 * i + 45, h + .15); m.box(.08, .08, .4, Matrix.Translation(p), color="white"); m.beam(p + Vector((0, 0, .38)), e + Vector((0, 0, .38)), .07, color="white", ext=.02)
    lh = .95 if lv < 3 else 1.15; lr = r1 * .82
    for i in range(6): p = polar(lr, 60 * i + 30, h + .15); m.box(.1, .1, lh, Matrix.Translation(p), color="metal_dark")
    m.cyl(lr * 1.08, .12, T(z=h + .15), seg=12, color="metal_dark")
    m.cone_roof(T(z=h + .12 + lh), [(r1 * 1.42, 0), (r1 * .95, .3), (r1 * .45, .66), (.08, 1.05)], seg=12, color="roof", dark="roof_dark"); top = h + 1.15 + lh
    m.rod((0, 0, top - .15), (0, 0, top + .25), .06, seg=6, color="metal_dark")
    # drop-off crate and fast-travel map board
    B = T(1.0, .78, .28, rz=-28); m.box(.62, .56, .5, B, color="wood", shade=.35)
    for sx in (-1, 1): m.box(.1, .64, .56, B @ T(sx * .28, 0, 0), color="wood_light")
    m.box(.42, .4, .12, B @ T(z=.46), color="gold", mat="M_metal"); m.ball(.1, B @ T(.05, .05, .6), seg=6, rings=4, color="cyan", mat="M_glow")
    m.box(.09, .09, .95, T(-1.05, .85, .25), color="wood_dark"); m.box(.66, .09, .5, T(-1.05, .88, .95, rz=22, ry=4), color="cloth", bevel=.02); m.box(.2, .11, .06, T(-1.12, .9, 1.2, rz=22, ry=35), color="red"); m.box(.2, .11, .06, T(-.96, .86, 1.15, rz=22, ry=-40), color="blue")
    if lv >= 2:   # solar petals
        for a in (0, 180): p = polar(r1 * 1.0, a, h * .62); e = polar(r1 * 1.0 + .75, a, h * .62 + .35); m.beam(p, e, .12, color="metal_dark"); m.box(.85, .95, .07, Matrix.Translation(e) @ T(rx=-32, z=-.02), color="steel_dark", bevel=.02); m.box(.74, .84, .08, Matrix.Translation(e) @ T(rx=-32), color="steel"); m.box(.05, .86, .1, Matrix.Translation(e) @ T(rx=-32), color="white"); m.box(.76, .05, .1, Matrix.Translation(e) @ T(rx=-32), color="white")
    if lv >= 3:
        for a in (12, 168, 212, 328): p = polar(1.42, a, -.5); e = polar(.82, a, 2.3); m.beam(p, e, .34, .5, color=mix("stone", "white", .25), bevel=.05); m.box(.44, .5, .2, Matrix.Translation(e) @ T(rz=a - 90), color="brass", mat="M_metal")
        m.flag(T(-r1 * 1.5, 0, h + 1.05, rz=180), .8, .45, "yellow"); m.box(.07, .07, 1.2, T(-r1 * 1.5, 0, h + .1), color="wood_dark")
    m.warp(lambda p: Vector((p.x + tilt(max(0, p.z - .3)), p.y, p.z))); m.finish()
    g = K("Glow"); g.lathe([(lr * .55, 0), (lr * .72, lh * .2), (lr * .72, lh * .65), (lr * .5, lh * .85), (0, lh * .85)], seg=12, color="yellow", mat="M_glow"); g.finish(loc=(tilt(h), 0, h + .27))
    s = K("Spin"); s.rod((0, 0, 0), (0, 0, .5), .05, seg=6, color="metal"); s.box(.9, .08, .08, T(z=.3), color="metal"); dish(s, T(.42, .05, .36, rx=-65), .42)
    if lv > 1: dish(s, T(-.42, -.05, .36, rx=65), .42)
    else: s.box(.2, .2, .2, T(-.42, 0, .24), color="yellow", bevel=.03)
    s.rod((0, 0, .4), (0, 0, 1.0), .035, seg=5, color="metal"); s.ball(.09, T(z=1.02), seg=6, rings=4, color="red", mat="M_glow"); s.finish(loc=(tilt(top), 0, top + .15)); empty("Top", loc=(tilt(top), 0, h + .7)); export("buildings/relay_l%d" % lv)

def citadel(lv):
    reset(); seed(70); m = K("citadel"); h = {1: 3.6, 2: 4.0, 3: 4.4}[lv]; w = 1.6
    m.box(3.9, 3.9, 1.0, T(z=-.6), color="stone_dark", bevel=.12, shade=.3)
    f = m.box(w * 2, w * 2, h - .3, T(z=.3), taper=.9, color="stone"); m.ramp(f, .3, h, .6)
    for s, (M, ww) in sides(w, w, .4).items():
        N = M @ T(rx=2.6)
        if s == "front":
            for sx in (-1, 1): m.stones(N @ T(sx * 1.08, 0, 0), 1.0, h - .7, 7, 2, d=.12)
            m.stones(N @ T(0, 0, 2.0), 1.3, h - 2.7, 3 if lv < 3 else 4, 2, d=.12)
        else: m.stones(N, ww * .96, h - .7, 6, 4, d=.12)
    # corner plates, thicker with every level
    for sx in (-1, 1):
        for sy in (-1, 1): m.beam((sx * w, sy * w, -.3), (sx * w * .92, sy * w * .92, h - .08), .46 + .06 * lv, bevel=.07, color=("steel_dark", "metal_dark", "gun")[lv - 1])
    if lv >= 2:
        for z in ((1.5,) if lv == 2 else (1.3, 2.6)): m.box(w * 2 + .34 - z * .06, w * 2 + .34 - z * .06, .22, T(z=z), color="brass", mat="M_metal", bevel=.03)
    # front door: blast door with ammo hatch
    D = T(0, w + .06, .4); m.box(1.36, .3, 1.75, D @ T(z=-.1), color="metal_dark", bevel=.06); m.box(1.08, .36, 1.5, D @ T(z=-.05), color="steel", bevel=.05, shade=.2)
    for z in (.3, .95): m.box(1.1, .4, .14, D @ T(z=z), color="yellow")
    m.torus(.2, .045, D @ T(0, .24, .75, rx=90), seg=10, sides=4, color="metal_light"); m.box(1.5, .7, .2, D @ T(0, .15, -.4), color="stone", bevel=.03)
    for sx in (-1, 1): m.lantern((sx * .98, w + .22, 1.72), .9)
    # ammo shelf at the left of the door
    A = T(-1.2, w + .12, .4); m.box(.6, .5, .45, A, color="leaf_dark", bevel=.04, shade=.3)
    for i in range(3): m.cyl(.075, .26, A @ T(-.18 + .18 * i, 0, .45), seg=6, color="brass", mat="M_metal"); m.cyl(.075, .13, A @ T(-.18 + .18 * i, 0, .71), r2=.01, seg=6, color="red")
    # battlements
    m.box(3.5, 3.5, .3, T(z=h - .02), color=mix("stone", "white", .25), bevel=.06); m.box(3.2, 3.2, .06, T(z=h + .27), color="wood_dark")
    for s, (M, ww) in sides(1.6, 1.6, h + .26).items():
        for i in range(4): m.box(.52, .34, .48 if i in (0, 3) else .4, M @ T((i - 1.5) * .96, -.02, 0), color=mix("stone", "white", u(0, .35)), bevel=.05)
        if s in ("left", "right") or (s == "back"): m.banner(M @ T(0, .12, -.35), .7, 1.6, "blue")
    # beacon mast on the back corner
    x, y = 1.05, -1.05; bh = h + 1.5 + .35 * lv
    m.cyl(.5, 1.1, T(x, y, h + .2), r2=.42, seg=8, color="blue", shade=.2); m.cyl(.43, .3, T(x, y, h + 1.0), r2=.38, seg=8, color="white"); m.rod((x, y, h + 1.3), (x, y, bh), .16, .12, seg=8, color="metal"); m.cyl(.3, .12, T(x, y, bh - .06), seg=10, color="metal_dark", bevel=.03)
    for i in range(3): p = polar(.27, 120 * i, 0); m.box(.05, .05, .5, T(x + p.x, y + p.y, bh), color="metal_dark")
    m.cone_roof(T(x, y, bh + .48), [(.42, 0), (.24, .2), (0, .5)], seg=8, color="roof")
    if lv >= 3:
        for sx, sy in ((-1, 1), (1, 1)):   # small corner turrets
            m.cyl(.36, .9, T(sx * 1.42, sy * 1.42, h - .7), r2=.5, seg=8, color="stone", shade=.3); m.cyl(.5, .75, T(sx * 1.42, sy * 1.42, h + .2), seg=8, color=mix("stone", "white", .25)); m.cone_roof(T(sx * 1.42, sy * 1.42, h + .92), [(.68, 0), (.4, .35), (0, 1.0)], seg=8, color="blue", dark="blue_dark"); m.ball(.08, T(sx * 1.42, sy * 1.42, h + 1.95), seg=6, rings=4, color="gold", mat="M_metal")
    m.finish()
    g = K("Glow"); g.lathe([(.2, 0), (.25, .1), (.25, .34), (.16, .44), (0, .44)], seg=10, color="yellow", mat="M_glow"); g.finish(loc=(x, y, bh + .06))
    s = K("Spin"); s.rod((0, 0, 0), (0, 0, .5), .045, seg=6, color="metal"); s.box(.7, .07, .07, T(z=.28), color="metal"); dish(s, T(.32, .04, .34, rx=-65), .36); s.box(.16, .16, .16, T(-.32, 0, .24), color="yellow"); s.finish(loc=(x, y, bh + .9))
    # light turret: twin (then quad) barrels behind a rounded shield
    gx, gy = -.25, .35; m2 = K("Yaw"); m2.cyl(.62, .2, seg=12, color="gun", bevel=.04); m2.cyl(.45, .3, T(z=.18), seg=10, color="yellow")
    for sx in (-1, 1): m2.box(.16, .5, .62, T(sx * .42, 0, .4), color="steel_dark", bevel=.04)
    yaw = m2.finish(loc=(gx, gy, h + .3)); p = K("Pitch"); bl = 1.25 + .1 * lv
    p.box(.66, .95, .5, T(0, -.08, -.25), color="steel", bevel=.08); p.box(1.05 + .12 * lv, .12, .72, T(0, .36, -.32, rx=-6), color="steel_dark" if lv < 3 else "gun", bevel=.05); p.cyl(.26, .36, T(.0, -.35, .2), seg=10, color="leaf_dark"); p.box(.2, .1, .12, T(0, .43, .22), color="lime", mat="M_glow")
    zs = (0,) if lv < 3 else (-.14, .14); k = 0
    for z in zs:
        for sx in (-1, 1):
            p.rod((sx * .19, .3, z), (sx * .19, bl, z), .085, seg=8, color="gun"); p.rod((sx * .19, bl - .22, z), (sx * .19, bl, z), .125, seg=8, color="brass" if lv > 1 else "metal", mat="M_metal")
    pit = p.finish(parent=yaw, loc=(0, 0, .78))
    for z in zs:
        for sx in (-1, 1): k += 1; empty("Muzzle" if k == 1 else "Muzzle%d" % k, pit, (sx * .19, bl + .03, z))
    empty("Top", loc=(x, y, bh + .3)); export("buildings/citadel_l%d" % lv)

def jump_pad():
    reset(); seed(4); m = K("jump_pad")
    m.box(1.94, 1.94, .74, T(z=-.6), color="steel_dark", bevel=.1, shade=.3)
    for i in range(4):
        N = T(rz=90 * i); m.pad(1.5, .12, .05, N @ T(0, .97, .01), color="yellow", ch=.02); m.lathe([(.16, .12), (.16, .2), (0, .24)], N @ T(.76, .76, 0), seg=8, color="orange", smooth=False)
    for z in (.17, .24, .31): m.torus(.66, .045, T(z=z, rx=-4), seg=16, sides=5, color="metal_light", mat="M_metal")
    P = T(0, 0, .33, rx=-4); m.lathe([(.7, 0), (.88, .02), (.9, .1), (.8, .16), (.74, .11), (0, .08)], P, seg=18, color="blue"); m.torus(.84, .075, P @ T(z=.1), seg=18, sides=5, color="yellow"); m.finish()
    g = K("Glow")
    for i, y in enumerate((-.3, .2)): g.poly([(-.42 + .05 * i, 0), (0, .3), (.42 - .05 * i, 0), (.42 - .05 * i, .16), (0, .46), (-.42 + .05 * i, .16)], .035, T(0, y - .08, .035, rx=-90), color=("cyan", "yellow")[i], mat="M_glow")
    g.finish(loc=(0, 0, .43), rot=(-4, 0, 0)); empty("Top", loc=(0, 0, .5)); export("buildings/jump_pad_l1")

def portal():
    reset(); seed(13); m = K("portal"); Z = 2.12; R = 1.3
    m.cyl(1.48, .78, T(z=-.6), seg=10, color="stone_dark", bevel=.08, shade=.3); m.cyl(1.2, .14, T(z=.14), seg=10, color="stone", bevel=.04)
    for i in range(10): p = polar(1.43, 36 * i + 18, 0); m.pad(.7, .15, .1, T(p.x, p.y, .0, rz=36 * i - 72), color=mix("stone_dark", "stone", u(.4, 1.3)), ch=.03)
    # ring of wonky stones, brass keys, purple crystals
    n = 12
    for i in range(n):
        a = 360 / n * (i + .5) + 90; M = T(0, 0, Z) @ T(ry=-a) ; k = i % 3 == 1
        m.box(.42 if not k else .5, .56 if not k else .68, .72, M @ T(R, 0, -.36, ry=u(-3, 3)), color="brass" if k else mix("stone_dark", "white", u(.25, .75)), mat="M_metal" if k else "M_vcol", bevel=.07, shade=.0)
        if k:
            for sy in (-1, 1): m.ball(.11, M @ T(R, sy * .35, 0), seg=6, rings=4, color="purple", mat="M_glow")
    m.torus(R - .17, .07, T(0, 0, Z, rx=90), seg=24, sides=5, color="purple_dark")
    for sx in (-1, 1): m.box(.62, .95, .95, T(sx * 1.08, 0, .2, ry=sx * -8), color="stone", bevel=.09, shade=.4); m.lathe([(.16, 0), (.2, .3), (0, .75)], T(sx * 1.18, .62, .22, ry=sx * 12), seg=5, color="purple", mat="M_glow", smooth=False); m.lathe([(.1, 0), (.13, .2), (0, .45)], T(sx * .92, .72, .22, ry=-sx * 14, rx=-10), seg=5, color="pink", mat="M_glow", smooth=False)
    m.lathe([(.12, 0), (.24, .3), (0, .72)], T(0, 0, Z + R + .2), seg=6, color="purple", mat="M_glow", smooth=False); m.lathe([(.3, 0), (.3, .12), (.16, .2)], T(0, 0, Z + R + .14), seg=8, color="brass", mat="M_metal"); m.finish()
    # swirl disc: spiral color bands, slightly dished so it catches light from both sides
    g = K("Glow"); rings, seg = 7, 30; rr = R - .2
    def make():
        V = [[g.bm.verts.new((rr * (j / rings) * math.cos(2 * math.pi * i / seg), .10 * (1 - (j / rings) ** 2) * s, rr * (j / rings) * math.sin(2 * math.pi * i / seg))) for i in range(seg)] for s in (1, -1) for j in range(1, rings + 1)]
        for s in (0, 1):
            c = g.bm.verts.new((0, .1 * (1 if s == 0 else -1), 0)); W = V[s * rings:(s + 1) * rings]
            for i in range(seg):
                j = (i + 1) % seg; q = (c, W[0][j], W[0][i]); g.bm.faces.new(q if s == 0 else q[::-1])
                for k in range(rings - 1): q = (W[k][i], W[k][j], W[k + 1][j], W[k + 1][i]); g.bm.faces.new(q if s == 0 else q[::-1])
    fs = g._add(make, Matrix(), color="purple", mat="M_glow", part=0, emit=0, smooth=True)
    for f in fs:
        for l in f.loops:
            v = l.vert.co; r = math.hypot(v.x, v.z) / rr; t = .5 + .5 * math.sin(3 * math.atan2(v.z, v.x) + r * 7.5); c = mix(mix("purple_dark", "purple", min(1, t * 1.6)), "cyan", max(0, t - .55) * 1.8); l[g.col] = tuple(x * .8 for x in mix("ice", c, min(1, r * 2.6))[:3]) + (1.0,)
    g.finish(loc=(0, 0, Z)); empty("Top", loc=(0, 0, Z)); export("buildings/portal_l1")

def build(want):
    B = "buildings/"
    if want("relay"): [relay(i) for i in (1, 2, 3)]
    if want("citadel"): [citadel(i) for i in (1, 2, 3)]
    if want("jump_pad"): jump_pad()
    if want("portal"): portal()
    if want("relay") or want("jump_pad") or want("portal"): row([B + "relay_l1", B + "relay_l2", B + "relay_l3", B + "portal_l1", B + "jump_pad_l1"], SHOTS + "/bld_a_travel.png", gap=4.6, h=7.4, ortho=23)
    if want("citadel"): row([B + "citadel_l%d" % i for i in (1, 2, 3)], SHOTS + "/bld_a_citadel.png", gap=6.4, h=7.2, ortho=20)
