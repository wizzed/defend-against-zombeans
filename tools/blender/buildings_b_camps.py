"""Categories 6 and 7: barracks, support tents and automation. Doors face +Y."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_b_kit import *

WRENCH = [(-.09, 0), (.09, 0), (.09, .62), (.24, .74), (.26, .92), (.17, 1.06), (.1, .98), (.1, .84), (-.1, .84), (-.1, .98), (-.17, 1.06), (-.26, .92), (-.24, .74), (-.09, .62)]
SHIELD = [(0, -1), (.62, -.62), (.86, -.05), (.9, .8), (.45, .74), (0, .92), (-.45, .74), (-.9, .8), (-.86, -.05), (-.62, -.62)]
CHEVRON = [(-1, -.55), (-1, -.05), (0, .85), (1, -.05), (1, -.55), (0, .35)][::-1]

def door(m, x, y, z, w, h, c="wood_dark", frame="wood_light", glow=None):
    """Round-topped door on a wall facing +Y."""
    arch = lambda W, H: [(-W / 2, 0), (W / 2, 0), (W / 2, H - W * .35), (W * .3, H - W * .08), (0, H), (-W * .3, H - W * .08), (-W / 2, H - W * .35)]
    m.poly(arch(w + .3, h + .16), .12, T(x, y, z), color=frame); m.poly(arch(w, h), .06, T(x, y + .1, z), color=c)
    for i in (-1, 1): m.bx(.05, .03, h * .72, x + i * w * .17, y + .17, z + .04, "black", b=0)
    m.ball(.07, T(x + w * .33, y + .19, z + h * .42), seg=6, rings=4, color="gold")

def window(m, x, y, z, s=.5, frame="wood_dark", rz=0):
    with m.at(T(x, y, z, rz=rz)):
        m.bx(s + .2, .12, s + .2, 0, .02, -.1, frame, b=.03); m.bx(s, .06, s, 0, .07, 0, "amber", b=0, mat="M_glow"); m.bx(.07, .06, s, 0, .11, 0, frame, b=0); m.bx(s, .06, .07, 0, .11, s * .45, frame, b=0)

def flag(m, x, y, z, h, c="blue", w=.8, side=1):
    m.beam((x, y, z), (x + .05, y, z + h), .09, "wood_dark"); m.ball(.09, T(x + .05, y, z + h), seg=6, rings=4, color="gold")
    m.poly([(0, 0), (w, .08), (w * .8, .28), (w, .5), (0, .55)] if side > 0 else [(0, 0), (0, .55), (-w, .5), (-w * .8, .28), (-w, .08)], .06, T(x + .05, y - .03, z + h - .62), color=c)

def house(m, w, d, h, wall="plaster", trim="wood_dark", found="stone"):
    m.sq(w + .35, d + .35, .28, found); m.box(w, d, h - .28, T(0, 0, .22), bevel=.06, color=wall, shade=.35, taper=.98)
    for x in (-1, 1):
        for y in (-1, 1): m.beam((x * w / 2, y * d / 2, .1), (x * w * .47, y * d * .46, h), .32, trim, b=.04)
    for q in (-1, 1): m.beam((-w / 2, q * d * .5, .5), (w / 2, q * d * .5, .46), .14, trim)

def barracks(l):
    b = K("Base"); w, d, h = 4.4, 3.2, 1.75
    house(b, w, d, h, "plaster" if l < 3 else "stone", "wood_dark" if l < 3 else "steel_dark")
    door(b, 0, d / 2, .25, .95, 1.4, "blue_dark"); b.bx(1.5, .5, .2, 0, d / 2 + .25, .05, "stone_dark", b=.05)
    for x in (-1.45, 1.45): window(b, x, d / 2, .95, .46)
    for x in (-1, 1): window(b, x * w / 2, -.55, .95, .5, rz=-x * 90)
    with b.at(T(0, 0, h + .12, rx=2, ry=-3 if l == 1 else 0, s=(1, .8, 1))):  # the roof IS the helmet
        b.lathe([(0, .1), (2.5, .0), (2.62, .1), (2.5, .22), (2.16, .34), (2.1, .8), (1.86, 1.35), (1.35, 1.85), (.7, 2.12), (0, 2.2)], seg=16, color="blue", shade=.35)
        b.lathe([(2.17, .36), (2.26, .38), (2.23, .64), (2.12, .66)], seg=16, color="white" if l < 3 else "gold", smooth=False)
    for x in (-1.1, 1.1): window(b, x, -d / 2, .95, .5, rz=180)
    b.tube([(-2.35, .4, h + .1), (-2.42, .9, 1.1), (-2.3, 1.3, .55)], .1, sides=5, color="leather"); b.tube([(2.35, .4, h + .1), (2.42, .9, 1.1), (2.3, 1.3, .55)], .1, sides=5, color="leather")
    if l == 1: b.poly(sc(star(), .55), .2, T(0, 1.38, h + 1.18, rx=22), color="yellow")
    else:  # goggles pushed up on the brow
        for x in (-.62, .62):
            b.yc(.62, .5, x, 1.3, h + 1.12, "leather", seg=12, b=.06); b.yc(.46, .06, x, 1.78, h + 1.12, "cyan", seg=12, mat="M_glow"); b.bx(.12, .04, .5, x - .1, 1.83, h + .9, "white", ry=28, b=0)
        b.bx(.4, .2, .22, 0, 1.6, h + 1.02, "brass")
        for x in (-1, 1):
            for i in range(3): b.bag(x * (1.05 + i * .1), d / 2 + .42 - (i % 2) * .05, .02 + (i > 1) * .26, 90 * (i == 5) + 8 * i, L=.75, r=.2, c=("rope", "cloth", "rope")[i])
        flag(b, -2.2, -1.3, .2, 3.9, "red", side=-1)
    if l == 3:  # parade crest
        with b.at(T(0, 0, h + .15)):
            b.poly([(-1.75, .9), (-1.3, 1.5), (-.6, 1.95), (.2, 2.1), (1.0, 1.7), (1.65, 2.35), (1.2, 2.95), (.4, 3.3), (-.6, 3.25), (-1.6, 2.7), (-2.25, 1.7), (-2.3, .9)], .6, T(.3, 0, 0, rz=90), color="red", shade=.35)
        for x in (-1, 1):
            b.bx(.55, .55, 2.0, x * 2.2, d / 2 + .05, -.2, "steel_dark", b=.08, shade=.4); b.lathe([(.44, 0), (.46, .1), (.36, .2), (.24, .5), (0, .58)], T(x * 2.2, d / 2 + .05, 1.8), seg=8, color="blue", smooth=False)
        flag(b, 2.2, -1.3, .2, 3.9, "red")
    b.finish()

def slug(m, x, y, z, s=1.0, rx=0, ry=0):
    """Shotgun shell chimney."""
    with m.at(T(x, y, z, rx, ry, 0, s)):
        m.lathe([(.4, 0), (.4, .1), (.34, .14), (.34, .5), (0, .5)], seg=10, color="brass", smooth=False, shade=.3); m.lathe([(.33, .5), (.33, 1.25), (.27, 1.38), (.12, 1.38), (.06, 1.3), (0, 1.3)], seg=10, color="red", smooth=False, shade=.2)
        m.zc(.345, .1, 0, 0, .75, "crimson_dark", seg=10)

def shield(m, x, y, z, s, spikes=False, rx=0, rz=0, c="steel"):
    with m.at(T(x, y, z, rx, 0, rz, s)):
        m.poly(sc(SHIELD, 1.12), .14, color="wood", shade=.3); m.bx(1.5, .1, .2, 0, -.03, .15, "wood_dark", b=.03); m.poly(SHIELD, .14, T(0, .08, 0), color=c, shade=.3)
        for i in (0, 1): m.poly(sc(CHEVRON, .62), .06, T(0, .21, -.42 + i * .42), color="yellow" if i else "red")
        if spikes:
            for a, q in ((-.62, .55), (.62, .55), (0, -.62)): m.lathe([(.15, 0), (0, .5)], T(a, .2, q, rx=-90), seg=6, color="metal_light", smooth=False)

def breach_squad(l):
    b = K("Base"); w, d, h = 4.4, 3.2, 2.1
    b.sq(w + .4, d + .4, .3, "stone_dark"); b.box(w, d, h, T(0, 0, .2), bevel=.18, taper=.92, color="stone", shade=.45); b.box(w * .97, d * .97, .3, T(0, 0, h + .05), bevel=.07, color="crimson")
    for x in (-1.75, -.875, 0, .875, 1.75):
        for y in (-1, 1): b.bx(.5, .42, .42, x, y * 1.36, h + .3, "stone", rz=x * 3, b=.06)
    for x in (-1, 1): b.bx(.42, .55, .42, x * 1.92, 0, h + .3, "stone", b=.06)
    door(b, 0, d / 2 - .06, .25, 1.15, 1.35, "metal_dark", "crimson"); b.bx(1.7, .5, .2, 0, d / 2 + .25, .05, "stone_dark", b=.05)
    for x in (-1.5, 1.5): b.bx(.62, .1, .16, x, d / 2 - .06, 1.35, "black", b=0); b.bx(.76, .14, .12, x, d / 2 - .05, 1.55, "crimson", b=.03)
    for x in (-1.1, 1.1): b.bx(.8, .12, .18, x, -1.54, 1.3, "black", b=0); b.bx(.95, .16, .12, x, -1.55, 1.52, "crimson", b=.03)
    shield(b, 0, 1.62, 2.75, (1.2, 1.32, 1.42)[l - 1], l == 3, rx=-6)
    k = (1.0, 1.05, 1.12)[l - 1]
    slug(b, -1.35, -.6, h + .3, k, ry=-3); slug(b, 1.35, -.6, h + .3, k * .9, ry=4)
    if l >= 2: slug(b, -.5, -.85, h + .3, k * 1.12, rx=-2); slug(b, .5, -.85, h + .3, k * 1.0, rx=3)
    if l >= 2:
        for x in (-1, 1): shield(b, x * 2.12, .1, 1.35, .82, l == 3, rz=-x * 90, c="steel_dark")
        for x in (-1.2, 1.2): b.bag(x, 2.0, 0, x * 5, L=.8, r=.22); b.bag(x * 1.35, 1.85, .28, -x * 8, L=.7, r=.2, c="cloth")
    if l == 3:
        for x in (-1, 1): b.horn((x * 1.1, 1.6, 3.4), (x * 2.7, 1.75, 3.4), (x * 2.3, 1.9, 4.9), .3, sides=7); b.bx(.6, .7, 1.6, x * 2.05, 1.45, -.1, "metal_dark", b=.08, shade=.4)
    b.finish()

def rocket(m, mt, L=3.0, r=.4, c="white", nose="red"):
    """Cartoon rocket along local +Z."""
    with m.at(mt):
        m.lathe([(0, 0), (r * .55, 0), (r * .7, .18), (r * .55, .3), (r * .75, .32), (r, L * .3), (r, L * .6), (r * .92, L * .7)], seg=10, color=c, shade=.2, smooth=False)
        m.lathe([(r * .94, L * .7), (r * .75, L * .84), (r * .35, L * .96), (0, L)], seg=10, color=nose); m.zc(r * 1.06, .16, 0, 0, L * .42, "black", seg=10)
        m.zc(r * .5, .03, 0, 0, -.02, "orange", seg=8)
        for a in range(0, 360, 90):
            with m.at(T(rz=a + 45)): m.poly([(r * .5, .1), (r * 2.0, -.2), (r * 2.0, .3), (r * .95, L * .36)], .1, T(0, -.05, 0), color=nose)

def rocket_bay(l):
    b = K("Base"); R = 2.3
    b.sq(4.95, 4.95, .22, "stone_dark"); n = 10
    arc = lambda r, a=1.0: [(r * math.cos(PI * i / n), r * math.sin(PI * i / n) * a) for i in range(n + 1)]
    b.poly(arc(R, .92), 4.35, T(0, -2.3, .2), color="orange", shade=.4)
    for y in (-2.36, -1.0, .35, 1.68): b.poly(arc(R + .13, .94), .3, T(0, y, .2), color="amber_dark" if y < 1.6 else "metal_dark", shade=.35)
    b.poly([(-1.35, 0), (1.35, 0), (1.35, 1.15), (.95, 1.5), (-.95, 1.5), (-1.35, 1.15)], .12, T(0, 1.98, .22), color="black"); b.hazard(2.7, .26, 0, 2.0, 1.52, n=8, d=.14)
    for i in range(3): b.bx(2.5, .1, .2, 0, 2.09, 1.0 + i * .17, "metal", b=.02)
    cog(b, .8, .16, 8, T(0, -2.34, 1.0, rx=90), "metal_dark", "yellow"); b.hazard(3.4, .24, 0, -2.4, .25, n=10, d=.06)
    for x in (-1, 1): b.bx(.26, .4, 1.5, x * 1.5, 2.1, .1, "yellow", b=.05, shade=.4); b.zc(.1, .16, x * 1.5, 2.1, 1.62, "red", seg=6, mat="M_glow")
    rocks = {1: ((0, 0, 1.28),), 2: ((-.75, 0, 1.0), (.75, 0, 1.0)), 3: ((0, .1, 1.4), (-1.2, -.12, .95), (1.2, -.12, .95))}[l]
    for x, y, k in rocks:
        z = .2 + .94 * (R + .1) * math.sin(math.acos(min(.9, abs(x) / R))); tilt = -52
        with b.at(T(x, -1.35 + y, z + .25)):
            b.beam((0, -.5, -.5), (0, 1.5, 1.0), .5 * k, "metal_dark", d=.24, b=.04)
            for q in (0, 1): b.bx(.8 * k, .26, .34, 0, .15 + q * .85, .0 + q * .66, "yellow", rx=38, b=.05)
        rocket(b, T(x, -1.75 + y, z + .3 * k, rx=tilt), 3.1 * k, .42 * k, "white", "red" if x == 0 or l == 2 else "purple")
        b.beam((x, .2, z - .3), (x, .35, z + 1.35), .18, "metal")
    if l >= 2:
        for x in (-1, 1): b.bx(.5, .5, .5, x * 2.1, 2.2, .1, "wood", rz=x * 12, b=.04)
    if l == 3:
        for x in (-1, 1):
            b.bx(.5, 3.6, 1.25, x * 2.35, -.2, -.1, "metal_dark", ry=-x * 8, b=.08, shade=.4)
            for y in (-1.3, -.2, .9): b.bx(.12, .5, .5, x * 2.62, y, .35, "orange", ry=-x * 8, b=.03)
        b.beam((-2.0, -2.0, .4), (-2.05, -2.05, 4.3), .12, "metal_light"); b.zc(.14, .2, -2.05, -2.05, 4.3, "red", seg=6, mat="M_glow")
    b.finish()

def medic_tent(l):
    b = K("Base"); b.slab(1.98, .16, "wood", seg=10, rim=.04); R = 1.72; h = (1.25, 1.3, 1.35)[l - 1]
    P2 = ("#fbf5ea", "#ff8fb0"); b.staves([(R, .1), (R * .96, h), (0, h)], T(rz=9), P2, seg=20, per=2, shade=.3)
    top = (2.55, 2.75, 2.45)[l - 1]
    b.staves([(R * 1.14, h - .22), (R * 1.14, h + .02), (R * .62, h + .55), (R * .25, top - .25), (.12, top), (0, top)], T(rz=9), P2, seg=20, per=2, shade=.12)
    if l == 3: b.staves([(.62, 2.1), (.6, 2.5), (.78, 2.42), (.8, 2.56), (.4, 2.85), (.1, 3.2), (0, 3.2)], T(rz=0), P2, seg=10, shade=.12); top = 3.2
    # opening with tied-back flaps, a cot peeking out
    b.poly([(-.62, 0), (.62, 0), (.1, 1.0), (-.1, 1.0)], .16, T(0, R * .93, .12), color="crimson_dark")
    for x in (-1, 1): b.poly([(x * .1, 1.02), (x * .5, .55), (x * .56, 0), (x * .86, 0), (x * .8, .62), (x * .3, 1.02)][::x], .1, T(0, R * .98 + .06, .12), color="white", shade=.25); b.ball(.09, T(x * .63, R + .16, .7), seg=6, rings=4, color="gold")
    for a in range(0, 360, 72):
        with b.at(T(rz=a + 36)): b.beam((0, 1.9, .05), (0, 1.55, h), .06, "rope"); b.bx(.14, .14, .3, 0, 1.92, .0, "wood_dark", b=0)
    b.bx(.62, .5, .42, 1.25, 1.45, .12, "white", rz=-24, b=.05); b.poly(sc(HEART, .17), .04, T(1.36, 1.68, .33, rz=-24), color="heart")
    if l >= 2:  # side ward
        for x in ((1,) if l == 2 else (1, -1)):
            with b.at(T(x * 1.35, -.55, 0)): b.poly([(-.62, 0), (.62, 0), (.66, .85), (0, 1.45), (-.66, .85)], 1.5, T(0, -.75, .1), color="white", shade=.35); b.poly([(-.78, .72), (0, 1.42), (.78, .72), (.78, .9), (0, 1.62), (-.78, .9)], 1.66, T(0, -.83, .1), color="pink"); b.poly(sc(HEART, .26), .06, T(0, .74, .72), color="heart")
    b.zc(.07, .4, 0, 0, top - .05, "gold", seg=6)
    o = b.finish(); s = (.42, .52, .62)[l - 1]; g = K("Glow"); g.poly(sc(HEART, s), .26, T(0, -.13, 0), color="heart", mat="M_glow"); g.finish(o, (0, 0, top + .28 + s * .9))
    empty("Top", o, (0, 0, top + .28 + s * .9))
    if l == 3:
        q = K("Spin"); q.torus(1.05, .07, T(rx=10), seg=18, sides=5, color="gold")
        for i in range(3):
            with q.at(T(rx=10) @ T(rz=120 * i)): q.ball(.15, T(1.05, 0, 0), seg=6, rings=4, color="white")
        q.finish(o, (0, 0, top + .3))

def rally_flag(l):
    b = K("Base")
    for i, (x, y, r) in enumerate(((.0, .0, .42), (.28, .16, .24), (-.26, .2, .25), (.05, -.3, .26), (-.3, -.15, .2))): b.lathe([(0, -.6), (r, -.6), (r * 1.05, .02), (r * .8, .3 if i == 0 else .16), (0, .38 if i == 0 else .2)], T(x, y, 0, rz=i * 31), seg=7, color=("stone", "stone_dark")[i % 2], smooth=False, shade=.4)
    b.beam((0, 0, .1), (.06, 0, 3.75), .18, "wood_dark", b=.03, w1=.13); b.lathe([(0, 0), (.13, .08), (.16, .2), (.08, .32), (0, .46)], T(.06, 0, 3.7), seg=7, color="gold")
    b.torus(.12, .05, T(.02, 0, 1.0), seg=8, sides=4, color="red"); b.torus(.12, .05, T(.02, 0, 1.12), seg=8, sides=4, color="yellow")
    o = b.finish(); f = K("Flag"); n = 7; W, H = 1.65, 1.15; yy = lambda x: .13 * math.sin(x * 4.2) * min(1, x * 1.5)
    def cloth():
        for side in (1, -1):
            g = [[f.bm.verts.new((W * i / n, yy(W * i / n) + side * .025, z + .08 * math.sin(i * .9))) for z in (0, H * .22, H)] for i in range(n + 1)]
            for i in range(n):
                for j in range(2):
                    q = (g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]); f.bm.faces.new(q if side < 0 else q[::-1])
    fs = f._add(cloth, Matrix(), color="#ffffff", part=0, emit=0, mat="M_vcol", smooth=True); f.tint(fs, ("yellow", "blue"), lambda c: 1 if c.z > H * .23 else 0)
    for x, z in ((.6, .8), (1.02, .84)): f.yc(.1, .12, x, yy(x) - .06, z, "white", seg=8)
    f.tube([(.6, yy(.6), .55), (.72, yy(.72), .47), (.88, yy(.88), .47), (1.02, yy(1.02), .57)], .05, sides=5, color="white")
    f.finish(o, (.08, 0, 2.42))

def pad(m, x, y, z, r=.8, c="yellow"):
    """Drone landing pad with a painted ring."""
    m.lathe([(0, 0), (r * .7, 0), (r, .1), (r, .2), (0, .2)], T(x, y, z), seg=12, color="metal_dark", smooth=False); m.lathe([(r * .7, .2), (r * .72, .235), (r * .92, .235), (r * .94, .2)], T(x, y, z), seg=12, color=c, smooth=False)
    for q in (-1, 1): m.bx(r * .16, r * .75, .05, x + q * r * .27, y, z + .19, "white", b=0)
    m.bx(r * .5, r * .16, .05, x, y, z + .19, "white", b=0)

def scavenger_hub(l):
    b = K("Base"); b.sq(2.95, 2.95, .2, "stone_dark"); b.box(2.35, 1.95, 1.55, T(-.1, -.4, .15), bevel=.22, seg=2, taper=.93, color="yellow", shade=.35, smooth=False)
    b.bx(1.5, .1, 1.05, -.1, .56, .18, "black", b=.03); b.bx(1.5, .12, .34, -.1, .6, .92, "metal", b=.03); b.bx(1.5, .12, .16, -.1, .58, .74, "metal_light", b=.02); b.hazard(1.75, .2, -.1, .54, 1.27, n=6, d=.12)
    for x in (-.98, .78): b.bx(.17, .22, 1.2, x, .58, .15, "metal_dark", b=.03)
    for i, (x, y, r, c) in enumerate(((1.08, .95, .24, "metal"), (.75, 1.12, .17, "gold"), (1.2, .62, .17, "purple"), (1.0, .98, .15, "gold"))): b.bx(r * 1.6, r * 1.6, r * 1.5, x, y, .18 + (i == 3) * .32, c, rx=i * 14, rz=i * 33, b=.04)
    b.bx(1.0, .7, .14, -.1, 1.05, .1, "metal_dark", b=.03)
    pads = [(-.1, -.45, 1.75, .88)]; b.zc(.45, .2, -.1, -.45, 1.6, "black", seg=8)
    if l >= 2: pads.append((.88, .28, 2.45, .62)); b.beam((1.2, .2, .1), (.95, .25, 2.45), .24, "metal_dark", b=.04); b.beam((1.18, .2, 1.2), (.4, .1, 1.7), .13, "yellow")
    if l == 3: pads.append((-.9, .3, 3.05, .6)); b.beam((-1.25, .15, .1), (-.95, .28, 3.05), .24, "metal_dark", b=.04); b.beam((-1.2, .2, 1.4), (-.5, .0, 1.7), .13, "yellow"); b.beam((-.9, .28, 2.6), (.75, .25, 2.4), .13, "yellow"); b.xc(.3, .5, -1.35, -.6, .9, "orange", seg=8); b.xc(.3, .5, 1.12, -.6, .9, "orange", seg=8)
    for x, y, z, r in pads: pad(b, x, y, z, r)
    b.beam((-1.05, -1.2, 1.4), (-1.1, -1.25, (2.6, 2.9, 3.6)[l - 1]), .1, "metal_dark")
    o = b.finish()
    for i, (x, y, z, r) in enumerate(pads): empty(nm("Pad", i), o, (x, y, z + .25))
    s = K("Spin"); s.zc(.1, .14, 0, 0, 0, "red", seg=6); s.lathe([(0, .05), (.3, .14), (.42, .32), (.36, .34), (0, .16)], T(0, .04, .22, rx=-62), seg=8, color="white", smooth=False); s.ball(.09, T(0, .4, .36), seg=6, rings=4, color="orange", mat="M_glow"); s.finish(o, (-1.1, -1.25, (2.6, 2.9, 3.6)[l - 1]))

def cog(m, r, h, n, mt, c, hub="metal_dark"):
    m.cyl(r * .82, h, mt, seg=12, color=c)
    with m.at(mt):
        for i in range(n):
            with m.at(T(rz=360 * i / n)): m.box(r * .34, r * .4, h, T(r * .86, 0, 0), color=c, taper=.95)
        m.zc(r * .35, h + .1, 0, 0, -.02, hub, seg=8)

def repair_bay(l):
    b = K("Base"); b.sq(2.95, 2.95, .2, "stone_dark")  # a toolbox big enough to live in
    b.box(2.5, 1.8, 1.25, T(0, -.4, .15), bevel=.1, color="leaf", shade=.35); b.box(2.6, 1.9, .34, T(0, -.4, 1.36), bevel=.12, color="leaf_light")
    b.bx(1.2, .1, .95, 0, .48, .18, "black", b=.03); b.bx(1.4, .14, .16, 0, .5, 1.1, "white", b=.03)
    for x in (-.95, .95): b.bx(.42, .1, .3, x, .5, .3, "leaf_dark", b=.03); b.bx(.42, .1, .3, x, .5, .72, "leaf_dark", b=.03); b.bx(.2, .08, .07, x, .56, .42, "metal_light", b=0); b.bx(.2, .08, .07, x, .56, .84, "metal_light", b=0); b.bx(.26, .16, .34, x * .8, .54, 1.25, "gold", b=.04)
    hy = -1.1; hz = .45 if l == 3 else 0; b.tube([(-1.0, hy, 1.6), (-1.0, hy, 2.15 + hz), (-.8, hy, 2.4 + hz), (.8, hy, 2.4 + hz), (1.0, hy, 2.15 + hz), (1.0, hy, 1.6)], .13, sides=6, color="metal_dark"); b.xc(.2, 1.0, 0, hy, 2.4 + hz, "red", seg=8)
    b.bx(1.0, .7, .14, 0, 1.0, .1, "metal_dark", b=.03)
    dz = .5 if l == 3 else 0
    if l == 3: b.box(2.2, 1.0, .62, T(0, -.8, 1.66), bevel=.1, color="orange", shade=.25); b.bx(.5, .1, .16, 0, -.29, 1.85, "white", b=.03)
    with b.at(T(-.3, -.75, 1.4 + dz, ry=-13)): b.poly(sc(WRENCH, 1.9), .26, T(0, -.13, 0), color="metal_light", mat="M_metal")
    if l >= 2:
        with b.at(T(.45, -.7, 1.4 + dz, ry=17)): b.beam((0, 0, 0), (0, 0, 1.75), .2, "wood_light", b=.03); b.bx(.95, .4, .4, .05, 0, 1.65, "red", b=.07); b.bx(.16, .44, .44, .5, 0, 1.63, "metal_light", b=.03)
    pads = [(.72, .05, 1.68, .55)]
    if l >= 2: pads.append((-1.0, .85, 1.5, .5)); b.beam((-1.05, .95, 0), (-1.0, .88, 1.5), .2, "metal_dark", b=.03)
    if l == 3: pads.append((1.05, .9, 2.5, .5)); b.beam((1.15, .98, 0), (1.07, .92, 2.5), .2, "metal_dark", b=.03)
    for x, y, z, r in pads: pad(b, x, y, z, r, "lime")
    if l == 3:
        for x in (-1, 1): b.bx(.2, 1.7, .8, x * 1.32, -.4, .1, "white", b=.06, shade=.35)
    o = b.finish()
    for i, (x, y, z, r) in enumerate(pads): empty(nm("Pad", i), o, (x, y, z + .25))
    s = K("Spin"); cog(s, (.42, .52, .72)[l - 1], .2, 8, T(), "orange"); 
    s.finish(o, (-.72 if l < 3 else -.5, -.05 if l < 3 else .1, 1.72))

def auto_upgrader(l):
    b = K("Base"); b.slab(1.48, .3, "stone_dark"); b.staves([(1.2, .25), (1.14, .55), (0, .6)], T(), ("yellow", "purple_dark"), seg=12)
    b.box(1.15, 1.05, 1.35, T(0, 0, .5), bevel=.15, taper=.85, color="purple", shade=.4); b.eyes(.24, .5, 1.42, .15, c="lime", lid="purple_dark", tilt=8); b.bx(.6, .08, .1, 0, .52, 1.05, "black", b=0)
    for x in (-1, 1):
        b.beam((x * .5, 0, 1.6), (x * .82, 0, 2.0), .26, "metal_dark", b=.04); b.beam((x * .82, -.02, 1.9), (x * .82, 0, 4.35), .2, "gold", b=.04); b.ball(.2, T(x * .82, 0, 4.45), seg=8, rings=5, color="purple")
        b.beam((x * .6, .1, 1.35), (x * 1.2, .35, 1.75), .2, "metal", b=.03); b.ball(.17, T(x * 1.2, .35, 1.75), seg=6, rings=5, color="gold"); b.beam((x * 1.2, .35, 1.75), (x * 1.15, .85, 1.3), .17, "metal", b=.03)
    b.bx(.6, .28, .28, 1.15, .95, 1.12, "red", rz=8, b=.05)
    with b.at(T(-1.15, .78, 1.22, rx=-38)): b.poly(sc(WRENCH, .75), .14, T(0, -.07, 0), color="metal_light")
    b.beam((-.9, 0, 2.1), (.9, 0, 2.1), .2, "gold", b=.03)
    o = b.finish(); g = K("Glow")
    for i in range(3): g.poly(sc(CHEVRON, .52 + .06 * i), .3, T(0, -.15, -.8 + i * .72), color=("lime_dark", "lime", "acid")[i], mat="M_glow")
    g.finish(o, (0, 0, 3.2)); s = K("Spin"); cog(s, 1.02, .2, 10, T(), "metal_light"); s.finish(o, (0, 0, .62)); empty("Top", o, (0, 0, 4.9))

def overclock(l):
    b = K("Base"); b.slab(.98, .35, "stone_dark"); H = (4.4, 4.6, 4.8)[l - 1]; R = (.78, .88, 1.0)[l - 1]
    b.lathe([(.8, .3), (.72, .8), (.42, 1.1), (.34, H - R - .3), (.5, H - R - .1), (0, H - R)], seg=8, color="orange", smooth=False, shade=.4)
    for z, r in ((.82, .76), (1.55, .48), (2.4, .45)): b.zc(r, .16, 0, 0, z, "metal_dark" if z > 1 else "yellow", seg=8, rz=22)
    for a in (45, 135, 225, 315):
        with b.at(T(rz=a)): b.beam((.9, 0, 0), (.4, 0, 1.75), .2, "amber_dark", d=.3 if l < 3 else .42, b=.04)
    b.cyl(R * 1.12, .52, T(0, -.26, H, rx=-90), seg=16, bevel=.08, color="brass", shade=.3)
    b.zc(.17, .3, 0, 0, H + R * 1.1 - .04, "metal_dark", seg=8); b.zc(.26, .2, 0, 0, H + R * 1.1 + .2, "red", seg=8, b=.03)
    for x in (-1, 1): b.bx(.2, .22, .28, x * R * .78, 0, H + R * .82, "red", ry=x * 42, b=.03)
    for s in (1, -1):
        with b.at(T(0, 0, H, rz=0 if s > 0 else 180)):
            b.yc(R * .92, .05, 0, .25, 0, "white", seg=16)
            for i in range(8): b.box(.1, .04, .22, T(0, .31, 0, ry=45 * i) @ T(0, 0, R * .62), color="ink" if i % 2 else "red")
            b.poly([(0, 0)] + [(R * .5 * math.sin(math.radians(a)), R * .5 * math.cos(math.radians(a))) for a in range(100, -1, -20)][::1], .03, T(0, .29, 0), color="orange")
    if l == 3:
        for x in (-1, 1): b.poly([(x * .8, -.35), (x * 1.75, .1), (x * 1.35, .22), (x * 1.95, .62), (x * 1.4, .62), (x * 1.75, 1.15), (x * .75, .55)][::x], .2, T(0, -.1, H), color="yellow", shade=.25)
    o = b.finish(); r = K("Roll")  # clock hands, one per face, turning about the watch axis
    for s in (1, -1): r.box(.06, .16, R * .7, T(s * .36, 0, -.08), color="ink", taper=.4); r.xc(.11, .1, s * .37, 0, 0, "red", seg=8)
    r.finish(o, (0, 0, H), (0, 0, 90))
    g = K("Glow"); g.poly(sc(BOLT, (.42, .5, .62)[l - 1]), .2, T(0, -.1, 0), color="yellow", mat="M_glow"); gz = H + R * 1.1 + .4 + (.42, .5, .62)[l - 1]; g.finish(o, (0, 0, gz)); empty("Top", o, (0, 0, gz))
    for i in range(l - 1 if l < 3 else 2):
        s = K(nm("Spin", i)); q = .86 - i * .12; s.torus(q, .08, T(rx=9 * (1 - 2 * i)), seg=16, sides=5, color="orange", mat="M_glow")
        for a in (0, 120, 240):
            with s.at(T(rx=9 * (1 - 2 * i)) @ T(rz=a)): s.ball(.16, T(q, 0, 0), seg=6, rings=4, color="yellow")
        s.finish(o, (0, 0, 2.0 + i * .85))

def horseshoe(m, R, r, h):
    """Toy magnet in the XZ plane, poles up."""
    arc = [(R * math.cos(PI + PI * i / 8), 0, R * math.sin(PI + PI * i / 8)) for i in range(9)]
    m.tube([(-R, 0, h)] + arc + [(R, 0, h)], r, sides=8, color="red", shade=.3)
    for x in (-R, R): m.zc(r * 1.12, .34, x, 0, h - .02, "white", seg=8, b=.04)

def magnet_pylon(l):
    b = K("Base"); b.slab(.98, .3, "stone_dark"); Z = (2.35, 2.6, 2.75)[l - 1]
    b.staves([(.78, .28), (.7, .6), (0, .62)], T(), ("red", "white"), seg=10); b.lathe([(.4, .6), (.26, .95), (.22, Z - 1.0), (.42, Z - .82), (0, Z - .8)], seg=8, color="blue_dark", smooth=False, shade=.3)
    for i in range(1 + l): b.torus(.36, .085, T(0, 0, .95 + i * .22, rx=(3, -3)[i % 2]), seg=10, sides=5, color="orange")
    for a in (0, 90, 180, 270):
        with b.at(T(rz=a + 45)): b.bx(.4, .3, .5, .78, 0, .0, "metal", ry=-12, b=.05, shade=.3)
    o = b.finish(); s = K("Spin"); R, r = ((.62, .23), (.72, .28), (.8, .29))[l - 1]
    horseshoe(s, R, r, .55 + .1 * l)
    if l == 3:
        with s.at(T(0, 0, -.02, rz=90)): horseshoe(s, R, r * .98, .85)
    s.finish(o, (0, 0, Z)); g = K("Glow"); g.ball((.24, .32, .42)[l - 1], seg=10, rings=6, color="cyan", mat="M_glow"); g.finish(o, (0, 0, Z + .55 + .1 * l)); empty("Top", o, (0, 0, Z + .55 + .1 * l))
    if l >= 2:  # captured loot in orbit
        q = K("Spin2"); n = 4 if l == 2 else 7
        for i in range(n):
            with q.at(T(rx=8) @ T(rz=360 * i / n)): q.cyl(.17, .08, T(R + .62, 0, (i % 3) * .12 - .1, rx=60, rz=i * 40), seg=8, color="gold") if i % 2 == 0 else q.bx(.22, .22, .22, R + .62, 0, (i % 3) * .14 - .1, ("metal_light", "purple")[i % 4 // 2], rx=30, ry=20 * i, b=.03)
        q.finish(o, (0, 0, Z + .25))

ALL = dict(barracks=(barracks, 3), breach_squad=(breach_squad, 3), rocket_bay=(rocket_bay, 3), medic_tent=(medic_tent, 3), rally_flag=(rally_flag, 1), scavenger_hub=(scavenger_hub, 3), repair_bay=(repair_bay, 3), auto_upgrader=(auto_upgrader, 1), overclock=(overclock, 3), magnet_pylon=(magnet_pylon, 3))
