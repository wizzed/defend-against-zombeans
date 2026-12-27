"""The Lookout Platform: a deck on four legs with a ladder on every side. Decks side by side join into one.
  blender -b --factory-startup -P tools/blender/buildings_a_platform.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from buildings_a_kit import *
H = 5.0   # the deck: must match "h" in data/buildings.json
def platform(lv):
    reset(); seed(200 + lv); m = K("platform"); trim, mat = (("wood_dark", "M_vcol"), ("steel_dark", "M_metal"), ("gold", "M_metal"))[lv - 1]
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box(.62, .62, .72, T(sx * 1.69, sy * 1.69, -.6), color="stone_dark", bevel=.05, shade=.3); m.box(.32, .32, H - .2, T(sx * 1.78, sy * 1.78, 0), color="wood", shade=.35)
            for z in ((.6, 2.4, H - .8) if lv > 1 else (H - .8,)): m.box(.38, .38, .16, T(sx * 1.78, sy * 1.78, z), color=trim, mat=mat)
            for ax in (0, 1):   # short braces up in the corners, out of everybody's way
                q = (lambda a, z: (sx * a, sy * 1.78, z)) if ax else (lambda a, z: (sx * 1.78, sy * a, z)); m.beam(q(1.72, H - 1.5), q(.75, H - .42), .16, .14, color="wood_dark")
    for r in (0, 90, 180, 270):
        F = T(rz=r) @ T(0, 1.9, 0); m.box(3.98, .2, .3, F @ T(0, 0, H - .48), color=trim, mat=mat)
        # the ladder, bright, so it is seen from afar
        for sx in (-1, 1): m.box(.1, .12, H + .02, F @ T(sx * .38, .04, -.1), color="yellow", shade=.2)
        for i in range(10): m.box(.74, .07, .08, F @ T(0, .04, .3 + i * .48), color="#fff1c9")
    for i in range(8): m.box(4.0 / 8 - .03, 4.0, .18, T(-1.75 + i * .5, 0, H - .18), color=mix("wood", "wood_light", u(.3, 1)))
    print("TRIS", lv, m.tris()); m.finish(); empty("Top", loc=(0, 0, H)); export("buildings/platform_l%d" % lv)
for l in (1, 2, 3): platform(l)
