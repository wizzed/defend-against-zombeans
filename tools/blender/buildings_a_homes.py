"""The villagers' houses. They do nothing but stand there, and on their sides hang the pictures of tools/photos.
  blender -b --factory-startup -P tools/blender/buildings_a_homes.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from buildings_a_kit import *
PLUM = "#8a5aa8"; PLUM_D = "#5b3876"; SAGE = "#6f9a4e"; SAGE_D = "#48692f"
#        roof, dark, shutters and door, walls, the two pictures, how crooked they hang
HOMES = [("roof", "roof_dark", TEAL, "plaster", (0, 1), 0), (SLATE, SLATE_D, "orange", "#f3e2bf", (2, 3), 0), (SAGE, SAGE_D, "red", "plaster", (4, 5), 0), (PLUM, PLUM_D, "steel_dark", "#d9cdbb", (6, 7), 5), ("#4a4650", "#2b2831", "#7a2f2a", "#a89c94", (8, 9), -3)]
def photo(m, M, cell, w=2.3):
    """A framed picture on a wall: local +Y out of the wall, M is the middle of its lower edge."""
    h = w * .75; t = .13
    m.box(w + .3, .1, h + .3, M @ T(0, .05, -.15), color="wood_dark"); m.box(w + .12, .06, h + .12, M @ T(0, .1, -.06), color="#fff6e6")
    for sx in (-1, 1): m.box(t, .2, h + .42, M @ T(sx * (w / 2 + .15), .09, -.21), color="gold", shade=.25)
    for z in (-.21, h + .08): m.box(w + .42, .2, t, M @ T(0, .1, z), color="gold")
    def make():
        V = [m.bm.verts.new((x, .145, z)) for x, z in ((-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h))]; m.bm.faces.new(V[::-1])
    back = M.inverted()
    for f in m._add(make, M, **m._kw({"mat": "M_photo"}, False)):
        for l in f.loops: q = back @ l.vert.co; u_ = .5 - q.x / w; v = q.z / h; e = .004; l[m.uv].uv = ((cell % 5 + e + u_ * (1 - 2 * e)) / 5, 1 - (cell // 5 + 1 - (e + v * (1 - 2 * e))) / 2)
    # a little roof and a lamp, so it is seen at night too
    m.box(w + .7, .42, .08, M @ T(0, .2, h + .3, rx=-16), color="wood_dark"); m.lantern(M @ Vector((0, .34, h + .1)), .7)
def home(i):
    roof, dark, paint, wall, cells, tilt = HOMES[i]; reset(); seed(40 + i); m = K("home"); X, Y, Z0, H = 1.62, 1.7, .3, 2.75
    m.box(X * 2 + .5, Y * 2 + .45, .9, T(0, 0, -.6), color="stone_dark", bevel=.08, shade=.3); f = m.box(X * 2, Y * 2, H, T(0, 0, Z0), color=wall); m.ramp(f, .3, 2.9, .74)
    for sx in (-1, 1):
        for sy in (-1, 1): m.box(.2, .2, H + .05, T(sx * (X + .01), sy * (Y + .01), Z0), color="wood_dark")
    F = T(0, Y, Z0); B = T(0, -Y, Z0, rz=180)
    for M in (F, B): m.box(X * 2, .1, .16, M @ T(0, .04, H - .2), color="wood_dark")
    # the front: door, step, one window, a round one under the roof
    m.box(1.0, .12, 1.72, F @ T(.55, .05, 0), color="wood_dark"); m.pad(.82, 1.6, .14, F @ T(.55, .06, .02), color=paint, shade=.2); m.ball(.055, F @ T(.28, .25, .82), seg=6, rings=4, color="brass", mat="M_metal"); m.box(1.25, .6, .16, F @ T(.55, .35, -.26), color="stone", bevel=.03)
    m.window(F @ T(-.82, .02, .72), .72, .85, shutter=paint, box=True); m.window(B @ T(0, .02, .75), .9, .9, shutter=paint)
    m.cyl(.34, .1, F @ T(0, .04, H + .55, rx=-90), seg=12, color="wood_dark"); m.cyl(.25, .14, F @ T(0, .04, H + .55, rx=-90), seg=12, color=GLOWWIN, mat="M_glow"); m.lantern((1.25, Y + .16, 1.85), .8)
    # the pictures
    for k, sg in enumerate((1, -1)): photo(m, T(sg * X, 0, .82, rz=-90 * sg) @ T(ry=tilt * (1 if k else -.6)), cells[k])
    m.gable(T(0, 0, 0), Y * 2, [(X + .52, 2.86), (X * .62, 3.75), (0, 4.65)], 6, color=roof, dark=dark, over=.32, sag=.08, th=.17, wall=wall)
    m.box(.5, .5, 1.5, T(-.85, -.75, 3.4), color="stone_dark"); m.box(.62, .62, .16, T(-.85, -.75, 4.85), color="stone")
    if i == 0: m.lathe([(0, -.3), (.26, -.3), (.32, .1), (.28, .5), (0, .5)], T(-1.75, Y + .35), seg=10, color="wood", shade=.3)
    if i == 1: [m.box(.5, .4, .3, T(-1.2 + .08 * j, Y + .4, .0 + .3 * j, rz=9 * j), color="wood_light", bevel=.03) for j in range(2)]
    print("TRIS", i, m.tris()); m.finish(); empty("Top", loc=(-.85, -.75, 5.0)); export("buildings/home_%s_l1" % "abcde"[i])
for i in range(5): home(i)
