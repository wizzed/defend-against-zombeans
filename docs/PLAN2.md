# Plan 2: what the critique changes

Decided by the lead. Owner's rules in docs/LANES.md stay. AFK must still win once the village is automated; playing must win clearly sooner.

## The curve we want (test bot, skill 0.7, both maps)
- No Siren level lasts longer than 9 minutes. Something new (gun, building, horn, boss, boon) at least every 2 minutes.
- Win at 45 to 60 minutes. From First Light to a million: 8 to 10 minutes playing, 13 to 18 AFK. The last two minutes are the loudest.
- A player who shoots makes about 40% of the kills early, 25% in the middle, 20 to 25% after First Light, on both maps.
- The hall must be in real danger at least twice before First Light for the bot. A weak bot (0.3) may lose, but not before minute 15 and not every time.

## Lead (Siren, waves, horde, loot, pay)
1. Mix: weaker zombies never mean more bodies; tougher ones cost at most 10% of them.
2. Middle levels pay more, so Siren 4 is short on both maps.
3. After First Light supply steps up at 450k, 600k, 750k and 900k, each with banner and horn. Zombies walk faster per step. Siren 6 is worth its price.
4. Dawn Engine stages 2 to 4 already give damage: x1.15, x1.3, x1.5.
5. Emergency stop: always available, never blocked. The price is time: the horde needs a while to grow back.
6. Sleepers: one line for all rules (the base edge). A woken zombie stays awake 12 s.
7. Mini-bosses at 5k, 25k, 75k, 200k, 450k, 750k, the early ones small.
8. Going down: 8 s, back with half health, no ammo refill.
9. (Enemies builder) Hunters walk around walls through gaps toward the player and only tear down what truly blocks them.
10. (Enemies builder) Specials that come for the player.

## Builders of the second wave
| Lane | Reports | Files |
|---|---|---|
| Enemies | horde-shooter, td-veteran 2 | `horde_manager.gd` (simulation), the special zombies in `wave_director.gd` (from `func _specials` or below; the rest of that file is the lead's), `horde_fx.gd` logic, `data/zombies.json` |
| Bosses | boss-endgame, solo-sessions 2 | logic in `scripts/boss/*`, `boss_manager.gd`, the finale part of `run_flow.gd` through the Co-op owner |
| Guns and feel | gunfeel, game-feel, controller-deck, fps-td-hybrid 1, 2, 6, 8 | `data/weapons.json`, `gadgets.json`, `gear.json`, `weapon_controller.gd`, `gadget_system.gd`, `reticle.gd` with the HUD owner, input code in `player_controller.gd`, `pad.gd` |
| Towers and building | td-veteran, fps-td-hybrid 3, 4, 5, level-design 8 | `data/buildings.json`, `turret_*.gd`, `build_system.gd`, `build_plan.gd`, `build_ghost.gd`, `build_passives.gd`, `building.gd`, `unit_manager.gd` |
| Automation | automation-fan, siren-design 7 | `automation.gd`, `siren_keeper.gd`, `rebuild_crew.gd`, `drone_fleet.gd`, `mega_works.gd`, `hype.gd`, `background.gd`, `idle_cam.gd`, `hud_auto.gd` |
| Boons | power-curve, last section | new `scripts/systems/boons.gd`, `scripts/ui/boon_screen.gd`, `data/boons.json` |
| World | level-design | objectives outside the base: new `scripts/systems/objectives.gd`; terrain and scenery logic together with the Look owner |

Shared files: read again right before an edit, change by small exact replacements, never rewrite or reformat a whole file.

## First full games with everything in (seed 1 and 2)
Won at 34 to 39 minutes, hall never below 76%, Dawn Engine lit at 23 to 25 (skill 0.7) and 29 to 48 (0.3). Too fast and too safe before First Light, right after it (7.4 and 8.7 min).
So: `HordeManager.LOUD_HP` 1.2 / 1.45 / 1.7 at Siren 3 / 4 / 5 until First Light, Siren 4 to 6 at $700K / $6M / $20M, Dawn Engine stages at $150K / $500K / $1.5M / $4M / $9M.

## Round r (LOUD_HP 1.2 / 1.45 / 1.7, new prices)
Skill 0.7: canyon 39.4 min, ring 37.5. Skill 0.3: canyon 52.9, ring 43.4. Dawn at 28 to 29 (0.7), 35 and 43 (0.3), then 5 to 8 min to the million. Hall never under 74%, and that only at Siren 1.
Round s: LOUD_HP 1.2 / 1.6 / 2.0 / 2.4 from Siren 2 on, and the same factor on what zombies do to buildings (`loud_fists`). Both end at First Light.

## Round s (LOUD_HP 1.2 / 1.6 / 2.0 / 2.4 on both maps, fists too)
Skill 0.7: canyon 40.1 min (Dawn 29.4), ring 46.1 (Dawn 36.8, Siren 4 took 15 min). Skill 0.3: canyon 68.4, ring 64.6. Hall low: 96 / 82 / 81 / 43%.
Ring already had x1.25 health, so one table cannot serve both maps. The bot turns the dial down at the first scratch, so its hall says little about danger: `--bold` keeps it at the cap.
Round t: canyon 1.25 / 1.75 / 2.4 / 2.9, ring 1.2 / 1.5 / 1.75 / 2.1.

## Round t (per-map LOUD_HP)
Skill 0.7: canyon 41.5 and 38.7 min, ring 41.0 (seed 3 ran past 40). `--bold`, dial always at the cap: canyon 36.9 min, hall low 53%; ring 34.7, hall low 86%. So keeping it loud is right and costs next to nothing.
Round u: stampedes grow with the Siren level until First Light (`STAMPEDE_GROWS` 2.5 / 2.5 / 4 / 5.5 / 6.5, lull 12 to 28 s, half again as many bodies allowed).

## Round u (growing stampedes)
Canyon: 44.1 min (0.7), 55.7 (0.3), bold 35.4 with the hall down to 26%. **Canyon is done.**
Ring: 38.7 (0.7), 47.1 (0.3), bold 34.2 with the hall at 81%. Too easy. Round v, ring only: health 1.65 / 2.0 / 2.4, fists x1.5 on top.
