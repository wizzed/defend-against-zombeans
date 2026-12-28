"""Category 2: siren (6 levels), satellite_siren, amplifier, hush_wall."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_a_kit import *
from buildings_a_core import sides, gear

HEIGHT = {1: 9, 2: 12, 3: 15, 4: 18, 5: 22, 6: 27}

def lamp(name, r, loc, color="red", parent=None, cage=None):
    """Beacon bulb as its own pulsing object. The bracket stays on `cage` (the static mesh)."""
    g = K(name); g.lathe([(r * .9, 0), (r, r * .35), (r * .96, r * .9), (r * .62, r * 1.45), (0, r * 1.65)], seg=12, color=color, mat="M_glow"); o = g.finish(loc=loc, parent=parent)
    if cage:
        x, y, z = loc; cage.cyl(r * 1.35, r * .4, T(x, y, z - r * .4), seg=12, color="metal_dark", bevel=r * .1)
        for i in range(4):
            c = [T(x, y, z, rz=45 + 90 * i) @ Vector(p) for p in ((r * 1.18, 0, 0), (r * 1.22, 0, r * .9), (r * .75, 0, r * 1.7), (0, 0, r * 1.95))]
            cage.tube(c, r * .09, sides=4, color="metal_dark")
    return o

def console(m, lv):
    """The desk you crank the end of the world on. Player stands at +Y. Returns nothing, adds Needle and Lever objects."""
    y = 1.32; trim = {1: "wood", 2: "yellow", 3: "yellow", 4: "brass", 5: "brass", 6: "gold"}[lv]; body = {1: TEAL_D, 2: TEAL_D, 3: "steel_dark", 4: "steel_dark", 5: "gun", 6: "crimson_dark"}[lv]
    m.box(2.2, .95, .9, T(0, y, .1), color=body, bevel=.06, shade=.35)
    for i in range(3): m.pad(.62, .62, .07, T(-.7 + .7 * i, y + .46, .2), color=lin(body, 1.5), ch=.04)
    for sx in (-1, 1): m.box(.16, 1.05, 1.0, T(sx * 1.1, y, .08), color=trim, bevel=.03)
    # sloping desk with buttons
    D = T(0, y + .5, .92, rx=-24)
    m.box(2.36, .74, .12, D @ T(0, -.36, 0), color=trim, bevel=.03); m.box(2.1, .56, .06, D @ T(0, -.34, .1), color="gun")
    for i, c in enumerate(("lime", "yellow", "orange", "red")): m.cyl(.085, .08, D @ T(.82 - .22 * i, -.26, .15), seg=8, color=c, mat="M_glow" if i in (0, 3) else "M_vcol", bevel=.02)
    for i in range(3): m.box(.07, .2, .1, D @ T(-.1 - .13 * i, -.3, .15), color="metal_light")
    # tall dial board leaning back a little
    B = T(0, y - .28, 1.0, rx=8)
    m.box(2.1, .3, 1.42, B, color=body, bevel=.06, shade=.2); m.box(2.24, .36, .12, B @ T(z=1.38), color=trim, bevel=.03)
    C = B @ T(.22, .16, .74, rx=-90); R = .56
    m.cyl(R * 1.16, .1, C, seg=20, color="brass", mat="M_metal", bevel=.03); m.cyl(R, .13, C, seg=20, color="#fff0cc")
    n = 14   # volume arc: calm green to siren red
    for i in range(n):
        a = 215 - 250 * (i + .5) / n; t = i / (n - 1); col = mix("lime", "yellow", t * 2) if t < .5 else mix("yellow", "red", t * 2 - 1)
        p = polar(R * .77, a); m.box(.17, .125, .15, C @ T(-p.x, -p.y, 0, rz=a + 90) , color=col)
    m.cyl(.09, .2, C, seg=8, color="ink")
    # stay-calm lamp (green) and a speaking tube
    m.cyl(.16, .1, B @ T(-.72, .14, 1.02, rx=-90), seg=10, color="metal_dark")
    for i in range(3): m.box(.4, .04, .05, B @ T(-.72, .15, .45 + .12 * i), color="ink")
    g = K("Calm"); g.ball(.13, seg=8, rings=6, color="lime", mat="M_glow"); g.finish(loc=(B @ Vector((-.72, .24, 1.02))))
    piv = bpy.data.objects.new("Dial", None); bpy.context.scene.collection.objects.link(piv); piv.matrix_world = B @ T(.22, .31, .74, rx=-90)
    h = K("Needle"); h.poly([(-.05, -.12), (.05, -.12), (.03, .44), (-.03, .44)], .05, T(rx=90) @ T(z=0, rx=0) , color="red"); h.finish(parent=piv)
    # lever slot on the side of the desk, a fat red knob you want to grab
    m.box(.3, .8, .34, T(-1.34, y + .06, .78), color="metal_dark", bevel=.04); m.box(.1, .7, .03, T(-1.34, y + .06, 1.12), color="ink"); m.box(.26, .5, .8, T(-1.34, y + .06, 0), color=body)
    L = K("Lever"); L.rod((0, 0, 0), (0, 0, .82), .055, seg=8, color="metal_light", mat="M_metal"); L.ball(.17, T(z=.88), seg=10, rings=7, color="red"); L.finish(loc=(-1.34, y + .06, .98), rot=(24, 0, 0))

def base(m, lv):
    c = {1: "stone_dark", 2: "stone_dark", 3: "stone", 4: "stone", 5: "metal_dark", 6: "gun"}[lv]
    f = m.box(3.72, 3.72, .75, T(z=-.6), color=c, bevel=.03, shade=.35)
    for s, (M, w) in sides(1.82, 1.82).items():
        if lv < 5: m.stones(M @ T(y=-.02, z=-.05), w * .95, .2, 1, 5, d=.12)
        else:
            for i in range(8): m.pad(.42, .18, .1, M @ T((i - 3.5) * .45, 0, -.03), color="yellow" if i % 2 else "ink", ch=.02)
    if lv < 3:
        for i in range(6): m.box(.55, 3.3, .07, T(-1.45 + .58 * i, 0, .13, rz=u(-1.5, 1.5)), color=mix("wood_dark", "wood", u(.1, 1)))
    else: m.box(3.3, 3.3, .1, T(z=.13), color=mix("metal_dark", "metal", .4), bevel=.03)
    if lv >= 4:   # ground shockwave drivers: subwoofers in the plinth corners
        for sx in (-1, 1):
            for sy in (-1, 1):
                if sy > 0: continue
                N = T(sx * 1.45, -.75, .2, rz=-90 * sx)
                m.box(1.3, .8, 1.3, N, color="gun", bevel=.08, shade=.2)
                Q = N @ T(0, .4, .65, rx=-90); m.lathe([(.5, 0), (.5, .08), (.42, .1), (.24, .02), (.16, .05), (0, .12)], Q, seg=12, color="crimson"); m.torus(.47, .05, Q @ T(z=.06), seg=12, sides=4, color="brass", mat="M_metal")

def lattice(m, z0, z1, w0, w1, bays, leg="metal_dark", brace=RUST, th=.22, bt=.12):
    """Four tapered legs with fat X braces."""
    W = lambda z: w0 + (w1 - w0) * (z - z0) / (z1 - z0)
    cs = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for sx, sy in cs: m.beam((sx * w0, sy * w0, z0), (sx * w1, sy * w1, z1), th, bevel=.03, color=leg)
    for i in range(bays):
        a, b = z0 + (z1 - z0) * i / bays, z0 + (z1 - z0) * (i + 1) / bays; wa, wb = W(a), W(b)
        for j in range(4):
            p, q = cs[j], cs[(j + 1) % 4]; f = []
            f += m.beam((p[0] * wa, p[1] * wa, a), (q[0] * wb, q[1] * wb, b), bt, color=brace); f += m.beam((q[0] * wa, q[1] * wa, a), (p[0] * wb, p[1] * wb, b), bt, color=mix(brace, "ink", .25))
            f += m.beam((p[0] * wb, p[1] * wb, b), (q[0] * wb, q[1] * wb, b), bt * 1.3, color=leg)
        for sx, sy in cs: m.box(th * 1.5, th * 1.5, th * 1.2, T(sx * wb, sy * wb, b - th * .6), color="brass" if leg != "metal_dark" else "metal", mat="M_metal")

def deck(m, z, r, col="metal_dark", rail="yellow", seg=8):
    m.cyl(r, .2, T(z=z), seg=seg, color=col, bevel=.04); m.cyl(r * .75, .3, T(z=z - .28), r2=r * .97, seg=seg, color=mix(col, "ink", .4))
    for i in range(seg):
        a, b = polar(r * .94, 360 / seg * i, z + .2), polar(r * .94, 360 / seg * (i + 1), z + .2)
        m.box(.1, .1, .62, Matrix.Translation(a), color=rail); m.beam(a + Vector((0, 0, .6)), b + Vector((0, 0, .6)), .09, color=rail, ext=.03)

def hub(m, r, h, z=0, col="metal_dark"):
    m.lathe([(r * .7, z - h * .5), (r, z - h * .35), (r, z + h * .35), (r * .7, z + h * .5), (0, z + h * .55)], seg=10, color=col, smooth=False, shade=.25); m.torus(r * 1.02, .05, T(z=z), seg=10, sides=4, color="brass", mat="M_metal")

def cluster(name, z, n, L, R, off, tilt=0, paint=("red",), glow=False, parent=None, a0=0, r=.4, h=1.0, inner="crimson_dark", band="white", lip="white", seg=12, core="brass"):
    """n megaphones on a hub, rotating about the mast."""
    c = K(name); hub(c, r, h)
    for i in range(n):
        a = a0 + 360 * i / n; M = T(rz=a) @ T(0, off, 0, rx=tilt if not hasattr(tilt, "__len__") else tilt[i % len(tilt)])
        c.horn(M, L, R, paint=paint[i % len(paint)], glow=glow, inner=inner, band=band, lip=lip, seg=seg, core=core); c.beam(T(rz=a) @ Vector((0, 0, 0)), T(rz=a) @ Vector((0, off - .1 * L, 0)), .2, color="metal_dark")
    return c.finish(loc=(0, 0, z), parent=parent)

def siren(lv):
    reset(); seed(60 + lv); m = K("siren"); H = HEIGHT[lv]
    base(m, lv); console(m, lv); keep = set(m.bm.verts); OFF = -.3 if lv == 1 else -.62   # the tower stands behind the desk
    if lv == 1:
        # one crooked rusty pole on three struts, patched and bandaged
        pts = [(0, -.35, .1), (.06, -.36, 2.4), (-.08, -.32, 4.7), (0, -.3, 6.9)]
        for a, b, r0, r1 in zip(pts, pts[1:], (.36, .3, .25), (.31, .26, .21)):
            f = m.rod(a, b, r0, r1, seg=10, color=RUST, smooth=False); m.vary(f, .15); m.rust(f, .4, "metal"); m.lathe([(r1 * 1.1, -.1), (r1 * 1.55, -.06), (r1 * 1.55, .1), (r1 * 1.1, .14)], Matrix.Translation(b), seg=10, color="metal_dark", smooth=False)
        for a in (90, 210, 330): p = polar(1.35, a - 180, .15); m.beam((p.x, p.y - .35 * 0, .15), (0, -.35, 3.0), .16, color="wood_dark"); m.box(.4, .4, .16, T(p.x, p.y, .15), color="metal_dark")
        for i in range(9): m.beam((-.3, -.05, 2.2 + .5 * i), (.3, -.05, 2.2 + .5 * i), .08, color="metal")
        m.pad(.36, .5, .1, T(.02, -.03, 3.0, ry=12), color="yellow", ch=.03)
        m.tube([(.85, .8, .8), (1.0, .2, .4), (.6, -.3, .9), (.34, -.4, 2.2), (.3, -.38, 4.4), (.24, -.34, 6.7)], .07, sides=6, color="ink")
        for z in (1.5, 4.0, 5.6): m.torus(.36, .06, T(0, -.34, z, rx=8), seg=8, sides=4, color="rope")
        s = K("Spin"); hub(s, .36, .8)
        s.horn(T(0, .5, .12, rx=6), 1.75, .98, paint="red"); s.horn(T(0, -.45, -.05, rz=180, rx=-5), 1.35, .74, paint="orange"); s.box(.6, .3, .1, T(0, 0, .4), color="metal")
        s.finish(loc=(0, -.3, 7.45)); m.rod((0, -.3, 6.8), (0, -.3, 8.25), .13, seg=8, color="metal_dark"); lamp("Glow", .3, (0, -.3, 8.35), cage=m)
    elif lv == 2:
        lattice(m, .15, 8.4, .95, .38, 4, brace=RUST, th=.2, bt=.13)
        m.rod((0, 0, 8.2), (0, 0, 11.0), .2, .15, seg=8, color="metal"); m.box(1.05, 1.05, .22, T(z=8.35), color="yellow", bevel=.04)
        m.tube([(.4, .6, .8), (.25, 0, 1.6), (.12, 0, 5), (.1, 0, 8.4)], .1, sides=6, color="red")
        m.lathe([(.3, 0), (.42, .15), (.42, .95), (.3, 1.1), (.14, 1.15), (.14, 1.35), (0, 1.38)], T(1.25, .1, .15), seg=10, color="crimson", shade=.3); m.torus(.43, .05, T(1.25, .1, .75), seg=10, sides=4, color="yellow")  # overdrive tank
        m.tube([(1.25, .1, 1.45), (1.2, .1, 1.8), (.7, 0, 1.9), (.5, -.1, 1.6)], .09, color="brass", mat="M_metal")
        cluster("Spin", 9.7, 3, 1.75, .98, .45, (4, -4, 2), ("red", "orange", "red"), a0=20); lamp("Glow", .34, (0, 0, 11.25), cage=m)
    elif lv == 3:
        lattice(m, .15, 7.0, 1.0, .7, 3, leg="gun", brace="yellow", th=.27, bt=.14); deck(m, 7.0, 1.55)
        lattice(m, 7.2, 11.2, .62, .4, 2, leg="gun", brace="yellow", th=.22, bt=.12); m.box(1.2, 1.2, .24, T(z=11.1), color="crimson", bevel=.05)
        m.rod((0, 0, .2), (0, 0, 11.2), .2, seg=8, color=RUST); m.rod((0, 0, 11.2), (0, 0, 13.7), .2, seg=8, color="metal")
        for sx in (-1, 1): m.horn(T(sx * .95, .8, 7.95, rz=-sx * 35, rx=-8), .9, .42, paint="yellow", seg=10)
        cluster("Spin", 12.4, 4, 1.9, 1.02, .5, (3, -5), ("red", "white"), band="red", a0=45, r=.46, h=1.1)
        s = K("Spin2"); s.cyl(.42, .16, seg=10, color="metal_dark"); s.box(.5, .32, .5, T(0, -.05, .16), color="gun", bevel=.05); s.lathe([(.18, 0), (.36, .22), (.3, .22), (0, .1)], T(0, .12, .42, rx=-90), seg=10, color="amber", mat="M_glow"); s.lathe([(.18, 0), (.36, .22), (.3, .22), (0, .1)], T(0, -.2, .42, rx=90), seg=10, color="amber", mat="M_glow"); s.finish(loc=(0, 0, 13.65)); lamp("Glow", .32, (0, 0, 14.4), cage=m)
        m.rod((0, 0, 13.6), (0, 0, 14.3), .1, seg=6, color="metal_dark")
    elif lv == 4:
        lattice(m, .15, 6.6, 1.05, .9, 2, leg="gun", brace="brass", th=.36, bt=.18); f = m.lathe([(.7, .2), (.6, 2.0), (.55, 6.6)], seg=8, color="metal", smooth=False, shade=.3); m.vary(f, .1)
        deck(m, 6.6, 1.9, "crimson_dark", "brass"); f = m.lathe([(.75, 6.8), (.62, 8.0), (.6, 11.5)], seg=8, color="metal", smooth=False); m.vary(f, .12); m.rust(f, .4)
        for i in range(4): p = polar(.78, 45 + 90 * i); q = polar(.54, 45 + 90 * i); m.beam((p.x, p.y, 6.8), (q.x, q.y, 11.4), .24, color="gun", bevel=.03)
        deck(m, 11.4, 1.6, "crimson_dark", "brass"); m.rod((0, 0, 11.4), (0, 0, 16.6), .32, .26, seg=8, color="metal"); m.rod((0, 0, 16.5), (0, 0, 17.0), .4, .3, seg=8, color="crimson_dark")
        cluster("Spin", 14.6, 3, 2.3, 1.3, .55, 2, ("red",), a0=0, r=.62, h=1.5); cluster("Spin2", 9.3, 3, 1.7, .95, .75, -8, ("orange",), a0=60, r=.86, h=1.0, band="gun")
        lamp("Glow", .5, (0, 0, 17.2), cage=m)
        for i in range(3): p = polar(.55, 120 * i + 30); m.tube([(p.x, p.y, 11.6), (p.x * 1.2, p.y * 1.2, 12.4), (p.x * .9, p.y * .9, 13.4)], .09, color="red")
        for sx in (-1, 1): m.tube([(sx * .9, .7, .6), (sx * .75, .2, 1.4), (sx * .62, 0, 3), (sx * .6, 0, 6.6)], .14, color="red" if sx < 0 else "yellow")
    elif lv == 5:
        # riveted broadcast spire with a tesla crown
        prof = [(1.22, .15), (1.16, .9), (1.08, 3.2), (.95, 6.5), (.8, 10.5)]
        f = m.lathe(prof, seg=8, color="metal", smooth=False); m.vary(f, .12); m.rust(f, .2, "steel_dark"); m.ramp(f, .1, 6, .55)
        for z, r in ((3.2, 1.14), (6.5, .98), (9.2, .87)): m.lathe([(r * 1.02, z - .16), (r * 1.14, z - .1), (r * 1.14, z + .1), (r * 1.02, z + .16)], seg=8, color="crimson", smooth=False)
        for i in range(4):
            a = 45 + 90 * i; p = [polar(r, a, z) for r, z in ((1.5, .15), (1.36, 3.2), (1.12, 7.4), (.7, 10.4))]
            for s, t in zip(p, p[1:]): m.beam(s, t, .3, .34, color="gun", bevel=.04, ext=.05)
        for z in (4.2, 5.4, 7.6): m.box(.5, .3, .62, T(0, .98 - z * .02, z), color="lava", mat="M_glow"); m.box(.64, .26, .78, T(0, .96 - z * .02, z - .08), color="gun")
        deck(m, 10.4, 1.7, "gun", "crimson"); m.rod((0, 0, 10.5), (0, 0, 18.2), .42, .28, seg=8, color="metal_dark")
        cluster("Spin", 15.3, 4, 2.3, 1.22, .75, 8, ("crimson",), glow=True, inner="lava", a0=0, r=.72, h=1.6, band="gun", lip="brass", core="yellow"); cluster("Spin2", 12.4, 4, 1.9, 1.05, .8, -20, ("gun",), glow=True, inner="lava", a0=45, r=.78, h=1.2, band="crimson", lip="brass", core="yellow")
        for i, r in enumerate((.95, .78, .6)): m.torus(r, .13, T(z=17.3 + .62 * i), seg=14, sides=6, color="purple", mat="M_glow"); m.cyl(r * .5, .5, T(z=17.05 + .62 * i), seg=8, color="gun")
        for i in range(3): p = polar(.5, 120 * i, 19); q = polar(1.05, 120 * i, 20.4); m.tube([p, polar(1.0, 120 * i, 19.5), q, polar(.75, 120 * i, 21.5)], .12, r_end=.03, sides=5, color="brass", mat="M_metal")
        m.cyl(.62, .3, T(z=18.95), seg=10, color="gun", bevel=.06); lamp("Glow", .62, (0, 0, 19.6), cage=m)
        for sx in (-1, 1): m.tube([(sx * 1.0, .9, .7), (sx * 1.25, .35, 1.6), (sx * 1.12, .1, 4), (sx * .9, 0, 8), (sx * .8, 0, 10.4)], .16, color="crimson")
    else:
        # DOOM ARRAY: a black talon tower holding a crimson eye above a wheel of screaming horns.
        # The wheel sits low so that the eye clears it when seen from the ground.
        ZR, ZE = 16.6, 20.6
        f = m.lathe([(1.25, .15), (1.2, 1.0), (1.05, 3.6), (.95, 8), (.95, 11.2), (1.35, 12.6)], seg=8, color="gun", smooth=False); m.vary(f, .15); m.rust(f, .22, "crimson_dark"); m.ramp(f, .1, 6, .6)
        for i in range(4):   # flying buttress talons
            a = 45 + 90 * i; p = [polar(r, a, z) for r, z in ((1.62, .1), (1.75, 1.8), (1.5, 5), (1.2, 8.6), (1.45, 12))]
            for q, t, w in zip(p, p[1:], (.55, .5, .42, .36)): m.beam(q, t, w, w, color="metal_dark", bevel=.05, ext=.06)
            for r, z in ((1.85, 2.9), (1.65, 5.2), (1.45, 7.5)): q = polar(r, a, z); w = polar(r + .95, a, z + .6); m.rod(q, w, .27, .01, seg=5, color="crimson")
        for z in (3.2, 5.6, 8.0, 10.4): r = 1.12 - z * .014; m.lathe([(r, z - .22), (r * 1.2, z - .13), (r * 1.2, z + .13), (r, z + .22)], seg=8, color="gold", mat="M_metal", smooth=False)
        for i in range(4):
            for z in (3.9, 6.3, 8.7): N = T(rz=90 * i) @ T(0, .84, z); m.poly([(-.24, .1), (0, -.3), (.24, .1), (.24, .8), (0, 1.2), (-.24, .8)], .2, N, color="lava", mat="M_glow")
        deck(m, 12.5, 2.2, "gun", "gold"); m.rod((0, 0, 12.6), (0, 0, 18.6), .7, .55, seg=8, color="metal_dark")
        for i in range(3): m.torus(.78, .14, T(z=17.2 + .5 * i), seg=12, sides=5, color="purple", mat="M_glow")
        for i in range(5):   # claws around the eye, open in front
            a = 90 + 72 * (i + .5); m.tube([polar(r, a, z) for r, z in ((.4, 18.2), (1.6, 18.45), (2.45, 19.6), (2.5, 21.0), (1.7, 22.6))], .34, r_end=.05, sides=6, color="gun"); m.ball(.27, Matrix.Translation(polar(2.5, a, 19.9)), seg=6, rings=4, color="gold", mat="M_metal")
        g = K("Glow"); g.ball(1.75, seg=16, rings=12, color="crimson", mat="M_glow")
        for a in (0, 120, 240):   # three slit eyes, so one always stares at you
            for rr, w, h, c, mt in ((1.62, .95, .8, "yellow", "M_glow"), (1.72, .2, .72, "ink", "M_vcol")):
                n = 14; V = [(w * math.cos(2 * math.pi * i / n), h * math.sin(2 * math.pi * i / n)) for i in range(n)]
                def make(V=V, k=rr + .17):
                    pt = lambda x, z: g.bm.verts.new((x, math.sqrt(max(.01, k * k - x * x - z * z)), z)); ce = pt(0, 0); vs = [pt(x, z) for x, z in V]; md = [pt(x * .55, z * .55) for x, z in V]
                    for i in range(n): j = (i + 1) % n; g.bm.faces.new((ce, md[j], md[i])); g.bm.faces.new((md[i], md[j], vs[j], vs[i]))
                g._add(make, T(rz=a, rx=-6), **g._kw({"color": c, "mat": mt}, True))
        g.finish(loc=(0, 0, ZE))
        s = K("Spin"); Rg = 3.7; n = 8   # the great wheel
        for z in (-.85, .85): s.torus(Rg, .36, T(z=z), seg=24, sides=6, color="gun"); s.torus(Rg, .17, T(z=z * 1.5), seg=24, sides=4, color="gold", mat="M_metal")
        for i in range(n):
            N = T(rz=360 / n * i); s.horn(N @ T(0, Rg - .2, 0, rx=-4), 2.35, 1.42, paint="crimson" if i % 2 else "red", glow=True, inner="lava", band="gun", lip="gold", core="yellow", seg=12)
            M = T(rz=360 / n * (i + .5)); s.box(.5, .55, 1.9, M @ T(0, Rg, -.95), color="metal_dark", bevel=.05); s.rod(M @ Vector((0, Rg, 1.1)), M @ Vector((0, Rg + .7, 2.6)), .3, .01, seg=5, color="crimson")
        for i in range(4): a = 90 * i; s.tube([polar(r, a, z) for r, z in ((.6, -2.9), (1.9, -2.8), (3.1, -2.0), (Rg, -.9))], .3, sides=6, color="metal_dark")
        s.lathe([(.7, -3.4), (1.2, -3.2), (1.2, -2.6), (.7, -2.4)], seg=12, color="gold", mat="M_metal", smooth=False); s.finish(loc=(0, 0, ZR))
        m.rod((0, 0, 22.1), (0, 0, 25.0), .34, .22, seg=8, color="metal_dark"); m.lathe([(.4, 22.0), (.9, 22.2), (.5, 22.6)], seg=10, color="gold", mat="M_metal", smooth=False)
        cluster("Spin2", 24.0, 4, 1.7, .95, .45, 14, ("gun",), glow=True, inner="lava", a0=0, r=.6, h=1.1, band="crimson", lip="gold", core="yellow", seg=12)
        for i in range(6): m.rod(polar(.3, 60 * i, 24.8), polar(1.0, 60 * i, 26.2), .18, .01, seg=5, color="gold", mat="M_metal")
        m.lathe([(.3, 24.6), (.55, 24.9), (.32, 25.4), (.14, 26.0), (0, 27.0)], seg=8, color="crimson", mat="M_glow")
        for sx in (-1, 1): m.tube([(sx * .9, .9, .7), (sx * 1.3, .4, 1.6), (sx * 1.2, .1, 4), (sx * 1.05, 0, 8), (sx * .95, 0, 12.3)], .2, color="crimson")
    for v in m.bm.verts:
        if v not in keep: v.co.y += OFF
    m.finish(); empty("Top", loc=(0, -.3 if lv == 1 else 0, H))
    for o in bpy.data.objects:
        if o.name in ("Spin", "Spin2", "Glow", "Top"): o.location.y += OFF
    export("buildings/siren_l%d" % lv)

# ---------------------------------------------------------------- satellite siren: a gramophone lure

def satellite(lv):
    reset(); seed(80); m = K("satellite_siren"); h = {1: 5.3, 2: 6.1, 3: 6.9}[lv]
    m.cyl(1.4, .8, T(z=-.6), seg=8, color="stone_dark", bevel=.1, shade=.3); m.cyl(1.1, .16, T(z=.18), seg=8, color="yellow")
    for a in (90, 210, 330):
        p, q = polar(1.15, a, .2), polar(.18, a, 3.1); m.beam(p, q, .2, color="wood", bevel=.03); m.box(.42, .42, .16, Matrix.Translation(p) @ T(rz=a), color="metal_dark")
    m.rod((0, 0, .2), (0, 0, h), .2, .15, seg=8, color=TEAL, shade=.3); m.lathe([(.2, 2.9), (.36, 2.98), (.36, 3.25), (.2, 3.34)], seg=8, color="brass", mat="M_metal", smooth=False)
    m.box(1.0, .8, .72, T(0, .52, .3, rz=0), color="wood", bevel=.06, shade=.3); m.box(1.1, .9, .1, T(0, .52, 1.0), color="wood_dark", bevel=.02); m.cyl(.32, .05, T(0, .52, 1.1), seg=14, color="ink"); m.cyl(.12, .07, T(0, .52, 1.1), seg=8, color="red"); m.beam((.38, .3, 1.2), (.12, .62, 1.17), .05, color="brass")
    m.cyl(.13, .05, T(-.2, .92, .6, rx=-90), seg=8, color="lime", mat="M_glow"); m.cyl(.1, .06, T(.2, .92, .6, rx=-90), seg=8, color="red")
    if lv >= 2:   # dish
        D = T(.95, .1, 3.75, rx=-55, rz=-20); m.beam((0, 0, 3.4), (.95, .1, 3.75), .14, color="metal_dark"); m.lathe([(0, 0), (.45, .08), (.8, .32), (.76, .34), (.4, .15), (0, .08)], D, seg=12, color="cloth"); m.rod(D @ Vector((0, 0, .05)), D @ Vector((0, 0, .6)), .05, seg=5, color="red"); m.ball(.12, D @ T(z=.62), seg=6, rings=4, color="red")
    if lv >= 3:
        for a in (30, 150, 270): p = polar(1.05, a, .2); m.rod(p, p + Vector((0, 0, .9)), .2, seg=8, color="purple"); m.ball(.24, Matrix.Translation(p + Vector((0, 0, 1.0))), seg=8, rings=5, color="purple", mat="M_glow"); m.torus(.24, .05, Matrix.Translation(p + Vector((0, 0, .75))), seg=8, sides=4, color="brass", mat="M_metal")
    s = K("Spin"); hub(s, .34, .7)
    P = [("yellow", "red"), ("orange", "white"), ("yellow", "red")]
    if lv == 1: s.horn(T(0, .3, .1, rx=8), 1.7, 1.12, paint="yellow", band="red", inner=TEAL_D); s.box(.4, .55, .4, T(0, -.55, -.2), color="metal_dark", bevel=.05)
    else:
        for i in range(lv): s.horn(T(rz=360 / lv * i) @ T(0, .3, 0, rx=6), 1.55, 1.0 if lv == 2 else .95, paint=P[i][0], band=P[i][1], inner=TEAL_D, seg=12)
    s.finish(loc=(0, 0, h + .3)); m.rod((0, 0, h), (0, 0, h + .85), .1, seg=6, color="metal_dark"); lamp("Glow", .24, (0, 0, h + .92), "purple" if lv == 3 else "orange", cage=m)
    m.finish(); empty("Top", loc=(0, 0, h + 1.5)); export("buildings/satellite_siren_l%d" % lv)

def speaker(m, M, w, h, d, cones, col="gun", cone="orange", trim="brass"):
    m.box(w, d, h, M, color=col, bevel=.07, shade=.25)
    for sx in (-1, 1):
        for z in (0, h - .2): m.box(.22, d + .08, .22, M @ T(sx * (w / 2 - .08), 0, z), color=trim, mat="M_metal")
    for x, z, r in cones:
        N = M @ T(x, d / 2, z, rx=-90); m.torus(r, .09 * r + .02, N @ T(z=.03), seg=14, sides=5, color=trim, mat="M_metal"); m.lathe([(r * .98, .05), (r * .8, .09), (r * .42, .02), (r * .34, .05), (r * .2, .12), (0, .15)], N, seg=14, color=cone); m.ball(r * .3, N @ T(z=.04, s=(1, 1, .55)), seg=8, rings=5, color="ink")

def amplifier():
    reset(); seed(5); m = K("amplifier")
    m.box(2.8, 2.6, .8, T(z=-.6), color="wood_dark", bevel=.1, shade=.3)
    for i in range(5): m.box(.52, 2.5, .07, T(-1.08 + .54 * i, 0, .18), color=mix("wood", "wood_light", u(0, .8)))
    speaker(m, T(0, 0, .24, rz=-2), 2.3, 1.55, 1.35, [(-.56, .78, .5), (.56, .78, .5)], "purple_dark", "orange")
    speaker(m, T(.05, -.02, 1.79, rz=5), 1.95, 1.0, 1.15, [(-.5, .52, .36), (.5, .52, .36)], "purple", "yellow")
    A = T(-.03, 0, 2.8, rz=-4); m.box(1.75, .95, .5, A, color="cloth", bevel=.05, shade=.15); m.box(1.55, .1, .3, A @ T(0, .44, .1), color="gun")
    for i in range(4): m.cyl(.08, .1, A @ T(-.55 + .25 * i, .49, .25, rx=-90), seg=8, color=("red", "white", "white", "yellow")[i])
    m.cyl(.09, .1, A @ T(.6, .49, .25, rx=-90), seg=8, color="lime", mat="M_glow")
    for sx in (-1, 1): m.tube([(sx * 1.15, -.3, .9), (sx * 1.5, -.3, 1.1), (sx * 1.45, -.25, 2.2), (sx * .95, -.2, 2.4)], .09, color="red")
    m.finish(); g = K("Glow")
    for i, h in enumerate((.42, .6, .42)): g.lathe([(.15, 0), (.17, .1), (.17, h * .7), (.1, h * .95), (0, h)], T(-.45 + .45 * i, 0), seg=8, color="amber", mat="M_glow"); g.cyl(.2, .1, T(-.45 + .45 * i, 0, -.02), seg=8, color="brass", mat="M_metal")
    g.finish(loc=(-.03, 0, 3.32)); empty("Top", loc=(0, 0, 4)); export("buildings/amplifier_l1")

# ---------------------------------------------------------------- hush wall: mattresses against the noise

def cushion(m, w, h, d, M, col, tuft="white"):
    """Puffy panel facing +Y with a button in the middle."""
    def make():
        V = m.bm.verts.new; n = 5; g = []
        for j in range(n):
            r = []
            for i in range(n):
                a, b = i / (n - 1) * 2 - 1, j / (n - 1) * 2 - 1; e = max(abs(a), abs(b)); r.append(V((a * w / 2, d * (1 - e ** 3.2) * (.55 if i == j == 2 else 1), (b + 1) / 2 * h)))
            g.append(r)
        for j in range(n - 1):
            for i in range(n - 1):   # split every quad along the diagonal that runs to the pillow's corner
                a, b, c, e = g[j][i + 1], g[j][i], g[j + 1][i], g[j + 1][i + 1]
                for t in (((a, b, c), (a, c, e)) if (i < 2) != (j < 2) else ((b, c, e), (b, e, a))): m.bm.faces.new(t)
    m._add(make, M, **m._kw({"color": col, "shade": .3}, True)); m.ball(.055, M @ T(0, d * .58, h / 2), seg=5, rings=3, color=tuft)

def hush_wall(lv):
    reset(); seed(30 + lv); m = K("hush_wall"); H = {1: 2.5, 2: 2.8, 3: 2.8}[lv]
    post = {1: "wood", 2: "wood_dark", 3: "purple_dark"}[lv]
    m.box(4.0, 1.1, .85, T(z=-.6), color="stone_dark", shade=.35)
    for x in (-2, 2): m.cyl(.34, H + .75, T(x, 0, -.6), seg=8, color=post, shade=.3); m.cyl(.4, .16, T(x, 0, H + .1), seg=8, color="brass" if lv > 1 else "wood_dark", bevel=.04, mat="M_metal" if lv > 1 else "M_vcol"); m.ball(.26, T(x, 0, H + .3), seg=8, rings=5, color="purple" if lv > 1 else "cloth")
    m.box(3.5, .34, H - .2, T(z=.2), color="wood_dark"); m.box(3.6, .62, .2, T(z=H - .05), color=post, bevel=.04)
    cols = [["cloth", "pink", "ice", "purple"], ["purple", "#7d6bd0"], ["purple_dark", "purple"]][lv - 1]
    nx, nz = ((2, 2), (3, 3), (3, 2))[lv - 1]; w = 3.36 / nx; h = (H - .3) / nz; k = 0
    for f in (0, 180):
        for j in range(nz):
            for i in range(nx):
                c = cols[(i + j * (1 if lv > 1 else 3) + (2 if f and lv == 1 else 0)) % len(cols)]; k += 1
                cushion(m, w * .98, h * .98, (.34, .36, .46)[lv - 1], T(rz=f) @ T(-1.68 + w * (i + .5), .15, .25 + h * j, ry=u(-2, 2) if lv == 1 else 0), c, "gold" if lv == 3 else "red" if lv == 1 else "white")
        if lv == 1: m.beam(T(rz=f) @ Vector((-1.7, .5, 1.75)), T(rz=f) @ Vector((1.7, .52, .85)), .06, .14, color="rope")
    if lv == 3:   # the wall wears headphones
        for f in (0, 180):
            F = T(rz=f); m.tube([F @ Vector((math.cos(math.pi * i / 10) * 1.22, .56, H - 1.0 + math.sin(math.pi * i / 10) * 1.42)) for i in range(11)], .13, sides=6, color="yellow")
            for sx in (-1, 1): N = F @ T(sx * 1.22, .42, H - 1.15, rx=-90); m.cyl(.5, .36, N, seg=10, color="gun", bevel=.06); m.cyl(.38, .46, N, seg=10, color="yellow", bevel=.06); m.cyl(.16, .5, N, seg=8, color="red")
    m.ports(.7, 1.62, .66, "wood_dark", "brass" if lv > 1 else "wood_light", "M_vcol")
    m.finish(); empty("Top", loc=(0, 0, H)); export("buildings/hush_wall_l%d" % lv)

def build(want):
    B = "buildings/"
    if want("siren"):
        for i in range(1, 7):
            if want("siren_l%d" % i) or want("siren"): siren(i)
        row([B + "siren_l%d" % i for i in range(1, 7)], SHOTS + "/bld_a_siren.png", gap=10, h=27, size=(2000, 1000), ortho=62)
        for i in (1, 4, 6): shot([(B + "siren_l%d" % i, 0, 0, 0)], SHOTS + "/bld_a_siren%d.png" % i, size=(900, 1200), target=(0, 0, HEIGHT[i] * .5), ortho=HEIGHT[i] * 1.2, yaw=25, pitch=12, beans=[(1.2, 3)])
        shot([(B + "siren_l3", 0, 0, 0)], SHOTS + "/bld_a_console.png", size=(1200, 900), target=(-.1, 1, 1.4), ortho=4.6, yaw=-14, pitch=14)
        shot([(B + "siren_l6", 0, 0, 0)], SHOTS + "/bld_a_siren6_ground.png", size=(1000, 1200), target=(0, 0, 13.5), dist=26, yaw=20, pitch=-26.5, persp=24, beans=[(1.2, 3)])
    if want("satellite"): [satellite(i) for i in (1, 2, 3)]
    if want("amplifier"): amplifier()
    if want("satellite") or want("amplifier"): row([B + "satellite_siren_l%d" % i for i in (1, 2, 3)] + [B + "amplifier_l1"], SHOTS + "/bld_a_acoustic.png", gap=5, h=8, ortho=21)
