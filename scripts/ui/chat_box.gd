class_name ChatBox extends HudPart
## Co-op: what everybody said, with the time, on the left side of the screen for as long as there is somebody to talk to.
## In the village Enter opens the line to write on (see ChatLine), in the lobby it is always there. The words live in Net.chats.
const W := 430.0
const FS := 21
const ROW := 27.0
const FOOT := 48.0
## The line to write on is taller than the hint.
const DESK := 66.0
const PAD := 14.0
var lobby := false
var line: LineEdit
## Rows scrolled back from the newest.
var scroll := 0
## 1 when somebody just spoke, down to 0 in FRESH seconds. The dark back leaves in the last GO of them; the words stay.
const FRESH := 6.0
const GO := 1.5
var fresh := 1.0
var _rows: Array[Dictionary] = []
var _for := Vector2(-1, -1)

func _ready() -> void:
	line = LineEdit.new(); line.max_length = Net.CHAT_LEN; line.placeholder_text = "Say something, Enter sends it"; line.add_theme_font_size_override("font_size", FS)
	line.keep_editing_on_text_submit = lobby; line.context_menu_enabled = false; line.visible = lobby; line.text_submitted.connect(_send); add_child(line)
	if lobby: mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_place); _place(); Net.chat.connect(_heard)
func _place() -> void:
	line.position = Vector2(8, size.y - DESK + 4.0); line.size = Vector2(size.x - 16.0 - (110.0 if lobby else 0.0), DESK - 12.0)
func _process(dt: float) -> void:
	clock += dt; fresh = maxf(0.0, fresh - dt / FRESH)
	if not lobby: visible = Net.online
	if visible: paint(dt, 15.0)

## How much of the dark back there is, 0 to 1.
func back() -> float: return 1.0 if lobby or writing() else smoothstep(0.0, 1.0, minf(1.0, fresh * FRESH / GO))
func writing() -> bool: return line.visible and not lobby
func write(on: bool) -> void:
	line.visible = on; line.clear(); scroll = 0; fresh = 1.0; queue_redraw()
	if on: line.edit.call_deferred()
	elif line.has_focus(): line.release_focus()
func _send(t: String) -> void:
	Net.say(t); line.clear(); scroll = 0
	if not lobby and Game.hud: Game.hud.close_all()
func send() -> void: _send(line.text)
func _heard(peer: int, _t: String) -> void:
	fresh = 1.0
	if scroll > 0: var was := _rows.size(); _wrap(); scroll += maxi(0, _rows.size() - was)
	if peer != 0 and peer != Net.my_id(): Audio.play(&"emote", -8.0, 1.2)

## Older with a positive number.
func turn(by: int) -> void: fresh = 1.0; _wrap(); scroll = clampi(scroll + by, 0, maxi(0, _rows.size() - _room())); queue_redraw()
func foot() -> float: return DESK if lobby or writing() else FOOT
func _room() -> int: return maxi(1, int((size.y - foot() - PAD) / ROW))
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: turn(2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -2); accept_event()

## Breaks everything into rows no wider than the box. The first one of a message carries the time and the name.
func _wrap() -> void:
	var now := Vector2(Net.chat_n, size.x)
	if now == _for: return
	_for = now; _rows.clear(); var right := size.x - PAD
	for m in Net.chats:
		var x0 := PAD + UI.width(UI.steady(m.time), 18) + 9.0; var x := x0; var r := {"time": m.time, "name": m.name, "col": m.color, "nx": x0, "x": x0, "t": ""}
		if m.name != "": x += UI.width(m.name + ":", FS, UI.black) + 8.0; r.x = x
		var at: float = x
		for w: String in m.text.split(" ", false):
			# A word longer than a whole row is cut wherever the row ends.
			while true:
				var with: String = w if r.t == "" else r.t + " " + w
				if at + UI.width(with, FS) <= right: r.t = with; break
				if r.t != "" or at > x0:
					if r.t == "" and UI.width(w, FS) > right - x0 and at < right - 60.0: pass
					else: _rows.append(r); r = {"time": "", "name": "", "nx": x0, "x": x0, "t": ""}; at = x0; continue
				var n := 1
				while n < w.length() and at + UI.width(w.left(n + 1), FS) <= right: n += 1
				r.t = w.left(n); w = w.substr(n); _rows.append(r); r = {"time": "", "name": "", "nx": x0, "x": x0, "t": ""}; at = x0
				if w == "": break
		if r.t != "" or r.name != "": r.sys = m.name == ""; _rows.append(r)
		if m.name == "": for k in range(_rows.size() - 1, -1, -1): _rows[k].sys = true; if _rows[k].time != "": break

func _draw() -> void:
	_wrap(); var ci := get_canvas_item(); var on := lobby or writing()
	# Without the back the words carry a thicker dark edge, to be read on sand and sky.
	var dark := back(); var edge := roundi(lerpf(6.0, 3.0, dark))
	UI.rr(ci, Rect2(Vector2.ZERO, size), 18, Color(UI.INK, 0.94 if on else 0.78 * dark))
	UI.rr(ci, Rect2(Vector2(4, 4), size - Vector2(8, 8)), 15, Color(UI.PLUM, 0.9 if on else 0.35 * dark))
	var room := _room(); scroll = clampi(scroll, 0, maxi(0, _rows.size() - room)); var last := _rows.size() - scroll; var y := size.y - foot() - ROW * 0.5 - 4.0
	for k in range(last - 1, maxi(-1, last - 1 - room), -1):
		var r := _rows[k]
		if r.time != "": UI.text(ci, Vector2(PAD, y), r.time, 18, UI.MUTE.lerp(UI.CREAM, 0.5 * (1.0 - dark)), 0, null, edge)
		if r.name != "": UI.text(ci, Vector2(r.nx, y), r.name + ":", FS, r.col, 0, UI.black, edge)
		UI.text(ci, Vector2(r.x, y), r.t, FS, UI.GOLD if r.get("sys", false) else UI.CREAM, 0, null, edge); y -= ROW
	if _rows.is_empty(): UI.text(ci, Vector2(PAD, y), "Nobody has said anything yet", FS, Color(UI.MUTE, dark), 0, null, 3)
	if scroll > 0: UI.text(ci, Vector2(size.x - PAD, size.y - foot() - ROW * 0.5 - 4.0), "Newer below", 18, UI.GOLD, 2, UI.black, 5)
	if on: return
	var c := Vector2(PAD, size.y - FOOT * 0.5 - 3.0)
	if Pad.active: UI.rich(ci, c, "Hold [ping], then [Y]  Chat", 20, UI.CREAM, 0, 3)
	else: UI.text(ci, c + Vector2(UI.keycap(ci, c, Settings.key_text("chat"), 29.0) + 9.0, 0), "Chat", 20, UI.CREAM, 0, null, edge)
