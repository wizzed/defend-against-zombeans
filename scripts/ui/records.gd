class_name Records
## Personal bests on this machine: user://records.json. Keyed by player count, goal, body rule and map.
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
static func key(players: int, goal: int, strict: bool, map := &"") -> String:
	return "%dp_%d%s%s" % [players, goal, "_strict" if strict else "", "_ring" if (map if map != &"" else GameState.map) == &"ring" else ""]
static func best(players: int, goal: int, strict := false, map := &"") -> Dictionary: return _data().runs.get(key(players, goal, strict, map), {})
static func flag(n: String) -> bool: return bool(_data().flags.get(n, false))
static func set_flag(n: String, v: bool) -> void: _data().flags[n] = v; _save()
## The run on screen now, as a record.
static func current() -> Dictionary:
	return {"time": GameState.run_time, "relax": GameState.relax_time, "kps": GameState.peak_kps, "volume": GameState.peak_volume, "built": GameState.buildings_built,
		"usd": int(Economy.total_earned.usd), "seed": GameState.run_seed, "map": String(GameState.map), "continued": GameState.continued, "auto": Game.hud.auto.auto_t if Game.hud else 0.0, "idle": Game.hud.auto.idle_t if Game.hud else 0.0, "hype": Game.hype.share() if Game.hype else 0.0, "date": Time.get_date_string_from_system(), "splits": GameState.splits.duplicate(true)}
## Who won it: "hands on", "hands off" or "half and half", going by this player's rest while the village ran itself. "" for old records.
static func how(run: Dictionary) -> String:
	if not run.has("auto"): return ""
	var f := float(run.idle) / float(run.auto) if float(run.auto) > 60.0 else 0.0
	return "hands off" if f >= 0.7 else "half and half" if f > 0.25 else "hands on"
## Files a finished run. Returns the best that stood before it ({} when this is the first).
static func submit(run: Dictionary) -> Dictionary:
	var k := key(players(), GameState.goal, GameState.strict_bodies); var old: Dictionary = _data().runs.get(k, {})
	if old.is_empty() or float(run.time) < float(old.time): _d.runs[k] = run; _save()
	return old
