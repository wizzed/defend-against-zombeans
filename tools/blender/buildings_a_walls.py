"""Category 4: wood_wall, gate, steel_wall, titan_wall, spikes, tar_pit, grinder, plus wall-run renders.

Tiling rule: a wall tile spans x = -2..2 and carries the SAME round post at both ends, so neighbours share it
exactly (no seam) and corners at 45 or 90 degrees are capped by the post."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_a_kit import *
from buildings_a_siren import hush_wall

def ends(fn):
    """Build the identical post at both ends: same random numbers, 4 m apart."""
    st = RND.getstate(); fn(-2.0); RND.setstate(st); fn(2.0)

def both(fn):
    """Same thing on the front and back face."""
    for rz in (0, 180): fn(T(rz=rz))

def footing(m, d, z=.12, color="stone_dark"):
    m.box(4.0, d, .6 + z, T(z=-.6), color=color, shade=.35)

def log(m, x, h, r, col="wood", tip=.42, y=0, lean=0, seg=8):
    f = m.lathe([(r * 1.06, -.6), (r, h * .5), (r * .96, h - tip), (r * .9, h - tip + .02), (.03, h)], T(x, y, 0, ry=lean), seg=seg, color=col, smooth=False); m.vary(f, .07); m.ramp(f, 0, h * .7, .6)
    for q in f[seg * 2:]:
        for l in q.loops: l[m.col] = lin("wood_light", u(.9, 1.05))

def wood_wall(lv):
    reset(); seed(100 + lv); m = K("wood_wall")
    if lv == 1:
        def post(x): f = m.lathe([(.27, -.6), (.25, .95), (.17, 1.1), (0, 1.1)], T(x), seg=8, color="wood", smooth=False); m.ramp(f, 0, .8, .65); m.torus(.27, .05, T(x, 0, .72, rx=5), seg=8, sides=4, color="rope"); m.torus(.27, .05, T(x, 0, .62, rx=-4), seg=8, sides=4, color="rope")
        ends(post)
        for x in (-.68, .7): m.box(.24, .2, 1.62, T(x, 0, -.6, ry=u(-3, 3)), color="wood_dark", bevel=.03)
        for i, (z, h, c) in enumerate(((.03, .33, "wood_dark"), (.38, .32, "plank"), (.71, .3, "wood_light"))):
            for sy in (-1, 1):
                cut = (.35, -.9, .1)[i] * sy; g = .02
                for a, b in ((-1.9, cut - g), (cut + g, 1.9)):
                    col = mix(c, "wood", u(0, .7)) if not (i == 1 and sy * a < -1 and sy > 0) else TEAL
                    m.box(b - a, .13, h - .03, T((a + b) / 2, sy * .15, z + u(-.01, .01), ry=u(-1.4, 1.4)), color=col, bevel=.03)
        both(lambda F: [m.rivet(F @ T(x, .215, z, rx=-90), .045, seg=5, color="metal_dark") for x in (-.68, .7) for z in (.2, .54, .86)])
        both(lambda F: m.beam(F @ Vector((-.72, .27, .12)), F @ Vector((.6, .27, .98)), .1, .2, color="wood_dark"))
    else:
        H = 2.4 if lv == 2 else 2.8; r = .275; iron = lv == 3
        footing(m, .95 if lv == 2 else 1.2, .06)
        ends(lambda x: log(m, x, H, .33, "wood", .45))
        for i in range(7): log(m, -1.5 + .5 * i, H + (-.22, -.06, -.3, -.02, -.2, -.1, -.26)[i], r * u(.95, 1.04), mix("wood_dark", "wood_light", u(.25, .7)), .4, y=u(-.03, .03), lean=u(-1.2, 1.2))
        for z in ((.75, 1.7) if lv == 2 else (.95, 1.95)):
            both(lambda F: m.box(3.92, .16, .22 if not iron else .26, F @ T(0, .33, z, ry=u(-.8, .8)), color="wood_light" if not iron else "metal_dark", mat="M_vcol" if not iron else "M_metal"))
            if not iron:
                ends(lambda x: [m.torus(.36, .05, T(x, 0, z + .06 + .1 * k, rx=4 - 8 * k), seg=8, sides=4, color="rope") for k in (0, 1)])
            else:
                both(lambda F: [m.rivet(F @ T(-1.75 + .5 * i, .41, z + .13, rx=-90), .08, seg=5, color="metal_light") for i in (0, 2, 5, 7)]); ends(lambda x: m.lathe([(.35, z), (.4, z + .03), (.4, z + .24), (.35, z + .27)], T(x), seg=8, color="metal", mat="M_metal", smooth=False))
        def feet(F):
            xs = (-1.62, -.98, -.3, .42, 1.05, 1.64)
            for x in xs: m.pad(u(.5, .66), u(.26, .42) if lv == 2 else u(.42, .6), .2, F @ T(x, .3 if lv == 2 else .42, 0, ry=u(-3, 3)), color=mix("stone_dark", "stone", u(.2, 1.1)), ch=.07)
        both(feet)
        if iron:
            for F in (T(), T(rz=180)):
                for x in (-1, 1): m.box(.95, .14, .95, F @ T(x, .38, 1.02 + .02 * x, ry=u(-3, 3)), color="steel_dark" if x < 0 else RUST, bevel=.05); m.rod(F @ Vector((x, .42, 1.5)), F @ Vector((x, .98, 1.62)), .15, .01, seg=6, color="metal_light", mat="M_metal")
    if lv > 1: m.ports(.7, 0, .42 if lv == 2 else .52, "wood_dark", "wood_light" if lv == 2 else "metal_dark", "M_vcol", True, h=H - .32)
    m.finish(); empty("Top", loc=(0, 0, 1)); export("buildings/wood_wall_l%d" % lv)

def steel_post(m, x, h, lv=1, r=.42):
    f = m.lathe([(r * 1.2, -.6), (r * 1.2, .3), (r, .42), (r, h - .3), (r * 1.18, h - .22), (r * 1.18, h), (r * .7, h + .12), (0, h + .12)], T(x), seg=8, color="metal_dark" if lv < 3 else "gun", smooth=False); m.ramp(f, 0, h * .7, .6)
    for i, c in enumerate(("yellow", "ink", "yellow")): m.lathe([(r * 1.03, h - .78 + .15 * i), (r * 1.03, h - .63 + .15 * i)], T(x), seg=8, color=c, smooth=False)
    if lv >= 2: m.lathe([(r, 1.0), (r * 1.17, 1.05), (r * 1.17, 1.3), (r, 1.35)], T(x), seg=8, color="brass", mat="M_metal", smooth=False)
    if lv >= 3: m.lathe([(.2, h + .1), (.26, h + .16), (.26, h + .34), (.14, h + .46), (0, h + .46)], T(x), seg=8, color="lava", mat="M_glow")

def steel_wall(lv):
    reset(); seed(120 + lv); m = K("steel_wall"); H = {1: 2.95, 2: 3.1, 3: 3.3}[lv]; col = ("steel_dark", "steel_dark", "metal_dark")[lv - 1]; col2 = (mix("steel", "metal", .3), mix("steel", "metal", .3), lin("crimson"))[lv - 1]
    footing(m, 1.5, .1); ends(lambda x: steel_post(m, x, H, lv))
    m.poly([(-.62, 0), (.62, 0), (.3, H - .25), (-.3, H - .25)], 3.9, T(1.95, 0, 0, rz=90), color=col, shade=.45)
    lean = math.degrees(math.atan2(.32, H - .25))
    def face(F):
        W = F @ T(0, .6, .06, rx=lean)
        m.pad(3.3, .55, .22, W, color=CONC, ch=.08, shade=.3)
        for i in range(3):
            x = (i - 1) * 1.1; c = mix(col, col2, (.75, .45, .85)[i]) if lv < 3 else (mix("metal_dark", "metal", (.2, .5, .3)[i]))
            m.pad(1.04, H - 1.25, .14, W @ T(x, 0, .62), color=c, ch=.05, shade=.2)
            for dx in (-.4, .4):
                for z in ((.74, H - .82) if lv == 1 else (H - .82,)): m.rivet(W @ T(x + dx, .14, z, rx=-90), .065, seg=5)
        if lv >= 2:   # bolted-on slabs
            for x in (-.88, .88): m.pad(1.35, 1.1, .32, W @ T(x, .02, .8, ry=2 * x), color=mix("metal", RUST, .35 if x < 0 else .0) if lv == 2 else "gun", ch=.1); [m.rivet(W @ T(x + dx, .34, z, rx=-90), .09, seg=6, color="brass") for dx in (-.5, .5) for z in (.98, 1.72)]
            m.box(.3, .5, H - .7, W @ T(0, .06, .05), color=col2, bevel=.05, shade=.3)
        if lv >= 3:
            for x in (-.88, .88): m.rod(W @ Vector((x, .3, 1.35)), W @ Vector((x, 1.0, 1.5)), .24, .02, seg=6, color="metal_light", mat="M_metal")
            m.box(3.2, .1, .13, W @ T(0, .1, H - .62), color="lava", mat="M_glow")
    both(face)
    m.box(3.9, .86, .2, T(z=H - .32), color="metal_dark" if lv < 3 else "gun", bevel=.04)
    n = 8
    for i in range(n): m.box(3.9 / n, .7 if lv < 3 else .74, .14, T(-1.95 + 3.9 * (i + .5) / n, 0, H - .13), color="yellow" if i % 2 else "ink")
    if lv >= 2:
        for x in (-1.0, 0, 1.0): m.box(.62, .5, .34, T(x, 0, H), color="metal_dark" if lv == 2 else "crimson", taper=.85)
    m.ports(.7, 1.8, .82, "gun", ("yellow", "brass", "crimson")[lv - 1], "M_vcol")
    m.finish(); empty("Top", loc=(0, 0, H)); export("buildings/steel_wall_l%d" % lv)

def titan_wall(lv):
    reset(); seed(140 + lv); m = K("titan_wall"); H = {1: 4.0, 2: 4.25, 3: 4.5}[lv]; trim = ("metal_dark", "brass", "gold")[lv - 1]
    footing(m, 2.0, .15)
    def post(x):
        r = .42; f = m.lathe([(r * 1.14, -.6), (r * 1.12, .5), (r, .7), (r * .9, H - .2), (r * 1.12, H + .05), (r * 1.12, H + .3), (0, H + .3)], T(x), seg=8, color="stone", smooth=False); m.vary(f, .06); m.ramp(f, 0, H, .6)
        for z in (1.2, H - .75): m.lathe([(r * .98, z), (r * 1.1, z + .06), (r * 1.1, z + .3), (r * .97, z + .36)], T(x), seg=8, color=trim, mat="M_metal", smooth=False)
        for i in range(8):
            if i % 2 == 0: p = polar(r * .9, 45 * i + 22.5, H + .28); m.box(.2, .34, .42, T(x + p.x, p.y, p.z, rz=45 * i + 22.5), color=mix("stone", "white", .35), taper=.88)
        if lv == 3: m.lathe([(.3, H + .3), (.42, H + .55), (.3, H + 1.0), (0, H + 1.5)], T(x), seg=6, color="cyan", mat="M_glow", smooth=False)
        elif lv == 2: m.cone_roof(T(x, 0, H + .3), [(.42, .0), (.2, .5), (0, .9)], seg=6, color="crimson", dark="crimson_dark")
    ends(post)
    m.poly([(-.88, 0), (.88, 0), (.66, H - .3), (-.66, H - .3)], 3.4, T(1.7, 0, 0, rz=90), color="stone_dark", shade=.4)
    lean = math.degrees(math.atan2(.22, H - .3))
    def face(F):
        W = F @ T(0, .86, .1, rx=lean)
        m.stones(W, 2.7, H - .55, 4, 3, d=.17, ch=.08)
        for x in (0,): m.pad(.5, H - .5, .34, W @ T(x), color=("metal_dark", "metal_dark", "gun")[lv - 1], ch=.08, shade=.3); [m.rivet(W @ T(x, .34, z, rx=-90), .1, seg=6, color=trim if lv > 1 else "metal_light", mat="M_metal") for z in (.55, 2.5)]
        m.pad(2.6, .32, .38, W @ T(0, 0, H - 1.0), color=trim, mat="M_metal", ch=.07)
        if lv == 1: m.pad(1.0, .8, .3, W @ T(0, 0, 2.95, ry=2), color="steel_dark", ch=.12); [m.rivet(W @ T(dx, .3, z, rx=-90), .09, seg=6) for dx in (-.36, .36) for z in (3.1, 3.6)]
        else:   # shield with the bean crest
            sh = [(-.72, 1.5), (-.66, .75), (-.4, .25), (0, 0), (.4, .25), (.66, .75), (.72, 1.5), (0, 1.66)]; S = W @ T(0, .16, H - 1.38) @ Matrix.Scale(.8, 4)
            m.poly([(x * 1.16, (z - .8) * 1.14 + .8) for x, z in sh], .24, S, color=trim, mat="M_metal"); m.poly(sh, .32, S, color="crimson" if lv == 2 else "blue", shade=.25)
            if lv == 2: m.poly([(a * .24, .82 + b * .42) for a, b in ((-1.05, -1), (1.05, -1), (1.3, -.4), (1.1, .3), (.7, .85), (0, 1.1), (-.7, .85), (-1.1, .3), (-1.3, -.4))], .38, S, color="gold")
            else: m.poly([(0, .3), (.32, .85), (0, 1.4), (-.32, .85)], .42, S, color="cyan", mat="M_glow")
        if lv == 3:
            for x in (-1.0, 1.0): m.rod(W @ Vector((x, .1, .45)), W @ Vector((x, .95, .6)), .26, .02, seg=6, color="gold", mat="M_metal")
    both(face)
    m.box(3.3, 1.75, .26, T(z=H - .32), color=mix("stone", "white", .2), bevel=.05)
    for x in (-.56, .56):
        for sy in (-1, 1): m.box(.68, .42, .52, T(x, sy * .66, H - .08), color=mix("stone", "white", u(.1, .4)), taper=.9)
    m.ports(.7, 1.9, 1.12, "metal_dark", trim)
    m.finish(); empty("Top", loc=(0, 0, H)); export("buildings/titan_wall_l%d" % lv)

def gate(lv):
    reset(); seed(160 + lv); m = K("gate"); H = {1: 3.0, 2: 3.15, 3: 3.4}[lv]; dh = {1: 2.25, 2: 2.35, 3: 2.45}[lv]
    m.box(4.0, 1.5, .64, T(z=-.6), color="stone_dark", shade=.35); m.box(3.2, 1.3, .06, T(z=.03), color="wood_dark" if lv == 1 else "metal_dark")
    if lv == 1:
        def post(x): log(m, x, H, .42, "wood", .5); [m.torus(.45, .055, T(x, 0, z, rx=4), seg=8, sides=4, color="rope") for z in (.75, .88, 2.42, 2.54)]
        ends(post)
        for sy in (-1, 1): m.beam((-2, sy * .34, 2.52), (2, sy * .34, 2.52), .2, .34, color="wood_dark", bevel=.03); m.beam((-1.6, sy * .3, 1.9), (-1.05, sy * .3, 2.42), .16, color="wood"); m.beam((1.6, sy * .3, 1.9), (1.05, sy * .3, 2.42), .16, color="wood")
        for sy in (-1, 1):   # a little shingle roof over the gate
            for i in range(6): m.box(.62, .74, .12, T(-1.5 + .6 * i, sy * .36, 2.86, rx=sy * -33, rz=u(-2, 2)), color=mix("roof_dark", "roof", u(.4, 1.1)))
        # the roof is split so the leaf can pass between its halves
        both(lambda F: (m.box(.86, .1, .44, F @ T(0, .5, 2.32), color="cloth", bevel=.02), m.poly([(-.3, .1), (.3, .1), (0, .36)], .06, F @ T(0, .53, 2.32), color="leaf")))
    else:
        ends(lambda x: steel_post(m, x, H, lv, .46))
        for sy in (-1, 1):
            m.box(3.3, .3, .46, T(0, sy * .36, dh + .12), color="steel_dark" if lv == 2 else "gun", bevel=.05)
            for i in range(8): m.box(.4, .06, .16, T(-1.4 + .4 * i, sy * .52, dh + .27), color="yellow" if i % 2 else "ink")
            m.box(.62, .18, .5, T(0, sy * .52, dh + .1), color="gun", bevel=.05); m.cyl(.15, .08, T(0, sy * .6, dh + .35, rx=-90 * sy), seg=8, color="lime", mat="M_glow")
        for sx in (-1, 1): m.box(.2, .9, dh + .4, T(sx * 1.6, 0, 0), color="metal_dark" if lv == 2 else "crimson_dark", bevel=.03, shade=.3)
        if lv == 3:
            for sx in (-1, 1):
                for sy in (-1, 1): m.beam((sx * 1.6, sy * .38, dh + .66), (0, sy * .38, dh + 1.42), .32, .2, ext=.04, color="gold", mat="M_metal")
            both(lambda F: (m.poly([(-1.5, 0), (1.5, 0), (0, .75)], .22, F @ T(0, .26, dh + .55), color="crimson_dark"), m.poly([(-.3, .1), (0, -.22), (.3, .1), (.3, .46), (0, .6), (-.3, .46)], .1, F @ T(0, .48, dh + .72), color="crimson"), m.poly([(0, -.06), (.14, .2), (0, .46), (-.14, .2)], .05, F @ T(0, .57, dh + .72), color="yellow", mat="M_glow")))
    m.finish()
    d = K("Door"); w = 3.02
    if lv == 1:
        for i in range(6): d.box(.49, .16, dh - .06 + (0, .08, .02, .1, .04, .0)[i], T(-w / 2 + .25 + .504 * i, 0, .04), color=mix("wood", "wood_light", u(.1, .9)), bevel=.03, shade=.25)
        for F in (T(), T(rz=180)):
            for z in (.35, 1.55): d.box(w, .1, .2, F @ T(0, .11, z), color="metal_dark", mat="M_metal"); [d.rivet(F @ T(-1.25 + .5 * i, .16, z + .1, rx=-90), .06, seg=5) for i in range(6)]
            d.beam(F @ Vector((-1.35, .11, .5)), F @ Vector((1.35, .11, 1.55)), .08, .24, color="wood_dark"); d.torus(.17, .045, F @ T(0, .22, 1.08, rx=90), seg=10, sides=4, color="brass", mat="M_metal")
    else:
        d.box(w, .2, dh, T(z=.03), color="steel_dark" if lv == 2 else "gun", shade=.25)
        for F in (T(), T(rz=180)):
            for sx in (-1, 1):
                for z, h in ((.1, .95), (1.15, dh - 1.25)): d.pad(1.36, h, .12, F @ T(sx * .73, .1, z), color=("steel" if lv == 2 else "crimson"), ch=.06, shade=.2)
            for sx in (-1, 1):   # hazard chevrons down the middle seam
                for i in range(4): d.beam(F @ Vector((sx * -.02, .235, .3 + .5 * i)), F @ Vector((sx * .36, .235, .55 + .5 * i)), .05, .19, color="yellow" if lv == 2 else "gold")
            for sx in (-1, 1): [d.rivet(F @ T(sx * 1.3, .22, z, rx=-90), .07, seg=5) for z in (.25, .9, 1.35, dh - .25)]
            if lv == 3: [d.rod(F @ Vector((x, .18, .62)), F @ Vector((x, .55, .66)), .15, .01, seg=6, color="metal_light", mat="M_metal") for x in (-.85, .85)]
    for i in range(5): d.rod((-1.2 + .6 * i, 0, .1), (-1.2 + .6 * i, 0, -.12), .1, .02, seg=5, color="metal", mat="M_metal")
    d.ports(.8, 1.66, .26, "gun" if lv > 1 else "wood_dark", ("brass", "yellow", "gold")[lv - 1], "M_vcol", x=(.42, 1.36))
    d.finish(); empty("Top", loc=(0, 0, H)); export("buildings/gate_l%d" % lv)

# ---------------------------------------------------------------- floor traps

def spikes(lv):
    reset(); seed(180 + lv); m = K("spikes")
    m.box(3.92, 3.92, .66, T(z=-.6), color="dirt" if lv == 1 else "metal_dark" if lv == 2 else "gun", bevel=.05, shade=.3)
    if lv == 1:
        for i in range(5): m.box(.6, 3.8, .09, T(-1.56 + .78 * i, 0, .03, rz=u(-1.2, 1.2)), color=mix("wood_dark", "wood", u(.1, .8)))
        for y in (-1.7, 1.7): m.box(3.85, .2, .1, T(0, y, .08), color="wood_light", bevel=.02)
    else:
        for i in range(2):
            for j in range(2): m.box(1.82, 1.82, .08, T(-.96 + 1.92 * i, -.96 + 1.92 * j, .05), color=mix("metal_dark", "metal", u(.2, .6)) if lv == 2 else mix("gun", "metal_dark", u(.2, .9)), bevel=.03)
        for rz in range(4):
            for i in range(6): m.box(.65, .13, .05, T(rz=90 * rz) @ T(-1.6 + .64 * i, 1.88, .06), color="yellow" if i % 2 else "ink")
    n = (4, 4, 5)[lv - 1]; st = 3.2 / (n - 1) if lv > 1 else .95
    for i in range(n):
        for j in range(n):
            if lv == 1 and (i + j) % 4 == 3: continue
            x, y = (i - (n - 1) / 2) * st + u(-.09, .09), (j - (n - 1) / 2) * st + u(-.09, .09)
            if lv == 1: h = u(.5, .68); M = T(x, y, .06, rx=u(-22, 22), ry=u(-22, 22)); f = m.cyl(.17, h, M, r2=.0, seg=5, color="wood_light"); [l.__setitem__(m.col, lin("wood")) for q in f for l in q.loops if l.vert.co.z < .24]
            else:
                big = lv == 3 and (i + j) % 2 == 0; h = .62 if big else (.36 if lv == 3 else .54); M = T(x, y, .12, rx=u(-6, 6), ry=u(-6, 6))
                m.cyl(.3 if big else .27 if lv == 2 else .18, .06, M, seg=6, color="brass" if lv == 3 else "metal_dark"); m.cyl(.21 if big else .18 if lv == 2 else .12, h, M, r2=0, seg=6, color="metal_light" if lv == 2 or not big else "red", mat="M_metal" if not big else "M_vcol")
    m.finish(); empty("Top", loc=(0, 0, .4)); export("buildings/spikes_l%d" % lv)

def tar_pit(lv):
    reset(); seed(200 + lv); m = K("tar_pit"); cryo = lv == 3; n = 20
    rad = [1.62 + .14 * math.sin(i * 1.7) + u(-.05, .05) for i in range(n)]; pt = lambda i, k, z: Vector((rad[i % n] * k * math.cos(2 * math.pi * i / n), rad[i % n] * k * math.sin(2 * math.pi * i / n), z))
    m.box(3.9, 3.9, .62, T(z=-.6), color="dirt" if lv == 1 else "stone_dark" if lv == 2 else "steel_dark", bevel=.04, shade=.3)
    def pool():
        A = [m.bm.verts.new(pt(i, 1, .06)) for i in range(n)]; B = [m.bm.verts.new(pt(i, .72, .1)) for i in range(n)]; C = [m.bm.verts.new(pt(i, .36, .07)) for i in range(n)]; c = m.bm.verts.new((0, 0, .1))
        for i in range(n):
            j = (i + 1) % n; m.bm.faces.new((A[i], A[j], B[j], B[i])); m.bm.faces.new((B[i], B[j], C[j], C[i])); m.bm.faces.new((C[i], C[j], c))
    f = m._add(pool, Matrix(), color="black", part=0, emit=0, mat="M_metal" if not cryo else "M_vcol", smooth=True)
    for q in f:
        for l in q.loops:
            t = .5 + .5 * math.sin(3 * math.atan2(l.vert.co.y, l.vert.co.x) + l.vert.co.length * 4); l[m.col] = mix("#1c1622", "#4a3560", t) if not cryo else mix("ice", "steel", t * .8)
    # rim: rocks, then set stone, then frosted crystals
    for i in range(n):
        p = pt(i, 1.06, 0); a = 360 * i / n; w = .52
        if lv == 1:
            if i % 5 != 3: m.box(u(.34, .52), u(.3, .42), u(.12, .22), T(p.x, p.y, 0, rz=a + u(-20, 20)), color=mix("stone_dark", "stone", u(0, 1)), bevel=.05)
        else: m.box(.4, w, .2, T(p.x * 1.02, p.y * 1.02, 0, rz=a), color=mix("stone_dark", "stone", u(.3, 1.2)) if lv == 2 else mix("steel_dark", "ice", u(.25, .9)), bevel=.05)
    if not cryo:
        for x, y, r in ((-.6, .5, .26), (.5, -.3, .34), (.2, .85, .17), (-.4, -.8, .2), (1.0, .5, .15)): m.ball(r, T(x, y, .07, s=(1, 1, .55)), seg=8, rings=5, color="#3a2a4c", mat="M_metal"); m.ball(r * .22, T(x - r * .3, y + r * .4, .07 + r * .42), seg=5, rings=3, color="#b79fd0")
        S = T(1.62, 1.62, 0, rz=-45); m.box(.12, .12, .62, S, color="wood_dark"); m.box(.62, .09, .38, S @ T(0, .06, .42, ry=5), color="yellow", bevel=.02); m.box(.09, .05, .16, S @ T(0, .11, .57, ry=5), color="ink", taper=1.3); m.box(.08, .05, .06, S @ T(0, .11, .47, ry=5), color="ink")
    if lv == 2:   # barrel pumping in fresh tar
        N = T(-1.5, -1.5, 0); m.lathe([(.36, 0), (.42, .3), (.36, .62), (0, .62)], N, seg=10, color="purple_dark"); m.torus(.4, .04, N @ T(z=.16), seg=10, sides=4, color="yellow"); m.torus(.4, .04, N @ T(z=.46), seg=10, sides=4, color="yellow"); m.tube([(-1.5, -1.5, .6), (-1.5, -1.5, .85), (-1.15, -1.15, .85), (-1.0, -1.0, .2)], .1, color="brass", mat="M_metal")
        m.box(.42, .42, .32, T(1.6, -1.6, 0, rz=30), color="stone", bevel=.06); m.box(.26, .26, .2, T(1.3, -1.72, 0, rz=70), color="stone_dark", bevel=.04)
    if cryo:
        for sx in (-1, 1):
            for sy in (-1, 1):
                for k, (dx, dy, h, r, t) in enumerate(((0, 0, .8, .17, 0), (.24, -.08, .5, .13, 22), (-.1, .24, .42, .12, -20))): m.lathe([(r * .8, 0), (r, h * .55), (0, h)], T(sx * (1.62 - dx * .9), sy * (1.62 - dy * .9), 0, ry=-sx * t, rx=sy * 6), seg=5, color=("cyan", "ice", "white")[k], mat="M_glow" if k == 0 else "M_vcol", smooth=False)
        for x, y, rz in ((-.6, .4, 20), (.5, -.5, 70), (.3, .8, -30), (-.5, -.8, 100)): m.box(.55, .4, .1, T(x, y, .05, rz=rz, rx=3), color="white", bevel=.04)
    m.finish(); empty("Top", loc=(0, 0, .2)); export("buildings/tar_pit_l%d" % lv)

def saw(g, x, r, n=8, th=.13, col="metal_light", hubc="red", rot=0):
    M = T(x + th / 2, 0, 0, rz=90) @ T(ry=rot); pts = []
    for i in range(n): a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + .62) / n; pts += [(r * .78 * math.cos(a0), r * .78 * math.sin(a0)), (r * math.cos(a1), r * math.sin(a1))]
    g.poly(pts, th, M, color=col, mat="M_metal"); g.cyl(r * .42, th * 1.7, T(x - th * .85, 0, 0, ry=90), seg=8, color=hubc)

def grinder(lv):
    reset(); seed(220 + lv); m = K("grinder"); body = ("orange", "orange", "crimson")[lv - 1]
    m.box(4.0, 1.96, .64, T(z=-.6), color="ink")
    for sy in (-1, 1):
        m.box(4.0, .34, .3, T(0, sy * .81, 0), color=body, bevel=.05, shade=.25)
        for i in range(10): m.box(.4, .36, .04, T(-1.8 + .4 * i, sy * .81, .29), color="yellow" if i % 2 else "ink")
    ends(lambda x: (m.box(.34, 1.9, .42, T(x * .915), color="metal_dark", bevel=.06, shade=.3),))
    rows = [0] if lv == 1 else [-.36, .36]
    for sx in (-1, 1):
        for y in rows: m.cyl(.2, .1, T(sx * 1.66 + (.05 if sx < 0 else -.05) - .05, y, .3, ry=90), seg=8, color="brass", mat="M_metal"); m.box(.3, .4, .2, T(sx * 1.83, y, .38), color=body, bevel=.04)
    if lv >= 2: m.box(3.3, .1, .2, T(0, 0, .0), color="metal_dark")
    if lv >= 3:
        for sx in (-1, 1):
            for sy in (-1, 1): m.lathe([(.12, .42), (.15, .5), (.1, .66), (0, .68)], T(sx * 1.83, sy * .8), seg=8, color="lava", mat="M_glow")
    m.finish()
    for k, y in enumerate(rows):
        g = K("Roll" if k == 0 else "Roll2"); g.rod((-1.62, 0, 0), (1.62, 0, 0), .09, seg=8, color="gun"); n = (5, 5, 6)[lv - 1]; r = (.62, .5, .58)[lv - 1]
        for i in range(n):
            x = -1.35 + 2.7 * i / (n - 1) + (0 if len(rows) == 1 else (.1 if k else -.1)); saw(g, x, r * (1 if lv < 3 or i % 2 else .84), 8, .13, "metal_light" if lv < 3 or i % 2 == 0 else "gold", ("red", "red", "gun")[lv - 1], rot=17 * i)
        g.finish(loc=(0, y, .3))
    empty("Top", loc=(0, 0, .8)); export("buildings/grinder_l%d" % lv)

# ---------------------------------------------------------------- review

def run(w, l, y=0, x0=0, gate_l=None):
    """Three straight tiles, a corner at 45 degrees and two more tiles: how players will actually see it."""
    B = "buildings/%s_l%d" % (w, l); c = math.cos(math.radians(45)) * 2
    pl = [(B, x0 + 4, y, 0), (B if gate_l is None else "buildings/gate_l%d" % gate_l, x0, y, 0), (B, x0 - 4, y, 0)]
    pl += [(B, x0 - 6 - c, y - c, 45), (B, x0 - 6 - 3 * c, y - 3 * c, 45)]
    return pl

def build(want):
    B = "buildings/"
    if want("hush"): [hush_wall(i) for i in (1, 2, 3)]
    for n, f in (("wood_wall", wood_wall), ("steel_wall", steel_wall), ("titan_wall", titan_wall), ("gate", gate), ("spikes", spikes), ("tar_pit", tar_pit), ("grinder", grinder)):
        if want(n): [f(i) for i in (1, 2, 3)]
    if any(want(n) for n in ("wood_wall", "steel_wall", "titan_wall", "gate", "hush")):
        for n, g in (("wood_wall", 1), ("steel_wall", 2), ("titan_wall", 3), ("hush_wall", None)):
            pl = []
            for l in (1, 2, 3): pl += run(n, l, y=9 - 7 * (l - 1), x0=2, gate_l=(l if n == "wood_wall" or n == "steel_wall" else None))
            shot(pl, SHOTS + "/bld_a_run_%s.png" % n, size=(1600, 1100), target=(-1.5, 0, 1), dist=80, ortho=25, yaw=20, pitch=32, beans=[(0, 11.5), (0, 4.5), (0, -2.5)])
        row([B + "gate_l1", B + "gate_l2", B + "gate_l3"], SHOTS + "/bld_a_gate.png", gap=5.6, h=3.6, ortho=17)
    if want("spikes") or want("tar") or want("grinder"):
        pl = [(B + "%s_l%d" % (n, l), 4.6 - 4.6 * (l - 1), 4.6 - 4.4 * k, 0) for k, n in enumerate(("spikes", "tar_pit", "grinder")) for l in (1, 2, 3)]
        shot(pl, SHOTS + "/bld_a_traps.png", size=(1600, 1200), target=(0, .4, 0), dist=80, ortho=17.5, yaw=12, pitch=42, beans=[(6.9, 0)])
