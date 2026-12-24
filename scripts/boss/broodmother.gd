class_name AcidBroodmother extends BigEnemy
## Hugs one wall of the canyon and floods that side with T1 crawlers, then sits down in spitting range and lobs acid
## until somebody deals with her, every other time at the nearest player. Her throat swells before every spit: hit it and she chokes on it.
const SIEGE := 26.0
const REACH := 40.0
const BROOD_MAX := 140
## Come this near and she empties herself over you: a slice of ground to get out of.
const SPRAY_R := 18.0
const SPRAY_HALF := 0.5
const SPRAY_EVERY := 8.0
## From this many kills on she spits three at a time, with room between them.
const TRIPLE_AT := 60000
const SIDE := 33.0
const GOO := Color("#b6ff3a")

var _brood := {}
var _hatch_t := 3.0
var _spit_t := 5.0
## {pos, t, node}. Every machine draws them, the host burns with them.
var _pools: Array[Dictionary] = []
var _shots: Array[Dictionary] = []
var _pool_t := 0.0
## -1 west, 1 east. Host only.
var _side := 0.0
var _gulp := false
var _drip := 0.0
## Every other spit is for a player.
var _turn := false
var _spray_t := 4.0

func _init() -> void:
	kind = "broodmother"; display_name = "Acid Broodmother"
	max_hp = 14000.0; height = 7.5; radius = 3.4; base_speed = 2.6; grit = 44.0; player_grit = 100.0
	loot = {"pay": 1.0, "cor": 20, "hrt": 2}

func _setup() -> void:
	weak_point("Eyes", 2.0, Color("#b6ff3a"), true, 0.0, 0.7)
	# The egg sacs on her back are soft too, for anyone brave enough to walk around her.
	weak_point("Sacs", 1.5, Color("#b6ff3a"), true, 0.0, 0.0, false)
	soft_spot("Throat", "Head", Vector3(0, -0.45, -1.15), 0.95, 2.0, Color("#ff5fb8"))
	_side = 1.0 if uid % 2 == 0 else -1.0  # Everybody enters in the middle: every machine, and a loaded game, must pick the same lane.

## Named empty in the art, or a sensible guess.
func _spot(n: String, guess: Vector3) -> Vector3:
	var e := model.find_child(n, true, false) as Node3D
	return e.global_position if e else guess

func _goal() -> Building:
	if Game.build == null: return null
	if Terrain.canyon():
		var near: Building = Game.build.nearest(global_position, 60.0, func(x: Building) -> bool: return not x.data.walkable and x.data.kind != "siren" and x.global_position.x * _side > 0.0)
		if near: return near
	var b: Building = Game.build.nearest(global_position, 60.0, func(x: Building) -> bool: return not x.data.walkable and x.data.kind != "siren")
	return b if b else Game.build.town_hall

func _think(dt: float) -> void:
	_spit_t -= dt; _spray_t -= dt
	var close := prey(SPRAY_R - 2.0)
	if close and _spray_t <= 0.0:
		if turn_to(close.global_position, dt, 1.6) < 0.3: _spray_t = SPRAY_EVERY; do_act(&"spray", close.global_position)
		return
	var b := _goal(); var to := b.global_position if b else Vector3.ZERO
	var gap := b.edge_distance(global_position) if b else hall_distance()
	if gap > SIEGE and not bump(dt, 200.0 * might, 200.0 * might):
		# Down her own side until the wall is close.
		advance(Vector3(_side * SIDE, 0, global_position.z + 20.0) if Terrain.canyon() and gap > SIEGE + 16.0 else to, speed(), dt)
	else: turn_to(to, dt)
	var p := prey(REACH + 8.0) if _spit_t <= 0.0 else null
	if p and (_turn or gap >= REACH):
		_turn = false; _spit_t = 2.6
		var v: Vector3 = p.get(&"velocity") if p.get(&"velocity") != null else Vector3.ZERO
		do_act(&"spit", p.global_position + v * Vector3(0.8, 0, 0.8)); return
	if _spit_t <= 0.0 and gap < REACH:
		_spit_t = 2.6; _turn = true
		do_act(&"spit", to + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))

func _provoked() -> void: _spit_t = 0.0
func _open_guard() -> bool: return act in [&"spit", &"spray"] and not _landed

func _begin(a: StringName) -> void:
	match a:
		&"spit":
			var marks := _spots().map(func(q: Vector3) -> GroundWarn: return GroundWarn.disc(get_parent(), q, 4.5, float(ACTS[&"spit"][1]) + 1.25, GOO))
			blow(float(ACTS[&"spit"][1]), marks, _spit)
		&"spray":
			blow_cone(act_to, SPRAY_R, SPRAY_HALF, float(ACTS[&"spray"][1]), 700.0, 0.45, GOO)
			var dir := _flat(act_to - global_position); var at := global_position
			blow(float(ACTS[&"spray"][1]), [], func() -> void:
				Audio.play_at(&"spitter", aim_point(), 5.0, 0.5)
				for s: float in [-0.35, 0.35]: _puddle(at + dir.rotated(Vector3.UP, s) * 11.0)
				if Game.fx: for k in 6: Game.fx.explosion(at + dir.rotated(Vector3.UP, (k % 3 - 1) * 0.4) * (7.0 + 3.0 * (k / 3) * 2.0), 3.0, &"acid"))
		&"die": Audio.play_at(&"spitter", aim_point(), 6.0, 0.45)

func _physics_process(dt: float) -> void:
	super(dt)
	if standing(): return
	var gulp := act in [&"spit", &"spray"] and not _landed and not dead
	if gulp != _gulp: _gulp = gulp; set_weak("Throat", gulp)
	if Net.is_host() and not dead and not asleep and GameState.active():
		_hatch_t -= dt
		if _hatch_t <= 0.0: _hatch_t = 1.1; _hatch(7)
	_tick_shots(dt); _tick_pools(dt)

func _hatch(n: int) -> void:
	var h := Game.horde
	if h == null or Game.director == null: return
	for id: int in _brood.keys():
		# Slots are used again after a death: only a live crawler of hers counts.
		if h.live[id] == 0 or h.tier[id] != 0 or h.scl[id] > 0.7: _brood.erase(id)
	n = mini(n, BROOD_MAX - _brood.size())
	if n <= 0: return
	var nest := _spot("Spawn", global_position - forward() * radius)
	for id in Game.director.spawn_group(nest, 2.6, n, 0):
		h.scl[id] = 0.62; h.spd[id] *= 1.35; h.hp[id] *= 0.6
		# Out past her skirts and on down the same side.
		var go := inward() * randf_range(2.0, 7.0)
		h.push(id, go.x + randf_range(-5, 5), go.z + randf_range(-3, 3))
		_brood[id] = true
	if Game.fx: Game.fx.impact(nest, Color("#b6ff3a"), 8)

## Where this spit comes down. Three lie side by side across her line, with a way out between them.
func _spots() -> Array:
	if GameState.kills < TRIPLE_AT: return [act_to]
	var side := _flat(act_to - global_position).cross(Vector3.UP)
	return [act_to, act_to + side * 11.0, act_to - side * 11.0]
func _spit() -> void:
	var mouth := _spot("Spit", aim_point() + forward() * radius); Audio.play_at(&"spitter", mouth, 3.0, 0.6)
	for q: Vector3 in _spots():
		var orb := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.9; s.height = 1.8; s.radial_segments = 14; s.rings = 7
		orb.mesh = s; orb.material_override = _goo(1.6); orb.top_level = true; add_child(orb)
		_shots.append({"a": mouth, "b": q, "t": 0.0, "n": orb})

func _land(a: StringName) -> void:
	match a:
		&"die":
			# She was mostly gas.
			model.visible = false; var mid := global_position + Vector3.UP * 3.0
			Audio.play_at(&"explosion_acid", mid, 8.0, 0.6)
			if Game.fx:
				Game.fx.explosion(mid, 9.0, &"acid"); Game.fx.explosion(mid + Vector3.UP * 3.0, 6.0, &"acid"); Game.fx.shake(1.2, global_position); Game.fx.text(mid + Vector3.UP * 5.0, "BURP", GOO)
				for k in 3: Game.fx.shockwave(global_position + Vector3.UP * (0.5 + k * 2.0), 14.0 + 9.0 * k, GOO, 0.8 + 0.2 * k)
				for k in 26:
					var a2 := k * TAU / 26.0
					Game.fx.puff(mid, Vector3(cos(a2) * randf_range(5, 13), randf_range(4, 12), sin(a2) * randf_range(5, 13)), randf_range(0.4, 0.9), GOO if k % 3 else Color("#a94fe0"), 1.5, 0.7, 1.6)

## Swells, wobbles faster and faster, and does not fall over: there is not enough of her left to fall.
func _pose(a: StringName, u: float) -> void:
	if a != &"die": super(a, u); return
	var k := ramp(act_t, 0.0, 2.7)
	want("ArmL", Vector3(1.4, 0, -1.1 - 0.4 * sin(act_t * 19.0)) * k); want("ArmR", Vector3(1.4, 0, 1.1 + 0.4 * sin(act_t * 19.0)) * k)
	want("Head", Vector3(0.5 * k, 0.25 * sin(act_t * (6.0 + act_t * 6.0)) * k, 0))
func _process(dt: float) -> void:
	super(dt)
	if dead:
		var k := clampf(act_t / 2.7, 0.0, 1.0); var w := 0.07 * k * sin(act_t * (7.0 + act_t * 9.0)); var s := 1.0 + 0.42 * k * k
		model.scale = Vector3(s + w, s - w, s + w)
		for m in _meshes: m.set_instance_shader_parameter(&"flash", 0.5 * k * k * (0.5 + 0.5 * sin(act_t * (10.0 + act_t * 12.0))))
	elif act == &"spit":
		_drip -= dt
		if _drip <= 0.0 and not _landed and Game.fx: _drip = 0.07; Game.fx.puff(_spot("Spit", aim_point()), Vector3(randf_range(-1, 1), -1.5, randf_range(-1, 1)), 0.22, GOO, 0.5, 1.0)

static func _goo(glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#9be52c"); m.roughness = 0.25
	m.emission_enabled = true; m.emission = Color("#7fd01a"); m.emission_energy_multiplier = glow
	return m

func _tick_shots(dt: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var o := _shots[i]; o.t += dt; var u: float = o.t / 1.25
		if u < 1.0:
			o.n.global_position = (o.a as Vector3).lerp(o.b, u) + Vector3.UP * sin(u * PI) * 7.0
			continue
		o.n.queue_free(); _shots.remove_at(i)
		if Game.fx: Game.fx.explosion(o.b, 4.5, &"acid")
		Audio.play_at(&"spit_land", o.b, 4.0, 0.7)
		if Net.is_host():
			if Game.build: Game.build.damage_area(o.b, 4.5, 600.0 * might, &"acid")
			maul(o.b, 4.5, 0.4)
		_puddle(o.b)

## Acid on the ground, for nine seconds. t: how long it has been there.
func _puddle(at: Vector3, t := 0.0) -> void:
	var pool := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 4.3; c.bottom_radius = 4.6; c.height = 0.16; c.radial_segments = 22; c.rings = 0
	pool.mesh = c; pool.material_override = _goo(0.7); pool.top_level = true; pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool); pool.global_position = Vector3(at.x, (Game.terrain.height_at(at.x, at.z) if Game.terrain else 0.0) + 0.06, at.z)
	_pools.append({"pos": at, "t": t, "n": pool})
func keep() -> Dictionary: return {"pools": _pools.map(func(p: Dictionary) -> Array: return [p.pos, p.t])}
func bring_back(d: Dictionary) -> void:
	for p: Array in d.get("pools", []): _puddle(p[0], p[1])

func _tick_pools(dt: float) -> void:
	_pool_t -= dt
	var bite := _pool_t <= 0.0
	if bite: _pool_t = 0.5
	for i in range(_pools.size() - 1, -1, -1):
		var p := _pools[i]; p.t += dt
		var k: float = minf(smoothstep(0.0, 0.5, p.t), 1.0 - smoothstep(8.0, 9.0, p.t)); var w := 1.0 + 0.04 * sin(_t * 5.0 + i)
		p.n.scale = Vector3(maxf(k * w, 0.01), 1.0, maxf(k / w, 0.01))
		if bite and Net.is_host() and not asleep:
			if Game.build: Game.build.damage_area(p.pos, 4.5, 36.0 * might, &"acid")
			if Game.horde: Game.horde.hurt_attractors(p.pos + Vector3.UP * 0.5, 4.2, 6.0)
		if p.t > 9.0: p.n.queue_free(); _pools.remove_at(i)
