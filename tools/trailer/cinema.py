"""The cinematic trailer: footage without HUD, words on black, cut on the music's beat.  python cinema.py <out.mp4>
Footage (hd_<take>.avi, see scripts/tests/view_cinema.gd and view_trailer.gd) lies in FOOTAGE, by default beside this file."""
import os, subprocess, sys, wave, numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
H = os.environ.get("FOOTAGE", os.path.dirname(os.path.abspath(__file__))).replace("\\", "/") + "/"; R = os.environ.get("GAME", os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))).replace("\\", "/") + "/"; OUT = sys.argv[1]
INK, CREAM, RED, GOLD, GREEN = (24, 15, 24), (255, 245, 222), (232, 66, 58), (255, 201, 60), (143, 209, 79)
A, B, C = 3.2, 8 / 3, 2.0                       # one bar at 75, 90 and 120 beats a minute
F = lambda s: ImageFont.truetype(R + "assets/ui/fonts/tinbean_black.ttf", s)
CUTS = [  # take or "card", in-point or words, length, how loud
 ("c_still", .5, A, .9), ("card", "THE DEAD ARE ASLEEP", A / 2, .5), ("card", "YOU HAVE A SIREN", A / 2, .5), ("siren", 5.3, 1.5 * A, 1.7),
 ("c_crowd", 1.2, 2 * B, 1.3), ("c_march", .1, 2 * B, 1.3), ("c_drone", .15, 3 * B, 1.1), ("c_hero", 1.8, B, 1.1), ("c_dring", 3.1, 2 * B, 1.0), ("c_top", 4.95, 2 * B, .9),
 ("card", "LOUDER", C / 2, .9), ("siren", 8.3, C / 2, 1.8), ("hulk", 5.6, C / 2, 1.1), ("minis", 5.6, C / 2, 1.1), ("brood", 5.6, C / 2, 1.1), ("c_col", 5.15, 3 * C, 1.1), ("boss", 23.9, 1.5 * C, 1.0),
 ("card", "BRING THE SUN", B / 2, .6), ("dawn", 5.6, 1.5 * B, 1.0), ("dawn", 21.0, B, 1.0), ("giants", 3.5, 2 * B, 1.7), ("card", "TITLE", 2.5 * B, .9)]
MUSIC = [(["calm"], 2 * A, 0, 1.2), (["tense_1"], 1.5 * A, 0, .55), (["tense_1", "tense_2"], 4 * B, 0, 1.0), (["tense_1", "tense_2", "drive", "hero"], 8 * B, 0, .85), (["boss"], 7 * C, 0, 1.35), (["dawn", "hero", "drive"], 7.5 * B, 0, .95)]

def bean(sz):
    k = 4; w, h = int(sz * .74) * k, sz * k; im = Image.new("RGBA", (w + 40 * k, h + 40 * k)); d = ImageDraw.Draw(im); x, y, q = 20 * k, 20 * k, sz * k / 100
    d.rounded_rectangle((x - 7 * q, y - 7 * q, x + w + 7 * q, y + h + 7 * q), w / 2 + 7 * q, fill=INK); d.rounded_rectangle((x, y, x + w, y + h), w / 2, fill=(96, 158, 48)); d.rounded_rectangle((x, y, x + w - 8 * q, y + h - 9 * q), w / 2 - 4 * q, fill=GREEN)
    for ex, r in ((.31, 13), (.69, 10)):
        cx, cy = x + w * ex, y + h * .38; d.ellipse((cx - r * q, cy - r * q, cx + r * q, cy + r * q), fill=(255, 255, 255), outline=INK, width=int(3 * q)); d.ellipse((cx - 4 * q, cy - 2 * q, cx + 4 * q, cy + 6 * q), fill=INK)
    d.rounded_rectangle((x + w * .25, y + h * .60, x + w * .75, y + h * .75), 6 * q, fill=INK)
    for t in (.34, .56): d.rectangle((x + w * t, y + h * .60, x + w * t + 8 * q, y + h * .665), fill=(255, 255, 255))
    return im.rotate(-7, Image.BICUBIC, expand=True).resize((im.width // k, im.height // k), Image.LANCZOS)

def words(im, xy, t, size, fill, stroke, lip):
    d = ImageDraw.Draw(im); f = F(size); x, y = xy
    if lip: d.text((x, y + size * .085), t, font=f, fill=lip, anchor="mm", stroke_width=stroke, stroke_fill=lip)
    d.text((x, y), t, font=f, fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=INK)

def card(t):
    W, Hh = 1920, 1080; yy, xx = np.mgrid[0:Hh, 0:W]; g = np.clip(1 - np.hypot((xx - W / 2) / 1150, (yy - Hh / 2) / 620), 0, 1) ** 1.6; tone = np.array((92, 30, 24) if t == "TITLE" else (58, 16, 20))
    im = Image.fromarray((g[..., None] * tone + np.array((9, 5, 9))).clip(0, 255).astype(np.uint8)).convert("RGBA")
    if t != "TITLE":
        size = 168
        while F(size).getlength(t) > 1620: size -= 4
        words(im, (W / 2, Hh / 2), t, size, CREAM, 10, (150, 34, 34)); return im.convert("RGB")
    words(im, (W / 2, 330), "DEFEND AGAINST", 118, CREAM, 12, (150, 34, 34)); size = 300; f = F(size); a, c = "Z", "MBEANS"; o = bean(int(size * .80)); gap = 2; tw = f.getlength(a) + o.width - 26 + f.getlength(c) + gap * 2; x = W / 2 - tw / 2
    words(im, (x + f.getlength(a) / 2, 570), a, size, GOLD, 18, (168, 74, 20)); x += f.getlength(a) + gap; ox = x - 13; x += o.width - 26 + gap; words(im, (x + f.getlength(c) / 2, 570), c, size, GOLD, 18, (168, 74, 20)); im.alpha_composite(o, (int(ox), int(570 - o.height / 2 + 6)))
    words(im, (W / 2, 830), "SOLO OR CO-OP, UP TO FOUR", 58, CREAM, 7, None); return im.convert("RGB")

def seg(a):
    i, (take, at, ln, vol) = a; n = round(ln * 60); o = H + "cs%02d.mkv" % i; enc = ["-frames:v", str(n), "-t", str(n / 60), "-c:v", "libx264", "-crf", "13", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2", o]
    tail = "volume=%f,afade=t=in:d=0.02,afade=t=out:st=%f:d=0.06,aresample=48000,apad" % (vol, ln - .06)
    if take == "card":
        im = card(at); boom = R + "assets/audio/sfx/" + ("explosion_holy_1.wav" if at == "TITLE" else "colossus_step_2.wav")
        p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1920x1080", "-r", "60", "-i", "-", "-i", boom, "-filter_complex", "[1:a]%s[a]" % tail, "-map", "0:v", "-map", "[a]"] + enc, stdin=subprocess.PIPE)
        for k in range(n):
            t = k / 60; z = 1 + .035 * t / max(1, ln / 2) + .28 * max(0, 1 - t / .16) ** 2; fr = im.transform(im.size, Image.AFFINE, (1 / z, 0, 960 - 960 / z, 0, 1 / z, 540 - 540 / z), Image.BICUBIC)
            if t < .1: fr = Image.blend(fr, Image.new("RGB", im.size, (255, 238, 214)), .75 * (1 - t / .1))
            p.stdin.write(fr.tobytes())
        p.stdin.close(); p.wait(); return o
    skip = take in ("hulk", "minis", "brood")   # "Any key skips" goes under a piece of the same black bar.
    fc = "[0:v]setpts=PTS-STARTPTS,fps=60,format=yuv420p" + (",split[x][y];[y]crop=420:104:0:976[z];[x][z]overlay=1500:976[o]" if skip else "[o]")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(at), "-i", H + "hd_" + take + ".avi", "-filter_complex", fc + ";[0:a]asetpts=PTS-STARTPTS," + tail + "[a]", "-map", "[o]", "-map", "[a]"] + enc, check=True); return o

def load(n): w = wave.open(R + "assets/audio/music/music_%s.wav" % n); return np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, 2).astype(np.float32) / 32768
def loop(names, ln, at=0.0):
    k = int(round(ln * 44100)); out = np.zeros((k, 2), np.float32); s = int(at * 44100)
    for n in names: m = load(n); out += m[(np.arange(k) + s) % len(m)]
    f = 600; out[:f] *= np.linspace(0, 1, f)[:, None]; out[-f:] *= np.linspace(1, 0, f)[:, None]; return out

if __name__ == "__main__":
    if OUT.endswith(".png"): card("TITLE").save(OUT); sys.exit()
    with ThreadPoolExecutor(4) as ex: segs = list(ex.map(seg, enumerate(CUTS)))
    total = sum(round(c[2] * 60) for c in CUTS) / 60; m = np.concatenate([loop(n, l, a) * g for n, l, a, g in MUSIC]); fade = int(1.6 * 44100); m[-fade:] *= np.linspace(1, 0, fade)[:, None]; print("length %.2f music %.2f" % (total, len(m) / 44100))
    w = wave.open(H + "cmusic.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100); w.writeframes((np.clip(m, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()
    open(H + "clist.txt", "w").write("".join("file '%s'\n" % s for s in segs))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", H + "clist.txt", "-i", H + "cmusic.wav", "-filter_complex", "[0:v]fade=t=in:d=0.6,fade=t=out:st=%f:d=0.8[v];[1:a]aresample=48000[m];[0:a][m]amix=inputs=2:normalize=0,loudnorm=I=-15:TP=-1.5:LRA=11,aresample=48000[a]" % (total - .8), "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-crf", "20", "-maxrate", "20M", "-bufsize", "40M", "-preset", "fast", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", OUT], check=True)
