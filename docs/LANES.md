# Fix lanes

An outside critique is being worked through. Reports: `shots/critics/<slug>.md`. The lead has the merged list; each builder gets its share.

## Roles
- **Builders** fix, then do one quick check that the game starts and looks right. The full test suites are run by the lead, not by you.
- **The lead** owns balance numbers (`data/*.json`, wave, ring, horde and Siren rules) and all final tests.

## Who owns which files (nobody else edits them; ask the owner or the lead)
| Lane | Files |
|---|---|
| Look | `scripts/world/*`, `assets/shaders/*`, `assets/materials/*`, the visual side of `dawn_engine.gd`, `scripts/boss/*` and `dread_gate.gd`, `build_visuals.gd`, zombie materials in `horde_manager.gd` (nothing else there), `horde_fx.gd`, `tools/blender/*`, meshes |
| Words and HUD | `scripts/ui/hud*.gd`, `guide.gd`, `reticle.gd`, `radar.gd`, `build_bar.gd`, `inspect_card.gd`, `siren_console.gd`, `armory*.gd`, `summary_screen.gd`, `defeat_screen.gd`, `ui.gd` |
| Comfort and sound | `settings.gd`, `settings_panel.gd`, `audio_manager.gd`, `platform.gd`, `achievement_tracker.gd`, `data/achievements.json`, `round_hands_rig.gd`, camera and view code in `player_controller.gd`, `project.godot` |
| Co-op | `scripts/net/*`, `network_manager.gd`, `run_save.gd`, `main_menu.gd`, `pause_menu.gd`, `run_flow.gd`, `goal_card.gd`, `map_card.gd` |
| Lead | everything else |

## Owner's rules that stay
Bigger zombies are several kills (1, 2, 3, 5, 10). Pistols never need ammo. Zombies hunt the player first. Portal danger up to +50%. The emergency stop (`X`, hold the Siren button on a controller) works in every state. Sleepers wake when a player leaves the base. 20% gold for sleepers shot from inside. AFK wins once the village is automated; playing wins faster.

## Words (use these two everywhere on screen)
**base** (inside the border) and **outside**. Not: safe zone, border, zone, ground, village edge.

## How to run
`export OMZ_SANDBOX=<your scratch>/sbx; TIMEOUT=80 bash tools/gd.sh <box> ...` copies the project and waits for a free slot. Never NOSLOT, never kill a process you did not start. Pictures: `scripts/tests/view_*.tscn` with `--out=C:/.../shots/<name>`. Keep single runs near a minute; run independent ones side by side, two at most.
Files mix CRLF and LF: keep what a file has. Untyped containers need `var x: Type = ...`, never `:=`. No commits, no pushes, no downloads.

## Never leave the game broken
Everybody runs the same files. After each edit of a script run `OMZ_SANDBOX=<your scratch>/sbx bash tools/check.sh`: it loads every script and names the broken ones. A broken file of yours comes before everything else. If you change a function's arguments, grep for its callers and tests in the same step. A new field on another builder's class: wait until it is there.

## Report
What changed (file by file, short), what you saw with your own eyes in a picture, what is open, what you decided against and why.
