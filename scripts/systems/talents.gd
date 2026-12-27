class_name Talents
## What stays between runs: every game, won or lost, earns seeds, and seeds planted in the main menu grow talents on one great
## tree: four general branches, seven elements, see tools/talents/make_tree.py. A talent opens once one next to it has
## grown, whichever way you came: bridges lead from bough to bough.
##
## Whose they are (owner's rule), field who:
##   you   improves the player and always works: every machine applies its own. The host knows what friends brought, see meet().
##   base  touches coins and buildings and only counts for whoever hosts: the host's set (`team`) travels with the session and the save.
##   crew  is about experience and levels, which the crew shares: of each one the best rank that anybody brings counts, see lend().
## All of them are read through Boons.mult() and Boons.plus(), as cards and typed seeds are. The flowers do things of their own.
##
## A player without any talent has to be able to win: balance the 50,000 without them.
## Every win counts for the high scores (owner's rule). One without talents, planted or switched off by everybody in it, counts
## for a board of its own as well.
const CAP := 1000                                      ## seeds that can be planted at once: about a quarter of the tree
const KEEP := 60
const SHAPE := 3                                       ## of the tree, see _tidy()
const NIGHT_HEAL := 0.004                              ## of a building's health a second
const PIGGY := 300

static var all: Array[Dictionary] = []
static var by_id: Dictionary[String, Dictionary] = {}
## Who is joined to whom, both ways: from any talent that has grown the next may be reached, across the bridges too.
static var near: Dictionary[String, Array] = {}
static var branches: Array[Dictionary] = []
static var branch: Dictionary[String, Dictionary] = {}
## For the run being played.
static var own := false        ## this player's own talents work
static var team := {}          ## the host's talents for the base and the crew's best: id -> rank
static var kits: Dictionary[int, Dictionary] = {}  ## host: what friends brought for themselves, by peer
static var rid := ""
## False between the start of a session and its first moment of play: the old run may still be on its way out.
static var running := false
## What this run brought in, for the last screen.
static var gained := 0
## Nobody at this machine has finished a game yet: the one being played pays for a talent at least, see _over().
static var first := false
## Scripted runs get that only when they ask: this before the start, or --first.
static var ask_first := false

static func load_data() -> void:
	if not all.is_empty(): return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/talents.json"))
	for b: Dictionary in d.branches: branches.append(b); branch[String(b.id)] = b
	for t: Dictionary in d.talents: all.append(t); by_id[String(t.id)] = t; near[String(t.id)] = []
	for t in all: for id: String in t.from + t.get("bridge", []): near[t.id].append(id); near[id].append(t.id)

# ---------------------------------------------------------------- the garden, on disk with the badges

static func garden() -> Dictionary:
	var g: Dictionary = Platform.local.garden
	if int(g.get("shape", 1)) < SHAPE: _tidy(g)
	return g
static func seeds() -> int: return int(garden().get("seeds", 0))
static func rank(id: String) -> int: return clampi(int(garden().get("planted", {}).get(id, 0)), 0, int(by_id[id].ranks)) if by_id.has(id) else 0
static func planted(b := "") -> int:
	load_data(); var n := 0; var set_in: Dictionary = garden().get("planted", {})
	for id: Variant in set_in: if by_id.has(id) and (b == "" or by_id[id].branch == b): n += rank(id) * int(by_id[id].price)
	return n
static func left() -> int: return maxi(0, mini(seeds(), CAP) - planted())
## The tree got its fan in December 2026. What still hangs together stays where it is, the rest is back in the hand.
static func _tidy(g: Dictionary) -> void:
	load_data(); g["shape"] = SHAPE; var was: Dictionary = g.get("planted", {})
	if was.is_empty(): return
	g["planted"] = _rooted(was); g["moved"] = true
## Those of a set that are joined to the trunk.
static func _rooted(from: Dictionary) -> Dictionary:
	var out := {}; var more := true
	while more:
		more = false
		for id: Variant in from:
			if out.has(id) or not by_id.has(id) or int(from[id]) <= 0: continue
			var t := by_id[id]
			if (t.from.is_empty() or near[id].any(func(q: String) -> bool: return out.has(q))) and (not t.has("needs") or out.has(t.needs)): out[id] = int(from[id]); more = true
	return out
## One next to it has grown.
static func reached(id: String) -> bool: return by_id[id].from.is_empty() or near[id].any(func(q: String) -> bool: return rank(q) > 0)
## "" when one more rank may grow, else a short reason.
static func why_not(id: String) -> String:
	load_data(); var t := by_id[id]
	if rank(id) >= int(t.ranks): return "Fully grown"
	if not reached(id): return "Grow one next to it first"
	if t.has("needs") and rank(t.needs) == 0: return "Needs %s" % by_id[t.needs].name
	if planted() + int(t.price) > CAP: return "The tree is full: %d seeds" % CAP
	if left() < int(t.price): return "Costs %d seeds, you have %d" % [t.price, left()]
	return ""
static func plant(id: String) -> bool:
	if why_not(id) != "": return false
	garden().get_or_add("planted", {})[id] = rank(id) + 1; _changed(); return true
## Takes one rank back, unless others would hang in the air.
static func can_pull(id: String) -> bool:
	if rank(id) == 0: return false
	var rest: Dictionary = garden().planted.duplicate(); rest[id] = rank(id) - 1
	if rest[id] == 0: rest.erase(id)
	return _rooted(rest).size() == rest.size()
static func pull(id: String) -> bool:
	if not can_pull(id): return false
	garden().planted[id] = rank(id) - 1
	if garden().planted[id] == 0: garden().planted.erase(id)
	_changed(); return true
static func dig_up() -> void: garden()["planted"] = {}; _changed()
static func wanted() -> bool: return not bool(garden().get("off", false))
static func want(on: bool) -> void: garden()["off"] = not on; _changed()
static func _changed() -> void: Platform.local.save()
## Something could grow right now, for the mark in the menu.
static func ripe() -> bool:
	load_data(); var n := left()
	return n > 0 and all.any(func(t: Dictionary) -> bool: return int(t.price) <= n and why_not(t.id) == "")
## What it does, in words, with this many ranks.
static func text(t: Dictionary, n := 1) -> String:
	var s: String = t.text; var by: Dictionary = t.get("mul", t.get("add", {}))
	if by.is_empty() or not s.contains("{"): return s
	var v: float = absf(float(by.values()[0])) * n
	s = s.replace("{p}", _short(v * 100.0)).replace("{v}", _short(v))
	var a := s.find("[")
	if a >= 0: var e := s.find("]"); var two := s.substr(a + 1, e - a - 1).split("|"); s = s.left(a) + (two[0] if is_equal_approx(v, 1.0) else two[1]) + s.substr(e + 1)
	return s
static func _short(v: float) -> String: return str(roundi(v)) if absf(v - roundf(v)) < 0.01 else str(snappedf(v, 0.1))
const WHOSE := {"you": "Always yours", "base": "When you play solo or host", "crew": "The crew uses the best one"}

# ---------------------------------------------------------------- a run

## Scripted runs measure the game without talents, unless they ask: --talents.
static func allowed() -> bool: return not (Game.flag("test") or Game.flag("bot")) or Game.flag("talents")
static func _mine(whos: Array) -> Dictionary:
	load_data(); var out := {}
	for id: Variant in garden().get("planted", {}): if by_id.has(id) and by_id[id].who in whos and rank(id) > 0: out[id] = rank(id)
	return out
## What this player adds to the base and to the crew.
static func shared() -> Dictionary: return _mine(["base", "crew"])
## A set that came from another machine or a file: known talents only, never more ranks than there are.
static func clean(d: Variant, whos: Array = ["base", "crew"]) -> Dictionary:
	load_data(); var out := {}
	if d is Dictionary:
		for id: Variant in d:
			if id is String and by_id.has(id) and by_id[id].who in whos and (d[id] is int or d[id] is float) and int(d[id]) > 0: out[id] = mini(int(d[id]), int(by_id[id].ranks))
	return out
static func veterans(d: Dictionary) -> Dictionary: return clean(d, ["crew"])
## What a friend brings along: theirs for the crew, and their own so that the host knows what they can do.
static func bring() -> Dictionary: return _mine(["you", "crew"]) if own else {}
## The best rank of each counts, and stays for the run when its owner leaves. True when this set made anything better.
static func lend(d: Variant) -> bool:
	var better := false; var got := veterans(d if d is Dictionary else {})
	for id: String in got: if int(got[id]) > int(team.get(id, 0)): team[id] = int(got[id]); better = true
	if better and Game.boons: Game.boons._sum()
	return better
static func meet(peer: int, d: Variant) -> void: kits[peer] = clean(d, ["you"]) if allowed() else {}
## What the host sends along with a new run.
static func pack() -> Dictionary:
	# Measuring: --bot --talents --garden=fire,gunner plays with whole branches.
	if Game.flag("bot") and Game.arg("garden", "") != "":
		load_data(); var g := {}
		for t in all: if t.branch in Game.arg("garden", "").split(",") or t.branch == "trunk": g[t.id] = int(t.ranks)
		Platform.local.garden = {"seeds": CAP, "planted": g, "given": {}, "shape": SHAPE}
	return {"bean": Beans.chosen(), "team": shared() if allowed() and wanted() else {}, "rid": "%d.%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec() % 1000000]}
## s: what pack() made, the same on every machine.
static func begin(s: Dictionary) -> void:
	load_data()
	if GameState.active(): harvest()
	running = false; own = allowed() and wanted(); team = clean(s.get("team")); kits.clear(); rid = str(s.get("rid", "")); gained = 0; first = _newcomer()
	if not GameState.phase_changed.is_connected(_over): GameState.phase_changed.connect(_over)
## Does this player bring anything of their own? And does anybody or the base in this run?
static func grown() -> bool: return own and not _mine(["you"]).is_empty()
static func used() -> bool: return not team.is_empty() or grown() or GameState.stats.values().any(func(s: Dictionary) -> bool: return float(s.get("grown", 0.0)) > 0.0)
static func has(id: String) -> bool: return by_id.has(id) and _rank_now(by_id[id]) > 0
static func _rank_now(t: Dictionary) -> int: return (rank(t.id) if own else 0) if t.who == "you" else int(team.get(t.id, 0))
## Host: whether this player has a flower of their own.
static func of(peer: int, id: String) -> bool: return has(id) if peer == Net.my_id() else int(kits.get(peer, {}).get(id, 0)) > 0
static func anybody(id: String) -> bool: return has(id) or kits.values().any(func(k: Dictionary) -> bool: return k.has(id))
## kind: "mul" gives factors, "add" sums. Several talents may share a key.
static func effects(kind: String) -> Dictionary:
	var out := {}
	for t in all:
		if not t.has(kind): continue
		var n := _rank_now(t)
		if n > 0: for k: String in t[kind]: out[StringName(k)] = float(out.get(StringName(k), 1.0)) * (1.0 + float(t[kind][k]) * n) if kind == "mul" else float(out.get(StringName(k), 0.0)) + float(t[kind][k]) * n
	return out
## Host: what one player's own talents make of a number. Boons.mult() holds this machine's own ones already.
static func factor(peer: int, key: StringName) -> float:
	var k := 1.0; var set_in: Dictionary = (_mine(["you"]) if own else {}) if peer == Net.my_id() else kits.get(peer, {})
	for id: String in set_in: k *= 1.0 + float(by_id[id].get("mul", {}).get(String(key), 0.0)) * int(set_in[id])
	return k
## How much more than its book says a friend's gun may do, see HordeManager._hit_limits.
const FORCE: Array[StringName] = [&"gun_damage", &"gun_rate", &"head", &"boss_guns", &"prey_burn", &"prey_slow", &"prey_acid", &"fire_guns", &"frost_guns", &"storm_guns", &"acid_guns", &"burn_power"]
## The big ones at the tips and what they are worth at their best.
const BIG := {"showdown": 5.0, "point_blank": 1.6, "let_it_rain": 1.5, "full_power": 2.0, "cold_blood": 1.8, "walking_fortress": 1.35}
static func room(peer: int) -> float:
	if peer == Net.my_id() or not kits.has(peer): return 1.0
	var k := 1.0
	for key in FORCE: k *= factor(peer, key)
	# One gun at a time: the best class counts.
	var best := 1.0
	for c: StringName in [&"pistol", &"shotgun", &"smg", &"rifle", &"sniper", &"sprayer", &"heavy"]: best = maxf(best, factor(peer, StringName(c + "_dmg")) * factor(peer, StringName(c + "_rate")))
	var tip := 1.0
	for id: String in BIG: if of(peer, id): tip = maxf(tip, BIG[id])
	return k * best * tip * (1.1 if of(peer, "high_noon") else 1.0) * (3.0 if of(peer, "lucky_shot") else 1.0)

# ---------------------------------------------------------------- seeds

## Seeds a run is worth so far. Losing pays too: everything but the last part.
static func worth(kills: int, gates: int, won: bool, goal: int) -> int:
	return int(10.0 * sqrt(kills / 50000.0)) + 3 * gates + (roundi(10.0 * pow(goal / 50000.0, 0.25)) if won else 0)
## Pays what this run has earned and not been paid yet. Loading an old save of it does not pay twice.
static func harvest(won := false) -> int:
	if rid == "" or not running or (Game.automated() and not Game.flag("talents")): return 0
	var given: Dictionary = garden().get_or_add("given", {}); var n := roundi(worth(GameState.kills, GameState.gates(), won, GameState.goal) * (factor(Net.my_id(), &"seeds") if own else 1.0)) - int(given.get(rid, 0))
	return _give(n) if n > 0 else 0
static func _give(n: int) -> int:
	var given: Dictionary = garden().get_or_add("given", {})
	given[rid] = int(given.get(rid, 0)) + n; garden()["seeds"] = seeds() + n; gained += n
	while given.size() > KEEP: given.erase(given.keys()[0])
	Platform.local.save(); return n
## What the cheapest talent costs that can grow first.
static func least() -> int:
	load_data(); var n := CAP
	for t in all: if t.from.is_empty(): n = mini(n, int(t.price))
	return n
## Once per profile: the garden remembers it, and whoever has a finished game on record from before that is no newcomer.
static func _newcomer() -> bool:
	if garden().get("first", false) or (Game.automated() and not ask_first and not Game.flag("first")): return false
	var d := Records._data(); return d.runs.is_empty() and (d.get("furthest", {}) as Dictionary).is_empty()
## The end of a game, after harvest(). The first one a player finishes, won or lost, pays for one talent at least: losing has to
## feel like a start. Walking out is not finishing.
static func _over(p: GameState.Phase) -> void:
	if not first or rid == "" or not running or not p in [GameState.Phase.VICTORY, GameState.Phase.DEFEAT]: return
	first = false; garden()["first"] = true
	_give(maxi(0, least() - int(garden().get("given", {}).get(rid, 0))))
