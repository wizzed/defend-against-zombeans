"""Puts the title on the renders of buddies.py and cuts every size Steam asks for: python tools/steam/cut.py <renders> <big title.png> <out>
Sizes: https://partner.steamgames.com/doc/store/assets . Check them there before uploading, they change."""
import sys, os
from PIL import Image, ImageEnhance, ImageFilter
SRC, TITLE, OUT = sys.argv[1:4]; os.makedirs(OUT, exist_ok=True); L = Image.open(TITLE); L = L.crop(L.getbbox())
def base(n, w, h):
    a = Image.open(f"{SRC}/{n}.png").convert("RGB"); a = a.resize((w, h), Image.LANCZOS) if a.size != (w, h) else a
    return ImageEnhance.Color(ImageEnhance.Contrast(a).enhance(1.07)).enhance(1.10)
def title(a, wide, x, y):
    """wide: share of the picture's width; x, y: its middle."""
    w = round(a.width * wide); l = L.resize((w, round(w * L.height / L.width)), Image.LANCZOS); at = (round(a.width * x - w / 2), round(a.height * y - l.height / 2))
    sh = Image.new("RGBA", a.size); sh.paste((20, 10, 25, 150), (at[0], at[1] + max(2, w // 90)), l.split()[3]); a = Image.alpha_composite(a.convert("RGBA"), sh.filter(ImageFilter.GaussianBlur(w / 70)))
    a.alpha_composite(l, at); return a.convert("RGB")
def save(a, n): a.save(f"{OUT}/{n}.png", optimize=True); print("SIZE", n, a.size)
save(title(base("head", 920, 430), .47, .5, .84), "store_header_920x430")
save(title(base("head", 920, 430), .47, .5, .84), "library_header_920x430")
save(title(base("small", 462, 174), .66, .345, .5), "store_small_462x174")
save(title(base("main", 1232, 706), .54, .5, .805), "store_main_1232x706")
save(title(base("vert", 748, 896), .84, .5, .84), "store_vertical_748x896")
save(title(base("lib", 600, 900), .90, .5, .85), "library_capsule_600x900")
save(base("hero", 3840, 1240), "library_hero_3840x1240")
l = L.resize((1280, round(1280 * L.height / L.width)), Image.LANCZOS); save(l, "library_logo_1280")
k = base("key", 3840, 2160); save(k, "group_photo_3840x2160")
b = base("key", 1438, 810).filter(ImageFilter.GaussianBlur(9)); save(Image.blend(b, Image.new("RGB", b.size, (28, 18, 40)), .62), "store_background_1438x810")
