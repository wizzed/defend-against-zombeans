class_name BossIntro extends Node
## A big one arrives: the world stops on every machine, the camera flies over, the boss roars at it, and the camera flies back.
## Nothing can hurt anybody meanwhile, because nothing else runs: the tree is paused, only the boss and the effects go on.
## BossManager.ev_spawn starts it. Alone, any key skips it. Automated runs have none, unless --intro is set.
const FLY := 1.1
const BACK := 0.9
## It stands there and waits for the camera, then it roars (BigEnemy.intro_roar).
const ROAR_AT := 1.4
const MINI := 3.9
const GIANT := 5.9
const GRACE := 1.0
## Two of a kind come seconds apart. One scene for both.
const GROUP_MS := 10000
const BAR := 0.11
const SAYS := {"hulk": "It walks through walls", "broodmother": "Her brood comes with her", "burrower": "No wall goes deep enough", "juggler": "Shoot the bombs while it juggles", "poker": "Only one of him is real", "dreadnought": "Break its knees, then the horn", "colossus": "It heard you ring"}
static var now: BossIntro
static var mute := false
static var _last := -GROUP_MS

var b: BigEnemy
var _t := 0.0; var _len := 5.3
var _from := Transform3D.IDENTITY; var _fov := 75.0; var _to := Vector3.ZERO; var _aim := Vector3.ZERO
var _was: Camera3D
var _cam: Camera3D
var _card: Control
var _lens: CameraAttributesPractical
var _roared := false
var _skip := false

## Would an arrival right now be shown?
static func wanted() -> bool:
	if mute or RunSave.loading or Game.world == null or Game.player == null or Game.hud == null or is_instance_valid(now) or not GameState.active(): return false
	if (Game.automated() or DisplayServer.get_name() == "headless") and not Game.flag("intro"): return false
	return Time.get_ticks_msec() - _last >= GROUP_MS

static func play(big: BigEnemy) -> void:
	now = BossIntro.new(); now.name = "BossIntro"; now.b = big; Game.world.add_child(now)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; process_priority = 100
	if is_instance_valid(Moment.now): Moment.now._end()
	if Game.hud.any_open(): Game.hud.close_all()
	_was = get_viewport().get_camera_3d(); _from = _was.global_transform if _was else Transform3D(Basis.IDENTITY, Vector3(0, 12, 0)); _fov = _was.fov if _was else 75.0
	_len = (GIANT if b.final_boss else MINI) + BACK
	b.process_mode = PROCESS_MODE_ALWAYS; b.hold(_len)
	if Game.fx: Game.fx.process_mode = PROCESS_MODE_ALWAYS
	_cam = Camera3D.new(); _cam.near = 0.1; _cam.far = 900.0; add_child(_cam); _place()
	# Sharp in front, soft behind, like through a real lens. Slow machines are spared.
	if int(Settings.get_v("detail")) >= 2:
		_lens = CameraAttributesPractical.new(); _lens.dof_blur_far_enabled = true; _lens.dof_blur_far_transition = 45.0; _lens.dof_blur_amount = 0.0; _cam.attributes = _lens
	var layer := CanvasLayer.new(); layer.layer = 9; add_child(layer)
	_card = Control.new(); _card.set_anchors_preset(Control.PRESET_FULL_RECT); _card.mouse_filter = Control.MOUSE_FILTER_IGNORE; _card.draw.connect(_draw_card); layer.add_child(_card)
	get_tree().paused = true; _fly(); _cam.make_current()

## In front of it, a little to the side, where nothing stands in the way.
func _place() -> void:
	var foot := b.global_position
	if Game.terrain: foot.y = Game.terrain.height_at(foot.x, foot.z)
	_aim = foot + Vector3.UP * b.height * 0.56; var far := b.height * 1.4 + 5.0; var ahead := b.inward(); var best := -1.0
	for a: float in [0.35, -0.35, 0.8, -0.8, 0.0, 1.2, -1.2]:
		var p := Terrain.hold(foot + ahead.rotated(Vector3.UP, a) * far, 3.0)
		p.y = maxf(foot.y + b.height * 0.24, (Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0) + 2.2)
		var hit := _cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_aim, p)); var free := 1.0
		if not hit.is_empty() and _aim.distance_to(hit.position) > b.radius * 1.5: free = _aim.distance_to(hit.position) / maxf(1.0, _aim.distance_to(p))
		if free > best + 0.05: best = free; _to = p

func _fly() -> void:
	var there := Transform3D(Basis.IDENTITY, _to).looking_at(_aim, Vector3.UP)
	# Straight there would lead through hills and roofs, so it rises on the way.
	var u := smoothstep(0.0, FLY, _t) * (1.0 - smoothstep(_len - BACK, _len, _t)); var at := _from.origin.lerp(_to, u)
	at.y += sin(u * PI) * minf(22.0, _from.origin.distance_to(_to) * 0.16)
	if Game.terrain and u > 0.02: at.y = maxf(at.y, minf(Game.terrain.height_at(at.x, at.z) + 1.6, at.y + 30.0))
	var shake := float(Settings.get_v("shake")) if _roared else 0.0
	if shake > 0.0:
		var s := _t - _roar_t; var k := shake * exp(-s * 1.4) * 0.3 * u
		at += Vector3(sin(s * 61.0), sin(s * 53.0 + 1.0), sin(s * 47.0 + 2.0)) * k
	# Slowly closer while it stands there. Without screen shake the picture keeps still.
	elif float(Settings.get_v("shake")) > 0.0: at = at.lerp(_aim, 0.05 * u * clampf((_t - FLY) / 3.0, 0.0, 1.0))
	_cam.global_transform = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), u)), at); _cam.fov = lerpf(_fov, 55.0, u)
	if _lens: _lens.dof_blur_far_distance = at.distance_to(_aim) + b.height * 0.8; _lens.dof_blur_amount = 0.09 * smoothstep(0.75, 1.0, u)

var _roar_t := 0.0
func _process(dt: float) -> void:
	# A menu over the scene (Alt-Tab opens one) keeps the world stopped, and the scene waits for it.
	var menu := Game.hud.any_open(); Game.hud.visible = menu; get_tree().paused = true
	if menu and not Net.online: return
	if not is_instance_valid(b) or not GameState.active(): _end(); return
	_t += dt / maxf(Engine.time_scale, 0.01)
	if not _roared and _t >= ROAR_AT: _roared = true; _roar_t = _t; b.intro_roar(); Pad.rumble(0.8, 0.9, 1.2)
	if _t >= _len: _end(); return
	_fly(); _card.queue_redraw()

func _input(e: InputEvent) -> void:
	if Game.hud.any_open() or not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) or not e.is_pressed() or e.is_echo(): return
	if e.is_action("pause"): return
	get_viewport().set_input_as_handled()
	# In a crew everybody waits for everybody. Whoever holds the trigger should see at least who has come.
	if Net.player_count() > 1 or _skip or _t < 1.5 or _t > _len - BACK: return
	_skip = true; _len = _t + BACK

func _draw_card() -> void:
	var ci := _card.get_canvas_item(); var size := _card.size; var k := size.y / 1080.0; var show := smoothstep(0.0, 0.25, _t) * (1.0 - smoothstep(_len - 0.3, _len, _t))
	var h := size.y * BAR * show; _card.draw_rect(Rect2(0, 0, size.x, h), UI.INK); _card.draw_rect(Rect2(0, size.y - h, size.x, h), UI.INK)
	var u := smoothstep(0.7, 1.0, _t) * (1.0 - smoothstep(_len - BACK, _len - BACK + 0.25, _t))
	if u <= 0.01: return
	var pop := 1.0 + 0.14 * exp(-(_t - _roar_t) * 5.0) if _roared else 1.0; var at := Vector2(size.x * 0.5, size.y * 0.8 + (1.0 - u) * 60.0 * k)
	UI.text(ci, at, b.display_name.to_upper(), int(104 * k * pop), Color(UI.RED, u), 1, UI.black, int(14 * k), Color(UI.INK, u))
	UI.text(ci, at + Vector2(0, 74 * k), SAYS.get(b.kind, ""), int(36 * k), Color(UI.CREAM, u), 1, UI.black, int(8 * k), Color(UI.INK, u))
	if Net.player_count() <= 1 and _t > 1.5 and not _skip: UI.text(ci, Vector2(size.x - 40 * k, size.y - h * 0.5), "Any key skips", int(24 * k), Color(UI.CREAM_3, u), 2)

func _end() -> void:
	_last = Time.get_ticks_msec(); _release(); queue_free()
func _release() -> void:
	if now != self: return
	now = null; set_process(false); set_process_input(false)
	if is_instance_valid(b): b.process_mode = PROCESS_MODE_INHERIT; b.hold(0.0)
	if Game.fx: Game.fx.process_mode = PROCESS_MODE_INHERIT
	if is_instance_valid(_was) and _was.is_inside_tree(): _was.make_current()
	if Game.hud: Game.hud.visible = true
	var p := Game.player
	if p and is_instance_valid(p): p.set(&"_safe_t", maxf(float(p.get(&"_safe_t")), GRACE)); p.swallow()
	get_tree().paused = Game.hud != null and Game.hud.screen_name == "pause" and not Net.online and GameState.active()
func _exit_tree() -> void: _release()
