"""The gameplay trailer: the player's own eyes and hands, words on black, every cut on the beat of the battle songs.
python tools/film/trailer.py <out.mp4> [--draft] [--phone]      footage: build/trailer/hd_<take>.ogv (s_<take>.ogv with --draft), see tools/film/shoot.sh
python tools/film/trailer.py --sheet                            one picture per cut, to look it over
--plan=gunfight_cuts.py cuts another film from the same machinery."""
import importlib.util, os, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")).replace("\\", "/") + "/"; O = R + "build/trailer/"; DRAFT = "--draft" in sys.argv; PRE = "s_" if DRAFT else "hd_"
os.environ["GAME"] = R; _argv = sys.argv; sys.argv = ["cinema", "x.mp4"]; _s = importlib.util.spec_from_file_location("cinema", R + "tools/trailer/cinema.py"); C = importlib.util.module_from_spec(_s); _s.loader.exec_module(C); sys.argv = _argv
BAR = 4 * 60 / 90; SR = 48000
PLAN = next((a[7:] for a in sys.argv if a.startswith("--plan=")), "trailer_cuts.py"); CAPS = {}; NAMES = {}
exec(open(R + "tools/film/" + PLAN, encoding="utf8").read())   # CUTS and MUSIC, maybe CAPS: {number of the cut: [(from s, to s, words)]}
def caption(t):
    """The gun's name, top right, where no gun or counter is, in the letters of the title."""
    o = O + "cap_%s.png" % "".join(c if c.isalnum() else "_" for c in t)
    im = Image.new("RGBA", (1920, 1080)); d = C.ImageDraw.Draw(im); f = C.F(80); d.text((1836, 133), t, font=f, fill=(150, 34, 34), anchor="rs", stroke_width=7, stroke_fill=(150, 34, 34)); d.text((1836, 126), t, font=f, fill=C.CREAM, anchor="rs", stroke_width=7, stroke_fill=C.INK); im.save(o); return o
def ff(*a, **k): return subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, a)], check=True, **k)
def spans():
    t = 0.0; out = []
    for c in CUTS: a = round(t * BAR * 60); t += c[2]; out.append((a, round(t * BAR * 60)))
    return out
def seg(j):
    i, (take, at, bars, vol), (a, b) = j; n = b - a; ln = n / 60; o = O + "cut%02d.mkv" % i
    enc = ["-frames:v", n, "-t", "%.5f" % ln, "-c:v", "libx264", "-crf", "20" if DRAFT else "12", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-c:a", "pcm_s16le", "-ar", SR, "-ac", 2, o]
    tail = "volume=%.3f,afade=t=in:d=0.012,afade=t=out:st=%.4f:d=0.07,aresample=%d,apad" % (vol, max(0, ln - .07), SR)
    if take == "card":
        im = C.card(at, 168 if " " in at else 250); boom = R + "assets/audio/sfx/" + ("explosion_holy_1.wav" if at == "TITLE" else "colossus_step_2.wav")
        p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1920x1080", "-r", "60", "-i", "-", "-i", boom, "-filter_complex", "[1:a]%s[a]" % tail, "-map", "0:v", "-map", "[a]"] + list(map(str, enc)), stdin=subprocess.PIPE)
        for k in range(n):
            t = k / 60; z = 1 + .035 * t / max(1, ln / 2) + .28 * max(0, 1 - t / .16) ** 2; fr = im.transform(im.size, Image.AFFINE, (1 / z, 0, 960 - 960 / z, 0, 1 / z, 540 - 540 / z), Image.BICUBIC)
            if t < .1: fr = Image.blend(fr, Image.new("RGB", im.size, (255, 238, 214)), .75 * (1 - t / .1))
            p.stdin.write(fr.tobytes())
        p.stdin.close(); assert p.wait() == 0; return o
    if take == "black": ff("-f", "lavfi", "-i", "color=black:s=1920x1080:r=60", "-f", "lavfi", "-i", "anullsrc=r=%d:cl=stereo" % SR, *enc); return o
    # "Any key skips" goes under a piece of the same black bar.
    fc = "[0:v]setpts=PTS-STARTPTS,fps=60,scale=1920:1080:flags=lanczos,format=yuv420p" + (",split[x][y];[y]crop=420:100:0:978[z];[x][z]overlay=1500:978[o]" if skips(take, at) else "[o]")
    # Seeking in Theora lands on the frame before: start two seconds early and throw them away.
    caps = CAPS.get(i, []); pics = []
    for k, (x, y, words) in enumerate(caps):
        pics += ["-i", caption(words)]; fc = fc[:-3] + "[c%d];[c%d][%d:v]overlay=x='60*pow(max(0,1-(t-%.4f)/0.12),2)':y=0:enable='between(t,%.4f,%.4f)'[o]" % (k, k, k + 1, x, x, y - 0.001)
    own = O + PRE + take + ".wav"          # a sound that was made again later lies beside the footage
    s = max(0, at - 2); fc = fc.replace("[0:v]", "[0:v]trim=start=%.4f," % (at - s)); ff("-ss", "%.4f" % s, "-i", O + PRE + take + ".ogv", *pics, *(["-ss", "%.4f" % s, "-i", own] if os.path.exists(own) else []), "-filter_complex", fc + ";[%d:a]atrim=start=%.4f,asetpts=PTS-STARTPTS,%s[a]" % (len(caps) + 1 if os.path.exists(own) else 0, at - s, tail), "-map", "[o]", "-map", "[a]", *enc); return o
def load(n): return np.frombuffer(ff("-i", R + "assets/audio/music/music_%s.ogg" % n, "-f", "f32le", "-ac", 2, "-ar", SR, "-", capture_output=True).stdout, np.float32).reshape(-1, 2)
def song():
    total = sum(m[2] for m in MUSIC); out = np.zeros((round(total * BAR * SR) + SR * 3, 2)); t = 0.0; own = {}
    for stems, bar, bars, g, ring in MUSIC:
        a = round(t * BAR * SR); n = round((t + bars) * BAR * SR) - a; e = n + round(ring * SR); x = np.zeros((e, 2))
        for s, v in stems.items():
            m = own.setdefault(s, load(s)); q = round(bar * BAR * SR); x += v * m[(np.arange(e) + q) % len(m)]
        x[:240] *= np.linspace(0, 1, 240)[:, None]; x[n:] *= (np.linspace(1, 0, e - n) ** 2)[:, None]; out[a:a + e] += g * x[:len(out) - a]; t += bars
    for a, b, v in DUCK:                          # the music steps aside: from bar, to bar, how loud
        i, j = round(a * BAR * SR), round(b * BAR * SR); f = 960; w = np.full(j - i, v); w[:f] = np.linspace(1, v, f); w[-f:] = np.linspace(v, 1, f); out[i:j] *= w[:, None]
    return out
if __name__ == "__main__":
    S = spans(); L = S[-1][1] / 60
    if "--sheet" in sys.argv:
        ims = []
        for (take, at, bars, v), (a, b) in zip(CUTS, S):
            if take in ("card", "black"): im = C.card(at) if take == "card" else Image.new("RGB", (1920, 1080)); ims += [im.resize((320, 180))]; continue
            for u in (.1, .85): ims.append(Image.frombytes("RGB", (320, 180), ff("-ss", "%.3f" % (at + u * bars * BAR), "-i", O + PRE + take + ".ogv", "-frames:v", 1, "-vf", "scale=320:180", "-f", "rawvideo", "-pix_fmt", "rgb24", "-", capture_output=True).stdout))
        sh = Image.new("RGB", (320 * 8, 180 * ((len(ims) + 7) // 8)))
        for k, im in enumerate(ims): sh.paste(im, (k % 8 * 320, k // 8 * 180))
        sh.save(R + "shots/trailer_sheet.png"); sys.exit()
    out = sys.argv[1]; print("%.1f s, %d cuts, music %.1f bars, picture %.1f bars" % (L, len(CUTS), sum(m[2] for m in MUSIC), sum(c[2] for c in CUTS)))
    with ThreadPoolExecutor(4) as ex: segs = list(ex.map(seg, [(i, c, s) for i, (c, s) in enumerate(zip(CUTS, S))]))
    m = song()[:round(L * SR)]; (O + "x"); m.astype(np.float32).tofile(O + "song.f32"); open(O + "list.txt", "w").write("".join("file '%s'\n" % s for s in segs))
    g = "[0:v]fade=t=in:d=0.5,fade=t=out:st=%.2f:d=0.6[v];[0:a]acompressor=threshold=-16dB:ratio=3:attack=4:release=120[fx];[1:a]volume=%s[m];[fx][m]amix=inputs=2:normalize=0,loudnorm=I=-14.5:TP=-1.5:LRA=12,aresample=%d,alimiter=limit=0.72:level=0,afade=t=out:st=%.2f:d=0.6[a]" % (L - .6, MUSIC_DB, SR, L - .6)
    v = ["-c:v", "libx264", "-crf", 16, "-maxrate", "60M", "-bufsize", "120M", "-preset", "medium"]
    ff("-f", "concat", "-safe", 0, "-i", O + "list.txt", "-f", "f32le", "-ar", SR, "-ac", 2, "-i", O + "song.f32", "-filter_complex", g, "-map", "[v]", "-map", "[a]", *v, "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out)
    if "--phone" in sys.argv:
        r = "%dk" % int(28.0e6 * 8 / L / 1000 - 140); a = ["-vf", "scale=1280:720:flags=lanczos,fps=60" if L < 45 else "scale=1280:720:flags=lanczos,fps=30", "-c:v", "libx264", "-preset", "slow", "-b:v", r]
        ff("-i", out, *a, "-pass", 1, "-passlogfile", O + "two", "-an", "-f", "null", "-"); ff("-i", out, *a, "-pass", 2, "-passlogfile", O + "two", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", out[:-4] + "-phone.mp4")
