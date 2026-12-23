"""A specimen of the game's typeface: python tools/ui/font_sheet.py  ->  shots/font_sheet.png"""
import os
from PIL import Image, ImageDraw, ImageFont
root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
F = lambda w, s: ImageFont.truetype(os.path.join(root, "assets/ui/fonts/tinbean_%s.ttf" % w), s)
INK, CREAM, GOLD, RED, DIM = "#1d1420", "#fbf5ea", "#ffc53d", "#f0453a", "#b9a9b4"
im = Image.new("RGB", (1800, 1500), INK); d = ImageDraw.Draw(im)
rows = [("Tin Bean Black", "bold", 34, DIM), ("ABCDEFGHIJKLM", "black", 142, CREAM), ("NOPQRSTUVWXYZ", "black", 142, CREAM), ("abcdefghijklmnopqrstuvwxyz", "black", 92, GOLD), ("0123456789  $ % & ! ? + - . , : /", "black", 84, RED),
    ("Tin Bean Bold", "bold", 34, DIM), ("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "bold", 92, CREAM), ("abcdefghijklmnopqrstuvwxyz", "bold", 92, GOLD), ("0123456789  $ % & ! ? + - . , : /", "bold", 84, RED)]
y = 60
for t, w, s, c in rows:
    f = F(w, s); x0, _, x1, _ = d.textbbox((0, 0), t, font=f)
    if x1 - x0 > 1680: f = F(w, int(s * 1680 / (x1 - x0)))
    d.text((60, y), t, font=f, fill=c); y += int(f.size * 1.32) + (0 if s > 40 else 6)
    if t.startswith("0") and w == "black": y += 40
d.text((60, y + 30), "DEFEND AGAINST ZOMBEANS", font=F("black", 120), fill=GOLD, stroke_width=10, stroke_fill=RED)
im = im.crop((0, 0, 1800, min(1500, y + 230))); im.save(os.path.join(root, "shots/font_sheet.png")); print(im.size)
