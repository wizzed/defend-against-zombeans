"""Ink line around the renders of tools/blender/ui_icons.py: python tools/ui/finish_icons.py <render dir> [sheet.png] -> assets/ui/glyphs/*.png"""
import sys, os, glob
import numpy as np
from PIL import Image, ImageFilter
SRC = sys.argv[1]; ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); OUT = os.path.join(ROOT, "assets", "ui", "glyphs"); os.makedirs(OUT, exist_ok=True)
INK = np.array([26, 17, 23], float) / 255; SIZE = 256; LINE = 15
def load(p): return np.asarray(Image.open(p).convert("RGBA"), float) / 255
def grow(a, r):
    """Alpha grown by r pixels with a round pen."""
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")); n = 0
    while n < r: im = im.filter(ImageFilter.MaxFilter(3)) if n % 2 else im.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.9)); n += 1
    b = np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)), float) / 255; return np.clip((b - 0.35) / 0.3, 0, 1)
def over(top, line):
    a = top[..., 3:4]; l = line[..., None] * (1 - a); al = a + l; rgb = np.where(al > 0, (top[..., :3] * a + INK * l) / np.maximum(al, 1e-6), INK); return np.concatenate([rgb, al], 2)
def pop(px):
    """A touch more color and light than the render."""
    c = px[..., :3]; g = c.mean(2, keepdims=True); px = px.copy(); px[..., :3] = np.clip((g + (c - g) * 1.16) ** 0.96, 0, 1); return px
def save(px, n): Image.fromarray((np.clip(px, 0, 1) * 255 + 0.5).astype("uint8"), "RGBA").resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(OUT, n + ".png"), optimize=True)
names = sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(SRC, "*.png")))
for n in names:
    if n.endswith("_all") or n.endswith("_t"): continue
    px = load(os.path.join(SRC, n + ".png")); t = os.path.join(SRC, n + "_t.png")
    if os.path.exists(t):
        b = load(t); whole = load(os.path.join(SRC, n + "_all.png"))[..., 3]; save(over(b, grow(whole, LINE)), n + "_t"); save(px, n)
    else: px = pop(px); save(over(px, grow(px[..., 3], LINE)), n)
if len(sys.argv) > 2:
    fs = [n for n in names if not n.endswith(("_t", "_all"))]; W = 10; im = Image.new("RGB", (W * 150, (len(fs) + W - 1) // W * 150), (58, 42, 53))
    for i, n in enumerate(fs):
        x, y = i % W * 150, i // W * 150
        if (i // W + i) % 2: im.paste((251, 245, 234), (x, y, x + 150, y + 150))
        for k in ([n + "_t"] if n + "_t" in names else []) + [n]:
            a = Image.open(os.path.join(OUT, k + ".png")).resize((140, 140), Image.LANCZOS)
            if k.endswith("_t"): q = np.asarray(a, float).copy(); q[..., :3] *= np.array([143, 209, 79]) / 255 * 1.18; a = Image.fromarray(np.clip(q, 0, 255).astype("uint8"), "RGBA")
            im.paste(a, (x + 5, y + 5), a)
    im.save(sys.argv[2])
print(len(names))
