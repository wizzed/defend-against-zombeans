# Round two: everything from the ground up

The owner played with the first set and said: **"All of the guns are quite bad. Scrap ALL of the sounds and rebuild from the ground up. It should sound cartoony
and yet realistic. The siren should actually sound like a siren, but cartoony. The boss howling should sound like howl, roar, scream and all that."**

The first set is gone. Every effect is now built by `tools/sound/fx/<team>.py`. The tools
(`dsp.py`, `desk.py`, `listen.py`, `targets.json`) and the house rules and effect contract of `BRIEF.md` still hold, except where this page says otherwise. The songs stay as they are.

## Why the first set failed (measured and argued, so do not repeat it)

- It modelled how things vibrate and stopped there. A bare physical gunshot is a dry tick with a hiss. What people call a good gun is a **produced** sound:
  layers made for the job, squeezed together hard, with one simple shape the ear knows after two shots.
- Too many small details (dozens of random ticks, tears, plates) at low level: on speakers that is dirt. Three or four clear layers beat twelve clever ones.
- No signature: every gun was a different flavour of the same noise burst. In a cartoon each thing has a **voice**: a pitch gesture you could imitate with your mouth.
- Creatures were soft formant noise. A roar needs a throat under pressure: a real pitch that moves, subharmonics, breaking, growl modulation, wide open vowels, a big chest.

## The target: "cartoony and yet realistic"

Think Team Fortress 2, Fortnite, Overwatch, Plants vs Zombies, Pixar. Rule of thumb: **realistic attack and material, cartoon gesture and proportion.**
The first 30 ms and the texture say "this is real". The pitch movement, the exaggerated body and the short clean shape say "this is a toon".
Say your sound with your mouth first ("bop", "ka-CHOONK", "pyeww", "bwaaAAOOWRRR", "awooOOOoo"), write that word in the code beside it, then build exactly that.

Production, always:
1. **Transient**: 1 to 8 ms, clear, not harsh. 2. **Body**: a pitched drop or swell with weight (for example a sine or triangle falling 220 to 70 Hz in 60 ms, driven into
   `tube` so it has harmonics that small speakers can play). Plain oscillators are allowed here as raw material, never naked. 3. **Texture**: noise that moves (filter sweeps),
   real material. 4. **Tail**: short and deliberate, one space per family.
5. **Glue**: sum, saturate (`tube`/`tape` 1.5 to 4), compress hard with a fast release, shape with `eq`, limit. Compare the picture before and after: the envelope should be fat, then stop.
- Give every sound contrast: loud part, then room. Dense but short.
- Tonal balance of action sounds after glue: roughly 35 to 55 % of the energy in 60 to 250 Hz, 30 to 45 % in 250 to 2000, 8 to 20 % above, and no more than a few percent below 45 Hz. Less at the bottom for anything small.
- Takes of the same sound share the same skeleton and the same loudness: change pitch by 3 % or so, texture seeds, small timing. It must be recognisable every single time.
- Pitch gestures in the key of D where a pitch is clear and rings (D F G A C). Noises need not care.
- Nothing may click, whistle in 2.5 to 6 kHz, or buzz like a naked saw.

## How to work without ears

- For each family write down what the real or well known sound measures (duration to -10/-20 dB, centroid over time, pitch track, modulation rate) and compare yours, in a table you print.
- Draw it (`listen.look`, `listen.sheet`) and read the pictures. A good shot looks like a wedge: bright and tall for some ms, then a dark body, then nothing. A howl looks like a stack of parallel curved lines. A growl has 20 to 80 Hz stripes.
- Blind test yourself: could somebody who sees only the pictures name each sound of your list? If two look alike, change one.
- Stack test: 10 copies in half a second, for anything that is heard often. Level, mud below 150 Hz, harshness.
- Keep every family you are not proud of on a list, and redo the worst third once more before you report.
- Never claim it sounds good. Say what was measured and what nobody could check.

## Practical

- Output only with `desk.takes`, `desk.save`, `desk.save_long` into `build/sound/out`. Exact names from `targets.json`, all of the families given to you, none of the others. Loudness and number of takes from there (more takes are welcome up to 8).
- Lengths: near the old ones where BRIEF.md says so. Where an animation is not involved and the old length is silly, up to 40 % off is fine.
- Check at the end: `python tools/sound/desk.py <name>`; every remark fixed or explained.
- One process at a time, `NUMBA_NUM_THREADS=1 OMP_NUM_THREADS=1`, commands under a minute, scratch files in `build/sound/tmp/<yours>` and delete them when done.
- Do not touch git, the game's code, `assets/`, shared tools or somebody else's file. Do not start Godot or other agents. No downloads, no network.
