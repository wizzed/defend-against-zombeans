class_name PadNav extends CanvasLayer
## Menu navigation for controllers. Keeps one highlighted widget on whatever screen is in front and moves it
## by position, so screens lay themselves out freely and widgets without keyboard focus are reachable too.
## A screen (UiScreen, or anything with a `root` Control) may shape this with the pad_* methods at the end
## of ui_screen.gd. A widget may offer pad_press() and pad_adjust(direction).
const FIRST := 0.36
const NEXT := 0.115
const FAST := 0.05
## The title menu registers itself here.
var menu: Node
var cur: Control
var keys: PadKeyboard

var _host: Node
var _ring: Control
var _was := Rect2()                 ## where the highlight last was, to stay close when a page rebuilds
var _box := Rect2()                 ## animated highlight, in the widget's own space
var _clock := 0.0
var _press := 0.0
var _dir := Vector2i.ZERO; var _rep := 0.0; var _held := 0.0
var _armed := false                 ## a stick held since before the screen opened does nothing until let go
var _woke := -1

func _init() -> void: layer = 90; process_mode = Node.PROCESS_MODE_ALWAYS
func _ready() -> void:
	_ring = Control.new(); _ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; _ring.z_index = 50; _ring.theme = UI.theme(); add_child(_ring)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _ring.draw.connect(_draw_ring)

func typing() -> bool: return is_instance_valid(keys) and not keys.is_queued_for_deletion()
## The screen in front, or null while playing.
func host() -> Node:
	if typing(): return keys
	if Game.hud and Game.hud.screen: return Game.hud.screen
	if is_instance_valid(menu) and menu.is_inside_tree() and not menu.is_queued_for_deletion(): return menu
	return null
static func _root(h: Node) -> Control: return h as Control if h is Control else h.get("root")

## The device changed. The press that woke us only shows the highlight.
func wake() -> void:
	_woke = Engine.get_process_frames(); _dir = Vector2i.ZERO; _armed = false
	if Pad.active: _check()
	else: cur = null
## Start over from the screen's own choice, e.g. after switching a tab.
func refocus() -> void: cur = null; _was = Rect2()

func _process(dt: float) -> void:
	_ring.visible = Pad.active and host() != null
	if not Pad.active: return
	_clock += dt; _press = maxf(0.0, _press - dt)
	_check()
	if _host == null: return
	_stick(dt)
	_ring.queue_redraw()

func _check() -> void:
	var h := host()
	if h != _host: _host = h; cur = null; _was = Rect2(); _armed = false; _dir = Vector2i.ZERO
	if h == null: return
	if is_instance_valid(cur) and _usable(cur, _root(h)): _was = _rect(cur); return
	cur = null
	var best: Control = null
	if _was.has_area():
		var d := INF
		for c in _all():
			var e := _rect(c).get_center().distance_squared_to(_was.get_center())
			if e < d: d = e; best = c
	else:
		best = h.call("pad_default")
		if best == null or not _usable(best, _root(h)):
			var low := INF; best = null
			for c in _all():
				var r := _rect(c); var v := r.position.y * 3.0 + r.position.x
				if v < low: low = v; best = c
	if best: focus(best, true); _box = Rect2()

# ---------------------------------------------------------------- input

## Called with every event no screen wanted. True when it was for the menu.
func input(e: InputEvent) -> bool:
	if host() == null: return false
	if e is InputEventJoypadMotion: return e.axis <= JOY_AXIS_LEFT_Y
	if not e is InputEventJoypadButton: return false
	var b: JoyButton = e.button_index; var d := _dpad(b)
	if not e.pressed:
		if d != Vector2i.ZERO and d == _dir: _dir = Vector2i.ZERO
		return b != JOY_BUTTON_START
	_check()
	var waking := _woke == Engine.get_process_frames()
	if d != Vector2i.ZERO:
		_dir = d; _rep = FIRST; _held = 0.0
		if not waking: step(d)
		return true
	match b:
		JOY_BUTTON_A: if not waking: press()
		JOY_BUTTON_B: _host.call("pad_back")
		JOY_BUTTON_LEFT_SHOULDER: _host.call("pad_tab", -1)
		JOY_BUTTON_RIGHT_SHOULDER: _host.call("pad_tab", 1)
		_: return _host.call("pad_button", b)
	return true

static func _dpad(b: JoyButton) -> Vector2i:
	match b:
		JOY_BUTTON_DPAD_UP: return Vector2i.UP
		JOY_BUTTON_DPAD_DOWN: return Vector2i.DOWN
		JOY_BUTTON_DPAD_LEFT: return Vector2i.LEFT
		JOY_BUTTON_DPAD_RIGHT: return Vector2i.RIGHT
	return Vector2i.ZERO

func _stick(dt: float) -> void:
	var v := Pad.raw(JOY_AXIS_LEFT_X); var m := maxf(absf(v.x), absf(v.y))
	var pads := false
	for b: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]: pads = pads or Input.is_joy_button_pressed(Pad.device, b)
	if m < 0.35: _armed = true
	if not pads:
		var d := Vector2i.ZERO
		if _armed and m > (0.4 if _dir != Vector2i.ZERO else 0.55): d = Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))
		if d != _dir:
			_dir = d; _rep = FIRST; _held = 0.0
			if d != Vector2i.ZERO: step(d)
			return
	if _dir == Vector2i.ZERO: return
	_rep -= dt; _held += dt
	if _rep <= 0.0: _rep = FAST if _held > 1.4 and _dir.x != 0 and _adjusts(cur) else NEXT; step(_dir)

func press() -> void:
	if cur == null: return
	if cur is BaseButton and (cur as BaseButton).disabled: Audio.ui(&"ui_deny"); return
	_press = 0.12
	if cur.has_method("pad_press"): cur.call("pad_press")
	elif cur is LineEdit: type_into(cur)
	elif cur is BaseButton:
		var b := cur as BaseButton
		if b.toggle_mode: b.button_pressed = not b.button_pressed
		b.pressed.emit()
static func _adjusts(c: Control) -> bool: return c != null and c.has_method("pad_adjust") and not (c is PadSpot and not (c as PadSpot).adjust.is_valid())
func pressing(c: Control) -> bool: return Pad.active and _press > 0.0 and c == cur

func step(d: Vector2i) -> void:
	_check()
	if cur == null: return
	if d.x != 0 and _adjusts(cur): cur.call("pad_adjust", d.x); return
	var n := _find(d)
	if n: focus(n)

func focus(c: Control, quiet := false) -> void:
	cur = c; _was = _rect(c)
	var sc := _scroll_of(c)
	if sc: sc.ensure_control_visible(c); _was = _rect(c)
	if not quiet: Audio.ui(&"ui_hover")
	if _host: _host.call("pad_focused", c)

# ---------------------------------------------------------------- finding things

static func _rect(c: Control) -> Rect2: return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
static func _takes(c: Node) -> bool: return (c is BaseButton or c is LineEdit or c.has_method("pad_press")) and not c.has_meta("pad_skip")
static func _usable(c: Control, root: Control) -> bool:
	if not c.is_visible_in_tree() or root == null: return false
	var n: Node = c
	while n:
		# Freeing a page only marks its top node.
		if n.is_queued_for_deletion(): return false
		if n == root: return true
		n = n.get_parent()
	return false
func _all() -> Array[Control]:
	var out: Array[Control] = []; var r := _root(_host) if _host else null
	if r: _gather(r, out)
	return out
static func _gather(n: Node, out: Array[Control]) -> void:
	for c in n.get_children():
		if c.is_queued_for_deletion() or (c is CanvasItem and not c.visible): continue
		if c is Control and _takes(c) and not (c is BaseButton and c.disabled): out.append(c)
		_gather(c, out)
static func _scroll_of(c: Node) -> ScrollContainer:
	var n := c.get_parent()
	while n:
		if n is ScrollContainer: return n
		n = n.get_parent()
	return null

## Nearest widget that way: distance along the arrow, plus a stiff charge for being off to the side.
func _find(d: Vector2i) -> Control:
	var from := _rect(cur); var sc := _scroll_of(cur); var best: Control = null; var low := INF
	for c in _all():
		if c == cur: continue
		var r := _rect(c); var other := _scroll_of(c); var extra := 0.0
		if other and other != sc and not _rect(other).grow(4.0).has_point(r.get_center()): continue
		# Leave a list only when it has nothing more to offer in that direction.
		if sc and other != sc and d.y != 0: extra = 4000.0
		var s := _score(from, r, d) + extra
		if s < low: low = s; best = c
	return best
static func _score(a: Rect2, b: Rect2, d: Vector2i) -> float:
	var k := 0 if d.x != 0 else 1; var o := 1 - k; var sg := float(d[k])
	var ahead := (b.get_center()[k] - a.get_center()[k]) * sg
	if ahead < 6.0: return INF
	var gap := (b.position[k] - a.end[k]) if sg > 0.0 else (a.position[k] - b.end[k])
	# Overlapping along the arrow means it is beside us, not ahead.
	if gap < -0.5 * minf(a.size[k], b.size[k]): return INF
	var side := maxf(0.0, maxf(b.position[o] - a.end[o], a.position[o] - b.end[o]))
	return maxf(0.0, gap) + side * 2.6 + absf(b.get_center()[o] - a.get_center()[o]) * 0.25

# ---------------------------------------------------------------- typing

## Steam's keyboard when it is there, ours otherwise: the desktop one cannot be driven by a pad.
func type_into(e: LineEdit) -> void:
	if Platform.type_text(e): return
	keys = PadKeyboard.new(); keys.edit = e; add_child(keys); keys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	keys.closed.connect(func() -> void:
		keys = null; _check()
		if is_instance_valid(e) and _host and _usable(e, _root(_host)): focus(e, true))
	Audio.ui(&"ui_open"); _check()

# ---------------------------------------------------------------- drawing

func _draw_ring() -> void:
	var ci := _ring.get_canvas_item()
	if _host == null: return
	if is_instance_valid(cur) and cur.is_visible_in_tree():
		var want := Rect2(Vector2.ZERO, cur.size); var tr := cur.get_global_transform_with_canvas()
		if cur.has_method("pad_box"): want = cur.call("pad_box")
		# Swells a little on arrival, breathes while it waits.
		_box = want if not _box.has_area() else Rect2(_box.position.lerp(want.position, 0.4), _box.size.lerp(want.size, 0.4))
		var r := _box.grow(9.0 + sin(_clock * 5.0) * 2.0 - _press * 40.0)
		var pts := UI.tin(r, minf(26.0, minf(r.size.x, r.size.y) * 0.34), 2.0, 3)
		if cur.has_meta("pad_round"): pts = UI.arc_pts(r.get_center(), r.size.x * 0.5, 0.0, TAU); pts.remove_at(pts.size() - 1)
		UI.tilt(ci, tr)
		UI.line(ci, pts, UI.INK, 17.0, true); UI.line(ci, pts, UI.GOLD_2, 10.0, true); UI.line(ci, pts, UI.GOLD, 7.0, true)
		UI.tilt(ci)
	var t: String = _host.call("pad_hints")
	if t == "": return
	var w := UI.rich(ci, Vector2.ZERO, t, 25, Color.TRANSPARENT) + 52.0; var at := Vector2(36, _ring.size.y - 40)
	UI.plate(ci, Rect2(at.x, at.y - 27, w, 56), UI.PLUM, {"r": 18, "lip": 6.0, "ink": 4.0, "wonk": 2.0, "seed": 12, "shine": false})
	UI.rich(ci, at + Vector2(26, -2), t, 25, UI.CREAM)
