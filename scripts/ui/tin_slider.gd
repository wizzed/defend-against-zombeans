class_name TinSlider extends Control
## Fat slider with a round knob.
signal value_changed(v: float)
var min_v := 0.0; var max_v := 1.0; var step := 0.05
var value := 0.5: set = _set_value
var fmt := func(v: float) -> String: return "%d%%" % roundi(v * 100)
var color := UI.GOLD
var _drag := false
var _s := Vector2.ZERO
func _init() -> void: custom_minimum_size = Vector2(420, 56); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
func _set_value(v: float) -> void:
	v = clampf(snappedf(v, step), min_v, max_v)
	if v != value: value = v; queue_redraw()
func _user(v: float) -> void:
	var o := value; value = v
	if value != o: value_changed.emit(value)
func _track() -> Rect2: return Rect2(24, size.y * 0.5 - 9, size.x - 150, 18)
func pad_adjust(d: int) -> void: Audio.ui(&"ui_slider"); _user(value + step * d)
func pad_press() -> void: pass
func _gui_input(e: InputEvent) -> void:
	# Not on one line: an elif belongs to the nearest if, and the drag was never seen.
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if _drag: _at(e.position.x)
		accept_event()
	elif e is InputEventMouseMotion and _drag: _at(e.position.x); accept_event()
	elif e.is_action_pressed("ui_left", true): _user(value - step); accept_event()
	elif e.is_action_pressed("ui_right", true): _user(value + step); accept_event()
func _at(x: float) -> void: _user(min_v + (x - _track().position.x) / _track().size.x * (max_v - min_v))
func _process(dt: float) -> void:
	var p := _s; _s = UI.spring(_s, 1.0 if _drag else 0.0, dt)
	if absf(p.x - _s.x) > 0.001: queue_redraw()
func _notification(w: int) -> void: if w in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]: queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var t := _track(); var f := (value - min_v) / (max_v - min_v)
	UI.bar(ci, t, f, color)
	var k := Vector2(t.position.x + t.size.x * f, size.y * 0.5); var r := 19.0 + _s.x * 4.0
	UI.circle(ci, k + Vector2(0, 4), r + 5, UI.INK); UI.circle(ci, k, r + 5, UI.GOLD if Pad.focus_on(self) else UI.INK)
	UI.circle(ci, k + Vector2(0, 3), r, UI.CREAM_2); UI.circle(ci, k, r - 1, UI.CREAM); UI.circle(ci, k, r * 0.34, UI.RED)
	UI.text(ci, Vector2(size.x - 4, size.y * 0.5), fmt.call(value), 26, UI.CREAM, 2, UI.black)
