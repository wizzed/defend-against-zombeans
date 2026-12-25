"""A short film that names the new sounds while they play: python tools/film/showcase.py out.mp4 [--still seconds]
Every scene: headline, a line about how it is made, an icon, and the sounds themselves at the loudness the game plays them, with their wave."""
import glob, os, subprocess, sys, tempfile
import numpy as np
from scipy.io import wavfile
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); A = ROOT + "/assets/audio/"; R = 48000; W, H, F = 1280, 720, 30
def load(name, n=1):
    k = len(glob.glob("%ssfx/%s_[0-9]*.wav" % (A, name))); n = (n - 1) % k + 1 if k else n
    for f in (["%ssfx/%s_%d.wav" % (A, name, n), "%ssfx/%s.wav" % (A, name)] + glob.glob("%s*/%s.*" % (A, name))):
        if os.path.exists(f) and not f.endswith(".import"): break
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-f", "f32le", "-ar", str(R), "-"], capture_output=True).stdout
    n = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", f], capture_output=True, text=True).stdout.strip().split(",")[0])
    x = np.frombuffer(b, "<f4").reshape(-1, n).astype(float); return np.repeat(x, 2, 1) if n == 1 else x
# (headline, how, icon, [(at, sound, db, take, from, seconds)], length)
def song(n, a, L, db=-3): return [(0.0, n, db, 1, a, L)]
def burst(name, n, gap, at=.15, db=-4, takes=4): return [(at + gap * k, name, db, k % takes + 1, 0, 9) for k in range(n)]
S = [
 ("Rusty Pistol", "Bop! With a click of the slide", "sidearm", burst("fire_pistol", 6, .3), 2.6),
 ("Revolvers and Hand Cannon", "Ka-pow, and the bigger brother", "sidearm", burst("fire_revolvers", 4, .32) + burst("fire_magnum", 3, .62, 1.7), 4.2),
 ("Shotguns", "Pump, double barrel, auto flak", "shotgun", burst("fire_pump", 2, .85) + burst("fire_doublebarrel", 2, .75, 2.0) + burst("fire_autoflak", 5, .27, 3.7), 5.6),
 ("Fast guns", "Auto pistol, scrap gun, Vector", "smg", burst("fire_autopistol", 8, .11) + burst("fire_scrapsmg", 11, .1, 1.3) + burst("fire_vector", 18, .065, 2.7), 4.3),
 ("Carbine, marksman, sniper", "", "rifle", burst("fire_carbine", 7, .15) + burst("fire_marksman", 3, .5, 1.6) + burst("fire_sniper", 2, 1.3, 3.3), 6.4),
 ("Minigun", "It spins up first, then it means it", "heavy", [(0, "minigun_spinup", -6, 1, 0, 9)] + burst("fire_minigun", 36, .055, .85, -7, 5) + [(2.85, "minigun_spindown", -6, 1, 0, 9)], 4.4),
 ("Grenades and rockets", "", "heavy", [(.1, "fire_grenadelauncher", -3, 1, 0, 9), (.9, "explosion_medium", -4, 1, 0, 9), (2.2, "fire_rocketpod", -4, 1, 0, 9), (3.0, "explosion_big", -3, 1, 0, 9)], 5.2),
 ("Energy guns", "Plasma, pulse, lightning, railgun", "energy", burst("fire_plasmasmgs", 9, .11) + burst("fire_pulsedmr", 4, .3, 1.4) + burst("fire_arccannon", 3, .4, 2.8) + burst("fire_railgun", 2, .9, 4.2), 6.4),
 ("Flame, frost and acid", "", "spray", [(0, "fire_flamethrower", -5, 1, 0, 1.9), (2.0, "fire_cryo", -5, 1, 0, 1.9), (4.0, "fire_acidhose", -5, 1, 0, 1.9)], 6.0),
 ("Hits and coins", "Soft beans, tin heads, gold", "star", burst("hit_flesh", 5, .16, .1) + burst("kill_pop", 8, .13, .95) + [(2.1, "hit_head", -4, 1, 0, 9), (2.3, "kill_confirm", -6, 1, 0, 9), (2.6, "hit_armor", -4, 1, 0, 9)] + burst("coin", 7, .09, 3.1, -7), 4.6),
 ("The Siren", "Like an air raid siren, a little mad", "horns", [(0, "siren_start", -1, 1, 0, 9)], 4.6),
 ("The Siren, quiet", "", "horns", song("siren_t1", 0, 7.0, 0), 7.0),
 ("The Siren, loud", "", "horns", [(0, "siren_t%d" % k, -7, 1, 5.333, 7.0) for k in range(1, 6)], 7.0),
 ("The Siren blows up", "", "horns", [(.1, "siren_explode", -1, 1, 0, 9)], 5.4),
 ("Five kinds of zombeans", "Sleepy, hyper, dim, burpy, dangerous", "zed", [(.1, "groan_shambler", -2, 1, 0, 9), (1.6, "groan_runner", -2, 1, 0, 9), (2.6, "groan_heavy", -2, 1, 0, 9), (4.0, "groan_bloater", -2, 1, 0, 9), (5.6, "groan_apex", -2, 1, 0, 9)], 7.8),
 ("They howl", "", "zed", [(.1, "horde_howl", 0, 1, 0, 9), (3.4, "horde_roar", -1, 1, 0, 9)], 7.0),
 ("Siege Hulk", "", "horns", [(.1, "miniboss_roar_hulk", -1, 1, 0, 9)], 3.0),
 ("Broodmother", "", "horns", [(.1, "miniboss_roar_broodmother", -1, 1, 0, 9)], 3.0),
 ("Dreadnought", "", "horns", [(.1, "miniboss_roar_dreadnought", -1, 1, 0, 9)], 3.0),
 ("The Colossus", "", "skull", [(.1, "colossus_roar", 0, 1, 0, 9), (5.0, "colossus_step", -1, 1, 0, 9), (5.9, "colossus_step", -1, 2, 0, 9)], 7.2),
 ("And when it falls", "", "crown", [(.1, "boss_die", 0, 1, 0, 9)], 7.0),
]
font = lambda s, n: ImageFont.truetype(sorted(glob.glob(ROOT + "/assets/ui/fonts/*.ttf"), key=lambda f: (n not in os.path.basename(f).lower(), f))[0], s)
def build():
    total = sum(s[4] for s in S); mix = np.zeros((int(total * R) + R, 2)); t = 0.0; starts = []
    for _, _, _, hits, L in S:
        starts.append(t)
        for at, n, db, take, a, d in hits:
            x = load(n, take)[int(a * R):int((a + d) * R)] * 10 ** (db / 20); x = x[:int((L - at) * R)].copy(); k = min(len(x) // 3, int(.35 * R)); e = min(len(x) // 4, 240)
            if at + len(x) / R > L - .02: x[len(x) - k:] *= np.linspace(1, 0, k)[:, None] ** 1.5
            x[:e] *= np.linspace(0, 1, e)[:, None]; j = int((t + at) * R); mix[j:j + len(x)] += x
        t += L
    mix = mix[:int(total * R)]; p = abs(mix).max(); print("%.1f s, peak %.2f" % (total, p)); return np.tanh(mix * min(1.0, 1.1 / p)) if p > .95 else mix, starts, total
def back(k):
    im = Image.new("RGB", (W, H), "#2a1f2e"); d = ImageDraw.Draw(im)
    for q in range(-H, W, 90): d.polygon([(q, H), (q + 45, H), (q + 45 + H, 0), (q + H, 0)], fill="#2f2434")
    title, how, icon, _, _ = S[k]; d.text((330, 170), title, font=font(62, "black"), fill="#ffcb3d", stroke_width=5, stroke_fill="#1b1220")
    y = 262; line = ""
    for w in how.split() + [None]:
        if w is None or d.textlength(line + " " + w, font=font(28, "bold")) > 860: d.text((333, y), line.strip(), font=font(28, "bold"), fill="#fbf5ea"); y += 38; line = ""
        line += " " + (w or "")
    g = ROOT + "/assets/ui/glyphs/%s"; ic = Image.open(g % icon + ".png").convert("RGBA")
    if os.path.exists(g % icon + "_t.png"):  # The game paints these itself: a grey body to be tinted, the face on top.
        t = np.array(Image.open(g % icon + "_t.png").convert("RGBA")).astype(float); t[..., :3] *= np.array({"zed": (124, 214, 60), "bean": (246, 226, 190)}.get(icon, (255, 203, 61))) / 255; t = Image.fromarray(t.astype(np.uint8)); t.alpha_composite(ic); ic = t
    ic = ic.resize((220, 220), Image.LANCZOS); im.paste(ic, (80, 140), ic)
    d.text((80, H - 58), "Defend against Zombeans", font=font(24, "black"), fill="#8d7c93"); return im
def main():
    out = sys.argv[1]; mix, starts, total = build(); mono = mix.mean(1); wav = out[:-4] + ".wav"; wavfile.write(wav, R, (np.clip(mix, -1, 1) * 32767).astype(np.int16))
    p = None if "--still" in sys.argv else subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(F), "-i", "-", "-i", wav, "-af", "loudnorm=I=-15:TP=-1.5:LRA=14,aresample=48000", "-c:v", "libx264", "-preset", "veryfast", "-crf", "21", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "224k", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    for k in range(len(S)):
        base = back(k); n0, n1 = round(starts[k] * F), round((starts[k] + S[k][4]) * F); a, b = int(starts[k] * R), int((starts[k] + S[k][4]) * R); seg = mono[a:b]; N = 224
        env = np.array([np.sqrt(np.mean(q ** 2) + 1e-12) for q in np.array_split(seg, N)]); env = env / (env.max() + 1e-9)
        both = []
        for c in ("#5b4a63", "#ffcb3d"):
            im = base.copy(); d = ImageDraw.Draw(im)
            for q in range(N): x = 80 + q * 5; h = 3 + env[q] * 105; d.rounded_rectangle((x, 500 - h, x + 3, 500 + h), 2, fill=c)
            both.append(np.array(im))
        for n in range(n0, n1):
            if p is None and n != int(float(sys.argv[sys.argv.index("--still") + 1]) * F): continue
            x = 80 + 5 * int((n - n0) / max(1, n1 - n0) * N + 1); im = both[0].copy(); im[380:620, :x] = both[1][380:620, :x]
            if p: p.stdin.write(im.tobytes())
            else: Image.fromarray(im).save(out[:-4] + ".png")
    if p: p.stdin.close(); p.wait()
main()
