class_name WeaponData extends Resource
## One weapon. Filled from data/weapons.json by DB. That object is Mk I; at(level) gives the upgraded gun.
const MAX_MK := 5
const WHOLE: Array[String] = ["mag", "pellets", "pierce", "chain", "burst"]
## The curve every gun shares: mult, price, scr, cor, hrt, tier_mats. See docs/CONTRACTS.md, "Gun levels".
static var shared := {}

var id := ""; var name := ""; var cat := ""; var desc := ""
var slot := 1; var tier := 0
var dmg := 10.0; var pellets := 1; var rate := 4.0; var mag := 10; var reload := 1.0
var range := 50.0; var head := 2.0; var spread := 0.0
## semi | auto | burst | spray | lob | rocket | arc | rail
var mode := "semi"
var cost := {}
## Every raw key, including the rare ones (pierce, aoe, chain, burn, zoom, alt, ...).
var raw := {}
var mk := 1
## What the perks unlocked so far do: effect name -> its numbers. Empty below Mk III.
var fx := {}
## The gun's own color from Mk III on: trim, muzzle flash and tracers.
var glow := Color.WHITE
var _marks: Array[WeaponData] = []

func p(key: String, fallback = 0.0): return raw.get(key, fallback)
## Damage of one trigger pull, all pellets. Blasts from perks are fractions of it.
func volley() -> float: return dmg * pellets

static func from_dict(d: Dictionary) -> WeaponData:
	var w := WeaponData.new(); w.raw = d
	for k in d:
		if k in w: w.set(k, d[k])
	w.glow = Color(String(d.get("up", {}).get("glow", "#ffc93c")))
	return w

## This gun at a level, 1 to 5. Call it on the object DB hands out. Built once, then shared: do not change it.
func at(level: int) -> WeaponData:
	level = clampi(level, 1, MAX_MK)
	if level == 1: return self
	while _marks.size() < MAX_MK - 1: _marks.append(_make(_marks.size() + 2))
	return _marks[level - 2]

func _make(level: int) -> WeaponData:
	var d := raw.duplicate(); var up: Dictionary = raw.get("up", {}); var on := {}
	for l: int in [3, 5]:
		if level < l: continue
		var k: Dictionary = perk(l)
		# A perk may replace a base number. The curve below still applies on top of it.
		for s: String in k.get("set", {}): d[s] = k.set[s]
		for e: String in k:
			if not e in ["name", "text", "set"]: on[e] = k[e]
	var mult: Dictionary = (shared.get("mult", {}) as Dictionary).merged(up.get("mult", {}), true)
	for m: String in mult:
		if not d.has(m): continue
		var v := float(d[m]) * float(mult[m][level - 1])
		d[m] = ceili(v - 0.001) if m in WHOLE else v
	var w := WeaponData.from_dict(d); w.mk = level; w.fx = on
	return w

## The signature perk unlocked at Mk 3 or 5: {name, text, ...}.
func perk(level: int) -> Dictionary: return raw.get("up", {}).get("perks", {}).get(str(level), {})

## Price of going from the level below to this one. {} when there is no such level.
func upgrade_cost(level: int) -> Dictionary:
	if level < 2 or level > MAX_MK: return {}
	var base := float(raw.get("up", {}).get("price_base", cost.get("usd", 100))); var usd := base * float(shared.price[level - 1])
	var out := {"usd": int(snappedf(usd, 10.0 if usd < 1000.0 else (50.0 if usd < 10000.0 else 1000.0)))}
	for m: String in ["scr", "cor", "hrt"]:
		var n := roundi(float(shared[m][level - 1]) * float(shared.tier_mats[tier]))
		if n > 0: out[m] = n
	# A gun may name its own price for a level: the top guns finish only after Siren L6.
	var own: Dictionary = raw.get("up", {}).get("cost", {}).get(str(level), {})
	for m: String in own: out[m] = int(own[m])
	return out

static func roman(level: int) -> String: return ["I", "II", "III", "IV", "V"][clampi(level, 1, MAX_MK) - 1]
static func mark(level: int) -> String: return "Mk " + roman(level)
