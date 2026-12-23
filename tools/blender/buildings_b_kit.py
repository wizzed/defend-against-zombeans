"""Small vocabulary on top of omz.Mesh for the war machines in buildings_b*.py.

Naming of helpers: yc/yl lie along +Y (gun barrels), xc/xl along +X (axles), zc stands up.
"""
import sys, os, math; sys.path.insert(0, os.path.dirname(__file__))
from contextlib import contextmanager
from omz import *

PI = math.pi

class K(Mesh):
    def __init__(self, name):
        super().__init__(name); self.M = Matrix()
    def _add(self, make, m, **kw): return super()._add(make, self.M @ m, **kw)
    @contextmanager
    def at(self, m):
        """Everything built inside the block is placed by m (reuse a part, mirror it, shrink it)."""
        old = self.M; self.M = old @ m
        try: yield self
        finally: self.M = old
    def bx(self, sx, sy, sz, x, y, z, c, rx=0, ry=0, rz=0, b=0.04, **k):
        return self.box(sx, sy, sz, T(x, y, z, rx, ry, rz), bevel=b, color=c, **k)
    def zc(self, r, h, x, y, z, c, r2=None, seg=12, b=0.0, rz=0, **k):
        return self.cyl(r, h, T(x, y, z, rz=rz), r2=r2, seg=seg, bevel=b, color=c, **k)
    def yc(self, r, h, x, y, z, c, r2=None, seg=10, b=0.0, **k):
        return self.cyl(r, h, T(x, y, z, rx=-90), r2=r2, seg=seg, bevel=b, color=c, **k)
    def yl(self, prof, x, y, z, c, seg=12, **k):
        return self.lathe(prof, T(x, y, z, rx=-90), seg=seg, color=c, **k)
    def xc(self, r, h, x, y, z, c, r2=None, seg=10, b=0.0, **k):
        """Cylinder along X, centered on x."""
        return self.cyl(r, h, T(x - h / 2, y, z, ry=90), r2=r2, seg=seg, bevel=b, color=c, **k)
    def beam(self, p0, p1, w, c, d=None, b=0.0, w1=None, **k):
        """Timber from p0 to p1."""
        p0 = Vector(p0); p1 = Vector(p1); v = p1 - p0
        q = v.to_track_quat("Z", "Y").to_matrix().to_4x4()
        return self.box(w, d or w, v.length, Matrix.Translation(p0) @ q, bevel=b, color=c, taper=(w1 / w if w1 else 1.0), **k)
    def bag(self, x, y, z, rz=0, L=0.62, r=0.17, c="rope", **k):
        """Sandbag lying along its local X."""
        prof = [(0, -L * .5), (r * .75, -L * .44), (r * 1.08, 0), (r * .75, L * .44), (0, L * .5)]
        return self.lathe(prof, T(x, y, z + r * .8, rz=rz) @ T(s=(1, 1.15, .82)) @ T(ry=90), seg=6, color=c, shade=0.45, **k)
    def bags(self, R, n, z, a0=0, skip=(), c=("rope", "cloth", "#c9b27c"), **k):
        for i in range(n):
            if i in skip: continue
            a = a0 + 360 * i / n
            self.bag(R * math.cos(math.radians(a)), R * math.sin(math.radians(a)), z, a + 90 + (i * 37 % 9 - 4), c=c[i % len(c)], **k)
    def shard(self, x, y, z, r, h, c, rx=0, ry=0, rz=0, seg=5, **k):
        """Crystal: hex prism with a long point."""
        return self.lathe([(0, 0), (r * .8, 0), (r, h * .45), (r * .72, h * .72), (0, h)], T(x, y, z, rx, ry, rz), seg=seg, color=c, smooth=False, **k)
    def tint(self, faces, cols, pick):
        """Multiply face colors, cols[pick(face center in local space)]."""
        inv = self.M.inverted()
        for f in faces:
            c = lin(cols[int(pick(inv @ f.calc_center_median())) % len(cols)])
            for l in f.loops:
                o = l[self.col]; l[self.col] = (o[0] * c[0], o[1] * c[1], o[2] * c[2], 1.0)
    def staves(self, prof, m, cols, seg=12, per=1, **k):
        """Lathe whose sides alternate color: barrels, hazard rings, circus roofs."""
        fs = self.lathe(prof, m, seg=seg, color="#ffffff", smooth=False, **k); inv = m.inverted()
        self.tint(fs, cols, lambda c: ((math.atan2((inv @ c).y, (inv @ c).x) / (2 * PI)) % 1.0) * seg / per)
        return fs
    def hazard(self, w, h, x, y, z, n=6, d=0.05, a="yellow", b="black", rz=0):
        """Slanted warning stripes on a flat board facing local +Y."""
        s = w / n
        with self.at(T(x, y, z, rz=rz)):
            for i in range(n):
                x0 = -w / 2 + i * s; k = min(s * .6, h * .6)
                l0 = x0 if i == 0 else x0 - k / 2; l1 = x0 if i == 0 else x0 + k / 2
                r0 = x0 + s if i == n - 1 else x0 + s - k / 2; r1 = x0 + s if i == n - 1 else x0 + s + k / 2
                self.poly([(l0, 0), (r0, 0), (r1, h), (l1, h)], d, color=(a, b)[i % 2])
    def slab(self, r, top, c="stone", seg=8, r2=None, rim=0.08, **k):
        """Foundation that reaches 0.6 m underground."""
        r2 = r2 or r * .94
        return self.lathe([(0, -.6), (r, -.6), (r, max(0, top - .3)), (r2, top - rim), (r2 - rim, top), (0, top)], T(rz=180 / seg), seg=seg, color=c, smooth=False, shade=k.pop("shade", 0.5), **k)
    def sq(self, sx, sy, top, c="stone", b=0.1, taper=.96, **k):
        return self.box(sx, sy, top + .6, T(0, 0, -.6), bevel=b, taper=taper, color=c, shade=k.pop("shade", 0.5), **k)
    def bean(self, x=0, y=0, z=0, h=1.2, r=0.4, c="bean", helmet="blue", rz=0, seg=10, mood=0):
        """Little crew member, cheap version of the image.png bean. Looks toward +Y."""
        with self.at(T(x, y, z, rz=rz)):
            pr = [(a * r, b * h) for a, b in ((0, 0), (.7, .055), (.99, .25), (.965, .5), (.82, .76), (.48, .945), (0, 1))]
            self.lathe(pr, seg=seg, color=c, shade=.25)
            f = Face(self, h, r, 0.0, out=.02)
            ez = h * .74; ew = r * .16
            for sx in (-1, 1): f.eye(sx * r * .36, ez + sx * .008, ew, ew * 1.35, seg=7, cut=(.28 if mood else 0), tilt=sx * 14)
            f.line([(-r * .16, h * .585), (0, h * .57 if not mood else h * .6), (r * .16, h * .585)], w=.022, sides=4)
            if helmet:
                self.lathe([(r * 1.12, h * .80), (r * 1.1, h * .85), (r * .92, h * .87), (r * .74, h * .99), (r * .4, h * 1.09), (0, h * 1.12)], seg=seg, color=helmet, shade=.3)
    def tube(self, pts, r, m=Matrix(), sides=6, r_end=None, **k):
        """Same as omz tube, but carries its frame along so steep bends never twist."""
        pts = [Vector(p) for p in pts]; n = len(pts); r_end = r if r_end is None else r_end
        def make():
            d = (pts[1] - pts[0]).normalized(); a = d.orthogonal().normalized(); rings = []
            for i, p in enumerate(pts):
                e = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); a = d.rotation_difference(e) @ a; d = e
                c = d.cross(a); rr = r + (r_end - r) * i / max(1, n - 1)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * PI * s / sides) + c * math.sin(2 * PI * s / sides)) * rr) for s in range(sides)])
            for q, w in zip(rings, rings[1:]):
                for s in range(sides): self.bm.faces.new((q[s], q[(s + 1) % sides], w[(s + 1) % sides], w[s]))
            self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1])
        return self._add(make, m, **self._kw(k, True))
    def horn(self, p0, p1, p2, r, c="cloth", n=5, sides=6, r_end=.03, **k):
        """Smooth tapering curve from p0 to p2, pulled toward p1."""
        p0, p1, p2 = Vector(p0), Vector(p1), Vector(p2)
        return self.tube([p0.lerp(p1, i / n).lerp(p1.lerp(p2, i / n), i / n) for i in range(n + 1)], r, sides=sides, r_end=r_end, color=c, **k)
    def band(self, r, w, x, y, z, c, ri=None, seg=12, **k):
        """Hollow hoop around a barrel along +Y."""
        ri = ri or r * .8
        return self.yl([(ri, 0), (r, 0), (r, w), (ri, w)], x, y, z, c, seg=seg, smooth=False, **k)
    def eyes(self, dx, y, z, r=.13, c="yellow", mat="M_glow", tilt=18, lid=None, pupil=True):
        """Headlamp eyes with a grumpy lid, facing +Y. Gives a machine a character."""
        for sx in (-1, 1):
            self.yc(r * 1.28, .1, sx * dx, y - .06, z, "black", seg=10)
            self.yc(r, .08, sx * dx, y, z, c, seg=10, mat=mat)
            if pupil: self.yc(r * .38, .03, sx * dx - sx * r * .2, y + .07, z - r * .1, "black", seg=6)
            if lid: self.bx(r * 2.9, .2, r * .9, sx * dx, y + .03, z + r * .35, lid, ry=-sx * tilt, b=.03)

HEART = [(0, -.95), (.55, -.42), (.92, .02), (.98, .42), (.78, .74), (.42, .8), (.14, .62), (0, .38)]
HEART = HEART + [(-x, z) for x, z in reversed(HEART[1:-1])]
BOLT = [(-.1, -1), (.62, .2), (.12, .2), (.42, 1), (-.32, 1), (-.62, -.1), (-.08, -.1)]
def star(n=5, r=1.0, r2=.48): return [((r if i % 2 == 0 else r2) * math.sin(PI * i / n), (r if i % 2 == 0 else r2) * math.cos(PI * i / n)) for i in range(2 * n)][::-1]
def ngon(n, r=1.0, a0=0): return [(r * math.cos(2 * PI * i / n + a0), r * math.sin(2 * PI * i / n + a0)) for i in range(n)]
def sc(pts, k, kz=None): return [(x * k, z * (kz or k)) for x, z in pts]

def rig(base, yaw=None, yloc=(0, 0, 0), pitch=None, ploc=(0, 0, 0), rest=0, muzzles=()):
    """Base > Yaw > Pitch > Muzzle, Muzzle2... rest tilts the barrel up without changing what 0 means."""
    b = base.finish(); y = p = None
    if yaw: y = yaw.finish(b, yloc)
    if pitch:
        p = pitch.finish(y, ploc, (rest, 0, 0))
        for i, q in enumerate(muzzles): empty("Muzzle" + (str(i + 1) if i else ""), p, q)
    return b, y, p

def nm(base, i): return base + (str(i + 1) if i else "")

def look(glbs, out, cols, cell, size=(1600, 900), yaw=25, pitch=18):
    """omz.sheet on patches of grass, with M_glow tinted like in game (the importer turns it white)."""
    import omz
    real = omz.empty
    def ground(name, parent=None, loc=(0, 0, 0)):
        g = K("ground"); g.box(cell * .94, cell * .94, .05, T(0, 0, -.05), color="grass"); g.finish(None, loc); return real(name, parent, loc)
    def glow():
        for m in bpy.data.materials:
            if not m.name.startswith("M_glow"): continue
            nt = m.node_tree; b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None); a = next((n for n in nt.nodes if n.type == "VERTEX_COLOR"), None)
            if a and b: nt.links.new(a.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .7
    class Out:  # sheet() resolves the output path right before it renders: the one moment to fix materials
        def __fspath__(self): glow(); return out
    omz.empty = ground
    try: sheet(glbs, Out(), cols=cols, cell=cell, size=size, yaw=yaw, pitch=pitch)
    finally: omz.empty = real
