class_name PadKeyboard extends UiScreen
## Letters for the few text fields when there is no keyboard: seed, address and name.
const ROWS: Array[String] = ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm._:"]
var edit: LineEdit
var _caps := false
var _keys: Array[TinButton] = []
func _ready() -> void:
	dim = 0.55; stage.draw.connect(_draw_box)
	for y in ROWS.size():
		for x in 10:
			var b := TinButton.make(ROWS[y][x], UI.CREAM, Callable(), "", 38); b.pressed.connect(func() -> void: put(b.text)); UI.place(b, stage, Rect2(420 + x * 109, 470 + y * 98, 100, 88)); _keys.append(b)
	var last := [["Shift", UI.PLUM_3, shift, 209.0], ["Space", UI.CREAM, put.bind(" "), 427.0], ["Erase", UI.RED, erase, 209.0], ["Done", UI.GREEN, close, 218.0]]; var at := 420.0
	for k in last: UI.place(TinButton.make(k[0], k[1], k[2], "", 32), stage, Rect2(at, 862, k[3], 88)); at += k[3] + 9.0
	UI.slide(stage, Vector2(0, 200), 0.3)
func put(c: String) -> void:
	if not is_instance_valid(edit): close(); return
	if edit.max_length > 0 and edit.text.length() >= edit.max_length: Audio.ui(&"ui_deny"); return
	_write(edit.text + c)
func erase() -> void: if is_instance_valid(edit): _write(edit.text.left(-1))
func shift() -> void:
	_caps = not _caps
	for b in _keys: b.text = b.text.to_upper() if _caps else b.text.to_lower()
func _write(t: String) -> void: edit.text = t; edit.caret_column = t.length(); edit.text_changed.emit(t)
func _process(dt: float) -> void:
	super(dt); stage.queue_redraw()
	if not is_instance_valid(edit) or not edit.is_visible_in_tree(): close()
func _draw_box() -> void:
	var ci := stage.get_canvas_item()
	UI.plate(ci, Rect2(370, 296, 1190, 704), UI.PLUM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.PLUM_3, "inset_gap": 12.0, "wonk": 5.0, "seed": 27, "shine": false})
	UI.plate(ci, Rect2(420, 338, 1090, 98), UI.CREAM, {"r": 20, "lip": 0.0, "seed": 6, "shine": false})
	if not is_instance_valid(edit): return
	var t := edit.text
	if t == "": UI.text(ci, Vector2(452, 386), edit.placeholder_text, 40, Color(UI.INK, 0.4))
	var w := UI.text(ci, Vector2(452, 386), t, 44, UI.INK, 0, UI.black)
	if fmod(clock, 1.0) < 0.6: UI.rr(ci, Rect2(456 + w, 360, 5, 52), 2, UI.RED)
func pad_default() -> Control: return _keys[10]
func pad_button(b: int) -> bool:
	if b == JOY_BUTTON_X: erase()
	elif b == JOY_BUTTON_Y: put(" ")
	elif b == JOY_BUTTON_LEFT_STICK: shift()
	else: return false
	Audio.ui(&"ui_click"); return true
func pad_hints() -> String: return "[A] Type     [X] Erase     [Y] Space     [L3] Shift     [B] Done"
