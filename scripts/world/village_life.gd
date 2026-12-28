class_name VillageLife extends Node3D
## The village grows with the player and the land heals as it is taken. Looks only: nothing here collides, costs path or
## blocks a building; whatever stands where something is built steps aside and comes back when the spot is free again.
## Every machine works it out from the seed plus shared state (hall level, border, siren), so nothing is sent.
## The border is kept as a small distance field that slides from old to new, and the ground shaders read the same one.
enum Kind { TOWN, FOLK, BLOOM, BLIGHT }
const CELLS := 64
var CELL := Land.half / 32.0
const SWEEP := 5.0
const CHEER := 7.0
## Where flags change hands on the canyon: a pair on each side, metres north of the hall.

var terrain: Terrain
## Hall level to show when there is no game running (the menu).
var showcase := 2
## Hall level on display and how loud the party is, 0..1.
var level := 0
var cheer := 0.0
var _items: Array[Dictionary] = []
var _cells := {}
var _taken := {}
var _moving: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _old := PackedFloat32Array()
var _new := PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _sweep := 1.0
var _paved := -1.0
var _party := 0.0
var _best := INF
var _tick := 0.0
var _dirty := true
var _calm := true
var _confetti: Array[GPUParticles3D] = []
var _spots := {}          # id -> Array of items, until _commit

func build(t: Terrain, seed_value: int) -> void:
	terrain = t; _rng.seed = seed_value * 97 + 3
	_img = Image.create(CELLS, CELLS, false, Image.FORMAT_RGF); _tex = ImageTexture.create_from_image(_img)
	_town(); LoadingScreen.beat("town"); _folk(); _land(); LoadingScreen.beat("land"); _commit()
	_new = _survey(); _old = _new; _bake(); _best = _reach()
	level = _hall(); _paved = level - 1.0; _paint(); _refresh(true)
	GameState.kills_milestone.connect(func(_k: int) -> void: party())
	GameState.phase_changed.connect(func(p: GameState.Phase) -> void: if p == GameState.Phase.VICTORY: party(60.0))
	PropLib.fly(); Settings.changed.connect(_flag)
	_link.call_deferred()
func _link() -> void:
	if Game.build == null: return
	Game.build.border_changed.connect(_on_border)
	_new = _survey(); _old = _new; _sweep = 1.0; _bake(); _best = _reach(); level = _hall(); _paved = level - 1.0; _paint(); _refresh(true)

## Everybody out, arms up. Milestones call this; so may anyone with good news.
func party(seconds := CHEER) -> void:
	_party = maxf(_party, seconds); _dirty = true
	for c in _confetti: c.restart()

# ---------------------------------------------------------------- state

func _hall() -> int:
	if Game.build == null: return showcase
	return clampi(Game.build.town_hall.level, 1, 4) if Game.build.town_hall else 1
## Signed metres beyond the border. On the canyon only the front counts, the cliffs close the rest.
func _outside(x: float, z: float) -> float:
	if Terrain.canyon(): return (Game.build.front() if Game.build else Terrain.FRONT) - z
	return Game.build.border_distance(Vector3(x, 0, z)) if Game.build else sqrt(x * x + z * z) - 28.0
func _survey() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(CELLS * CELLS)
	for j in CELLS:
		for i in CELLS: out[j * CELLS + i] = clampf(_outside((i + 0.5) * CELL - Land.half, (j + 0.5) * CELL - Land.half), -200.0, 400.0)
	return out
## One number for how much land is ours, lower is more. Growing past the best so far is worth a cheer.
func _reach() -> float:
	if Terrain.canyon(): return Game.build.front() if Game.build else Terrain.FRONT
	var n := 0
	for v in _new: if v < 0.0: n += 1
	return -float(n)
func _bake() -> void:
	var raw := PackedFloat32Array(); raw.resize(CELLS * CELLS * 2)
	for i in _new.size(): raw[i * 2] = _old[i]; raw[i * 2 + 1] = _new[i]
	_img.set_data(CELLS, CELLS, false, Image.FORMAT_RGF, raw.to_byte_array()); _tex.update(_img)
	terrain.paint("own_tex", _tex); terrain.paint("own_mix", _sweep)
	# The same road from safe to worst that SirenController.danger_at measures.
	terrain.paint("danger_span", maxf(1.0, (Game.build.front() if Game.build else Terrain.FRONT) - Terrain.DREAD - 4.0) if Terrain.canyon() else SirenController.WILD)
## The border as the ground shows it right now.
func border(x: float, z: float) -> float:
	var i := clampi(int((x + Land.half) / CELL), 0, CELLS - 1) + clampi(int((z + Land.half) / CELL), 0, CELLS - 1) * CELLS
	if Terrain.canyon():
		var out := lerpf(_old[i], _new[i], _sweep) - (z - ((i / CELLS + 0.5) * CELL - Land.half))
		# The thorns make room around an outpost as well.
		for c in _posts: out = minf(out, Vector2(x - c.x, z - c.y).length() - c.z)
		return out
	return lerpf(_old[i], _new[i], _sweep)

## Circles of the relays on the canyon: x, z, radius.
var _posts: Array[Vector3] = []
func _look_at_posts() -> void:
	var now: Array[Vector3] = []
	if Terrain.canyon() and Game.build: for r in Game.build.of_kind("relay"): now.append(Vector3(r.position.x, r.position.z, Game.build.power_radius(r.data)))
	if now != _posts: _posts = now; _dirty = true
func _on_border() -> void:
	var now := _survey()
	if now == _new: return
	for i in _new.size(): _old[i] = lerpf(_old[i], _new[i], _sweep)
	_new = now; _sweep = 0.0; _bake()
	var r := _reach()
	if r < _best - 0.5: _best = r; party()

func _process(dt: float) -> void:
	if _sweep < 1.0:
		_sweep = minf(1.0, _sweep + dt / SWEEP); terrain.paint("own_mix", _sweep); terrain.paint("own_wave", sin(_sweep * PI)); _dirty = true
	_party = maxf(0.0, _party - dt)
	var up := 1.0 if _party > 0.0 else 0.0
	if cheer != up: cheer = move_toward(cheer, up, dt * 3.0); _folk_mats("cheer", cheer)
	if absf(_paved - (level - 1.0)) > 0.001: _paved = move_toward(_paved, level - 1.0, dt * 0.35); _paint()
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25; _look_at_posts()
		var h := _hall()
		if h != level:
			if h > level: party()
			level = h; _dirty = true
		var calm := Game.siren == null or Game.siren.relaxed or _party > 0.0
		if calm != _calm: _calm = calm; _dirty = true
		if _dirty: _dirty = false; _refresh(false)
	_animate(dt)
func _paint() -> void: terrain.paint("village", _paved)

# ---------------------------------------------------------------- making room

func claim(cells: PackedInt32Array) -> void: _room(cells, true)
func release(cells: PackedInt32Array) -> void: _room(cells, false)
func _room(cells: PackedInt32Array, on: bool) -> void:
	for c in cells:
		if on: _taken[c] = true
		else: _taken.erase(c)
		for it: Dictionary in _cells.get(c, []):
			it.blocked = false
			for q: int in it.cells: if _taken.has(q): it.blocked = true; break
			_dirty = true

func _wanted(it: Dictionary) -> bool:
	if it.blocked or (terrain.lava != null and (it.kind == Kind.BLOOM or it.kind == Kind.BLIGHT)): return false
	match it.kind:
		Kind.TOWN: return level >= it.need
		Kind.FOLK: return level >= it.need and (_calm or it.brave)
		Kind.BLOOM: return border(it.at.x, it.at.z) < -it.need
	return border(it.at.x, it.at.z) > it.need
func _refresh(now: bool) -> void:
	for it in _items:
		var to := 1.0 if _wanted(it) else 0.0
		if to == it.to and not now: continue
		it.to = to
		if now: it.s = to; it.wait = 0.0; _show(it)
		else:
			it.wait = _rng_wait(it)
			if not it.busy: it.busy = true; _moving.append(it)
	if terrain.scenery.wall:
		for g in terrain.scenery.wall.guardians:
			if g.glow: (g.glow as Node3D).visible = border(g.x, g.z) < 0.0
## A little scatter in time, the same everywhere.
static func _rng_wait(it: Dictionary) -> float: return 0.0 if it.blocked else fposmod(it.at.x * 0.37 + it.at.z * 0.61, 0.8)

func _animate(dt: float) -> void:
	var i := 0
	while i < _moving.size():
		var it := _moving[i]; it.wait -= dt
		if it.wait > 0.0: i += 1; continue
		it.s = move_toward(it.s, it.to, dt * (2.2 if it.to > 0.0 else 4.0)); _show(it)
		if it.s != it.to: i += 1; continue
		it.busy = false; _moving[i] = _moving[-1]; _moving.pop_back()
func _show(it: Dictionary) -> void:
	var s: float = it.s
	# Things pop up with a bounce and tuck away quickly.
	var k := s * (1.0 + 0.35 * sin(s * PI)) if it.to > 0.0 else s
	var t: Transform3D = it.t
	(it.mm as MultiMesh).set_instance_transform(it.i, Transform3D(t.basis.scaled(Vector3.ONE * k), t.origin) if k > 0.001 else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(t.origin.x, -40, t.origin.z)))

# ---------------------------------------------------------------- what there is

func _put(kind: Kind, id: String, x: float, z: float, yaw: float, need: float, s := 1.0, r := 1.0) -> void:
	# Not inside a tree, a cart or a well.
	if (kind == Kind.TOWN or kind == Kind.FOLK) and not terrain.scenery.clear_spot(x, z, minf(r, 1.8), false): return
	_place(kind, id, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, terrain.height_at(x, z), z)), need, FlowField.disc(Vector3(x, 0, z), maxf(1.45, r)))
func _place(kind: Kind, id: String, t: Transform3D, need: float, cells: PackedInt32Array, brave := false) -> void:
	var it := {"kind": kind, "id": id, "t": t, "at": t.origin, "need": need, "cells": cells, "blocked": false, "brave": brave, "s": 0.0, "to": 0.0, "wait": 0.0, "busy": false, "mm": null, "i": 0}
	_items.append(it)
	if not _spots.has(id): _spots[id] = []
	_spots[id].append(it)
	for c in cells:
		if not _cells.has(c): _cells[c] = []
		_cells[c].append(it)

func _town() -> void:
	const T := Kind.TOWN
	# Level 1 is a clearing: a bench and two tubs of flowers by the door.
	_put(T, "bench", -6.2, 3.0, PI * 0.5, 1); _put(T, "planter", 5.4, -5.2, 0, 1); _put(T, "planter", -5.4, -5.2, 0, 1)
	# Level 2, a market: stalls behind the hall, flags over the street.
	for q: Array in [[-9.0, 14.5, 2], [-4.6, 16.0, 3], [4.6, 16.0, 3], [9.0, 14.5, 2], [17.0, 2.0, 3], [-18.0, 0.5, 4]]: _put(T, "stall_a" if _items.size() % 2 == 0 else "stall_b", q[0], q[1], PI * 0.5 if q[0] > 15.0 else -PI * 0.5 if q[0] < -15.0 else 0.0, q[2], 1.0, 1.8)
	for q: Array in [[0.0, -13.0, 2], [0.0, -19.5, 3], [0.0, 10.5, 2], [0.0, 21.0, 3], [-13.0, 18.0, 4], [13.0, 18.0, 4]]: _put(T, "bunting", q[0], q[1], 0, q[2], 1.0, 4.0)
	for q: Array in [[5.6, -10.0, 2], [-5.6, -10.0, 2], [5.6, -16.2, 3], [-5.6, -16.2, 3], [5.6, -23.0, 4], [-5.6, -23.0, 4], [22.0, -4.0, 4], [-22.0, -4.0, 4], [20.0, 12.0, 3], [-20.0, 14.0, 3]]: _put(T, "banner", q[0], q[1], 0, q[2])
	for q: Array in [[5.4, 5.2, 2], [-5.4, 5.2, 2], [14.6, 5.5, 3], [-14.0, 3.5, 3], [3.4, 13.2, 3], [-3.4, 13.2, 3], [18.0, -3.0, 4], [-18.5, -4.0, 4], [6.8, 19.0, 4], [-6.8, 19.0, 4]]: _put(T, "planter", q[0], q[1], 0, q[2])
	for q: Array in [[6.2, 1.5, PI * -0.5, 2], [-12.0, 12.5, 0.4, 3], [15.0, 11.8, -0.5, 3], [-15.5, 6.0, PI * 0.5, 4]]: _put(T, "bench", q[0], q[1], q[2], q[3])
	for q: Array in [[-13.0, -13.0, 2], [15.5, -15.0, 2], [-10.5, 18.5, 2], [10.5, 18.5, 2], [19.0, 7.0, 3], [-19.5, 8.0, 3], [-24.0, -9.0, 3], [24.5, -8.0, 3], [-4.6, 24.5, 4], [4.6, 24.5, 4], [-24.0, 6.0, 4], [24.0, 4.5, 4]]: _put(T, "lantern_post", q[0], q[1], 0.0 if q[0] < 0.0 else PI, q[2])
	_put(T, "fountain", 0.0, 14.6, 0, 3, 1.0, 2.2); _put(T, "statue_gold", -8.2, -14.0, 0, 4, 1.15, 1.8)
	# The cliffs fill up with houses.
	var w := terrain.scenery.wall
	if w:
		for q: Array in [[1, 4.0, 0, 2], [-1, 1.0, 0, 2], [1, -12.0, 1, 2], [-1, -14.0, 0, 3], [1, 22.0, 1, 3], [-1, 26.0, 0, 3], [1, -20.0, 0, 3], [-1, -6.0, 1, 3], [1, 12.0, 0, 4], [-1, -22.0, 1, 4], [1, -2.0, 1, 4], [1, 30.0, 0, 4], [-1, 33.0, 1, 4], [-1, 6.0, 1, 4]]:
			var t := w.ledge(q[0], q[1], q[2], 1.2); _place(T, "cliff_house_a" if (int(q[1]) + int(q[2])) % 2 == 0 else "cliff_house_b", t, q[3], PackedInt32Array())
			_place(Kind.FOLK, "villager_" + ["a", "b", "c"][_rng.randi() % 3], Transform3D(t.basis, t.origin + t.basis * Vector3(1.9 * (1 if _rng.randf() < 0.5 else -1), 0.02, -2.4)), q[3], PackedInt32Array(), true)
	for at: Vector3 in [Vector3(0, 9, 4), Vector3(-9, 4, 14), Vector3(9, 4, 14), Vector3(0, 6, -13)]: _pop(at)

func _folk() -> void:
	# Small groups that face each other, near things worth standing at.
	for q: Array in [[7.4, 7.2, 3, 1], [-7.5, -11.0, 2, 1], [-9.0, 11.8, 3, 2], [9.0, 11.8, 3, 2], [5.0, -14.0, 2, 2], [-4.4, 13.0, 3, 3], [14.3, 2.0, 3, 3], [-20.0, 4.0, 2, 3], [4.4, 13.2, 2, 3], [-15.2, 0.8, 3, 4], [-8.4, -17.2, 4, 4], [7.5, 20.8, 3, 4], [-13.0, 20.5, 4, 4]]:
		for k: int in q[2]:
			var a: float = k * TAU / q[2] + _rng.randf_range(-0.4, 0.4); var x: float = q[0] + cos(a) * 1.15; var z: float = q[1] + sin(a) * 1.15
			_put(Kind.FOLK, "villager_" + ["a", "b", "a", "b", "c"][_rng.randi() % 5], x, z, atan2(x - q[0], z - q[1]) + _rng.randf_range(-0.5, 0.5), q[3], _rng.randf_range(0.92, 1.08))

## Blight lies over everything not taken yet, thicker toward the enemy. Taken ground flowers.
func _land() -> void:
	var canyon := Terrain.canyon()
	for k in roundi(620 * (1.0 + 0.3 * Land.step())):
		var x: float; var z: float; var far: float
		if canyon: z = -Land.north(_rng.randf_range(35.0, 150.0)); x = _rng.randf_range(Terrain.yard_at(z).x, Terrain.yard_at(z).y); far = clampf((Land.drawn(-z) - 30.0) / 95.0, 0.0, 1.0)
		else: var a := _rng.randf() * TAU; var r := sqrt(_rng.randf_range(36.0 * 36.0, pow(Land.far(175.0), 2.0))); x = cos(a) * r; z = sin(a) * r; far = clampf((Land.old(r) - 35.0) / 120.0, 0.0, 1.0)
		if terrain.path_dist(x, z) < 3.5 or not terrain.scenery.clear_spot(x, z, 1.2): continue
		# The middle stays low, so the horde can be read.
		var open := canyon and absf(x) < 23.0 + 4.0 * sin(z * 0.11)
		if k % 3 > 0:
			if _rng.randf() > 0.18 + far * 0.75: continue
			var id: String = "thorn_b" if open else ["thorn_a", "thorn_b", "thorn_a", "ash_heap"][_rng.randi() % 4]
			if open and _rng.randf() < 0.4: id = "ash_heap"
			_put(Kind.BLIGHT, id, x, z, _rng.randf() * TAU, _rng.randf_range(-1.0, 6.0), _rng.randf_range(0.7, 1.35) * (0.7 if id == "ash_heap" and open else 1.0))
		elif not canyon or z > Terrain.FRONT_MAX - 2.0:
			var id: String = "bloom" if open else ["bloom", "bloom", "tree_round_a", "bush_a", "tree_round_b"][_rng.randi() % 5]
			_put(Kind.BLOOM, id, x, z, _rng.randf() * TAU, _rng.randf_range(0.5, 6.0), _rng.randf_range(0.5, 0.8) if id.begins_with("tree") else _rng.randf_range(0.8, 1.3))
	# No flags out here: the only ones are those that can be pulled down (Objectives).

func _commit() -> void:
	for id: String in _spots:
		LoadingScreen.beat("village"); var list: Array = _spots[id]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = PropLib.mesh(id); mm.instance_count = list.size()
		for i in list.size(): list[i].mm = mm; list[i].i = i; _show(list[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = id
		# Hidden ones wait below ground, so give the bounds by hand.
		mi.custom_aabb = Land.box(-4, 50)
		if id.begins_with("villager"): mi.material_override = PropLib.folk(id)
		if id in ["bloom", "ash_heap", "thorn_b", "planter"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_spots.clear()
func _folk_mats(key: String, v: float) -> void:
	for id: String in ["villager_a", "villager_b", "villager_c"]: PropLib.folk(id).set_shader_parameter(key, v)

func _pop(at: Vector3) -> void:
	var p := GPUParticles3D.new(); p.amount = 90; p.lifetime = 4.0; p.one_shot = true; p.explosiveness = 0.9; p.emitting = false; p.position = at; p.fixed_fps = 0
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 38.0; pm.initial_velocity_min = 5.0; pm.initial_velocity_max = 11.0; pm.gravity = Vector3(0, -4.0, 0); pm.damping_min = 1.0; pm.damping_max = 2.4
	pm.particle_flag_rotate_y = true; pm.angular_velocity_min = -400.0; pm.angular_velocity_max = 400.0; pm.angle_max = 360.0; pm.scale_min = 0.7; pm.scale_max = 1.3
	var g := Gradient.new(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT; g.offsets = PackedFloat32Array([0, 0.2, 0.4, 0.6, 0.8]); g.colors = PackedColorArray([Color("e8423a"), Color("ffc93c"), Color("8fd14f"), Color("4fb3e0"), Color("fbf5ea")])
	var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_initial_ramp = gt; p.process_material = pm
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var q := QuadMesh.new(); q.size = Vector2(0.2, 0.13); q.material = m; p.draw_pass_1 = q; p.visibility_aabb = AABB(Vector3(-14, -12, -14), Vector3(28, 28, 28)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p); _confetti.append(p)

## A method, not a lambda: one that never mentions this node would stay connected after the run.
func _flag(key: String) -> void: if key == "banner": PropLib.fly()
