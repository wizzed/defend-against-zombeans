class_name BuildPlan extends Node
## Orders bigger than one building: laying a run, moving a wall line, rebuilding what was lost, upgrading a group,
## and taking the last order back. Every plan is a pure function of the world, so the player's preview and the
## host's decision use the same code: a client sends what it wants, the host plans it again and pays for that.
enum { OK, BLOCKED, UNPAID }
const RUN_MAX := 26
const GROUP_MAX := 120
const UNDO_TIME := 6.0
const LOST_TIME := 300.0
const LOST_MAX := 400
## "Fix" reaches the whole village, but only in peace, see trouble().
const HERE := 1000.0
## A building chewed on this recently cannot be patched up from afar: that still takes the wrench.
const HOT := 4.0
## Steps of a run in eighths of a turn, counterclockwise from east. A wall's rot is the same number modulo 4.
const DIRS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(1, 0, -1), Vector3(0, 0, -1), Vector3(-1, 0, -1), Vector3(-1, 0, 0), Vector3(-1, 0, 1), Vector3(0, 0, 1), Vector3(1, 0, 1)]
const DUST := Color(0.95, 0.72, 0.45)

var sys: BuildSystem
## Destroyed buildings, newest last: {id, pos, rot, level, t}. Kept on every machine, for the preview.
var lost: Array[Dictionary] = []
## What this player can still take back: {n, cost, what, until} or empty.
var mine := {}
## Host: peer -> list of orders, newest last.
var _orders := {}
var _said := {}
var _front := INF

func _ready() -> void:
	sys.removed.connect(_on_removed)
	sys.border_changed.connect(_on_border)
	Net.peer_ready.connect(_on_peer_ready)

## The snapshot lists what stands. A late joiner also wants to see what is missing.
func _on_peer_ready(peer: int) -> void:
	if not Net.is_host() or peer == Net.my_id(): return
	Net.send_to(peer, &"build", &"ev_lost", [lost_rows()])
## The losses with their age, for late joiners and saves. on_lost() is the way back.
func lost_rows() -> Array: return lost.map(func(l: Dictionary) -> Array: return [l.id, l.pos, l.rot, l.level, sys.clock - l.t])

# ---------------------------------------------------------------- shared rules

## Runs are for things that make sense in a row.
static func can_run(d: BuildingData) -> bool: return d != null and (d.kind == "wall" or d.kind == "gate" or (d.kind == "hazard" and d.size.x <= 4.0))

## Where a straight wall stands on the canyon's front line: on the first line of the 2 m grid that is ours.
func line_z() -> float: return ceilf(sys.front() * 0.5 - 0.01) * 2.0

static func add(sum: Dictionary, cost: Dictionary, sgn := 1) -> void:
	for k in cost: sum[k] = int(sum.get(k, 0)) + int(cost[k]) * sgn
static func covers(purse: Dictionary, cost: Dictionary) -> bool:
	for k in cost: if int(purse.get(k, 0)) < int(cost[k]): return false
	return true

## The wall a new wall or gate would take the place of: a gate fits into any wall, a stronger wall replaces a weaker one.
func swap_for(d: BuildingData, at: Vector3, rot: int, reach := 1.2) -> Building:
	if not BuildSystem.is_wall(d) or d.raw.has("hush"): return null
	var best: Building = null; var bd := reach
	for b in sys.in_radius(at, reach):
		if b.data.kind != "wall" or b.data.raw.has("hush") or b.data.id == d.id: continue
		if d.kind == "wall" and ((b.rot - rot) % 4 != 0 or d.max_hp(1) <= b.max_hp()): continue
		var far := Vector2(b.position.x - at.x, b.position.z - at.z).length()
		if far < bd: bd = far; best = b
	return best

## Pulls a wall onto the front line and against its neighbours, from further away than the grid does.
## Every answer lies on the grid, so the host's own snap() leaves it alone.
func magnet(pos: Vector3, id: String, rot: int) -> Vector3:
	var d := DB.building(id); var at := sys.snap(pos, id, rot)
	if d == null or not BuildSystem.is_wall(d) or rot & 1 or BuildSystem._angled(at, d, rot): return at
	if swap_for(d, pos, rot, 1.6): return at
	var flat := Vector3(pos.x, 0, pos.z); var best := Vector3.INF; var bd := 2.1
	var on_line := Terrain.canyon() and rot % 4 == 0 and absf(pos.z - line_z()) < 2.8
	if on_line: at.z = line_z(); flat.z = at.z
	for b in sys.in_radius(pos, 7.0):
		if not BuildSystem.is_wall(b.data) or b.rot & 1 or BuildSystem._angled(b.position, b.data, b.rot): continue
		var o := Vector3(b.position.x, 0, b.position.z); var along := BuildSystem.wall_arm(b.rot) * 0.5; var side := Vector3(along.z, 0, along.x)
		var spots: Array[Vector3] = []
		if (b.rot - rot) % 4 == 0: spots = [o + along * 4.0, o - along * 4.0]
		else:
			for s: float in [-1.0, 1.0]:
				for t: float in [-1.0, 1.0]: spots.append(o + along * 2.0 * s + side * 2.0 * t)
			for t: float in [-1.0, 1.0]: spots.append(o + side * 2.0 * t)
		for c in spots:
			var far := c.distance_to(flat)
			if far < bd and (not on_line or absf(c.z - at.z) < 0.1) and sys._overlap(d, sys._ground(c), rot) == null: bd = far; best = c
	return sys._ground(best) if best != Vector3.INF else sys._ground(at)

# ---------------------------------------------------------------- a run of walls

## Turns a drag over the ground into an order: {id, from, rot, dir, n}.
func drag(id: String, a: Vector3, b: Vector3, rot: int) -> Dictionary:
	var d := DB.building(id); var v := Vector2(b.x - a.x, b.z - a.z); var one := {"id": id, "from": magnet(a, id, rot), "rot": rot, "dir": 0, "n": 1}
	if d.kind == "gate" or v.length() < 2.4: return one
	var turn := atan2(-v.y, v.x) / (PI * 0.25); var dir := roundi(turn)
	# Straight lines are what people mean, so a diagonal has to be drawn fairly exactly.
	if dir & 1 and (not BuildSystem.is_wall(d) or absf(turn - dir) > 0.3): dir = roundi(turn * 0.5) * 2
	dir = posmod(dir, 8)
	if BuildSystem.is_wall(d): rot = dir % 4 + (rot & 4)
	else: rot = rot & 6
	var step := _step(d, rot, dir)
	one.rot = rot; one.dir = dir; one.from = magnet(a, id, rot)
	one.n = clampi(floori(v.dot(Vector2(step.x, step.z)) / step.length_squared() + 0.6) + 1, 1, RUN_MAX)
	return one

static func _step(d: BuildingData, rot: int, dir: int) -> Vector3:
	if BuildSystem.is_wall(d): return DIRS[dir] * (3.0 if dir & 1 else 4.0)
	var w := ceilf(d.size.x * 0.5) * 2.0; var l := ceilf(d.size.y * 0.5) * 2.0
	if rot % 4 == 2: var t := w; w = l; l = t
	return DIRS[dir] * (w if dir % 4 == 0 else l)

## {rows: [{at, rot, state, cost, swap}], cost, count, blocked, unpaid, why}
func run(id: String, from: Vector3, rot: int, dir: int, n: int) -> Dictionary:
	var out := {"id": id, "rows": [], "cost": {}, "count": 0, "blocked": 0, "unpaid": 0, "why": ""}
	var d := DB.building(id)
	if not can_run(d): return out
	var base := sys.snap(from, id, rot); var step := _step(d, rot, dir); var purse := Economy.bank.duplicate(); var used := {}; var broke := false
	for i in n:
		var row := {"at": sys._ground(base + step * i), "rot": rot, "state": OK, "cost": {}, "swap": null}
		var old := swap_for(d, row.at, rot, 1.2 if n > 1 else 2.2)
		if old and used.has(old.uid): old = null
		var price := sys.price(id, out.count); var why := ""
		if old:
			used[old.uid] = true; row.swap = old; row.at = old.position; row.rot = old.rot; row.cost = price.duplicate()
			var back := sys.sell_value(old)
			for k in price: row.cost[k] = maxi(0, int(price[k]) - int(back.get(k, 0)))
			if d.kind == "wall" and sys._on_player(d, row.at, row.rot): why = "Someone is standing there"
		else:
			row.cost = price; why = sys.why_not(id, row.at, rot)
			# Money is counted along the run instead.
			if why != "" and why == BuildSystem.short_of(sys.price(id)): why = ""
		if why != "":
			row.state = BLOCKED; out.blocked += 1
			if out.why == "": out.why = why
		elif broke or not covers(purse, row.cost):
			if not broke and out.why == "": out.why = _missing(purse, row.cost)
			broke = true; row.state = UNPAID; out.unpaid += 1
		else: add(purse, row.cost, -1); add(out.cost, row.cost); out.count += 1
		out.rows.append(row)
	return out

static func _missing(purse: Dictionary, cost: Dictionary) -> String:
	for k in Economy.KEYS:
		var miss := int(cost.get(k, 0)) - int(purse.get(k, 0))
		if miss > 0: return "Need $%s more" % Economy.short(miss) if k == "usd" else "Need %d more %s" % [miss, Economy.SYMBOL[k]]
	return ""

func place_run(id: String, from: Vector3, rot: int, dir: int, n: int) -> void:
	if not Net.is_host() or not from.is_finite(): return
	var d := DB.building(id)
	if not can_run(d) or d.preplaced: return
	rot = posmod(rot, 8); dir = posmod(dir, 8); n = clampi(n, 1, RUN_MAX if d.kind != "gate" else 1)
	if n > 1:
		if BuildSystem.is_wall(d): rot = dir % 4 + (rot & 4)
		elif dir & 1: return
		else: rot = rot & 6
	var plan := run(id, from, rot, dir, n)
	if plan.count == 0: sys._deny(plan.why if plan.why != "" else "Nothing to build here"); return
	var rows := []; var gone := PackedInt32Array()
	for r: Dictionary in plan.rows:
		if r.state != OK: continue
		var usd := int(sys.price(id, rows.size()).get("usd", 0))
		rows.append([sys._next_uid + rows.size(), id, r.at, r.rot, 1, usd, -1.0])
		if r.swap: gone.append(r.swap.uid)
	_commit(rows, gone, plan.cost, "Built")

## Pays, remembers how to take it back, and tells everyone.
func _commit(rows: Array, gone: PackedInt32Array, cost: Dictionary, what: String) -> void:
	if not Economy.spend(cost): return
	var back := []
	for u in gone: back.append(_row_of(sys.buildings[u]))
	_remember(Net.cmd_sender, {"rows": rows.map(func(r: Array) -> Array: return [r[0], r[4]]), "back": back, "cost": cost, "what": what, "t": sys.clock})
	Net.broadcast(&"build", &"ev_batch", [Net.cmd_sender, rows, gone, true])

static func _row_of(b: Building) -> Array: return [b.uid, b.data.id, b.position, b.rot, b.level, b.paid_usd, b.hp, b.placed_at]

# ---------------------------------------------------------------- groups

## Every wall that belongs to the same line. In the canyon that is the whole row, holes included, and what is tied to
## it within a few meters; in the round village it is whatever hangs together.
func line(first: Building) -> Array[Building]:
	var out: Array[Building] = [first]; var seen := {first.uid: true}; var z := first.position.z; var row := Terrain.canyon()
	if row and first.rot % 4 == 0:
		for k: String in ["wall", "gate"]:
			for b in sys.of_kind(k):
				if not seen.has(b.uid) and b.rot % 4 == 0 and absf(b.position.z - z) < 1.1: seen[b.uid] = true; out.append(b)
	var i := 0
	while i < out.size() and out.size() < GROUP_MAX:
		var a := out[i]; i += 1
		for b in sys.in_radius(a.position, 8.6):
			if seen.has(b.uid) or not BuildSystem.is_wall(b.data) or (row and absf(b.position.z - z) > 8.0): continue
			var tied := BuildSystem.boxes_touch(a.position, a.data.size, a.yaw(), b.position, b.data.size, b.yaw(), -0.6)
			if not tied and not row and (a.rot - b.rot) % 4 == 0:
				# One missing piece does not split a line.
				var gap := b.position - a.position; var arm := BuildSystem.wall_arm(a.rot).normalized()
				tied = absf(gap.x * arm.z - gap.z * arm.x) < 1.1
			if tied: seen[b.uid] = true; out.append(b)
	if out.size() > GROUP_MAX: out.resize(GROUP_MAX)
	return out

## What an order is about: the aimed wall's line, all of the aimed kind in view, or everything in view.
func pick_group(aim: Building, near: Vector3, r: float, cam: Camera3D) -> Dictionary:
	if aim and BuildSystem.is_wall(aim.data): return {"list": line(aim), "name": "this line"}
	var out: Array[Building] = []; var one := aim.data.id if aim and not aim.data.preplaced else ""
	for b in sys.in_radius(near, r):
		if b.data.preplaced or (one != "" and b.data.id != one): continue
		if cam and not cam.is_position_in_frustum(b.center()): continue
		out.append(b)
	return {"list": out, "name": "every %s in view" % aim.data.name if one != "" else "everything in view"}

static func uids(list: Array[Building]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for b in list: out.append(b.uid)
	return out

func _alive(list: PackedInt32Array) -> Array[Building]:
	var out: Array[Building] = []; var seen := {}
	for u in list:
		var b: Building = sys.buildings.get(u)
		if b and not b.dead and not seen.has(u) and out.size() < GROUP_MAX: seen[u] = true; out.append(b)
	return out

# ---------------------------------------------------------------- upgrade a group

## One level each, the weakest first, until the money ends: {list, cost, count, total, full}
func plan_upgrade(list: Array[Building]) -> Dictionary:
	var todo: Array[Building] = []
	for b in list: if not b.data.preplaced and b.data.kind != "dawn" and b.level < b.data.max_level(): todo.append(b)
	var at := {}
	for i in todo.size(): at[todo[i].uid] = todo[i].level * 1000 + i
	todo.sort_custom(func(a: Building, b: Building) -> bool: return at[a.uid] < at[b.uid])
	var out := {"list": [] as Array[Building], "cost": {}, "count": 0, "total": todo.size(), "full": {}}
	var purse := Economy.bank.duplicate()
	for b in todo:
		var c := b.data.upgrade_cost(b.level); add(out.full, c)
		if not covers(purse, c): continue
		add(purse, c, -1); add(out.cost, c); out.list.append(b); out.count += 1
	return out

func upgrade_many(list: PackedInt32Array) -> void:
	if not Net.is_host(): return
	var plan := plan_upgrade(_alive(list))
	if plan.count == 0: sys._deny("Already at the top level" if plan.total == 0 else BuildSystem.short_of(plan.full)); return
	if not Economy.spend(plan.cost): return
	var levels := PackedInt32Array()
	for b: Building in plan.list: levels.append(b.level + 1)
	Net.broadcast(&"build", &"ev_upgraded_many", [uids(plan.list), levels, Net.cmd_sender])

# ---------------------------------------------------------------- fix: rebuild and repair

## Same rate as the wrench: 10% of what it cost for a full bar.
static func repair_cost(b: Building) -> int: return ceili(float(b.invested().get("usd", 0)) * 0.1 * (1.0 - b.ratio()))

## Why nothing can be rebuilt right now, "" in peace: no boss, nobody chewing on anything, no crowd in the village.
func trouble() -> String:
	if Game.bosses and (Game.bosses.fighting() or GameState.phase == GameState.Phase.BOSS): return "Not while a boss is here"
	var h := Game.horde; var hall := sys.town_hall
	if h and hall and not h.relaxed and h.in_radius(hall.position, 26.0, OVERRUN).size() >= OVERRUN: return "The village is overrun"
	for b: Building in sys.buildings.values(): if sys.clock - b.last_hurt < HOT: return "Not while they are attacking"
	return ""
const OVERRUN := 10
## Seconds until the first lost building can no longer be brought back, 0 when nothing waits.
func lost_left() -> float:
	var t := INF
	for l in lost: if sys.clock - l.t <= LOST_TIME: t = minf(t, LOST_TIME - (sys.clock - l.t))
	return 0.0 if t == INF else t
func lost_count() -> int: return lost.filter(func(l: Dictionary) -> bool: return sys.clock - l.t <= LOST_TIME).size()
## The five minutes stand still while a boss is here.
func _physics_process(dt: float) -> void:
	if not lost.is_empty() and Game.bosses and Game.bosses.fighting(): for l in lost: l.t += dt

## {rows, fixes, cost, count, lost, hurt, hot, wait}. First relays, then every hole is closed, then lost levels come back, then
## repairs. wait: why the order would be refused now.
func plan_fix(near: Vector3, r: float) -> Dictionary:
	var out := {"rows": [], "fixes": [] as Array[Building], "cost": {}, "count": 0, "lost": 0, "hurt": 0, "hot": 0, "why": "", "wait": trouble()}
	var purse := Economy.bank.duplicate(); var todo: Array[Dictionary] = []; var more := {}
	for i in range(lost.size() - 1, -1, -1):
		var l := lost[i]
		if sys.clock - l.t > LOST_TIME or Vector2(l.pos.x - near.x, l.pos.z - near.z).length() > r: continue
		var d := DB.building(l.id)
		if d.preplaced and todo.any(func(o: Dictionary) -> bool: return o.id == l.id): continue
		if todo.any(func(o: Dictionary) -> bool: return BuildSystem.boxes_touch(l.pos, d.size, l.rot * PI * 0.25, o.pos, DB.building(o.id).size, o.rot * PI * 0.25, 0.3 if (l.rot - o.rot) % 4 == 0 else 1.2)): continue
		sys._dry = true; var why := sys.why_not(l.id, l.pos, l.rot); sys._dry = false
		if why != "" and why != BuildSystem.short_of(sys.price(l.id)): continue
		todo.append(l)
	out.lost = todo.size()
	todo.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var wa := _urgent(a.id); var wb := _urgent(b.id)
		return wa < wb if wa != wb else a.pos.x < b.pos.x)
	var lit: Array[Dictionary] = []
	for l in todo:
		var d := DB.building(l.id)
		# Its relay comes back first, or it would stand in the dark.
		if BuildSystem.thirsty(d) and not sys.powered_at(l.pos) and not lit.any(func(o: Dictionary) -> bool: return BuildPassives._flat(o.pos, l.pos) <= BuildSystem.power_radius(DB.building(o.id))):
			if out.why == "": out.why = "Build a relay first"
			continue
		var c := sys.price(l.id, more.get(l.id, 0))
		if not covers(purse, c):
			if out.why == "": out.why = _missing(purse, c)
			continue
		add(purse, c, -1); add(out.cost, c); more[l.id] = int(more.get(l.id, 0)) + 1; out.count += 1
		if d.kind == "relay": lit.append(l)
		out.rows.append([0, l.id, l.pos, l.rot, 1, int(c.get("usd", 0)), -1.0, l.level])
	for r2: Array in out.rows:
		while r2[4] < r2[7]:
			var c := DB.building(r2[1]).upgrade_cost(r2[4])
			if not covers(purse, c): break
			add(purse, c, -1); add(out.cost, c); r2[4] += 1
	for b in sys.in_radius(near, r):
		# The Town Hall is mended with the wrench only: it is free, and it is the run.
		if b.data.preplaced or b.dead or b.ratio() > 0.995: continue
		if sys.clock - b.last_hurt < HOT: out.hot += 1; continue
		out.hurt += 1
		var c := {"usd": repair_cost(b)}
		if not covers(purse, c):
			if out.why == "": out.why = _missing(purse, c)
			continue
		add(purse, c, -1); add(out.cost, c); out.fixes.append(b); out.count += 1
	return out

static func _urgent(id: String) -> int: var d := DB.building(id); return 0 if d.kind == "relay" else 1 if BuildSystem.is_wall(d) else 2

func fix(near: Vector3, r: float) -> void:
	if not Net.is_host() or not near.is_finite(): return
	if trouble() != "": sys._deny(trouble()); return
	var plan := plan_fix(near, clampf(r, 0.0, HERE))
	if plan.count == 0:
		sys._deny(plan.why if plan.why != "" else ("Still under attack" if plan.hot > 0 else "Nothing is broken here")); return
	if not Economy.can_afford(plan.cost): return
	var rows := []; var paid: Dictionary = plan.cost.duplicate(); var mend := 0
	for b: Building in plan.fixes: mend += repair_cost(b)
	if mend > 0: Economy.spend({"usd": mend}); paid.usd = int(paid.get("usd", 0)) - mend
	for r2: Array in plan.rows: r2[0] = sys._next_uid + rows.size(); rows.append(r2.slice(0, 7))
	if not rows.is_empty(): _commit(rows, PackedInt32Array(), paid, "Rebuilt")
	if not plan.fixes.is_empty(): Net.broadcast(&"build", &"ev_fixed", [uids(plan.fixes)])

# ---------------------------------------------------------------- move a wall line to the front (canyon only)

## What goes with the walls, standing up to this far behind them (traps: also this far in front). One order moves a defense.
const CARRY: Array[String] = ["turret", "barracks", "ammo", "hazard", "overclock", "magnet"]
const CARRY_BACK := 14.0
const CARRY_AHEAD := 8.0
const CARRY_MAX := 160

## {list, dz, cost, why, walls, what}. Costs what selling here and building there would, and keeps levels and damage.
## The walls go all together or not at all; of the rest, those nearest to them first, as far as room and money go.
func plan_move(aim: Building) -> Dictionary:
	var out := {"list": [] as Array[Building], "dz": 0.0, "cost": {}, "why": "No walls to move", "stay": 0, "walls": 0, "what": ""}
	if not Terrain.canyon(): out.why = "There is no front line here"; return out
	var first: Building = aim if aim and BuildSystem.is_wall(aim.data) else null
	if first == null:
		for k: String in ["wall", "gate"]:
			for b in sys.of_kind(k):
				if b.rot % 4 == 0 and (first == null or b.position.z < first.position.z): first = b
	if first == null: return out
	var list := line(first); var top := INF
	for b in list: if b.rot % 4 == 0: top = minf(top, b.position.z)
	if top == INF: top = first.position.z
	out.dz = roundf((line_z() - top) * 0.5) * 2.0
	if absf(out.dz) < 1.9: out.why = "This line is on the front already"; return out
	var going := {}
	for b in list: going[b.uid] = b
	for b in list:
		if sys._on_zombie(b.data, sys._ground(b.position + Vector3(0, 0, out.dz)), b.rot): out.why = "Zombeans are standing on the new line"; return out
	var crew := _crew(top)
	for b in crew: going[b.uid] = b
	# Whatever cannot land stays, and may be in the way of the next one: repeat until nothing changes.
	var again := true
	while again:
		again = false
		for u: int in going.keys():
			if not _can_land(going[u], out.dz, going): going.erase(u); again = true
	out.stay = list.size() + crew.size() - going.size()
	for b in list:
		if not going.has(b.uid): continue
		if BuildSystem._solid(b.data) and b.data.kind != "gate" and sys._on_player(b.data, sys._ground(b.position + Vector3(0, 0, out.dz)), b.rot): out.why = "Step off the new line first"; return out
		out.list.append(b)
		var fee := b.invested()
		add(fee, sys.sell_value(b, false), -1); add(out.cost, fee)
	if out.list.is_empty(): out.why = "The new line is blocked"; return out
	out.walls = out.list.size(); out.why = BuildSystem.short_of(out.cost)
	if out.why == "":
		var purse := Economy.bank.duplicate(); add(purse, out.cost, -1)
		for b in crew:
			if not going.has(b.uid): continue
			var fee := b.invested(); add(fee, sys.sell_value(b, false), -1)
			if not covers(purse, fee): out.stay += 1; going.erase(b.uid); continue
			add(purse, fee, -1); add(out.cost, fee); out.list.append(b)
		# Somebody who has to stay for lack of money may be in the way of one who goes.
		var k: int = out.list.size() - 1 if going.size() < list.size() + crew.size() else -1
		while k >= 0:
			var b: Building = out.list[k]; k -= 1
			if sys._overlap(b.data, b.position + Vector3(0, 0, out.dz), b.rot, going) == null: continue
			if k + 1 < out.walls: out.why = "Not enough coins to move what is in the way"; return out
			var fee := b.invested(); add(fee, sys.sell_value(b, false), -1); add(out.cost, fee, -1); going.erase(b.uid); out.list.erase(b); out.stay += 1
			k = out.list.size() - 1
	var more: int = out.list.size() - out.walls
	out.what = "%d walls" % out.walls + (" and %d more" % more if more > 0 else "")
	out.list.sort_custom(func(a: Building, b: Building) -> bool: return a.position.x < b.position.x)
	return out

## Guns, squads, crates and traps that belong to a line standing at z, nearest first.
func _crew(z: float) -> Array[Building]:
	var out: Array[Building] = []
	for k in CARRY:
		for b in sys.of_kind(k):
			var back := b.position.z - z
			if back <= CARRY_BACK and back >= (-CARRY_AHEAD if k == "hazard" else 0.0): out.append(b)
	out.sort_custom(func(a: Building, b: Building) -> bool: return a.position.z < b.position.z)
	if out.size() > CARRY_MAX: out.resize(CARRY_MAX)
	return out

func _can_land(b: Building, dz: float, going: Dictionary) -> bool:
	var at := sys._ground(b.position + Vector3(0, 0, dz))
	if not Terrain.inside(at.x, at.z, 1.5) or sys.border_distance(at) > (float(b.data.p("outside", 0.0)) if b.data.kind == "hazard" else 0.0) + 0.01: return false
	if not BuildSystem.is_wall(b.data) and (sys._on_zombie(b.data, at, b.rot) or (BuildSystem._solid(b.data) and sys._on_player(b.data, at, b.rot))): return false
	return sys._overlap(b.data, at, b.rot, going) == null

func move_line(aim_uid: int) -> void:
	if not Net.is_host(): return
	var plan := plan_move(sys.buildings.get(aim_uid))
	if plan.why != "": sys._deny(plan.why); return
	if not Economy.spend(plan.cost): return
	_remember(Net.cmd_sender, {"moved": uids(plan.list), "dz": plan.dz, "cost": plan.cost, "what": "Moved", "t": sys.clock})
	Net.broadcast(&"build", &"ev_moved", [uids(plan.list), plan.dz])

# ---------------------------------------------------------------- take it back (host)

func _remember(peer: int, order: Dictionary) -> void:
	var list: Array = _orders.get_or_add(peer, [])
	list.append(order)
	if list.size() > 12: list.pop_front()
	_tell(peer)

func _tell(peer: int) -> void:
	var list: Array = _orders.get(peer, [])
	while not list.is_empty() and sys.clock - list[-1].t > UNDO_TIME: list.pop_back()
	if list.is_empty(): Net.send_to(peer, &"build", &"ev_undo", [0, {}, "", 0.0]); return
	var o: Dictionary = list[-1]
	Net.send_to(peer, &"build", &"ev_undo", [o.moved.size() if o.has("moved") else o.rows.size(), o.cost, o.what, UNDO_TIME - (sys.clock - o.t)])

## Called for a single placement, which has its own command.
func remember_one(uid: int, cost: Dictionary) -> void: _remember(Net.cmd_sender, {"rows": [[uid, 1]], "back": [], "cost": cost, "what": "Built", "t": sys.clock})

## Everything paid comes back, but only for an order nobody has touched since: no refunds for bitten walls.
func undo() -> void:
	if not Net.is_host(): return
	var peer := Net.cmd_sender; var list: Array = _orders.get(peer, [])
	if list.is_empty() or sys.clock - list[-1].t > UNDO_TIME + 0.5: list.clear(); _tell(peer); sys._deny("Nothing to take back"); return
	var o: Dictionary = list.pop_back()
	if o.has("moved"):
		var going := {}
		for u: int in o.moved: if sys.buildings.has(u): going[u] = sys.buildings[u]
		var fine: bool = going.size() == o.moved.size()
		for u: int in going: fine = fine and Terrain.inside(going[u].position.x, going[u].position.z - o.dz, 1.0) and sys._overlap(going[u].data, sys._ground(going[u].position - Vector3(0, 0, o.dz)), going[u].rot, going) == null
		if not fine: sys._deny("Too late to move it back"); _tell(peer); return
		Economy.earn_all(o.cost)
		Net.broadcast(&"build", &"ev_moved", [o.moved, -float(o.dz)])
	else:
		var gone := PackedInt32Array()
		for r: Array in o.rows:
			var b: Building = sys.buildings.get(r[0])
			if b == null or b.level != r[1] or b.hp < b.max_hp() - 0.5: sys._deny("Too late to take that back"); _tell(peer); return
			gone.append(r[0])
		var back := []
		for r: Array in o.back: var q := r.duplicate(); q[0] = sys._next_uid + back.size(); back.append(q)
		Economy.earn_all(o.cost)
		Net.broadcast(&"build", &"ev_batch", [peer, back, gone, false])
	_tell(peer)

# ---------------------------------------------------------------- events (every machine)

func on_batch(peer: int, rows: Array, gone: PackedInt32Array, fresh: bool) -> void:
	var was := sys._quiet; sys._quiet = true
	for u in gone:
		var b: Building = sys.buildings.get(u)
		if b == null: continue
		sys._forget(b); sys.removed.emit(b, false)
		# Taking a rebuilt one back leaves the hole it had filled.
		if not fresh and b.has_meta(&"fell"): lost.append(b.get_meta(&"fell"))
		# A swap happens under the new wall's dust; taking something back folds it up as a sale does.
		if fresh: b.queue_free()
		else: sys.visuals.farewell(b, false)
	var made: Array[Building] = []
	for r: Array in rows:
		var b := sys._create(r[0], r[1], r[2], r[3], peer)
		if b == null: continue
		b.paid_usd = r[5]
		if r[4] > 1: sys._set_level(b, r[4])
		if r[6] >= 0.0: b.hp = minf(r[6], b.max_hp())
		# An old wall that comes back is still old: only new ones sell for the full price.
		if r.size() > 7: b.placed_at = r[7]
		if fresh: GameState.buildings_built += 1; GameState.stat(peer, "built")
		if r[6] < 0.0: sys.soften(b)
		made.append(b); _forgive(b)
	sys._quiet = was
	sys._after_change()
	for i in made.size():
		sys.built.emit(made[i])
		if not was: sys.visuals.arrive(made[i], minf(i * 0.035, 0.7), false, i)

func on_upgraded(list: PackedInt32Array, levels: PackedInt32Array) -> void:
	var was := sys._quiet; sys._quiet = true; var up: Array[Building] = []
	for i in mini(list.size(), levels.size()):
		var b: Building = sys.buildings.get(list[i])
		if b: sys._set_level(b, levels[i]); up.append(b)
	sys._quiet = was
	sys._after_change()
	if was: return
	for i in up.size(): sys.visuals.arrive(up[i], minf(i * 0.03, 0.8), true, i)

func on_fixed(list: PackedInt32Array) -> void:
	for i in list.size():
		var b: Building = sys.buildings.get(list[i])
		if b == null: continue
		b.hp = b.max_hp(); sys._dirty[b.uid] = true
		sys.visuals.mended(b, minf(i * 0.03, 0.8))

func on_moved(list: PackedInt32Array, dz: float) -> void:
	var was := sys._quiet; sys._quiet = true; var here: Array[Building] = []; var lo := INF; var hi := -INF
	for u in list:
		var b: Building = sys.buildings.get(u)
		if b == null: continue
		here.append(b)
		if BuildSystem.is_wall(b.data): lo = minf(lo, b.position.z); hi = maxf(hi, b.position.z)
		if Game.fx: Game.fx.puff(b.position + Vector3.UP * 0.5, Vector3(0, 1.2, signf(dz) * 2.0), 1.4, Color(0.62, 0.5, 0.38), 0.7)
		sys._lift(b)
	for b in here: sys._land(b, sys._ground(b.position + Vector3(0, 0, dz)))
	# Holes in the line travel with it, so "fix" closes them at the new place.
	for l in lost: if (BuildSystem.is_wall(DB.building(l.id)) and l.pos.z > lo - 0.5 and l.pos.z < hi + 0.5) or (DB.building(l.id).kind in CARRY and l.pos.z > lo - CARRY_AHEAD and l.pos.z < lo + CARRY_BACK): l.pos = sys._ground(l.pos + Vector3(0, 0, dz))
	sys._quiet = was
	sys._after_change()
	if was: return
	for i in here.size(): sys.visuals.arrive(here[i], minf(i * 0.03, 0.8), false, i)

func on_undo(n: int, cost: Dictionary, what: String, left: float) -> void: mine = {} if n <= 0 else {"n": n, "cost": cost, "what": what, "until": sys.clock + left}
func on_lost(list: Array) -> void:
	lost.clear()
	for l: Array in list: lost.append({"id": l[0], "pos": l[1], "rot": l[2], "level": l[3], "t": sys.clock - float(l[4])})

func undo_left() -> float: return maxf(0.0, mine.until - sys.clock) if not mine.is_empty() else 0.0

# ---------------------------------------------------------------- losses and hints

func _on_removed(b: Building, destroyed: bool) -> void:
	if not destroyed or b.data.kind in ["core", "siren"]: return
	lost.append({"id": b.data.id, "pos": b.position, "rot": b.rot, "level": b.level, "t": sys.clock})
	if lost.size() > LOST_MAX: lost.pop_front()
	if b.data.preplaced and not sys._quiet: _hint("starter", 5.0, "%s destroyed. %s[build_fix] nearby rebuilds it" % [b.data.name.get_slice(" /", 0), "" if Game.player and Game.player.get(&"build_mode") else "[build_mode] then "], Color("#e8423a"))
	if sys._quiet or not BuildSystem.is_wall(b.data): return
	# A hole in the wall should be felt, not read.
	if Game.fx: Game.fx.shockwave(b.position, 7.0, DUST, 0.55); Game.fx.shake(0.22, b.position)
	if Game.player and Game.player.global_position.distance_to(b.position) < 45.0:
		_hint("wall", 40.0, "%s down. %s[build_fix] rebuilds it" % [b.data.name, "" if Game.player.get(&"build_mode") else "[build_mode] then "], Color("#e8423a"))

## Something new stands on the spot, so the loss there is made good.
func _forgive(b: Building) -> void:
	for i in range(lost.size() - 1, -1, -1):
		if absf(lost[i].pos.x - b.position.x) + absf(lost[i].pos.z - b.position.z) < 1.0: b.set_meta(&"fell", lost[i]); lost.remove_at(i)

func _on_border() -> void:
	if not Terrain.canyon(): return
	var now := sys.front(); var was := _front; _front = now
	if was == INF or absf(now - was) < 3.0 or sys.clock < 3.0 or sys._quiet: return
	_hint_move.call_deferred()

func _hint_move() -> void:
	var plan := plan_move(null)
	if plan.list.size() < 3 or Game.player == null: return
	_hint("move", 8.0, "The front %s. %s[build_move] moves %s to it" % ["moved up" if plan.dz < 0.0 else "fell back", ("" if Game.player.get(&"build_mode") else "[build_mode] then ") + ("hold " if Pad.active else ""), plan.what if plan.what != "" else "%d walls" % plan.list.size()], Color("#9be86a"))

func _hint(key: String, gap: float, words: String, col: Color) -> void:
	if Game.hud == null or sys.clock - float(_said.get(key, -999.0)) < gap: return
	_said[key] = sys.clock; Game.hud.toast(words, col)
