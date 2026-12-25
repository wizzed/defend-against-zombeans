class_name EnvironmentController extends Node3D
## Sky, sun, fog, grading and the mood of the valley. Reads Game.siren and GameState itself.
## Four moods are blended by weight, so any volume gives an in-between look:
## x relax (sunny azure), y low (golden dusk), z high (burnt orange storm), w boss (crimson).
const MOODS := {
	"relax": {
		"sun": Color(1.0, 0.925, 0.77), "sun_e": 1.55, "sun_rot": Vector2(-47, 38), "disc": Vector2(-33, 28), "amb": Color(0.70, 0.78, 0.92), "amb_e": 0.72,
		"top": Color("3389e2"), "hor": Color("b4e4fa"), "gnd": Color("8fc0a0"), "disc_col": Color(1.0, 0.95, 0.78),
		"c_lit": Color("ffffff"), "c_shade": Color("b9d6f0"), "cover": 0.24, "stars": 0.0, "storm": 0.0, "beacon": 0.0,
		"fog": Color("bfe3f2"), "fog_d": 0.55, "fog_a": 110.0, "fog_b": 620.0,
		"tint": Vector3(1.0, 1.0, 1.0), "grass": Vector3(1.0, 1.0, 1.0), "sat": 1.05, "ember": 0.6,
		"con": 1.04, "gsat": 1.10, "exp": 1.0, "glow": 0.34, "motes": 0.6, "embers": 0.0, "mote_col": Color(1.0, 0.98, 0.85, 0.75)},
	"low": {
		"sun": Color(1.0, 0.74, 0.44), "sun_e": 1.7, "sun_rot": Vector2(-31, 52), "disc": Vector2(-11, 40), "amb": Color(0.66, 0.60, 0.74), "amb_e": 0.60,
		"top": Color("4f79b4"), "hor": Color("ffca7e"), "gnd": Color("a98a5a"), "disc_col": Color(1.0, 0.80, 0.42),
		"c_lit": Color("ffe3b0"), "c_shade": Color("b4869a"), "cover": 0.44, "stars": 0.0, "storm": 0.15, "beacon": 0.15,
		"fog": Color("dfa987"), "fog_d": 0.58, "fog_a": 90.0, "fog_b": 620.0,
		"tint": Vector3(0.90, 0.82, 0.72), "grass": Vector3(1.0, 0.93, 0.80), "sat": 0.92, "ember": 0.9,
		"con": 1.05, "gsat": 1.08, "exp": 1.0, "glow": 0.38, "motes": 1.0, "embers": 0.08, "mote_col": Color(1.0, 0.80, 0.45, 0.8)},
	"high": {
		"sun": Color(1.0, 0.66, 0.42), "sun_e": 1.50, "sun_rot": Vector2(-27, 60), "disc": Vector2(-6, 46), "amb": Color(0.50, 0.53, 0.74), "amb_e": 0.62,
		"top": Color("20242f"), "hor": Color("ff8a38"), "gnd": Color("3d2f33"), "disc_col": Color(1.0, 0.50, 0.16),
		"c_lit": Color("d9713f"), "c_shade": Color("2b2c38"), "cover": 0.64, "stars": 0.0, "storm": 0.7, "beacon": 1.0,
		"fog": Color("8a5148"), "fog_d": 0.62, "fog_a": 85.0, "fog_b": 520.0,
		"tint": Vector3(0.66, 0.62, 0.68), "grass": Vector3(0.95, 0.88, 0.86), "sat": 0.72, "ember": 1.5,
		"con": 1.09, "gsat": 1.12, "exp": 1.04, "glow": 0.42, "motes": 0.5, "embers": 0.55, "mote_col": Color(1.0, 0.62, 0.35, 0.6)},
	"boss": {
		"sun": Color(1.0, 0.52, 0.48), "sun_e": 1.35, "sun_rot": Vector2(-36, 20), "disc": Vector2(-17, 12), "amb": Color(0.50, 0.46, 0.80), "amb_e": 0.62,
		"top": Color("0d060e"), "hor": Color("c3212b"), "gnd": Color("220c14"), "disc_col": Color(1.0, 0.30, 0.22),
		"c_lit": Color("a3242e"), "c_shade": Color("1a0a14"), "cover": 0.58, "stars": 0.8, "storm": 0.8, "beacon": 0.5,
		"fog": Color("4d1a2c"), "fog_d": 0.82, "fog_a": 85.0, "fog_b": 480.0,
		"tint": Vector3(0.58, 0.54, 0.70), "grass": Vector3(0.80, 0.80, 0.95), "sat": 0.50, "ember": 2.2,
		"con": 1.10, "gsat": 1.12, "exp": 1.08, "glow": 0.45, "motes": 0.2, "embers": 1.0, "mote_col": Color(1.0, 0.4, 0.35, 0.6)},
}
## The Dawn Engine's morning, laid over whatever the Siren made of the sky. Keys left out stay as they are.
const DAWN := {
	"sun": Color(1.0, 0.86, 0.60), "sun_e": 1.85, "amb": Color(0.86, 0.80, 0.82), "amb_e": 0.80,
	"top": Color("4c9be6"), "hor": Color("ffe2a0"), "gnd": Color("c9b27a"), "disc_col": Color(1.0, 0.90, 0.60), "c_lit": Color("fff3d2"), "c_shade": Color("e6b98f"),
	"cover": 0.26, "stars": 0.0, "storm": 0.0, "fog": Color("f5d9a0"), "fog_d": 0.50, "fog_a": 110.0, "fog_b": 640.0,
	"tint": Vector3(1.05, 0.99, 0.88), "grass": Vector3(1.04, 1.02, 0.90), "sat": 1.08, "ember": 0.6, "gsat": 1.12, "exp": 1.0, "glow": 0.34, "motes": 1.0, "embers": 0.0, "mote_col": Color(1.0, 0.88, 0.50, 0.9)}
## Boss time, see BossOmen: a cold night with the moon of whoever waits standing behind it, laid over everything else until somebody
## rings. No other look is blue. DYED: how much of the boss's own colour goes into each of them.
const OMEN := {
	"sun": Color(0.66, 0.74, 1.0), "sun_e": 1.15, "amb": Color(0.50, 0.56, 0.96), "amb_e": 0.80,
	"top": Color("080b24"), "hor": Color("4a55a8"), "gnd": Color("1a1d42"), "disc_col": Color("20264c"), "c_lit": Color("6f7cc4"), "c_shade": Color("12152f"),
	"cover": 0.46, "stars": 1.0, "storm": 0.45, "beacon": 0.0, "fog": Color("343c82"), "fog_d": 0.74, "fog_a": 80.0, "fog_b": 470.0,
	"tint": Vector3(0.54, 0.60, 0.86), "grass": Vector3(0.82, 0.92, 1.05), "sat": 0.62, "con": 1.07, "gsat": 1.10, "exp": 1.06, "glow": 0.45, "motes": 1.0, "embers": 0.0, "mote_col": Color(1, 1, 1, 0.9)}
const DYED := {"hor": 0.12, "fog": 0.09, "c_lit": 0.16, "mote_col": 1.0, "amb": 0.05}
const ORDER: Array[String] = ["relax", "low", "high", "boss"]

## Current blend, sums to 1. Audio and UI may read it.
var mood := Vector4(1, 0, 0, 0)
## Set to a mood name to pin it (menus, screenshots). "" follows the game.
var pinned := ""
var sun: DirectionalLight3D
var env: Environment
var _sky: ShaderMaterial
var _dome: MeshInstance3D; var _glint: ShaderMaterial; var _glint_now := {}; var _detail := -1
var _cloud_mat: ShaderMaterial
var _clouds: Array[Node3D] = []
var _motes: GPUParticles3D
var _embers: GPUParticles3D
var _mote_mat: StandardMaterial3D
var _flash := 0.0; var _lit := 0.0
var _flash_col := Color(0.8, 0.86, 1.0)
var _bolt_t := 4.0
var _clock := 0.0
var _applied := Vector4.ZERO
## Set by the Dawn Engine, 0..1. Eased here, and held back in the boss fight so the crimson still reads.
var dawn := 0.0
var _day := 0.0
var _day_applied := 0.0
## Set by BossOmen, which eases it: how much of the night is there, whose colour, and where and how big (metres) its moon stands.
var omen := 0.0; var omen_col := Color.WHITE; var omen_at := Vector3.ZERO; var omen_r := 60.0
var _omen_applied := 0.0
var _p := {}

## Machines without Vulkan or Metal fall back to OpenGL, which draws the same world darker. This evens it out.
var _old := RenderingServer.get_current_rendering_method() == "gl_compatibility"
var _old_e := 2.0 if _old else 1.0; var _old_x := 1.25 if _old else 1.0
func _enter_tree() -> void:
	Game.env = self; Thrift.first_pick(); add_child(Thrift.new())
	sun = DirectionalLight3D.new(); sun.name = "Sun"; add_child(sun)
	sun.light_angular_distance = 0.0
	env = Environment.new()
	_sky = ShaderMaterial.new(); _sky.shader = load("res://assets/shaders/sky_dome.gdshader")
	_sky.set_shader_parameter("noise_tex", Terrain._mipped("ground_paint"))
	_glint = ShaderMaterial.new(); _glint.shader = load("res://assets/shaders/sky_glint.gdshader")
	var s := Sky.new(); s.radiance_size = Sky.RADIANCE_SIZE_32; s.sky_material = _glint; s.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; env.sky = s
	# Godot counts it as see-through (it writes no depth), so it comes after everything solid by itself. Among the see-through things it has to be
	# the first: drawn last it lay over every damage number, name, beam and flash in front of the open sky (test_sky).
	var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 24; ball.rings = 12; ball.material = _sky; _sky.render_priority = -128
	_dome = MeshInstance3D.new(); _dome.name = "Sky"; _dome.mesh = ball; _dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _dome.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0); add_child(_dome)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# A curve with a shoulder: stacked light rolls off in its own colour instead of clipping to white. Filmic with a white of 3
	# stays within a few percent of linear up to half brightness, so the toy colours are what they were. ACES washed them out.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 3.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.05; env.glow_bloom = 0.02; env.glow_hdr_luminance_cap = 4.0
	for l in 7: env.set_glow_level(l, [0.0, 0.6, 0.9, 0.7, 0.4, 0.0, 0.0][l])
	env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_sky_affect = 0.0; env.fog_depth_curve = 1.1
	env.adjustment_enabled = true
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	_make_clouds(); _make_motes()
	_apply_settings()
	Settings.changed.connect(func(_k: String) -> void: _apply_settings())
	mood = _target(); _apply()

func _exit_tree() -> void:
	if Game.env == self: Game.env = null

# ---------------------------------------------------------------- public

## Seconds between two flashes at least. More than three a second can cause seizures.
const FLASH_GAP := 0.4
var _flash_at := -9.0
## Light up the sky for a moment: big explosions, the finale. 1 is the most there is; the player's flash setting scales it.
func flash(strength := 1.0, color := Color(0.8, 0.86, 1.0)) -> void:
	strength = clampf(strength, 0.0, 1.0) * FXManager.soft()
	if strength <= _flash or _clock - _flash_at < FLASH_GAP: return
	_flash_at = _clock; _flash = strength; _flash_col = color
	_sky.set_shader_parameter("flash_col", _v(color))
	_sky.set_shader_parameter("flash_dir", Vector3(randf_range(-1, 1), randf_range(0.15, 0.6), randf_range(-1, 1)))
## Distant lightning with its thunder.
func lightning() -> void:
	flash(randf_range(0.5, 0.8))
	get_tree().create_timer(randf_range(0.4, 1.6)).timeout.connect(func() -> void: Audio.play(&"thunder", -6.0, Audio.dice.randf_range(0.85, 1.1)))

## Jump to the current target mood without blending.
func snap() -> void: mood = _target(); _day = _day_goal(); _apply()
func _night() -> float: return omen if pinned == "" else 0.0
func _day_goal() -> float: return clampf(dawn, 0.0, 1.0) * (0.9 - 0.55 * mood.w)

# ---------------------------------------------------------------- mood

func _target() -> Vector4:
	if pinned != "": return Vector4(float(pinned == "relax"), float(pinned == "low"), float(pinned == "high"), float(pinned == "boss"))
	if GameState.phase == GameState.Phase.BOSS or (Game.siren and Game.siren.dead and GameState.active()): return Vector4(0, 0, 0, 1)
	if GameState.phase == GameState.Phase.DEFEAT: return Vector4(0, 0, 0.5, 0.5)
	if Game.siren == null or Game.siren.relaxed or GameState.phase == GameState.Phase.VICTORY: return Vector4(1, 0, 0, 0)
	var v := Game.siren.effective()
	var hot := smoothstep(110.0, 330.0, v); var wake := smoothstep(0.0, 40.0, v)
	return Vector4(1.0 - wake, wake * (1.0 - hot), wake * hot, 0)

func _process(dt: float) -> void:
	_clock += dt
	mood = mood.lerp(_target(), 1.0 - exp(-dt * 0.9))
	_day = lerpf(_day, _day_goal(), 1.0 - exp(-dt * 0.7))
	if (mood - _applied).length_squared() > 1e-7 or absf(_day - _day_applied) > 0.0005 or _night() != _omen_applied: _apply()
	var stormy := (mood.z * 0.5 + mood.w) * (1.0 - _day * 0.9)
	_bolt_t -= dt * stormy
	if _bolt_t < 0.0: _bolt_t = randf_range(2.5, 9.0); lightning()
	# One swell and an even fade. Never a flicker: this is the whole screen.
	_flash = maxf(0.0, _flash - dt * 1.7); _lit = move_toward(_lit, _flash, dt * (9.0 if _flash > _lit else 1.7))
	var f := _lit
	_sky.set_shader_parameter("clock", _clock); _sky.set_shader_parameter("flash", f)
	_cloud_mat.set_shader_parameter("flash", _v(_flash_col) * f * 0.8)
	env.ambient_light_energy = (_num("amb_e") + f * 0.45) * _old_e
	for c in _clouds:
		c.rotation.y += dt * float(c.get_meta("v")) * (1.0 + stormy * 3.0)
		# None of them may sail across the face of whoever waits in the north.
		if _omen_applied > 0.0 or c.position.y > 0.0: c.position.y = 120.0 * _omen_applied * (1.0 - smoothstep(0.14, 0.42, absf(wrapf(c.rotation.y, -PI, PI))))
	var cam := get_viewport().get_camera_3d()
	if cam:
		_motes.global_position = cam.global_position; _embers.global_position = cam.global_position
		# The moon stays right behind the shape, wherever one looks from.
		if _omen_applied > 0.0:
			var to := omen_at - Vector3.UP * omen_r * 2.0 * (1.0 - _omen_applied) - cam.global_position
			_sky.set_shader_parameter("omen_dir", to.normalized()); _sky.set_shader_parameter("omen_size", clampf(atan(omen_r / maxf(1.0, to.length())), 0.10, 0.42))

func _num(k: String) -> float: return _p[k]
static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

## Weighted mix of every mood parameter. Colors mix in linear light.
func _apply() -> void:
	_applied = mood
	_p.clear()
	var sum := mood.x + mood.y + mood.z + mood.w
	for k: String in MOODS.relax:
		var acc = null
		for i in 4:
			var w := mood[i] / sum; var v = MOODS[ORDER[i]][k]
			if v is Color: v = (v as Color).srgb_to_linear()
			acc = v * w if acc == null else acc + v * w
		_p[k] = acc
	var air := SeedTwist.look() if pinned == "" else {}; var w_air := 0.72 - 0.4 * mood.w - 0.12 * mood.z
	for k: String in air:
		var v = air[k]
		if v is Color: v = (v as Color).srgb_to_linear()
		_p[k] = _p[k] * (1.0 - w_air) + v * w_air
	_day_applied = _day
	if _day > 0.0005:
		for k: String in DAWN:
			var v = DAWN[k]
			if v is Color: v = (v as Color).srgb_to_linear()
			_p[k] = _p[k] * (1.0 - _day) + v * _day
	_omen_applied = _night(); _sky.set_shader_parameter("omen", _omen_applied)
	if _omen_applied > 0.0:
		var dye := omen_col.srgb_to_linear(); _sky.set_shader_parameter("omen_col", _v(dye))
		for k: String in OMEN:
			var v = OMEN[k]
			if v is Color:
				var a: float = v.a; v = (v as Color).srgb_to_linear().lerp(dye, DYED.get(k, 0.0)); v.a = a
			_p[k] = _p[k] * (1.0 - _omen_applied) + v * _omen_applied
	sun.light_color = (_p.sun as Color).linear_to_srgb(); sun.light_energy = _p.sun_e
	sun.rotation_degrees = Vector3(_p.sun_rot.x, _p.sun_rot.y, 0)
	var disc := Basis.from_euler(Vector3(deg_to_rad(_p.disc.x), deg_to_rad(_p.disc.y), 0)).z
	env.ambient_light_color = (_p.amb as Color).linear_to_srgb(); env.ambient_light_energy = _p.amb_e * _old_e
	env.fog_light_color = (_p.fog as Color).linear_to_srgb(); env.fog_density = _p.fog_d
	env.fog_depth_begin = _p.fog_a; env.fog_depth_end = _p.fog_b
	env.adjustment_contrast = _p.con * 1.03; env.adjustment_saturation = _p.gsat * 1.11; env.tonemap_exposure = _p.exp * _old_x
	env.glow_intensity = _p.glow
	for pair: Array in [["top", "top"], ["horizon", "hor"], ["ground", "gnd"], ["sun_col", "disc_col"], ["cloud_lit", "c_lit"], ["cloud_shade", "c_shade"]]:
		_sky.set_shader_parameter(pair[0], _v(_p[pair[1]]))
	for k: String in ["cover", "stars", "storm", "beacon"]: _sky.set_shader_parameter(k, _p[k])
	_sky.set_shader_parameter("sun_dir", disc)
	# Metal does not need to know about every shade in between.
	var fresh := {"top": _v(_p.top), "horizon": _v(_p.hor), "ground": _v(_p.gnd), "sun_col": _v(_p.disc_col), "sun_dir": disc}
	if _glint_now.is_empty() or fresh.keys().any(func(k: String) -> bool: return (fresh[k] as Vector3).distance_to(_glint_now[k]) > 0.12):
		_glint_now = fresh; for k: String in fresh: _glint.set_shader_parameter(k, fresh[k])
	_cloud_mat.set_shader_parameter("lit", _v(_p.c_lit)); _cloud_mat.set_shader_parameter("shade", _v(_p.c_shade))
	_cloud_mat.set_shader_parameter("sun_dir", disc); _cloud_mat.set_shader_parameter("air", _v(_p.hor))
	_motes.amount_ratio = _p.motes; _motes.visible = _p.motes > 0.02 and _detail > 0
	_embers.amount_ratio = maxf(_p.embers, 0.01); _embers.visible = _p.embers > 0.02 and _detail > 0
	_mote_mat.albedo_color = _p.mote_col
	if Game.terrain: Game.terrain.set_mood(_p.tint, _p.grass, _p.sat, _p.ember)

# ---------------------------------------------------------------- settings

## Mist and smoke that drift all the time: not for the smallest machines.
func _still(d: int) -> void:
	for p: GPUParticles3D in Game.terrain.find_children("*", "GPUParticles3D", true, false): if not p.one_shot: p.visible = d > 0; p.emitting = d > 0
func _apply_settings() -> void:
	var q := int(Settings.get_v("shadows"))
	sun.shadow_enabled = q > 0
	# The horde is thousands of small casters: two cascades keep the shadow pass affordable
	# and the short range keeps bean shadows round.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# High: four times the pixels, softer edges, and the far half of the field gets shadows too.
	sun.directional_shadow_max_distance = [70.0, 70.0, 130.0, 200.0][clampi(q, 0, 3)]
	sun.directional_shadow_split_1 = 0.07 if q >= 3 else 0.09 if q == 2 else 0.25
	sun.directional_shadow_split_2 = 0.19 if q >= 3 else 0.24; sun.directional_shadow_split_3 = 0.46 if q >= 3 else 0.52
	sun.directional_shadow_blend_splits = q >= 2
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.6; sun.shadow_blur = 1.2
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q >= 3 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q == 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 8192][clampi(q, 0, 3)], true)
	env.glow_enabled = bool(Settings.get_v("glow")); env.fog_enabled = bool(Settings.get_v("fog"))
	var d := clampi(int(Settings.get_v("detail")), 0, 3); var vp := get_viewport()
	if vp:
		Thrift.dress(vp)
	if d != _detail:
		_detail = d; if Game.terrain and Game.terrain.is_node_ready(): Game.terrain.set_detail(d); _still(d)
		for i in _clouds.size(): _clouds[i].visible = d >= 2 or i % 2 == 0

# ---------------------------------------------------------------- set dressing

func _make_clouds() -> void:
	_cloud_mat = ShaderMaterial.new(); _cloud_mat.shader = load("res://assets/shaders/cloud.gdshader")
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for k in 24:
		var arm := Node3D.new(); arm.rotation.y = (k + rng.randf_range(-0.3, 0.3)) * TAU / 24.0
		arm.set_meta("v", rng.randf_range(0.0018, 0.0042))
		var m := MeshInstance3D.new(); m.mesh = PropLib.mesh("cloud_a" if k % 2 == 0 else "cloud_b"); m.material_override = _cloud_mat
		var size := m.mesh.get_aabb().get_longest_axis_size()
		m.scale = Vector3.ONE * rng.randf_range(30.0, 74.0) / maxf(size, 0.1)
		m.position = Vector3(0, rng.randf_range(90.0, 190.0), -rng.randf_range(170.0, 420.0)); m.rotation.y = rng.randf_range(-0.6, 0.6)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(m); add_child(arm); _clouds.append(arm)

func _make_motes() -> void:
	_mote_mat = _dot_material(false)
	_motes = _emitter(150, 7.0, Vector3(17, 6, 17), _mote_mat, 0.045, Vector3(0.25, 0.06, 0.1), 0.35)
	_embers = _emitter(190, 4.5, Vector3(20, 5, 20), _dot_material(true), 0.06, Vector3(0.9, 1.3, 0.3), 1.0)
func _dot_material(hot: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true; m.disable_receive_shadows = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 0.6; m.distance_fade_max_distance = 2.2
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5); g.width = 32; g.height = 32
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)]); g.gradient = gr
	m.albedo_texture = g
	if hot: m.albedo_color = Color(4.0, 1.25, 0.3)
	return m
func _emitter(amount: int, life: float, box: Vector3, mat: Material, size: float, drift: Vector3, turb: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = amount; p.lifetime = life; p.preprocess = life; p.local_coords = false; p.fixed_fps = 0
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = box
	pm.direction = drift.normalized(); pm.spread = 35.0; pm.initial_velocity_min = drift.length() * 0.5; pm.initial_velocity_max = drift.length() * 1.4; pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = turb; pm.turbulence_noise_scale = 3.0; pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.12
	pm.scale_min = 0.5; pm.scale_max = 1.5
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0, 0.2, 0.75, 1]); g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2.ONE * size; q.material = mat; p.draw_pass_1 = q
	p.visibility_aabb = AABB(-box * 1.5, box * 3.0); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
