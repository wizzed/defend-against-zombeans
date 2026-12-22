# Complete MVP Task List & Production Roadmap

This is the full, ordered execution checklist from **empty repo → playable solo MVP → full weapon/building automation → co-op → Steam-ready 1.0**.  
Every phase produces a **playable build** you can test immediately in Godot 4!

---

## Legend
- `[ ]` Not started
- **P0** = Must-have for playable MVP vertical slice
- **P1** = Full 1M-kill core game experience
- **P2** = Co-op, polish & launch depth

---

## Phase 0 — Project Setup & Foundation (`Week 1`)
- [ ] **P0** Initialize Godot 4.x project (`project.godot`, InputMap for `WASD`, `Space`, `Shift`, `LMB`, `RMB`, `R`, `E`, `F`/`Tab`, `B`, `V`, `Q`, `1–4`).
- [ ] **P0** Create folder layout from [`ARCHITECTURE_GODOT4.md`](ARCHITECTURE_GODOT4.md).
- [ ] **P0** Define custom `Resource` schemas: `WeaponData`, `BuildingData`, `ZombieTierData`, `GearData`.
- [ ] **P0** Set up autoload singletons: `GameState`, `Economy`, `AudioManager`, `NetworkManager` (stubbed for solo first).
- [ ] **P0** Build stylized low-poly world greybox (`world.tscn`): radial valley ground, Rings 0–4 markings, mountain cliff boundary, Town Hall placeholder, lighting & dynamic sky environment.
- [ ] **P0** Create **Acceptance Gate:** Press Play → stand in sunlit village looking at Town Hall & Master Siren at steady 60+ FPS.

---

## Phase 1 — FPS Player, 2 Round Hands & Core Gunplay (`Week 1–2`)
- [ ] **P0** `player_controller.gd`: smooth FPS movement, sprint, jump (can clear Lv.1 Wood Walls), gravity, mouse look + sensitivity setting.
- [ ] **P0** `round_hands_rig.gd`: **2 simple round 3D floating sphere hands** with idle breathing, walk bob, sprint tilt, jump dip, recoil kick, reload dip, build-cube clap/slam animation.
- [ ] **P0** `weapon_controller.gd`: hitscan raycast, projectile lob (grenade/rocket), ammo/reload, spread, headshot multiplier, recoil shake, muzzle flash light, pooled tracer beams.
- [ ] **P0** Implement starter MVP weapons (see [`WEAPONS.md`](WEAPONS.md)):
  - [ ] `Rusty Pistol` (2-hit T1 body, 1-hit head)
  - [ ] `Pump Shotgun` (knockback spread)
  - [ ] `Twin Revolvers` (dual round hands alternating!)
  - [ ] `Assault Carbine`
  - [ ] `Rotary Minigun`
  - [ ] `Singularity Railgun` (full lane pierce)
- [ ] **P0** Implement `Repair Wrench` (Slot 4) + quick repair/sell interactions.
- [ ] **P0** Add hitmarker UI, headshot audio tick, crosshair expansion.
- [ ] **P0** Create **Acceptance Gate:** Running around shooting dummy targets with crisp 2-round-hand animations feels genuinely juicy.

---

## Phase 2 — High-Scale Horde Engine & The Siren (`Week 2–3`)
- [ ] **P0** Build `horde_manager.gd`: SoA flat-array zombie pool (`MAX_ACTIVE = 2,500`), spatial hash grid (`6m` cells), movement toward Town Hall / nearest wall blocker / player aggro, light crowd separation.
- [ ] **P0** Build `horde_renderer.gd`: `5× MultiMeshInstance3D` (one per tier `T1–T5`), distinct low-poly meshes/colors, white hit-flash custom data, GPU vertex walk bob.
- [ ] **P0** Create `ZombieTierData.tres` for all 5 Siren channels:
  - [ ] `T1 Shambler` (20 HP, 2 Pistol hits)
  - [ ] `T2 Runner` (fast flanker)
  - [ ] `T3 Bloater` (death acid splash)
  - [ ] `T4 Armored Heavy` (40% armor plating)
  - [ ] `T5 Apex Juggernaut` (horned mini-boss, drops `HRT`)
- [ ] **P0** Build `siren_controller.gd` + 3D **Master Siren Tower** (`Lv.1 → Lv.6` physically adds mast height & spinning megaphone cones + expanding ground shockwave rings!).
- [ ] **P0** Implement **Volume Dial (`0%` → MAX)** where **`0%` = Relax Mode** (ceasefire, calm sky/breeze, soldiers/turrets hold fire, speedrun clock keeps ticking).
- [ ] **P0** Implement **Anti-Cheese Locks**: 5s reverb spin-down, Breach Jam Lock (`< 12m` from Town Hall), permanent lock on Boss spawn.
- [ ] **P0** Implement **Horn Frequency Mixer UI** (`10%` steps: `100/0 → 90/10 → 80/20…`, live color bar, unlock new horn channels).
- [ ] **P0** Implement **AudioManager Siren Stem Mixer**: 5 rhythmic horn stems + Comfort Slider + Relax ambience transition.
- [ ] **P0** Dynamic sky/fog grading lerping cleanly between **Relax (`0%`) → Active Dusk → Max Redline → Boss Crimson**.
- [ ] **P0** Build `loot_manager.gd`: pooled `MultiMesh` coins/mats (`$`, `SCR`, `COR`, `HRT`), player magnet pull, overflow auto-bank, pitch-capped coin chime rain.
- [ ] **P0** Create **Acceptance Gate:** Spawn `1,000+` 3D zombies at `60 FPS`, toggle `0%` Relax Mode seamlessly, shift `T1/T2` `90/10 → 80/20`, hear & see the Siren react instantly.

---

## Phase 3 — Base Building, Expansion & Automation (`Week 3–5`)
- [ ] **P0** Build `build_system.gd`: snapping grid + `45°` rotation, green/red translucent 3D ghost preview, **Build Border ring validation**, `80%` sell refund (`100%` during Relax within `15s`).
- [ ] **P0** Implement **`V` Overhead Build Camera** (smoothly rises/tilts above player for clean wall layouts & returns instantly to FPS).
- [ ] **P0** Implement **MVP Core Buildings** (see [`BUILDINGS.md`](BUILDINGS.md)):
  - [ ] `Town Hall` (upgradeable HP/aura, lose condition)
  - [ ] `Armory / Forge` (craft weapons & upgrades)
  - [ ] `Wood Wall`, `Reinforced Gate`, `Steel Bunker Wall`
  - [ ] `Watchtower`, `Twin Gatling Turret`, `Flamer Pillbox`, `Frost Turret`, `Arc Tesla Coil`, `Mortar Pit`
  - [ ] `Forward Relay` (places outside border, expands radius `+28m`, fast-travel menu, drone depot!)
  - [ ] `Scavenger Drone Hub` (flying yellow bots auto-sweeping drops)
  - [ ] `Rifle Barracks` + `Forward Rally Flag` (3D blue-helmet soldiers patrolling & pushing!)
- [ ] **P0** Build `turret_system.gd` using `HordeManager` spatial grid (target closest / highest-HP priority).
- [ ] **P0** Build `unit_manager.gd` for Barracks soldiers & Scavenger/Repair drones.
- [ ] **P0** Add **Minimal HUD + Minimap Radar** (`hud.tscn`): Kills / `1,000,000`, `KPS`, Timer, Town Hall HP, Resources, Siren status pill, Rings/Relays/Breach alerts.
- [ ] **P0** Add directional red breach indicator arrow pointing toward attacked Town Hall / outer Relays.
- [ ] **P0** Create **Acceptance Gate:** You can play a complete **0 → 100k** loop: Relax build → crank Siren → expand to Ring 2 with Relays → watch Towers, Barracks & Drones automate income and kills.

---

## Phase 4 — Full 1,000,000-Kill Content, Boss & Balance (`Week 5–7`)
- [ ] **P1** Add remaining **Weapons** from [`WEAPONS.md`](WEAPONS.md) (`Double-Barrel`, `Auto-Flak`, `Scrap SMG`, `Vector`, `Akimbo Plasma`, `Marksman`, `Anti-Materiel Sniper`, `Hyper-Pulse DMR`, `Flamethrower`, `Cryo Sprayer`, `Acid Hose`, `Grenade Launcher`, `Quad Rocket Pod`, `Arc Tesla Cannon`, `Heavy Magnum`, `Burst Autopistol`).
- [ ] **P1** Add **Slot 4 Gadgets** (`Frag Grenade`, `Decoy Boombox`, `Artillery Flare`, `Cryo Mine`, `Orbital Ion Marker`).
- [ ] **P1** Add **Personal Gear Upgrades** (Armor Vest, Dash/Jump-Pack Boots, Loot Magnet/Relay Uplink, Grip/Cyber Hands).
- [ ] **P1** Add remaining **Buildings & Automation**:
  - [ ] `Heavy Artillery Battery` (responds to `Artillery Flare`!)
  - [ ] `Rail-Sniper Tower`, `Laser Prism Spire`
  - [ ] `Satellite Relay Siren`, `Acoustic Amplifier`, `Hush Wall`
  - [ ] `Heavy Relay Citadel`, `Boost Jump Pad`, `Portal Link Pair`
  - [ ] `Titan Bastion Wall`, `Spike Strip`, `Cryo Slow Pit`, `Sawblade Grinder`
  - [ ] `Shotgun Breach Squad`, `Rocket Bay`, `Field Medic Tent`
  - [ ] `Auto-Repair Drone Bay`, `Auto-Upgrader Relay`, `Overclock Beacon`, `Magnet Collector Pylon`
  - [ ] `Salvage Refinery`, `Ammo Crate`, `Armory Link`
  - [ ] **Super-Structures:** `Mega Meat-Grinder Gate`, `Aegis Shield Dome`, `Orbital Ion Beacon`
- [ ] **P1** Add **Special Zombie Variants** (`Wall-Leaper`, `Spitter`, `Sap-Bomb Carrier`, `Banner Herald`) & **Rings 1–4 Salvage Nodes** (Scrap piles, Core fissures, Titan altars).
- [ ] **P1** Implement **Swarm Compression Packs** (`5x`, `10x`, `25x` dense packs at Lv.4+ Siren) + optional **"Strict 1:1 Body Mode"** lobby toggle.
- [ ] **P1** Implement **Siren Overdrive** (`+50%` vol, `45s`, `+35% $`) & **150k/300k/450k/600k/750k/900k Mini-Bosses**.
- [ ] **P1** Build **`The Colossus` (`colossus.tscn`)** & 1,000,000-kill trigger sequence:
  - [ ] Siren overload explosion + 2s dead silence + crimson storm shift
  - [ ] 32m towering low-poly boss marching from Ring 4 crushing walls
  - [ ] **3 Weak-Point Phases** (Ankle/Knee breaks with `7s` stun → Exposed Chest Heart Core `2.5x` → Crown/Eyes Rage `3.0x`)
  - [ ] Victory slow-mo collapse & Defeat crumble sequence
- [ ] **P1** Build **`run_summary.tscn`**: Clear Time, Relax Mode Time, Peak KPS, Peak Siren Vol, Seed code, Local PB splits.
- [ ] **P1** Add **Dev/Balance Cheat Panel** (debug-only: `100x` kill mult, grant `$`, jump to Boss, spawn wave) to balance the **80-minute solo math curve** rapidly.
- [ ] **P1** Create **Acceptance Gate:** Complete end-to-end solo run from `0 → 1,000,000 → Colossus defeated` feels exciting, readable, and lands in the **60–120 min** sweet spot.

---

## Phase 5 — 2–4 Player Co-op Networking (`Week 7–9`)
- [ ] **P2** Implement Host / Join lobby UI (`ENetMultiplayerPeer`, IP/code connect, 1–4 players, Seed selector, Shared vs 80/20 bank toggle).
- [ ] **P2** Replicate `remote_player.tscn` (capsule body, helmet, **2 floating round hands holding actual weapon**, name tag, ping indicator).
- [ ] **P2** Sync predicted client shooting → Host `HordeManager` hit validation → tracer/kill VFX broadcast.
- [ ] **P2** Sync quantized zombie snapshots (`10–15 Hz`), buildings/upgrades/relays, shared Economy, **Siren Console changes** (so everyone hears the friend cranking the Deep Foghorn!).
- [ ] **P2** Implement **Downed & Revive** (`25s` bleed-out, hold `E` `2.5s` to revive, `10s` Town Hall respawn on bleed-out).
- [ ] **P2** Add **`Q` World Pings** (`Defend`, `Push Relay`, `Mini-Boss`, `Need Help`).
- [ ] **P2** Balance **Co-op HP Scaling** (`1.0 / 1.15 / 1.30 / 1.45` mobs; `1.0 / 1.6 / 2.2 / 2.8` Colossus) — always **1,000,000 kills**!
- [ ] **P2** Add Co-op Fun MVP Badges on End Summary (*Top Slayer*, *Master Architect*, *Loot Goblin*, *Siren Gremlin*).
- [ ] **P2** Create **Acceptance Gate:** Full 2–4 player test run reaches 1,000,000 kills & defeats Colossus cleanly with `< 150 KB/s` bandwidth and zero desync soft-locks.

---

## Phase 6 — Juice, Polish, Audio & Steam-Ready Alpha (`Week 9–12`)
- [ ] **P2** Polish 3D low-poly models, warm stylized palette, ambient dust, glowing Siren beacon sweep, footstep camera shake for Colossus.
- [ ] **P2** Audio mastering pass: punchy layered gunfire, metallic armor ricochets, fatigue-proof Siren comfort mix, hit/kill combo feel, relaxing acoustic ambience at `0%`.
- [ ] **P2** Settings menu: Audio (Master / SFX / **Siren Comfort**), Graphics (Shadow/Fog/Strict 1:1 toggle), Mouse Sensitivity, FOV, Keybind rebinding.
- [ ] **P2** Cosmetic-only milestone unlocks (no power!): Hand colors & Town Hall banners for *Sub-60 Clear*, *Zero Relax Clear*, *4P Co-op Clear*.
- [ ] **P2** Steamworks integration (`GodotSteam` — lobbies, friend invites, cloud PBs, global speedrun leaderboards by player count).
- [ ] **P2** External playtest with 10+ solo/co-op players → tune economy costs, `T1–T5` ramp, and Siren audio comfort.
- [ ] **P2** Package **Windows/Linux Demo Build** (e.g., *100,000 Zombie Demo* capped at Ring 2 + Mini-Boss!) for Steam Next Fest / creator outreach.

---

## Suggested Immediate Next Sprint (First Playable Build!)
If you want the fastest possible "this is FUN!" moment inside Godot 4:
1. Phase 0 skeleton (`project.godot`, `world.tscn`, Town Hall, Siren Tower)
2. Phase 1 player + **2 round hands** + Pistol & Shotgun
3. Phase 2 `HordeManager` + `T1/T2` `MultiMesh` + **Siren `0%` Relax / `90/10` mixer**
4. Phase 3 `Wall`, `Watchtower`, `Barracks`, `Scavenger Hub`, and **`Forward Relay`**
5. Playtest *that* core loop before building the remaining 16 weapons & 20 buildings!
