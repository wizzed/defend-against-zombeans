# Elite squads

Bosses are rung for. Elites come by themselves, on a clock, whatever the Siren does.

- **Clock:** starts with the first ring. A squad every 180 s (210 s in the 50,000). It runs with the Siren off too. It rests during a boss's entrance and fight, and stops with the last kill, before the finale. A squad still alive does not hold up the next one (28 alive at most).
- **Bar:** under the Siren pill, `scripts/ui/hud_elites.gd`. The name of the next squad and a bar that empties for the whole interval. Red and beating for the last 20 s, with a banner. "Elites are here: 4 left" while one lives. Grey and "Paused" during a boss fight.
- **Kinds,** in turn: Bruisers, Blitzers, Gluttons, Tin Knights, Royal Guards, then Bruisers II and so on. Each is a bigger, golden version of one ordinary kind, with a crown and a health bar over its head.
- **Strength:** health = `hp[Siren level]` x 1.08 per squad x the kind's own factor x the mini-bosses beaten x co-op. The level says what guns the village can afford, the number makes every visit harder. Never less than 5 seconds under the best gun anybody carries (`stand`, measured by the host as the squad comes), and no single blow takes more than a fifth of it (`bite`), so nothing fells one in one hit. Meant to last 3 to 8 seconds under a normal player's own gun. 50,000: 60% health, 70% blows. 5,000,000: double health.
- **Number:** 3, growing to 12, times the kind's factor (Blitzers more, Royal Guards fewer), 35% more for every friend. From 8 on they use two portals.
- **Behaviour:** ordinary zombeans of the horde with grade 3 (`HordeManager.ELITE`): same paths, same targets, as many kills as their tier. They never sleep, and are harder to push and stun.
- **Pay:** a squad is worth about 25 seconds of what the village earns at that moment, split over its heads, on top of the ordinary coins.
- **Co-op:** the host decides. `ev_warn`, `ev_squad`, `ev_health` (4 a second) and `ev_clock` (every 5 s) keep friends in step.

All numbers are in `data/elites.json`. With `--test` there are no elites unless `--elites` is given.
Tests: `test_elites` (both maps), `test_elites_net` (pair), pictures: `view_elites`.
