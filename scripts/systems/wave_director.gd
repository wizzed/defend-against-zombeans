class_name WaveDirector extends Node
## Turns siren volume and mix into marching columns out of the Dread Gate, drives Spitters, triggers mini-bosses.
## Host only: clients receive zombies through the horde sync and orbs through ev_orbs.
##
## The unit of account is the spawn point: a Shambler costs 1 per kill it is worth, an Apex 3.
## CURVE gives kills per second for the mix a sensible player runs at that volume; other
## mixes trade bodies for money. Balance it with tools/sim/curve.tscn.
signal front_opened(bearing: float, lure: bool)
## A surge peaked: good moment for music and shouting.
signal surge

const CURVE: Array[Vector2] = [Vector2(0, 0.25), Vector2(10, 0.6), Vector2(20, 1.3), Vector2(30, 2.2), Vector2(50, 4.0),
	Vector2(80, 7.0), Vector2(100, 9.3), Vector2(120, 13.5), Vector2(160, 23.0), Vector2(200, 36.0), Vector2(240, 54.0),
	Vector2(270, 76.0), Vector2(300, 102.0), Vector2(350, 145.0), Vector2(400, 183.0), Vector2(450, 213.0), Vector2(500, 236.0),
	Vector2(600, 266.0), Vector2(700, 284.0), Vector2(900, 296.0), Vector2(1200, 300.0)]
## Spawn points per kill by tier. HP climbs faster than this and coins climb too:
## $8, $21, $47, $85, $117 per point, so bravery always pays.
const COST: Array[float] = [1.0, 1.15, 1.6, 2.6, 6.0]
## Mean cost of the mix a sensible player runs at each volume. Dividing by it calibrates CURVE.
const TYPICAL: Array[Vector2] = [Vector2(0, 1.0), Vector2(100, 1.015), Vector2(200, 1.12), Vector2(300, 1.5), Vector2(450, 1.95), Vector2(900, 1.98)]
## The valley needs time to wake to a volume it has never heard: points per second into new
## territory (or this share of the current volume, whichever is more). Known volumes return fast.
const WAKE := 1.2
const WAKE_SHARE := 0.008
const WAKE_KNOWN := 30.0
## Most bodies alive at once. About a third above what a coping defense ever sees, so when a base
## stops coping the siege levels off instead of growing until nothing could save it.
const LIVE: Array[Vector2] = [Vector2(0, 14), Vector2(10, 24), Vector2(50, 105), Vector2(100, 200), Vector2(180, 480), Vector2(240, 950), Vector2(300, 1600), Vector2(350, 2100), Vector2(500, 3200), Vector2(700, 4300), Vector2(900, 4700)]
const PACK_VOLUME := 250.0
const SMALL_PACKS: Array[int] = [5]
const MID_PACKS: Array[int] = [5, 5, 10]
const BIG_PACKS: Array[int] = [5, 5, 10, 10, 25]
const HUGE_PACKS: Array[int] = [10, 10, 25, 25]
## Seconds a body usually lives between spawning and the kill-box.
const LIFE := 27.0
## Zombies step out behind the veil line, between these two depths.
const SPAWN_NEAR := Terrain.DREAD - 7.0
const SPAWN_FAR := Terrain.GATE_Z + 2.0
const LANE := Terrain.HALF_W - 8.0
const PLAYER_GAP := 22.0
const ORB_MAX := 160
const VAR_LEAPER := 1; const VAR_SPITTER := 2; const VAR_SAPPER := 3; const VAR_HERALD := 4

## Columns. Each: {x, dx, w, t, life, ph, acc, lure}
var fronts: Array[Dictionary] = []
## Current surge factor, averages 1.
var tide := 1.0
var spawned_kills := 0
## Volume the horde is really answering, and the loudest it has answered this run (both without Overdrive).
var heard := 0.0
var known := 0.0
## The tipping point: spawn points are multiplied by this. 1 until the Dawn Engine lights. Without it the
## valley tops out near 350 kills a second, however loud the dial and whatever stands beside the Siren.
var flood := 1.0
var _now := 0.0
var spawned_bodies := 0
var _tide_t := 0.0
var _was_surge := false
var _owed := PackedFloat32Array([0, 0, 0, 0, 0])
var _opening := 0.0
var _bank := 0.0
var _lures: Array[Dictionary] = []
var _lure_t := 0.0
## Spitter id -> run time of the next shot.
var _spitters := {}
var _spit_t := 0.0
var _fuse_t := 0.0
var _fuse_on := false
var _orbs: Array[Dictionary] = []
var _orb_mm: MultiMesh
var _was_on := false

func _enter_tree() -> void: Game.director = self
func _exit_tree() -> void:
	if _fuse_on: Audio.loop_stop(&"sapper_fuse")
	if Game.director == self: Game.director = null

func _ready() -> void:
	GameState.kills_milestone.connect(_on_milestone)
	_orb_mm = MultiMesh.new(); _orb_mm.transform_format = MultiMesh.TRANSFORM_3D
	if ModelLib.has_model("props/acid_orb"): _orb_mm.mesh = ModelLib.mesh("props/acid_orb")
	else:
		var s := SphereMesh.new(); s.radius = 0.4; s.height = 0.8; s.radial_segments = 12; s.rings = 6; _orb_mm.mesh = s
	_orb_mm.instance_count = ORB_MAX; _orb_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _orb_mm
	mi.custom_aabb = AABB(Vector3(-260, -20, -260), Vector3(520, 120, 520))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#b6ff3a"); m.emission_enabled = true; m.emission = Color("#8fe01f"); m.emission_energy_multiplier = 1.8
	mi.material_override = m
	add_child(mi)

# ---------------------------------------------------------------- the curve

static func curve(table: Array[Vector2], x: float) -> float:
	if x <= table[0].x: return table[0].y
	for i in range(1, table.size()):
		if x <= table[i].x: return lerpf(table[i - 1].y, table[i].y, (x - table[i - 1].x) / (table[i].x - table[i - 1].x))
	return table[-1].y

static func mean_cost(mix: PackedInt32Array) -> float:
	var c := 0.0
	for t in 5: c += COST[t] * mix[t] * 0.01
	return maxf(c, 0.01)

## Spawn points per second. A taller tower calls a little better at the same volume.
static func points_per_second(v: float, level: int) -> float:
	if v <= 0.0: return 0.0
	return curve(CURVE, v) * curve(TYPICAL, v) * (1.0 + 0.02 * (level - 1))

## Average kills per second walking in, before anybody shoots.
static func kills_per_second(v: float, level: int, mix: PackedInt32Array) -> float:
	return points_per_second(v, level) / mean_cost(mix)

static func live_cap(v: float) -> int: return int(curve(LIVE, v))

## Average kills per body needed to keep the crowd drawable.
static func mean_pack(v: float, kps: float, alive := 0) -> float:
	if v < PACK_VOLUME: return 1.0
	var limit := live_cap(v)
	var bodies := limit * 0.95 / LIFE
	var crowd := clampf((alive - limit * 0.7) / (limit * 0.3), 0.0, 1.0)
	return clampf(maxf(kps / bodies, 1.35) * (1.0 + crowd), 1.0, 22.0)

## What the tower calls right now, averaged over lulls and surges.
func spawn_rate() -> float:
	var s := Game.siren
	if s == null or s.relaxed or s.dead or s.effective() <= 0.0: return 0.0
	return kills_per_second(_now if _now > 0.0 else s.effective(), s.level, s.mix) * (1.0 + _lure_bonus()) * flood * supply()

## Share of the curve that this map sends.
func supply() -> float: return 1.0

func _lure_share() -> float:
	var sum := 0.0
	for l in _lures: sum += l.density
	return minf(sum, 0.75)
func _lure_bonus() -> float: return minf(_lure_share() * 0.4, 0.3)

# ---------------------------------------------------------------- ticking

func _physics_process(dt: float) -> void:
	_fly_orbs(dt); _hiss(dt)
	if not Net.is_host() or Game.horde == null or Game.siren == null: return
	_lure_t -= dt
	if _lure_t <= 0.0: _lure_t = 1.0; _read_lures()
	_drive_spitters(dt)
	var v := Game.siren.effective()
	v = _listen(v, dt); _now = v
	var on := GameState.phase == GameState.Phase.PLAYING and v > 0.0 and not Game.siren.dead
	if on and not _was_on: _open_night(v)
	_was_on = on
	if not on: fronts.clear(); return
	_advance_fronts(dt, v)
	_emit(dt, v)

## Turning down works at once. Turning up past anything heard before builds over seconds, so
## a greedy step is felt coming instead of arriving as a wall. Overdrive hits immediately.
func _listen(v: float, dt: float) -> float:
	if v <= 0.0 or Game.siren.dead: heard = 0.0; return 0.0
	var s := Game.siren; var boost := float(DB.siren.overdrive.boost) if s.overdrive > 0.0 else 0.0
	var calm := v * s.volume / maxf(1.0, s.volume + boost)
	if calm <= heard: heard = calm
	else:
		heard = maxf(heard, minf(calm, 30.0))
		heard = minf(calm, heard + dt * (WAKE_KNOWN if heard < known else maxf(WAKE, heard * WAKE_SHARE)))
	known = maxf(known, heard)
	return heard + v - calm

## Dial just left zero: something must happen while the player is still looking at the horn.
func _open_night(_v: float) -> void:
	_tide_t = 0.0; _bank = 0.0; _opening = 0.35; _owed.fill(0.0)
	fronts.clear()

func _advance_fronts(dt: float, v: float) -> void:
	_tide_t += dt
	# Two beating sines: long swells with an uneven rhythm, mean 1. Loud sirens never let up as much.
	var deep := lerpf(0.62, 0.38, clampf(v / 500.0, 0.0, 1.0)); var period := lerpf(46.0, 30.0, clampf(v / 500.0, 0.0, 1.0))
	tide = 1.0 + deep * sin(_tide_t * TAU / period) + deep * 0.4 * sin(_tide_t * TAU / (period * 0.37) + 1.0)
	var high := tide > 1.0 + deep * 0.9
	if high and not _was_surge: surge.emit()
	_was_surge = high
	var want := 1 if v < 60 else 2 if v < 120 else 3 if v < 240 else 4 if v < 350 else 5 if v < 500 else 7
	for f in fronts: f.t += dt; _drift(f, dt)
	fronts = fronts.filter(func(f): return f.t < f.life and (f.lure < 0 or f.lure < _lures.size()))
	var free := 0
	for f in fronts:
		if f.lure < 0: free += 1
	while free < want: _open_front(v, -1); free += 1
	for l in _lures.size():
		if not fronts.any(func(f): return f.lure == l): _open_front(v, l)

func _open_front(v: float, lure: int) -> void:
	var loud := clampf(v / 450.0, 0.0, 1.0)
	var x := _free_lane()
	if lure >= 0: x = clampf(_lures[lure].pos.x, -LANE, LANE)
	fronts.append({"x": x, "dx": randf_range(-1, 1) * lerpf(0.4, 1.4, loud) * (0.2 if lure >= 0 else 1.0), "w": randf_range(3.0, 6.0) + 6.0 * loud,
		"t": 0.0, "life": randf_range(18.0, 34.0), "ph": randf() * TAU, "acc": 0.0, "lure": lure})
	front_opened.emit(atan2(x, Terrain.GATE_Z), lure >= 0)

## Prefer a gate away from columns already marching.
func _free_lane() -> float:
	var best := 0.0; var score := -INF
	for k in 8:
		var x: float = Terrain.GATES[randi() % Terrain.GATES.size()] + randf_range(-11, 11); var s := randf() * 12.0; var nearest := 60.0
		for f in fronts: nearest = minf(nearest, absf(x - f.x))
		if s + nearest > score: score = s + nearest; best = x
	return clampf(best, -LANE, LANE)

func _emit(dt: float, v: float) -> void:
	var h := Game.horde; var level := Game.siren.level; var mix := Game.siren.mix
	if h.capacity_left() < 64: return
	var limit := 7400 if GameState.strict_bodies else live_cap(v)
	var gate := clampf((limit - h.alive_count) / (limit * 0.12), 0.0, 1.0)
	var kps := kills_per_second(v, level, mix) * (1.0 + _lure_bonus()) * flood * supply()
	var points := points_per_second(v, level) * (1.0 + _lure_bonus()) * flood * supply() * tide * gate * dt
	if _opening > 0.0:
		_opening -= dt
		if _opening <= 0.0 and not fronts.is_empty(): _lead_in(fronts[0]); fronts[0].acc += maxf(1.0, kps * 1.6)
	var total := 0.0; var share := _lure_share()
	for f in fronts:
		if f.lure < 0: total += _swell(f)
	for f in fronts:
		if f.lure >= 0: f.acc += points * share * float(_lures[f.lure].density) / maxf(_raw_density(), 0.01)
		else: f.acc += points * (1.0 - share) * _swell(f) / total
	var pack_mean := 1.0 if GameState.strict_bodies else mean_pack(v, kps, h.alive_count)
	var cost := mean_cost(mix)
	# Clumps, not drizzle: bank until a whole rank can step out together.
	var rank := clampf(kps / pack_mean * 0.55 / maxf(1.0, fronts.size() * 0.5), 1.0, 36.0)
	for f in fronts:
		if f.acc >= rank * pack_mean * cost * (0.7 + 0.6 * fposmod(f.ph * 7.0, 1.0)): _rank(f, v, mix, pack_mean)

func _raw_density() -> float:
	var s := 0.0
	for l in _lures: s += l.density
	return s
## Fronts take turns being the dangerous one.
func _swell(f: Dictionary) -> float: return 0.25 + maxf(0.0, sin(f.t * 0.32 + f.ph)) * 1.5

## One rank of zombies, shoulder to shoulder, facing home.
func _rank(f: Dictionary, v: float, mix: PackedInt32Array, pack_mean: float) -> void:
	var h := Game.horde
	f.ph = fposmod(f.ph + 0.37, TAU)
	var line := _line_up(f)
	# Each rank is led by the tier that is most behind its share, so ranks have character and the mix still adds up.
	var lead := -1
	for t in 5:
		if mix[t] > 0 and (lead < 0 or _owed[t] > _owed[lead]): lead = t
	var n := 0; var width := 0
	while f.acc > 0.0 and n < 60:
		var t := lead if randf() < 0.65 else _roll_tier(mix)
		var p := 1 if pack_mean <= 1.0 else _roll_pack(pack_mean, v, t)
		if COST[t] * p > f.acc + 0.5:
			# Not enough left for this one: smaller pack, or wait for the next rank.
			if p > 1 and f.acc >= COST[t]: p = 1
			elif n > 0 or f.acc < COST[t] * 0.99: break
		width = mini(14, 4 + int(v / 40.0))
		var col := (n % width) - width * 0.5; @warning_ignore("integer_division")
		var row := n / width
		var q := line * Vector2(col * 1.9 + randf_range(-0.6, 0.6), row * 2.2 + randf() * 1.2)
		var s := _settle(q)
		if s == Vector2.INF: break
		var ring := _ring_at(s, v)
		var id := h.spawn(t, s.x, s.y, _roll_variant(t, v, ring), p)
		if id < 0: break
		if h.variant[id] == VAR_SPITTER: _spitters[id] = GameState.run_time + randf_range(0.5, 2.0)
		f.acc -= COST[t] * p; n += 1
		for k in 5: _owed[k] += mix[k] * 0.01 * p
		_owed[t] -= p
		spawned_kills += p; spawned_bodies += 1

func _roll_tier(mix: PackedInt32Array) -> int:
	var x := randi() % 100
	for t in 5:
		x -= mix[t]
		if x < 0: return t
	return 0

## Packs of 1, 5, 10 and 25 averaging near `mean`. Giants never come in 25s.
static func _roll_pack(mean: float, v: float, t: int) -> int:
	var big := SMALL_PACKS if v < 330.0 else MID_PACKS if v < 430.0 else BIG_PACKS if mean < 9.0 else HUGE_PACKS
	var avg := 0.0
	for b in big: avg += b
	avg /= big.size()
	if randf() >= clampf((mean - 1.0) / maxf(avg - 1.0, 0.1), 0.0, 0.96): return 1
	return mini(big[randi() % big.size()], [25, 25, 25, 10, 5][t])

# The four things RingDirector does differently, besides placement.
func _drift(f: Dictionary, dt: float) -> void: f.x = clampf(f.x + f.dx * dt, -LANE, LANE)
## The first rank of a night should arrive soon.
func _lead_in(_f: Dictionary) -> void: pass
## Where a rank forms up: x runs along the rank, y away from home.
func _line_up(f: Dictionary) -> Transform2D: return Transform2D(Vector2.RIGHT, Vector2.UP, Vector2(f.x + randfn(0.0, 0.5) * f.w, randf_range(SPAWN_NEAR - 9.0, SPAWN_NEAR)))
func _ring_at(_s: Vector2, v: float) -> int: return night_ring(v)
## Everyone comes from the same gate now, so the volume alone decides how strange the crowd gets.
static func night_ring(v: float) -> int: return 1 if v < 60.0 else 2 if v < 180.0 else 3 if v < 300.0 else 4
## Variants need a loud night.
static func variant_allowed(kind: int, v: float, ring: int) -> bool:
	return ring >= int(DB.variants[kind].ring) and v >= 100.0
static func _roll_variant(t: int, v: float, ring: int) -> int:
	var x := randf()
	for k in range(1, DB.variants.size()):
		var d: Dictionary = DB.variants[k]
		if int(d.tier) != t or not variant_allowed(k, v, ring): continue
		x -= float(d.chance)
		if x < 0.0: return k
	return 0

# ---------------------------------------------------------------- placement

func valid_spawn(x: float, z: float) -> bool:
	if absf(x) > Terrain.HALF_W - 3.0 or z > SPAWN_NEAR + 1.0 or z < SPAWN_FAR: return false
	var nav := Game.horde.nav; var c := FlowField.cell_of(x, z)
	if nav.block[c] != 0 or (nav.version > 0 and nav.dist[c] >= FlowField.FAR): return false
	for p: Node3D in Game.players.values():
		if is_instance_valid(p) and Vector2(p.global_position.x - x, p.global_position.z - z).length() < PLAYER_GAP: return false
	return true

## Slide a candidate toward the gate, then to another lane, until it is legal.
func _settle(q: Vector2) -> Vector2:
	q.x = clampf(q.x, -Terrain.HALF_W + 4.0, Terrain.HALF_W - 4.0); q.y = clampf(q.y, SPAWN_FAR + 1.0, SPAWN_NEAR)
	for k in 14:
		if valid_spawn(q.x, q.y): return q
		q.y -= 3.0
		if q.y < SPAWN_FAR: q.y = SPAWN_NEAR - randf() * 6.0; q.x = randf_range(-LANE, LANE)
	return Vector2.INF

## Big ones march out of the gate like everybody else.
func pick_site(_want := 0.0) -> Vector3:
	var x := _free_lane(); var z := Terrain.DREAD - 12.0
	return Vector3(x, Game.terrain.height_at(x, z) if Game.terrain else 0.0, z)

## Escorts and crawlers. Returns the ids. Not limited to legal wave sites, but never in cliffs or walls.
func spawn_group(center: Vector3, r: float, n: int, t: int, pack_value := 1) -> PackedInt32Array:
	var out := PackedInt32Array()
	if Game.horde == null or not Net.is_host(): return out
	for k in n:
		if Game.horde.capacity_left() < 32: break
		var a := randf() * TAU; var d := r * sqrt(randf_range(0.25, 1.0))
		var x := center.x + cos(a) * d; var z := center.z + sin(a) * d
		if not Terrain.inside(x, z, 2.0) or Game.horde.nav.block[FlowField.cell_of(x, z)] != 0: continue
		out.append(Game.horde.spawn(t, x, z, 0, pack_value))
	return out

func _read_lures() -> void:
	_lures.clear()
	if Game.build == null: return
	if Game.build.has_method(&"lures"):
		for l: Dictionary in Game.build.call(&"lures"):
			_lures.append({"pos": l.get("pos", l.get("position", Vector3.ZERO)), "density": float(l.get("density", 0.25))})
	else:
		for b in Game.build.of_kind("lure"): _lures.append({"pos": b.global_position, "density": float(b.data.lv("density", b.level, 0.25))})

# ---------------------------------------------------------------- Spitters

## Hold a Spitter about 18m from the first building on its path and lob acid.
func _drive_spitters(dt: float) -> void:
	_spit_t -= dt
	if _spit_t > 0.0 or _spitters.is_empty(): return
	_spit_t = 0.2
	var h := Game.horde; var from := PackedVector3Array(); var to := PackedVector3Array()
	var d: Dictionary = DB.variants[VAR_SPITTER]
	for id: int in _spitters.keys():
		if h.live[id] == 0 or h.variant[id] != VAR_SPITTER: _spitters.erase(id); continue
		if h.relaxed: continue
		var hit := _facing(h, h.px[id], h.pz[id], float(d.range))
		if hit == Vector2.INF: continue
		h.stun_t[id] = 0.45
		if GameState.run_time < _spitters[id]: continue
		_spitters[id] = GameState.run_time + float(d.cooldown) * randf_range(0.85, 1.2)
		if _orbs.size() + from.size() < ORB_MAX:
			from.append(Vector3(h.px[id], h.py[id] + 1.7, h.pz[id]))
			to.append(Vector3(hit.x + randf_range(-1, 1), h.nav.height[FlowField.cell_of(hit.x, hit.y)] + 0.8, hit.y + randf_range(-1, 1)))
	if not from.is_empty(): Net.broadcast(&"director", &"ev_orbs", [from, to])

## Walk the flow field ahead; the first blocked cell is what this zombie is coming for.
static func _facing(h: HordeManager, x: float, z: float, reach: float) -> Vector2:
	var nav := h.nav
	for k in int(reach / 1.6):
		var c := FlowField.cell_of(x, z)
		if nav.block[c] > 0: return Vector2(x, z)
		x += nav.dirx[c] * 1.6; z += nav.dirz[c] * 1.6
	return Vector2.INF

## The nearest lit Sap-Bomb Carrier fizzes. Local on every machine: a warning, not a rule.
func _hiss(dt: float) -> void:
	_fuse_t -= dt
	if _fuse_t > 0.0 or Game.horde == null: return
	_fuse_t = 0.2
	var h := Game.horde; var best := -1; var bd := 35.0 * 35.0
	if Game.player and not h.relaxed:
		var p := Game.player.global_position
		for i in h.lists[2]:
			if h.variant[i] != VAR_SAPPER or h.live[i] == 0: continue
			var d := (h.px[i] - p.x) * (h.px[i] - p.x) + (h.pz[i] - p.z) * (h.pz[i] - p.z)
			if d < bd: bd = d; best = i
	if best >= 0: Audio.loop_start(&"sapper_fuse", &"sapper_fuse", h.pos_of(best)); _fuse_on = true
	elif _fuse_on: Audio.loop_stop(&"sapper_fuse"); _fuse_on = false

func ev_orbs(from: PackedVector3Array, to: PackedVector3Array) -> void:
	for i in from.size():
		if _orbs.size() >= ORB_MAX: break
		_orbs.append({"a": from[i], "b": to[i], "t": 0.0, "d": 0.7 + from[i].distance_to(to[i]) * 0.035})
	if not from.is_empty(): Audio.play_at(&"spitter", from[0], -4.0, randf_range(0.9, 1.1))

func _fly_orbs(dt: float) -> void:
	var i := 0; var dmg: float = DB.variants[VAR_SPITTER].orb_damage
	while i < _orbs.size():
		var o := _orbs[i]; o.t += dt
		if o.t < o.d: i += 1; continue
		_orbs[i] = _orbs[-1]; _orbs.pop_back()
		if Game.fx: Game.fx.explosion(o.b, 2.2, &"acid")
		Audio.play_at(&"spit_land", o.b)
		if Net.is_host():
			if Game.build: Game.build.damage_area(o.b, 2.2, dmg, &"acid")
			if Game.horde: Game.horde.hurt_attractors(o.b, 2.2, dmg * 0.4)

func _process(_dt: float) -> void:
	_orb_mm.visible_instance_count = _orbs.size()
	for i in _orbs.size():
		var o := _orbs[i]; var u: float = o.t / o.d
		var p: Vector3 = (o.a as Vector3).lerp(o.b, u); p.y += sin(u * PI) * 5.5
		var w := 1.0 + 0.16 * sin(o.t * 24.0)
		_orb_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, 2.0 - w, w)), p))

# ---------------------------------------------------------------- saving (see run_save.gd)

const SAVED: Array[String] = ["fronts", "tide", "spawned_kills", "spawned_bodies", "heard", "known", "flood", "_now", "_tide_t", "_was_surge", "_owed", "_opening", "_bank", "_lures", "_lure_t", "_spitters", "_orbs", "_was_on",
	"_min_r", "_bin", "_first"]  # These three are RingDirector's.
func save_state() -> Dictionary: return RunSave.pick(self, SAVED)
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

# ---------------------------------------------------------------- milestones

func _on_milestone(kills: int) -> void:
	if not Net.is_host() or Game.bosses == null: return
	Game.bosses.milestone(kills / float(maxi(1, GameState.goal)))
