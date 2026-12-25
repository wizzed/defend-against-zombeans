# Game lengths, gates and the bigger tiers

## Lengths
50K ("Start here"), 300K, 1M, and 5M. 5M opens on a machine with the first win of a full million: either map, solo or co-op, continued or hands off (`Records.won_million`, `MainMenu.open`). In co-op the host's win counts, and everybody who wins gets it. `--unlock` opens it for testing. Tests may still use any goal.

- Every step of a run is written in kills of the full million; `GameState.mile(k)` says where it falls. Shorter runs shrink all steps alike. 5M starts with the same beat and only then stretches: first card at 1,000 kills, last boss right before the end.
- `GameState.price_share()`: smooth, 0.07 at 50K, 0.30 at 300K, 1.0 from 1M on. Colossus health: `BossManager.goal_scale()`.

## Gates: every boss waits for the bell, for three minutes
The owner: "all the mini bosses have to spawn using the siren", "those milestone kills, if user past it, those won't be counted into the score".

- At every milestone (`boss_at`, six of them, nine in 5M) the count stops: `cap()`, `full()`, `waiting()`. The horde keeps coming and paying, the clock runs, the kills go into `after` and count for nothing.
- Somebody rings the Siren (`cmd_ring`, the gold button on the console). If nobody does it comes by itself after `BossManager.PATIENCE` (180 s), The Colossus too: `wait_t` counts down on every machine, the host decides, and the counter, the goal and the console show it. The boss comes, and when all of that gate are dead the count goes on (`BossManager.called`, `ev_gate_open`).
- The goal is the last gate, with The Colossus behind it.
- A village that runs itself with nobody there: the Siren Keeper rings for the mini-bosses, never for The Colossus. The last one needs a person.
- With `--test` the gates are off (`GameState._gated`) unless a suite sets `BossManager.patient`. `test_ring` covers them.

## While a boss lives
A mini-boss drives the horde on: everybody runs, hits and lasts 10% more at the first gate, up to 50% more at the last (`BossManager.rage`). The Siren keeps calling, so the crew turns it down or fights both. A village with nobody there turns itself down to 40. The Colossus brings its own rush and no rage. On arrival the world stops for a short scene (`BossIntro`). Overdrive's 45 seconds start when its boss is dead.

## Tiers 6 to 15 (only in 5M)
The same five models: giants (6 to 10) and titans (11 to 15). The model tier stays 0..4 everywhere; a grade 0..2 sits in the status bits (`HordeManager.grade`), so saves, shader and network carry it.

| | Size | Health | Damage | Coins | Other drops | Speed |
|---|---|---|---|---|---|---|
| Giant | x1.4 | x3 | x1.6 | x2.5 | x1.8 | x0.96 |
| Titan | x1.85 | x9 | x2.5 | x6 | x3 | x0.92 |

Shares by Siren level: `GIANTS`, `TITANS` in horde_manager.gd. Giants from the first minute, titans from Siren 2.
