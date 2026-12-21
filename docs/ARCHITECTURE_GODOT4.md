# Godot 4 Technical Architecture

This document defines the clean, scalable **Godot 4.x (GDScript)** architecture for **One Million Zombies** — built for fast solo/AI iteration, **thousands of simultaneous 3D zombies at 60 FPS**, and smooth **1–4 player co-op**.

---

## 1. Engine & Renderer Choice

- **Engine:** Godot 4.3+ (GDScript — clean, rapid MVP, zero compile waits)
- **Renderer:** `Compatibility` or `Forward+` (Low-poly stylized lighting looks crisp on both; `Forward+` gives nicer glow/fog/shadow polish on PC while keeping a clean downgrade path for low-end laptops / Steam Deck!)
- **Physics:** Default Godot Physics / Jolt 3D (`godot-jolt` optional later). **Crucial rule:** *Zombies do NOT use `CharacterBody3D` or rigidbody physics!* They run inside a pure data-driven `HordeManager` with spatial grid hashing.

---

## 2. Repository Folder Structure

```text
one-million-zombies/
├── project.godot
├── README.md
├── docs/                           # GDD, catalogs, architecture, task list
├── assets/
│   ├── meshes/                     # Low-poly GLB / generated primitive meshes
│   ├── materials/                  # Shared stylized matte/emissive materials
│   ├── audio/
│   │   ├── sfx/                    # Guns, hits, coins, wrench, explosions
│   │   ├── siren/                  # 5 rhythmic horn channel stems + overload SFX
│   │   └── ambience/               # Relax breeze/birds, storm wind, Colossus roar
│   └── ui/                         # Icons, fonts, crosshairs, theme (.tres)
├── data/                           # Pure data-driven Resources (.tres)
│   ├── weapons/                    # WeaponData.tres (22 weapons + gadgets)
│   ├── buildings/                  # BuildingData.tres (all 8 categories)
│   ├── zombies/                    # ZombieTierData.tres (T1–T5 + variants)
│   └── gear/                       # Armor, boots, magnet, gloves upgrades
├── scenes/
│   ├── main.tscn                   # Entry: menu / lobby / transition
│   ├── world.tscn                  # Main playable radial valley (Rings 0–4)
│   ├── player/
│   │   ├── player.tscn             # CharacterBody3D + Camera3D + 2 round hands
│   │   └── remote_player.tscn      # Co-op avatar (capsule + head + 2 round hands)
│   ├── structures/                 # Town Hall, Siren Tower, Armory, Relays, Walls, Turrets
│   ├── boss/
│   │   └── colossus.tscn           # 32m multi-hitbox final boss (knees, chest, head)
│   └── ui/
│       ├── hud.tscn                # Kills/KPS, Timer, Resources, Hotbar, Minimap
│       ├── siren_console.tscn      # Volume dial, Relax 0%, Frequency Mixer, Upgrades
│       ├── armory_ui.tscn          # Weapon & gear crafting UI
│       ├── build_bar.tscn          # Category tabs + ghost placement controls
│       └── run_summary.tscn        # End-of-run speedrun stats & MVP badges
└── scripts/
    ├── autoload/
    │   ├── game_state.gd           # Global run state, phase, timer, kills, win/loss
    │   ├── economy.gd              # Shared bank ($, SCR, COR, HRT) + transactions
    │   ├── network_manager.gd      # ENet Host/Join, RPC helpers, player sync
    │   └── audio_manager.gd        # Siren stem mixer, pitch-capped coin chimes, SFX pool
    ├── systems/
    │   ├── horde_manager.gd        # Flat-array zombie simulation + spatial hash grid
    │   ├── horde_renderer.gd       # 5x MultiMeshInstance3D (T1–T5) GPU instancing
    │   ├── siren_controller.gd     # Volume, Relax 0%, anti-cheese lock, Overdrive, Lv.1-6
    │   ├── build_system.gd         # Raycast placement, Build Border validation, Relay graph
    │   ├── turret_system.gd        # Batched target queries against HordeManager grid
    │   ├── unit_manager.gd         # Barracks soldiers + Scavenger/Repair drones
    │   ├── loot_manager.gd         # Pooled drops + magnet pull + MultiMesh coin batching
    │   └── wave_director.gd        # Spawn arcs, Satellite Siren pull, Mini-Boss triggers
    ├── player/
    │   ├── player_controller.gd    # FPS move, jump, dash, overhead build cam (V)
    │   ├── weapon_controller.gd    # Hitscan/projectile, reload, spread, recoil
    │   └── round_hands_rig.gd      # Procedural bob/recoil/slam/dual-wield hand animation
    └── data/
        ├── weapon_data.gd          # Resource class definition
        ├── building_data.gd        # Resource class definition
        └── zombie_tier_data.gd     # Resource class definition
```

---

## 3. Core Technical Architecture Diagram

```mermaid
flowchart LR
    subgraph Host["Host Authority (Solo = Local Host)"]
        GS["GameState & Timer"]
        EC["Economy ($, SCR, COR, HRT)"]
        SC["SirenController (Vol / Relax / Mix)"]
        HM["HordeManager (Flat Array + Spatial Grid)"]
        BM["BuildSystem & Border Graph"]
        LM["LootManager (Pooled Drops)"]
    end

    SC --> HM
    BM --> HM
    HM -->|"5x MultiMeshInstance3D"| GPU["GPU Instanced Render (2,500+ zombies)"]
    TS["TurretSystem & UnitManager"] -->|"Spatial Query"| HM
    PL["Player FPS (Weapons + 2 Round Hands)"] -->|"RPC Fire / Build / Siren"| Host
    Host -->|"Batched Snapshot (15-20 Hz)"| CLI["Co-op Clients (2-4 Players)"]
```

---

## 4. High-Scale Horde Engine (`HordeManager` + `MultiMeshInstance3D`)

To hit **520–1,500+ kills/sec** at **60+ FPS** with zero node overhead:

1. **Struct-of-Arrays (SoA) Pool (`MAX_ACTIVE = 2,500`):**
   - `pos: PackedVector3Array`
   - `vel: PackedVector2Array`
   - `hp: PackedFloat32Array`
   - `tier: PackedByteArray` (`0–4`)
   - `variant: PackedByteArray`
   - `pack_value: PackedByteArray` (`1`, `5`, `10`, `25` for compressed Ring 3–4 packs!)
   - `anim_phase: PackedFloat32Array`
   - `hit_flash: PackedFloat32Array`
   - `alive: PackedByteArray`
2. **Spatial Hash Grid (`CELL_SIZE = 6.0m`):**
   - Rebuilt once per physics tick (`30 Hz` horde tick — smooth interpolation for visual transforms!).
   - Gives **`O(1)` neighborhood lookup** for:
     - Bullet ray/sphere hits
     - AoE explosions (Grenades, Artillery, Tesla chains)
     - Turret & Barracks target acquisition
     - Separation / light crowd pushback so zombies spread into ominous waves instead of collapsing into 1 dot!
3. **Rendering (`MultiMeshInstance3D`):**
   - **1 MultiMesh per Tier (`T1–T5`)** = only **5 draw calls** for the entire zombie army!
   - Per-instance custom data encodes **hit flash** (bright white pop) and **bob phase** (shader vertex sway for swinging arms/legs on the GPU!).
4. **Drop Batching (`LootManager`):**
   - Also rendered via `MultiMeshInstance3D` (max `400` visible drops; overflow silently deposits `$` straight into the village bank with a floating shimmer cue so late game never drops frames!).

---

## 5. Co-op Networking Architecture (`ENetMultiplayerPeer`)

- **Model:** **Host-Authoritative** (Player 1 hosts; zero dedicated server cost for MVP; easy swap to Steam Multiplayer Peer / `GodotSteam` later!).
- **What gets synced:**
  - **Players (`20 Hz`):** Position, yaw, pitch, weapon ID, firing/recoil pulse, downed state.
  - **Buildings / Relays / Siren / Economy (Reliable RPCs on event):** Only sent when something is placed, upgraded, damaged, destroyed, or toggled! (Tiny bandwidth.)
  - **Zombies (Compact Delta / Grid Snapshots at `10–15 Hz`):** Send `id, quant_x, quant_z, tier, hp_ratio` only for alive slots. Clients smoothly lerp positions and compute GPU bob locally.
  - **Boss (The Colossus):** Standard replicated node with `MultiplayerSynchronizer` (`20 Hz`).
- **Hit Feel (Zero Latency Frustration):**
  - Client plays muzzle flash, hand recoil, sound, and tracer *instantly* (predicted), sends fire ray RPC to Host, Host validates hit on `HordeManager` and broadcasts kill/damage bursts back.

---

## 6. Siren Audio Architecture (`AudioManager`)

- **5 Synchronized Looping Horn Stems** (`T1`–`T5`), playing in tempo/phase lock (or rhythmic staggered pulse scheduler).
- Each stem's volume = `master_siren_comfort * normalized_siren_vol * channel_weight_pct`.
- Dropping Siren to `0%` applies a smooth `5.0s` low-pass reverb tail fade → transitions into calm `ambience/relax_breeze.ogg`.
- `AudioStreamPlayer3D` anchored at the **Master Siren Tower** so volume naturally drops and feels spatial when exploring Rings 3–4! (Satellite Sirens carry their own attenuated emitter.)

---

## 7. Performance Budgets (Target: Mid-Range PC, 1080p 60 FPS)

| System | Target Budget | Cap / Guardrail |
| --- | --- | --- |
| Total Frame Time | `< 16.6 ms` (`60 FPS`) | Soft target `< 10 ms` (`100 FPS`) |
| `HordeManager` Simulation | `< 3.0 ms` / tick (`30 Hz`) | Max `2,500` active simulated zombies |
| Horde Draw Calls | `5` calls | `1 MultiMeshInstance3D` per tier |
| Active Projectiles / Beams | `< 1.0 ms` | Pooled tracers & instant hitscan rays |
| Active AI Soldiers & Drones | `< 1.5 ms` | Max `48` soldiers, `32` drones |
| Loot Drops Rendered | `< 0.5 ms` | Cap `400` visible; excess auto-banked |
| Network Bandwidth (4P Host) | `< 150 KB/s` per client | Quantized zombie snapshots |
