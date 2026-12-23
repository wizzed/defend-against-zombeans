class_name TinPicker extends Control
## Left / right chooser for short lists.
signal picked(index: int)
var items: Array = []
var index := 0: set = _set_index
## Optional: draw a colour chip per item.
var chips: Array = []
var _s := Vector2.ZERO
var _hot := 0
func _init() -> void: custom_minimum_size = Vector2(420, 56); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
static func make(list: Array, i: int, cb: Callable) -> TinPicker:
	var p := TinPicker.new(); p.items = list; p.index = i; p.picked.connect(cb)
	return p
func _set_index(i: int) -> void: index = i; queue_redraw()
func step(d: int) -> void:
	index = posmod(index + d, items.size()); _s = Vector2(d * 0.35, 0); Audio.ui(&"ui_click"); picked.emit(index)
func pad_adjust(d: int) -> void: step(d)
func pad_press() -> void: step(1)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: step(-1 if e.position.x < size.x * 0.4 else 1)
	elif e is InputEventMouseMotion:
		var h := -1 if e.position.x < size.x * 0.4 else 1
		if h != _hot: _hot = h; queue_redraw()
	elif e.is_action_pressed("ui_left", true): step(-1); accept_event()
	elif e.is_action_pressed("ui_right", true): step(1); accept_event()
func _notification(w: int) -> void:
	if w in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_MOUSE_EXIT]: _hot = 0; queue_redraw()
func _process(dt: float) -> void:
	var p := _s; _s = UI.spring(_s, 0.0, dt)
	if absf(p.x - _s.x) > 0.001: queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var cy := size.y * 0.5
	UI.rr(ci, Rect2(5, cy - 26, size.x - 10, 52), 16, UI.GOLD if Pad.focus_on(self) else UI.INK)
	UI.rr(ci, Rect2(10, cy - 21, size.x - 20, 42), 12, UI.PLUM_2)
	for d in [-1, 1]:
		Glyphs.draw(ci, "left" if d < 0 else "right", Vector2(34 if d < 0 else size.x - 34, cy), 28 if _hot != d else 34, UI.GOLD, 3)
	if items.is_empty(): return
	var x := size.x * 0.5 + _s.x * 60.0
	if index < chips.size():
		UI.circle(ci, Vector2(x - UI.width(str(items[index]), 26) * 0.5 - 24, cy), 16, UI.INK); UI.circle(ci, Vector2(x - UI.width(str(items[index]), 26) * 0.5 - 24, cy), 12, chips[index])
	UI.text(ci, Vector2(x, cy), str(items[index]), 26, UI.CREAM, 1)
