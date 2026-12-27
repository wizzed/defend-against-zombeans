# The soft pass (owner's rule, December 2026)

The owner: "all the sound effects should be subtle, now the sound effect is so loud and annoying. all of it."
Before that: "all guns don't need to have loud sound effects because they are always shooting and they can be subtle", "it should sound cartoony and yet realistic",
the zombeans' old growls were "damn ugly and scary", three boss defeat sounds of hummed voices and slide whistles were "not nice at all", an engine-like throb was hated.

Subtle means: you notice it when you look for it and miss it when it is gone. It must still be nice, clear and belong to its thing. It is not enough to turn a harsh sound down:
make it rounder, shorter, simpler. Fewer layers, a softer edge, less ring and less rattle.

## What a fight really plays, per second (canyon, Siren at 200%)

kill_pop 17, turret_bullet 13, fire_minigun 17, fire_carbine 8 + gun_crack 8, kill_confirm 5, hit_flesh 4, groan 1. All at once, for half an hour. Recording: shots/mix/before_*.wav.

## Loudness of the file: the loudest 100 ms, K-weighted (desk.short_loud). These are ceilings, lower is fine

| How often it is heard | Ceiling | Examples |
|---|---|---|
| several times a second, for minutes | -30 | kill_pop, turret_bullet, hit_flesh, gun_*, minigun, small automatic guns, footstep |
| about once or twice a second | -26 | slower guns, other turrets, kill_confirm, coin, groans, hit_head, wall_hit, reload, small ui |
| every few seconds | -23 | small explosions, wall_break, build_*, harvest, hurt, dash, jump_pad, abilities |
| once a minute or less | -20 | big explosions, boss roars and steps, warnings, jingles, the Siren's own blasts |
| loops | -30 | sprayers, laser loops, crowd beds |

## Shape

- Attack: no bare click. The first 2 to 6 ms rise smoothly (big blasts up to 15 ms). The loudest moment still comes within 25 ms for anything that answers a key press or a shot.
- Share of energy from 2 to 6 kHz: under 3% for what is heard often, under 6% for the rest. Above 6 kHz only a little air. Resonant peaks out.
- Lows: nothing that throbs or booms. Below 80 Hz less than a quarter of the energy, except the biggest blasts. A body between 120 and 700 Hz carries it on small speakers.
- Shorter: heard often, under 120 ms to -20 dB. Everything else no longer than now. Do not change the length of what is timed to an animation by more than 15%.
- Takes stay different from one another, but equally loud (within 1 dB), so none sticks out.
- Mono or stereo, sample rate, file names and number of takes exactly as in assets/audio now. Loops must still be seamless.

## How to work

- Write `tools/sound/soft/<group>.py`. It makes the new files in `build/sound/soft/<sfx|ui>/` from the makers in `tools/sound/fx/` with changed settings, or anew, or by reshaping the file in assets/audio where that sounds just as good. Running it twice gives the same files.
- Do not write to assets/, do not edit tools/sound/fx, targets.json, desk.py, dsp.py or any game script, do not start Godot, do not commit. Somebody else does the mix in the game at the same time: assume the file plays as it is.
- Everything is computed here: no downloads, no samples.
- One Python process at a time: others are working on this PC.
