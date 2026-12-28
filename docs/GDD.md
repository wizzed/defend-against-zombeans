# Game Design Document — Defend against Zombeans

**Version:** 1.0 (Full Pre-Production Blueprint)  
**Engine:** Godot 4.x (GDScript)  
**Genre:** 3D First-Person Survival / Base-Building / Speedrun Roguelike  
**Players:** 1–4 Player Online Co-op (Solo fully balanced)  
**Platform:** PC (Mouse & Keyboard primary; Steam Deck friendly later)  
**Visual Style:** Stylized Low-Poly 3D — bright, readable, non-realistic (2 simple round floating hands in FPS)

---

## 1. High Concept & Design Pillars

> **Pitch:** You and your friends protect a tiny village surrounded by endless zombies. Crank the **Siren** to call bigger waves and mix in tougher, richer zombie frequencies. Hunt for currency and crafting mats, expand your fortress outward ring by ring, automate a war machine of Towers, Barracks, Drones, and Artillery — hit **1,000,000 kills** ASAP, and slay **The Colossus** before it flattens your Town Hall.

### Five Non-Negotiable Pillars

1. **The Siren Is Everything (Diegetic Control):**  
   One iconic physical machine replaces three dry menus. Its **volume knob** controls spawn rate AND toggles **Relax Mode (`0%`)**. Its **level** expands max volume and pull radius. Its **frequency channels** mix zombie tiers (`100/0 → 90/10 → 80/20…`).
2. **Pure Skill, Zero Meta-Progression:**  
   No permanent `+5% damage` unlocks outside a run. Every run begins from the exact same starter state so speedrun times (`1:08:42`, `0:52:19` co-op) are permanently fair and replayable.
3. **Physical Base Expansion (Not Just Numbers):**  
   Power is *visible on the landscape*. You start with a lone Town Hall inside a `28m` chalk line and physically push out to `230m` across Rings 1–4, turning empty fields into layered walls, humming turret grids, marching Barracks squads, and buzzing drone highways.
4. **Exponential Ramp to 1,000,000:**  
   You don't grind 1M kills one pistol shot at a time. The first 30 minutes build the engine; the last 25–40 minutes unleash a glorious automated meat-grinder crossing **500–1,500+ kills/sec**.
5. **Effortless Readability & Stylized Charm:**  
   First-person **2 floating round sphere hands** eliminate skeletal hand rigging overhead and give instant indie charm. Crisp silhouettes, high-contrast zombie tier colors, loud audio cues, and zero visual mud.

---

## 2. Core Gameplay Loop

```mermaid
flowchart TD
    A["Spawn at Town Hall (Siren 0% = Relax Mode)"] --> B["Plan & Build (Walls, Towers, Barracks, Scavengers)"]
    B --> C["Crank Siren Volume & Mix Horn Frequencies"]
    C --> D["Fight Hordes in FPS + Auto-Defenses Fire"]
    D --> E["Collect Coins ($) & Mats (SCR / COR / HRT)"]
    E --> F["Craft Better Guns & Gear at Armory"]
    E --> G["Expand Outward with Forward Relays (Rings 1-4)"]
    G --> H{"Upgrade Siren Lv / Tier Mix?"}
    H -->|Push Greedier| C
    H -->|Need Safe Rebuild| I["Dial Siren to 0% (Relax Mode)"]
    I --> B
    D --> J{"Kills == 1,000,000?"}
    J -->|No| D
    J -->|Yes| K["A PLAYER RINGS THE SIREN, OR 3 MINUTES PASS → The Colossus Spawns"]
    K --> L{"Kill Boss Before Town Hall HP = 0?"}
    L -->|Yes| M["VICTORY — Record Split Time & Run Stats"]
    L -->|No| N["DEFEAT — Instant Fresh Run"]
```

### Micro Loop (Every 15–60 seconds)
Shoot threats / patrol breaches → scoop coins & mats (or let Scavenger Drones haul them) → drop a Wall/Turret or top off ammo → glance at the kill/sec counter and Siren pulse.

### Meso Loop (Every 5–15 minutes)
Unlock a higher Siren frequency (`T1 → T2 → T3…`) → shift mix `+10%` (`90/10 → 80/20`) → push out to the next Ring with a **Forward Relay** → craft the next weapon tier → upgrade the **Master Siren** for higher max volume.

### Macro Loop (60–120 minutes Solo / 45–75 minutes Co-op)
Transition from **manual FPS survivor** → **fortress engineer** → **leader of a fighting village** → **Colossus boss last stand**.

---

## 2b. The Road (chapters)

A player said: "We need a direction. For now it's all brawl." So every run is a road of chapters. Each stretch up to a boss is one
chapter with a name, a reason and three jobs that get the village ready for that boss; the last one ends with The Colossus.
50,000 has 4 chapters, 300,000 has 6, one million 7, five million 10. The arc is always the same: first you shoot, then you
build, then you take land, and in the end the village runs itself.

- The card under the count shows the chapter and one job at a time, never the whole list. The pause screen shows the whole road.
- Nobody is forced: a chapter ends when its boss falls. All three jobs done pays a purse, once.
- A job stays done even if what was built is lost later.
- Words and numbers: `data/journey.json`. Rules: `scripts/systems/journey.gd`.

## 3. The Siren System & Relax Mode

The **Master Siren** stands beside the Town Hall (`x: 11, z: -8` from center). It is both a **3D landmark** and an **interactive console** (press `E` standing beside it, or press `F` from inside any owned Relay ring for remote tactical access).

### 3.1 Volume Dial (`0%` → Current Max Cap)
- **`0%` — Relax Mode (Automatic Ceasefire):**
  - All regular zombies stop attacking, cease advancing, and wander passively outside the current Build Border.
  - All Watchtowers, Turrets, Artillery, and Barracks soldiers **hold fire** (zero passive farming while safe).
  - Sky shifts to bright, sunny, peaceful daylight; harsh siren drones fade out to calm breeze & birdsong.
  - Players have unlimited time to neatly rebuild walls, plan kill-boxes, add helpers, craft gear, and coordinate in co-op.
  - **Speedrun Rule:** The **run timer KEEPS TICKING** during Relax Mode. Casual squads can relax as long as they want; speedrunners build *live* under fire to shave minutes off their PB.
- **`10% – MAX%` — Active Apocalypse:**
  - Spawn rate, max active horde cap, and ambient wind/lighting intensity scale smoothly with total effective volume.
  - **Overdrive Toggle (Lv.2+):** Temporarily boosts volume `+50%` for `45s` (`180s` cooldown) with `+35%` Coin drop bonus — huge for confident squads pushing a record pace. It brings zombeans only: a boss would freeze the horde and turn the rush into silence.

### 3.2 Anti-Cheese Safety Rules
1. **5-Second Spin-Down:** Dropping Siren from active to `0%` triggers a 5-second echoing reverb wind-down. Zombies already sprinting inside the inner ring remain aggressive for those 5 seconds before calming down.
2. **Breach Jam Lock:** The Master Siren **cannot be dropped to `0%`** while any hostile enemy is within `12m` of the Town Hall (or actively damaging the Town Hall). Clear the breach first, *then* calm the village.
3. **Rung Finale:** At `1,000,000` kills the count is full. More kills no longer count, the clock runs on, and a player rings the Master Siren when ready, or it goes off by itself after three minutes: it spikes past redline, explodes and stays dead while **The Colossus** marches. The mini-bosses at the milestones before are called the same way (see [LENGTHS.md](LENGTHS.md)).

### 3.3 Acoustic Frequency Mixer (Zombie Tier Control)
Instead of abstract difficulty sliders, players unlock **5 distinct siren horn channels** and allocate a **100% spawn mix** in **10% increments** (sum always equals `100%`):

| Channel | Sound Signature | Zombie Tier | Visual Hue | Unlock Feel |
| --- | --- | --- | --- | --- |
| Ch.1 | Low Hand-Crank Hum | **T1 Shambler** | Lime Green | Unlocked at start (`100%`) |
| Ch.2 | Air-Raid Wail | **T2 Runner / Sprayer** | Amber Yellow | First greed step (`90% T1 / 10% T2`) |
| Ch.3 | Deep Coastal Foghorn | **T3 Bloater / Acid** | Toxic Purple | Forces walls + spacing (`COR` unlock) |
| Ch.4 | Industrial Steel Klaxon | **T4 Armored Heavy** | Steel Blue | Forces AP / Tesla / Barracks tech |
| Ch.5 | Sub-Bass Doom Pulse | **T5 Apex Juggernaut** | Crimson Black | Drops `HRT` + massive `$` spikes |

Players can even **lower** a higher channel back down if they over-committed—meaning greedy mistakes hurt your wave *right now* rather than permanently bricking a 70-minute save.

### 3.4 Satellite Relay Sirens (Mid/Late Game)
Built in outer Rings 2–4 to **steer horde pressure**. Rather than zombies spawning evenly from 360°, a Relay Siren drags a weighted percentage of spawns directly toward its fortified kill-box corridor.

---

## 4. World Structure & Base Expansion (Rings 0–4)

The world is a stylized radial valley centered on the **Town Hall `(0, 0, 0)`**, ~`500m × 500m` playable area surrounded by impassable mountain cliffs.

| Ring | Radius from Center | Biome & Landmarks | Salvage Nodes & Natural Cover | Enemy Pressure |
| --- | --- | --- | --- | --- |
| **Ring 0** | `0 – 28m` | Starter Village Plaza (flat cobble + turf) | None — safe building core | Starter spawn edge begins outside `45m` |
| **Ring 1** | `28 – 60m` | Sunlit Meadow & Fence Ruins | Small **Scrap piles** | Basic T1–T2 angles |
| **Ring 2** | `60 – 105m` | Pine Perimeter & Abandoned Roads | Natural tree/rock chokepoints, **Scrap crates** | T2–T3 flanks & fast runner lanes |
| **Ring 3** | `105 – 160m` | Industrial Scrapyard & Bridges | High-ground ramps, **Mutant Core fissures** | High density hordes, Siege Brutes |
| **Ring 4** | `160 – 230m` | Dead Zone Scorched Crater | **Titan Heart altars** & mega-swarm spawns | Max wave density + **Colossus spawn edge** |

### How Expansion Works
1. You can **only build structures inside your connected Build Border** (shown as a glowing ground ring + on the minimap).
2. **Forward Relays** work like pylons: a circle of power to build in. In the canyon nothing at all, not even a relay, can be built on land whose red flags still fly; pulling down all flags of an area is the only thing that moves the border. In the valley a relay can stand anywhere and grows the base. Fences mark the edge on both maps.
3. Building a **Forward Relay** immediately:
   - Powers a circle (`24m`, on the round map `28m`) in which everything can be built.
   - Creates a **fast-travel pad** (`Hold E` → pick any Relay or Town Hall, `0.8s` zip) so returning to base never becomes a tedious jogging chore.
   - Acts as a **Scavenger Drone drop-off depot** so outer-ring loot travels short distances.
4. **Overrun Rule:** Outer Relays can be destroyed! When the last Relay that reaches a machine falls, that machine goes dark and does nothing until a Relay stands again. Walls and traps need no power.

---

## 5. Economy & Resource Design (4 Clean Resources)

Zero bloated 40-item inventory! Every pickup vacuums cleanly into the village bank (or via Scavenger Drones).

**No free salvage** (owner's rule, December 2026): taking a pile, a wreck, crystals or a supply drop is loud, with the Siren off as well. A pack digs itself out around it, sleepers within 45 m wake up, and outside the base the Siren rises faster. See `Ambush`. **Gold picked up outside is carried**: it counts once the player is home and lies where they fell if they go down.

**Gold is the only currency** (owner's rule, December 2026). Every zombean drops it, every price is in it. Now and then a kill is a lucky one and pays five times as much, more often on the higher tiers. Salvage, wrecks, fissures and raids pay gold too, more near the enemy and more later in the run.

### Co-op Bank Policy
- **Default: 100% Shared Village Pool.** Zero fighting over last-hits, zero awkward coin trading, fastest possible building synergy.
- Optional lobby toggle: `80% Shared / 20% Personal` (personal slice usable strictly at the Armory for guns/gear).

---

## 6. First-Person View & Controls (2 Round Floating Hands)

- **Viewmodel:** Two smooth, un-rigged **floating 3D sphere hands** shaded by scene lighting.
  - Idle breathing sway + walk bob + jump dip.
  - Weapon grip recoil, shotgun rack pop, minigun shake, railgun charge glow.
  - Building mode swaps right hand to a rotating translucent **3D hologram cube** of the selected structure, clapping both hands together on placement (`slam` juice!).
  - Relax Mode lets hands rest lower with subtle warm idle sway.
  - In **Co-op**, other players appear as charming **floating capsule body + round head + helmet/bandana + 2 round floating hands** holding their actual weapon!

### Keybindings (PC Default)

| Key | Action |
| --- | --- |
| `W A S D` | Move |
| `Shift` | Sprint (consumes light stamina, recharges fast) |
| `Space` | Jump (can hop over own Tier 1 walls!) |
| `Left Click` | Shoot / Primary fire / Place building |
| `Right Click` | Aim-down / Alt-fire (e.g., Grenade / Artillery Flare) / Cancel build |
| `R` | Hold after losing: restart. No gun is ever reloaded |
| `E` | Interact (Master Siren, Armory, Relay Fast-Travel, Revive teammate) |
| `F` | Open **Tactical Siren Console** (remote view inside Build Border) |
| `1 – 4` | Weapon slots (Primary, Secondary, Heavy, Tactical/Flare) |
| `B` | Toggle **Build Mode** (opens radial/hotbar categories + overhead tilt camera toggle) |
| `Tab` (hold) | Scoreboard |
| `Enter` | Chat |
| `C` (hold) | Emote wheel: move the mouse to a face, let go to send, let go in the middle to cancel |
| `V` | Switch between your own eyes and the view from above (D-pad down on a controller). Remembered; friends can each pick their own. No headshots from above |
| `Q` / middle mouse | Ping location / warn teammates (`Defend Here!`, `Push Relay!`, `Boss!`) |
| `G` | Quick drop Marker / Throw tactical gadget |

---

## 7. Co-op Design (1–4 Players)

Why co-op is genuinely **faster and funnier**:
- **Fixed Goal:** Always **1,000,000 zombies** regardless of player count (`1P = 1M`, `4P = 1M`). More players = faster real-time clear!
- **Emergent Roles (No Locked Classes):**
  - *The Architect* — builds concentric kill-boxes, wires Auto-Builders, tunes the Siren mixer.
  - *The Hunter* — sprints into Rings 3–4 harvesting `COR`/`HRT` and clearing mini-bosses.
  - *The Frontline Pusher* — leads Barracks squads outward planting Forward Relays.
  - *The Siren Gremlin* — cranks volume + Overdrive right when everyone's back is turned.
- **Fair Scaling:**
  - Regular zombie HP: `1.0x` (1P), `1.15x` (2P), `1.30x` (3P), `1.45x` (4P).
  - Colossus HP: `1.0x` (1P), `1.6x` (2P), `2.2x` (3P), `2.8x` (4P).
  - Currency per kill: `1.0x` (shared bank already speeds up building naturally!).
- **Downed & Revive:** Players at `0 HP` drop to one knee (`25s` bleed-out); teammates hold `E` (`2.5s`) to revive. Full bleed-out, or holding `E` to give up, respawns at Town Hall after `5s` (with a small `$` recovery penalty? **No — keep momentum! Just the 5s wait, zero lost gear**).

---

## 8. Visual Direction & Readability

- **Color Grading Shifts Dynamically:**
  - **Relax Mode (`0%`):** Crisp azure sky, soft green turf, golden sunlight, zero fog haze.
  - **Low–Mid Siren (`10–150%`):** Warm amber dusk, subtle volumetric dust, glowing yellow border ring.
  - **High–Max Siren (`150–700%`):** Deep sunset orange/slate storm sky, dramatic red Siren beacon sweep, heavy pulsing shockwave rings.
  - **The Colossus (`1,000,000`):** Dark crimson sky, occasional lightning flashes, ground-shaking dust plumes.
- **Outline / Silhouette Separation:** Zombies have clean dark torsos + bright tier-colored heads + glowing eyes so players spot a `T3 Bloater` inside a sea of `T1 Shamblers` in 0.1 seconds.
- **Floating Damage & Breach Alerts:** Thin directional red screen arc when the Town Hall or an outer Relay takes damage; crisp diegetic world icon pointing straight to the breach.

---

## 9. Audio Design

Audio is a **gameplay pillar** because of the Siren!
- **Fatigue-Proof Siren Architecture:** Never blast a continuous shrill whine for 90 minutes!
  - Instead, each frequency plays a **rhythmic, musical horn pulse** (spaced `0.9s–3.0s`) blended over a warm, low-pass-filtered atmospheric bed.
  - Dedicated **Siren Comfort Slider** (`20–100%`) in Audio Settings ducks harshness while keeping diegetic rhythm & pitch cues unmistakable.
- **Co-op Spatial Horror:** Hearing the **Deep Foghorn (T3)** suddenly echo across the valley from your Town Hall while you're alone in Ring 3 is peak comedy & tension.
- **Feedback Hits:** Crisp meaty headshot ticks, metallic armor ricochets (`T4`), juicy coin chime ladders (pitch-capped so 500 coins/sec sounds like a shimmering rain instead of clipping!), thunderous Colossus footsteps.

---

## 10. UI / HUD Layout (Minimal, Zero Clutter)

- **Top-Left:** Kill counter (`412,880 / 1,000,000`) + progress bar + live `kills/sec` readout.
- **Top-Center (Boss only):** Massive **THE COLOSSUS** HP bar + distance-to-Town-Hall (`m`).
- **Top-Right:** Run timer (`MM:SS.ms`), Town Hall HP bar, **Siren Status Pill** (`RELAX 0%` green / `SIREN 240%` pulsing red), **Overdrive** indicator.
- **Bottom-Left:** Compact Resource bar (`$`, `SCR`, `COR`, `HRT`) + Player HP/Armor + Stamina sliver.
- **Bottom-Center:** Active Weapon / Build Hotbar (`1–4` or build slots) + Ammo/Heat gauge.
- **Bottom-Right:** The one **map** (`radar.gd`): build border coloured by how each side holds, relays, breaches, squads, and marks on the rim for how many come from which side. Below it a plate with the state (QUIET, HOLDING, UNDER PRESSURE, BREACHED) and the number alive, above it a chip while somebody is outside: how high the danger is and how fast it climbs (`hud_front.gd`).
- **First run:** one line at the top says the one thing to do next (`guide.gd` decides, `hud_steps.gd` draws). Panels arrive when they first matter (`hud_show.gd`). Tests see everything at once unless they pass `--steps`.
- **Siren Console (`F`):** Volume slider + `0% Relax` / `Max` / `Overdrive` buttons + Siren Tower Upgrade button + Live **Spawn Mix Bar** with `+10% / -10%` channel buttons. The tubes themselves are sliders: click or drag.

---

## 11. Run Completion, Leaderboards & Zero Meta-Progression

**The score ranks runs** (owner's rule, December 2026; `RunScore`). A village may win by itself, but that is not what the game is about, and it ranks low.
- Every kill gives points by tier (1, 2, 4, 8, 16). A kill by a player counts ten times one by the village.
- Fewer towers: x2 with none, halved for every 30 guns and barracks that stood at once, x0.2 at worst. Selling them later does not help.
- Bosses: x1 when the village beat them, up to x2 when players did.
- Speed: x0.5 to x1.5 around a par of 24 minutes for 50,000 and 50 for a million.

Balance is judged with somebody who plays and fights the bosses. Fully hands-off wins are possible with a big village, not a goal.

When **The Colossus** dies before destroying the Town Hall:
- **End-of-Run Summary Card:**
  - Official Clear Time (`01:14:22.4`)
  - Time Spent in **Relax Mode** (`06:12`) — encourages live-build speedrun flexes!
  - Peak Kills/Sec (`1,420/s`) & Peak Siren Volume (`640%`)
  - Buildings Constructed & Total `$` Earned
  - Per-Player Co-op Fun Stats (*Top Slayer*, *Master Architect*, *Loot Goblin*, *Siren Gremlin* — player who raised volume the most!)
- **Local / Steam Splits:** Tracks PB per player count (`Solo`, `2P`, `3P`, `4P`) + Seed code (`#SEED`) for fair head-to-head races.
- **Strict Integrity:** **Zero permanent stat unlocks, zero battle pass, zero pay-to-win.** **Hand colors / town banners** are cosmetic and free for everybody from the first start (Settings, Game). Milestones earn badges, never looks or stats.

---

## 12. Out-of-Scope (Intentionally Excluded for MVP)

To guarantee we actually ship a killer game:
- No realistic human anatomy, gore dismemberment, or complex story campaign.
- No hunger, thirst, temperature, or sleep survival meters.
- No tedious conveyor-belt item sorting or 40-slot Minecraft inventory.
- No base power-grid wire spaghetti (power/supply flows cleanly via **Build Border connectivity** + optional **Generator Boosters**).
- No permanent meta-progression stat trees.

## Seeds

Seed 0, or nothing typed, is the normal game on random land. Any other number or word is its own version of the game: one kind and one mean change, a zombean that turns up more often, a boss order, two guns and one building on sale, and its own sky. The same seed is always the same game.

**The menu says what a world does** as soon as it is typed or rolled with the dice: the good thing in green, the mean thing in gold, then what is on sale, who comes more often and the sky. The co-op lobby and the pause screen say it too. (It was a secret until December 2026; the owner changed that.)

**Every world but 0 is a predictable run** (owner's rule, December 2026). Each decision rolls dice of its own, made from the seed and a count (`GameState.rolls`), so nothing else that is rolled meanwhile can change it: the land, the cards and the new cards after a reroll, who waits at each gate and what a boss does next, the order of the elite squads and their doors, the outside jobs and where they lie, ambushes, giants and lucky coins. What the player does still matters: where the next job lies depends on how far the village has grown. World 0 gets a new number every time. Test: `test_seed`.

Typed seeds count for your own records, which show the seed, and for badges. They are not sent to the online boards, because some are kinder than others. Data: `data/twists.json`. Code: `scripts/systems/seed_twist.gd`. Tests: `test_twist`, pictures: `view_twist`.

## Beans, the weekly challenge and the pace

**Beans.** Every player picks who they play (`data/beans.json`, `scripts/systems/beans.gd`). Each one has one strong point and one real price: the Lone Gun hits 80% harder but builds no turrets, the Foreman doubles the turrets around them but fires no gun, the Boom Bean, the Sergeant, the Coffee Bean, and the Plain Bean without any rules. In co-op everybody keeps their own bean, so a Lone Gun can stand behind a Foreman's towers. The records name the bean.

**Weekly challenge.** One world, map, length (50,000) and bean for everybody, new every Monday (UTC), worked out from the week number alone, so no server is needed (`scripts/systems/weekly.gd`). It has two kind and two mean changes, all told openly, and its own best score on this computer. An online board waits for Steam.

**Flood.** The horde answers a new percentage at once, with no build-up, and the rate is steady at every volume. Above 200% they are fewer and tougher instead of filling the screen (`WaveDirector.bundled`): each counts as about 2 kills at 300%, 4 at 500% and 5 at 900%, with the health, coins and experience of as many. The rate is steady at every volume (owner's rule, December 2026): no lulls, no clumps, no crowd limit but the 7,600 the game can hold, and a stampede only means that all of them take one road (`test_steady`). About 50 a second at 200%, 155 at 300%, 400 at 500%, 580 at 900% (`WaveDirector.CURVE`).

**Kept speed.** Each zombean keeps the speed of the Siren it was called with until it dies, also when the dial goes down.

**Pace.** The louder the Siren, the faster they run: normal up to 100%, x1.5 at 200%, x1.8 at 400%, x2 at 900% and never more, war horns and banners included. It goes by the percentage on the screen, whatever the size of the dial. The console shows it. Bosses keep their slow walk. With boss rage and the war horn on top it never passes x4.5.

**Cards.** Cards that only moved a number a little are retired (`"old": true` in `data/boons.json`; saved runs keep them). New ones change how you play: standing still, jumping, holding your fire, running low on ammo, a loud Siren, long kill streaks.

## Talents and seeds (progression)

**Levels** come from experience (owner's rule, December 2026) and go from 1 to 30 (`Boons.need`, fitted to full games with `tools/fit_xp.py`). The crew shares one level. Every level adds 2% health and 2.5% damage to every bean. Every turret hits 5% harder per level (2.45 times at level 30, `Boons.towers()`), so the village keeps up, and guns with their picks stay ahead. **Picks** (owner's rule, December 2026): at every level that deals no cards each bean also picks two stats (the same one twice if it likes) for itself, always the same six: health, move speed, gun damage, attack speed, max ammo, healing (`Boons.STATS`, `StatScreen`). Nobody votes, and what is not picked waits.
- Each kind gives its own: 10, 16, 28, 45, 80. Giants give twice as much, titans four times, elites thirty times. A boss gives half a level.
- Tougher ones give more: twice the health is 1.41 times the experience.
- What the village kills gives 35%.

**The bounty** is each player's own row of kills. It breaks after 1.5 seconds without one, and a bar under the crosshair runs down towards that. From 10 kills on it makes their kills worth x1.25, then x1.5 at 25, x2 at 60, x2.5 at 150 and x3 at 400.

**Cards.** Eleven of them deal three cards. Cards from level 10 on are grade II and from level 20 on grade III: the same card, worth 1.5 and 2.1 times as much. The rail under the health bar shows the way to the next card.

**Mini-bosses drive the horde on.** While one lives every zombean is 10% (first gate) to 50% (last gate) faster, harder and tougher, and the Siren keeps calling. The crew turns it down or fights both (owner's rule).

**Getting up again** happens on the nearest empty ground of the base, never on zombeans or beside a boss (`BuildSystem.quiet_spot`).

Every game earns **seeds**, won or lost: some for kills, 3 for each mini-boss, more for a win (about 29 for a won 50,000, 83 for a won million). Planted in the main menu they grow talents on one great tree over the whole window: wheel, pinch or right stick zoom, dragging moves. 1,000 seeds can be in the ground at once, about a fifth of the tree, and digging up is free, all of it or one rank with a right click.

- 225 talents on a trunk and a fan of eleven boughs (owner's rule, after Survive Against Zombeans): all start from one hub, are equally long and evenly spaced, the general ones in between the elements. Each runs over three talents to a knot and splits into straight limbs, so that all tips make one round edge. An element has three: for yourself, for its class of guns with the big talent at the tip, for towers. A general one has two. A talent opens once one next to it has grown, whichever way you came, and bridges join neighbouring boughs.
- **Seven elements**, each with a class of guns: Fire (heavy weapons), Sun (pistols), Storm (rifles), Wind (SMGs), Frost (snipers), Acid (sprayers), Earth (shotguns). One limb ends in a flower with an effect of its own, and at the tip of the middle one sits a big one that changes how those guns play, often at a price.
- **Four general boughs** in between: Gunner, Veteran, Builder, Commander. An old garden keeps what still hangs together and gets the rest back.
- The tree is made by `tools/talents/make_tree.py`. Rules: `scripts/systems/talents.gd`. Page: `scripts/ui/talent_page.gd`. Tests: `test_talents`, `test_talents_net`, pictures: `view_tree`.

Whose a talent is stands on its card:

- **Always yours**: whatever improves the player works everywhere, also as a guest. The host is told, so that it can allow for it.
- **When you play solo or host**: whatever touches buildings and coins (owner's rule).
- **The crew uses the best one**: experience and levels (owner's rule). It raises the last level from 30 up to 100: the same road in more steps, with the cards spread over all of them. Levels past 30 add 2% health and damage each, 3.56 times as much at level 100. The crew shares its levels, so of each veteran talent the best rank anybody brings counts for all, and stays when its owner leaves.
- A new player without talents has to be able to win the 50,000. 5,000,000 may expect some.
- Every win counts for the high scores, with or without talents (owner's rule). A win without any talent in the crew also counts for the No talents board.

The number that decides a run's twists is called **World** in the game, so that "seeds" means one thing. In the code it is still `run_seed`.

From 300,000 up **every kind gets used to you** (`HordeManager.learned`): the more Shamblers have died, the more health the next one has, and the same for each kind by itself. About x2.0 after 2% of the goal, x3.4 after 10%, and steeply more once a kind has given more than its fair share (`FAIR`). So one kind and first-day guns never win a run: the next kind up is fresh and pays better. The Siren desk shows it as a red x2.3 on each horn. First Light takes most of it back. The 50,000 is the easy game: nothing makes zombeans tougher there, not even a bigger Siren, and its card says so.

Also from 300,000 up the horde gets 6% tougher and hits 12% harder with every mini-boss that falls (`GameState.grit`, `fists`). The 50,000 leaves that out, but its bosses are as vicious as any (owner: "Be vicious. No need to cater for weak players").

Every extra player makes the horde larger, 25% tougher and 15% harder hitting, and gives every boss 75% more health. When somebody leaves it eases again.

Data: `data/talents.json`. Code: `scripts/systems/talents.gd`, `scripts/ui/talent_page.gd`. Tests: `test_talents` (needs `--talents --grit`), `test_talents_net` through `tools/pair_test.sh`.
