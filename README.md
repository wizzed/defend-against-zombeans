# Defend against Zombeans

> **Stylized 3D co-op FPS survival & base-building roguelike.**  
> Command a village, crank the **Siren** to summon bigger hordes and tougher zombean tiers, push your walls outward into the Dead Zone, kill **1,000,000 zombeans** as fast as possible — and stop **The Colossus** before it crushes your Town Hall.

---

## Core Hooks at a Glance

- **First-person with 2 round floating hands** — crisp, stylized low-poly 3D (zero heavy character rigging, instant readability, hilarious in co-op).
- **The Siren IS the spawner, tier mixer, and Relax Mode switch:**
  - `Volume = 0%` → **Relax Mode** (total ceasefire, zombeans don't attack, soldiers hold fire, calm sky & wind, speedrun clock keeps ticking).
  - `Volume = 10% → MAX` → faster spawns, denser hordes, louder shockwave rings.
  - **5 Horn Frequency Channels** → unlock and blend zombean tiers (`100/0 → 90/10 → 80/20…`) right on the Siren console.
  - **Upgradeable (`Lv.1 → Lv.6`)** → physically grows taller with more megaphone cones, higher volume cap, and farther pull range.
- **Bigger zombeans count for more** — a Shambler is 1 kill, a Runner 2, a Bloater 3, an Armored Heavy 5, an Apex 10, and coins and experience grow with it. Turning up the dangerous channels is the fast way through.
- **They hunt you** — zombeans go for the player before the village, tear down whatever you hide behind, and the closer you get to their portal, the more of them come.
- **Emergency stop** — one key cuts the Siren. Clear your base and the rest fall asleep, until somebody steps outside.
- **Two maps, your choice at the start:**
  - **The Canyon** — a rectangular base at the bottom, one enemy fortress at the top. Every zombean comes down one hill. **Evil Towers** guard the gates, so nobody camps the spawn.
  - **Surrounded** — a round village in the middle of a valley, attacked from every side.
- **Physical base expansion** — place **Forward Relays** to take ground. On The Canyon they push one front line toward the fortress; on Surrounded they add ground on any side. Lose the relay and you lose the ground.
- **Every gun upgrades** — five levels (**Mk I → Mk V**) with a new perk at Mk III and Mk V.
- **The Dawn Engine** — a five-stage machine and the turning point of a run. Light it and the hunted become the hunters.
- **You are the main gun** — turrets, soldiers and helper drones back you up, but fighting wins faster and scores highest. Shooting fills the **Hype** meter, which calls more zombeans. Bosses come when you ring, or after three minutes, and they are yours to beat.
- **From pistol to armies** — grow from shooting 2-hit Shamblers with a Pistol to Barracks armies, Scavenger drone networks, Tesla kill-boxes, Artillery batteries, and orbital markers melting **500+ zombeans/sec**.
- **Every run plays differently** — pick a bean with its own rules, type or roll a world with its own rules, choose cards on the way up, and take the **weekly challenge** everybody shares. Seeds you earn grow a talent tree. A winning solo run is tuned for about **50–70 minutes**. Solo runs save, so you can stop and continue.
- **You call every boss** — at each milestone the count stops until somebody rings the Siren and beats what answers. Wait longer than three minutes and it comes anyway. Ring unprepared and it flattens the village.
- **1,000,000-kill finale** — ring one last time: the Siren explodes, the sky turns crimson, and **The Colossus** marches slowly at your Town Hall.
- **Four lengths** — 50,000, 300,000, 1,000,000, and 5,000,000 for those who have won the million, with giant versions of every zombean.

---

## Play It

- **From source:** open the folder in **Godot 4.7** and press F5.
- **Build it:** `tools/export.sh windows` (or `linux`) writes a standalone game to `build/`. Needs the Godot 4.7 export templates.

| Keys | |
| --- | --- |
| `WASD` `Shift` `Space` | Move, sprint, jump |
| Left / right mouse | Fire, aim or alternate fire |
| `R` `1`-`4` wheel | Reload, switch slot (the wheel does nothing while building) |
| `F` | Siren console, once you stand near it |
| `B` | Build mode: hold and drag for a row of walls, `R` rotates |
| `C` `Z` | In build mode: rebuild and repair what was lost, undo |
| `E` `G` | In build mode: upgrade (hold for everything in view), move the wall line up |
| `E` | Use: armory, relays, buildings, revive |
| `X` | Emergency stop for the Siren |
| `T` | Sell the building you look at (hold) |
| `G` | Throw a gadget |
| `Tab` (hold) | Co-op: scoreboard |
| `Enter` | Co-op: chat |
| `Q` or middle mouse | Co-op: point at something |
| `C` (hold) | Co-op: emote wheel, move the mouse to a face and let go |

**First minute:** open the Siren, turn it to 10%, shoot what comes, buy a Watchtower, turn it up.
Rebind anything in Settings. Controllers work in the whole game and its menus; button prompts switch by themselves.

---

## Planning Documentation

| Document | What's Inside |
| --- | --- |
| [`docs/GDD.md`](docs/GDD.md) | Master Game Design Document — pillars, core loop, Siren & Relax Mode rules, Rings 0–4, economy, co-op, audio, visuals, UI/HUD, speedrun integrity |
| [`docs/WEAPONS.md`](docs/WEAPONS.md) | Complete Weapons, Tools & Personal Gear catalog — 7 weapon categories, 23 weapons, mobility/utility gear, crafting recipes, stat progression |
| [`docs/BUILDINGS.md`](docs/BUILDINGS.md) | Complete Buildings & Automation catalog — 8 categories, 30+ structures, upgrade trees, Siren upgrades, logistics & auto-repair rules |
| [`docs/ZOMBIES_AND_BOSS.md`](docs/ZOMBIES_AND_BOSS.md) | T1–T5 Siren frequency zombean roster, special mutations, mini-bosses, exact 1,000,000-kill math curve, and The Colossus boss fight |
| [`docs/ARCHITECTURE_GODOT4.md`](docs/ARCHITECTURE_GODOT4.md) | Godot 4 technical blueprint — folder structure, scene tree, `MultiMeshInstance3D` horde engine, ENet co-op authority, performance budgets |
| [`docs/CONTRACTS.md`](docs/CONTRACTS.md) | How the code is actually put together: systems, commands and events, data files, test and bot tools |
| [`docs/MAPS.md`](docs/MAPS.md) | The two maps and how to write code that works on both |
| [`docs/BALANCE.md`](docs/BALANCE.md) | The five acts of a run and the numbers they are tuned to |
| [`docs/AUTOMATION.md`](docs/AUTOMATION.md) | How a village runs itself, what Hype does, and who owns which part |
| [`docs/STEAM.md`](docs/STEAM.md) | What is ready for Steam and the steps to switch it on |
| [`docs/MVP_TASK_LIST.md`](docs/MVP_TASK_LIST.md) | Full phased implementation checklist (Phase 0 Setup → Phase 6 Alpha & Release) with concrete acceptance criteria |

---

## Quick Target Snapshot

- **Engine:** Godot 4.x (GDScript)
- **Players:** 1–4 player Co-op (Host-authoritative ENet / Steamworks later)
- **Target Platform:** PC (Steam first), mouse and keyboard or controller
- **Target Run Length:** about 50–70 min for a solo win
- **Status:** `0.1` playable build. Solo and direct-connect co-op work; Steam is wired but off until there is an app ID ([`docs/STEAM.md`](docs/STEAM.md)).

The design documents hold the original numbers. **`data/*.json` is what the game uses**: prices, drops and Siren costs were rebalanced after simulated full runs, and `data/` wins where they disagree.

---

## Working On It

| | |
| --- | --- |
| `data/` | Every weapon, building, zombean, Siren level and achievement |
| `scripts/` | Game code, grouped by system |
| `tools/blender/` | Python that builds every model; re-run a script to regenerate its GLBs |
| `tools/sound/` | Physical models of instruments, voices and guns, and the village band that plays the music |
| `tools/test_all.sh` | All automated suites |
| `tools/net_test.sh` | Host plus clients on one PC |
| `tools/lost_test.sh` `tools/save_test.sh` | Dropped connections; saving and continuing |
| `tools/idle_runs.sh` | Whole hands-off games from a late save |
| `tools/bot_runs.sh` | A bot plays whole runs at high speed and logs the pacing |
