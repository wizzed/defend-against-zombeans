"""Category 8: super-structures. They should look like the village went slightly mad."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_b_kit import *
from buildings_b_camps import cog

def mega_grinder(l):
    """8 m wide (X), 6 m deep. The 4 m wide mouth stays open along Y, 2.4 m of headroom under the spikes."""
    b = K("Base"); H = (4.5, 4.7, 4.9)[l - 1]
    b.box(8.0, 6.0, .62, T(0, 0, -.6), bevel=.05, color="stone_dark", shade=.4)
    for i in range(7): b.bx(3.7, .5, .06, 0, -2.58 + i * .86, .0, "yellow" if i % 2 == 0 else "metal_dark", b=0)   # conveyor
    for s in (-1, 1):
        b.box(1.9, 5.5, H, T(s * 3.0, 0, 0), bevel=.22, taper=.94, color="steel_dark", shade=.45)
        b.bx(1.98, 5.6, .4, s * 3.0, 0, .05, "metal_dark", b=.1); b.bx(1.96, 5.56, .3, s * 3.0, 0, H * .52, "red", b=.08)
        with b.at(T(s * 3.96, 0, 0, rz=-s * 90)):  # drive gears on the outside
            for y, z, r, c in ((-1.0, 2.0, 1.05, "gold"), (1.05, 2.75, .8, "orange")): cog(b, r, .26, 9, T(y, -.1, z, rx=-90, ry=0), c)
        for q in (-1, 1): b.bx(.36, .3, 2.5, s * 2.2, q * 2.68, .1, "yellow", b=.06, shade=.35)
        for q in (-1, 1):
            for i in range(3): b.bx(.38, .32, .28, s * 2.2, q * 2.68, .55 + i * .7, "black", b=0)
    top = H - .15; b.box(7.7, 4.9, 1.05, T(0, 0, top), bevel=.2, taper=.92, color="red", shade=.35); b.bx(4.4, 5.3, .3, 0, 0, top - .12, "metal_dark", b=.07)
    for q in (1, -1):  # a face on both ends, the rollers are its teeth
        with b.at(T(rz=0 if q > 0 else 180)):
            b.eyes(1.0, 2.42, top + .48, .42 + .04 * l, c="yellow", lid="crimson_dark", tilt=20); b.bx(.7, .3, .3, 0, 2.42, top + .1, "crimson_dark", b=.08)
            for x in (-1.7, -.6, .6, 1.7): b.lathe([(.24, 0), (.16, -.24), (0, -.5)], T(x, 2.55, top - .02), seg=6, color="cloth", smooth=False)
    stacks = {1: ((-3.0, -1.2, 1.2), (3.0, -1.2, .9)), 2: ((-3.0, -1.2, 1.5), (3.0, -1.2, 1.5), (-3.0, .3, 1.0), (3.0, .3, 1.0)), 3: ((-3.1, -1.4, 1.7), (3.1, -1.4, 1.7), (-3.1, 0, 1.3), (3.1, 0, 1.3))}[l]
    for x, y, h in stacks: b.lathe([(.34, 0), (.3, h), (.42, h + .06), (.42, h + .28), (.28, h + .28), (.26, h + .05), (0, h + .05)], T(x, y, top + .85, ry=x * 1.5), seg=8, color="metal_dark", smooth=False, shade=.3); b.zc(.36, .16, x, y, top + 1.1, "orange", seg=8)
    if l >= 2:
        for x in (-1, 1):
            b.bx(.24, 1.4, 1.1, x * 3.98, 2.0, .5, "metal", ry=-x * 3, b=.08, shade=.3)
            for q in (-1, 1): b.bx(1.5, .3, 1.5, x * 3.1, q * 2.75, .3, "steel", rx=-q * -3, b=.1, shade=.35); b.lathe([(.26, 0), (0, .75)], T(x * 3.1, q * 2.86, 1.05, rx=-q * 90), seg=6, color="metal_light", smooth=False)
    if l == 3:
        for x in (-1, 1):
            b.horn((x * 2.5, 1.5, top + .7), (x * 4.6, 1.7, top + .8), (x * 3.3, 2.2, top + 2.8), .5, sides=8, r_end=.05, shade=.2)
            for q in (-1, 1): b.bx(.8, .14, .5, x * 3.05, q * 2.68, H - 1.35, "orange", b=.04, mat="M_glow")
        b.bx(1.3, 3.6, .4, 0, 0, top + .95, "gold", b=.12)
        for y in (-1.2, 0, 1.2): b.lathe([(.4, 0), (.24, .5), (0, 1.0)], T(0, y, top + 1.25), seg=6, color="gold", smooth=False)
    o = b.finish(); r = .8; sp = (.42, .5, .55)[l - 1]
    for i, y in enumerate((1.55, -1.55)):
        m = K(nm("Roll", i)); m.xc(r, 4.1, 0, 0, 0, "metal", seg=12, shade=0)
        for x in (-1.98, 0, 1.98): m.xc(r * 1.12, .2, x, 0, 0, "gold" if l == 3 else "metal_dark", seg=12)
        for a in range(8):
            for k in range(4):
                x = -1.55 + k * .92 + (a % 2) * .32
                with m.at(T(rx=45 * a)): m.lathe([(.23, 0), (0, sp + .08)], T(x, 0, r - .08), seg=4, color="red" if (a + k) % 3 == 0 else "metal_light", smooth=False)
        m.finish(o, (0, y, 2.42 + r + sp))
    empty("Top", o, (0, 0, top + 1.6))

def aegis(l):
    b = K("Base"); b.sq(3.98, 3.98, .3, "stone", b=.12); b.zc(1.72, .4, 0, 0, .25, "blue_dark", r2=1.5, seg=8, rz=22.5, shade=.3); b.zc(1.52, .12, 0, 0, .62, "gold", seg=8, rz=22.5)
    Z = (2.75, 3.0, 3.2)[l - 1]
    b.lathe([(1.1, .7), (.62, 1.15), (.5, Z - 1.35), (.95, Z - .95), (1.02, Z - .8), (.8, Z - .72), (0, Z - .8)], seg=10, color="white", smooth=False, shade=.35); b.zc(.58, .16, 0, 0, 1.2, "gold", seg=10)
    h = (1.5, 2.2, 2.7)[l - 1]
    for a in (45, 135, 225, 315):  # guardian pylons leaning toward the core
        with b.at(T(rz=a)):
            b.box(.62, .72, h, T(2.05, 0, 0, ry=-7), bevel=.1, taper=.62, color="white", shade=.4); b.box(.7, .8, .3, T(2.05, 0, .12, ry=-7), bevel=.07, color="blue")
            b.shard(1.99 - h * .12, 0, h - .06, .2, .62, "cyan", mat="M_glow")
            if l >= 2: b.bx(.14, .4, h * .5, 2.32 - h * .05, 0, h * .3, "blue", ry=-7, b=.04)
    for a in (0, 90, 180, 270):
        with b.at(T(rz=a)):
            if l < 3: b.poly(sc(SH, .42), .14, T(0, 1.5, .82, rx=14), color="gold"); b.poly(sc(SH, .32), .1, T(0, 1.58, .82, rx=14), color="blue")
            if l == 3: b.horn((1.45, 0, .6), (2.75, 0, 1.9), (1.75, 0, Z + 1.1), .26, "gold", n=6, r_end=.05)
    b.lathe([(.86, 0), (.84, .3), (.66, .66), (.36, .88), (0, .96)], T(0, 0, Z - .75), seg=14, color="cyan", mat="M_glass")
    o = b.finish(); g = K("Glow"); g.lathe([(0, -.42), (.4, 0), (0, .42)], seg=6, color="cyan", smooth=False, mat="M_glow"); g.finish(o, (0, 0, Z - .25)); empty("Top", o, (0, 0, Z + .9))
    for i in range(l):
        s = K(nm("Spin", i)); R = (1.28, 1.58, 1.02)[i]; tilt = (24, -38, 72)[i]; t = T(rx=tilt)
        s.torus(R, .1, t, seg=20, sides=5, color=("gold", "white", "blue")[i])
        for k in range(3 - i % 2):
            with s.at(t @ T(rz=360 * k / (3 - i % 2))): s.bx(.3, .42, .3, R, 0, -.15, ("blue", "gold", "white")[i], b=.06); s.bx(.1, .24, .32, R + .12, 0, -.16, "cyan", b=0, mat="M_glow")
        s.finish(o, (0, 0, Z + .05))
SH = [(0, -1), (.62, -.55), (.86, .1), (.86, .85), (0, 1), (-.86, .85), (-.86, .1), (-.62, -.55)]

def dish(m, R, mt, c="white", back="purple", seg=16):
    with m.at(mt):
        m.lathe([(0, -.12), (R * .4, .0), (R * .75, R * .2), (R, R * .46), (R * 1.03, R * .5)], seg=seg, color=back, smooth=False, shade=.2); m.staves([(R * 1.03, R * .5), (R * .96, R * .52), (R * .72, R * .28), (R * .38, .12), (0, .06)], T(), (c, "#cfc3dd"), seg=seg, per=2)

def orbital_beacon(l):
    b = K("Base"); b.slab(2.98, .4, "stone_dark", seg=8); b.zc(2.5, .45, 0, 0, .35, "purple_dark", r2=2.3, seg=8, rz=22.5, shade=.3); b.staves([(2.32, .75), (2.32, .95), (2.1, 1.05), (0, 1.05)], T(), ("yellow", "black"), seg=16)
    H = (7.4, 7.6, 7.8)[l - 1]; z = 1.0; r = 1.35
    for i in range(4):
        h = (H - 1.0) / 4; b.lathe([(r, 0), (r * .8, h - .2), (r * .95, h - .16), (r * .95, h), (0, h)], T(rz=i * 15, z=z, rx=(0, .7, -.7, 0)[i]), seg=8, color=("white", "purple", "white", "purple")[i], smooth=False, shade=.35); z += h; r *= .82
    n = 3 if l == 1 else 4
    for i in range(n):
        with b.at(T(rz=360 * i / n + 30 + 15 * (l > 1))):
            b.beam((2.4, 0, .1), (.75, 0, 4.4 + l * .4), .4, "metal_dark", d=.4 + .15 * l, b=.06, w1=.24, shade=.4); b.bx(.9, .9, .6, 2.45, 0, .2, "gold", b=.12, shade=.3); b.zc(.16, .22, 2.45, 0, .8, "red", seg=6, mat="M_glow")
    door = [(-.42, 0), (.42, 0), (.42, .9), (0, 1.25), (-.42, .9)]; b.poly(sc(door, 1.25), .3, T(0, 1.15, 1.0), color="gold"); b.poly(door, .1, T(0, 1.4, 1.0), color="black")
    if l >= 2:
        for z, R in ((3.3, 1.42), (5.2, 1.15)): b.torus(R, .14, T(0, 0, z), seg=16, sides=5, color="cyan", mat="M_glow")
        for a in (-1, 1): b.beam((0, 0, 4.4), (a * 1.7, 0, 5.2), .24, "metal", b=.03); dish(b, .7, T(a * 1.75, .1, 5.3, rx=-50), "white", "gold", 10); b.ball(.15, T(a * 1.75, .55, 5.7), seg=6, rings=4, color="orange", mat="M_glow")
    if l == 3:
        for a in range(4):
            with b.at(T(rz=90 * a)): b.zc(.34, 3.4, 2.35, 0, .3, "white", r2=.2, seg=6, shade=.4); b.zc(.36, .22, 2.35, 0, 2.3, "purple", seg=6); b.shard(2.35, 0, 3.65, .26, .95, "cyan", mat="M_glow")
    o = b.finish(); y = K("Yaw"); y.zc(.95, .32, 0, 0, 0, "metal_dark", seg=10, b=.06)
    for x in (-1, 1): y.poly([(-.55, 0), (.55, 0), (.3, 1.5), (-.3, 1.5)], .24, T(x * .68 + .12, 0, .25, rz=90), color="gold", shade=.3); y.xc(.28, .3, x * .72, 0, 1.45, "purple", seg=8)
    y.bx(1.1, .9, .7, 0, -.55, .35, "purple", b=.12, shade=.3)
    R = (2.2, 2.55, 2.85)[l - 1]; tilt = -42; m = T(0, .05, 1.4, rx=tilt) @ T(0, 0, .55); f = R * .95
    dish(y, R, m)
    with y.at(m):
        y.lathe([(R * .58, R * .165), (R * .6, R * .2), (R * .7, R * .285), (R * .7, R * .25)], seg=16, color="red", smooth=False); y.zc(.5, .7, 0, 0, -.7, "metal_dark", seg=8)
        for a in (90, 210, 330): y.beam((R * .78 * math.cos(math.radians(a)), R * .78 * math.sin(math.radians(a)), R * .33), (0, 0, f), .12, "metal_dark")
        if l == 3:
            for a in (0, 60, 120, 240, 300):
                with y.at(T(rz=a)): y.poly([(-.38, 0), (.38, 0), (0, .8)], .14, T(0, R * 1.0, R * .46, rx=-62), color="gold")
    yo = y.finish(o, (0, 0, H)); p = m @ Vector((0, 0, f)); g = K("Glow"); g.ball(.32 + .07 * l, seg=10, rings=7, color="cyan", mat="M_glow"); g.finish(yo, p); empty("Top", yo, p)
    if l >= 2:
        s = K("Spin"); s.torus(1.75 + .15 * l, .11, T(rx=8), seg=20, sides=5, color="gold")
        for a in range(l + 1):
            with s.at(T(rx=8) @ T(rz=360 * a / (l + 1))): s.bx(.5, .36, .3, 1.75 + .15 * l, 0, -.15, "white", b=.06); s.bx(.18, 1.1, .06, 1.75 + .15 * l, 0, 0, "blue", b=0)  # little satellites
        s.finish(o, (0, 0, H - .75))

ALL = dict(mega_grinder=(mega_grinder, 3), aegis=(aegis, 3), orbital_beacon=(orbital_beacon, 3))
