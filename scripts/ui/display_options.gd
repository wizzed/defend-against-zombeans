class_name DisplayOptions
## Applies window options from Settings. Rendering quality is read by the environment itself.
enum { WINDOW, BORDERLESS, EXCLUSIVE }
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
## The Quality row. Nothing stores which one was picked: it follows from the values, so it can never disagree with them.
const NAMES: Array[String] = ["Potato", "Low", "Steam Deck", "Medium", "High"]
enum { POTATO, LOW, DECK, MEDIUM, HIGH }
const PRESETS: Array[Dictionary] = [
	{"detail": 0, "shadows": 0, "render_scale": 0.6, "glow": false, "fog": true},
	{"detail": 1, "shadows": 0, "render_scale": 0.8, "glow": false, "fog": true},
	{"detail": 1, "shadows": 1, "render_scale": 0.8, "glow": true, "fog": true},
	{"detail": 2, "shadows": 2, "render_scale": 1.0, "glow": true, "fog": true},
	{"detail": 3, "shadows": 3, "render_scale": 1.25, "glow": true, "fog": true},
]

## by_hand: the player just touched a row, which counts for more than how the game was started.
static func apply(by_hand := false) -> void:
	if Game.blind(): return
	if by_hand: _asked = 0
	_window()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_v("vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(Settings.get_v("max_fps"))

## Whoever starts the game with a window of their own (--resolution, --maximized) keeps it. Godot swallows those arguments, so
## the window it opened is compared with the one in project.godot. Asking for exactly that size cannot be seen this way:
## "-- --windowed" says it out loud.
static var _asked := -1
static func asked_for_window() -> bool:
	if _asked < 0:
		var plain := Vector2i(int(ProjectSettings.get_setting("display/window/size/window_width_override")), int(ProjectSettings.get_setting("display/window/size/window_height_override")))
		var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
		# On a screen too small for the plain window the system may have cut it down itself.
		var fits := plain.x <= room.x and plain.y <= room.y
		_asked = int(Game.flag("windowed") or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED or (fits and DisplayServer.window_get_size() != plain))
	return _asked == 1

static func _window() -> void:
	if asked_for_window(): return
	var want := clampi(int(Settings.get_v("window_mode")), WINDOW, EXCLUSIVE); var mode := DisplayServer.window_get_mode()
	var now := BORDERLESS if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else EXCLUSIVE if mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN else WINDOW
	if want == BORDERLESS and now != want: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif want == EXCLUSIVE and now != want: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif want == WINDOW:
		if now != WINDOW: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var size: Vector2i = Settings.get_v("window_size")
		# A window pulled to another size by hand stays that way until the row is touched.
		if now != WINDOW or size != _size: _place(size)
		_size = size

static var _size := Vector2i(1600, 900)      ## What project.godot opens.
static func _place(size: Vector2i) -> void:
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	size = size.min(room.size)
	DisplayServer.window_set_size(size); DisplayServer.window_set_position(room.position + (room.size - size) / 2)

## Window sizes that fit this screen, and always the one in use.
static func sizes() -> Array[Vector2i]:
	var room := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()); var out: Array[Vector2i] = []
	for s in SIZES: if (s.x <= room.x and s.y <= room.y) or s == Settings.get_v("window_size"): out.append(s)
	return out if not out.is_empty() else [SIZES[0]] as Array[Vector2i]

## Index into NAMES, -1 when the player mixed their own.
static func preset() -> int:
	for i in PRESETS.size():
		var same := true
		for k: String in PRESETS[i]: if not is_equal_approx(float(PRESETS[i][k]), float(Settings.get_v(k))): same = false
		if same: return i
	return -1
static func set_preset(i: int) -> void: for k: String in PRESETS[i]: Settings.set_v(k, PRESETS[i][k])
