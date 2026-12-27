class_name Records
## Personal bests on this machine: user://records.json. Keyed by player count, goal and map. "_strict" stays in the key: times from when one zombie could count for 25 are not comparable.
const PATH := "user://records.json"
static var _d := {}
static func _data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_d = j if j is Dictionary else {}
		for k in ["runs", "flags"]: if not _d.get(k) is Dictionary: _d[k] = {}
	return _d
static func _save() -> void:
	Settings.write_file(PATH, JSON.stringify(_d, "\t"))
## Everyone who took part, also those who left early (see AchievementTracker). By name, so coming back does not count twice.
static func players() -> int:
	var names := {}
	for s: Dictionary in GameState.stats.values(): if s.has("name"): names[s.name] = true
	return clampi(maxi(Net.player_count(), names.size()), 1, 4)
static func key(players: int, goal: int, map := &"", size := &"") -> String:
	return "%dp_%d_strict%s" % [players, goal, "_ring" if (map if map != &"" else GameState.map) == &"ring" else ""] + _big(size if size != &"" else GameState.size)
## Every size of land has records of its own. The small one keeps the names it had before there were others.
static func _big(size: StringName) -> String: return "" if size == &"small" else "_" + size
static func best(players: int, goal: int, map := &"", size := &"") -> Dictionary: return _data().runs.get(key(players, goal, map, size), {})
## The co-op game to go back to: {address, name}. {} when there is none.
static func last_game() -> Dictionary:
	var g = _data().get("last_game"); return g if g is Dictionary and str(g.get("address", "")) != "" else {}
static func forget_last_game() -> void: if _data().erase("last_game"): _save()
static func set_last_game(address: String, host: String) -> void:
	if str(last_game().get("address", "")) == address and str(last_game().get("name", "")) == host: return
	_data()["last_game"] = {"address": address, "name": host}; _save()
## How far a lost run on this goal and map ever came: {kills, time}. {} when none did.
static func furthest(goal: int, map := &"", size := &"") -> Dictionary:
	var f = _data().get("furthest"); return f.get(key(1, goal, map, size), {}) if f is Dictionary else {}
static func note_furthest() -> void:
	if GameState.kills <= int(furthest(GameState.goal).get("kills", 0)): return
	if not _data().get("furthest") is Dictionary: _d.furthest = {}
	_d.furthest[key(1, GameState.goal)] = {"kills": GameState.kills, "time": GameState.run_time}; _save()
## Opens the five million: any win of a full million on this machine, alone or not, continued or hands off.
static func won_million() -> bool: return flag("million") or _data().runs.keys().any(func(k: String) -> bool: return "p_1000000_" in k)
## Best score of every weekly challenge finished here, by week.
static func weeks() -> Dictionary: return _data().get_or_add("weeks", {})
static func flag(n: String) -> bool: return bool(_data().flags.get(n, false))
static func set_flag(n: String, v: bool) -> void: _data().flags[n] = v; _save()
## The run on screen now, as a record.
static func current() -> Dictionary:
	var run := {"goal": GameState.goal, "guns": GameState.peak_guns, "boss": GameState.boss_hand / maxf(1.0, GameState.boss_n), "time": GameState.run_time, "relax": GameState.relax_time, "kps": GameState.peak_kps, "volume": GameState.peak_volume, "built": GameState.buildings_built,
		"usd": int(Economy.total_earned.usd), "seed": GameState.run_seed, "twists": SeedTwist.on(), "bean": Beans.now, "talents": Talents.used(), "map": String(GameState.map), "size": String(GameState.size), "continued": GameState.continued, "auto": Game.hud.auto.auto_t if Game.hud else 0.0, "idle": Game.hud.auto.idle_t if Game.hud else 0.0, "hype": Game.hype.share() if Game.hype else 0.0, "date": Time.get_date_string_from_system(), "splits": GameState.splits.duplicate(true), "boons": Game.boons.taken.duplicate() if Game.boons else [], "grades": Game.boons.grades.duplicate() if Game.boons else [], "kinds": Array(Game.horde.kills_kind) if Game.horde else []}
	run.score = int(RunScore.of(run).get("total", -1)); return run
## What fell in a run: {"tiers": [5 totals], "hand": by players, "auto": by the village, "share": hand / all}. {} for records without it.
static func toll(run: Dictionary) -> Dictionary:
	var k: Array = run.get("kinds", [])
	if k.size() < 10: return {}
	# grades: plain, giant (tiers 6 to 10), titan (11 to 15). hp: what they had to lose together.
	var out := {"tiers": [0, 0, 0, 0, 0], "grades": [0, 0, 0], "hand": 0, "auto": 0, "share": 0.0, "hp": 0.0}
	for i in k.size() / 2:
		var n := int(k[i * 2]) + int(k[i * 2 + 1]); out.tiers[i % 5] += n; out.grades[mini(i / 5, 2)] += n; out.auto += int(k[i * 2]); out.hand += int(k[i * 2 + 1])
		out.hp += float(n) * DB.tiers[i % 5].hp * HordeManager.GRADE_HP[mini(i / 5, 2)]
	out.share = float(out.hand) / maxf(1.0, out.hand + out.auto)
	return out
## Who won it: "hands on", "hands off" or "half and half", going by this player's rest while the village ran itself. "" for old records.
static func how(run: Dictionary) -> String:
	if not run.has("auto"): return ""
	var f := float(run.idle) / float(run.auto) if float(run.auto) > 60.0 else 0.0
	return "mostly by buildings" if f >= 0.7 else "half and half" if f > 0.25 else "hands on"
## Played through in one go and by hand. Only such a run may replace another one like it.
static func clean(run: Dictionary) -> bool: return int(run.get("continued", 0)) == 0 and how(run) != "mostly by buildings"
## The best continued or hands-off run, kept beside the clean best once there is one. {} when there is none.
static func side(players: int, goal: int, map := &"") -> Dictionary: return _data().runs.get(key(players, goal, map) + "_side", {})
## how() plus whether it was continued: what a list writes beside the time.
static func mark(run: Dictionary) -> String:
	var h := how(run); var who := str(run.get("bean", "plain"))
	if who != "plain": h = ("" if h == "" else h + ", ") + Beans.title(who)
	if Weekly.week_of(int(run.get("seed", 0))) >= 0: h = ("" if h == "" else h + ", ") + "weekly"
	elif run.get("twists", false): h = ("" if h == "" else h + ", ") + "world " + GameState.seed_text(int(run.get("seed", 0)))
	if int(run.get("continued", 0)) == 0: return h
	return "continued" if h == "" else h + ", continued"

# ---------------------------------------------------------------- top 10

const TOP := 10
## The rankings. "score" is the one that counts, see RunScore; the others look at the same runs from another side.
const ORDERS: Array[StringName] = [&"score", &"time", &"kinds", &"hand"]
## How much health the horde of a run had to lose: kills weighted by the hp of their tier. -1 when it was not counted.
static func toughness(run: Dictionary) -> float:
	var t := toll(run)
	if t.is_empty(): return -1.0
	return float(t.hp)
static func _rank(run: Dictionary, by: StringName) -> float:
	if by == &"score": return -float(RunScore.total(run))
	if by == &"kinds": return -toughness(run)
	if by == &"hand": var t := toll(run); return -float(t.share) if not t.is_empty() else 1.0
	return float(run.time)
static func _sorted(list: Array, by: StringName) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x := _rank(a, by); var y := _rank(b, by)
		return x < y if x != y else float(a.time) < float(b.time))
	return out.slice(0, TOP)
## Everything known about one kind of run. Files from before there was a list start it with the bests they hold.
static func _all(k: String) -> Array:
	var tops: Variant = _data().get("tops")
	if tops is Dictionary and tops.get(k) is Array: return tops[k]
	return [_d.runs.get(k, {}), _d.runs.get(k + "_side", {})].filter(func(r: Dictionary) -> bool: return not r.is_empty())
## Up to ten runs, best first: &"score" highest, &"time" fastest, &"kinds" toughest horde, &"hand" most killed by players. Hands-off and continued
## runs are in it, see mark(). Runs from before kills were sorted by kind come last in the other two.
## plain: only those that are known to have been won without talents.
static func top(players: int, goal: int, map := &"", by := &"time", size := &"", plain := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; out.assign(_sorted(_all(key(players, goal, map, size)).filter(func(r: Dictionary) -> bool: return not plain or r.get("talents", true) == false), by)); return out
## The number a ranking goes by, in words.
static func score_text(run: Dictionary, by := &"time") -> String:
	if by == &"score": return UI.commas(RunScore.total(run)) if RunScore.total(run) >= 0 else "no score"
	if by == &"time": return GameState.clock(run.time)
	var t := toll(run)
	if t.is_empty(): return "not counted"
	return "%s horde health" % Economy.short(roundi(toughness(run))) if by == &"kinds" else "%d%% by players" % roundi(float(t.share) * 100.0)
## A run stays as long as it is among the ten best of any ranking, of all runs or of those without talents.
static func _list(k: String, run: Dictionary) -> void:
	var all := _all(k).duplicate(); all.append(run); var keep: Array = []
	var pure := all.filter(func(r: Dictionary) -> bool: return r.get("talents", true) == false)
	for by in ORDERS: for r: Dictionary in _sorted(all, by) + _sorted(pure, by): if not keep.any(func(q: Dictionary) -> bool: return is_same(q, r)): keep.append(r)
	if not _d.get("tops") is Dictionary: _d.tops = {}
	_d.tops[k] = keep

## Files a finished run. Returns the best that stood before it ({} when this is the first).
## The first win of any kind takes the slot, a clean one takes it from any other kind, and from then on only a faster clean one does.
static func submit(run: Dictionary) -> Dictionary:
	var k := key(players(), GameState.goal); var old: Dictionary = _data().runs.get(k, {}); var s := k + "_side"
	_list(k, run)
	var w := Weekly.week_of(int(run.get("seed", 0)))
	if w >= 0: weeks()[str(w)] = maxi(int(weeks().get(str(w), -1)), RunScore.total(run))
	if old.is_empty(): _d.runs[k] = run
	elif clean(run) and not clean(old): _faster(s, old); _d.runs[k] = run
	elif clean(old) and not clean(run): _faster(s, run)
	else: _faster(k, run)
	_save()
	return old
static func _faster(k: String, run: Dictionary) -> void:
	var was: Dictionary = _d.runs.get(k, {})
	if was.is_empty() or float(run.time) < float(was.time): _d.runs[k] = run
