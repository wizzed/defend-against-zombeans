# Two maps

The user wants both, chosen by the player when starting a game. The lead owns the switch itself.

| | `&"canyon"` (default) | `&"ring"` |
| --- | --- | --- |
| Shown as | The Canyon | Surrounded |
| Base | Rectangle at the south end, cliff to cliff | Round village in the middle of a valley |
| Enemy | One direction: down the hill from the Dread Gate | Every side at once |
| Relays | Power a circle; the ones that touch the front line push it north | Power a circle, which is ground of ours |
| Evil Towers | Yes, `Game.dread` | No, `Game.dread` is null |
| Veil | North of z=-152 nothing can be hurt | None (`veil_z` is `-INF`) |

`GameState.map` holds the choice. It is set before the world is built, never changes during a run, and is part of the lobby, the late-join snapshot, saves and records.

## Writing code that works on both

- Never assume the enemy is north, and never assume the front is a line. Use these:
  - `Terrain.canyon()`: true on the canyon map. The only map test; do not compare names.
  - `Terrain.inside(x, z, margin)`, `Terrain.hold(p, margin)`, `Terrain.ring_of(x, z)`: right on both.
  - `BuildSystem.border_distance(pos)`: signed metres outside the base border. Right on both.
  - `BuildSystem.outward(pos) -> Vector3`: flat unit vector toward the enemy from there. North on the canyon, away from the hall on the ring.
  - `BuildSystem.front()` and `yard()`: canyon only. Guard them with `Terrain.canyon()`.
- `Terrain` constants such as `DREAD`, `FRONT` and `HALF_W` describe the canyon only.
- Anything about the front line (walls, turret rest direction, soldier lines, HUD, sound cues, villagers) needs a sensible round version, even a simple one: for the ring use bearings (north, east, south, west) where the canyon uses left, middle, right.
- `Game.dread` can be null. Check it.
- Balance is tuned on the canyon first. The ring then gets its own small set of multipliers instead of a second copy of every number.
- Test scenes take `--map=ring` or `--map=canyon`.


## Three sizes, shaped by the seed

`GameState.size` is `&"small"`, `&"medium"` or `&"large"`, chosen like the map and just as much part of the lobby, saves and records (small keeps the record names from before there were sizes).

| | small | medium | large |
| --- | --- | --- | --- |
| Canyon: portals | 3 | 5 | 7 |
| Canyon: length, always 100 m wide | 242 m | 306 m | 370 m |
| Round valley: radius | 238 m | 300 m | 362 m |
| Bodies per second | x1 | x1.35 | x1.7 |
| Bodies alive at once, canyon | x1 | x1.5 | x2 |
| Bodies alive at once, round valley | x1 | x1.2 | x1.35 |

`scripts/world/land.gd` (`Land`) owns all of it and is laid out before anything else of the world. Seed 0 is the plain layout. A typed seed bends the cliffs, moves and drops rock spurs and shuffles the burrows. The village itself is the same on every map.

- A bigger canyon is longer, never wider. Everything between z=-30 and the hill was drawn for the small one: `Land.north(o)` turns a distance from there into one here, `Land.drawn(d)` is the way back (also in `ground_common.gdshaderinc`). `Terrain.TOP`, `DREAD`, `GATE_Z`, `FRONT_MAX`, `RINGS` and `Objectives.ZONES` are set from it by `Terrain.measure()`, so they are not constants. Relays carry the line `Land.push()` times as far.
- Extra portals stand in a second row on top of the fortress (`Land.PORTALS`). The middle one is on the ground. A boss starts one area behind the one the zombeans climb out of, and comes through that portal once all land is taken; on the round map bosses come down the north road.
- In the canyon nobody walks down from the portals while the horde still holds land. Everyone, elites and the last boss's reinforcements included, climbs out of the ground on the nearest land that is not ours, from cliff to cliff: `WaveDirector.land_z` is the edge of the first zone with a flag in it, but never closer than 18 m to the village line, and `on_land()` says whether there is any. The portals are sealed until the last flag is down (`DreadGate._is_open`), then everyone comes through them. Only bosses always start at the back, out of the middle portal, which opens for them. Stampedes and the Satellite Siren keep to a column.
- Bodies are solid (`SOLID`, `PLAYER_BODY` in `horde_manager.gd`): `_grid_crowd` notes one body per square metre, `_sim` pushes whoever overlaps with those around aside.
- With the dial at the very end (`WaveDirector.full`) the whole strip, every portal once they have no land, or every open burrow pours at once: 1.4 times as many come and 1.6 times as many may be alive. The Siren Keeper stays one notch below while the crew is away.
- Never write a map size as a number. Ask `Land` (`half`, `valley`, `gates`, `box()`, `far(r)` and `old(r)` for the round valley) or `Terrain.yard_at(z)`.
- Tests get the plain land. `--land` asks for the one the seed gives, `--size=` for a size. `test_sizes.tscn` checks them all.
- `GameState.plain` marks runs saved before seeds shaped the land.
