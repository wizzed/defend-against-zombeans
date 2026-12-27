"""One page with every sound of the game, a play button and a box to tick. Ticked sounds make a text to paste to Claude.
python tools/audio/sound_page.py   ->   build/sounds/index.html (one file, works offline)"""
import base64, json, os, re, subprocess, sys, tempfile
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")); os.chdir(ROOT)
OLD = {"chicken", "core", "heart", "chest", "ui_count"}  # Still on disk, no longer played.
G = [
("Guns", "Your own shots, one sound for each gun", """
fire_pistol|Rusty Pistol
fire_revolvers|Twin Revolvers
fire_magnum|Heavy Magnum
fire_autopistol|Burst Autopistol
fire_pump|Pump Shotgun
fire_doublebarrel|Double-Barrel Coach
fire_autoflak|Auto-Flak Shotgun
fire_scrapsmg|Scrap SMG
fire_vector|Vector Shredder
fire_plasmasmgs|Akimbo Plasma SMGs
fire_carbine|Assault Carbine
fire_marksman|Marksman Rifle
fire_sniper|Anti-Materiel Sniper
fire_pulsedmr|Hyper-Pulse DMR
fire_flamethrower|Flamethrower
fire_cryo|Cryo Sprayer
fire_acidhose|Corrosive Acid Hose
fire_grenadelauncher|Grenade Launcher
fire_minigun|Rotary Minigun
minigun_spinup|Minigun starts spinning
minigun_spin|Minigun keeps spinning
minigun_spindown|Minigun slows down
fire_rocketpod|Quad Rocket Pod
fire_arccannon|Arc Tesla Cannon
fire_laserchain|Laser Chain Gun
fire_railgun|Singularity Railgun"""),
("Under every shot", "Layers that play along with the guns to give them weight", """
gun_body|Middle of a shot
gun_crack|Sharp crack of a shot
gun_thump|Thump of a shot
gun_sub|Deep rumble of heavy guns
gun_ricochet|Bullet bounces off"""),
("Reloading and gadgets", "What your hands do between shots", """
reload_sidearm|Reload a pistol
reload_shotgun|Reload a shotgun
reload_smg|Reload an SMG
reload_rifle|Reload a rifle
reload_heavy|Reload a heavy gun
reload_spray|Reload a sprayer
reload_energy|Reload an energy gun
reload_done|Reload finished, or ammo picked up
dry_fire|Trigger pulled with no ammo
overheat|Arc Tesla Cannon overheats
weapon_swap|Change weapon
throw|Throw a grenade
grenade_bounce|Grenade bounces
flare|Flare
decoy_music|Boombox decoy music, also the dancing zombean"""),
("Hits and kills", "What you hear when you hit something", """
hit_flesh|Bullet hits a zombean
hit_head|Headshot
hit_armor|Bullet hits armor
kill_confirm|Tick for your own kill
kill_crowd|Many kills at once
kill_streak|Kill streak
kill_pop|Zombean pops
kill_pop_big|Big zombean pops"""),
("Zombeans", "The horde, from one groan to a stampede", """
groan_shambler|Shambler groans
groan_runner|Runner screeches
groan_bloater|Bloater gurgles
groan_heavy|Heavy grunts
groan_apex|Apex growls
zombie_alert|Notices you
zombie_calm|Asleep or calm
zombie_attack|Bites or hits
spitter|Spits at you
spit_land|Spit lands
leaper|Leaps
sapper_fuse|Bomb carrier about to blow
herald_horn|Horn of an enemy leader
horde_loop|Horde close by, keeps playing
horde_far|Horde far away, keeps playing
horde_close|Warning: a new crowd is close
horde_howl|Horde howls together
horde_roar|Horde roars
stampede_loop|Stampede of feet, keeps playing"""),
("Bosses", "The mini bosses and The Colossus", """
miniboss_warn|Warning: a mini boss is coming
miniboss_roar_hulk|Siege Hulk roars
miniboss_roar_broodmother|Broodmother shrieks
miniboss_roar_dreadnought|Dreadnought roars
miniboss_roar_burrower|Tunnel Digger growls
miniboss_roar_juggler|Bomb Jester laughs
miniboss_roar_poker|Poker Bean chuckles
miniboss_die|Mini boss dies
colossus_roar|The Colossus roars
colossus_step|The Colossus takes a step
colossus_hurt|The Colossus is hurt
rib_open|The Colossus opens its chest
boss_die|The Colossus dies"""),
("Portals and Dread Towers", "The enemy's end of the map", """
dread_wake|Dread Towers wake up
dread_groan|Portals groan
dread_loop|Portals hum, keeps playing
dread_open|Portals open
dread_close|Portals close
dread_charge|Dread Tower charges, or a raid flag appears
dread_shot|Dread Tower shoots
dread_hit|Dread Tower shot lands"""),
("Turrets and soldiers", "What shoots for you", """
turret_bullet|Bullet turrets and soldiers' rifles
turret_heavy|Heavy turrets
turret_flame|Flame turret bursts
turret_flame_loop|Flame turret burns, keeps playing
turret_frost|Frost turret
turret_arc|Tesla turret
turret_laser|Laser turret starts
turret_laser_loop|Laser turret burns, keeps playing
turret_rail|Rail sniper turret
turret_shell|Mortar and artillery fire
artillery_whistle|Shell falling
soldier_spawn|Soldier arrives
soldier_down|Soldier falls"""),
("Explosions and big strikes", "Everything that goes bang", """
explosion_small|Small explosion, rockets
explosion_medium|Medium explosion, fire and shells
explosion_big|Big explosion, artillery and slams
explosion_frost|Ice blast
explosion_acid|Acid blast
explosion_emp|Electric blast
explosion_holy|Light blast
mine_arm|Mine arms itself
orbital_beam|Orbital strike
dawn_horn|Dawn Engine horn
dawn_beam|Dawn Engine beam"""),
("Building and the village", "Hammering, mending and machines", """
build_place|Place a building
build_deny|Cannot build there
build_sell|Sell a building
build_upgrade|Upgrade a building
upgrade|Big upgrade, or a machine gets better
repair|Wrench hit
wall_hit|Wall or building is hit
wall_break|Wall or building breaks
gate|Gate opens or closes
shield_up|Shield switches on
shield_hit|Shield takes a hit
shield_break|Shield breaks
grinder_loop|Grinder trap runs
drone_grab|Drone picks something up
drone_deliver|Drone delivers"""),
("You", "Your own bean", """
footstep|Footsteps
jump|Jump
land|Land
dash|Dash
jump_pad|Jump pad
zip|Zip along a relay line
portal|Portal Link
hurt|You are hurt
heartbeat|Heartbeat at low health
critical|Health critical
downed|You go down
revive|You get up again
heal|Heal
emote|Emotes
ping|Ping for your friends"""),
("Gold and loot", "Everything you collect", """
coin|Pick up gold
coin_shimmer|Lots of gold on the ground
scrap|Salvage pieces
harvest|Finish salvaging, or carried loot counts
shop_ping|You can afford something, or a task is done"""),
("Siren", "The dial and the tower", """
siren_start|Siren starts
siren_shift|Change the zombean mix
siren_relax|Siren winds down
siren_jammed|Siren cannot stop
overdrive_on|Overdrive on
overdrive_off|Overdrive off
siren_explode|Siren tower explodes
siren_t1|Siren song, level 1
siren_t2|Siren song, level 2
siren_t3|Siren song, level 3
siren_t4|Siren song, level 4
siren_t5|Siren song, level 5"""),
("Warnings and big moments", "News you should not miss", """
alarm_breach|They broke through
front_push|You gain ground
front_lost|You lose ground
act_rise|New cards, or a new stage of the game
milestone|Milestone reached
victory|You win
defeat|You lose
thunder|Thunder"""),
("Menus", "Buttons and screens", """
ui_hover|Pointer over a button
ui_click|Click
ui_open|Screen opens
ui_close|Screen closes
ui_slider|Slider or dial moves
ui_buy|Buy something
ui_unlock|Unlock something, or a step is done
ui_deny|Not possible"""),
("Music and background", "The first 20 seconds of each", """
music_calm|Music: village tune, menu and quiet times
music_tense_1|Music: battle, bass and drums
music_tense_2|Music: battle, hotter
music_thin|Music: battle, early game
music_drive|Music: battle, village at work
music_dawn|Music: battle, end game
music_boss|Music: boss fight
music_hero|Music: hero theme
music_fence_bed|Music: second fight song, quiet Siren
music_fence_beat|Music: second fight song, band
music_fence_heat|Music: second fight song, loud Siren
relax|Background: peaceful day
storm|Background: storm
crimson|Background: red sky"""),
]
stems = {}
for d in ["sfx", "ui", "siren", "ambience", "music"]:
    for f in sorted(os.listdir("assets/audio/" + d), key=lambda f: [int(x) if x.isdigit() else x for x in re.split(r"(\d+)", f)]):
        if f.endswith((".import", ".uid")): continue
        b = os.path.splitext(f)[0]; m = re.match(r"(.*?)_(\d+)$", b); stems.setdefault(m[1] if m and d != "music" else b, []).append(f"assets/audio/{d}/{f}")
said = [l.split("|")[0] for g in G for l in g[2].strip().split("\n")]
missing = [k for k in stems if k not in said and k not in OLD]; ghosts = [k for k in said if k not in stems]
if missing or ghosts: sys.exit(f"not described: {missing}, no file: {ghosts}")
RATE = 44100; GAP = 0.2; tmp = tempfile.mkdtemp()
def pcm(p, cap): return subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-t", str(cap), "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"], capture_output=True, check=True).stdout
data = {}; groups = []
for title, sub, rows in G:
    out = []
    for l in rows.strip().split("\n"):
        k, name = l.split("|"); buf = b""; cuts = []
        for p in stems[k]:
            long = "/music/" in p or "/ambience/" in p or "/siren/siren_t" in p
            a = pcm(p, 20 if long else 60); at = len(buf) / 2 / RATE; cuts.append([round(at, 3), round(len(a) / 2 / RATE, 3)]); buf += a + b"\0\0" * int(GAP * RATE)
        o = os.path.join(tmp, k + ".mp3")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-b:a", "64k", o], input=buf, check=True)
        data[k] = base64.b64encode(open(o, "rb").read()).decode(); out.append({"k": k, "n": name, "c": cuts})
    groups.append({"t": title, "s": sub, "r": out})
font = base64.b64encode(open("assets/ui/fonts/tinbean_black.ttf", "rb").read()).decode()
html = open("tools/audio/sound_page.html", encoding="utf8").read().replace("/*FONT*/", font).replace("/*GROUPS*/[]", json.dumps(groups)).replace("/*AUDIO*/{}", json.dumps(data)).replace("/*N*/", str(len(said)))
os.makedirs("build/sounds", exist_ok=True); open("build/sounds/index.html", "w", encoding="utf8", newline="\n").write(html)
print(len(said), "sounds,", round(len(html) / 1e6, 1), "MB")
