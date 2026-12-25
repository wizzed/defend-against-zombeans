class_name BuildVisuals extends Node3D
## All building animation in one place: ambient motion, gates, damage feedback, smoke, HP bars,
## pops and rubble. One loop over what is near the camera, nothing per building.
const NEAR := 85.0
const BAR_RANGE := 45.0
const BARS := 48
const SMOKES := 10
const CHUNKS := 160
const DOME := preload("res://assets/shaders/shield.gdshader")
const BAR_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
varying flat vec4 info;
void vertex() {
	info = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(at, 1.0));
}
void fragment() {
	vec2 size = vec2(1.7, 0.24);
	vec2 p = (UV - 0.5) * size;
	vec2 q = abs(p) - size * 0.5 + 0.12;
	float d = length(max(q, 0.0)) - 0.12;
	vec3 fill = info.x > 0.5 ? mix(vec3(1.0, 0.72, 0.1), vec3(0.32, 0.72, 0.16), info.x * 2.0 - 1.0) : mix(vec3(0.85, 0.06, 0.04), vec3(1.0, 0.72, 0.1), info.x * 2.0);
	float inner = step(d, -0.045);
	float on = step(UV.x, 0.03 + info.x * 0.94);
	vec3 c = mix(vec3(0.02, 0.012, 0.018), mix(vec3(0.07, 0.05, 0.06), fill * (0.85 + 0.4 * step(UV.y, 0.42)), on), inner);
	ALBEDO = c;
	ALPHA = info.y * smoothstep(0.012, -0.012, d);
}
"""
var sys: BuildSystem
var _near: Array[Building] = []
var _hot: Array[Building] = []
var _moving: Array[Building] = []
var _bars: MultiMesh
var _smoke: Array[GPUParticles3D] = []
var _chunks: MultiMesh
var _cp := PackedVector3Array(); var _cv := PackedVector3Array(); var _cr := PackedVector3Array()
var _cl := PackedFloat32Array(); var _cs := PackedFloat32Array(); var _cy := PackedFloat32Array()
var _next_chunk := 0
var _live_chunks := 0
var _t := 0.0; var _t_near := 0.0; var _t_glow := 0.0; var _t_bar := 0.0; var _t_gate := 0.0
var _dome_i := 0
var _bell: Node3D; var _hour: Node3D; var _minute: Node3D
var _headless := DisplayServer.get_name() == "headless"

func _ready() -> void:
	_bars = MultiMesh.new(); _bars.transform_format = MultiMesh.TRANSFORM_3D; _bars.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1.7, 0.24)
	var sh := Shader.new(); sh.code = BAR_CODE
	var bm := ShaderMaterial.new(); bm.shader = sh; bm.render_priority = 5
	q.material = bm
	_bars.mesh = q; _bars.instance_count = BARS; _bars.visible_instance_count = 0
	_add_mm(_bars)
	_chunks = MultiMesh.new(); _chunks.transform_format = MultiMesh.TRANSFORM_3D; _chunks.use_colors = true
	var box := BoxMesh.new(); box.size = Vector3(0.5, 0.35, 0.4); box.material = ModelLib.material("M_vcol")
	_chunks.mesh = box; _chunks.instance_count = CHUNKS; _chunks.visible_instance_count = 0
	_add_mm(_chunks)
	for a in [_cp, _cv, _cr]: a.resize(CHUNKS)
	for a in [_cl, _cs, _cy]: a.resize(CHUNKS)
	if not _headless:
		for i in SMOKES: _smoke.append(_make_smoke())

func _add_mm(mm: MultiMesh) -> void:
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = Land.box(-20, 80)
	add_child(mi)

func _make_smoke() -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = 12; g.lifetime = 2.2; g.emitting = false; g.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP; m.spread = 14.0; m.initial_velocity_min = 1.0; m.initial_velocity_max = 1.8
	m.gravity = Vector3(0.35, 0.5, 0.1); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.5
	m.scale_min = 0.7; m.scale_max = 1.2
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.25)); sc.add_point(Vector2(0.35, 1.0)); sc.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new(); ct.curve = sc; m.scale_curve = ct
	var gr := Gradient.new(); gr.set_color(0, Color(0.20, 0.16, 0.17)); gr.set_color(1, Color(0.52, 0.47, 0.46))
	var gt := GradientTexture1D.new(); gt.gradient = gr; m.color_ramp = gt
	g.process_material = m
	var s := SphereMesh.new(); s.radius = 0.38; s.height = 0.7; s.radial_segments = 8; s.rings = 4
	var sm := StandardMaterial3D.new(); sm.vertex_color_use_as_albedo = true; sm.roughness = 1.0
	s.material = sm; g.draw_pass_1 = s
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	return g

func _eye() -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return c.global_position if c else Vector3(0, 2, 0)

## Diagonal walls reach the next grid corner with a 6% stretch.
static func stretch(d: BuildingData, rot: int) -> float: return 1.06 if rot & 1 and BuildSystem.is_wall(d) else 1.0

# ---------------------------------------------------------------- models

## Builds or swaps the model for the current level.
func dress(b: Building, juicy: bool, leveled := false) -> void:
	if b.model: b.model.queue_free(); b.remove_child(b.model)
	b.model = ModelLib.building(b.data.id, b.level, Vector3(b.data.size.x, b.height(), b.data.size.y))
	b.model.name = "Model"
	b.add_child(b.model)
	b.meshes.clear(); b.spins.clear(); b.rolls.clear(); b.glows.clear(); b.flags.clear(); b.doors.clear(); b.door_y.clear()
	for n: Node in b.model.find_children("*", "Node3D", true, false):
		if n is MeshInstance3D: b.meshes.append(n)
		var s := String(n.name)
		# Anything on the aiming rig belongs to the turret code.
		var mine := b.data.id != "gatling" and not _aimed(n, b.model)
		# SirenController drives its own tower.
		if b.data.kind == "siren": continue
		if s.begins_with("Spin") and mine: b.spins.append(n)
		elif s == "Flag": b.flags.append(n)
		elif s.begins_with("Roll") and mine: b.rolls.append(n)
		elif s.begins_with("Glow") and n is MeshInstance3D: b.glows.append(n)
		elif s.begins_with("Door"): b.doors.append(n); b.door_y.append((n as Node3D).position.y)
	if b.data.kind == "core":
		_bell = b.part("Bell"); _hour = b.part("HandHour"); _minute = b.part("HandMin")
	if b.data.kind == "shield" and b.dome == null: _make_dome(b)
	if b.data.kind == "ammo": _ammo_ring(b)
	_shade(b)
	var full := Vector3(stretch(b.data, b.rot), 1, 1)
	b.model.scale = full
	if not juicy: return
	if b.tween: b.tween.kill()
	b.tween = b.create_tween()
	if leveled:
		b.flash = 1.0; _heat(b)
		b.model.scale = full * Vector3(1.22, 0.62, 1.22)
		b.tween.tween_property(b.model, "scale", full * Vector3(0.86, 1.22, 0.86), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		b.tween.tween_property(b.model, "scale", full, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		Audio.play_at(&"build_upgrade", b.position)
	else:
		b.model.scale = full * Vector3(0.7, 0.05, 0.7)
		b.tween.tween_property(b.model, "scale", full * Vector3(1.12, 0.84, 1.12), 0.12).set_ease(Tween.EASE_OUT)
		b.tween.tween_property(b.model, "scale", full, 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		Audio.play_at(&"build_place", b.position)
	if Game.fx: Game.fx.build_puff(b.position, b.data.size)

## One of a row going up or growing: the row rolls along like dominoes, and the notes climb with it.
func arrive(b: Building, delay: float, leveled: bool, i: int) -> void:
	if b.model == null or _headless: return
	var full := Vector3(stretch(b.data, b.rot), 1, 1)
	if b.tween: b.tween.kill()
	b.tween = b.create_tween()
	if not leveled: b.model.scale = full * 0.02
	if delay > 0.0: b.tween.tween_interval(delay)
	b.tween.tween_callback(_thump.bind(b, leveled, i))
	b.tween.tween_property(b.model, "scale", full * (Vector3(0.86, 1.22, 0.86) if leveled else Vector3(1.14, 0.8, 1.14)), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	b.tween.tween_property(b.model, "scale", full, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)

func _thump(b: Building, leveled: bool, i: int) -> void:
	if leveled: b.flash = 1.0; _heat(b); b.model.scale = Vector3(stretch(b.data, b.rot), 1, 1) * Vector3(1.22, 0.62, 1.22)
	# A long row overlaps with itself, so only every other wall speaks.
	if i % 2 == 0: Audio.play_at(&"build_upgrade" if leveled else &"build_place", b.position, -2.0 if i > 0 else 0.0, pow(2.0, Audio.PENTA[mini(i / 4, 5)] / 12.0) if leveled else minf(1.35, 0.94 + i * 0.018))
	if Game.fx: Game.fx.build_puff(b.position, b.data.size); Game.fx.shake(0.05, b.position)

## Repaired from afar.
func mended(b: Building, delay: float) -> void:
	if b.model == null or _headless: return
	if b.tween: b.tween.kill()
	var full := Vector3(stretch(b.data, b.rot), 1, 1); b.model.scale = full
	b.tween = b.create_tween()
	if delay > 0.0: b.tween.tween_interval(delay)
	b.tween.tween_callback(func() -> void:
		b.flash = 0.7; _heat(b); Audio.play_at(&"wrench", b.position, -3.0)
		if Game.fx: Game.fx.glint(b.center() + Vector3.UP * b.height() * 0.4, "usd"))
	b.tween.tween_property(b.model, "scale", full * Vector3(0.94, 1.1, 0.94), 0.09)
	b.tween.tween_property(b.model, "scale", full, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

static func _aimed(n: Node, root: Node) -> bool:
	var p := n.get_parent()
	while p and p != root:
		if p.name == &"Yaw" or p.name == &"Pitch": return true
		p = p.get_parent()
	return false

## How far this crate reaches: a faint chalk circle with a low hem of light that clears the grass, always there, wider with
## every level. Brighter for whoever crosses it or is running out of bullets, see _rings().
func _ammo_ring(b: Building) -> void:
	if _headless: return
	var m: MeshInstance3D = b.get_node_or_null(^"Reach")
	if m == null:
		m = MeshInstance3D.new(); m.name = "Reach"; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.top_level = true
		var mat := ShaderMaterial.new(); mat.shader = preload("res://assets/shaders/border.gdshader")
		mat.set_shader_parameter("custom_tint", true); mat.set_shader_parameter("tint", BuildGhost.AURA_COLOR); mat.set_shader_parameter("cover", 0.38); mat.set_shader_parameter("dash", 0.0)
		m.material_override = mat; b.add_child(m)
	var s := BuildBorder.Strip.new(); s.arc(Vector2(b.position.x, b.position.z), float(b.data.lv("radii", b.level, 8.0)), 0.0, TAU, 0.34, 0.95)
	m.mesh = s.commit(); m.global_transform = Transform3D.IDENTITY
	b.set_meta(&"ring", 1.0)  # New or wider: shows itself once.

const RING_LOW := 0.3
func _rings(dt: float) -> void:
	var p := Game.player; var low := false
	if p and is_instance_valid(p) and p.weapons and p.weapons.current_data():
		var id := p.weapons.current_id(); var left := p.weapons.reserve_of(id); low = left >= 0 and left < p.weapons.max_reserve(id) * RING_LOW
	for b in sys.of_kind("ammo"):
		var m := b.get_node_or_null(^"Reach") as MeshInstance3D
		if m == null: continue
		var want := 0.0; var up := float(b.get_meta(&"ring", 0.0))
		if p and is_instance_valid(p):
			var d := Vector2(p.global_position.x - b.position.x, p.global_position.z - b.position.z).length() - float(b.data.lv("radii", b.level, 8.0))
			if absf(d) < 2.0: want = 1.0
			elif low and d < 60.0: want = 0.75
		up = move_toward(up, want, dt * (5.0 if want > up else 0.8)); b.set_meta(&"ring", up)
		var mat: ShaderMaterial = m.material_override
		mat.set_shader_parameter("energy", 0.62 + 0.75 * up); mat.set_shader_parameter("curtain", 3.0 + 3.5 * up)

func _make_dome(b: Building) -> void:
	var m := MeshInstance3D.new(); var s := SphereMesh.new()
	var r := float(b.data.p("radius", 20.0)); s.radius = r; s.height = r * 2.0; s.radial_segments = 48; s.rings = 24
	var mat := ShaderMaterial.new(); mat.shader = DOME
	var none := PackedVector4Array(); none.resize(8); none.fill(Vector4(0, 1, 0, -100))
	b.set_meta(&"hits", none); mat.set_shader_parameter("hits", none)
	m.mesh = s; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(m); b.dome = m

## Ripple on the dome nearest to where the hit landed.
func dome_hit(s: Building, at: Vector3) -> void:
	if s.dome == null or _headless or _t - float(s.get_meta(&"rip", -1.0)) < 0.09: return
	s.set_meta(&"rip", _t)
	Audio.play_at(&"shield_hit", at, -6.0)
	var out := at - s.position + Vector3(randf_range(-3, 3), 1.5, randf_range(-3, 3)); out.y = maxf(out.y, 1.0)
	var d := s.global_basis.inverse() * out.normalized()
	var hits: PackedVector4Array = s.get_meta(&"hits")
	_dome_i = (_dome_i + 1) % 8
	hits[_dome_i] = Vector4(d.x, d.y, d.z, _t); s.set_meta(&"hits", hits)
	(s.dome.material_override as ShaderMaterial).set_shader_parameter("hits", hits)

# ---------------------------------------------------------------- damage feedback

## The Town Hall does not blink, it takes blows: whatever it lost since the last one lands at once, on every machine alike.
const BLOW_EVERY := 0.7
var _hall_was := -1.0; var _hall_top := 0.0; var _blow_t := 0.0; var _smoke_t := 0.0; var _hall_tween: Tween
func _pound(b: Building) -> void:
	var dt := sys.get_physics_process_delta_time(); _blow_t -= dt; _smoke_t -= dt
	# A new hall, a better one or a loaded run starts afresh.
	if _hall_was < 0.0 or _hall_top != b.max_hp() or RunSave.loading: _hall_was = b.hp; _hall_top = b.max_hp(); return
	var lost := (_hall_was - b.hp) / b.max_hp()
	if lost < 0.0: _hall_was = b.hp
	elif lost > 0.0005 and (_blow_t <= 0.0 or lost > 0.05): _hall_was = b.hp; _blow_t = BLOW_EVERY; _blow(b, lost)
	if _smoke_t > 0.0 or b.ratio() > 0.5 or Game.fx == null: return
	# Half gone it smokes, a quarter left and it burns.
	_smoke_t = 0.3; var dice := Audio.dice; var at := b.global_position + Vector3(dice.randf_range(-1.8, 1.8), dice.randf_range(3.2, 4.6), dice.randf_range(-1.8, 1.8))
	Game.fx.puff(at, Vector3(0.5, 2.6, 0.2), 1.5, Color(0.2, 0.17, 0.2, 0.75), 2.4)
	if b.ratio() < 0.25: Game.fx.puff(at + Vector3.DOWN * 0.6, Vector3(0.0, 1.8, 0.0), 0.9, Color("ff8a2a"), 0.7, 2.0)
## lost: share of the full health. A full crowd takes about one and a half percent a blow.
func _blow(b: Building, lost: float) -> void:
	var k := clampf(0.4 + lost * 32.0, 0.4, 1.0); var at := b.global_position
	if Game.hud and Game.hud.status: Game.hud.status.pound(k)
	if b.model == null: return
	b.flash = 0.55 + 0.45 * k; b.shake = 0.1 + 0.22 * k; _heat(b)
	if _hall_tween: _hall_tween.kill()
	var full := Vector3(stretch(b.data, b.rot), 1, 1); b.model.scale = full * Vector3(1.0 + 0.07 * k, 1.0 - 0.13 * k, 1.0 + 0.07 * k)
	_hall_tween = b.create_tween(); _hall_tween.tween_property(b.model, "scale", full, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	Audio.play_at(&"build_hit", at, 5.0 * k, Audio.dice.randf_range(0.5, 0.58)); Audio.play_at(&"explode_shell", at, -9.0 + 7.0 * k, Audio.dice.randf_range(0.7, 0.78))
	if Game.fx == null: return
	Game.fx.shake(0.16 + 0.3 * k, at); Game.fx.build_puff(at, Vector2(b.data.size) * 0.9)
	# Splinters fly off the side they stand on.
	var side := Vector3.FORWARD; var i := Game.horde.find_target(at, 12.0) if Game.horde else -1
	if i >= 0: side = Vector3(Game.horde.px[i] - at.x, 0, Game.horde.pz[i] - at.z).normalized()
	Game.fx.thud(at + side * 3.0 + Vector3.UP * 1.6, side, Color("c98a4b"), 1.0 + 2.0 * k)
	Game.fx.text(at + Vector3.UP * 6.4, "-%d%%" % maxi(1, roundi(lost * 100.0)), Color("ff4a3a"))

func hurt(b: Building, amount: float) -> void:
	if b.data.kind == "core": return
	# Chewing is a steady trickle, so blink at most three times a second instead of glowing white.
	if b.flash > 0.02 or _headless: return
	if b.position.distance_squared_to(_eye()) > NEAR * NEAR: return
	b.flash = clampf(0.35 + amount / b.max_hp() * 6.0, 0.35, 1.0)
	b.shake = clampf(0.03 + amount / b.max_hp() * 1.5, 0.03, 0.22)
	_heat(b)
	Audio.play_at(&"build_hit", b.position, -6.0, Audio.dice.randf_range(0.9, 1.1))

func _heat(b: Building) -> void:
	if not _hot.has(b): _hot.append(b)

const DARK := Color(0.36, 0.38, 0.47)
func _shade(b: Building) -> void:
	for m in b.meshes: m.set_instance_shader_parameter(&"tint", Color.WHITE if b.powered else DARK)
	if not b.powered: for g in b.glows: g.set_instance_shader_parameter(&"tint", DARK * 0.5)
## The lights go out, or come back.
func power(off: Array[Building], on: Array[Building]) -> void:
	if _headless: return
	for b in off + on: _shade(b)
	_near.clear(); _t_near = 0.0
	if sys._quiet or RunSave.loading: return
	if not off.is_empty(): Audio.play_at(&"dread_close", off[0].position, -8.0, 1.5)
	elif not on.is_empty(): Audio.play_at(&"build_upgrade", on[0].position)
var _signs: MultiMesh
## A bolt that blinks over every machine without power.
func _draw_signs() -> void:
	if _signs == null:
		_signs = MultiMesh.new(); _signs.transform_format = MultiMesh.TRANSFORM_3D
		var q := QuadMesh.new(); q.size = Vector2(1.5, 1.5); var m := StandardMaterial3D.new()
		m.albedo_texture = Glyphs._pic("bolt")[0]; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.32, 0.28); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; q.material = m
		_signs.mesh = q; _signs.instance_count = 64; _signs.visible_instance_count = 0; _add_mm(_signs)
	var n := 0; var size := 1.0 if fmod(_t, 1.2) < 0.8 else 0.0
	if size > 0.0:
		for b in sys.in_radius(_eye(), BAR_RANGE):
			if b.powered or n >= 64: continue
			_signs.set_instance_transform(n, Transform3D(Basis.IDENTITY, b.position + Vector3.UP * (b.height() + 1.7))); n += 1
	_signs.visible_instance_count = n

## Selling folds the building up, destruction tips it over into rubble.
func farewell(b: Building, destroyed: bool) -> void:
	_near.erase(b); _hot.erase(b); _moving.erase(b)
	if b.dome: b.dome.visible = false
	if b.has_node(^"Reach"): b.get_node(^"Reach").hide()
	if b.tween: b.tween.kill()
	if _headless or b.model == null: b.queue_free(); return
	var far := b.position.distance_squared_to(_eye()) > 140.0 * 140.0
	if far: b.queue_free(); return
	if Game.fx: Game.fx.build_puff(b.position, b.data.size)
	b.tween = b.create_tween()
	if destroyed:
		Audio.play_at(&"build_break", b.position)
		if Game.fx: Game.fx.shake(clampf(b.data.size.length() * 0.05, 0.1, 0.5), b.position)
		_burst(b)
		var h := b.height()
		b.tween.set_parallel()
		b.tween.tween_property(b.model, "rotation", Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.3, 0.3)), 0.5).set_ease(Tween.EASE_IN)
		b.tween.tween_property(b.model, "position:y", -h - 0.6, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		b.tween.tween_property(b.model, "scale", Vector3(1.12, 0.6, 1.12), 0.6)
	else:
		Audio.play_at(&"build_sell", b.position)
		b.tween.tween_property(b.model, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
		b.tween.tween_property(b.model, "scale", Vector3(0.02, 0.02, 0.02), 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	b.tween.chain().tween_callback(b.queue_free)

## The Town Hall falls and stays as a ruin behind the end screen: the node is still referenced everywhere.
func ruin(b: Building) -> void:
	_near.erase(b); _hot.erase(b); _moving.erase(b)
	if _headless or b.model == null: return
	if b.tween: b.tween.kill()
	for g in b.glows: if is_instance_valid(g): g.visible = false
	for m in b.meshes: m.set_instance_shader_parameter(&"flash", 0.0)
	Audio.play_at(&"build_break", b.position, 6.0, 0.7)
	if Game.fx:
		Game.fx.build_puff(b.position, b.data.size * 1.6); Game.fx.explosion(b.center(), 8.0, &"fire"); Game.fx.shake(1.2, b.position)
	_burst(b)
	b.tween = b.create_tween().set_parallel()
	b.tween.tween_property(b.model, "rotation", Vector3(0.13, 0.05, -0.17), 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	b.tween.tween_property(b.model, "position:y", -b.height() * 0.38, 1.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	b.tween.tween_property(b.model, "scale", Vector3(1.1, 0.72, 1.1), 1.2).set_ease(Tween.EASE_IN)
	b.tween.chain().tween_callback(func() -> void:
		_burst(b)
		if Game.fx: Game.fx.build_puff(b.position, b.data.size * 2.0); Game.fx.shake(0.6, b.position))

const RUBBLE: Array[Color] = [Color("#b5763f"), Color("#7d4b2a"), Color("#a79f97"), Color("#8b95a3"), Color("#d99f5f")]
func _burst(b: Building) -> void:
	var n := clampi(int(b.data.size.x * b.data.size.y * 1.3) + 4, 8, 30)
	var steel := b.data.kind in ["turret", "wall"] and b.data.id != "wood_wall" and b.data.id != "watchtower"
	for k in n:
		var i := _next_chunk; _next_chunk = (_next_chunk + 1) % CHUNKS
		var off := Vector3(randf_range(-0.5, 0.5) * b.data.size.x, 0, randf_range(-0.5, 0.5) * b.data.size.y)
		_cp[i] = b.position + off.rotated(Vector3.UP, b.yaw()) + Vector3.UP * randf_range(0.3, 1.0) * b.height() * 0.8
		_cv[i] = Vector3(off.x, 0, off.z).rotated(Vector3.UP, b.yaw()).normalized() * randf_range(1.0, 5.0) + Vector3.UP * randf_range(2.0, 7.0)
		_cr[i] = Vector3(randf(), randf(), randf()) * TAU
		_cl[i] = randf_range(1.6, 2.8); _cs[i] = randf_range(0.6, 1.5); _cy[i] = b.position.y + 0.15
		# Vertex colors reach the shader as linear values.
		_chunks.set_instance_color(i, (RUBBLE[randi_range(2, 3)] if steel else RUBBLE[randi() % 5]).srgb_to_linear())
	_live_chunks = CHUNKS
	_chunks.visible_instance_count = CHUNKS

# ---------------------------------------------------------------- the loop

func _process(dt: float) -> void:
	if _headless: _gates(dt); return
	_t += dt; _t_near -= dt; _t_glow += dt; _t_bar -= dt
	if _t_near <= 0.0: _t_near = 0.3; _pick_near()
	_ambient(dt)
	_hall()
	_react(dt)
	_gates(dt)
	_rings(dt)
	if _t_bar <= 0.0: _t_bar = 0.08; _draw_bars(); _draw_signs()
	if _live_chunks > 0: _fly(dt)
	for s in sys.of_kind("shield"):
		if s.dome == null: continue
		var m: ShaderMaterial = s.dome.material_override
		var up: float = move_toward(s.get_meta(&"up", 0.0), 0.0 if s.shield_down or not s.powered else 1.0, dt * 2.5); s.set_meta(&"up", up)
		m.set_shader_parameter("now", _t); m.set_shader_parameter("up", up)
		m.set_shader_parameter("power", s.shield_hp / BuildPassives.shield_max(s))

func _pick_near() -> void:
	_near.clear()
	var smoky: Array[Building] = []
	var eye := _eye()
	for b in sys.in_radius(eye, NEAR):
		if b.powered and not b.custom_anim and not (b.spins.is_empty() and b.rolls.is_empty() and b.flags.is_empty() and b.glows.is_empty()): _near.append(b)
		if b.ratio() < 0.4 and not b.data.walkable: smoky.append(b)
	if smoky.size() > SMOKES:
		smoky.sort_custom(func(a: Building, c: Building) -> bool: return a.position.distance_squared_to(eye) < c.position.distance_squared_to(eye))
	for i in SMOKES:
		var on := i < smoky.size()
		_smoke[i].emitting = on
		if on: _smoke[i].global_position = smoky[i].position + Vector3.UP * smoky[i].height() * 0.75

func _ambient(dt: float) -> void:
	var s := Game.siren
	var calm := s == null or s.relaxed
	var glow := _t_glow > 0.07
	if glow: _t_glow = 0.0
	for b in _near:
		if b.dead: continue
		var want := 1.4
		match b.data.kind:
			"hazard": want = 0.0 if calm else 15.0
			"turret": want = 0.3 if calm else 1.6
			"overclock", "orbital": want = 2.4
		b.spin_rate = lerpf(b.spin_rate, want, minf(1.0, dt * 2.0))
		if b.spin_rate > 0.01:
			var a := b.spin_rate * dt; var sgn := 1.0
			for n in b.spins: n.rotate_object_local(Vector3.UP, a * sgn); sgn = -sgn
			sgn = 1.0
			for n in b.rolls: n.rotate_object_local(Vector3.RIGHT, a * sgn); sgn = -sgn
		for n in b.flags: n.rotation.y = 0.28 * sin(_t * 2.1 + b.uid) + 0.10 * sin(_t * 5.3)
		if glow and not b.glows.is_empty():
			var k := 0.95 + 0.45 * sin(_t * (2.0 if calm else 3.6) + b.uid * 1.7)
			for g in b.glows: g.set_instance_shader_parameter(&"tint", Color(k, k, k))

## The clock shows the run time. The bell rings while the hall is under attack.
func _hall() -> void:
	var b := sys.town_hall
	if b == null or b.model == null: return
	if not _headless: _pound(b)
	if _hour: _hour.rotation.z = GameState.run_time / 43200.0 * TAU
	if _minute: _minute.rotation.z = GameState.run_time / 3600.0 * TAU
	if _bell: _bell.rotation.x = sin(_t * 6.5) * (0.03 + 0.65 * clampf(1.0 - (sys.clock - b.last_hurt) / 4.0, 0.0, 1.0))

func _react(dt: float) -> void:
	for i in range(_hot.size() - 1, -1, -1):
		var b := _hot[i]
		b.flash = maxf(0.0, b.flash - dt * 3.0); b.shake = maxf(0.0, b.shake - dt * 0.35)
		for m in b.meshes: m.set_instance_shader_parameter(&"flash", b.flash * b.flash)
		var j := b.shake
		b.model.position = Vector3(sin(_t * 71.0 + b.uid) * j, 0, cos(_t * 63.0 + b.uid) * j)
		if b.flash <= 0.0 and b.shake <= 0.0: _hot.remove_at(i)

## Doors slide up for players and soldiers.
func _gates(dt: float) -> void:
	_t_gate -= dt
	if _t_gate <= 0.0:
		_t_gate = 0.12
		var gates := sys.of_kind("gate")
		if not gates.is_empty():
			var pals := PackedVector3Array()
			for k in Game.players:
				var p := Game.players[k]
				if is_instance_valid(p) and p.is_inside_tree(): pals.append(p.global_position)
			if Game.units: pals.append_array(Game.units.soldier_positions())
			for g in gates: g.open_want = 0.0
			for p in pals:
				for g in gates:
					if g.open_want == 0.0 and absf(p.x - g.position.x) < 4.5 and absf(p.z - g.position.z) < 4.5 and g.edge_distance(p) < 2.6: g.open_want = 1.0
			for g in gates:
				if g.open != g.open_want and not _moving.has(g):
					_moving.append(g); Audio.play_at(&"gate", g.position, -8.0, 1.1 if g.open_want > 0.0 else 0.9)
	for i in range(_moving.size() - 1, -1, -1):
		var g := _moving[i]
		g.open = move_toward(g.open, g.open_want, dt * (4.5 if g.open_want > 0.0 else 2.5))
		var e := smoothstep(0.0, 1.0, g.open) * (2.15 + 0.1 * g.level)
		for k in g.doors.size(): g.doors[k].position.y = g.door_y[k] + e
		if g.open == g.open_want: _moving.remove_at(i)

func _draw_bars() -> void:
	var eye := _eye(); var n := 0
	for b in sys.in_radius(eye, BAR_RANGE):
		var r := b.ratio()
		if r >= 0.995 or b.data.kind == "siren": continue
		var d := b.position.distance_to(eye)
		var fade := clampf((BAR_RANGE - d) / 10.0, 0.0, 1.0)
		_bars.set_instance_transform(n, Transform3D(Basis.IDENTITY, b.position + Vector3.UP * (b.height() + 0.55)))
		_bars.set_instance_custom_data(n, Color(r, fade, 0, 0))
		n += 1
		if n >= BARS: break
	_bars.visible_instance_count = n

func _fly(dt: float) -> void:
	var live := 0
	for i in CHUNKS:
		if _cl[i] <= 0.0: _chunks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0))); continue
		live += 1
		_cl[i] -= dt
		var p := _cp[i]; var v := _cv[i]
		v.y -= 20.0 * dt; p += v * dt
		if p.y < _cy[i]: p.y = _cy[i]; v = Vector3(v.x * 0.55, absf(v.y) * 0.32 if absf(v.y) > 1.2 else 0.0, v.z * 0.55)
		else: _cr[i] += Vector3(5.0, 3.0, 4.0) * dt
		_cp[i] = p; _cv[i] = v
		_chunks.set_instance_transform(i, Transform3D(Basis.from_euler(_cr[i]).scaled(Vector3.ONE * _cs[i] * minf(1.0, _cl[i] * 3.0)), p))
	_live_chunks = live
	if live == 0: _chunks.visible_instance_count = 0
