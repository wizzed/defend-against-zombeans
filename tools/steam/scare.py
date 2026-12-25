"""Makes the six Steam pictures that sell the game, the Zombean that jumped on the screen, with one command:
  python tools/steam/scare.py [samples] [out folder]        (from anywhere; needs Pillow and Blender 5.2, about a minute)
Renders with scare_scene.py into shots/scare/, then puts the title on (the logo of cut.py, marketing/steam/library_logo_1280.png)
and cuts the sizes. "cut" instead of a number only cuts again. The other pictures in marketing/steam come from buddies.py and cut.py;
cut.py writes these six names too, so run this one after it.
Sizes: https://partner.steamgames.com/doc/store/assets . Check them there before uploading, they change."""
import sys, os, subprocess
from PIL import Image, ImageEnhance, ImageFilter, ImageDraw, ImageChops
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); WORK = f"{ROOT}/shots/scare/render"; HOW = sys.argv[1] if len(sys.argv) > 1 else "256"; OUT = sys.argv[2] if len(sys.argv) > 2 else f"{ROOT}/marketing/steam"
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"); os.makedirs(WORK, exist_ok=True); os.makedirs(OUT, exist_ok=True)
if HOW != "cut":
    log = subprocess.run([BLENDER, "-b", "--factory-startup", "-t", "6", "-P", f"{ROOT}/tools/steam/scare_scene.py", "--", ROOT, WORK, "all", HOW], stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace"); done = log.stdout.count("SHOT ")
    if done != 5: sys.exit(f"Blender made {done} of 5 pictures\n" + log.stdout[-3000:] + log.stderr[-3000:])
L = Image.open(f"{ROOT}/marketing/steam/library_logo_1280.png").convert("RGBA"); L = L.crop(L.getbbox())

def base(n, w, h, face, dark):
    """face: middle of the light (share of width, height). dark: how black the corners get."""
    a = Image.open(f"{WORK}/{n}.png").convert("RGB").resize((w, h), Image.LANCZOS); a = ImageEnhance.Color(ImageEnhance.Contrast(a).enhance(1.10)).enhance(1.10)
    g = Image.new("L", (w, h), 0); d = ImageDraw.Draw(g)  # the shine of the glass, two slanted bands
    for x0, x1 in ((.60, .73), (.76, .79)): d.polygon([(w * x0 + h * .30, 0), (w * x1 + h * .30, 0), (w * x1 - h * .30, h), (w * x0 - h * .30, h)], fill=20)
    a = ImageChops.screen(a, Image.merge("RGB", [g.filter(ImageFilter.GaussianBlur(w / 500))] * 3)); m = Image.new("L", (w, h), 0); rx, ry = max(w, h) * .50, max(w, h) * .46; ImageDraw.Draw(m).ellipse((w * face[0] - rx, h * face[1] - ry, w * face[0] + rx, h * face[1] + ry), fill=255); m = m.filter(ImageFilter.GaussianBlur(max(w, h) * .13))
    return Image.composite(a, Image.blend(a, Image.new("RGB", a.size, (8, 3, 20)), dark), m)
def title(a, wide, x, y, shade=.55):
    """wide: share of the picture's width; x, y: its middle. shade: darkness behind the letters, so they stand off the green."""
    w = round(a.width * wide); l = L.resize((w, round(w * L.height / L.width)), Image.LANCZOS); l = l.filter(ImageFilter.UnsharpMask(1, 60, 0)); at = (round(a.width * x - w / 2), round(a.height * y - l.height / 2)); a = a.convert("RGBA"); al = l.split()[3]
    for blur, drop, k in ((w / 16, 0, shade), (w / 80, w // 80, .85)):
        s = Image.new("L", a.size); s.paste(al, (at[0], at[1] + int(drop))); s = s.filter(ImageFilter.GaussianBlur(blur)); s = s.point(lambda v: min(255, int(v * k * (1.5 if blur > 20 else 1)))); c = Image.new("RGBA", a.size, (8, 3, 18, 0)); c.putalpha(s); a = Image.alpha_composite(a, c)
    a.alpha_composite(l, at); return a.convert("RGB")
def save(a, n): a.save(f"{OUT}/{n}.png", optimize=True); print("SIZE", n, a.size)
h = title(base("head", 920, 430, (.68, .52), .60), .515, .275, .735)
save(h, "store_header_920x430"); save(h, "library_header_920x430")
save(title(base("small", 462, 174, (.72, .52), .60), .575, .305, .66), "store_small_462x174")
save(title(base("main", 1232, 706, (.655, .46), .60), .56, .30, .80), "store_main_1232x706")
save(title(base("vert", 748, 896, (.50, .40), .60), .90, .5, .835), "store_vertical_748x896")
save(title(base("lib", 600, 900, (.50, .38), .60), .93, .5, .825), "library_capsule_600x900")
