extends Node
## Controllers, apart from the bindings (those are in Settings): which device was used last, stick
## shaping, rumble and menu navigation. Everything that differs on a pad asks `Pad.active`.
signal device_changed(pad: bool)

## True from the first pad input until a key or a mouse button is pressed. Moving the mouse is not enough: gyro aiming and
## the trackpads of a Steam Deck are mouse motion too.
var active := false
## The pad that spoke last. Only this one is read and only this one rumbles.
var device := 0
var nav: PadNav
## Motor levels right now: x light and fast, y heavy and slow.
var motor := Vector2.ZERO

const OUTER := 0.95
const BUZZ_EVERY := 0.05
var _buzz: Array[Dictionary] = []
var _buzz_t := 0.0
## The pad went to sleep while the village ran itself.
var _lost := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	nav = PadNav.new(); nav.name = "Nav"; add_child(nav)
	# The window signal comes before any _input, so a screen that swallows the event cannot hide it from us.
	get_window().window_input.connect(_watch)
	Input.joy_connection_changed.connect(_on_plug)
	# A Deck in hand has nothing else to press.
	if OS.get_environment("SteamDeck") == "1": use(true)

func _exit_tree() -> void: Input.stop_joy_vibration(device)

func _watch(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.pressed:
		device = e.device; use(true)
		if not Game.automated() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = free_cursor()
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.5: device = e.device; use(true)
	elif not active: return
	elif (e is InputEventKey or e is InputEventMouseButton) and e.pressed: use(false)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN and e.relative.length() > 2.0 and not Game.automated():
		# In a menu the arrow comes back, so whoever put the pad down can see what to click.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Whose letters and shapes to draw on the buttons: 0 Xbox, 1 PlayStation, 2 Nintendo. The player's pick, else the pad's own name.
func family() -> int:
	var pick := int(Settings.get_v("pad_icons"))
	if pick > 0: return pick - 1
	var n := Input.get_joy_name(device).to_lower()
	for w: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]: if n.contains(w): return 1
	for w: String in ["nintendo", "switch", "joy-con", "joycon"]: if n.contains(w): return 2
	return 0

func use(pad: bool) -> void:
	if pad == active: return
	active = pad
	if not Game.automated() and Input.mouse_mode in [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_HIDDEN]: Input.mouse_mode = free_cursor()
	if not pad: _buzz.clear()
	nav.wake(); device_changed.emit(pad)

## The mouse mode for "nobody holds the mouse": no arrow on screen while a pad is in use.
func free_cursor() -> Input.MouseMode: return Input.MOUSE_MODE_HIDDEN if active else Input.MOUSE_MODE_VISIBLE

## Who has the mouse. A scripted run only writes it down: it must not take the mouse of whoever sits at this computer.
var _noted := Input.MOUSE_MODE_VISIBLE
func mouse() -> Input.MouseMode: return _noted if Game.automated() else Input.mouse_mode
func set_mouse(m: Input.MouseMode) -> void:
	if Game.automated(): _noted = m
	else: Input.mouse_mode = m

func _on_plug(id: int, on: bool) -> void:
	if on and _lost:
		_lost = false
		if Game.hud: Game.hud.toast("Controller is back")
	if on or not active or id != device: return
	# Flat batteries should not cost the Town Hall.
	use(false)
	# Pads switch themselves off when nobody touches them, which is the whole point of a village that runs itself.
	if Background.hands_free(): _lost = true; return
	if Game.hud and GameState.active() and not Game.hud.any_open() and Net.player_count() <= 1: Game.hud.open_pause()

func _input(e: InputEvent) -> void: if active and nav.input(e): get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- highlight helpers for the widgets

## Should this widget look picked? A pad has its own cursor, so a mouse resting under it does not count.
func hot(c: Control) -> bool:
	if active: return nav.cur == c
	if c is BaseButton and (c as BaseButton).is_hovered(): return true
	# A button keeps the focus after a click, but only the arrow keys make it speak for itself (that is what the true asks):
	# else it stays lit, with its tip open, after the mouse has left.
	return c.has_focus(true) and not (c.get_viewport().gui_get_hovered_control() is BaseButton)
func focus_on(c: Control) -> bool: return nav.cur == c if active else c.has_focus(true)

# ---------------------------------------------------------------- sticks

func raw(axis_x: JoyAxis) -> Vector2: return Vector2(Input.get_joy_axis(device, axis_x), Input.get_joy_axis(device, (axis_x + 1) as JoyAxis))
## Radial deadzone, then a curve that is gentle in the middle and quick at the rim.
static func shape(v: Vector2, dead: float) -> Vector2:
	var m := v.length()
	if m <= dead: return Vector2.ZERO
	var t := clampf((m - dead) / maxf(0.05, OUTER - dead), 0.0, 1.0)
	return v / m * (0.3 * t + 0.7 * t * t)
func look() -> Vector2: return shape(raw(JOY_AXIS_RIGHT_X), float(Settings.get_v("pad_deadzone")))

# ---------------------------------------------------------------- rumble

## light and heavy are 0..1. Overlapping calls do not cancel each other: the strongest one is felt.
func rumble(light: float, heavy: float, time: float) -> void:
	if not active or float(Settings.get_v("rumble")) <= 0.0: return
	if _buzz.size() >= 10: _buzz.remove_at(0)
	_buzz.append({"l": clampf(light, 0, 1), "h": clampf(heavy, 0, 1), "t": time, "n": maxf(time, 0.01)})

func _process(dt: float) -> void:
	var was := motor; motor = Vector2.ZERO
	if not _buzz.is_empty():
		if get_tree().paused and BossIntro.now == null: _buzz.clear()
		for b in _buzz:
			var f: float = 0.35 + 0.65 * clampf(b.t / b.n, 0.0, 1.0)
			motor = Vector2(maxf(motor.x, b.l * f), maxf(motor.y, b.h * f)); b.t -= dt
		_buzz = _buzz.filter(func(b: Dictionary) -> bool: return b.t > 0.0)
		motor *= float(Settings.get_v("rumble"))
	_buzz_t -= dt
	if motor.length() < 0.01:
		if was != Vector2.ZERO: Input.stop_joy_vibration(device)
	elif _buzz_t <= 0.0 or motor.x > was.x + 0.1 or motor.y > was.y + 0.1:
		_buzz_t = BUZZ_EVERY; Input.start_joy_vibration(device, minf(1.0, motor.x), minf(1.0, motor.y), BUZZ_EVERY * 2.5)
