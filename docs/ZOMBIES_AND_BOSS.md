# Zombies, Siren Tiers, 1M Kill Curve & The Colossus

This document locks down **every enemy type**, **how the Siren Frequency Mixer controls spawn percentages**, **how we hit 1,000,000 kills in 1–2 hours at locked 60 FPS**, and the **final boss fight**.

---

## 1. The 5 Siren Frequency Tiers (Core Roster)

Players unlock higher channels on the **Master Siren Console** and shift the **100% spawn mix** in `10%` increments (`100/0 → 90/10 → 80/20…`).

| Tier | Siren Channel & Sound | Name | HP (1P) | Speed | Damage | Gold, and how often five times that | Visual Silhouette & Combat Role |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **T1** | Ch.1 — *Low Hand-Crank Hum* | **Shambler** | `20` *(2 Pistol hits)* | `3.6 m/s` | `10` | **`$8`**, 3% lucky | Lime-green round head, outstretched arms. Pure swarm fodder. |
| **T2** | Ch.2 — *Air-Raid Wail* | **Runner** | `55` | `6.2 m/s` | `16` | **`$24`**, 4% lucky | Lean amber silhouette, hunched sprint. Punishes slow turrets & unguarded flanks. |
| **T3** | Ch.3 — *Deep Coastal Foghorn* | **Bloater** | `180` | `3.0 m/s` | `38` + burst | **`$75`**, 5% lucky | Huge toxic-purple belly. **Bursts in `4.5m` acid splash on death** (damages walls if stacked right on gates!). |
| **T4** | Ch.4 — *Industrial Steel Klaxon* | **Armored Heavy** | `560` *(40% armor)* | `3.2 m/s` | `65` | **`$220`**, 6% lucky | Blue-steel helmet + shoulder plates. Shrugs off light guns; rewards Acid, Sniper, Tesla, Heavy Barracks. |
| **T5** | Ch.5 — *Sub-Bass Doom Pulse* | **Apex Juggernaut** | `2,200` | `3.9 m/s` | `160` | **`$700`**, 8% lucky | Towering horned crimson brute. Mini-boss energy — shakes ground & pays best. |

*(Kills by tier, `HordeManager.KILLS`: **1, 2, 3, 5, 10**. Coins and experience are multiplied by the same number. Owner, December 2026: one each took too long.)*

---

## 2. Special Variant Mutations (Spice Inside Tiers)

When **Siren Volume crosses `100%+`** (or inside Rings 3–4), a small percentage of spawns roll fun tactical variants so defenses stay varied:

| Variant | Spawns Within | Special Mechanic | Counter |
| --- | --- | --- | --- |
| **Wall-Leaper** | T2 (`12%` Ring 2+) | Can vault over `Lv.1 Wood Walls`! | Upgrade to `Lv.2+` / `Steel Walls` or put Watchtowers behind gates. |
| **Spitter** | T3 (`20%` Ring 2+) | Stops `18m` outside walls and lobs glowing acid orbs. | `Rail-Sniper`, `Mortar`, or player FPS picks! |
| **Sap-Bomb Carrier** | T3 (`10%` Ring 3+) | Glows bright orange and sprints straight at **Walls/Relays**. | `Frost Turret` slow + focus fire before gate contact. |
| **Banner Herald** | T4 (`10%` Ring 3+) | Buffs nearby zombies `+25%` move speed until killed. | Crisp glowing overhead banner — huge FPS target priority! |

---

## 3. Mini-Bosses

Each gate of the count (`GameState.boss_at`) stops the score until somebody rings the Siren (or three minutes have passed) and whoever comes is dead. The full million has six, at 5,000, 25,000, 75,000, 200,000, 450,000 and 750,000 kills. Numbers live in `boss_manager.gd` and the five files next to it.

| Who | What they are after |
| --- | --- |
| Siege Hulk | One charge for a player, the next for walls and relays |
| Tunnel Digger | Under the walls: a player, or a gun or house behind them, in turns |
| Acid Broodmother | The nearest building and the nearest player, in turns |
| Bomb Jester | From 24 m off: a volley for a building, the next for a player |
| Poker Bean | A hand of cards for a player, the next for a building |
| War-Horn Dreadnought | The Dawn Engine, then the Town Hall; players within its arms |

**The order differs from run to run.** `BossManager.order(GameState.dice())` draws it from the number behind the run, typed seed or not: the same on every machine, and after loading. How many come at a gate is fixed (`CALLS`):

| Kills | How many | Who may come |
| --- | --- | --- |
| 5,000 | one | Hulk or Digger |
| 25,000 | two of a kind | anyone but the Dreadnought |
| 75,000 | one | anyone |
| 200,000 | one | anyone |
| 450,000 | one and two of another kind | anyone |
| 750,000 | two of a kind | anyone |

Nobody waits at two gates in a row, and whoever has not come yet goes first, so every run with six gates or more meets all six. The 50,000 meets three different ones. `CALLS` also names the kind each part was made for: a stand-in makes up for three quarters of the difference in health (`LEVEL`), which leaves a gate at 0.76 to 1.32 times what it was. Scripted runs (`--test`, `--bot`) meet exactly the kinds in `CALLS`, unless `--order` or `--twist` asks for the drawn ones.

- **Pace:** none of them is ever faster than 3.4 m/s on foot (`BigEnemy.PACE`), a Shambler does 3.6. The Hulk's charge is faster, and its lane is painted. The Digger does 5 m/s below the ground, where it hurts nobody.
- **Painted attacks.** Red: leave. Gold: jump. Acid green: leave. Hulk: charge lane, bash disc, shock ring for whoever stands next to it. Broodmother: spit (three side by side from 60,000 kills), acid slice in front of her. Dreadnought: swat disc, slam disc, shock ring. Digger: the spot where it comes up (5 m, 1.6 s ahead), swat disc, slam disc. Jester: a disc for every bomb (4.2 m, 2.4 s ahead), shock ring. `test_boss --only=moves` checks that each can be walked out of.
- **Two models each:** `boss/<name>.glb` (5,000 to 12,000 triangles, Potato to Steam Deck) and `boss/<name>_hi.glb` (60,000 to 100,000, Medium and High), picked by `BigEnemy.art()`. Both come from `tools/blender/char_boss.py`; `char_hi.py` builds the fine one. Hit zones always come from the light one (`BigEnemy.boxes()`). Change a boss: build both.
- **Tunnel Digger** (`tunnel_digger.gd`): dives, runs as a mound of dirt for at most 8 s, comes up. Below nothing hurts it and no gun aims at it (`BigEnemy.buried`). Then it sits in the open for 5.5 s with its lamp on (x2.5, on top of the x2.5 for openings). A burst into the lamp during the dive stops it. Whatever goes wrong below, silence of the Siren and loading included, it comes up where it is.
- **Poker Bean** (`poker_bean.gd`, `poker_crew.gd`): deals three cards along painted lanes, five from 60,000 kills. Sends 6 to 12 little ones, small Runners behind cards. Every 15 s he shuffles (a hit in the eyes stops it): two wrong ones beside him, never more, all alike, his health bar covered. **Only the number tells:** the real one takes 35% of a hit, the wrong ones all of it. 3.5% of his health by players' hands calls him: they fold, and he is open for 4.5 s. A wrong one that falls bursts into four little ones; after 17 s all of them do. Towers do a quarter to the wrong ones and never call him. Card faces: public domain, see `tools/cards/CREDITS.md`.
- **The Siren hurries only whom it called.** Bosses, whoever comes with them and elite squads have a speed of their own (`HordeManager.bossed`).
- **Bomb Jester** (`bomb_juggler.gd`): 3 bombs a volley, 4 from 60,000 and 5 from 250,000 kills. They circle over its head for 1.6 s, fly, bounce once and lie there for 0.6 s. Each is a hit sphere of its own (`Bomb0`...), so every gun of a player can set it off, on any machine; the host decides. Within 8 m of the Jester that takes 10% of its health, once a volley, sets off all others it still has, and stuns it for 3.6 s, not more often than every 10 s. Towers do not shoot bombs. Come close and it backs away.
- **They bring their own:** the Broodmother hatches crawlers all the time, the Dreadnought comes with 10 Heavies and its horn calls up to 5 more.
- **Health** is the number in the file times `BossManager.GROWTH`, which follows the measured fire of a village on par: about half a minute of it, plus the way in. In a pair each has 75%, in a group of three 65%. Times the crew factor.
- **Damage to buildings** by kills: `BossManager.MIGHT`, x1.0 at 5,000 up to x6.5 at 750,000.
- **Furious:** after 50 s one hits x2.5 as hard, and every blow sends a ring through the village. On par it is nearly dead by then.
- **Town Hall:** one blow takes at most 25% of it, and all mini-bosses together need at least 45 s for a full one, longer once it is under 40%.
- **Limits:** however strong the guns, the base alone needs at least about 40 to 50 s, depending on the kind (`grit`); a player 90, 100 and 110 s on the hide and half that on a weak point. Both add up, and openings count x2.5.
- **It strikes first:** until its first blow has landed, or a good shot has stopped it, a mini-boss braces: under 40% health only a tenth of the damage counts. Hurt it on the way in and it hurries.
- **Stagger:** 4% of its health into the weak spot during a windup stops the attack, not more often than every 12 s. Stunned or kneeling, it takes x2.5 from everything.
- **Purse:** 20 seconds of what the village earns, and a full lens for a burning Dawn Engine. A group shares one purse.
- **Overdrive** calls a smaller one (health, damage and purse x0.5 to x1).

---

## 4. The 1,000,000-Kill Math Curve (Exact Benchmark!)

### Fast Solo Target: **~80 Minutes** (+5m Boss)
*(Cautious players: ~100–120m • Aggressive Co-op Squads: **45–60m**!)*

| Phase | Time Window | Duration | Avg Kills / Sec | Phase Kills | Cumulative Kills | Typical Siren Setup & Player Focus |
| --- | --- | --- | --- | --- | --- | --- |
| **1. First Night** | `0:00 – 15:00` | `900s` | `~5 / s` | `4,500` | `4,500` | `Lv.1 Siren (30–80%)`, `100% T1` → `90/10 T2`. FPS shooting, starter Walls & Watchtowers. |
| **2. First Push** | `15:00 – 35:00` | `1,200s` | `~30 / s` | `36,000` | `40,500` | `Lv.2–3 Siren (120–200%)`, `T1/T2/T3`. Barracks online, Ring 1–2 Relays, Scavenger Drones. |
| **3. The Machine** | `35:00 – 55:00` | `1,200s` | `~150 / s` | `180,000` | `220,500` | `Lv.4 Siren (250–350%)`, `T2/T3/T4`. Tesla Coils, Mortars, Flamer/Cryo kill-boxes, Ring 3. |
| **4. Extinction** | `55:00 – 80:00` | `1,500s` | `~520 / s` | `780,000` | **`1,000,500`** | `Lv.5–6 Siren (450–700%)` + Satellite Sirens + Overdrive. Artillery, Mega-Grinders, Orbital Beacon, `T5`. |
| **5. The Colossus** | `80:00 – 85:00` | `~300s` | Boss | — | **Victory!** | Siren explodes dead. All-out last stand before Colossus smashes Town Hall. |

*(Check math: `900×5 + 1200×30 + 1200×150 + 1500×520 = 4,500 + 36,000 + 180,000 + 780,000 = 1,000,500`!)*

### How We Render `520–1,500 kills/sec` at Smooth 60 FPS (Tech Design)
Nobody's PC should choke on 10,000 skeletal rigs at once! We solve it cleanly in **Godot 4** using two combined tricks:

1. **GPU-Instanced `MultiMeshInstance3D` Horde Renderer:**
   - Individual zombies are pure lightweight data structs in a flat pool array (`pos, vel, hp, tier, anim_phase`) — **no `CharacterBody3D` node per zombie!**
   - Up to **`2,500` live 3D zombies** render simultaneously in **just 5 draw calls** (1 MultiMesh per tier T1–T5!).
2. **Bigger ones are several kills:** 1, 2, 3, 5 and 10 by tier. The kill counter rips upward because thousands of real bodies are on the field: up to 7,400 alive at once, 500 to 1,000+ falling every second after the Dawn Engine lights.
3. **They hunt you first.** A zombie notices a player from 40 m, or from 75 m once the player is outside the base, and goes for them before the village. Whatever stands in between, like a tower you hide behind, gets torn down first.
   They run at 150% speed near their own portal and slow down evenly to a normal walk by the time they reach your base.
4. **The portal smells you.** The closer a player is to the enemy gate, the more the Siren calls: up to +50%, so 100% becomes 150% right at the portal. On Surrounded it grows with the distance from the base.
5. **Siren off means sleep, unless you leave.** With the Siren off every zombie sleeps. Step outside the base and those near you wake up and come. Go home and they lie down again. Shooting sleepers from inside the base pays only 20% gold, and the shooter is told; the kill still counts.
6. **Emergency stop** (`X`, or STOP in the Siren console; on a controller hold the Siren button). Works even while the dial is jammed: nobody new comes. Once the base is clear the Siren winds down and the rest fall asleep.


---

## 5. Final Boss: **The Colossus**

### Trigger Sequence (`Kills == 1,000,000`)
1. **Hard Stop on Siren:** The Master Siren pegs past redline, sparks violently, and **blows out its megaphone array** with a massive thunderclap.
2. **Two Seconds of Dead Silence:** All background noise cuts cleanly. Sky dims into deep crimson storm clouds.
3. **Earthshaking Roar:** The Colossus stands up in front of the middle gate, or 125 m from the Town Hall on the round map, **`32m` tall**.
4. **Final March:** Nobody comes but what it calls. It roars every 17 to 42 s, at random, and about 200 answer (300 and a tier higher once it is enraged; fewer in shorter games). Those kills come on top of the count. **Relax Mode is permanently locked out.**

### Looks
- **Skin:** on Medium and High he wears `boss_fine.gdshader` (rock from `assets/textures/rock.png`, moss, crawling heat, wet eyes), put on by `ModelLib.dress()` for the kinds in `BigEnemy.FINE`. Below Medium he keeps plain colors: on a weak built-in chip the skin costs about 6.5 ms a picture at 1080p.
- **He falls apart:** 272 numbered slabs break off as his health drops, near where you shoot, and the embers show (`slabs.gd`, on every quality). Only for the eye. The numbers are written into the model by `Slabs` in `tools/blender/char_boss.py`: build the light model first, then `char_hi.py`.
- **The arrival** has a soft background behind him from Medium on.

### Numbers (`colossus.gd`)
- **Health (1P):** 75 million at 1M plus 2% for each level above 30 (`PER_LEVEL`), 55% of that at 300K, 4.5% at 50K, three times it at 5M (`Colossus.health`); 2P x1.6, 3P x2.2, 4P x2.8. It follows the roster when somebody joins or leaves.
- **Walk:** 4.4 m/s, a quarter faster when enraged, never more than 6.6: faster than you walk, slower than you run. 20% slower from 25 m before the first building on. It tramples what is in the way (`TRAMPLE`) and throws while it walks (`ON_THE_GO`). Nothing pushes it back.
- **How it is beaten:** by the players. Nothing caps what a gun does to it: whoever farmed enough to melt it may (owner: "so be it"). Towers and everything else nobody fires by hand do a fifth of their damage (`TOWERS`), on top of the thick hide. Weak points take two to three times the damage.
- **Openings:** while it kneels or reels everything hurts it x1.7 (`open_mult`). That happens when a knee breaks (4.2 s, and 4% of its health at once), when its heart stops (3.6 s and 4%, again and again), and when a burst hits the Crown during any windup (2.6 s, not more often than every 26 s). Ordinary hits never make it flinch.
- **It never looks at the village.** There is no readiness check and no hidden number of towers to reach.
- **Whom it notices** (owner's rule): players inside a cone in front of it, 50 m long. 70 degrees wide far out, opening over the last 80 m before the Town Hall's own area, and 360 degrees inside that area. Areas opened by relays do not count. A still, pale light on the ground shows the cone (`BossSight`), neither red nor gold, because those mean "move".
- **What it does about them:** it goes for the nearest one it notices, around the Town Hall if need be. With nobody in the cone it walks on to the Town Hall and throws at guns on the way; **a hit from outside the cone does 1 damage** (owner's rule, `BLIND`), 2 s of grace after stepping out (`GRACE`), and a silent card over the crosshair says so (`HudSight`). Towers still scratch it from anywhere. At the hall with nobody in sight it goes looking for the nearest player. Its blows do nothing to the hall while somebody stands. Only when every player is down or dead does it turn to the Town Hall: a boulder every 5 s on the way, then its fists. A player who has not touched anything for a while counts as nobody.

| When | Phase | Weak points |
| --- | --- | --- |
| First | The Approach | Both knees x2, -10% speed for each broken one. Both gone: the ribs break open, Heart x2.5 |
| Then | Enraged | Eyes and Crown x3; +25% speed, shorter breaks (0.5 s instead of 1), most attacks come twice |

**Nothing but the Lava Beans goes by its health** (owner's rule). Rage comes at a random moment 25 to 50 s into the fight. The breaks between attacks and roars are random too (x0.6 to x1.5).

Its attacks on players, one at a time, never one of the last two again if another fits. Shares are of a player's full health, before the vest.

| Attack | Seen | Way out | Enraged |
| --- | --- | --- | --- |
| Swat | disc 5 m, 1.5 s | walk out, 55% | the same |
| Slam | disc 7 m, 1.7 s | walk out, 60% | a ring follows: jump |
| Sweep | slice 19 m, 1.9 s | sideways or back, 55% | a second one, 5 m further, 1.3 s later |
| Cracks | five lanes, 1.7 s | between them, 50% | four more in the gaps, painted as the first fall, 1.3 s later |
| Barrage | seven discs of 4 m, 3.1 s | between them, 50% | six more in the gaps, painted as the first fall, 1.3 s later |
| Boulder | disc 5.5 m, 2.8 s | walk out, 55% | the same |
| Leap | disc 8.5 m where a player stands 24 to 60 m away, crouch and flight 2.2 s, about every 11 s | run out of it | a gold ring follows: jump |
| Volley | eight discs of 3.6 m, one every 0.35 s, each where a player stands, 1.6 s | keep moving, or shoot the boulder out of the air (any hit), 35% each | fourteen |
| Lava rain | a boulder crushed over its head: for 4 s a new drop every 0.15 s, two discs of 1.7 m around every player, 1.3 s each. Every third drop is aimed where they will be if they go straight on | keep moving, look down, dash or turn, 16% each and not twice within 0.4 s; a burst on the Crown while it lifts stops it | 6 s, one every 0.1 s |
| Shock ring | gold, 1.7 s | jump, 45% | two, 1.3 s apart |

**Lava Beans** (owner's wish: "massive in numbers"): each time its health falls below 90, 75, 60, 45, 30 and 15% (marks on its bar; several skipped in one go are one burst) it holds its belly, leans back and spits out about 260 of them, 420 enraged, 35% more per friend, fewer in shorter games, never more than 900 at once. They land 13 to 60 m around it, not within 7 m of a player, and every one runs, never hops, at whatever is nearest: a player from any distance, or a soldier or building close by (15 m). Runners with half the health (`HordeManager.LAVA`, last kind in `zombies.json`), 7 m/s, so a sprint outruns them. The Siren does not hurry them. Standing still among them is death in about 4 s. A burst on the Crown while it holds its belly stops it. Code: `Colossus._spill`, `lava_spout.gd`; test: `test_lava`.

### Victory & Defeat Conditions
- **Victory:** Colossus HP reaches `0` → dramatic slow-mo collapse explosion → **Run Complete Summary Card** (time, Relax time, peak KPS, Siren stats, co-op MVP badges).
- **Defeat:** Town Hall HP reaches `0` → Town Hall crumbles → instant zero-friction **Restart Fresh Run** button.

### The land he comes over (`lava_land.gd`)
When the Siren bursts, the land goes flat and turns to lava from the enemy's end to the village (owner's wish: "the Colossus is angry"). Rock spurs, craters and the hill before the gates sink; trees, wrecks and the plants of the village go with them; the waterfalls run with lava. The lava is only a look and hurts nobody. A spur with a building on it stays, and so does a ledge under the gates and Dread Towers. He starts three areas behind the zombeans' nearest land (`BossManager.AREAS`), 190 m out on the round map.
