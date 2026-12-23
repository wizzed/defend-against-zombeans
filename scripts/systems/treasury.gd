class_name Treasury extends RefCounted
## What the machines may do with the shared bank: what they leave in it, who may spend, what is upgraded first, and what
## all of it cost lately. Everybody's settings, the host's rules. Lives in Game.auto; the card is TreasuryScreen.
##
## Out of the box nobody has to open it: while a Dawn Engine is going up, upgrades leave its next stage in the bank, in
## every resource. Walls, repairs and the basic stock of the smelters go on meanwhile, or there would be no village to light.
const WHO: Array[StringName] = [&"upgrade", &"rebuild", &"repair", &"smelt"]
const NAMES := {&"upgrade": "Upgrades", &"rebuild": "Rebuilding", &"repair": "Repairs", &"smelt": "Smelting"}
const KEEP: Array[int] = [0, 10_000, 100_000, 1_000_000]
const KEEP_NAMES: Array[String] = ["Nothing", "$10K", "$100K", "$1M", "Next Dawn stage"]
## keep at this value: save for the Dawn Engine.
const SAVING := 4
const ORDERS: Array[String] = ["Guns first", "Front first", "Cheapest first"]
## A level of the burning engine is bought when the bank holds its price this many times, and not faster than this.
const FEED := 3
const FEED_GAP := 20.0
## Seconds per step of the ledger; twelve of them are the last minute.
const STEP := 5.0

var keep := SAVING
## Bit per spender, in the order of WHO.
var on := 15
var order := 0
## Standing order: upgraders go on raising the Dawn Engine once it is lit. Only a player turns it on.
var feed := false
## How much the Siren Keeper dares, see SirenKeeper.STANCES.
var stance := 1
## Coins per spender since the run began, and in the running steps of the last minute.
var total: Array[int] = [0, 0, 0, 0]
var _steps: Array = [[0, 0, 0, 0]]
var _t := 0.0
var _fed := -99.0

static func of() -> Treasury: return Game.auto.treasury if Game.auto else null
static func may(who: StringName) -> bool: return of() == null or of().allows(who)
func allows(who: StringName) -> bool: return (on >> WHO.find(who)) & 1 == 1
## Coins this spender has to leave in the bank. base: the few it always leaves.
static func least(who: StringName, base := 0) -> int: return maxi(base, int(of().leave(who).get("usd", 0))) if of() else base

## What this spender has to leave, in every resource.
func leave(who: StringName) -> Dictionary:
	if keep < SAVING: return {"usd": KEEP[keep]}
	return stage() if who == &"upgrade" else {}
## Price of the next stage of an engine that stands and does not burn yet.
static func stage() -> Dictionary:
	var d := Game.dawn
	return d.b.data.upgrade_cost(d.b.level) if d and is_instance_valid(d.b) and not d.lit and d.b.level < DawnEngine.LIT else {}

## Pays and writes it down. False when the bank is short.
static func pay(who: StringName, cost: Dictionary) -> bool:
	if not Economy.spend(cost): return false
	note(who, int(cost.get("usd", 0)))
	return true
static func note(who: StringName, usd: int) -> void:
	var t := of()
	if t and usd > 0: var i := WHO.find(who); t.total[i] += usd; t._steps[-1][i] += usd
func last_minute() -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0]
	for s: Array in _steps: for i in 4: out[i] += int(s[i])
	return out
func tick(dt: float) -> void:
	_t += dt
	if _t < STEP: return
	_t -= STEP; _steps.append([0, 0, 0, 0])
	if _steps.size() > 12: _steps.remove_at(0)

## Lower is sooner.
func rank(b: Building, usd: float) -> float:
	var s := b.level * 1e7 + usd
	match order:
		0: return s + (0.0 if b.data.kind in ["turret", "core"] else 1e9)
		1: return s + 1e9 * roundi(maxf(0.0, -Game.build.border_distance(b.position)) / 12.0)
	return s

## Time to give the burning engine another level? Its price, or {}.
func feeding(owed: Dictionary) -> Dictionary:
	var d := Game.dawn
	if not feed or d == null or not d.running() or not is_instance_valid(d.b) or d.b.level >= d.b.data.top_level() or GameState.run_time - _fed < FEED_GAP: return {}
	var c := d.b.data.upgrade_cost(d.b.level)
	return c if BuildPassives._can_spare(c, owed, FEED) else {}
func fed() -> void: _fed = GameState.run_time

## One wish of a player. False when it makes no sense.
func change(key: String, v: int) -> bool:
	match key:
		"keep": keep = clampi(v, 0, SAVING)
		"order": order = clampi(v, 0, ORDERS.size() - 1)
		"feed": feed = v != 0
		"stance": stance = clampi(v, 0, SirenKeeper.STANCES.size() - 1)
		"on": on = v & 15
		_: return false
	return true
func state() -> Dictionary: return {"keep": keep, "on": on, "order": order, "feed": feed, "stance": stance}
func set_state(s: Dictionary) -> void: keep = s.get("keep", SAVING); on = s.get("on", 15); order = s.get("order", 0); feed = s.get("feed", false); stance = s.get("stance", 1)
const SAVED: Array[String] = ["keep", "on", "order", "feed", "stance", "total", "_steps", "_t", "_fed"]
