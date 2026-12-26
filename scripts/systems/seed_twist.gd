class_name SeedTwist
## What a typed seed does to a run: one kind and one mean change, a zombie that shows up more often, who waits behind
## which gate, two guns and one building on sale, and the air of the place. The same seed always gives the same run.
##
## Seed 0 (or nothing typed) is the normal game on random land. Inside, that is a negative run_seed: the land and the
## cards still come from the number, but nothing is twisted.
##
## The menu tells what a world does as soon as it is typed or rolled, see rules(). (Until December 2026 it was a secret.)
const LOOKS := {
	"": {},
	"night": {"sun": Color("a9bcff"), "sun_e": 1.05, "amb": Color("7382d0"), "amb_e": 0.80, "top": Color("0b1030"), "hor": Color("44558f"), "gnd": Color("1c2340"), "disc_col": Color("e8eeff"),
		"c_lit": Color("7684b8"), "c_shade": Color("1c2244"), "stars": 1.0, "fog": Color("2f3b6e"), "tint": Vector3(0.66, 0.72, 0.96), "grass": Vector3(0.74, 0.84, 1.05)},
	"mist": {"sun": Color("f0f0e6"), "sun_e": 1.15, "amb": Color("c4d0d4"), "amb_e": 0.85, "top": Color("9fb3bd"), "hor": Color("d8e0e0"), "gnd": Color("a9b5b0"), "c_lit": Color("eef2f2"), "c_shade": Color("b6c2c8"),
		"cover": 0.75, "fog": Color("ccd6d8"), "fog_d": 0.86, "fog_a": 35.0, "fog_b": 280.0, "gsat": 0.96},
	"rose": {"sun": Color("ffb6bc"), "top": Color("8a5fb8"), "hor": Color("ffb3c7"), "gnd": Color("b07a90"), "c_lit": Color("ffd6e4"), "c_shade": Color("b57fb0"), "fog": Color("f0b4c8"),
		"tint": Vector3(1.05, 0.86, 0.96), "grass": Vector3(1.08, 0.82, 0.98)},
	"autumn": {"sun": Color("ffd070"), "sun_e": 1.85, "top": Color("6f8fae"), "hor": Color("ffdf95"), "c_lit": Color("fff0c8"), "fog": Color("eccb88"), "tint": Vector3(1.10, 0.94, 0.76), "grass": Vector3(1.55, 0.98, 0.45)},
	"swamp": {"sun": Color("dcffa0"), "top": Color("2f5a3c"), "hor": Color("b8dc72"), "gnd": Color("4c6a3a"), "c_lit": Color("d6f0a0"), "c_shade": Color("4a7050"), "fog": Color("94b86c"), "fog_a": 55.0, "fog_b": 420.0,
		"tint": Vector3(0.86, 1.02, 0.78), "grass": Vector3(0.88, 1.10, 0.66)},
	"frost": {"sun": Color("e8f4ff"), "amb": Color("b4ccec"), "amb_e": 0.80, "top": Color("7fb4e0"), "hor": Color("eaf6ff"), "gnd": Color("c4d8e8"), "c_lit": Color("ffffff"), "c_shade": Color("bcd2ea"), "fog": Color("dcecf6"),
		"tint": Vector3(0.96, 1.04, 1.18), "grass": Vector3(1.05, 1.15, 1.75), "sat": 0.62, "embers": 0.0},
}
const GUN_SALE := 0.65
const BUILD_SALE := 0.8
## Points of the mix that go to the favourite, once the crew calls it at all.
const FAVOUR := 15

static var _for := 0
static var _t := {}
static var _data := {}

## Scripted runs measure the plain game, unless they ask for the twists.
static func on() -> bool: return GameState.run_seed > 0 and (Game.flag("twist") or not (Game.flag("test") or Game.flag("bot")))
static func now() -> Dictionary:
	if not on(): return {}
	if _for != GameState.run_seed: _for = GameState.run_seed; _t = of(_for)
	return _t

static func of(run_seed: int) -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string("res://data/twists.json"))
	var rng := RandomNumberGenerator.new(); rng.seed = hash([run_seed, "twist"])
	var good: Dictionary = _pick(rng, _data.kind)
	var bad: Dictionary = _pick(rng, (_data.mean as Array).filter(func(m: Dictionary) -> bool: return not m.mul.keys().any(func(k: String) -> bool: return good.mul.has(k))))
	var got: Array[Dictionary] = [good, bad]
	# The challenge of a week has two of each.
	if Weekly.week_of(run_seed) >= 0:
		for l: String in ["kind", "mean"]: got.append(_pick(rng, (_data[l] as Array).filter(func(m: Dictionary) -> bool: return not got.any(func(o: Dictionary) -> bool: return m.mul.keys().any(func(k: String) -> bool: return o.mul.has(k))))))
	var mul := {}
	for d: Dictionary in got: for k: String in d.mul: mul[StringName(k)] = float(d.mul[k])
	for k in 3: rng.randi()  # Used to deal the bosses, see BossManager.order(). Old seeds keep their guns this way.
	var guns := DB.weapons.keys().filter(func(id: String) -> bool: return int(DB.weapons[id].cost.get("usd", 0)) >= 500); guns.sort()
	var a: String = _pick(rng, guns); guns.erase(a); var b: String = _pick(rng, guns)
	var builds := DB.buildings.keys().filter(func(id: String) -> bool: return DB.buildings[id].kind in ["turret", "hazard", "barracks"] and int(DB.buildings[id].cost.get("usd", 0)) > 0); builds.sort()
	return {"good": got.filter(func(d: Dictionary) -> bool: return d in _data.kind).map(func(d: Dictionary) -> String: return d.text), "bad": got.filter(func(d: Dictionary) -> bool: return d in _data.mean).map(func(d: Dictionary) -> String: return d.text), "kind": good.id, "mean": bad.id, "mul": mul, "guns": [a, b], "build": _pick(rng, builds), "favour": rng.randi_range(1, 3), "look": _pick(rng, LOOKS.keys())}
static func _pick(rng: RandomNumberGenerator, from: Array) -> Variant: return from[rng.randi() % from.size()]

const SKIES := {"": "clear sky", "night": "night", "mist": "mist", "rose": "pink sky", "autumn": "autumn", "swamp": "swamp", "frost": "frost"}
## What the menu says about a typed world: {good: [..], bad: [..], more: what is on sale, who comes more often, the sky}. {} for the normal game.
static func rules(run_seed: int) -> Dictionary:
	if run_seed <= 0: return {}
	var t := of(run_seed)
	return {"good": t.good, "bad": t.bad, "more": "On sale: %s, %s, %s.  More %s, %s." % [DB.weapon(t.guns[0]).name, DB.weapon(t.guns[1]).name, DB.building(t.build).name, HudGoal.more(DB.tiers[t.favour].name), SKIES[t.look]]}

# ---------------------------------------------------------------- readings, all neutral in the normal game

static func factors() -> Dictionary: return now().get("mul", {})
static func gun_cost(w: WeaponData) -> Dictionary: return _less(w.cost, GUN_SALE) if w.id in now().get("guns", []) else w.cost
static func build_cost(id: String, cost: Dictionary) -> Dictionary: return _less(cost, BUILD_SALE) if now().get("build", "") == id else cost
static func _less(cost: Dictionary, k: float) -> Dictionary:
	if not cost.has("usd"): return cost
	var out := cost.duplicate(); out.usd = int(snappedf(float(cost.usd) * k, 5.0 if cost.usd < 10000 else 100.0)); return out
## The mix the horns really call: the favourite takes a few points from the largest other group.
static func crowd(mix: PackedInt32Array) -> PackedInt32Array:
	var f: int = now().get("favour", 0)
	if f == 0 or mix[f] <= 0: return mix
	var from := -1
	for t in mix.size(): if t != f and (from < 0 or mix[t] > mix[from]): from = t
	var n := mini(FAVOUR, mix[from]); var out := mix.duplicate(); out[f] += n; out[from] -= n
	return out
static func look() -> Dictionary: return LOOKS[now().get("look", "")]
