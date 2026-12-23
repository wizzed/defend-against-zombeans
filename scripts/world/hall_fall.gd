class_name HallFall extends Node
## The Town Hall is lost: a drone circles over it while it comes down, then dives to the one zombean that landed the last blow, and
## that one dances. Everybody else makes room, stands still and bounces along. Then the defeat card, with the dance going on behind it.
## Esc (Start on a pad) goes straight to the card. Every machine runs this for itself; who dances comes from the host with ev_defeat.
## Automated runs skip it, unless --moments is set.
const FALL := 3.6
const DIVE := 1.3
const DANCE := 5.2
const SLOW := 0.45
const BAR := 0.11
## The beat of decoy_music.
const BPM := 140.0
static var now: HallFall

var _t := 0.0
var _star := {}
var _foot := Vector3.ZERO; var _tall := 1.7; var _wide := 0.6
var _hall := Vector3.ZERO; var _side := 0.0; var _far := 40.0
var _pose := Vector3.ZERO; var _aim := Vector3.ZERO; var _face := 0.0
var _cam: Camera3D; var _card: Control
var _mm: MultiMesh; var _mat: ShaderMaterial; var _big: BigEnemy; var _big_at := Transform3D.IDENTITY
var _lamp: SpotLight3D
var _bangs := 0; var _over := false; var _slowed := false; var _tune := false

## star: what BuildSystem.last_blow() says. {} when nobody is left to dance.
static func play(star: Dictionary) -> void:
	if Game.world == null or Game.player == null or Game.hud == null or RunSave.loading or DisplayServer.get_name() == "headless": return
	if (Game.automated() and not Game.flag("moments")) or is_instance_valid(now): return
	if is_instance_valid(Moment.now): Moment.now._end()
	if is_instance_valid(BossIntro.now): BossIntro.now._end()
	now = HallFall.new(); now.name = "HallFall"; now._star = star; Game.world.add_child(now)

func _ready() -> void:
	process_priority = 100; process_physics_priority = 100
	var b := Game.build.town_hall; _hall = b.global_position; _far = 24.0 + maxf(b.data.size.x, b.data.size.y) * 1.3
	_cast(); var out := _foot - _hall; _side = atan2(out.x, out.z) if Vector2(out.x, out.z).length() > 0.5 else 0.0
	_cam = Camera3D.new(); _cam.near = 0.1; _cam.far = 900.0; add_child(_cam)
	if not _star.is_empty(): _stand()
	var layer := CanvasLayer.new(); layer.layer = 9; add_child(layer)
	_card = Control.new(); _card.set_anchors_preset(Control.PRESET_FULL_RECT); _card.mouse_filter = Control.MOUSE_FILTER_IGNORE; _card.draw.connect(_draw_card); layer.add_child(_card)
	var p := Game.player; p.away = true; p.rig.visible = false; p.process_mode = PROCESS_MODE_DISABLED
	# The fight is over. Nobody shoots into the party.
	for n: Node in [Game.turrets, Game.director]: if n: n.process_mode = PROCESS_MODE_DISABLED
	if Game.bosses: for x: BigEnemy in Game.bosses.active: if not x.dead and not x.final_boss: x.hold(3600.0)
	if Game.horde: Game.horde.halt = Game.horde._t
	if not Net.online and is_equal_approx(Engine.time_scale, 1.0): Engine.time_scale = SLOW; _slowed = true
	Game.hud.visible = false; Game.hud._end_t = 3600.0
	_fly(); _cam.make_current()

## The dancer gets a body of its own, at full detail, and leaves the horde.
func _cast() -> void:
	if _star.has("big"):
		_big = Game.bosses.by_uid(int(_star.big)) if Game.bosses else null
		if not is_instance_valid(_big): _star = {}; return
		_foot = _big.global_position; _tall = _big.height; _wide = _big.radius; _big.process_mode = PROCESS_MODE_DISABLED
		for m: MeshInstance3D in _big.find_children("*", "MeshInstance3D", true, false):
			var sm := m.material_override as ShaderMaterial
			if sm and sm.shader and sm.shader.resource_path.ends_with("weak_mark.gdshader"): (m.get_parent() as Node3D).visible = false
		_big_at = _big.global_transform; return
	if _star.is_empty() or Game.horde == null: _star = {}; return
	var h := Game.horde; var t := clampi(int(_star.t), 0, 4); var i := int(_star.i); _foot = _star.p; var size: float = _star.s
	if h.live[i] == 1 and h.tier[i] == t: _foot = Vector3(h.px[i], h.py[i], h.pz[i]); h.net_drop(i)
	_foot.y = maxf(_foot.y, Game.terrain.height_at(_foot.x, _foot.z)) if Game.terrain else _foot.y
	_tall = DB.tiers[t].height * size; _wide = DB.tiers[t].radius * size
	var like: ShaderMaterial = h.view.mats[t][HordeView.NEAR]; _mat = like.duplicate(); _mat.shader = load("res://assets/shaders/zombie_dance.gdshader"); _mat.set_shader_parameter("asleep", 0.0)
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true; _mm.mesh = h.view._mm[t * HordeView.LEVELS + HordeView.NEAR].mesh; _mm.instance_count = 1
	_mm.set_instance_custom_data(0, Color(0, 0, 0.3, float(int(_star.b) & ~HordeManager.S_ATTACK)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.material_override = _mat; mi.custom_aabb = AABB(_foot - Vector3.ONE * _tall * 2.0, Vector3.ONE * _tall * 4.0); add_child(mi)

## Where the camera ends up: in front of the dancer with the ruin behind it, or the next best side with a clear view.
func _stand() -> void:
	_aim = _foot + Vector3.UP * _tall * 0.5; var away := _tall * 1.5 + 3.2; var best := -1.0; var space := _cam.get_world_3d().direct_space_state
	for a: float in [0.25, -0.25, 0.7, -0.7, 1.2, -1.2, 1.9, -1.9, PI]:
		var p := Terrain.hold(_foot + Vector3(sin(_side + a), 0, cos(_side + a)) * away, 1.5); p.y = maxf(_foot.y + _tall * 1.15 + 1.5, (Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0) + 0.9)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_aim, p)); var free := 1.0
		if not hit.is_empty() and _aim.distance_to(hit.position) > _wide * 1.4: free = _aim.distance_to(hit.position) / maxf(0.1, _aim.distance_to(p))
		if free > best + 0.05: best = free; _pose = p if free >= 1.0 else _aim.lerp(p, maxf(0.35, free - 0.08))
	_face = atan2(_pose.x - _foot.x, _pose.z - _foot.z)
	_lamp = SpotLight3D.new(); _lamp.light_color = Color("#fff0c8"); _lamp.light_energy = 0.0; _lamp.spot_range = _tall * 6.0 + 8.0; _lamp.spot_angle = 24.0; _lamp.spot_attenuation = 0.4; add_child(_lamp)
	var from := _foot + (_pose - _foot) * 0.45; _lamp.look_at_from_position(Vector3(from.x, _foot.y + _tall * 3.0 + 4.0, from.z), _foot + Vector3.UP * _tall * 0.4)

func _calm() -> bool: return float(Settings.get_v("shake")) <= 0.0
func _beat() -> float: return maxf(0.0, _t - FALL - DIVE * 0.5) * BPM / 60.0

func _fly() -> void:
	# Screen shake turned off means a still picture and a cut instead of the dive.
	var u := minf(_t, FALL + DIVE) / FALL if not _calm() else 0.5; var a := _side + 0.9 - 0.75 * u; var r := _far * (1.12 - 0.22 * u)
	var at := Terrain.hold(_hall + Vector3(sin(a), 0, cos(a)) * r, 3.0); at.y = maxf(_hall.y + r * 0.72, (Game.terrain.height_at(at.x, at.z) if Game.terrain else 0.0) + 5.0)
	var high := Transform3D(Basis.IDENTITY, at).looking_at(_hall + Vector3.UP * 2.5, Vector3.UP); var k := 0.0
	if not _star.is_empty(): k = smoothstep(FALL, FALL + DIVE, _t) if not _calm() else float(_t >= FALL)
	if k <= 0.0: _cam.global_transform = high; _cam.fov = 58.0; return
	# Around it, a little, once we are there.
	var s := maxf(0.0, _t - FALL - DIVE); var swing := 0.0 if _calm() else sin(s * 0.45) * 0.3
	var low := _aim + (_pose - _aim).rotated(Vector3.UP, swing) * (1.0 - 0.12 * smoothstep(0.0, 4.0, s) * float(not _calm()))
	var near := Transform3D(Basis.IDENTITY, low).looking_at(_aim, Vector3.UP)
	_cam.global_transform = Transform3D(Basis(high.basis.get_rotation_quaternion().slerp(near.basis.get_rotation_quaternion(), k)), high.origin.lerp(near.origin, k)); _cam.fov = lerpf(58.0, 50.0, k)

func _process(dt: float) -> void:
	_t += dt / maxf(Engine.time_scale, 0.01)
	if Game.fx and _bangs < 4 and _t > 0.5 + _bangs * 0.75:
		var q := _hall + Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-4, 4)); Game.fx.explosion(q, 5.5, &"fire"); Audio.play_at(&"explosion_medium", q); _bangs += 1
	if _t >= FALL: _quicken()
	if not _star.is_empty() and _t >= FALL + DIVE * 0.5 and not _tune and not _over: _tune = true; Audio.loop_start(&"hall_dance", &"decoy_music", null, 3.0)
	# A spotlight that breathes with the beat.
	if _lamp: _lamp.light_energy = smoothstep(FALL, FALL + DIVE, _t) * (9.0 + 3.0 * absf(cos(_beat() * PI)))
	_dance(); _fly(); _card.queue_redraw()
	if not _over and _t >= FALL + (DIVE + DANCE if not _star.is_empty() else 0.6): _finish()

func _dance() -> void:
	if _star.is_empty(): return
	var b := _beat(); var up := absf(sin(b * PI)) * 0.16 * _tall * float(b > 0.0)
	# Eight beats facing us, then once around in two.
	var bar := fposmod(b, 10.0); var turn := smoothstep(8.0, 10.0, bar) * TAU
	if _big:
		if is_instance_valid(_big): _big.global_transform = Transform3D(Basis(Vector3.UP, _face + PI + turn) * Basis(Vector3.BACK, sin(b * PI) * 0.16), _foot + Vector3.UP * up * 0.5)
		return
	_mat.set_shader_parameter("beat", b); var size: float = _star.s
	_mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, _face + PI + turn).scaled(Vector3.ONE * size), _foot + Vector3.UP * up))

## Room for the dancer and for the camera, and the crowd bounces to the same beat.
func _physics_process(dt: float) -> void:
	if Game.horde == null: return
	var h := Game.horde; h.halt = h._t; var mid := Vector2(_foot.x, _foot.z); var b := _beat()
	if _star.is_empty(): return
	var room := _wide + 2.4; var eye := Vector2(_pose.x, _pose.z); var step := dt * maxf(5.0, room * 2.5) / maxf(Engine.time_scale, 0.01)
	for i in h.in_radius(_foot, 14.0 + _tall):
		var q := Vector2(h.px[i], h.pz[i]); var near := Geometry2D.get_closest_point_to_segment(q, mid, eye); var gap := q - near; var need := room if near.is_equal_approx(mid) else maxf(1.4 + _wide * 0.5 + near.distance_to(mid) * 0.32, room - near.distance_to(mid))
		var d := gap.length() - h.scl[i] * 0.4
		if d < need:
			var to := gap.normalized() if gap.length() > 0.05 else Vector2.from_angle(h.phase[i] * TAU)
			h.px[i] += to.x * minf(step, need - d); h.pz[i] += to.y * minf(step, need - d)
		# Everybody watches.
		var see := (mid - q).normalized(); h.fsin[i] = -see.x; h.fcos[i] = -see.y
		if b > 0.0: h.hop[i] = absf(sin(b * PI + h.phase[i] * 0.6)) * 0.28

func _input(e: InputEvent) -> void:
	if _over or not e.is_action_pressed("pause"): return
	get_viewport().set_input_as_handled(); _finish()

## The card. The picture stays behind it.
func _finish() -> void:
	if _over: return
	_over = true; _quicken(); Audio.loop_stop(&"hall_dance")
	Game.hud.visible = true; Game.hud._end_t = 0.001

func _draw_card() -> void:
	if _over: return
	var ci := _card.get_canvas_item(); var size := _card.size; var k := size.y / 1080.0; var h := size.y * BAR * smoothstep(0.0, 0.25, _t)
	_card.draw_rect(Rect2(0, 0, size.x, h), UI.INK); _card.draw_rect(Rect2(0, size.y - h, size.x, h), UI.INK)
	UI.rich(ci, Vector2(size.x - 40 * k, size.y - h * 0.5), "[Start] Skip" if Pad.active else "[Esc] Skip", int(26 * k), UI.CREAM_3, 2)
	var fell := smoothstep(0.5, 0.8, _t) * (1.0 - smoothstep(FALL - 0.2, FALL + 0.1, _t)); var at := Vector2(size.x * 0.5, size.y * 0.8)
	if fell > 0.01: UI.text(ci, at, "THE TOWN HALL FELL", int(92 * k), Color(UI.RED, fell), 1, UI.black, int(14 * k), Color(UI.INK, fell))
	var s := _t - FALL - DIVE * 0.8
	if _star.is_empty() or s <= 0.0: return
	var u := smoothstep(0.0, 0.25, s); var pop := 1.0 + 0.05 * absf(sin(_beat() * PI)); at.y += (1.0 - u) * 50.0 * k
	UI.text(ci, at, String(_star.n).to_upper(), int(92 * k * pop), Color(UI.GOLD, u), 1, UI.black, int(14 * k), Color(UI.INK, u))
	UI.text(ci, at + Vector2(0, 70 * k), "landed the last hit", int(38 * k), Color(UI.CREAM, u), 1, UI.black, int(8 * k), Color(UI.INK, u))

func _quicken() -> void:
	if _slowed: _slowed = false; Engine.time_scale = 1.0
func _exit_tree() -> void:
	_quicken(); Audio.loop_stop(&"hall_dance")
	if now == self: now = null
