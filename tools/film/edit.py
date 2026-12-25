"""From the raw film to the film people see: waiting is cut out, the long middle runs fast.
python tools/film/edit.py <film.ogv> <film.json> <out.mp4> [--small]     also writes <out>.json: all events with their time in the finished film.
Cuts come from the log itself: loading, a repeat of the same knockdown, the middle between 'lapse' and 'lapse_over'."""
import json, subprocess, sys
film, log, out = [a for a in sys.argv[1:] if not a.startswith("--")][:3]; small = "--small" in sys.argv
ev = json.load(open(log, encoding="utf-8")); LAPSE = 50.0
def when(e, k=0): t = [x["t"] for x in ev if x["e"] == e]; return t[k] if len(t) > k else None
end = when("end") or ev[-1]["t"]; cuts = []; start = 1.0
for a in json.loads(next((x[7:] for x in sys.argv if x.startswith("--cuts=")), "[]")): cuts.append((a[0], a[1], None))
la, lb = when("lapse"), when("lapse_over")
if la and lb: cuts.append((la + 1.0, lb - .5, (lb - la - 1.5) / LAPSE))
# While the hall burns, the third and later time on the ground is the same joke again.
fell = [x["t"] for x in ev if x["e"] == "fell"]
if fell:
    d = [x["t"] for x in ev if x["e"] == "down" and fell[0] - 90 < x["t"] < fell[0] - 12]
    for q in d[2:]: u = next((x["t"] for x in ev if x["e"] == "up" and x["t"] > q), None); cuts += [(q + 1.6, u - .3, None)] if u and u < fell[0] - 6 else []
cuts.sort(); parts = []; t = start
for a, b, sp in cuts:
    if a < t: continue
    parts.append((t, a, 1.0)); parts += [(a, b, sp)] if sp else []; t = b
parts.append((t, end, 1.0))
def new(q):
    o = 0.0
    for a, b, sp in parts:
        if q < a: return None
        if q <= b: return o + (q - a) / sp
        o += (b - a) / sp
    return None
json.dump([dict(x, t=round(new(x["t"]), 2), raw=x["t"]) for x in ev if new(x["t"]) is not None], open(out[:-4] + ".json", "w"))
total = sum((b - a) / sp for a, b, sp in parts); print("%.0f s raw, %.0f s cut: %s" % (end, total, " ".join("%.0f-%.0f%s" % (a, b, "" if sp == 1 else " x%.1f" % sp) for a, b, sp in parts)))
if "--dry" in sys.argv: sys.exit()
# One ffmpeg per part: seeking is quick, and a long filter graph would keep everything in memory.
import os, tempfile
from concurrent.futures import ThreadPoolExecutor
tmp = tempfile.mkdtemp(dir=os.path.dirname(os.path.abspath(out))); size = "scale=960:540" if small else "scale=1920:1080"; fps = "30" if small else "60"
def one(k):
    a, b, sp = parts[k]; L = (b - a) / sp; p = "%s/%03d.mkv" % (tmp, k); v = "setpts=(PTS-STARTPTS)/%.5f,fps=%s,%s:flags=lanczos,format=yuv420p" % (sp, fps, size)
    if sp != 1: v = "setpts=(PTS-STARTPTS)/%.5f,tmix=frames=3,fps=%s,%s,format=yuv420p" % (sp, fps, size)
    n = round(L * int(fps)); L = n / int(fps); au = "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:d=0.05,apad,atrim=0:%.5f,afade=t=out:st=%.5f:d=0.05" % (L, L - .05)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", "%.3f" % a, "-t", "%.3f" % (b - a), "-i", film, "-ss", "%.3f" % a, "-t", "%.3f" % L, "-i", film, "-map", "0:v", "-map", "1:a", "-vf", v, "-af", au, "-frames:v", str(n), "-c:v", "h264_nvenc", "-preset", "p4", "-rc", "vbr", "-cq", "18", "-b:v", "0", "-c:a", "pcm_s16le", p], check=True); return p
with ThreadPoolExecutor(2) as ex: files = list(ex.map(one, range(len(parts))))
open(tmp + "/l.txt", "w").write("".join("file '%s'\n" % os.path.basename(f) for f in files))
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-i", tmp + "/l.txt", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", out], check=True)
for f in files + [tmp + "/l.txt"]: os.remove(f)
os.rmdir(tmp)
