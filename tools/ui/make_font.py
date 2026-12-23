"""Builds the game's own typeface, "Tin Bean", from stroke skeletons.
Every glyph is a few pen strokes with round caps, so any weight comes from the same drawing.
    python tools/ui/make_font.py            writes assets/ui/fonts/*.ttf and a proof PNG in shots/
Needs numpy and shapely (proof: Pillow)."""
import math, os, struct, sys, time
import numpy as np
from shapely.geometry import LineString, MultiPolygon, Point
from shapely.ops import unary_union

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CAP, XH, ASC, DSC = 700, 525, 745, -195
H = 60.0  # half stem, set per weight


def arc(cx, cy, rx, ry, a0, a1, n=2.25):
    """Superellipse arc: a touch squarer than a circle, which reads as moulded tin."""
    k = max(8, int(abs(a1 - a0) / 6))
    out = []
    for a in np.radians(np.linspace(a0, a1, k + 1)):
        c, s = math.cos(a), math.sin(a)
        out.append((cx + rx * math.copysign(abs(c) ** (2 / n), c), cy + ry * math.copysign(abs(s) ** (2 / n), s)))
    return out


def path(pts, r=40, close=False):
    """Polyline with rounded corners. r is one radius or one per point."""
    n = len(pts)
    rs = r if isinstance(r, (list, tuple)) else [r] * n
    out = []
    for i, p in enumerate(pts):
        if not close and i in (0, n - 1):
            out.append(p); continue
        a, b = np.array(pts[i - 1], float), np.array(pts[(i + 1) % n], float)
        p = np.array(p, float)
        da, db = a - p, b - p
        la, lb = np.linalg.norm(da), np.linalg.norm(db)
        c = np.clip(np.dot(da, db) / (la * lb), -1, 1)
        half = math.acos(c) / 2
        d = min(rs[i] / max(math.tan(half), 1e-3), la * 0.5 if (close or i > 1) else la, lb * 0.5 if (close or i < n - 2) else lb)
        p0, p1 = p + da / la * d, p + db / lb * d
        for t in np.linspace(0, 1, 10):
            q = (1 - t) ** 2 * p0 + 2 * t * (1 - t) * (p * 0.86 + (p0 + p1) * 0.07) + t * t * p1
            out.append(tuple(q))
    if close: out.append(out[0])
    return out


def bez(p0, p1, p2, p3):
    P = [np.array(p, float) for p in (p0, p1, p2, p3)]
    return [tuple((1 - t) ** 3 * P[0] + 3 * t * (1 - t) ** 2 * P[1] + 3 * t * t * (1 - t) * P[2] + t ** 3 * P[3]) for t in np.linspace(0, 1, 18)]


DOT = "dot"


def glyphs():
    """char -> (list of strokes, optional fixed advance). A stroke is points or (points, weight)."""
    h = H; T, B = CAP - h, h; M = CAP * 0.52
    X = XH - h; AT = ASC - h; DB = DSC + h
    g = {}
    # ------------------------------------------------ capitals
    w = 660; g["A"] = [path([(h, B), (w / 2, T), (w - h, B)], 34), ([(w * .27, 215), (w * .73, 215)], .86)]
    w = 570; g["B"] = [path([(h, B), (h, T), (w - h - 30, T), (w - h - 30, M), (h + 20, M)], [0, 30, 150, 150, 0]),
                       path([(h, B), (w - h, B), (w - h, M), (h + 20, M)], [0, 170, 170, 0])]
    w = 620; g["C"] = [arc(w / 2 + 10, CAP / 2, w / 2 - h, CAP / 2 - h, 48, 312)]
    w = 630; g["D"] = [path([(h, B), (h, T), (w - h, T), (w - h, B)], [30, 30, 250, 250], True)]
    w = 510; g["E"] = [path([(w - h, T), (h, T), (h, B), (w - h, B)], 34), ([(h, M), (w - h - 45, M)], .9)]
    w = 500; g["F"] = [path([(w - h, T), (h, T), (h, B)], 34), ([(h, M - 15), (w - h - 45, M - 15)], .9)]
    w = 660; g["G"] = [arc(w / 2, CAP / 2, w / 2 - h, CAP / 2 - h, 50, 318), path([(w * .56, M - 45), (w - h, M - 45), (w - h, B + 95)], 24)]
    w = 620; g["H"] = [[(h, B), (h, T)], [(w - h, B), (w - h, T)], ([(h, M), (w - h, M)], .92)]
    g["I"] = [[(h, B), (h, T)]]
    w = 470; g["J"] = [path([(w - h, T), (w - h, B), (h, B), (h, B + 150)], [0, 175, 130, 0])]
    w = 600; g["K"] = [[(h, B), (h, T)], [(w - h - 15, T), (h + 20, 300)], [(w * .42, 385), (w - h, B)]]
    w = 480; g["L"] = [path([(h, T), (h, B), (w - h, B)], 34)]
    w = 790; g["M"] = [path([(h, B), (h + 22, T), (w / 2, 215), (w - h - 22, T), (w - h, B)], [0, 26, 30, 26, 0])]
    w = 640; g["N"] = [path([(h, B), (h, T), (w - h, B), (w - h, T)], [0, 26, 26, 0])]
    w = 690; O = arc(w / 2, CAP / 2, w / 2 - h, CAP / 2 - h, 0, 360); g["O"] = [O]
    g["Q"] = [O, [(w * .60, 190), (w - h + 5, B - 25)]]
    w = 560; g["P"] = [path([(h, B), (h, T), (w - h, T), (w - h, 285), (h + 20, 285)], [0, 30, 175, 175, 0])]
    w = 590; g["R"] = [path([(h, B), (h, T), (w - h - 20, T), (w - h - 20, 315), (h + 20, 315)], [0, 30, 165, 165, 0]), [(w * .50, 315), (w - h, B)]]
    w = 560; ry = (T - B) / 4
    g["S"] = [arc(w / 2, B + 3 * ry, w / 2 - h - 6, ry, 28, 270, 2.1) + arc(w / 2, B + ry, w / 2 - h, ry, 90, -152, 2.1)[1:]]
    w = 580; g["T"] = [[(h, T), (w - h, T)], [(w / 2, T), (w / 2, B)]]
    w = 620; g["U"] = [path([(h, T), (h, B), (w - h, B), (w - h, T)], [0, 235, 235, 0])]
    w = 650; g["V"] = [path([(h, T), (w / 2, B), (w - h, T)], 34)]
    w = 900; g["W"] = [path([(h, T), (w * .28, B), (w / 2, T - 110), (w * .72, B), (w - h, T)], [0, 28, 28, 28, 0])]
    w = 610; g["X"] = [[(h, B), (w - h, T)], [(h, T), (w - h, B)]]
    w = 610; g["Y"] = [path([(h, T), (w / 2, 320), (w - h, T)], 26), [(w / 2, 320), (w / 2, B)]]
    w = 570; g["Z"] = [path([(h, T), (w - h, T), (h, B), (w - h, B)], 26)]
    # ------------------------------------------------ digits, all on one width so counters never jitter
    w = 580; D = 0
    r = w / 2 - h - 14
    g["0"] = [arc(w / 2, CAP / 2, r, CAP / 2 - h, 0, 360, 2.4)]
    g["1"] = [path([(w * .24, T - 125), (w * .53, T), (w * .53, B)], 18), ([(w * .24, B), (w * .82, B)], .95)]
    g["2"] = [arc(w / 2 - 4, T - 190, r - 6, 190, 160, -30, 2.1) + path([(w * .74, 330), (h + 24, B), (w - h - 12, B)], [0, 16, 0])[1:]]
    g["3"] = [arc(w / 2 - 16, B + 3 * ry + 8, r - 26, ry - 8, 145, -90, 2.1) + arc(w / 2 - 16, B + ry + 8, r, ry + 8, 90, -150, 2.1)[1:]]
    g["4"] = [path([(w * .64, B), (w * .64, T), (h + 6, 215), (w - h + 4, 215)], [0, 22, 22, 0])]
    g["5"] = [path([(w - h - 40, T), (h + 48, T), (h + 32, 405)], 20) + arc(w / 2 - 12, 245, r, 245 - h, 128, -148, 2.15)]
    six = [arc(w / 2, 240, r, 240 - h, 0, 360, 2.2), bez((w / 2 - r, 240), (w / 2 - r, 450), (w * .42, 610), (w * .72, T))]
    g["6"] = six
    g["9"] = [[(w - x, CAP - y) for x, y in s] for s in six]
    g["7"] = [path([(h + 14, T), (w - h - 14, T), (w * .36, B)], [0, 22, 0])]
    g["8"] = [arc(w / 2, B + 3 * ry + 10, r - 24, ry - 10, 0, 360, 2.1), arc(w / 2, B + ry + 10, r, ry + 10, 0, 360, 2.1)]
    # ------------------------------------------------ lowercase
    w = 540; cx, cy, rx, ry2 = w / 2, XH / 2, w / 2 - h, XH / 2 - h
    bowl = arc(cx, cy, rx, ry2, 0, 360)
    g["a"] = [bowl, [(w - h, X), (w - h, B)]]
    g["b"] = [bowl, [(h, AT), (h, B)]]
    g["d"] = [bowl, [(w - h, AT), (w - h, B)]]
    g["p"] = [bowl, [(h, X), (h, DB)]]
    g["q"] = [bowl, [(w - h, X), (w - h, DB)]]
    g["g"] = [bowl, path([(w - h, X), (w - h, DB), (h + 25, DB), (h + 10, DB + 20)], [0, 165, 30, 0])]
    w = 490; g["c"] = [arc(w / 2 + 8, cy, w / 2 - h, ry2, 50, 310)]
    w = 540; g["e"] = [arc(w / 2, cy, w / 2 - h, ry2, 0, 322), ([(h + 6, cy), (w - h, cy)], .62)]
    w = 380; g["f"] = [path([(w - h, AT - 6), (w * .42, AT - 6), (w * .42, B)], [0, 135, 0]), ([(h - 5, X - 5), (w - h - 10, X - 5)], .86)]
    w = 520
    def arch(x0, x1): return arc((x0 + x1) / 2, X - 175, (x1 - x0) / 2, 175, 180, 0, 2.15) + [(x1, B)]
    g["h"] = [[(h, AT), (h, B)], arch(h, w - h)]
    g["n"] = [[(h, X), (h, B)], arch(h, w - h)]
    w = 820; g["m"] = [[(h, X), (h, B)], arch(h, w / 2), arch(w / 2, w - h)]
    g["i"] = [[(h + 8, X), (h + 8, B)], (DOT, h + 8, ASC - 45, 1.16)]
    g["j"] = [path([(h + 90, X), (h + 90, DB), (h - 20, DB)], [0, 100, 0]), (DOT, h + 90, ASC - 45, 1.16)]
    w = 500; g["k"] = [[(h, AT), (h, B)], [(w - h - 15, X), (h + 20, 215)], [(w * .43, 290), (w - h, B)]]
    g["l"] = [path([(h, AT), (h, B), (h + 95, B)], [0, 80, 0])]
    w = 550; g["o"] = [arc(w / 2, cy, w / 2 - h, ry2, 0, 360)]
    w = 380; g["r"] = [[(h, X), (h, B)], arc(w * .78, X - 195, w * .78 - h, 195, 178, 74, 2.1)]
    w = 460; rs = (X - B) / 4
    g["s"] = [arc(w / 2, B + 3 * rs, w / 2 - h - 4, rs, 24, 270, 2.0) + arc(w / 2, B + rs, w / 2 - h, rs, 90, -156, 2.0)[1:]]
    w = 390; g["t"] = [path([(w * .40, 655 - h * .4), (w * .40, B), (w - h, B + 6)], [0, 125, 0]), ([(h - 5, X - 5), (w - h - 5, X - 5)], .86)]
    w = 520; g["u"] = [path([(h, X), (h, B), (w - h, B), (w - h, X)], [0, 190, 190, 0]), [(w - h, X), (w - h, B)]]
    w = 530; g["v"] = [path([(h, X), (w / 2, B), (w - h, X)], 28)]
    w = 780; g["w"] = [path([(h, X), (w * .28, B), (w / 2, X - 40), (w * .72, B), (w - h, X)], [0, 24, 24, 24, 0])]
    w = 510; g["x"] = [[(h, B), (w - h, X)], [(h, X), (w - h, B)]]
    w = 530; g["y"] = [[(h, X), (w * .53, B + 20)], [(w - h, X), (w * .36, DB)]]
    w = 480; g["z"] = [path([(h, X), (w - h, X), (h, B), (w - h, B)], 22)]
    # ------------------------------------------------ punctuation
    dot = lambda x, y, s=1.2: (DOT, x, y, s)
    g["."] = [dot(h, h * 1.1)]; g[","] = [[(h + 18, h), (h - 18, -95)]]
    g[":"] = [dot(h, h * 1.1), dot(h, 400)]; g[";"] = [[(h + 18, h), (h - 18, -95)], dot(h + 10, 400)]
    g["!"] = [[(h, T), (h, 270)], dot(h, h * 1.1)]
    w = 490; g["?"] = [arc(w / 2, T - 160, w / 2 - h, 160, 165, -60, 2.1) + [(w / 2, 300), (w / 2, 255)], dot(w / 2, h * 1.1)]
    g["-"] = [[(h, 285), (290, 285)]]; g["_"] = [[(h, -70), (460, -70)]]
    g["\u2013"] = [[(h, 285), (440, 285)]]; g["\u2014"] = [[(h, 285), (680, 285)]]
    g["+"] = [[(h, 300), (500, 300)], [((h + 500) / 2, 300 - (500 - h) / 2), ((h + 500) / 2, 300 + (500 - h) / 2)]]
    g["="] = [[(h, 395), (480, 395)], [(h, 195), (480, 195)]]
    g["/"] = [[(h, -30), (330, 740)]]; g["\\"] = [[(h, 740), (330, -30)]]; g["|"] = [[(h, -60), (h, 760)]]
    par = arc(280, 340, 280 - h, 440, 125, 235, 2.0); g["("] = [par]; g[")"] = [[(300 - x, y) for x, y in par]]
    g["["] = [path([(240, 740), (h, 740), (h, -70), (240, -70)], 16)]; g["]"] = [path([(h, 740), (240, 740), (240, -70), (h, -70)], 16)]
    br = path([(270, 740), (165, 740), (165, 335), (h, 335)], [0, 70, 50, 0]) ; br2 = path([(270, -70), (165, -70), (165, 335), (h, 335)], [0, 70, 50, 0])
    g["{"] = [br, br2]; g["}"] = [[(330 - x, y) for x, y in s] for s in (br, br2)]
    q = [(h, T), (h, 500)]; g["'"] = [q]; g['"'] = [q, [(h + 190, T), (h + 190, 500)]]
    g["\u2019"] = [[(h + 25, T), (h - 15, 520)]]; g["\u2018"] = [[(h - 15, T), (h + 25, 520)]]
    g["`"] = [[(h, T + 20), (h + 90, 580)]]
    g["*"] = [([(230 + 165 * math.cos(a), 520 + 165 * math.sin(a)), (230 - 165 * math.cos(a), 520 - 165 * math.sin(a))], .8) for a in np.radians([90, 30, 150])]
    w = 640; g["#"] = [([(200, 60), (250, 640)], .8), ([(400, 60), (450, 640)], .8), ([(h, 240), (w - h - 20, 240)], .8), ([(h + 20, 460), (w - h, 460)], .8)]
    w = 560; s_ = arc(w / 2, 350 + 125, w / 2 - h - 6, 125, 28, 270, 2.1) + arc(w / 2, 350 - 125, w / 2 - h, 125, 90, -152, 2.1)[1:]
    g["$"] = [s_, ([(w / 2, 600), (w / 2, 735)], .8), ([(w / 2, 100), (w / 2, -35)], .8)]
    w = 780; g["%"] = [(arc(190, 505, 190 - h * .8, 195 - h * .8, 0, 360), .78), (arc(590, 195, 190 - h * .8, 195 - h * .8, 0, 360), .78), ([(590, 670), (190, 30)], .78)]
    w = 700; g["&"] = [path([(w - h - 10, B), (190, 470), (190, T), (430, T), (430, 450), (h + 10, 260), (h + 10, B), (430, B), (w - h - 30, 330)], [0, 90, 120, 120, 90, 90, 150, 150, 0])]
    w = 840; g["@"] = [(arc(w / 2, 300, w / 2 - h, 380, -50, 300), .72), (arc(w / 2 - 20, 300, 135, 145, 0, 360), .72), (path([(w / 2 + 125, 440), (w / 2 + 125, 165), (w - 60 - h * .5, 200)], [0, 70, 0]), .72)]
    g["<"] = [path([(420, 520), (h, 300), (420, 80)], 16)]; g[">"] = [path([(h, 520), (420, 300), (h, 80)], 16)]
    g["^"] = [path([(h, 470), (240, T), (420, 470)], 16)]
    g["~"] = [bez((h, 240), (h + 90, 460), (380, 140), (480, 350))]
    g["\u00b7"] = [dot(h, 300)]; g["\u2022"] = [dot(h * 1.5, 300, 1.8)]; g["\u00b0"] = [(arc(150, 570, 95, 95, 0, 360), .7)]
    g["\u2026"] = [dot(h, h * 1.1), dot(h + 220, h * 1.1), dot(h + 440, h * 1.1)]
    g["\u00d7"] = [[(h, 130), (420, 470)], [(h, 470), (420, 130)]]
    g["\u2192"] = [[(h, 320), (620, 320)], path([(420, 540), (640, 320), (420, 100)], 14)]
    g["\u2190"] = [[(h + 20, 320), (640, 320)], path([(280, 540), (h, 320), (280, 100)], 14)]
    g["\u2191"] = [[(300, 40), (300, 620)], path([(h, 420), (300, 640), (540, 420)], 14)]
    g["\u2193"] = [[(300, 80), (300, 660)], path([(h, 280), (300, 60), (540, 280)], 14)]
    g["\u2713"] = [path([(h, 320), (240, 110), (580, 600)], 14)]
    g["\u221e"] = [arc(215, 320, 215 - h, 160, 0, 360, 2.0), arc(490, 320, 215 - h, 160, 0, 360, 2.0)]
    return g


def shape(strokes):
    parts = []
    for s in strokes:
        if isinstance(s, tuple) and s and s[0] == DOT:
            parts.append(Point(s[1], s[2]).buffer(H * s[3], 10)); continue
        k = 1.0
        if isinstance(s, tuple): s, k = s
        parts.append(LineString(s).buffer(H * k, 8, cap_style=1, join_style=1))
    return unary_union(parts).simplify(1.1)


def rings(poly):
    polys = list(poly.geoms) if isinstance(poly, MultiPolygon) else [poly]
    out = []
    for p in polys:
        ext = np.array(p.exterior.coords)[:-1]
        if p.exterior.is_ccw: ext = ext[::-1]
        out.append(ext)
        for i in p.interiors:
            r = np.array(i.coords)[:-1]
            out.append(r if i.is_ccw else r[::-1])
    return [np.round(r).astype(int) for r in out]


def profile(poly, side):
    """Edge position per 40 unit row, for spacing by eye rather than by box."""
    out = np.full(26, np.nan)
    for i in range(26):
        y = -220 + i * 40
        x0, _, x1, _ = poly.bounds
        hit = poly.intersection(LineString([(x0 - 5, y), (x1 + 5, y)]))
        if not hit.is_empty: out[i] = hit.bounds[2] if side else hit.bounds[0]
    return out


def write_ttf(file, family, style, weight, space, gap):
    G = glyphs()
    chars = sorted(G)
    order = [None, " "] + chars
    geo, adv, polys = [[]], [600], {}
    geo[0] = [np.array([(60, 0), (60, 700), (500, 700), (500, 0)])]
    geo.append([]); adv.append(space)
    for c in chars:
        p = shape(G[c]); x0, _, x1, _ = p.bounds
        digit = c.isdigit()
        from shapely.affinity import translate
        if digit: p = translate(p, (580 + gap - 580) / 2, 0); a = 580 + gap - 20
        else:
            p = translate(p, gap / 2 - x0, 0); a = x1 - x0 + gap
        polys[c] = p; geo.append(rings(p)); adv.append(int(round(a)))
    # Kerning: measure the white between neighbours and pull open pairs together.
    letters = [c for c in chars if c.isalpha() or c in ".,-'\u2019/"]
    L = {c: profile(polys[c], 0) for c in letters}; R = {c: profile(polys[c], 1) for c in letters}
    ref = None; kern = []
    def white(a, b):
        d = (adv[order.index(a)] - R[a]) + L[b]
        d = np.where(np.isnan(d), 190.0, np.minimum(d, 190.0))
        use = d[5:23] if (a.isupper() or b.isupper()) else d[5:19]
        return float(np.mean(use)), float(np.nanmin((adv[order.index(a)] - R[a]) + L[b])) if np.any(~np.isnan(R[a] + L[b])) else 200.0
    ref_u, ref_l = white("H", "H")[0], white("n", "n")[0]
    for a in letters:
        for b in letters:
            if a in ".,-'/\u2019" and b in ".,-'/\u2019": continue
            m, tight = white(a, b)
            k = ((ref_u if (a.isupper() or b.isupper()) else ref_l) + 14 - m) * 0.62
            k = max(k, -(tight - gap * 0.55)); k = min(max(k, -120), 14)
            if abs(k) >= 8: kern.append((order.index(a), order.index(b), int(round(k))))
    # ---- tables
    glyf, loca = b"", [0]
    maxp_pts = maxp_ct = 0; lsbs = []
    for rs in geo:
        if rs:
            pts = np.concatenate(rs); x0, y0 = pts.min(0); x1, y1 = pts.max(0)
            ends = np.cumsum([len(r) for r in rs]) - 1
            d = struct.pack(">hhhhh", len(rs), x0, y0, x1, y1) + b"".join(struct.pack(">H", e) for e in ends) + struct.pack(">H", 0)
            d += b"\x01" * len(pts)
            diff = np.diff(np.vstack([[0, 0], pts]), axis=0)
            d += diff[:, 0].astype(">i2").tobytes() + diff[:, 1].astype(">i2").tobytes()
            d += b"\0" * (-len(d) % 4)
            glyf += d; lsbs.append(int(x0)); maxp_pts = max(maxp_pts, len(pts)); maxp_ct = max(maxp_ct, len(rs))
        else: lsbs.append(0)
        loca.append(len(glyf))
    n = len(geo)
    allp = np.concatenate([np.concatenate(r) for r in geo if r])
    now = 3870000000
    head = struct.pack(">IIIIHHQQhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, 1000, now, now, *allp.min(0), *allp.max(0), 1 if weight > 600 else 0, 8, 2, 1, 0)
    asc, desc = 900, -250
    hhea = struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, asc, desc, 0, max(adv), 0, 0, 1000, 1, 0, 0, 0, 0, 0, 0, 0, n)
    hmtx = b"".join(struct.pack(">Hh", a, l) for a, l in zip(adv, lsbs))
    maxp = struct.pack(">IHHHHHHHHHHHHHH", 0x10000, n, maxp_pts, maxp_ct, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
    cps = [32] + [ord(c) for c in chars]
    gid = {cp: i + 1 for i, cp in enumerate(cps)}
    gid[0xA0] = 1
    cps = sorted(gid)
    segs = [(c, c, (gid[c] - c) & 0xFFFF) for c in cps] + [(0xFFFF, 0xFFFF, 1)]
    sc = len(segs); es = int(math.log2(sc)); sr = 2 * 2 ** es
    sub = struct.pack(">HHHHHHH", 4, 16 + 8 * sc, 0, sc * 2, sr, es, sc * 2 - sr)
    sub += b"".join(struct.pack(">H", s[1]) for s in segs) + b"\0\0" + b"".join(struct.pack(">H", s[0]) for s in segs)
    sub += b"".join(struct.pack(">H", s[2]) for s in segs) + b"\0\0" * sc
    cmap = struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sub
    kern = sorted(kern)[:10900]
    es = int(math.log2(len(kern))); sr = 6 * 2 ** es
    ksub = struct.pack(">HHHHHHH", 0, 14 + 6 * len(kern), 1, len(kern), sr, es, 6 * len(kern) - sr) + b"".join(struct.pack(">HHh", *k) for k in kern)
    kt = struct.pack(">HH", 0, 1) + ksub
    names = {1: family, 2: style, 3: family + style + "1", 4: family + " " + style, 5: "Version 1.0", 6: (family + "-" + style).replace(" ", "")}
    st, rec = b"", b""
    for k, v in sorted(names.items()):
        e = v.encode("utf-16-be"); rec += struct.pack(">HHHHHH", 3, 1, 0x409, k, len(e), len(st)); st += e
    name = struct.pack(">HHH", 0, len(names), 6 + 12 * len(names)) + rec + st
    post = struct.pack(">IIhhIIIII", 0x30000, 0, -100, 60, 0, 0, 0, 0, 0)
    os2 = struct.pack(">HhHHHhhhhhhhhhhh10sIIII4sHHHhhhHHIIhhHHH", 4, 560, weight, 5, 0, 600, 600, 0, 100, 600, 600, 0, 350, 60, 280, 0,
                      b"\0" * 10, 1, 0, 0, 0, b"OMZ ", 0x40, 32, 0xFFFF, asc, desc, 0, asc, -desc, 1, 0, XH, CAP, 0, 32, 1)
    tabs = {b"OS/2": os2, b"cmap": cmap, b"glyf": glyf, b"head": head, b"hhea": hhea, b"hmtx": hmtx, b"kern": kt,
            b"loca": b"".join(struct.pack(">I", l) for l in loca), b"maxp": maxp, b"name": name, b"post": post}
    csum = lambda d: sum(struct.unpack(">%dI" % (len(d + b"\0" * (-len(d) % 4)) // 4), d + b"\0" * (-len(d) % 4))) & 0xFFFFFFFF
    nt = len(tabs); es = int(math.log2(nt)); sr = 16 * 2 ** es
    out = struct.pack(">IHHHH", 0x10000, nt, sr, es, nt * 16 - sr); off = 12 + 16 * nt; body = b""
    for t in sorted(tabs):
        d = tabs[t]; out += t + struct.pack(">III", csum(d), off + len(body), len(d)); body += d + b"\0" * (-len(d) % 4)
        if t == b"head": hp = off + len(body) - len(d) - (-len(d) % 4)
    data = bytearray(out + body)
    struct.pack_into(">I", data, hp + 8, (0xB1B0AFBA - csum(bytes(data))) & 0xFFFFFFFF)
    open(file, "wb").write(data)
    print(file, len(data), "bytes", n, "glyphs", len(kern), "kern pairs")


if __name__ == "__main__":
    d = os.path.join(ROOT, "assets", "ui", "fonts"); os.makedirs(d, exist_ok=True)
    for half, style, weight, space, gap in ((80, "Black", 900, 205, 52), (56, "Bold", 700, 225, 66)):
        H = float(half)
        write_ttf(os.path.join(d, "tinbean_%s.ttf" % style.lower()), "Tin Bean", style, weight, space, gap)
    from PIL import Image, ImageDraw, ImageFont
    im = Image.new("RGB", (1500, 900), "#241b22"); dr = ImageDraw.Draw(im); y = 15
    for f, sz, t in (("black", 84, "ONE MILLION ZOMBIES"), ("black", 60, "412,880 / 1,000,000"), ("black", 60, "SIREN 240% RELAX $9,500 +1 K&M"),
                     ("black", 54, "abcdefghijklmnopqrstuvwxyz AVATAR"), ("black", 54, "ABCDEFGHIJKLMNOPQRSTUVWXYZ"), ("black", 54, "0123456789 !?#@%&*()[]{}<>+=/'\".,:;"),
                     ("bold", 40, "The quick brown fox jumps over the lazy dog. Town Hall 2,000 HP"), ("bold", 40, "Cranks out waves; build a Watchtower first? Yes! \u2192 \u2190 \u2191 \u2193 \u2713 \u00d7 \u2022 \u2026 \u2014"),
                     ("bold", 26, "Cheap and accurate. Loot pull 6m to 11m. Goes through six zombies and their armor. Type Relay To Forward Very"),
                     ("bold", 22, "Every Artillery Battery fires on the smoke. $2,200 + 30 SCR + 12 COR + 1 HRT  0123456789")):
        dr.text((25, y), t, "#fbf5ea", ImageFont.truetype(os.path.join(d, "tinbean_%s.ttf" % f), sz)); y += int(sz * 1.35)
    im.save(os.path.join(ROOT, "shots", "ui_font.png"))
