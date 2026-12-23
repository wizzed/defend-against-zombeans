# Two maps

The user wants both, chosen by the player when starting a game. The lead owns the switch itself.

| | `&"canyon"` (default) | `&"ring"` |
| --- | --- | --- |
| Shown as | The Canyon | Surrounded |
| Base | Rectangle at the south end, cliff to cliff | Round village in the middle of a valley |
| Enemy | One direction: down the hill from the Dread Gate | Every side at once |
| Relays | Push one straight front line north | Add bubbles of ground on any side |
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
