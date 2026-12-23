"""Cuts the trailer on the music's beat. python edit.py <out.mp4>   (footage beside it, project path below)"""
import os, subprocess, sys, wave, numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFont
R = "C:/Users/user/Project/one-million-zombies/"; H = os.path.dirname(os.path.abspath(__file__)).replace("\\", "/") + "/"; OUT = sys.argv[1]
INK, CREAM, RED, GOLD = (32, 22, 34), (255, 245, 222), (232, 66, 58), (255, 201, 60)
F = lambda s: ImageFont.truetype(R + "assets/ui/fonts/tinbean_black.ttf", s)
BAR = "191015"
A, B, C = 3.2, 8 / 3, 2.0                       # one bar at 75, 90 and 120 beats a minute
# take, in-point, length, caption, how loud its own sound is
CUTS = eval(open(H + "cuts.txt").read())

def caption(i, t):
    s = 2; f = F(74 * s); w = int(f.getlength(t)) + 130 * s; h = 138 * s; im = Image.new("RGBA", (w + 60 * s, h + 70 * s)); d = ImageDraw.Draw(im); x, y = 30 * s, 25 * s
    d.rounded_rectangle((x - 9 * s, y - 9 * s, x + w + 9 * s, y + h + 21 * s), 40 * s, fill=INK); d.rounded_rectangle((x, y + 8 * s, x + w, y + h + 12 * s), 32 * s, fill=tuple(int(c * .72) for c in RED))
    d.rounded_rectangle((x, y, x + w, y + h), 32 * s, fill=RED); d.rounded_rectangle((x + 11 * s, y + 11 * s, x + w - 11 * s, y + h - 11 * s), 23 * s, outline=CREAM, width=4 * s)
    d.text((x + w / 2, y + h / 2 + 5 * s), t, font=f, fill=INK, anchor="mm", stroke_width=6 * s, stroke_fill=INK); d.text((x + w / 2, y + h / 2), t, font=f, fill=CREAM, anchor="mm")
    im = im.rotate(1.2 if i % 2 else -1.2, Image.BICUBIC, expand=True); im = im.resize((im.width // s, im.height // s), Image.LANCZOS); p = H + "cap%02d.png" % i; im.save(p); return p

def seg(a):
    i, (take, at, ln, text, vol) = a; n = round(ln * 60); o = H + "seg%02d.mkv" % i; cmd = ["ffmpeg", "-v", "error", "-y", "-ss", str(at), "-i", H + "hd_" + take + ".avi"]
    if text:
        cmd += ["-loop", "1", "-framerate", "60", "-i", caption(i, text)]
        # In with a small bounce, out by dropping.
        off = ln + 1 if take == "title" else min(ln - .25, 2.45)
        yy = "H-h-150+if(lt(t,0.35),(1-t/0.35)*(1-t/0.35)*340-sin(t/0.35*PI)*22,if(gt(t,%f),(t-%f)*(t-%f)*5200,0))" % ((off,) * 3)
        fc = "[0:v]setpts=PTS-STARTPTS,fps=60,format=yuv444p[v];[1:v]format=rgba[c];[v][c]overlay=x=(W-w)/2:y='%s':eval=frame:shortest=0,format=yuv420p[o]" % yy
    else:
        skip = take in ("hulk", "minis", "brood") or (take == "boss" and at < 17)     # "Any key skips" goes under a piece of the same black bar.
        fc = "[0:v]setpts=PTS-STARTPTS,fps=60,format=yuv420p" + (",split[x][y];[y]crop=420:104:0:976[z];[x][z]overlay=1500:976[o]" if skip else "[o]")
    cmd += ["-filter_complex", fc + ";[0:a]asetpts=PTS-STARTPTS,volume=%f,afade=t=in:d=0.03,afade=t=out:st=%f:d=0.06,aresample=48000[a]" % (vol, ln - .06), "-map", "[o]", "-map", "[a]", "-frames:v", str(n), "-t", str(n / 60), "-c:v", "libx264", "-crf", "12", "-preset", "veryfast", "-threads", "3", "-c:a", "pcm_s16le", o]
    subprocess.run(cmd, check=True); return o

def load(n):
    w = wave.open(R + "assets/audio/music/music_%s.wav" % n); return np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, 2).astype(np.float32) / 32768
def loop(names, ln, at=0.0):
    k = int(ln * 44100); out = np.zeros((k, 2), np.float32); s = int(at * 44100)
    for n in names: m = load(n); out += m[(np.arange(k) + s) % len(m)]
    f = 600; out[:f] *= np.linspace(0, 1, f)[:, None]; out[-f:] *= np.linspace(1, 0, f)[:, None]; return out

with ThreadPoolExecutor(3) as ex: segs = list(ex.map(seg, enumerate(CUTS)))
total = sum(round(c[2] * 60) for c in CUTS) / 60; print("length", round(total, 2))
music = eval(open(H + "music.txt").read()); m = np.concatenate([loop(n, l, a) * g for n, l, a, g in music]); fade = int(1.6 * 44100); m[-fade:] *= np.linspace(1, 0, fade)[:, None]
w = wave.open(H + "music.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100); w.writeframes((np.clip(m, -1, 1) * 32767).astype(np.int16).tobytes()); w.close(); print("music", round(len(m) / 44100, 2))
open(H + "list.txt", "w").write("".join("file '%s'\n" % s for s in segs))
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", H + "list.txt", "-i", H + "music.wav", "-filter_complex", "[0:v]fade=t=in:d=0.5,fade=t=out:st=%f:d=0.8[v];[1:a]aresample=48000[m];[0:a][m]amix=inputs=2:normalize=0,loudnorm=I=-15:TP=-1.5:LRA=11,aresample=48000[a]" % (total - .8), "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-crf", "20", "-maxrate", "18M", "-bufsize", "36M", "-preset", "fast", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", OUT], check=True)
