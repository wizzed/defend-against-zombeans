# One Million Zombies

> **Stylized 3D co-op FPS survival & automation roguelike.**  
> Command a village, crank the **Siren** to summon bigger hordes and tougher zombie tiers, push your walls outward into the Dead Zone, kill **1,000,000 zombies** as fast as possible — and stop **The Colossus** before it crushes your Town Hall.

---

## Core Hooks at a Glance

- **First-person with 2 round floating hands** — crisp, stylized low-poly 3D (zero heavy character rigging, instant readability, hilarious in co-op).
- **The Siren IS the spawner, tier mixer, and Relax Mode switch:**
  - `Volume = 0%` → **Relax Mode** (total ceasefire, zombies don't attack, soldiers hold fire, calm sky & wind, speedrun clock keeps ticking).
  - `Volume = 10% → MAX` → faster spawns, denser hordes, louder shockwave rings.
  - **5 Horn Frequency Channels** → unlock and blend zombie tiers (`100/0 → 90/10 → 80/20…`) right on the Siren console.
  - **Upgradeable (`Lv.1 → Lv.6`)** → physically grows taller with more megaphone cones, higher volume cap, and farther pull range.
- **Physical base expansion** — push outward from **Ring 0 → Ring 4** by placing **Forward Relays** that extend your build border, create teleporters, and act as loot depots.
- **Exponential automation** — grow from shooting 2-hit Shamblers with a Pistol to Barracks armies, Scavenger drone networks, Tesla kill-boxes, Artillery batteries, and orbital markers melting **500+ zombies/sec**.
- **Pure roguelike speedrun** — **zero outside-of-game meta-progression.** Every run starts fair and identical. Target **1–2 hours** fast solo, **45–75 minutes** with 2–4 co-op friends.
- **1,000,000-kill finale** — the Siren overloads and explodes, the sky turns crimson, and **The Colossus** marches straight at your Town Hall.

---

## Planning Documentation

| Document | What's Inside |
| --- | --- |
| [`docs/GDD.md`](docs/GDD.md) | Master Game Design Document — pillars, core loop, Siren & Relax Mode rules, Rings 0–4, economy, co-op, audio, visuals, UI/HUD, speedrun integrity |
| [`docs/WEAPONS.md`](docs/WEAPONS.md) | Complete Weapons, Tools & Personal Gear catalog — 7 weapon categories, 22 weapons, mobility/utility gear, crafting recipes, stat progression |
| [`docs/BUILDINGS.md`](docs/BUILDINGS.md) | Complete Buildings & Automation catalog — 8 categories, 30+ structures, upgrade trees, Siren upgrades, logistics & auto-repair rules |
| [`docs/ZOMBIES_AND_BOSS.md`](docs/ZOMBIES_AND_BOSS.md) | T1–T5 Siren frequency zombie roster, special mutations, mini-bosses, exact 1,000,000-kill math curve, and The Colossus boss fight |
| [`docs/ARCHITECTURE_GODOT4.md`](docs/ARCHITECTURE_GODOT4.md) | Godot 4 technical blueprint — folder structure, scene tree, `MultiMeshInstance3D` horde engine, ENet co-op authority, performance budgets |
| [`docs/MVP_TASK_LIST.md`](docs/MVP_TASK_LIST.md) | Full phased implementation checklist (Phase 0 Setup → Phase 6 Alpha & Release) with concrete acceptance criteria |

---

## Quick Target Snapshot

- **Engine:** Godot 4.x (GDScript)
- **Players:** 1–4 player Co-op (Host-authoritative ENet / Steamworks later)
- **Target Platform:** PC (Steam first; controller & Steam Deck friendly later)
- **Target Run Length:** 60–120 min fast solo • 45–75 min coordinated co-op
- **Status:** Pre-production / Full design locked — ready for Phase 0 Godot 4 scaffolding.
