class_name FXManager extends Node3D
## Pooled effects. Every call writes at most a few MultiMesh instances and allocates no nodes,
## so it survives thousands of calls per second. Over budget calls are dropped, never queued.
## kind for explosion: fire | acid | frost | emp | shell | holy. kind for spray: fire | frost | acid
const EXPLOSIONS := {&"fire": 0, &"acid": 1, &"frost": 2, &"emp": 3, &"shell": 4, &"holy": 5}
const EXPLOSION_COL: Array[Color] = [Color(1.0, 0.55, 0.18), Color(0.6, 1.0, 0.2), Color(0.6, 0.9, 1.0), Color(0.35, 0.6, 1.0), Color(1.0, 0.65, 0.3), Color(1.0, 0.88, 0.5)]
const SPRAYS := {&"fire": 0, &"flame": 0, &"frost": 1, &"cryo": 1, &"ice": 1, &"acid": 2}
const LIGHTS := 10
const NUMBERS := 44
const TEXTS := 18
## Numbers of the turrets: fewer, smaller and blue, so nobody takes them for their own.
const TOWERS := 16
## Seconds of targeting laser before the orbital column lands.
const ORBITAL_CHARGE := 0.6

var now := 1.0
## The Dawn Engine burns: every tracer turns to thick gold.
var hot := false
var _pools: Array[FXPool] = []
var _death: FXPool; var _hit: FXPool; var _boom: FXPool; var _star: FXPool; var _trace: FXPool; var _beam: FXPool; var _laser: FXPool
var _bolt: FXPool; var _ring: FXPool; var _quake: FXPool; var _scorch: FXPool; var _jet: FXPool; var _puff: FXPool; var _dust: FXPool
var _tier_col: Array[Color] = []
var _tier_size: Array[float] = []
var _lights: Array[OmniLight3D] = []
var _light_t := PackedFloat32Array(); var _light_life := PackedFloat32Array(); var _light_e := PackedFloat32Array()
var _light_i := 0
var _labels: Array[Dictionary] = []
var _new_labels := 0
var _flares: Array[Vector4] = []   # x, y, z, seconds left
var _flare_t := 0.0
var _strikes: Array[Dictionary] = []
var _eye := Vector3.ZERO
var _look := Vector3.FORWARD

func _enter_tree() -> void:
	Game.fx = self
	# A few small bits, no clouds: the body that falls over is the show, and it has to be seen (user).
	_death = _pool(FXMeshes.burst(4, 1), "fx_burst", 1500, 64, {"bit_speed": 4.6, "bit_size": 1.0, "puff_speed": 0.5, "puff_size": 0.16, "bit_glow": 0.22})
	_hit = _pool(FXMeshes.burst(10, 1), "fx_burst", 768, 56, {"bit_speed": 4.2, "bit_size": 0.8, "puff_speed": 0.1, "puff_size": 0.16, "by_count": true, "bit_glow": 0.9, "gravity": 12.0})
	_boom = _pool(FXMeshes.burst(12, 13, true, true), "fx_burst", 280, 14, {"bit_speed": 2.9, "bit_size": 0.62, "bit_up": 1.5, "puff_speed": 0.66, "puff_size": 0.20, "puff_gone": 0.62, "palette": true, "rise": 0.12, "gravity": 13.0})
	_dust = _pool(FXMeshes.burst(0, 9), "fx_burst", 96, 12, {"puff_speed": 0.85, "puff_size": 0.18, "puff_gone": 0.7, "rise": 0.06, "cream": 0.06})
	_star = _pool(FXMeshes.quad(), "fx_flash", 900, 80)
	_trace = _pool(FXMeshes.ribbon([1]), "fx_line", 640, 72, {"style": 0})
	_beam = _pool(FXMeshes.ribbon([1, 520]), "fx_line", 128, 32, {"style": 1})
	_laser = _pool(FXMeshes.ribbon([1]), "fx_laser", 96, 24)
	_bolt = _pool(FXMeshes.ribbon([11, 11]), "fx_line", 512, 72, {"style": 2})
	_ring = _pool(FXMeshes.disc(72, 5), "fx_ground", 96, 12, {"ring": true})
	_quake = _pool(FXMeshes.disc(144, 5), "fx_ground", 12, 12, {"ring": true, "steady": true})
	_scorch = _pool(FXMeshes.disc(28, 5), "fx_ground", 128, 10, {"ring": false})
	_jet = _pool(FXMeshes.balls(4), "fx_spray", 1400, 60)
	_puff = _pool(FXMeshes.balls(1, 14, 9), "fx_puff", 900, 40)
	_scorch.sorting_offset = -20.0; _ring.sorting_offset = -10.0; _quake.sorting_offset = -10.0
	for t in DB.tiers: _tier_size.append(t.height / 1.7)
	_tint(); Settings.changed.connect(_tint); _lean(); Settings.changed.connect(_lean)
	for k in LIGHTS:
		var l := OmniLight3D.new(); l.visible = false; l.shadow_enabled = false; l.omni_attenuation = 1.4; add_child(l); _lights.append(l)
	_light_t.resize(LIGHTS); _light_life.resize(LIGHTS); _light_e.resize(LIGHTS)
	for k in NUMBERS + TEXTS + TOWERS: _labels.append(_label(k >= NUMBERS and k < NUMBERS + TEXTS))
	_heed(); Settings.changed.connect(func(_k: String) -> void: _heed())
	for k in 2: _strikes.append(_strike_rig())

## Bursts in the colours the badges use, colourblind sets included.
func _tint(key := "colorblind") -> void:
	if key != "colorblind": return
	_tier_col.clear()
	for t in DB.tiers.size(): _tier_col.append(UI.tier_color(t).srgb_to_linear())

## Every light makes all ground and walls around it dearer, so weak computers get few or none.
static var lamps := LIGHTS
func _lean(key := "detail") -> void:
	if key != "detail": return
	var d := clampi(int(Settings.get_v("detail")), 0, 3); FXPool.lean = [0.35, 0.6, 1.0, 1.0][d]; lamps = [0, 3, LIGHTS, LIGHTS][d]

func _pool(mesh: Mesh, shader: String, cap: int, budget: int, params := {}) -> FXPool:
	var p := FXPool.new(); p.setup(mesh, shader, cap, budget, params); add_child(p); _pools.append(p)
	return p

func _ready() -> void:
	if Game.terrain:
		var h: Texture2D = Game.terrain.height_texture()
		for p in _pools: p.mat.set_shader_parameter("height_tex", h)

func _exit_tree() -> void:
	if Game.fx == self: Game.fx = null

## The player's "Flash strength", 0..1: lights, stars and sky flashes all follow it.
static func soft() -> float: return clampf(Settings.amount("flash"), 0.0, 1.0)
## Big flashes shrink with the setting, but never to nothing: they say where something happened.
static func star() -> float: return 0.35 + 0.65 * soft()

func _process(dt: float) -> void:
	now += dt
	# Below 4: one gun and a few turrets. From 26: the whole village fires.
	FXPool.load_n *= exp(-dt * 2.0)
	var full := smoothstep(4.0, 26.0, FXPool.load_n)
	if GameState.phase == GameState.Phase.BOSS: full = maxf(full, 0.6)
	if Game.player == null or not is_instance_valid(Game.player) or Game.player.camera == null or not Game.player.camera.current: full = 0.0  # Nobody aims.
	FXPool.crowd = lerpf(FXPool.crowd, full, 1.0 - exp(-dt * 3.0))
	for p in _pools: p.tick(now)
	_new_labels = 0
	var cam := get_viewport().get_camera_3d()
	if cam: _eye = cam.global_position; _look = -cam.global_basis.z
	for k in LIGHTS:
		var l := _lights[k]
		if not l.visible: continue
		_light_t[k] += dt; var a := _light_t[k] / _light_life[k]
		if a >= 1.0: l.visible = false
		else: l.light_energy = _light_e[k] * (1.0 - a) * (1.0 - a)
	_tick_dealt(dt); _tick_labels(dt)
	_tick_flares(dt)
	for s in _strikes:
		if s.on: _tick_strike(s, dt)

# ---------------------------------------------------------------- helpers

static func _at(p: Vector3, s: float, drift := Vector3.ZERO) -> Transform3D: return Transform3D(Vector3(s, 0, 0), drift, Vector3(0, 0, 1), p)
static func _span(from: Vector3, to: Vector3, w: float) -> Transform3D: return Transform3D(Vector3(w, 0, 0), Vector3(0, 1, 0), to - from, from)
## Colors arrive as sRGB, instance colors are linear.
static func _lin(c: Color, k := 1.0) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * k, l.g * k, l.b * k, 1.0)
func _far(p: Vector3, d: float) -> bool: return _eye.distance_squared_to(p) > d * d
## Behind the camera and not close: nobody will see it.
func _hidden(p: Vector3, margin := 8.0) -> bool: return (p - _eye).dot(_look) < -margin
func _light(p: Vector3, c: Color, energy: float, reach: float, life: float) -> void:
	energy *= soft()
	if energy < 0.05 or lamps == 0 or _far(p, 110.0): return
	_light_i %= lamps
	# Keep a bright light alive over a weaker newcomer.
	if _lights[_light_i].visible and _lights[_light_i].light_energy > energy: _light_i = (_light_i + 1) % lamps; return
	var l := _lights[_light_i]
	l.position = p; l.light_color = c; l.omni_range = reach; l.light_energy = energy; l.visible = true
	_light_t[_light_i] = 0.0; _light_life[_light_i] = life; _light_e[_light_i] = energy
	_light_i = (_light_i + 1) % lamps
func puff(pos: Vector3, vel: Vector3, size: float, color: Color, life := 1.5, glow := 0.0, drag := 1.5) -> void:
	_puff.emit(now, Transform3D(Vector3(size, 0, 0), vel, Vector3(0, 0, drag), pos), _lin(color), life, glow)

# ---------------------------------------------------------------- shots

func tracer(from: Vector3, to: Vector3, color := Color(1, 0.85, 0.4), width := 0.05) -> void:
	var d := from.distance_to(to)
	if d < 0.5: return
	if hot: color = color.lerp(Color(1.0, 0.72, 0.22), 0.65); width *= 1.7
	_trace.emit(now, _span(from, to, width * 1.3), _lin(color, 1.4), clampf(d / 260.0, 0.05, 0.16))

## Straight energy beam. Wide ones (0.15 and up) lasting over 0.12 s get the rail spiral.
func beam(from: Vector3, to: Vector3, color := Color.CYAN, width := 0.2, time := 0.25) -> void:
	var fat := width >= 0.15 and time > 0.12
	_beam.emit(now, _span(from, to, width), _lin(color, 1.5), maxf(time * (1.8 if fat else 1.0), 0.05), clampf(width * 5.0, 0.6, 2.2) if fat else 0.0)
	if fat:
		_star.emit(now, _at(to, width * 5.0 * star()), _lin(color, 1.3), 0.22)
		_light(to, color, 2.4, 7.0, 0.25)

## A shot of the Laser Chain Gun in your own hands: it shines through the crowd it goes through.
func laser(from: Vector3, to: Vector3, color: Color, width: float, time: float) -> void:
	if from.distance_to(to) > 0.5: _laser.emit(now, _span(from, to, width), _lin(color, 1.7), time)

func arc(points: PackedVector3Array, color := Color(0.6, 0.85, 1.0)) -> void:
	var c := _lin(color, 1.5)
	for k in points.size() - 1:
		_bolt.emit(now, _span(points[k], points[k + 1], 0.13), c, 0.26)
		if k < 6: _star.emit(now, _at(points[k + 1], 0.8 * star()), c, 0.2)
	if points.size() > 1: _light(points[1], color, 2.4, 9.0, 0.22)

func muzzle(pos: Vector3, dir: Vector3, size := 1.0, color := Color(1, 0.8, 0.4)) -> void:
	if _far(pos, 130.0) or _hidden(pos): return
	var c := _lin(color, 1.4); size *= star()
	_star.emit(now, _at(pos + dir * 0.12 * size, 0.50 * size), c, 0.095)
	_star.emit(now, _at(pos + dir * 0.40 * size, 0.32 * size), c, 0.075)
	if size >= 1.0 and not _far(pos, 45.0):
		# Never at the lens: the smoke of your own gun hid what you shot at (user).
		if _far(pos, 4.0): puff(pos + dir * 0.3 * size, dir * 1.6 * size + Vector3.UP * 0.5, 0.10 * size, Color(0.93, 0.88, 0.82), 0.45, 0.2, 5.0)
		if not _far(pos, 25.0): _light(pos + dir * 0.4, color, 1.4 * size, 5.0 + size, 0.07)

func impact(pos: Vector3, color := Color.WHITE, count := 4) -> void:
	if _far(pos, 120.0) or _hidden(pos): return
	var c := _lin(color)
	# One burst holds ten bits; big requests stack a few with more kick.
	for k in clampi(ceili(count / 10.0), 1, 3): _hit.emit(now, _at(pos, 1.0 + k * 0.6, Vector3.UP * (1.2 + k * 2.0)), c, 0.42 + k * 0.2, count - k * 10)
	_star.emit(now, _at(pos, 0.34 + minf(count, 24.0) * 0.025), Color(c.r * 0.6, c.g * 0.5, c.b * 0.35), 0.11)

func spray(from: Vector3, dir: Vector3, reach: float, kind: StringName = &"fire") -> void:
	if _far(from, 150.0): return
	var k: int = SPRAYS.get(kind, 0); var d := dir.normalized()
	_jet.emit(now, Transform3D(Vector3(reach * 0.20, 0, 0), Vector3.UP, d * reach, from), Color.WHITE, [0.62, 0.58, 0.72][k], k)
	if randf() < 0.05: _light(from + d * reach * 0.55, [Color(1, 0.55, 0.2), Color(0.6, 0.9, 1), Color(0.6, 1, 0.2)][k], 2.0, reach * 0.9, 0.3)

# ---------------------------------------------------------------- hits, deaths and booms

## glare below 1 dims and shrinks the flash, for blasts that come many a second.
## Metres of explosion a 12 m block of air can hold in about half a second and still be looked through.
const ROOM := 10.0
const ROOM_BOSS := 5.0
var _heat := {}  # block -> Vector2(metres of explosion lately, when)
## How full the air is around pos, before this one. 1 is full. Two hundred turrets on one giant are a white wall otherwise.
func _crowd(pos: Vector3, radius: float) -> float:
	var key := Vector3i((pos / 12.0).round()); var h: Vector2 = _heat.get(key, Vector2(0.0, now))
	var load_m := h.x * exp(-(now - h.y) * 1.7)
	if _heat.size() > 500: _heat.clear()
	var full := load_m / (ROOM_BOSS if GameState.phase == GameState.Phase.BOSS else ROOM)
	if full < 1.0 or randf() * full < 1.0: _heat[key] = Vector2(load_m + minf(radius, 9.0), now)
	else: return INF
	return full

func explosion(pos: Vector3, radius: float, kind: StringName = &"fire", glare := 1.0) -> void:
	if _far(pos, 330.0): return
	var full := _crowd(pos, radius)
	if full == INF: return
	glare *= clampf(1.15 - full, 0.0, 1.0)
	var k: int = EXPLOSIONS.get(kind, 0); var col := EXPLOSION_COL[k]
	if not _boom.emit(now, _at(pos + Vector3.UP * 0.2, radius), Color.WHITE, 0.85 + minf(radius, 14.0) * 0.06, k): return
	if glare > 0.05: _star.emit(now, _at(pos + Vector3.UP * radius * 0.2, minf(radius, 7.0) * 1.15 * lerpf(0.5, 1.0, glare) * star()), _lin(col, 1.1 * glare), 0.17)
	if glare > 0.6: _star.emit(now, _at(pos + Vector3.UP * radius * 0.2, radius * 2.0 * star()), _lin(col, 0.7), 0.30, 2.0)
	if glare > 0.05: _light(pos + Vector3.UP * (0.8 + radius * 0.3), col, (2.6 + minf(radius, 9.0) * 0.35) * glare, radius * 3.0 + 3.0, 0.38)
	var ground: float = Game.terrain.height_at(pos.x, pos.z) if Game.terrain else 0.0
	if pos.y - ground < radius * 0.7 + 0.5:
		_ring.emit(now, _at(pos, radius * 1.25), _lin(col.lerp(Color.WHITE, 0.25)), 0.38)
		if k != 5 and k != 3: _scorch.emit(now, _at(pos, radius * 0.85), _lin([Color(1, 0.4, 0.1), Color(0.45, 0.9, 0.1), Color(0.75, 0.95, 1.0)][mini(k % 4, 2)]), 5.0)
	if radius >= 3.0: shake(clampf(radius * 0.05, 0.1, 0.9), pos)

func zombie_death(tier: int, pos: Vector3, vel: Vector3) -> void:
	if _far(pos, 190.0): return
	Audio.play_at(&"kill_pop_big" if tier >= 2 else &"kill_pop", pos, -2.5)
	var s := minf(_tier_size[tier], 2.3)
	if _hidden(pos): return
	var c := _tier_col[tier]
	_death.emit(now, _at(pos + Vector3.UP * 0.75 * s, s, vel * 0.35 + Vector3.UP * 1.3), c, 0.5 + 0.08 * s)
	if tier >= 2:
		_star.emit(now, _at(pos + Vector3.UP * 0.8 * s, 0.5 * s * star()), Color(c.r * 1.4, c.g * 1.4, c.b * 1.4), 0.12)
	if tier == 4: _ring.emit(now, _at(pos, 4.5), c, 0.5); shake(0.25, pos)

## A shot that did far more than it had to. On top of the normal pop: bits thrown along the shot, a star, and for the
## biggest ones a ring. power 0..1.
func overkill(tier: int, pos: Vector3, dir: Vector3, power: float) -> void:
	if _far(pos, 90.0) or _hidden(pos): return
	var c := _tier_col[tier]; var s := _tier_size[tier]
	if power > 0.4: _death.emit(now, _at(pos, s * (0.6 + 0.4 * power), dir * (5.0 + 9.0 * power) + Vector3.UP * (1.5 + 2.5 * power)), c, 0.45 + 0.15 * power)
	_star.emit(now, _at(pos, s * (0.5 + 0.7 * power) * star()), Color(c.r * 1.3 + 0.15, c.g * 1.3 + 0.15, c.b * 1.3 + 0.1), 0.13)
	if power > 0.7: _ring.emit(now, _at(pos, 1.6 + 1.6 * power), c, 0.28)

## A bullet landing, sized by how much it hurt. dir is the way it flew: sparks come back at the shooter.
func thud(pos: Vector3, dir: Vector3, color: Color, power: float) -> void:
	if _far(pos, 120.0) or _hidden(pos): return
	var c := _lin(color)
	_hit.emit(now, _at(pos, 0.7 + 0.6 * power, Vector3.UP * (1.2 + 2.0 * power) - dir * (1.0 + 3.0 * power)), c, 0.24 + 0.12 * power, 2.0 + 2.0 * minf(power, 3.0))
	_star.emit(now, _at(pos - dir * 0.15, 0.18 + 0.2 * power), Color(c.r * 1.2 + 0.25, c.g * 1.2 + 0.2, c.b * 1.2 + 0.1), 0.09 + 0.04 * power)

## Keeps a burning field, an acid pool or a black hole alive on the ground. Returns seconds until it wants the next call.
func ground_fx(pos: Vector3, r: float, kind: String) -> float:
	if _far(pos, 130.0): return 0.3
	if kind == "void":
		_ring.emit(now, _at(pos, r * randf_range(0.75, 1.0)), _lin(Color("8a3dff"), 1.2), 0.4)
		_star.emit(now, _at(pos + Vector3.UP * 1.4, 3.4), _lin(Color("b04fff"), 1.4), 0.2, 2.0)
		for k in 3:
			var a := randf() * TAU; var o := Vector3(sin(a), 0.25, cos(a))
			puff(pos + o * r * 0.8 + Vector3.UP, -o * r * 1.9, 0.32, Color("5a2a9c") if k else Color("d9b0ff"), 0.45, 1.4, 0.3)
		return 0.09
	if _hidden(pos, r + 4.0): return 0.2
	var acid := kind == "acid"
	if randf() < 0.12: _scorch.emit(now, _at(pos, r * 1.05), _lin(Color(0.45, 0.9, 0.1) if acid else Color(1.0, 0.4, 0.1)), 2.6)
	for k in 2 + int(r * 0.35):
		var a := randf() * TAU; var q := pos + Vector3(cos(a), 0, sin(a)) * r * sqrt(randf()) * 0.95 + Vector3.UP * 0.15
		if acid: puff(q, Vector3.UP * randf_range(0.8, 1.6), randf_range(0.14, 0.3), Color("a8f04a"), 0.55, 0.9, 1.0)
		else: puff(q, Vector3(randf_range(-0.3, 0.3), randf_range(2.0, 3.6), randf_range(-0.3, 0.3)), randf_range(0.22, 0.5), Color("ff7a1f") if randf() < 0.6 else Color("ffc23c"), 0.5, 2.4, 1.0)
	if randf() < 0.12: _light(pos + Vector3.UP, Color(0.6, 1.0, 0.2) if acid else Color(1.0, 0.55, 0.2), 1.6, r * 2.2, 0.4)
	return 0.11

func shockwave(pos: Vector3, radius: float, color := Color(1, 0.3, 0.2), time := 1.2) -> void:
	_ring.emit(now, _at(pos, radius), _lin(color, 1.2), time)

## A ring somebody has to jump over. Drawn exactly where it strikes, see BigEnemy.ring().
func jump_ring(pos: Vector3, radius: float, color: Color, time: float) -> void: _quake.emit(now, _at(pos, radius), _lin(color, 1.5), time)

func build_puff(pos: Vector3, size: Vector2) -> void:
	var r := maxf(size.x, size.y) * 0.5
	_dust.emit(now, _at(pos + Vector3.UP * 0.15, r * 1.15), Color(0.34, 0.22, 0.12), 0.75)
	_dust.emit(now, _at(pos + Vector3.UP * 0.5, r * 0.8), Color(0.48, 0.34, 0.20), 0.6)
	_hit.emit(now, _at(pos + Vector3.UP, 1.6, Vector3.UP * 3.0), Color(1.0, 0.66, 0.12), 0.7, 8)
	_ring.emit(now, _at(pos, r * 1.9), Color(1.0, 0.80, 0.42), 0.4)

## Twinkle on salvage and loot. kind: scr | cor | hrt | usd
func glint(pos: Vector3, kind := "scr") -> void:
	var c: Color = {"cor": Color(0.85, 0.5, 1.6), "hrt": Color(1.7, 0.4, 0.55), "usd": Color(1.6, 1.2, 0.35)}.get(kind, Color(1.6, 1.35, 0.8))
	_star.emit(now, _at(pos, 0.75), c, 0.75, 1.0)

func shake(amount: float, pos := Vector3.INF) -> void:
	if Game.player == null or not Game.player.has_method(&"add_shake"): return
	if pos != Vector3.INF: amount *= clampf(1.15 - _eye.distance_to(pos) / 55.0, 0.0, 1.0)
	if amount > 0.01: Game.player.call(&"add_shake", amount); Pad.rumble(amount * 0.6, amount * 1.1, 0.12 + 0.3 * minf(1.0, amount))

# ---------------------------------------------------------------- smoke flare

func smoke_flare(pos: Vector3, time := 6.0) -> void:
	if _flares.size() >= 8: _flares.remove_at(0)
	_flares.append(Vector4(pos.x, pos.y, pos.z, time))

func _tick_flares(dt: float) -> void:
	if _flares.is_empty(): return
	_flare_t -= dt
	var go := _flare_t <= 0.0
	if go: _flare_t = 0.075
	for k in range(_flares.size() - 1, -1, -1):
		var f := _flares[k]; f.w -= dt; _flares[k] = f
		if f.w <= 0.0: _flares.remove_at(k); continue
		if go:
			var p := Vector3(f.x, f.y + 0.2, f.z)
			puff(p, Vector3(randf_range(-0.7, 0.9), randf_range(3.2, 4.6), randf_range(-0.7, 0.7)), randf_range(0.45, 0.8), Color(0.95, 0.22, 0.20) if randf() < 0.75 else Color(1.0, 0.45, 0.36), 3.2, 0.35, 0.42)
			if randf() < 0.3: _star.emit(now, _at(p, 0.8), Color(1.6, 0.35, 0.2), 0.12)

# ---------------------------------------------------------------- orbital strike

func _strike_rig() -> Dictionary:
	var root := Node3D.new(); root.visible = false; add_child(root)
	var mats: Array[ShaderMaterial] = []; var cols: Array[MeshInstance3D] = []
	for k in 3:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 1.0; c.radial_segments = 40; c.rings = 24; c.cap_top = false; c.cap_bottom = false
		var st := SurfaceTool.new(); st.create_from(c, 0)
		var am := st.commit(); m.mesh = am
		var mat := ShaderMaterial.new(); mat.shader = load("res://assets/shaders/fx_orbital.gdshader"); mat.set_shader_parameter("shell", float(k)); mat.set_shader_parameter("noise_tex", Terrain._mipped("ground_paint"))
		m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m); mats.append(mat); cols.append(m)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.22); l.position.y = 5.0; root.add_child(l)
	return {"on": false, "root": root, "mats": mats, "cols": cols, "light": l, "t": 0.0, "time": 1.0, "r": 5.0, "tick": 0.0}

## The end of the world in a column: a targeting thread, then the sky falls for `time` seconds.
## drift: meters per second the column walks while it burns.
func orbital(pos: Vector3, radius: float, time: float, drift := Vector3.ZERO) -> void:
	var s: Dictionary = _strikes[0] if not _strikes[0].on or _strikes[1].on else _strikes[1]
	s.on = true; s.t = 0.0; s.time = time; s.r = radius; s.tick = 0.0; s.hit = false; s.drift = drift
	(s.root as Node3D).position = pos; (s.root as Node3D).visible = true
	(s.light as OmniLight3D).omni_range = radius * 5.0
	for k in 3: _ring.emit(now, _at(pos, radius * (1.0 - k * 0.25)), Color(1.4, 0.25, 0.12), ORBITAL_CHARGE + 0.2)

func _tick_strike(s: Dictionary, dt: float) -> void:
	s.t += dt
	var t: float = s.t - ORBITAL_CHARGE; var r: float = s.r
	if t > 0.0 and t < s.time and s.drift != Vector3.ZERO:
		var at: Vector3 = (s.root as Node3D).position + s.drift * dt; at.y = Game.terrain.height_at(at.x, at.z) if Game.terrain else at.y; (s.root as Node3D).position = at
	var p: Vector3 = (s.root as Node3D).position
	var power := 0.0; var wide := 0.02
	if t < 0.0: power = 0.5 + 0.5 * s.t / ORBITAL_CHARGE; wide = 0.03 * (1.0 - 0.6 * s.t / ORBITAL_CHARGE)
	elif t < s.time:
		power = 1.0; wide = 0.32 * (1.0 - exp(-t * 14.0)) + 0.01 * sin(now * 16.0)
		if not s.hit:
			s.hit = true
			# It hid the whole field (user): no flash over the screen, no wall of smoke. A thin column, its edge on the ground, a few sparks.
			_star.emit(now, _at(p + Vector3.UP * r * 0.2, r * 0.8 * star()), Color(1.2, 0.6, 0.22), 0.25)
			_scorch.emit(now, _at(p, r * 1.1), Color(0.5, 0.13, 0.02), 6.0); shake(0.35, p)
		s.tick -= dt
		if s.tick <= 0.0:
			s.tick = 0.3; s.n = int(s.get("n", 0)) + 1
			if s.n % 2 == 0: _ring.emit(now, _at(p, r), Color(0.7, 0.28, 0.08), 0.6)
			for k in 1:
				var a := randf() * TAU; var o := Vector3(cos(a), 0, sin(a))
				puff(p + o * r * 0.95, o * r * randf_range(0.9, 1.7) + Vector3.UP * randf_range(1.5, 5.0), r * randf_range(0.03, 0.06), Color(1.0, 0.5, 0.2), 0.6, 1.0, 2.2)
			_hit.emit(now, _at(p + Vector3.UP * 0.5, 2.0, Vector3.UP * 10.0), Color(1.2, 0.5, 0.15), 0.6, 4)
	else:
		var e: float = (t - s.time) / 0.45
		if e >= 1.0: s.on = false; (s.root as Node3D).visible = false; return
		power = 1.0 - e; wide = 0.32 * pow(1.0 - e, 2.0)
	for k in 3:
		var w: float = r * wide * [0.42, 0.85, 1.15][k]
		(s.cols[k] as MeshInstance3D).scale = Vector3(w, 260.0, w); (s.cols[k] as MeshInstance3D).position.y = 128.0
		(s.mats[k] as ShaderMaterial).set_shader_parameter("power", power); (s.mats[k] as ShaderMaterial).set_shader_parameter("now", now)
	(s.light as OmniLight3D).light_energy = (2.0 if t >= 0.0 else 1.0) * power * soft()

# ---------------------------------------------------------------- numbers and words

func _label(words: bool) -> Dictionary:
	var l := Label3D.new(); l.visible = false; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.fixed_size = true; l.no_depth_test = true
	l.pixel_size = 0.00072; l.font_size = 48; l.outline_size = 16; l.outline_modulate = Color("241b22"); l.double_sided = false; l.render_priority = 10; l.outline_render_priority = 9
	if ResourceLoader.exists("res://assets/ui/fonts/tinbean_black.ttf"): l.font = load("res://assets/ui/fonts/tinbean_black.ttf")
	add_child(l)
	return {"l": l, "words": words, "t": 9.0, "life": 1.0, "p": Vector3.ZERO, "amount": 0.0, "crit": false, "side": 0.0, "lift": 0.0}

func damage_number(pos: Vector3, amount: float, crit := false) -> void:
	if not Settings.get_v("damage_numbers") or _far(pos, 90.0) or _hidden(pos, 0.0): return
	var best := -1; var oldest := -1.0
	for k in NUMBERS:
		var d := _labels[k]
		# Rapid hits on the same spot add up into one growing number.
		if d.t < 0.22 and d.crit == crit and (d.p as Vector3).distance_squared_to(pos) < 1.7:
			d.amount += amount; d.t = minf(d.t, 0.06); (d.l as Label3D).text = _short(d.amount)
			return
		if d.t > oldest: oldest = d.t; best = k
	if _new_labels >= 5 or oldest < 0.25: return
	_new_labels += 1
	_show(_labels[best], pos + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3)), _short(amount), Color("ffc93c") if crit else Color("fbf5ea"), 0.75 if crit else 0.6, 1.35 if crit else 1.0)
	_labels[best].amount = amount; _labels[best].crit = crit
	# Clear of the body and of the sights, further up the further away: the letters keep their size, the gap has to as well.
	var cam := get_viewport().get_camera_3d(); _labels[best].lift = 0.3 + (cam.global_position.distance_to(pos) if cam else 0.0) * 0.022

## What turrets do to each target is added up and shown a few times a second, for those close to the eye.
var tower_numbers := true
var _dealt := {}; var _dealt_t := 0.0
const DEALT_EVERY := 0.3
const DEALT_FAR := 48.0
func _heed() -> void: tower_numbers = bool(Settings.get_v("damage_numbers")) and bool(Settings.get_v("turret_numbers"))
func turret_hit(id: int, pos: Vector3, amount: float) -> void:
	var d: Array = _dealt.get(id, [])
	if not d.is_empty(): d[0] += amount; d[1] = pos; return
	if _dealt.size() >= TOWERS or _far(pos, DEALT_FAR) or _hidden(pos, 0.0): return
	_dealt[id] = [amount, pos]
func _tick_dealt(dt: float) -> void:
	_dealt_t -= dt
	if _dealt_t > 0.0 or _dealt.is_empty(): return
	_dealt_t = DEALT_EVERY; var k := NUMBERS + TEXTS
	for id: int in _dealt:
		while k < _labels.size() and _labels[k].t < 0.35: k += 1
		if k >= _labels.size(): break
		var pos: Vector3 = _dealt[id][1]; _show(_labels[k], pos + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), _short(_dealt[id][0]), Color("9fdcff"), 0.6, 0.78); _labels[k].lift = 0.2 + _eye.distance_to(pos) * 0.018
	_dealt.clear()

func text(pos: Vector3, words: String, color := Color.WHITE) -> void:
	var best := NUMBERS; var cam := get_viewport().get_camera_3d(); var eye := cam.global_position if cam else pos
	# The same word over ten heads in a row is a yellow bar that hides the crowd: one per spot, three at once. Amounts all count.
	var twins := 0; var amount := words.begins_with("+") or words.ends_with("%")
	for k in range(NUMBERS, NUMBERS + TEXTS):
		if not amount and _labels[k].t < 1.0 and (_labels[k].l as Label3D).text == words:
			twins += 1
			if twins >= 3 or pos.distance_to(_labels[k].p) < 4.0 + eye.distance_to(pos) * 0.3: return
		if _labels[k].t > _labels[best].t: best = k
	_show(_labels[best], pos, words, color, 1.5, 1.25)

func _show(d: Dictionary, pos: Vector3, words: String, color: Color, life: float, size: float) -> void:
	var l: Label3D = d.l
	d.t = 0.0; d.life = life; d.p = pos; d.lift = 0.0; d.side = randf_range(-0.5, 0.5); d.size = size
	l.text = words; l.modulate = color; l.position = pos; l.scale = Vector3.ONE * 0.01; l.visible = true
static func _short(n: float) -> String: return "%.1fK" % (n / 1000.0) if n >= 10000.0 else str(maxi(1, roundi(n)))

func _tick_labels(dt: float) -> void:
	for d in _labels:
		if d.t > 5.0: continue
		var l: Label3D = d.l
		d.t += dt
		var a: float = d.t / d.life
		if a >= 1.0: l.visible = false; d.t = 9.0; continue
		l.position = (d.p as Vector3) + Vector3(d.side * a, (1.0 - pow(1.0 - a, 2.0)) * (1.5 if d.words else 1.25) + float(d.lift), 0)
		# Pop in past full size, then settle.
		var s := minf(1.0, d.t / 0.07) * (1.0 + 0.45 * exp(-d.t * 14.0))
		l.scale = Vector3.ONE * s * float(d.size)
		var fade := 1.0 - smoothstep(0.65, 1.0, a)
		l.modulate.a = fade; l.outline_modulate.a = fade

## Totals for tests and the debug overlay.
func stats() -> Dictionary:
	var out := {"emitted": 0, "dropped": 0}
	for p in _pools: out.emitted += p.emitted; out.dropped += p.dropped
	return out
