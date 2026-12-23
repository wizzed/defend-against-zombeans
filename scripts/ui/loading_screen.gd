class_name LoadingScreen extends Node
## Zombeans chase a bean along the progress bar while the game loads. Also the first autoload ("Boot"): it is on screen before
## any other script of the game has been read, so this file must not name a single class or autoload of ours.
## Loading blocks: a world is built in one go, and no system ever sees a half finished one. Long work calls beat() between its
## steps, and beat() draws this screen and nothing else. Without a screen up it does nothing, which is what tests get.
## --boot prints where the time goes. --loading shows it in scripted runs too.
const PLUM := Color("241b22"); const PLUM_2 := Color("3a2a35"); const INK := Color("1a1117"); const CREAM := Color("fbf5ea"); const MUTE := Color("c4b3a8"); const GOLD := Color("ffc93c"); const GOLD_2 := Color("c4841a")
const TIERS: Array[Color] = [Color("7ec850"), Color("7ec850"), Color("7ec850")]
const TIPS: Array[String] = ["Go for the head.", "Too many zombeans? Turn the Siren to 0% and they sleep.", "Zombeans drop coins. Coins buy guns and towers.", "Keep the Town Hall standing. If it falls, the run is over.",
	"Pistols never run dry.", "The louder the Siren, the more zombeans come, and the more they pay.", "Put walls in front of your turrets.", "A Forward Relay makes your base bigger.", "Watchtowers are cheap. Build one early."]
## What stands in the village behind the title. All other buildings are read while the menu is up.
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
static var _t0 := 0; static var _last := 0; static var _what := ""; static var _worst := 0
static var _guess := 5.0
static var _pct := 0.0
static var _tip := ""
static var _pics: Array[Texture2D] = []
static var _font: Font
static var _vp := RID(); static var _canvas := RID(); static var _ci := RID()
static var _layer: CanvasLayer
static var _kept := {}
static var _asked: Array[String] = []; static var _queue: Array = []; static var _later: Array = []
static var _notes := ConfigFile.new()
var _out := -1.0; var _wait := 0

# ---------------------------------------------------------------- for everybody

static func able() -> bool: return DisplayServer.get_name() != "headless" and me != null and (_args.has("loading") or not (_args.has("test") or _args.has("bot") or _args.has("shot")))
static func open(kind: StringName) -> void:
	if not able(): return
	me._out = -1.0; me._wait = 0; hold = Callable()
	if up and _layer: return
	if not up: _begin(kind)
	me._stage(); mark("open"); _picture()
	# Whatever is still under way first. The menu's reading list waits until the world stands.
	if kind == &"world": _later = _queue + _later; _queue = []
	finish(); mark("files")
## Call it often from long work. Says what just ended when --boot is on.
static func beat(what := "") -> void:
	if not up: return
	if what != "": _what = what
	if Time.get_ticks_usec() - _last >= BEAT_US: _picture()
## Takes the screen away once everything has been drawn a first time behind it. Safe to call twice.
static func close() -> void:
	if not up or _layer == null or me._out >= 0.0: return
	mark("built"); me._warm(); mark("warm"); me._out = FADE; me._wait = 2
static func mark(what: String) -> void:
	_what = what
	if talk: print("BOOT %6d ms  %s %s" % [Time.get_ticks_msec(), _kind, what])

## Reads files on worker threads, a few at a time, and keeps them. finish() waits for them.
## Never as many at once as the engine has workers: a shader being compiled on the main thread waits for a free worker, and a
## worker with a mesh waits for the main thread. With all of them taken the game stands still for good.
static func fetch(paths: Array) -> void: _queue.append_array(paths); _pump()
static func finish() -> void:
	while up and not (_queue.is_empty() and _asked.is_empty()): beat("files"); _pump(); OS.delay_msec(2)
static func _pump() -> void:
	for i in range(_asked.size() - 1, -1, -1):
		var p := _asked[i]
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS: _kept[p] = ResourceLoader.load_threaded_get(p); _asked.remove_at(i)
	while not _queue.is_empty() and _asked.size() < clampi(OS.get_processor_count() - 2, 0, 3):
		var p: String = _queue.pop_front(); _kept[p] = null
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
	_notes.load(NOTES); _fill(); _begin(&"start")
	# The window has no scene yet, so this one gets a picture of its own.
	var size := DisplayServer.window_get_size(); RenderingServer.set_default_clear_color(PLUM)
	_vp = RenderingServer.viewport_create(); RenderingServer.viewport_set_size(_vp, size.x, size.y); RenderingServer.viewport_set_disable_3d(_vp, true); RenderingServer.viewport_set_active(_vp, true)
	RenderingServer.viewport_attach_to_screen(_vp, Rect2(Vector2.ZERO, size), DisplayServer.MAIN_WINDOW_ID); _canvas = RenderingServer.canvas_create(); RenderingServer.viewport_attach_canvas(_vp, _canvas)
	_ci = RenderingServer.canvas_item_create(); RenderingServer.canvas_item_set_parent(_ci, _canvas)
	_picture(); mark("first picture")
	# Every script hangs on every other, so one request reads them all. That takes one worker, see fetch().
	if OS.get_processor_count() < 3: return
	var game := "res://scenes/main.tscn"; ResourceLoader.load_threaded_request(game)
	for d: String in ["textures", "shaders", "meshes/zombies"]: fetch(folder("res://assets/" + d, {"shaders": ".gdshader", "textures": ".png"}.get(d, ".glb")))
	fetch(VILLAGE.map(func(n: String) -> String: return "res://assets/meshes/buildings/%s.glb" % n)); fetch(folder("res://assets/meshes/props")); fetch(folder("res://assets/meshes/characters"))
	for d: String in ["buildings", "weapons", "dread", "boss"]: _later.append_array(folder("res://assets/meshes/" + d))
	while ResourceLoader.load_threaded_get_status(game) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: beat("scripts"); _pump(); OS.delay_msec(4)
	_kept[game] = ResourceLoader.load_threaded_get(game); mark("scripts")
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
	for n: String in ["ui/logo", "ui/glyphs/bean_t", "ui/glyphs/bean", "ui/glyphs/zed_t", "ui/glyphs/zed"]:
		var p := "res://assets/%s.png" % n; var t: Texture2D = load(p) if ResourceLoader.exists(p) else null; var im := t.get_image() if t else null
		if im and not im.is_compressed(): im.generate_mipmaps(); t = ImageTexture.create_from_image(im)
		_pics.append(t)
	_font = load("res://assets/ui/fonts/tinbean_bold.ttf")
## From here on it lies over the game's own window, and nothing below it is drawn in 3D or can be clicked.
func _stage() -> void:
	_layer = CanvasLayer.new(); _layer.layer = 120; add_child(_layer); var n := Node2D.new(); _layer.add_child(n)
	if _vp.is_valid(): for r: RID in [_ci, _canvas, _vp]: RenderingServer.free_rid(r)
	_vp = RID(); _ci = n.get_canvas_item(); RenderingServer.canvas_item_set_default_texture_filter(_ci, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	get_tree().root.disable_3d = true; get_tree().root.gui_disable_input = true
static func _picture() -> void:
	_pump(); DisplayServer.process_events()
	var now := Time.get_ticks_usec(); var gap := now - _last; _worst = maxi(_worst, gap)
	if talk and gap > 100000: print("BOOT        %4d ms without a picture: %s" % [gap / 1000, _what])
	_last = now; _paint(); RenderingServer.force_draw(true, gap / 1e6)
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
	for i in 3: _hop(base, 3, Vector2(at - 128.0 - i * 84.0 + sin(t * 1.9 + i) * 9.0, 706), 92.0, TIERS[i], t * 7.0 + i * 1.1, 13.0)
	_hop(base, 1, Vector2(at + 4.0, 704), 96.0, Color("f3cf9e"), t * 10.0, 20.0)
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

## Draws the finished scene behind the screen, a few new materials at a time. A graphics driver may need a while for each of
## them, the very first time even seconds for all.
func _warm() -> void:
	var root := get_tree().root; root.disable_3d = false
	if _args.has("nowarm"): return
	var kinds := {}; var none: Array[MultiMesh] = []
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		var key := _look(g)
		if not kinds.has(key): kinds[key] = []
		kinds[key].append(g); g.visible = false
		if g is MultiMeshInstance3D and g.multimesh and g.multimesh.instance_count > 0 and g.multimesh.visible_instance_count == 0: none.append(g.multimesh); g.multimesh.visible_instance_count = 1
	var list := kinds.values(); var n := 1; var i := 0
	while i < list.size():
		for k in mini(n, list.size() - i): for g: GeometryInstance3D in list[i + k]: g.visible = true
		i += n; _what = "materials %d of %d" % [mini(i, list.size()), list.size()]; var t := Time.get_ticks_usec(); _picture()
		var took := Time.get_ticks_usec() - t; n = maxi(1, n / 2) if took > 120000 else n * 2 if took < 60000 else n
	for m in none: m.visible_instance_count = 0
static func _look(g: GeometryInstance3D) -> String:
	var out := g.get_class(); var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
	var mats: Array = [g.material_override]
	if mesh and mats[0] == null: for s in mesh.get_surface_count(): mats.append(g.get_active_material(s) if g is MeshInstance3D else mesh.surface_get_material(s))
	for m: Material in mats: if m: out += str(m.shader.get_rid().get_id()) if m is ShaderMaterial and m.shader else str(m.get_rid().get_id())
	return out

func _process(dt: float) -> void:
	if not (_queue.is_empty() and _asked.is_empty()): _pump()
	if not up or _layer == null: return
	if _out < 0.0 or (hold.is_valid() and hold.call()): _last = Time.get_ticks_usec(); _paint(); return
	if _wait > 0: _wait -= 1; _paint(); return
	if _out == FADE: mark("gone, worst gap %d ms" % (_worst / 1000)); _notes.set_value("seconds", _kind, snappedf((Time.get_ticks_usec() - _t0) / 1e6, 0.01)); _notes.save(NOTES); get_tree().root.gui_disable_input = false
	_out -= minf(dt, 0.05)
	if _out > 0.0: _paint(_out / FADE); return
	fetch(_later); _later = []; up = false; _out = -1.0; _layer.queue_free(); _layer = null
