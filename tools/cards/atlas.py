"""One picture with the faces and the back of the Poker Bean's cards: python tools/cards/atlas.py
The faces are the "English pattern playing cards" from Wikimedia Commons, public domain (CC0), see CREDITS.md. The back is ours."""
import os
from PIL import Image, ImageDraw
H = os.path.dirname(os.path.abspath(__file__)); W, Q = 256, 384
NAMES = ["ace_of_spades", "king_of_hearts", "queen_of_hearts", "jack_of_spades", "10_of_diamonds", "ace_of_hearts"]
im = Image.new("RGB", (W * 4, Q * 2), "#fbf6ea")
for i, n in enumerate(NAMES):
    c = Image.open(os.path.join(H, n + ".png")).convert("RGBA"); a, b = c.size; k = 0.012
    c = c.crop((int(a * k), int(b * k), int(a * (1 - k)), int(b * (1 - k)))).resize((W * 3, Q * 3), Image.LANCZOS)
    if n.startswith("ace"):  # a pip that can be seen from the other side of a battlefield
        x, y = W * 3 // 2, Q * 3 // 2; pip = c.crop((x - 80, y - 110, x + 80, y + 110)).resize((432, 594), Image.LANCZOS); c.paste(pip, (x - 216, y - 297))
    c = c.resize((W, Q), Image.LANCZOS); im.paste(c, (i % 4 * W, i // 4 * Q), c)
b = Image.new("RGB", (W * 2, Q * 2), "#fbf6ea"); d = ImageDraw.Draw(b); d.rounded_rectangle((28, 28, W * 2 - 28, Q * 2 - 28), 26, "#b3262f")
for x in range(-20, 20):
    for y in range(-20, 40):
        cx, cy = x * 44 + (22 if y % 2 else 0) + W, y * 32 + 16
        if 52 < cx < W * 2 - 52 and 56 < cy < Q * 2 - 56: d.polygon([(cx, cy - 20), (cx + 14, cy), (cx, cy + 20), (cx - 14, cy)], "#e8555c")
d.rounded_rectangle((44, 44, W * 2 - 44, Q * 2 - 44), 16, outline="#fbf6ea", width=6); im.paste(b.resize((W, Q), Image.LANCZOS), (2 * W, Q))
im.save(os.path.join(H, "..", "..", "assets", "textures", "cards.png")); print(im.size)
