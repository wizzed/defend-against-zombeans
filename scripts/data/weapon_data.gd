class_name WeaponData extends Resource
## One weapon. Filled from data/weapons.json by DB. That object is Mk I; at(level) gives the upgraded gun.
## Levels past Mk V are "endless" ones, like the buildings have: Mk V+1, Mk V+2 and so on, a bit more damage each time.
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
## Endless levels on top of Mk V. mk itself stays 5, so looks and sounds stop growing there.
var plus := 0
## What the perks unlocked so far do: effect name -> its numbers. Empty below Mk III.
var fx := {}
## The gun's own color from Mk III on: trim, muzzle flash and tracers.
var glow := Color.WHITE
## Pistols: no magazine, no spare rounds, no reload.
var endless := false
var _marks: Array[WeaponData] = []

func p(key: String, fallback = 0.0): return raw.get(key, fallback)
## Has a heat bar in place of a magazine.
func heats() -> bool: return mag == 0 and not endless
## Damage of one trigger pull, all pellets. Blasts from perks are fractions of it.
func volley() -> float: return dmg * pellets

static func from_dict(d: Dictionary) -> WeaponData:
	var w := WeaponData.new(); w.raw = d
	for k in d:
		if k in w: w.set(k, d[k])
	if w.endless: w.mag = 0; w.reload = 0.0
	if d.has("frenzy"): w.fx = {"frenzy": d.frenzy}  # A trait of its own, from Mk I on.
	w.glow = Color(String(d.get("up", {}).get("glow", "#ffc93c")))
	return w

## The last level money can buy.
static func top_level() -> int: return MAX_MK + int(shared.get("endless", {}).get("n", 0))

## This gun at a level, 1 to top_level(). Call it on the object DB hands out. Built once, then shared: do not change it.
func at(level: int) -> WeaponData:
	level = clampi(level, 1, top_level())
	if level == 1: return self
	while _marks.size() < level - 1: _marks.append(_make(_marks.size() + 2))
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
		var v := float(d[m]) * float(mult[m][mini(level, MAX_MK) - 1])
		d[m] = ceili(v - 0.001) if m in WHOLE else v
	if level > MAX_MK:
		var more: Dictionary = shared.endless.k
		for m: String in more: if d.has(m): d[m] = float(d[m]) * pow(float(more[m]), level - MAX_MK)
	# The gun's own trait can come back as a perk, only stronger.
	if d.has("frenzy") and not on.has("frenzy"): on.frenzy = d.frenzy
	var w := WeaponData.from_dict(d); w.mk = mini(level, MAX_MK); w.plus = level - w.mk; w.fx = on
	return w

## The signature perk unlocked at Mk 3 or 5: {name, text, ...}.
func perk(level: int) -> Dictionary: return raw.get("up", {}).get("perks", {}).get(str(level), {})

## Price of going from the level below to this one. {} when there is no such level.
func upgrade_cost(level: int) -> Dictionary:
	if level < 2 or level > top_level(): return {}
	var base := float(raw.get("up", {}).get("price_base", cost.get("usd", 100)))
	if level > MAX_MK:
		var e: Dictionary = shared.endless; var n := level - MAX_MK - 1
		var first := float(raw.get("up", {}).get("cost", {}).get("endless", {}).get("usd", base * float(e.price)))
		return {"usd": int(snappedf(first * pow(float(e.grow), n), 100.0 if first < 50000.0 else 1000.0)), "cor": maxi(1, roundi(float(e.cor) * float(shared.tier_mats[tier]) * (1.0 + 0.25 * n)))}
	var usd := base * float(shared.price[level - 1])
	var out := {"usd": int(snappedf(usd, 10.0 if usd < 1000.0 else (50.0 if usd < 10000.0 else 1000.0)))}
	for m: String in ["scr", "cor", "hrt"]:
		var n := roundi(float(shared[m][level - 1]) * float(shared.tier_mats[tier]))
		if m == "hrt": n = floori(float(shared[m][level - 1]) * float(shared.tier_mats[tier]))  # Cheap guns never ask for a heart.
		if n > 0: out[m] = n
	# A gun may name its own price for a level: the top guns finish only after Siren L6.
	var own: Dictionary = raw.get("up", {}).get("cost", {}).get(str(level), {})
	for m: String in own:
		out[m] = int(own[m])
		if out[m] <= 0: out.erase(m)
	return out

# ---------------------------------------------------------------- what a player compares

## Cooling of a gun with a heat bar: vented by force, or let go in time.
const COOL_VENT := 0.30
const COOL_REST := 0.55
const COOL_BACK := 0.35  ## A vented gun fires again at this heat.
## Trigger pulls a second while firing, with the gaps between bursts.
func pulls() -> float: return rate * p("burst", 3) / (p("burst", 3) + 1.0) if mode == "burst" else rate
## Damage a second to one body over a whole magazine and its reload, or a whole heat cycle. Everything in the cone for a spray.
func sustained() -> float:
	var r := pulls(); var share := 1.0
	if mag > 0: share = (mag / r) / (mag / r + reload)
	elif heats(): var n := 1.0 / maxf(0.001, float(p("heat", 0.07))); share = (n / r) / (n / r + (1.0 - COOL_BACK) / COOL_VENT)
	return (volley() * r + float(p("burn"))) * share
## A jet soaks this many, the nearest first. The ones behind them stay dry.
func soaks() -> int: return 12 + 4 * (0 if mk < 3 else 1 if mk < 5 else 2) + 4 * maxi(0, tier - 2)
## One target or an area, in words for the Armory.
func type() -> String:
	if mode == "spray": return "Area, up to %d at once" % soaks()
	if mode == "rail": return "Area, a whole lane"
	if mode in ["lob", "rocket"]: return "Area, %.1f m blast" % float(p("aoe", 4.0))
	if mode == "arc": return "Chain lightning"
	return "Single, %d pellets" % pellets if pellets > 1 else "Single"
## Zombeans a shot goes through after the first one.
func pierces() -> int: return 0 if mode in ["spray", "lob", "rocket", "arc"] else int(p("pierce", 0)) + int(fx.get("focus", {}).get("pierce", 0))
## Zombeans near the one that was hit that get hit too.
func bounces() -> int: return int(p("chain", 0)) + int(fx.get("ricochet", {}).get("n", 0))
## Both in words, one zombean when a shot stops at the first zombean.
func hits() -> String:
	var out := PackedStringArray(); var deep := pierces()
	if mode == "rail": out.append("Pierces all")
	elif deep > 0: out.append("Pierces %d" % deep)
	if bounces() > 0: out.append("%s to %d" % ["bounces" if out.size() > 0 else "Bounces", bounces()])
	return ", ".join(out) if out.size() > 0 else "1 zombean"

static func roman(level: int) -> String: return ["I", "II", "III", "IV", "V"][clampi(level, 1, MAX_MK) - 1] + ("+%d" % (level - MAX_MK) if level > MAX_MK else "")
static func mark(level: int) -> String: return "Mk " + roman(level)
