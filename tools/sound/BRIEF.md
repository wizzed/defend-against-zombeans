# Sound of Defend Against Zombeans

A first-person shooter with tower building. A village of beans stands behind its walls at the foot of a canyon. In its middle stands
**the Siren**, a home-made horn tower. The louder you set it, the more zombie beans come, in five kinds: small, fast, fat, armoured, giant.
You shoot, build turrets and ring the Siren for bosses, until 50,000 or a million are down. A run lasts 20 to 60 minutes.
The picture is clay toys in evening light: warm, round, hand made, a little mad. The sound has to be the same, and guns must feel **good**.

The owner wants actual, real sounding sound and music, not "AI sloppy music". What must never come back:

- naked sine, saw and square waves, and "noise times exponential" as a whole sound
- every note equally loud, exactly on the grid, identical each time
- the same 8 bars every 21 seconds; everybody playing all the time; nothing answers anything; no silence
- everything dry and in the middle, or washed in the same reverb

## The sound world

**The village fire brigade's band goes to war.** Brass, drums, accordion, fiddle, church bell, tin and scrap, and above it all the Siren as lead singer.
Guns are built from plumbing, springs and corks: real blasts, real metal, a touch of toy. Zombeans have throats and wet, bready bodies.
Real things in real places. Funny, never cheap. Everything is computed here from how things vibrate: no downloads, no network, no samples, nothing copied from existing music.

### One melody holds it together: the bean motif

Rhythm short-short-LONG-short-long, steps 5 - 1 - 3 - 2 - 1. This game lives in **D minor: A D F E D**. Each piece wears it in a new costume, never just pasted.

### The grid

Siren and battle music run at the same time and must always fit: **90 BPM, 4/4, D minor, chords per bar Dm Dm Bb Bb Gm Gm A A**, round and round. One beat is exactly 32,000 samples at 48 kHz, 8 bars are 1,024,000.
Siren songs are **24 bars** (64 s), battle stems **48 bars** (128 s): the chords go round, but melody, players, register and density change from verse to verse. Calm music and boss music are free.

## Tools (tools/sound, 48 kHz, Python, numpy, scipy, numba)

- `dsp.py` the studio: noise, wander, filters (`svf` can move), `modal` (struck things), `mallet`, tube, tape, comp, limit, rooms, `loud`.
- `score.py` the band: `line` (written notes), `Song`, `Player` (human timing, touch, `breath`, room sends, pan, stem), `mix`.
- `instruments/` strings, winds, struck: read **BAND.md** for what each is good for and its marks. They took a team a day: use them.
- `listen.py` ears: `look` (picture of a sound), `sheet` (many), `facts` (loudness, crest, tone balance, start, clicks), `cents` (tuning), `seam` (loop).
- `desk.py` where finished sounds go: `save`, `takes`, `save_long`, `seamless`. It sets every file to the loudness the game expects (`targets.json`: folder, number of takes, length, loudness, channels, loop, fast).
  More takes than before are welcome (they are picked at random). Check with `python tools/sound/desk.py <name>`. Output waits in `build/sound/out`, not in the game.

Read dsp, score, desk and listen first. They and the instruments are shared: do not edit them. If something is missing, write it in your own file and say so.
The old sounds are in `assets/audio`, made by an older kit (44.1 kHz): useful to learn what a sound is for and how long it is. `grep -rn '"name' scripts` shows when the game plays it.

## The contract for effects

- Exact names and folders from `targets.json`. About the old length: many of these are played with a length limit or in time with an animation, so stay within 30 percent for anything over 0.6 s.
- It speaks at once: the loudest moment of an action sound comes within 15 ms, unless it is a rise or a whoosh.
- The more often it is heard, the shorter, softer and rounder it is. `kill_pop`, `hit_flesh`, `turret_*`, small guns play up to 20 times a second on top of each other, for an hour.
- At least three layers of thought: the blow, the body, the material around it (bits, air, wet, room). Takes must really differ, as two real shots do.
- Tame 2.5 to 6 kHz: energy there hurts when a hundred play. Put bite at 1 to 2.5 kHz and air above 7 kHz.
- Everything must still read on laptop speakers: any body below 90 Hz needs a partner between 120 and 400 Hz.
- Rewards are musical: notes of D minor pentatonic (D F G A C), they ring over every song.
- Loops: `seamless` or music that rings round. No pulse that gives the length away.

## The contract for songs

- A tune one could hum, answers, breaks, a bar of near silence, fills that lead somewhere. Who plays changes. Interesting for an hour, not tiring. Leave 2 to 5 kHz some room for effects.
- Dynamics inside phrases, crescendos, ghost notes, strums, slides. `breath=.6` to `1` on every part that sings. Players push and drag (`loose` .008 to .015). Never more than about nine parts at once, and one of them leads.
- Set the level with `save_long(name, x, lufs=TARGETS[name]["lufs"])`: the game mixes the stems from there. Crest factor at least 10 dB. Must also work in mono.

## House rules for the team

- Write only the files named in your task. Never touch git, the game's code or somebody else's files. Do not start Godot. Do not start other agents.
- Many people work on this computer at once: one Python process at a time, with `NUMBA_NUM_THREADS=2 OMP_NUM_THREADS=2`, each command under about a minute (render long songs in parts or cache players), no big arrays kept around (under 1.5 GB).
- Temporary files go to `build/sound/tmp/<your task>`, pictures to `shots/sound` with your task's name in front.
- Nobody here can hear. So nobody may claim it sounds good. Work from physics and from how the real things measure (partials, decay times, attack, noise, formants),
  look at the pictures, check with numbers, compare with what you know about recordings of the real thing. Say plainly what you could not verify.
- Look at your own work twice as a critic, fix the weakest third, and only then report.
- Each file must rebuild its sounds when run: `python tools/sound/make/guns.py [filter]`.
- Report in at most 25 lines: what there is, measured numbers, weak spots, anything the game's code should change to use it better.
