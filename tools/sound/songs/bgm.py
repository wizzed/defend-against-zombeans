"""Eight songs to choose from, for the village, the fight and the bosses. Each is laid down in three layers, so that a chosen fight
song can grow with the Siren: "bed" (bones), "beat" (band), "heat" (everybody). Together they are the finished song.
  python tools/sound/songs/bgm.py [name ...]      -> build/music/<name>.wav and <name>_bed/_beat/_heat.wav"""
import os, re, sys
from concurrent.futures import ProcessPoolExecutor
_H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); sys.path[:0] = [_H]
import numpy as np
from score import *
from instruments import strings as st, struck as dr, winds as wi
from instruments.winds import legato as slur
OUT = os.path.abspath(os.path.join(_H, "..", "..", "build", "music"))

# ---------------------------------------------------------------- chords
KIND = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10)}
def ch(name):
    n, _, low = name.partition("/"); m = re.fullmatch(r"([A-G][#b]?)(m7|m|7)?", n); r = midi(m[1] + "0") % 12
    return r, [(r + i) % 12 for i in KIND[m[2] or ""]], midi(low + "0") % 12 if low else r
def near(pc, lo): return lo + (pc - lo) % 12
def voice(name, lo): return sorted(near(p, lo) for p in ch(name)[1])
def at_bars(prog, bar=4):
    """'Am F,G C' -> [(beat, beats, chord)]"""
    out = []
    for i, b in enumerate(prog.split()):
        c = b.split(","); w = bar / len(c); out += [(i * bar + k * w, w, x) for k, x in enumerate(c)]
    return out
def chop(prog, hits, lo, bar=4, vel=.6):
    """hits: (beat, beats, more or less loud, mark) in every bar, with the chord of that moment."""
    p = at_bars(prog, bar); out = []
    for i in range(len(prog.split())):
        for h in hits:
            b = i * bar + h[0]; c = next(x for s, w, x in p[::-1] if s <= b + 1e-6); out.append((b, voice(c, lo), h[1], min(1, max(.05, vel + h[2])), h[3] if len(h) > 3 else ""))
    return out
def low(prog, hits, lo, bar=4, vel=.7):
    """hits: (beat, beats, step, louder, mark). step: R root, 5, 3, 8 octave, or semitones above the root."""
    p = at_bars(prog, bar); out = []
    for i in range(len(prog.split())):
        for h in hits:
            b = i * bar + h[0]; s, w, x = next(q for q in p[::-1] if q[0] <= b + 1e-6); r, pcs, bs = ch(x); n = near(bs, lo)
            m = {"R": n, "8": n + 12, "5": near(pcs[2], n - 5), "3": near(pcs[1], n)}.get(h[2], None); m = n + h[2] if m is None else m
            out.append((b, [m], h[1], min(1, vel + (h[3] if len(h) > 3 else 0)), h[4] if len(h) > 4 else ""))
    return out
def arp(prog, order, step, lo, bar=4, vel=.55, k="~"):
    p = at_bars(prog, bar); out = []; n = int(round(bar / step))
    for i in range(len(prog.split())):
        for j in range(n):
            b = i * bar + j * step; c = next(x for s, w, x in p[::-1] if s <= b + 1e-6); v = voice(c, lo); v = v[:3] + [q + 12 for q in v[:3]] + [q + 24 for q in v[:3]]
            out.append((b, [v[order[j % len(order)]]], step * 1.6, vel + (.12 if j == 0 else 0), k))
    return out
def pad_(prog, lo, bar=4, vel=.5, k=""): return [(b, voice(c, lo), w, vel, k) for b, w, c in at_bars(prog, bar)]
def tune(text, bar=4, vel=.72):
    for i, b in enumerate(text.split("|")): n = sum(eval(re.match(r"[^:]+:([\d./]*\d)", w)[1]) for w in b.split()); assert abs(n - bar) < 1e-6, (i + 1, n, b)
    return line(text, vel=vel)
def put(*parts): return sorted((n for at, bars, notes in parts for n in shift(notes, at)), key=lambda n: n[0])

class Band:
    """A Song whose players are set by how loud they should be heard, not by the raw level of the instrument."""
    def __init__(s, *a, **k): s.song = Song(*a, **k); s.k = 0
    def add(s, name, inst, notes, db, pan=0.0, send=None, stem="bed", how="play", **k):
        if not notes: return
        p = s.song.player(name, inst, 0.0, pan, send or {"porch": -14}, stem, **k)
        if how == "strums": st.strums(p, notes, .016)
        elif how == "legato": st.legato(p, notes)
        else: p.play(notes)
        p.gain = db - loud(p.buf)
    def drums(s, parts, db, stem="beat", at=0.0, **k):
        """db: the level of each drum."""
        pans = {"hat": .25, "ride": -.3, "crash": -.2, "tambourine": .35, "shaker": -.35, "claps": .1, "tom": -.1, "tin": .4, "woodblock": -.4, "washboard": .3}
        for n, notes in parts.items(): s.add("%s_%d" % (n, s.k), getattr(dr, n), shift(notes, at), db.get(n, -30), pans.get(n, 0), {"club": -15}, stem, loose=.005); s.k += 1
def many(fn, blocks, bar=4, **k):
    """One groove function over several blocks: [(first bar, bars)]"""
    out = {}
    for a, n in blocks:
        for name, notes in fn(n, a * bar, seed=a + 3, **k).items(): out.setdefault(name, []).extend(notes)
    return out
def rep(prog, n): return " ".join([prog] * n)
def on(notes, bars, bar=4):
    """Only what lies in these bars: [(first, last + 1)]"""
    return [n for n in notes if any(a * bar - 1e-6 <= n[0] < b * bar - 1e-6 for a, b in bars)]

# ---------------------------------------------------------------- the village
def home_at_last():
    A = "C G/B Am F C Em F G"; A2 = "C G/B Am F C Em F,G C"; B = "Am Em F C Dm Am F G"; P = " ".join([A, A2, B, A, A2]); b = Band("home", 96, 160, .57, 11)
    a = tune("E5:1 G5:.5 A5:.5 G5:1.5 E5:.5 | D5:1 G5:.5 D5:.5 D5:2 | C5:1 E5:.5 G5:.5 A5:1.5 G5:.5 | F5:1 A5:.5 G5:.5 F5:2 | E5:1 G5:.5 A5:.5 G5:1 C6:1 | B5:1 G5:.5 E5:.5 G5:2 | A5:.5 A5:.5 G5:.5 F5:.5 A5:1 C6:1 | B5:1 A5:.5 G5:.5 D5:1 r:1")
    a2 = [n for n in a if n[0] < 24] + shift(tune("A5:1 F5:.5 A5:.5 G5:1 D5:1 | C5:3 r:1"), 24)
    t = tune("A5:1.5 E5:.5 A5:1 B5:1 | B5:1.5 G5:.5 E5:2 | A5:1~ G5:.5~ A5:.5 C6:1 A5:1 | G5:3 r:1 | F5:1~ E5:.5~ F5:.5 A5:1 F5:1 | E5:1 A5:.5~ B5:.5 C6:2 | C6:1~ A5:1 F5:1~ A5:1 | B5:1.5~ A5:.5 G5:1 r:1")
    b.add("whistler", wi.whistling, put((0, 0, a), (32, 0, a2), (96, 0, a), (128, 0, a2)), -17, .1, {"porch": -11}, "beat", breath=.8, late=-.015)
    b.add("fiddle", st.fiddle, put((64, 0, t)), -18, -.2, {"club": -11}, "beat", "legato", breath=.8)
    b.add("clarinet", wi.clarinet, shift(put((96, 0, a), (128, 0, a2)), 0, -12), -24, -.3, {"porch": -11}, "heat", breath=.7)
    b.add("uke", st.ukulele, chop(P, [(0, .9, .05), (1, .4, -.05), (1.5, .4, -.12), (2.5, .4, -.1), (3, .5, 0), (3.5, .4, -.12)], 60, vel=.6), -23, .3, None, "bed", "strums")
    b.add("nylon", st.nylon, on(arp(P, (0, 2, 3, 4, 3, 2, 4, 3), .5, 48), [(0, 40)]), -26, -.35)
    b.add("bass", st.upright, low(P, [(0, 1.6, "R", .05), (2, 1.2, "5"), (3.5, .4, "R", -.2)], 31), -21)
    b.add("glock", dr.glock, shift(put((32, 0, [n for n in a2 if n[0] % 1 == 0]), (128, 0, [n for n in a2 if n[0] % 1 == 0])), 0, 12), -31, .4, {"hall": -9}, "heat")
    b.add("strings", st.section, on(pad_(P, 55, vel=.45), [(16, 40)]), -27, 0, {"hall": -7}, "heat")
    b.drums(many(dr.two_beat, [(8, 32)], v=.55), {"kick": -25, "brush": -29, "hat": -35}); b.add("shaker", dr.shaker, on(chop(P, [(i / 2, .4, .1 if i % 2 else -.1) for i in range(8)], 60), [(16, 40)]), -36, -.4, None, "beat", late=-.02)
    return b
def lantern_evening():
    A = "Am F C G Am F Dm E"; A2 = "Am F C G Am F Dm,E Am"; B = "F G Em Am F G C E"; P = " ".join([A, A2, B, A2]); b = Band("lantern", 74, 128, .5, 12)
    a = tune("A3:1.5~ B3:.5 C4:1 E4:1 | C4:1.5~ A3:.5 A3:2 | G3:1 C4:1 E4:1~ G4:1 | D4:3 r:1 | E4:1.5~ D4:.5 C4:1~ B3:1 | A3:1 C4:1 F4:2 | F4:1~ E4:.5~ D4:.5 D4:1~ A3:1 | B3:3 r:1", vel=.6)
    a2 = [n for n in a if n[0] < 24] + shift(tune("F4:1~ D4:1 B3:1~ G#3:1 | A3:3 r:1", vel=.6), 24)
    t = tune("C5:2~ A4:1~ C5:1 | B4:1.5~ A4:.5 G4:2 | G4:1 B4:1 E5:1~ D5:1 | C5:3 r:1 | A4:1 C5:1 F5:1~ E5:1 | D5:1.5~ C5:.5 B4:2 | C5:1 G4:1 E5:1~ D5:1 | B4:3 r:1", vel=.6)
    b.add("box", dr.musicbox, shift(put((0, 0, a), (96, 0, a2)), 0, 24), -23, .25, {"hall": -7}, "beat")
    b.add("cello", st.cello, put((32, 0, a2), (96, 0, a2)), -18, -.15, {"hall": -9}, "beat", "legato", breath=.9)
    b.add("clarinet", slur(wi.clarinet), put((64, 0, t)), -18, .1, {"hall": -9}, "beat", breath=.9, late=-.02)
    b.add("nylon", st.nylon, arp(P, (0, 2, 3, 4, 5, 4, 3, 2), .5, 45, vel=.5), -21, .25, {"porch": -9})
    b.add("bass", st.upright, on(low(P, [(0, 2.6, "R"), (3, .9, "5", -.15)], 31, vel=.55), [(8, 32)]), -22)
    b.add("strings", st.section, on(pad_(P, 53, vel=.4), [(16, 32)]), -26, 0, {"hall": -6}, "heat")
    b.add("kalimba", dr.kalimba, on(arp(P, (6, 5, 4, 5), 1, 48, vel=.4), [(16, 24)]), -30, -.4, {"hall": -7}, "heat")
    b.add("shaker", dr.shaker, on(chop(P, [(1, .4, -.1), (3, .4, 0)], 60), [(8, 32)]), -38, -.3, None, "heat", late=-.02)
    return b
def market_morning():
    A = "G G F C G G F,C G"; B = "C C G G F F G G"; P = " ".join([A, A, B, A, B, A]); b = Band("market", 120, 192, .55, 13)
    a = tune("G5:.5 A5:.5 B5:.5. G5:.5. D5:1 G5:1. | B5:.5 A5:.5 G5:.5 A5:.5 B5:1 D5:1. | C6:.5 A5:.5 F5:1. A5:.5 G5:.5 F5:1. | E5:1 G5:1 E5:1. r:1 | G5:.5 A5:.5 B5:.5. G5:.5. D5:1 G5:1. | B5:.5 C6:.5 D6:.5. B5:.5. G5:1 B5:1. | A5:.5 C6:.5 A5:.5 F5:.5 E5:.5 G5:.5 E5:.5 D5:.5 | G5:1 D5:.5. D5:.5. G5:1! r:1")
    t = tune("E5:1 E5:.5 G5:.5 C6:1 G5:1 | A5:.5~ G5:.5 E5:.5 G5:.5 C5:2 | D5:1 D5:.5 G5:.5 B5:1 G5:1 | A5:.5~ B5:.5~ A5:.5 G5:.5 D5:2 | F5:1 A5:1 C6:1 A5:1 | G5:.5~ A5:.5~ G5:.5 F5:.5 E5:1 F5:1 | G5:1 B5:1 D6:1 B5:1 | G5:1! r:.5 G5:.5 G5:1! r:1")
    b.add("clarinet", wi.clarinet, put((0, 0, a), (32, 0, a), (96, 0, a), (160, 0, a)), -18, -.1, {"porch": -11}, "beat", late=-.015, breath=.4)
    b.add("fiddle", st.fiddle, put((64, 0, t), (128, 0, t)), -18, .2, {"club": -12}, "beat", "legato", breath=.4)
    b.add("marimba", dr.marimba, arp(P, (0, 3, 2, 4, 3, 5, 4, 2), .5, 55, vel=.6, k=""), -24, .35, {"porch": -11})
    b.add("oom", wi.tuba, low(P, [(0, .8, "R", .05, "."), (2, .8, "5", 0, ".")], 34), -22, 0, None, "bed", late=-.015)
    b.add("pizz", st.pizz, chop(P, [(1, .3, 0), (3, .3, .05)], 55), -25, -.3, {"club": -11})
    b.add("accordion", wi.accordion, on(chop(P, [(1, .5, 0, "."), (3, .5, .05, "."), (3.5, .4, -.1, ".")], 60, vel=.55), [(16, 48)]), -26, .3, None, "heat")
    b.add("xylo", dr.xylophone, shift(put((160, 0, a)), 0, 12), -29, .3, {"club": -12}, "heat"); b.add("whistle", wi.whistle, shift(put((128, 0, t)), 0, 12), -28, -.35, {"porch": -10}, "heat")
    b.drums(many(dr.two_beat, [(8, 40)], v=.6), {"kick": -25, "brush": -28, "hat": -34}); b.drums({k: v for k, v in many(dr.junk, [(16, 32)], v=.5).items()}, {"washboard": -35, "woodblock": -34, "tin": -37, "shaker": -36}, "heat")
    return b

# ---------------------------------------------------------------- the fight
def bean_stampede():
    A = "Dm Dm C C Bb Bb C A"; B = "Dm Bb F C Gm Dm A A"; P = " ".join([A, A, B, A, A, B, B]); b = Band("stampede", 150, 224, .5, 14); g = b.song
    a = tune("D4:.5! D4:.5. F4:.5 D4:.5. A4:1! F4:1 | G4:.5 F4:.5 E4:.5 F4:.5 D4:2 | E4:.5! E4:.5. G4:.5 E4:.5. C5:1! G4:1 | A4:.5 G4:.5 F4:.5 G4:.5 E4:2 | F4:.5! F4:.5. A#4:.5 F4:.5. D5:1! A#4:1 | C5:.5 A#4:.5 A4:.5 A#4:.5 F4:2 | G4:.5 A4:.5 G4:.5 E4:.5 C4:1 E4:1 | A4:1! C#5:1! E5:1! r:1")
    t = tune("D5:1.5 E5:.5 F5:1 D5:1 | F5:1.5 D5:.5 A#4:2 | C5:1 F5:1 A5:1! F5:1 | G5:1.5 F5:.5 E5:2 | D5:1 G5:1 A#5:1! A5:.5 G5:.5 | A5:1.5 F5:.5 D5:2 | E5:1 C#5:1 E5:1 A5:1 | A5:3! r:1")
    b.add("surf", st.baritone, put((0, 0, a), (32, 0, a), (96, 0, shift(a, 0, -12)), (128, 0, a)), -18, -.15, {"club": -14}, "beat")
    b.add("trumpet", wi.trumpet, put((64, 0, t), (160, 0, t), (192, 0, t)), -18, .1, {"club": -11}, "heat", late=-.02, breath=.3)
    b.add("trombone", wi.trombone, shift(put((64, 0, t), (160, 0, t), (192, 0, t)), 0, -12), -22, -.25, {"club": -11}, "heat", late=-.025)
    b.add("answers", wi.mutetrumpet, on(chop(P, [(2.5, .4, .1, "!"), (3, .5, .1, "!")], 58), [(9, 10), (11, 12), (13, 14), (33, 34), (35, 36), (37, 38)]), -23, .35, {"club": -11}, "heat")
    b.add("ebass", st.ebass, low(P, [(i / 2, .42, "R" if i % 4 != 3 else "8", .08 if i % 4 == 0 else -.06, "!" if i % 4 == 0 else "") for i in range(8)], 31), -20)
    b.add("banjo", st.banjo, on(arp(P, (0, 2, 3, 1, 4, 2, 3, 2), .5, 53, vel=.6, k=""), [(8, 24), (32, 56)]), -27, .35, None, "beat")
    b.add("stabs", st.section, on(chop(P, [(0, .4, .15, "."), (1.5, .4, .05, "."), (3, .4, .1, ".")], 55, vel=.6), [(16, 24), (32, 56)]), -25, 0, {"hall": -10}, "heat")
    b.drums(many(dr.train, [(0, 24), (32, 24)], v=.6), {"kick": -21, "snare": -24}, "bed"); T = []
    for k in range(24, 32): T += [(k * 4 + x, [m], .4, v, "") for x, m, v in ((0, 43, .8), (.75, 43, .5), (1.5, 48, .65), (2, 43, .75), (3, 53, .6), (3.5, 48, .65))]
    b.add("toms", dr.tom, T, -20, -.1, {"club": -12}, "bed"); b.add("crash", dr.crash, [(k * 4.0, [60], 3, .7, "") for k in (0, 16, 32, 40, 48)], -29, -.3, {"club": -14}, "heat")
    b.add("hey", wi.hey, [(k * 4 + 3.0, [62], .6, .7, "") for k in (23, 31, 47, 55)], -25, .2, {"club": -9}, "heat")
    return b
def hold_the_fence():
    A = "Am Am F G Am C F E"; B = "F G Am Am F G C E"; P = " ".join([A, A, B, A, B, B]); b = Band("fence", 118, 192, .5, 15)
    a = tune("A3:1.5 B3:.5 C4:1 E4:1! | D4:1 B3:1 A3:2 | C4:1.5 A3:.5 F4:2! | D4:1 G4:1 D4:2 | E4:1.5 D4:.5 C4:1 A4:1! | G4:1.5 E4:.5 C4:2 | F4:1 E4:.5 D4:.5 C4:1 A3:1 | B3:3 r:1")
    t = tune("A4:1.5 C5:.5 F5:2! | D5:1.5 B4:.5 G5:2! | E5:1 C5:1 A4:1 C5:1 | E5:3 r:1 | F5:1 E5:.5 D5:.5 C5:1 A4:1 | G5:1 F5:.5 E5:.5 D5:2 | E5:1 G5:1 C6:2! | B5:1.5 G#5:.5 E5:1 r:1")
    b.add("cello", st.cello, put((0, 0, a)), -19, -.2, {"hall": -10}, "bed", breath=.6)
    b.add("horns", wi.horns, put((32, 0, a), (96, 0, a), (64, 0, shift(t, 0, -12)), (128, 0, shift(t, 0, -12)), (160, 0, shift(t, 0, -12))), -18, 0, {"hall": -10}, "beat", late=-.025, breath=.5)
    b.add("trumpet", wi.trumpet, put((64, 0, t), (128, 0, t), (160, 0, t)), -21, .25, {"hall": -10}, "heat", late=-.02, breath=.4)
    O = []
    for s, w, c in at_bars(P): v = voice(c, 57); O += [(s + i * .5, [x], .3, .55 + (.18 if i % 4 == 0 else 0), ".") for i, x in enumerate((v[0], v[0], v[1], v[0], v[2], v[0], v[1], v[0]))]
    b.add("ostinato", st.section, O, -23, .1, {"hall": -12}); b.add("cellos", st.section, low(P, [(0, .4, "R", .1, "."), (.75, .2, "R", -.1, "."), (1, .4, "R", 0, "."), (2, .4, "R", .06, "."), (2.75, .2, "R", -.1, "."), (3, .4, "R", 0, ".")], 40), -22, -.15, {"hall": -12}, "beat")
    b.add("bass", st.upright, low(P, [(0, 1.8, "R", .05), (2, 1.6, "R")], 28), -22)
    b.add("choir", wi.choir, on(pad_(P, 55, vel=.55), [(24, 48)]), -25, 0, {"hall": -7}, "heat", late=-.05)
    b.add("taiko", dr.taiko, [(k * 4 + x, [m], .8, v, "") for k in range(48) for x, m, v in ((0, 33, .85), (1.5, 38, .45), (2, 33, .65), (3, 38, .5), (3.5, 38, .5))], -21, 0, {"hall": -12})
    b.add("snare", dr.snare, [(k * 4 + x, [60], .2, v, "" if v > .4 else "?") for k in range(8, 48) for x, v in ((0, .5), (.5, .3), (.75, .3), (1, .65), (1.5, .3), (2, .5), (2.5, .3), (2.75, .3), (3, .7), (3.25, .35), (3.5, .45), (3.75, .4))], -26, .1, {"club": -13}, "beat")
    b.add("anvil", dr.anvil, [(k * 4 + x, [84], .5, .6, "") for k in range(16, 48) for x in (1, 3)], -32, .35, {"hall": -14}, "heat"); b.add("timpani", dr.timpani, [(k * 4.0 + 2, [m], 2, .7, "~!") for k, m in ((7, 40), (15, 40), (23, 40), (31, 40), (39, 40), (47, 40))], -25, -.2, {"hall": -10}, "beat")
    return b
def tin_can_boogie():
    C = "C C C C7 F7 F7 C C G F C G"; P = rep(C, 4); b = Band("boogie", 142, 192, .64, 16)
    a = tune("E5:.5 G5:.5 A5:.5 G5:.5 E5:.5 C5:.5. r:1 | r:.5 E5:.5 G5:.5 A5:.5 C6:1! A5:1 | G5:.5 A5:.5 G5:.5 E5:.5 D#5:.5~ E5:.5 C5:1. | r:2 C5:.5 E5:.5 G5:.5 A#5:.5 | A5:.5 C6:.5 A5:.5 F5:.5 D#5:.5 F5:.5. r:1 | r:.5 A5:.5 C6:.5 A5:.5 F5:1! D#5:1 | E5:.5 G5:.5 A5:.5 G5:.5 E5:.5 C5:.5. r:1 | r:1 G5:.5 A5:.5 C6:1! G5:1 | D6:1! B5:.5 G5:.5 F5:.5 D5:.5. r:1 | C6:1! A5:.5 F5:.5 D#5:.5 C5:.5. r:1 | E5:.5 G5:.5 C6:.5 G5:.5 E5:.5 D#5:.5~ E5:.5 C5:.5 | D5:.5. r:.5 G5:.5! r:.5 G5:1! r:1")
    r = tune("r:.5 G4:.5 C5:.5 D#5:.5~ E5:1! C5:1. | r:.5 G4:.5 C5:.5 D#5:.5~ E5:.5 C5:.5 A4:1. | r:.5 G4:.5 C5:.5 D#5:.5~ E5:1! C5:1. | A#4:1.5! G4:.5 A#4:1 r:1 | r:.5 A4:.5 C5:.5 D#5:.5 F5:1! C5:1. | r:.5 A4:.5 C5:.5 D#5:.5 F5:.5 D#5:.5 C5:1. | r:.5 G4:.5 C5:.5 D#5:.5~ E5:1! C5:1. | G5:1.5! E5:.5 C5:1 r:1 | B4:.5 D5:.5 G5:1! F5:.5 D5:.5 B4:1. | A4:.5 C5:.5 F5:1! D#5:.5 C5:.5 A4:1. | C5:.5 E5:.5 G5:.5 E5:.5 C5:1! r:1 | G4:.5 B4:.5 D5:.5 F5:.5 G5:1! r:1")
    b.add("clarinet", wi.clarinet, put((0, 0, a), (144, 0, a)), -18, -.15, {"club": -13}, "beat", late=-.015); b.add("mute", wi.mutetrumpet, put((48, 0, r)), -18, .15, {"club": -13}, "beat", late=-.02)
    b.add("right", dr.honky, put((96, 0, [n for n in shift(r, 0, 12)]), (96, 0, shift(r, 0, 0, -.15))), -19, .15, {"club": -14}, "beat")
    b.add("left", dr.honky, chop(P, [(1, .35, .05), (1.5, .3, -.12), (3, .35, .08), (3.5, .3, -.1)], 52, vel=.6), -23, .2, {"club": -14})
    b.add("bass", st.upright, low(P, [(0, .9, "R", .05), (1, .9, 4), (2, .9, 7, .03), (3, .9, 9)], 31, vel=.75), -20)
    b.add("brass", wi.horns, on(chop(P, [(0, .4, .15, "."), (1.5, .5, .2, "!")], 55, vel=.6), [(12, 24), (36, 48)]), -24, -.1, {"club": -11}, "heat", late=-.02); b.add("trombone", wi.trombone, shift(put((144, 0, a)), 0, -24), -25, -.3, {"club": -11}, "heat", late=-.025)
    b.drums(many(dr.shuffle, [(0, 48)], v=.6, top="ride"), {"kick": -22, "snare": -24, "ride": -31, "crash": -31}, "bed"); b.drums(many(dr.junk, [(24, 24)], v=.55), {"washboard": -32, "woodblock": -33, "tin": -34, "shaker": -37}, "heat")
    b.add("claps", dr.claps, [(k * 4 + x, [60], .3, .7, "") for k in range(36, 48) for x in (1, 3)], -27, .1, {"club": -11}, "heat")
    return b

# ---------------------------------------------------------------- the bosses
def the_big_one():
    A = "Em Em F F Em Dm F Em"; B = "Am F C G Am F Dm Em"; P = " ".join([A, A, B, A, B]); b = Band("bigone", 104, 160, .5, 17)
    a = tune("E3:1.5! F3:.5 E3:2 | G3:1 F3:.5 E3:.5 B3:2! | A3:1.5 C4:.5 F3:2 | C4:1! A3:.5 G3:.5 F3:2 | E4:1.5! D4:.5 B3:2 | D4:1 C4:.5 A3:.5 D3:2 | C4:1 A3:1 F3:1 G3:1 | E3:3! r:1")
    t = tune("E5:2 C5:1 A4:1 | F5:1.5 E5:.5 C5:2 | G5:2 E5:1 C5:1 | D5:3 r:1 | A5:2 G5:1 E5:1 | F5:1.5 E5:.5 C5:2 | D5:1 E5:1 F5:1 D5:1 | E5:3 r:1")
    b.add("trombones", wi.trombone, put((0, 0, a), (32, 0, a), (96, 0, a)), -18, -.15, {"hall": -9}, "bed", late=-.03); b.add("horns", wi.horns, shift(put((32, 0, a), (96, 0, a)), 0, 12), -21, .15, {"hall": -9}, "beat", late=-.025)
    b.add("violins", st.section, put((64, 0, t), (128, 0, t)), -19, .1, {"hall": -8}, "beat", breath=.5); b.add("trumpet", wi.trumpet, put((128, 0, t)), -21, .2, {"hall": -9}, "heat", late=-.02)
    b.add("choir", wi.choir, on(pad_(P, 52, vel=.65), [(8, 40)]), -22, 0, {"hall": -6}, "heat", late=-.05); b.add("pedal", wi.pedal, low(P, [(0, 3.9, "R")], 28, vel=.6), -24, 0, {"hall": -9}, "bed", late=-.05)
    S = []
    for s, w, c in at_bars(P): v = voice(c, 40); S += [(s + i * .5, [v[0] + (1 if i == 3 and c == "Em" else 0) + (12 if i == 6 else 0)], .3, .6 + (.2 if i in (0, 3, 6) else 0), "!" if i in (0, 3, 6) else ".") for i in range(8)]
    b.add("cellos", st.section, S, -21, -.1, {"hall": -13}); b.add("ebass", st.ebass, on(low(P, [(0, .4, "R", .1, "!"), (.5, .4, "R"), (1.5, .4, "R", .1, "!"), (2, .4, "R"), (3, .4, "R", .1, "!"), (3.5, .4, "R")], 28), [(8, 40)]), -22, 0, None, "beat")
    b.add("taiko", dr.taiko, [(k * 4 + x, [m], .8, v, "") for k in range(40) for x, m, v in ((0, 30, .95), (1.5, 33, .7), (3, 33, .75), (3.5, 38, .5))], -19, 0, {"hall": -11}); b.drums(many(dr.shuffle, [(16, 24)], v=.65, top="hat"), {"kick": -22, "snare": -23, "hat": -32, "crash": -29}, "heat")
    b.add("anvil", dr.anvil, [(k * 4 + x, [80], .6, .7, "") for k in range(8, 40) for x in (1, 3)], -30, .3, {"hall": -12}, "beat"); b.add("bells", dr.bells, [(k * 4.0, [64], 4, .7, "") for k in range(0, 40, 4)], -28, -.3, {"hall": -9}, "bed")
    return b
def jesters_waltz():
    A = "Am Am E E E E Am Am Dm Dm Am Am E E Am Am"; B = "F F C C G G C C F F C C E E Am E"; P = " ".join([A, A, B, A, B]); b = Band("waltz", 186, 240, .5, 18)
    a = tune("A5:.5 B5:.5 C6:1 A5:1. | E5:1. A5:1. C6:1! | B5:.5 C6:.5 B5:1 G#5:1. | E5:2 r:1 | G#5:.5 A5:.5 B5:1 G#5:1. | E5:1. G#5:1. B5:1! | C6:.5 B5:.5 A5:1 C6:1. | A5:2 r:1 | D6:.5 C6:.5 D6:1 A5:1. | F5:1. A5:1. D6:1! | C6:.5 B5:.5 C6:1 A5:1. | E5:1. A5:1. C6:1! | B5:1 G#5:1 E5:1 | D6:1! B5:1 G#5:1 | A5:1 E5:1 C5:1 | A5:1! r:2", 3)
    t = tune("C5:2 F5:1 | A5:2! F5:1 | G5:2 E5:1 | C5:3 | B4:2 D5:1 | G5:2! F5:1 | E5:3 | E5:2 r:1 | A5:2! F5:1 | C5:2 A5:1 | G5:2 E5:1 | C5:2 E5:1 | G#4:1 B4:1 E5:1 | G#5:2! E5:1 | A5:3! | r:1 E5:1! E5:1!", 3)
    b.add("xylo", dr.xylophone, put((0, 0, a), (48, 0, a), (144, 0, a)), -20, .25, {"club": -12}, "bed"); b.add("clarinet", wi.clarinet, put((48, 0, a), (144, 0, a)), -19, -.15, {"club": -12}, "beat", late=-.015)
    b.add("trumpet", wi.trumpet, put((96, 0, t), (192, 0, t)), -18, .1, {"club": -11}, "beat", late=-.02, breath=.4); b.add("violins", st.section, put((192, 0, t)), -22, 0, {"hall": -9}, "heat")
    b.add("oom", wi.tuba, low(P, [(0, .8, "R", .1, ".")], 33, 3), -20, 0, {"club": -14}, "bed", late=-.015); b.add("pah", wi.accordion, chop(P, [(1, .4, 0, "."), (2, .4, -.05, ".")], 57, 3), -23, .3, {"club": -14})
    b.add("stabs", wi.horns, on(chop(P, [(0, .5, .2, "!")], 52, 3), [(k, k + 1) for k in range(16, 80, 2)]), -24, -.2, {"club": -11}, "heat", late=-.02)
    b.add("organ", wi.organ, on(pad_(P, 57, 3, .5), [(32, 48), (64, 80)]), -27, 0, {"hall": -9}, "heat"); b.drums(many(dr.waltz, [(0, 80)], 3, v=.65), {"kick": -21, "brush": -27, "tambourine": -32}, "bed")
    b.add("snare", dr.snare, [(k * 3 + x, [60], .2, v, "") for k in range(32, 80) for x, v in ((1, .55), (2, .65))], -27, .1, {"club": -13}, "heat"); b.add("crash", dr.crash, [(k * 3.0, [60], 3, .7, "") for k in (32, 48, 64)], -30, -.3, {"club": -14}, "heat")
    b.add("taiko", dr.taiko, [(k * 3.0, [33], .8, .8, "") for k in range(16, 80)], -23, 0, {"hall": -13}, "beat")
    return b
SONGS = {f.__name__: f for f in (home_at_last, lantern_evening, market_morning, bean_stampede, hold_the_fence, tin_can_boogie, the_big_one, jesters_waltz)}
def make(n):
    import time
    from scipy.io import wavfile
    t = time.time(); b = SONGS[n](); s = b.song.mix(); full = sum(s.values()); os.makedirs(OUT, exist_ok=True)
    for k, x in [("", full)] + [("_" + k, x) for k, x in s.items()]: wavfile.write(os.path.join(OUT, n + k + ".wav"), R, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    return "%-16s %5.1f s  %.1f LUFS peak %.1f  made in %.0f s" % (n, len(full) / R, loud(full), dbfs(full), time.time() - t)
if __name__ == "__main__":
    want = sys.argv[1:] or list(SONGS)
    with ProcessPoolExecutor(min(4, len(want))) as ex:
        for f in [ex.submit(make, n) for n in want]:
            try: print(f.result(), flush=True)
            except Exception as e: import traceback; traceback.print_exception(e)
