# Balance target

> **Owner, 25 Dec:** towers less, guns more in the late game; the first pistol needs two hits; coins came too fast; walking away at 20,000 must not work.
> What changed: coins per kill 4 / 8 / 18 / 45 / 130 by tier (were 8 / 24 / 75 / 220 / 700). Tower damage x0.85, x0.67, x0.53 by level. Guns of tier 3 and up x1.25, and their Mk levels go to x4.2. Gun prices down by a third to two thirds. Each level gives 5% damage (was 4%). A boss purse is 10 s of income (was 20 s), and kills that do not count while a boss is due pay 20%.


The user's words: "balanced early game but very impactful end game, so at a certain point players can stomp the zombies and win the game."

The world: a canyon. The village is a rectangle at the south end; every relay powers a circle to build in, so the village grows north from z=-30, relay by relay. The whole horde comes out of the Dread Gate (north, z<-152) and down one hill. The gate cannot be camped: zombies are veiled north of z=-152 and the Evil Towers punish anyone near it.

A solo run has five acts. Times are for a decent player, which the bot at `--skill=0.7` stands in for (it clicks faster than a person but plays plainly).

| Act | Clock | Kills at the end | Siren | Front | It should feel like |
| --- | --- | --- | --- | --- | --- |
| 1 Hold | 0-10 min | ~4,000 | L1-L2 | -30 | Every coin matters. Walls crack. Greed on the dial can lose the run |
| 2 Push | 10-25 | ~45,000 | L2-L3 | to about -75 | Ground is won, lost and won back |
| 3 Machine | 25-42 | ~250,000 | L4-L5 | -118 | The base works. New tiers still scare you |
| 4 Stomp | 42-58 | 1,000,000 | L6 | -118 | The tipping point. Nothing reaches the wall. You are the disaster now |
| 5 Colossus | +2-4 | - | - | - | A victory lap with teeth |

- **Losing:** skill 0.3 should lose about half its runs, nearly always in acts 1-3. Skill 0.7 should win at least 4 of 5. After the tipping point almost nobody should lose.
- **The tipping point is an event, not a drift.** The player should know the minute it happens: an earned unlock or purchase, a sound, a visible change, and kills per second jumping several times over.
- **Your gun matters at every stage:** about a third of kills when used well.
- **No dead money:** late-game gold always has something exciting to buy.
- **Total length:** 50-70 min at skill 0.7. People are slower than the bot.

## Who changes what
Only the owner edits a key. Ask the owner through the lead otherwise.

| Owner | Files and keys |
| --- | --- |
| Early | `wave_director.gd` CURVE, LIVE and WAKE at volume <= 200; T1-T3 stats and unlocks in `zombies.json`; Siren L2-L3 cost; prices and stats of tier-1 buildings (walls, gates, watchtower, gatling, flamer, frost, barracks, scavenger hub, relay, refinery L1); starting coins; the guide |
| Late | CURVE, LIVE above 200; T4-T5; Siren L4-L6; every other building except the mega ones; refinery L2-L3; `bot.gd` |
| Endgame | Mega buildings (orbital beacon, aegis, mega grinder, rocket bay, breach squad, auto-upgrader, amplifier, satellite); the tipping point feature; the Colossus |
| Guns | `weapons.json`, `gadgets.json`, `gear.json` |

## How the pieces fit (added by the gameplay orchestrator, from reading the code)

- **Kills per second are capped by what walks in, not by firepower.** A base that copes already kills everything `WaveDirector` sends, so more damage alone cannot make the tipping point. Before it, supply should top out near **350/s** at any dial, Overdrive and Amplifiers included. The tipping point then multiplies supply by about **3**, to roughly 1,000/s, and brings the power to kill it. (Act 3 needs about 200/s on average, act 4 about 780/s.)
- **One switch for that:** `WaveDirector.flood`, a multiplier on spawn points, 1.0 by default and back to 1.0 on a new run. Late adds it and tunes the curve under it. Endgame only sets it.
- **One tipping point: the Dawn Engine.** It can be lit from Siren L5, at the end of act 3; L6 follows in act 4. Mk V on tier 4 and 5 guns belongs after the lighting: a Mk V Railgun in act 3 would be an earlier, unannounced tipping point.
- **Gun share** means kills by the last blow: `Game.horde.kills_by[HordeManager.Src.PLAYER]` over the sum. The scoreboard's kills also count zombies a bullet only grazed and a turret finished, so they read high. Deaths by burning count as `HAZARD`, so flame guns read a little low.
- **Pacing runs count only with the paced bot** (Late's `bot.gd`: a person's build speed, walks to the Armory, buys gun levels). The older bot builds four things a second, shops from anywhere and never upgrades a gun.
- **Turret damage lives in `buildings.json`** and belongs to Early and Late. Better turret effects must not add damage, area or fire rate.
