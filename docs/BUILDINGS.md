# Buildings

Eight tabs, one grid. Pieces snap to 2 m, turn in steps of 45 degrees and show a hologram before they are placed. `V` looks at the base from above.

The tables come from `data/buildings.json` through `python tools/docs/building_tables.py`. Never edit them by hand. Values with slashes are levels 1 / 2 / 3.

## Rules

- **Placing.** In the village or inside a relay's circle. Relays go anywhere. Nothing can be placed where zombeans stand; sleepers are pushed aside.
- **Under fire.** A wall placed with zombies within 12 m starts at 35% health and hardens to full in 4 s.
- **Upgrades** cost what a level 1 costs times 1.4, then 2.6. Gold is the only currency. Every level of a gun reaches, hits or holds more, and looks different.
- **Copies.** Each kind of tower climbs by itself: from the third one on every copy costs 14% more (12% for Artillery and Lasers, 18% for barracks, 15% for relays and ammo crates, 7% for traps). Walls, gates and flags stay flat. So a tower is never nearly free, and the next kind is always the better buy.
- **Size.** Models stand at 70% to 85% of the size they were made in (`art` in the data), heights and footprints with them. Walls lose only height, so rows stay closed.
- **Menu.** B always brings the menu and the pointer, on foot or from above. Picking something puts the menu away and shows the hologram; B brings it back. A quick right click empties the hand, and with nothing in hand it leaves the building view; held, it turns the view.
- **Selling:** hold T, in build mode or with the wrench in hand. It gives 80% back, less what is broken. In Relax Mode the first 15 s give everything back.
- **Repair** costs 10% of what a building cost for a full bar. The Town Hall is free. While it is being hit, all healing together stays below what a crowd can do to it.
- **Fences and walls stand on the line** between two squares, not in the middle of one, so one fits right in front of a tower, or on any side of it. Zombeans stop at the fence and have to break it before they reach what is behind. Walls from older saves stay where they were.
- **Moving the line** (`G`, canyon): the walls go to the new front and take every gun, barracks, crate, beacon, pylon and trap within 14 m behind them along, for the difference between selling and buying. What does not fit or cannot be paid stays.

## Town and economy
<!-- table:1 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Town Hall** | 6 x 6 m | free | $1,400<br>$22,000<br>$265,000 | 2,000 / 4,000 / 6,500 / 10,000 | The heart of the village. Lose it and the run ends. |
| **Armory / Forge** | 4 x 4 m | free | none | 1,000 | Buy guns, gadgets and gear. |
| **Armory Link** | 2 x 2 m | $460 | none | 600 | A second Armory, closer to the fight. |
| **Villager House** | 4 x 4 m | free | none | 500 | Beans and zombeans, the day they met. |
| **Villager House** | 4 x 4 m | free | none | 500 | They built this town together. |
| **Villager House** | 4 x 4 m | free | none | 500 | Everybody is in the picture. |
| **Villager House** | 4 x 4 m | free | none | 500 | Then came the quarrel. |
| **Villager House** | 4 x 4 m | free | none | 500 | Where the zombeans went. |
| **Ammo & Supply Crate** | 2 x 2 m | $120 | $168<br>$312 | 250 / 500 / 900 | Refills your ammo inside its ring. |
| **Gold Refinery** | 3 x 3 m | $690 | $966<br>$1,794 | 500 / 900 / 1,400 | Makes gold while the Siren calls. Kills nearby pay more. |
<!-- /table -->

## Sirens
<!-- table:2 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Master Siren** | 3 x 3 m | free | none | 99,999 | Louder means more zombeans, and more coins. |
| **Satellite Relay Siren** | 2 x 2 m | $2,740 | $3,836<br>$7,124 | 600 / 1,100 / 1,800 | Lures some of them here. Kills in its ring pay more. |
| **Acoustic Amplifier** | 2 x 2 m | $8,950 | none | 500 | Next to a Siren: louder, and more coins. |
| **Baffle / Hush Wall** | 4 x 0.8 m | $90 | $126<br>$234 | 700 / 1,300 / 2,200 | Zombeans walk around it. |
<!-- /table -->

The Master Siren:
<!-- table:siren -->
| Level | Loudest dial | Cost |
| --- | --- | --- |
| 1 | 120 | free |
| 2 | 200 | $1,000 |
| 3 | 300 | $9,000 |
| 4 | 430 | $180,000 |
| 5 | 600 | $1,500,000 |
| 6 | 900 | $5,000,000 |
<!-- /table -->

## Ground and travel
<!-- table:3 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Forward Relay** | 2 x 2 m | $470 | $658<br>$1,222 | 700 / 1,300 / 2,200 | Powers a circle you can build in. |
| **Heavy Relay Citadel** | 3 x 3 m | $2,020 | $2,828<br>$5,252 | 2,200 / 4,000 / 6,500 | A bigger circle, with its own gun and ammo. |
| **Boost Jump Pad** | 2 x 2 m | $140 | none | 200 | Throws you over the wall. |
| **Portal Link** | 3 x 3 m | $2,180 | none | 500 | A shortcut to the Town Hall. |
<!-- /table -->

Relays work like pylons. Every machine (turrets, barracks, drones, gadgets) needs power: it runs in the village itself and inside the circle of any standing relay (24 m, Citadel 34 m; on the round map 28 m and 42 m). When its last relay falls it goes dark at once and does nothing until there is a relay again. Two circles that overlap are a backup. Walls, gates, traps, the Dawn Engine and the starting buildings need no power.

**Rebuild everything** (build mode, then C) brings back whatever fell in the last five minutes, relays first, anywhere on the map. It only works in peace: no boss, nobody hitting a building for 4 seconds, no crowd in the village. A countdown shows how long is left; it stands still while a boss is here.

## Walls and traps
<!-- table:4 -->
| Building | Size | Height | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- | --- |
| **Wood Wall** | 4 x 0.8 m | 0.77 m / 1.68 m / 1.96 m | $25 | $35<br>$65 | 380 / 760 / 1,300 | Cheap and quick. |
| **Reinforced Gate** | 4 x 0.8 m | 2.1 m | $115 | $161<br>$299 | 600 / 1,200 / 2,000 | Opens for friends, never for zombeans. |
| **Steel Bunker Wall** | 4 x 0.8 m | 2.1 m | $240 | $336<br>$624 | 1,500 / 3,000 / 5,000 | Tough. Acid does nothing to it. |
| **Titan Bastion Wall** | 4 x 0.8 m | 3.15 m | $1,380 | $1,932<br>$3,588 | 4,500 / 9,000 / 16,000 | The toughest wall. |
| **Lookout Platform** | 4 x 4 m | 5 m | $220 | $308<br>$572 | 900 / 1,700 / 3,000 | Walk into a ladder to climb up and shoot over your turrets. |
| **Spike Strip** | 4 x 4 m | 0.4 m | $60 | $84<br>$156 | 350 / 600 / 900 | 16 / 22 / 30 damage a second, 16 bodies at once; up to 6 m outside the base; 1 HP gone per kill; Hurts everyone who stands on it. |
| **Tar Pit** | 4 x 4 m | 0.2 m | $240 | $336<br>$624 | 450 / 700 / 1,000 | slows 50% / 58% / 66%; up to 6 m outside the base; 0.3 HP gone per kill; Slows them. Fire burns twice as hot here. |
| **Sawblade Grinder** | 4 x 2 m | 0.8 m | $780 | $1,092<br>$2,028 | 750 / 1,300 / 2,000 | 110 / 155 / 205 damage a second, 8 bodies at once; up to 6 m outside the base; 0.5 HP gone per kill; Saws in the floor. Cuts through armor. |
<!-- /table -->

- **Traps wear.** Zombies never attack them, but every kill takes health, so a trap line lives off repairs. Its kills count for whoever laid it, and it bites harder under the Dawn Engine like every gun.
- **Tar is a real chill.** It sticks for 1.5 s after they step off, and the chilled take 35% more from everything: put tar in front, teeth behind it. What burns on tar burns twice as hot.

## Guns
<!-- table:5 -->
| Building | Cost | Upgrades | Damage a second, each | Hits | Aims at | Range | Extra | HP |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Watchtower** | $110 | $154<br>$286 | 24 / 38 / 51 | 1 / 2 / 3 in a row | the nearest | 34 m / 38 m / 44 m | - | 300 / 520 / 850 |
| **Twin Gatling** | $480 | $672<br>$1,248 | 72 / 108 / 144 | 2 / 3 / 4 in a row | the nearest | 30 m / 32 m / 35 m | slows 15% / 20% / 25% | 450 / 800 / 1,300 |
| **Flamer Pillbox** | $580 | $812<br>$1,508 | 61 / 88 / 117 | up to 12 / 18 / 26, cone | the nearest | 15 m / 17 m / 20 m | burns for 12 / 20 / 32 | 700 / 1,200 / 1,900 |
| **Frost Turret** | $1,040 | $1,456<br>$2,704 | 30 / 40 / 53 | up to 16 / 24 / 36, 4.5 m / 5.5 m / 7 m circle | the thickest crowd | 28 m | slows 50% / 60% / 70% | 450 / 800 / 1,300 |
| **Rail-Sniper Tower** | $2,300 | $3,220<br>$5,980 | 136 / 202 / 277 | 6 / 10 / 16 in a row | the toughest | 85 m / 95 m / 110 m | ignores 80% of armor | 400 / 700 / 1,100 |
| **Arc Tesla Coil** | $3,580 | $5,012<br>$9,308 | 94 / 135 / 181 | jumps to 6 / 9 / 13 | the thickest crowd | 26 m / 28 m / 31 m | - | 500 / 900 / 1,400 |
| **Mortar Pit** | $2,600 | $3,640<br>$6,760 | 115 / 162 / 213 | up to 24 / 34 / 48, 6 m / 7 m / 8.5 m circle | the thickest crowd | 18 to 90 m | - | 550 / 950 / 1,500 |
| **Heavy Artillery Battery** | $14,000 | $19,600<br>$36,400 | 357 / 513 / 666 | up to 50 / 70 / 100, 11 m / 12.5 m / 14 m circle | the thickest crowd | 30 to 180 m | - | 900 / 1,500 / 2,400 |
| **Laser Prism Spire** | $20,000 | $28,000<br>$52,000 | 298 / 405 / 533 | 3 / 5 / 8 in a row | the toughest | 55 m / 60 m / 68 m | ignores 50% of armor, up to 4x when hot | 700 / 1,200 / 2,000 |
<!-- /table -->

- **Gun ports.** Every wall and gate from 1.7 m up has one opening per square, 0.8 to about 1.8 m above the ground; tall Wood Walls are open at the top there. Turrets fire through them, players too, and nobody fits through on foot. A turret never holds its fire because of a wall. The openings are cut by `ports()` in `tools/blender/buildings_a_kit.py`, and `port` in the data gives the same ones to the collision.
- **Area guns have a ceiling** per shot or per bite. Guns that hit a row have none but the row.
- **A Laser keeps its heat** from one target to the next and cools down only with nothing to burn.
- **Frozen** (Frost Turret, tar, the bass drop) means 35% more damage from everything else. Tesla Coils look for frozen crowds by themselves.

## Soldiers
<!-- table:6 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Rifle Barracks** | 4 x 3 m | $340 | $476<br>$884 | 600 / 1,000 / 1,600 | Three soldiers who hold the line. |
| **Shotgun Breach Squad** | 4 x 3 m | $760 | $1,064<br>$1,976 | 800 / 1,300 / 2,000 | Shotgun soldiers who knock down packs. |
| **Rocket / Heavy Bay** | 4 x 4 m | $3,520 | $4,928<br>$9,152 | 800 / 1,300 / 2,000 | Rocket soldiers and big barrages. |
| **Field Medic Tent** | 3 x 3 m | $680 | $952<br>$1,768 | 400 / 700 / 1,100 | Heals soldiers and you. |
| **Forward Rally Flag** | 1 x 1 m | $40 | none | 120 | Your soldiers gather here. |
<!-- /table -->

## Automation
<!-- table:7 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Scavenger Drone Hub** | 2 x 2 m | $280 | $392<br>$728 | 350 / 600 / 950 | Drones that bring loot home. |
| **Auto-Repair Drone Bay** | 2 x 2 m | $1,680 | $2,352<br>$4,368 | 350 / 600 / 950 | Drones that repair everything nearby. |
| **Auto-Upgrader Relay** | 2 x 2 m | $7,450 | none | 500 | Upgrades everything nearby by itself. |
| **Siren Keeper** | 2 x 2 m | $64,000 | none | 900 | Runs the Siren for you. |
| **Overclock Beacon** | 2 x 2 m | $5,100 | $7,140<br>$13,260 | 400 / 700 / 1,100 | Turrets nearby fire faster. |
| **Magnet Collector Pylon** | 2 x 2 m | $440 | $616<br>$1,144 | 350 / 600 / 950 | Collects every drop nearby. |
<!-- /table -->

See `docs/AUTOMATION.md` for what these do together.

## Super-structures
<!-- table:8 -->
| Building | Size | Cost | Upgrades | HP | What it does |
| --- | --- | --- | --- | --- | --- |
| **Mega Meat-Grinder Gate** | 6 x 5 m | $37,000 | $51,800<br>$96,200 | 4,000 / 7,000 / 11,000 | Grinds everyone inside and throws giant saws. |
| **Aegis Shield Dome** | 3 x 3 m | $44,500 | $62,300<br>$115,700 | 1,500 / 2,500 / 4,000 | A shield over everything nearby. |
| **Orbital Ion Beacon** | 5 x 5 m | $93,500 | $130,900<br>$243,100 | 1,500 / 2,500 / 4,000 | A column of fire from the sky. |
| **The Dawn Engine** | 6 x 6 m | $80,000 | $515,000<br>$1,520,000<br>$4,050,000<br>$9,050,000 | 3,000 / 5,000 / 8,000 / 12,000 / 20,000 | Build your own sun, in five stages. |
<!-- /table -->
