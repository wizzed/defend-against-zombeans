"""The Siren: five machines that sing one song, and everything else the tower, the alarms and the enemy gate have to say.

    python tools/sound/make/siren.py [filter]        siren_t = the five stems, dread_, siren_explode, ...

90 BPM, D minor, 24 bars = three verses over Dm Dm Bb Bb Gm Gm A A. Every stem has its register and its place in the bar:
  beat         1    .    2    .    3    .    4    .
  t1 crank     swell------         swell------          117-294 Hz   a hand-cranked chopper disc, pawl ticks while it coasts
  t2 wail      rise------peak------fall------           277-466 Hz   two rotors on one shaft, 10 and 12 ports: always a minor third
  t3 foghorn                       BOOOOH-uhh           49-147 Hz    slotted piston, the pitch drops when the valve shuts: the grunt
  t4 horns          HONK honk           HONK            220-590 Hz   reed air horns and a klaxon (ah-OO-gah)
  t5 boiler    LUB  dub                 DUB             29-58 Hz     a beaten boiler, its huge pipe, steam
Verse 1 states it. In verse 2 the crank plays with it, the wail takes two bars per breath, the horns sing the bean motif and a second foghorn
answers from far away; bar 16 nearly stops. In verse 3 the wail plays hi-lo, the foghorn sings the motif, the horns stab, and bars 23 and 24 climb home.

How a siren works: a disc with holes opens and shuts an air stream. What you hear is how fast the flow changes, so: the open area over one turn as a table
(ports never quite equal, which gives the purr of the shaft under the note), differentiated, read at the angle of the shaft; turbulence only while a port
is open; the housing and the horn as fixed resonances the note slides through; loudness and brightness follow the effort."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from desk import *
from score import midi
from instruments import struck as S, winds as W
BEAT = 32000; BAR = 4 * BEAT; BARS = 24; LEN = BAR * BARS; B = BEAT / R

# ================================================================ parts of machines
def warm(x, drive=1.5, bias=.12, low=30): """The tube of the studio without the slow shove that uneven clipping leaves behind."""; return hp(tube(x, drive, bias), low, 2)
@njit(cache=True)
def _read(tab, ph):
    n = len(tab); y = np.empty(len(ph))
    for i in range(len(ph)): x = (ph[i] - np.floor(ph[i])) * n; j = int(x); u = x - j; a = tab[j % n]; y[i] = a + (tab[(j + 1) % n] - a) * u
    return y
def disc(n, width=.45, edge=.16, uneven=.05, seed=1):
    """A chopper with n ports: (sound table, open-area table) over one turn. width of the opening, edge = how slowly it opens (soft), both in parts of a port."""
    g = rng(seed); M = 1024; t = np.arange(n * M) / M; a = np.zeros(n * M)
    for i in range(n):
        u = (t - i - .5 - g.normal(0, uneven * .12) + n / 2) % n - n / 2; w = width * (1 + g.normal(0, uneven)); a += (1 + g.normal(0, uneven)) * .5 * (np.tanh((u + w / 2) / (edge * .4)) - np.tanh((u - w / 2) / (edge * .4)))
    d = np.roll(a, -1) - np.roll(a, 1); s = .75 * d / d.std() + .5 * (a - a.mean()) / a.std(); return s / s.std(), a / a.max()
def turn(f, loop=False):
    """Frequency curve to angle in turns. For loops the last turn is completed, so the machine meets itself."""
    p = np.cumsum(f) / R; return p * (np.round(p[-1]) / p[-1]) if loop else p
@njit(cache=True)
def _inertia(target, up, down, x0):
    y = np.empty(len(target)); x = x0
    for i in range(len(y)): x += (target[i] - x) / ((up[i] if target[i] > x else down[i]) * 48000.0); y[i] = x
    return y
def inertia(target, up, down, loop=False, x0=None):
    n = len(target); u = np.broadcast_to(np.asarray(up, float), (n,)).copy(); d = np.broadcast_to(np.asarray(down, float), (n,)).copy(); t = np.asarray(target, float).copy(); x = t[0] if x0 is None else x0
    if loop: x = _inertia(t[-R * 6:], u[-R * 6:], d[-R * 6:], x)[-1]
    return _inertia(t, u, d, x)
def glide(points, n, unit=BEAT):
    """Points (beat, value) joined by soft S-curves: wheels and valves never turn corners."""
    t, v = (np.array(q, float) for q in zip(*points)); x = np.arange(n) / unit; i = np.clip(np.searchsorted(t, x, "right") - 1, 0, len(t) - 2); u = np.clip((x - t[i]) / np.maximum(t[i + 1] - t[i], 1e-9), 0, 1); return v[i] + (v[i + 1] - v[i]) * u * u * (3 - 2 * u)
def air(n, g, lo, hi, o=1): return bp(pink(n / R + .001, g)[:n], lo, hi, o)
def throat(x, peaks):
    for f, db, q in peaks: x = eq(x, "peak", f, db, q)
    return x
def ringed(fn, x, pre=4.0): p = int(pre * R); return fn(np.concatenate([x[-p:], x]))[p:p + len(x)]   # any effect on a loop, already warm at bar 1
def fold(x, n=LEN): return x[:n] + pad(x[n:], n)
def outdoors(x, echoes=((.333, -17, 1500), (.79, -22, 900)), wall=.10, valley=.05):
    """A little open country: the houses around, two hillsides, each darker than the last. Keeps mono. Rings past the end."""
    n = len(x) + int(1.6 * R); y = pad(x, n)
    for t, db, f in echoes: i = int(t * R); e = lp(x, f, 1)[:n - i]; y[i:i + len(e)] += e * amp(db)
    if wall: y += pad(mono(wet(x, "porch")), n) * wall
    if valley: y += pad(lp(mono(wet(x, "hall")), 1800, 1), n) * valley
    return y
_shell = {}
def metal(f, d, g, n=22, t60=.5, bright=.5, ms=1.0, slope=.8, name=None):
    """A piece of sheet iron or pipe: plate modes crowd together upwards, highs die first. name keeps the same piece for every blow."""
    q = rng(name) if name is not None else g; k = np.arange(1, n + 1); fr = f * (1 + (k - 1) * .47 + q.uniform(-.2, .2, n) * (k > 1)); a = q.uniform(.4, 1, n) * q.choice([-1, 1], n) * k ** -(1.3 - bright) * g.uniform(.6, 1.3, n)
    return modal(mallet(ms, .3, g), fr * g.uniform(.997, 1.003), t60 * (f / fr) ** slope, a, d)
def tick(g, f=1500, d=.05): return modal(mallet(.35, .3, g), f * np.array([1, 1.52, 2.31, 3.4]) * g.uniform(.985, 1.015), [.03, .022, .014, .008], [1, .7, .35, .15], d)
def clunk(g, f=170, d=.5, v=1.0):
    """A big lever falling into its notch: the plate it is bolted to, the bar, the scrape."""
    x = layer((0, modal(mallet(2.2, .4, g), f * np.array([1, 1.58, 2.24, 2.9, 4.1]) * g.uniform(.98, 1.02), [.12, .1, .07, .05, .03], [1, .8, .6, .4, .25], d)), (.001, metal(f * 3.1, d, g, 14, .16, .4), .5), (0, lp(white(.03, g), 2200) * perc(.03, .001, .02), .5)); return x * v

def steam(d, g, lo=500, hi=5000, rough=.35):
    """A jet from a valve: broad, breathing, spitting drops. Loudness is up to you."""
    x = air(int(round(d * R)), g, lo, hi); e = 1 + wander(d, 9, g, rough) + wander(d, 38, g, rough * .7); return x * np.maximum(.1, e) / .2
def slips(pts, d, g, wild=.25):
    """Stick-slip: catches and lets go. pts: (seconds, jumps per second). A long wait makes a hard jump."""
    n = int(round(d * R)); y = np.zeros(n); t = .0
    while t < d:
        r = np.interp(t, *zip(*pts)); w = max(.0008, g.normal(1, wild)) / r; t += w; i = int(t * R)
        if i < n: y[i] = min(2.5, w * r) * g.uniform(.6, 1)
    return y
def creak(pts, d, g, f=170, wood=1.0):
    """A hinge as tall as a house, screaming slowly in its timber."""
    q = rng(int(f)); k = 30; fr = np.sort(np.concatenate([f * np.array([1, 1.62, 2.1]), q.uniform(f * 2.2, f * 14, k)])); x = fftconvolve(slips(pts, d, g), mallet(.7, .4, g))[:int(round(d * R))]
    return modal(x, fr, .13 * wood * (f / fr) ** .45 + .012, np.concatenate([[1, .9, .8], q.choice([-1, 1], k) * q.uniform(.25, .8, k) * (fr[3:] / f) ** -.35]), d)
def blast(d, g, size=1.0, bright=6000, f0=95, dirt=1.0):
    """An explosion: the shock (a push and the suck after it), the fireball (noise that gets darker as it grows), the ground, the roar that rolls away."""
    n = int(round(d * R)); t = T(d); u = t / (.007 * size); shock = (1 - u) * np.exp(-u * 1.1); shock[0] = 0
    a = svf(white(d, g)[:n], np.maximum(150, bright * np.exp(-t / (.07 * size)) + 420 * np.exp(-t / (.6 * size))), .6) * (np.exp(-t / (.12 * size)) + .35 * np.exp(-t / (.55 * size))) * 3.2
    f = 34 + f0 * np.exp(-t / .045); gr = np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t / (.28 * size)); b = modal(mallet(5, .3, g), [118, 163, 211, 287, 346], np.array([.5, .42, .36, .28, .22]) * size, [1, .9, .8, .6, .4], d)
    roll = lp(pink(d, g)[:n], 420, 2) * np.maximum(0, .5 + wander(d, 7, g, .8)) * np.minimum(1, t / .15) * np.exp(-t / (.8 * size)) * 1.6
    return warm(shock * 1.5 + a + gr * .85 + b * 1.1 + roll * dirt, 1.7)
def debris(d, g, count, spread=.6, lo=220, hi=900, start=.15):
    """Sheet, pipe and bolts come down again: each piece bounces, quicker and quicker."""
    x = np.zeros(int((d + 1) * R))
    for _ in range(count):
        f = np.exp(g.uniform(np.log(lo), np.log(hi))); t = start + abs(g.normal(0, spread)); w = g.uniform(.12, .3); a = g.uniform(.25, 1) * (lo / f) ** .3; nm = int(g.integers(1 << 30))
        while w > .025 and t < d - .1: y = metal(f, .5, g, 16, g.uniform(.15, .5), .55, g.uniform(.5, 1.4), name=nm); i = int(t * R); y = y[:len(x) - i]; x[i:i + len(y)] += y * a; t += w; w *= g.uniform(.5, .68); a *= .55
    return x[:int(round(d * R))]
def room1(x, name, mix, tail=True): """One room, kept mono."""; return mono(inroom(x, name, mix, tail))
def norm(x, p=1.0): return x * p / (np.abs(x).max() + 1e-12)
def rotor(f, tab, g, effort, res, wind=.12, dark=(500, 2000), top=3400, ph=None, loop=False):
    """The whole machine. f: note in Hz (curve), effort 0..1 (curve)."""
    n = len(f); sound, area = tab; p = turn(f / (len(sound) // 1024), loop) if ph is None else ph; x = _read(sound, p); a = _read(area, p)
    x = svf(x, dark[0] + dark[1] * effort, .6) * effort; w = air(n, g, 350, 3800) / .2 * (.25 + a) * effort ** 1.4 * wind; return lp(throat(hp(warm(x * .45 + w, 1.6, .15), 85, 2), res), top, 2) * np.clip(effort, 0, 1.3) ** .5

# ================================================================ the five stems
def stage(): return np.zeros(LEN + 6 * R)
def put(buf, x, beat, gain=1.0): i = int(round(beat * BEAT)) % LEN; j = min(len(buf), i + len(x)); buf[i:j] += x[:j - i] * gain
CEIL = dict(siren_t1=-5, siren_t2=-4.5, siren_t3=-3, siren_t4=-4, siren_t5=-1.6)   # five together must leave the game some headroom
def finish(name, x):
    """To the mark the game expects: gentle glue, peaks held under CEIL, still a perfect ring."""
    want = TARGETS[name]["lufs"]; x = ringed(lambda y: hp(y, 27, 2), x); x = x * amp(-18 - loud(x)); x = ringed(lambda y: comp(y, -14, 1.5, .02, .3), x)
    for _ in range(5): x = x * amp(want - loud(x)); x = ringed(lambda y: limit(y, CEIL[name], .004, .12), x)
    assert len(x) == LEN and np.isfinite(x).all(); return save_long(name, x)

V1, V2, V3 = 0, 32, 64
CRANK = ("D3 A3 D3 F3 Bb2 F3 Bb2 D3 G3 D3 G3 Bb3 A3 E3 A3 C#3  F3 A3 A3 D3 Bb3 F3 D3 F3 Bb3 G3 D3 G3 E3 A3 A3 A2  D3 D4 A3 F3 D4 Bb3 F3 Bb3 G3 D4 Bb3 G3 A3 C#4 E3 A3").split()
def t1():
    """A hand, a crank, gears, a disc with ten holes. The arm pushes hardest on its way down (3 turns a second, eighth notes); when the hand rests, the pawl ticks and the disc coasts."""
    g = rng(11); n = LEN; tgt = np.zeros(n); up = np.full(n, .115); dn = np.full(n, .09); push = np.zeros(n); buf = stage()
    ms = [midi(q) for q in CRANK]
    one = [.92, .86, .95, 1, .84, .98, .9, .88, .86, .8, .9, .92, .82, .94, .86, .8, .95, 1, .9, 1.02, .92, 1.05, .98, 1.06]   # beat 1 always speaks: the light rings ride on it
    two = [.62, .84, .5, 0, .74, .46, .9, 0, .5, .72, .42, 0, .78, .48, .66, 0, .88, .56, .94, 0, .6, .96, .72, .9]          # beat 3 is an answer, large or small; 0: none
    i = 0
    while i < 48:
        bar = i // 2; m = ms[i]; long = bar in (3, 11, 19); rest = bar in (7, 15); size = 4 if long or rest else 2; v = (two if i % 2 else one)[bar] * g.uniform(.97, 1.03); a = i * 2 * BEAT; end = a + size * BEAT
        ln = 3.3 if long else 1.5 if rest else g.uniform(1.2, 1.36) if v > .7 else g.uniform(.8, 1.0)
        if bar == 23 and i % 2: ln = 1.22   # let go in time: the song starts again on a clear beat 1
        e = a + int(ln * BEAT); nx = ms[(i + size // 2) % 48]; tgt[a:e] = m + .12 + g.normal(0, .04); tgt[e:end] = min(m, nx) - (12 if rest else 7.5); dn[e:end] = .9 if rest else .30; push[a:e] = v
        if long: push[a:e] *= np.interp(np.arange(e - a) / (e - a), [0, .2, .45, .8, 1], [1, .86, .9, 1.08, .95])      # one breath: leans in, holds, leans harder
        if i % 2 and bar in (16, 18, 21, 22): k = a + int(.86 * BEAT); push[k - int(.2 * BEAT):k] *= .25; tgt[k - int(.2 * BEAT):k] -= .6   # a second heave
        put(buf, clunk(g, 240 + 25 * (i % 2), .25), i * 2 + g.normal(0, .008), .10 * v)      # the handle takes up its slack
        q = i * 2 + np.ceil((ln + .12) * 4) / 4; j = 0
        while q < i * 2 + size - .01: put(buf, tick(g, [1150, 1320][j % 2]), q + g.normal(0, .012), .26 * max(v, .6) * (.93 if rest else .8) ** j); j += 1; q += .25 if not rest or j < 5 else .5   # the pawl, slowing down when the hand rests
        i += size // 2
    st = inertia(tgt, up, dn, True); t = np.arange(n) / BEAT; arm = 2 * np.pi * (2 * t + .05 * np.sin(2 * np.pi * t / 7.3)); down = (.5 + .5 * np.cos(arm - .7)) ** 1.6
    eff = inertia(push * (.60 + .62 * down), .055, .28, True); st = st + (.34 * down - .16) * np.clip(eff * 1.4, 0, 1) + ringed(lambda y: lp(y, 14, 1), g.normal(0, 1, n)) * 1.6; eff *= 1 + ringed(lambda y: lp(y, 9, 1), g.normal(0, 1, n)) * 3
    f = hz(st); eff = np.clip(eff, 0.02, 1.2); x = rotor(f, disc(10, .42, .09, .07, 5), g, eff ** 1.5, [(215, 4, 1.2), (455, 5, 1.5), (930, 5, 1.8), (1600, 3, 1.5), (3200, -5, .8)], .16, (500, 2900), 3300, loop=True)
    buf[:n] += x * np.clip(f / 200, .5, 1.25) ** .7; return fold(outdoors(buf, ((.333, -20, 1300),), .16, .04))

def t2():
    """Two rotors on one shaft in a horn that slowly turns its head; a heavy motor, so the note always arrives late and leaves late. Dampers can shut either rotor: hi-lo in verse 3."""
    g = rng(22); D, G_, E, C = 62, 67, 64, 61; p = []; a = []; n = LEN
    for i, m in enumerate((D, D, D, G_, G_, D, E, C)):                                       # verse 1: a breath a bar
        b = i * 4; p += [(b, m - 10), (b + 1.35, m - .1), (b + 1.8, m + .08), (b + 2.55, m), (b + 3.97, [D, D, G_, G_, D, E, C, D][i] - 10)]; k = (.8, .9, .9, 1.1, 1.05, .85, 1, .85)[i]
        a += [(b, .03), (b + .7, .3 * k), (b + 1.6, .95 * k), (b + 2.3, k), (b + 2.9, .7 * k), (b + 3.95, .03)]
    for i, (m, m2) in enumerate(((D, D), (D, G_), (G_, D), (E, C))):                         # verse 2: a breath takes two bars, and grows inside
        b = V2 + i * 8; w = [(b + 3.2 + q * .5, m + (.0 if q % 2 else -.55)) for q in range(1, 4)] if i in (0, 2) else [(b + 4.0, m)]
        p += [(b, m - 12), (b + 1.9, m - 1), (b + 2.6, m)] + w + [(b + 5.1, m2), (b + 6.0, m2 + .06)] + ([(b + 7.97, [D, G_, E][i] - 12)] if i < 3 else [(b + 6.4, m2 - 1), (b + 7.97, D - 14)]); k = (.8, .95, 1, .8)[i]
        a += [(b, .02), (b + 1.2, .22 * k), (b + 2.6, .7 * k), (b + 4.0, .8 * k), (b + 5.3, 1.05 * k), (b + 6.2, .6 * k)] + ([(b + 7.9, .02)] if i < 3 else [(b + 6.6, .12), (b + 7.2, .0), (b + 7.9, .0)])
    lo, hi = [(0, 1), (V3 - .1, 1)], [(0, 1), (V3 - .1, 1)]; clacks = []
    for i, m in enumerate((D, G_, G_, E)):                                                   # verse 3: hi-lo, hi-lo, then both let go
        b = V3 + i * 8; p += [(b, m - 5), (b + .45, m), (b + 4, m)] if i != 3 else [(b, m - 4), (b + .4, m), (b + 3.6, m), (b + 4.3, C), (b + 5, C)]; q = C if i == 3 else m
        p += [(b + 4.35, q - 3.5), (b + 5.3, q), (b + 6.6, q + .05), (b + 7.97, [G_, G_, E, D][i] - (10 if i == 3 else 6))]; step = .5 if i == 3 else 1.0; b0 = b; j = 0
        a += [(b, .1), (b + .25, .7), (b + 3.7, .75 + .1 * (i == 3)), (b + 4.1, .25), (b + 5.4, 1.05), (b + 6.6, 1.0), (b + 7.6, .25), (b + 7.97, .04)]
        while b0 < b + 3.99:
            L, H = (1, .04) if j % 2 == 0 else (.04, 1); lo += [(b0 + .05, L), (b0 + step - .04, L)]; hi += [(b0 + .05, H), (b0 + step - .04, H)]; clacks.append(b0); b0 += step; j += 1
            for q in (lo, hi): q.append((b0 - .02, .25))
        lo += [(b + 4.1, 1), (b + 7.9, 1)]; hi += [(b + 4.1, 1), (b + 7.9, 1)]
    p = sorted(p, key=lambda q: q[0]) + [(96, D - 10)]; a += [(96, .03)]; st = inertia(glide(p, n), .05, .05, True) + ringed(lambda y: lp(y, 3, 1), g.normal(0, 1, n)) * 1.5
    st += .07 * np.sin(2 * np.pi * 5.1 * np.arange(n) / R); e = np.clip(glide(a, n), 0, 1.2); f = hz(st); p10 = turn(f / 10, True); head = np.cos(2 * np.pi * 9 * np.arange(n) / n - 1.0); eff = np.clip(e * (1 + .16 * head), 0, 1.2) ** 1.25
    res = [(330, 1, 1.2), (700, 5, 1.4), (1150, 6, 1.5), (1750, 4, 1.5), (3300, -6, .8)]; gate = [ringed(lambda y: lp(y, 25, 1), glide(q + [(96, 1)], n)) for q in (lo, hi)]
    x = rotor(f, disc(10, .4, .10, .05, 7), g, eff * gate[0], res, .10, (420, 2900), 3000, p10) + .8 * rotor(f, disc(12, .4, .11, .05, 8), g, eff * gate[1], res, .10, (420, 2700), 3000, p10)
    hum = _read(disc(6, .5, .5, .1, 9)[0], turn(np.full(n, 9.75) * (.6 + .4 * f / 350), True)); x += lp(hum, 420) * .035 * np.sqrt(eff); buf = stage(); buf[:n] = x   # the motor itself
    for b in clacks: put(buf, clunk(g, 210, .2), b, .09)
    return fold(outdoors(buf, ((.5, -13, 1500), (1.0, -19, 900)), .10, .09))

def diaphone(m, grunt, hold, gr, v, g, far=False):
    """Compressed air shakes a slotted piston: a hiss, the note speaks, and when the valve shuts the pressure falls, the piston slows and the horn grunts, lower and louder."""
    d = hold + gr + .5; n = int(round(d * R)); c = .03; drp = min(5, m - grunt) if grunt < m else 0; t = [0, c, c + .07, hold - .02, hold + .075, hold + gr * .7, hold + gr, d]; s = [m - 2.4, m - 1.6, m, m + .1, grunt, grunt - .15, grunt - 2.5, grunt - 6]
    st = inertia(np.interp(T(d), t, s), .012, .018) + wander(d, 5, g, .08)[:n]; e = np.interp(T(d), [0, c, c + .05, .3, hold - .02, hold + .035, hold + .1, hold + gr * .6, hold + gr, hold + gr + .12], [0, .15, .85, .95, 1, .42, 1.12, 0.85, .3, 0]) if gr > .05 else np.interp(T(d), [0, c, c + .04, hold, hold + .09], [0, .15, 1, .9, 0])
    f = hz(st); tab = disc(2, .36, .07, .10, 3); ph = turn(f / 2); x = _read(tab[0], ph); ar = _read(tab[1], ph); inG = np.clip((T(d) - hold) / .06, 0, 1) if gr > .05 else 0
    x *= e * (1 + inG * .38 * np.sin(2 * np.pi * ph * 1 + 1)); x = svf(x, 300 + 1900 * np.clip(e * v, 0, 1.1), .6) + air(n, g, 180, 1600) / .2 * (.2 + ar) * e * .16; h = air(n, g, 700, 3500) / .2 * np.interp(T(d), [0, .012, .09, hold, hold + .1, hold + gr + .05, d], [0, .10, .02, .01, .02, .06, 0]) * v
    x = throat(warm(x * .55, 2.0, .2), [(88, 2, 1), (175, 4, 1.3), (300, 5, 1.6), (520, 5, 1.8), (860, 3, 2), (2400, -6, .7)]); x = lp(x, 1900, 2) + h
    return fade(lp(x, 480, 2) if far else x, .004, .05) * v ** 1.6
def t3():
    g = rng(33); buf = stage(); N = lambda q: midi(q)
    ev = [("A2 D2 1.25 .8 .9", 2), ("D2 A1 1.3 .75 .75", 6), ("F2 Bb1 1.2 .85 .95", 10), ("Bb2 F2 1.0 .7 .7", 14), ("G2 D2 1.3 .8 .95", 18), ("D2 G1 1.2 .9 .9", 22), ("A2 E2 1.1 .6 .8", 26), ("E2 A1 1.35 1.0 1", 30),
          ("A2 D2 1.7 .9 .8", 34), ("D2 D2 .7 0 .5", 38), ("Bb2 F2 1.6 .9 .85", 42), ("F2 Bb1 .8 .7 .6", 46), ("G2 G1 1.7 1.0 .9", 50), ("Bb2 G2 .8 .6 .62", 54), ("E2 A1 1.6 1.1 .85", 58), ("A1 A1 .9 0 .3", 62),
          ("A1 A1 .4 0 .85", 66), ("D2 D2 .42 0 .9", 66.5), ("F2 F2 1.38 0 1", 67), ("E2 E2 .44 0 .85", 68.5), ("D2 A1 .55 .35 .95", 69), ("A2 D2 .9 .8 .85", 70),
          ("F2 F2 .4 0 .85", 74), ("Bb2 Bb2 .42 0 .9", 74.5), ("D3 D3 1.38 0 .9", 75), ("C3 C3 .44 0 .8", 76.5), ("Bb2 F2 .55 .35 .9", 77), ("F2 Bb1 .9 .8 .9", 78),
          ("G2 D2 1.2 .8 1", 82), ("Bb2 G2 .5 .45 .85", 86), ("D2 G1 .75 .9 1", 87), ("A1 A1 .4 0 .8", 90), ("A1 A1 .4 0 .9", 90.5), ("A2 E2 .9 .6 1", 91), ("E2 A1 .95 .85 1.05", 94)]
    for s, b in ev: a, c, h, gr, v = s.split(); put(buf, diaphone(N(a), N(c), float(h) * B, float(gr) * B, float(v), g), b)
    for a, c, b in (("D3", "A2", 36), ("F3", "D3", 44), ("D3", "Bb2", 52), ("C#3", "A2", 60)): put(buf, diaphone(N(a), N(c), 1.2 * B, .6 * B, .7, g, True), b + .06, .30)   # somebody across the valley answers
    return fold(outdoors(buf, ((.5, -14, 900), (1.167, -19, 600)), .08, .10))

def reed(m, d, v, g, unit=0):
    """One truck horn: a brass reed beats shut once a cycle. It blows flat, jumps up to its note, and sags when the air goes."""
    n = int(round((d + .16) * R)); t = T(d + .16)[:n]; off = [.03, -.04, .05, -.02][unit % 4]; st = m + off - 1.1 * np.exp(-t / .016) + wander(d + .16, 7, g, .06)[:n] - np.clip((t - d) / .1, 0, 1) * 2.2; e = np.minimum(1, t / .014) * (1 + .22 * np.exp(-t / .05)) * np.where(t < d, 1, np.exp(-(t - d) / .028)) * v
    ph = turn(hz(st) * (1 + lp(g.normal(0, 1, n), 60, 1) * .03)); s, a = disc(1, .3, .11, 0, 40 + unit); x = _read(s, ph) * (1 + lp(g.normal(0, 1, n), 40, 1) * .8); x = svf(x, 700 + 1900 * np.clip(e, 0, 1), .7) * e + air(n, g, 600, 4000) / .2 * _read(a, ph) * e * .10
    u = [1, 1.06, .95, 1.12][unit % 4]; return fade(v ** .8 * throat(warm(x * .5, 1.8, .2), [(330 * u, 3, 1), (690 * u, 6, 1.8), (1280 * u, 4, 2), (3300, -7, .7)]), .001, .02)
def chordhorn(ms, d, v, g): return layer(*[(abs(g.normal(0, .007)), reed(m, d * g.uniform(.96, 1.04), v * g.uniform(.9, 1.05), g, i), 1 / len(ms) ** .6) for i, m in enumerate(ms)])
def klaxon(pts, d, v, g):
    """A motor turns a toothed wheel against a stud on a steel skin: ah-OO-gah is the motor running up and down. pts: (seconds, note)."""
    n = int(round(d * R)); f = hz(np.interp(T(d), *zip(*pts))) * (1 + wander(d, 9, g, .011)[:n]); f = inertia(f, .018, .03); top = f.max(); ph = turn(f / 11); s, a = disc(11, .2, .12, .16, 77); e = (f / top) ** 1.15 * np.interp(T(d), [0, .012, d - .10, d], [0, 1, .8, 0]) * v
    x = _read(s, ph); skin = modal(x * e * .06, [365, 585, 905, 1290, 1830, 2450], [.02, .02, .016, .012, .008, .005], [.5, 1, .8, .55, .3, .15], d); x = warm(x * e * .28 + skin, 2.2, .3, 130); o = np.clip((f / top - .55) / .45, 0, 1)   # a small horn says ah when slow, oo when fast
    ah = lp(throat(x, [(760, 7, 2), (1180, 5, 2)]), 2400); oo = lp(throat(x, [(390, 6, 1.6), (850, 3, 2)]), 1350); return fade(ah * (1 - o * .8) + oo * o * 1.15 + metal(520, d, g, 10, .12, .4, name=6) * .10 * v, .002, .03) * .66 * v ** .6
def ooga(top, d, v, g): return klaxon([(0, top - 14), (.07 * d, top - 7.6), (.27 * d, top - 7), (.36 * d, top), (.66 * d, top + .25), (.76 * d, top - 7), (.9 * d, top - 7.6), (d, top - 15)], d, v, g)
def t4():
    g = rng(44); buf = stage(); N = lambda s: [midi(q) for q in s.split("+")]
    def honk(s, b, d, v): put(buf, chordhorn(N(s), d * B, v, g), b + g.normal(0, .008))
    for i, (s, k) in enumerate((("A3+D4", 0), ("F4", 1), ("Bb3+F4", 0), ("F4", 1), ("Bb3+G4", 0), ("G4", 1), ("A3+E4", 0), ("A4", 2))):          # verse 1: question, ah-OO-gah
        b = i * 4
        if k == 0: honk(s, b + 1, .42, .9); honk(s, b + 1.5, .24, .6); honk(s, b + 3, .6, .85)
        elif k == 1: put(buf, ooga(midi(s), 2.1 * B, .95, g), b + 1)
        else: put(buf, ooga(midi("E4"), 1.2 * B, .8, g), b + 1); put(buf, ooga(midi(s), 1.3 * B, 1, g), b + 2.5)
    for b, t, low in ((V2, "A3 D4 F4 E4 D4", None), (V2 + 8, "D4 F4 Bb4 A4 F4", None), (V2 + 16, "D4 G4 Bb4 A4 G4", "Bb3 D4 G4 F4 D4"), (V2 + 24, "C#4 E4 A4 G4 E4", "A3 C#4 E4 E4 C#4")):   # verse 2: the horns know the tune
        for w, vv in ((t, .85), (low, .55)):
            if w:
                for q, at, d, v in zip(w.split(), (1, 1.5, 2, 3.5, 4), (.4, .42, 1.36, .42, .95), (.75, .8, 1, .8, .85)): honk(q, b + at, d, v * vv)
        if b < V2 + 24: put(buf, klaxon([(0, 50), (.12, 57), (.3, 55), (.42, 45)], .42, .6, g), b + 6.98); honk({V2: "D4+F4", V2 + 8: "D4+F4", V2 + 16: "D4+G4"}[b], b + 5.5, .2, .5)
    for i, s in enumerate(("A3+D4+F4", "D4", "Bb3+D4+F4", "F4", "Bb3+D4+G4", "G4", "A3+C#4+E4", "A4")):                                          # verse 3: stabs, and the klaxon laughs
        b = V3 + i * 4
        if i in (0, 2, 4): honk(s, b + 1, .3, .95); honk(s, b + 1.75, .18, .55); honk(s, b + 3, .7, 1)
        elif i in (1, 3, 5): put(buf, ooga(midi(s), 1.0 * B, .8, g), b + 1); put(buf, ooga(midi(s) + (0 if i == 1 else 3 if i == 5 else 5), 1.35 * B, 1, g), b + 2.3)
        elif i == 6:
            for j in range(6): honk(s + ("+G4" if j > 2 else ""), b + 1 + j * .5, .26 + .02 * j, .45 + .1 * j)
        else: put(buf, klaxon([(0, 50), (.2, 57), (1.0, 69), (1.32, 69.2), (1.5, 60), (1.6, 50)], 1.6, 1, g), b); honk("A3+C#4+E4+G4", b + 3, .5, 1)
    return fold(outdoors(buf, ((.333, -17, 1600), (.75, -23, 1000)), .14, .05))

def boiler(m, v, g, soft=False):
    """Someone very strong hits a very big boiler: the water in it (tuned), the shell (not), the hammer."""
    f = float(hz(m)); f = f * 2 if f < 34 else f; ms = (7 if soft else 4) * (.8 / max(v, .2)) ** .4; hit = mallet(ms, .25, g); d = 2.2; low = modal(hit, f * np.array([1, 2.0, 3.01, 4.03, 5.08, 6.2]), [.95, .8, .62, .45, .32, .22], np.array([.95, .9, .75, .55, .4, .25]) * g.uniform(.85, 1.15, 6), d)
    q = rng(515); k = 26; fr = np.sort(q.uniform(170, 1500, k)); shell = modal(mallet(1.6, .3, g), fr * g.uniform(.996, 1.004), .55 * (170 / fr) ** .7, q.choice([-1, 1], k) * q.uniform(.4, 1, k) * (fr / 170) ** -.75 * g.uniform(.6, 1.3, k), d); scale = lp(white(.05, g), 900) * perc(.05, .002, .05)
    return fade(warm((low * .75 + shell * (.10 if soft else .30) * v ** .5 + pad(scale, len(low)) * .5) * v ** .4, 1.7, .15), .0008, .1) * v ** 1.1
def pipe(m, d, v, g, open_=1.0):
    """A pipe as wide as a cellar, blown by steam: it shudders awake. Its overtones carry it on small speakers."""
    n = int(round((d + .5) * R)); t = T(d + .5)[:n]; f = hz(m) * 2 ** ((-1.0 * np.exp(-t / .12) + wander(d + .5, 3, g, .09)[:n]) / 12); e = np.minimum(1, t / .16) ** 1.5 * np.where(t < d, 1, np.exp(-(t - d) / .13)) * (1 + wander(d + .5, 6, g, .18)[:n]); s, a = disc(1, .22, .07, 0, 9); ph = turn(f); sh = np.sin(np.pi * np.clip(t / d, 0, 1)) ** .8
    x = _read(s, ph) * e; x = svf(x, 200 + 900 * open_ * sh * e, .8) + air(n, g, 90, 900) / .2 * (.3 + _read(a, ph)) * e * .20; return fade(lp(throat(warm(x * .5, 1.8, .2), [(150, 4, 1.2), (270, 5, 1.6), (430, 4, 2)]), 1300, 1) * v * -.62, .01, .1)
def chuff(d, v, g, lo=260, hi=2600): return steam(d + .1, g, lo, hi, .4) * np.interp(T(d + .1), [0, .012, .05, d, d + .1], [0, 1, .6, .12, 0]) * v
def t5():
    g = rng(55); buf = stage(); roots = [26, 26, 34, 34, 31, 31, 33, 33]
    for i in range(24):
        b = i * 4; m = roots[i % 8]; vs = i // 8; k = i % 8; w = [.9, .72, .95, .7, 1, .78, .95, .85, .7, .6, .74, .62, .8, .7, .85, .6, .92, .85, .95, .88, 1, .92, .9, 1.05][i]
        if vs == 0:
            for at, v in ((0, 1), (.75, .5), (2.5, .75)): put(buf, boiler(m, v * w, g), b + at)
            put(buf, pipe(m, 1.5 * B, .55 * w, g, .8), b + .05); put(buf, chuff(.30, .10, g), b + 3.5)
            if k % 2: put(buf, metal(410, .6, g, 18, .35, .3, 1.5, name=41), b + 3.0, .10); put(buf, pipe(m + 7 if k != 7 else m + 4, .9 * B, .35, g, .6), b + 3.0)
        elif vs == 1:                                                                         # it sleeps, breathing in eighth notes, and sings to itself
            if k == 7: put(buf, boiler(m, .6, g, True), b); put(buf, steam(1.9, g, 220, 2200) * np.interp(T(1.9), [0, .5, 1.9], [0, .13, 0]) ** 1.0, b + .9); continue
            put(buf, boiler(m, 1.1 * w, g, True), b); put(buf, boiler(m, .7 * w, g, True), b + 2.5)
            for j in range(8): put(buf, chuff(.17, [.13, .05, .085, .05, .11, .05, .085, .07][j] * (.8 + .06 * k), g, 240, 1900), b + j * .5 + g.normal(0, .008))
            if k % 2 == 0: put(buf, pipe(m, 2.5 * B, .72 * w, g, 1.1), b); put(buf, pipe(m + 12, 1.2 * B, .36 * w, g, .8), b + 4.0); put(buf, pipe([m + 15, m + 16, m + 15, m + 16][k // 2], 1.3 * B, .34 * w, g, .8), b + 5.5)
        elif k < 6:                                                                           # it wakes
            for at, v in ((0, 1), (.75, .6), (1.5, .45), (2.5, .85), (3.5, .4 if k % 2 == 0 else .7)): put(buf, boiler(m, v * w, g), b + at)
            put(buf, pipe(m, 1.3 * B, .6 * w, g, 1.3), b); put(buf, pipe(m + 7, 1.1 * B, .5 * w, g, 1.2), b + 2.4); put(buf, chuff(.4, .16, g), b + 1.0); put(buf, metal(410, .6, g, 18, .35, .35, 1.2, name=41), b + 1.0, .13)
            if k % 2: put(buf, metal(330, .6, g, 18, .4, .35, 1.2, name=33), b + 3.25, .12)
        elif k == 6:
            for j in range(8): put(buf, boiler(m, .45 + .065 * j, g), b + j * .5)
            put(buf, pipe(m, 3.8 * B, .6, g, 1.5), b); put(buf, steam(2.6, g, 260, 2400) * np.linspace(0, .10, int(2.6 * R)), b)
        else:
            for at, v in ((0, 1), (.75, .7), (1.5, .8), (2.0, .7), (2.5, 1)): put(buf, boiler(m, v, g), b + at)
            put(buf, pipe(m, 2.4 * B, .75, g, 1.6), b); put(buf, pipe(m + 7, 2.2 * B, .45, g, 1.5), b + .1); put(buf, chuff(.8, .2, g), b + 2.52)
    return fold(outdoors(buf, ((.333, -20, 700),), .12, .05))
STEMS = dict(siren_t1=t1, siren_t2=t2, siren_t3=t3, siren_t4=t4, siren_t5=t5)

# ================================================================ single shots
def slow(x, k):
    """The same thing, k times as large: slower and lower."""
    from fractions import Fraction
    q = Fraction(k).limit_denominator(12); return resample_poly(x, q.numerator, q.denominator)
def two_tone(st, eff, g, wob=0.0, top=2900):
    """Both rotors of the big siren on one pitch curve (notes, curve) and one effort curve."""
    n = len(st); f = hz(st); ph = turn(f / 10); ecc = 1 + wob * np.sin(2 * np.pi * ph); res = [(330, 2, 1.2), (700, 5, 1.4), (1150, 5, 1.5), (3300, -6, .8)]
    return (rotor(f, disc(10, .4, .10, .06, 7), g, eff * ecc, res, .14, (380, 2600), top, ph) + .8 * rotor(f, disc(12, .4, .11, .06, 8), g, eff * ecc, res, .14, (380, 2500), top, ph))
def along(d, *pts): t, v = zip(*pts); return np.interp(T(d), t, v)
def iron(f, d, g, v=1.0, name=None): """A big plate or tank wall, struck."""; return warm(metal(f, d, g, 30, .9, .6, 1.6, .7, name) * .5 * v, 1.6, .1)
def chain(d, g, rate=26, f=900):
    x = np.zeros(int(round((d + .2) * R))); t = 0.0
    while t < d: y = metal(f * g.uniform(.8, 1.5), .16, g, 9, .10, .5, .4) * g.uniform(.2, 1); i = int(t * R); y = y[:len(x) - i]; x[i:i + len(y)] += y; t += g.exponential(1 / rate) + .006
    return x
def feet(d, g, count, lo=55, hi=120):
    x = np.zeros(int(round((d + .4) * R)))
    for _ in range(count): f = g.uniform(lo, hi); y = modal(mallet(g.uniform(4, 9), .8, g), [f, f * 2.3, f * 3.9], [.09, .06, .04], [1, .8, .5], .25) + .3 * pad(lp(white(.05, g), g.uniform(500, 1300)) * perc(.05, .003, .05), int(.25 * R)); i = int(g.uniform(0, d) * R); x[i:i + len(y)] += y * g.uniform(.3, 1)
    return x

def siren_start(g, k):
    d = 3.5; st = inertia(along(d, (0, 26), (.15, 26), (1.45, 62), (2.35, 62.1), (d, 52)), .10, .20); eff = along(d, (0, 0), (.2, .12), (1.0, .55), (1.5, 1), (2.3, .95), (3.0, .3), (d, 0)); x = two_tone(st, eff, g) * .8
    a = layer((0, clunk(g, 165, .6), 1.5), (.13, clunk(g, 230, .5), 1.0), (.02, boiler(38, .7, g), .35), (.14, steam(.9, g, 350, 3500) * along(.9, (0, 0), (.02, .5), (.25, .2), (.9, 0)), .5), (.10, x), (1.34, diaphone(38, 33, .95, .5, .85, g), .55), (1.34, boiler(38, .8, g), .5))
    t = .24
    while t < 1.3: a = layer((0, a), (t, tick(g, 1050 + 500 * t), .28 * (1.4 - t))); t += 1 / (9 + 22 * t)
    return fade(room1(outdoors(a), "hall", .10)[:int(3.9 * R)], .0005, .5)
def siren_relax(g, k):
    d = 2.3; st = along(d, (0, 62), (.12, 61.8), (.8, 53), (1.6, 40), (d, 26)); eff = along(d, (0, .8), (.5, .55), (1.4, .2), (d, 0)); a = layer((0, two_tone(st, eff, g, .12, 2300) * .8), (.10, clunk(g, 200, .4), .5), (.18, lp(steam(2.0, g, 220, 3200, .2), 2600) * along(2.0, (0, 0), (.12, .34), (.7, .20), (2.0, 0))))
    t = .5; w = .055
    while t < 2.2: a = layer((0, a), (t, tick(g, 1250 - 120 * t), .22 * (1 - t / 2.8))); t += w; w *= 1.13
    a = layer((0, a), *[(1.05 + .02 * i, mono(W.accordion(m, 1.25, .45, g)) * .62) for i, m in enumerate((53, 60, 65, 69))], (2.24, clunk(g, 150, .5), .42), *[(q, metal(f, .5, g, 6, .32, .1, .5, name=70), v) for q, f, v in ((1.55, 587, .10), (1.98, 440, .12), (2.52, 587, .07))])
    return fade(room1(a, "porch", .2)[:int(3.3 * R)], .004, .6)
def siren_pulse(g, k):
    d = .62; a = g.uniform(.010, .016); e = perc(d, a, g.uniform(.42, .56)); x = lp(air(int(round(d * R)), g, 55, 700), 620 * g.uniform(.85, 1.15), 2) / .2 * e * .5; body = modal(mallet(9, .4, g), np.array([88, 143, 197, 268, 371]) * g.uniform(.92, 1.08, 5), [.22, .16, .13, .10, .07], [1, .9, .8, .5, .3], d)
    return fade(room1(x + body * .9 + pad(tick(g, 900), len(x)) * .05, "porch", .25)[:int(.8 * R)], .001, .25)
def siren_shift(g, k):
    n = [3, 2, 4][k % 3]; a = layer(*[(i * g.uniform(.036, .046), tick(g, 1180 * (1 + .06 * i), .06), .35 + .12 * i) for i in range(n)]); t = n * .042; return fade(room1(layer((0, a), (0, clunk(g, 330, .2), .25), (t, clunk(g, [190, 215, 175][k % 3], .3), .8), (t + .02, reed([62, 65, 69][k % 3], .13, .7, g, k), .30), (t + .01, steam(.2, g, 700, 4000) * perc(.2, .004, .14), .25)), "porch", .14)[:int(.55 * R)], .0004, .12)
def siren_jammed(g, k):
    d = .36; grind = fftconvolve(slips([(0, 70), (.12, 46), (d, 22)], d, g, .35), mallet(.9, .5, g))[:int(round(d * R))]; q = rng(9); teeth = modal(grind, np.sort(q.uniform(260, 2300, 20)), .05, q.uniform(.4, 1, 20) * q.choice([-1, 1], 20), d); f = along(d, (0, 150), (.08, 118), (d, 74)); stall = warm(_read(disc(6, .4, .12, .15, 4)[0], turn(f / 6)) * along(d, (0, 0), (.02, .6), (.25, .45), (d, 0)), 2.2)
    return fade(room1(layer((0, clunk(g, 185, .4), 1.0), (.05, teeth, .8), (.05, lp(throat(stall, [(420, 5, 1.5)]), 1400), .42), (.30, clunk(g, 160, .4), .95), (.31, iron(260, .4, g), .35)), "porch", .14)[:int(.68 * R)], .0004, .12)
def overrun(d, g):
    """Past the red line: the rotor climbs, its bearing knocks once a turn, seams open, the boiler hammers faster and faster."""
    st = inertia(along(d, (0, 56), (d * .3, 66), (d * .75, 75), (d, 79.5)), .05, .05); w = 7 * T(d) + 7 * T(d) ** 2 / d; st = st + along(d, (0, .1), (d, .75)) * np.sin(2 * np.pi * w); eff = along(d, (0, .3), (.25, .75), (d * .8, 1.05), (d, 1.1)); x = two_tone(st, eff, g, .3, 2300)
    p = turn(hz(st) / 60); kn = np.nonzero(np.diff(np.floor(p)))[0]; b = np.zeros(len(x)); b[kn] = g.uniform(.4, 1, len(kn)) * np.linspace(.2, 1, len(kn)) if len(kn) else 0; b = modal(fftconvolve(b, mallet(1.2, .4, g))[:len(x)], [310, 470, 720, 1090, 1630], [.03, .03, .025, .02, .012], [1, -1, .8, -.6, .3], d)
    a = layer((0, x * .9), (0, b, .5), (0, steam(d, g, 500, 4200) * along(d, (0, 0), (d * .4, .10), (d, .42)))); t = .05
    while t < d - .05: u = t / d; a = layer((0, a), (t, boiler(38 + 2 * u, .5 + .4 * u, g), .5 * (.5 + u)), (t, iron(300 + 200 * u, .4, g, name=12), .22 * u)); t += .40 - .30 * u
    return warm(a[:int(round(d * R))] * .8, 1.8, .15)
def siren_redline(g, k): return fade(room1(overrun(2.6, g), "hall", .12)[:int(3.1 * R)], .01, .45)
def wreck(d, g, size=1.5, pieces=16):
    s = 2.4; st = along(s, (0, 72), (.5, 62), (1.4, 45), (s, 24)) + along(s, (0, .3), (s, 1.4)) * np.sin(2 * np.pi * np.cumsum(along(s, (0, 13), (s, 3))) / R); dying = two_tone(st, along(s, (0, .9), (.6, .7), (s, 0)), g, .6, 1900)
    a = layer((0, blast(d, g, size, 7500, 110), 1.0), (.002, iron(118, 1.8, g), .75), (.004, iron(330, 1.0, g), .4), (0, mono(S.crash(60, 1, .8, g, ".")), .35), (.10, dying, .30), (0, steam(d, g, 260, 4200) * along(d, (0, 0), (.06, .30), (1.0, .20), (d, 0))), (0, debris(d, g, pieces, .75), .8), (0, dust(d, 260 * np.exp(-T(d) / .7) + 5, g) * .35, .8))
    w = .30; t = d - 1.45; q = 1.0   # one lid takes its time
    while w > .03 and t < d - .1: a = layer((0, a), (t, metal(410, .5, g, 14, .42, .5, .7, name=99), .32 * q)); t += w; w *= .74; q *= .86
    return a
def siren_blowout(g, k): d = 3.5; return fade(room1(warm(wreck(d, g) * .75, 1.4), "hall", .16)[:int(3.9 * R)], .0003, .6)
def siren_explode(g, k):
    d = 3.6; a = overrun(1.55, g); a[-int(.03 * R):] *= np.linspace(1, 0, int(.03 * R)); w = layer((0, wreck(d, g, 1.9, 24)), (.34, blast(1.8, g, 1.1, 3800, 80), .65), (.36, iron(165, 1.4, g), .5)); return fade(room1(warm(layer((0, a, .42), (1.60, w)) * .75, 1.4), "hall", .18)[:int(5.6 * R)], .008, .8)

def alarm_breach(g, k):
    """The wall cracks, then the fire bell and two truck horns a tritone apart. It lives at 300 to 2000 Hz."""
    crack = modal(slips([(0, 420), (.05, 160), (.16, 40)], .2, g, .6) * perc(.2, .0005, .25), np.sort(rng(3).uniform(170, 2100, 26)), .05, rng(4).uniform(.3, 1, 26) * rng(5).choice([-1, 1], 26), .4); a = [(0, crack, .8), (0, boiler(43, .9, g), .5)]
    for i in range(8): f = [880, 1174.7][i % 2] * .5; a.append((.045 + i * .15 + g.normal(0, .003), modal(mallet(.5, .2, g), f * np.array([1, 2.0, 2.41, 3.02, 4.1, 5.3]) * g.uniform(.999, 1.001), [.8, .7, .4, .4, .22, .12], np.array([.55, 1, .5, .55, .22, .1]) * g.uniform(.8, 1.15), .9), 1.25 if i % 2 == 0 else 1.05))
    for t, q in ((.045, .36), (.645, .62)): a.append((t, chordhorn([57, 63, 69], q, 1, g), .72))
    return fade(room1(layer(*a), "porch", .16)[:int(1.85 * R)], .0003, .3)
def horde_close(g, k):
    a = [(t + .002, mono(S.taiko([33, 35][k % 2], .6, v, g, "!")), .8 * v) for t, v in ((0, .75), (.22, .65), (.44, 1))] + [(t, boiler(41 + 2 * (k % 2), v, g), .35 * v) for t, v in ((0, .7), (.44, 1))]
    a += [(.36, slow(mono(W.groan([47, 45][k % 2], .85, 1, g, "!")), 1.12), .95), (.50, mono(W.groan([54, 52][k % 2], .7, .9, g, "!")), .65), (0, feet(1.5, g, 60), .30), (.62, mono(W.hey(58, .3, .7, g, "~?")), .30)]
    a = layer(*a); return fade(room1(eq(warm(a * .8, 1.5), "peak", 2700, -8, .7), "porch", .25)[:int(2.3 * R)], .0005, .5)
def miniboss_warn(g, k):
    """Three blows, two alike, the third a half step up and held. Between them nothing but the room."""
    a = []
    for i, (t, m, q, v) in enumerate(((0, 38, .30, .85), (.667, 38, .30, .9), (1.333, 39, 1.05, 1))):
        a += [(t, diaphone(m, 33 if i == 2 else m, q, .42 if i == 2 else 0, v, g), .8), (t + .012, mono(W.trombone(m + 12, q, v, g, "!")), .45), (t + .010, mono(W.trombone(m + (18 if i == 2 else 12), q, v * .9, g, "!")), .40), (t, mono(S.taiko(33, .6, v, g, "!")), .85), (t, boiler(m, v, g), .55)]
    a += [(.95, mono(S.timpani(38, .36, .5, g, "~!")), .45), (1.35, mono(S.timpani(39, 1.0, .5, g, "~")) * 1.0, .4), (1.334, iron(140, 1.6, g), .28)]; return fade(room1(warm(layer(*a) * .7, 1.5), "hall", .14)[:int(3.7 * R)], .0005, .7)
def badhorn(pts, d, g, v=1.0):
    """A cow horn, a bean, too much spit. The lips jump between partials instead of gliding, split, flutter and give up."""
    st = inertia(along(d, *pts), .006, .008) + .55 * np.sin(2 * np.pi * 5.6 * T(d) + g.uniform(0, 6)) * np.clip(T(d) / .5, 0, 1) + wander(d, 11, g, .35); n = len(st); jit = lp(g.normal(0, 1, n), 90, 1) * .28; ph = turn(hz(st) * (1 + jit * .5)); s, a = disc(1, .34, .09, 0, 61); e = along(d, (0, 0), (.012, 1), (.07, .8), (d * .75, 1), (d - .12, .7), (d, 0)); spit = 1 - .5 * np.clip(lp(np.abs(lp(g.normal(0, 1, n), 28, 1)), 60, 1) * 26 - .8, 0, 1)
    split = .5 * np.clip(wander(d, 6, g, 1.3), 0, 1) * _read(s, ph * .5); x = (_read(s, ph) + split) * e * spit; x = svf(x, 500 + 1900 * e, .8) + air(n, g, 500, 3500) / .2 * (.2 + _read(a, ph)) * e * .13; return fade(lp(throat(warm(x * .6, 2.0, .2), [(240, 4, 1.5), (560, 6, 2), (980, 5, 2.2), (1500, 3, 2), (3200, -5, .8)]), 3600), .001, .03) * v
def herald_horn(g, k):
    if k % 3 == 0: a = badhorn([(0, 47), (.04, 50), (.27, 49.8), (.275, 57.3), (.37, 57.2), (.375, 62.3), (.46, 62), (.465, 57), (.92, 56.7), (.925, 50.2), (1.0, 50), (1.2, 42)], 1.2, g)
    elif k % 3 == 1: a = layer((0, badhorn([(0, 48), (.03, 50), (.2, 50)], .2, g, .8)), (.27, badhorn([(0, 57), (.12, 57.2), (.125, 50), (.24, 50.3), (.245, 57.4), (.7, 57), (.705, 62.3), (.84, 61.4), (.845, 57), (.98, 48)], .98, g)))
    else: a = badhorn([(0, 43), (.30, 50), (.55, 50), (.555, 57), (.86, 57.4), (.865, 50), (.93, 50.2), (.935, 57), (1.08, 56.6), (1.085, 50), (1.25, 44)], 1.25, g)
    return fade(room1(a, "hall", .16)[:int(1.8 * R)], .001, .4)

def moan(m, d, g, k=1.5, v=1.0): """The hill itself, through a throat as wide as a road."""; return slow(mono(W.groan(m + 12 * np.log2(k), d / k, 1, g)), k) * v
def grindstone(pts, d, g, f=120):
    q = rng(int(f) + 7); x = fftconvolve(slips(pts, d, g, .45), mallet(1.6, .8, g))[:int(round(d * R))]; return modal(x, np.sort(np.concatenate([[f, f * 1.7, f * 2.3], q.uniform(f * 2, f * 10, 18)])), .045, np.concatenate([[1, .9, .8], q.uniform(.15, .55, 18)]), d) + lp(air(len(x), g, 90, 900), 700) / .2 * np.abs(lp(x, 25, 1)) * 6
def slam(g, v=1.0): return layer((0, blast(1.6, g, 1.0, 2600, 70), .8), (0, iron(96, 1.6, g), .8), (.004, creak([(0, 300), (.06, 60), (.2, 20)], .3, g, 140), .5), (.03, chain(.5, g, 40, 700) * along(.7, (0, .5), (.7, 0)), .35)) * v
def dread_open(g, k):
    a = layer((0, clunk(g, 105, 1.0), 1.2), (0, iron(150, 1.2, g), .5), (.02, chain(.5, g, 34), .30), (.40, clunk(g, 88, 1.0), 1.1), (.40, boiler(33, .9, g), .7), (.62, creak([(0, 14), (.8, 27), (1.6, 12), (2.3, 36), (3.1, 9)], 3.1, g, 150) * along(3.1, (0, 0), (.4, 1), (2.6, .9), (3.1, 0)), 1.0), (.75, creak([(0, 7), (1.3, 15), (2.8, 6)], 2.8, g, 92, 1.4) * along(2.8, (0, 0), (.5, 1), (2.8, .2)), 1.0),
              (.70, grindstone([(0, 60), (1.5, 110), (3.0, 45)], 3.0, g, 105) * along(3.0, (0, 0), (.5, .8), (2.4, 1), (3.0, 0)), .22), (.9, moan(33, 2.9, g, 1.6), .75), (1.4, moan(40, 2.2, g, 1.4), .35), (1.0, svf(pink(2.9, g), along(2.9, (0, 160), (2.0, 850), (2.9, 260)), 1.1, "band") * along(2.9, (0, 0), (1.9, .9), (2.9, 0)), .8), (3.72, slam(g), .85))
    return fade(room1(warm(a * .75, 1.4), "cave", .12)[:int(5.6 * R)], .0005, .9)
def dread_close(g, k):
    a = layer((0, clunk(g, 120, .6), .7), (0, creak([(0, 38), (.5, 30), (1.15, 12)], 1.15, g, 150) * along(1.15, (0, .8), (.7, 1), (1.15, .5)), .6), (0, grindstone([(0, 60), (1.1, 140)], 1.1, g, 105), .24), (.05, moan(36, 1.2, g, 1.6), .6), (1.15, slam(g), 1.25), (1.62, clunk(g, 118, .7), .8), (1.64, iron(210, .7, g), .3), (1.66, chain(.35, g, 26) * along(.55, (0, .7), (.55, 0)), .25)); return fade(room1(warm(a * .75, 1.4), "cave", .11)[:int(3.1 * R)], .0005, .7)
def dread_loop(g, k):
    d = 8.8; x = np.zeros(int(round(d * R)))
    for m, v, o in ((38, 1, .9), (38.13, .8, .9), (45, .45, .7), (26, .6, .8), (50.05, .22, .6)): s, a = disc(1, .24, .1, 0, 9); ph = turn(hz(m + wander(d, .9, g, .07))) + g.random(); y = _read(s, ph) * np.clip(.65 + wander(d, .7, g, .6), .05, 2) * v; x += svf(y, 230 + 260 * o * (1 + wander(d, .8, g, .8)), .8) * .3
    wind = svf(pink(d, g), np.exp(wander(d, .8, g, .55)) * 420, 2.2, "band") * (1 + wander(d, 1.1, g, .7)); hiss = bp(pink(d, g), 900, 2600, 1) * np.clip(wander(d, 1.6, g, 1.2), 0, 1); x = throat(x, [(155, 4, 1.5), (290, 4, 1.6)]) + wind * 1.1 + hiss * .22
    for i in range(3): t = 1.3 + 2.4 * i + g.uniform(-.7, .7); x = layer((0, x), (t, lp(creak([(0, 9), (.5, 14), (.9, 6)], .9, g, [92, 150, 118][i]) * along(.9, (0, 0), (.3, 1), (.9, 0)), 900), .13))[:len(x)]
    return seamless(warm(x * .8, 1.3), 1.0)
def dread_wake(g, k):
    """Four stone heads turn and stop, one after another. Then they have seen you."""
    a = []
    for i, (t, q, f) in enumerate(((0, 1.0, 92), (.14, 1.02, 118), (.25, 1.0, 104), (.02, 1.36, 78))): a += [(t, grindstone([(0, 35), (q * .6, 95), (q, 30)], q, g, f) * along(q, (0, 0), (.03, .8), (q * .7, 1), (q, .6)), .30), (t + q, clunk(g, f * 1.25, .7), .55 + .15 * i), (t + q, boiler(33 + i, .6 + .1 * i, g, True), .3)]
    a += [(1.40, diaphone(38, 33, 1.0, .35, .9, g), .55)] + [(1.40 + .03 * i, mono(W.trombone(m, 1.15, .8, g, "~")), .32) for i, m in enumerate((50, 51, 56))] + [(1.38, moan(38, 1.35, g, 1.5), .7), (1.38, iron(120, 1.4, g), .4)]; return fade(room1(warm(layer(*a) * .75, 1.4), "cave", .13)[:int(3.6 * R)], .001, .8)

SHOTS = dict(siren_start=siren_start, siren_relax=siren_relax, siren_pulse=siren_pulse, siren_shift=siren_shift, siren_jammed=siren_jammed, siren_redline=siren_redline, siren_blowout=siren_blowout, siren_explode=siren_explode, alarm_breach=alarm_breach, horde_close=horde_close, miniboss_warn=miniboss_warn, herald_horn=herald_horn, dread_open=dread_open, dread_close=dread_close, dread_loop=dread_loop, dread_wake=dread_wake)
MORE = dict(siren_pulse=5, siren_shift=4, herald_horn=3, horde_close=3)
def build(want=""):
    import time
    for name, fn in {**STEMS, **SHOTS}.items():
        if want and want not in name: continue
        t = time.time(); finish(name, fn()) if name in STEMS else takes(name, (lambda g, k: fade(hp(fn(g, k), 28, 2), .0003, .02)) if name != "dread_loop" else fn, MORE.get(name)); print("%-16s %.1f s" % (name, time.time() - t), flush=True)
if __name__ == "__main__": build(sys.argv[1] if len(sys.argv) > 1 else "")
