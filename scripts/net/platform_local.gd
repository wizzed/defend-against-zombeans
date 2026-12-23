class_name PlatformLocal extends RefCounted
## Achievements, stats and best times in user://platform.json. Works everywhere, always.
const PATH := "user://platform.json"
const KEEP := 20
var unlocked := {}               ## id -> unix time
var stats := {}
var boards := {}                 ## board -> [{name, seconds, when}], best first
## Seeds and talents, see Talents: {"seeds", "planted": {id: rank}, "given": {run: seeds}, "off"}.
var garden := {}
var dirty := false

func open() -> void:
	for path: String in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(path): continue
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
			unlocked = j.data.get("unlocked", {}); stats = j.data.get("stats", {}); boards = j.data.get("boards", {})
			garden = j.data.get("garden", {}) if j.data.get("garden") is Dictionary else {}
			return

## Write to a side file first: a crash halfway must not eat someone's records.
func save() -> void:
	dirty = false
	var tmp := PATH + ".new"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"version": 1, "unlocked": unlocked, "stats": stats, "boards": boards, "garden": garden}, "\t")); f.close()
	if FileAccess.file_exists(PATH): DirAccess.copy_absolute(PATH, PATH + ".bak"); DirAccess.remove_absolute(PATH)
	DirAccess.rename_absolute(tmp, PATH)

func unlock(id: String) -> bool:
	if unlocked.has(id): return false
	unlocked[id] = int(Time.get_unix_time_from_system()); save()
	return true

func submit_time(board: String, seconds: float, who: String, details := PackedInt32Array()) -> void:
	var l: Array = boards.get_or_add(board, [])
	l.append({"name": who, "seconds": seconds, "when": int(Time.get_unix_time_from_system()), "details": Array(details)})
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seconds < b.seconds)
	if l.size() > KEEP: l.resize(KEEP)
	save()
func best_time(board: String) -> float:
	var l: Array = boards.get(board, [])
	return l[0].seconds if not l.is_empty() else 0.0
func entries(board: String) -> Array:
	var out := []
	for e: Dictionary in boards.get(board, []): out.append({"rank": out.size() + 1, "name": e.name, "seconds": e.seconds, "me": true, "details": PackedInt32Array(e.get("details", []))})
	return out
