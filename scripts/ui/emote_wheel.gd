class_name EmoteWheel extends Control
## Co-op faces. Hold the key, move the mouse or tilt a stick towards a face, let go. Letting go in the middle sends nothing.
## A quick tap leaves the wheel open for whoever cannot hold a key: then a click or the same key picks. Walking goes on all the while.
const OUT := 318.0
const MID := 226.0
const DEAD := 34.0
const REACH := 110.0
const TAP := 0.22
static var now: EmoteWheel
var action := "emote"
var pick := -1
var latched := false
var _v := Vector2.ZERO
var _t := 0.0
var _s := Vector2.ZERO
var _big: Array[Vector2] = []

static func open(a: String) -> void:
	if is_instance_valid(now): return
	now = EmoteWheel.new(); now.action = a; Game.hud.root.add_child(now); Audio.ui(&"ui_open")
static func up() -> bool: return is_instance_valid(now) and not now.is_queued_for_deletion()
## Which of the player's keys rest while the wheel is up: all but those that move, and on a pad those too, A and B belong to the wheel.
static func holds(a: String) -> bool: return up() and (Pad.active or not a in ["jump", "dash", "sprint"])

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_preset(PRESET_FULL_RECT); z_index = 20
	for i in RunSync.EMOTES.size(): _big.append(Vector2.ZERO)
func _exit_tree() -> void: if now == self: now = null

func _process(dt: float) -> void:
	_t += dt; _s = UI.spring(_s, 1.0, dt, 420, 30)
	if Game.player == null or Game.player.dead or Game.player.build_mode or Game.hud.any_open() or not GameState.active(): quit(); return
	if Pad.active:
		var r := Pad.raw(JOY_AXIS_RIGHT_X)
		if r.length() > 0.5: aim(r.normalized() * REACH)
	if not latched and not Input.is_action_pressed(action):
		if pick >= 0: send(pick); return
		if Pad.active or _t < TAP: latched = true
		else: quit(); return
	for i in _big.size(): _big[i] = UI.spring(_big[i], 1.0 if i == pick else 0.0, dt, 420, 26)
	queue_redraw()

func aim(v: Vector2) -> void:
	_v = v.limit_length(REACH); var n := RunSync.EMOTES.size(); var was := pick
	pick = posmod(roundi((_v.angle() + PI * 0.5) / TAU * n), n) if _v.length() > DEAD else -1
	if pick != was and pick >= 0: Audio.ui(&"ui_hover")
func send(i: int) -> void: Net.send_cmd(&"net", &"cmd_emote", [i]); quit()
func quit() -> void:
	if Game.player: Game.player.swallow()
	queue_free(); now = null

func _input(e: InputEvent) -> void:
	if not up(): return
	if e is InputEventMouseMotion: aim(_v + e.relative); get_viewport().set_input_as_handled(); return
	if not e.is_pressed() or e.is_echo(): return
	var choose := false; var leave := false
	if e is InputEventMouseButton: choose = e.button_index == MOUSE_BUTTON_LEFT; leave = e.button_index == MOUSE_BUTTON_RIGHT
	elif e is InputEventJoypadButton:
		choose = e.button_index == JOY_BUTTON_A; leave = e.button_index == JOY_BUTTON_B
		if e.button_index == JOY_BUTTON_Y: _take(e); quit(); Net.run_sync.open_write(); return
	elif e is InputEventKey:
		var k: int = e.physical_keycode - KEY_1
		if k >= 0 and k < RunSync.EMOTES.size(): _take(e); send(k); return
		choose = latched and e.is_action(action); leave = e.is_action("pause")
	if not (choose or leave): return
	_take(e)
	if choose and pick >= 0: send(pick)
	else: quit()
## This press belongs to the wheel: no shot, no jump.
func _take(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if Game.player: Game.player.eat(e)

func _draw() -> void:
	var ci := get_canvas_item(); var c := size * 0.5; var n := RunSync.EMOTES.size(); var k := 0.8 + 0.2 * _s.x; modulate.a = clampf(_s.x * 1.5, 0.0, 1.0)
	UI.circle(ci, c, OUT * k, Color(UI.PLUM, 0.62)); UI.ring(ci, c, OUT * k, UI.INK, 7.0)
	var col: Color = PlayerController.HAND_COLORS[posmod(int(Settings.get_v("hand_color")), PlayerController.HAND_COLORS.size())]
	for i in n:
		var d := Vector2.from_angle(-PI * 0.5 + TAU * i / n); var at := c + d * MID * k; var b := _big[i].x
		if b > 0.02: UI.circle(ci, at, 60.0 + 18.0 * b, UI.INK); UI.circle(ci, at, 54.0 + 18.0 * b, UI.GOLD)
		face(ci, RunSync.EMOTES[i], at, 40.0 + 11.0 * b, col)
	UI.circle(ci, c, 104.0, UI.INK); UI.circle(ci, c, 97.0, UI.PLUM_2)
	if pick >= 0: UI.circle(ci, c + _v.normalized() * 97.0, 11.0, UI.INK); UI.circle(ci, c + _v.normalized() * 97.0, 7.0, UI.GOLD)
	UI.text(ci, c - Vector2(0, 14), RunSync.EMOTES[pick].capitalize() if pick >= 0 else "Pick a face", 27, UI.GOLD if pick >= 0 else UI.CREAM, 1, UI.black, 5)
	var tip := "Tilt [RS]" if Pad.active else "Move the mouse"
	if pick >= 0: tip = "Let go" if not latched else ("[A] Send" if Pad.active else "Click")
	UI.rich(ci, c + Vector2(0, 24), tip, 20, UI.CREAM, 1, 4)
	if Pad.active: UI.rich(ci, c + Vector2(0, OUT + 34), "[Y] Write     [B] Back", 22, UI.CREAM, 1, 5)
	elif latched: UI.rich(ci, c + Vector2(0, OUT + 34), "Right click: back", 22, UI.CREAM, 1, 5)

## One bean making a face, r is its radius.
static func face(ci: RID, id: String, c: Vector2, r: float, col: Color) -> void:
	var u := r / 40.0; var ink := UI.INK; var w := 4.5 * u
	UI.circle(ci, c, r + 5.0 * u, ink); UI.circle(ci, c, r, col)
	var l := c + Vector2(-14, -8) * u; var g := c + Vector2(14, -8) * u; var m := c + Vector2(0, 15) * u
	match id:
		"excited":
			for p in [l, g]: Glyphs.draw(ci, "star", p, 25.0 * u, UI.GOLD, 3)
			_grin(ci, m - Vector2(0, 6) * u, 14.0 * u)
		"smug":
			for p in [l, g]:
				UI.circle(ci, p, 8.5 * u, UI.CREAM); UI.circle(ci, p + Vector2(3, 2) * u, 4.5 * u, ink)
				UI.rr(ci, Rect2(p + Vector2(-10, -10) * u, Vector2(20, 9) * u), 2.0 * u, col.darkened(0.18)); _line(ci, [p + Vector2(-10, -1) * u, p + Vector2(10, -1) * u], w)
			_line(ci, [m + Vector2(-9, 1) * u, m + Vector2(3, 3) * u, m + Vector2(13, -5) * u], w)
		"surprised":
			for p in [l, g]: UI.circle(ci, p, 11.5 * u, ink); UI.circle(ci, p, 9.0 * u, UI.CREAM); UI.circle(ci, p, 4.0 * u, ink)
			UI.circle(ci, m + Vector2(0, 3) * u, 8.0 * u, ink)
		"confused":
			UI.circle(ci, l, 10.5 * u, ink); UI.circle(ci, l, 8.0 * u, UI.CREAM); UI.circle(ci, l, 3.6 * u, ink); UI.circle(ci, g, 4.5 * u, ink)
			_line(ci, [g + Vector2(-8, -12) * u, g + Vector2(8, -16) * u], w)
			_line(ci, [m + Vector2(-12, 3) * u, m + Vector2(-5, -2) * u, m + Vector2(3, 4) * u, m + Vector2(11, -1) * u], w)
		"angry":
			for s in [-1.0, 1.0]: UI.circle(ci, c + Vector2(14.0 * s, -4) * u, 5.5 * u, ink); _line(ci, [c + Vector2(23.0 * s, -20) * u, c + Vector2(6.0 * s, -11) * u], w * 1.2)
			UI.ring(ci, m + Vector2(0, 10) * u, 11.0 * u, ink, w, PI * 1.15, PI * 1.85)
		"sleepy":
			for p in [l, g]: UI.ring(ci, p, 8.0 * u, ink, w, 0.15 * PI, 0.85 * PI)
			UI.circle(ci, m + Vector2(0, 2) * u, 5.0 * u, ink); UI.text(ci, c + Vector2(30, -33) * u, "Zz", int(24.0 * u), UI.CREAM, 1, UI.black, 5)
		"dizzy":
			for p in [l, g]: for s in [-1.0, 1.0]: _line(ci, [p + Vector2(-7, -7.0 * s) * u, p + Vector2(7, 7.0 * s) * u], w)
			_line(ci, [m + Vector2(-13, 2) * u, m + Vector2(-6, -3) * u, m + Vector2(0, 3) * u, m + Vector2(6, -3) * u, m + Vector2(13, 2) * u], w)
static func _line(ci: RID, p: Array, w: float) -> void:
	for i in p.size() - 1: RenderingServer.canvas_item_add_line(ci, p[i], p[i + 1], UI.INK, w, true)
	for q: Vector2 in p: UI.circle(ci, q, w * 0.5, UI.INK)
static func _grin(ci: RID, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 17: pts.append(c + Vector2.from_angle(PI * i / 16.0) * r)
	UI.poly(ci, pts, UI.INK); UI.circle(ci, c + Vector2(0, r * 0.62), r * 0.3, UI.RED)
