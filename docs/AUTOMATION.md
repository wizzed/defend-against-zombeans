# Automation helps, players win

> **Changed 25 Dec by the owner:** "Towers should feel less impactful and shooting should be more impactful at late game" and "At 20k zombeans I can technically just afk", meant as a complaint. AFK is no longer promised to win. The six jobs still take work off the players' hands, but the bosses, the last one above all, need people. Where this page says otherwise, this note counts.

The user's words: "The player should aim for automation at the end. Either way it wins the game. He can literally afk and win the game or put in some effort to win the game. Either way works, but he accelerates the win if he puts in effort and shoot."

## The rules
1. **A self-running village always wins.** From the moment all six jobs below are running, a player who never touches a key again wins, on both maps, solo and co-op, The Colossus included. "Always" means every test run, not most. Exception by the owner's decision: The Colossus never comes by itself. The Siren Keeper rings for the mini-bosses when nobody is there, but somebody has to press the button for the last one; the village then beats it alone.
2. **Effort is a big, visible speed-up.** From First Light to a million: 8-10 minutes when playing well, 13-18 when idle (docs/PLAN2.md). Anything between counts in between. Playing is never worse than idling.
3. **It is earned.** Idling from the start loses or gets nowhere. An idle player before the Dawn Engine is lit does not win, but a village with the other five jobs running should hold its ground at a safe dial instead of collapsing. Measured: such a village holds at 35 (canyon) to 58 (ring) kills a second, so left alone for several hours it would still get to a million. That is accepted.
4. **The player lights the Dawn Engine.** Nothing automatic ever raises or lights it. It stays the event of the run. Once it burns, a standing order of the players ("Feed the sun", off by default) lets the Auto-Upgraders buy its endless levels.
5. Acts 1 to 3 on the canyon are tuned. Do not change their numbers or the active player's pace (skill 0.7 wins at 54-57 min).

## The six jobs
| Job | Done by | Running when |
| --- | --- | --- |
| Collect | Scavenger Hub or Magnet Pylons | at least one stands |
| Repair | Auto-Repair Bay | at least one stands |
| Rebuild | the same Repair Bay at level 2 or more | puts lost walls, gates and turrets back from the lost list (`build_plan.gd`), at the normal price. During the Colossus a village that can pay a piece 15 times over builds under fire: 3.5 m from zombies instead of 10, three more pieces every 2 s, and also after the last bay fell |
| Upgrade | Auto-Upgrader | at least one stands |
| Siren | **Siren Keeper** (new building, cat 7, act 3 price) | holds the dial the player chose, turns it down when the base is in trouble, back up when it is clear, also after a jam |
| Strike | Dawn Engine | lit; it already fires itself |

`Game.auto` (new, `scripts/systems/automation.gd`, class `Automation`) is the one place that answers: `jobs() -> Array` of `{id, name, on, hint}`, `running() -> bool` (all six), signals `job_changed(id, on)` and `self_running(on)`. Host decides, clients and late joiners get it, saves keep it. HUD and tests only read this.

Every job also has `text` (what it does right now) and `thin` (amber: it reaches less than half of the base, or waits), from `VillageWork` (`village_work.gd`): the host measures every 2 s, `ev_work` sends it. `Game.auto.report()` gives the lines for the summary: `[{id, name, text}]`.

### The Siren Keeper
- **After an emergency stop** it remembers the wish. Base clear for 20 s and nobody at the controls for 60 s: it starts again at 30 and climbs back. A dial turned to zero is overruled the same way, but only once all six jobs run. `Game.auto.waiting()` is true meanwhile.
- Hall scratches above 90% health do not count. No lesson while `siren.danger` is above 0.1. Stances (Careful, Steady, Greedy) scale what it lives with by 0.7, 1, 1.5.
- `keeper.status()` is plain data and `SirenKeeper.line(status)` the words, for any screen: `Game.auto.work.now.keeper`.

### The Treasury (`treasury.gd`, card `treasury_screen.gd`, at the Town Hall and the Keeper)
- One reserve for all machines, on or off for each of them, an upgrade order, the ledger of the last minute, the Keeper's stance, Feed the sun. Commands go through `cmd_treasury(key, value)`; in co-op everybody turns the same switches.
- Default "Next Dawn stage": while the engine goes up, upgrades leave its next stage in the bank. Rebuilding and repairs go on.
- New automatic spender: ask `Treasury.may(who)`, leave `Treasury.least(who, base)`, pay with `Treasury.pay(who, cost)`.
- Feed the sun: $3M, x1.3 each, one level every 20 s when the bank holds three times the price. +0.1 flood and +0.15 fury a level.
- While all six jobs run, Auto-Upgraders reach the whole village.
- Interest per 10 s is capped by hall level: 0, $1.5K, $6K, $25K.

## Hype: what effort does
After the Dawn Engine is lit, kills cannot rise by damage alone: supply is the limit (docs/BALANCE.md). So effort raises supply.
- `Game.hype` (new, `scripts/systems/hype.gd`, class `Hype`): `value` 0..1. Filled by what players do themselves: gun and gadget kills, weak points, sweeps aimed by hand, revives. It drains slowly, so half a minute of rest does not lose it. Turret, soldier and automatic sweep kills never fill it.
- `WaveDirector.flood` while lit: `CALL` 4.0 at full Hype, `CALL_IDLE` 1.7 at none, +0.1 for each level of the burning engine. `RUSH` after First Light stays, so lighting it is still a jump of 3x.
- As built: two halves. Being in the fight fills it to 45% with any gun: five hits, or one kill and two hits, are a second of effort, and 40% of the last 20 s is all of it. The rest is kills by hand, the whole crew together: 90 a second for a full meter, by square root, so the first ones count most. Empty to full 42 s at best, 20 s of rest free, then empty in 60 s. Hits only count within 15 s of a change of input (a stick or a drift that stays the same is a taped controller). Revive +0.2 (one per minute), a sweep by hand up to +0.12. First Light hands over a full meter.
- Below 60% hall health Hype calls less, below 30% nothing, and with more zombies inside than the Keeper lives with only a third.
- Every kill Hype brings must be one the base can take: a full meter never endangers a village that would win idle.
- Co-op: the crew shares one meter and one good player can fill it. Idle friends never lower it.
- The Colossus: towers do a fifth of their damage to it, and with nobody playing it goes straight for the Town Hall. See docs/ZOMBIES_AND_BOSS.md.

## Hands-off comfort
- Losing window focus does not pause the game while the village runs itself (setting `background_play`: never, until the finale, always). By default a solo game holds just before The Colossus until the window is back. The screen does not go to sleep.
- Measured 23 Dec, First Light to a million (`tools/idle_runs.sh`, snapshots `a` and `b`; `--no_feed` leaves Feed the sun off): AFK canyon 14.9 and 15.2 min, ring 17.6; playing (`--skill=0.7`) canyon 7.5, ring 10.0. All won. On canyon `b` The Colossus takes two thirds of the guns and leaves the hall at 55-59%: the thinnest win there is, run it after any change to the finale.
- The Watch key (L, "Watch the village" in the pause menu, or the button on the Treasury card; pads use the last two) starts the camera at once. Left and right change the picture, a mouse bump does nothing, any other key ends it.
- After about 45 s without any input the camera flies slow, good-looking rounds over the battle. Any input gives control back at once. The player's body is safe meanwhile.
- A small, quiet panel shows the six jobs from act 3 on, the full list with live numbers in build mode and on the pause screen. All six: a banner, once.

## Who owns what
| Lane | Files |
| --- | --- |
| Automation | `automation.gd`, `build_passives.gd`, `drone_fleet.gd` (repair part), `siren_controller.gd`, the Keeper in `buildings.json` and its Blender model, hall and base survival in the Colossus fight |
| Effort | `hype.gd`, `dawn_engine.gd`, `colossus.gd`, the stat and achievements |
| Comfort | `hud_auto.gd`, the Hype meter's look, `idle_cam.gd`, focus and screen settings, summary lines, guide text |
| Idle tester | `bot.gd` option `--afk_from=lit|jobs|<seconds>`, `scripts/tests/test_idle.*`, all measuring |
| Balance (Late) | `ring_director.gd` and all other numbers |
