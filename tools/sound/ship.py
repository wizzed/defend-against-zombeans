"""Puts the finished sounds of build/sound/out into the game: python tools/sound/ship.py [--dry]
Every family that is there replaces the old one completely, so no old take stays in the draw.
The siren goes in as plain files at 24 kHz: up to four horns play five stems each at once, and unpacking ogg twenty times over would heat a laptop.
Nothing above 12 kHz is in there anyway."""
import glob, json, os, re, shutil, subprocess, sys
import numpy as np
from desk import OUT, TARGETS, family
HERE = os.path.dirname(os.path.abspath(__file__)); GAME = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "audio")); dry = "--dry" in sys.argv
new = {}
for p in glob.glob(OUT + "/*/*.*"): new.setdefault((TARGETS[family(os.path.splitext(os.path.basename(p))[0])]["dir"], family(os.path.splitext(os.path.basename(p))[0])), []).append(p)
gone = put = 0
for (d, f), files in sorted(new.items()):
    for old in glob.glob(os.path.join(GAME, d, f + "*.*")):
        stem = os.path.basename(old).split(".")[0]
        if stem == f or re.fullmatch(re.escape(f) + r"_\d+", stem) and stem not in TARGETS:
            gone += 1
            if not dry: os.remove(old)
    for p in files:
        put += 1
        if dry: continue
        if d == "siren" and p.endswith(".ogg"):
            to = os.path.join(GAME, d, f + ".wav"); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", p, "-ar", "24000", "-ac", "1", "-c:a", "pcm_s16le", to], check=True)
            n = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=duration_ts", "-of", "csv=p=0", to], capture_output=True, text=True).stdout.strip().strip(",")); assert n == 64 * 24000, (f, n)
        else: shutil.copyfile(p, os.path.join(GAME, d, os.path.basename(p)))
left = sorted({(os.path.basename(os.path.dirname(p)), family(os.path.basename(p).split(".")[0])) for p in glob.glob(GAME + "/*/*") if p.endswith((".wav", ".ogg"))} - set(new))
print("%d families, %d files in, %d old ones out. Still old: %s" % (len(new), put, gone, " ".join("/".join(x) for x in left) or "none"))
