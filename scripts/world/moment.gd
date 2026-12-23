class_name Moment extends Node
## Two seconds of film for the few things a run is remembered by: First Light, the Colossus, the fall of the Town Hall.
##   Moment.play("sun")     shot names are IdleCam's: "sun", "giant", "village"
## Black bars, a camera that knows where to stand (IdleCam checks the view), and in solo slow motion. Any key or button skips it.
## The player is out of reach and stands still while it runs, and gets a breath of safety afterwards. No view that fits, a menu
## open or the resting camera already flying: then only time slows down. Automated runs skip all of it, unless --moments is set.
const SECONDS := 2.0
const SLOW := 0.45
const GRACE := 0.8
const BAR := 0.11
## Part of IdleCam's long path that is flown.
const CUT := {"sun": Vector2(0.44, 0.56), "giant": Vector2(0.34, 0.46), "village": Vector2(0.28, 0.44)}
static var now: Moment

var _t := 0.0
var _path := Callable(); var _look := Callable(); var _y := PackedFloat32Array(); var _cut := Vector2(0, 1)
var _cam: Camera3D
var _bars: Array[ColorRect] = []
var _slowed := false
var _was := PROCESS_MODE_INHERIT
var _held := false
## The run is over: nobody needs the player's eyes back, the camera stays with the ruin.
var _last := false

static func play(shot: String) -> void:
	if is_instance_valid(BossIntro.now) or Game.world == null or Game.player == null or Game.hud == null or RunSave.loading or DisplayServer.get_name() == "headless": return
	if Game.automated() and not Game.flag("moments"): return
	if now and is_instance_valid(now): now._end()
	now = Moment.new(); now.name = "Moment"; now._last = GameState.phase == GameState.Phase.DEFEAT; Game.world.add_child(now); now._start(shot)

func _start(shot: String) -> void:
	var p := Game.player; var idle := Game.hud.idle
	if Net.player_count() <= 1 and is_equal_approx(Engine.time_scale, 1.0): Engine.time_scale = SLOW; _slowed = true
	if idle.flying and not _last: idle._want = shot; return
	if not _last and (not p.can_act() or p.build_mode or p.ui_open or Game.hud.any_open()): return
	if idle.flying: idle.stop()
	if idle._tops.is_empty(): idle._survey()
	if not idle._fits(shot, 1.0) and not idle._fits(shot, -1.0): return
	_path = idle._path; _look = idle._look; _y = idle._y.duplicate(); _cut = CUT.get(shot, Vector2(0.4, 0.55))
	_cam = Camera3D.new(); _cam.fov = 60.0; _cam.near = 0.1; _cam.far = 900.0; add_child(_cam)
	var layer := CanvasLayer.new(); layer.layer = 9; add_child(layer)
	for k in 2:
		var r := ColorRect.new(); r.color = Color(0.05, 0.03, 0.05); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(r); _bars.append(r)
	_held = true; _was = p.process_mode; p.away = true; p.rig.visible = false; p.process_mode = PROCESS_MODE_DISABLED
	_aim(); _cam.make_current()

func _aim() -> void:
	# Screen shake turned off means a still picture, as for the resting camera.
	var u := lerpf(_cut.x, _cut.y, 0.5 if float(Settings.get_v("shake")) <= 0.0 else _t / SECONDS if not _last else 1.0 - exp(-_t * 0.35))
	var at := Terrain.hold(_path.call(u), IdleCam.MARGIN); var f := clampf(u, 0.0, 1.0) * IdleCam.SAMPLES; var i := mini(int(f), IdleCam.SAMPLES - 1)
	at.y = maxf(at.y, lerpf(_y[i], _y[i + 1], f - i)); var to: Vector3 = _look.call(u)
	# A little above it: the upper third belongs to the banner.
	if at.distance_squared_to(to) > 1.0: _cam.look_at_from_position(at, to + Vector3.UP * at.distance_to(to) * 0.13)
	var size := get_viewport().get_visible_rect().size; var h := size.y * BAR * smoothstep(0.0, 0.18, _t) * (1.0 if _last else 1.0 - smoothstep(SECONDS - 0.15, SECONDS, _t))
	_bars[0].position = Vector2.ZERO; _bars[0].size = Vector2(size.x, h); _bars[1].position = Vector2(0, size.y - h); _bars[1].size = Vector2(size.x, h)

## No cards, no map, no gun: the picture, the count and the banner. HUD._hush brings it all back by itself.
func _process(dt: float) -> void:
	_t += dt / maxf(Engine.time_scale, 0.01)
	if _cam and not _last and _t < SECONDS - 0.1: Game.hud.quiet = 1.0 + dt * 8.0  # It takes this much back within the frame.
	if _t >= SECONDS:
		_quicken()
		if not _last or _cam == null: _end(); return
	if _cam: _aim()

func _input(e: InputEvent) -> void:
	if not _held or _last or not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) or not e.is_pressed() or e.is_echo(): return
	# The emergency stop answers in every state, so here too, and at once. Held on a controller it needs the player back.
	if e.is_action("siren_cut"):
		if Game.siren and Game.siren.volume > 0: Net.send_cmd(&"siren", &"cmd_cut")
		_end(); return
	if e.is_action("siren_console"): _end(); return
	if _t < 0.25: return  # The shot that was already on its way.
	get_viewport().set_input_as_handled(); var p := Game.player; _end()
	if p and is_instance_valid(p): p.eat(e)

func _quicken() -> void:
	if _slowed: _slowed = false; Engine.time_scale = 1.0

func _end() -> void:
	_quicken()
	var p := Game.player
	if _held and p and is_instance_valid(p):
		_held = false; p.process_mode = _was; p.away = false; p.set(&"_safe_t", maxf(float(p.get(&"_safe_t")), GRACE))
		if p.camera: p.camera.make_current()
	if now == self: now = null
	set_process(false); set_process_input(false); queue_free()

func _exit_tree() -> void:
	_quicken()
	if now == self: now = null
