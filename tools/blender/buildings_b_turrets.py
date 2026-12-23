"""Category 5: turrets and artillery. Barrels lie along +Y when Pitch is 0."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_b_kit import *

def watchtower(l):
    H = (3.55, 3.85, 4.15)[l - 1]; b = K("Base")
    if l == 1:
        for x in (-.8, .8):
            for y in (-.8, .8): b.bx(.5, .5, .85, x, y, -.6, "stone", rz=x * 9, b=.07, shade=.5)
    else:
        b.sq(2.0, 2.0, .55, "stone_dark" if l == 3 else "stone")
        b.bx(1.75, 1.75, .35, 0, 0, .5, "stone", rz=2, b=.08)
    if l == 3:  # armored skirt around the shins
        b.box(1.75, 1.75, 1.35, T(0, 0, .8), bevel=.08, taper=.86, color="steel_dark", shade=.4)
        for a in (0, 90, 180, 270):
            with b.at(T(rz=a)): b.bx(.95, .1, .8, 0, .86, 1.0, "steel", rx=6, b=.04); b.bx(.4, .1, .12, 0, .92, 1.4, "black", rx=6, b=0)
    top = lambda s, t: s * (.82 - .27 * t)
    for x in (-1, 1):
        for y in (-1, 1): b.beam((x * .82, y * .82, .1), (x * .55, y * .55, H), .22, "wood_dark" if x * y > 0 else "wood", b=.03, shade=.45)
    z0, z1 = (.45, H - .35) if l == 1 else (.9, H - .35) if l == 2 else (2.15, H - .3)
    t0, t1 = z0 / H, z1 / H
    for a in (0, 90, 180, 270):
        with b.at(T(rz=a)):
            b.beam((-top(1, t0), top(1, t0) + .08, z0), (top(1, t1), top(1, t1) + .08, z1), .15, "wood_light", d=.07)
            b.beam((top(1, t0), top(1, t0) + .1, z0 + .1), (-top(1, t1), top(1, t1) + .1, z1 + .05), .15, "plank", d=.07)
    for i in range(4): b.bx(.5, (2.0, 1.86, 2.04, 1.92)[i], .16, -.76 + i * .505, 0, H - .04, ("plank", "wood_light", "wood", "plank")[i], rz=(1, -1, 1.5, -1)[i], b=.03)
    b.bx(1.7, .16, .16, 0, .6, H - .2, "wood_dark", b=0); b.bx(1.7, .16, .16, 0, -.6, H - .2, "wood_dark", b=0)
    for x in (-.24, .24): b.beam((x, -1.12, -.2), (x, -.98, H + .1), .09, "wood_dark")
    for i in range(6): b.bx(.5, .09, .09, 0, -1.1 + i * .02, .35 + i * (H - .5) / 5.6, "wood_light", b=0)
    if l >= 2: b.poly([(-.36, -.42), (0, -.58), (.36, -.42), (.36, .3), (-.36, .3)], .07, T(0, .99, H - .42), color="red"); b.poly(sc(star(), .2), .05, T(0, 1.05, H - .46), color="yellow")
    y = K("Yaw")
    y.staves([(0, 0), (.62, 0), (.8, .42), (.76, .86), (.66, .86), (.68, .3), (0, .3)], T(), ("plank", "wood", "wood_light", "wood"), seg=12, shade=.4)
    for r, z in ((.755, .22), (.8, .62)): y.torus(r, .04, T(0, 0, z), seg=12, sides=4, color="metal_dark" if l < 3 else "steel")
    y.bean(0, -.16, .3, h=1.38, r=.46, helmet="blue", mood=1)
    for sx in (-1, 1): y.ball(1, T(sx * .42, .2, .92, rx=60, rz=sx * 14, s=(.12, .12, .25)), seg=6, rings=4, color="bean")
    y.bx(.2, .22, .3, 0, .74, .64, "metal_dark", b=.03)
    if l == 1:
        y.beam((-.62, -.4, .5), (-.7, -.44, 2.0), .07, "wood_dark"); y.poly([(0, 0), (.62, .17), (0, .4)], .05, T(-.7, -.46, 1.55, rz=200), color="red")
    if l == 2:  # signal lantern and a high backboard
        y.beam((-.6, -.4, .5), (-.66, -.44, 1.95), .08, "wood_dark"); y.beam((-.66, -.44, 1.9), (-.66, .0, 2.0), .07, "wood_dark")
        y.zc(.13, .24, -.66, -.02, 1.66, "yellow", seg=6, mat="M_glow"); y.zc(.19, .12, -.66, -.02, 1.88, "metal_dark", r2=.05, seg=6)
        y.bx(1.15, .1, .6, 0, -.74, .7, "steel", rx=8, b=.04)
    if l == 3:
        for x in (-.66, .66):
            y.beam((x, -.5, .6), (x * 1.05, -.62, 2.0), .1, "metal_dark"); y.beam((x, .42, .7), (x * 1.05, .5, 2.0), .1, "metal_dark")
            y.bx(.1, .95, .55, x * 1.2, -.05, .55, "steel", ry=-x * 8, b=.04)
        y.lathe([(0, 1.92), (1.22, 1.88), (1.28, 2.0), (.72, 2.38), (0, 2.5)], T(rz=45, s=(1, 1, 1)), seg=4, color="roof", smooth=False, shade=.25)
        y.lathe([(1.2, 1.84), (1.33, 1.84), (1.33, 1.98), (1.2, 1.98)], T(rz=45), seg=4, color="metal_dark", smooth=False)
        y.lathe([(0, 2.4), (.3, 2.4), (.22, 2.62), (0, 2.66)], T(rz=45), seg=4, color="yellow", smooth=False)
    p = K("Pitch"); xs = (0,) if l == 1 else (-.17, .17); L = (1.15, 1.25, 1.45)[l - 1]
    p.bx(.24 if l == 1 else .56, .62, .24, 0, -.02, -.12, "gun", b=.04); p.bx(.14, .42, .2, 0, -.42, -.14, "wood", rx=-6, b=.03)
    for x in xs:
        p.yc(.075, L, x, .2, .02, "metal", seg=8, mat="M_metal"); p.yc(.115, .24, x, .2 + L - .2, .02, "gun", seg=8); p.yc(.12, .22, x, .3, .02, "wood", seg=8)
        p.bx(.13, .2, .34, x, .02, -.42, "brass", rx=10, b=.03)
    p.bx(.08, .1, .12, 0, -.05, .12, "red", b=0)
    if l == 3: p.bx(1.12, .09, .5, 0, .34, -.36, "steel", rx=-8, b=.04); p.bx(.3, .1, .3, 0, .36, .1, "steel", rx=-8, b=.03)
    rig(b, y, (0, 0, H + .12), p, (0, .74, .98), 0, [(x, .26 + L, .02) for x in xs])

def gatling(l):
    b = K("Base"); b.slab(1.5, .3, "stone_dark")
    b.staves([(1.3, .25), (1.3, .5), (1.16, .62), (0, .62)], T(), ("yellow", "black"), seg=16, per=1)
    if l >= 2:
        for a in range(0, 360, 90): 
            with b.at(T(rz=a + 45)): b.bx(.95, .3, .75, 0, 1.38, -.1, "blue_dark", rx=12, b=.06, shade=.35)
    if l == 3:
        for a in range(0, 360, 90):
            with b.at(T(rz=a)): b.bx(.7, .26, .6, 0, 1.42, -.05, "yellow", rx=14, b=.06, shade=.35)
    y = K("Yaw"); tz = 1.22 if l < 3 else 1.4
    y.zc(1.0, .18, 0, 0, 0, "metal_dark", seg=14, b=.05)
    y.box(.98, 1.25, 1.55 if l < 3 else 1.85, T(0, -.05, .12), bevel=.2, seg=2, taper=.84, color="blue", shade=.35, smooth=False)
    y.bx(.5, .3, .16, 0, .5, 1.0 + (l == 3) * .2, "blue_dark", b=.04)
    y.eyes(.2, .55, 1.36 + (l == 3) * .2, .13, lid="blue_dark")
    for i in range(3): y.bx(.5, .06, .07, 0, .62 - i * .008, .45 + i * .14, "blue_dark", b=0)
    y.xc(.5 if l < 3 else .58, 1.15 if l == 1 else 1.5, 0, -.82, .78, "brass", seg=12, b=.08, shade=.3); y.xc(.52 if l < 3 else .6, .2, 0, -.82, .78, "red", seg=12)
    n = (4, 6, 5)[l - 1]; L = (1.15, 1.45, 1.4)[l - 1]
    for sx in (-1, 1): y.tube([(sx * .5, -.8, 1.2), (sx * .72, -.6, 1.55), (sx * .8, -.25, 1.5)], .11, sides=6, color="yellow")
    if l == 2: y.bx(.7, .9, .14, 0, -.1, 1.68, "yellow", b=.05)
    if l == 3:
        for x in (-.26, 0, .26): y.poly([(-.5, 0), (.42, 0), (.3, .16), (-.3, .36 if x else .5), (-.55, .3 if x else .42)], .15, T(x + .075, 0, 1.9, rz=90), color="yellow" if x == 0 else "blue_dark")
    p = K("Pitch"); p.xc(.17, 1.3, 0, 0, 0, "metal_dark", seg=8)
    pods = [(-.86, 0), (.86, 0)] if l < 3 else [(-.88, .37), (.88, .37), (-.88, -.37), (.88, -.37)]; R = .4 if l < 3 else .35
    for x, z in pods:
        p.yl([(0, -.5), (R * .7, -.5), (R, -.35), (R, .3), (R * .85, .38), (0, .38)], x, 0, z, "blue_dark", seg=10, smooth=False, shade=.3); p.yc(R * 1.07, .16, x, .02, z, "yellow", seg=10)
        if l == 2: p.bx(.95, .1, .95, x, .36, z - .5, "steel", rx=-6, b=.06)
    if l == 3:
        for sx in (-1, 1): p.bx(.14, 1.05, 1.5, sx * 1.31, 0, -.75, "steel", b=.06, shade=.3)
    _, _, po = rig(b, y, (0, 0, .62), p, (0, .12, tz), 0, [(x, .5 + L, z) for x, z in pods])
    for i, (x, z) in enumerate(pods):  # local X is the barrel axis, so code can roll them like every other roller
        r = K(nm("Roll", i)); rr = R * .56
        r.xc(.07, L, L / 2, 0, 0, "metal_dark", seg=5)
        for j in range(n):
            a = 2 * PI * j / n; r.xc(R * (.21 if n > 5 else .25), L, L / 2, rr * math.cos(a), rr * math.sin(a), "metal_light", seg=6, mat="M_metal")
        for q in (.3, L - .16): r.xc(R * .9, .13, q, 0, 0, "gun" if q > .5 else "brass", seg=10)
        r.finish(po, (x, .36, z), (0, 0, 90))

def dragon(p, l, lite=False):
    """Dragon head around a flame nozzle, neck pivot at the origin."""
    p.yl([(0, -.25), (.4, -.25), (.36, .0), (.42, .1), (.34, .25), (.4, .35), (.3, .55), (0, .55)], 0, 0, 0, "metal_dark", seg=10, smooth=False)
    p.ball(1, T(0, .68, .1, s=(.47, .46, .4)), seg=10, rings=6, color="red", shade=.35)
    p.box(.62, .72, .3, T(0, 1.08, .06, rx=-4), bevel=.1, taper=.8, color="red", shade=.2)        # snout
    p.box(.54, .74, .15, T(0, 1.02, -.36, rx=-15), bevel=.05, color="crimson", shade=.2)          # jaw
    p.yc(.17, .62, 0, .8, -.05, "gun", seg=8); p.yc(.23, .14, 0, 1.36, -.05, "brass", seg=10); p.yc(.15, .03, 0, 1.49, -.05, "orange", seg=8, mat="M_glow")
    for x in (-.24, .24):
        p.zc(.07, .2, x, 1.38, .1, "white", r2=.0, seg=5); p.lathe([(.075, 0), (0, -.24)], T(x, 1.36, .1), seg=5, color="white", smooth=False)
        p.lathe([(.065, 0), (0, .2)], T(x * .85, 1.28, -.3), seg=5, color="white", smooth=False)
        if not lite: p.ball(.09, T(x * .62, 1.36, .37), seg=6, rings=4, color="crimson_dark")
        p.ball(1, T(x * 1.22, .86, .34, s=(.13, .13, .15)), seg=6 if lite else 8, rings=4 if lite else 5, color="yellow", mat="M_glow"); p.bx(.05, .06, .19, x * 1.28, .97, .26, "black", b=0)
        p.bx(.34, .24, .11, x * 1.2, .88, .43, "crimson_dark", ry=-x * 75, b=.03)
        k = 1 + .3 * (l - 1); s = x / .24
        p.horn((s * .24, .55, .36), (s * .66, .1, .45), (s * .45, -.12 * k, .62 + .42 * k), .13, n=4)
        if l >= 2: p.horn((s * .36, .7, .0), (s * .75, .55, -.02), (s * .84, .12, .2), .1, n=3, sides=5)
    for i in range(1 if lite else 3): p.poly([(-.13, 0), (.13, 0), (-.12, .28 - i * .04)], .09, T(-.045, .92 - i * .24, .36 + (.06, .1, .06)[i], rz=90), color="orange")

def flamer(l):
    b = K("Base")
    fs = b.staves([(0, -.6), (1.5, -.6), (1.5, .05), (1.42, .1), (1.42, .72), (1.24, .95), (0, .95)], T(rz=18), ("stone", "stone_dark", "#b8afa4", "stone", "stone_dark"), seg=10, shade=.45)
    for a in range(0, 360, 72):
        with b.at(T(rz=a + 54)): b.bx(.5, .12, .16, 0, 1.34, .45, "black", b=0)
    b.torus(1.27, .1, T(0, 0, .93), seg=14, sides=5, color="crimson_dark")
    if l >= 2:
        for a in range(0, 360, 72):
            with b.at(T(rz=a + 18)): b.bx(.72, .16, 1.0, 0, 1.38, -.05, "metal_dark", rx=5, b=.05, shade=.4); b.bx(.8, .2, .16, 0, 1.4, .1, "orange", rx=5, b=.04)
    if l == 3:
        for a in range(0, 360, 72):
            with b.at(T(rz=a + 18)): b.lathe([(.17, 0), (0, .5)], T(0, 1.4, .22, rx=-68), seg=6, color="cloth", smooth=False)
    y = K("Yaw")
    y.lathe([(0, 0), (1.12, 0), (1.14, .16), (.98, .4), (.62, .62), (0, .7)], seg=12, color="roof", smooth=False, shade=.35)
    y.bx(.8, .55, .5, 0, .5, .15, "crimson_dark", b=.1)
    tanks = (0,) if l == 1 else (-.42, .42)
    for x in tanks:
        r = .32 if l < 3 else .36
        y.lathe([(0, 0), (r * .8, .03), (r, .15), (r, .8), (r * .7, 1.0), (0, 1.06)], T(x, -.72, .2, rx=-8), seg=10, color="orange", shade=.35); y.zc(r * 1.06, .12, x, -.7, .62, "yellow", seg=10)
        y.zc(.1, .16, x, -.6, 1.18, "metal_dark", seg=6)
        y.tube([(x, -.6, 1.28), (x * .8, -.2, 1.2), (x * .5, .2, .75)], .06, sides=5, color="metal_dark")
    p = K("Pitch"); mz = [(0, 1.56, -.05)]
    dragon(p, l)
    if l == 3:
        for sx in (-1, 1):
            m = T(sx * .72, -.12, -.1, rz=-sx * 14, s=.74)
            with p.at(m): dragon(p, 1, True)
            mz.append(tuple(m @ Vector((0, 1.56, -.05))))
    rig(b, y, (0, 0, .95), p, (0, .42, .62), 0, mz)

def frost(l):
    b = K("Base"); b.slab(1.45, .3, "steel_dark")
    b.lathe([(1.5, .16), (1.46, .3), (1.2, .42), (0, .5)], seg=11, color="white", shade=.15)
    b.zc(.8, .5, 0, 0, .4, "blue_dark", r2=.68, seg=10, shade=.4)
    spots = [(35, 1.15, .8, .2), (155, 1.2, 1.05, .24), (205, 1.12, .7, .19), (285, 1.2, .85, .2)] + ([(80, 1.25, 1.0, .2), (250, 1.2, 1.35, .27)] if l > 1 else []) + ([(120, 1.2, 1.5, .28), (325, 1.25, 1.2, .25), (180, 1.25, 1.7, .3)] if l > 2 else [])
    for i, (a, r, h, w) in enumerate(spots):
        with b.at(T(rz=a)): b.shard(r, 0, .1, w, h, ("ice", "cyan", "#d8f6ff")[i % 3], ry=20 + i * 3 % 9, rz=i * 20, shade=.4)
    y = K("Yaw"); y.zc(.78, .16, 0, 0, 0, "metal_light", seg=12, b=.04)
    for sx in (-1, 1): y.poly([(-.55, 0), (.45, 0), (.3, 1.15), (-.1, 1.3), (-.4, 1.1)], .18, T(sx * .62 + .09, 0, .1, rz=90), color="blue", shade=.35); y.xc(.2, .3, sx * .64, .1, 1.05, "white", seg=8)
    if l >= 2:
        for sx in (-1, 1): y.lathe([(0, 0), (.2, .04), (.24, .15), (.24, .75), (.14, .92), (0, .96)], T(sx * .45, -.72, .1), seg=8, color="cyan", shade=.35); y.zc(.26, .1, sx * .45, -.72, .5, "white", seg=8)
    p = K("Pitch"); L = (1.35, 1.6, 1.8)[l - 1]
    p.yl([(0, -.75), (.3, -.72), (.47, -.5), (.5, -.1), (.42, .25), (.34, .4), (0, .4)], 0, 0, 0, "white", seg=12, shade=.3)
    p.yc(.53, .16, 0, -.3, 0, "blue", seg=12); p.yc(.44, .14, 0, .3, 0, "metal_dark", seg=12)
    p.lathe([(0, 0), (.27, .05), (.31, L * .5), (.23, L * .74), (0, L)], T(0, .38, 0, rx=-90), seg=6, color="cyan", smooth=False, mat="M_glow")
    for i in range(3 + l):  # frozen petals gripping the big crystal
        a = 360 * i / (3 + l) + 30
        with p.at(T(ry=a)): p.shard(0, .32, .3, .15, .85 + .12 * l, ("ice", "#d8f6ff")[i % 2], rx=-70)
    if l >= 2: p.yc(.4, .12, 0, .75, 0, "blue_dark", seg=8)
    if l >= 2:
        for i in range(3): p.shard(0, -.55 + i * .32, .3, .17, (.75, .95, .7)[i] * (1 if l == 2 else .8), ("cyan", "ice", "cyan")[i], rx=24 - i * 10)
        for sx in (-1, 1): p.shard(sx * .3, -.5, .2, .15, .75, "#d8f6ff", ry=sx * 42, rx=14)
    if l == 3:  # snowflake crown behind the tank
        for i in range(6):
            with p.at(T(ry=60 * i)): p.bx(.17, .16, 1.15, 0, -.5, .3, "white", b=.04); p.shard(0, -.42, 1.3, .17, .5, "cyan"); p.beam((0, -.42, .85), (.32, -.42, 1.15), .12, "ice"); p.beam((0, -.42, .85), (-.32, -.42, 1.15), .12, "ice")
    rig(b, y, (0, 0, .9), p, (0, .1, 1.18), 0, [(0, .42 + L, 0)])

def railsniper(l):
    H = (5.3, 5.8, 6.3)[l - 1]; b = K("Base"); b.slab(1.48, .32, "stone_dark", seg=6)
    z = .3; r = .95
    for i in range(4):  # crooked stack of drums, like a very serious lighthouse
        h = (H - .3) / 4; b.lathe([(r, 0), (r * .86, h - .12), (r * .94, h - .1), (r * .94, h), (0, h)], T((i % 2) * .05 - .02, (i % 3) * .03 - .03, z, rx=(1, -1.5, 1, 0)[i], rz=i * 17), seg=8, color=("white", "purple_dark", "white", "purple_dark")[i], smooth=False, shade=.35)
        z += h; r *= .84
    for a in (90, 210, 330):
        with b.at(T(rz=a)):
            b.beam((1.35, 0, -.3), (.62, 0, H * .55), .3, "metal_dark", b=.05, d=.24, w1=.2, shade=.4); b.bx(.6, .6, .3, 1.25, 0, .1, "metal", b=.07)
            if l >= 2: b.beam((1.3, 0, 1.4), (.35, 0, 3.6 + l * .3), .16, "purple", d=.5, b=.04); 
            if l == 3: b.bx(.16, .85, 1.5, 1.12, 0, .4, "metal_light", ry=-14, b=.06, shade=.4)
    for i in range(9): b.bx(.42, .1, .08, 0, -1.02 + i * .055, .6 + i * .48, "metal_dark", b=0)
    y = K("Yaw"); y.lathe([(0, -.05), (.62, -.05), (.95, .12), (.95, .28), (0, .28)], seg=8, color="metal_dark", smooth=False)
    for sx in (-1, 1): y.poly([(-.5, 0), (.5, 0), (.28, .95), (-.28, .95)], .16, T(sx * .46 + .08, 0, .25, rz=90), color="purple", shade=.35); y.xc(.2, .16, sx * .58, 0, .92, "yellow", seg=8)
    if l == 3: y.beam((-.75, -.5, .2), (-.85, -.6, 2.1), .08, "metal_dark"); y.lathe([(0, 0), (.3, .08), (.42, .22)], T(-.85, -.55, 2.0, rx=-60), seg=8, color="white", smooth=False); y.lathe([(.42, .22), (.3, .1), (0, .02)], T(-.85, -.55, 2.0, rx=-60), seg=8, color="metal", smooth=False)
    p = K("Pitch"); L = (2.9, 3.5, 4.1)[l - 1]; g = .2; p.M = T(s=1.22)
    p.box(.6, 1.5, .62, T(0, -.35, -.3), bevel=.12, taper=.86, color="white", shade=.3); p.bx(.44, .75, .42, 0, -1.3, -.26, "purple_dark", rx=-5, b=.08)
    p.bx(.66, .3, .68, 0, .2, -.33, "purple", b=.06)
    for sx in (-1, 1):
        p.box(.17, L, .36, T(sx * g, .3 + L / 2, -.2), bevel=.05, color="metal_light", mat="M_metal"); p.bx(.22, .5, .46, sx * (g + .02), L - .0, -.23, "gun", b=.05)
    p.bx(.2, L - .1, .12, 0, .3 + L / 2, -.06, "purple", b=0, mat="M_glow")
    for i in range(1 + l): p.bx(.72, .2, .6, 0, .75 + i * .62, -.3, "yellow" if i % 2 == 0 else "gun", b=.06)
    p.yl([(0, 0), (.15, 0), (.13, .3), (.13, .7), (.21, .95), (0, .95)], 0, -.55, .52, "gun", seg=8, smooth=False); p.yc(.15, .03, 0, .4, .52, "red", seg=8, mat="M_glow"); p.bx(.12, .3, .2, 0, -.2, .28, "gun", b=0)
    if l >= 2:
        for sx in (-1, 1): p.bx(.1, .9, .5, sx * .46, -.55, -.1, "purple_dark", ry=sx * 28, b=.03)
    if l == 3:
        for z in (.36, -.52): p.box(.16, L * .8, .2, T(0, .3 + L * .4, z - .02), bevel=.05, color="metal_light", mat="M_metal")
        for sx in (-1, 1): p.poly([(-.75, 0), (.35, 0), (.05, .5), (-.55, .72), (-.9, .62)], .12, T(sx * .3 + .06, -.5, .22, ry=sx * 24, rz=90), color="purple")
    rig(b, y, (0, 0, H), p, (0, 0, .95), 0, [(0, (.35 + L) * 1.22, 0)])

def tesla(l):
    b = K("Base"); b.slab(1.48, .32, "stone_dark"); H = (3.7, 4.1, 4.5)[l - 1]
    b.staves([(1.18, .25), (1.12, .62), (.98, .72), (0, .72)], T(), ("yellow", "black"), seg=12)
    b.lathe([(.66, .7), (.5, 1.1), (.46, H - .5), (.3, H - .3), (0, H - .3)], seg=10, color="blue_dark", shade=.3)
    n = (4, 5, 6)[l - 1]
    for i in range(n):  # copper rings, fat at the bottom
        t = i / (n - 1); b.torus(.98 - .4 * t, .16 - .05 * t, T((i % 2) * .04 - .02, 0, 1.0 + t * (H - 1.75), rx=(2, -3, 2, -2, 3, 0)[i]), seg=12, sides=5, color="orange" if i % 2 else "amber_dark", shade=.3)
    b.lathe([(.28, H - .35), (.62, H - .18), (.6, H - .08), (0, H - .02)], seg=10, color="metal_light", smooth=False)
    for a in (45, 135, 225, 315):
        with b.at(T(rz=a)): b.beam((1.28, 0, .2), (.66, 0, 1.15), .2, "metal_dark", b=.04); b.bx(.42, .42, .3, 1.2, 0, .2, "brass", b=.06)
    side = {1: (), 2: (0, 180), 3: (0, 90, 180, 270)}[l]
    for a in side:
        with b.at(T(rz=a)):
            h = 1.75 if l == 2 else 2.35
            b.zc(.13, h - .4, 1.2, 0, .3, "blue_dark", seg=6)
            for i in range(2): b.torus(.25 - i * .04, .09, T(1.2, 0, .85 + i * .4), seg=8, sides=4, color="orange")
            b.ball(.23, T(1.2, 0, h), seg=8, rings=5, color="cyan", mat="M_glow")
    if l == 3:
        for a in range(4): b.beam((.4 * math.cos(a * PI / 2 + PI / 4), .4 * math.sin(a * PI / 2 + PI / 4), H - .15), (.98 * math.cos(a * PI / 2 + PI / 4), .98 * math.sin(a * PI / 2 + PI / 4), H + .42), .1, "metal_dark")
    o = b.finish(); r = (.42, .5, .58)[l - 1]
    g = K("Glow"); g.ball(r, seg=12, rings=8, color="cyan", mat="M_glow"); g.finish(o, (0, 0, H + r * .8))
    if l >= 2:
        s = K("Spin")
        s.torus(r * 1.75, .09, T(rx=14), seg=16, sides=5, color="gold")
        for a in range(0, 360, 90 if l == 3 else 180): 
            with s.at(T(rx=14) @ T(rz=a)): s.lathe([(.12, 0), (0, .36)], T(r * 1.75, 0, 0, ry=90), seg=5, color="yellow", smooth=False); s.ball(.14, T(r * 1.75, 0, 0), seg=6, rings=4, color="yellow")
        s.finish(o, (0, 0, H + r * .8))
    empty("Top", o, (0, 0, H + r * .8))

def shell(m, x, y, z, s=1.0, rx=0, ry=0, rz=0, c="leaf_dark"):
    with m.at(T(x, y, z, rx, ry, rz, s)):
        m.lathe([(0, 0), (.17, 0), (.17, .1), (.2, .12), (.2, .5), (.21, .52), (.14, .78), (0, .92)], seg=7, color=c, smooth=False, shade=.25)
        m.zc(.215, .1, 0, 0, .42, "yellow", seg=7); m.lathe([(.175, .7), (.11, .84), (0, .95)], seg=7, color="red")

def mortar(l):
    b = K("Base"); b.slab(1.98, .12, "dirt", seg=10, r2=1.94, rim=.03)
    b.zc(1.25, .1, 0, 0, .08, "wood_dark", seg=10)
    c = ("rope", "cloth", "#c9b27c"); b.bags(1.66, 14, .1, 0, c=c, L=.8, r=.23); b.bags(1.62, 14, .4, 13, c=c, L=.78, r=.21, skip=(3,) if l == 1 else ())
    if l >= 2: b.bags(1.6, 14, .68, 0, c=c, L=.78, r=.2, skip=(2, 3, 4, 5) )
    if l == 3:
        for a in (18, 90, 162, 234, 306):
            with b.at(T(rz=a)): b.bx(1.1, .14, 1.15, 0, 1.97, -.2, "leaf_dark", rx=10, b=.06, shade=.4); b.bx(1.0, .06, .16, 0, 2.0, .6, "yellow", rx=10, b=0)
    for i in range((2, 3, 4)[l - 1]): shell(b, (-.95, -1.15, -.6, -1.2)[i], (-.75, -.35, -1.05, .1)[i], .16, 1.0, rz=i * 40, rx=(0, 5, -5, 4)[i])
    y = K("Yaw"); y.zc(.95, .14, 0, 0, 0, "metal_dark", seg=12, b=.04); W = (.55, .85, 1.05)[l - 1]
    for sx in (-1, 1): y.poly([(-.6, 0), (.6, 0), (.3, .62), (-.12, .72)], .16, T(sx * W + .08, 0, .1, rz=90), color="leaf", shade=.35); y.xc(.17, .26, sx * W, .1, .52, "yellow", seg=8)
    p = K("Pitch"); mz = []
    for x, k in {1: ((0, 1.12),), 2: ((-.4, .95), (.4, .95)), 3: ((0, 1.25), (-.68, .85), (.68, .85))}[l]:
        r = .42 * k; L = 1.5 * k
        p.yl([(0, -.62 * k), (r * .6, -.56 * k), (r * 1.08, -.25 * k), (r, .1), (r * .92, L - .3), (r * 1.22, L - .2), (r * 1.25, L), (r * .8, L), (r * .72, L - .3), (0, L - .32)], x, 0, 0, "leaf_dark", seg=12, smooth=False, shade=.3)
        p.yc(r * 1.1, .16, x, .25, 0, "yellow", seg=12); p.band(r * 1.34, .3, x, L - .29, 0, "red", ri=r); p.yc(r * .72, .02, x, L - .33, 0, "black", seg=10)
        mz.append((x, L + .02, 0))
    p.xc(.14, W * 2, 0, 0, 0, "metal_dark", seg=8)
    rig(b, y, (0, 0, .18), p, (0, .1, .55 if l < 3 else .62), 60, mz)

def artillery(l):
    b = K("Base"); b.slab(2.48, .4, "stone", seg=12); b.staves([(2.1, .35), (2.1, .55), (1.95, .65), (0, .65)], T(), ("yellow", "black"), seg=20)
    for i, a in enumerate((215, 240, 300, 325)[:2 + (l > 1) * 2]): shell(b, 2.12 * math.cos(math.radians(a)), 2.12 * math.sin(math.radians(a)), .38, 1.25, rz=a, rx=4, c="brass")
    if l >= 2:
        for a in ((60, 120) if l == 2 else (30, 90, 150, 210, -30)):
            with b.at(T(rz=a - 90)): b.bx(1.2, .3, 1.25, 0, 2.32, -.3, "leaf_dark" if a % 90 else "metal_dark", rx=10, b=.08, shade=.4); b.bx(.7, .1, .14, 0, 2.38, .55, "black", rx=10, b=0)
    y = K("Yaw"); W = .72 if l < 3 else 1.0
    y.zc(1.7, .2, 0, 0, 0, "metal_dark", seg=16, b=.06)
    for sx in (-1, 1):
        y.poly([(-1.5, 0), (1.2, 0), (1.05, .5), (.42, 1.75), (-.12, 1.75), (-1.45, .7)], .26, T(sx * W + .13, 0, .15, rz=90), color="leaf", shade=.4)
        with y.at(T(sx * (W + .42), .05, 1.0)):  # cart wheels: the village started from a hay wagon
            y.torus(.88, .15, T(ry=90), seg=14, sides=5, color="metal_dark"); y.xc(.26, .46, 0, 0, 0, "yellow", seg=8)
            for i in range(4): y.bx(.13, .17, 1.7, 0, .85 * math.sin(math.radians(i * 45)), -.85 * math.cos(math.radians(i * 45)), "wood_light", rx=i * 45, b=0)
    y.bx(W * 2, .9, .7, 0, -1.05, .2, "leaf_dark", b=.1, shade=.3)
    y.bean(0, -.95, .85, h=1.05, r=.36, helmet="blue") if l < 3 else None
    p = K("Pitch"); L = (4.8, 5.9, 6.4)[l - 1]; mz = []
    for x in ((0,) if l < 3 else (-.46, .46)):
        k = 1.0 if l < 3 else .86
        p.yl([(0, -1.25), (.28 * k, -1.22), (.34 * k, -1.02), (.62 * k, -.9), (.64 * k, .3), (.5 * k, .5), (.46 * k, 1.6), (.4 * k, 1.7), (.34 * k, L - .7)], x, 0, 0, "leaf_dark", seg=12, smooth=False, shade=.3)
        p.yl([(.36 * k, L - .75), (.52 * k, L - .6), (.52 * k, L - .35), (.42 * k, L - .3), (.42 * k, L - .22), (.54 * k, L - .16), (.54 * k, L), (.3 * k, L), (.26 * k, L - .4), (0, L - .4)], x, 0, 0, "red", seg=12, smooth=False, shade=.25)
        p.yc(.27 * k, .02, x, L - .4, 0, "black", seg=8)
        for yy, r in ((-.55, .68), (.05, .68), (1.3, .54), (2.4, .46)): p.yc(r * k, .2, x, yy, 0, "brass", seg=12)
        p.yc(.4 * k, .3, x, L * .68, 0, "white", seg=12)
        if l >= 2: p.yc(.13, 1.7, x, .2, .62 * k, "metal_light", seg=6, mat="M_metal"); p.yc(.19, .5, x, .0, .62 * k, "metal_dark", seg=6)
        mz.append((x, L + .05, 0))
    p.xc(.24, W * 2 + .5, 0, -.1, 0, "metal_dark", seg=8)
    if l >= 2:
        w = 1.25 if l == 2 else 1.7
        p.poly([(-w, -.45), (-.3, -.75), (.3, -.75), (w, -.45), (w * .9, .75), (.4, 1.15), (-.4, 1.15), (-w * .9, .75)], .14, T(0, .85, 0), color="leaf", shade=.3); p.hazard(w * 1.3, .2, 0, .98, .62, n=7, d=.05)
    if l == 3: p.bx(1.9, 1.5, .3, 0, -.15, .62, "leaf", b=.1); p.bx(.7, .8, .3, 0, -.2, .88, "yellow", b=.08); p.eyes(1.12, .98, .3, .2, c="red", lid="leaf_dark")
    rig(b, y, (0, 0, .65), p, (0, .1, 1.75), 26, mz)

def prism(m, r, h, c="heart"):
    m.lathe([(0, -h), (r, 0), (0, h * .8)], seg=5, color=c, smooth=False, mat="M_glow")

def laser(l):
    H = (6.3, 6.9, 7.5)[l - 1]; b = K("Base"); b.slab(1.48, .3, "stone", seg=8); b.zc(1.22, .35, 0, 0, .25, "gold", r2=1.12, seg=8, shade=.3)
    r = 1.08; z = .55; seg = 5
    for i in range(seg):  # twisting obelisk
        h = (H - z) / (seg - i); r2 = r * .84
        b.lathe([(r, 0), (r2, h - .1), (r2 * 1.13, h - .1), (r2 * 1.13, h), (0, h)], T(0, 0, z, rz=i * 12, rx=(0, 1, -1, 1, 0)[i]), seg=6, color="white" if i % 2 == 0 else "plaster", smooth=False, shade=.35)
        b.zc(r2 * 1.24, .17, 0, 0, z + h - .12, "gold" if i % 2 else "crimson", seg=6, rz=i * 12)
        z += h; r = r2 * .97
    n = 3 if l < 3 else 4
    R = (1.0, 1.12, 1.3)[l - 1]
    for i in range(n):
        with b.at(T(rz=360 * i / n + 30)):
            b.horn((.1, 0, H - .3), (R * 1.75, 0, H + .1), (R * .72, 0, H + 1.7), .21, "gold", r_end=.05)
            b.beam((1.3, 0, -.3), (.55, 0, 2.5 + l * .5), .24, "crimson", d=.75, b=.05, w1=.16, shade=.4)
    if l >= 2:
        for i in range(n):
            with b.at(T(rz=360 * i / n + 30 + 180 / n)): b.zc(.24, 1.1 + .5 * l, 1.15, 0, .2, "white", r2=.14, seg=6, shade=.3); b.zc(.24, .12, 1.15, 0, 1.25 + .5 * l, "gold", seg=6); b.lathe([(0, -.2), (.2, .1), (0, .42)], T(1.15, 0, 1.68 + .5 * l), seg=5, color="heart", smooth=False, mat="M_glow")
    pz = H + 1.25; o = b.finish(); s = K("Spin"); prism(s, .56 + .1 * l, .85 + .13 * l); s.finish(o, (0, 0, pz)); empty("Top", o, (0, 0, pz))
    if l >= 2:
        s = K("Spin2"); s.torus(R * 1.45, .09, T(rx=12), seg=18, sides=5, color="gold")
        for i in range(3 if l == 2 else 6):
            with s.at(T(rx=12) @ T(rz=i * (120 if l == 2 else 60))): s.lathe([(0, -.26), (.15, 0), (0, .26)], T(R * 1.45, 0, 0), seg=4, color="red", smooth=False, mat="M_glow")
        s.finish(o, (0, 0, pz))

ALL = dict(watchtower=(watchtower, 3), gatling=(gatling, 3), flamer=(flamer, 3), frost=(frost, 3), railsniper=(railsniper, 3), tesla=(tesla, 3), mortar=(mortar, 3), artillery=(artillery, 3), laser=(laser, 3))
