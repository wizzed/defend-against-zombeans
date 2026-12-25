"""The ending of the trailer: the Zombean of the Steam picture runs up and hits the screen. Everything before the old title card stays as it is, bit for bit.
  python tools/film/ending.py render [samples] [scale]     the pictures, with Blender (ending_scene.py) -> build/trailer/ending/
  python tools/film/ending.py film                         puts title and light on them, makes the sound, joins it to the trailer, makes the phone version
The trailer it is joined to is build/film/DefendAgainstZombeans-trailer_old.mp4 (made from the present one the first time)."""
import os, shutil, subprocess, sys, math
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")).replace("\\", "/") + "/"; W_ = R + "build/trailer/ending/"; FILM = R + "build/film/DefendAgainstZombeans-trailer"
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"); FPS, SR = 60, 48000
N, HIT, SEES, RUN = 410, 165, 1.06, 1.46; SLIPS = ((3.85, .20), (4.60, .28), (5.45, .36))    # as in ending_scene.py
CARD = 4160                                                                                   # the old card's first frame: 26 bars of 8/3 s
def ease(a, b, t): t = min(1, max(0, (t - a) / (b - a))); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- picture
_c = {}
def parts(w, h):
    if (w, h) in _c: return _c[w, h]
    m = Image.new("L", (w, h), 0); rx, ry = w * .50, w * .46; ImageDraw.Draw(m).ellipse((w * .655 - rx, h * .46 - ry, w * .655 + rx, h * .46 + ry), fill=255); m = m.filter(ImageFilter.GaussianBlur(w * .13))
    g = Image.new("L", (w, h), 0); d = ImageDraw.Draw(g)
    for x0, x1 in ((.60, .73), (.76, .79)): d.polygon([(w * x0 + h * .30, 0), (w * x1 + h * .30, 0), (w * x1 - h * .30, h), (w * x0 - h * .30, h)], fill=20)
    g = Image.merge("RGB", [g.filter(ImageFilter.GaussianBlur(w / 500))] * 3); L = Image.open(R + "marketing/steam/library_logo_1280.png").convert("RGBA"); L = L.crop(L.getbbox()); k = w * .55 / L.width; L = L.resize((round(L.width * k), round(L.height * k)), Image.LANCZOS)
    f = ImageFont.truetype(R + "assets/ui/fonts/tinbean_bold.ttf", round(w * .0262)); t = "Solo or co-op, up to four"; x0, y0, x1, y1 = f.getbbox(t, stroke_width=round(w * .0032)); S = Image.new("RGBA", (x1 - x0 + 8, y1 - y0 + 8)); ImageDraw.Draw(S).text((4 - x0, 4 - y0), t, font=f, fill=(255, 246, 226), stroke_width=round(w * .0032), stroke_fill=(22, 13, 20))
    _c[w, h] = m, g, L, S; return _c[w, h]
def put(a, l, x, y, z, op=1.0, shade=.55):
    """l in the picture around (x, y), z times as big, with the soft and the hard shadow of the Steam pictures."""
    if abs(z - 1) > .002: l = l.resize((round(l.width * z), round(l.height * z)), Image.BICUBIC)
    if op < 1: l = l.copy(); l.putalpha(l.getchannel("A").point(lambda v: int(v * op)))
    at = (round(x - l.width / 2), round(y - l.height / 2)); al = l.getchannel("A"); a = a.convert("RGBA"); w = a.width * .55
    for blur, drop, k in ((w / 16, 0, shade * 1.5), (w / 80, w / 80, .85)):
        s = Image.new("L", (a.width // 4, a.height // 4)); q = al.resize((max(1, l.width // 4), max(1, l.height // 4))); s.paste(q, (at[0] // 4, int(at[1] + drop) // 4)); s = s.filter(ImageFilter.GaussianBlur(blur / 4)).resize(a.size, Image.BICUBIC).point(lambda v: min(255, int(v * k))); c = Image.new("RGBA", a.size, (8, 3, 18, 0)); c.putalpha(s); a = Image.alpha_composite(a, c)
    c = Image.new("RGBA", a.size); c.paste(l, at); return Image.alpha_composite(a, c).convert("RGB")
def picture(f):
    ps = [p for j in range(16) if os.path.exists(p := f"{W_}f{f:04d}_{j}.png")]; assert ps, f
    if len(ps) == 1: a = Image.open(ps[0]).convert("RGB")
    else: a = Image.fromarray((255 * np.mean([(np.asarray(Image.open(p).convert("RGB"), np.float32) / 255) ** 2.2 for p in ps], 0) ** (1 / 2.2) + .5).astype(np.uint8))
    w, h = a.size; m, sheen, L, S = parts(w, h); t = f / FPS; k = t - HIT / FPS; a = ImageEnhance.Color(ImageEnhance.Contrast(a).enhance(1.10) if k >= 0 else a).enhance(1.10)
    if k >= 0: a = ImageChops.screen(a, sheen)
    a = Image.composite(a, Image.blend(a, Image.new("RGB", a.size, (8, 3, 20)), .60), m if k >= 0 else Image.blend(m, Image.new("L", m.size, 255), .35))
    if 0 <= round(k * FPS) < 3: a = Image.blend(a, Image.new("RGB", a.size, (255, 250, 225)), (.30, .14, .05)[round(k * FPS)])
    q = math.exp(-9 * max(0, k - .1)); i = round(k * FPS) % 8; sx, sy = (w * .010 * q * (1, -.8, .7, -1, .5, -.6, .4, -.3)[i], w * .008 * q * (-.6, 1, -.9, .5, .8, -.5, -.3, .4)[i])
    u = k - 4 / FPS                                                    # the title slams in four frames after him
    if u >= 0: z = 1 + .85 * max(0, 1 - u / .085) ** 1.6 - .045 * math.exp(-22 * max(0, u - .085)) * (u > .085) + .006 * u; a = put(a, L, w * .30 + sx, h * .755 + sy, z, min(1, .4 + u / .06))
    v = k - .62
    if v >= 0: z = 1 + .5 * max(0, 1 - v / .10) ** 2; a = put(a, S, w * .30, h * .945, z, min(1, .3 + v / .07), .35)
    dark = .12 * ease(0, .1, t) + .88 * ease(.05, .55, t); dark *= 1 - ease((N - 26) / FPS, (N - 3) / FPS, t)
    if dark < 1: a = a.point([int(i * dark + .5) for i in range(256)] * 3)
    return a
def one(f): picture(f).save(f"{W_}o{f:04d}.png", compress_level=1); return f

# ---------------------------------------------------------------- sound: the game's own, laid on the times of the picture
def pcm(p, *a): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, *a, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], check=True, capture_output=True).stdout, np.float32).reshape(-1, 2).astype(np.float64)
def sfx(name, semis=0.0, db=0.0, pan=0.0, cut=None, low=None, high=None):
    """A sound of the game, shifted in pitch (and length), quieter or louder, cut off after some seconds, filtered."""
    from scipy.signal import butter, sosfilt
    x = pcm(R + f"assets/audio/{name if '/' in name else 'sfx/' + name}.wav"); k = 2 ** (semis / 12); i = np.arange(0, len(x) - 1, k); x = np.stack([np.interp(i, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    if low: x = sosfilt(butter(4, low, "low", fs=SR, output="sos"), x, axis=0)
    if high: x = sosfilt(butter(4, high, "high", fs=SR, output="sos"), x, axis=0)
    if cut: x = x[:int(cut * SR)]; n = min(len(x), int(.04 * SR)); x[-n:] *= np.linspace(1, 0, n)[:, None]
    return x * 10 ** (db / 20) * np.array((min(1, 1 - pan), min(1, 1 + pan)))
def squeak(d, seed):
    """Skin that slides down wet glass: it sticks and slips."""
    from scipy.signal import butter, sosfilt
    r = np.random.default_rng(seed); t = np.arange(int(d * SR)) / SR; u = t / d; f = 760 + 520 * u ** .7 + 60 * np.sin(2 * np.pi * 7 * t) + 90 * (r.random() - .5); wob = np.interp(t, np.linspace(0, d, 24), r.normal(0, 28, 24)); ph = 2 * np.pi * np.cumsum(f + wob) / SR
    x = sum(np.sin(k * ph) / k ** 1.3 for k in range(1, 6)); chatter = .55 + .45 * np.sign(np.sin(2 * np.pi * np.cumsum(38 + 30 * u) / SR)); chatter = sosfilt(butter(1, 400, fs=SR, output="sos"), chatter)
    x = x * chatter * np.sin(np.pi * np.clip(u, 0, 1)) ** .6 + .10 * r.normal(0, 1, len(t)) * np.sin(np.pi * u); x = sosfilt(butter(2, (500, 5200), "band", fs=SR, output="sos"), x); return np.stack([x, x], 1) * .075 / np.sqrt(np.mean(x ** 2) + 1e-9)
def steps():
    D = HIT / FPS - RUN; return [RUN + next(s for s in np.linspace(0, D, 4000) if 5 * s + 3 * s * s / (2 * D) >= n) for n in range(0, 9)]
def limit(x, top):
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    p = maximum_filter1d(np.abs(x).max(1), 480); g = np.minimum(1, top / np.maximum(p, 1e-9)); g = uniform_filter1d(maximum_filter1d(-g, 240) * -1, 240); return np.clip(x * g[:, None], -top, top)
def sound(before, song):
    """before: the trailer up to the old card. song: its music, which rings out under the cut to black."""
    from scipy.signal import butter, sosfilt, fftconvolve
    n = round(N / FPS * SR); out = np.zeros((n + 6 * SR, 2)); P = lambda t, x: out.__setitem__(slice(int(max(0, t) * SR), int(max(0, t) * SR) + len(x)), out[int(max(0, t) * SR):int(max(0, t) * SR) + len(x)] + x)
    c = round(CARD / FPS * SR); a, m = before[c - 8 * SR:c], song[c - 8 * SR:c]; g = (a * m).sum() / (m * m).sum(); e = int(.45 * SR); ring = song[c:c + e] * g * (np.exp(-np.arange(e) / SR / .07) * np.linspace(1, 0, e))[:, None]; P(0, ring)
    r = np.random.default_rng(2); ir = r.normal(0, 1, (int(1.1 * SR), 2)) * np.exp(-np.arange(int(1.1 * SR)) / SR / .16)[:, None]; ir = sosfilt(butter(2, (140, 3800), "band", fs=SR, output="sos"), ir, axis=0); ir /= np.sqrt((ir ** 2).sum(0)); tail = fftconvolve(before[c - int(.7 * SR):c], ir, axes=0)[int(.7 * SR):]; P(0, tail * .34)    # the last loud shot rings in the dark
    v = 1 / FPS; hit = HIT / FPS + v                                   # the picture of this file runs one frame behind its sound
    bed = sfx("horde_far", -3, -25, low=900)[SR * 2:SR * 2 + n]; i = int(hit * SR); bed[:SR // 2] *= np.linspace(0, 1, SR // 2)[:, None]; w = np.ones(len(bed)); w[i:i + SR // 2] = 0; w[i + SR // 2:] = 1.8; w[i + SR // 2:i + SR] = np.linspace(0, 1.8, SR // 2); P(0, bed * w[:, None])      # the horde, far off
    for k, t in enumerate((.22, .38, .50, .62, .76, .88, 1.02)): P(t + v, sfx("ui/ui_hover_%d" % (k % 6 + 1), 5 + 2 * (k % 3), -13, (-.6, .5, -.3, .7, .2, -.7, .4)[k]))     # eyes open
    P(.46, sfx("zombie_calm_1", 8, 3, -.1)); P(.80, sfx("zombie_calm_8", 10, 3, .1)); P(SEES + v, sfx("zombie_alert_3", 9, 2)); P(SEES + v, sfx("jump_1", 4, -4))
    P(RUN - .10, sfx("throw_1", 2, 0)); P(RUN + .05, sfx("leaper_1", 5, 2)[int(.10 * SR):]); st = steps()
    for k, t in enumerate(st): u = k / 8; P(t + v, sfx("footstep_%d" % (k * 3 % 16 + 1), 5 - 2 * u, 3 + 9 * u, .15 * (-1) ** k)); P(t + v, sfx("kill_pop_%d" % (k % 12 + 1), 7 - u * 5, -16 + 9 * u, .15 * (-1) ** k))
    d = hit - RUN - .15; w = np.random.default_rng(5).normal(0, 1, (int(d * SR), 2)); w = sosfilt(butter(2, (260, 2600), "band", fs=SR, output="sos"), w, axis=0) * (np.linspace(0, 1, len(w)) ** 4)[:, None]; P(hit - d, w * .16); P(hit - .42, sfx("zombie_attack_1", 3, 5)); P(hit - .30, sfx("groan_runner_1", 7, 4, cut=.29))
    for name, s, db, k in (("colossus_step_1", 0, 2, {}), ("gun_sub_1", 0, 5, {}), ("wall_break_1", 2, -1, dict(cut=.5)), ("hit_flesh_4", -5, 7, {}), ("spit_land_1", -2, 5, {}), ("hit_head_1", -4, 0, {})): P(hit, sfx(name, s, db, **k))
    P(hit + .015, sfx("explosion_frost_2", 5, 0, -.35, high=900)); P(hit + .05, sfx("shield_break", 7, -7, -.35, high=1500))     # the glass
    u = hit + 4 / FPS + .07; P(u, sfx("colossus_step_2", 3, -4, -.15)); P(u, sfx("explosion_holy_1", 0, -7, -.1)); P(hit + .64, sfx("kill_pop_big_1", 6, -5, -.2))
    P(hit + .55, sfx("zombie_calm_7", 5, 5, .1))                       # "...uh."
    for k, (a, l) in enumerate(SLIPS): P(a + v, squeak(l + .10, 3 + k)); 
    for t in (4.38, 5.72, 6.10): P(t + v, sfx("kill_pop_%d" % (int(t * 10) % 12 + 1), 14, -15, .1))                       # blinks
    P(hit + 2.55, sfx("zombie_calm_8", 7, 5, .1)); i = int(hit * SR); out[i:i + SR // 2] *= np.linspace(1.6, 1, SR // 2)[:, None]; x = limit(out[:n], 10 ** (-1.7 / 20)); f = int(.42 * SR); x[-f:] *= (np.linspace(1, 0, f) ** 1.5)[:, None]; return x

# ---------------------------------------------------------------- joining
def run(*a): subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, a)], check=True)
def adts(b):
    out = []; i = 0
    while i + 7 <= len(b): n = (b[i + 3] & 3) << 11 | b[i + 4] << 3 | b[i + 5] >> 5; out.append(b[i:i + n]); i += n
    return out
def join():
    old = FILM + "_old.mp4"; new = FILM + ".mp4"
    if not os.path.exists(old): shutil.copy2(new, old)          # after a new trailer.py run: delete the _old one first
    a = pcm(old); c = round(CARD / FPS * SR); song = np.fromfile(R + "build/trailer/song.f32", np.float32).reshape(-1, 2).astype(np.float64); full = np.vstack([a[:c], sound(a, song)]); full.astype(np.float32).tofile(W_ + "full.f32")
    run("-f", "f32le", "-ar", SR, "-ac", 2, "-i", W_ + "full.f32", "-c:a", "aac", "-b:a", "256k", W_ + "full.m4a"); run("-i", old, "-map", "0:a", "-c", "copy", W_ + "old.aac"); run("-i", W_ + "full.m4a", "-c", "copy", W_ + "full.aac")
    p, q = (adts(open(W_ + n, "rb").read()) for n in ("old.aac", "full.aac")); k = c // 1024; open(W_ + "join.aac", "wb").write(b"".join(p[:k] + q[k:]))      # sound packets up to the card are the old ones
    run("-i", old, "-map", "0:v", "-c", "copy", "-frames:v", CARD, W_ + "a.mp4")
    run("-framerate", FPS, "-i", W_ + "o%04d.png", "-frames:v", N, "-c:v", "libx264", "-crf", 19, "-maxrate", "24M", "-bufsize", "48M", "-preset", "fast", "-pix_fmt", "yuv420p", W_ + "b.mp4"); open(W_ + "list.txt", "w").write("file 'a.mp4'\nfile 'b.mp4'\n")
    run("-f", "concat", "-safe", 0, "-i", W_ + "list.txt", "-itsoffset", "%.7f" % (-1024 / SR), "-i", W_ + "join.aac", "-map", "0:v", "-map", "1:a", "-c", "copy", "-movflags", "+faststart", W_ + "new.mp4"); os.replace(W_ + "new.mp4", new)
    L = (CARD + N) / FPS; r = "%dk" % int(28.0e6 * 8 / L / 1000 - 140); v = ["-vf", "scale=1280:720:flags=lanczos,fps=30", "-c:v", "libx264", "-preset", "slow", "-b:v", r, "-threads", 6]       # as in trailer.py
    run("-i", new, *v, "-pass", 1, "-passlogfile", W_ + "two", "-an", "-f", "null", "-"); run("-i", new, *v, "-pass", 2, "-passlogfile", W_ + "two", "-pix_fmt", "yuv420p", "-af", "volume=-0.8dB", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", FILM + "-phone.mp4")

if __name__ == "__main__":
    what = sys.argv[1]; os.makedirs(W_, exist_ok=True)
    if what == "render":
        for n in (os.listdir(W_) if os.path.isdir(W_) else []):       # pictures left from another run would shine through as a ghost
            if n[0] == "f" and n.endswith(".png") and n[1:5].isdigit(): os.remove(W_ + n)
        subprocess.run([BLENDER, "-b", "--factory-startup", "-t", "4", "-P", R + "tools/film/ending_scene.py", "--", R, W_, f"0-{N - 1}", *(sys.argv[2:4] or ["128"])], stdin=subprocess.DEVNULL, check=True)
    if what in ("comp", "film"):
        with ProcessPoolExecutor(4) as ex: list(ex.map(one, range(N), chunksize=4))
    if what in ("join", "film"): join()
