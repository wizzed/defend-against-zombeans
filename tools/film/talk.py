"""Two friends talking over the film, from a written chat.
Scenes start with '# seconds name' ('new' behind the name: begin a new recording there). Lines: 'A: text', 'B: text'.
A scene is heard as it was spoken, in one piece: lines taken from different takes sound like machines.
python talk.py speak script.txt [takes]          makes the takes that are missing
python talk.py who script.txt                    checks that nobody swapped voices
python talk.py mix script.txt out.wav seconds    picks a take for every chunk and lays the scenes under the film"""
import sys, re, json, os, hashlib, glob, difflib
LAB = os.environ.get("VOICE_LAB") or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "zombean-voice-lab"))
import numpy as np, soundfile as sf
R = 24000
def read(path):
    out = []
    for l in open(path, encoding="utf-8"):
        l = l.strip()
        if not l or l.startswith("//"): continue
        if l[0] == "#": q = l[1:].split(); out.append(dict(t=float(q[0]), name=q[1], lines=[], new="new" in q[2:])); continue
        m = re.match(r"([AB])\s*([-+@][\d.]+)?\s*:\s*(.*)", l); assert m, l; out[-1]["lines"].append((0 if m[1] == "A" else 1, m[2] or "", m[3]))
    return out
def spoken(sc):
    """Two lines in a row by the same friend are one turn: a second mark would make the voices swap."""
    # Dia2 gives the first words to voice one, whatever the mark says: A always opens, with a word that is cut off again.
    out, was = ("", None) if sc["lines"][0][0] == 0 else ("[S1] Okay, so.", 0)
    for s, _, t in sc["lines"]: out += " " + t if s == was else ("\n" if out else "") + "[S%d] %s" % (s + 1, t); was = s
    return out
def group(scenes, words=165):
    """Neighbouring scenes are spoken in one go, up to about 70 seconds: the mood carries over, and it is much faster."""
    out = []
    for sc in scenes:
        n = sum(len(t.split()) for _, _, t in sc["lines"])
        if not out or out[-1]["n"] + n > words or sc.get("new"): out.append(dict(name="g_" + sc["name"], lines=[], of=[], n=0))
        out[-1]["lines"] += sc["lines"]; out[-1]["of"] += [(sc["name"], i) for i in range(len(sc["lines"]))]; out[-1]["n"] += n
    return out
def key(sc, k): return "talk/%s_%s_%d" % (sc["name"], hashlib.md5(spoken(sc).encode()).hexdigest()[:6], k)
def speak(path, takes=2):
    from voice import Pair; import time
    p = None; todo = [(sc, k) for k in range(takes) for sc in group(read(path)) if not os.path.exists(key(sc, k) + ".wav")]; t0 = time.time(); total = 0
    for n, (sc, k) in enumerate(todo):
        p = p or Pair(); d = p.say(spoken(sc), key(sc, k) + ".wav", 100 * k + n + 7, graph=True); total += d; print("%d/%d %s take %d: %.1f s  (%.0f s spent, %.1fx)" % (n + 1, len(todo), sc["name"], k, d, time.time() - t0, (time.time() - t0) / total), flush=True)
def marks(sc, k):
    """Where every line of a take begins: the quietest moment near the time the voice model gives."""
    f = key(sc, k); x, r = sf.read(f + ".wav"); assert r == R; ts = json.load(open(f + ".json")); e = np.sqrt(np.convolve(x ** 2, np.ones(720) / 720, "same")) + 1e-6; lead = 0 if sc["lines"][0][0] == 0 else 2
    def quiet(q, first):
        a, b = int(max(first, q - .4) * r), int((q + .4) * r); c = np.arange(a, min(b, len(x)), 120)
        return int(c[np.argmin(np.log(e[c] + 4e-4) + 5.5 * abs(c / r - q + .04))]) if len(c) else len(x)
    at = [quiet(ts[lead][1], 0) if lead else 0]; i = lead
    for s, _, t in sc["lines"][:-1]: i += len(t.split()); at.append(quiet(ts[i][1] if i < len(ts) else len(x) / r, at[-1] / r + .1))
    return x, e, at + [len(x)]
def trim(x, e, a, b):
    w = np.where(e[a:b] > .006)[0]; y = x[a:b].copy()
    if len(w): y = y[max(0, w[0] - 700):min(len(y), w[-1] + 2400)]
    n = min(240, len(y) // 2); y[:n] *= np.linspace(0, 1, n); y[len(y) - n:] *= np.linspace(1, 0, n); return y
def cut(sc, k):
    """Line by line. Only to check a take, never to be heard."""
    x, e, at = marks(sc, k); return [trim(x, e, a, b) for a, b in zip(at, at[1:])]
def whole(sc, k):
    """Scene by scene, as spoken: everything inside a scene stays one piece."""
    x, e, at = marks(sc, k); of = [n for n, _ in sc["of"]]; first = [i for i in range(len(of)) if i == 0 or of[i] != of[i - 1]]
    return {of[i]: trim(x, e, at[i], at[j]) for i, j in zip(first, first[1:] + [len(of)])}
norm = lambda s: re.sub(r"[^a-z' ]", " ", re.sub(r"\(.*?\)", " ", s.lower().replace("zombies", "zombeans").replace("zom-beans", "zombeans"))).split()
def judge(scenes, takes):
    """One take per chunk, whole. Out go takes with lost words, swapped voices or no room; among the rest the liveliest one wins, not the clearest."""
    os.environ["PATH"] = os.path.join(sys.prefix, "Lib", "site-packages", "torch", "lib") + os.pathsep + os.environ["PATH"]
    from faster_whisper import WhisperModel; from apart_lib import colour; from scipy.signal import resample_poly
    d = os.path.expanduser("~/.cache/huggingface/hub/models--Systran--faster-whisper-small.en/snapshots/"); m = WhisperModel(d + os.listdir(d)[0], device="cuda", compute_type="float16"); ref = [colour(*sf.read(LAB + "/ref/s%d.wav" % k)) for k in (1, 2)]
    T = {s["name"]: s for s in scenes}; room = {a["name"]: (b["t"] if b else TOTAL) - a["t"] for a, b in zip(scenes, scenes[1:] + [None])}; out = {}
    for sc in group(scenes):
        rows = []
        for k in range(takes):
            if not os.path.exists(key(sc, k) + ".wav"): continue
            W = whole(sc, k); bad = []; swaps = 0; L = cut(sc, k)
            for (s, _, t), y in zip(sc["lines"], L):
                if len(y) > R * .9: c = colour(y, R); q = [np.linalg.norm(c - v) for v in ref]; swaps += (q[0] < q[1]) != (s == 0)
            hear = []; over = 0.0
            for n, y in W.items():
                g, _ = m.transcribe(np.pad(resample_poly(y, 2, 3), 3000).astype(np.float32), language="en", beam_size=2, hotwords="zombeans bean Steve"); heard = " ".join(q.text for q in g); r = difflib.SequenceMatcher(None, norm(" ".join(t for _, _, t in T[n]["lines"])), norm(heard), autojunk=False).ratio(); hear.append(r); over += max(0, len(y) / R - room[n] + .15)
                if r < .8: bad.append("%s %.2f" % (n, r))
            x = np.concatenate(list(W.values())); f = [f0(y, R) for y in L if len(y) > R * .5]; f = [v for v in f if v]; life = float(np.std(np.log2(f)) if f else 0)
            rows.append((min(hear) * 1.2 + np.mean(hear) - .25 * swaps - .35 * over + .5 * life, k, swaps, over, W)); print("%-12s take %d: words %.2f (worst %.2f), %d swapped, %.1f s too long, life %.2f %s" % (sc["name"], k, np.mean(hear), min(hear), swaps, over, life, " ".join(bad)), flush=True)
        if not rows: print("NO TAKE of", sc["name"]); continue
        b = max(rows, key=lambda q: q[0]); print("   ->", b[1]); out.update({n: y for n, y in b[4].items()})
    return out
def f0(x, r):
    out = []; n = int(.04 * r)
    for i in range(0, len(x) - n, n // 2):
        w = x[i:i + n] * np.hanning(n)
        if np.sqrt((w ** 2).mean()) < .015: continue
        a = np.fft.irfft(abs(np.fft.rfft(w, 4 * n)) ** 2)[:n]; lo, hi = int(r / 500), int(r / 75); q = lo + int(np.argmax(a[lo:hi]))
        if a[q] > .5 * a[0]: out.append(r / q)
    return float(np.median(out)) if len(out) > 5 else 0.0
def lay(scenes, best, total):
    tr = np.zeros(int(total * R)); end = 0.0; talk = 0.0; gaps = []
    for sc in scenes:
        if sc["name"] not in best: continue
        # A scene that runs over pushes the next one back a little instead of being talked over.
        y = best[sc["name"]]; a = max(sc["t"], end + .12)
        if a > sc["t"] + .3: print("  LATE %-9s by %.1f s" % (sc["name"], a - sc["t"]))
        if a - end > 3.5: gaps.append("%.1f before %s" % (a - end, sc["name"]))
        y = y * min(4, 10 ** (-21 / 20) / (np.sqrt(np.mean(y[abs(y) > .02] ** 2)) + 1e-6)); j = int(a * R); y = y[:max(0, len(tr) - j)]; tr[j:j + len(y)] += y; end = a + len(y) / R; talk += len(y) / R
    print("talk %.0f s of %.0f; quiet: %s" % (talk, total, ", ".join(gaps))); return tr
def who(path, takes=4):
    """Which lines came out in the other one's voice, take by take. Many in a row: split there, with "new" after the scene's name."""
    from apart_lib import colour
    ref = [colour(*sf.read(LAB + "/ref/s%d.wav" % k)) for k in (1, 2)]
    for k in range(takes):
        for sc in group(read(path)):
            if not os.path.exists(key(sc, k) + ".wav"): continue
            row = ""
            for (s, _, t), y in zip(sc["lines"], cut(sc, k)):
                if len(y) < R * .9: row += "."; continue
                c = colour(y, R); d = [np.linalg.norm(c - q) for q in ref]; row += "AB"[s] if (d[0] < d[1]) == (s == 0) else "x"
            print("take %d %-14s %s" % (k, sc["name"], row))
if __name__ == "__main__":
    if sys.argv[1] == "who": who(sys.argv[2])
    elif sys.argv[1] == "speak": speak(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 2)
    else:
        TOTAL = float(sys.argv[4]); sc = [q for q in read(sys.argv[2]) if q["t"] < TOTAL]; tr = lay(sc, judge(sc, 8), TOTAL); sf.write(sys.argv[3], tr, R)
