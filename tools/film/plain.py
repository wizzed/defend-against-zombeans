"""The evening without voices: only the game's own sound and music, the waiting cut out, a thank-you picture at the end.
With --phone also four parts of the finished film, each small enough to send to a phone (under 30 MB) and still sharp.
python tools/film/plain.py out.mp4 one_cut.mp4 two_cut.mp4 [--phone]"""
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); out, one, two = [a for a in sys.argv[1:] if not a.startswith("--")]; phone = "--phone" in sys.argv
KEEP = [(0, 0.0, 5.0), (0, 14.5, 460.4), (1, 1.0, 328.6), (1, 332.8, 341.5)]; CARD = 8.0; SPLIT = [190.0, 416.6, 612.0]; X = .35
def font(size):
    f = [os.path.join(d, n) for d, _, ns in os.walk(os.path.join(ROOT, "assets")) for n in ns if n.lower().endswith((".ttf", ".otf"))]; f.sort(key=lambda p: ("black" not in p.lower(), "bold" not in p.lower())); return ImageFont.truetype(f[0], size)
card = Image.open(os.path.join(ROOT, "marketing/steam/group_photo_3840x2160.png")).convert("RGB").resize((1920, 1080), Image.LANCZOS); T = "Thanks for watching!"; f = font(110); w = ImageDraw.Draw(card).textlength(T, font=f)
sh = Image.new("RGBA", card.size, (0, 0, 0, 0)); ImageDraw.Draw(sh).text(((1920 - w) / 2, 62), T, font=f, fill=(20, 12, 24, 255), stroke_width=16, stroke_fill=(20, 12, 24, 255)); card.paste(sh, (0, 8), sh.filter(ImageFilter.GaussianBlur(5))); ImageDraw.Draw(card).text(((1920 - w) / 2, 58), T, font=f, fill=(255, 245, 226), stroke_width=13, stroke_fill=(30, 19, 34))
png = out[:-4] + "_card.png"; card.save(png)
g = []; n = len(KEEP)
for k, (i, a, b) in enumerate(KEEP):
    g += ["[%d:v]trim=%.3f:%.3f,setpts=PTS-STARTPTS,settb=1/60,fps=60[v%d]" % (i, a, b, k), "[%d:a]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,aresample=48000[a%d]" % (i, a, b, k)]
g += ["[2:v]scale=1920:1080,format=yuv420p,setpts=PTS-STARTPTS,settb=1/60,fps=60[v%d]" % n, "[3:a]aresample=48000,aformat=channel_layouts=stereo,volume=-3dB,apad,atrim=0:%.2f[a%d]" % (CARD, n)]
t = 0.0; pv, pa = "v0", "a0"
for k in range(1, n + 1):
    x = X if k < n else 1.2; t += (KEEP[k - 1][2] - KEEP[k - 1][1]) - x
    g += ["[%s][v%d]xfade=transition=fade:duration=%.2f:offset=%.3f[V%d]" % (pv, k, x, t, k), "[%s][a%d]acrossfade=d=%.2f:c1=%s:c2=tri[A%d]" % (pa, k, x if k < n else 1.2, "tri" if k < n else "qsin", k)]; pv, pa = "V%d" % k, "A%d" % k
total = t + CARD
g += ["[%s]fade=t=in:st=0:d=0.4,fade=t=out:st=%.2f:d=0.9[p]" % (pv, total - 1.0), "[%s]apad,atrim=0:%.2f,volume=9.5dB,alimiter=limit=0.72:level=false:attack=3:release=90[m]" % (pa, total)]
print("%d:%02d" % divmod(round(total), 60), flush=True); ff = ["ffmpeg", "-v", "error", "-y"]
subprocess.run(ff + ["-i", one, "-i", two, "-loop", "1", "-t", str(CARD), "-i", png, "-i", os.path.join(ROOT, "assets/audio/ui/victory.wav"), "-filter_complex", ";".join(g), "-map", "[p]", "-map", "[m]", "-c:v", "h264_nvenc", "-preset", "p6", "-rc", "vbr", "-cq", "24", "-b:v", "0", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out], check=True)
if phone:
    jobs = []
    for k, (a, b) in enumerate(zip([0.0] + SPLIT, SPLIT + [total])):
        rate = int(28.2e6 * 8 / (b - a) / 1000 - 100); jobs.append(subprocess.Popen(ff + ["-ss", "%.2f" % a, "-t", "%.2f" % (b - a), "-i", out, "-vf", "fps=30,scale=960:540:flags=lanczos", "-c:v", "libx264", "-preset", "slow", "-b:v", "%dk" % rate, "-maxrate", "%dk" % (rate * 2), "-bufsize", "%dk" % (rate * 4), "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", "%s-part%d.mp4" % (out[:-4], k + 1)]))
    sys.exit(max(j.wait() for j in jobs))
