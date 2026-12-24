class_name RebuildCrew extends RefCounted
## Puts back what the horde tore down, from BuildPlan's list of losses. Host only, ticked by Automation.
## Needs a Repair Bay at level 2 or more. A village that had one keeps a skeleton crew at the hall, which puts back relays
## and the machines that do the jobs, so losing the last bay is a setback and not the end of it.
const EVERY := 2.0
## Coins it never touches.
const RESERVE := 1000
## Meters to the nearest zombie.
const CLEAR := 10.0
## In the last fight there is never that much room. A village that can pay a piece this many times over builds under fire:
## this near to a zombie, this near to a giant, with this many more hands, and without a bay as well.
const RICH := 15
const TIGHT := 3.5
const TIGHT_BIG := 5.0
const MORE_HANDS := 3
## Losses from longer before the crew started are history.
const OLD := 300.0
const KEY: Array[String] = ["repair", "keeper", "upgrader", "scavenger", "magnet"]
## Auto-Upgraders wait this long at most for the crew. After that they only leave it its money.
const PATIENCE := 30.0

var auto: Automation
## BuildSystem.clock when the first good bay stood, -1 before.
var since := -1.0
## What the next few pieces on the list cost together. Auto-Upgraders leave that much alone.
var owed := {}
## Buildings on the list that could go up, and what all of them cost in coins.
var waiting := 0
var bill := 0
var _busy := 0.0
var _t := 0.0
## Spots within reach of the Evil Towers -> how often something fell there.
var _falls := {}

## True while Auto-Upgraders should stand back.
func first() -> bool: return _busy > 0.0 and _busy < PATIENCE

func fell(b: Building) -> void:
	if Terrain.canyon() and b.position.z < Terrain.FRONT_MAX - 3.0: _falls[_spot(b.position)] = int(_falls.get(_spot(b.position), 0)) + 1
static func _spot(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x), roundi(p.z))

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = EVERY; owed = {}; waiting = 0; bill = 0
	var sys := Game.build; var bays: Array[Building] = []; var hands := 0
	for b in sys.working("repair"):
		if b.level >= 2 and not b.dead: bays.append(b); hands += b.level - 1
	if since < 0.0:
		if bays.is_empty(): return
		since = sys.clock
	var left := clampi(hands, 1, 4) + (MORE_HANDS if last_stand() else 0) if Treasury.may(&"rebuild") else 0; var saving := false
	for l in _list(bays):
		var id: String = l.id; var at: Vector3 = l.pos; var rot: int = l.rot
		var price := sys.price(id); var why := sys.why_not(id, at, rot)
		if why != "" and why != BuildSystem.short_of(price): continue
		waiting += 1; bill += int(price.get("usd", 0))
		if waiting <= 6 and Treasury.may(&"rebuild"): BuildPlan.add(owed, price)
		if left <= 0 or saving or not _quiet_at(at, last_stand() and _rich(price)): continue
		if not _can_pay(price):
			# The ground and the machines come first: save up for them instead of buying walls.
			saving = _rank(id) <= 1
			continue
		var level := 1; var cost := price.duplicate()
		while level < int(l.level):
			var more := cost.duplicate(); BuildPlan.add(more, DB.building(id).upgrade_cost(level))
			if not _can_pay(more): break
			cost = more; level += 1
		if not Treasury.pay(&"rebuild", cost): continue
		left -= 1; waiting -= 1; bill -= int(price.get("usd", 0)); auto.work.count("rebuilt")
		# Not fresh and from peer 0: nobody gets the credit, and nobody can take it back for a refund.
		Net.broadcast(&"build", &"ev_batch", [0, [[sys._next_uid, id, at, rot, level, int(price.get("usd", 0)), -1.0]], PackedInt32Array(), false])
		var from := sys.town_hall.top() if sys.town_hall else at + Vector3.UP * 8.0
		for b in bays:
			if b.top().distance_to(at) < from.distance_to(at): from = b.top()
		Net.broadcast(&"auto", &"ev_rebuilt", [from, at])
	_busy = _busy + EVERY if waiting > 0 and Treasury.may(&"rebuild") else 0.0

## The Colossus is here. Not a question of the six jobs: the first machine to fall would end them, and the building with them.
static func last_stand() -> bool: return GameState.phase == GameState.Phase.BOSS
static func _rich(cost: Dictionary) -> bool:
	for k: String in cost:
		if int(Economy.bank.get(k, 0)) < int(cost[k]) * RICH: return false
	return true

func _can_pay(cost: Dictionary) -> bool:
	return Economy.can_afford(cost) and int(Economy.bank.usd) - int(cost.get("usd", 0)) >= (Treasury.least(&"rebuild", RESERVE) if int(cost.get("usd", 0)) > 0 else 0)

## What it may put back, most urgent first. The village that runs itself is looked after everywhere, others within reach of a bay.
func _list(bays: Array[Building]) -> Array[Dictionary]:
	var sys := Game.build; var rows := []; var out: Array[Dictionary] = []; var all := auto.running()
	for l in sys.plan.lost:
		var id: String = l.id; var at: Vector3 = l.pos; var d := DB.building(id); var rank := _rank(id)
		if d == null or d.kind in ["dawn", "core", "siren"] or float(l.t) < since - OLD or int(_falls.get(_spot(at), 0)) >= 2: continue
		if rank > 1:
			if bays.is_empty() and not (last_stand() and _rich(sys.price(id))): continue
			if not all and not last_stand() and not bays.any(func(b: Building) -> bool: return BuildPassives._flat(b.position, at) <= float(b.data.p("radius", 42.0))): continue
			# A wall line the front has left behind is not missed.
			if Terrain.canyon() and BuildSystem.is_wall(d) and at.z > sys.front() + 26.0: continue
		rows.append([rank * 1000.0 + Vector2(at.x, at.z).length(), l])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in rows: out.append(r[1])
	return out

## Relays first and the ones nearest the hall before the others: the rest is only legal on ground they hold.
static func _rank(id: String) -> int:
	var k := DB.building(id).kind
	return 0 if k == "relay" else 1 if k in KEY else 2 if k in ["wall", "gate"] else 3 if k == "turret" else 4

func _quiet_at(at: Vector3, tight := false) -> bool:
	var h := Game.horde
	if h == null: return true
	if not h.in_radius(at, TIGHT if tight else CLEAR, 1).is_empty(): return false
	for g in h.bigs:
		if g and not g.dead and BuildPassives._flat(g.global_position, at) < g.radius + (TIGHT_BIG if tight else CLEAR + 8.0): return false
	return true

const SAVED: Array[String] = ["since", "owed", "_busy", "_t", "_falls"]
