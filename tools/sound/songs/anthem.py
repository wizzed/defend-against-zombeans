"""The big moments:  python tools/sound/songs/anthem.py [filter]

music_dawn   48 bars on the siren's grid (90 BPM, Dm Dm Bb Bb Gm Gm A A). The village comes out and stomps.
  v0  0-7    The tune      horns, with a marching drum, kettledrums, accordion, one bell. The bean motif (A D F E D) opens it, answers itself on Bb and Gm, climbs to E
  v1  8-15   The dance     the fiddle has it, an octave up and full of twiddles; trombones answer into its breaths
  v2 16-23   The far look  a second tune, trumpet alone, soft; a cello walks against it, strings hold the air
  v3 24-31   One bean      somebody whistles the motif, half as fast; a clarinet mumbles it back. No drums
  v4 32-39   The climb     trombones call, horns answer, closer and closer together; one chord; a hole
  v5 40-47   Everybody     the tune in the horns, choir in chords, the trumpet only where the tune breathes
music_hero   the second anthem: a hymn made of the motif four times as slow, which fits on top of the first tune
  v0  0-7    The hymn      the village sings it in octaves, horns throw the motif in, four times as fast
  v1  8-15   The parade    trumpet and horns take the hymn, the fiddle runs around it, hands clap
  v2 16-23   One bean      somebody hums it over a ukulele, a flute answers
  v3 24-31   Call, answer  the trumpet calls, everybody answers
  v4 32-39   The climb     the motif enters three times, low, middle, high; one chord; hey; a hole
  v5 40-47   Both          the hymn in the choir and the first anthem's tune in the horns, at once
music_boss   40 bars of 5/4 (the motif is exactly one such bar long: short short LONG short long), 98 to 116 BPM, D minor with bad neighbours (Bbm, Eb, Ab)
  0-3 he comes  4-11 the truck (trombone)  12-19 between his feet (clarinet, twice trodden on, once not)  20-25 where are they (nearly nothing)  26-35 the fight (horns)  36-39 he trips
  Every blow is told before: something slides up, a hole, then it lands.
one-shots    victory defeat act_rise front_push front_lost milestone kill_streak dawn_horn"""
import os, sys, re, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE)); sys.path.append(os.path.join(os.path.dirname(HERE), "instruments"))
import numpy as np
from dsp import *
import desk
from score import Song, Player, midi
from instruments.strings import fiddle, section, trem, cello, pizz, ebass, ukulele, strums, legato as bow
from instruments.winds import horns, trombone, trumpet, mutetrumpet, tuba, choir, choir_oh, accordion, organ, pedal, groan, hey, clarinet, bassclarinet, flute, whistling, hum, legato as slur
from instruments.struck import timpani, taiko as _taiko, snare, kick, crash, bells, stomp, claps, tambourine, tom, tin, anvil, glock, pots, xylophone, woodblock
def taiko(m, d, v, g, k=""): return _taiko(33 if m == 60 else m, d, v, g, k)
def spoon(m, d, v, g, k=""): return tin(70 if m == 60 else m, d, v, g, k)

# ---------------------------------------------------------------- paper
def W(text, bar=0, unit=4, vel=.65):
    """Written music from a given bar on. x is a stroke, -:1 holds the last note longer, @.5 sets how strong from here on, @.4>.8 grows until the next @.
    Marks as in score.line, and ^ leans on a note without touching its pitch (on winds !~ at the start of a slur is a rip from far below: once in eight bars, no more). A | that is not on a bar line is an error."""
    notes = []; marks = [(0.0, vel, vel)]; t = 0.0
    for w in text.split():
        if w == "|": assert abs(t / unit - round(t / unit)) < 1e-6, "bar line at beat %g in %s" % (t, text[:50]); continue
        if w[0] == "@": a, _, z = w[1:].partition(">"); marks.append((t, float(a), float(z or a))); continue
        m = re.fullmatch(r"([^:]+):([\d./]*\d)([!?~.^]*)", w); assert m, w; d = eval(m[2])
        if m[1] == "-": notes[-1][2] += d
        elif m[1] != "r": notes.append([t, [60] if m[1] == "x" else [midi(n) for n in m[1].split("+")], d, m[3]])
        t += d
    assert abs(t / unit - round(t / unit)) < 1e-6, "ends at beat %g: %s" % (t, text[-50:]); ends = [m[0] for m in marks[1:]] + [t]; out = []
    for b, ms, d, k in notes:
        i = max(j for j, m in enumerate(marks) if m[0] <= b + 1e-9); a, y, z = marks[i]; v = y + (z - y) * (b - a) / max(1e-9, ends[i] - a)
        out.append((bar * unit + b, ms, d * (.5 if "." in k and "~" not in k else 1), float(np.clip(v + (.16 if "!" in k or "^" in k else 0) - (.26 if "?" in k else 0), .06, 1)), k.replace("^", "")))
    return out
def cells(table, words):
    """One word per bar, looked up in a table; @ marks pass."""
    out = ""; first = True
    for w in words.split():
        if w[0] == "@": out += " " + w; continue
        out += ("" if first else " |") + " " + table[w]; first = False
    return re.sub(r"(@\S+) \|", r"| \1", out)

def lean(notes, song, s):
    """Nobody who sings stands on the grid: a phrase starts a little late, hurries through its middle, arrives late on its top note and takes its time at the end. s in seconds."""
    notes = sorted(notes, key=lambda n: n[0]); ph = []; cur = []
    for n in notes:
        if cur and n[0] - cur[-1][0] - cur[-1][2] > .3: ph.append(cur); cur = []
        cur.append(n)
    if cur: ph.append(cur)
    out = []
    for c in ph:
        a, e = c[0][0], c[-1][0]; top = max(range(len(c)), key=lambda i: c[i][2] + .08 * max(c[i][1]) + ("!" in c[i][4])) if len(c) > 2 else -1; off = []
        for i, n in enumerate(c): u = (n[0] - a) / max(1e-9, e - a) if len(c) > 1 else .3; o = .5 - 3.4 * u * (1 - u) * (1.25 - .5 * u) + 1.0 * u ** 3; off.append((o + (1.1 if i == top else 0)) * s * song.bpm / 60)
        for i, n in enumerate(c):
            b = n[0] + off[i]; joined = i + 1 < len(c) and abs(c[i + 1][0] - n[0] - n[2]) < 1e-6; out.append((b, n[1], (c[i + 1][0] + off[i + 1] - b) if joined else n[2], n[3], n[4]))
    return out

class Band:
    """Who plays what, written down before anything sounds. bus rooms: every room is computed once for the whole band."""
    def __init__(s, *a, **k): s.song = Song(*a, **k); s.desk = []; s.table = {}
    def __call__(s, name, inst, gain, pan, send, *notes, how="play", lean=0.0, fx=None, ride=(), grid=.5, **kw): s.desk.append(dict(name=name, inst=inst, gain=gain, pan=pan, send=send, notes=sorted(sum(notes, []), key=lambda n: n[0]), how=how, lean=lean, fx=fx, ride=ride, grid=grid, kw=kw))
    def play(s, only=None):
        so = s.song; n = so.n + so.tail; dry = np.zeros((n, 2)); bus = {}; s.keep = {}
        for q in s.desk:
            if only and q["name"] not in only: continue
            p = Player(so, q["name"], slur(q["inst"]) if q["how"] == "slur" else q["inst"], **q["kw"]); notes = lean(q["notes"], so, q["lean"]) if q["lean"] else q["notes"]
            if q["how"] == "bow": bow(p, [(b, m, d, float(np.clip(v + db * .035, .06, 1)), k) for (b, m, d, v, k), db in zip(notes, p.arcs(notes))] if p.breath else notes)
            elif q["how"] == "strums": strums(p, notes, grid=q["grid"])
            else: p.play(notes)
            x = p.buf; t = np.arange(n) / R
            for a, z, db in q["ride"]: x *= amp(db * np.clip(np.minimum((t - so.at(a) + .1) / .08, ((so.at(z - 1e-6)) - t) / .08), 0, 1))[:, None]
            if q["fx"]: x = pad(q["fx"](x), n)
            x = stereo(x, q["pan"]) * amp(q["gain"]); dry += x; s.keep[q["name"]] = x[:, :].mean(1).astype(np.float32)
            for r, g in q["send"].items(): bus[r] = bus.get(r, 0) + x * amp(g)
        for r, x in bus.items(): dry += pad(wet(x, r), n)
        so.players = []; p = so.player("all", None, stem="all"); p.buf = dry; y = so.mix(loop=not so.once)["all"]; so.players = []; p.buf = None; return y

def soft(db=-3.0, f=3100, low=0): return lambda x: eq(hp(x, low, 2) if low else x, "peak", f, db, .7)     # leaves room for the guns
def deep(f): return lambda x: hp(x, f, 2)

# ---------------------------------------------------------------- what both anthems share
KET = {"a": "D2:1! r:1.5 A2:.5 D2:1", "b": "D2:1 r:1 A2:.5. A2:.25. A2:.25. A2:1", "c": "Bb2:1! r:1.5 F2:.5 Bb2:1", "d": "Bb2:1 r:1 F2:.5. F2:.25. F2:.25. Bb2:1", "e": "G2:1! r:1.5 D2:.5 G2:1", "f": "G2:1 r:1 D2:.5. D2:.25. G2:.25. G2:1",
       "g": "A2:1! r:1.5 A2:.5 A2:1", "h": "A2:1 A2:.5. A2:.25. A2:.25. A2:.5! A2:.5. A2:.5! A2:.5!", "o": "r:4", "D": "D2:4!", "B": "Bb2:4!", "G": "G2:4!", "A": "A2:4!", "s": "A2:.5!. r:3.5"}
SN = {"a": "r:1 x:.5! x:.25? x:.25? r:1 x:1!", "b": "x:.5? x:.25? x:.25? x:1! x:.25? x:.25? x:.5? x:1!", "c": "r:1 x:.5! x:.25? x:.25? x:.5? x:.25? x:.25? x:.5! x:.5", "d": "r:.75 x:.25? x:1! r:.5 x:.25? x:.25? x:.5! x:.25 x:.25", "f": "x:.5! x:.25? x:.25 x:.5! x:.25? x:.25 x:.25 x:.25 x:.25 x:.25 x:.5! x:.5!",
      "r": "r:2 x:2~", "o": "r:4", "p": "x:1? x:1? x:1? x:.5? x:.5?", "q": "x:.5? x:.25? x:.25? x:.5 x:.5? x:.5? x:.25? x:.25? x:.5 x:.5", "s": "x:.5!. r:3.5", "w": "r:1 x:1? r:1 x:1?"}
PAH = {"a": "r:1 A3+D4+F4:.5. r:.5 r:.5 A3+D4+F4:.5. A3+D4+F4:.5. r:.5", "b": "r:1 A3+D4+F4:1. r:1 A3+D4+F4:.5. A3+D4+F4:.5.", "c": "r:1 Bb3+D4+F4:.5. r:.5 r:.5 Bb3+D4+F4:.5. Bb3+D4+F4:.5. r:.5", "d": "r:1 Bb3+D4+F4:1. r:1 Bb3+D4+F4:.5. Bb3+D4+F4:.5.",
       "e": "r:1 Bb3+D4+G4:.5. r:.5 r:.5 Bb3+D4+G4:.5. Bb3+D4+G4:.5. r:.5", "f": "r:1 Bb3+D4+G4:1. r:1 Bb3+D4+G4:.5. Bb3+D4+G4:.5.", "g": "r:1 A3+D4+E4:.5. r:.5 r:.5 A3+D4+E4:.5. A3+C#4+E4:.5. r:.5", "h": "r:1 A3+C#4+G4:1. A3+C#4+G4:.5. A3+C#4+G4:.5. r:1", "A": "r:.5 A3+D4+F4:.5. A3+D4+F4:1. r:.5 A3+D4+F4:.5. A3+D4+F4:1.", "C": "r:.5 Bb3+D4+F4:.5. Bb3+D4+F4:1. r:.5 Bb3+D4+F4:.5. Bb3+D4+F4:1.", "E": "r:.5 Bb3+D4+G4:.5. Bb3+D4+G4:1. r:.5 Bb3+D4+G4:.5. Bb3+D4+G4:1.", "o": "r:4"}
TUNE = ("F4:1.5^~ E4:.5~ D4:2 | r:1 A4:1~ G4:.5~ F4:.5 D4:.5~ F4:.5 | Bb4:1.5^~ A4:.5~ F4:2 | r:1 F4:.5~ G4:.5~ F4:1 D4:.5~ G4:.5 | "
        "Bb4:1.5^~ A4:.5~ G4:1 D5:1^~ | -:1 C5:.5~ Bb4:.5~ G4:1.5 r:.5 | A4:1 B4:.5~ C#5:.5 E5:2^~ | -:.5 D5:.5~ C#5:1~ A4:.5 r:.5 ")

def dawn():
    b = Band("dawn", 90, 192, seed=41, tail=6.0); V = lambda text, v, vel=.65: W(text, v * 8, 4, vel); K = lambda t, w, v: V(cells(t, w), v)
    b("horns", horns, 1.5, .2, {"hall": -13},
      V("@.72 " + TUNE + "r:1", 0),
      V("@.55>.68 r:3 A3:.5 D4:.5 | F4:1.5^~ E4:.5~ D4:1 r:1 | r:3 F4:.5 Bb4:.5 | D5:1.5^~ C5:.5~ Bb4:1 r:1 | @.7>.9 r:1 D4:.5 G4:.5 Bb4:1^~ A4:.5~ G4:.5 | r:1 G4:.5 Bb4:.5 D5:1^~ C5:.5~ Bb4:.5 | C#5:1! A4:.5. C#5:.5. E5:1! C#5:.5. E5:.5. | A4+C#5+G5:.5!. r:2.5 @.8 A3:.5! D4:.5!", 4),
      V("@.85 " + TUNE.replace("^", "!", 1) + "@.72 A3:.5 D4:.5", 5), how="slur", late=-.02, loose=.011, breath=.8, lean=.022, fx=soft(-3))
    b("trombones", trombone, -0.5, -.38, {"hall": -13},
      V("@.5 D3:3~ C3:1 | r:4 | D3:3~ C3:1 | r:4 | D3:3~ F3:1 | r:4 | E3:3~ D3:1 | C#3:2 r:2", 0),
      V("@.66 r:4 | r:.5 A3:1^~ G3:.5~ F3:.5 r:1.5 | r:4 | r:.5 D4:1!~ C4:.5~ Bb3:.5 r:1.5 | r:4 | r:2 G3:.5. Bb3:.5. D4:1!~. | r:4 | r:1 A3:.5. A3:.5. C#4:.5. E4:.5. r:1", 1),
      V("r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:3 @.55 A2:.5 D3:.5", 3),
      V("@.6>.72 F3:1.5^~ E3:.5~ D3:1 r:1 | r:3 F3:.5 Bb3:.5 | D4:1.5^~ C4:.5~ Bb3:1 r:1 | r:3 D3:.5 G3:.5 | @.72>.9 Bb3:1^~ A3:.5~ G3:.5 r:1 G3:.5 Bb3:.5 | D4:1^~ C4:.5~ Bb3:.5 r:1 D4:1^~ | E4:1! C#4:.5. E4:.5. A3:1! E4:1^~ | A3:.5!. r:3.5", 4),
      V("@.68 D3:3~ C3:1~ | A2:3 r:1 | Bb2:3~ C3:1~ | D3:3 r:1 | G3:3~ F3:1~ | D3:3 r:1 | @.74 E3:2~ A3:2 | G3:2~ E3:1 r:1", 5), how="slur", late=-.02, loose=.012, breath=.5, lean=.015, fx=soft(-3))
    b("trumpet", trumpet, 1, .42, {"hall": -12},
      V("@.56 D5:1~ A5:2!~ G5:.5~ F5:.5 | E5:1~ F5:.5~ E5:.5~ D5:1.5 r:.5 | D5:1~ F5:2!~ E5:.5~ D5:.5 | C5:1~ D5:.5~ C5:.5~ Bb4:1.5 r:.5 | @.58>.7 Bb4:1~ D5:2!~ C5:.5~ Bb4:.5 | A4:.5~ Bb4:.5~ C5:.5~ D5:.5~ G5:1.5! r:.5 | @.68>.5 A5:1.5!~ G5:.5~ E5:1.5 r:.5 | C#5:.5~ D5:.5~ E5:.5~ G5:.5~ E5:1 r:1", 2),
      V("r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:2 @.75 E5:.5. A5:.5. C#6:1! | E5+A5:.5!. r:3.5", 4),
      V("@.7 r:2.5 A4:.5. D5:.5. F5:.5. | A5:1! r:3 | r:2.5 D5:.5. F5:.5. Bb5:.5!. | r:4 | r:4 | r:2.5 D5:.5. G5:.5. Bb5:.5!. | r:2.5 A4:.5. C#5:.5. E5:.5. | A5:1.5^~ G5:.5~ E5:1 r:1", 5), how="slur", late=-.015, loose=.013, breath=.8, lean=.026, ride=[(160, 192, -2)], fx=soft(-2.5))
    b("fiddle", fiddle, 1.5, .34, {"hall": -15, "club": -14},
      V("@.68 F5:1.5!~ E5:.5~ D5:1~ E5:.5~ F5:.5 | A5:1.5!~ G5:.5~ F5:.5 r:.5 D5:.5~ F5:.5 | Bb5:1.5!~ A5:.5~ F5:1~ G5:.25~ A5:.25~ Bb5:.5 | A5:.5~ G5:.5~ F5:1. r:1 D5:.5~ G5:.5 | @.7>.82 Bb5:1.5!~ A5:.5~ G5:.5~ A5:.5~ Bb5:.5~ C6:.5 | D6:1.5!~ C6:.5~ Bb5:.5~ A5:.5~ G5:.5 r:.5 | A5:.5~ B5:.5~ C#6:.5~ D6:.5~ E6:2! | @.75>.55 r:.5 D6:.25~ C#6:.25~ A5:.5~ G5:.5~ E5:1 r:1", 1), W("r:3 @.6 A4:.5~ D5:.5", 7),
      how="bow", loose=.013, breath=.8, lean=.024, fx=soft(-3, 3300))
    b("cello", cello, -3, -.3, {"hall": -13},
      V("@.55 D3:2~ A3:2 | r:2 F3:.5~ G3:.5~ A3:1 | Bb3:4 | r:2 F3:.5~ G3:.5~ F3:1 | G3:4 | Bb3:1.5~ A3:.5~ Bb3:1 r:1 | C#4:2~ B3:1~ A3:1 | r:2 E3:.5~ G3:.5~ A3:1", 2), how="bow", loose=.013, breath=.8, lean=.02)
    b("strings", section, -5, 0, {"hall": -9},
      V("@.32 F4+A4:4 | -:3.5 r:.5 | F4+Bb4:4 | -:3.5 r:.5 | D4+G4:4 | -:3.5 r:.5 | E4+A4:4 | -:3.5 r:.5", 2),
      V("@.3>.55 A3+D4:4 | -:3.5 r:.5 | Bb3+F4:4 | -:3.5 r:.5 | D4+G4:4 | -:3.5 r:.5 | @.55>.8 C#4+A4:2 E4+A4:2 | r:4", 4), late=-.04, loose=.012, fx=soft(-4))
    b("choir", choir, -6.5, 0, {"hall": -9},
      V("@.45>.8 r:4 | r:4 | r:4 | r:4 | D4+G4:4~ | G4+Bb4:3.5 r:.5 | A4+C#5:2! A4+E5:2! | A4+C#5+E5:.5!. r:3.5", 4),
      V("@.7 A4+D5+F5:3! A4+D5:1 | F4+A4+D5:3 r:1 | F4+Bb4+D5:3! F4+A4+C5:1 | D4+F4+Bb4:3 r:1 | G4+Bb4+D5:3! G4+Bb4+D5:1 | G4+Bb4+G5:3 r:1 | @.76 A4+C#5+E5:2! A4+C#5+E5:2 | G4+C#5+E5:2! A4+C#5:1 r:1", 5), late=-.05, loose=.013, fx=soft(-3))
    b("whistler", whistling, -2.5, -.12, {"hall": -12, "porch": -14},
      V("@.55 r:1 A5:.5~ D6:.5~ F6:2!~ | E6:.5~ D6:2 r:1.5 | r:1 F5:.5~ Bb5:.5~ D6:2!~ | C6:.5~ Bb5:2 r:1.5 | @.6 r:1 G5:.5~ Bb5:.5~ D6:1~ G6:1!~ | F6:1~ D6:.5~ Bb5:1.5 r:1 | A5:.5~ C#6:.5~ E6:2.5!~ D6:.5~ | C#6:1~ A5:1 r:2", 3), how="slur", late=-.02, loose=.016, breath=1.0, lean=.04)
    b("clarinet", clarinet, 0.5, .28, {"hall": -13, "porch": -14},
      V("@.48 r:4 | r:2.5 F4:.5~ E4:.5~ D4:.5 | r:4 | r:2.5 D4:.5~ C4:.5~ Bb3:.5 | r:4 | r:3 D4:.5~ G4:.5~ | E4:3 r:1 | r:4", 3), how="slur", late=-.015, loose=.015, breath=.6, lean=.03)
    b("accordion", accordion, -2.5, -.3, {"club": -15, "hall": -20},
      K(PAH, "@.55 a b c d e f g h", 0), K(PAH, "@.6 b a d c f e g h", 1),
      V("@.3 A3+D4+F4:3.5~ r:.5 | A3+D4+F4:3~ r:1 | Bb3+D4+F4:3.5~ r:.5 | Bb3+D4+F4:3~ r:1 | Bb3+D4+G4:3.5~ r:.5 | Bb3+D4+G4:3~ r:1 | @.34 A3+D4+E4:3.5~ r:.5 | A3+C#4+E4:2.5~ r:1.5", 3), K(PAH, "@.62 a A d C e E g h", 5), loose=.011, fx=soft(-4))
    b("bells", bells, 1, .5, {"hall": -10}, V("@.62 D4:4! | r:4 | r:4 | r:4 | G4:4 | r:4 | r:4 | r:4", 0), V("@.4 D4:4 | r:4 | r:4 | r:4 | G4:4 | r:4 | r:4 | r:4", 3), V("r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:1 @.6 A4:3", 4), V("@.72 D5:4! | r:4 | D5:4 | r:4 | D5:4! | r:4 | A4:4! | r:4", 5), loose=.006)
    b("kettledrums", timpani, -3.5, .12, {"hall": -14}, K(KET, "@.68 a b c d e f g h", 0), K(KET, "@.6 D o B o G f A h", 1), K(KET, "@.45 D o B o G o A o", 2),
      V("@.35 D2:1 r:3 | r:4 | Bb2:1 r:3 | r:4 | @.45>.65 G2:1 r:2 D2:1 | G2:1 r:1 G2:1 D2:1 | @.4>.95 A2:4~! | A2:.5!. r:3.5", 4), K(KET, "@.76 a b c d e f g h", 5), loose=.007, late=-.004, fx=deep(45))
    b("snare", snare, -4, -.1, {"club": -14, "hall": -20}, K(SN, "@.5 a b a c a b d f", 0), K(SN, "@.42 w w w r w w a c", 1),
      K(SN, "@.3>.5 p p p q @.5>.75 q q f s", 4), K(SN, "@.6 b c b d b c b f", 5), loose=.008, late=.006)
    b("tambourine", tambourine, 0, .55, {"club": -14}, V(" | ".join(["@.5 r:1 x:1 r:1 x:1", "r:1 x:.5 x:.5? r:1 x:1"] * 4).replace("| @.5", "|"), 1), loose=.01)
    b("crash", crash, -2, .3, {"hall": -18}, W("@.6 x:4!", 0), W("@.5 x:4~", 39 - 1), W("@.72 x:4!", 40), W("@.55 x:4", 44), loose=.004)
    return b

HYMN = "r:2 A4:1~ D5:1~ | F5:3!~ E5:1~ | D5:3 r:1 | Bb4:1~ D5:1~ F5:2 | G5:3^~ F5:1~ | G5:2~ D5:1.5 r:.5 | E5:2~ A5:2!~ | -:1 G5:1~ E5:1 r:1"
def down(text): return re.sub(r"([A-G][#b]?)(\d)", lambda m: m[1] + str(int(m[2]) - 1), text)
def hero():
    b = Band("hero", 90, 192, seed=57, tail=6.0); V = lambda text, v, vel=.65: W(text, v * 8, 4, vel); K = lambda t, w, v: V(cells(t, w), v)
    b("choir", choir, -0.5, .08, {"hall": -10}, V("@.68 " + HYMN, 0),
      V("r:4 | @.7 A4+D5:.5!. A4+D5:.5. A4+D5+F5:1.5! r:1.5 | r:4 | F4+Bb4:.5!. F4+Bb4:.5. F4+Bb4+D5:1.5! r:1.5 | r:4 | G4+Bb4:.5!. G4+Bb4:.5. G4+D5+G5:1.5! r:1.5 | r:4 | @.76 E4+A4:.5!. A4+C#5:.5. A4+C#5+E5:1.5! r:1.5", 3),
      V("r:4 | r:4 | @.55 F4:.5~ Bb4:.5~ D5:2!~ C5:1~ | Bb4:3 r:1 | r:4 | r:4 | @.7>.9 A4+E5:2! A4+E5:2 | A4+C#5+E5:.5!. r:3.5", 4), V("@.82 " + HYMN, 5), how="slur", late=-.05, loose=.013, breath=.8, lean=.024, ride=[(96, 128, -2.5)], fx=soft(-3))
    b("men", choir, -3.5, -.12, {"hall": -10}, V("@.62 " + down(HYMN), 0), V("@.55 A3:.5~ D4:.5~ F4:3!~ | D4:3 r:1 | r:4 | r:4 | @.6 D4:4~ | -:2~ G4:1.5 r:.5 | @.7>.85 C#4:2~ E4:2 | A3:.5!. r:3.5", 4), V("@.72 " + down(HYMN), 5), how="slur", late=-.05, loose=.015, breath=.7, lean=.02, fx=soft(-3))
    b("horns", horns, 1, .24, {"hall": -13},
      V("@.72 A3:.25 D4:.25 F4:.75!~ E4:.25~ D4:.5. r:2 | r:4 | r:2 D4:.25 F4:.25 Bb4:.75^~ A4:.25~ F4:.5. | r:4 | r:4 | r:4 | r:4 | r:2 @.66 E4:.25 A4:.25 C#5:.75^~ B4:.25~ A4:.5.", 0),
      V("@.62 " + down(HYMN), 1), V("r:4 | r:4 | r:4 | r:4 | @.62 D4:.5 G4:.5 Bb4:3^~ | G4:3 r:1 | @.72>.9 A3:.5. C#4:.5. E4:1! C#4:.5. E4:.5. A4:1! | A4+C#5+G5:.5!. r:2.5 @.8 A3:.5! D4:.5!", 4),
      V("@.76 " + TUNE + "r:1", 5), how="slur", late=-.02, loose=.011, breath=.7, lean=.02, fx=soft(-3))
    b("trumpet", trumpet, 1, .42, {"hall": -12}, V("@.64 " + HYMN, 1),
      V("@.7 A4:.5 D5:.5 F5:1^~ E5:.5 F5:.5~ D5:1. | r:4 | Bb4:.5 D5:.5 F5:1^~ G5:.5 F5:.5~ D5:1. | r:4 | D5:.5 G5:.5 Bb5:1!~ A5:.5 G5:.5~ D5:1. | r:4 | @.76 C#5:.5. E5:.5. A5:1^~ G5:.5 E5:.5~ C#5:1. | r:4", 3),
      V("r:4 | r:4 | r:4 | r:4 | @.62 r:4 | D5:.5 G5:.5 Bb5:2^~ A5:1~ | -:1 r:1 @.78 E5:.5. A5:.5. C#6:1! | E5+A5:.5!. r:3.5", 4), how="slur", late=-.015, loose=.013, breath=.8, lean=.024, fx=soft(-3))
    b("trombones", trombone, -0.5, -.4, {"hall": -13},
      V("@.55 D3:4~ | A2:3 r:1 | Bb2:4~ | D3:3 C3:1 | Bb2:4~ | G2:3 r:1 | A2:4~ | C#3:2 r:2", 0), V("@.62 r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | r:3 A3:1!~.", 3),
      V("r:4 | r:4 | r:4 | r:4 | r:4 | r:4 | @.7>.88 A2:1! A2:1! C#3:1! E3:1! | A2:.5!. r:3.5", 4), V("@.7 D3:3 D3:1 | A2:3 r:1 | Bb2:3 Bb2:1 | D3:2~ F3:1 r:1 | G3:3 G3:1 | D3:3 r:1 | E3:2~ A3:2 | G3:2~ E3:1 r:1", 5), how="slur", late=-.02, loose=.012, breath=.4, lean=.012, fx=soft(-3))
    b("fiddle", fiddle, 4.5, .3, {"hall": -15, "club": -14},
      V("@.62 D5:.5. F5:.5. A5:.5. D6:.5!. r:2 | r:1 A5:.5!~ F5:.5 D5:.5~ F5:.5~ A5:.5. r:.5 | r:1 Bb5:.5!~ A5:.5 F5:.5~ D5:.5~ F5:.5. r:.5 | r:2.5 F5:.5~ A5:.5~ Bb5:.5. | r:1 D6:.5!~ Bb5:.5 G5:.5~ Bb5:.5~ D6:.5. r:.5 | r:2.5 G5:.25~ A5:.25~ Bb5:.25~ C6:.25~ D6:.5!. | r:2.5 A5:.5~ C#6:.5~ E6:.5!. | r:1 E6:.25~ D6:.25~ C#6:.5~ A5:.5~ G5:.5~ E5:.5. r:.5", 1), how="bow", loose=.013, breath=.5, lean=.015, fx=soft(-3, 3300))
    b("hummer", hum, 4, -.1, {"porch": -13, "hall": -14},
      V("@.55 r:2 A3:1~ D4:1~ | F4:3!~ E4:1~ | D4:2.5 r:1.5 | r:1 F4:1~ G4:.5~ F4:.5~ D4:1 | @.6 r:1 G4:1~ Bb4:2!~ | A4:.5~ G4:1.5~ D4:1 r:1 | E4:1~ G4:1~ E4:1.5~ D4:.5~ | C#4:2 r:2", 2), how="slur", late=-.03, loose=.016, breath=.9, lean=.04)
    b("flute", flute, 0, .35, {"hall": -10}, V("@.45 r:4 | r:4 | r:2.5 A5:.5~ G5:.5~ F5:.5~ | D5:1.5 r:2.5 | r:4 | r:2.5 G5:.5~ A5:.5~ Bb5:.5~ | A5:2 r:2 | r:2 E5:.5~ G5:.5~ E5:1", 2), how="slur", late=-.02, loose=.016, breath=.7, lean=.03)
    uk = lambda c, p: " ".join(c + q for q in p.split()); u1 = ":1.5~ :.5? :1 :.5? :.5."; u2 = ":2~ :1? :1."
    b("ukulele", ukulele, -2, .2, {"porch": -13, "hall": -20}, V("@.42 " + " | ".join(uk(c, p) for c, p in (("D4+A4+D5", u1), ("D4+F4+A4", u2), ("D4+F4+Bb4", u1), ("D4+F4+Bb4", u2), ("D4+G4+Bb4", u1), ("D4+G4+Bb4", u2), ("E4+A4+D5", u1), ("E4+A4+C#5", ":2~ :2?~"))), 2), how="strums", loose=.013)
    b("accordion", accordion, -2, -.3, {"club": -15, "hall": -20}, K(PAH, "@.55 b a d c f e g h", 0), K(PAH, "@.5 b b d d f f g h", 3), K(PAH, "@.6 A b c C f E g h", 5), loose=.011, fx=soft(-4))
    b("bells", bells, 1, .5, {"hall": -10}, V("@.7 D4:4! | r:4 | r:4 | r:4 | G4:4 | r:4 | r:4 | r:4", 0), V("@.38 D4:4 | r:4 | r:4 | r:4 | r:4 | r:4 | A4:4 | r:4", 2), V("@.75 D5:4! | r:4 | r:4 | r:4 | G4:4! | r:4 | A4:4 | r:4", 5), loose=.006)
    b("kettledrums", timpani, -3.5, .12, {"hall": -14}, K(KET, "@.7 D o B d G o A h", 0), K(KET, "@.62 a b c d e f g h", 1), K(KET, "@.62 D b B d G f A h", 3),
      V("@.35 D2:1 r:3 | r:3 D2:1 | Bb2:1 r:3 | r:3 F2:1 | @.5>.65 G2:1 r:1 G2:1 r:1 | G2:1 D2:1 G2:1 D2:1 | @.4>.95 A2:4~! | A2:.5!. r:3.5", 4), K(KET, "@.78 a b c d e f g h", 5), loose=.007, late=-.004, fx=deep(45))
    b("snare", snare, -4, -.1, {"club": -14, "hall": -20}, K(SN, "@.45 r w w w w w a c", 0), K(SN, "@.52 a b a c a b d f", 1), K(SN, "@.3>.5 o o p p @.5>.75 q q f s", 4), K(SN, "@.6 b c b d b c b f", 5), loose=.008, late=.006)
    CL = "r:1 x:1 r:1 x:1"; b("claps", claps, -2, -.45, {"club": -13}, V(" | ".join(["@.6 " + CL] + [CL] * 6 + ["r:1 x:1 x:.5 x:.5 x:1!"]), 1), V("r:4 | r:2.5 @.65 x:.5! x:1! | r:4 | r:2.5 x:.5! x:1! | r:4 | r:2.5 x:.5! x:1! | r:4 | r:2.5 x:.5! x:1!", 3), loose=.011)
    b("shout", hey, -3, 0, {"hall": -10}, W("@.6 r:3 A4:.5! r:.5", 31), W("@.7 r:1 A4:.5! r:2.5", 39))
    b("crash", crash, -2, .3, {"hall": -18}, W("@.55 x:4!", 0), W("@.5 x:4~", 38), W("@.72 x:4!", 40), W("@.55 x:4", 44), loose=.004)
    return b

# ---------------------------------------------------------------- the big ones
def boss():
    b = Band("boss", 106, 200, seed=73, tail=6.0, tempo=[(0, 100), (20, 104), (60, 107), (92, 107), (98, 100), (100, 94), (122, 92), (129, 104), (130, 113), (172, 117), (179, 112), (184, 104), (192, 96), (200, 100)])
    B = lambda text, bar, vel=.65: W(text, bar, 5, vel); hole = "r:5"
    b("trombones", trombone, 3, -.25, {"hall": -13, "club": -15},
      B("r:5 | @.6 r:3.5 G2:.5~ A2:1 | r:5 | @.5>.9 A2:3!~ r:2", 0),
      B("@.78 A2:.5 D3:.5 F3:2^~ E3:.5~ D3:1.5 | r:1 D3:.5. F3:.5. Ab3:1.5^~ G3:.5~ F3:1 | F2:.5 Bb2:.5 Db3:2^~ C3:.5~ Bb2:1.5 | r:1 A2:.5. C#3:.5. E3:1 G3:.5!. r:1.5 | @.82 D3:.5 F3:.5 A3:2^~ G3:.5~ F3:1.5 | r:1 G3:.5. Bb3:.5. D4:1.5^~ C4:.5~ Bb3:1 | G3:.5 Bb3:.5 Eb4:2^~ D4:.5~ Bb3:1.5 | C#4:1! A3:.5. E3:.5. A2:1!~. r:2", 4),
      B("r:5 | r:1.75 @.7 A2:1!~ r:2.25 | r:5 | r:1.75 G2:.5~ A2:.5 r:2.25 | r:5 | r:1.75 A2:.5~ Bb2:.5 r:2.25 | r:5 | @.6>.95 A2:3!~ r:2", 12), B("@.45>.95 A2:2~ Bb2:1~ C3:1~ C#3:1~ | D3:1~ Eb3:1~ E3:1.5 r:1.5", 24),
      B("@.72 r:3 D3:.5. F3:.5. A3:1!~. | r:5 | r:3 F3:.5. Bb3:.5. Db4:1!~. | r:5 | r:3 A3:.5. D4:.5. F4:1!~. | r:5 | r:3 Bb3:.5. Eb4:.5. G4:1!~. | r:5 | r:2 A3:.5! D4:.5! F4:1^~ E4:.5~ D4:.5 | A3:1! C#4:1! E4:1! C#4:.5!. r:1.5", 26),
      B("r:1 @.75 D4:1.5!~. r:2.5 | r:1 Ab3:1.5!~. r:2.5 | r:5 | r:1 @.5>.95 A2:3!~ r:1", 36), how="slur", late=-.02, loose=.013, breath=.5, lean=.024, fx=soft(-2.5))
    b("horns", horns, 3.5, .25, {"hall": -12},
      B("r:3 @.75 D4+Ab4:1!. r:1", 13), B("r:3 @.75 C4+F#4:1!. r:1", 15),
      B("@.82 A3:.5 D4:.5 F4:2^~ E4:.5~ D4:1.5 | r:1 D4:.5. F4:.5. Ab4:1.5^~ G4:.5~ F4:1 | F4:.5 Bb4:.5 Db5:2^~ C5:.5~ Bb4:1.5 | r:1 A4:.5. C#5:.5. E5:.5!. r:2.5 | @.86 A4:.5 D5:.5 F5:2^~ E5:.5~ D5:1.5 | r:1 G4:.5. Bb4:.5. D5:1.5^~ C5:.5~ Bb4:1 | @.9 Bb4:.5 Eb5:.5 G5:2!~ F5:.5~ Eb5:1.5 | r:1 C#5:.5. E5:.5. G5:1^~ E5:.5~ C#5:.5 A4:1 | A4:.5 D5:.5 F5:1^~ E5:.5~ D5:.5 r:2 | C#5:1! E5:1! G5:1! E5:.5!. r:1.5", 26),
      B("@.8 F4+A4:1.5!~. r:3.5 | r:2.5 D4+F4:1.5!~. r:1", 36), how="slur", late=-.02, loose=.012, breath=.6, lean=.024, fx=soft(-3))
    b("tuba", tuba, 0, 0, {"club": -15, "hall": -22},
      B("@.85 D2:1.5!~. r:3.5 | @.65 D2:1 r:2 A1:1. r:1 | @.85 D2:1.5!~. r:3.5 | r:5", 0), B("@.72 D2:1! r:2 A1:1. r:1 | D2:1! r:1.5 D2:.5. G#1:1. r:1 | Bb1:1! r:2 F1:1. r:1 | A1:1! r:2.5 @.9 A1:1.5! | @.76 D2:1! r:2 F2:1. r:1 | G2:1! r:1.5 G2:.5. D2:1. r:1 | Eb2:1! r:2 Bb1:1. r:1 | A1:1! r:2 r:1 @.9 E1:1!", 4),
      B("@.42 D2:.5. r:2 A1:.5. r:2 | D2:.5. r:2.5 @.92 D2:1!~. r:1 | @.42 C2:.5. r:2 G1:.5. r:2 | C2:.5. r:2.5 @.92 C2:1!~. r:1 | @.42 Bb1:.5. r:2 F1:.5. r:2 | Bb1:.5. r:4.5 | @.5 A1:.5. r:2 E2:.5. r:2 | r:4 @.95 A1:1!~.", 12), B("r:5 | r:5 | r:4 @.85 D2:1!~.", 36), loose=.009, late=-.015, fx=deep(36))
    RF = {"D": "D2:1! D2:.5. D2:1! F2:.5. Ab2:.5! A2:.5 G2:.5. F2:.5.", "e": "D2:1! D2:.5. D2:1! D2:.5. A1:.5! C2:.5. D2:.5! F2:.5.", "B": "Bb1:1! Bb1:.5. Bb1:1! Db2:.5. F2:1! E2:.5. Db2:.5.", "h": "A1:1! A1:.5. A1:.5! r:3", "G": "G1:1! G1:.5. G1:1! Bb1:.5. D2:1! Db2:.5. Bb1:.5.", "E": "Eb2:1! Eb2:.5. Eb2:1! G2:.5. Bb2:1! A2:.5. G2:.5.", "A": "A1:1! A1:.5. A1:1! C#2:.5. E2:1! G2:.5. C#2:.5.", "Z": "A1:1! A1:1! A1:1! A1:.5!. r:1.5"}
    b("bass", ebass, -1, 0, {"club": -19}, B(cells(RF, "@.72 D e B h D G E A e Z"), 26), loose=.008, fx=deep(40))
    b("low strings", cello, -1, -.45, {"club": -14, "hall": -19}, B(re.sub(r"([A-G][#b]?)(\d)", lambda m: m[1] + str(int(m[2]) + 1), cells(RF, "@.6 D e B h D G E A e Z")), 26), loose=.011, fx=soft(-3))
    b("clarinet", clarinet, .5, .3, {"club": -13, "hall": -17},
      B("@.62 A4:.25~ D5:.25~ F5:.5!~ E5:.25~ D5:.25 A4:.5. D5:.5. F5:.5. A5:.5^~ G5:.25~ F5:.25 E5:.5. D5:.5. | E5:.25~ F5:.25~ G5:.5!~ F5:.25~ E5:.25 C#5:.5. E5:.5. r:2.5 | G4:.25~ C5:.25~ E5:.5!~ D5:.25~ C5:.25 G4:.5. C5:.5. E5:.5. G5:.5^~ F5:.25~ E5:.25 D5:.5. C5:.5. | D5:.25~ E5:.25~ F5:.5!~ E5:.25~ D5:.25 C5:.5. E5:.5. r:2.5 | "
        "@.68 F5:.25~ Bb5:.25~ D6:.5!~ C6:.25~ Bb5:.25 F5:.5. Bb5:.5. D6:.5. F6:.5^~ E6:.25~ D6:.25 C6:.5. Bb5:.5. | A5:.25~ Bb5:.25~ C6:.5!~ Bb5:.25~ A5:.25 F5:.5. D5:.5. r:1.5 @.4 F5:.5?. r:.5 | @.74 C#5:.25~ E5:.25~ G5:.5!~ F5:.25~ E5:.25 C#5:.5. E5:.5. G5:.5. A5:.5. Bb5:.5. C#6:.5. E6:.5. | r:5", 12), B("r:1.5 @.5 A5:.5?. r:.5 A5:.5?. r:2", 38), how="slur", late=-.015, loose=.013, breath=.4, lean=.012, fx=soft(-3))
    b("pizz", pizz, 3, -.2, {"club": -14}, B("@.55 r:.5 A3+D4:.5. r:1 A3+D4:.5. r:.5 A3+D4:.5. r:1 F3:.5. | r:.5 A3+C#4:.5. r:1 A3+C#4:.5. r:2.5 | r:.5 G3+E4:.5. r:1 G3+E4:.5. r:.5 G3+E4:.5. r:1 E3:.5. | r:.5 G3+E4:.5. r:1 G3+E4:.5. r:2.5 | r:.5 F3+D4:.5. r:1 F3+D4:.5. r:.5 F3+D4:.5. r:1 D3:.5. | r:.5 F3+D4:.5. r:1 F3+D4:.5. r:2.5 | @.55>.75 r:.5 G3+E4:.5. r:.5 G3+E4:.5. r:.5 G3+E4:.5. r:.5 G3+E4:.5. A3+E4:.5. A3+G4:.5. | r:5", 12), loose=.012)
    b("bass clarinet", bassclarinet, 4, .15, {"hall": -12, "club": -14}, B("r:5 | @.55 A2:.5. D3:.5. F3:1.5~ E3:.5. D3:.5. r:1.5 | r:5 | r:1 @.5 F2:.5. Bb2:.5. Db3:1.5~ C3:.5. r:1", 20), how="slur", loose=.016, breath=.5, lean=.03)
    b("zombeans", groan, -0.5, -.05, {"hall": -9}, B("r:1.5 @.6 D3:3.5 | r:5 | r:1.5 D3+Ab3:3.5 | r:5", 0), B("r:3 @.42 A2:2? | r:5 | r:2.5 @.45 Ab2:2.5? | r:5 | @.5>.8 A2:5~ | D3:3 r:2", 20), B("@.62 D3+A3:5 | D3+Ab3:4 r:1 | Bb2+F3:5 | E3+A3:1.5! r:3.5", 26), B("r:5 | r:5 | r:2.5 @.6 D3:2.5~. | r:1 @.5>.9 A2:3~ r:1", 36), late=-.06, loose=.016, fx=soft(-3))
    b("choir", choir_oh, -8, .05, {"hall": -8}, B("@.74 D4+A4+D5:5! | D4+G4+Bb4:4 r:1 | Eb4+G4+Bb4:5! | E4+G4+C#5:4 r:1 | F4+A4+D5:4! r:1 | E4+A4+C#5:3! r:2", 30), late=-.05, loose=.014, fx=soft(-3))
    b("pedal organ", pedal, -4, 0, {"hall": -20}, B("@.6 D2:4.5! r:.5 | r:5 | D2:4.5! r:.5 | r:5", 0), B("@.5 D2:5 | -:4 r:1 | Bb2:5 | A2:3 r:2 | D2:5 | G2:4 r:1 | Eb2:5 | A2:2.5 r:2.5", 4), B("@.4 D2:5 | -:5 | -:5 | -:4 r:1 | @.4>.7 A2:5 | -:3.5 r:1.5", 20), late=-.06, fx=deep(32))
    b("organ", organ, 0, .4, {"hall": -10}, B("r:4.5 @.5 F4+Ab4+D5:.5. | r:4 F4+Ab4+D5:.5. r:.5 | r:4.5 F4+Bb4+Db5:.5. | r:5 | r:4.5 F4+A4+D5:.5. | r:4 G4+Bb4+D5:.5. r:.5 | r:4.5 G4+Bb4+Eb5:.5. | r:5", 4), late=-.02, loose=.01, fx=soft(-5))
    BL = "x:1! r:4"
    b("taiko", taiko, 0.5, -.15, {"hall": -13, "club": -17}, B("@.95 x:3! x:1.5? r:.5 | @.6 x:3 x:2 | @.95 x:3! x:1.5? r:.5 | @.35>.85 x:3~ r:2", 0),
      B("@.78 x:2.5! x:.5? x:1 x:1. | x:1.5! x:1. x:1.5 x:.5. x:.5. | x:2.5! x:.5? x:1 x:1. | x:1! x:.5. x:.5. x:1 r:.5 @.95 x:1.5! | @.8 x:2.5! x:.5? x:1 x:1. | x:1.5! x:1. x:1.5 x:.5. x:.5. | x:2.5! x:.5 x:1 x:.5 x:.5 | x:1! x:.5 x:.5 x:1! r:1 @1 x:1!", 4),
      B("@.35 x:2.5 x:2.5. | x:2 r:1 @.98 x:2! | @.35 x:2.5 x:2.5. | x:2 r:1 @.98 x:2! | @.38 x:2.5 x:2.5. | x:2 r:3 | @.4>.6 x:1.5 x:1.5. x:1 x:1. | @.4>.9 x:3~ r:1 @1 x:1!", 12),
      B("@.32 x:.75 x:4.25? | x:.75 x:4.25? | x:.75 x:4.25? | x:.75 x:4.25? | @.3 x:.75 x:1.75? x:.75 x:1.75? | @.35>.9 x:3.5~ r:1.5", 20),
      B("@.88 x:1.5! x:1.5! x:1! x:1 | x:1.5! x:1. x:.5 x:1! x:.5. x:.5. | x:1.5! x:1.5! x:1! x:1 | x:1.5! x:.5! r:2 @1 x:1! | @.88 x:1.5! x:1.5! x:1! x:1 | x:1.5! x:1. x:.5 x:1! x:.5. x:.5. | x:1.5! x:1.5! x:1! x:1 | x:1.5! x:1.5! x:.5 x:.5 x:.5! x:.5! | x:1.5! x:1.5! x:1! x:1! | x:1! x:1! x:1! x:.5!. r:1.5", 26),
      B("@.98 x:1! r:1.5 x:.5 x:.5. x:.5 x:1! | r:1 x:.5 x:.5. r:1 x:.25 x:.25. x:.5 r:1 | r:4 @.98 x:1! | r:1 @.35>.9 x:3~ r:1", 36), loose=.009, fx=deep(40))
    b("kettledrums", timpani, -2, .25, {"hall": -13}, B("@.9 D2:5! | r:5 | D2:5! | @.35>.85 A2:3~! r:2", 0), B("@.6 r:3 D2:1 A2:1 | r:5 | r:3 Bb2:1 F2:1 | r:3.5 @.9 A2:1.5! | @.6 r:3 D2:1 A2:1 | r:5 | r:3 Eb2:1 Bb2:1 | r:4 @.95 A2:1!", 4), B("r:5 | r:3 @.95 D2:2! | r:5 | r:3 C3:2! | r:5 | r:5 | r:5 | @.35>.85 A2:3~! r:1 @.95 A2:1!", 12), B("@.2>.95 A2:5~! | -:3.5 r:1.5", 24),
      B("@.8 D2:3! A2:1 D2:1 | r:5 | Bb2:3! F2:1 Bb2:1 | A2:1.5! r:2.5 @.95 A2:1! | @.82 D2:3! A2:1 D2:1 | r:5 | Eb2:3! Bb2:1 Eb2:1 | A2:1.5 A2:1.5 A2:.5 A2:.5 A2:.5! A2:.5! | D2:3! A2:1 D2:1 | A2:1! A2:1! A2:1! A2:.5!. r:1.5", 26), B("@.95 D2:2! r:3 | r:5 | r:4 D2:1! | r:1 @.35>.9 A2:3~! r:1", 36), loose=.008, fx=deep(45))
    b("boots", stomp, -3, 0, {"hall": -13}, B("@.95 x:5! | @.6 x:3 x:2 | @.95 x:5! | r:5", 0), B("@.7 x:3! x:2 | x:3! x:2 | x:3! x:2 | x:3! r:.5 @.95 x:1.5! | @.72 x:3! x:2 | x:3! x:2 | x:3! x:2 | x:3 r:1 @.95 x:1!", 4), B("r:5 | r:3 @.95 x:2! | r:5 | r:3 x:2! | r:5 | r:5 | r:5 | r:4 x:1!", 12), B("r:4 @.95 x:1!", 29), B("@.95 x:1! r:4 | r:5 | r:4 x:1!", 36), loose=.008, fx=deep(55))
    b("snare", snare, -3, .12, {"club": -13, "hall": -18}, B(" | ".join(["@.55 r:1.5 x:1.5! x:.5? x:1! x:.25? x:.25?", "r:1.5 x:1! x:.5? r:.5 x:1! x:.25? x:.25?", "r:1.5 x:1.5! x:.5? x:1! x:.25? x:.25?", "x:.5 x:.5 x:.5 x:.5! r:3", "@.6 r:1.5 x:1.5! x:.5? x:1! x:.25? x:.25?", "r:1.5 x:1! x:.5? r:.5 x:1! x:.25? x:.25?", "r:1.5 x:1.5! x:.5? x:1! x:.25? x:.25?", "@.5>.85 x:5~", "@.65 x:.5! x:.25? x:.25? x:.5 x:1.5! x:.5? x:1! x:.25 x:.25", "x:1! x:1! x:1! x:.5!. r:1.5"]), 26), loose=.009, late=.006)
    b("scrap", spoon, 2, .55, {"club": -12, "hall": -16}, B("r:4.5 @.5 F5:.5. | r:5 | r:4.5 F5:.5. | r:5 | r:4.5 F5:.5. | r:5 | r:4.5 F5:.5. | r:5", 4), B("r:5 | r:4 @.5 C5:1!? | r:5 | r:4 E5:1!? | r:5 | r:5 | r:5 | r:5", 12), B("r:5 | r:2 @.4 C5:1!? r:2", 21), B("r:5 | r:4 @.6 C5:1! | r:.5 G4:.5 @.45 E5:.5. C5:.5! r:3", 36), loose=.012)
    b("anvil", anvil, 0, -.5, {"hall": -12}, B("r:5 | r:4 @.6 C6:1. | r:5 | r:5 | r:5 | r:4 C6:1. | r:5 | r:5", 4), loose=.008)
    b("shiver", trem, -2, .3, {"hall": -10}, B("@.2>.6 D4+Eb4:3 r:2", 3), B("@.2>.75 D4+Ab4:5 | Eb4+A4:3.5 r:1.5", 24), late=-.03)
    b("crash", crash, -2, .35, {"hall": -17}, B("@.6 x:5", 0), B("@.8 x:5!", 26), B("@.7 x:5!", 30), B("@.7 x:5!", 34), B("@.8 x:1!. r:4", 36), loose=.004)
    return b

# ---------------------------------------------------------------- short ones
def one(name, bpm, beats, seed, tail, sec, tempo=None):
    b = Band(name, bpm, beats, seed=seed, tail=tail, once=True, tempo=tempo); b.sec = sec; return b
def cut(b, rel=.6):
    x = b.play(); return fade(pad(x, int(b.sec * R)), .001, rel)

def victory():
    """Bb, C, then D major: the F of the motif becomes F sharp and stays. The last honk is the tuba, late."""
    b = one("victory", 124, 16, 5, 2.0, 7.6)
    b("horns", horns, 1, .15, {"hall": -12}, W("@.85 A4:.5! D5:.5 F5:1.5^~ E5:.5~ D5:1 | A4:.5! D5:.5 F#5:2.5!~ E5:.5~ | D5:3 r:.5 A4:.5. | D5:.75!. r:3.25"), how="slur", late=-.012, loose=.01, breath=.4, lean=.015, fx=soft(-3))
    b("trumpet", trumpet, -2, .4, {"hall": -12}, W("@.8 r:1 D5:1.5^~ C5:.5~ Bb4:1 | D5:.5! F#5:.5 A5:2.5^~ G5:.5~ | F#5:.5~ A5:.5~ D6:2! r:.5 C#6:.5. | D6:.75!. r:3.25"), how="slur", late=-.012, loose=.012, breath=.3, lean=.012, fx=soft(-3))
    b("trombones", trombone, -3, -.4, {"hall": -13}, W("@.8 r:1 Bb2+F3:1.5! C3+G3:1.5! | r:1 D3+A3:3! | D3+F#3:3 r:.5 A2:.5. | D3+A3:.75!. r:3.25"), late=-.015, loose=.011, fx=soft(-3))
    b("choir", choir, -2, 0, {"hall": -8}, W("r:4 | r:1 @.8 F#4+A4+D5:3^~ | -:3.5 r:.5 | F#4+A4+D5:1.5! r:2.5"), late=-.05, loose=.012, fx=soft(-3))
    b("accordion", accordion, -6, -.25, {"club": -14}, W("r:1 @.6 D4+F4:.5. D4+F4:.5. E4+G4:.5. E4+G4:.5. E4+G4:.5. r:.5 | r:1 F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. | F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. F#4+A4:.5. r:1 | F#4+A4:.5!. r:3.5"), loose=.01, fx=soft(-4))
    b("tuba", tuba, -1, -.05, {"club": -15, "hall": -20}, W("@.8 A1:1! Bb1:1.5! C2:1.5! | r:1 D2:1! A1:1. D2:1. | A1:1. D2:1. A1:1 r:1 | D2:.75!. r:1 @.6 D2:1!~. r:1.25"), late=-.012, loose=.01, fx=deep(38))
    b("bells", bells, 4, .5, {"hall": -10}, W("r:4 | r:1 @.8 D5:3! | A4:3 r:1 | D5:4!"), loose=.005)
    b("drums", snare, -7, -.1, {"club": -13, "hall": -19}, W("@.75 x:1~ x:.75! x:.25 x:.5! x:.5 x:.5! x:.25 x:.25 | x:1~ x:.75! x:.25 x:.5! x:.25 x:.25 x:.5! x:.5 | x:.75! x:.25 x:.5! x:.25 x:.25 x:.5! x:.5 @.6>.95 x:1~ | x:.5!. r:3.5"), loose=.007)
    b("kettledrums", timpani, -2, .2, {"hall": -14}, W("@.85 A2:1! Bb2:1.5! C3:1.5! | A2:1 D2:3! | r:3 A2:.5 A2:.5 | D2:4!"), loose=.006, fx=deep(45))
    b("crash", crash, -4, -.3, {"hall": -17}, W("r:4 | r:1 @.85 x:3! | r:4 | @.9 x:4!"))
    b("people", hey, -5, 0, {"hall": -10}, W("r:4 | r:4 | r:4 | r:.75 @.8 A4:1!~ r:2.25")); b("hands", claps, -8, .1, {"club": -12}, W("r:4 | r:4 | r:4 | r:1 @.6 x:3~"))
    return cut(b, 1.0)

def defeat():
    """The motif without its last note. They come in one after another, too late, and fall over; the tuba finds the missing D, much too low."""
    b = one("defeat", 100, 9, 9, 2.0, 5.6, tempo=[(0, 112), (2, 100), (5, 78), (9, 70)])
    b("horns", horns, 0, .15, {"hall": -13}, W("@.8 A4:.5! D5:.5 F5:1.5!~. r:1.5 | r:4", 0), late=-.015, loose=.01, fx=soft(-3))
    b("trombone", trombone, 1, -.35, {"hall": -13}, W("r:1.25 @.75 F3:.5 E3:1.75!~. r:.5 | r:4", 0), late=-.01, loose=.012)
    b("mute", mutetrumpet, 5, .35, {"club": -12, "hall": -16}, W("r:4 | @.6 E5:.75!~ C#5:1.25~. r:2", 0), loose=.01, fx=soft(-3))
    b("accordion", accordion, -4, -.2, {"club": -14}, W("@.6 A3+D4+F4:.5. r:.5 A3+D4+F4:.5. r:.5 G#3+D4+E4:1.5~ r:.5 | r:4", 0), loose=.012, fx=soft(-4))
    b("tuba", tuba, 2, 0, {"club": -13, "hall": -17}, W("@.75 D2:.5!. r:.5 A1:.5. r:2.5 | r:2.5 @.7 F2:.5~ E2:1~ | D2:2!~. r:2", 0), how="slur", late=-.01, loose=.01, fx=deep(38))
    b("drum", snare, -6, 0, {"club": -13}, W("@.8 x:.5! x:.5 x:.5! r:2.5 | r:4", 0)); b("toms", tom, 2, -.3, {"club": -12, "hall": -17}, W("r:2.25 @.85 F3:.25 C3:.3 C3:.2 G2:.45! E2:.55! | r:4", 0), loose=.012)
    b("cans", spoon, -1, .4, {"club": -11, "hall": -15}, W("r:3.25 @.7 G4:.4! E5:.35 | r:.3 @.5 C5:.4!? r:1.8 @.3 F5:1.5!?", 0), loose=.012); b("cymbal", crash, -5, .3, {"hall": -17}, W("r:3 @.7 x:1!. | r:4", 0))
    return cut(b, .8)

def act_rise():
    """Four beats at 90 that land on the next bar's one: motif, held note swelling, blow."""
    b = one("act_rise", 90, 5, 13, 2.0, 3.1); up = lambda x: (soft(-3)(x).T * amp(np.interp(np.arange(len(x)) / R, [0, .5, 2.6], [0, -1, 9]))).T   # everybody leans into it
    b("horns", horns, 1, .15, {"hall": -12}, W("@.62>.9 A3:.5! D4:.5~ F4:1.5!~ E4:.5~ D4:1 | D4+A4:.5!. r:.5 r:3"), how="slur", late=-.012, loose=.009, fx=up)
    b("trumpet", trumpet, 1, .4, {"hall": -12}, W("r:2 @.55>.9 A4:.5. D5:.5. F5:.5. A5:.5!. | D5+A5:.5!. r:3.5"), late=-.012, loose=.009, fx=soft(-3))
    b("kettledrums", timpani, 2, -.1, {"hall": -14}, W("@.6 D2:1! @.35>.95 A2:3~! | @.95 D2:1! r:3"), fx=deep(45)); b("snare", snare, -5, .1, {"club": -14}, W("@.55 x:.5! x:.25? x:.25? @.3>.9 x:3~ | x:.5! r:3.5"))
    b("choir", choir, 1, 0, {"hall": -9}, W("r:1 @.4>.8 A4+D5:3~ | A4+D5:.6! r:3.4"), late=-.05, fx=up); b("crash", crash, -5, .3, {"hall": -18}, W("r:1 @.55 x:3~ | r:4"))
    b("taiko", taiko, -1, 0, {"hall": -14}, W("@.6 x:1! r:2 x:.5 x:.5 | @1 x:1! r:3"), fx=deep(42)); return cut(b, .3)

def front_push():
    b = one("front_push", 120, 6, 17, 2.0, 3.1)
    b("horns", horns, 2, .12, {"hall": -12}, W("@.8 A3:.25! D4:.25 F4:.75^~ G4:.25 A4:.5!. C5:.5. D5:1.25! r:.25 | r:4"), how="slur", late=-.012, loose=.009, lean=.01, fx=soft(-3))
    b("trombones", trombone, -2, -.4, {"hall": -13}, W("@.8 D3:.5!. r:.25 D3:.5. r:.25 F3:.5!. G3:.5. D3+A3:1.25! r:.25 | r:4"), late=-.012, loose=.01, fx=soft(-3))
    b("drum", snare, -5, .1, {"club": -13}, W("@.75 x:.5! x:.25? x:.25 x:.5! x:.25 x:.25 x:.5! x:.25 x:.25 x:1! | r:4")); b("taiko", taiko, -2, -.1, {"hall": -14}, W("@.9 x:1! x:1 x:.5! x:.5 x:1! | r:4"), fx=deep(42)); b("kettledrums", timpani, -3, .25, {"hall": -14}, W("@.85 D2:1! r:1 A2:.5 A2:.5 D2:1! | r:4"), fx=deep(45))
    b("people", hey, -4, 0, {"hall": -10}, W("r:3.75 @.8 A4:.25! | r:4")); b("bell", bells, 3, .5, {"hall": -11}, W("r:3 @.75 D5:1! | r:4")); return cut(b, .7)

def front_lost():
    """The same call upside down: it steps back, stumbles and slides off."""
    b = one("front_lost", 104, 6, 19, 2.0, 3.6, tempo=[(0, 112), (3, 98), (6, 76)])
    b("horns", horns, 1, .15, {"hall": -12}, W("@.8 D5:.5!. C5:.25 A4:.5^~ G4:.25 F4:1!~. r:1.5 | r:4"), late=-.012, loose=.01, fx=soft(-3))
    b("trombones", trombone, 1, -.35, {"hall": -12}, W("@.78 D3:.5!. r:1 G3:.5. F3:1!~. r:.5 A2:.5 | D3:2!~. r:2"), late=-.012, loose=.012, fx=soft(-2)); b("tuba", tuba, 1, 0, {"club": -14}, W("@.8 D2:.5!. r:1.5 F1:.5. r:1 E1:.5 | D2:1.5!~. r:2.5"), late=-.012, fx=deep(36))
    b("taiko", taiko, -2, 0, {"hall": -13}, W("@.95 x:1! r:1.5 x:.5 x:.4 x:.6! | @.7 x:1! r:3"), fx=deep(42)); b("kettledrums", timpani, -2, .25, {"hall": -13}, W("@.85 D2:2! @.7>.3 A2:1.5~ r:.5 | D2:1 r:3"), fx=deep(45))
    b("bell", bells, 3, .4, {"hall": -10}, W("r:4 | @.55 D4:4")); b("cans", spoon, -4, .5, {"club": -11}, W("r:2.6 @.6 E5:.4 C5:1! | r:4")); return cut(b, .8)

def milestone():
    b = one("milestone", 132, 4, 23, 2.0, 1.95)
    b("pots", pots, 4, -.3, {"club": -12, "hall": -16}, W("@.7 A5:.25! D6:.25 F6:.75! r:2.75"), loose=.006); b("glock", glock, 9, .3, {"hall": -13}, W("@.6 A6:.25 D6:.25 F6:.75! D6:.25 A6:1! r:1.5"), loose=.006)
    b("horns", horns, 0, .1, {"hall": -12}, W("@.8 D4+A4:.4!. r:.1 F4+C5:.75! D4+A4+D5:1.25! r:1.5"), late=-.012, loose=.007, fx=soft(-3)); b("drum", snare, -7, .1, {"club": -13}, W("@.7 x:.25! x:.25 x:.5! x:.25 x:.5! r:2.25")); b("kettledrum", timpani, -4, 0, {"hall": -14}, W("@.85 D2:1.25! D2:2.75!"), fx=deep(45))
    b("hands", claps, -5, -.1, {"club": -12}, W("r:1.25 @.8 x:.5! r:2.25")); return cut(b, .5)

def kill_streak():
    """Two notes, F and the C above, on kitchen brass. The game lifts it by 2, 4, 7, 9 and 12 semitones: from F and C every step stays in D minor."""
    b = one("kill_streak", 150, 2, 29, 1.0, .72)
    b("pots", pots, 2, 0, {"club": -12}, W("@.8 F5:.25! C6:1.75!", 0, 2), loose=.003); b("horns", horns, 0, 0, {"club": -13}, W("@.8 F4:.2! C5:.55! r:1.25", 0, 2), late=-.018, loose=.003, fx=soft(-3)); b("drum", snare, -6, 0, {"club": -14}, W("@.7 x:.25! x:.75. r:1", 0, 2), loose=.003); b("wood", woodblock, -6, 0, {}, W("@.7 C6:.25 F6:1.75", 0, 2), loose=.003)
    return cut(b, .25)

def dawn_horn():
    """A horn as long as a house, blown by the whole village from the bell tower: A, then D with its own overtones on top. The canyon throws it back three times, darker each time."""
    g = rng(31); d = 6.4; n = int(d * R); x = np.zeros(n)
    def giant(m, ln, v, seed):   # five pairs of lungs on one tube: the same pitch, never quite; a slow wave in the breath
        q = rng(seed); y = np.zeros(int((ln + .4) * R))
        for inst, o, a in ((tuba, 0, 1.1), (trombone, 0, .75), (trombone, 0, .6), (tuba, 0, .9), (tuba, -12, .9)): z = inst(m + o + q.normal(0, .035), ln, v, q, "!"); i = int(q.uniform(0, .018) * R); z = z[:len(y) - i]; y[i:i + len(z)] += z * a
        t = np.arange(len(y)) / R; b = svf(q.standard_normal(len(y)), hz(m) * 6, .8, "band"); return tube(y * (1 + .10 * np.sin(2 * np.pi * 2.6 * t + 1) * np.clip(t - .6, 0, 1)), 1.5, .15) + b * .012 * np.minimum(1, t / .1) * np.clip((ln - t) / .2, 0, 1)
    def put(y, at, a=1.0): i = int(at * R); y = y[:n - i]; x[i:i + len(y)] += y * a
    put(giant(45, .62, .85, 1), 0); put(giant(50, 3.7, .95, 2), .78); put(giant(57, 3.1, .8, 3), 1.35, .5)
    for m, at, a in ((62, 1.75, .34), (65, 2.15, .24), (69, 2.15, .24)): put(mono(horns(m, 4.45 - at, .85, g, "")), at, a)
    put(mono(choir(62, 2.2, .8, g, "~")), 2.2, .35); put(mono(bells(62, 4, .85, g)), .78, .7); put(mono(taiko(33, 1, .8, g)), 0, .35); put(mono(taiko(33, 1, .9, g)), .78, .4)
    dry = eq(x, "low", 230, 4.0); echo = np.zeros(n)
    for at, a, f in ((.46, .34, 1700), (.93, .22, 1100), (1.55, .15, 750)): i = int(at * R); echo[i:] += lp(dry, f, 2)[:n - i] * a
    y = stereo(dry + echo); y = y + pad(wet(y, "cave"), n) * .22 + pad(wet(y, "hall"), n) * .12; return fade(eq(y, "peak", 3200, -4, .8), .002, 1.1)

LONG = {"music_dawn": dawn, "music_hero": hero, "music_boss": boss}
SHORT = {f.__name__: f for f in (victory, defeat, act_rise, front_push, front_lost, milestone, kill_streak, dawn_horn)}
def make(want=""):
    for n, f in LONG.items():
        if want in n: t = time.time(); b = f(); desk.save_long(n, b.play(), lufs=desk.TARGETS[n]["lufs"]); print("%s  %.1f s of music in %.0f s" % (n, b.song.n / R, time.time() - t), flush=True)
    for n, f in SHORT.items():
        if want in n: x = desk.save(n, f()); print("%s  %.2f s" % (n, len(x) / R), flush=True)
if __name__ == "__main__": make(sys.argv[1] if len(sys.argv) > 1 else "")
