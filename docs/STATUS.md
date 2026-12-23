# Status board

Kept by the two orchestrators. One row per lane: state (building, ready to test, testing, done, blocked), last news, open defects, next step.

## World and polish

Read from the tree on 22 Dec, 21:51 to 21:54, early in the lanes' work. Nothing here was run. "Asked" means a message was sent, not that it is done.

| Lane | State | Landed so far | Open clashes | Tester: next |
| --- | --- | --- | --- | --- |
| Enemies | building | Nothing new seen since the lanes started | Evil Tower range 44 reaches the finished front wall (asked: about 41). Tower targeting of soldiers calls a method that does not exist (asked) | Canyon, front at -118, siren on: a wall at x=38, z=-117 takes no bolts; a player north of -152 still does |
| World art | building | Nothing new seen | Sky change for the Dawn Engine: World art adds `Game.env.dawn`, Endgame only sets it (asked) | Same seed twice gives the same salvage; middle of the canyon stays clear; building over props removes them |
| Sound | building | `tools/audio/audit.py`. From other lanes: gun layers, `dawn_horn`, `dawn_beam`, `music_dawn` | `music_dawn` is not played by anything yet (asked: `Audio.dawn`). Tower shots share the Arc Cannon's voices (asked: `dread_shot`, `dread_hit`) | Each big moment has one lead sound; music changes when the engine lights and gives way to boss music |
| HUD | building | Nothing new seen in its four files | Every banner adds the milestone sound (asked: optional sound). Old milestone banners replay for late joiners (asked: `HUD.catch_up()`) | Late join above 10,000 kills: no old banners. Overload, Colossus, victory: no extra chime |
| Save | building | `run_save.gd` not there yet | Late-join snapshot lacks the player's kit, `WaveDirector.heard/known` and guide step (told) | Save mid-run and load: guns, marks, gear, ammo, buildings, salvage, siren pace, map; no mini-boss or banner replay |
| Code review | reading | No files, by design | None | Send findings to the file's owner |

Suggested test order: Enemies, World art, Sound, HUD, then Save last, because it must cover what the others add. Try each on both maps.

### Works only with the enemy in the north

The lead owns the map switch. In these lanes: `scenery.gd` (`_north`, `_polar`, `_try`, `_village`, `_rim`), `ground_common.gdshaderinc` (`zones`, `path_lat`), and all of `dread_gate.gd` (must not be created on the ring).
Next to these lanes: `game_world.gd` always creates DreadGate; `boss_manager.gd` line 188 puts the Colossus at the gate; `horde_manager.gd` lines 590 and 608, `flow_field.gd` line 105, `wave_director.gd` placement; `build_system.gd` line 227 and the front-line code near line 649; `radar.gd` shader; `travel_screen.gd` map; relay text in `buildings.json`.
`Game.dread` is read nowhere outside `dread_gate.gd` and the lookup in `game.gd`. `hud*.gd`, `audio_manager.gd` and the three mini-boss scripts have no north assumption today.

### Files no lane owns

`fx_manager.gd`, `boss_manager.gd`, `horde_manager.gd`, `siren_controller.gd`, `siren_console.gd`, `build_visuals.gd`, `summary_screen.gd`, `defeat_screen.gd`.

## Gameplay

Read from the tree and the lanes' working copies on 22 Dec, 21:51 to 21:57. Nothing here was run, and later changes are not covered. "Asked" means a message was sent, not that it is done.

| Lane | State | Landed so far | Open clashes | Tester: next |
| --- | --- | --- | --- | --- |
| Guns | building, most is in | Mk I to V for all 22 guns, perks at III and V, impact on hits (`HordeManager.jolt`), host checks, shared marks for late joiners, Mk III and V model kits | Mk V on tier 4 and 5 comes before the tipping point; pistol Mk III too cheap; level 2 walls stop the player's own bullets (asked) | Every gun: buy each level at the Armory, both perks work, co-op client sees the same level, no level without paying. Shoot over a level 3 wall you stand behind: zombies beyond it are hit |
| Early balance | measuring | Nothing in the live tree | Baselines from before 22:00 used the old bot; rerun on the paced one. Guide says the Armory is on the right; it is on the left (asked) | The paced bot is live: skill 0.3 and 0.7 to 10:00, several seeds |
| Late balance and bot | tuning acts 2 to 4 | 22:00, by its own report: paced `bot.gd` for both maps (`--snap`, `--start`; columns gunkills, atwall, mk) and `WaveDirector.flood` (seen in the tree) with supply near 350/s | None | One full run at skill 0.7; `--snap` and `--start` for the late game |
| Endgame | building | `dawn_engine.gd`: five stages, lit from Siren L5, sets `flood` to 3 (3.6 for the first 40 s), all weapons x2.5 | Supply and the Colossus player limit are in the code, untested. Check that an Auto-Upgrader never buys engine stages | Kills per second before and after lighting, about 3x; Colossus 2 to 4 min with Mk V Railgun, and beatable with Mk III |
| Build feel | building | Build bar follows the building in hand (`build_bar.gd`; author not confirmed) | None found | Place, rotate, sell, upgrade by mouse and pad after each merge |
| Defenders | building | `turret_fx.gd`, edits in `turret_rig.gd` and `turret_shells.gd` | No extra damage from effects; `nearest_unit` missing (asked) | Same turret, same crowd, before and after: damage per second unchanged. Evil Towers shoot soldiers in reach |

Suggested test order: fx and turrets load, Guns, paced bot, Early to 10:00, Late to 42:00, Endgame, then full runs with everything in.

### Works only with the enemy in the north, or the reverse

- `wave_director.gd` (Early, Late): `SPAWN_NEAR`, `SPAWN_FAR`, `LANE`, `_open_front`, `_free_lane`, `_rank`, `valid_spawn`, `_settle`, `pick_site`. Columns store only an x position, so the ring needs a bearing instead.
- `bot.gd` (Late), live and working copy: building rows, walking, walls, pushes. The working copy adds more: `_active`, `_watch`, `_move_up` all measure along z.
- `unit_manager.gd` (Defenders): `_plan` faces squads away from the hall. Right on the ring, wrong on the canyon, where a barracks south of the hall faces away from the enemy. `_rest` uses the same direction.
- `buildings.json` (Early): the Forward Relay text says "north".
- Shared `horde_manager.gd`: with `veil_z` at `-INF` the veil checks are fine, but the forced march at line 590, the side clamp at 608 and the `rush_z` stampede still assume the canyon.
- `boss_manager.gd` line 188 (Colossus entrance).
- No use of `Game.dread` in any gameplay lane. Guns, gadgets and turret aiming have no north assumption.
