"""Puts the rendered Shambler on the siren-red enamel badge: assets/ui/icon.png and icon.ico"""
from PIL import Image, ImageDraw, ImageFilter
import math, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); S = 1024
bg = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(bg)
d.rounded_rectangle((20, 20, S - 20, S - 20), 210, fill="#241b22"); d.rounded_rectangle((52, 52, S - 52, S - 52), 182, fill="#fbf5ea"); d.rounded_rectangle((82, 82, S - 82, S - 82), 156, fill="#e8423a")
rays = Image.new("RGBA", (S, S), (0, 0, 0, 0)); r = ImageDraw.Draw(rays)
for k in range(12):
    a = k * math.pi / 6 + 0.1; r.polygon([(512, 560), (512 + 900 * math.cos(a), 560 + 900 * math.sin(a)), (512 + 900 * math.cos(a + .26), 560 + 900 * math.sin(a + .26))], fill="#ffc93c")
m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).rounded_rectangle((82, 82, S - 82, S - 82), 156, fill=255)
bg.paste(rays, (0, 0), Image.composite(rays.split()[3], Image.new("L", (S, S), 0), m))
z = Image.open(os.path.join(R, "shots", "icon_raw.png")).convert("RGBA").resize((900, 900), Image.LANCZOS)
lay = Image.new("RGBA", (S, S), (0, 0, 0, 0)); lay.paste(z, (62, 100), z); a = lay.split()[3]
ink = Image.composite(Image.new("RGBA", (S, S), "#241b22"), Image.new("RGBA", (S, S), (0, 0, 0, 0)), a.filter(ImageFilter.MaxFilter(27)))
top = Image.alpha_composite(ink, lay); clip = Image.new("L", (S, S), 0); c = ImageDraw.Draw(clip); c.rounded_rectangle((82, 82, S - 82, S - 82), 156, fill=255); c.rectangle((0, 0, S, 700), fill=255)
bg.alpha_composite(Image.composite(top, Image.new("RGBA", (S, S), (0, 0, 0, 0)), clip))
bg.resize((512, 512), Image.LANCZOS).save(os.path.join(R, "assets/ui/icon.png")); bg.save(os.path.join(R, "assets/ui/icon.ico"), sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
