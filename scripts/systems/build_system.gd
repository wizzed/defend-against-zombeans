class_name BuildSystem extends Node3D
## Owns every building, the Build Border and placement rules.
## The host decides (cmd_, damage, heal); everything visible happens in ev_ handlers.
signal built(b: Building)
signal removed(b: Building, destroyed: bool)
signal upgraded(b: Building)
signal border_changed
signal breached(b: Building)
## Somebody hits this one: a yellow "!" on screen. dying: it is nearly gone, the "!" turns red and the alarm sounds, once until it is mended.
signal struck(b: Building, dying: bool)
const DYING := 0.25
const MENDED := 0.5
var _struck_at := {}; var _dying := {}

static var BN: int:
	get: return HordeManager.HN
const BCELL := 8.0
## Largest half diagonal of any footprint. Bucket queries widen by this.
const REACH := 5.8
const REFUND := 0.8
const UNDO_TIME := 15.0
const SYNC := 0.2
const BREACH_GAP := 5.0
## However big the crowd at the Town Hall, it needs about this many seconds to bring a healthy one down.
## Long enough to see it happen, turn the dial and fight back. Bosses are not held to it.
const HALL_LASTS := 50.0
## Once the Dawn Engine is lit its light stands between the Town Hall and The Colossus: together with everything that
## follows it, it needs about this many seconds of hammering for a full hall. SUN_DEPTH seconds of that may come in one blow.
const SUN_LASTS := 360.0
const SUN_DEPTH := 8.0
## A wrench does this much of its work on a Town Hall that is being hit right now, and all wrenches and drones together
## no more than this share of what a crowd can do to it. Four friends with wrenches cannot outmend a lost defense.
const HALL_PATCH := 0.35
const HALL_MEND := 0.6
## So much of it can be saved up: two full blows of the first wrench, then only what comes in.
const HALL_BANK := 0.1
## A wall put up with zombies this close starts weak and hardens over a few seconds.
const RAW_NEAR := 12.0
const RAW_HP := 0.35
const RAW_TIME := 4.0
const LAYER_BUILDING := 2
const LAYER_GATE := 8

var buildings: Dictionary[int, Building] = {}
var town_hall: Building
var visuals: BuildVisuals
var border: BuildBorder
var ghost: BuildGhost
var passives: BuildPassives
## Runs, group orders, moving the line, rebuilding and undo.
var plan: BuildPlan
## Seconds this system has simulated.
var clock := 0.0

var _next_uid := 1
var _grid: Array = []
var _kinds := {}
var _counts := {}
## The yard: x, y are the west and north edges (world x, z).
## Round valley: {center: Vector2, radius: float, uid: int}. The union of these is the border. _yard is then their bounding box.
var _bubbles: Array[Dictionary] = []
var _yard := Rect2(-47.0, Terrain.FRONT, 94.0, Terrain.YARD_BACK - Terrain.FRONT)
var _bodies: Dictionary[String, BoxShape3D] = {}
## Nav bookkeeping. Neighbours may share a cell, so each cell remembers all its owners.
var _occ: Dictionary[int, PackedInt32Array] = {}
var _hush: Dictionary[int, float] = {}
var _put: Dictionary[int, float] = {}
var _dirty := {}
var _sync_t := 0.0
var _debt := 0.0
var _breach_at := {}
## Damage the crowd may still do to the Town Hall in this moment. One second deep.
var _hall_room := 1e9
## Healing it may still get while under attack. Two seconds deep.
var _mend_room := 0.0
## Host: walls that are still hardening, uid -> seconds left.
var _raw := {}
## Floor traps by nav cell, for wear.
var _traps: Dictionary[int, int] = {}
## The same for the last fight in the light of the engine.
var _sun_room := 1e9
var _quiet := false

func _enter_tree() -> void:
	Game.build = self
	if _grid.is_empty(): _grid.resize(BN * BN)

func _ready() -> void:
	passives = BuildPassives.new(); passives.name = "Passives"; passives.sys = self; add_child(passives)
	visuals = BuildVisuals.new(); visuals.name = "Visuals"; visuals.sys = self; add_child(visuals)
	border = BuildBorder.new(); border.name = "Border"; border.sys = self; add_child(border)
	plan = BuildPlan.new(); plan.name = "Plan"; plan.sys = self; add_child(plan)
	ghost = BuildGhost.new(); ghost.name = "Ghost"; ghost.sys = self; add_child(ghost)

func _exit_tree() -> void:
	if Game.build == self: Game.build = null

## The crate every village starts with: up front, where the shooting is.
const CRATE := Vector3(7, 0, -20)
## The watchtower of the Head Start talent.
const FRIEND := Vector3(-6, 0, -20)
## The Gatling of Welcome Party.
const PARTY := Vector3(0, 0, -23)

## The villagers' houses, in the order of the story their pictures tell: at the sides and behind the hall, out of everybody's way.
## They do nothing. Zombeans tear them down like anything else, and a rebuild puts them back for free. [canyon, turn, round map, turn]
const HOMES := {
	"home_a": [Vector3(-20, 0, 8), 6, Vector3(-17, 0, 10), 6], "home_b": [Vector3(-10, 0, 20), 7, Vector3(-9, 0, 17), 7], "home_c": [Vector3(0, 0, 25), 0, Vector3(-14, 0, -16), 5],
	"home_d": [Vector3(10, 0, 20), 1, Vector3(9, 0, 17), 1], "home_e": [Vector3(20, 0, 8), 2, Vector3(17, 0, 10), 2]}
static func home_at(id: String) -> Vector3: return HOMES[id][0 if Terrain.canyon() else 2]
## Test benches want the ground empty.
static var homes := true

## Every machine runs this, so the starters always hold uids 1 to 4.
func setup() -> void:
	_quiet = true
	for s: Array in [["town_hall", Vector3.ZERO], ["siren", Vector3(11, 0, -8)], ["armory", Vector3(-11, 0, -6)], ["ammo_crate", CRATE]]:
		var b := _create(_next_uid, s[0], _ground(s[1]), 4 if s[0] == "ammo_crate" else 0, 1)  # The crate opens toward the hall.
		if s[0] == "ammo_crate": b.paid_usd = 0  # A gift: worth nothing when sold.
	# Every machine sets this up by itself, from the session's talents.
	if Talents.has("head_start"):
		var b := _create(_next_uid, "watchtower", snap(_ground(FRIEND), "watchtower", 0), 0, 1); b.paid_usd = 0
		if Talents.has("old_friend"): _set_level(b, 3)
	if Talents.has("welcome_party"): _create(_next_uid, "gatling", snap(_ground(PARTY), "gatling", 0), 0, 1).paid_usd = 0
	if homes:
		for id: String in HOMES: var r: int = HOMES[id][1 if Terrain.canyon() else 3]; _create(_next_uid, id, snap(_ground(home_at(id)), id, r), r, 1).paid_usd = 0
	_quiet = false
	_after_change()
	if Game.siren:
		Game.siren.level_changed.connect(func(l: int) -> void:
			for b in of_kind("siren"): _set_level(b, l))

# ---------------------------------------------------------------- queries

## Live list, do not modify it.
func of_kind(kind: String) -> Array[Building]:
	if not _kinds.has(kind): _kinds[kind] = [] as Array[Building]
	return _kinds[kind]
## The ones of a kind that do their work: everything that is not dark, see powered_at(). Do not modify it.
func working(kind: String) -> Array[Building]:
	if not _awake.has(kind):
		var l: Array[Building] = []
		for b in of_kind(kind): if b.powered: l.append(b)
		_awake[kind] = l
	return _awake[kind]
var _awake := {}
func count(id: String) -> int: return _counts.get(id, 0)

## Closest building by center. filter(b: Building) -> bool.
func nearest(pos: Vector3, max_r: float, filter := Callable()) -> Building:
	var best: Building = null; var bd := max_r * max_r
	var cx := _bc(pos.x); var cz := _bc(pos.z); var use := filter.is_valid()
	for r in range(0, int(ceilf(max_r / BCELL)) + 2):
		if best and (r - 1) * BCELL > sqrt(bd): break
		for z in range(maxi(0, cz - r), mini(BN - 1, cz + r) + 1):
			var edge := absi(z - cz) == r
			for x in (range(cx - r, cx + r + 1) if edge or r == 0 else [cx - r, cx + r]):
				if x < 0 or x >= BN: continue
				var cell = _grid[z * BN + x]
				if cell == null: continue
				for b: Building in cell:
					var dx := b.position.x - pos.x; var dz := b.position.z - pos.z; var d := dx * dx + dz * dz
					if d < bd and (not use or filter.call(b)): bd = d; best = b
	return best

## Buildings whose center is within r. kind "" means any.
func in_radius(pos: Vector3, r: float, kind := "") -> Array[Building]:
	var out: Array[Building] = []; var r2 := r * r
	for z in range(_bc(pos.z - r), _bc(pos.z + r) + 1):
		for x in range(_bc(pos.x - r), _bc(pos.x + r) + 1):
			var cell = _grid[z * BN + x]
			if cell == null: continue
			for b: Building in cell:
				var dx := b.position.x - pos.x; var dz := b.position.z - pos.z
				if dx * dx + dz * dz <= r2 and (kind == "" or b.data.kind == kind): out.append(b)
	return out

## The building standing on this spot, walkable ones included.
func building_at(pos: Vector3, margin := 0.0) -> Building:
	for b in in_radius(pos, REACH + margin):
		if b.edge_distance(pos) <= margin: return b
	return null

## First building along a view ray, for the wrench, selling and prompts. Works on floor traps too.
func pick(from: Vector3, dir: Vector3, reach: float) -> Building:
	var best: Building = null; var bd := reach
	for b in in_radius(from + dir * reach * 0.5, reach * 0.5 + REACH):
		var to_local := b.global_transform.affine_inverse()
		var h := maxf(b.height(), 0.5)
		var box := AABB(Vector3(-b.data.size.x * 0.5, -0.3, -b.data.size.y * 0.5), Vector3(b.data.size.x, h + 0.3, b.data.size.y))
		var o := to_local * from; var d := to_local.basis * dir
		var t := 0.0
		if not box.has_point(o):
			var hit = box.intersects_ray(o, d)
			if hit == null: continue
			t = o.distance_to(hit)
		if t < bd: bd = t; best = b
	return best

static func _bc(v: float) -> int: return clampi(int((v + HordeManager.HALF) * 0.125), 0, BN - 1)

func inside_border(pos: Vector3) -> bool: return border_distance(pos) <= 0.0
## Meters outside the border, negative inside.
func border_distance(pos: Vector3) -> float:
	if not Terrain.canyon():
		var best := INF
		for u in _bubbles: best = minf(best, Vector2(pos.x, pos.z).distance_to(u.center) - u.radius)
		return best
	var y := Terrain.yard_at(pos.z)
	var d := Vector2(maxf(y.x - pos.x, pos.x - y.y), maxf(_yard.position.y - pos.z, pos.z - _yard.end.y))
	var best := d.max(Vector2.ZERO).length() + minf(maxf(d.x, d.y), 0.0)
	return best

## The box around the village's ground, and where its north edge stands now. Its sides follow the cliffs, see Terrain.yard_at.
func yard() -> Rect2: return _yard
func bubbles() -> Array[Dictionary]: return _bubbles
## Flat unit vector toward the enemy from here: north in the canyon, away from the hall in the round valley.
func outward(pos: Vector3) -> Vector3:
	if Terrain.canyon() or pos.x * pos.x + pos.z * pos.z < 0.01: return Vector3.FORWARD
	return Vector3(pos.x, 0, pos.z).normalized()
func front() -> float: return _yard.position.y
## In the canyon a zone is ours once its flags are down, and nothing can be built on land that is not.
const NOT_OURS := "Not your land yet. Pull down its red flags first"

func rate_bonus(pos: Vector3) -> float: return passives.rate_bonus(pos)
func pay_bonus(pos: Vector3) -> float: return passives.pay_bonus(pos)
func usd_bonus(pos: Vector3) -> float: return passives.usd_bonus(pos)
## Amplifiers next to any Siren: {vol, usd} as fractions to add.
func amp_bonus() -> Dictionary: return passives.amp_bonus()
## Satellite Sirens: [{uid, pos, density}].
func lures() -> Array[Dictionary]: return passives.lures()

# ---------------------------------------------------------------- placement

static func is_wall(d: BuildingData) -> bool: return d.kind == "wall" or d.kind == "gate"

## 2 m grid. Straight walls stand on the line between two squares, so one fits right in front of a tower; their ends meet on the
## corners of the squares, so they chain and make corners by themselves. Diagonal walls span a 3x3 m step instead, and hook onto the
## end of a nearby wall; straight walls hook back onto a diagonal the same way.
func snap(pos: Vector3, id: String, rot: int) -> Vector3:
	var d := DB.building(id)
	if d == null: return pos
	rot = posmod(rot, 8)
	var out: Vector3
	if is_wall(d):
		if rot & 1: out = Vector3(floorf(pos.x) + 0.5, 0, floorf(pos.z) + 0.5)
		else: out = _grid_snap(pos, d, rot)
		var h := _hook(pos, rot)
		if h != Vector3.INF: out = h
	else: out = _grid_snap(pos, d, rot)
	return _ground(out)

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0, p.z)
## Lowest and highest ground under a footprint.
static func lie(p: Vector3, size: Vector2, yaw: float) -> Vector2:
	var t := Game.terrain; var out := Vector2(INF, -INF)
	if t == null: return Vector2.ZERO
	var ax := Vector2(cos(yaw), -sin(yaw)) * size.x * 0.5; var az := Vector2(sin(yaw), cos(yaw)) * size.y * 0.5
	for i in [-1.0, 0.0, 1.0]:
		for j in [-1.0, 0.0, 1.0]: var y := t.height_at(p.x + ax.x * i + az.x * j, p.z + ax.y * i + az.y * j); out = Vector2(minf(out.x, y), maxf(out.y, y))
	return out
## Walls run up and over the rock spurs: on the steep part one stands on its low end and is let into the stone.
func _seat(b: Building) -> void:
	if not is_wall(b.data) or not Terrain.on_spur(b.position.x, b.position.z, 3.0): return
	var y := lie(b.position, b.data.size, b.yaw())
	if y.y - y.x > STEEP: b.position.y = y.x
const STEEP := 1.3

static func _grid_snap(pos: Vector3, d: BuildingData, rot: int) -> Vector3:
	# Odd-sized footprints round up to the next even size.
	var w := int(ceilf(d.size.x * 0.5)); var l := int(ceilf(d.size.y * 0.5))
	if rot % 4 == 2: var t := w; w = l; l = t
	var ox := float(w & 1); var oz := float(l & 1)
	if is_wall(d):
		if rot % 4 == 2: ox = 0.0
		else: oz = 0.0
	return Vector3(roundf((pos.x - ox) * 0.5) * 2.0 + ox, 0, roundf((pos.z - oz) * 0.5) * 2.0 + oz)

## Which way the village lies from a straight wall on the line between two squares. ZERO: it is diagonal or stands inside a square,
## as every wall did before.
static func inward(at: Vector3, rot: int) -> Vector3:
	if rot & 1: return Vector3.ZERO
	var v := at.z if rot % 4 == 0 else at.x
	if absf(v - roundf(v * 0.5) * 2.0) > 0.3: return Vector3.ZERO
	if rot % 4 == 0: return Vector3(0, 0, 1.0 if Terrain.canyon() or at.z < 0.0 else -1.0)
	return Vector3(-1.0 if at.x > 0.0 else 1.0, 0, 0)

## Diagonal, or straight but hooked off the grid by a diagonal neighbour.
static func _angled(at: Vector3, d: BuildingData, rot: int) -> bool:
	if rot & 1: return true
	var g := _grid_snap(at, d, rot)
	return absf(g.x - at.x) + absf(g.z - at.z) > 0.05

## Half span of a wall along its length.
static func wall_arm(rot: int) -> Vector3:
	match posmod(rot, 4):
		0: return Vector3(2, 0, 0)
		1: return Vector3(1.5, 0, -1.5)
		2: return Vector3(0, 0, 2)
	return Vector3(1.5, 0, 1.5)

func _hook(pos: Vector3, rot: int) -> Vector3:
	var best := Vector3.INF; var bd := 1.7
	var arm := wall_arm(rot)
	for b in in_radius(pos, 6.5):
		if not is_wall(b.data): continue
		var at := Vector3(b.position.x, 0, b.position.z)
		if not (rot & 1) and not _angled(at, b.data, b.rot): continue
		var ba := wall_arm(b.rot)
		for e: Vector3 in [at + ba, at - ba]:
			for c: Vector3 in [e + arm, e - arm]:
				var dist := Vector2(c.x - pos.x, c.z - pos.z).length()
				if dist < bd and c.distance_to(at) > 0.5: bd = dist; best = c
	return best

## What the next one costs. Coins climb with every copy you own, so mixed defenses beat spam;
## walls and gates stay flat because geometry is the fun part.
## Each kind climbs by itself, from the third one on: a tower is never nearly free, and the next kind is always the better buy.
const FLAT_COPIES := 2
const GROWTH := {"turret": 1.14, "barracks": 1.18, "relay": 1.15, "hazard": 1.07, "orbital": 1.6, "shield": 1.5, "wall": 1.0, "gate": 1.0, "rally": 1.0, "ammo": 1.15}
## more: how many further copies are already planned.
func price(id: String, more := 0) -> Dictionary:
	var d := DB.building(id); var out := d.cost.duplicate()
	if d.kind == "dawn": out = GameState.priced(out)
	var g: float = d.raw.get("grow", GROWTH.get(d.kind, 1.15))
	var listed := 0 if g >= 1.4 else FLAT_COPIES - 1  # Super-structures climb from the second one.
	if out.has("usd") and g > 1.0: out.usd = int(snappedf(float(out.usd) * pow(g, maxi(0, count(id) + more - listed)), 5.0 if out.usd < 10000 else 100.0))
	if d.kind == "barracks" and out.has("usd") and Beans.anybody("sergeant"): out.usd = int(snappedf(out.usd * Beans.SERGEANT_PRICE, 5.0))
	return Boons.cheaper(SeedTwist.build_cost(id, out), &"build_cost")

## A starter building that was destroyed may be put back. The hall and the Siren never fall without ending the run.
func lost_starter(d: BuildingData) -> bool: return d.preplaced and not d.kind in ["core", "siren"] and count(d.id) == 0

## Relays on the round map stay this close to the hall.
const RELAY_FAR := 130.0
## Planning to rebuild a relay together with what it kept running: do not ask for power yet, see BuildPlan.plan_fix().
var _dry := false
## "" when legal, else a short reason for the player.
## moving: this one is only being carried to a new spot, so it costs nothing and is not in its own way.
func why_not(id: String, pos: Vector3, rot: int, moving: Building = null) -> String:
	var d := DB.building(id)
	if d == null: return "Unknown building"
	var mine := Beans.why_not(Net.cmd_sender if Net.is_host() else Net.my_id(), d) if moving == null else ""
	if mine != "": return mine
	if moving == null and d.preplaced and not lost_starter(d): return "You already have one"
	if GameState.phase == GameState.Phase.DEFEAT or GameState.phase == GameState.Phase.VICTORY: return "The run is over"
	if not Terrain.inside(pos.x, pos.z, 1.5 if Terrain.canyon() else 13.0): return "Too close to the cliffs"
	if Terrain.canyon() and pos.z < Terrain.FRONT_MAX - 12.0: return "The Dread Towers would flatten it"
	if d.kind == "dawn" and DawnEngine.why_not(pos) != "": return DawnEngine.why_not(pos)
	var out := border_distance(pos); var allow := float(d.p("outside", 0.0)) if not Terrain.canyon() else 0.0
	if Terrain.canyon() and pos.z < front() - 0.05: return NOT_OURS
	# The last wall of a row may touch the cliff, a step past the yard. Else every line has a hole at both ends.
	if Terrain.canyon() and is_wall(d) and (pos.x < Terrain.yard_at(pos.z).x or pos.x > Terrain.yard_at(pos.z).y) and pos.z >= front() and pos.z <= Terrain.YARD_BACK: allow = maxf(allow, 1.1)
	if d.kind == "relay":
		# Anywhere, like a pylon, only not on top of where they climb out.
		if not Terrain.canyon() and Land.old(Vector2(pos.x, pos.z).length()) > RELAY_FAR: return "Too close to their burrows"
	elif thirsty(d) and not _dry:
		if not powered_at(pos): return "No power here. Build a relay close by"
	elif out > allow and not (_dry or powered_at(pos)): return "Too far out. Build a relay first" if not Terrain.canyon() else "Too close to the cliffs"
	if not is_wall(d) and Terrain.on_spur(pos.x, pos.z, 6.0):
		var y := lie(pos, d.size, rot * PI * 0.25)
		if y.y - y.x > STEEP: return "Too steep here. The top of the rocks is flat"
	var hit := _overlap(d, pos, rot, {moving.uid: true} if moving else {})
	if hit: return "Blocked by %s" % hit.data.name
	if d.kind == "amplifier" and not _near_siren(pos, float(d.p("radius", 14.0))): return "Needs a Siren within %dm" % int(d.p("radius", 14.0))
	if _solid(d) and _on_player(d, pos, rot): return "Someone is standing there"
	if _on_zombie(d, pos, rot): return "Zombeans are standing there"
	return short_of(price(id)) if moving == null else ""

## Can it be picked up with a click? Walls move as a line, and the Town Hall, the Siren and the sun stay where they are.
static func can_carry(b: Building) -> bool:
	return b != null and is_instance_valid(b) and not b.dead and not is_wall(b.data) and not b.data.kind in ["core", "siren", "dawn", "hazard", "gate"] and (not b.data.preplaced or b.data.kind == "ammo")

## "" when the bank can pay, else what is missing.
static func short_of(cost: Dictionary) -> String:
	for k in Economy.KEYS:
		var miss := int(cost.get(k, 0)) - int(Economy.bank.get(k, 0))
		if miss > 0: return "Need $%s more" % Economy.short(miss) if k == "usd" else "Need %d more %s" % [miss, Economy.SYMBOL[k]]
	return ""

func _near_siren(pos: Vector3, r: float) -> bool:
	for k: String in ["siren", "lure"]:
		for b in of_kind(k):
			if Vector2(b.position.x - pos.x, b.position.z - pos.z).length() <= r: return true
	return false

func _on_player(d: BuildingData, pos: Vector3, rot: int) -> bool:
	var cs := cos(rot * PI * 0.25); var sn := sin(rot * PI * 0.25)
	for k in Game.players:
		var p := Game.players[k]
		if not is_instance_valid(p) or not p.is_inside_tree(): continue
		var g := p.global_position
		if g.y > pos.y + d.h or g.y < pos.y - 3.0: continue
		var dx := g.x - pos.x; var dz := g.z - pos.z
		if absf(dx * cs - dz * sn) < d.size.x * 0.5 + 0.4 and absf(dx * sn + dz * cs) < d.size.y * 0.5 + 0.4: return true
	return false

## Nobody builds on top of a zombie. Sleepers are pushed aside.
func _on_zombie(d: BuildingData, pos: Vector3, rot: int) -> bool:
	var h := Game.horde
	if h == null or h.relaxed: return false
	var cs := cos(rot * PI * 0.25); var sn := sin(rot * PI * 0.25)
	for i in h.in_radius(pos, d.size.length() * 0.5 + 0.3):
		var dx := h.px[i] - pos.x; var dz := h.pz[i] - pos.z
		if absf(dx * cs - dz * sn) < d.size.x * 0.5 + 0.2 and absf(dx * sn + dz * cs) < d.size.y * 0.5 + 0.2: return true
	for g in h.bigs:
		if g and not g.dead and Vector2(g.global_position.x - pos.x, g.global_position.z - pos.z).length() < g.radius + minf(d.size.x, d.size.y) * 0.5: return true
	return false

## Host: a new wall with zombies about starts at a third of its health. It hardens by itself, see _harden().
func soften(b: Building) -> void:
	var h := Game.horde
	if not Net.is_host() or not is_wall(b.data) or h == null or h.relaxed or h.in_radius(b.position, RAW_NEAR, 1).is_empty(): return
	b.hp = b.max_hp() * RAW_HP; _raw[b.uid] = RAW_TIME; _dirty[b.uid] = true

func _harden(dt: float) -> void:
	for uid: int in _raw.keys():
		var b: Building = buildings.get(uid); var t := minf(dt, _raw[uid]); _raw[uid] -= dt
		if b and not b.dead: b.hp = minf(b.max_hp(), b.hp + b.max_hp() * (1.0 - RAW_HP) * t / RAW_TIME); _dirty[uid] = true
		if b == null or _raw[uid] <= 0.0: _raw.erase(uid)

## Host: somebody died on a floor trap. Teeth wear with everyone they kill, tar with everyone who stays in it.
## Returns who gets the credit: whoever hurt them last, or else the one who laid the trap.
func trap_fed(cell: int, bitten: bool, peer: int) -> int:
	var b: Building = buildings.get(_traps.get(cell, 0))
	if b == null or b.dead: return peer
	var teeth := float(b.data.lv("dps", b.level, 0.0)) > 0.0
	if bitten or not teeth: _wear.call_deferred(b.uid, float(b.data.p("wear", 0.0)))
	return b.owner_peer if bitten and teeth and peer == 0 else peer

## Not an attack: it raises no alarm and does not keep the crew away.
func _wear(uid: int, amount: float) -> void:
	var b: Building = buildings.get(uid)
	if b == null or b.dead or amount <= 0.0: return
	b.hp -= amount; _dirty[uid] = true
	if b.hp <= 0.0: b.hp = 0.0; Net.broadcast(&"build", &"ev_removed", [uid, true])

## skip: uids that do not count, because they are about to move too.
func _overlap(d: BuildingData, pos: Vector3, rot: int, skip := {}) -> Building:
	var wall := is_wall(d); var angled := wall and _angled(pos, d, rot)
	for b in in_radius(pos, d.size.length() * 0.5 + REACH):
		if skip.has(b.uid): continue
		# A wall on the line reaches a little into the squares on both sides, and two of them share the corner they meet on.
		var slack := 0.45 if wall != is_wall(b.data) or (wall and (rot - b.rot) % 4 != 0) else 0.1
		if wall and is_wall(b.data) and (angled or _angled(b.position, b.data, b.rot)):
			# Walls meeting at an angle bite into each other at the joint. That is what seals it.
			if (rot - b.rot) % 4 != 0:
				if Vector2(b.position.x - pos.x, b.position.z - pos.z).length() > 2.2: continue
			else: slack = 0.3
		if boxes_touch(pos, d.size, rot * PI * 0.25, b.position, b.data.size, b.yaw(), slack): return b
	return null

## Separating axis test for two rotated footprints. slack is how deep they may overlap.
static func boxes_touch(pa: Vector3, sa: Vector2, ya: float, pb: Vector3, sb: Vector2, yb: float, slack: float) -> bool:
	var dx := pb.x - pa.x; var dz := pb.z - pa.z
	var ax := Vector2(cos(ya), -sin(ya)); var az := Vector2(sin(ya), cos(ya))
	var bx := Vector2(cos(yb), -sin(yb)); var bz := Vector2(sin(yb), cos(yb))
	for n: Vector2 in [ax, az, bx, bz]:
		var ra := absf(n.dot(ax)) * sa.x * 0.5 + absf(n.dot(az)) * sa.y * 0.5
		var rb := absf(n.dot(bx)) * sb.x * 0.5 + absf(n.dot(bz)) * sb.y * 0.5
		if absf(dx * n.x + dz * n.y) >= ra + rb - slack: return false
	return true

## Hologram of a building about to be placed. Snaps by itself. Returns why_not().
func update_ghost(id: String, pos: Vector3, rot: int, on: bool) -> String:
	if not on or DB.building(id) == null:
		ghost.clear()
		return ""
	var at := snap(pos, id, rot); var why := why_not(id, at, rot)
	ghost.show_at(id, at, posmod(rot, 8), why == "")
	return why

# ---------------------------------------------------------------- commands (host)

func cmd_place(id: String, pos: Vector3, rot: int) -> void:
	if not Net.is_host() or not pos.is_finite(): return
	rot = posmod(rot, 8)
	var at := snap(pos, id, rot); var why := why_not(id, at, rot)
	if why != "": _deny(why); return
	var cost := price(id); var uid := _next_uid
	if not Economy.spend(cost): return
	Net.broadcast(&"build", &"ev_placed", [uid, id, at, rot, Net.cmd_sender])
	if buildings.has(uid): soften(buildings[uid])
	plan.remember_one(uid, cost)

## A building somebody carried here: same level, same health, no charge.
func cmd_carry(uid: int, pos: Vector3, rot: int) -> void:
	if not Net.is_host() or not pos.is_finite(): return
	var b: Building = buildings.get(uid)
	if not can_carry(b): _deny("It is gone" if b == null else "The %s cannot be moved" % b.data.name); return
	rot = posmod(rot, 8); var at := snap(pos, b.data.id, rot); var why := why_not(b.data.id, at, rot, b)
	if why != "": _deny(why); return
	Net.broadcast(&"build", &"ev_carried", [uid, at, rot])
func ev_carried(uid: int, pos: Vector3, rot: int) -> void:
	var b: Building = buildings.get(uid)
	if b == null: return
	if Game.fx: Game.fx.puff(b.position + Vector3.UP * 0.5, Vector3(0, 1.4, 0), 1.4, Color(0.62, 0.5, 0.38), 0.7)
	var was := _quiet; _quiet = true; _lift(b); b.rot = rot; b.rotation.y = b.yaw(); _land(b, pos); _quiet = was
	_after_change()
	if not was: visuals.arrive(b, 0.0, false, 0)

## Orders for more than one building. BuildPlan holds the rules; the host plans each again before paying.
func cmd_place_run(id: String, from: Vector3, rot: int, dir: int, n: int) -> void: plan.place_run(id, from, rot, dir, n)
func cmd_upgrade_many(uids: PackedInt32Array) -> void: plan.upgrade_many(uids)
func cmd_fix(near: Vector3, radius: float) -> void: plan.fix(near, radius)
## uid of a wall in the line to move, or 0 for the most forward one.
func cmd_move_line(uid: int) -> void: plan.move_line(uid)
func cmd_undo() -> void: plan.undo()

func cmd_upgrade(uid: int) -> void:
	if not Net.is_host(): return
	var b: Building = buildings.get(uid)
	if b == null or b.dead: return
	if b.data.kind == "siren":
		if Game.siren: Game.siren.cmd_upgrade()
		return
	var why := why_not_upgrade(b)
	if why != "": _deny(why); return
	if Economy.spend(b.data.upgrade_cost(b.level)): Net.broadcast(&"build", &"ev_upgraded", [uid, b.level + 1, Net.cmd_sender])

## "" when this can be upgraded right now.
func why_not_upgrade(b: Building) -> String:
	if b.level >= b.data.top_level(): return "Already at the top level"
	if b.data.kind == "dawn" and DawnEngine.why_not_raise(b) != "": return DawnEngine.why_not_raise(b)
	return short_of(b.data.upgrade_cost(b.level))

func cmd_sell(uid: int) -> void:
	if not Net.is_host(): return
	var b: Building = buildings.get(uid)
	if b == null or b.dead: return
	if b.data.preplaced: _deny("You cannot sell the %s" % b.data.name); return
	if b.data.kind == "dawn" and b.level >= DawnEngine.LIT: _deny("Nobody sells the sun"); return
	Economy.earn_all(sell_value(b))
	Net.broadcast(&"build", &"ev_removed", [uid, false])

func cmd_repair(uid: int, amount: float) -> void:
	if not Net.is_host() or not is_finite(amount): return
	# A client has to stand next to it. The wrench reaches 5.5 m, the rest is lag.
	if Net.cmd_sender != 1:
		var b: Building = buildings.get(uid); var who: Node3D = Game.players.get(Net.cmd_sender)
		if b == null or who == null or b.edge_distance(who.global_position) > 9.0: return
	amount = clampf(amount, 0.0, 2000.0)
	heal(uid, Game.gadgets.mend(Net.cmd_sender, amount) if Game.gadgets is GadgetSystem else amount)

## One blow of the wrench: a share of the building's full health, more with a better wrench from the Armory.
const WRENCH_EVERY := 0.4
var _blows := {}
func cmd_wrench(uid: int) -> void:
	if not Net.is_host(): return
	var peer := Net.cmd_sender; var b: Building = buildings.get(uid); var who: Node3D = Game.players.get(peer) if is_instance_valid(Game.players.get(peer)) else null
	if b == null or who == null or b.edge_distance(who.global_position) > 9.0: return
	# A little early is lag, much too early is somebody cheating.
	if clock - float(_blows.get(peer, -9.0)) < WRENCH_EVERY * 0.6: return
	_blows[peer] = clock; heal(uid, b.max_hp() * wrench_share(int(Game.gadgets.loadout(peer).gear.wrench) if Game.gadgets else 0), true)
## What one blow mends with the wrench of this level, 0 is the first one.
static func wrench_share(level: int) -> float: return float(DB.gear_item("wrench", level).get("fix", DB.gadgets.wrench.fix))

func _deny(why: String) -> void: Net.send_to(Net.cmd_sender, &"build", &"ev_denied", [why])

## 80% back, less what is broken, or everything within 15 s of placing while the Siren is off.
## worn: false leaves the damage out, for walls that move and stay as damaged as they are.
func sell_value(b: Building, worn := true) -> Dictionary:
	if b.data.preplaced: return {}
	var relaxed := Game.siren == null or Game.siren.relaxed
	var full := relaxed and GameState.run_time - b.placed_at <= UNDO_TIME
	var out := b.invested()
	if not full:
		for k in out: out[k] = int(out[k] * REFUND * (b.ratio() if worn else 1.0))
	return out

# ---------------------------------------------------------------- damage and repair (host)

## source: zombie | acid | blast | boss
func damage(uid: int, amount: float, source: StringName = &"zombie") -> void:
	var by := striker; striker = NOBODY
	if amount <= 0.0 or not Net.is_host(): return
	var b: Building = buildings.get(uid)
	if b == null or b.dead or b.data.kind == "siren": return
	# The Colossus is down: stragglers and falling debris cannot take the win away.
	if b.data.kind == "core" and Game.bosses and Game.bosses.finale in [BossManager.Finale.OVERLOAD, BossManager.Finale.SILENCE, BossManager.Finale.DONE]: return
	if source == &"acid": amount *= 1.0 - float(b.data.p("acid_resist", 0.0))
	elif source == &"blast": amount *= 1.0 - float(b.data.p("blast_resist", 0.0))
	if amount <= 0.0: return
	if not b.shields.is_empty():
		amount = passives.absorb(b, amount)
		if amount <= 0.0: return
	if Game.dawn and source != &"boss":
		# A crowd on a dark engine would keep it dark for ever.
		if b.data.kind == "dawn" and Game.dawn.lit and Game.dawn.dim: return
		amount *= Game.dawn.guard()
	# Scripted ends and tests hit far harder than anything that walks, and go through.
	if b == town_hall and source != &"boss" and GameState.phase == GameState.Phase.BOSS and amount < 1e5 and Game.dawn and Game.dawn.lit:
		amount = minf(amount, _sun_room); _sun_room -= amount
		if amount <= 0.0: b.last_hurt = clock; return
	elif b == town_hall and source != &"boss" and amount < b.max_hp() * 0.5:
		amount = minf(amount, _hall_room); _hall_room -= amount
		if amount <= 0.0: b.last_hurt = clock; return
	b.hp -= amount; b.last_hurt = clock
	_dirty[uid] = true
	visuals.hurt(b, amount)
	var k := b.data.kind
	if (k == "core" or k == "relay") and clock - _breach_at.get(uid, -100.0) >= BREACH_GAP:
		_breach_at[uid] = clock
		Net.broadcast(&"build", &"ev_breach", [uid])
	# Walls are there to be hit. Everything else wants to be known about.
	if not k in ["wall", "gate", "home"] and b.hp > 0.0:
		var low := b.ratio() < DYING; var news := low and not _dying.has(uid)
		if low: _dying[uid] = true
		elif b.ratio() > MENDED: _dying.erase(uid)
		if news or clock - _struck_at.get(uid, -100.0) >= BREACH_GAP:
			_struck_at[uid] = clock; Net.broadcast(&"build", &"ev_struck", [uid, news])
	if b.hp > 0.0: return
	b.hp = 0.0
	if b.data.kind == "dawn" and Game.dawn and Game.dawn.hold(b): return
	if b == town_hall:
		b.dead = true
		Net.broadcast(&"build", &"ev_defeat", [last_blow(by)])
	else: Net.broadcast(&"build", &"ev_removed", [uid, true])

## Who is hitting right now, set by whoever calls damage(): a zombean's slot, or -1 - uid for a big one.
const NOBODY := 1 << 20
var striker := NOBODY

## The one that brought the Town Hall down, for HallFall: the one that struck, or whoever is nearest when it was acid, fire or a burst.
func last_blow(i: int) -> Dictionary:
	var h := Game.horde
	if i < 0 and Game.bosses:
		var x := Game.bosses.by_uid(-1 - i)
		if x and not x.dead: return {"big": x.uid, "n": x.display_name}
	if h == null: return {}
	if i < 0 or i >= HordeManager.MAX or h.live[i] == 0:
		i = -1; var best := INF; var at := town_hall.global_position
		for r: float in [14.0, 60.0, 400.0]:
			for k in h.in_radius(at, r):
				var d := Vector2(h.px[k] - at.x, h.pz[k] - at.z).length_squared()
				if d < best: best = d; i = k
			if i >= 0: break
	if i < 0: return {}
	return {"i": i, "t": h.tier[i], "b": h.bits[i] & (HordeManager.S_VAR_A | HordeManager.S_VAR_B | 3 << HordeManager.S_GRADE), "s": h.scl[i], "p": Vector3(h.px[i], h.py[i], h.pz[i]), "n": DB.tiers[h.tier[i]].name}

func damage_area(pos: Vector3, radius: float, amount: float, source: StringName = &"blast", spare: Building = null) -> void:
	if not Net.is_host(): return
	for b in in_radius(pos, radius + REACH):
		if b == spare: continue
		var d := b.edge_distance(pos)
		if d <= radius: damage(b.uid, amount * (1.0 - 0.5 * d / maxf(radius, 0.01)), source)

## Repairs cost 10% of what the building cost per full bar. The Town Hall is free.
func heal(uid: int, amount: float, by_hand := false) -> void:
	if not Net.is_host() or amount <= 0.0: return
	var b: Building = buildings.get(uid)
	if b == null or b.dead or b.hp >= b.max_hp(): return
	# A better Town Hall also means better tools for everything around it.
	if not by_hand and town_hall and town_hall.level > 1 and b.position.distance_to(town_hall.position) < hall_radius(): amount *= 1.0 + 0.2 * (town_hall.level - 1)
	if b == town_hall and clock - b.last_hurt < 3.0:
		amount = minf(amount * (1.0 if by_hand else HALL_PATCH), _mend_room); _mend_room -= amount
		if amount <= 0.0: return
	amount = minf(amount, b.max_hp() - b.hp)
	if b.data.kind != "core":
		_debt += float(b.invested().get("usd", 0)) * 0.1 * amount / b.max_hp()
		if _debt >= 1.0:
			var whole := int(_debt)
			if not Economy.spend({"usd": whole}): _debt = 1.0; return
			_debt -= whole
	b.hp += amount
	_dirty[uid] = true

func hall_radius() -> float: return 28.0 + float(town_hall.data.lv("aura", town_hall.level, 0.0)) if town_hall else 28.0

func _physics_process(dt: float) -> void:
	clock += dt; _sync_t += dt
	if not failing.is_empty() and failing.any(func(f: Dictionary) -> bool: return clock >= f.until):
		failing = failing.filter(func(f: Dictionary) -> bool: return clock < f.until); _after_change()
	if town_hall:
		_hall_room = minf(_hall_room + town_hall.max_hp() / HALL_LASTS * dt, town_hall.max_hp() / HALL_LASTS)
		_mend_room = minf(_mend_room + town_hall.max_hp() / HALL_LASTS * HALL_MEND * dt, town_hall.max_hp() * HALL_BANK)
		_sun_room = minf(_sun_room + town_hall.max_hp() / SUN_LASTS * dt, town_hall.max_hp() / SUN_LASTS * SUN_DEPTH)
	if not _raw.is_empty(): _harden(dt)
	if _sync_t < SYNC: return
	_sync_t = 0.0
	if _dirty.is_empty(): return
	if Net.is_online() and Net.is_host():
		var out := PackedFloat32Array()
		for uid: int in _dirty:
			if buildings.has(uid): out.append(uid); out.append(buildings[uid].hp)
		if not out.is_empty(): Net.broadcast_others(&"build", &"ev_hp", [out])
	_dirty.clear()

# ---------------------------------------------------------------- events (every machine)

func ev_placed(uid: int, id: String, pos: Vector3, rot: int, peer: int) -> void:
	var usd := int(price(id).get("usd", 0))
	var b := _create(uid, id, pos, rot, peer)
	if b == null: return
	b.paid_usd = usd
	GameState.buildings_built += 1; GameState.stat(peer, "built")
	_after_change()
	built.emit(b)

func ev_upgraded(uid: int, level: int, _peer: int) -> void:
	var b: Building = buildings.get(uid)
	if b == null: return
	_set_level(b, level)
	_after_change()

## rows: [uid, id, pos, rot, level, paid usd, hp or -1]. gone: walls these take the place of. fresh: false when taking back.
func ev_batch(peer: int, rows: Array, gone: PackedInt32Array, fresh: bool) -> void: plan.on_batch(peer, rows, gone, fresh)
func ev_upgraded_many(uids: PackedInt32Array, levels: PackedInt32Array, _peer: int) -> void: plan.on_upgraded(uids, levels)
func ev_fixed(uids: PackedInt32Array) -> void: plan.on_fixed(uids)
func ev_moved(uids: PackedInt32Array, dz: float) -> void: plan.on_moved(uids, dz)
func ev_undo(n: int, cost: Dictionary, what: String, left: float) -> void: plan.on_undo(n, cost, what, left)
func ev_lost(list: Array) -> void: plan.on_lost(list)

func ev_removed(uid: int, destroyed: bool) -> void:
	var b: Building = buildings.get(uid)
	if b == null: return
	# The canyon's line stands where the flags were, relay or not.
	if destroyed and b.data.kind == "relay" and b.connected and grace > 0.0 and not Terrain.canyon():
		failing.append({"uid": uid, "z": b.position.z, "center": Vector2(b.position.x, b.position.z), "border": carry(b.data), "until": clock + grace})
		_fell = b
	_forget(b)
	_after_change()
	if _fell:
		if Game.objectives: Game.objectives.relay_fell(_fell, _dark)
		_fell = null
	removed.emit(b, destroyed)
	visuals.farewell(b, destroyed)

func ev_hp(list: PackedFloat32Array) -> void:
	for i in range(0, list.size(), 2):
		var b: Building = buildings.get(int(list[i]))
		if b == null: continue
		var lost := b.hp - list[i + 1]
		b.hp = list[i + 1]
		if lost > 0.0: b.last_hurt = clock; visuals.hurt(b, lost)

func ev_shield(uid: int, value: float, down: bool) -> void:
	var b: Building = buildings.get(uid)
	if b: passives.sync_shield(b, value, down)

func ev_breach(uid: int) -> void:
	var b: Building = buildings.get(uid)
	if b == null: return
	breached.emit(b)

func ev_struck(uid: int, news: bool) -> void:
	var b: Building = buildings.get(uid)
	if b == null: return
	if news: Audio.base_alarm(b.center())
	struck.emit(b, news)

func ev_denied(why: String) -> void:
	Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast(why, Color("#e8423a"))

var _fallen := false
func ev_defeat(star := {}) -> void:
	# Not the phase: a guest may have heard of that already.
	if _fallen: return
	_fallen = true
	# On the host it is marked dead by the blow itself.
	if town_hall: town_hall.dead = true; town_hall.hp = 0.0; visuals.ruin(town_hall)
	GameState.set_phase(GameState.Phase.DEFEAT); HallFall.play(star)

func net_state() -> Variant:
	var out := []
	for uid in buildings:
		var b := buildings[uid]
		out.append([uid, b.data.id, b.position, b.rot, b.level, b.hp, b.owner_peer, b.placed_at, b.shield_hp, b.shield_down, b.paid_usd])
	return out

func net_apply(state: Variant) -> void:
	_quiet = true
	var keep := {}
	for r: Array in state: keep[r[0]] = r
	for uid: int in buildings.keys():
		# The gift crate is there from the start and can be moved: one that stands elsewhere is built anew.
		var is_: Array = keep.get(uid, []); var at: Vector3 = is_[2] if not is_.is_empty() else Vector3.INF
		if is_.is_empty() or is_[1] != buildings[uid].data.id or at.distance_to(buildings[uid].position) > 0.1:
			var old := buildings[uid]; _forget(old); removed.emit(old, false); old.queue_free()
	for r: Array in state:
		LoadingScreen.beat("buildings")
		var b: Building = buildings.get(r[0]); var fresh := b == null
		if fresh: b = _create(r[0], r[1], r[2], r[3], r[6])
		if b == null: continue
		if b.level != r[4]: _set_level(b, r[4])
		b.hp = r[5]; b.placed_at = r[7]
		if r.size() > 10: b.paid_usd = r[10]
		if b.data.kind == "shield": passives.sync_shield(b, r[8], r[9])
		if fresh: built.emit(b)
	_quiet = false
	_after_change()

## Saves: what only a host knows. Prices follow from the number of copies, refunds from what was paid.
func save_state() -> Dictionary:
	var each := {}
	for uid in buildings: each[uid] = [buildings[uid].paid_usd, buildings[uid].last_hurt]
	return {"own": RunSave.pick(self, ["clock", "_next_uid", "_debt", "_hall_room", "_sun_room", "_mend_room", "_raw"]), "passives": RunSave.pick(passives, ["_t_medic", "_t_up", "_t_interest", "_t_pour", "_kills"]), "each": each, "lost": plan.lost_rows()}
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s.own); RunSave.put(passives, s.passives)
	for uid: int in s.each:
		if buildings.has(uid): buildings[uid].paid_usd = s.each[uid][0]; buildings[uid].last_hurt = s.each[uid][1]
	plan.on_lost(s.get("lost", []))

# ---------------------------------------------------------------- bookkeeping

## Host helper for tests, maps and scripted set pieces: no cost, no rules.
func place_free(id: String, pos: Vector3, rot := 0, level := 1) -> Building:
	var uid := _next_uid
	if DB.building(id).kind == "relay" and Game.objectives: Game.objectives.claim_to(pos.z - carry(DB.building(id)))
	Net.broadcast(&"build", &"ev_placed", [uid, id, snap(pos, id, rot), posmod(rot, 8), 1])
	if level > 1: Net.broadcast(&"build", &"ev_upgraded", [uid, level, 1])
	return buildings.get(uid)

func _create(uid: int, id: String, pos: Vector3, rot: int, peer: int) -> Building:
	var d := DB.building(id)
	if d == null or buildings.has(uid): return null
	_next_uid = maxi(_next_uid, uid + 1)
	var b := Building.new()
	b.name = "%s_%d" % [id, uid]
	b.uid = uid; b.data = d; b.rot = rot; b.owner_peer = peer; b.placed_at = GameState.run_time
	b.hp = b.max_hp(); b.position = pos; b.rotation.y = rot * PI * 0.25
	b.cells = _cells_of(b, pos); b.lip = _lip_of(b, pos); _seat(b)
	buildings[uid] = b
	of_kind(d.kind).append(b); _awake.erase(d.kind)
	_counts[id] = count(id) + 1
	var g := _bc(pos.z) * BN + _bc(pos.x)
	if _grid[g] == null: _grid[g] = []
	_grid[g].append(b)
	if d.kind == "core": town_hall = b
	add_child(b)
	_make_body(b)
	visuals.dress(b, not _quiet)
	passives.added(b)
	_nav_add(b)
	return b

func _forget(b: Building) -> void:
	_nav_remove(b)
	b.dead = true
	buildings.erase(b.uid); _dirty.erase(b.uid); _breach_at.erase(b.uid); _struck_at.erase(b.uid); _dying.erase(b.uid)
	of_kind(b.data.kind).erase(b); _awake.erase(b.data.kind)
	_counts[b.data.id] = count(b.data.id) - 1
	var cell: Array = _grid[_bc(b.position.z) * BN + _bc(b.position.x)]
	cell.erase(b)
	if b == town_hall: town_hall = null
	if b.body: b.body.queue_free(); b.body = null
	passives.gone(b)

## The nav cells a building stands on. A wall that ends one cell short of the cliff closes that cell too: nobody squeezes by.
## A wall on the line closes the squares behind it, so whoever comes stops right at it. In front of it lies its lip.
static func _cells_of(b: Building, at: Vector3) -> PackedInt32Array: return _row_of(b, at + inward(at, b.rot) if is_wall(b.data) else at)
static func _lip_of(b: Building, at: Vector3) -> PackedInt32Array:
	var way := inward(at, b.rot) if is_wall(b.data) else Vector3.ZERO
	return _row_of(b, at - way) if way != Vector3.ZERO else PackedInt32Array()
static func _row_of(b: Building, at: Vector3) -> PackedInt32Array:
	var out := FlowField.rect_cells(at, Vector2(b.data.size.x, 2.0) if is_wall(b.data) else b.data.size, b.yaw())
	if not Terrain.canyon() or not is_wall(b.data): return out
	for c in out.duplicate():
		var way := 1 if FlowField.cell_pos(c).x > 0.0 else -1
		if Land.edge[c + way] == 1 or Land.edge[c + way * 2] == 0: continue
		if not out.has(c + way): out.append(c + way)
	return out

## Takes a building off the grid and the nav map, and puts it back somewhere else. It stays the same building.
func _lift(b: Building) -> void:
	_nav_remove(b)
	(_grid[_bc(b.position.z) * BN + _bc(b.position.x)] as Array).erase(b)
	removed.emit(b, false)
func _land(b: Building, at: Vector3) -> void:
	b.position = at; _seat(b)
	b.cells = _cells_of(b, at); b.lip = _lip_of(b, at)
	var g := _bc(at.z) * BN + _bc(at.x)
	if _grid[g] == null: _grid[g] = []
	_grid[g].append(b)
	_nav_add(b)
	built.emit(b)

func _set_level(b: Building, level: int) -> void:
	var r := b.ratio()
	_nav_remove(b)
	b.level = level
	b.hp = b.max_hp() * r
	_dirty[b.uid] = true
	_nav_add(b)
	_make_body(b)
	visuals.dress(b, not _quiet, true)
	passives.leveled(b)
	upgraded.emit(b)

## Recomputes everything that depends on the layout. Cheap enough to run on every change.
func _after_change() -> void:
	if _quiet: return
	# Rebuilt in time: the new relay holds that ground now.
	if not failing.is_empty(): failing = failing.filter(func(f: Dictionary) -> bool: return not of_kind("relay").any(func(r: Building) -> bool: return Vector2(r.position.x, r.position.z).distance_to(f.center) < 12.0))
	_update_power()
	passives.refresh()
	_update_border()

# ---------------------------------------------------------------- power

## A relay works like a pylon: machines run in the village and inside the circle of a standing relay, wherever that stands.
## When it falls, everything only it kept running goes dark until there is a relay again. These need nobody's power.
const FREE: Array[String] = ["wall", "gate", "hazard", "core", "siren", "relay", "dawn", "platform"]
static func thirsty(d: BuildingData) -> bool: return not d.kind in FREE and not d.preplaced and not mains
## Test benches measure single machines on an empty field: with this on, everything has power.
static var mains := false
var _fell: Building = null
var _dark := 0
## Power went off (or on) for these.
signal power_changed(list: Array[Building], on: bool)

static func power_radius(d: BuildingData) -> float: return float(d.p("power", d.p("border", 0.0)))
## The village's own ground, the part no relay has to hold.
func home(pos: Vector3) -> bool:
	if Terrain.canyon(): return pos.z >= home_line() - 0.01
	return town_hall != null and Vector2(pos.x - town_hall.position.x, pos.z - town_hall.position.z).length() <= hall_radius()
func home_line() -> float: return Terrain.FRONT - (hall_radius() - 28.0)
## The relays that would keep a machine here running.
func relays_at(pos: Vector3) -> Array[Building]:
	var out: Array[Building] = []
	for r in of_kind("relay"): if not r.dead and BuildPassives._flat(r.position, pos) <= power_radius(r.data): out.append(r)
	return out
## Metres a relay carries the front line past itself, or the radius of its ground in the round valley.
static func carry(d: BuildingData) -> float: return float(d.p("border", 14.0)) * (Land.push() if Terrain.canyon() else 1.0)
func powered_at(pos: Vector3) -> bool: return home(pos) or not relays_at(pos).is_empty()

func _update_power() -> void:
	var off: Array[Building] = []; var on: Array[Building] = []; _dark = 0
	if Terrain.canyon(): border.circles()
	for b: Building in buildings.values():
		var now := not thirsty(b.data) or powered_at(b.position)
		if now == b.powered: continue
		b.powered = now
		if now: on.append(b)
		else: off.append(b)
	if off.is_empty() and on.is_empty(): return
	_awake.clear(); _dark = off.size(); visuals.power(off, on)
	if not off.is_empty(): power_changed.emit(off, false)
	if not on.is_empty(): power_changed.emit(on, true)

## Walkable kinds have no body, except the Mega Grinder: its tunnel is open, its two sides are solid.
## Nearest ground to at where a person can stand: respawns, portals and fast travel end at fixed points,
## and players build on those.
func open_spot(at: Vector3) -> Vector3:
	for r in 24:
		for k in maxi(1, r * 6):
			var a := TAU * k / maxf(1.0, r * 6.0); var q := at + Vector3(cos(a), 0, sin(a)) * r
			if Terrain.inside(q.x, q.z, 1.0) and _room_at(q, r > 0): return _ground(q)
	return _ground(at)

## Where somebody gets back up: the nearest open ground around at that has no zombeans on it and no big one near it. It looks
## all over the base, then beside every relay, and with a base full of them it takes the emptiest place it has seen.
const QUIET := 7.0
func quiet_spot(at: Vector3) -> Vector3:
	var best := open_spot(at); var least := crowd_at(best); var r := 3.0
	if least == 0.0: return best
	while r <= 60.0:
		var n := maxi(8, int(r * 1.4))
		for k in n:
			var a := TAU * (k + 0.5 * fposmod(r, 2.0)) / n; var q := at + Vector3(cos(a), 0, sin(a)) * r
			if not Terrain.inside(q.x, q.z, 2.0) or border_distance(q) > -1.0 or not _room_at(q, true): continue
			var c := crowd_at(q)
			if c < least: least = c; best = _ground(q)
			if c == 0.0: return best
		r += 3.0
	for b in of_kind("relay"):
		var q := open_spot(b.position + Vector3(0, 0, b.data.size.y * 0.5 + 2.0)); var c := crowd_at(q)
		if c < least: least = c; best = q
	return best
## How bad it is to stand here: zombeans close by, the nearest ones count more, and every big one within reach of a blow.
func crowd_at(q: Vector3) -> float:
	var h := Game.horde; var out := 0.0
	if h == null: return out
	for i in h.in_radius(q, QUIET): out += 2.0 - Vector2(h.px[i] - q.x, h.pz[i] - q.z).length() / QUIET
	if Game.bosses:
		for b in Game.bosses.active:
			if BuildPassives._flat(b.global_position, q) < 24.0: out += 40.0
	return out

func _room_at(q: Vector3, strict: bool) -> bool:
	# The nav grid knows trees and rocks, but it is coarse, so the wanted spot itself is not held to it.
	if strict and Game.horde and Game.horde.nav and Game.horde.nav.block[FlowField.cell_of(q.x, q.z)] != 0: return false
	for b in in_radius(q, REACH + 0.6):
		if (_solid(b.data) or b.data.kind == "gate") and b.edge_distance(q) < 0.6: return false
	return true

static func _solid(d: BuildingData) -> bool: return not d.walkable or d.id == "mega_grinder"

func _make_body(b: Building) -> void:
	if not _solid(b.data): return
	if b.data.kind == "platform": _scaffold(b); return
	if is_wall(b.data): _loopholes(b); return
	var sides: Array[float] = [0.0]
	var size := Vector3(b.data.size.x, b.height() + 0.6, b.data.size.y)
	# A little inside the model, and never so wide that nobody fits between two that stand side by side. Walls leave no gap.
	if b.data.id != "mega_grinder": size.x = _slim(size.x, b.data.art.x); size.z = _slim(size.z, b.data.art.z)
	if b.data.id == "mega_grinder": sides = [-b.data.size.x * 0.375, b.data.size.x * 0.375]; size.x = b.data.size.x * 0.25
	var key := "%s_%d" % [b.data.id, b.level]
	if not _bodies.has(key):
		var s := BoxShape3D.new(); s.size = size
		_bodies[key] = s
	if b.body == null:
		b.body = StaticBody3D.new()
		b.body.collision_layer = LAYER_GATE if b.data.kind == "gate" else LAYER_BUILDING
		b.body.collision_mask = 0
		b.body.set_meta(&"uid", b.uid)
		for x in sides: b.body.add_child(CollisionShape3D.new())
		b.add_child(b.body)
	for i in sides.size():
		var c: CollisionShape3D = b.body.get_child(i)
		c.shape = _bodies[key]; c.position = Vector3(sides[i], b.height() * 0.5 - 0.3, 0)

## A wall has a gun port in front of each square: turrets fire through it, and so does everybody else. "port" in the data is
## [from, to, first level that has one] in meters; the models are cut the same way (ports() in tools/blender/buildings_a_kit.py).
const PORT := Vector2(0.36, 1.56)
func _loopholes(b: Building) -> void:
	if b.body == null:
		b.body = StaticBody3D.new(); b.body.collision_layer = LAYER_GATE if b.data.kind == "gate" else LAYER_BUILDING; b.body.collision_mask = 0; b.body.set_meta(&"uid", b.uid); b.add_child(b.body)
	for c in b.body.get_children(): b.body.remove_child(c); c.queue_free()
	var top := b.height(); var deep := b.data.size.y; var wide := b.data.size.x * 0.5
	var put := func(x0: float, x1: float, y0: float, y1: float) -> void:
		var size := Vector3(x1 - x0, y1 - y0, deep); var key := "wall_%s" % size
		if not _bodies.has(key): var s := BoxShape3D.new(); s.size = size; _bodies[key] = s
		var c := CollisionShape3D.new(); c.shape = _bodies[key]; c.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0); b.body.add_child(c)
	var port: Array = b.data.p("port", [0.0, 0.0, 99])
	if b.level < int(port[2]): put.call(-wide, wide, -0.6, top); return
	put.call(-wide, wide, -0.6, float(port[0]))
	for span: Vector2 in [Vector2(-wide, -PORT.y), Vector2(-PORT.x, PORT.x), Vector2(PORT.y, wide)]: put.call(span.x, span.y, float(port[0]), top)
	if float(port[1]) < top - 0.05: put.call(-wide, wide, float(port[1]), top)

## A platform is a deck on four legs, with a ladder on each side: you see, shoot and walk through below. The deck fills its whole
## field, so a row of them is one long deck.
func _scaffold(b: Building) -> void:
	if b.body: return
	b.body = StaticBody3D.new(); b.body.collision_layer = LAYER_BUILDING; b.body.collision_mask = 0; b.body.set_meta(&"uid", b.uid); var top := b.height(); var w := b.data.size.x
	var put := func(size: Vector3, at: Vector3) -> void:
		var key := "platform_%s" % size
		if not _bodies.has(key): var s := BoxShape3D.new(); s.size = size; _bodies[key] = s
		var c := CollisionShape3D.new(); c.shape = _bodies[key]; c.position = at; b.body.add_child(c)
	put.call(Vector3(w, 0.4, w), Vector3(0, top - 0.2, 0))
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]: put.call(Vector3(0.36, top, 0.36), Vector3(sx * 1.78, top * 0.5 - 0.3, sz * 1.78))
		put.call(Vector3(0.12, top, 0.8), Vector3(sx * (w * 0.5 - 0.08), top * 0.5 - 0.1, 0)); put.call(Vector3(0.8, top, 0.12), Vector3(0, top * 0.5 - 0.1, sx * (w * 0.5 - 0.08)))
	b.add_child(b.body)

static func _slim(w: float, art: float) -> float: return maxf(0.4, minf(w * art - 0.2, w - 0.84))

func _nav() -> FlowField: return Game.horde.nav if Game.horde else null

## How far away, in cells, everything seems on top of its real distance. A Satellite Siren calls from this much farther.
const DRAW := 30.0
const DRAW_WALL := 40.0
const LURE: Array[float] = [14.0, 7.0, 0.0]
func _nav_add(b: Building) -> void:
	var nav := _nav()
	if nav == null: return
	# Everything that stands draws them, the nearest first: whatever it is, it gets smashed. A wall counts as farther away than it
	# is, so an open way around it is still taken. The Siren cannot be broken, so nobody walks there for it.
	if b.blocks() and b.data.kind != "siren":
		nav.set_source(b.uid, b.cells, float(LURE[clampi(b.level - 1, 0, 2)]) if b.data.kind == "lure" else DRAW_WALL if b.data.kind in ["wall", "gate"] else DRAW)
	if b.data.walkable: for c in b.cells: nav.floors[c] = b.uid
	_beside(b)
	if b.data.kind == "hazard":
		nav.add_hazard(b.cells, float(b.data.lv("dps", b.level)), _slow_of(b))
		for c in b.cells: _traps[c] = b.uid; nav.tar[c] = 1 if b.data.raw.has("slows") else 0
	if b.data.raw.has("hush"): _add_hush(b, 1.0)
	if b.blocks():
		for c in b.cells:
			var o: PackedInt32Array = _occ.get(c, PackedInt32Array())
			o.append(b.uid); _occ[c] = o
		if not b.lip.is_empty(): _lips_change(b, true)
		_sync_cells(b.cells + b.lip)

## Marks the cells around it, or takes the marks away and lets the neighbors have theirs back. Not the Town Hall: whoever is after
## a player leaves it alone, so staying on your feet and drawing them off still saves the village.
func _beside(b: Building, on := true, refill := true) -> void:
	if not b.blocks() or b.data.kind in ["siren", "wall", "gate", "core"]: return
	var nav := _nav(); var n := FlowField.N; var lost := false
	for c in b.cells: for dz in range(-1, 2): for dx in range(-1, 2):
		var k: int = c + dz * n + dx
		if k < 0 or k >= n * n: continue
		if on:
			if nav.beside[k] == 0 and not _fenced(k, _spot_of(c)): nav.beside[k] = b.uid
		elif nav.beside[k] == b.uid: nav.beside[k] = 0; lost = true
	if not lost or not refill: return
	for uid: int in buildings:
		var o: Building = buildings[uid]
		if o != b and not o.dead and o.position.distance_squared_to(b.position) < 400.0: _beside(o)

func _nav_remove(b: Building) -> void:
	var nav := _nav()
	if nav == null: return
	if nav.sources.has(b.uid): nav.remove_source(b.uid)
	if b.data.walkable: for c in b.cells: if nav.floors[c] == b.uid: nav.floors[c] = 0
	_beside(b, false)
	if b.data.kind == "hazard":
		nav.add_hazard(b.cells, -float(b.data.lv("dps", b.level)), -_slow_of(b))
		for c in b.cells: if _traps.get(c, 0) == b.uid: _traps.erase(c); nav.tar[c] = 0
	if b.data.raw.has("hush"): _add_hush(b, -1.0)
	if b.blocks():
		for c in b.cells:
			var o: PackedInt32Array = _occ.get(c, PackedInt32Array())
			var i := o.find(b.uid)
			if i >= 0: o.remove_at(i)
			if o.is_empty(): _occ.erase(c)
			else: _occ[c] = o
		if not b.lip.is_empty(): _lips_change(b, false)
		_sync_cells(b.cells + b.lip)

## In front of a wall: cell -> {uid: which side the wall is on}. Going through costs the time to chew it, and who stands there
## stops at it (FlowField.lip) and cannot reach what is behind it.
var _lips := {}
func _lips_change(b: Building, on: bool) -> void:
	var nav := _nav(); var way := inward(b.position, b.rot); var bit := 1 if way.z > 0.0 else 2 if way.z < 0.0 else 4 if way.x > 0.0 else 8
	for c in b.lip:
		var here: Dictionary = _lips.get_or_add(c, {})
		if on: here[b.uid] = bit
		else: here.erase(b.uid)
		var all := 0
		for u: int in here: all |= int(here[u])
		nav.lip[c] = all
		if here.is_empty(): _lips.erase(c)
	# What stands behind it is out of reach now, or within reach again.
	for o in in_radius(b.position, 7.0): if o != b and not o.dead and not is_wall(o.data): _beside(o, false, false); _beside(o)
static func _spot_of(c: int) -> Vector3: var q := FlowField.cell_pos(c); return Vector3(q.x, 0, q.y)
## Is there a wall between somebody in this cell and that spot?
func _fenced(c: int, at: Vector3) -> bool:
	var bits := _nav().lip[c]
	if bits == 0: return false
	var q := FlowField.cell_pos(c)
	return (bits & 1 and at.z > q.y + 1.0) or (bits & 2 and at.z < q.y - 1.0) or (bits & 4 and at.x > q.x + 1.0) or (bits & 8 and at.x < q.x - 1.0)

static func _slow_of(b: Building) -> float: return float(b.data.lv("slows", b.level, b.data.p("slow", 0.0)))

## "hush" is the whole detour, in cells, that crossing the quiet zone should feel like.
func _add_hush(b: Building, sgn: float) -> void:
	const R := 7.0
	var per: float = float(b.data.p("hush")) / R * [1.0, 1.5, 2.0][clampi(b.level - 1, 0, 2)] * sgn
	var zone := FlowField.disc(b.position, R)
	for c in zone:
		var v: float = _hush.get(c, 0.0) + per
		if v < 0.01: _hush.erase(c)
		else: _hush[c] = v
	_sync_cells(zone)

## Hush zones add only their own share, so rocks and trees inside them keep their cost.
func _sync_cells(list: PackedInt32Array) -> void:
	var nav := _nav()
	for c in list:
		var who := 0; var chew := 0.0; var leap := 0
		for u: int in _occ.get(c, PackedInt32Array()):
			var b := buildings[u]
			if b.chew() > chew: chew = b.chew(); who = u; leap = 1 if b.leapable() else 0
		# A wall on the line in front goes first. Its own cost lies on the lip, and nobody leaps into a tower.
		for u: int in _occ.get(c, PackedInt32Array()):
			var b := buildings[u]
			if b.lip.is_empty(): continue
			who = u; leap = 1 if b.leapable() and _occ[c].size() == 1 else 0; chew = 0.0
			for v: int in _occ[c]: if buildings[v].lip.is_empty(): chew = maxf(chew, buildings[v].chew())
			break
		var want: float = chew + _hush.get(c, 0.0)
		for u: int in _lips.get(c, {}): want += buildings[u].chew()
		# Building here removed the scenery for good, so its cost goes too.
		if who != 0 or nav.block[c] != 0: nav.extra[c] = want
		else: nav.extra[c] = maxf(0.0, nav.extra[c] + want - _put.get(c, 0.0))
		if want > 0.0: _put[c] = want
		else: _put.erase(c)
		nav.block[c] = who; nav.leap[c] = leap
	nav.dirty = true

## The hall holds the first line. Each relay standing on it, or just ahead, carries it further north.
func _update_border() -> void:
	if not Terrain.canyon(): _update_bubbles(); return
	# The land is what the flags say. A relay powers it, it wins none.
	var line := maxf(Game.objectives.land_line() if Game.objectives else Terrain.FRONT, Terrain.FRONT_MAX)
	for b in of_kind("relay"): b.connected = true
	border.circles()
	var ends := Terrain.yard_at(line); var box := Rect2(minf(-47.0, ends.x), line, maxf(47.0, ends.y) - minf(-47.0, ends.x), Terrain.YARD_BACK - line)
	if box == _yard and _yard_done: return
	_yard = box; _yard_done = true
	var nav := _nav()
	if nav:
		nav.border.fill(0)
		for z in range(int((line + FlowField.HALF) * 0.5), int((Terrain.YARD_BACK + FlowField.HALF) * 0.5)):
			var y := Terrain.yard_at(z * 2.0 - FlowField.HALF + 1.0)
			for x in range(int((FlowField.HALF + y.x) * 0.5), int((FlowField.HALF + y.y) * 0.5) + 1): nav.border[z * FlowField.N + x] = 1
	border.rebuild()
	border_changed.emit()
	if Game.objectives: Game.objectives.overrun.call_deferred()
var _yard_done := false
## Relays that fell a moment ago: {uid, z or center, border, until}. Their ground holds until then, so there is time to rebuild one.
var failing: Array[Dictionary] = []
## Seconds that takes. Tests that want the line to fall at once set it to 0.
var grace := 300.0

## Meters a relay built here would move the edge of the round base out on this side. In the canyon only flags do that.
func push_of(d: BuildingData, pos: Vector3) -> float:
	var r := carry(d)
	return 0.0 if Terrain.canyon() else maxf(0.0, border_distance(pos + outward(pos) * r))

## The hall's circle and one for every relay.
func _update_bubbles() -> void:
	var all: Array[Dictionary] = []
	if town_hall: all.append({"center": Vector2(town_hall.position.x, town_hall.position.z), "radius": hall_radius(), "uid": town_hall.uid})
	var rest: Array[Building] = of_kind("relay").duplicate()
	# Every relay counts, wherever it stands: no chain back to the hall.
	for b in rest: b.connected = true; all.append({"center": Vector2(b.position.x, b.position.z), "radius": float(b.data.p("border", 28.0)), "uid": b.uid})
	for f in failing: all.append({"center": f.center, "radius": f.border, "uid": f.uid})
	if all == _bubbles: return
	_bubbles = all
	_yard = Rect2(Vector2(all[0].center), Vector2.ZERO) if not all.is_empty() else Rect2()
	for u in all: _yard = _yard.merge(Rect2(u.center - Vector2.ONE * u.radius, Vector2.ONE * u.radius * 2.0))
	var nav := _nav()
	if nav:
		nav.border.fill(0)
		for u in _bubbles:
			for c in FlowField.disc(Vector3(u.center.x, 0, u.center.y), u.radius): nav.border[c] = 1
	border.rebuild()
	border_changed.emit()

