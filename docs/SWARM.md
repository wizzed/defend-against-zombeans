# Working together on this tree

Many agents edit this project at once. Read this, then `docs/BALANCE.md` (the new map and the target), then `docs/CONTRACTS.md` (how the code fits together).

## Roles

The user asked for this split: not everyone codes and tests.

| Role | Who | Does | Does not |
| --- | --- | --- | --- |
| Orchestrator | Gameplay lead, World lead | Reads reports and changes, settles overlaps, keeps `docs/STATUS.md` current, decides what goes to testers next | Write game code, run Godot |
| Builder | Guns, Endgame, Build feel, Defenders, World art, Sound, Enemies, Save, HUD | Writes the feature. One quick run to see that the game still loads; art, enemies and HUD may also take one set of screenshots | Write test suites, run other suites, record clips, play long runs |
| Tester | QA; Early and Late balance for pacing runs | Writes and runs all tests, plays runs, sends defects to the builder | Build features |
| Reviewer | Code review | Reads | Edit, run |

A builder's report ends with **"How to check it"**: the exact steps, commands or calls, and what should happen. That is what the testers work from.

## Rules

- **There are two maps.** Read `docs/MAPS.md`: code must work on both. The notes that follow describe the canyon. Village rectangle at the south, enemy gates north, one attack direction (-Z is north). Constants live in `scripts/world/terrain.gd`; `BuildSystem.yard()` and `front()` give the base and its front line; `DreadGate` holds the Evil Towers. Other docs still describe the old round map.
- **Run Godot only through `tools/gd.sh`**, with `OMZ_SANDBOX` set to your own folder under the session scratchpad. It queues runs so the PC copes. One run at a time per agent, about a minute each, `--headless --fixed-fps 60` for logic. Waiting in the queue is normal. Never stop a process you did not start.
- **Keep the game loading.** Create a file before anything refers to it. Make small exact edits and re-read a shared file right before you edit it. If someone else's half-finished edit breaks your run, wait a minute and try again.
- **Type what comes out of an untyped array or dictionary:** `var c: Vector3 = list[i]`, never `var c := list[i]`. The second does not parse, and one such line stops the whole game from loading for everybody. It happened four times in one evening.
- **If `tools/gd.sh` says scripts do not load** and the file has not changed for two minutes, fix a one-line slip yourself and tell the owner.
- **Stay in your lane.** Only edit your own files, plus tiny hooks elsewhere. No balance numbers unless you own them. If you need a change in someone's file, put it in your report.
- **Never** commit, push, download anything, or touch saves outside the sandbox.
- **Timing checks lie** while the PC is this busy. Judge speed by comparing two runs back to back, not by an absolute limit.

| Lane | Files |
| --- | --- |
| Guns | `scripts/player/weapon_controller.gd`, `round_hands_rig.gd`, `gadget_system.gd`, `scripts/ui/armory_screen.gd`, `data/weapons.json` |
| Balance (Early, Late, Endgame) | see `docs/BALANCE.md`; Endgame also owns `scripts/boss/colossus.gd` |
| QA | `scripts/tests/*` that already exist, `scripts/ui/radar.gd`, `travel_screen.gd` |
| Build feel | build mode in `player_controller.gd`, `build_ghost.gd`, `build_bar.gd`, `inspect_card.gd` |
| Defenders | `turret_system.gd`, `turret_shells.gd`, `turret_rig.gd`, `unit_manager.gd`, `soldier*.gd`, `drone*.gd` |
| World art | `scenery.gd`, `terrain.gd` looks, `environment_controller.gd`, new models |
| Sound | `audio_manager.gd`, `tools/audio/*`, `assets/audio/*` |
| Enemies | `scripts/boss/{hulk,broodmother,dreadnought,big_enemy}.gd`, `dread_gate.gd`, zombie looks |
| Save | new `scripts/autoload/run_save.gd` and its menu entry |
| HUD | `hud.gd`, `hud_status.gd`, `hud_counter.gd`, `hud_messages.gd` |

## Round 3: automation
Read `docs/AUTOMATION.md` first. Lanes and files are listed there. Builders do one load check on each map and stop; testers do the testing.
