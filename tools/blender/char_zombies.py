"""The five horde tiers. One object, one material, part ids per docs/CONTRACTS.md."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from char_kit import *

def limbs(m, d, arm, foot, arm_c, foot_c, tilt=12, fx=None, hand_c=None, seg=7, inn=0.0):
    """arm = (thick, deep, half length), foot = (w, l, h). Arms hang from the shader's shoulder pivot."""
    sx0, sz = d["radius"] * .95, d["height"] * .55; fx = d["radius"] * .42 if fx is None else fx
    for part, s in ((1, -1), (2, 1)):
        fs = m.ball(1, T(s * (sx0 - inn + math.sin(math.radians(tilt)) * arm[2] * .5), 0, sz - arm[2] * .86, ry=-s * tilt, s=(arm[0], arm[1], arm[2])), seg=seg, rings=5, part=part)
        lo = sz - arm[2] * 1.8
        m.tint(fs, lambda p: mix(hand_c or arm_c, arm_c, step01(lo + arm[2] * .5, lo + arm[2] * 1.1, p.z)))
    for part, s in ((3, -1), (4, 1)):
        m.ball(1, T(s * fx, foot[1] * .28, foot[2] * .92, rz=-s * 8, s=foot), seg=seg, rings=4, color=foot_c, part=part, shade=.35)

def tally(m):
    """(always drawn, variant gear) triangle counts."""
    g = sum(len(f.verts) - 2 for f in m.bm.faces if m.part_of(f.verts[0]) in (8, 9)); return m.tris() - g, g

def shambler():
    reset(); m = CMesh("shambler"); d = zinfo("shambler"); pr = bean(1.54, .5, .13)
    fs = m.lathe(pr, seg=13); m.tint(fs, lambda p: mix(dim("lime", .72), "lime", step01(.6, 1.1, p.z)))
    m.tint([f for f in fs if f.calc_center_median().z < .68], lambda p: mix(dim("lime_dark", .35), dim("lime_dark", .75), step01(.12, .7, p.z)))
    m.lathe([(.488, .66), (.53, .70), (.53, .75), (.475, .79)], seg=13, color="wood_dark")
    f = Ink(m, pr)
    f.fan(.23, .93, [(-.1, -.11), (.09, -.09), (.11, .09), (-.08, .11)], color="cloth", dome=.02)
    limbs(m, d, (.13, .15, .27), (.17, .25, .11), "lime", dim("lime_dark", .9))
    f.part = 5
    f.blob(-.17, 1.29, .1, .115, "yellow", emit=.9); f.blob(.19, 1.31, .078, .092, "yellow", emit=.9)
    f.blob(-.155, 1.275, .036, .045, lift=.014, seg=6); f.blob(.195, 1.3, .03, .038, lift=.014, seg=6)
    f.blob(.02, 1.06, .145, .092, seg=9)
    for x, z, w in ((-.05, 1.105, .036), (.08, 1.105, .034)): f.fan(x, z, [(-w, -.045), (w, -.04), (w, .03), (-w, .03)], "white", lift=.016, dome=0)
    f.part = 6
    f.ribbon(f.arc(-.17, 1.3, .085, .05, 5), .019); f.ribbon(f.arc(.19, 1.32, .075, .045, 5), .019)
    f.blob(.02, 1.13, .045, .055, seg=8); f.blob(-.29, 1.2, .05, .03, dim("lime_dark", 1.5), seg=6, dome=.004); f.blob(.31, 1.22, .045, .03, dim("lime_dark", 1.5), seg=6, dome=.004)
    n = tally(m); m.finish(); export("zombies/shambler"); return n

def runner():
    reset(); m = CMesh("runner"); d = zinfo("runner"); pr = bean(1.42, .43, .17, belly=.86, head=1.0, rings=(0, .05, .17, .27, .45, .62, .77, .885, .965, 1))
    fs = m.lathe(pr, seg=11); m.tint(fs, lambda p: mix("amber", mix("amber", "yellow", .55), step01(.6, 1.2, p.z)))
    m.tint([f for f in fs if f.calc_center_median().z < .55], lambda p: mix(dim("wood_dark", .45), dim("wood_dark", .9), step01(.15, .6, p.z)))
    # Red headband with streaming tails: the speed read at any distance.
    zb = 1.36; m.lathe([(prof_r(pr, zb - .05) + .008, zb - .05), (prof_r(pr, zb) + .03, zb), (prof_r(pr, zb + .05) + .008, zb + .05)], seg=11, color="red")
    for s, l, a in ((-1, .95, 14), (1, .72, 40)):
        q = [(s * .03, -.27, zb), (s * .1, -.27 - l * .4, zb + .10), (s * .13, -.27 - l * .75, zb + .03), (s * .2, -.27 - l, zb + .14)]
        for (a0, b0), w0, w1 in zip(zip(q, q[1:]), (.05, .12, .13), (.12, .13, .03)):
            def make(a0=a0, b0=b0, w0=w0, w1=w1):
                v = [m.bm.verts.new(c) for c in ((a0[0], a0[1], a0[2] - w0), (b0[0], b0[1], b0[2] - w1), (b0[0], b0[1], b0[2] + w1), (a0[0], a0[1], a0[2] + w0))]; m.bm.faces.new(v)
                v = [m.bm.verts.new(x.co) for x in v]; m.bm.faces.new(v[::-1])
            m._add(make, Matrix(), **m._kw({"color": "red"}, False))
    f = Ink(m, pr)
    limbs(m, d, (.105, .12, .31), (.13, .3, .09), mix("amber", "yellow", .4), dim("amber_dark", .8), tilt=6, hand_c="amber_dark", fx=.19, seg=6, inn=.05)
    f.part = 5  # Wide mismatched eyes, pinprick pupils, far too many teeth.
    f.blob(-.15, 1.17, .115, .125, "white", emit=.35); f.blob(.165, 1.19, .09, .10, "white", emit=.35)
    f.blob(-.13, 1.16, .034, .04, lift=.014, seg=6); f.blob(.15, 1.18, .026, .03, lift=.014, seg=6)
    top = lambda x: .965 + .9 * x * x; bot = lambda x: .80 + 2.9 * x * x
    f.band(-.27, .27, lambda x: max(top(x), bot(x)), bot, 6)
    f.band(-.2, .2, lambda x: top(x) - .012, lambda x: top(x) - .06, 4, "white", lift=.014)
    f.band(-.15, .15, lambda x: bot(x) + .055 - .8 * x * x, lambda x: bot(x) + .012, 3, "white", lift=.014)
    f.part = 6  # Relax Mode: a happy dog after a run.
    f.ribbon([(-.23, 1.13), (-.15, 1.21), (-.07, 1.13)], .02); f.ribbon([(.09, 1.14), (.165, 1.22), (.24, 1.14)], .02)
    f.band(-.11, .11, lambda x: 1.0, lambda x: .9 + 8 * x * x, 4); f.fan(.03, .84, [(-.05, .1), (-.055, -.03), (0, -.07), (.055, -.03), (.05, .1)], "tongue", lift=.014)
    f.part = 0
    for s in (-1, 1):  # leaper goggles, pushed up on the headband (part 8)
        G = Matrix.Translation(f.at(s * .13, 1.43, -.03)) @ T(rx=-72)
        m.lathe([(.125, 0), (.115, .09), (.085, .1)], G, seg=7, color="metal_dark", part=8, smooth=False); m.lathe([(.09, .085), (0, .12)], G, seg=7, color="cyan", part=8, emit=.45)
    m.bend([(.3, 0), (.75, 34), (1.05, 24), (1.3, 8)])
    # Part 8: leaper. Coil springs and red boots under each foot, cocked spring on the back.
    for s in (-1, 1):
        x = s * .19
        m.box(.34, .66, .18, T(x, .12, 0), color="red", part=8, taper=.8)
        m.lathe([(.12, .17), (.21, .25), (.12, .32), (.21, .39), (.12, .46)], T(x, -.05, 0), seg=6, color="metal_light", part=8, smooth=False)
        m.lathe([(0, 0), (.13, .04), (0, .34)], T(s * .27, -.2, .3, rx=60, ry=s * 20), seg=4, color="gold", part=8, smooth=False)
    n = tally(m); m.finish(); export("zombies/runner"); return n

def bloater():
    reset(); m = CMesh("bloater"); d = zinfo("bloater")
    pr = [(0, .16), (.42, .19), (.76, .36), (.95, .66), (.99, .92), (.88, 1.2), (.66, 1.42), (.53, 1.58), (.52, 1.74), (.47, 1.94), (.33, 2.1), (.15, 2.18), (0, 2.2)]
    fs = m.lathe(pr, seg=14)
    m.tint(fs, lambda p: mix(mix(mix("purple_dark", "purple", step01(.2, 1.2, p.z)), mix("purple", "white", .10), step01(1.4, 2.1, p.z)),
        mix("pink", "purple", .35), (1 - step01(.25, .72, math.hypot(p.x, (p.z - .8) * .95))) if p.y > 0 else 0))  # taut pink belly
    f = Ink(m, pr)
    f.ribbon([(-.07, .70), (0, .65), (.07, .70)], .028, dim("purple_dark", .8))
    # Part 7: acid blisters, clustered so they read as three big lumps from afar.
    for x, y, z, r in ((-.72, .5, 1.02, .2), (-.86, .12, .66, .17), (.62, .62, .62, .19), (.8, -.1, 1.02, .22), (.2, -.82, 1.1, .27), (-.42, -.76, .8, .22), (-.3, .0, 2.08, .15)):
        m.ball(r, T(x, y, z, s=(1, 1, .92)), seg=6, rings=4, part=7, emit=.5, color="#86e01a")
    limbs(m, d, (.17, .19, .30), (.2, .26, .13), "purple", "purple_dark", tilt=26, fx=.34, seg=6)
    f.part = 5  # About to be sick.
    for x, w in ((-.2, .14), (.21, .115)):
        f.blob(x, 1.86, w, w * 1.08, "yellow", emit=.6, cut=.33, tilt=18 if x < 0 else -14); f.blob(x + .02, 1.80, .042, .05, lift=.014, seg=6)
        f.ribbon([(x - w * 1.1, 1.90 - (.04 if x < 0 else -.03)), (x + w * 1.1, 1.90 + (.045 if x < 0 else -.035))], .026, "purple_dark", lift=.016)
    f.ribbon([(-.22, 1.57), (-.13, 1.63), (-.04, 1.57), (.05, 1.63), (.14, 1.57), (.22, 1.62)], .03)
    f.fan(.12, 1.52, [(-.04, .06), (-.05, -.06), (0, -.13), (.045, -.05), (.04, .06)], "#86e01a", lift=.012, emit=.5)
    f.part = 6  # Digesting. Burp.
    f.ribbon(f.arc(-.2, 1.85, .11, .06, 5), .024); f.ribbon(f.arc(.21, 1.85, .1, .055, 5), .024); f.blob(.02, 1.65, .075, .06, seg=8)
    f.blob(-.34, 1.7, .08, .05, "pink", seg=7, dome=.004); f.blob(.35, 1.7, .08, .05, "pink", seg=7, dome=.004)
    f.part = 0
    # Part 8: spitter. A dented brass horn jammed in the mouth, brimming with acid.
    M = T(0, .40, 1.55, rx=-74) @ Matrix.Scale(.86, 4)
    m.lathe([(.16, 0), (.14, .22), (.2, .42), (.44, .68), (.5, .7), (.36, .62)], M, seg=8, color="brass", part=8, smooth=False)
    m.lathe([(.36, .6), (.22, .68), (0, .72)], M, seg=7, color="#86e01a", part=8, emit=.45)
    m.lathe([(.18, .05), (.23, .09), (.18, .13)], M, seg=7, color="red", part=8)
    # Part 9: sapper. Powder keg and three dynamite sticks towering over the head, fuse lit.
    B = T(0, -.92, .95, rx=8)
    fs = m.lathe([(0, 0), (.36, 0), (.46, .4), (.46, .7), (.36, 1.1), (0, 1.1)], B, seg=8, color="red", part=9, smooth=False)
    for z, r in ((.2, .435), (.84, .445)): m.lathe([(r - .02, z - .07), (r + .05, z), (r - .02, z + .07)], B, seg=8, color="black", part=9)
    for x, h in ((-.2, .55), (.02, .72), (.22, .5)): m.cyl(.13, h, B @ T(x, 0, 1.08), seg=5, color="orange", part=9)
    m.tube([(.02, -.92 - .2, 2.7), (.1, -1.15, 2.95), (.25, -1.1, 3.02)], .03, sides=4, color="rope", part=9)
    m.ball(.17, T(.3, -1.08, 3.05), seg=5, rings=4, color="yellow", part=9, emit=1.0)
    n = tally(m); m.finish(); export("zombies/bloater"); return n

def heavy():
    reset(); m = CMesh("heavy"); d = zinfo("heavy")
    pr = [(0, .16), (.5, .19), (.76, .36), (.84, .66), (.84, 1.0), (.78, 1.4), (.62, 1.75)]
    # Gunmetal and rust. Blue belongs to the player's side.
    fs = m.lathe(pr, seg=12); m.tint(fs, lambda p: mix("#20242b", "#596068", step01(.4, 1.3, p.z)))
    m.lathe([(.83, .72), (.90, .76), (.90, .9), (.83, .94)], seg=12, color="#a4502a", smooth=False)
    m.box(.36, .12, .3, T(0, .86, .68), color="#d0703a")
    # Bucket: upside-down, dented, a size too big. Rim at the bottom, handle flopped over the back.
    B = T(0, .02, 1.5, rx=4, ry=-4)
    bp = [(.80, 0), (.84, .03), (.84, .12), (.76, .15), (.66, .86), (.60, .92), (.0, .95)]
    m.tint(m.lathe(bp, B, seg=12, color="metal", smooth=False), lambda p: mix("#a4502a", "#a3a39f", step01(1.55, 1.95 + .22 * math.sin(p.x * 9 + p.y * 7), p.z)))
    m.lathe([(.675, .74), (.71, .76), (.70, .83), (.66, .85)], B, seg=12, color="metal_dark", smooth=False)
    q = [B @ Vector((.86 * math.cos(a), -.55 * math.sin(a), .10 + .1 * math.sin(a))) for a in [math.pi * i / 6 for i in range(7)]]
    m.tube(q, .035, sides=4, color="metal_light")
    f = Ink(m, bp, m=B)
    f.band(-.5, .5, lambda x: .59, lambda x: .33, 6, "black"); 
    for z in (.27, .61): f.band(-.54, .54, lambda x: z + .05, lambda x: z, 6, "metal_light", lift=.03)
    for x in (-.26, .26, 0): f.blob(x, .2, .035, .035, "metal_dark", seg=5, dome=.03)
    f.part = 5; f.blob(-.23, .455, .11, .095, "yellow", cut=.3, tilt=-24, lift=.014, emit=1.0, seg=9); f.blob(.23, .455, .11, .095, "yellow", cut=.3, tilt=24, lift=.014, emit=1.0, seg=9)
    f.part = 6; f.ribbon(f.arc(-.22, .5, .1, .07, 5), .024, "yellow", lift=.014, emit=.6); f.ribbon(f.arc(.22, .5, .1, .07, 5), .024, "yellow", lift=.014, emit=.6)
    f.part = 0
    limbs(m, d, (.21, .24, .42), (.27, .38, .17), "#596068", "#3a3d43", tilt=10, hand_c="#3a3d43", seg=6)
    for s in (-1, 1):  # pauldrons
        M = T(s * .93, 0, 1.36, ry=s * 24)
        m.lathe([(.44, 0), (.48, .07), (.38, .26), (0, .41)], M, seg=8, color="#a4502a", smooth=False)
        m.lathe([(.13, .34), (.0, .64)], M, seg=5, color="metal_dark", smooth=False)
    # Pot-lid shield on the left forearm: swings up to face forward when the arm lifts.
    S = T(-1.0, .22, .66, rx=-125)
    m.lathe([(.56, 0), (.62, .03), (.58, .08), (.12, .18), (.12, .27), (0, .30)], S, seg=11, color="#b9b6ae", part=1, smooth=False)
    m.lathe([(0, .0), (.6, .02)], S, seg=11, color="metal_dark", part=1)
    # Part 8: herald banner, twice his height, glowing horn emblem.
    m.tube([(0, -.8, .8), (0, -.95, 4.5)], .055, sides=5, color="wood", part=8)
    m.tube([(-.85, -.94, 4.25), (.85, -.94, 4.25)], .05, sides=5, color="wood", part=8)
    pts = [(-.75, 4.22), (-.7, 2.75), (-.36, 3.0), (0, 2.6), (.36, 3.0), (.7, 2.75), (.75, 4.22)]
    m.poly([(x, z) for x, z in pts], .05, T(0, -.95, 0), color="red", part=8)
    # Emblem: an angry golden bean. One plate through the cloth, features on both sides.
    m.poly([(.40 * math.cos(a), 3.52 + .52 * math.sin(a)) for a in [2 * math.pi * i / 10 for i in range(10)]], .15, T(0, -1.0, 0), color="gold", part=8, emit=.42)
    for y, dr in ((-.835, 1), (-1.015, -1)):
        for sx in (-1, 1): m.poly([(sx * .06, 3.52), (sx * .27, 3.52), (sx * .29, 3.78), (sx * .06, 3.64)][::sx], .015, T(0, y, 0), color="black", part=8)
        m.poly([(-.18, 3.2), (.18, 3.2), (.1, 3.34), (-.1, 3.34)], .015, T(0, y, 0), color="black", part=8)
    m.ball(.17, T(0, -.95, 4.6), seg=6, rings=4, color="gold", part=8, emit=1.0)
    n = tally(m); m.finish(); export("zombies/heavy"); return n

def apex():
    reset(); m = CMesh("apex"); d = zinfo("apex")
    # Top-heavy: huge shoulders, head sunk between them, small waist.
    pr = [(0, .3), (.45, .32), (.78, .5), (.95, .85), (1.12, 1.35), (1.24, 1.85), (1.17, 2.2), (.93, 2.48), (.78, 2.72), (.72, 2.98), (.54, 3.2), (.28, 3.32), (0, 3.35)]
    fs = m.lathe(pr, seg=14); m.tint(fs, lambda p: mix(dim("crimson_dark", .28), mix("crimson_dark", "crimson", .85), step01(.8, 2.6, p.z)))
    f = Ink(m, pr, out=.02)
    for pts in ([(-.2, 1.95), (-.05, 1.7), (-.25, 1.5), (-.02, 1.2), (-.16, .9)], [(.25, 2.0), (.42, 1.72), (.3, 1.5), (.52, 1.22)], [(-.55, 1.9), (-.68, 1.6), (-.52, 1.35)]):
        f.ribbon(pts, .055, "orange", taper=.75, emit=1.0, part=7)
    limbs(m, d, (.34, .38, .74), (.4, .56, .24), mix("crimson_dark", "crimson", .7), dim("crimson_dark", .45), tilt=8, hand_c=dim("crimson_dark", .35), seg=8, fx=.5)
    for part, s in ((1, -1), (2, 1)):
        for x in (-.16, .06, .26): m.lathe([(.09, 0), (0, .24)], T(s * 1.31 + x - .04, .22, .84, rx=-160), seg=4, color="cloth", part=part, smooth=False)
    # Horns: out, then up and forward.
    for s in (-1, 1):
        m.tube([(s * .5, .05, 2.92), (s * .95, .05, 3.0), (s * 1.32, .12, 3.3), (s * 1.38, .3, 3.72), (s * 1.18, .48, 4.05)], .23, r_end=.03, sides=7, color="cloth")
        m.lathe([(.27, -.06), (.3, .0), (.27, .12)], T(s * .52, .05, 2.92, ry=s * 82), seg=7, color="crimson_dark")
    for y, z, h in ((-1.0, 2.3, .5), (-1.16, 1.8, .6), (-1.02, 1.3, .45)): m.lathe([(.2, 0), (0, h)], T(0, y, z, rx=62), seg=5, color="black", smooth=False)
    # Underbite.
    m.ball(1, T(0, .66, 2.42, rx=6, s=(.62, .34, .24)), seg=10, rings=5, color=mix("crimson_dark", "crimson", .6))
    f.ribbon([(-.5, 2.62), (0, 2.6), (.5, 2.62)], .05)
    for s, h in ((-1, .46), (1, .38)): m.lathe([(.11, 0), (.09, .16), (0, h)], T(s * .36, .86, 2.5, rx=-6, ry=s * 10), seg=6, color="white", smooth=False)
    for x in (-.12, .1): m.lathe([(.07, 0), (0, .16)], T(x, .95, 2.55), seg=4, color="white", smooth=False)
    f.part = 5
    for s in (-1, 1):
        f.blob(s * .3, 2.88, .19, .15, "yellow", cut=.4, tilt=s * 26, emit=1.0); f.blob(s * .27, 2.83, .045, .05, lift=.016, seg=6)
        f.ribbon([(s * .06, 2.83), (s * .28, 2.95), (s * .54, 3.03)], .07, dim("crimson_dark", .4), lift=.05)
    f.part = 6
    for s in (-1, 1): f.ribbon(f.arc(s * .3, 2.93, .16, .09, 5), .034); f.blob(s * .5, 2.76, .1, .06, "pink", seg=7, dome=.004)
    f.part = 0
    m.bend([(.8, 0), (1.9, 15), (2.6, 4)])
    n = tally(m); m.finish(); export("zombies/apex"); return n

ALL = dict(shambler=shambler, runner=runner, bloater=bloater, heavy=heavy, apex=apex)
def main(names=None):
    r = {k: ALL[k]() for k in (names or ALL)}; S = lambda n: os.path.join(ROOT, "shots", n)
    zsheet([(k, dict(yaw=22)) for k in ALL] + [(k, dict(calm=True, yaw=-12)) for k in ALL], S("char_zombies.png"), cell=3.3, rowh=4.6)
    zsheet([("runner", dict(gear=(8,), yaw=35)), ("bloater", dict(gear=(8,), yaw=35)), ("bloater", dict(gear=(9,), yaw=35)), ("heavy", dict(gear=(8,), yaw=25)), ("apex", dict(yaw=80)),
            ("runner", dict(yaw=90)), ("bloater", dict(yaw=90)), ("bloater", dict(gear=(9,), yaw=150)), ("heavy", dict(gear=(8,), yaw=150)), ("apex", dict(yaw=160))], S("char_variants.png"), cell=3.4, rowh=4.9)
    print("TRIS", r)
if __name__ == "__main__": main([a for a in argv() if a in ALL])
