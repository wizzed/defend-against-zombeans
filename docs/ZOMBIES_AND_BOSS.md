# Zombies, Siren Tiers, 1M Kill Curve & The Colossus

This document locks down **every enemy type**, **how the Siren Frequency Mixer controls spawn percentages**, **how we hit 1,000,000 kills in 1–2 hours at locked 60 FPS**, and the **final boss fight**.

---

## 1. The 5 Siren Frequency Tiers (Core Roster)

Players unlock higher channels on the **Master Siren Console** and shift the **100% spawn mix** in `10%` increments (`100/0 → 90/10 → 80/20…`).

| Tier | Siren Channel & Sound | Name | HP (1P) | Speed | Damage | Drops (`$` + Mats) | Visual Silhouette & Combat Role |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **T1** | Ch.1 — *Low Hand-Crank Hum* | **Shambler** | `20` *(2 Pistol hits)* | `3.6 m/s` | `10` | **`$8`**, `4% SCR` | Lime-green round head, outstretched arms. Pure swarm fodder. |
| **T2** | Ch.2 — *Air-Raid Wail* | **Runner** | `55` | `6.2 m/s` | `16` | **`$24`**, `35% SCR` | Lean amber silhouette, hunched sprint. Punishes slow turrets & unguarded flanks. |
| **T3** | Ch.3 — *Deep Coastal Foghorn* | **Bloater** | `180` | `3.0 m/s` | `38` + burst | **`$75`**, `40% COR` | Huge toxic-purple belly. **Bursts in `4.5m` acid splash on death** (damages walls if stacked right on gates!). |
| **T4** | Ch.4 — *Industrial Steel Klaxon* | **Armored Heavy** | `560` *(40% armor)* | `3.2 m/s` | `65` | **`$220`**, `70% COR` | Blue-steel helmet + shoulder plates. Shrugs off light guns; rewards Acid, Sniper, Tesla, Heavy Barracks. |
| **T5** | Ch.5 — *Sub-Bass Doom Pulse* | **Apex Juggernaut** | `2,200` | `3.9 m/s` | `160` | **`$700`**, `55% HRT` | Towering horned crimson brute. Mini-boss energy — shakes ground & drops **Titan Hearts**. |

*(Each zombie always counts as **1 base kill** — keeping the 1,000,000 goal pure and transparent!)*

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

## 3. Siren Overload Mini-Bosses

Triggered automatically every time a **player runs Siren Overdrive**, OR every **150,000 kills** milestone (`150k, 300k, 450k, 600k, 750k, 900k`):

- **150k / 300k — Twin Siege Hulks:** Giant armored battering rams targeting the closest outer **Forward Relay**. Drop **`$2,500` + `12 COR` + `1 HRT`**.
- **450k / 600k — Acid Broodmother:** Spawns endless mini-T1 crawlers until killed. Drop **`$5,000` + `20 COR` + `2 HRT`**.
- **750k / 900k — War-Horn Dreadnought:** Mini-Colossus prototype (`35,000 HP`) with glowing weak-point knees — foreshadows the real final boss! Drop **`$12,000` + `3 HRT`**.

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
2. **Diegetic "Swarm Density" Compression (Ring 3–4 / High Siren Volume):**
   - At `Lv.4+ Siren (250%+ vol)`, spawning waves can include **Clustered Horde Units** (visually slightly denser/glowing-aura pack with a tight micro-cluster silhouette — clearly worth **`5`, `10`, or `25` kills** when killed, with scaled HP and scaled `$` drops!).
   - *Result:* At peak Phase 4 you see **2,000+ screaming 3D zombies rushing your walls simultaneously** AND the kill counter genuinely rips upward at **500–1,500+ kills/sec** at locked 60+ FPS on mid-range PCs!

*(Note: Optional lobby rule **"Strict 1:1 Body Mode"** for ultra-beefy PCs disables compression if a player wants every single one of the 1,000,000 kills rendered individually!)*

---

## 5. Final Boss: **The Colossus**

### Trigger Sequence (`Kills == 1,000,000`)
1. **Hard Stop on Siren:** The Master Siren pegs past redline, sparks violently, and **blows out its megaphone array** with a massive thunderclap.
2. **Two Seconds of Dead Silence:** All background noise cuts cleanly. Sky dims into deep crimson storm clouds.
3. **Earthshaking Horn:** The Colossus bellows from **Ring 4** (`~190m` from Town Hall), standing **`32m` tall** (4× taller than the Town Hall!).
4. **Final March:** Any remaining regular zombies rally behind its ankles as an escort swarm. **Relax Mode is permanently locked out.**

### Boss Stats & Scaling
- **Base HP (1P):** `280,000 HP`
  - **2P:** `448,000 HP` (`1.6x`)
  - **3P:** `616,000 HP` (`2.2x`)
  - **4P:** `784,000 HP` (`2.8x`)
- **March Speed:** `1.6 m/s` (slow, inexorable dread — reaches Town Hall in ~`2 min` if un-slowed; ~`4–5 min` with walls, leg breaks, and Cryo!).
- **Demolition:** Automatically **crushes Walls** it touches and swats nearby Turrets (`1,500 dmg` slam).

### 3 Weak-Point Phases (Rewards FPS Skill + Base Defenses!)

| Boss HP | Phase | Mechanic & Weak Point | Reward for Breaking |
| --- | --- | --- | --- |
| `100% – 66%` | **Phase 1 — The Approach** | Armored ankles/knees glow amber. | Breaking each **Knee** drops boss to one knee for **`7s` stun** + permanently slows march speed (`-20%` each)! |
| `66% – 33%` | **Phase 2 — Chest Core Open** | Rips open chest ribs exposing pulsing crimson **Heart Core (`2.5x` crit!)**. Roars & summons escort `T2/T3` bursts. | **Cryo Turrets + Railguns + Orbital Ion Beams** shine here! |
| `33% – 0%` | **Phase 3 — Final Rage** | Speeds up `+35%`, triggers ground shockwaves every `10s`, cracks final Town Hall walls. Glowing **Eyes/Crown (`3.0x` crit!)**. | Pure cinematic last stand — kill it before Town Hall HP hits `0`! |

### Victory & Defeat Conditions
- **Victory:** Colossus HP reaches `0` → dramatic slow-mo collapse explosion → **Run Complete Summary Card** (time, Relax time, peak KPS, Siren stats, co-op MVP badges).
- **Defeat:** Town Hall HP reaches `0` → Town Hall crumbles → instant zero-friction **Restart Fresh Run** button.
