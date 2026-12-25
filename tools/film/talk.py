"""Turns a written chat into two voice tracks that overlap like real friends.
Script: scenes start with '# seconds name'. Lines: 'A: text', 'B -0.4: text' (starts 0.4 s before the other one is done), 'B @1.5: text' (1.5 s after the other one STARTED, talking over them), 'A +0.8: text' (a pause first).
python talk.py speak script.txt [takes]   makes the takes that are missing
python talk.py mix script.txt out.wav seconds   picks the best take of every line and lays them out"""
import sys, re, json, os, hashlib, glob, difflib
LAB = os.environ.get("VOICE_LAB") or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "zombean-voice-lab"))
import numpy as np, soundfile as sf
R = 24000
def read(path):
    out = []
    for l in open(path, encoding="utf-8"):
        l = l.strip()
        if not l or l.startswith("//"): continue
        if l[0] == "#": q = l[1:].split(); out.append(dict(t=float(q[0]), name=q[1], lines=[])); continue
        m = re.match(r"([AB])\s*([-+@][\d.]+)?\s*:\s*(.*)", l); assert m, l; out[-1]["lines"].append((0 if m[1] == "A" else 1, m[2] or "", m[3]))
    return out
def spoken(sc): return "\n".join("[S%d] %s" % (s + 1, t) for s, _, t in sc["lines"])
def group(scenes, words=165):
    """Neighbouring scenes are spoken in one go, up to about 70 seconds: the mood carries over, and it is much faster."""
    out = []
    for sc in scenes:
        n = sum(len(t.split()) for _, _, t in sc["lines"])
        if not out or out[-1]["n"] + n > words: out.append(dict(name="g_" + sc["name"], lines=[], of=[], n=0))
        out[-1]["lines"] += sc["lines"]; out[-1]["of"] += [(sc["name"], i) for i in range(len(sc["lines"]))]; out[-1]["n"] += n
    return out
def key(sc, k): return "talk/%s_%s_%d" % (sc["name"], hashlib.md5(spoken(sc).encode()).hexdigest()[:6], k)
def speak(path, takes=2):
    from voice import Pair; import time
    p = None; todo = [(sc, k) for k in range(takes) for sc in group(read(path)) if not os.path.exists(key(sc, k) + ".wav")]; t0 = time.time(); total = 0
    for n, (sc, k) in enumerate(todo):
        p = p or Pair(); d = p.say(spoken(sc), key(sc, k) + ".wav", 100 * k + n + 7, graph=True); total += d; print("%d/%d %s take %d: %.1f s  (%.0f s spent, %.1fx)" % (n + 1, len(todo), sc["name"], k, d, time.time() - t0, (time.time() - t0) / total), flush=True)
def cut(sc, k):
    """The take, split into its lines at the quietest moment between two speakers."""
    f = key(sc, k); x, r = sf.read(f + ".wav"); assert r == R; ts = json.load(open(f + ".json")); e = np.sqrt(np.convolve(x ** 2, np.ones(480) / 480, "same")) + 1e-6; at = [0]; i = 0
    for s, _, t in sc["lines"][:-1]:
        i += len(t.split()); q = ts[i][1] if i < len(ts) else len(x) / r; a, b = int(max(at[-1] / r + .1, q - .32) * r), int((q + .12) * r); b = max(b, a + 10); at.append(a + int(np.argmin(e[a:b])) if a < len(x) - 10 else len(x))
    at.append(len(x)); out = []
    for a, b in zip(at, at[1:]):
        y = x[a:b].copy(); w = np.where(e[a:b] > .006)[0]
        if len(w): lo, hi = max(0, w[0] - 700), min(len(y), w[-1] + 1500); y = y[lo:hi]
        n = min(240, len(y) // 2); y[:n] *= np.linspace(0, 1, n); y[len(y) - n:] *= np.linspace(1, 0, n); out.append(y)
    return out
norm = lambda s: re.sub(r"[^a-z' ]", " ", re.sub(r"\(.*?\)", " ", s.lower().replace("zombies", "zombeans").replace("zom-beans", "zombeans"))).split()
def judge(scenes, takes):
    """For every line the best take: the words are there, the voice is the right one."""
    from faster_whisper import WhisperModel; from apart_lib import colour
    d = os.path.expanduser("~/.cache/huggingface/hub/models--Systran--faster-whisper-small.en/snapshots/"); m = WhisperModel(d + os.listdir(d)[0], device="cpu", compute_type="int8", cpu_threads=6); ref = [colour(*sf.read(LAB + "/ref/s%d.wav" % k)) for k in (1, 2)]; best = {}; memo = json.load(open("talk/memo.json")) if os.path.exists("talk/memo.json") else {}
    for sc in group(scenes):
        for k in range(takes):
            if not os.path.exists(key(sc, k) + ".wav"): continue
            for i, y in enumerate(cut(sc, k)):
                s, _, t = sc["lines"][i]; h = "%s:%d:%d" % (key(sc, k), i, len(y))
                if h not in memo:
                    from scipy.signal import resample_poly
                    if len(y) < 1200: memo[h] = [-1.0, ""]
                    else:
                        g, _ = m.transcribe(np.pad(resample_poly(y, 2, 3), 3000).astype(np.float32), language="en", beam_size=2, hotwords="zombeans bean"); heard = " ".join(q.text for q in g); w = norm(t); ok = difflib.SequenceMatcher(None, w, norm(heard), autojunk=False).ratio() if w else 1.0; ok = max(ok, .7) if len(w) < 3 and len(y) > .25 * R else ok
                        v = 0.0
                        if len(y) > 1.0 * R: c = colour(y, R); dd = [np.linalg.norm(c - q) for q in ref]; v = float(np.clip((dd[1 - s] - dd[s]) / 6, -1, 1))
                        rate = len(y) / R / max(1, len(t.split())); memo[h] = [ok + .25 * v - (.4 if rate > .75 and len(t.split()) > 3 else 0) - (.3 if (abs(y) > .99).sum() > 30 else 0), heard.strip()]
                a = memo[h]
                n = sc["of"][i]
                if n not in best or a[0] > best[n][0]: best[n] = (a[0], k, a[1], y)
    json.dump(memo, open("talk/memo.json", "w")); return best
def lay(scenes, best, total):
    tr = np.zeros((2, int(total * R))); subs = []; g = np.random.default_rng(3); talk_over = 0.0
    for n, sc in enumerate(scenes):
        pa = pb = sc["t"]; free = [0.0, 0.0]
        for i, (s, how, t) in enumerate(sc["lines"]):
            y = best[sc["name"], i][3]; L = len(y) / R
            a = pb + g.uniform(-.06, .16) if not how else pa + float(how[1:]) if how[0] == "@" else pb + float(how)
            if i == 0: a = sc["t"]
            a = max(a, free[s] + .03, 0); lvl = 10 ** (-21 / 20) / (np.sqrt(np.mean(y[abs(y) > .02] ** 2)) + 1e-6 if (abs(y) > .02).any() else 1); j = int(a * R); y = y[:max(0, tr.shape[1] - j)]; tr[s, j:j + len(y)] += y * min(4, lvl); free[s] = a + L; subs.append((a, a + L, s, t))
            # A word thrown in does not end the other one's sentence.
            if how[:1] == "@" and a + L < pb: talk_over += L; continue
            talk_over += max(0, min(pb, a + L) - a) if i else 0; pa, pb = a, max(a + L, pb if how[:1] == "@" else 0)
        end = max(free); nx = scenes[n + 1]["t"] if n + 1 < len(scenes) else total
        if end > nx - .1: print("  TOO LONG %-10s ends %.1f, next starts %.1f" % (sc["name"], end, nx))
        elif "-v" in sys.argv: print("  %-10s %.1f - %.1f, then %.1f s quiet" % (sc["name"], sc["t"], end, nx - end))
    print("speech %.0f s of %.0f, both at once %.0f s" % (sum(b - a for a, b, _, _ in subs), total, talk_over)); return tr, subs
if __name__ == "__main__":
    if sys.argv[1] == "speak": speak(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 2)
    else:
        sc = read(sys.argv[2]); b = judge(sc, 6)
        for (n, i), q in b.items():
            if q[0] < .85: print("  weak %.2f %s %d: %s  =>  %s" % (q[0], n, i, next(c for c in sc if c["name"] == n)["lines"][i][2][:70], q[2][:70]))
        tr, subs = lay(sc, b, float(sys.argv[4])); sf.write(sys.argv[3], tr.T, R); json.dump(subs, open(sys.argv[3][:-4] + ".json", "w"))
