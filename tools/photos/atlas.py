"""One sheet with the ten pictures on the villagers' houses: python tools/photos/atlas.py <folder with the renders of photos.py>
Order: friends, ball, building, dinner, ride, selfie, quarrel, goodbye, gate, hell. The selfie is the group photo of the Steam page."""
import os, sys, random
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageChops
H = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); W, Q = 512, 384; NAMES = "friends ball building dinner ride selfie quarrel goodbye gate hell".split(); rnd = random.Random(4)
out = Image.new("RGB", (W * 5, Q * 2))
for i, n in enumerate(NAMES):
    if n == "selfie": a = Image.open(H + "/marketing/steam/group_photo_3840x2160.png").convert("RGB"); w, h = a.size; k = h * 4 // 3; a = a.crop(((w - k) // 2, 0, (w + k) // 2, h))
    else: a = Image.open("%s/%s.png" % (sys.argv[1], n)).convert("RGB")
    a = a.resize((W * 2, Q * 2), Image.LANCZOS); a = ImageEnhance.Color(a).enhance(1.12); a = ImageEnhance.Contrast(a).enhance(1.06)
    v = Image.new("L", a.size, 0); ImageDraw.Draw(v).ellipse((-W * .35, -Q * .35, W * 2.35, Q * 2.35), fill=255); a = Image.composite(a, ImageEnhance.Brightness(a).enhance(.62), v.filter(ImageFilter.GaussianBlur(110)))
    if n == "quarrel":   # torn down the middle and taped together again
        d = ImageDraw.Draw(a); pts = [(W + rnd.randint(-46, 46), y) for y in range(-20, Q * 2 + 60, 58)]; right = a.crop((0, 0) + a.size); m = Image.new("L", a.size, 0); ImageDraw.Draw(m).polygon(pts + [(W * 2, Q * 2 + 60), (W * 2, -20)], fill=255)
        a.paste(ImageChops.offset(right, 10, 16), (0, 0), m); d = ImageDraw.Draw(a); d.line(pts, fill="#fffaf0", width=17, joint="curve"); d.line([(x + 6, y) for x, y in pts], fill="#8d8276", width=4, joint="curve")
        for x, y, s in ((W - 10, 150, -8), (W + 14, 610, 7)): d.polygon([(x - 105, y - 24 + s), (x + 105, y - 24 - s), (x + 105, y + 24 - s), (x - 105, y + 24 + s)], fill="#efe3b0")
    out.paste(a.resize((W, Q), Image.LANCZOS), (i % 5 * W, i // 5 * Q))
out.save(H + "/assets/textures/photos.png"); print(out.size)
