# Automation wins, effort wins faster

The user's words: "The player should aim for automation at the end. Either way it wins the game. He can literally afk and win the game or put in some effort to win the game. Either way works, but he accelerates the win if he puts in effort and shoot."

## The rules
1. **A self-running village always wins.** From the moment all six jobs below are running, a player who never touches a key again wins, on both maps, solo and co-op, The Colossus included. "Always" means every test run, not most.
2. **Effort is a big, visible speed-up.** From that moment: about 9-13 minutes to the win when playing well, about 18-24 when idle. Anything between counts in between. Playing is never worse than idling.
3. **It is earned.** Idling from the start loses or gets nowhere. An idle player before the Dawn Engine is lit does not win, but a village with the other five jobs running should hold its ground at a safe dial instead of collapsing. Measured: such a village holds at 35 (canyon) to 58 (ring) kills a second, so left alone for several hours it would still get to a million. That is accepted.
4. **The player lights the Dawn Engine.** Nothing automatic ever raises or lights it. It stays the event of the run.
5. Acts 1 to 3 on the canyon are tuned. Do not change their numbers or the active player's pace (skill 0.7 wins at 54-57 min).

## The six jobs
| Job | Done by | Running when |
| --- | --- | --- |
| Collect | Scavenger Hub or Magnet Pylons | at least one stands |
| Repair | Auto-Repair Bay | at least one stands |
| Rebuild | the same Repair Bay at level 2 or more | puts lost walls, gates and turrets back from the lost list (`build_plan.gd`), at the normal price |
| Upgrade | Auto-Upgrader | at least one stands |
| Siren | **Siren Keeper** (new building, cat 7, act 3 price) | holds the dial the player chose, turns it down when the base is in trouble, back up when it is clear, also after a jam |
| Strike | Dawn Engine | lit; it already fires itself |

`Game.auto` (new, `scripts/systems/automation.gd`, class `Automation`) is the one place that answers: `jobs() -> Array` of `{id, name, on, hint}`, `running() -> bool` (all six), signals `job_changed(id, on)` and `self_running(on)`. Host decides, clients and late joiners get it, saves keep it. HUD and tests only read this.

## Hype: what effort does
After the Dawn Engine is lit, kills cannot rise by damage alone: supply is the limit (docs/BALANCE.md). So effort raises supply.
- `Game.hype` (new, `scripts/systems/hype.gd`, class `Hype`): `value` 0..1. Filled by what players do themselves: gun and gadget kills, weak points, sweeps aimed by hand, revives. It drains slowly, so half a minute of rest does not lose it. Turret, soldier and automatic sweep kills never fill it.
- `WaveDirector.flood` while lit: today's CALL at full Hype, clearly less at none (2.1 against 3.3). `RUSH` after First Light stays, so lighting it is still a jump of 3x.
- As built: Hype measures how much of the time somebody really fights, not how much a gun kills. Five hits, or one kill and two hits, on the crowd are a second of effort, never more than that per second and player. 40% of the last 20 s is a full meter. Empty to full 42 s at best, 20 s of rest free, then empty in 90 s. Hits only count within 15 s of moving, looking or pressing something new (no taped triggers). Revive +0.2 (one per minute), a sweep by hand up to +0.12. First Light hands over a full meter.
- `CALL_IDLE` 2.1 and `CALL` 3.3 in `dawn_engine.gd`; below 60% hall health Hype calls less, below 30% nothing.
- Every kill Hype brings must be one the base can take: a full meter never endangers a village that would win idle.
- Co-op: the crew shares one meter and one good player can fill it. Idle friends never lower it.
- The Colossus: the base alone beats it in about 5-6 minutes and the hall survives; a player on the weak points brings it to 2-4.

## Hands-off comfort
- Losing window focus does not pause the game while the village runs itself (setting "Keep playing in the background", on by default), and the screen does not go to sleep.
- After about 45 s without any input the camera flies slow, good-looking rounds over the battle. Any input gives control back at once. The player's body is safe meanwhile.
- A small, quiet panel shows the six jobs from act 3 on. All six: a banner, once.

## Who owns what
| Lane | Files |
| --- | --- |
| Automation | `automation.gd`, `build_passives.gd`, `drone_fleet.gd` (repair part), `siren_controller.gd`, the Keeper in `buildings.json` and its Blender model, hall and base survival in the Colossus fight |
| Effort | `hype.gd`, `dawn_engine.gd`, `colossus.gd`, the stat and achievements |
| Comfort | `hud_auto.gd`, the Hype meter's look, `idle_cam.gd`, focus and screen settings, summary lines, guide text |
| Idle tester | `bot.gd` option `--afk_from=lit|jobs|<seconds>`, `scripts/tests/test_idle.*`, all measuring |
| Balance (Late) | `ring_director.gd` and all other numbers |
