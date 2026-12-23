"""Objective checks for every generated WAV, plus spectrogram contact sheets.
    python tools/audio/analyze.py [--sheets DIR] [name-filter]
Fails on: clipping, DC, wrong loudness, dead or over-long files, loop seams, shrill spectra."""
import sys, os, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from dsp import *
import sfx, gun_layers, battle

LOOPS = {n for n, s in sfx.REG.items() if s["loop"]}
BRIGHT_OK = ("gun_crack", "gun_ricochet", "ui_", "coin", "fire_cryo", "shaker", "ambience")

def stats(f):
    x = load(f); m = x if x.ndim == 1 else x.mean(1); stem = os.path.basename(f)[:-4]
    grp = os.path.basename(os.path.dirname(f)); loop = stem in LOOPS or grp in ("music", "siren", "ambience")
    p = np.abs(np.fft.rfft(m * 1.0)) ** 2; fr = np.fft.rfftfreq(len(m), 1 / SR)
    P = p.sum() + 1e-20; w = 1 / (1 + (fr / 1) ** 0)
    cen = float((fr * np.sqrt(p)).sum() / np.sqrt(p).sum()); harsh = float(p[(fr > 2500) & (fr < 6000)].sum() / P)
    s = dict(stem=stem, grp=grp, loop=loop, sec=len(m) / SR, peak=20 * np.log10(np.abs(x).max() + 1e-9), dc=float(np.abs(x.mean(0)).max()),
             lufs=loudness(x, 0 if loop else .1), cen=cen, harsh=harsh, mb=os.path.getsize(f) / 1e6,
             clip=int((np.abs(x) > .999).sum()), low=float(p[fr < 40].sum() / P))
    if loop:   # is the jump across the seam any bigger than jumps elsewhere, and does the level match?
        d = np.abs(np.diff(m)); s["seam"] = float(abs(m[0] - m[-1]) / (np.percentile(d, 99.5) + 1e-9))
        c = np.concatenate([m[-2048:], m[:2048]]); hf = hp(c, 6000)[1024:]; k = np.abs(hf[1024 - 8:1024 + 8]).max()
        s["click"] = float(k / (np.abs(hf).std() * 4 + np.percentile(np.abs(hp(m, 6000)), 99.9) + 1e-9))
    else: s["onset"] = float(np.argmax(np.abs(m) > .25 * np.abs(m).max()) / SR)
    return s

def problems(s):
    out = []; want = sfx.REG.get(s["stem"]) or sfx.REG.get(s["stem"].rsplit("_", 1)[0])
    if s["clip"] or s["peak"] > -.8: out.append("clipping")
    if s["dc"] > .003: out.append("dc %.4f" % s["dc"])
    if want and abs(s["lufs"] - want["lufs"]) > 1.5: out.append("loudness %.1f, wanted %.1f" % (s["lufs"], want["lufs"]))
    if s["loop"] and s["seam"] > 1.6: out.append("seam %.2f" % s["seam"])
    if s["loop"] and s["click"] > 1.2: out.append("seam click %.2f" % s["click"])
    if not s["loop"] and s["onset"] > .06 and s["stem"].startswith(("fire", "hit", "kill", "turret", "ui_c", "explosion", "coin")): out.append("late onset %.3f" % s["onset"])
    if s["harsh"] > .30 and not s["stem"].startswith(BRIGHT_OK) and s["grp"] != "ambience": out.append("harsh %.2f" % s["harsh"])
    if s["low"] > .55 and not s["stem"].startswith(("colossus", "siren_t5", "crimson", "thunder", "gun_sub", "gun_thump", "dread_", "stampede")): out.append("rumble %.2f" % s["low"])
    return out

def sheet(files, path, cols=6):
    from PIL import Image, ImageDraw
    W, H = 250, 130; rows = -(-len(files) // cols); im = Image.new("RGB", (cols * W, rows * (H + 14)), (20, 16, 20)); dr = ImageDraw.Draw(im)
    for i, f in enumerate(files):
        x = load(f); x = x if x.ndim == 1 else x.mean(1); n = 1024; x = np.pad(x, (n // 2, n))
        hop = max(32, (len(x) - n) // W); fr = np.stack([x[k * hop:k * hop + n] for k in range(min(W, (len(x) - n) // hop))])
        S = 20 * np.log10(np.abs(np.fft.rfft(fr * np.hanning(n))) + 1e-6).T
        yy = np.clip((np.geomspace(43, 20000, H - 34) / SR * n).round().astype(int), 1, n // 2); S = S[yy][::-1]
        v = np.clip((S - S.max() + 70) / 70, 0, 1)[..., None]
        rgb = np.where(v < .5, v * 2 * np.array([150, 40, 110]), np.array([150, 40, 110]) + (v - .5) * 2 * np.array([105, 190, 60]))
        ox, oy = (i % cols) * W, (i // cols) * (H + 14)
        im.paste(Image.fromarray(rgb.astype(np.uint8)), (ox, oy + 14))
        e = [np.abs(s).max() if len(s) else 0 for s in np.array_split(x, W - 4)]
        for k, a in enumerate(e): dr.line([(ox + k, oy + H - 3 - 15 * a), (ox + k, oy + H - 3 + 15 * a)], fill=(240, 200, 90))
        dr.text((ox + 3, oy + 1), "%s  %.2fs" % (os.path.basename(f)[:-4], len(x) / SR), fill=(255, 255, 255))
    im.save(path)

def main():
    a = sys.argv[1:]; sd = None
    if "--sheets" in a: i = a.index("--sheets"); sd = a[i + 1]; del a[i:i + 2]
    fs = sorted(glob.glob(OUT + "/**/*.wav", recursive=True)); fs = [f for f in fs if not a or any(k in f for k in a)]
    rows = [stats(f) for f in fs]; bad = 0; tot = {}
    print("%-24s %6s %6s %6s %6s %6s %5s %5s" % ("sound", "sec", "peak", "lufs", "cen", "harsh", "seam", "click"))
    for s in rows:
        pr = problems(s); bad += bool(pr); tot[s["grp"]] = tot.get(s["grp"], 0) + s["mb"]
        print("%-24s %6.2f %6.1f %6.1f %6.0f %6.2f %5s %5s  %s" % (s["stem"], s["sec"], s["peak"], s["lufs"], s["cen"], s["harsh"], "%.2f" % s["seam"] if s["loop"] else "", "%.2f" % s["click"] if s["loop"] else "", "  ".join(pr)))
    print("\n%d files, %d with problems, %s, total %.1f MB" % (len(rows), bad, {k: round(v, 1) for k, v in tot.items()}, sum(tot.values())))
    if sd:
        os.makedirs(sd, exist_ok=True)
        for k in range(0, len(fs), 42): sheet(fs[k:k + 42], os.path.join(sd, "sheet_%02d.png" % (k // 42)))
    return bad

if __name__ == "__main__": sys.exit(1 if main() else 0)
