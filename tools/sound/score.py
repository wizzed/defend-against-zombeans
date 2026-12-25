"""The band: notes, players with human timing, a mixing desk with rooms, seamless loops and stems."""
import os, re, sys
import numpy as np
# numba caches remember modules by the name they were first compiled under, with or without the folder: let both be found.
sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "instruments"))
from dsp import *
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def midi(s): m = re.fullmatch(r"([A-G])([#b]*)(-?\d)", s); return 12 * (int(m[3]) + 1) + NOTE[m[1]] + m[2].count("#") - m[2].count("b")
def line(text, at=0.0, vel=.7):
    """'A4:1 C5:.5 r:.5 E5+G5:1! D5:.5? F5:1~' to [(beat, [midi], beats, vel, mark)]. r rest, + chord, ! accent, ? ghost, ~ slur into the next, . staccato, | ignored."""
    out = []; t = at
    for w in text.replace("|", " ").split():
        m = re.fullmatch(r"([^:]+):([\d./]*\d)([!?~.]*)", w); assert m, "cannot read " + w; d = eval(m[2]); k = m[3]
        if m[1] != "r": out.append((t, [midi(n) for n in m[1].split("+")], d * (.5 if "." in k else 1), min(1, vel + (.2 if "!" in k else 0) - (.3 if "?" in k else 0)), k))
        t += d
    return out
def shift(notes, beats=0.0, semis=0, vel=0.0): return [(b + beats, [m + semis for m in ms], d, min(1, max(.05, v + vel)), k) for b, ms, d, v, k in notes]
class Player:
    """One musician and one channel on the desk.
    inst(midi, seconds, vel, g, mark) -> sound. g is a fresh random generator for every note, so no two notes are identical."""
    def __init__(s, song, name, inst, gain=0.0, pan=0.0, send=None, stem="bed", loose=.008, late=0.0, touch=.07, fx=None, breath=0.0):
        s.song, s.name, s.inst, s.gain, s.pan, s.send, s.stem, s.loose, s.late, s.touch, s.fx, s.breath = song, name, inst, gain, pan, send or {}, stem, loose, late, touch, fx, breath; s.buf = np.zeros((song.n + song.tail, 2)); s.g = rng(sum(ord(c) * (i + 1) for i, c in enumerate(name)) + song.seed); s.drift = 0.0
    def play(s, notes, strum=0.0):
        """loose: spread of timing in seconds. late: always behind (+) or ahead (-). strum: seconds between the notes of a chord.
        People do not scatter around the beat, they lean: most of the looseness wanders slowly from note to note.
        breath (0 to 1, for every part that sings) shapes each phrase like one breath: soft pick-up, a crest at its most important note, a fading end."""
        arc = s.arcs(notes) if s.breath else [0.0] * len(notes)
        for (b, ms, d, v, k), db in zip(notes, arc):
            s.drift = .85 * s.drift + s.g.normal(0, s.loose * .7); t = s.song.at(b) + s.late + s.drift + s.g.normal(0, s.loose * .7); ln = max(.03, s.song.at(b + d) - s.song.at(b))
            for i, m in enumerate(ms if strum >= 0 else ms[::-1]): s.put(s.inst(m, ln, float(np.clip(v + db * .018 + s.g.normal(0, s.touch), .05, 1)), rng(int(s.g.integers(1 << 31))), k) * amp(db), t + i * abs(strum) * s.g.uniform(.7, 1.3))
        return s
    def arcs(s, notes):
        """dB for every note. A phrase ends where the player rests, or after about eight beats at its longest note."""
        o = sorted(range(len(notes)), key=lambda i: notes[i][0]); out = [0.0] * len(notes); ph = []; cur = []
        for i in o:
            if cur:
                j = cur[-1]; gap = notes[i][0] - notes[j][0] - notes[j][2]; run = notes[i][0] - notes[cur[0]][0]
                if gap > .45 or (run > 7.5 and notes[j][2] >= 1) or run > 14: ph.append(cur); cur = []
            cur.append(i)
        if cur: ph.append(cur)
        for c in ph:
            if len(c) < 3: continue
            a = notes[c[0]][0]; e = max(notes[i][0] for i in c); w = [max(notes[i][1]) * .12 + min(2, notes[i][2]) + (1.0 if "!" in notes[i][4] else 0) - 2.5 * abs((notes[i][0] - a) / max(e - a, .01) - .62) for i in c]; top = notes[c[int(np.argmax(w))]][0]
            for i in c: t = notes[i][0]; u = (top - t) / max(top - a, .5) if t < top else (t - top) / max(e - top, .5); out[i] = s.breath * (1.5 - (5.0 if t < top else 5.5) * min(1.0, u) ** 1.6)
        return out
    def put(s, x, t):
        x = stereo(x) if x.ndim == 1 else x; i = max(0, int(round(t * R))) if s.song.once else int(round(t * R)) % s.song.n; j = min(len(s.buf), i + len(x)); s.buf[i:j] += x[:j - i]
class Song:
    """bpm, beats long. swing .5 is straight, .62 lazy, .667 triplets. once: a short piece that ends (then mix with loop=False), not a loop. tempo: optional [(beat, bpm), ...] for a tempo that breathes."""
    def __init__(s, name, bpm, beats, swing=.5, seed=1, tail=6.0, tempo=None, unit=1.0, once=False):
        s.once = once
        s.name, s.bpm, s.beats, s.swing, s.seed, s.unit = name, bpm, beats, swing, seed, unit; g = np.arange(0, beats * 96 + 1) / 96; b = np.interp(g, *zip(*tempo)) if tempo else np.full(len(g), float(bpm)); s._g = g; s._t = np.concatenate([[0], np.cumsum(60 / ((b[1:] + b[:-1]) / 2) / 96)])
        s.n = int(round(s._t[-1] * R)); s.tail = int(tail * R); s.players = []
    def at(s, b):
        w = np.floor(b / s.beats); b = b - w * s.beats; u = s.unit; i = np.floor(b / u); f = b / u - i; f = f / .5 * s.swing if f < .5 else s.swing + (f - .5) / .5 * (1 - s.swing); return float(np.interp((i + f) * u, s._g, s._t) + w * s._t[-1])
    def player(s, *a, **k): p = Player(s, *a, **k); s.players.append(p); return p
    def mix(s, glue=True, loop=True, lufs=-16.0):
        """Returns {stem: audio}. The stems add up to the finished song. The tail rings into the start, so the loop has no seam."""
        stems = {}
        for p in s.players:
            x = p.buf if p.fx is None else pad(p.fx(p.buf), len(p.buf)); x = stereo(x, p.pan) * amp(p.gain); y = x.copy()
            for r, g in p.send.items(): y += pad(wet(x, r), len(y)) * amp(g)
            stems[p.stem] = stems.get(p.stem, 0) + y
        if loop: stems = {k: v[:s.n] + pad(v[s.n:], s.n) for k, v in stems.items()}
        full = sum(stems.values()); full2 = np.concatenate([full[-R * 2:], full]) if loop else full
        if glue:   # one gain curve for the whole band, worked out from the full mix, so the stems still add up
            c = comp(full2, thr=dbfs(full) - 14, ratio=2.0, att=.02, rel=.2); g = (np.abs(c).max(1) + 1e-9) / (np.abs(full2).max(1) + 1e-9); g = g[-len(full):]; stems = {k: (v.T * g).T for k, v in stems.items()}; full = sum(stems.values())
        a = amp(lufs - loud(full)); full = full * a; two = np.concatenate([full, full]) if loop else full; l = limit(two, -1.5); g = (np.abs(l).max(1) + 1e-9) / (np.abs(two).max(1) + 1e-9); g = g[-len(full):]; return {k: (v.T * g).T * a for k, v in stems.items()}
    def save(s, names, **k):
        """names = {"stem": "music_calm", ...}: writes each stem as its own file through desk.save_long."""
        import desk
        st = s.mix(**k)
        for n, x in st.items(): desk.save_long(names[n], x)
        return st
