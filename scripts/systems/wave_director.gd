class_name WaveDirector extends Node
## Turns siren volume and mix into marching columns out of the Dread Gate, drives Spitters, triggers mini-bosses.
## Host only: clients receive zombies through the horde sync and orbs through ev_orbs.
##
## The unit of account is the spawn point: a Shambler costs 1, an Apex 6. One zombie is one kill, always.
## CURVE gives kills per second for the mix a sensible player runs at that volume; other
## mixes trade bodies for money. Balance it with tools/sim/curve.tscn.
signal front_opened(bearing: float, lure: bool)
## A surge peaked: good moment for music and shouting.
signal surge

const CURVE: Array[Vector2] = [Vector2(0, 0.25), Vector2(10, 0.6), Vector2(20, 1.3), Vector2(30, 2.2), Vector2(50, 4.0),
	Vector2(80, 7.0), Vector2(100, 9.3), Vector2(120, 13.5), Vector2(160, 23.0), Vector2(200, 36.0), Vector2(240, 54.0),
	Vector2(270, 76.0), Vector2(300, 102.0), Vector2(350, 145.0), Vector2(400, 183.0), Vector2(450, 213.0), Vector2(500, 236.0),
	Vector2(600, 270.0), Vector2(700, 300.0), Vector2(900, 345.0), Vector2(1200, 360.0)]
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
## Most bodies alive at once: enough for the whole walk from the portal, which is run at 150% at its start and walked at its end. About a third above what a coping defense ever sees, so when a base
## stops coping the siege levels off instead of growing until nothing could save it.
const LIVE: Array[Vector2] = [Vector2(0, 14), Vector2(10, 30), Vector2(50, 170), Vector2(100, 330), Vector2(120, 440), Vector2(180, 900), Vector2(240, 1800), Vector2(300, 2900), Vector2(350, 4000), Vector2(450, 5600), Vector2(500, 6500), Vector2(600, 7300), Vector2(900, 7400)]
## Zombies step out behind the veil line, between these two depths.
static var SPAWN_NEAR: float:
	get: return Terrain.DREAD - 7.0
static var SPAWN_FAR: float:
	get: return Terrain.GATE_Z + 2.0
## In the canyon nobody walks down from the portals while they still hold land: everyone climbs out of the ground on the nearest
## of it, all the way across from cliff to cliff. Taking a zone, or pushing the line with a relay, pushes them back too. The
## portals open once the last flag is down. Only bosses always come from there.
## Metres between the village line and the first of them, and how deep the strip is.
const LAND_GAP := 18.0
const LAND_DEEP := 16.0
## Coins per kill by Siren level, like RingDirector.PAY.
const LANE_PAY := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
## The most bodies a mix of tough zombies may cost. Weak mixes never bring extra bodies: they are safety, not speed.
const TOUGH_COST := 0.9
## After First Light the gates answer, louder each time (kills for a full run, scaled by the goal): more zombies, and faster ones.
const RISE_AT: Array[int] = [450_000, 600_000, 750_000, 900_000]
const RISE := 0.13
const RISE_PACE := 0.06
const LANE := Terrain.HALF_W - 8.0
## The dial at its very end: every portal pours, nobody waits for a turn, the lulls are short, and there are this many more of
## them, under way and at once.
const FLOOD := 1.4
const FLOOD_ALIVE := 1.6
const FLOOD_LULL := 0.4
const PLAYER_GAP := 22.0
const ORB_MAX := 160
const VAR_LEAPER := 1; const VAR_SPITTER := 2; const VAR_SAPPER := 3; const VAR_HERALD := 4

## Columns. Each: {x, dx, w, t, life, ph, acc, lure}
var fronts: Array[Dictionary] = []
## Where the strip begins that they climb out of, on every machine. -INF on the round map: there it lies all around the base.
var land_z := -INF
## Current surge factor, averages 1.
var tide := 1.0
## Volume the horde is really answering, and the loudest it has answered this run (both without Overdrive).
var heard := 0.0
var known := 0.0
## The tipping point: spawn points are multiplied by this. 1 until the Dawn Engine lights. Without it the
## valley tops out near 350 kills a second, however loud the dial and whatever stands beside the Siren.
var flood := 1.0
var _now := 0.0
## The dial stands at its end and the valley has heard it.
var full := false
var _look_t := 0.0
var _told_flood := 0.0
var _pinned := 0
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

## Its own dice: the same seed sends the same columns, whatever sparks and sounds roll meanwhile.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = hash([GameState.run_seed, GameState.kills])
	GameState.kills_milestone.connect(_on_milestone)
	_orb_mm = MultiMesh.new(); _orb_mm.transform_format = MultiMesh.TRANSFORM_3D
	if ModelLib.has_model("props/acid_orb"): _orb_mm.mesh = ModelLib.mesh("props/acid_orb")
	else:
		var s := SphereMesh.new(); s.radius = 0.4; s.height = 0.8; s.radial_segments = 12; s.rings = 6; _orb_mm.mesh = s
	_orb_mm.instance_count = ORB_MAX; _orb_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _orb_mm
	mi.custom_aabb = Land.box(-20, 120)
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

## Spawn points per second for this mix.
static func points_per_second(v: float, level: int, mix: PackedInt32Array) -> float: return kills_per_second(v, level, mix) * mean_cost(mix)

## Average kills per second walking in, before anybody shoots.
## A taller tower calls a little better at the same volume.
static func kills_per_second(v: float, level: int, mix: PackedInt32Array) -> float:
	if v <= 0.0: return 0.0
	return curve(CURVE, v) * clampf(curve(TYPICAL, v) / mean_cost(mix), TOUGH_COST, 1.0) * (1.0 + 0.02 * (level - 1))

static func live_cap(v: float) -> int: return int(curve(LIVE, v))

## What the tower calls right now, averaged over lulls and surges.
func spawn_rate() -> float:
	var s := Game.siren
	if s == null or s.relaxed or s.dead or s.effective() <= 0.0: return 0.0
	return kills_per_second(heard if heard > 0.0 else float(s.volume), s.level, SeedTwist.crowd(s.mix)) * s.call_mult() * (1.0 + _lure_bonus()) * flood * supply()

## Share of the curve that this map sends, times the late answer of the gates.
func supply() -> float: return (FLOOD if full else 1.0) * share_of_map() * Land.crowd() * (1.0 + RISE * risen()) * crew() * Boons.mult(&"supply")
## More players, more zombies and so more coins. Tougher ones too, see coop_hp and GameState.fists().
const CREW: Array[float] = [1.0, 1.35, 1.7, 2.0]
static func crew() -> float: return CREW[clampi(Net.player_count() - 1, 0, 3)]
const LIVE_MAX := 7400
func share_of_map() -> float: return 1.0
## Share of LIVE this map needs: where they are born nearer, fewer are under way.
func live_share() -> float: return 1.0

## How many times the gates have answered: 0 until the Dawn Engine burns.
func risen() -> int:
	if Game.dawn == null or not Game.dawn.lit: return 0
	var n := 0
	for k in RISE_AT: if GameState.kills >= GameState.mile(k): n += 1
	return n
## Walking speed that goes with it.
func pace() -> float: return 1.0 + RISE_PACE * risen()
var _told_rise := -1
func _announce_rise() -> void:
	var n := risen()
	if n == _told_rise: return
	if _told_rise >= 0 and n > _told_rise and GameState.phase == GameState.Phase.PLAYING:
		if Game.hud: Game.hud.banner(["", "THE GATES ANSWER", "THEY KEEP COMING", "THE VALLEY EMPTIES", "LAST CALL"][n], "More of them, and faster", Color("#e8423a"), "horn")
		Audio.play(&"horde_howl")
	_told_rise = n

## The emergency stop: the horde loses heart, and needs its slow time to come back to where it was.
func scatter() -> void: known *= 0.5; heard = 0.0

func _lure_share() -> float:
	var sum := 0.0
	for l in _lures: sum += l.density
	return minf(sum, 0.75)
func _lure_bonus() -> float: return minf(_lure_share() * 0.4, 0.3)

# ---------------------------------------------------------------- ticking

func _physics_process(dt: float) -> void:
	_fly_orbs(dt); _hiss(dt); _announce_rise(); land_z = _land_line()
	if not Net.is_host() or Game.horde == null or Game.siren == null: return
	_lure_t -= dt
	if _lure_t <= 0.0: _lure_t = 1.0; _read_lures()
	_drive_spitters(dt)
	var dial := _listen(float(Game.siren.volume), dt); var v := dial * Game.siren.call_mult(); _now = v
	var was := full; full = dial > 0.0 and not Game.siren.dead and Game.siren.volume >= Game.siren.cap() and dial >= Game.siren.cap() * 0.98
	if full and not was and GameState.run_time >= _told_flood: _told_flood = GameState.run_time + 90.0; Net.broadcast(&"director", &"ev_flood", [])
	var on := v > 0.0 and GameState.phase == GameState.Phase.PLAYING and not Game.siren.dead
	if on and not _was_on: _open_night(v)
	_was_on = on
	if not on: fronts.clear(); return
	_advance_fronts(dt, v)
	_emit(dt, dial, v)

## Turning down works at once. Turning up past anything heard before builds over seconds, so
## a greedy step is felt coming instead of arriving as a wall. What comes on top of the dial (Overdrive, a player near the
## portal) hits at once and is gone at once.
func _listen(v: float, dt: float) -> float:
	if v <= 0.0 or Game.siren.dead: heard = 0.0; return 0.0
	if v <= heard: heard = v
	else:
		heard = maxf(heard, minf(v, 30.0))
		heard = minf(v, heard + dt * (WAKE_KNOWN if heard < known else maxf(WAKE, heard * WAKE_SHARE)))
	known = maxf(known, heard)
	return heard

## Dial just left zero: something must happen while the player is still looking at the horn.
func _open_night(_v: float) -> void:
	_tide_t = 0.0; _bank = 0.0; _opening = 0.35; _owed.fill(0.0)
	fronts.clear()

func _advance_fronts(dt: float, v: float) -> void:
	_tide_t += dt
	# Two beating sines: long swells with an uneven rhythm, mean 1. Loud sirens never let up as much.
	var deep := lerpf(0.62, 0.38, clampf(v / 500.0, 0.0, 1.0)); var period := lerpf(46.0, 30.0, clampf(v / 500.0, 0.0, 1.0))
	if full: deep *= FLOOD_LULL
	tide = 1.0 + deep * sin(_tide_t * TAU / period) + deep * 0.4 * sin(_tide_t * TAU / (period * 0.37) + 1.0)
	var high := tide > 1.0 + deep * 0.9
	if high and not _was_surge: surge.emit()
	_was_surge = high
	var want := 1 if v < 60 else 2 if v < 120 else 3 if v < 240 else 4 if v < 350 else 5 if v < 500 else 7
	# More gates and burrows, more of them open at once.
	want += Land.step() * (0 if v < 60 else 1 if v < 240 else 2)
	if full:
		# There may be a hundred burrows: looking twice a second will do.
		_look_t -= dt
		if _look_t <= 0.0: _look_t = 0.5; _pinned = _all_open()
		want = _pinned
	else:
		_look_t = 0.0
		for f in fronts: if f.get("pin", false): f.pin = false; f.life = f.t + rng.randf_range(4.0, 16.0)
	for f in fronts: f.t += dt; _drift(f, dt)
	fronts = fronts.filter(func(f): return f.t < f.life and (f.lure < 0 or f.lure < _lures.size()))
	var free := 0
	for f in fronts:
		if f.lure < 0: free += 1
	while free < want: _open_front(v, -1); free += 1
	for l in _lures.size():
		if not fronts.any(func(f): return f.lure == l): _open_front(v, l)

## Every portal has a front of its own that stays. How many fronts that takes; on the round map it is as many as fit around it.
func _all_open() -> int:
	for x in Terrain.GATES:
		var shut: bool = Game.objectives != null and Game.objectives.shut_gate(x); var mine := false
		for f in fronts:
			if f.get("pin", false) and is_equal_approx(f.gate, x):
				mine = true
				if shut: f.life = 0.0
		if mine or shut: continue
		fronts.append({"x": x, "gate": x, "pin": true, "dx": 0.0, "w": minf(9.0, Land.gate_step * 0.4), "t": 0.0, "life": INF, "ph": rng.randf() * TAU, "acc": 0.0, "lure": -1})
		front_opened.emit(atan2(x, Terrain.GATE_Z), false)
	return 0

func _open_front(v: float, lure: int) -> void:
	var loud := clampf(v / 450.0, 0.0, 1.0)
	var x := _free_lane()
	if lure >= 0: x = clampf(_lures[lure].pos.x, -LANE, LANE)
	fronts.append({"x": x, "dx": rng.randf_range(-1, 1) * lerpf(0.4, 1.4, loud) * (0.2 if lure >= 0 else 1.0), "w": rng.randf_range(3.0, 6.0) + 6.0 * loud,
		"t": 0.0, "life": rng.randf_range(18.0, 34.0), "ph": rng.randf() * TAU, "acc": 0.0, "lure": lure})
	front_opened.emit(atan2(x, Terrain.GATE_Z), lure >= 0)

## Prefer a gate away from columns already marching.
func _free_lane() -> float:
	var best := 0.0; var score := -INF
	for k in 8:
		var x: float = Terrain.GATES[rng.randi() % Terrain.GATES.size()] + rng.randf_range(-11, 11); var s := rng.randf() * 12.0; var nearest := 60.0
		for f in fronts: nearest = minf(nearest, absf(x - f.x))
		if Game.objectives and Game.objectives.shut_gate(x): nearest -= 200.0  # Somebody plugged a crater there.
		if s + nearest > score: score = s + nearest; best = x
	return clampf(best, -LANE, LANE)

## `dial` picks the place on the curve, `v` is how loud it feels with everything on top.
func _emit(dt: float, dial: float, v: float) -> void:
	var h := Game.horde; var level := Game.siren.level; var mix := SeedTwist.crowd(Game.siren.mix)
	if h.capacity_left() < 64: return
	var more := Game.siren.call_mult()
	# A stampede may crowd the valley: half as many again, or it would drown in its own first ranks.
	var limit := mini(LIVE_MAX, int(live_cap(dial) * live_share() * Land.alive() * more * crew() * (FLOOD_ALIVE if full else 1.0) * (1.5 if stampeding() and _tense() else 1.0)))
	var gate := clampf((limit - h.alive_count) / (limit * 0.12), 0.0, 1.0)
	var kps := kills_per_second(dial, level, mix) * more * (1.0 + _lure_bonus()) * flood * supply()
	var points := points_per_second(dial, level, mix) * more * (1.0 + _lure_bonus()) * flood * supply() * stampede() * tide * gate * dt
	if _opening > 0.0:
		_opening -= dt
		if _opening <= 0.0 and not fronts.is_empty(): _lead_in(fronts[0]); fronts[0].acc += maxf(1.0, kps * 1.6)
	var total := 0.0; var share := _lure_share()
	for f in fronts:
		if f.lure < 0: total += _swell(f) * stampede_share(f)
	for f in fronts:
		if f.lure >= 0: f.acc += points * share * float(_lures[f.lure].density) / maxf(_raw_density(), 0.01)
		else: f.acc += points * (1.0 - share) * _swell(f) * stampede_share(f) / total
	var cost := mean_cost(mix)
	# Clumps, not drizzle: bank until a whole rank can step out together.
	var rank := clampf(kps * 0.55 / maxf(1.0, fronts.size() * 0.5), 1.0, 36.0)
	for f in fronts:
		if f.acc >= rank * cost * (0.7 + 0.6 * fposmod(f.ph * 7.0, 1.0)): _rank(f, v, mix)

func _land_line() -> float:
	if not Terrain.canyon(): return -INF
	var line := Game.build.front() if Game.build else Terrain.FRONT; var held := Game.objectives.held_line() if Game.objectives else -INF
	# With all four zones taken only the portals are left.
	return SPAWN_NEAR if held == -INF else maxf(SPAWN_NEAR + 0.1, minf(held, line - LAND_GAP))
## Do they still hold land to climb out of? If not they come through the portals.
func on_land() -> bool: return land_z > SPAWN_NEAR
## Where column f comes up, as in _line_up().
func _land_up(f: Dictionary) -> Transform2D: return Transform2D(Vector2.RIGHT, Vector2.UP, Vector2(f.x + rng.randfn(0.0, 0.5) * f.w, land_z - rng.randf() * 5.0))

## A spot on their nearest land, k from 0 at the west cliff to 1 at the east one. Not in a lane somebody has plugged.
func _somewhere(k: float) -> Vector2:
	var wide := Terrain.HALF_W - 3.0; var x := (k * 2.0 - 1.0) * wide
	for n in 4:
		if Game.objectives == null or not Game.objectives.shut_gate(x): break
		x = rng.randf_range(-wide, wide)
	return Vector2(x, land_z - rng.randf() * LAND_DEEP)

func _raw_density() -> float:
	var s := 0.0
	for l in _lures: s += l.density
	return s
## Fronts take turns being the dangerous one.
func _swell(f: Dictionary) -> float: return 1.0 if full else 0.25 + maxf(0.0, sin(f.t * 0.32 + f.ph)) * 1.5

## One rank of zombies, shoulder to shoulder, facing home.
func _rank(f: Dictionary, v: float, mix: PackedInt32Array) -> void:
	var h := Game.horde
	f.ph = fposmod(f.ph + 0.37, TAU)
	var land := on_land(); var line := _land_up(f) if land else _line_up(f)
	# Only a stampede and whoever follows a Satellite Siren keep to a column, everybody else comes up anywhere from cliff to cliff.
	var strewn: bool = land and f.lure < 0 and not (stampeding() and f.get("rush", -1.0) == _stamp_id); var from := rng.randf()
	# Each rank is led by the tier that is most behind its share, so ranks have character and the mix still adds up.
	var lead := -1
	for t in 5:
		if mix[t] > 0 and (lead < 0 or _owed[t] > _owed[lead]): lead = t
	var n := 0; var width := 0
	while f.acc > 0.0 and n < 60:
		var t := lead if rng.randf() < 0.65 else _roll_tier(mix)
		# Not enough left for this one: wait for the next rank.
		if COST[t] > f.acc + 0.5 and (n > 0 or f.acc < COST[t] * 0.99): break
		width = mini(14, 4 + int(v / 40.0))
		var col := (n % width) - width * 0.5; @warning_ignore("integer_division")
		var row := n / width
		var q := line * Vector2(col * 1.9 + rng.randf_range(-0.6, 0.6), row * 2.2 + rng.randf() * 1.2)
		if strewn: q = _somewhere(fposmod(from + n * 0.618034, 1.0))
		var s := _settle(q)
		if s == Vector2.INF: break
		var ring := _ring_at(s, v)
		var id := h.spawn(t, s.x, s.y, _roll_variant(t, v, ring))
		if id < 0: break
		if h.variant[id] == VAR_SPITTER: _spitters[id] = GameState.run_time + rng.randf_range(0.5, 2.0)
		f.acc -= COST[t]; n += 1
		for k in 5: _owed[k] += mix[k] * 0.01
		_owed[t] -= 1.0
		spawned_bodies += 1

func _roll_tier(mix: PackedInt32Array) -> int:
	var x := rng.randi() % 100
	for t in 5:
		x -= mix[t]
		if x < 0: return t
	return 0

# The four things RingDirector does differently, besides placement.
func _drift(f: Dictionary, dt: float) -> void: f.x = clampf(f.x + f.dx * dt, -LANE, LANE)
## The first rank of a night should arrive soon.
func _lead_in(_f: Dictionary) -> void: pass
## Where a rank forms up: x runs along the rank, y away from home.
func _line_up(f: Dictionary) -> Transform2D: return Transform2D(Vector2.RIGHT, Vector2.UP, Vector2(f.x + rng.randfn(0.0, 0.5) * f.w, rng.randf_range(SPAWN_NEAR - 9.0, SPAWN_NEAR)))
func _ring_at(_s: Vector2, v: float) -> int: return night_ring(v)
## Everyone comes from the same gate now, so the volume alone decides how strange the crowd gets.
static func night_ring(v: float) -> int: return 1 if v < 60.0 else 2 if v < 180.0 else 3 if v < 300.0 else 4
## Variants need a loud night.
static func variant_allowed(kind: int, v: float, ring: int) -> bool:
	return ring >= int(DB.variants[kind].ring) and v >= 100.0
## A special is special because there are few: counted by heads on the field, not by share of the stream.
## One Herald per front, a dozen Spitters. Sap-Bomb Carriers only come as an announced squad (see _squads).
func special_cap(kind: int) -> int:
	if kind == VAR_HERALD: return clampi(fronts.size(), 1, 7)
	var n := int(DB.variants[kind].get("most", 1000))
	return n + (n / 3) * (Net.player_count() - 1) if kind == VAR_SPITTER else n
func _roll_variant(t: int, v: float, ring: int) -> int:
	var x := rng.randf()
	for k in range(1, DB.variants.size()):
		var d: Dictionary = DB.variants[k]
		if int(d.tier) != t or k == VAR_SAPPER or not variant_allowed(k, v, ring): continue
		if Game.horde.var_counts[k] >= special_cap(k): continue
		x -= float(d.chance)
		if x < 0.0: return k
	return 0

# ---------------------------------------------------------------- placement

func valid_spawn(x: float, z: float) -> bool:
	if on_land():
		if z > land_z + 0.5 or z < land_z - LAND_DEEP - 14.0 or not Terrain.inside(x, z, 3.0): return false
	elif z > SPAWN_NEAR + 1.0: return false
	elif absf(x) > Terrain.HALF_W - 3.0 or z < SPAWN_FAR: return false
	var nav := Game.horde.nav; var c := FlowField.cell_of(x, z)
	if nav.block[c] != 0 or (nav.version > 0 and nav.dist[c] >= FlowField.FAR): return false
	for p: Node3D in Game.players.values():
		if is_instance_valid(p) and Vector2(p.global_position.x - x, p.global_position.z - z).length() < PLAYER_GAP: return false
	return true

## Slide a candidate toward the gate, then to another lane, until it is legal.
func _settle(q: Vector2) -> Vector2:
	if on_land():
		# A little further up, then somewhere else along the strip. Never the portals.
		q.y = clampf(q.y, land_z - LAND_DEEP, land_z)
		for k in 24:
			if valid_spawn(q.x, q.y): return q
			q.y -= 3.0
			if k % 4 == 3: q = _somewhere(rng.randf())
		return Vector2.INF
	q.x = clampf(q.x, -Terrain.HALF_W + 4.0, Terrain.HALF_W - 4.0); q.y = clampf(q.y, SPAWN_FAR + 1.0, SPAWN_NEAR)
	for k in 14:
		if valid_spawn(q.x, q.y): return q
		q.y -= 3.0
		if q.y < SPAWN_FAR: q.y = SPAWN_NEAR - rng.randf() * 6.0; q.x = rng.randf_range(-LANE, LANE)
	return Vector2.INF

## Big ones always march out of the middle gate.
func pick_site(_want := 0.0) -> Vector3:
	var x := 0.0; var z := Terrain.DREAD - 12.0
	return Vector3(x, Game.terrain.height_at(x, z) if Game.terrain else 0.0, z)

## Escorts and crawlers: a boss's own, so the Siren does not hurry them (HordeManager.bossed). Returns the ids. Not limited to legal wave sites, but never in cliffs or walls.
func spawn_group(center: Vector3, r: float, n: int, t: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if Game.horde == null or not Net.is_host(): return out
	for k in n:
		if Game.horde.capacity_left() < 32: break
		var a := rng.randf() * TAU; var d := r * sqrt(rng.randf_range(0.25, 1.0))
		var x := center.x + cos(a) * d; var z := center.z + sin(a) * d
		if not Terrain.inside(x, z, 2.0) or Game.horde.nav.block[FlowField.cell_of(x, z)] != 0: continue
		Game.horde.owned = true; out.append(Game.horde.spawn(t, x, z)); Game.horde.owned = false
	return out

func _read_lures() -> void:
	_lures.clear()
	if Game.build == null: return
	if Game.build.has_method(&"lures"):
		for l: Dictionary in Game.build.call(&"lures"):
			_lures.append({"pos": l.get("pos", l.get("position", Vector3.ZERO)), "density": float(l.get("density", 0.25))})
	else:
		for b in Game.build.working("lure"): _lures.append({"pos": b.global_position, "density": float(b.data.lv("density", b.level, 0.25))})

# ---------------------------------------------------------------- stampedes and squads (host)

## Every third time the tide peaks on a loud night, everything comes down one road for a while, called ahead,
## and then the valley catches its breath.
const STAMPEDE_AT := 160.0
const STAMPEDE_EVERY := 3
const STAMPEDE_CALL := 5.0
const STAMPEDE_TIME := 15.0
const STAMPEDE_LULL := 12.0
const STAMPEDE_FLOOD := 2.5
const STAMPEDE_REST := 0.3
## Until First Light they grow with the tower, by Siren level: how much comes, and how long the valley is quiet afterwards.
## A base that shrugs off the steady flow has to be ready on every side. With the engine burning they are fun, not fear.
const STAMPEDE_GROWS: Array[float] = [2.5, 2.5, 4.0, 5.5, 6.5, 6.5]
const STAMPEDE_QUIET: Array[float] = [12.0, 12.0, 20.0, 26.0, 28.0, 28.0]
func _tense() -> bool: return Game.siren != null and not (Game.dawn and Game.dawn.lit)
func stampede_flood() -> float: return STAMPEDE_GROWS[clampi(Game.siren.level - 1, 0, 5)] if _tense() else STAMPEDE_FLOOD
func stampede_lull() -> float: return STAMPEDE_QUIET[clampi(Game.siren.level - 1, 0, 5)] if _tense() else STAMPEDE_LULL
func stampeding() -> bool: return _stamp_t >= STAMPEDE_CALL and _stamp_t < STAMPEDE_CALL + STAMPEDE_TIME
var _peaks := 0
## Seconds since it was called; below zero there is none.
var _stamp_t := -1.0
var _stamp_id := -1.0
var _squad_t := 30.0

## Factor on the supply of spawn points right now. 1 on an ordinary night.
func stampede() -> float:
	if _stamp_t < STAMPEDE_CALL: return 1.0
	return stampede_flood() if stampeding() else STAMPEDE_REST
## Factor on one front's share of them: nearly everything goes down the chosen one.
func stampede_share(f: Dictionary) -> float:
	if _stamp_t < STAMPEDE_CALL or _stamp_t >= STAMPEDE_CALL + STAMPEDE_TIME: return 1.0
	return (3.0 if full else 8.0) if f.get("rush", -1.0) == _stamp_id else 0.6 if full else 0.1

func _on_peak() -> void:
	if not Net.is_host() or _now < STAMPEDE_AT or _stamp_t >= 0.0: return
	_peaks += 1
	if _peaks % STAMPEDE_EVERY == 0: call_stampede()
func call_stampede() -> void:
	var best := {}
	for f in fronts:
		if f.lure < 0 and (best.is_empty() or f.life - f.t > best.life - best.t): best = f
	if best.is_empty(): return
	_stamp_t = 0.0; _stamp_id = GameState.run_time; best.rush = _stamp_id
	best.life = maxf(best.life, best.t + STAMPEDE_CALL + STAMPEDE_TIME + 2.0)
	Net.broadcast(&"director", &"ev_stampede", [_bearing(best)])
func _bearing(f: Dictionary) -> float: return f.a if f.has("a") else atan2(f.x, Terrain.GATE_Z)
func ev_stampede(bearing: float) -> void:
	Audio.play(&"horde_howl", 4.0, 0.8); Audio.play(&"herald_horn", 4.0)
	if Game.hud: Game.hud.banner("STAMPEDE", "They all come down one road" if Game.siren.level < 3 or not _tense() else "A big one, and all down one road", Color("#e8423a"), "horn")
	front_opened.emit(bearing, false)

func ev_flood() -> void:
	Audio.play(&"horde_howl", 3.0, 0.9)
	if Game.hud: Game.hud.banner("THEY COME UP EVERYWHERE" if on_land() else "EVERY %s IS OPEN" % ("PORTAL" if Terrain.canyon() else "BURROW"), "Turn the Siren down a notch to slow them", Color("#e8423a"), "horn")

func _events(dt: float) -> void:
	if Game.bosses and Game.bosses.fighting(): return
	if not surge.is_connected(_on_peak): surge.connect(_on_peak)
	if _stamp_t >= 0.0:
		_stamp_t += dt
		if _stamp_t > STAMPEDE_CALL + STAMPEDE_TIME + stampede_lull(): _stamp_t = -1.0
	if fronts.is_empty() or Game.horde.relaxed: return
	_squad_t -= dt
	if _squad_t <= 0.0: _squads()

## Three to eight Sap-Bomb Carriers together, every 40 to 24 seconds, and everybody hears them coming.
func _squads() -> void:
	var v := _now; var h := Game.horde; var loud := clampf((v - 180.0) / 520.0, 0.0, 1.0); _squad_t = 3.0
	if v < 100.0 or Game.siren.mix[2] <= 0 or _stamp_t >= 0.0: return
	var f: Dictionary = fronts[rng.randi() % fronts.size()]; var want := roundi(lerpf(3.0, 8.0, loud)); var n := 0; var line := _land_up(f) if on_land() else _line_up(f)
	for k in want:
		for step in 6:
			var s := _settle(line * Vector2((k - want * 0.5) * 2.2, step * 12.0))
			if s == Vector2.INF or not variant_allowed(VAR_SAPPER, v, _ring_at(s, v)): continue
			if h.spawn(2, s.x, s.y, VAR_SAPPER) >= 0: n += 1; f.acc -= COST[2]; _owed[2] -= 1.0; spawned_bodies += 1
			break
	if n == 0: return
	_squad_t = lerpf(40.0, 24.0, loud)
	Net.broadcast(&"director", &"ev_squad", [n])
func ev_squad(n: int) -> void:
	Audio.play(&"mine_arm", 2.0, 0.8)
	if Game.hud: Game.hud.toast("%d Sap-Bomb Carriers on their way. Shoot them in the crowd!" % n, Color("#ff9a3c"))

# ---------------------------------------------------------------- Spitters

## A Spitter that sees a player within reach stops and lobs at their feet, further up at one who thinks a ledge is safe.
const LOB_R := 2.2
const LOB_FLIGHT := 1.0
const PUDDLE_TIME := 4.0
var _puddles: Array[Dictionary] = []
func _lob_target(h: HordeManager, id: int, d: Dictionary, wall: Vector2) -> Vector3:
	var best := Vector3.INF; var bd := INF
	for who in h.hunted:
		if not is_instance_valid(who): continue
		var p := who.global_position; var far := Vector2(p.x - h.px[id], p.z - h.pz[id]).length()
		var up := p.y - h.nav.height[FlowField.cell_of(p.x, p.z)] > 2.3
		if far > float(d.range) * (1.45 if up else 1.0) or far >= bd: continue
		if not up and wall != Vector2.INF and far > wall.distance_to(Vector2(h.px[id], h.pz[id])): continue
		best = p; bd = far
	return best
func ev_lobs(from: PackedVector3Array, to: PackedVector3Array) -> void:
	for i in from.size():
		if _orbs.size() >= ORB_MAX: break
		_orbs.append({"a": from[i], "b": to[i], "t": 0.0, "d": LOB_FLIGHT, "lob": true})
		GroundWarn.disc(self, to[i], LOB_R, LOB_FLIGHT, Color("#a8f04a"))
	if not from.is_empty(): Audio.play_at(&"spitter", from[0], 2.0, rng.randf_range(0.9, 1.1))
func _splash(o: Dictionary) -> void:
	_puddles.append({"p": o.b, "t": PUDDLE_TIME, "bite": 0.5, "fx": 0.0})
	if Net.is_host() and Game.horde: _wet(o.b, float(DB.variants[VAR_SPITTER].get("lob_damage", 25.0)), &"hit")
func _wet(at: Vector3, amount: float, how: StringName) -> void:
	for who in Game.horde.hunted:
		if is_instance_valid(who) and Vector2(who.global_position.x - at.x, who.global_position.z - at.z).length() < LOB_R and absf(who.global_position.y - at.y) < 2.0: who.take_damage(amount, how, at)
func _dry(dt: float) -> void:
	for k in range(_puddles.size() - 1, -1, -1):
		var o := _puddles[k]; o.t -= dt; o.bite -= dt; o.fx -= dt
		if o.t <= 0.0: _puddles.remove_at(k); continue
		if o.fx <= 0.0 and Game.fx: o.fx = Game.fx.ground_fx(o.p, LOB_R, "acid")
		if o.bite <= 0.0:
			o.bite = 0.5
			if Net.is_host() and Game.horde: _wet(o.p, float(DB.variants[VAR_SPITTER].get("puddle_damage", 5.0)), &"contact")

## Hold a Spitter about 18m from the first building on its path and lob acid.
func _drive_spitters(dt: float) -> void:
	_events(dt)
	_spit_t -= dt
	if _spit_t > 0.0 or _spitters.is_empty(): return
	_spit_t = 0.2
	var h := Game.horde; var from := PackedVector3Array(); var to := PackedVector3Array(); var mouths := PackedVector3Array(); var feet := PackedVector3Array()
	var d: Dictionary = DB.variants[VAR_SPITTER]
	for id: int in _spitters.keys():
		if h.live[id] == 0 or h.variant[id] != VAR_SPITTER: _spitters.erase(id); continue
		if not h.awake(id) or h.halted(id): continue
		var hit := _facing(h, h.px[id], h.pz[id], float(d.range)); var prey := _lob_target(h, id, d, hit)
		if hit == Vector2.INF and prey == Vector3.INF: continue
		h.stun_t[id] = 0.45
		if GameState.run_time < _spitters[id]: continue
		_spitters[id] = GameState.run_time + float(d.cooldown) * rng.randf_range(0.85, 1.2)
		if prey != Vector3.INF: mouths.append(Vector3(h.px[id], h.py[id] + 1.7, h.pz[id])); feet.append(prey)
		elif _orbs.size() + from.size() < ORB_MAX:
			from.append(Vector3(h.px[id], h.py[id] + 1.7, h.pz[id]))
			to.append(Vector3(hit.x + rng.randf_range(-1, 1), h.nav.height[FlowField.cell_of(hit.x, hit.y)] + 0.8, hit.y + rng.randf_range(-1, 1)))
	if not from.is_empty(): Net.broadcast(&"director", &"ev_orbs", [from, to])
	if not mouths.is_empty(): Net.broadcast(&"director", &"ev_lobs", [mouths, feet])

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
	if Game.player and not h.relaxed and h.var_counts[VAR_SAPPER] > 0:
		var p := Game.player.global_position
		for i: int in h.special:
			if h.variant[i] != VAR_SAPPER or h.live[i] == 0: continue
			var d := (h.px[i] - p.x) * (h.px[i] - p.x) + (h.pz[i] - p.z) * (h.pz[i] - p.z)
			if d < bd: bd = d; best = i
	if best >= 0: Audio.loop_start(&"sapper_fuse", &"sapper_fuse", h.pos_of(best)); _fuse_on = true
	elif _fuse_on: Audio.loop_stop(&"sapper_fuse"); _fuse_on = false

func ev_orbs(from: PackedVector3Array, to: PackedVector3Array) -> void:
	for i in from.size():
		if _orbs.size() >= ORB_MAX: break
		_orbs.append({"a": from[i], "b": to[i], "t": 0.0, "d": 0.7 + from[i].distance_to(to[i]) * 0.035})
	if not from.is_empty(): Audio.play_at(&"spitter", from[0], -4.0, rng.randf_range(0.9, 1.1))

func _fly_orbs(dt: float) -> void:
	_dry(dt)
	var i := 0; var dmg: float = DB.variants[VAR_SPITTER].orb_damage
	while i < _orbs.size():
		var o := _orbs[i]; o.t += dt
		if o.t < o.d: i += 1; continue
		_orbs[i] = _orbs[-1]; _orbs.pop_back()
		if Game.fx: Game.fx.explosion(o.b, 2.2, &"acid")
		Audio.play_at(&"spit_land", o.b)
		if o.has("lob"): _splash(o); continue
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

const SAVED: Array[String] = ["fronts", "tide", "spawned_bodies", "heard", "known", "flood", "_now", "_tide_t", "_was_surge", "_owed", "_opening", "_bank", "_lures", "_lure_t", "_spitters", "_orbs", "_was_on", "_puddles", "_peaks", "_stamp_t", "_stamp_id", "_squad_t",
	"_min_r", "_bin", "_first"]  # These three are RingDirector's.
func save_state() -> Dictionary: return RunSave.pick(self, SAVED)
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

# ---------------------------------------------------------------- milestones

## Only in suites that do not ring: there the boss comes with its milestone.
func _on_milestone(_kills: int) -> void:
	if not Net.is_host() or Game.bosses == null or GameState._gated: return
	Game.bosses.milestone(GameState._next_ms - 1)
