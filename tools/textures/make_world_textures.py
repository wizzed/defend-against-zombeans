"""Bakes the seamless ground textures used by assets/shaders/ground.gdshader.
  python tools/textures/make_world_textures.py
ground_paint.png  R soft clouds, G painterly dabs, B pebbles, A distance to the nearest crack
ground_cobble.png RG normal, B stone height, A tone per stone
"""
import os
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures"))
N = 1024
rng = np.random.default_rng(7)

def norm(a, lo=0.5, hi=99.5):
    l, h = np.percentile(a, [lo, hi]); return np.clip((a - l) / (h - l), 0, 1)

def clouds(octaves, gain=0.5, start=3):
    out = np.zeros((N, N))
    for o in range(octaves):
        f = N / (start * 2 ** o) / 3.0
        g = gaussian_filter(rng.standard_normal((N, N)), f, mode="wrap")
        out += g / g.std() * gain ** o
    return norm(out)

def dabs():
    """Thousands of soft, tilted brush dabs of random tone, painted over each other."""
    a = np.full((N, N), 0.5)
    for size, count in ((74, 420), (44, 1500), (26, 3400)):
        for _ in range(count):
            cx, cy = rng.integers(0, N, 2); ang = rng.normal(0.7, 0.55)
            l = size * rng.uniform(0.7, 1.3); w = l * rng.uniform(0.32, 0.5)
            r = int(l) + 2; yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
            u = (xx * np.cos(ang) + yy * np.sin(ang)) / l; v = (-xx * np.sin(ang) + yy * np.cos(ang)) / w
            m = np.clip((1.0 - (u ** 2 + v ** 2)) * 3.0, 0, 1) * 0.75
            iy = (cy + np.arange(-r, r + 1)) % N; ix = (cx + np.arange(-r, r + 1)) % N
            t = np.clip(rng.normal(0.5, 0.24), 0, 1); sub = a[np.ix_(iy, ix)]
            a[np.ix_(iy, ix)] = sub * (1 - m) + t * m
    return norm(gaussian_filter(a, 0.8, mode="wrap"))

def voronoi(k, jitter, warp=0.0):
    """Edge distance and cell id for a wrapped jittered k x k grid. Units: cells."""
    g = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2) + 0.5 + rng.uniform(-jitter, jitter, (k * k, 2)))
    pts = np.concatenate([g + (dx * k, dy * k) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]); ids = np.tile(np.arange(k * k), 9)
    yy, xx = np.mgrid[0:N, 0:N] * (k / N)
    if warp:
        xx = xx + (clouds(3, start=8) - 0.5) * warp; yy = yy + (clouds(3, start=8) - 0.5) * warp
    q = np.stack([xx, yy], -1).reshape(-1, 2)
    _, i = cKDTree(pts).query(q, k=4)
    p0 = pts[i[:, 0]]; e = np.full(len(q), 9.0)
    for j in (1, 2, 3):
        p = pts[i[:, j]]; d = p - p0
        e = np.minimum(e, (((p0 + p) / 2 - q) * d).sum(1) / np.linalg.norm(d, axis=1))
    return e.reshape(N, N), ids[i[:, 0]].reshape(N, N)

def pebbles():
    h = np.zeros((N, N)); yy, xx = np.mgrid[-14:15, -14:15]
    for _ in range(620):
        cx, cy = rng.integers(0, N, 2); r = rng.uniform(3, 11) ; s = rng.uniform(0.7, 1.3)
        m = np.clip(1.25 - np.sqrt((xx * s) ** 2 + (yy / s) ** 2) / r, 0, 1) ** 0.6 * rng.uniform(0.5, 1)
        iy = (cy + np.arange(-14, 15)) % N; ix = (cx + np.arange(-14, 15)) % N
        h[np.ix_(iy, ix)] = np.maximum(h[np.ix_(iy, ix)], m)
    return h

def save(name, *ch):
    a = np.stack([np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8) for c in ch], -1)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, name)); print(name)

os.makedirs(OUT, exist_ok=True)
crack, _ = voronoi(7, 0.42, 1.1)
save("ground_paint.png", clouds(4), dabs(), pebbles(), np.clip(crack * 2.6, 0.02, 1))  # alpha never 0: the importer would repaint those pixels
e, cid = voronoi(14, 0.30, 0.22)
h = np.clip((e - 0.045) / 0.20, 0, 1); h = gaussian_filter(np.sin(h * np.pi / 2), 2.2, mode="wrap")
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 9.0; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 9.0
l = np.sqrt(gx ** 2 + gy ** 2 + 1)
save("ground_cobble.png", 0.5 - 0.5 * gx / l, 0.5 - 0.5 * gy / l, h, rng.uniform(0.1, 1, 14 * 14)[cid])
