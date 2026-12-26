"""The bosses again, with many more polygons: the same shapes from char_boss.py, but every primitive comes out rounder, with soft edges
and smooth light. Written next to the light ones as boss/<name>_hi.glb; the game takes them from Medium quality on, see BigEnemy.art().
  blender -b --factory-startup -P tools/blender/char_hi.py -- hulk burrower"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from char_kit import *
import char_kit, char_boss

def resample(prof, n):
    """n points evenly along a profile."""
    L = [0.0]
    for a, b in zip(prof, prof[1:]): L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    out = []; k = 0
    for i in range(n + 1):
        s = L[-1] * i / n
        while k < len(L) - 2 and L[k + 1] < s: k += 1
        t = (s - L[k]) / max(1e-6, L[k + 1] - L[k]); a, b = prof[k], prof[k + 1]; out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out
def relax(prof, times):
    """Takes the kinks out of a round body. The ends stay."""
    p = list(prof)
    for _ in range(times): p = [p[0]] + [tuple(a[i] * .25 + b[i] * .5 + c[i] * .25 for i in (0, 1)) for a, b, c in zip(p, p[1:], p[2:])] + [p[-1]]
    return p
def round_corners(prof, most=.09, steps=2):
    """A hard profile keeps its edges, but each gets a small round."""
    out = [prof[0]]
    for a, b, c in zip(prof, prof[1:], prof[2:]):
        u = Vector((a[0] - b[0], a[1] - b[1])); w = Vector((c[0] - b[0], c[1] - b[1])); lu, lw = u.length, w.length
        if lu < 1e-5 or lw < 1e-5: continue
        if u.angle(w) > math.radians(172): out.append(b); continue
        d = min(lu * .3, lw * .3, most); B = Vector(b); p, q = B + u / lu * d, B + w / lw * d
        for i in range(steps + 1): t = i / steps; v = p * (1 - t) ** 2 + B * 2 * t * (1 - t) + q * t * t; out.append((max(0.0, v.x), v.y))
    return out + [prof[-1]]
def spline(pts, k):
    """Catmull-Rom through the points, k pieces each."""
    p = [Vector(q) for q in pts]
    if len(p) < 3: return p
    out = []; e = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    for a, b, c, d in zip(e, e[1:], e[2:], e[3:]):
        for i in range(k): t = i / k; out.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) * .5)
    return out + [p[-1]]

class HMesh(CMesh):
    def lathe(self, prof, m=Matrix(), seg=16, **k):
        if seg <= 4: return super().lathe(prof, m, seg, **k)
        size = max(max(r for r, _ in prof), .01) * max(m.to_scale())
        # A stud needs fewer sides than a belly.
        seg = seg * (2 if size < .25 else 3 if size < 6 else 4) if seg < 20 else seg * 2 if size < 6 else seg * 3
        if k.get("smooth", True) and len(prof) > 3: prof = relax(resample(prof, max(14 if size < .6 else 28, len(prof) * 2)), 3)
        else: prof = round_corners(prof, min(.09, size * .12) / max(m.to_scale()), 1 if size < .3 else 2)
        return super().lathe(prof, m, seg, **{**k, "smooth": True})
    def ball(self, r=1.0, m=Matrix(), seg=12, rings=8, **k):
        big = r * max(m.to_scale()) > .3; a = 2 * seg if big else max(10, seg); b = 2 * rings if big else max(7, rings)
        return Mesh.lathe(self, [(r * math.sin(math.pi * i / b), -r * math.cos(math.pi * i / b)) for i in range(b + 1)], m, a, **{**k, "smooth": True})
    def torus(self, R, r, m=Matrix(), seg=16, sides=6, **k): return super().torus(R, r, m, seg * 3, max(8, sides * 2), **{**k, "smooth": True})
    def tube(self, pts, r, m=Matrix(), sides=6, r_end=None, **k):
        q = spline(pts, 4); e = r if r_end is None else r_end; d0 = (q[0] - q[1]).normalized(); d1 = (q[-1] - q[-2]).normalized()
        return self._pipe(q, r, e, max(8, sides * 2) if r > .05 else max(5, sides), m, d0, d1, k)
    def horn(self, pts, r, r_end, sides=7, **k):
        q = spline(pts, 3); return self._pipe(q, r, r_end, sides * 2, Matrix(), (q[0] - q[1]).normalized(), (q[-1] - q[-2]).normalized(), k)
    def _pipe(self, q, r, e, sides, m, d0, d1, k):
        """Frames that do not twist, and round ends."""
        n = len(q); st = [(q[i], r + (e - r) * i / (n - 1)) for i in range(n)]
        st = [(q[0] + d0 * r * .45, r * .4), (q[0] + d0 * r * .25, r * .8)] + st + [(q[-1] + d1 * e * .25, e * .8), (q[-1] + d1 * e * .45, e * .4)]
        def make():
            rings = []; a = None; N = len(st)
            for i, (p, rr) in enumerate(st):
                d = (st[min(i + 1, N - 1)][0] - st[max(i - 1, 0)][0]).normalized()
                a = (Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 0, 1))) if a is None else a
                a = (a - d * a.dot(d)).normalized(); b = d.cross(a)
                rings.append([self.bm.verts.new(p + (a * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * rr) for s in range(sides)])
            for a0, b0 in zip(rings, rings[1:]):
                for s in range(sides): self.bm.faces.new((a0[s], a0[(s + 1) % sides], b0[(s + 1) % sides], b0[s]))
            self.bm.faces.new(rings[0][::-1]); self.bm.faces.new(rings[-1])
        return self._add(make, m, **self._kw({**k, "smooth": True}, True))
    def box(self, sx, sy, sz, m=Matrix(), bevel=0.0, seg=1, taper=1.0, **k):
        return super().box(sx, sy, sz, m, bevel or min(sx, sy, sz) * .16, 3 if min(sx, sy, sz) > .15 else 2, taper, **{**k, "smooth": True})
    def poly(self, pts2d, depth, m=Matrix(), **k):
        def make():
            a = [self.bm.verts.new((x, 0, z)) for x, z in pts2d]; b = [self.bm.verts.new((x, depth, z)) for x, z in pts2d]; n = len(a)
            fs = [self.bm.faces.new(a), self.bm.faces.new(b[::-1])] + [self.bm.faces.new((a[(i + 1) % n], a[i], b[i], b[(i + 1) % n])) for i in range(n)]
            bmesh.ops.recalc_face_normals(self.bm, faces=fs); bmesh.ops.bevel(self.bm, geom=list({e for f in fs for e in f.edges}), offset=depth * .22 if depth < 1 else .1, segments=2, affect="EDGES", profile=.5)
        return self._add(make, m, **self._kw({**k, "smooth": True}, True))
    def rock(self, r, m=Matrix(), seed=0, sub=2, rough=0.22, moss=0.0, color="stone_dark", moss_color="leaf_dark", vary=0.12, **k):
        """A small one is chiselled: flat faces with worn edges. A big one is simply round."""
        off = Vector((seed * 7.3, seed * 1.7, 0)); chip = sub == 1
        def make():
            vs = bmesh.ops.create_icosphere(self.bm, subdivisions=sub if chip else sub + 1, radius=r)["verts"]
            for v in vs: v.co *= 1 + rough * noise.noise(v.co / r * 1.3 + off) + (0 if chip else rough * .25 * noise.noise(v.co / r * 4 + off))
            if chip: bmesh.ops.bevel(self.bm, geom=list({e for v in vs for e in v.link_edges}), offset=r * .1, segments=1, affect="EDGES", profile=.5)
        fs = self._add(make, m, **self._kw({"color": color, **k, "smooth": True}, True)); up = {}
        for f in fs: f.normal_update()
        for f in fs:
            for v in f.verts: up[v] = up.get(v, Vector()) + f.normal
        for f in fs:
            for l in f.loops:
                n = up[l.vert].normalized(); q = noise.noise(l.vert.co / max(r, .2) * 1.7 + off); c = dim(color, 1 + 1.6 * vary * q + .18 * n.z)
                if moss: c = mix(c, dim(moss_color, 1 + .3 * q), step01(1 - moss - .12, 1 - moss + .12, n.z + .25 * q))
                l[self.col] = c
        return fs
    def tiles(self, prof, m=Matrix(), rows=8, cols=12, gap=0.12, depth=0.3, inset=0.25, sy=1.0, seed=1, color=None, skip=None, jitter=0.22, z0=None, z1=None, part=0, mat="M_vcol", smin=0):
        """The same slabs, each with round corners, a worn edge and a face that is not quite flat."""
        n0 = len(self.bm.faces); first = set(self.bm.faces)
        super().tiles(prof, m, rows, cols, gap, depth, inset, sy, seed, color, skip, jitter, z0, z1, part, mat, smin)
        tops = [f for f in self.bm.faces if f not in first and len(f.verts) == 6]; jobs = []
        for f in tops:
            hi = [v.co.copy() for v in f.verts]; lo = []
            for i, l in enumerate(f.loops):
                q = next(x for x in l.edge.link_faces if x is not f); a = l.vert
                lo.append(next(e.other_vert(a) for e in a.link_edges if e.other_vert(a) not in f.verts).co.copy())
            jobs.append((hi, lo, tuple(f.loops[0][self.col])))
        bmesh.ops.delete(self.bm, geom=[f for f in self.bm.faces if f not in first], context="FACES")
        cut = lambda P: [p for a, b in zip(P, P[1:] + P[:1]) for p in (a.lerp(b, .2), a.lerp(b, .8))]
        for hi, lo, c in jobs:
            H, L = cut(hi), cut(lo); mid = sum(H, Vector()) / len(H); low = sum(L, Vector()) / len(L); up = (mid - low).normalized(); h = (mid - low).length; sd = Vector((mid.x * .37 + seed, mid.y * .37, mid.z * .37))
            W = [a.lerp(b, .72) for a, b in zip(L, H)]
            rings = [L, [w + (w - mid).normalized() * h * .04 for w in W], [a.lerp(b, .55).lerp(mid, -.015) for a, b in zip(W, H)], [p.lerp(mid, .07) + up * h * .05 for p in H], [p.lerp(mid, .5) + up * h * (.07 + .12 * noise.noise(p * .9 + sd)) for p in H]]
            shade = [.42, .74, 1.0, 1.28, 1.0]
            def make():
                V = [[self.bm.verts.new(p) for p in r] for r in rings]; t = self.bm.verts.new(mid + up * h * (.08 + .1 * noise.noise(sd))); k = len(H)
                for a, b in zip(V, V[1:]):
                    for i in range(k): self.bm.faces.new((a[i], a[(i + 1) % k], b[(i + 1) % k], b[i]))
                for i in range(k): self.bm.faces.new((V[-1][i], V[-1][(i + 1) % k], t))
                self._band = {v: s for r, s in zip(V, shade) for v in r}; self._band[t] = 1.0
            fs = self._add(make, Matrix(), color=c, part=part, emit=0.0, mat=mat, smooth=True)
            for f in fs:
                f.normal_update()
            if sum(f.normal.dot(up) for f in fs[-len(H):]) < 0: bmesh.ops.reverse_faces(self.bm, faces=fs)
            for f in fs:
                for l in f.loops: l[self.col] = dim(c, self._band[l.vert] * (1 + .16 * noise.noise(l.vert.co * 1.4 + sd)))
    def finish(self, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
        o = super().finish(parent, loc, rot); o.data.set_sharp_from_angle(angle=math.radians(62))
        w = o.modifiers.new("w", "WEIGHTED_NORMAL"); w.keep_sharp = True; w.weight = 50; return o

class HInk(Ink):
    def blob(self, x, z, w, h, color="ink", cut=0.0, tilt=0.0, seg=10, lift=0.0, dome=0.012, rot=0.0, **k): return super().blob(x, z, w, h, color, cut, tilt, max(24, seg * 3), lift, dome, rot, **k)
    def band(self, x0, x1, top, bot, n=6, color="ink", lift=0.0, **k): return super().band(x0, x1, top, bot, n * 4, color, lift, **k)
    def fan(self, x, z, pts, color="ink", lift=0.0, dome=0.012, **k):
        """A real dome instead of a tent."""
        bm = self.m.bm; cx = sum(a for a, _ in pts) / len(pts); cz = sum(b for _, b in pts) / len(pts)
        if len(pts) < 5: pts = [(a[0] + (b[0] - a[0]) * i / 4, a[1] + (b[1] - a[1]) * i / 4) for a, b in zip(pts, pts[1:] + pts[:1]) for i in range(4)]
        def make():
            V = [[bm.verts.new(self.at(x + cx + (a - cx) * t, z + cz + (b - cz) * t, self.out + lift + dome * (1 - t * t))) for a, b in pts] for t in (1, .82, .5)]
            c = bm.verts.new(self.at(x + cx, z + cz, self.out + lift + dome)); n = len(pts)
            for a, b in zip(V, V[1:]):
                for i in range(n): bm.faces.new((b[i], a[i], a[(i + 1) % n], b[(i + 1) % n]))
            for i in range(n): bm.faces.new((c, V[-1][i], V[-1][(i + 1) % n]))
        return self._faces(make, color, k)
    def stroke(self, pts, w=0.02, color="ink", sides=6, lift=0.004, sharp=False, **k): return super().stroke(pts, w, color, 8, lift, sharp, **k)

def main(names=None):
    b = char_boss; b.CMesh = HMesh; b.Ink = HInk; b.HI = True; plain = char_kit.export
    b.export = lambda path: plain(path + "_hi")
    for k in names or b.ALL:
        b.ALL[k](); b.sheet_boss([("boss/" + k + "_hi", y) for y in (28, -20, 150)], os.path.join(ROOT, "shots", "poly", "hi_%s.png" % k), b.CELL[k], (1800, 900))
if __name__ == "__main__": main([a for a in argv() if a in char_boss.ALL])
