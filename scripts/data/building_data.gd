class_name BuildingData extends Resource
## One building type. Filled from data/buildings.json by DB.
var id := ""; var name := ""; var desc := ""; var kind := ""
var cat := 1
var size := Vector2(4, 4)
var h := 3.0
var cost := {}
var hp: Array = [100]
var preplaced := false
var walkable := false
var raw := {}
## A "ring" entry in the data holds values that differ on the round map.
func p(key: String, fallback = 0.0):
	var o = raw.get("ring")
	return o[key] if o != null and o.has(key) and not Terrain.canyon() else raw.get(key, fallback)
## Per-level value. Arrays are indexed by level (1-based), scalars are constant.
func lv(key: String, level: int, fallback = 0.0):
	var v = raw.get(key, fallback)
	var x = v[clampi(level - 1, 0, v.size() - 1)] if v is Array and v.size() > 0 else v
	var more := level - hp.size()
	if more > 0 and raw.has("endless") and raw.endless.get("k", {}).has(key): x = float(x) * pow(float(raw.endless.k[key]), more)
	return x
func max_level() -> int: return hp.size()
## The last level money can buy. "endless" buildings go on past the last new model: {usd, scr, cor, grow, n, k: {stat: factor per level}}.
func top_level() -> int: return hp.size() + (int(raw.endless.get("n", 20)) if raw.has("endless") else 0)
func max_hp(level: int) -> float: return float(hp[clampi(level - 1, 0, hp.size() - 1)]) * (1.0 + 0.1 * maxi(0, level - hp.size()))
func upgrade_cost(level: int) -> Dictionary:
	if level >= top_level(): return {}
	if level >= max_level():
		var e: Dictionary = raw.endless; var n := level - max_level(); var o := {"usd": int(snappedf(float(e.usd) * pow(float(e.get("grow", 1.35)), n), 1000.0))}
		for r: String in ["scr", "cor", "hrt"]:
			if e.has(r): o[r] = int(e[r]) + n * int(e[r]) / 4
		return GameState.priced(o, kind == "dawn")
	if raw.has("up"): return GameState.priced(raw["up"][level - 1], kind == "dawn")
	# Coins climb steeply, scrap and cores gently, and a heart is a heart: a better gun must not cost more of them than a second one.
	var out := {}
	for k: String in cost: out[k] = ceili(float(cost[k]) * float((UP_USD if k == "usd" else [1.0, 1.0, 1.0] if k == "hrt" else UP_MATS)[clampi(level, 0, 2)]))
	return out
const UP_USD: Array[float] = [1.0, 1.4, 2.6]
const UP_MATS: Array[float] = [1.0, 1.0, 1.5]
static func from_dict(d: Dictionary) -> BuildingData:
	var b := BuildingData.new(); b.raw = d
	for k in d:
		if k == "size": b.size = Vector2(d[k][0], d[k][1])
		elif k in b: b.set(k, d[k])
	return b
