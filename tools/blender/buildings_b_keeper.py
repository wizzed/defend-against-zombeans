"""Category 7: the Siren Keeper, a night watchman with ear defenders and one hand on the dial."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_b_kit import *

def siren_keeper(l):
    b = K("Base"); b.sq(2.95, 2.95, .22, "stone_dark")
    for i in range(5): b.bx(.5, 2.5, .07, -1.04 + .52 * i, 0, .2, ("wood", "wood_dark")[i % 2], b=.02)
    # sentry box: open at the front, so the keeper is the first thing you see
    b.box(2.2, .22, 2.35, T(0, -1.0, .22), bevel=.05, color="blue_dark", shade=.35)
    for x in (-1, 1):
        b.box(.22, 1.5, 1.05, T(x * 1.0, -.3, .22), bevel=.05, color="blue", shade=.35); b.bx(.26, .26, 2.4, x * 1.0, .5, .22, "wood_light", b=.04)
        b.bx(.3, .3, .16, x * 1.0, .5, 2.42, "yellow", b=.04)
    # the desk, with a sloping top and warning stripes
    b.box(2.2, .62, .82, T(0, .72, .22), bevel=.07, color="steel_dark", shade=.35); b.hazard(2.0, .2, 0, 1.03, .3, n=8, d=.05)
    with b.at(T(0, .74, 1.02, rx=-16)):
        b.bx(2.3, .74, .12, 0, 0, 0, "yellow", b=.03); b.bx(2.05, .55, .06, 0, 0, .09, "gun", b=.02)
        for i, c in enumerate(("lime", "yellow", "red")): b.zc(.1, .09, -.82 + .27 * i, .02, .13, c, seg=8, b=.02)
        b.bx(.5, .16, .05, .74, 0, .13, "ink", b=0)
    b.beam((.74, .74, 1.1), (.6, .5, 1.78), .11, "metal_light"); b.ball(.19, T(.59, .48, 1.84), seg=10, rings=7, color="red")
    # the keeper: ear defenders on, eyes on the wall
    b.bean(-.1, -.2, .24, h=1.75, r=.56, c="bean", helmet=None, seg=12, mood=1)
    b.tube([(-.1 + .56 * math.cos(a), -.2, 1.5 + .62 * math.sin(a)) for a in [PI * i / 8 for i in range(9)]], .07, sides=6, color="metal_dark")
    for x in (-1, 1): b.xc(.25, .2, -.1 + x * .58, -.2, 1.48, "red", seg=10, b=.04); b.xc(.14, .26, -.1 + x * .6, -.2, 1.48, "white", seg=8)
    b.tube([(.36, -.1, 1.02), (.62, .12, 1.2), (.6, .42, 1.74)], .13, sides=7, r_end=.12, color="bean"); b.ball(.16, T(.6, .42, 1.74), seg=8, rings=6, color="bean")
    # roof like a fairground tent, with the big dial hung on its front
    b.staves([(1.72, 2.5), (1.62, 2.66), (.42, 3.5), (0, 3.55)], T(rz=22.5), ("red", "white"), seg=16, per=2); b.zc(1.64, .1, 0, 0, 2.44, "wood_dark", seg=16)
    C = (0, 1.44, 3.24); b.yc(.72, .2, C[0], C[1] - .16, C[2], "brass", seg=20, b=.04); b.yc(.6, .06, C[0], C[1] + .03, C[2], "white", seg=20); b.bx(.3, 1.0, .3, 0, .85, 3.0, "wood_dark", b=.03)
    for i in range(9):
        a = math.radians(210 - 30 * i); c = ("lime", "lime", "lime", "yellow", "yellow", "orange", "orange", "red", "red")[i]
        with b.at(T(C[0] - .46 * math.cos(a), C[1] + .1, C[2] + .46 * math.sin(a), ry=90 - math.degrees(a))): b.bx(.13, .05, .17, 0, 0, -.08, c, b=0)
    with b.at(T(C[0], C[1] + .13, C[2], ry=28)): b.poly([(-.05, -.1), (.05, -.1), (.02, .42), (-.02, .42)], .04, color="ink")
    b.yc(.09, .12, C[0], C[1] + .08, C[2], "red", seg=8)
    b.zc(.16, .75, 0, 0, 3.45, "metal_dark", seg=8); b.zc(.24, .12, 0, 0, 3.6, "brass", seg=8)
    o = b.finish()
    # two listening horns turn slowly, like a radar for trouble
    s = K("Spin"); s.zc(.24, .26, 0, 0, -.13, "metal_dark", seg=10, b=.04)
    for k in (0, 1):
        with s.at(T(rz=180 * k) @ T(0, .1, .02, rx=-74)):
            s.lathe([(.1, 0), (.12, .35), (.2, .62), (.36, .84), (.6, 1.0), (.55, 1.02), (.3, .86), (.14, .6), (0, .5)], seg=12, color=("orange", "yellow")[k], shade=.15)
            s.torus(.58, .05, T(0, 0, 1.0), seg=12, sides=5, color="white")
    s.finish(o, (0, 0, 4.2))
    b2 = K("Glow"); b2.lathe([(.22, 0), (.25, .12), (.23, .3), (.12, .44), (0, .48)], seg=10, color="lime", mat="M_glow"); b2.finish(o, (0, 0, 4.42)); empty("Top", o, (0, 0, 4.9))

ALL = dict(siren_keeper=(siren_keeper, 1))
