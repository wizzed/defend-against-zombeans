class_name LoadingScreen extends Node
## Zombeans chase a bean along the progress bar while the game loads. Also the first autoload ("Boot"): it is on screen before
## any other script of the game has been read, so this file must not name a single class or autoload of ours.
## Loading blocks: a world is built in one go, and no system ever sees a half finished one. Long work calls beat() between its
## steps, and beat() draws this screen and nothing else. Without a screen up it does nothing, which is what tests get.
## --boot prints where the time goes, --boot=all every step. --loading shows it in scripted runs too, --frames=C:/.../x saves every picture of it.
const PLUM := Color("241b22"); const PLUM_2 := Color("3a2a35"); const INK := Color("1a1117"); const CREAM := Color("fbf5ea"); const GOLD := Color("ffc93c"); const GOLD_2 := Color("c4841a")
const ZED := Color("7ec850"); const BEAN := Color("f3cf9e")
const TIPS: Array[String] = ["Go for the head.", "Too many zombeans? Turn the Siren to 0% and they sleep.", "Zombeans drop coins. Coins buy guns and towers.", "Keep the Town Hall standing. If it falls, the run is over.",
	"Pistols never run dry.", "The louder the Siren, the more zombeans come, and the more they pay.", "Put walls in front of your turrets.", "A Forward Relay pushes your village line outwards.", "Kill one kind too often and it gets tougher. Mix them on the Siren.", "Watchtowers are cheap. Build one early."]
## What the village behind the title is made of. All other buildings and effects are read while the menu is up.
const SHADERS: Array[String] = ["ground_lite", "ground", "grass", "prop", "vcol", "zombie", "falls", "villager", "sky_dome", "sky_glint", "cloud"]
const VILLAGE: Array[String] = ["town_hall_l2", "siren_l3", "armory_l1", "watchtower_l2", "watchtower_l1", "gatling_l1", "gate_l1", "steel_wall_l1", "wood_wall_l2"]
## Least time between two pictures, and how long the way out takes.
const BEAT_US := 50000
const FADE := 0.22
const NOTES := "user://loading.cfg"

static var me: LoadingScreen
## A loading screen is up and beat() draws.
static var up := false
## While this says true the screen stays: a friend's game is still on its way.
static var hold := Callable()
## It made the window fill the screen before DisplayOptions could.
static var filled := false
static var talk := false
static var _args := {}
static var _kind := &""
static var _t0 := 0; static var _last := 0; static var _what := ""; static var _worst := 0; static var _step := 0; static var _spent := 0; static var _count := 0
static var _guess := 5.0
static var _pct := 0.0
static var _tip := ""
static var _pics: Array[Texture2D] = []
static var _font: Font
static var _vp := RID(); static var _canvas := RID(); static var _ci := RID()
static var _layer: CanvasLayer
static var _kept := {}
static var _asked: Array[String] = []; static var _queue: Array = []; static var _later: Array = []
static var _notes: ConfigFile
var _out := -1.0; var _wait := 0

# ---------------------------------------------------------------- for everybody

static func able() -> bool: return DisplayServer.get_name() != "headless" and me != null and (_args.has("loading") or not (_args.has("test") or _args.has("bot") or _args.has("shot")))
static func open(kind: StringName) -> void:
	if not able(): return
	me._out = -1.0; me._wait = 0; hold = Callable()
	# At the start it is up already. It may also be on its way out when the next thing begins to load.
	if not (up and (_kind == kind or _vp.is_valid())): _begin(kind)
	me._stage(); mark("open"); _picture()
	# Whatever is still under way first. The menu's reading list waits until the world stands.
	if kind == &"world": _later = _queue + _later; _queue = []
	finish(); mark("files")
## Call it often from long work. Says what just ended when --boot is on.
static func beat(what := "") -> void:
	if not up: return
	if what != "":
		_what = what
		if _args.get("boot") == "all": print("BOOT        %5.1f ms  %s" % [(Time.get_ticks_usec() - _step) / 1000.0, what]); _step = Time.get_ticks_usec()
	if Time.get_ticks_usec() - _last >= BEAT_US: _picture()
## Takes the screen away once everything has been drawn a first time behind it. Safe to call twice.
static func close() -> void:
	if not up or _layer == null or me._out >= 0.0: return
	mark("built"); me._warm(); mark("warm"); me._out = FADE; me._wait = 2
static func mark(what: String) -> void:
	_what = what
	if talk: print("BOOT %6d ms  %s %s   (%d pictures, %d ms)" % [Time.get_ticks_msec(), _kind, what, _count, _spent / 1000])

## Reads files on worker threads, a few at a time, and keeps them. finish() waits for them.
## Never as many at once as the engine has workers: a shader being compiled on the main thread waits for a free worker, and a
## worker with a mesh waits for the main thread. With all of them taken the game stands still for good.
static func fetch(paths: Array) -> void: if _lanes() > 0: _queue.append_array(paths); _pump()
static func _lanes() -> int: return clampi(OS.get_processor_count() - 2, 0, 3)
static func finish() -> void:
	while up and not (_queue.is_empty() and _asked.is_empty()): beat("files"); _pump(); OS.delay_msec(2)
static func _pump() -> void:
	for i in range(_asked.size() - 1, -1, -1):
		var p := _asked[i]
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var r := ResourceLoader.load_threaded_get(p); _kept[p] = r; _asked.remove_at(i)
			# The engine only unpacks a shader once a material wants it, 10 to 25 ms for each.
			if r is Shader: var m := ShaderMaterial.new(); m.shader = r; _kept[p + "+"] = m
	while not _queue.is_empty() and _asked.size() < _lanes():
		var p: String = _queue.pop_front()
		if _kept.has(p): continue
		_kept[p] = null
		if ResourceLoader.exists(p) and not ResourceLoader.has_cached(p) and ResourceLoader.load_threaded_request(p) == OK: _asked.append(p)
static func folder(dir: String, ends := ".glb") -> Array:
	return Array(ResourceLoader.list_directory(dir)).filter(func(f: String) -> bool: return f.ends_with(ends)).map(func(f: String) -> String: return dir.path_join(f))

# ---------------------------------------------------------------- before the game

func _init() -> void:
	if me: return
	me = self; process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 1000
	for a in OS.get_cmdline_user_args(): var kv := a.trim_prefix("--").split("=", true, 1); _args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	talk = _args.has("boot"); mark("engine")
	if not able(): return
	_notes = ConfigFile.new(); _notes.load(NOTES); _fill(); _begin(&"start")
	# The window has no scene yet, so this one gets a picture of its own.
	var size := DisplayServer.window_get_size(); RenderingServer.set_default_clear_color(PLUM)
	_vp = RenderingServer.viewport_create(); RenderingServer.viewport_set_size(_vp, size.x, size.y); RenderingServer.viewport_set_disable_3d(_vp, true); RenderingServer.viewport_set_active(_vp, true)
	RenderingServer.viewport_attach_to_screen(_vp, Rect2(Vector2.ZERO, size), DisplayServer.MAIN_WINDOW_ID); _canvas = RenderingServer.canvas_create(); RenderingServer.viewport_attach_canvas(_vp, _canvas)
	_ci = RenderingServer.canvas_item_create(); RenderingServer.canvas_item_set_parent(_ci, _canvas)
	_picture(); mark("first picture")
	# Every script hangs on every other, so one request reads them all. That takes one worker, see fetch().
	if _lanes() == 0: return
	var game := "res://scenes/main.tscn"; ResourceLoader.load_threaded_request(game)
	fetch(folder("res://assets/textures", ".png")); fetch(SHADERS.map(func(n: String) -> String: return "res://assets/shaders/%s.gdshader" % n)); fetch(folder("res://assets/meshes/zombies"))
	fetch(VILLAGE.map(func(n: String) -> String: return "res://assets/meshes/buildings/%s.glb" % n)); fetch(folder("res://assets/meshes/props")); fetch(folder("res://assets/meshes/characters"))
	_later = folder("res://assets/shaders", ".gdshader")
	for d: String in ["buildings", "weapons", "dread", "boss"]: _later.append_array(folder("res://assets/meshes/" + d))
	while ResourceLoader.load_threaded_get_status(game) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: beat("scripts"); _pump(); OS.delay_msec(4)
	_kept[game] = ResourceLoader.load_threaded_get(game); mark("scripts")
## Statics live longer than the engine's servers. Whatever still hangs on one of those by then takes the game down with it.
func _exit_tree() -> void:
	if me != self: return
	while not _asked.is_empty(): ResourceLoader.load_threaded_get(_asked.pop_back())
	hold = Callable(); up = false; _queue.clear(); _later.clear(); _kept.clear(); _pics.clear(); _font = null; _notes = null; _layer = null; me = null
## The player's screen mode at once, or the picture would jump from a small window to the whole screen half way.
static func _fill() -> void:
	if _args.has("test") or _args.has("windowed") or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED: return
	var plain := Vector2i(int(ProjectSettings.get_setting("display/window/size/window_width_override")), int(ProjectSettings.get_setting("display/window/size/window_height_override")))
	var cf := ConfigFile.new(); var mode := 1
	if cf.load("user://settings.cfg") == OK: mode = int(cf.get_value("settings", "window_mode", 1 if cf.get_value("settings", "fullscreen", false) else 0))
	if DisplayServer.window_get_size() != plain or mode == 0: return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if mode == 1 else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN); DisplayServer.process_events(); filled = true

# ---------------------------------------------------------------- the picture

static func _begin(kind: StringName) -> void:
	_kind = kind; up = true; _t0 = Time.get_ticks_usec(); _last = _t0; _worst = 0; _pct = 0.0
	_guess = clampf(float(_notes.get_value("seconds", kind, {&"start": 4.0, &"world": 2.0}.get(kind, 1.0))), 0.3, 60.0)
	_tip = TIPS[int(Time.get_unix_time_from_system() * 7.0) % TIPS.size()]
	if not _pics.is_empty(): return
	for n: String in ["ui/logo", "ui/glyphs/flee_t", "ui/glyphs/flee", "ui/glyphs/chase_t", "ui/glyphs/chase"]:
		var p := "res://assets/%s.png" % n; var t: Texture2D = load(p) if ResourceLoader.exists(p) else null; var im := t.get_image() if t else null
		if im and not im.is_compressed(): im.generate_mipmaps(); t = ImageTexture.create_from_image(im)
		_pics.append(t)
	_font = load("res://assets/ui/fonts/tinbean_bold.ttf")
## From here on it lies over the game's own window, and nothing below it is drawn in 3D or can be clicked.
func _stage() -> void:
	get_tree().root.disable_3d = true; get_tree().root.gui_disable_input = true
	if _layer: return
	_layer = CanvasLayer.new(); _layer.layer = 120; add_child(_layer); var n := Node2D.new(); _layer.add_child(n)
	if _vp.is_valid(): for r: RID in [_ci, _canvas, _vp]: RenderingServer.free_rid(r)
	_vp = RID(); _ci = n.get_canvas_item(); RenderingServer.canvas_item_set_default_texture_filter(_ci, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
static func _picture() -> void:
	_pump(); DisplayServer.process_events()
	var now := Time.get_ticks_usec(); var gap := now - _last; _worst = maxi(_worst, gap)
	if talk and gap > 100000: print("BOOT        %4d ms without a picture: %s" % [gap / 1000, _what])
	_last = now; _paint(); RenderingServer.force_draw(true, gap / 1e6); _spent += Time.get_ticks_usec() - now; _count += 1
	if _args.has("frames"): RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(_vp if _vp.is_valid() else me.get_viewport().get_viewport_rid())).save_png("%s_%05d.png" % [_args.frames, Time.get_ticks_msec()]); _last = Time.get_ticks_usec()
static func _paint(alpha := 1.0) -> void:
	var size := Vector2(DisplayServer.window_get_size())
	if _layer: size = me.get_viewport().get_visible_rect().size
	elif _vp.is_valid(): RenderingServer.viewport_set_size(_vp, int(size.x), int(size.y)); RenderingServer.viewport_attach_to_screen(_vp, Rect2(Vector2.ZERO, size), DisplayServer.MAIN_WINDOW_ID)
	var t := (Time.get_ticks_usec() - _t0) / 1e6; var x := t / _guess; var k := minf(size.x / 1920.0, size.y / 1080.0); var rs := RenderingServer
	# Straight on for as long as it took last time, then slower and slower. It never stands still and never goes back.
	_pct = 1.0 if me._out >= 0.0 else maxf(_pct, x if x < 0.8 else 1.0 - 0.2 * exp((0.8 - x) * 5.0))
	rs.canvas_item_clear(_ci); rs.canvas_item_set_modulate(_ci, Color(1, 1, 1, alpha)); rs.canvas_item_add_rect(_ci, Rect2(Vector2.ZERO, size), PLUM)
	var base := Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1920, 1080) * k) * 0.5); rs.canvas_item_add_set_transform(_ci, base)
	if _pics[0]: _pics[0].draw_rect(_ci, logo_at(), false)
	var bar := Rect2(460, 748, 1000, 30); var at := bar.position.x + 15.0 + (bar.size.x - 30.0) * _pct
	_pill(bar.grow(8), INK); _pill(bar, PLUM_2); _pill(Rect2(bar.position, Vector2(at - bar.position.x + 15.0, 30)), GOLD_2); _pill(Rect2(bar.position, Vector2(at - bar.position.x + 15.0, 22)), GOLD)
	# Three of them, always about to get there.
	for i in 3: _hop(base, 3, Vector2(at - 140.0 - i * 104.0 + sin(t * 1.9 + i) * 9.0, 702), 104.0, ZED, t * 7.0 + i * 1.1, 13.0)
	_hop(base, 1, Vector2(at + 4.0, 698), 112.0, BEAN, t * 10.0, 20.0)
	rs.canvas_item_add_set_transform(_ci, base)
	if _font:
		var w := _font.get_string_size(_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x; _font.draw_string(_ci, Vector2(960 - w * 0.5, 866), _tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, CREAM)
## Where the logo is in a picture of 1920 by 1080. The boot splash has it in the same place, see scripts/tests/bake_splash.gd.
static func logo_at() -> Rect2: return Rect2(460, 150, 1000, 420)
static func _pill(r: Rect2, col: Color) -> void:
	var s := StyleBoxFlat.new(); s.bg_color = col; s.set_corner_radius_all(int(r.size.y * 0.5)); s.anti_aliasing_size = 1.2; s.draw(_ci, r)
static func _hop(base: Transform2D, pic: int, at: Vector2, size: float, col: Color, step: float, high: float) -> void:
	if _pics[pic] == null: return
	var up_ := absf(sin(step)); var squash := 1.0 + 0.09 * (up_ - 0.5); var box := Rect2(-Vector2.ONE * size * 0.655, Vector2.ONE * size * 1.31)
	RenderingServer.canvas_item_add_set_transform(_ci, base * Transform2D(0.10 + sin(step) * 0.10, Vector2(2.0 - squash, squash), 0.0, at - Vector2(0, up_ * high)))
	_pics[pic].draw_rect(_ci, box, false, col * Color(1.18, 1.18, 1.18)); _pics[pic + 1].draw_rect(_ci, box, false)

# ---------------------------------------------------------------- the way out

## Draws the finished scene behind the screen. A graphics driver needs a while for every new material: a second for all of them
## on a slow PC, far more on a Mac, and only the first time. The engine asks for them at the first picture in 3D and works on
## them in the background, so that picture is an empty one, and the screen keeps moving until the workers have nothing left.
func _warm() -> void:
	var root := get_tree().root
	var shown: Array[GeometryInstance3D] = []; var none: Array[MultiMesh] = []
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		# Zombeans, coins and sparks that are not there yet: one of each, or the first fight stutters.
		if g is MultiMeshInstance3D and g.multimesh and g.multimesh.instance_count > 0 and g.multimesh.visible_instance_count == 0: none.append(g.multimesh); g.multimesh.visible_instance_count = 1
		if g.visible: shown.append(g); g.visible = false
	# First the shaders, then what the driver makes of them.
	root.disable_3d = true; _rest(); root.disable_3d = false; _what = "empty picture"; _picture(); root.disable_3d = true; _rest(); root.disable_3d = false
	var n := ceili(shown.size() / 6.0)
	for i in shown.size():
		shown[i].visible = true
		if i % n == n - 1 or i == shown.size() - 1: _what = "%d of %d things" % [i + 1, shown.size()]; _picture()
	for m in none: m.visible_instance_count = 0
	if talk: mark("pipelines %s" % str(_pipes()))
## Asked for so far: canvas, mesh, surface, draw, specialization. "draw" is one the picture had to wait for.
static func _pipes() -> Array: return range(5).map(func(k: int) -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k))
var _seen: Array = []
## Waits until every worker is free at the same moment, but not for ever.
static func _rest(most := 45.0) -> void:
	var end := Time.get_ticks_msec() + int(most * 1000.0); var all := OS.get_processor_count(); _what = "waiting for the driver"
	while Time.get_ticks_msec() < end:
		# Only for a moment: the picture itself may need one of them.
		var here := [0]; var lock := Mutex.new(); var late := Time.get_ticks_msec() + 60
		var g := WorkerThreadPool.add_group_task(func(_k: int) -> void:
			lock.lock(); here[0] += 1; lock.unlock()
			while here[0] < all and Time.get_ticks_msec() < late: OS.delay_msec(1)
			, all, all, true)
		while not WorkerThreadPool.is_group_task_completed(g): beat(); OS.delay_msec(2)
		WorkerThreadPool.wait_for_group_task_completion(g)
		if here[0] >= all: return
		for k in 10: beat(); OS.delay_msec(4)

func _process(dt: float) -> void:
	if not (_queue.is_empty() and _asked.is_empty()): _pump()
	if talk and not up:
		var now := _pipes()
		if now != _seen or dt > 0.09: print("BOOT %6d ms  frame %3d ms  new pipelines %s" % [Time.get_ticks_msec(), dt * 1000.0, range(5).map(func(k: int) -> int: return now[k] - (_seen[k] if _seen else 0))]); _seen = now
	if not up or _layer == null: return
	if _out < 0.0 or (hold.is_valid() and hold.call()): _last = Time.get_ticks_usec(); _paint(); return
	if _wait > 0: _wait -= 1; _paint(); return
	if _out == FADE: mark("gone, worst gap %d ms" % (_worst / 1000)); _notes.set_value("seconds", _kind, snappedf((Time.get_ticks_usec() - _t0) / 1e6, 0.01)); _notes.save(NOTES); get_tree().root.gui_disable_input = false
	_out -= minf(dt, 0.05)
	if _out > 0.0: _paint(_out / FADE); return
	fetch(_later); _later = []; up = false; _out = -1.0; _layer.queue_free(); _layer = null
