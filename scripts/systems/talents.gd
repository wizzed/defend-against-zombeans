class_name Talents
## What stays between runs: every game, won or lost, earns seeds, and seeds planted in the main menu grow talents.
##
## Two kinds (owner's rule). The gunner's improve the player and always work: every machine applies its own. The builder's
## and the commander's touch coins and buildings and only count for whoever hosts: the host's set (`team`) travels with
## the session and the save. The veteran's are about experience and levels, which the crew shares: of each one the best rank that
## anybody in the crew brings counts for all, see lend(). All of them are read through Boons.mult() and Boons.plus(), as cards and typed seeds are.
##
## A player without any talent has to be able to win: balance the 50,000 without them.
## Every win counts for the high scores (owner's rule). One without talents, planted or switched off by everybody in it, counts
## for a board of its own as well.
const CAP := 400                                       ## seeds that can be planted at once: two stalks
const ROW_NEEDS: Array[int] = [0, 15, 40, 100]         ## seeds in the same stalk before a row opens
const KEEP := 60
const NIGHT_HEAL := 0.004                              ## of a building's health a second

static var all: Array[Dictionary] = []
static var by_id: Dictionary[String, Dictionary] = {}
static var stalks: Array = []
## For the run being played.
static var own := false        ## this player's gunner talents work
static var team := {}          ## the host's builder and commander talents: id -> rank
static var rid := ""
## False between the start of a session and its first moment of play: the old run may still be on its way out.
static var running := false
## What this run brought in, for the last screen.
static var gained := 0

static func load_data() -> void:
	if not all.is_empty(): return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/talents.json"))
	stalks = d.stalks
	for t: Dictionary in d.talents: all.append(t); by_id[String(t.id)] = t

# ---------------------------------------------------------------- the garden, on disk with the badges

static func garden() -> Dictionary: return Platform.local.garden
static func seeds() -> int: return int(garden().get("seeds", 0))
static func rank(id: String) -> int: return clampi(int(garden().get("planted", {}).get(id, 0)), 0, int(by_id[id].ranks)) if by_id.has(id) else 0
static func planted(stalk := "") -> int:
	load_data(); var n := 0
	for t in all: if stalk == "" or t.stalk == stalk: n += rank(t.id) * int(t.price)
	return n
static func left() -> int: return maxi(0, mini(seeds(), CAP) - planted())
## "" when one more rank may grow, else a short reason.
static func why_not(id: String) -> String:
	load_data(); var t := by_id[id]
	if rank(id) >= int(t.ranks): return "Fully grown"
	var short := ROW_NEEDS[int(t.row)] - planted(t.stalk)
	if short > 0: return "Plant %d more in this stalk first" % short
	if t.has("needs") and rank(t.needs) == 0: return "Needs %s" % by_id[t.needs].name
	if planted() + int(t.price) > CAP: return "The garden is full: %d seeds" % CAP
	if left() < int(t.price): return "Costs %d seeds, you have %d" % [t.price, left()]
	return ""
static func plant(id: String) -> bool:
	if why_not(id) != "": return false
	garden().get_or_add("planted", {})[id] = rank(id) + 1; _changed(); return true
static func dig_up() -> void: garden()["planted"] = {}; _changed()
static func wanted() -> bool: return not bool(garden().get("off", false))
static func want(on: bool) -> void: garden()["off"] = not on; _changed()
static func _changed() -> void: Platform.local.save()
## Something could grow right now, for the mark in the menu.
static func ripe() -> bool: load_data(); return all.any(func(t: Dictionary) -> bool: return why_not(t.id) == "")

# ---------------------------------------------------------------- a run

## Scripted runs measure the game without talents, unless they ask: --talents.
static func allowed() -> bool: return not (Game.flag("test") or Game.flag("bot")) or Game.flag("talents")
## What this player adds to the base.
static func shared() -> Dictionary:
	load_data(); var out := {}
	for t in all: if t.stalk != "gunner" and rank(t.id) > 0: out[t.id] = rank(t.id)
	return out
## A set that came from another machine or a file: known talents only, never more ranks than there are.
static func clean(d: Variant) -> Dictionary:
	load_data(); var out := {}
	if d is Dictionary:
		for id: Variant in d:
			if id is String and by_id.has(id) and by_id[id].stalk != "gunner" and (d[id] is int or d[id] is float) and int(d[id]) > 0: out[id] = mini(int(d[id]), int(by_id[id].ranks))
	return out
static func veterans(d: Dictionary) -> Dictionary:
	var out := {}
	for id: String in d: if by_id[id].stalk == "veteran": out[id] = d[id]
	return out
## What a friend brings along for the crew: their veteran talents.
static func bring() -> Dictionary: load_data(); return veterans(shared()) if own else {}
## The best rank of each counts, and stays for the run when its owner leaves. True when this set made anything better.
static func lend(d: Variant) -> bool:
	var better := false; var got := veterans(clean(d))
	for id: String in got: if int(got[id]) > int(team.get(id, 0)): team[id] = int(got[id]); better = true
	if better and Game.boons: Game.boons._sum()
	return better
## What the host sends along with a new run.
static func pack() -> Dictionary:
	# Measuring: --bot --talents --garden=veteran,gunner plays with whole stalks.
	if Game.flag("bot") and Game.arg("garden", "") != "":
		load_data(); var g := {}
		for t in all: if t.stalk in Game.arg("garden", "").split(","): g[t.id] = int(t.ranks)
		Platform.local.garden = {"seeds": CAP, "planted": g, "given": {}}
	return {"team": shared() if allowed() and wanted() else {}, "rid": "%d.%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]}
## s: what pack() made, the same on every machine.
static func begin(s: Dictionary) -> void:
	load_data()
	if GameState.active(): harvest()
	running = false; own = allowed() and wanted(); team = clean(s.get("team")); rid = str(s.get("rid", "")); gained = 0
## Does this player bring anything of their own? And does anybody or the base in this run?
static func grown() -> bool: return own and all.any(func(t: Dictionary) -> bool: return t.stalk == "gunner" and rank(t.id) > 0)
static func used() -> bool: return not team.is_empty() or grown() or GameState.stats.values().any(func(s: Dictionary) -> bool: return float(s.get("grown", 0.0)) > 0.0)
static func has(id: String) -> bool:
	return by_id.has(id) and _rank_now(by_id[id]) > 0
static func _rank_now(t: Dictionary) -> int: return (rank(t.id) if own else 0) if t.stalk == "gunner" else int(team.get(t.id, 0))
## kind: "mul" gives factors, "add" sums. Several talents may share a key.
static func effects(kind: String) -> Dictionary:
	var out := {}
	for t in all:
		var n := _rank_now(t)
		if n > 0: for k: String in t.get(kind, {}): out[StringName(k)] = float(out.get(StringName(k), 1.0)) * (1.0 + float(t[kind][k]) * n) if kind == "mul" else float(out.get(StringName(k), 0.0)) + float(t[kind][k]) * n
	return out
## The host cannot see what a friend's own talents are, so it leaves room for all of them.
static func friend(key: StringName) -> float:
	if not Net.online or not allowed(): return 1.0
	var k := 1.0
	for t in all: if t.stalk == "gunner" and t.get("mul", {}).has(String(key)): k *= 1.0 + float(t.mul[String(key)]) * int(t.ranks)
	return k
static func room() -> float: return friend(&"gun_damage") * friend(&"gun_rate") * friend(&"head")

# ---------------------------------------------------------------- seeds

## Seeds a run is worth so far. Losing pays too: everything but the last part.
static func worth(kills: int, gates: int, won: bool, goal: int) -> int:
	return int(10.0 * sqrt(kills / 50000.0)) + 3 * gates + (roundi(10.0 * pow(goal / 50000.0, 0.25)) if won else 0)
## Pays what this run has earned and not been paid yet. Loading an old save of it does not pay twice.
static func harvest(won := false) -> int:
	if rid == "" or not running or (Game.automated() and not Game.flag("talents")): return 0
	var given: Dictionary = garden().get_or_add("given", {}); var n := worth(GameState.kills, GameState.gates(), won, GameState.goal) - int(given.get(rid, 0))
	if n <= 0: return 0
	given[rid] = int(given.get(rid, 0)) + n; garden()["seeds"] = seeds() + n; gained += n
	while given.size() > KEEP: given.erase(given.keys()[0])
	Platform.local.save(); return n
