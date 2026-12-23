"""Every interface picture with one word under it: python tools/ui/icon_sheet.py -> shots/icon_sheet.png"""
import os, glob
import numpy as np
from PIL import Image, ImageDraw, ImageFont
root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")); D = os.path.join(root, "assets/ui/glyphs")
W = {"bag": "Loot", "bean": "Player", "bean_down": "Down", "blob": "Bloater", "bolt": "Power", "boots": "Boots", "bounce": "Bounce", "cactus": "Thorns", "cat3": "Relay", "cat4": "Walls", "cat5": "Turrets", "cat6": "Soldiers", "cat7": "Drones", "cat8": "Wonders",
 "clock": "Time", "cor": "Cores", "crown": "Record", "cryomine": "Freezer", "decoy": "Decoy", "energy": "Lasers", "flag": "Border", "flake": "Ice", "flame": "Fire", "flare": "Flare", "frag": "Grenade", "gear": "Settings", "gloves": "Gloves", "hammer": "Build", "heart": "Health",
 "heavy": "Launcher", "horn": "Siren", "horn_off": "Silent", "horns": "Boss", "house": "Town", "hrt": "Hearts", "leaf": "Talents", "lock": "Locked", "magnet": "Magnet", "nails": "Pierce", "orbital": "Beam", "play": "Play", "pop": "Explode", "portal": "Portal", "rifle": "Rifles",
 "sale": "Discount", "scr": "Scrap", "seed": "Seeds", "shell": "Shells", "shield": "Armor", "shock": "Fire + ice", "shotgun": "Shotguns", "sidearm": "Pistols", "skull": "Kills", "smg": "Fast guns", "sock": "Slow", "spikes": "Traps", "spray": "Sprayers", "spring": "Jump", "star": "Boon",
 "steam": "Steam", "sun": "Dawn", "target": "Aim", "thorns": "Roses", "usd": "Gold", "gamepad": "Controller", "screen": "Video", "keyboard": "Controls", "vest": "Vest", "warn": "Danger", "wrench": "Repair", "zed": "Zombean"}
names = sorted((n for n in (os.path.basename(p)[:-4] for p in glob.glob(D + "/*.png")) if not n.endswith("_t")), key=lambda n: W.get(n, n)); f = ImageFont.truetype(sorted(glob.glob(os.path.join(root, "assets/ui/fonts/*lack*.ttf")) + glob.glob(os.path.join(root, "assets/ui/fonts/*.ttf")))[0], 25)
C = 10; X, Y = 160, 186; im = Image.new("RGB", (C * X, (len(names) + C - 1) // C * Y), (58, 42, 53)); d = ImageDraw.Draw(im)
for i, n in enumerate(names):
    x, y = i % C * X, i // C * Y; d.rounded_rectangle((x + 5, y + 5, x + X - 5, y + Y - 5), 18, fill=(251, 245, 234) if n in ("gear", "horn", "leaf", "crown", "heart", "play") else (87, 66, 80))
    for k in ([n + "_t"] if os.path.exists(f"{D}/{n}_t.png") else []) + [n]:
        a = Image.open(f"{D}/{k}.png").resize((130, 130), Image.LANCZOS)
        if k.endswith("_t"): q = np.asarray(a, float).copy(); q[..., :3] *= np.array({"star": (255, 201, 60), "bean": (243, 207, 158), "bean_down": (243, 207, 158)}.get(n, (143, 209, 79))) / 255 * 1.18; a = Image.fromarray(np.clip(q, 0, 255).astype("uint8"), "RGBA")
        im.paste(a, (x + 15, y + 10), a)
    d.text((x + X / 2, y + 156), W.get(n, n), font=f, fill=(26, 17, 23) if n in ("gear", "horn", "leaf", "crown", "heart", "play") else (251, 245, 234), anchor="mm")
im.save(os.path.join(root, "shots/icon_sheet.png")); print(len(names), [n for n in names if n not in W])
