# Playable on a potato

Owner: "extremely laggy on a Mac mini M1, 30 s to load and no loading screen. Go crazy with optimization, make it playable on potato pc.
A win at 30-40 fps, a champ at 60." The judge is this PC's built-in graphics chip (AMD, 2 cores), far below an M1: `tools/bench.sh <name>`.

Where it started (1920x1080, old default settings): menu 15 fps, empty base 19, mid game 11, full siege 6.
With Godot's Mobile engine (`ARGS="--rendering-method mobile"`) and `--set=shadows:0,render_scale:0.5,glow:false`: 42 / 20.

## Rules
- The picture on a strong PC stays as it is. Cheaper work must look the same, or belong to a lower quality level.
- Never change balance: spawn numbers, speeds, damage, who hits whom. Both maps, solo and co-op.
- Measure before and after with the same command. Only `tools/bench.sh` for frame times (it waits its turn).
- No commits by builders. No edits outside your lane; write to the lead instead.

## Lanes
| Lane | Files |
|---|---|
| Horde | scripts/systems/horde_manager.gd, horde_fx.gd, horde_brawl.gd, flow_field.gd, assets/shaders/zombie*.gdshader, assets/meshes/zombies, its Blender script, other per-tick logic that profiling shows to be hot (turret_system, unit_manager, loot) |
| Loading | scripts/main.gd, scenes/ui, new scripts/ui/loading_screen.gd, scripts/world/game_world.gd (order and slicing of the build), autoload start-up (audio_manager, model_lib, db, icon_baker), export presets |
| Graphics (lead) | environment_controller, terrain, scenery*, canyon_*, prop_lib, sky, ground, grass, prop, vcol shaders, display_options, settings, project.godot, UI drawing cost |
| First minutes | scripts/ui/hud*.gd (what shows when, the first tasks), scripts/systems/objectives*, village_goals, test_play_first. Not armory_*, tin_button, ui.gd |

## Heat
Owner: "even if you increase the fps, the compute must not be intensive. My friend's laptop is burning." So a frame that is done early must let the
chips rest: a frame limit by default, less work per second and not just more pictures per second.
