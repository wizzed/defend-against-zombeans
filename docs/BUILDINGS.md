# Buildings

Eight tabs, one grid. Pieces snap to 2 m, turn in steps of 45 degrees and show a hologram before they are placed. `V` looks at the base from above.

The tables come from `data/buildings.json` through `python tools/docs/building_tables.py`. Never edit them by hand. Values with slashes are levels 1 / 2 / 3.

## Rules

- **Placing.** Inside the base only. Relays go further out, traps up to 6 m in front of the wall. Nothing can be placed where zombies stand; sleepers are pushed aside.
- **Under fire.** A wall placed with zombies within 12 m starts at 35% health and hardens to full in 4 s.
- **Upgrades** cost the coins of a level 1 times 1.4, then 2.6; scrap and cores times 1, then 1.5; hearts are never multiplied. Every level of a gun reaches, hits or holds more, and looks different.
- **Copies.** Coins climb with every copy of a gun past the fourth: 7% each, 12% for Artillery and Lasers. Walls, gates and flags stay flat.
- **Selling** gives 80% back, less what is broken. In Relax Mode the first 15 s give everything back.
- **Repair** costs 10% of what a building cost for a full bar. The Town Hall is free. While it is being hit, all healing together stays below what a crowd can do to it.
- **Moving the line** (`G`, canyon): the walls go to the new front and take every gun, barracks, crate, beacon, pylon and trap within 14 m behind them along, for the difference between selling and buying. What does not fit or cannot be paid stays.

## Town and economy
<!-- table:1 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Town Hall** | 8 x 8 m | free | $1,200 + 10 SCR<br>$20,000 + 40 SCR + 10 COR<br>$250,000 + 80 SCR + 40 COR + 4 HRT | 2,000 / 4,000 / 6,500 / 10,000 | The heart of the village. Lose it and the run ends. |
| **Armory / Forge** | 5 x 5 m | free | none | 1,000 | Buy guns, gadgets and gear. |
| **Armory Link** | 3 x 3 m | $300 + 8 SCR | none | 600 | A second Armory, closer to the fight. |
| **Ammo & Supply Crate** | 2 x 2 m | $120 | $168<br>$312 | 250 / 500 / 900 | Refills ammo inside its ring. Upgrades widen the ring. |
| **Salvage Refinery** | 4 x 4 m | $450 + 12 SCR | $630 + 12 SCR<br>$1,170 + 18 SCR | 500 / 900 / 1,400 | +15% scrap and core drops within 40m. Smelts spare coins into scrap, then cores from level 2. |
<!-- /table -->

## Sirens
<!-- table:2 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Master Siren** | 4 x 4 m | free | none | 99,999 | Calls the zombies. Louder brings more of them, and more coins. |
| **Satellite Relay Siren** | 3 x 3 m | $2,500 + 12 SCR | $3,500 + 12 SCR<br>$6,500 + 18 SCR | 600 / 1,100 / 1,800 | Kills in its ring pay 25 to 60% more. Pulls some of them there. |
| **Acoustic Amplifier** | 3 x 3 m | $8,000 + 18 SCR + 5 COR | none | 500 | Beside a Siren: +20% volume, +15% coins, and a bass drop that slows every zombie on the map. |
| **Baffle / Hush Wall** | 4 x 2 m | $90 | $126<br>$234 | 700 / 1,300 / 2,200 | They walk around the quiet near it, into your main lane. |
<!-- /table -->

The Master Siren:
<!-- table:siren -->
| Level | Loudest dial | Cost |
| --- | --- | --- |
| 1 | 120 | free |
| 2 | 200 | $2,200 + 6 SCR |
| 3 | 300 | $30,000 + 20 SCR + 4 COR |
| 4 | 430 | $700,000 + 250 SCR + 120 COR |
| 5 | 600 | $6,000,000 + 600 SCR + 500 COR + 3 HRT |
| 6 | 900 | $20,000,000 + 900 SCR + 1500 COR + 40 HRT |
<!-- /table -->

## Ground and travel
<!-- table:3 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Forward Relay** | 3 x 3 m | $350 + 6 SCR | $490 + 6 SCR<br>$910 + 9 SCR | 700 / 1,300 / 2,200 | Moves the front line 14m past itself. Goes up to 10m outside the base. You can travel to it. |
| **Heavy Relay Citadel** | 4 x 4 m | $1,500 + 14 SCR + 2 COR | $2,100 + 14 SCR + 2 COR<br>$3,900 + 21 SCR + 3 COR | 2,200 / 4,000 / 6,500 | Pushes the line further than a relay. Own gun, ammo and respawn. |
| **Boost Jump Pad** | 2 x 2 m | $140 | none | 200 | Throws you 22m, over the wall. |
| **Portal Link** | 3 x 3 m | $1,500 + 16 SCR + 3 COR | none | 500 | Walk in to jump between it and the Town Hall. |
<!-- /table -->

On the round map a Forward Relay reaches 28 m and a Citadel 42 m to every side.

## Walls and traps
<!-- table:4 -->
| Building | Size | Height | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- | --- |
| **Wood Wall** | 4 x 2 m | 1.1 m / 2.4 m / 2.8 m | $25 | $35<br>$65 | 380 / 760 / 1,300 | Cheap and quick. You can hop a level 1. |
| **Reinforced Gate** | 4 x 2 m | 3 m | $75 + 2 SCR | $105 + 2 SCR<br>$195 + 3 SCR | 600 / 1,200 / 2,000 | Opens for friends, never for zombies. |
| **Steel Bunker Wall** | 4 x 2 m | 3 m | $140 + 5 SCR | $196 + 5 SCR<br>$364 + 8 SCR | 1,500 / 3,000 / 5,000 | Shrugs off acid. |
| **Titan Bastion Wall** | 4 x 2 m | 4.5 m | $900 + 12 SCR + 2 COR | $1,260 + 12 SCR + 2 COR<br>$2,340 + 18 SCR + 3 COR | 4,500 / 9,000 / 16,000 | Sap-Bombs do nothing to it. Tall: low guns cannot shoot over it. |
| **Spike Strip** | 4 x 4 m | 0.4 m | $60 | $84<br>$156 | 350 / 600 / 900 | 18 / 28 / 42 damage a second, 16 bodies at once; up to 6 m outside the base; 1 HP gone per kill; Lay it in front of the wall. Stabs all who stand on it, and wears. |
| **Tar Pit** | 4 x 4 m | 0.2 m | $160 + 4 SCR | $224 + 4 SCR<br>$416 + 6 SCR | 450 / 700 / 1,000 | slows 50% / 58% / 66%; up to 6 m outside the base; 0.3 HP gone per kill; The tarred crawl, take 35% more and burn twice as hot. |
| **Sawblade Grinder** | 4 x 2 m | 0.8 m | $340 + 10 SCR + 2 COR | $476 + 10 SCR + 2 COR<br>$884 + 15 SCR + 3 COR | 750 / 1,300 / 2,000 | 140 / 220 / 320 damage a second, 8 bodies at once; up to 6 m outside the base; 0.5 HP gone per kill; Floor saws for the foot of the wall. Cut armor too, and wear. |
<!-- /table -->

- **Traps wear.** Zombies never attack them, but every kill takes health, so a trap line lives off repairs. Its kills count for whoever laid it, and it bites harder under the Dawn Engine like every gun.
- **Tar is a real chill.** It sticks for 1.5 s after they step off, and the chilled take 35% more from everything: put tar in front, teeth behind it. What burns on tar burns twice as hot.

## Guns
<!-- table:5 -->
| Building | Cost | Upgrades | Damage a second, each | Hits | Aims at | Range | Extra | HP |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Watchtower** | $110 | $154<br>$286 | 28 / 56 / 95 | 1 / 2 / 3 in a row | the nearest | 34 m / 38 m / 44 m | - | 300 / 520 / 850 |
| **Twin Gatling** | $320 + 8 SCR | $448 + 8 SCR<br>$832 + 12 SCR | 85 / 160 / 270 | 2 / 3 / 4 in a row | the nearest | 30 m / 32 m / 35 m | slows 15% / 20% / 25% | 450 / 800 / 1,300 |
| **Flamer Pillbox** | $380 + 10 SCR | $532 + 10 SCR<br>$988 + 15 SCR | 72 / 130 / 220 | up to 12 / 18 / 26, cone | the nearest | 15 m / 17 m / 20 m | burns for 12 / 20 / 32 | 700 / 1,200 / 1,900 |
| **Frost Turret** | $600 + 10 SCR + 2 COR | $840 + 10 SCR + 2 COR<br>$1,560 + 15 SCR + 3 COR | 35 / 60 / 100 | up to 16 / 24 / 36, 4.5 m / 5.5 m / 7 m circle | the thickest crowd | 28 m | slows 50% / 60% / 70% | 450 / 800 / 1,300 |
| **Rail-Sniper Tower** | $1,500 + 16 SCR + 4 COR | $2,100 + 16 SCR + 4 COR<br>$3,900 + 24 SCR + 6 COR | 160 / 300 / 520 | 6 / 10 / 16 in a row | the toughest | 85 m / 95 m / 110 m | ignores 80% of armor | 400 / 700 / 1,100 |
| **Arc Tesla Coil** | $2,500 + 18 SCR + 6 COR | $3,500 + 18 SCR + 6 COR<br>$6,500 + 27 SCR + 9 COR | 110 / 200 / 340 | jumps to 6 / 9 / 13 | the thickest crowd | 26 m / 28 m / 31 m | - | 500 / 900 / 1,400 |
| **Mortar Pit** | $1,800 + 16 SCR + 4 COR | $2,520 + 16 SCR + 4 COR<br>$4,680 + 24 SCR + 6 COR | 135 / 240 / 400 | up to 24 / 34 / 48, 6 m / 7 m / 8.5 m circle | the thickest crowd | 18 to 90 m | - | 550 / 950 / 1,500 |
| **Heavy Artillery Battery** | $12,000 + 30 SCR + 12 COR | $16,800 + 30 SCR + 12 COR<br>$31,200 + 45 SCR + 18 COR | 420 / 760 / 1,250 | up to 50 / 70 / 100, 11 m / 12.5 m / 14 m circle | the thickest crowd | 30 to 180 m | - | 900 / 1,500 / 2,400 |
| **Laser Prism Spire** | $15,000 + 32 SCR + 20 COR + 1 HRT | $21,000 + 32 SCR + 20 COR + 1 HRT<br>$39,000 + 48 SCR + 30 COR + 1 HRT | 350 / 600 / 1,000 | 3 / 5 / 8 in a row | the toughest | 55 m / 60 m / 68 m | ignores 50% of armor, up to 4x when hot | 700 / 1,200 / 2,000 |
<!-- /table -->

- **Walls in the way.** A gun shoots over every wall no taller than itself. Watchtower, Rail-Sniper, Tesla and Laser see over all of them, shells come down from above, a Gatling or Frost Turret needs a wall of 3 m or less, a Flamer 2.4 m or less, or a place in the line itself.
- **Area guns have a ceiling** per shot or per bite. Guns that hit a row have none but the row.
- **A Laser keeps its heat** from one target to the next and cools down only with nothing to burn.
- **Frozen** (Frost Turret, tar, the bass drop) means 35% more damage from everything else. Tesla Coils look for frozen crowds by themselves.

## Soldiers
<!-- table:6 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Rifle Barracks** | 5 x 4 m | $260 + 4 SCR | $364 + 4 SCR<br>$676 + 6 SCR | 600 / 1,000 / 1,600 | Three soldiers who hold the line and push out. |
| **Shotgun Breach Squad** | 5 x 4 m | $520 + 12 SCR | $728 + 12 SCR<br>$1,352 + 18 SCR | 800 / 1,300 / 2,000 | Shields and shotguns. Their shield slam floors a whole pack. |
| **Rocket / Heavy Bay** | 5 x 5 m | $2,400 + 20 SCR + 6 COR | $3,360 + 20 SCR + 6 COR<br>$6,240 + 30 SCR + 9 COR | 800 / 1,300 / 2,000 | Rocket soldiers, and a roof that fires barrages of 8 to 18 rockets. |
| **Field Medic Tent** | 4 x 4 m | $480 + 10 SCR | $672 + 10 SCR<br>$1,248 + 15 SCR | 400 / 700 / 1,100 | Heals soldiers and you. |
| **Forward Rally Flag** | 1 x 1 m | $40 | none | 120 | Soldiers move up and hold here. |
<!-- /table -->

## Automation
<!-- table:7 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Scavenger Drone Hub** | 3 x 3 m | $200 + 4 SCR | $280 + 4 SCR<br>$520 + 6 SCR | 350 / 600 / 950 | Yellow drones that haul loot home. |
| **Auto-Repair Drone Bay** | 3 x 3 m | $1,200 + 12 SCR + 2 COR | $1,680 + 12 SCR + 2 COR<br>$3,120 + 18 SCR + 3 COR | 350 / 600 / 950 | Repair drones patch anything within 42m. |
| **Auto-Upgrader Relay** | 3 x 3 m | $6,000 + 24 SCR + 8 COR | none | 500 | Upgrades everything within 45m. Nothing left? Turrets there fire 25% faster. |
| **Siren Keeper** | 3 x 3 m | $60,000 + 60 SCR + 25 COR | none | 900 | Holds your dial. Turns it down when the base is in trouble, and back up when it is clear. |
| **Overclock Beacon** | 2 x 2 m | $4,000 + 20 SCR + 6 COR | $5,600 + 20 SCR + 6 COR<br>$10,400 + 30 SCR + 9 COR | 400 / 700 / 1,100 | +30 to 50% fire rate within 18m. |
| **Magnet Collector Pylon** | 2 x 2 m | $320 + 6 SCR | $448 + 6 SCR<br>$832 + 9 SCR | 350 / 600 / 950 | Banks every drop within 20m. |
<!-- /table -->

See `docs/AUTOMATION.md` for what these do together.

## Super-structures
<!-- table:8 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Mega Meat-Grinder Gate** | 8 x 6 m | $30,000 + 45 SCR + 18 COR + 2 HRT | $42,000 + 45 SCR + 18 COR + 2 HRT<br>$78,000 + 68 SCR + 27 COR + 2 HRT | 4,000 / 7,000 / 11,000 | Grinds all inside and throws giant saws 66m through the crowd. Upgrades never end. |
| **Aegis Shield Dome** | 4 x 4 m | $35,000 + 40 SCR + 22 COR + 3 HRT | $49,000 + 40 SCR + 22 COR + 3 HRT<br>$91,000 + 60 SCR + 33 COR + 3 HRT | 1,500 / 2,500 / 4,000 | A 20m shield. Burns zombies that touch it and blasts back the damage it took. Upgrades never end. |
| **Orbital Ion Beacon** | 6 x 6 m | $80,000 + 60 SCR + 35 COR + 4 HRT | $112,000 + 60 SCR + 35 COR + 4 HRT<br>$208,000 + 90 SCR + 53 COR + 4 HRT | 1,500 / 2,500 / 4,000 | A column of fire that walks through the crowd, on its own or on your Marker. Upgrades never end. |
| **The Dawn Engine** | 8 x 8 m | $150,000 + 100 SCR + 40 COR | $500,000 + 150 SCR + 80 COR<br>$1,500,000 + 200 SCR + 150 COR<br>$4,000,000 + 300 SCR + 250 COR + 2 HRT<br>$9,000,000 + 400 SCR + 400 COR + 5 HRT | 3,000 / 5,000 / 8,000 / 12,000 / 20,000 | Build your own sun in five stages, at the front. Light it and hunt them. |
<!-- /table -->
