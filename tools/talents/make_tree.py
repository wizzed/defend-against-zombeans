"""Grows data/talents.json: python tools/talents/make_tree.py [picture.png]
Eleven branches on one trunk: four general ones below, seven elements in the crown. Each element leads out to a class of guns
and ends in one talent that changes how those play; bridges join neighbours. Every talent has one effect; its key says
whose it is (see KEYS) and how it reads. x and y are places in the tree, one unit is a pixel at full zoom, y grows downward."""
import json, math, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
# key: (whose, kind, words). {p} is percent, {v} the plain number, [one|many] goes by {v}.
KEYS = {
 "gun_damage": ("you", "mul", "Your guns do {p}% more damage."), "gun_rate": ("you", "mul", "Your guns fire {p}% faster."),
 "head": ("you", "mul", "Your headshots do {p}% more damage."), "hurt": ("you", "mul", "You take {p}% less damage."),
 "player_hp": ("you", "mul", "You have {p}% more health."), "walk": ("you", "mul", "You run {p}% faster."),
 "jump": ("you", "mul", "You jump {p}% higher."), "stamina": ("you", "mul", "Sprinting tires you {p}% less."),
 "reload": ("you", "mul", "Your guns reload {p}% sooner."), "mag": ("you", "mul", "Your magazines hold {p}% more."),
 "magnet": ("you", "add", "You pull in loot from {v} m further away."), "gadget_wait": ("you", "mul", "Your gadgets are ready {p}% sooner."),
 "regen": ("you", "add", "Left alone, you heal {p}% of your health a second."), "knock": ("you", "mul", "Your bullets push {p}% harder."),
 "boss_guns": ("you", "mul", "Your guns do {p}% more damage to bosses."),
 "fire_guns": ("you", "mul", "Your Flamethrower, Auto-Flak and launchers do {p}% more damage."),
 "frost_guns": ("you", "mul", "Your Cryo Sprayer and Burst Autopistol do {p}% more damage."),
 "storm_guns": ("you", "mul", "Your plasma, pulse, arc and rail guns do {p}% more damage."),
 "acid_guns": ("you", "mul", "Your Acid Hose and Heavy Magnum do {p}% more damage."),
 "burn_power": ("you", "mul", "Fires your guns start burn {p}% hotter."), "burn_time": ("you", "add", "Fires your guns start last {v} [second|seconds] longer."),
 "slow_time": ("you", "add", "What your guns slow stays slow {v} [second|seconds] longer."), "acid_time": ("you", "add", "Acid from your guns sticks {v} [second|seconds] longer."),
 "prey_burn": ("you", "mul", "Your guns do {p}% more damage to burning zombeans."), "prey_slow": ("you", "mul", "Your guns do {p}% more damage to slowed zombeans."),
 "prey_acid": ("you", "mul", "Your guns do {p}% more damage to zombeans covered in acid."),
 "hot_lead": ("you", "add", "Your bullets burn zombeans for {v} [second|seconds]."), "cold_lead": ("you", "add", "Your bullets slow zombeans by {p}% for 2 seconds."),
 "acid_lead": ("you", "add", "Your bullets strip {p}% of a zombean's armor for 3 seconds."), "storm_lead": ("you", "add", "Every 10th shot sends lightning to {v} more [zombean|zombeans]."),
 "heavy_dmg": ("you", "mul", "Your heavy weapons do {p}% more damage."), "heavy_rate": ("you", "mul", "Your heavy weapons fire {p}% faster."),
 "pistol_dmg": ("you", "mul", "Your pistols do {p}% more damage."), "pistol_rate": ("you", "mul", "Your pistols fire {p}% faster."),
 "rifle_dmg": ("you", "mul", "Your rifles do {p}% more damage."), "rifle_rate": ("you", "mul", "Your rifles fire {p}% faster."),
 "smg_dmg": ("you", "mul", "Your SMGs do {p}% more damage."), "smg_rate": ("you", "mul", "Your SMGs fire {p}% faster."),
 "sniper_dmg": ("you", "mul", "Your snipers do {p}% more damage."), "sniper_rate": ("you", "mul", "Your snipers fire {p}% faster."),
 "sprayer_dmg": ("you", "mul", "Your sprayers do {p}% more damage."), "sprayer_rate": ("you", "mul", "Your sprayers fire {p}% faster."),
 "shotgun_dmg": ("you", "mul", "Your shotguns do {p}% more damage."), "shotgun_rate": ("you", "mul", "Your shotguns fire {p}% faster."),
 "seeds": ("you", "mul", "Every game earns {p}% more seeds."),
 "tower_bullet": ("base", "mul", "Watchtowers and Gatlings do {p}% more damage."), "tower_flame": ("base", "mul", "Flame turrets do {p}% more damage."),
 "tower_frost": ("base", "mul", "Frost turrets do {p}% more damage."), "tower_arc": ("base", "mul", "Tesla turrets do {p}% more damage."),
 "tower_shell": ("base", "mul", "Mortars and artillery do {p}% more damage."), "tower_laser": ("base", "mul", "Laser turrets do {p}% more damage."),
 "tower_rail": ("base", "mul", "Rail turrets do {p}% more damage."), "turret_rate": ("base", "mul", "Turrets fire {p}% faster."),
 "turret_reach": ("base", "mul", "Turrets reach {p}% further."), "shell_size": ("base", "mul", "Mortars and artillery blast {p}% wider."),
 "near_rate": ("base", "add", "Turrets within 20 m of a player fire {p}% faster."), "last_stand": ("base", "add", "Town Hall below half health: turrets fire {p}% faster."),
 "trap_damage": ("base", "mul", "Traps do {p}% more damage."), "trap_coins": ("base", "mul", "Kills by traps, fire and pops pay {p}% more."),
 "wall_hp": ("base", "mul", "Walls and gates have {p}% more health."), "wall_heal": ("base", "add", "Walls left alone grow back {p}% health a second."),
 "thorns": ("base", "add", "Zombeans hitting a wall lose {p}% health a second."), "porcupine": ("base", "add", "Zombeans next to a player lose {p}% health a second."),
 "wildfire": ("base", "add", "A zombean that dies burning lights {v} [neighbour|neighbours]."), "cold_shoulder": ("base", "add", "A slowed zombean that dies slows {v} [neighbour|neighbours]."),
 "shock": ("base", "mul", "Zombeans both burning and slowed take {p}% more damage."), "arc_jumps": ("base", "add", "Tesla bolts jump to {v} more [zombean|zombeans]."),
 "armor": ("base", "mul", "Zombeans wear {p}% less armor."), "runner_speed": ("base", "mul", "Runners walk {p}% slower."),
 "bloater_pop": ("base", "add", "Bloaters burst on their own friends for {v} damage."), "build_cost": ("base", "mul", "New buildings cost {p}% fewer coins."),
 "coins": ("base", "mul", "Zombeans drop {p}% more coins."), "lucky": ("base", "mul", "Lucky kills, worth five times the gold, come {p}% more often."),
 "boss_pay": ("base", "mul", "Mini-bosses pay {p}% more."), "siren_cost": ("base", "mul", "Siren levels cost {p}% fewer coins."),
 "overdrive_wait": ("base", "mul", "Overdrive is ready {p}% sooner."), "lens": ("base", "mul", "The Dawn Engine charges {p}% faster."),
 "blade": ("base", "mul", "The Dawn Engine's beam is {p}% wider."), "soldier_hp": ("base", "mul", "Soldiers have {p}% more health."),
 "soldier_damage": ("base", "mul", "Soldiers do {p}% more damage."), "squad": ("base", "add", "Every barracks holds {v} more [soldier|soldiers]."),
 "xp": ("crew", "mul", "Everything gives {p}% more experience."), "xp_village": ("crew", "mul", "What towers kill gives {p}% more experience."),
 "xp_bounty": ("crew", "mul", "The bounty adds {p}% more experience."), "xp_boss": ("crew", "mul", "Bosses give {p}% more experience."),
 "levels": ("crew", "add", "The highest level goes up by {v}, and levels come sooner."),
}
def t(i, name, glyph, key, v, ranks, price): return {"id": i, "name": name, "glyph": glyph, "key": key, "v": v, "ranks": ranks, "price": price}
def f(i, name, glyph, who, price, text, **k): return {"id": i, "name": name, "glyph": glyph, "who": who, "ranks": 1, "price": price, "text": text, **k}
GUNS = {"fire": "Heavy weapons", "sun": "Pistols", "storm": "Rifles", "wind": "SMGs", "frost": "Snipers", "acid": "Sprayers", "earth": "Shotguns"}
BRANCHES = [
 # id, name, glyph, color, dark color, angle from straight up
 ("fire", "Fire", "flame", "#ff7a3c", "#c8402a", -78, [
  [t("pilot_light", "Pilot Light", "flame", "fire_guns", .04, 3, 4)],
  [t("dry_tinder", "Dry Tinder", "flame", "burn_power", .08, 4, 4), t("hot_pipes", "Hot Pipes", "cat5", "tower_flame", .04, 4, 4)],
  [t("loud_bang", "Loud Bang", "pop", "fire_guns", .04, 3, 5), t("slow_roast", "Slow Roast", "clock", "burn_time", .5, 3, 4), t("fat_mortar", "Fat Mortar", "shell", "tower_shell", .03, 4, 5)],
  [t("warm_rounds", "Warm Rounds", "nails", "hot_lead", 1, 2, 10), t("stir_the_fire", "Stir the Fire", "target", "prey_burn", .03, 4, 5), t("more_fuel", "More Fuel", "cat5", "tower_flame", .04, 4, 5)],
  [t("oven_mitts", "Oven Mitts", "gloves", "reload", -.03, 4, 5), t("hot_coals", "Hot Coals", "flame", "burn_power", .08, 3, 6), t("wide_blast", "Wide Blast", "pop", "shell_size", .04, 3, 6)],
  [t("red_hot", "Red Hot", "spray", "fire_guns", .05, 3, 6), t("house_fire", "House Fire", "zed", "wildfire", 1, 3, 8), t("hot_plates", "Hot Plates", "spikes", "trap_damage", .05, 3, 6)],
  [t("feed_the_flames", "Feed the Flames", "target", "prey_burn", .04, 3, 7), t("big_battery", "Big Battery", "shell", "tower_shell", .04, 3, 7)],
  [f("phoenix", "Phoenix", "flame", "you", 40, "When you get knocked down, you go out in a burst of fire.")],
  [t("packed_powder", "Packed Powder", "heavy", "heavy_dmg", .04, 3, 5), t("greased_gears", "Greased Gears", "gear", "heavy_rate", .02, 3, 6)],
  [t("big_barrels", "Big Barrels", "heavy", "heavy_dmg", .05, 3, 7), t("strong_back", "Strong Back", "heart", "player_hp", .02, 3, 6)],
  [f("walking_fortress", "Walking Fortress", "heavy", "you", 50, "With a heavy weapon in hand you do 35% more damage and take 20% less, but walk 25% slower.", big=True)]]),
 ("sun", "Sun", "sun", "#ffc83c", "#d98a1e", -52, [
  [t("warm_light", "Warm Light", "sun", "regen", .003, 3, 4)],
  [t("good_morning", "Good Morning", "heart", "player_hp", .02, 4, 4), t("wide_lens", "Wide Lens", "sun", "lens", .03, 4, 4)],
  [t("bright_eyes", "Bright Eyes", "target", "head", .03, 4, 5), t("big_game_hunter", "Big Game Hunter", "horns", "boss_guns", .02, 4, 5), t("hot_glass", "Hot Glass", "energy", "tower_laser", .04, 4, 5)],
  [t("sunscreen", "Sunscreen", "vest", "player_hp", .015, 4, 5), t("sun_tea", "Sun Tea", "heart", "regen", .003, 3, 6), t("wide_beam", "Wide Beam", "sun", "blade", .04, 3, 5)],
  [t("sharp_light", "Sharp Light", "skull", "head", .04, 3, 6), t("giant_slayer", "Giant Slayer", "crown", "boss_guns", .03, 3, 7), t("greenhouse", "Greenhouse", "leaf", "wall_heal", .003, 3, 5)],
  [t("sunny_side", "Sunny Side", "bean", "player_hp", .02, 3, 6), t("midday_bonus", "Midday Bonus", "usd", "boss_pay", .05, 3, 5), t("prism", "Prism", "energy", "tower_laser", .04, 3, 7)],
  [t("solar_power", "Solar Power", "sidearm", "gun_damage", .015, 3, 9), t("long_day", "Long Day", "clock", "lens", .04, 3, 6)],
  [f("high_noon", "High Noon", "sun", "you", 40, "While you have more than 90% health, your guns do 10% more damage.")],
  [t("polished_grip", "Polished Grip", "sidearm", "pistol_dmg", .04, 3, 5), t("fast_fingers", "Fast Fingers", "gloves", "pistol_rate", .02, 3, 6)],
  [t("silver_bullets", "Silver Bullets", "sidearm", "pistol_dmg", .05, 3, 7), t("sharp_eye", "Sharp Eye", "skull", "head", .03, 3, 6)],
  [f("showdown", "Showdown", "sidearm", "you", 50, "Hold your fire for a second, and the next pistol shot does five times the damage.", big=True)]]),
 ("storm", "Storm", "bolt", "#b48cff", "#6d4bd0", -26, [
  [t("static", "Static", "bolt", "storm_guns", .04, 3, 4)],
  [t("quick_spark", "Quick Spark", "smg", "gun_rate", .01, 4, 5), t("live_wires", "Live Wires", "cat5", "tower_arc", .04, 4, 4)],
  [t("charged_up", "Charged Up", "energy", "storm_guns", .04, 3, 5), t("full_battery", "Full Battery", "frag", "gadget_wait", -.03, 4, 4), t("long_sparks", "Long Sparks", "bolt", "arc_jumps", 1, 3, 6)],
  [t("spark_plugs", "Spark Plugs", "nails", "storm_lead", 1, 3, 8), t("rolling_thunder", "Rolling Thunder", "horn", "overdrive_wait", -.04, 3, 5), t("rail_yard", "Rail Yard", "cat5", "tower_rail", .04, 4, 5)],
  [t("rubber_boots", "Rubber Boots", "boots", "stamina", -.05, 4, 4), t("lightning_rod", "Lightning Rod", "horns", "boss_guns", .02, 4, 6), t("more_volts", "More Volts", "cat5", "tower_arc", .04, 4, 6)],
  [t("overcharge", "Overcharge", "energy", "storm_guns", .05, 3, 6), t("forked_lightning", "Forked Lightning", "bolt", "storm_lead", 1, 2, 9), t("power_lines", "Power Lines", "gear", "turret_rate", .01, 4, 6)],
  [t("storm_chaser", "Storm Chaser", "boots", "walk", .015, 3, 6), t("sky_wires", "Sky Wires", "bolt", "arc_jumps", 1, 2, 8)],
  [f("thunderclap", "Thunderclap", "bolt", "you", 40, "Every 30th zombean you kill calls lightning down on the crowd around it.")],
  [t("clean_barrel", "Clean Barrel", "rifle", "rifle_dmg", .04, 3, 5), t("light_bolt", "Light Bolt", "gear", "rifle_rate", .02, 3, 6)],
  [t("steel_core", "Steel Core", "rifle", "rifle_dmg", .05, 3, 7), t("taped_mags", "Taped Mags", "bag", "reload", -.03, 3, 6)],
  [f("full_power", "Full Power", "rifle", "you", 50, "Every fourth rifle shot does double damage and goes through five more zombeans.", big=True)]]),
 ("wind", "Wind", "wind", "#7fe3cf", "#2f9f94", 0, [
  [t("tailwind", "Tailwind", "wind", "walk", .015, 3, 4)],
  [t("deep_breath", "Deep Breath", "wind", "stamina", -.06, 4, 4), t("lookout", "Lookout", "up", "turret_reach", .01, 4, 4)],
  [t("quick_hands", "Quick Hands", "gloves", "reload", -.03, 4, 5), t("spring_step", "Spring Step", "spring", "jump", .05, 3, 4), t("light_barrels", "Light Barrels", "gear", "tower_bullet", .03, 4, 5)],
  [t("easy_trigger", "Easy Trigger", "smg", "gun_rate", .01, 4, 6), t("feather_bag", "Feather Bag", "bag", "mag", .04, 4, 5), t("signal_flags", "Signal Flags", "flag", "near_rate", .02, 4, 5)],
  [t("long_arms", "Long Arms", "magnet", "magnet", 1, 3, 4), t("light_pack", "Light Pack", "frag", "gadget_wait", -.02, 4, 4), t("weather_vane", "Weather Vane", "up", "turret_reach", .01, 4, 5)],
  [t("sprinter", "Sprinter", "boots", "walk", .015, 3, 6), t("full_sails", "Full Sails", "bag", "mag", .05, 3, 5), t("fast_belts", "Fast Belts", "gear", "turret_rate", .01, 4, 6)],
  [t("flurry", "Flurry", "smg", "gun_rate", .015, 3, 8), t("windmill", "Windmill", "cat5", "tower_bullet", .04, 3, 7)],
  [f("slipstream", "Slipstream", "wind", "you", 40, "While your bounty stands at 25 kills or more, you run 15% faster.")],
  [t("loose_springs", "Loose Springs", "smg", "smg_dmg", .04, 3, 5), t("rattle", "Rattle", "gear", "smg_rate", .02, 3, 6)],
  [t("hot_barrels", "Hot Barrels", "smg", "smg_dmg", .05, 3, 7), t("run_and_gun", "Run and Gun", "boots", "walk", .015, 3, 6)],
  [f("let_it_rain", "Let It Rain", "smg", "you", 50, "Hold the trigger and SMGs fire faster and faster, up to 50%. They take 25% longer to reload.", big=True)]]),
 ("frost", "Frost", "flake", "#8fdcff", "#3f8fd6", 26, [
  [t("first_frost", "First Frost", "flake", "frost_guns", .04, 3, 4)],
  [t("ice_cubes", "Ice Cubes", "flake", "slow_time", .5, 4, 4), t("cold_pipes", "Cold Pipes", "cat5", "tower_frost", .04, 4, 4)],
  [t("brain_freeze", "Brain Freeze", "skull", "head", .03, 4, 5), t("slippery_street", "Slippery Street", "sock", "runner_speed", -.03, 4, 4), t("snowed_in", "Snowed In", "cat4", "wall_hp", .03, 4, 4)],
  [t("cold_rounds", "Cold Rounds", "nails", "cold_lead", .08, 2, 10), t("ice_pick", "Ice Pick", "target", "prey_slow", .03, 4, 5), t("freezer_door", "Freezer Door", "cat5", "tower_frost", .04, 4, 5)],
  [t("winter_coat", "Winter Coat", "vest", "hurt", -.02, 4, 5), t("long_winter", "Long Winter", "clock", "slow_time", .5, 3, 5), t("igloo", "Igloo", "cat4", "wall_hp", .04, 3, 6)],
  [t("snow_gun", "Snow Gun", "spray", "frost_guns", .05, 3, 6), t("cold_friends", "Cold Friends", "zed", "cold_shoulder", 1, 3, 8), t("hot_and_cold", "Hot and Cold", "shock", "shock", .05, 3, 7)],
  [t("shatter", "Shatter", "target", "prey_slow", .04, 3, 7), t("north_tower", "North Tower", "up", "turret_reach", .015, 3, 7)],
  [f("cold_snap", "Cold Snap", "flake", "you", 40, "When your health runs low, everything around you freezes on the spot.")],
  [t("long_barrel", "Long Barrel", "target", "sniper_dmg", .04, 3, 5), t("smooth_bolt", "Smooth Bolt", "gear", "sniper_rate", .02, 3, 6)],
  [t("heavy_caliber", "Heavy Caliber", "target", "sniper_dmg", .05, 3, 7), t("trophy_hunter", "Trophy Hunter", "horns", "boss_guns", .02, 3, 7)],
  [f("cold_blood", "Cold Blood", "target", "you", 50, "Snipers do 80% more damage, but fire 30% slower.", big=True)]]),
 ("acid", "Acid", "drop", "#b6e33c", "#5f9a1f", 52, [
  [t("sour_drops", "Sour Drops", "drop", "acid_guns", .04, 3, 4)],
  [t("sticky_stuff", "Sticky Stuff", "drop", "acid_time", .5, 4, 4), t("rust", "Rust", "horns", "boss_guns", .02, 4, 4)],
  [t("strong_brew", "Strong Brew", "spray", "acid_guns", .04, 3, 5), t("bad_beans", "Bad Beans", "blob", "bloater_pop", 15, 3, 5), t("sharp_tar", "Sharp Tar", "spikes", "trap_damage", .04, 4, 4)],
  [t("acid_rounds", "Acid Rounds", "nails", "acid_lead", .1, 2, 10), t("soft_spots", "Soft Spots", "target", "prey_acid", .03, 4, 5), t("pit_money", "Pit Money", "usd", "trap_coins", .05, 3, 5)],
  [t("rubber_gloves", "Rubber Gloves", "gloves", "mag", .04, 4, 5), t("long_drip", "Long Drip", "clock", "acid_time", .5, 3, 5), t("rotten_teeth", "Rotten Teeth", "thorns", "thorns", .01, 3, 6)],
  [t("extra_sour", "Extra Sour", "spray", "acid_guns", .05, 3, 6), t("slick_gears", "Slick Gears", "gear", "turret_rate", .01, 3, 6), t("deep_pits", "Deep Pits", "spikes", "trap_damage", .05, 3, 6)],
  [t("dissolve", "Dissolve", "target", "prey_acid", .04, 3, 7), t("leftovers", "Leftovers", "blob", "bloater_pop", 20, 3, 6)],
  [f("meltdown", "Meltdown", "drop", "you", 40, "A zombean you kill while it is covered in acid splashes it on 4 others.")],
  [t("wide_nozzle", "Wide Nozzle", "spray", "sprayer_dmg", .04, 3, 5), t("high_pressure", "High Pressure", "gear", "sprayer_rate", .02, 3, 6)],
  [t("thick_mix", "Thick Mix", "spray", "sprayer_dmg", .05, 3, 7), t("rain_coat", "Rain Coat", "vest", "regen", .003, 3, 6)],
  [f("flood_gates", "Flood Gates", "spray", "you", 50, "Sprayers reach 40% further, but empty twice as fast.", big=True)]]),
 ("earth", "Earth", "rock", "#c99a62", "#80552f", 78, [
  [t("firm_ground", "Firm Ground", "rock", "player_hp", .02, 4, 4)],
  [t("heavy_hands", "Heavy Hands", "gloves", "knock", .06, 4, 4), t("stone_walls", "Stone Walls", "cat4", "wall_hp", .04, 4, 4)],
  [t("hard_head", "Hard Head", "vest", "hurt", -.02, 4, 5), t("pebbles", "Pebbles", "spikes", "trap_damage", .04, 4, 4), t("ivy", "Ivy", "leaf", "wall_heal", .003, 3, 5)],
  [t("big_bones", "Big Bones", "heart", "player_hp", .02, 4, 5), t("cactus_coat", "Cactus Coat", "cactus", "porcupine", .03, 3, 6), t("rose_hedge", "Rose Hedge", "thorns", "thorns", .01, 3, 6)],
  [t("mud_bath", "Mud Bath", "heart", "regen", .003, 3, 5), t("rockfall", "Rockfall", "shell", "tower_shell", .03, 4, 5), t("double_brick", "Double Brick", "cat4", "wall_hp", .04, 4, 5)],
  [t("boulder", "Boulder", "rock", "knock", .08, 3, 5), t("sinkhole", "Sinkhole", "spikes", "trap_damage", .05, 3, 6), t("cheap_stone", "Cheap Stone", "sale", "build_cost", -.01, 3, 8)],
  [t("mountain", "Mountain", "rock", "player_hp", .03, 3, 7), t("fortress", "Fortress", "thorns", "thorns", .015, 2, 8)],
  [f("aftershock", "Aftershock", "rock", "you", 40, "A big blow to you shakes the ground and throws back everything around you.")],
  [t("buckshot", "Buckshot", "shotgun", "shotgun_dmg", .04, 3, 5), t("quick_pump", "Quick Pump", "gear", "shotgun_rate", .02, 3, 6)],
  [t("double_load", "Double Load", "shotgun", "shotgun_dmg", .05, 3, 7), t("big_shove", "Big Shove", "gloves", "knock", .06, 3, 5)],
  [f("point_blank", "Point Blank", "shotgun", "you", 50, "Shotguns do 60% more damage within 8 m, but 30% less further away.", big=True)]]),
 # The general ones. Their first four rows are the stalks of December 2026: same names, ranks and prices, so nobody's seeds are lost.
 ("gunner", "Gunner", "sidearm", "#ff6a5c", "#b8322e", -109, [
  [t("steady_hands", "Steady Hands", "target", "gun_damage", .02, 5, 4), t("light_boots", "Light Boots", "boots", "walk", .02, 3, 4), t("thick_skin", "Thick Skin", "vest", "hurt", -.03, 5, 4)],
  [t("itchy_finger", "Itchy Finger", "smg", "gun_rate", .015, 4, 6), t("good_eye", "Good Eye", "skull", "head", .05, 4, 6)],
  [t("deep_pockets", "Deep Pockets", "frag", "gadget_wait", -.05, 4, 6), t("bean_magnet", "Bean Magnet", "magnet", "magnet", 1, 3, 5)],
  [f("second_helping", "Second Helping", "heart", "you", 61, "The first time a boss fight would knock you out, you get back up with half your health.")],
  [t("sure_grip", "Sure Grip", "gloves", "reload", -.03, 4, 6), t("big_magazines", "Big Magazines", "bag", "mag", .04, 4, 5), t("heavy_rounds", "Heavy Rounds", "nails", "knock", .05, 3, 5)],
  [t("power_shots", "Power Shots", "rifle", "gun_damage", .02, 3, 9), t("boss_hunter", "Boss Hunter", "horns", "boss_guns", .03, 3, 8), t("marathon", "Marathon", "boots", "stamina", -.06, 3, 5)],
  [f("lucky_shot", "Lucky Shot", "star", "you", 45, "Every 20th shot does three times the damage.")]]),
 ("veteran", "Veteran", "star", "#ffb0c8", "#c2557f", -138, [
  [t("quick_learner", "Quick Learner", "star", "xp", .05, 5, 4), t("longer_road", "Longer Road", "flag", "levels", 5, 3, 5), t("tower_tales", "Tower Tales", "house", "xp_village", .10, 3, 4)],
  [t("hot_streak", "Hot Streak", "flame", "xp_bounty", .10, 4, 5), t("higher_road", "Higher Road", "flag", "levels", 5, 3, 8)],
  [t("boss_stories", "Boss Stories", "horns", "xp_boss", .15, 3, 5), t("highest_road", "Highest Road", "flag", "levels", 5, 3, 10)],
  [f("full_hundred", "Full Hundred", "crown", "crew", 64, "The highest level goes up by 25. With all three roads that makes 100.", add={"levels": 25})],
  [t("war_stories", "War Stories", "star", "xp", .03, 4, 6), t("scout_reports", "Scout Reports", "house", "xp_village", .08, 3, 5), t("showing_off", "Showing Off", "flame", "xp_bounty", .08, 4, 5)],
  [t("trophy_wall", "Trophy Wall", "horns", "xp_boss", .10, 3, 6), t("campfire", "Campfire", "star", "xp", .04, 3, 8), t("seed_collector", "Seed Collector", "seed", "seeds", .05, 3, 8)],
  [f("long_bounty", "Long Bounty", "clock", "crew", 45, "The bounty lasts half a second longer.")]]),
 ("builder", "Builder", "hammer", "#8fb4ff", "#4668c0", 109, [
  [t("good_timber", "Good Timber", "cat4", "wall_hp", .04, 5, 4), t("bulk_orders", "Bulk Orders", "sale", "build_cost", -.015, 4, 5), t("sharp_traps", "Sharp Traps", "spikes", "trap_damage", .05, 4, 5)],
  [t("oiled_barrels", "Oiled Barrels", "gear", "turret_rate", .015, 5, 5), t("tall_towers", "Tall Towers", "up", "turret_reach", .015, 4, 6)],
  [t("big_shells", "Big Shells", "shell", "shell_size", .04, 3, 5), f("head_start", "Head Start", "house", "base", 20, "Every game starts with a Watchtower already built.")],
  [f("old_friend", "Old Friend", "star", "base", 56, "That Watchtower starts at level 3.", needs="head_start")],
  [t("more_bricks", "More Bricks", "cat4", "wall_hp", .03, 4, 5), t("gun_oil", "Gun Oil", "gear", "turret_rate", .01, 4, 7), t("strong_shells", "Strong Shells", "shell", "tower_shell", .03, 4, 5)],
  [t("good_deal", "Good Deal", "sale", "build_cost", -.01, 3, 9), t("spotters", "Spotters", "bean", "near_rate", .02, 4, 6), t("last_line", "Last Line", "warn", "last_stand", .04, 3, 7)],
  [f("welcome_party", "Welcome Party", "cat5", "base", 45, "Every game starts with a Gatling already built.")]]),
 ("commander", "Commander", "horn", "#e6d28a", "#a5822e", 138, [
  [t("drill", "Drill", "rifle", "soldier_damage", .04, 5, 4), t("hearty_soup", "Hearty Soup", "bean", "soldier_hp", .05, 5, 4), t("cheap_horns", "Cheap Horns", "horn", "siren_cost", -.03, 4, 4)],
  [t("tax_day", "Tax Day", "usd", "coins", .015, 5, 6), t("keen_scavengers", "Keen Scavengers", "usd", "lucky", .10, 4, 5)],
  [t("warm_engine", "Warm Engine", "sun", "lens", .04, 5, 5), t("cool_horn", "Cool Horn", "clock", "overdrive_wait", -.05, 3, 5)],
  [f("night_shift", "Night Shift", "wrench", "base", 54, "Between bosses, damaged buildings slowly repair themselves.")],
  [t("training", "Training", "rifle", "soldier_damage", .03, 4, 6), t("field_kitchen", "Field Kitchen", "bean", "soldier_hp", .04, 4, 5), t("market_day", "Market Day", "usd", "coins", .01, 4, 8)],
  [t("extra_tent", "Extra Tent", "cat6", "squad", 1, 1, 24), t("wanted_posters", "Wanted Posters", "horns", "boss_pay", .05, 3, 6), t("glass_polish", "Glass Polish", "sun", "lens", .03, 4, 5)],
  [f("piggy_bank", "Piggy Bank", "usd", "base", 45, "Every game starts with 300 more coins.")]]),
]
TRUNK = [(t("green_thumb", "Green Thumb", "seed", "seeds", .05, 4, 4), 0, -560, []), (t("deep_roots", "Deep Roots", "heart", "player_hp", .02, 3, 4), -72, -1000, ["green_thumb"]),
         (t("good_sap", "Good Sap", "leaf", "regen", .002, 3, 4), 72, -1260, ["green_thumb"]), (t("crown_bud", "Crown Bud", "leaf", "magnet", 1, 2, 4), 0, -2000, ["deep_roots", "good_sap"])]
CENTER = (0.0, -2000.0)
GENERAL = ("gunner", "veteran", "builder", "commander")

def finish(d, branch, x, y, frm, flower=False):
    o = {"id": d["id"], "branch": branch, "x": round(x), "y": round(y), "from": frm, "ranks": d["ranks"], "price": d["price"], "glyph": d["glyph"], "name": d["name"]}
    if "key" in d:
        who, kind, words = KEYS[d["key"]]; o["who"] = who; o["text"] = words; o[kind] = {d["key"]: d["v"]}
    else:
        o["who"] = d["who"]; o["text"] = d["text"]
        for k in ("needs", "add", "mul"):
            if k in d: o[k] = d[k]
    if d.get("big"): o["big"] = True
    elif flower: o["flower"] = True
    return o
# The fan (owner's rule, after Survive Against Zombeans): every bough starts from one hub on top of the trunk, all are equally
# long and evenly spaced, the general ones in between the elements. Three talents out to a knot, then straight limbs, and
# the tips of all limbs together make one round edge.
FAN = ["fire", "gunner", "sun", "storm", "veteran", "wind", "builder", "frost", "acid", "commander", "earth"]; STEP = 26.0; K = 1.15
STEM = [430, 700, 1010]
# A limb: how far out each talent sits. Two at the same place stand side by side, "m" is a bigger one.
LIMBS = {7: [1340, 1550, "m1775", 2010, 2010, "m2245", 2500], 6: [1340, 1590, "m1840", 2140, 2140, "m2480"], "general": [1340, 1600, 1880, 1880, "m2180", 2500]}
PAIR = 84.0
def limbs(b):
    r = b[6]
    if b[0] in GENERAL:
        return [r[0][0], r[0][1], r[0][2]], [(-5.8, "general", [r[1][1], r[1][0], r[2][0], r[2][1], r[4][0], r[3][0]]), (5.8, "general", [r[4][1], r[4][2], r[5][0], r[5][2], r[5][1], r[6][0]])]
    # Yours to the left with the flower at its tip, the gun class in the middle with the big one, towers and base to the right.
    return [r[0][0], r[1][0], r[1][1]], [(-8.67, 7, [r[2][0], r[3][0], r[4][0], r[5][0], r[5][1], r[6][0], r[7][0]]), (0.0, 7, [r[3][1], r[4][1], r[8][0], r[8][1], r[9][1], r[9][0], r[10][0]]), (8.67, 6, [r[2][1], r[2][2], r[3][2], r[4][2], r[5][2], r[6][1]])]
def spot(ang, r, side=0.0):
    a = math.radians(ang); d = (math.sin(a), -math.cos(a)); r *= K
    return CENTER[0] + d[0] * r - d[1] * side, CENTER[1] + d[1] * r + d[0] * side
out = [finish(d, "trunk", x, y, fr) for d, x, y, fr in TRUNK]; branches = [{"id": "trunk", "name": "Trunk", "glyph": "leaf", "color": "#9bd45a", "dark": "#5f9a2f", "angle": 0, "general": True}]
by_name = {b[0]: b for b in BRANCHES}; edge = {}
for at, name in enumerate(FAN):
    b = by_name[name]; mid = (at - (len(FAN) - 1) / 2) * STEP; stem, arms = limbs(b); start = len(out)
    branches.append({"id": b[0], "name": b[1], "glyph": b[2], "color": b[3], "dark": b[4], "angle": mid, "general": b[0] in GENERAL, "guns": GUNS.get(b[0], "")}); fr = [] if b[0] in GENERAL else ["crown_bud"]
    for i, d in enumerate(stem):
        out.append(finish(d, name, *spot(mid, STEM[i]), fr)); fr = [d["id"]]
    out[-1]["mid"] = True; pairs = []
    for off, kind, row in arms:
        fr = [stem[-1]["id"]]; slots = LIMBS[kind]; assert len(slots) == len(row), name; i = 0
        while i < len(row):
            r = slots[i]; m = isinstance(r, str); r = int(str(r).lstrip("m")); two = i + 1 < len(row) and slots[i + 1] == slots[i]
            for k in ((0, 1) if two else (0,)):
                d = row[i + k]; tip = i == len(row) - 1; o = finish(d, name, *spot(mid + off, r, (-PAIR, PAIR)[k] if two else 0.0), fr, "key" not in d and tip); out.append(o)
                if m: o["mid"] = True
            fr = [q["id"] for q in row[i:i + 1 + two]]; pairs += [fr] if two else []; i += 1 + two
    edge[name] = (pairs[0][0], pairs[-1][1]); assert len(out) - start == sum(len(r) for r in b[6]), name
# Bridges: from one bough to the next, half way out along the limbs.
BY = {o["id"]: o for o in out}
for a, b in zip(FAN, FAN[1:]): BY[edge[a][1]]["bridge"] = [edge[b][0]]
ids = [o["id"] for o in out]; assert len(ids) == len(set(ids)), [i for i in ids if ids.count(i) > 1]
assert all(q in ids for o in out for q in o["from"]) and all(o["from"] or o["branch"] in GENERAL + ("trunk",) for o in out)
near = min((math.hypot(a["x"] - b["x"], a["y"] - b["y"]), a["id"], b["id"]) for i, a in enumerate(out) for b in out[:i]); assert near[0] > 150, near
json_lines = ",\n ".join(json.dumps(o, ensure_ascii=False) for o in out); br = ",\n ".join(json.dumps(o) for o in branches)
open(os.path.join(ROOT, "data", "talents.json"), "w", encoding="utf8", newline="\n").write('{\n"_": "Made by tools/talents/make_tree.py, see scripts/systems/talents.gd. who: you, base or crew. from: one of these has to grow first. price: seeds for one rank. mul and add: per rank.",\n"branches": [\n ' + br + '\n],\n"talents": [\n ' + json_lines + '\n]\n}\n')
cost = {b["id"]: sum(o["ranks"] * o["price"] for o in out if o["branch"] == b["id"]) for b in branches}
print(len(out), "talents", sum(o["ranks"] for o in out), "ranks", sum(cost.values()), "seeds", cost, "closest", near, "box", min(o["x"] for o in out), max(o["x"] for o in out), min(o["y"] for o in out), max(o["y"] for o in out))
if len(sys.argv) > 1:
    from PIL import Image, ImageDraw
    k = 0.2; im = Image.new("RGB", (1500, 1060), (40, 50, 60)); d = ImageDraw.Draw(im); P = lambda o: (750 + o["x"] * k, 960 + o["y"] * k); by = {o["id"]: o for o in out}; col = {b["id"]: b["color"] for b in branches}
    for o in out:
        for q in o["from"] + o.get("bridge", []): d.line([P(o), P(by[q])], fill=(120, 120, 120), width=2)
    for o in out: x, y = P(o); r = 17 if o.get("flower") else 12; d.ellipse([x - r, y - r, x + r, y + r], fill=col[o["branch"]])
    im.save(sys.argv[1])
