"""The quiet side of the war: evening on the porch, the air of the three weathers, and one very bad loudspeaker.
python tools/sound/songs/quiet.py [music_calm] [relax] [storm] [crimson] [decoy_music]   (no name: everything)
python tools/sound/songs/quiet.py music_calm whistle bass                                 (only prepares these players)

music_calm   F major with a shadow of D minor, a slow waltz that breathes, 67 bars, about two minutes, then round again.

The tune says the bean motif twice: once in the sun (C F A G F), once in the shade (A D F E D). Everything else follows from that.
F F Dm Dm | Bb F/A Gm7 C7 | F A7 Dm D7 | Gm Bbm6 F-C7 F        the Bbm6 is where it hurts a little

bar  0- 3  Porch      Somebody finds five notes on a guitar. That is all there is.
bar  4-19  Tune I     Whistle over the guitar. The bass sits down at bar 12, the clarinet clears its throat in the gaps.
bar 20-27  Shade I    D minor. The clarinet says it seriously, accordion breathes under it, brushes stir.
bar 28-35  Shade II   The guitar sings alone, low clarinet holds a hand under it. Nobody else.
bar 36-47  Tune II    The fiddle takes the tune, the whistler butts in. It climbs and climbs, and on the last step before the top ...
bar 48-50  Hush       ... something groans, far out. Nobody moves. One string, a question. The whistler tries the last three notes again.
bar 51-54  Relief     The top of the tune after all, arm in arm.
bar 55-62  Tune III   All of them on the porch, dancing a bit. The band waits for the whistler's last note.
bar 63-66  Fence      Out there somebody hums the end of the tune. Wrong side of the wall. Guitar pretends not to notice.

Ambiences: gusts, grains, contacts, throats, each laid down one by one into a loop that closes on itself."""
import hashlib, os, sys
_H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); sys.path[:0] = [_H]
import numpy as np
from numba import njit
from score import *
from desk import save, save_long, TARGETS
TMP = os.path.join(ROOT, "build", "sound", "tmp", "quiet")

# ================================================================ how music is written down here
def w(bar, text, pick=0.0, vel=.55, meter=3):
    """`line` from a bar on, with hairpins: a bare number like 55 is a dynamic (.55), between two of them it grows or fades. | must fall on a bar line."""
    t0 = bar * meter - pick; t = t0; pts = []; ns = []
    for tok in text.split():
        if tok == "|": assert abs(t / meter - round(t / meter)) < 1e-6, "bar line off after bar %d: %s at %.3f" % (bar, text, t / meter); continue
        if tok.isdigit(): pts.append((t, int(tok) / 100)); continue
        ns += line(tok, t, 0.0); t += eval(re.fullmatch(r"[^:]+:([\d./]*\d)[!?~.]*", tok)[1])
    assert abs(t / meter - round(t / meter)) < 1e-6 or pick, "does not end on a bar line: %d %s" % (bar, text)
    pts = pts or [(t0, vel)]; return [(b, ms, d, float(np.clip(np.interp(b, *zip(*pts)) + (.13 if "!" in k else 0) - (.18 if "?" in k else 0), .06, 1)), k) for b, ms, d, _, k in ns]
def hits(bar, text, step=.5, m=60, meter=3):
    """One hand on a grid: '6 . 4? 8!' loudness in tenths and a mark, 75 = .75, 7@81 picks the size, 6-2 lasts two steps."""
    out = []; t = bar * meter
    for tok in text.replace("|", " ").split():
        if tok != ".": q = re.fullmatch(r"(\d+)(?:@(\d+))?(?:-([\d.]+))?([!?~.]*)", tok); assert q, tok; v = int(q[1]); out.append((t, [int(q[2] or m)], step * float(q[3] or 1), v / (100 if v > 9 else 10), q[4]))
        t += step
    return out
GTR = {k: [midi(n) for n in v.split()] for k, v in {"F": "F2 C3 A3 C4 F4", "Fa": "A2 F3 A3 C4 F4", "Fh": "F2 C3 F3 C4 A4", "Dm": "D3 A3 D4 F4 A4", "Dml": "D3 A3 D4 F4 F4", "Dmc": "C3 A3 D4 F4 A4", "Bb": "A#2 F3 A#3 D4 F4", "Gm": "G2 D3 A#3 D4 G4",
    "Gm7": "G2 F3 A#3 D4 F4", "C7": "C3 G3 A#3 E4 G4", "C7s": "C3 G3 A#3 D4 F4", "A7": "A2 G3 C#4 E4 A4", "A7e": "E2 G3 C#4 E4 A4", "D7": "F#2 C3 A3 D4 F#4", "Bbm": "A#2 G3 A#3 C#4 F4", "Fc": "C3 A3 C4 F4 A4", "Em5": "E3 A#3 D4 G4 A#4", "Dmf": "F2 A3 D4 F4 A4"}.items()}
def pick(bar, text, vel=1.0):
    """The guitar's right hand. A chord name, then six eighths: which strings (1 low to 5 high) go down together, '.' lets them ring, 'r' rolls all five.
    Thumb heavier than fingers, the highest string of a grip on top; strings ring to the end of the bar and a little over."""
    out = []; t = bar * 3.0; ch = None; end = 0
    for tok in text.replace("|", " ").split():
        if tok in GTR: ch = GTR[tok]; end = np.floor(t / 3 + 1e-6) * 3 + 3; continue
        if tok not in ".0":
            q = re.fullmatch(r"([1-5r]+)([!?~.]*)", tok); strings = "12345" if "r" in q[1] else q[1]; on = (t % 3) == 0
            for i, c in enumerate(strings):
                v = (.56 if c == "1" else .37 + (.07 if i == len(strings) - 1 else 0)) + (.05 if on else 0); out.append((t + i * (.055 if "r" in q[1] else .012), [ch[int(c) - 1]], end - t + (.25 if c != "1" else .05), float(np.clip(v * vel + (.12 if "!" in q[2] else 0) - (.12 if "?" in q[2] else 0), .08, 1)), "~" + ("." if "." in q[2] else "")))
        t += .5
    return out
def bowed(p, notes):
    """The strings' legato knows nothing of Player.breath: the arc of the phrase goes into the weight of the bow here."""
    from instruments.strings import legato
    ns = sorted(notes, key=lambda n: n[0]); return legato(p, [(b, ms, d, float(np.clip(v * amp(db * .8), .08, 1)), k) for (b, ms, d, v, k), db in zip(ns, p.arcs(ns) if p.breath else [0] * len(ns))])
def whistled(p, notes):
    """Air first: before every phrase that starts after a rest the whistler draws breath, more before a long one."""
    p.play(notes); o = sorted(notes, key=lambda n: n[0]); g = rng(8); last = -9
    for n in o:
        if n[0] - last > 1.4 and n[0] > 1: L = g.uniform(.28, .42); e = np.interp(T(L) / L, [0, .5, .85, 1], [0, 1, .55, 0]) ** 1.5; x = svf(bp(pink(L, g), 700, 5200, 1) * e, np.linspace(1300, 2400, len(e)), .8, "band"); p.put(x * .05 * g.uniform(.6, 1), p.song.at(n[0]) - L - .05)
        last = n[0] + n[2]
def rides(S, *pts, meter=3):
    """A hand on the fader: (bar, dB), ... who leads comes forward, the others step back just before."""
    def f(x):
        t = np.arange(len(x)) / R % S._t[-1]; at = []; db = []
        for i, (b, g) in enumerate(pts): u = S.at(b * meter - 1e-6) if b else 0.0; at += [u - (.35 if i else 0), u + (.02 if i else 0)]; db += [pts[i - 1][1] if i else g, g]
        return (x.T * amp(np.interp(t, at, db))).T
    return f
class Desk:
    """Player by player, so that memory stays small, and every dry take is kept in build/sound/tmp until its notes change."""
    def __init__(s, make, name): s.make, s.name, s.S, s.sum, s.score, s.solo, s.parts = make, name, make(), 0, {}, {}, []
    def part(s, name, inst, notes, gain=0.0, pan=0.0, send=None, how=None, fx=None, **k): s.parts.append((name, inst, sorted((n for p in notes for n in p), key=lambda n: n[0]), gain, pan, send or {}, how or Player.play, fx, k)); s.score[name] = s.parts[-1][2]
    def take(s, q):
        name, inst, notes, gain, pan, send, how, fx, k = q; os.makedirs(TMP, exist_ok=True); S = s.make(); key = hashlib.md5(repr((notes, sorted(k.items()), S.n, S.seed, float(S._t.sum()), S.swing, inst.__class__.__name__, getattr(inst, "__qualname__", ""), how.__qualname__, name)).encode()).hexdigest()[:10]; path = os.path.join(TMP, "%s_%s_%s.npy" % (s.name, name, key))
        if not os.path.exists(path):
            for f in os.listdir(TMP):
                if f.startswith("%s_%s_" % (s.name, name)): os.remove(os.path.join(TMP, f))
            p = Player(S, name, inst() if getattr(inst, "late_import", False) else inst, **k); how(p, notes); np.save(path, p.buf.astype(np.float32))
        return np.load(path).astype(float)
    def mix(s, lufs, want=None, glue=True):
        S = s.S; tot = np.zeros((S.n + S.tail, 2))
        for q in s.parts:
            name, _, _, gain, pan, send, _, fx, _ = q
            if want and name not in want: continue
            x = s.take(q); x = stereo(pad(fx(x), len(x)) if fx else x, pan) * amp(gain); y = x.copy()
            for r, g in send.items(): y += pad(wet(x, r), len(y)) * amp(g)
            s.solo[name] = (y[:S.n] + pad(y[S.n:], S.n)).astype(np.float32); tot += y
        if want: return None
        p = S.player("sum", None); p.buf = tot; return S.mix(glue=glue, lufs=lufs)["bed"]

# ================================================================ music_calm
def calm_song():
    # Nobody counts here. Phrases lean forward and settle; the band waits at the end of the shade, in the hush, and for the last note.
    T_ = [(0, 80), (3, 86), (6, 94), (12, 96), (33, 98), (36, 95), (48, 99), (54, 95), (59, 88), (60, 92), (72, 95), (82, 88), (84, 88), (94, 92), (104, 84), (108, 93), (120, 98), (141, 102), (143.5, 98), (144, 88), (150, 82), (152, 74), (153, 86), (156, 96), (162, 90), (165, 98), (174, 104), (180, 100), (183, 90), (185, 72), (186, 70), (188, 82), (195, 86), (200, 78), (201, 80)]
    return Song("calm", 95, 201, swing=.53, seed=12, tail=6.0, tempo=T_)
def calm():
    from instruments.strings import nylon, ukulele, upright, fiddle, strums
    from instruments.winds import whistling, clarinet, accordion, groan, legato as slur
    from instruments.struck import brush
    D = Desk(calm_song, "calm"); S = D.S; P = D.part
    near, wide, far = {"porch": -11, "plate": -27}, {"porch": -8, "plate": -24}, {"porch": -9, "hall": -21}

    # The whistler. Leads in 4-19 and 50-62; in between only a grin.
    P("whistle", slur(whistling), [
        w(4, "46 C6:.5~ F6:.5~ | 58 A6:2~ G6:1 | 50 F6:1.5 r:.5 44 A5:.5~ D6:.5~ | 54 F6:2~ E6:1 | 44 D6:1.5 r:.5 46 C6:.5~ D6:.5~", 1),
        w(8, "54 F6:1~ 58 G6:1~ F6:.5~ D6:.5~ | 50 C6:1.25~ A5:.5 r:1.25 | 48 A#5:1~ D6:1~ 56 F6:1~ | 58 E6:1.75 r:.25 50 C6:.5~ F6:.5~"),
        w(12, "64 A6:2~ G6:1 | 54 E6:1.5 r:.5 48 A5:.5~ D6:.5~ | 58 F6:2~ E6:1 | 50 D6:1.25 r:.25 52 D6:.5~ F#6:.5~ A6:.5~"),
        w(16, "72 A#6:1.5~ A6:.5~ 60 G6:1 | 56 G6:1~ F6:1~ 46 C#6:1 | 46 C6:1 60 A6:1~ G6:1~ | 50 F6:2.25 r:.75"),
        w(39, "r:1.25 44 F6:.25~ E6:.25~ D6:.75~. r:.5 | r:3 | r:1.5 46 C6:.5~ F6:.5~ A6:.5~ | 50 G6:1.25 r:1.75 | r:1 48 G6:.25~ F6:.25~ E6:.5. r:1 | r:3 | r:1 50 C#6:.5~ E6:.75 r:.75 | r:3"),
        w(47, "r:1.5 60 D6:.5~ F#6:.5~ 66 A6:.3. r:.2"),
        w(50, "r:.75 30 D6:.75~ F#6:.75~ 38 A6:.75~ | 60 A#6:1.75~ A6:.25~ 54 G6:1 | 54 G6:1~ F6:1~ 44 C#6:1 | 46 C6:1 58 A6:1~ G6:1~ | 52 F6:1.5 r:.5 56 C6:.5~ F6:.5~"),
        w(55, "70 A6:1.5~ A#6:.25~ A6:.25~ G6:1 | 62 E6:1.25 r:.75 54 A5:.5~ D6:.5~ | 66 F6:1.5~ G6:.25~ F6:.25~ E6:1 | 58 D6:1 r:.5 58 D6:.5~ F#6:.5~ A6:.5~"),
        w(59, "78 C7:1~ A#6:1~ 66 G6:.75 r:.25 | 66 A#6:1~ G6:.5~ F6:.5~ 52 C#6:.9 r:.1 | 50 C6:1 64 A6:1~ 58 G6:1~ | 46 F6:2.25 r:.75")],
      5.0, -.05, {"porch": -10, "plate": -23}, how=whistled, loose=.016, late=.012, touch=.035, breath=.9, fx=lambda x: rides(S, (0, 0), (39, -3), (47, -1), (55, 1))(x))

    # The guitar. Never stops for long, never plays two bars alike; sings itself in 28-35.
    P("guitar", nylon, [
        [(0.0, [midi("C4")], .6, .50, "~"), (.52, [midi("F4")], .6, .52, "~"), (1.0, [midi("F2")], 2.4, .40, "~"), (1.03, [midi("A4")], 2.0, .68, "~"), (3.0, [midi("C3")], 1.6, .36, "~"), (3.04, [midi("G4")], 1.0, .56, "~"), (4.0, [midi("F4")], 2.2, .50, "~"), (4.5, [midi("A3")], 1.8, .30, "~"), (5.0, [midi("C4")], 1.4, .32, "~")],
        pick(2, "F 1 . 3 4 5 4 | Fh 1 . 34 . 4 .", .95),
        pick(4, "F 1 . 34 5 4 . | F 1 3 4 5 45 . | Dm 1 . 34 . 5 3 | Dml 1 2 3 4 3 . | Bb 1 . 34 5 34 . | Fa 1 . 3 5 4 3 | Gm7 1 . 34 . 345 . | C7 1 3 4 5 4 3", .92),
        pick(12, "F 1 . 34 5 45 . | A7e 1 . 34 5 4 3 | Dm 1 2 345 . 45 . | D7 1 . 34 5 . . | Gm r . . 3 45 . | Bbm 1 . 34 5 4 . | Fc 1 . 345 . C7 34 . | F 1 3 4 5 . .", .98),
        pick(20, "Dm 1 . 34 . 34 . | Dmc 1 . 34 . 34 . | Bb 1 . 34 . 45 . | Fa 1 . 34 . 34 3 | Gm 1 . 34 . 34 . | Dmf 1 . 34 . 34 . | Em5 1 . 34 . 4 3 | A7 r . . . . .", .80),
        pick(28, "Dm 1 . 2 3 . 2 | Dmc 1 . 2 . 3 . | Bb 1 . 2 3 . 2 | Fa 1 . 2 . 3 . | Gm7 1 . 2 3 . . | Bbm 1 . 2 3 . 2 | Fc 1 . 2 . 3 . | C7 1 . 2 3 . .", .78),
        pick(36, "F 1 . 34 5 34 . | F 1 . 345 . 4 3 | Dm 1 . 34 5 34 . | Dm 1 3 4 5 4 . | Bb 1 . 34 5 34 . | Fa 1 . 345 . 34 3 | Gm7 1 . 34 5 34 . | C7 1 3 4 5 45 .", 1.0),
        pick(44, "F 1 . 345 . 34 . | A7e 1 . 345 . 34 5 | Dm 1 2 345 . 345 . | D7 r! . 345 . 345! .", 1.1),
        [(149.1, [midi("D3")], 2.2, .22, "~")], pick(50, "D7 r? . . . . .", .62),
        pick(51, "Gm r . 34 5 34 . | Bbm 1 . 34 5 34 . | Fc 1 . 345 . C7 34 5 | F 1 3 4 5 45 4", 1.02),
        pick(55, "F 1 . 345 . 345 4 | A7e 1 . 345 . 34 5 | Dm 1 . 345 . 345 4 | D7 1 3 4 5 45 . | Gm r . 345 . 45 . | Bbm 1 . 345 . 45 . | Fc r . 345 . C7 r . | F r . . . . .", 1.1),
        pick(63, "F 1 . 3 4 5 4 | Fa 1 . 34 . 5 . | C7s 1 . 34 . C7 34 . | F r . . . . .", .85)],
      -3.0, -.34, wide, loose=.012, touch=.055, late=0.0, fx=lambda x: rides(S, (0, 2), (4, 0), (36, -2.5), (51, -1.5), (55, -3), (63, .5))(x))
    P("guitar_sings", nylon, [
        w(28, "46 A4:.5~ D4:.5~ | 56 F4:1.5~ G4:.5~ A4:1~ | 62 D5:1.5~ C5:.5~ A4:1~ | 56 A#4:1.5~ A4:.25~ A#4:.25~ 50 G4:.5~ F4:.5~ | 48 A4:1~ 56 C5:1.75~ r:.25", 1),
        w(32, "62 F4+D5:1.5~ C5:.5~ A#4:1~ | 56 G4+C#5:1.5~ A#4:.5~ G4:1~ | 46 A4:.5~ C5:.5~ 62 A4+F5:1~ E5:.5~ D5:.5~ | 56 E4+C5:2.5~ r:.5")],
      1.8, .12, wide, loose=.016, late=.018, touch=.04, breath=.8, fx=lambda x: comp(x, dbfs(x) - 14, 3, .001, .09))   # nails are allowed, needles are not

    # Upright bass: comes late, says little, walks only when the fiddle dances.
    P("bass", upright, [
        w(11, "r:1.5 36 G1:.5? A1:.5 C2:.5~ | 56 F1:2 r:1 | E2:1.75 r:1.25 | 54 D2:2 r:.5 A1:.5? | F#1:2.25 r:.75 | 60 G1:2 D2:1 | A#1:2 r:1 | 56 C2:1.75 r:.25 C2:.75 r:.25 | 54 F1:2.25 r:.75"),
        w(20, "48 D2:2.5 r:.5 | C2:2.5 r:.5 | A#1:2.5 r:.5 | A1:2 r:.5 A1:.5? | 52 G1:2.5 r:.5 | F1:2 A1:1 | E2:2.5 r:.5 | 48 A1:1.5 r:1.5"),
        w(35, "r:1.5 44 C2:.5 D2:.5 E2:.5~ | 64 F2:1.5 r:.5 C2:.75 r:.25 | 60 F1:1.75 r:.25 A1:.75 r:.25 | 64 D2:1.5 r:.5 A1:.75 r:.25 | D2:1 F2:1 D2:.75 r:.25 | 62 A#1:1.5 r:.5 D2:.75 r:.25 | A1:1.5 r:.5 F1:.75 r:.25 | 62 G1:1 A#1:1 D2:1 | 64 C2:1.5 r:.5 E2:.5 C2:.5"),
        w(44, "66 F1:1.5 r:.5 A1:.75 r:.25 | 66 E2:1.5 r:.5 C#2:.75 r:.25 | 68 D2:1 E2:1 F2:1 | 74 F#2:1 D2:1 F#2:.5! r:.5"),
        w(51, "58 G1:2.25 r:.75 | A#1:2 F1:.75 r:.25 | C2:1.5 r:.5 C2:.75 r:.25 | F1:1 A1:1 C2:.75 r:.25"),
        w(55, "70 F2:1.25 r:.75 C2:.75 r:.25 | E2:1.25 r:.75 C#2:.75 r:.25 | 70 D2:1 F2:1 A1:1 | F#2:1.25 r:.25 D2:.5 E2:.5 F#2:.5 | 74 G2:1.25 r:.75 D2:.75 r:.25 | 70 A#1:1.5 r:.5 F1:.75 r:.25 | 64 C2:2 C2:.9 r:.1 | 56 F1:2.5 r:.5")],
      -4.0, .06, {"porch": -13}, loose=.010, late=.004, touch=.05)

    # The clarinet: throat clearing, then the serious part, then the dancing.
    P("clarinet", slur(clarinet), [
        w(9, "r:1.75 40 C5:.25~ D5:.25~ C5:.25~ A4:.25~ F4:.25~ | G4:.9 r:2.1 | r:.5 42 G4:.5~ A#4:.5~ C5:.9 r:.6"),
        w(13, "r:1 42 G4:.5~ A4:.5~ C#5:.75 r:.25 | r:3 | r:.5 42 F#4:.5~ A4:.5 r:1.5"),
        w(17, "40 G4:3~ | 44 A4:1.5~ G4:.5~ A#4:1~ | A4:1 r:.25 50 C5:.25~ C#5:.25~ C5:.25~ A4:.5. 46 A4:.5~"),
        w(20, "56 D5:1.5~ E5:.5~ F5:1~ | 66 A5:2~ G5:.5~ F5:.5 | 52 D5:1.5~ F5:.5~ 66 A#5:1~ | 64 A5:1.5 r:.5 48 C5:.5~ F5:.5~"),
        w(24, "68 A5:2~ G5:1 | 56 F5:1.5 r:.5 46 A4:.5~ D5:.5~ | 58 F5:2~ E5:1~ | 46 C#5:2 r:1"),
        w(29, "r:1 30 D4:2~ | 32 F4:2.5 r:.5 | r:1 32 F4:2~ | 36 D4:2.5 r:.5 | r:1 38 C#4:2~ | C4:2.5 r:.5 | r:1 36 A#3:1.25~ 44 C4:.25~ E4:.25~ G4:.25~"),
        w(51, "44 D5:2.5 r:.5 | C#5:2~ A#4:1 | A4:1~ C5:1~ A#4:1 | A4:.75 r:.25 54 F4:.33~ A4:.33~ C5:.34~ F5:.5. r:.5"),
        w(55, "r:1.5 52 F5:.5. C5:.5. A4:.5. | r:1.25 54 E5:.25~ F5:.25~ E5:.25~ C#5:.5. r:.5 | r:2 56 A5:.5. F5:.5. | r:1 54 A4:.5~ C5:.5~ 62 F#5:.75 r:.25 | r:2 60 D5:.33~ G5:.33~ A#5:.34~ | 54 C#6:1~. r:2 | r:3"),
        w(62, "r:1.25 44 C5:.25~ C#5:.25~ C5:.25~ A4:.5. F4:.5.")],
      1.5, .36, wide, loose=.014, late=-.012, touch=.045, breath=.85, fx=lambda x: rides(S, (0, -2.5), (20, .5), (28, -3.5), (51, -5.5), (62, -1.5))(x))

    # The fiddle: only for dancing.
    P("fiddle", fiddle, [
        w(36, "54 C5:.5~ F5:.5~ | 68 A5:2~ G5:1 | 60 F5:1.5 r:.5 52 A4:.5~ D5:.5~ | 66 F5:1.25~ G5:.25~ F5:.5~ E5:1 | 56 D5:1.5 r:.5 54 C5:.5~ D5:.5 | 62 F5:1~ G5:1 F5:.5~ D5:.5~ | 58 C5:1.25~ A4:.5 r:1.25", 1),
        w(42, "58 A#4:1~ D5:1~ F5:1~ | 66 E5:1.5 r:.5 58 C5:.5~ F5:.5~ | 74 A5:2~ G5:1 | 66 E5:1.25 r:.75 58 A4:.5~ D5:.5~ | 72 F5:1.5~ G5:.25~ F5:.25~ E5:1 | 66 D5:1.25 r:.25 68 D5:.5~ F#5:.5~ 78 A5:.3. r:.2"),
        w(51, "44 G5:1.5~ F5:.5~ D5:1 | 44 C#5:2~ A#4:.75 r:.25 | 42 A4:1~ C5:1~ A#4:1 | 40 A4:1.25 r:1.75"),
        w(55, "56 C5:1.5~ D5:.25~ C5:.25~ A#4:1 | 54 C#5:1.5 r:1.5 | 56 D5:1.5~ E5:.25~ D5:.25~ C5:1 | 54 A4:1 r:.5 F#4:.5~ A4:.5~ D5:.5~ | 62 G5:2~ D5:.75 r:.25 | 58 C#5:1.5~ D5:.5~ A#4:.9 r:.1 | 52 A4:1~ 58 F5:1~ E5:1~ | 46 C5:2.25 r:.75")],
      5.0, .24, {"porch": -8, "plate": -22}, how=bowed, loose=.018, late=-.006, touch=.04, breath=.8, fx=lambda x: eq(rides(S, (0, 0), (51, -8))(x), "peak", 3200, -3.5, .8))

    # The accordion holds the shade, later it dances on two and three.
    P("accordion", accordion, [
        w(20, "30 F3+A3+D4:2.75~ r:.25 | F3+A3+D4:2.75~ r:.25 | 34 F3+A#3+D4:2.75~ r:.25 | F3+A3+C4:2.75~ r:.25 | 38 G3+A#3+D4:2.75~ r:.25 | 34 F3+A3+D4:2.75~ r:.25 | G3+A#3+D4:2.75~ r:.25 | 30 G3+A3+C#4:2.25~ r:.75"),
        w(55, "r:1 44 A3+C4:.5. r:.5 40 A3+C4+F4:.5. r:.5 | r:1 44 G3+C#4:.5. r:.5 40 A3+C#4+E4:.5. r:.5 | r:1 44 A3+D4:.5. r:.5 40 A3+D4+F4:.5. r:.5 | r:1 44 A3+C4:.5. r:.5 42 A3+C4+F#4:.5. r:.5"),
        w(59, "r:1 50 A#3+D4:.5. r:.5 44 A#3+D4+G4:.5. r:.5 | r:1 46 G3+C#4:.5. r:.5 40 A#3+C#4+F4:.5. r:.5 | 34 A3+C4+F4:2~ A#3+C4+E4:.9~ r:.1 | 32 A3+C4+F4:2.25~ r:.75")],
      -1.5, -.6, far, loose=.012, late=-.02, touch=.04)
    P("ukulele", ukulele, [
        w(36, "r:1 46 A4+C5+F5:.5 r:.5 40 A4+C5+F5:.5. r:.5 | r:1 A4+C5+F5:.75 r:1.25 | r:1 46 A4+D5+F5:.5 r:.5 40 A4+D5+F5:.5. r:.5 | r:1 A4+D5+F5:.75 r:1.25 | r:1 46 A#4+D5+F5:.5 r:.5 40 A#4+D5+F5:.5. r:.5 | r:1 A4+C5+F5:.75 r:1.25 | r:1 46 A#4+D5+G5:.5 r:.5 40 A#4+D5+F5:.5. r:.5 | r:1 46 A#4+C5+E5:.5 r:.5 A#4+C5+E5:.5 r:.5"),
        w(44, "r:1 50 A4+C5+F5:.5 r:.5 A4+C5+F5:.5. r:.5 | r:1 G4+C#5+E5:.5 r:.5 G4+C#5+E5:.5. r:.5 | r:1 54 A4+D5+F5:.5 r:.5 A4+D5+F5:.5. r:.5 | r:1 60 A4+C5+F#5:.5 r:.5 64 A4+C5+F#5:.5. r:.5"),
        w(55, "r:1 54 A4+C5+F5:.5 r:.5 48 A4+C5+F5:.5 A4+C5+F5:.5? | r:1 54 G4+C#5+E5:.5 r:.5 48 G4+C#5+E5:.5. r:.5 | r:1 54 A4+D5+F5:.5 r:.5 48 A4+D5+F5:.5 A4+D5+F5:.5? | r:1 54 A4+C5+F#5:.5 r:.5 50 A4+C5+F#5:.5. r:.5 | r:1 58 A#4+D5+G5:.5 r:.5 52 A#4+D5+G5:.5 A#4+D5+G5:.5? | r:1 52 A#4+C#5+G5:.5 r:.5 46 A#4+C#5+F5:.5. r:.5 | r:3 | 40 A4+C5+F5:2 r:1")],
      -3.0, -.7, {"porch": -9}, how=lambda p, n: strums(p, n, .02, up=False), loose=.012, late=.004, touch=.05)

    P("stir", brush, [hits(20, "4-1.9~ . 3-3.6~ . . . " * 8), hits(35, ". . . . 3-1.9~ ."), hits(36, "5-1.9~ . 4-1.8~ . 4-1.8~ . " * 11 + "5-1.9~ . 5-1.8~ . . ."), hits(51, "4-1.9~ . 3-3.6~ . . . " * 4), hits(55, "5-1.9~ . 4-1.8~ . 4-1.8~ . " * 6 + "4-5~ . . . . . | 3-4~ . . . . .")], 5.0, .14, {"porch": -12}, loose=.012, touch=.05)
    P("taps", brush, [hits(24, ". . 3 . 2 . | . . 3 . . . | . . 3 . 2 . | . . 2 . . ."), hits(36, ". . 5 . 4 . | . . 4 . 4 2 | . . 5 . 4 . | . . 4 2 4 . | . . 5 . 4 . | . . 4 . 3 3 | . . 5 . 4 . | . . 4 2 4 5 | . . 6 . 5 . | . . 5 . 5 3 | . . 6 3 5 . | 5 3 6 4 7 ."),
        hits(53, ". . 3 . 3 . | . . 3 . 4 4"), hits(55, ". . 6 . 5 . | . . 5 . 5 3 | . . 6 . 5 . | . 2 5 . 5 4 | 5 . 6 . 5 . | . . 5 . 4 .")], 3.0, .10, {"porch": -11}, loose=.009, late=.006, touch=.06)
    dim = lambda x: lp(hp(x, 90, 1), 1100, 2)
    P("groan", groan, [[(144.8, [midi("D3")], 2.9, .62, ""), (192.3, [midi("A2")], 2.6, .5, "~"), (195.2, [midi("G2")], 2.4, .48, "~"), (197.9, [midi("F2")], 3.6, .44, "~")]], -3.0, .5, {"hall": -5}, fx=lambda x: rides(S, (0, 3), (62, 2.5))(dim(x)), loose=.03, touch=.02)
    return D
def music_calm(want=None):
    D = calm(); x = D.mix(TARGETS["music_calm"]["lufs"], want)
    if x is not None: save_long("music_calm", x, lufs=TARGETS["music_calm"]["lufs"])
    return x, D

# ================================================================ decoy_music
def decoy_song(): return Song("decoy", 140, 32, swing=.5, seed=5, tail=3.0)
def decoy():
    """Polka on the floor, disco on the off-beat, the bean motif at a run. Eight bars at 140 (the town hall dance in hall_fall.gd counts on that number)."""
    from instruments.strings import strums, banjo
    from instruments.winds import clarinet, accordion, tuba, hey, mutetrumpet, trombone, kazoo, legato as slur
    from instruments.struck import kick, snare, hat, claps, cowbell, woodblock, tom
    D = Desk(decoy_song, "decoy"); P = D.part; W = lambda b, s, p=0.0: w(b, s, p, meter=4); H = lambda b, s, st=.5, m=60: hits(b, s, st, m, 4); room_ = {"booth": -14}
    # Dm Dm Gm Dm | Bb F A7 Dm(A7)
    P("clarinet", slur(clarinet), [W(0, "70 A4:.25. D5:.25. 80 F5:.75! E5:.25~ D5:.5. A4:.25. D5:.25. F5:.5. E5:.5. D5:.5. | 74 A4:.25. D5:.25. 84 F5:.75! G5:.25~ A5:.5. G5:.25~ F5:.25~ E5:.5. D5:1 | 74 D5:.25. G5:.25. 84 A#5:.75! A5:.25~ G5:.5. D5:.25. G5:.25. A#5:.5. A5:.5. G5:.5. | 78 F5:.25~ G5:.25~ F5:.25~ E5:.25~ D5:.5. F5:.5. 86 A5:1.25!~ r:.75"),
        W(4, "r:4 | r:2 70 C5:.25~ F5:.25~ A5:.5. 78 C6:.75!~ r:.25 | 80 C#6:.25~ A#5:.25~ A5:.25~ G5:.25~ E5:.5. C#5:.5. 74 E5:.25~ G5:.25~ F5:.25~ E5:.25~ C#5:.5. A4:.5. | 84 D5:.5.! F5:.25~ E5:.25~ D5:.5.! r:2.5")], 1.0, 0, room_, loose=.005, touch=.05, late=-.02)
    P("trumpet", slur(mutetrumpet), [W(4, "74 F4:.25. A#4:.25. 84 D5:.75! C5:.25~ A#4:.5. F4:.25. A#4:.25. D5:.5. F5:.75!~ r:.25 | 74 C4:.25. F4:.25. 84 A4:.75! G4:.25~ F4:.5. r:2"), W(7, "r:2 70 A4:.25. A4:.25. 86 C#5:.5.! E5:.5.! r:.5")], 0.0, 0, room_, loose=.006, touch=.05, late=-.02)
    P("banjo", banjo, [W(0, "50 r:4 | r:4 | r:4 | r:2 D4:.25 F4:.25 A4:.25 D5:.25 F5:.25 D5:.25 A4:.25 F4:.25 | " + "F4:.25 A#4:.25 D5:.25 F4:.25 A#4:.25 D5:.25 F4:.25 A#4:.25 " * 2 + "| " + "F4:.25 A4:.25 C5:.25 F4:.25 A4:.25 C5:.25 F4:.25 A4:.25 " * 2 + "| r:4 | r:4")], -5.0, 0, room_, loose=.004, touch=.07)
    pah = lambda c, c2=None: "r:.5 %s:.35. r:.15 r:.5 %s:.35. r:.15 r:.5 %s:.35. r:.15 r:.5 %s:.35. r:.15 " % (c, c, c2 or c, c2 or c)
    P("accordion", accordion, [W(0, "72 " + "| ".join([pah("F4+A4+D5"), pah("F4+A4+D5"), pah("G4+A#4+D5"), pah("F4+A4+D5"), pah("F4+A#4+D5"), pah("F4+A4+C5"), pah("G4+A4+C#5"), "r:.5 F4+A4+D5:.35. r:.15 r:.5 F4+A4+D5:.35. r:2.15"]))], -3.0, 0, room_, loose=.005, touch=.05, late=-.02)
    P("tuba", tuba, [W(0, "76 " + "D2:.5 D3:.5. A2:.5 A2:.5. D2:.5 D3:.5. A2:.5 C3:.5 | D2:.5 D3:.5. A2:.5 A2:.5. D2:.5 D3:.5. F2:.5 F#2:.5 " + "| " + "G2:.5 G3:.5. D2:.5 D3:.5. G2:.5 G3:.5. A2:.5 A#2:.5 | D2:.5 D3:.5. A2:.5 A2:.5. D3:.5 C3:.5 A2:.5 G2:.5 | A#1:.5 A#2:.5. F2:.5 F2:.5. A#1:.5 A#2:.5. D3:.5 C3:.5 | F2:.5 F3:.5. C2:.5 C3:.5. F2:.5 F3:.5. G2:.5 G#2:.5 | A2:.5 A2:.5. E2:.5 E2:.5. A2:.5 G2:.5 E2:.5 C#2:.5 | 84 D2:.5! A2:.5. D2:.5! r:.5 A2:.25. A2:.25. 88 A2:.5.! A2:.5.! 80 A2:.25. C#3:.25.")], -2.5, 0, room_, loose=.004, touch=.04, late=-.025)
    P("kick", kick, [H(0, "8! . 8! . 8! . 8! . | " * 7 + "8! . 8! . . 6! 7! .")], 5.0, 0, room_, loose=.002, touch=.03)
    P("hat", hat, [H(0, "3? 7-1~ 3? 7-1~ 3? 7-1~ 3? 7-1~ | " * 7 + "3? 7-1~ 3? . . . . .")], 4.0, 0, room_, loose=.003, touch=.05)
    P("claps", claps, [H(0, ". . 7 . . . 7 . | " * 7 + ". . 7 . . . 7! .")], 1.5, 0, room_, loose=.005, touch=.05)
    P("cowbell", cowbell, [H(4, "6 . 5 5 6 . 5 5 | 6 . 5 5 6 5 . 7", .5, 67), H(3, ". . . . . . 5 6", .5, 67)], 4.0, 0, room_, loose=.004)
    P("toms", tom, [H(7, ". . . . . . . . 6@53 6@53 7@48 7@48 8@43 . . 6@43", .25)], -3.0, 0, room_, loose=.003)
    P("snare", snare, [H(0, ". . 5 2? . 2? 5 . | " * 6 + ". . 5 2? 3? 3? 5 4 | . . 6 . 4 4 7! 5")], -2.0, 0, room_, loose=.004)
    P("hey", hey, [[(14.98, [66], .4, .8, ""), (29.9, [67], .45, .85, "")]], 1.0, 0, room_, loose=.004)
    return D
def boombox(x):
    """A cone of ten centimetres in a tin case, driven far past its opinion of itself: no lows, a honk at 950, a cough at 2100, nothing above 6000; the motor drags a little and the case buzzes along."""
    n = len(x); y = np.concatenate([x, x, x]); t = np.arange(len(y)) / n * 2 * np.pi; k = lambda c: np.round(c * n / R)
    y = np.interp(np.arange(len(y)) + 70 * np.sin(k(.62) * t) + 5 * np.sin(k(4.7) * t + 1) + 1.0 * np.sin(k(9.1) * t), np.arange(len(y)), y)    # wow and flutter, whole cycles per loop
    y = hp(y, 170, 2); y = eq(y, "peak", 240, 5, 1.1); y = comp(y / np.abs(y).max(), -16, 2.2, .012, .07, 3); y = tube(y * 1.3, 1.5, .22); y = eq(eq(eq(y, "peak", 950, 4.5, 1.3), "peak", 2100, 3, 2.2), "peak", 3300, -5, 1.4)
    e = lp(np.maximum(0, bp(y, 180, 420, 1)) ** 2, 400, 1); case = modal(hp(np.diff(np.maximum(0, e - .015), prepend=0), 200, 1), [417, 693, 1130, 1580, 2240], [.05, .04, .03, .02, .012], [1, .9, .8, .5, .3], len(y) / R)[:len(y)]; y += case / (np.abs(case).max() + 1e-9) * .10 * np.abs(y).max()
    return lp(hp(y, 150, 2), 7600, 3)[n:2 * n]
def decoy_music(want=None):
    D = decoy(); x = D.mix(-14.0, want)
    if x is None: return None, D
    y = save("decoy_music", boombox(mono(x))); return y, D

# ================================================================ the small events of weather
@njit(cache=True)
def _pings(n, t0, f, t60, a, rise, glide, R):
    y = np.zeros(n)
    for k in range(len(t0)):
        s = t0[k] * R; i0 = int(np.ceil(s)); dec = np.exp(-6.9078 / (t60[k] * R)); qd = np.exp(-1.0 / (rise[k] * R)); e = a[k]; q = 1.0; ph = 2 * np.pi * f[k] * (i0 - s) / R
        for i in range(max(0, -i0), min(n - i0, int(t60[k] * 1.3 * R))): y[i0 + i] += e * (1 - q) * np.sin(ph); ph += 2 * np.pi * f[k] * (1 + glide[k] * i / R) / R; e *= dec; q *= qd
    return y
def pings(d, t0, f, t60, a, rise=2e-4, glide=0.0):
    """Many small damped rings: start (s), pitch (Hz), -60 dB time, height, rise, pitch change per second as a share."""
    t0 = np.atleast_1d(np.asarray(t0, float)); b = lambda v: np.broadcast_to(np.asarray(v, float), t0.shape).copy(); f = np.minimum(b(f), 15000); return _pings(int(round(d * R)), t0, f, np.maximum(b(t60), 5e-4), b(a), np.maximum(b(rise), 1e-5), b(glide), float(R))
def scatter(rate, g):
    """Random instants from a rate curve at 48 kHz (events per second)."""
    r = np.maximum(0, rate[::480]) / 100; k = g.poisson(r); return np.sort(np.repeat(np.arange(len(r)), k) / 100 + g.random(int(k.sum())) * .01)
def heavy(n, g, k=1.6, top=8.0): """Many small, few big."""; return np.minimum(top, (1 - g.random(n)) ** (-1 / k)) / top
def nrm(x, p=1.0): return x * p / (np.abs(x).max() + 1e-12)
def gust(d, g, lo=2, hi=22, slope=1.1, floor=.15):
    """The strength of the wind over a loop of d seconds, 0 to about 1: a sum of slow swells that all fit into the loop, so it has no seam and no period inside."""
    n = int(round(d * R)); k = np.arange(lo, hi); t = np.arange(0, n, 480) / n * 2 * np.pi; y = sum(np.cos(q * t + g.uniform(0, 6.28)) * q ** -slope * g.uniform(.6, 1.2) for q in k); y = (y - y.min()) / (y.max() - y.min()); return np.interp(np.arange(n), np.arange(0, n, 480), floor + (1 - floor) * y, period=n)
def around(u, s): """The same gust, s seconds later (it travels)."""; return np.roll(u, int(s * R))
def eddies(n, g, lo, hi, slope=1.7, burst=.5, rate=5.0):
    """Turbulent air, periodic over n samples: a spectrum that falls the way eddies do, coming in gusts within gusts."""
    f = np.fft.rfftfreq(n, 1 / R); s = np.fft.rfft(g.standard_normal(n)) * (1 + (f / lo) ** 2) ** (-slope / 4) * (f / lo) ** 2 / (1 + (f / lo) ** 2) / (1 + (f / hi) ** 4); x = np.fft.irfft(s, n); x /= np.std(x); c = 0
    for j in range(3): m = max(4, int(n / R * rate * 2.7 ** j)); c = c + np.interp(np.arange(n) / n * m, np.arange(m + 1), np.append(q := g.uniform(-1, 1, m), q[0])) * .75 ** j
    e = np.exp(burst * c); return x * e / np.sqrt((e ** 2).mean()) * .3
def ringed(fn, x, *curves):
    """Runs a moving filter over a loop so that its state at the start is what the end left behind."""
    k = min(len(x), 2 * R); return fn(np.concatenate([x[-k:], x]), *[np.concatenate([np.broadcast_to(c, x.shape)[-k:], np.broadcast_to(c, x.shape)]) for c in curves])[k:]
def drop(buf, x, t, a=1.0):
    """Lays an event into a loop; what hangs over the end comes in at the start."""
    x = stereo(x) if x.ndim == 1 else x; i = int(round(t * R)) % len(buf); j = 0
    while j < len(x): m = min(len(x) - j, len(buf) - i); buf[i:i + m] += x[j:j + m] * a; j += m; i = 0
def spread(n, d, g, gap):
    """n moments over the loop without any rhythm, at least gap apart, over the seam too."""
    while True:
        t = np.sort(g.uniform(0, d, n))
        if n < 2 or np.diff(np.append(t, t[0] + d)).min() > gap: return t
def distant(x, pan, dist, room_="hall"):
    """dist 0 (here) to 1 (behind the hill): highs go, the direct sound fades, the valley stays."""
    x = lp(x, 9000 * (1 - dist) ** 2 + 900, 1); s = stereo(x, pan * (1 - .4 * dist)); y = lp(wet(s, room_), 4200 - 2400 * dist, 1) * (.12 + .5 * dist); y[:len(s)] += s * (1 - .8 * dist); return y
def finish(name, layers):
    """layers = {what: (sound, its own loudness in LUFS)}: every layer is weighed by itself, so the events carry the picture and the air only fills what is left."""
    x = 0
    for y, lv in layers.values(): x = x + y * amp(lv - loud(y))
    x = x - x.mean(0); x = np.stack([hp(np.concatenate([x[-R:, c], x[:, c]]), 32, 2)[R:] for c in range(2)], 1); x *= amp(TARGETS[name]["lufs"] - loud(x)); two = limit(np.concatenate([x, x]), -4.0, .005, .2)[len(x):]; return save_long(name, two, lufs=TARGETS[name]["lufs"])

# ================================================================ relax: the village at evening
def cricket(d, g, f0, rate, teeth=26):
    """Wing over wing: each closing stroke drags a comb of some 26 teeth over a plate that rings at f0. Three or four strokes a chirp, chirps in spells, the singer stops when he feels like it."""
    t = g.uniform(0, 1.0); ts = []; am = []
    while t < d - .5:
        for _ in range(int(g.integers(6, 26))):
            if t > d - .4: break
            u = t
            for s in range(int(g.choice([3, 4, 4, 5]))): m = int(teeth * g.uniform(.85, 1.1)); L = g.uniform(.013, .017); ts.append(u + np.linspace(0, 1, m) ** .93 * L + g.normal(0, 3e-5, m)); am.append(np.sin(np.linspace(.25, 2.95, m)) * (.55 + .15 * s) * g.uniform(.85, 1.1)); u += g.uniform(.031, .036)
            t += (1 / rate) * g.uniform(.9, 1.14)
        t += g.exponential(4.0) + 1.2
    ts = np.concatenate(ts); am = np.concatenate(am); ts = np.round(ts * f0) / f0    # teeth and plate agree on the pitch
    return pings(d, ts, f0 * (1 + g.normal(0, .002, len(ts))), .0052, am, 1.2e-4) + .16 * pings(d, ts, f0 * 1.97, .003, am, 1e-4)
def bird(kind, g):
    """A throat: a pitch that slides, breath around it, the second harmonic stronger when it sings hard. blackbird: slow, round, a scribble at the end. sparrow: chatter before sleep. swift: a thin scream passing. owl: two calls."""
    N = []; t = 0.0; r = g.uniform
    if kind == "blackbird":
        c = r(1650, 2050)
        for _ in range(int(g.integers(3, 6))): L = r(.13, .34); p = c * g.choice([.84, .94, 1, 1.12, 1.26]); N.append((t, L, [p * r(.9, 1.05), p, p * r(.98, 1.04), p * r(.84, 1.1)], r(.7, 1), .006 if g.random() < .5 else 0, r(18, 26))); t += L + r(.03, .11)
        for _ in range(int(g.integers(3, 8))): p = r(2800, 4300); L = r(.025, .06); N.append((t, L, [p, p * r(.75, 1.25)], r(.08, .2), 0, 1)); t += L * r(1.2, 1.7)
    elif kind == "sparrow":
        for _ in range(int(g.integers(2, 7))): p = r(2500, 3500); L = r(.05, .1); N.append((t, L, [p * .85, p * 1.15, p * .8], r(.4, 1), .03, r(60, 110))); t += r(.13, .42)
    elif kind == "swift":
        L = r(.55, .9); p = r(3900, 4500); N.append((0, L, [p * .93, p * 1.02, p, p * .88], .7, .035, r(70, 95)))
    else:
        p = r(355, 390); N = [(0, .75, [p * .94, p, p * .98], .8, .004, 6), (2.3 + r(0, .4), .16, [p * .96, p], .35, 0, 1)] + [(2.9 + r(0, .3), 1.15, [p * .97, p * 1.02, p * .93], 1, .025, 13)]
    end = N[-1][0] + N[-1][1] + .08; out = np.zeros(int(end * R))
    for s, L, ps, a, wd, wr in N:
        n = int(L * R); u = np.linspace(0, 1, n); f = np.exp(np.interp(u, np.linspace(0, 1, len(ps)), np.log(ps))); q = min(200, n // 4); f = np.convolve(np.pad(f, q, "edge"), np.ones(2 * q + 1) / (2 * q + 1), "valid"); f *= (1 + wd * np.sin(2 * np.pi * wr * u * L)) * (1 + wander(L, 30, g, .004)[:n]); ph = 2 * np.pi * np.cumsum(f) / R
        at = min(.03 if kind == "owl" else .012, L / 3); e = np.minimum(1, np.minimum(u * L / at, (1 - u) * L / (at * 2.2))); e = np.sin(e * np.pi / 2) ** 2 * (1 + wander(L, 24, g, .18)[:n]); y = np.sin(ph) + .16 * e * np.sin(2 * ph + .6) + .05 * np.sin(3 * ph) * e; y += svf(white(L, g)[:n], f, 5, "band") * .30 + svf(white(L, g)[:n], f * 1.6, 1.0, "band") * .06; i = int(s * R); out[i:i + n] += y * e * a
    return out
def sign(g, d, base, k):
    """An iron ring on an iron hook: it holds, slips, holds. The faster it swings the quicker the slips, so the creak goes up and comes down again."""
    u = .02; ts = []; am = []
    while u < d * .92: s = np.sin(np.pi * u / d) ** .7; ts.append(u); am.append(s * g.uniform(.55, 1)); u += 1 / (base * (.55 + .6 * s) * np.exp(g.normal(0, .05)))
    h = pings(d + .3, ts, 1500, .0012, am, 1.5e-4); fr = np.array([412, 655, 1043, 1490, 2210, 3130]) * k; return modal(hp(h, 350, 2), fr, [.10, .08, .055, .04, .02, .012], [1, .9, .8, .5, .25, .1], d + .3)
def relax():
    """72 s. Crickets at five places, dry grass where the gust just passes, a bell in the next valley, the inn's sign, birds going to sleep."""
    from instruments.struck import bells
    d = 72.0; g = rng(303); n = int(d * R); grass, air, crick, birds, bell, creak = (np.zeros((n, 2)) for _ in range(6)); u = gust(d, g, 2, 20, 1.0, .12)
    for c in range(2):   # grass: stalks tick on stalks, and only a little air between them
        v = around(u, .45 * c) * .75 + .25 * gust(d, g, 5, 60, .8, 0); m = scatter(v ** 2.4 * 150, g); tick = pings(d, m, np.exp(g.uniform(np.log(1100), np.log(6200), len(m))), g.uniform(.0015, .006, len(m)), heavy(len(m), g, 1.4) * g.choice([-1, 1], len(m)), 2e-4)
        a_ = ringed(lambda y, f: svf(y, f, .7, "band"), eddies(n, g, 300, 4000, 2.0, .5, 4), 420 + 900 * v) * v ** 2; low = ringed(lambda y, f: hp(svf(y, f, .9), 130, 2), eddies(n, g, 120, 600, 1.6, .4, 2), 200 + 260 * v) * v ** 1.6; grass[:, c] = tick; air[:, c] = a_ + low * .4
    for f0, rate, pan, dist, a in ((4420, 2.3, -.75, .25, .030), (4710, 2.6, .55, .45, .030), (4180, 2.05, .9, .6, .034), (4560, 2.45, -.25, .75, .036), (3890, 1.9, .15, .9, .040)): y = distant(nrm(cricket(d, g, f0, rate)), pan, dist, "porch"); drop(crick, y, g.uniform(0, d), a)
    kinds = ["blackbird", "sparrow", "blackbird", "sparrow", "swift", "blackbird", "owl", "sparrow", "blackbird", "sparrow", "swift", "blackbird"]
    for t, k in zip(spread(len(kinds), d, g, 2.6), kinds): f = {"swift": .7, "owl": .8, "sparrow": .5}.get(k, 0) or g.uniform(.45, .85); drop(birds, distant(nrm(bird(k, g)), g.uniform(-.85, .85), f), t, .062 * {"owl": .5, "swift": .35, "sparrow": .5}.get(k, .9) * (1.25 - f))
    for t, m, a in zip((9.0, 12.4, 15.9, 47.3), (62, 62, 62, 69), (.8, 1.0, .7, .5)): drop(bell, distant(nrm(mono(bells(m, 4.0, .45, g))), -.55, .93, "hall"), t + g.uniform(-.2, .2), .075 * a)
    t = 0.0   # the sign swings by itself, and creaks only if the wind gives it enough
    while t < d - 2:
        s = float(u[int(t * R)])
        if s > .5 and g.random() < .8:
            for j in range(int(g.integers(1, 4))): L = g.uniform(.45, .8); drop(creak, distant(nrm(sign(g, L, g.uniform(52, 66) * (1.0 if j % 2 else 1.22), 1.0 + .06 * (j % 2))), .62, .30, "porch"), t, .030 * s * .8 ** j * g.uniform(.5, 1)); t += 1.12 + g.uniform(-.06, .06)
        t += g.uniform(2.5, 6.0)
    return finish("relax", {"grass": (grass, -36), "air": (air, -36.5), "crickets": (crick, -36.5), "birds": (birds, -30.5), "bell": (bell, -37.5), "sign": (creak, -35)})

# ================================================================ storm: the Siren calls
def thunder(g, far):
    """A crooked channel some kilometres long: every bend sends its own push, the near ones first; the hills give it back. Air has eaten the highs."""
    d = 5.0 + 3 * far; m = int(170 + 120 * far); r = np.abs(np.cumsum(g.normal(0, 1, m))); r = r / r.max() * d * .55 + g.exponential(.12, m); a = heavy(m, g, 1.3, 14) * np.exp(-r * .55); x = np.zeros(int(d * R)); L = g.uniform(.008, .028, m)
    for t, h, q in zip(r, a, L): k = int(q * R); i = int(t * R); y = np.interp(np.arange(k), [0, k * .12, k * .88, k], [0, 1, -1, 0]) * h; j = min(len(x), i + k); x[i:j] += y[:max(0, j - i)]
    s = np.stack([lp(np.roll(x, int(c * g.uniform(.004, .012) * R)), 330 - 150 * far, 1) for c in range(2)], 1); w_ = lp(wet(s, "cave"), 420, 1); w_[:len(s)] += s * .5; return fade(w_, .05, 1.0)
def sheet(g, k):
    """A roof of corrugated iron with loose nails: its modes, and a way to strike it."""
    f = np.sort(np.concatenate([g.uniform(150, 420, 5), g.uniform(420, 1200, 9), g.uniform(1200, 3000, 9), g.uniform(5200, 8000, 4)])) * k; t = .34 * (f / 300) ** -.75 * g.uniform(.6, 1.3, len(f)); a = (f / 400) ** -.35 * g.uniform(.3, 1, len(f)); return f, t, a
def rattle(g, S, v, d=1.4):
    """The wind lifts the sheet a finger wide; it falls, bounces, chatters, lies still."""
    ts = []; am = []; u = .01; h = g.uniform(.5, 1)
    while u < d * .7: gap = g.uniform(.055, .10) * (.6 + .6 * h); ts.append(u); am.append(h ** 1.2); h = h * g.uniform(.62, .93) + (g.uniform(.1, .5) if g.random() < .22 * v else 0); u += gap * (.55 + .5 * h); h = min(h, 1); u += 0 if h > .08 else 9
    ts = np.concatenate([np.array(ts) + g.normal(0, .004, len(ts)), np.array(ts) + g.uniform(.004, .016, len(ts))]); am = np.array(am * 2) * np.concatenate([np.ones(len(am)), g.uniform(.2, .6, len(am))]); hit = np.zeros(int(d * R))
    for t, a in zip(np.maximum(0, ts), am): m = mallet(g.uniform(.35, .9), .25, g); i = int(t * R); j = min(len(hit), i + len(m)); hit[i:j] += m[:j - i] * a
    f, q, a = S; return modal(hit, f * g.uniform(.995, 1.005, len(f)), q, a * g.uniform(.6, 1.2, len(f)), d + .4)
def storm():
    """64 s. The gusts come up the canyon from the left and leave on the right; everything loose in the village answers them a moment later."""
    d = 64.0; g = rng(77); n = int(d * R); body, howl, sand, tin_, thun = (np.zeros((n, 2)) for _ in range(5)); u = gust(d, g, 2, 30, .75, .30)
    for c in range(2):   # the body of the wind, and its howl: edges of rock sing at a pitch that follows the speed
        v = np.clip(around(u, .8 * c) * .85 + .2 * gust(d, g, 6, 70, .8, 0), .05, 1.2); body[:, c] += ringed(lambda y, f: hp(svf(y, f, .8), 75, 2), eddies(n, g, 90, 900, 1.5, .5, 2.2), 140 + 420 * v) * v ** 1.6 * .34; body[:, c] += ringed(lambda y, f: svf(y, f, .8, "band"), eddies(n, g, 300, 3500, 1.7, .6, 4), 500 + 800 * v) * v ** 2.4 * .17
    for f0, q, a, pan, lag in ((233, 20, 1.0, -.6, 0), (311, 24, .8, .5, .5), (415, 28, .6, -.1, .3), (622, 34, .32, .75, .8)):
        v = np.clip(around(u, lag) * .8 + .28 * gust(d, g, 4, 50, .7, 0), .05, 1.2); f = f0 * (.62 + .62 * v) * (1 + .02 * np.sin(np.arange(n) / n * 2 * np.pi * 97)); howl += stereo(ringed(lambda y, ff: svf(y, ff, q, "band"), eddies(n, g, 120, 2500, 1.2, .5, 6), f) * v ** 2.6 * a * .62, pan)
    for c in range(2):   # sand: grains on boards, on tin, on stone; none of them is a hiss by itself
        v = np.clip(around(u, .5 + .3 * c) - .28, 0, 1); m = scatter(v ** 2 * 2600, g); k = len(m); sand[:, c] += pings(d, m, np.exp(g.normal(np.log(2300), .55, k)).clip(700, 9500), g.uniform(.001, .005, k), heavy(k, g, 1.5) * g.choice([-1, 1], k), 1.2e-4) * .085
    roofs = [(sheet(g, k), pan, dist) for k, pan, dist in ((1.0, -.6, .25), (.78, .65, .4), (1.24, .1, .6), (.9, -.85, .7))]; t = 0.0
    while t < d:
        s = float(u[int(t * R) % n])
        if g.random() < (s - .3) * 1.6: S_, pan, dist = roofs[int(g.integers(4))]; y = nrm(rattle(g, S_, s, g.uniform(.6, 1.7))); y = eq(y, "peak", 3400, -6, .8); drop(tin_, distant(y, pan, dist, "porch"), t + .25, .125 * s ** 1.5 * g.uniform(.35, 1))
        t += g.uniform(.25, 1.1)
    for t, far, a, pan in ((5.0, .55, .8, -.5), (21.0, .9, .6, .6), (34.0, .35, .9, .25), (50.0, 1.0, .55, -.2)): y = thunder(g, far); drop(thun, stereo(y / np.abs(y).max(), pan), t + g.uniform(-1.5, 1.5), .26 * a)
    return finish("storm", {"body": (body, -31), "howl": (howl, -29.5), "sand": (sand, -33.5), "roofs": (tin_, -29), "thunder": (thun, -29)})

# ================================================================ crimson: the worst hour
def grind(g, d):
    """Rock on rock under the feet: it sticks, slips, sticks, each time a little longer or shorter; only what comes through a metre of ground is left."""
    ts = []; am = []; u = .05; gap = g.uniform(.03, .07)
    while u < d * .95: ts.append(u); am.append(np.sin(np.pi * u / d) ** 1.3 * g.uniform(.3, 1)); gap = float(np.clip(gap * np.exp(g.normal(0, .16)), .014, .12)); u += gap
    hit = np.zeros(int(d * R))
    for t, a in zip(ts, am): m = mallet(g.uniform(1.5, 4), .3, g); i = int(t * R); j = min(len(hit), i + len(m)); hit[i:j] += m[:j - i] * a
    f = np.array([58, 83, 121, 167, 236, 318, 441, 620]) * g.uniform(.85, 1.15); return modal(hit, f, [.5, .42, .34, .26, .2, .14, .1, .06], [.8, 1, 1, .9, .7, .5, .32, .16], d + .5)
def embers(d, g, x, a):
    """Fire that has burnt down: single cracks, now and then a knot of them, a breath of flame."""
    for c in range(2):
        r = 5 + 9 * gust(d, g, 5, 40, .7, 0) ** 2; m = scatter(r, g); kn = np.concatenate([q + np.cumsum(g.exponential(.035, int(g.integers(4, 14)))) for q in g.uniform(0, d - 2, 26)]); m = np.concatenate([m, kn]); k = len(m); f = np.exp(g.normal(np.log(1700), .5, k)).clip(500, 7000)
        x[:, c] += (pings(d, m, f, g.uniform(.002, .009, k), heavy(k, g, 1.3, 6), 8e-5) + .5 * pings(d, m, f * .37, .012, heavy(k, g, 1.3, 6), 4e-4)) * a
def crimson():
    """64 s. Air that is too warm and moves too slowly, ground that shifts its weight, embers, and behind the ridge more throats than anybody can count."""
    from instruments.winds import groan
    d = 64.0; g = rng(41); n = int(d * R); air, sky, rock, thud, fire = (np.zeros((n, 2)) for _ in range(5)); u = gust(d, g, 2, 18, .9, .25)
    for c in range(2):
        v = np.clip(around(u, 1.4 * c) * .8 + .25 * gust(d, g, 4, 40, .8, 0), .1, 1.2); air[:, c] += ringed(lambda y, f: hp(svf(y, f, 1.1), 65, 2), eddies(n, g, 80, 420, 1.7, .45, 1.6), 95 + 190 * v) * v ** 1.4 * .42; air[:, c] += ringed(lambda y, f: svf(y, f, .9, "band"), eddies(n, g, 200, 2200, 1.7, .6, 3), 330 + 420 * v) * v ** 2 * .10
    for f0, q, a, pan, lag in ((73.4, 22, .5, 0, 0), (146.8, 32, .9, -.55, .7), (155.6, 34, .7, .6, 1.6), (220, 38, .5, .15, .9), (311, 40, .32, -.8, 2.2)):   # D, and an E flat that should not be there: the sick part of the sky
        v = np.clip(around(u, lag) * .5 + .6 * gust(d, g, 3, 24, .7, 0), .05, 1.2); f = f0 * (.965 + .055 * v); sky += stereo(ringed(lambda y, ff: svf(y, ff, q, "band"), eddies(n, g, 60, 1500, 1.2, .4, 3), f) * v ** 2 * a * .50, pan)
    for t in spread(9, d, g, 3.6): L = g.uniform(1.6, 3.8); y = nrm(grind(g, L)); drop(rock, inroom(stereo(y, g.uniform(-.7, .7)), "cave", .5), t, .16 * g.uniform(.35, 1))
    for t in spread(6, d, g, 6.0): k = modal(mallet(9, .1, g), np.array([46, 71, 104, 152, 221, 330]) * g.uniform(.9, 1.1), [.7, .55, .4, .3, .2, .12], [1, 1, .9, .7, .5, .3], 1.4); drop(thud, inroom(stereo(nrm(k), g.uniform(-.5, .5)), "cave", .8), t, .13 * g.uniform(.4, 1))
    embers(d, g, fire, .075)
    far = np.zeros((n, 2)); near = np.zeros((n, 2)); ms = [38, 41, 45, 43, 38, 50, 46, 41, 36, 48, 39, 45, 53, 40]; t = 0.0; i = 0    # the crowd: fourteen throats of five beans each, over and over in new places
    pool = [mono(groan(m + g.uniform(-.4, .4), g.uniform(1.7, 4.2), g.uniform(.35, .7), rng(900 + j), "~" if j % 3 else "")) for j, m in enumerate(ms)]
    while t < d:
        for _ in range(2 if g.random() < .5 else 1): j = int(g.integers(len(pool))); s = pool[j]; r = g.uniform(.86, 1.12); s = np.interp(np.arange(0, len(s) - 1, r), np.arange(len(s)), s); e = float(u[int(t * R) % n]); (drop(near, stereo(nrm(s), g.uniform(-.9, .9)), t, .30 * g.uniform(.2, 1) * (.4 + .6 * e)) if g.random() < .3 else drop(far, stereo(nrm(s), g.uniform(-1, 1)), t, .34 * g.uniform(.3, 1) * (.45 + .55 * e)))
        t += g.uniform(.6, 1.9)
    crowd = {}
    for key, y, cut, wetness, dry in (("far", far, 750, .8, .25), ("near", near, 1300, .45, .55)): q = np.concatenate([y[-5 * R:], y]); q = lp(q, cut, 2); q2 = wet(q, "hall")[:len(q)] * wetness + q * dry; crowd[key] = q2[5 * R:]
    return finish("crimson", {"air": (air, -33.5), "sky": (sky, -33), "rock": (rock, -28), "thuds": (thud, -28), "embers": (fire, -32.5), "crowd far": (crowd["far"], -27.5), "crowd near": (crowd["near"], -28.5)})

# ================================================================
ALL = {"music_calm": music_calm, "relax": relax, "storm": storm, "crimson": crimson, "decoy_music": decoy_music}
if __name__ == "__main__":
    todo = [q for q in sys.argv[1:] if q in ALL]; rest = [q for q in sys.argv[1:] if q not in ALL]
    for q in todo or ALL: ALL[q](rest) if rest and "music" in q else ALL[q](); print("done", q, *rest)
