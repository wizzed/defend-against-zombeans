"""The battle: four loops of 48 bars that the game lays over each other, in step with the singing Siren. 90 bpm, Dm Dm Bb Bb Gm Gm A A.

One tune, one song sheet: whoever has the tune in a bar, in whatever stem, plays the same notes in his own octave, so every combination is one band.

 round  bars     the tune                          thin (act 1)            tense_2 (hot)             drive (act 3)
 1      1-8      the motif climbs, bars 2 and 4    clarinet, bass clarinet  baritone calls, answers   trumpet, tuba and trombone oom-pah, anvil
                 are left free for an answer       tiptoes the answer
 2      9-16     the same, talkative; 16 is a stop clarinet, whistled jokes banjo, brass on beat four  accordion, tuba, tin   
 3      17-24    second tune, repeated notes       whistled far away        baritone, tremolo picked  fiddle ostinato, anvil against tin
 4      25-32    the first tune in the cellar;     bass clarinet, giggles   baritone, toms, stabs     trombones, taiko, trumpet answers
                 31 stands alone, 32 grows
 5      33-40    the motif at half speed, quiet    music box, slow clock    half time, bows shiver    the tuba loses its mind
                 (cello, in tense_1)
 6      41-48    the first tune goes to the top;   clarinet and whistling   baritone and full kit     everybody, shouts
                 48 is two hits and air

tense_1, the bones: upright bass, frame drum, and only now and then short strings (round 4), a cello, a shaker.

python tools/sound/songs/battle.py            writes the four files (dry parts are kept in build/sound/tmp/battle, so only what changed is played again)
python tools/sound/songs/battle.py play 50    plays parts for at most 50 seconds and stops: call it until it says ready
python tools/sound/songs/battle.py check      who leads in which bar, in the mixes of every act"""
import hashlib, inspect, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, ".."))
from score import *
from desk import save_long, TARGETS
from instruments.strings import upright, ebass, baritone, banjo, fiddle, cello, section, trem, pizz, legato
from instruments.winds import accordion, clarinet, bassclarinet, whistling, trumpet, trombone, tuba, horns, hey, legato as slur
from instruments.struck import kick, snare, hat, ride, crash, tom, framedrum, shaker, woodblock, castanets, musicbox, anvil, tin, taiko

BARS = 48
TMP = os.path.join(ROOT, "build", "sound", "tmp", "battle")
HARMONY = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"] * 6
def on(bar): return HARMONY[(int(bar) - 1) % BARS]

# ---- writing
def W(bar, text, vel=.6):
    """Bars of notes, | between bars, every bar must add up to four beats. @.5 sets how loud from here on, @.4>.8 grows until the next @."""
    toks = []; marks = []; t = (bar - 1) * 4.0
    for i, b in enumerate(text.split("|")):
        n = 0.0
        for w in b.split():
            if w[0] == "@": q = [float(z) for z in w[1:].split(">")]; marks.append((t + n, q[0], q[-1])); continue
            toks.append((t + n, w)); n += eval(re.match(r"[^:]+:([\d./]*\d)", w)[1])
        assert abs(n - 4) < 1e-6, "bar %d has %g beats: %s" % (bar + i, n, b); t += 4
    marks = marks or [((bar - 1) * 4.0, vel, vel)]; out = []
    for b, w in toks:
        i = max([j for j, m in enumerate(marks) if m[0] <= b + 1e-9], default=0); a, v0, v1 = marks[i]; z = marks[i + 1][0] if i + 1 < len(marks) else t; out += line(w, b, v0 + (v1 - v0) * (b - a) / max(z - a, 1e-6))
    return out
HIT = {"X": (.9, "!"), "x": (.72, ""), "o": (.54, ""), "g": (.32, "?"), "s": (.6, "."), "q": (.38, "."), "t": (.55, "~"), "T": (.8, "~")}
def S(bar, text, m=60, a=0.0, b=None):
    """Steps, sixteen to the bar. X accent, x plain, o soft, g ghost, s short, q short and soft, t--- roll. a, b: louder or softer from start to end. m: one note, or notes by chord."""
    q = [c.replace(" ", "") for c in text.split("|")]; out = []
    for i, c in enumerate(q): assert len(c) == 16, "bar %d: %d steps in %s" % (bar + i, len(c), c)
    s = "".join(q); n = len(s)
    for i, c in enumerate(s):
        if c in ".-": continue
        v, k = HIT[c]; L = 1
        while i + L < n and s[i + L] == "-": L += 1
        ms = m[on(bar + i // 16)] if isinstance(m, dict) else [m]
        out.append(((bar - 1) * 4 + i / 4, ms, L / 4 if L > 1 else .3, min(1, max(.05, v + a + ((a if b is None else b) - a) * i / n)), k))
    return out
ROOTS = {"Dm": 38, "Bb": 34, "Gm": 31, "A": 33}; THIRD = {"Dm": 3, "Bb": 4, "Gm": 3, "A": 4}; SEVEN = {"Dm": 10, "Bb": 9, "Gm": 10, "A": 10}
def D(bar, text, up=0, v=.62):
    """A bass in steps by degrees: r root, 3, 5, 7, o octave, capital R is dug in, - holds on. Beats lean, afterbeats give way."""
    q = [c.replace(" ", "") for c in text.split("|")]; s = "".join(q); out = []
    assert all(len(c) == 16 for c in q), "bass bar %d" % bar
    for i, c in enumerate(s):
        if c in ".-": continue
        h = on(bar + i // 16); L = 1
        while i + L < len(s) and s[i + L] == "-": L += 1
        gap = next((j for j in range(1, 5) if i + j >= len(s) or s[i + j] not in ".-"), 4); d = L / 4 if L > 1 else min(gap, 2) * .25 * .86
        out.append(((bar - 1) * 4 + i / 4, [ROOTS[h] + up + {"r": 0, "R": 0, "3": THIRD[h], "5": 7, "7": SEVEN[h], "o": 12}[c]], d, v + (.12 if c == "R" else 0) + (.06 if i % 4 == 0 else -.05 if i % 2 == 0 else -.14), "!" if c == "R" else ""))
    return out
def loudly(notes, a, b=None):
    """The same notes, all shifted in loudness, growing from a to b."""
    z = [n[0] for n in notes]; lo, hi = min(z), max(z) + 1e-6; return [(t, ms, d, min(1, max(.05, v + a + ((a if b is None else b) - a) * (t - lo) / (hi - lo))), k) for t, ms, d, v, k in notes]
def crisp(notes, upto=.5): """Short notes get short, long ones stay tied."""; return [(t, ms, d * .6 if d <= upto else d, v, k.replace("~", "") + "." if d <= upto and "~" not in k and "." not in k else k) for t, ms, d, v, k in notes]
def picked(notes, g=rng(5)):
    """Surf: every note of a beat or more is picked in sixteenths, with a swell, never two strokes alike."""
    out = []
    for t, ms, d, v, k in notes:
        n = int(round(d * 4))
        if n < 4: out.append((t, ms, d * .95, v, k.replace("~", ""))); continue
        out += [(t + i / 4, ms, .27, float(np.clip(v + (.08 if i == 0 else -.09 + .09 * np.sin(np.pi * i / n)) + g.normal(0, .025) - .05 * (i % 2), .05, 1)), "") for i in range(n)]
    return out
def hush(notes, *spans):
    """(bar, beat, beats): nothing starts in there, and what rings into it is stopped."""
    out = []
    for t, ms, d, v, k in notes:
        for bar, beat, n in spans:
            a = (bar - 1) * 4 + beat
            if a - .01 <= t < a + n - .01: d = 0
            elif t < a < t + d: d = a - t
        if d > .04: out.append((t, ms, d, v, k))
    return out

# ---- the song sheet
TUNE_1 = ("@.6 A4:.5 D5:.5 F5:1.5~ E5:.5~ D5:1 | r:4 | @.64 D5:.5 F5:.5 Bb5:1.5~ A5:.5~ F5:1 | r:4 "
          "| @.66 G5:.75~ A5:.25~ Bb5:.5~ A5:.5~ G5:1 D5:1 | @.6 r:.5 D5:.5 G5:1~ F5:.5~ E5:.5~ D5:1 | @.68 C#5:.5 E5:.5 A5:1.5~ G5:.5~ E5:1 | @.58>.45 E5:.5~ C#5:.5~ A4:1 r:2")
TUNE_2 = ("@.62 A4:.5 D5:.5 F5:1~ G5:.5~ F5:.5~ E5:.5~ D5:.5 | A5:1.5~ F5:.5~ D5:1 r:1 | @.66 D5:.5 F5:.5 Bb5:1~ C6:.5~ Bb5:.5~ A5:.5~ F5:.5 | @.55 F5:1.5~ D5:.5~ Bb4:1 r:1 "
          "| @.7 G5:.5 A5:.5 Bb5:1~ A5:.5~ G5:.5~ F5:.5~ E5:.5 | D5:1 G5:.5~ A5:.5~ Bb5:1 r:1 | @.72>.8 A5:1~ G5:.5~ E5:.5~ C#5:.5 E5:.5 A4:1 | @.85 A5:.5!. r:3.5")
TUNE_3 = ("@.55 r:.5 D5:.5 D5:.5 E5:.5 F5:1.5~ E5:.5~ | D5:1~ A4:2 r:1 | @.6 r:.5 D5:.5 D5:.5 E5:.5 F5:1.5~ G5:.5~ | F5:1~ D5:2 r:1 "
          "| @.68 r:.5 G5:.5 G5:.5 A5:.5 Bb5:1.5~ A5:.5~ | G5:1~ D5:1.5 r:.5 Bb4:.5 D5:.5 | @.66>.75 C#5:1~ E5:1~ G5:1~ F5:.5~ E5:.5 | @.7>.5 A5:1.5~ E5:.5~ C#5:1 r:1")
TUNE_5 = "@.5 A2:1 D3:1~ F3:2~ | E3:1~ D3:2.5 r:.5 | @.56 D3:1 F3:1~ Bb3:2~ | A3:1~ F3:2.5 r:.5 | @.44 Bb3:2~ A3:1~ G3:1 | @.52 D3:3 r:1 | @.55>.68 E3:1 G3:1~ A3:2~ | G3:1~ E3:2.5 r:.5"
TUNE_6 = ("@.7 A4:.5 D5:.5 F5:1.5~ E5:.5~ D5:1 | r:.5 D5:.5 E5:.5 F5:.5 G5:1~ A5:1 | @.74 D5:.5 F5:.5 Bb5:1.5~ A5:.5~ F5:1 | @.74>.88 r:.5 F5:.5 G5:.5 A5:.5 Bb5:1~ C6:1~ "
          "| @.9 D6:1.5~ C6:.5~ Bb5:1~ G5:1 | @.78 A5:.5~ Bb5:.5~ A5:.5~ G5:.5~ D5:1 r:1 | @.82 C#5:.5 E5:.5 A5:1.5~ G5:.5~ E5:1 | A4:.5!. r:1 A4:.5!. r:2")
def tune(bar, text, octaves=0, v=0.0): return shift(W(bar, text), 0, 12 * octaves, v)

# ---- playing
def plain(p, notes): p.play(notes)
def tied(p, notes):
    """Strings and plucked things with ~ tied, and each phrase on one breath."""
    legato(p, [(t, ms, d, min(1, max(.05, v + .028 * db)), k) for (t, ms, d, v, k), db in zip(notes, p.arcs(notes))] if p.breath else notes)
def shoulders(x):
    """The tips of the hardest strokes are rounded by tape, as they would be: bent from where only one sample in a thousand gets to."""
    q = 1.25 * float(np.percentile(np.abs(x[np.abs(x) > 1e-6]), 99.7)) + 1e-9; return over(lambda v: q * np.tanh(v / q), x)
def body(x): """Upright bass for small speakers too: a bit less cellar, a bit more wood."""; return eq(eq(eq(x, "low", 85, -4.5), "peak", 200, 3.0, .7), "peak", 850, 4.0, .6)
def upstairs(x): """The electric bass leaves the cellar to the upright."""; return eq(hp(x, 75), "peak", 700, 2.0, .7)
def lighter(x): """Tuba: the buzz of the bell says which note it is."""; return eq(eq(hp(x, 48), "peak", 230, 1.5, .8), "peak", 650, 5.0, .6)
def dull(x): """Hammer and tin stand behind the band, not in front of the guns."""; return eq(eq(x, "peak", 3300, -7.0, .55), "high", 7000, -3.0)
PARTS = []
TOGETHER = [30 * 4.0]   # bar 31 stands naked: whoever has a note on this beat watches the leader and lands with him
class Mate(Player):
    """A player who watches the leader on the beats of TOGETHER, and who sits out the bars in out: [(first, last)]. He counts through them, so his timing elsewhere stays what it was."""
    def __init__(s, *a, out=(), **k): super().__init__(*a, **k); s.out = out
    def put(s, x, t):
        for a, z in s.out:
            if s.song.at((a - 1) * 4) - .07 <= t < s.song.at((a - 1) * 4) + (z - a + 1) * 8 / 3 - .07: return
        for b in TOGETHER:
            c = s.song.at(b)
            if abs(t - c) < .08: t = c + .5 * s.late + .1 * (t - c - s.late)
        super().put(x, t)
def part(stem, name, inst, notes, level, pan=0.0, send=None, how=plain, fx=None, **k):
    """level: how loud the part is inside its stem while it plays, in LUFS."""
    notes = sorted(notes, key=lambda n: n[0]); assert all(0 <= n[0] < BARS * 4 for n in notes), name; PARTS.append(dict(stem=stem, name=name, inst=inst, notes=notes, level=level, pan=pan, send=send or {}, how=how, fx=fx, k=k))

# ==================================================================== TENSE 1: the bones
RIFF = ("D2:.5 r:.25 D2:.25 r:.5 F2:.5. A2:.5 D2:.5. r:1 | r:.5 A1:.5 D2:1 r:1 C2:.5. A1:.5. | Bb1:.5 r:.25 Bb1:.25 r:.5 D2:.5. C2:.5 Bb1:.5. r:1 | r:.5 F1:.5 Bb1:1 r:1 A1:.5. F1:.5. "
        "| G1:.5 r:.25 G1:.25 r:.5 Bb1:.5. A1:.5 G1:.5. r:1 | r:.5 D2:.5 G2:1 r:1 F2:.5. D2:.5. | A1:.5 r:.25 A1:.25 r:.5 C#2:.5. B1:.5 A1:.5. r:1 | ")
bass = (W(1, "@.62 " + RIFF + "r:.5 E2:.5 A2:1 r:.5 G2:.5. E2:.5. C#2:.5.")
    + W(9, "@.66 D2:.5 r:.25 D2:.25 r:.5 F2:.5. E2:.5 D2:.5. A2:.5. r:.5 | D2:.5 r:.5 D2:1 r:1 F2:.25. E2:.25. C2:.5. | Bb1:.5 r:.25 Bb1:.25 r:.5 D2:.5. C2:.5 Bb1:.5. F2:.5. r:.5 | Bb1:.5 r:.5 Bb1:1 r:1 D2:.25. C2:.25. A1:.5. "
              "| G1:.5 r:.25 G1:.25 r:.5 Bb1:.5. A1:.5 G1:.5. D2:.5. r:.5 | G2:.5 r:.5 G2:1 r:1 F2:.5. D2:.5. | @.66>.8 A1:.5 A1:.5. C#2:.5 C#2:.5. E2:.5 E2:.5. G2:.5 G2:.5. | @.85 A1:.5! r:3 @.6 A1:.25. C2:.25.")
    # third round: two long steps in a bar, somebody walks beside you
    + W(17, "@.62 D2:1.5~ r:.5 A2:1 r:1 | D2:1.5~ r:.5 F2:1 E2:.5. C2:.5. | Bb1:1.5~ r:.5 F2:1 r:1 | Bb1:1.5~ r:.5 D2:1 C2:.5. A1:.5. | G1:1.5~ r:.5 D2:1 r:1 | G1:1.5~ r:.5 Bb1:1 G1:1 | @.62>.75 A1:1 r:.5 A1:.5 C#2:1 r:.5 C#2:.5 | E2:1 r:.5 E2:.5 G2:.5 E2:.5 C#2:.5 A1:.5")
    # fourth: on tiptoe down the stairs
    + W(25, "@.6 D2:1. F2:1. A2:1. C3:1. | D3:1. C3:1. A2:1. F2:.5. E2:.5. | Bb1:1. C2:1. D2:1. F2:1. | Bb2:1. A2:1. F2:1. D2:.5. A1:.5. | G1:1. Bb1:1. D2:1. F2:1. | G2:1. F2:1. D2:1. Bb1:.5. G1:.5. | @.75 A1:.5! r:3.5 | @.5>.82 A1:1. A1:1. C#2:.5. C#2:.5. E2:.5. G2:.5.")
    # fifth: only the heartbeat and one string
    + W(33, "@.56 D2:3~ r:1 | r:2.5 A1:.5. D2:1 | Bb1:3~ r:1 | r:2.5 F1:.5. Bb1:1 | G1:3~ r:1 | r:2 G1:1 Bb1:1 | @.56>.75 A1:2~ r:1 A1:1 | A1:1 A1:1 A1:.5 C#2:.5 E2:.5 C#2:.5")
    + W(41, "@.7 D2:.5 r:.25 D2:.25 D3:.5. F2:.5. A2:.5 D2:.5. A1:.5. r:.5 | D2:.5 r:.25 D2:.25 r:.5 E2:.5. F2:.5. r:.5 A2:.5 A1:.5. | Bb1:.5 r:.25 Bb1:.25 Bb2:.5. D2:.5. C2:.5 Bb1:.5. F2:.5. r:.5 | Bb1:.5 r:.25 Bb1:.25 r:.5 D2:.5. F2:.5. r:.5 Bb2:.5 A2:.5. "
               "| @.76 G1:.5 r:.25 G1:.25 G2:.5. Bb1:.5. D2:.5 G1:.5. D2:.5. r:.5 | G2:.5 r:.25 G2:.25 r:.5 F2:.5. D2:.5. r:.5 Bb1:.5 G1:.5. | A1:.5 A1:.5. C#2:.5 C#2:.5. E2:.5 E2:.5. A2:.5 G2:.5. | @.85 A1:.5! r:1 A1:.5! r:1.5 @.5 A1:.25. C2:.25."))
part("tense_1", "upright", upright, bass, -21, 0, {"porch": -15}, fx=body, loose=.010, late=.006, touch=.06)
part("tense_1", "framedrum", framedrum,
    S(1, "x..o....x..g..q. | ...o..q.x.....qq | x..o....x..g..q. | ...o..q.x...g.s. | x..o....x..g..q. | ...o..q.x.....qq | x..o..q.x..g..q. | ...o..q.X...s.sq")
    + S(9, "x..o..q.x..g.oq. | ...o.gq.x..g..qq | x..o..q.x..g.oq. | ...o.gq.X....gqq | x..o..q.x..g.oq. | ...o.gq.x..g..qq | x..o..o.x..o..oo | X.......q...q.qs", a=.03)
    + S(17, "x.....g.o.....g. | x.....g.o...q.q. | x.....g.o.....g. | x.....g.X....... | x..g..g.o..g..g. | x..g..g.o...q.q. | x..g..o.x..g..o. | x...x...x.q.sqss", a=-.03, b=.05)
    + S(25, "x.....s.......s. | x.....s...q.q.s. | x.....s.......s. | x.....s.....X... | x..o..s.......s. | x..o..s...q.q.s. | X...............")
    + S(32, "o...o...o.o.oooo", a=-.15, b=.25)
    + S(33, "x..o............ | x..o..........q. | x..o............ | x..o......q.q... | x..o............ | x..o..........q. | x..o....x..o.... | x..o..o.t-------", a=-.1, b=.05)
    + S(41, "x..o..q.x..g.oqq | x..o.gq.x.og..qq | x..o..q.x..g.oqq | x..o.gq.X..g.sqs | x..o..q.x..g.oqq | x..o.gq.x.og..qq | x..o..o.x.o.o.oo | X.....X.......qs", a=.06), -20, -.2, {"porch": -12, "hall": -20}, fx=shoulders, loose=.010, touch=.08)
part("tense_1", "low strings", section, W(13, "@.3>.45 D3+G3:4 | D3+Bb3:4 | @.45>.65 E3+A3:4 | r:4") + W(23, "@.3>.55 E3+A3:4 | E3+C#3:3 r:1"), -30, 0, {"hall": -7}, late=-.05, loose=.014, touch=.03)
part("tense_1", "cello", cello, tune(33, TUNE_5), -21.5, .18, {"hall": -10}, tied, loose=.015, late=-.02, touch=.03, breath=.9)
CHOP = {"Dm": [57, 62, 65], "Bb": [58, 62, 65], "Gm": [58, 62, 67], "A": [57, 61, 64]}
part("tense_1", "chops", section, S(9, "......s......... | ..........q.s... | ......s......... | ..........q.s... | ......s......... | ..........q.s... ", CHOP, -.05) + S(25, "................ | ......s...q.s... | ................ | ......s...q.s... | ................ | ..........q.q...", CHOP, -.08)
    + S(41, "......s.......s. | ..........q.s... | ......s.......s. | ..........q.s... | ......s.......s. | ..........q.s... | ......s...s...s. | s.....s.........", CHOP), -27, 0, {"club": -12, "hall": -15}, late=-.012, loose=.012, out=((9, 14), (41, 46)))
part("tense_1", "shaker", shaker, S(25, "o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g. | o.g.o.g.o.g.o.gg | o.g.o.g.o....... | o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g.") + S(43, "o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g. | o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g."), -34, .4, {"porch": -14}, late=-.02, fx=shoulders, loose=.012, touch=.09, out=((43, 46),))

# ==================================================================== TENSE 2: it gets hot
part("tense_2", "kick", kick,
    S(1, "x..o......x..... | x.....o...x..o.. | x..o......x..... | x.....o...x....o | x..o......x..... | x.....o...x..o.. | x..o......x..... | x..o......x.x...")
    + S(9, "x..o..o...x..... | x..o......x..o.. | x..o..o...x..... | x..o......x..... | x..o..o...x..... | x..o......x..o.. | x...x...x...x... | X...............", a=.03)
    + S(17, "x.......x.o..... | x.......x....... | x.......x.o..... | x.......x..o.... | x..o....x.o..... | x..o....x....... | x..o....x.o..... | x...x...x.......")
    + S(25, "x.....o......... | x.....o...o..... | x.....o......... | x.....o......... | x.....o......... | x.....o...o..... | X............... | ................")
    + S(33, "x............... | x.........o..... | x............... | x.........o..... | x............... | x.........o..... | x.......x....... | x...x...x...x...", a=-.05)
    + S(41, "x..x..o...x..... | x..o......x..o.. | x..x..o...x..... | x..o......x..... | x..x..o...x..... | x..o......x..o.. | x...x...x...x... | X.....X.........", a=.06), -19.5, 0, {"booth": -14}, fx=shoulders, loose=.007)
part("tense_2", "snare", snare,
    S(1, "....x..g.g..x..g | ....x..g.g..x.g. | ....x..g.g..x..g | ....x..g....x.gg | ....x..g.g..x..g | ....x..g.g..x.g. | ....x..g.g..x..g | ....x..g....xgox")
    + S(9, "....x..g.g..x..g | ....x..g.g..x.o. | ....x..g.g..x..g | ....x..g.g..x.oo | ....x..g.g..x..g | ....x..g.g..x.o. | o.g.o.g.oggooooo | X...........goxX", a=.03)
    + S(17, "....x.x.....x..g | ....x.x...g.x... | ....x.x.....x..g | ....x.x...g.x.gg | ....x.x..g..x..g | ....x.x...g.x... | ....x.x..g..x.gg | ....x.x.x.goxxxX")
    + S(25, "............s... | ....g.......s.g. | ............s... | ............X... | ............s... | ....g.......s.g.") + S(32, "g.g.g.g.gggggggg", a=-.05, b=.45)
    + S(33, "........x....... | ........x.....g. | ........x....... | ........x...g..g | ........x....... | ........x.....g. | ........x....... | t---------------", a=-.03)
    + S(41, "....X..g.g..X..g | ....x..g.g..X.gg | ....X..g.g..X..g | ....x..g.gx.xxox | ....X..g.g..X..g | ....x..g.g..X.oo | o.o.x.o.o.x.xxxX | X.....X.........", a=.03), -20, .06, {"club": -13}, fx=shoulders, loose=.009, late=.006)
part("tense_2", "hat", hat,
    S(1, "o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g. | o.g.o.g.o.g.o.gg | o.g.o.g.o.g.t-s. | o.g.o.g.o.g.o.gg | o.g.o.g.o.g.o.g. | o.g.o.g.o.g.o.gg | o.g.o.g.o.g.t-s.")
    + S(9, "x.ggo.g.x.g.o.gg | x.g.o.ggx.g.t-s. | x.ggo.g.x.g.o.gg | x.g.o.ggx.g.t-s. | x.ggo.g.x.g.o.gg | x.g.o.ggx.g.t-s. | o...o...o...o... | ................")
    + S(25, "....q.......q... | ....q.......q... | ....q.......q... | ....q........... | ....q.......q... | ....q.......q...")
    + S(41, "x.g.o.ggx.g.o.gg | x.ggo.g.x.g.t-s. | x.g.o.ggx.g.o.gg | x.ggo.g.x....... | x.g.o.ggx.g.o.gg | x.ggo.g.x.g.t-s. | x...x...x...x...", a=.03), -31.5, .28, {"booth": -16}, fx=shoulders, loose=.009, touch=.09)
part("tense_2", "ride", ride, S(17, "x.o.x.o.x.o.x.o. | x.o.x.o.x.o.x.oo | x.o.x.o.x.o.x.o. | x.o.x.o.x.o.x... | x.o.x.o.x.o.x.o. | x.o.x.o.x.o.x.oo | x.o.x.o.x.o.x.o. | x.o.x.o.x.......", a=-.12) + S(33, "o.......o....... | o...g...o....... | o.......o....... | o...g...o....... | o.......o...g... | o...g...o...g... | o...o...o...o...", a=-.12), -33, .35, {"club": -14}, fx=dull, loose=.010, touch=.08)
part("tense_2", "crash", crash, [((b - 1) * 4 + o, [60], d, v, k) for b, o, d, v, k in ((9, 0, 3, .45, ""), (16, 0, .5, .55, "."), (17, 0, 3, .5, ""), (31, 0, .5, .5, "."), (39, 0, 8, .5, "~"), (41, 0, 4, .62, ""), (45, 0, 3, .55, ""), (48, 0, .5, .6, "."), (48, 1.5, .5, .6, "."))], -31, -.3, {"hall": -14}, fx=dull)
part("tense_2", "toms", tom,
    S(25, "x..x..o...x..o.. | x..x..o...o.o... | x..x..o...x..o.. | x..x..o......... | x..x..o...x..o.. | x..x..o...o.o...", 43) + S(25, "........o......o | ........o.....oo | ........o......o | ........o....... | ........o......o | ........o.....oo", 48)
    + S(24, "............o... ", 53) + S(24, ".............ox.", 48) + S(8, ".............o.. ", 48) + S(44, "..............o. ", 48) + S(40, "........o.o.....", 48, .05) + S(40, "............x.xx", 43, .05) + S(48, "............q...", 53) + S(48, ".............oo.", 48) + S(48, "...............x", 43),
    -24, -.22, {"club": -12}, fx=shoulders, loose=.009)
part("tense_2", "ebass", ebass,
    D(1, "R..r..r.r...5.7. | r..r..r.r.r...5. | R..r..r.r...5.7. | r..r..r.r.r...5. | R..r..r.r...5.7. | r..r..r.r.r...5. | R..r..r.r...5.7. | r..r..r.r.3.5.7.", 12)
    + D(9, "R.r.r.r.r.r.5.o. | r.r.r.r.r...r.5. | R.r.r.r.r.r.5.o. | r.r.r.r.r...r.5. | R.r.r.r.r.r.5.o. | r.r.r.r.r...r.5. | r.r.3.3.5.5.7.7. | R...............", 12)
    + D(17, "R.rrr.rrr.rr5.rr | r.rrr.rrr.r.5.7. | R.rrr.rrr.rr5.rr | r.rrr.rrr.r.5... | R.rrr.rrr.rr5.rr | r.rrr.rrr.r.5.7. | R.rrr.rr3.rr5.rr | r.r.r.r.7.5.3.r.", 12)
    + D(25, "r..r..r...r..r.. | r..r..r......... | r..r..r...r..r.. | r..r..r......... | r..r..r...r..r.. | r..r..r...5.3... | R............... | r...r...r.r.rrrr", 12)
    + D(33, "r-----------.... | r-------....5-.. | r-----------.... | r-------....5-.. | r-----------.... | r-------....5-.. | r-------r------- | r.r.r.r.r.r.r.r.", 12, .55)
    + D(41, "R.r.o.r.r.r.o.7. | r.r.r.r.r.5.7.5. | R.r.o.r.r.r.o.7. | r.r.r.r.r.5.7.5. | R.r.o.r.r.r.o.7. | r.r.r.r.r...r.5. | R.r.3.3.5.5.7.7. | R.....R.........", 12, .68), -24, .04, {"booth": -15}, fx=upstairs, loose=.008, touch=.05)
twang = (W(1, "@.74 D3:3~! r:1 | r:1.5 A3:.25 D4:.25 F4:.75! E4:.25 D4:1~ | Bb2:3~! r:1 | r:1.5 F3:.25 Bb3:.25 D4:.75! C4:.25 Bb3:1~ | G2:3~! r:1 | r:4 | A2:3~! r:1 | r:2 E3:.25 A3:.25 C#4:.5! E4:.5 G4:.5!")
    + picked(tune(17, TUNE_3, -1, .08))
    + [(t, ms, d * .8, v, k.replace("~", "") + "!" * (d >= 1.5)) for t, ms, d, v, k in hush(tune(25, TUNE_1, -2, .14), (32, 0, 4))] + W(26, "@.66 r:3 D3:.25. E3:.25. F3:.5!") + W(28, "@.66 r:3 F2:.25. G2:.25. A2:.5!")
    + picked(hush(tune(41, TUNE_6, -1, .02), (48, 0, 4))) + W(48, "@.9 A2:.5! r:1 A2:.5! r:2"))
part("tense_2", "baritone", baritone, twang, -18, -.28, {"hall": -19}, tied, loose=.012, touch=.05, breath=.6)
part("tense_2", "banjo", banjo, hush(tune(9, TUNE_2, -1, .06), (16, 1, 3)) + W(10, "@.55 r:3 A4:.25 F4:.25 D4:.25 E4:.25") + W(12, "@.55 r:3 F4:.25 D4:.25 Bb3:.25 A3:.25") + W(14, "@.6 r:3 D5:.25 Bb4:.25 G4:.25 F4:.25")
    + W(9, "@.36 r:1.25 D4:.25 A3:.25 D4:.25 r:2") + W(11, "@.36 r:1.25 F4:.25 D4:.25 F4:.25 r:2") + W(13, "@.36 r:1.25 D4:.25 G4:.25 D4:.25 r:2"), -19, .35, {"porch": -13}, tied, fx=shoulders, loose=.011, touch=.06, breath=.5)
part("tense_2", "stabs", horns, W(10, "@.68 r:3 D4+A4:.25. r:.25 F4+A4:.5!.") + W(12, "@.68 r:3 D4+F4:.25. r:.25 F4+Bb4:.5!.") + W(14, "@.7 r:3 D4+G4:.25. r:.25 G4+Bb4:.5!.") + W(16, "@.8 E4+A4+C#5:.5!. r:3.5")
    + W(26, "@.7 r:1.5 F4+A4:.5!. r:.5 F4+A4:.25. F4+A4:.25. D4+F4:1!~.") + W(28, "@.7 r:1.5 F4+Bb4:.5!. r:.5 F4+Bb4:.25. F4+Bb4:.25. D4+F4:1!~.") + W(47, "@.7>.85 r:3 E4+A4:.5!. G4+C#5:.5!. | E4+A4+C#5:.5!. r:1 E4+A4+C#5:.5!. r:2"), -20.5, .2, {"hall": -11}, late=-.015, loose=.009)
part("tense_2", "shiver", trem, W(37, "@.3>.7 G4+D5:4 | Bb4+D5:4 | A4+C#5:4 | A4+E5:3.5 r:.5"), -26, 0, {"hall": -8}, late=-.05, touch=.03)

# ==================================================================== THIN: a nervous small village
def nervous(notes): return crisp(notes, .5)
part("thin", "clarinet", slur(clarinet), nervous(tune(1, TUNE_1, 0, -.04)) + nervous(tune(9, TUNE_2, 0, -.03))
    + W(24, "@.4 r:3 A4:.25. C#5:.25. E5:.5.") + W(26, "@.72 r:2 A5:.25. D6:.25. F6:.25. D6:.25. A5:.5. r:.5") + W(28, "@.72 r:2 Bb5:.25. D6:.25. F6:.25. D6:.25. Bb5:.5. r:.5")
    + W(39, "@.3>.42 r:2 E4:2~ | A4:2.5~! r:1.5") + nervous(tune(41, TUNE_6, 0, -.12)), -21, -.12, {"porch": -11, "hall": -17}, late=-.015, loose=.014, breath=.9)
part("thin", "bass clarinet", slur(bassclarinet), W(2, "@.55 r:1.5 A2:.25. D3:.25. F3:.75~ E3:.25~ D3:1.") + W(4, "@.55 r:1.5 F2:.25. Bb2:.25. D3:.75~ C3:.25~ Bb2:1.") + W(8, "@.5 r:2 E3:.5. C#3:.5. A2:.5. r:.5")
    + hush(crisp(tune(25, TUNE_1, -2, .02), .5), (32, 2, 2)) + W(42, "@.5 D3:.5. r:.5 A2:.5. r:.5 D3:.5. r:.5 A2:.5. r:.5") + W(44, "@.5 Bb2:.5. r:.5 F2:.5. r:.5 Bb2:.5. r:.5 F2:.5. r:.5"), -19, -.35, {"porch": -11, "hall": -18}, late=-.015, loose=.013, breath=.7)
part("thin", "whistling", slur(whistling), W(10, "@.5 r:3 D6:.25. F6:.25. A6:.5.") + W(12, "@.5 r:3 Bb5:.25. D6:.25. F6:.5.") + W(14, "@.5 r:3 D6:.25. G6:.25. Bb6:.5.") + tune(17, TUNE_3, 1, -.05) + W(45, "@.55 D6:1.5~ C6:.5~ Bb5:1~ G5:1 | A5:.5~ Bb5:.5~ A5:.5~ G5:.5~ D5:1 r:1"), -21.5, .25, {"hall": -8, "cave": -14}, late=-.012, loose=.015, breath=.9)
UPPER = {"Dm": [62, 65], "Bb": [62, 65], "Gm": [58, 62], "A": [57, 61]}; LOW = {"Dm": [50], "Bb": [46], "Gm": [43], "A": [45]}; FIFTH = {"Dm": [45], "Bb": [53], "Gm": [50], "A": [52]}
part("thin", "pizzicato", pizz,
    S(1, "o............... | o............... | o............... | o............... | o............... | o............... | o............... | o...............", LOW) + S(1, "......q......... | ................ | ......q......... | ................ | ......q.....q... | ............q... | ......q......... | ................", UPPER)
    + S(9, "o............... | o............... | o............... | o............... | o............... | o............... | o............... | x...............", LOW) + S(9, "........o....... | ........o....... | ........o....... | ........o....... | ........o....... | ........o....... | ........o.......", FIFTH) + S(9, "....q.......q... | ....q........... | ....q.......q... | ....q........... | ....q.......q... | ....q........... | ....q.......q...", UPPER)
    + W(17, "@.45 D3:1 r:3 | r:3 A3:.5 F3:.5 | Bb2:1 r:3 | r:3 F3:.5 D3:.5 | G2:1 r:3 | r:2.5 D3:.5 r:1 | A2:1 r:3 | A2:1 r:3")
    + S(25, "......q.......q. | ......q......... | ......q.......q. | ......q......... | ......q.......q. | ......q.......q.", UPPER)
    + W(33, "@.4 D3:1 r:3 | r:4 | Bb2:1 r:3 | r:4 | G2:1 r:3 | r:4 | A2:1 r:3 | @.35>.6 r:2 A3:.5 C#4:.5 E4:.5 G4:.5")
    + S(41, "o............... | ................ | o............... | ................ | o............... | o............... | o............... | x.....x.........", LOW) + S(41, "........o....... | ................ | ........o....... | ................ | ........o....... | ........o....... | ........o.......", FIFTH) + S(41, "....q..q....q... | ....q.......q... | ....q..q....q... | ....q.......q... | ....o..q....o... | ....o........... | ....o.......o...", UPPER),
    -25, 0, {"porch": -11}, loose=.013, touch=.07)
part("thin", "clock", woodblock,
    S(1, "q...............|................|q...............|................|q.......q.......|................|q.......q.......|................", 81) + S(1, "........q.......|........q.......|........q.......|........q.......|....q.......q...|........q.......|....q.......q...|........q...q...", 76)
    + S(9, "q...q...q...q...|q...q...q.......|q...q...q...q...|q...q...q.......|q...q...q...q...|q...q...q.......|q...q...q...q...|x...............", 81) + S(9, "..q...q...q...q.|..q...q.........|..q...q...q...q.|..q...q.........|..q...q...q...q.|..q...q.........|..q...q...q...q.|........o.......", 76) + S(16, "............o...", 81)
    + S(25, "q.......q.......|q.......q.......|q.......q.......|q...............|q.......q.......|q.......q.......", 72) + S(25, "...q.......q....|...q............|...q.......q....|...q............|...q.......q....|...q.......q....", 79)
    + S(32, "q...q...q.q.qqqq", 76, 0, .25)
    + S(33, "q...............|q...............|q...............|q...............|q...............|q...............|q...............|q.......q.......", 81) + S(33, "........q.......|........q.......|........q.......|................|........q.......|........q.......|........q.......|....q.......q...", 76)
    + S(41, "q...q...q...q...|q.......q.......|q...q...q...q...|q.......q.......|o...q...o...q...|o...q...o.......|o...o...o...o...|x.....x.........", 81) + S(41, "..q...q...q...q.|....q.......q...|..q...q...q...q.|....q.......q...|..q...q...q...qq|..q...q.........|..q...q...q...q.", 76), -30, .42, {"porch": -9, "cave": -22}, fx=shoulders, loose=.009, touch=.07)
part("thin", "teeth", castanets, W(6, "@.4 r:4") + W(8, "@.4 r:3 F5:.75~ r:.25") + W(16, "@.42 r:1 F5:.75~ r:2.25") + W(18, "@.42 r:3 F5:.75~ r:.25") + W(20, "@.42 r:3 F5:.5~ F5:.5") + W(22, "@.4 r:2.5 F5:.5~ r:1") + W(24, "@.5 r:3 F5:1~") + W(36, "@.35 r:2 F5:1~ r:1") + W(48, "@.45 r:2.5 F5:.75~ r:.75"), -31, -.5, {"porch": -8}, fx=dull)
part("thin", "music box", musicbox, tune(33, TUNE_5, 3, -.02), -22.5, .1, {"hall": -9}, loose=.016, touch=.05, breath=.8)

# ==================================================================== DRIVE: the village is a war machine
part("drive", "trumpet", slur(trumpet), crisp(tune(1, TUNE_1, 0, .1), .5) + W(10, "@.66 r:3 D5:.25. r:.25 F5:.5!.") + W(12, "@.66 r:3 Bb4:.25. r:.25 D5:.5!.") + W(14, "@.68 r:3 D5:.25. r:.25 G5:.5!.") + crisp(W(15, "@.68>.8 A5:1~ G5:.5~ E5:.5~ C#5:.5 E5:.5 A4:1 | @.85 A5:.5!. r:3.5"), .5)
    + W(24, "@.6>.75 r:2 A4:.5. C#5:.5. E5:1") + W(26, "@.72 r:2 D5:.5!. D5:.25. E5:.25. F5:1!~.") + W(28, "@.72 r:2 D5:.5!. D5:.25. E5:.25. F5:1!~.") + W(32, "@.6>.85 r:2 A4:.5. C#5:.5. E5:.5. G5:.5.")
    + crisp(tune(41, TUNE_6, 0, .06), .5), -19, -.1, {"hall": -10}, late=-.018, loose=.013, breath=.8)
part("drive", "accordion", slur(accordion), crisp(tune(9, TUNE_2, 0, .06), .5) + hush(crisp(tune(9, TUNE_2, -1, -.04), .5), (9, 0, 16), (16, 0, 4)), -19.5, -.25, {"porch": -12, "hall": -15}, late=-.02, loose=.013, breath=.7)
part("drive", "tuba", tuba,
    W(1, "@.7 D2:.5. r:.5 A1:.5. r:.5 D2:.5. r:.5 A1:.5. r:.5 | D2:.5. r:.5 A1:.5. r:.5 D2:.25. E2:.25. F2:.25. G2:.25. A2:.5. A1:.5. | Bb1:.5. r:.5 F2:.5. r:.5 Bb1:.5. r:.5 F2:.5. r:.5 | Bb1:.5. r:.5 F2:.5. r:.5 Bb2:.25. A2:.25. F2:.25. D2:.25. Bb1:.5. A1:.5. "
           "| G1:.5. r:.5 D2:.5. r:.5 G1:.5. r:.5 D2:.5. r:.5 | G1:.5. r:.5 D2:.5. r:.5 G2:.5. r:.5 D2:.5. r:.5 | A1:.5. r:.5 E2:.5. r:.5 A1:.5. r:.5 E2:.5. r:.5 | A1:.5. r:.5 E2:.5. r:.5 A2:.25. G2:.25. F2:.25. E2:.25. C#2:.5. A1:.5.")
    + W(9, "@.74 D2:.5. r:.5 A1:.5. r:.5 D2:.5. D2:.5. A1:.5. r:.5 | D2:.5. r:.5 A1:.5. r:.5 D2:.5. r:.5 D2:.25. r:.25 F2:.5!. | Bb1:.5. r:.5 F2:.5. r:.5 Bb1:.5. Bb1:.5. F2:.5. r:.5 | Bb1:.5. r:.5 F2:.5. r:.5 Bb1:.5. r:.5 Bb1:.25. r:.25 D2:.5!. "
             "| G1:.5. r:.5 D2:.5. r:.5 G1:.5. G1:.5. D2:.5. r:.5 | G1:.5. r:.5 D2:.5. r:.5 G1:.5. r:.5 G1:.25. r:.25 Bb1:.5!. | @.74>.88 A1:.5. A1:.5. C#2:.5. C#2:.5. E2:.5. E2:.5. G2:.5. G2:.5. | A1:1!~. r:3")
    + W(17, "@.68 D2:1. r:.5 D2:.5. A1:1. r:1 | D2:1. r:.5 D2:.5. A1:1. C2:.5. C#2:.5. | Bb1:1. r:.5 Bb1:.5. F2:1. r:1 | Bb1:1. r:.5 Bb1:.5. F2:1. A1:.5. Bb1:.5. | G1:1. r:.5 G1:.5. D2:1. r:1 | G1:1. r:.5 G1:.5. D2:1. G1:.5. G#1:.5. | A1:1. r:.5 A1:.5. E2:1. r:.5 E2:.5. | A1:1. r:.5 A1:.5. A1:1. r:1")
    + W(25, "@.7 D2:.5. r:1.5 D2:.5. r:1.5 | D2:.5. r:1 A1:.5. D2:.5. r:.5 A1:.5. r:.5 | Bb1:.5. r:1.5 Bb1:.5. r:1.5 | Bb1:.5. r:1 F2:.5. Bb1:.5. r:.5 F2:.5. r:.5 | G1:.5. r:1.5 G1:.5. r:1.5 | G1:.5. r:1 D2:.5. G1:.5. r:.5 D2:.5. r:.5 | A1:.5!. r:3.5 | @.55>.9 A1:.5. r:.5 A1:.5. r:.5 A1:.5. C#2:.5. E2:.5. G2:.5.")
    # the solo: he waits a bar, then cannot stand it any more
    + W(33, "@.62 D2:.5. r:3.5 | @.8 r:1 D2:.25. F2:.25. A2:.25. D3:.25. C3:.5. A2:.25. F2:.25. D2:.5!. r:.5 | @.62 Bb1:.5. r:3.5 | @.82 r:1 Bb1:.25. D2:.25. F2:.25. Bb2:.25. A2:.25. Bb2:.25. A2:.25. F2:.25. D2:.25. F2:.25. Bb1:.5!. "
               "| @.62 G1:.5. r:3.5 | @.86 r:.5 D2:.5. G2:.25. Bb2:.25. D3:.25. Bb2:.25. G2:.25. A2:.25. Bb2:.25. A2:.25. G2:.25. D2:.25. Bb1:.25. G1:.25. | @.7 A1:.5. r:1.5 A1:.5. r:1.5 | @.65>.92 A1:.5. A1:.5. C#2:.5. C#2:.5. E2:.5. E2:.25. F2:.25. G2:.25. F2:.25. E2:.25. C#2:.25.")
    + W(41, "@.8 D2:.5. r:.5 A1:.5. r:.5 D2:.5. r:.5 A1:.5. r:.5 | D2:.5. r:.5 A1:.5. r:.5 D2:.25. E2:.25. F2:.25. G2:.25. A2:.5. A1:.5. | Bb1:.5. r:.5 F2:.5. r:.5 Bb1:.5. r:.5 F2:.5. r:.5 | Bb1:.5. r:.5 F2:.5. r:.5 Bb2:.25. A2:.25. F2:.25. D2:.25. Bb1:.5. A1:.5. "
               "| G1:.5. r:.5 D2:.5. r:.5 G1:.5. r:.5 D2:.5. r:.5 | G1:.5. r:.5 D2:.5. r:.5 G2:.25. F2:.25. D2:.25. Bb1:.25. G1:1. | @.85 A1:.5. A1:.5. C#2:.5. C#2:.5. E2:.5. E2:.5. G2:.5. G2:.5. | A1:.5!. r:1 A1:.5!. r:2"), -21.5, .12, {"club": -13, "hall": -19}, fx=lighter, late=-.02, loose=.012, touch=.06)
PAH = {"Dm": [53, 57, 62], "Bb": [53, 58, 62], "Gm": [55, 58, 62], "A": [52, 57, 61]}
part("drive", "trombones", trombone,
    S(1, "..s...s...s...s. | ..s...s......... | ..s...s...s...s. | ..s...s......... | ..s...s...s...s. | ..s...s...s...s. | ..s...s...s...s. | ..s...s.........", PAH)
    + W(15, "@.6>.8 A3+E3:4 | A2+A3:1!~. r:3")
    + crisp(hush(tune(25, TUNE_1, -2, .18), (32, 0, 4)), .5) + W(32, "@.5>.9 A2+E3+A3:4")
    + W(35, "@.42 r:2 D3:1.5~ r:.5 | r:4 | r:2 D3+G3:1.5~ r:.5 | r:4 | @.6>.85 E3+A3:4 | E3+A3+C#4:3.5 r:.5")
    + S(41, "..s...s...s...s. | ..s...s......... | ..s...s...s...s. | ..s...s.........", PAH, .08) + W(45, "@.7 G3+Bb3+D4:3 r:1 | D3+Bb3:3 r:1 | @.7>.9 E3+A3+C#4:4 | A2+E3+A3:.5!. r:1 A2+A3:1!~. r:1.5"), -21, .32, {"hall": -11}, late=-.02, loose=.012, breath=.5)
def ost(a, b, c, d, e): return "%s:.25! %s:.25 %s:.25 %s:.25! %s:.25 %s:.25 %s:.25!~ %s:.25" % (a, b, c, a, b, c, d, e)
Od, Ob, Og, Oa = ost("A4", "D5", "F5", "E5", "D5"), ost("Bb4", "D5", "F5", "G5", "F5"), ost("Bb4", "D5", "G5", "A5", "G5"), ost("A4", "C#5", "E5", "G5", "E5")
part("drive", "fiddle", fiddle,
    W(17, "@.62 " + Od + " " + Od + " | " + Od + " A5:1~! G5:.25~ F5:.25~ E5:.5 | " + Ob + " " + Ob + " | " + Ob + " Bb5:1~! A5:.25~ G5:.25~ F5:.5 | @.7 " + Og + " " + Og + " | " + Og + " D6:.5! Bb5:.25~ A5:.25 G5:.5 D5:.5 | @.7>.85 " + Oa + " " + Oa + " | " + Oa + " A5:1! r:1")
    + W(45, "@.55 " + Og + " " + Og + " | " + Og + " G5:1! r:1 | @.6 " + Oa + " " + Oa + " | A5:.5!. r:1 A5:.5!. r:2"), -20, -.42, {"club": -14, "hall": -14}, tied, loose=.010, touch=.06, breath=.4)
part("drive", "anvil", anvil,
    S(1, "....s.......x... | ....s........... | ....s.......x... | ....s........... | ....s.......x... | ....s........... | ....s.......x... | ....s.......s...", 84)
    + S(16, "x...............", 82) + S(17, "x.....s.....s... | x.....s......... | x.....s.....s... | x.....s......... | x.....s.....s... | x.....s......... | x.....s.....s... | x...s...x.......", 82)
    + S(28, "............x...", 80) + S(33, "................ | ............g... | ................ | ............g... | ................ | ................ | ........x....... | ....s.......s...", 84)
    + S(41, "....x.......x... | ....s........... | ....x.......x... | ....s........... | ....x.......x... | ....x........... | x...x...x...x... | x.....x.........", 84), -29, .5, {"hall": -8, "cave": -16}, fx=dull, loose=.009, out=((42, 42), (44, 46)))
part("drive", "tin", tin,
    S(9, "..q...s...q.s... | ..q...s......... | ..q...s...q.s... | ..q...s......... | ..q...s...q.s... | ..q...s......... | s...s...s.s.s.s.", 70)
    + S(17, "...s.....s....q. | ...s.....s..q.q. | ...s.....s....q. | ...s.....s..q.q. | ...s.....s....q. | ...s.....s..q.q. | ...s.....s....qq | ..s...s.........", 74)
    + S(33, "q...q...q...q.q. | q............... | q...q...q...q.q. | q............... | q...q.q.q...q.q. | q............... | q.q.q.q.q.q.q.q. | s.s.s.s.ssssssss", 70, 0, .1) + S(33, "..q...q...q...q. | ................ | ..q...q...q...q. | ................ | ..q...q.q.q...q. | ................", 78), -30, -.5, {"porch": -10, "hall": -16}, fx=dull, loose=.010, touch=.09)
part("drive", "taiko", taiko,
    S(1, "x............... | ..........o..o.. | x............... | ..........o.o.o. | x............... | ..........o..o.. | x.......o....... | x..o..x...x.x...", 33)
    + S(9, "x..o....x..o.... | x..o....x.....o. | x..o....x..o.... | x..o....x.....o. | x..o....x..o.... | x..o....x.....o. | x...x...x...x.x. | X...............", 33)
    + S(17, "x............... | x.........o.o... | x............... | x.........o.o... | x............... | x.........o.o... | x.......x....... | x.......x.o.x.xx", 33)
    + S(25, "X.....x...s.s... | x..o..x......... | X.....x...s.s... | x..o..x.....X... | X.....x...s.s... | x..o..x...o.o... | X............... | T---------------", 31, .02)
    + S(33, "x............... | ................ | x............... | ................ | x............... | ................ | x.......x....... | x...x...x.x.xxxx", 31, -.05, .1)
    + S(41, "X..o....x..o.... | x..o....x.....oo | X..o....x..o.... | x..o....x.x.x.x. | X..o....x..o.... | x..o....x.....oo | x...x...x...x.xx | X.....X.........", 33, .05), -22.5, 0, {"hall": -12}, fx=shoulders, loose=.008, out=((1, 6),))
part("drive", "shout", hey, W(8, "@.6 r:3.5 A3:.5!") + W(16, "@.7 r:3 D4:.5! D4:.5!") + W(24, "@.65 r:3.5 A3:.5!") + W(42, "@.6 r:3 D4:.5!. r:.5") + W(48, "@.8 A3:.5! r:1 D4:1! r:1.5"), -25, .15, {"hall": -9}, loose=.012)

# ---- the desk
def key(q): return hashlib.md5(repr((q["name"], q["inst"].__name__, q["notes"], q["pan"], sorted(q["send"].items()), q["how"].__name__, q["fx"] and (q["fx"].__name__, inspect.getsource(q["fx"])), sorted(q["k"].items()), TOGETHER if any(n[0] in TOGETHER for n in q["notes"]) else 0)).encode()).hexdigest()[:12]
def path(q): return os.path.join(TMP, q["stem"] + "_" + q["name"].replace(" ", "_") + "_" + key(q) + ".npy")
def play(budget=1e9):
    """Every part once, dry plus room, at its pan, rung round the loop. Kept on disk: one at a time in memory."""
    os.makedirs(TMP, exist_ok=True); t0 = time.time(); want = {path(q) for q in PARTS}
    for f in os.listdir(TMP):
        if f.endswith(".npy") and os.path.join(TMP, f) not in want: os.remove(os.path.join(TMP, f))
    for q in PARTS:
        if os.path.exists(path(q)): continue
        if time.time() - t0 > budget: print("more to play: call again"); return False
        s = Song("battle " + q["stem"], 90, BARS * 4, swing=.54, unit=.5, seed=sum(map(ord, q["stem"])), tail=6.0); assert s.n == BARS * 4 * 32000
        p = Mate(s, q["name"], q["inst"], **q["k"]); q["how"](p, q["notes"]); x = p.buf if q["fx"] is None else pad(np.stack([q["fx"](p.buf[:, c]) for c in (0, 1)], 1), len(p.buf)); x = stereo(x, q["pan"]); y = x.copy()
        for r, g in q["send"].items(): y += pad(wet(x, r), len(y)) * amp(g)
        y = y[:s.n] + pad(y[s.n:], s.n); assert np.isfinite(y).all(), q["name"]; np.save(path(q), y.astype(np.float32)); print("%-8s %-14s %3d notes %5.1f s" % (q["stem"], q["name"], len(q["notes"]), time.time() - t0), flush=True)
    return True
def gain(q, x): return amp(q["level"] - loud(x))
def around(fn, x, s=3.0): """A filter or compressor that has already heard the end of the loop when it begins."""; n = int(s * R); return fn(np.concatenate([x[-n:], x]))[n:]
def desk_of(x):
    x = around(lambda v: eq(eq(hp(v, 33), "peak", 3100, -4.0, .55), "low", 75, -1.0), x); t = float(loud(x)); c = around(lambda v: comp(v, thr=t + 7, ratio=1.8, att=.025, rel=.18), x); return c
def finish():
    out = {}
    for stem in ("tense_1", "tense_2", "thin", "drive"):
        x = 0
        for q in PARTS:
            if q["stem"] == stem: p = np.load(path(q)).astype(float); x = x + p * gain(q, p)
        lufs = TARGETS["music_" + stem]["lufs"]; x = desk_of(x); x = x * amp(lufs - loud(x)); x = around(lambda v: limit(v, lufs + 13.5), x)   # the few highest tips, so that the guns keep their headroom
        x = save_long("music_" + stem, x, lufs=lufs); assert x.shape == (48 * 4 * 32000, 2); out[stem] = x.astype(np.float32); print("music_%-8s %6.1f lufs, peak %.1f, crest %.1f" % (stem, loud(x), dbfs(x), dbfs(mono(x)) - 20 * np.log10(np.sqrt((mono(x) ** 2).mean()))), flush=True)
    return out

# ---- the critic's table
ACTS = {"act 1": (.22, .3 * .3, 1, 0), "act 1 hot": (.22, .3, 1, 0), "act 2 cool": (.9, .8 * .35, .6, 0), "act 2": (.9, .8, .6, 0), "act 3 cool": (.75, .75 * .35, 0, .95), "act 3": (.75, .75, 0, .95), "act 4": (.45, .35, 0, .55)}
def bars_db(x, low=60): m = eq(hp(mono(x), low, 4), "high", 1500, 4.0, .71).reshape(BARS, -1); return 10 * np.log10((m ** 2).mean(1) + 1e-12)
def table():
    tab = {}; off = {}
    for stem in ("tense_1", "tense_2", "thin", "drive"):
        s = 0
        for q in PARTS:
            if q["stem"] == stem: p = np.load(path(q)).astype(float); p *= gain(q, p); tab[(stem, q["name"])] = np.stack([bars_db(p), bars_db(p, 450)]); s = s + p
        off[stem] = TARGETS["music_" + stem]["lufs"] - float(loud(s))
    return {k: v + off[k[0]] for k, v in tab.items()}
def check(acts=("act 1", "act 2", "act 3")):
    t = table(); st = ("tense_1", "tense_2", "thin", "drive")
    for a in acts:
        g = dict(zip(st, ACTS[a])); print("==", a)
        rows = {k[1]: v[0] + 20 * np.log10(g[k[0]] + 1e-9) for k, v in t.items() if g[k[0]] > 0}
        mid = {k[1]: v[1] + 20 * np.log10(g[k[0]] + 1e-9) for k, v in t.items() if g[k[0]] > 0}
        for b in range(BARS):
            o = sorted(((v[b], n) for n, v in rows.items() if v[b] > -58), reverse=True); top = o[0][0] if o else 0; o = [(v, n) for v, n in o if v > top - 22]; lead = sorted(((v[b], n) for n, v in mid.items()), reverse=True)[:3]   # where ears look for a tune: above 450 Hz
            print("%2d %-2s %5.1f  %-46s %d  %s" % (b + 1, on(b + 1), 10 * np.log10(sum(10 ** (v / 10) for v, _ in o) + 1e-12), ", ".join("%s %.0f" % (n, v) for v, n in lead), len(o), "  ".join("%s %.0f" % (n, v) for v, n in o)))
if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["check"]: check(a[1:] or ("act 1", "act 2", "act 3"))
    elif play(float(a[1]) if a[:1] == ["play"] and len(a) > 1 else 1e9):
        if a[:1] == ["play"]: print("ready")
        else: finish()
