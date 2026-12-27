"""The rock the detailed bosses wear: python tools/textures_rock.py -> assets/textures/rock.png
Tiles in both directions. Red and green: which way the surface leans. Blue: how high it is. Alpha: cracks (.3) or none (1)."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
N = 1024; rng = np.random.default_rng(7); Y, X = np.mgrid[0:N, 0:N].astype(float)
def fractal(beta, lo, hi=400):
    """Cloudy noise that tiles, because it is made of whole waves."""
    f = np.fft.fft2(rng.standard_normal((N, N))); k = np.hypot(*np.meshgrid(np.fft.fftfreq(N, 1 / N), np.fft.fftfreq(N, 1 / N))); k[0, 0] = 1
    a = np.fft.ifft2(f * np.where((k >= lo) & (k <= hi), k ** -beta, 0)).real; return a / a.std()
def cells(n, warp):
    """Distance to the border between two of n cells, wrapped round the edges."""
    p = rng.random((n, 2)) * N; q = np.concatenate([p + (i * N, j * N) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    d, i = cKDTree(q).query(np.stack([(X + warp * w1).ravel(), (Y + warp * w2).ravel()], 1), k=2, workers=-1); return ((d[:, 1] - d[:, 0]).reshape(N, N), (i[:, 0] % n).reshape(N, N))
w1, w2 = fractal(1.9, 3), fractal(1.9, 3)
big, idb = cells(26, 16); small, ids = cells(230, 7)
crack = np.clip(big / 7, 0, 1); thin = np.clip(small / 3.5, 0, 1); keep = np.clip(fractal(2.0, 2) * .8 + .1, 0, 1); thin = 1 - (1 - thin) * keep
level = rng.random(26)[idb] * .5 + rng.random(230)[ids] * .16
h = .55 * gaussian_filter(level, 2.2, mode="wrap") + .10 * fractal(1.7, 4) + .035 * fractal(1.0, 24) + .30 * crack ** .5 + .10 * thin
pits = np.clip(fractal(.9, 40, 140) - 1.7, 0, 1.2); h -= .10 * gaussian_filter(pits, 1.2, mode="wrap")
h = gaussian_filter(h, .8, mode="wrap"); gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 5.5; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 5.5
lo, hi = np.percentile(h, (1, 99)); H = np.clip((h - lo) / (hi - lo), 0, 1); L = np.sqrt(gx * gx + gy * gy + 1)
im = np.stack([.5 - .5 * gx / L, .5 - .5 * gy / L, H, .3 + .7 * np.minimum(crack, .35 + .65 * thin)], 2); Image.fromarray((im * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(os.path.dirname(__file__), "..", "assets/textures/rock.png"))
