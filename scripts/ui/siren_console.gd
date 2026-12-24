class_name SirenConsole extends UiScreen
## The Master Siren's control desk: a brass and red enamel machine with a dial you turn by hand.
const DIAL := Vector2(560, 494)
const A0 := -225.0
const A1 := 45.0
const COL_X := 998.0
const COL_W := 122.0
const TUBE_Y := 444.0
const TUBE_H := 194.0
var _want := -1; var _want_t := 0.0
var _needle := Vector2.ZERO           ## spring: shown volume
var _drag := false; var _drag_v := 0.0; var _drag_a := 0.0
var _lever := Vector2.ZERO; var _lever_drag := false
var _pulse := 0.0; var _deny := 0.0
var _mix_shown: Array[float] = [0, 0, 0, 0, 0]
## The tube somebody drags, and the share it was last sent.
var _tube := -1; var _sent := -1
var _plus: Array[TinButton] = []; var _minus: Array[TinButton] = []
var _unlock: TinButton; var _up: TinButton
var _rate := 0.0
var _hot := ""
## The first steps point at this one.
var more: TinButton
var _spot: PadSpot; var _spin := 0.0; var _spin_a := INF

var _why := ""; var _why_t := 0.0
func _denied(why: String) -> void: _why = why + (".   " + HudStatus.stop_text() if Game.siren.deny_code == &"jam" else ""); _why_t = 3.5
func _ready() -> void:
	Game.siren.denied.connect(_denied)
	close_action = "siren_console"
	var s := Game.siren
	if s == null: return
	_needle.x = s.volume
	for t in 5: _mix_shown[t] = s.mix[t]
	s.pulsed.connect(func(k: float) -> void: _pulse = maxf(_pulse, k)) if s.has_signal("pulsed") else null
	if s.has_signal("denied"): s.denied.connect(func(_r: String) -> void: _deny = 1.0)
	stage.draw.connect(_draw_machine); stage.mouse_filter = MOUSE_FILTER_PASS
	stage.gui_input.connect(_stage_input)
	# One button for quiet: it turns the dial to Relax, and becomes the emergency stop while that is blocked.
	_quiet = TinButton.make("RELAX", UI.GREEN, _hush, "", 30); _quiet.focus_mode = FOCUS_NONE; UI.place(_quiet, stage, Rect2(270, 812, 292, 84))
	var row := [["-10", UI.CREAM, func(): _dial_to(_now() - 10), 90], ["+10", UI.CREAM, func(): _dial_to(_now() + 10), 90], ["MAX", UI.GOLD, func(): _dial_to(s.cap()), 116]]
	var x := 572.0
	for r in row:
		var b := TinButton.make(r[0], r[1], r[2], "", 30); b.focus_mode = FOCUS_NONE
		if r[0] == "+10": more = b
		UI.place(b, stage, Rect2(x, 816, r[3], 76)); x += r[3] + 10
	for t in 5:
		var cx := COL_X + t * (COL_W + 6)
		var m := TinButton.make("-10", UI.CREAM, func(): Net.send_cmd(&"siren", &"cmd_shift_mix", [t, -10]), "", 22); m.focus_mode = FOCUS_NONE; UI.place(m, stage, Rect2(cx + 5, 652, 52, 54)); _minus.append(m)
		var p := TinButton.make("+10", UI.CREAM, func(): Net.send_cmd(&"siren", &"cmd_shift_mix", [t, 10]), "", 22); p.focus_mode = FOCUS_NONE; UI.place(p, stage, Rect2(cx + 65, 652, 52, 54)); _plus.append(p)
	_unlock = TinButton.make("Open", UI.GOLD, func(): Net.send_cmd(&"siren", &"cmd_unlock"), "", 24); _unlock.focus_mode = FOCUS_NONE; stage.add_child(_unlock)
	_up = TinButton.make("Siren level", UI.GOLD, func(): Net.send_cmd(&"siren", &"cmd_upgrade"), "", 27); _up.show_cost = true; _up.focus_mode = FOCUS_NONE
	UI.place(_up, stage, Rect2(1330, 802, 304, 94))
	# Only once the count is full, over everything else on the desk.
	_ring = TinButton.make("", UI.GOLD, _ring_it, "", 54); _ring.focus_mode = FOCUS_NONE; UI.place(_ring, stage, RING_AT); _ring.visible = false; _ring.pivot_offset = RING_AT.size * 0.5; _face = Control.new(); _face.mouse_filter = MOUSE_FILTER_IGNORE; _face.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _face.draw.connect(_draw_ring_face); _ring.add_child(_face)
	add_close(Vector2(1690, 84))
	_spot = PadSpot.make(Callable(), func(d: int) -> void: _dial_to(_now() + d * 10), true); UI.place(_spot, stage, Rect2(DIAL - Vector2(302, 302), Vector2(604, 604)))
	UI.place(PadSpot.make(func() -> void: Net.send_cmd(&"siren", &"cmd_overdrive")), stage, Rect2(879, 262, 104, 446))
	UI.slide(stage, Vector2(0, 160), 0.45)

var _quiet: TinButton
var _ring: TinButton
## Over the name plate, the one bright thing on a dimmed desk: nobody may wonder why the count stands still.
const RING_AT := Rect2(520, 18, 880, 176)
## The call and who comes, in the middle, between a devil and the key.
var _face: Control
func _draw_ring_face() -> void:
	var ci := _face.get_canvas_item(); var w := RING_AT.size.x; var t := BossManager.next_names(); var fs := 34
	while fs > 20 and UI.width(t, fs, UI.black) > w - 330.0: fs -= 1
	UI.text(ci, Vector2(w * 0.5, 62), "RING FOR THE BOSS", 58, UI.INK, 1, UI.black)
	UI.text(ci, Vector2(w * 0.5, 118), t, fs, UI.RED_2, 1, UI.black)
	Glyphs.draw(ci, "horns", Vector2(84, 84), 112 + 8.0 * sin(clock * 6.0), UI.RED, 6, 0.08 * sin(clock * 9.0))
	if not Pad.active: UI.keycap(ci, Vector2(w - 78, 84), "Enter", 56, 1)
	else: Glyphs.draw(ci, "horns", Vector2(w - 84, 84), 112 + 8.0 * sin(clock * 6.0), UI.RED, 6, -0.08 * sin(clock * 9.0))
func _draw_ring(ci: RID) -> void:
	UI.poly(ci, UI.tin(Rect2(210, 150, 1500, 806), 70, 5.0, 3), Color(UI.INK, 0.5))
	var c := RING_AT.get_center(); var n := 18
	for i in n:
		var a := TAU * i / n + clock * 0.35; var far := 620.0 + 40.0 * sin(clock * 3.0 + i)
		var u := Vector2.from_angle(a - 0.085); var v := Vector2.from_angle(a + 0.085)
		var low := clampf(minf(u.y, v.y) * 5.0, 0.0, 1.0)  # Only over the desk, not across the screen behind it.
		if low > 0.0: UI.poly(ci, PackedVector2Array([c, c + Vector2(u.x, u.y * 0.62) * far, c + Vector2(v.x, v.y * 0.62) * far]), Color(UI.GOLD, (0.30 if i % 2 == 0 else 0.16) * low))
	UI.rr(ci, RING_AT.grow(20.0 + 6.0 * sin(clock * 6.0)), 46, Color(UI.GOLD, 0.55)); UI.rr(ci, RING_AT.grow(14.0), 40, UI.INK)
	# Bulbs around it that chase each other.
	var r := RING_AT.grow(7.0); var all := 2.0 * (r.size.x + r.size.y); var bulbs := 44
	for i in bulbs:
		var d := all * i / bulbs; var p := r.position
		if d < r.size.x: p += Vector2(d, 0)
		elif d < r.size.x + r.size.y: p += Vector2(r.size.x, d - r.size.x)
		elif d < 2.0 * r.size.x + r.size.y: p += Vector2(2.0 * r.size.x + r.size.y - d, r.size.y)
		else: p += Vector2(0, all - d)
		var lit := (i + int(clock * 9.0)) % 3 == 0; UI.circle(ci, p, 9.0 if lit else 7.0, UI.CREAM if lit else UI.RED)
func _ring_it() -> void: Net.send_cmd(&"siren", &"cmd_ring"); Game.hud.close_all()
func _jammed() -> bool: return Game.siren.volume > 0 and Game.siren.jam_reason() != ""
func _hush() -> void:
	if _jammed(): _cut()
	else: _dial_to(0)
func _cut() -> void: _want_t = 0.0; Net.send_cmd(&"siren", &"cmd_cut")
func _now() -> int: return _want if _want_t > 0.0 else Game.siren.volume
func _dial_to(v: int) -> void:
	v = clampi(int(roundf(v / 10.0)) * 10, 0, Game.siren.cap())
	if v == _now(): return
	_want = v; _want_t = 0.6; Audio.ui(&"ui_slider")
	Net.send_cmd(&"siren", &"cmd_set_volume", [v])

func _angle(v: float) -> float: return deg_to_rad(lerpf(A0, A1, clampf(v / Game.siren.cap(), 0, 1.03)))

## Which open tube is here, -1 for none.
func _tube_at(at: Vector2) -> int:
	if Game.siren.unlocked < 2 or Game.siren.dead or at.y < TUBE_Y - 16.0 or at.y > TUBE_Y + TUBE_H - 18.0: return -1
	var t := floori((at.x - COL_X) / (COL_W + 6)); return t if at.x >= COL_X and t < Game.siren.unlocked else -1
func _slide(y: float) -> void:
	var v := clampi(roundi((TUBE_Y + TUBE_H - 34.0 - y) / (TUBE_H - 34.0) * 10.0) * 10, 0, 100)
	if v == _sent: return
	_sent = v; Audio.ui(&"ui_slider"); Net.send_cmd(&"siren", &"cmd_set_mix", [_tube, v])

func _stage_input(e: InputEvent) -> void:
	var s := Game.siren
	if s == null: return
	if e is InputEventMouseMotion: stage.mouse_default_cursor_shape = CURSOR_VSIZE if _tube >= 0 or _tube_at(e.position) >= 0 else CURSOR_ARROW
	if e is InputEventMouseButton:
		var at: Vector2 = e.position
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var d := 10 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -10
			var t := int((at.x - COL_X) / (COL_W + 6))
			if at.x > COL_X and t < s.unlocked and at.y > 230 and at.y < 730: Net.send_cmd(&"siren", &"cmd_shift_mix", [t, d])
			else: _dial_to(_now() + d)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and _tube_at(at) >= 0: _tube = _tube_at(at); _sent = s.mix[_tube]; _slide(at.y)
			elif e.pressed and at.distance_to(DIAL) < 330.0:
				_drag = true; _drag_a = (at - DIAL).angle(); _drag_v = _now()
				# Outside the knob the click jumps to that mark, like pushing the pointer with a finger.
				if at.distance_to(DIAL) > 190.0:
					var a := rad_to_deg(_drag_a)
					if a > 90.0: a -= 360.0
					_drag_v = clampf((a - A0) / (A1 - A0), 0, 1) * s.cap(); _dial_to(int(_drag_v))
			elif e.pressed and Rect2(876, 280, 110, 400).has_point(at): _lever_drag = true
			elif not e.pressed:
				_drag = false; _tube = -1
				if _lever_drag:
					_lever_drag = false
					if _lever.x > 0.6 or at.y < 420.0 or true: Net.send_cmd(&"siren", &"cmd_overdrive")
	elif e is InputEventMouseMotion:
		if _tube >= 0: _slide(e.position.y)
		elif _drag:
			var a := (e.position - DIAL as Vector2).angle()
			_drag_v = clampf(_drag_v + rad_to_deg(angle_difference(_drag_a, a)) / (A1 - A0) * s.cap(), 0, s.cap()); _drag_a = a
			_dial_to(int(roundf(_drag_v)))
		elif _lever_drag: _lever.x = clampf((e.position.y - 330.0) / 250.0, 0, 1); _lever.y = 0.0

func _input(e: InputEvent) -> void:
	super(e)
	if e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_LEFT, KEY_A, KEY_DOWN, KEY_S: _dial_to(_now() - 10)
			KEY_RIGHT, KEY_D, KEY_UP, KEY_W: _dial_to(_now() + 10)
			KEY_ENTER, KEY_KP_ENTER: if GameState.waiting(): _ring_it()
			KEY_HOME, KEY_0, KEY_R: _hush()
			KEY_END: _dial_to(Game.siren.cap())
			KEY_O: Net.send_cmd(&"siren", &"cmd_overdrive")
			KEY_U: Net.send_cmd(&"siren", &"cmd_upgrade")

func pad_default() -> Control: return _ring if _ring and GameState.waiting() else _spot
func pad_button(b: int) -> bool:
	if b == JOY_BUTTON_X: Net.send_cmd(&"siren", &"cmd_overdrive"); return true
	if b == JOY_BUTTON_Y: Net.send_cmd(&"siren", &"cmd_upgrade"); return true
	return false
func pad_hints() -> String: return ""
## The right stick is a hand on the knob: run it around the rim and the dial follows.
func _pad_spin() -> void:
	var v := Pad.raw(JOY_AXIS_RIGHT_X) if Pad.active else Vector2.ZERO
	if v.length() < 0.6: _spin_a = INF; return
	if _spin_a == INF: _spin = _now()
	else: _spin = clampf(_spin + rad_to_deg(angle_difference(_spin_a, v.angle())) / (A1 - A0) * Game.siren.cap(), 0, Game.siren.cap()); _dial_to(int(roundf(_spin)))
	_spin_a = v.angle()

func _process(dt: float) -> void:
	super(dt)
	var s := Game.siren
	if s == null: return
	_pad_spin()
	_want_t -= dt; _pulse = maxf(0.0, _pulse - dt * 2.0); _deny = maxf(0.0, _deny - dt * 1.6)
	if not s.has_signal("pulsed") and not s.relaxed: _pulse = 0.5 + 0.5 * sin(clock * 3.0)
	_needle = UI.spring(_needle, _drag_v if _drag else float(_now()), dt, 240, 17)
	if not _lever_drag: _lever = UI.spring(_lever, 1.0 if s.overdrive > 0.0 else 0.0, dt, 240, 16)
	for t in 5: _mix_shown[t] = lerpf(_mix_shown[t], s.mix[t], 1.0 - exp(-dt * 12.0))
	# What this setting brings once the horde has caught up with it, not the ramp on the way there.
	var due := WaveDirector.kills_per_second(s.volume, s.level, s.mix) * s.call_mult() * (Game.director.supply() if Game.director else 1.0) if s.volume > 0 and not s.dead else 0.0
	_why_t -= dt
	_rate = lerpf(_rate, due, 1.0 - exp(-dt * 8.0))
	for t in 5:
		_plus[t].visible = t < s.unlocked and s.unlocked > 1; _minus[t].visible = _plus[t].visible
		_plus[t].disabled = s.mix[t] >= 100 or s.dead; _minus[t].disabled = s.mix[t] <= 0 or s.dead
	_unlock.visible = s.unlocked < 5
	if _unlock.visible:
		_unlock.position = Vector2(COL_X + s.unlocked * (COL_W + 6) + 4, 548); _unlock.size = Vector2(COL_W - 8, 60)
		_unlock.color = UI.GOLD if Economy.can_afford(_ucost()) else UI.PLUM_3
	var maxed: bool = s.level >= DB.siren.levels.size()
	var jam := _jammed(); _quiet.text = "EMERGENCY STOP" if jam else "RELAX"; _quiet.color = UI.RED if jam else UI.GREEN; _quiet.font_size = 28 if jam else 32; _quiet.disabled = s.dead
	_ring.visible = GameState.waiting()
	if _ring.visible: _face.queue_redraw(); _ring.scale = Vector2.ONE * (1.0 + 0.025 * sin(clock * 6.0))
	for b in stage.get_children(): if b is TinButton and b != _ring: b.modulate = Color(0.62, 0.58, 0.62) if _ring.visible else Color.WHITE
	_spot.modulate.a = 0.35 if jam else 1.0 # The highlight runs across the words on the jam lamp.
	_up.text = "Full power" if maxed else "Siren level %d" % (s.level + 1); _up.disabled = maxed or s.dead; _up.show_cost = not maxed
	if not maxed:
		_up.cost = s.upgrade_cost(); _up.color = UI.GOLD if Economy.can_afford(_up.cost) else UI.PLUM_3
	stage.queue_redraw()
	# The whole desk hums along with the volume.
	var hum := (0.0 if s.relaxed else minf(1.0, s.effective() / 500.0) * 1.6) + _deny * 7.0
	stage.position = (size - stage.size) * 0.5 + Vector2(sin(clock * 71.0), cos(clock * 53.0)) * hum if clock > 0.5 else stage.position

func _ucost() -> Dictionary: return Game.siren.unlock_cost()

func _draw_machine() -> void:
	var ci := stage.get_canvas_item(); var s := Game.siren
	if s == null: return
	var live := not s.relaxed and not s.dead
	# Horn flares behind the cabinet
	for d in [-1, 1]: _flare(ci, Vector2(960 + d * 730, 330), d, live)
	# Feet and body
	for x in [330, 1590]: UI.plate(ci, Rect2(x - 70, 930, 140, 74), UI.BRASS_2, {"r": 18, "wonk": 2, "shine": false})
	UI.plate(ci, Rect2(210, 150, 1500, 806), UI.BRASS, {"r": 70, "lip": 20.0, "ink": 9.0, "wonk": 5.0, "seed": 3})
	UI.poly(ci, UI.tin(Rect2(240, 180, 1440, 758), 52, 4.0, 4), UI.INK)
	UI.poly(ci, UI.tin(Rect2(248, 188, 1424, 740), 46, 4.0, 4), UI.RED)
	UI.line(ci, UI.tin(Rect2(266, 206, 1388, 704), 36, 4.0, 4), UI.CREAM, 4.0, true)
	for p in [Vector2(226, 230), Vector2(1694, 230), Vector2(226, 860), Vector2(1694, 860), Vector2(226, 545), Vector2(1694, 545)]: UI.screw(ci, p, 9, p.y)
	_marquee(ci, s)
	_draw_dial(ci, s)
	_draw_lever(ci, s)
	_draw_columns(ci, s)
	_draw_bottom(ci, s)
	if _ring.visible: _draw_ring(ci)

func _flare(ci: RID, c: Vector2, d: int, live: bool) -> void:
	var k := 1.0 + _pulse * 0.10; var p := func(x: float, y: float) -> Vector2: return c + Vector2(x * d, y) * k
	var horn := PackedVector2Array([p.call(-90, -46), p.call(0, -60), p.call(120, -150), p.call(120, 150), p.call(0, 60), p.call(-90, 46)])
	UI.poly(ci, UI.inflate(horn, 9), UI.INK); UI.poly(ci, horn, UI.BRASS)
	UI.poly(ci, PackedVector2Array([p.call(-90, 12), p.call(0, 20), p.call(120, 62), p.call(120, 150), p.call(0, 60), p.call(-90, 46)]), UI.BRASS_2)
	var bell := Glyphs.C(0, 0, 1.0)[0] as PackedVector2Array
	for l in [[54.0, 178.0, UI.INK], [45.0, 168.0, UI.BRASS_3], [30.0, 140.0, UI.INK], [18.0 + _pulse * 8.0, 60.0 + _pulse * 20.0, UI.RED if live else UI.PLUM_3]]:
		var q := PackedVector2Array()
		for v in bell: q.append(c + Vector2(124 * d, 0) * k + v * Vector2(l[0], l[1]) * k)
		UI.poly(ci, q, l[2])
	if live:
		for i in 3:
			var f := fposmod(clock * 0.9 + i / 3.0, 1.0); var r := 60.0 + f * 130.0; var a := 0.0 if d > 0 else PI
			UI.band(ci, c + Vector2(130 * d, 0), r, 9.0, a - 0.6, a + 0.6, Color(UI.CREAM, (1.0 - f) * 0.8))

func _marquee(ci: RID, s: SirenController) -> void:
	UI.plate(ci, Rect2(620, 78, 680, 118), UI.CREAM, {"r": 30, "lip": 11.0, "ink": 8.0, "inset": UI.RED, "wonk": 3.0, "seed": 6, "screws": true, "inset_w": 3.5})
	UI.title(ci, Vector2(960, 122), "MASTER SIREN", 62, UI.RED, 1, 5.0, 6)
	for i in DB.siren.levels.size(): Glyphs.draw(ci, "star", Vector2(960 + (i - 2.5) * 36, 166), 30, UI.GOLD if i < s.level else UI.CREAM_3, 3.5)

func _label_step(cap: int) -> int: return 20 if cap <= 160 else (40 if cap <= 240 else (50 if cap <= 500 else 100))
func _draw_dial(ci: RID, s: SirenController) -> void:
	var cap := s.cap(); var c := DIAL
	UI.circle(ci, c + Vector2(0, 8), 304, UI.RED_2); UI.circle(ci, c, 300, UI.INK); UI.circle(ci, c, 290, UI.CREAM)
	# Scale: green relax notch, plain middle, red zone
	UI.band(ci, c, 262, 34, deg_to_rad(A0) - 0.13, _angle(0) + 0.045, UI.GREEN)
	var red := cap * SirenController.RED_FROM
	UI.band(ci, c, 262, 34, _angle(cap * 0.1), _angle(red), UI.CREAM_2)
	UI.band(ci, c, 262, 34, _angle(red), deg_to_rad(A1) + 0.05, UI.RED)
	var st := _label_step(cap); var minor := 10 if cap <= 350 else 20
	for v in range(0, cap + 1, minor):
		if v > red and v % st != 0: continue
		var a := _angle(v); var big: bool = v % st == 0; var d := Vector2.from_angle(a)
		RenderingServer.canvas_item_add_line(ci, c + d * (246 if v < red else 273), c + d * (278 if big or v >= red else 262), UI.INK, 6.0 if big else 3.5)
		if big and v > 0: UI.text(ci, c + d * 224, str(v), 27 if cap < 400 else 24, UI.INK if v <= red else UI.RED_2, 1, UI.black)
	# What the red is good for, written along it.
	var pay := "+%d%% coins" % roundi(SirenController.RED_PAY * 100.0); var pa := lerpf(_angle(red), deg_to_rad(A1), 0.5) - UI.width(pay, 24, UI.black) * 0.5 / 260.0
	for ch in pay:
		var cw := UI.width(ch, 24, UI.black) / 260.0
		UI.tilt(ci, Transform2D(pa + cw * 0.5 + PI * 0.5, c + Vector2.from_angle(pa + cw * 0.5) * 260.0)); UI.text(ci, Vector2.ZERO, ch, 24, UI.CREAM, 1, UI.black); pa += cw
	UI.tilt(ci)
	var ra := c + Vector2.from_angle(deg_to_rad(A0)) * 214
	Glyphs.draw(ci, "bean", ra + Vector2(6, -4), 46, UI.GREEN, 4)
	# Effective volume rider on the rim
	var eff := s.effective(); var ea := _angle(eff) + (sin(clock * 40) * 0.012 if eff > cap else 0.0)
	if eff > 0.0 and absf(eff - s.volume) > 1.0: Glyphs.draw(ci, "arrow", c + Vector2.from_angle(ea) * 300, 46, UI.GOLD, 5, ea - PI / 2)
	# Knob
	var na := _angle(_needle.x) + sin(clock * 60.0) * (0.0 if s.relaxed else minf(0.012, s.effective() * 0.00003))
	UI.circle(ci, c + Vector2(0, 14), 186, Color(UI.INK, 0.35))
	var knob := PackedVector2Array(); var knob_in := PackedVector2Array(); var ink := PackedVector2Array()
	for i in 96:
		var a := na + TAU * i / 96.0; var r := 172.0 + 9.0 * cos((a - na) * 12.0); var d := Vector2.from_angle(a)
		ink.append(c + d * (r + 8)); knob.append(c + d * r); knob_in.append(c + Vector2(0, -5) + d * (r - 9))
	UI.poly(ci, ink, UI.INK); UI.poly(ci, knob, UI.BRASS_2); UI.poly(ci, knob_in, UI.BRASS)
	UI.band(ci, c + Vector2(0, -5), 148, 7, -2.6, -1.3, UI.BRASS_3)
	var d := Vector2.from_angle(na); var n := d.orthogonal()
	var ptr := PackedVector2Array([c + d * 192, c + d * 116 + n * 21, c + d * 118 - n * 21])
	UI.poly(ci, UI.inflate(ptr, 7), UI.INK); UI.poly(ci, ptr, UI.RED)
	UI.circle(ci, c, 128, UI.INK); UI.circle(ci, c, 119, UI.CREAM if s.volume > 0 or _needle.x > 5 else UI.GREEN)
	UI.line(ci, UI.arc_pts(c, 108, 0, TAU), UI.CREAM_2 if s.volume > 0 else UI.CREAM, 3)
	if s.dead: UI.text(ci, c, "KAPUT", 56, UI.RED, 1, UI.black)
	elif _now() == 0:
		if s.spin_down > 0.0: UI.text(ci, c + Vector2(0, -14), "%.1f" % s.spin_down, 72, UI.INK, 1, UI.black); UI.text(ci, c + Vector2(0, 42), "winding down", 24, UI.INK, 1)
		else: UI.text(ci, c + Vector2(0, -12), "RELAX", 58, UI.INK, 1, UI.black); UI.text(ci, c + Vector2(0, 34), "they sleep", 26, UI.INK, 1)
	else:
		var hot := _now() > red
		UI.text(ci, c + Vector2(0, -12), "%d%%" % _now(), 82 if _now() < 100 else 72, UI.RED if hot else UI.INK, 1, UI.black)
		UI.text(ci, c + Vector2(0, 48), "volume" if absf(eff - s.volume) < 1.0 else "heard at %d%%" % roundi(eff), 24, UI.PLUM_3, 1)
	# While the Keeper has the dial it says what it is up to. The top of the scale shows the maximum anyway.
	var keeps := SirenKeeper.line(Game.auto.work.now.get("keeper", [])) if Game.auto and Game.auto.running() else ""
	if keeps == "": UI.text(ci, c + Vector2(0, 214), "max %d%% at level %d" % [cap, s.level], 24, UI.PLUM_3, 1)
	else: keeps = "Keeper: " + keeps.left(1).to_lower() + keeps.substr(1); UI.text(ci, c + Vector2(0, 214), keeps, HudAuto._fit(keeps, 24, 440.0), UI.PLUM_3, 1)
	# Jam lamp hangs below the dial
	var why := s.jam_reason() if s.volume > 0 else ""
	if why != "":
		var r := Rect2(c.x - 262, 738, 524, 58)
		UI.plate(ci, r, UI.GOLD if int(clock * 3.0) % 2 == 0 else UI.GOLD.lightened(0.3), {"r": 14, "lip": 6.0, "ink": 5.0, "seed": 5, "shine": false})
		Glyphs.draw(ci, "warn", r.position + Vector2(38, 25), 42, UI.RED, 4); UI.text(ci, r.position + Vector2(66, 26), why, 25 if UI.width(why, 25, UI.black) < 446 else 21, UI.INK, 0, UI.black)

func _draw_lever(ci: RID, s: SirenController) -> void:
	var o: Dictionary = DB.siren.overdrive; var locked := s.level < int(o.min_level); var on := s.overdrive > 0.0
	var x := 931.0
	UI.plate(ci, Rect2(x - 52, 262, 104, 446), UI.PLUM, {"r": 30, "lip": 8.0, "inset": UI.BRASS, "seed": 12, "shine": false})
	Glyphs.draw(ci, "bolt", Vector2(x, 306), 58, (UI.GOLD if not on else Color("ff7a1f")) if not locked else UI.PLUM_3, 4, sin(clock * 20.0) * 0.1 if on else 0.0)
	var slot := Rect2(x - 11, 350, 22, 236); UI.rr(ci, slot.grow(5), 16, UI.BRASS_2); UI.rr(ci, slot, 11, UI.INK)
	var cd := s.overdrive_cd / float(o.cooldown)
	if not locked and cd > 0.0 and not on: UI.rr(ci, Rect2(slot.position.x + 4, slot.position.y + slot.size.y * cd, 14, slot.size.y * (1.0 - cd)), 6, UI.GOLD_2)
	if on: UI.rr(ci, Rect2(slot.position.x + 4, slot.end.y - slot.size.y * s.overdrive / float(o.duration), 14, slot.size.y * s.overdrive / float(o.duration)), 6, Color("ff7a1f"))
	var ky := lerpf(376, 562, clampf(_lever.x, -0.05, 1.05)) + (sin(clock * 45) * 2.0 if on else 0.0)
	UI.rr(ci, Rect2(x - 42, ky - 15, 84, 30), 12, UI.INK); UI.rr(ci, Rect2(x - 36, ky - 10, 72, 20), 8, UI.BRASS)
	var ready := not locked and s.overdrive_cd <= 0.0 and s.volume > 0
	var kc := (UI.RED if ready or on else UI.PLUM_3) if not locked else UI.PLUM_3
	UI.circle(ci, Vector2(x, ky), 35, UI.INK); UI.circle(ci, Vector2(x, ky + 2), 28, UI.dark(kc)); UI.circle(ci, Vector2(x, ky - 1), 26, kc); UI.circle(ci, Vector2(x - 9, ky - 11), 6, kc.lightened(0.5))
	UI.text(ci, Vector2(x, 622), "OVER", 23, UI.CREAM, 1, UI.black); UI.text(ci, Vector2(x, 646), "DRIVE", 23, UI.CREAM, 1, UI.black)
	var t := "Level %d" % int(o.min_level) if locked else ("ON %ds" % ceili(s.overdrive) if on else ("+%d%%" % int(o.boost) if s.overdrive_cd <= 0.0 else "IN %ds" % ceili(s.overdrive_cd)))
	UI.text(ci, Vector2(x, 676), t, 23, UI.GOLD if ready or on else UI.MUTE, 1, UI.black)

## How often one of them drops something, in the fewest signs that are still true.
static func odds(p: float) -> String:
	return ("%.1f" % (p * 100.0)).trim_suffix(".0") + "%" if p >= 0.00095 else "1 in %s" % UI.commas(roundi(1.0 / maxf(p, 1e-6)))
## Why a higher horn is worth it: what each of them may leave behind, beside the coins that always fall.
func _draw_drops(ci: RID, x: float, d: ZombieTierData, open: bool) -> void:
	for k in 3:
		var r: String = Economy.KEYS[k + 1]; var y := 378.0 + k * 23.0; var t := odds(float(d.drops.get(r, 0.0)) * Boons.mult(&"mats")); var fs := 21
		while fs > 16 and UI.width(t, fs, UI.black) > COL_W - 46.0: fs -= 1
		Glyphs.draw(ci, r, Vector2(x + 22, y), 22, UI.RES_COLOR[r], 2.5); UI.text(ci, Vector2(x + 38, y), t, fs, UI.CREAM if open else UI.CREAM_3, 0, UI.black)

func _draw_columns(ci: RID, s: SirenController) -> void:
	for t in 5:
		var x := COL_X + t * (COL_W + 6); var open := t < s.unlocked; var c := UI.tier_color(t); var mid := x + COL_W * 0.5; var d := DB.tiers[t]
		UI.plate(ci, Rect2(x + 2, 226, COL_W - 4, 490), UI.PLUM if open else UI.PLUM_2, {"r": 20, "lip": 7.0, "ink": 5.0, "seed": 70 + t, "wonk": 2.0, "shine": false})
		# Trumpet bell, blaring in proportion to its share
		var k := 1.0 + _pulse * 0.16 * _mix_shown[t] / 100.0
		if open:
			UI.circle(ci, Vector2(mid, 288), 47 * k, UI.INK); UI.circle(ci, Vector2(mid, 288), 41 * k, UI.BRASS_2); UI.circle(ci, Vector2(mid, 286), 38 * k, UI.BRASS); UI.circle(ci, Vector2(mid, 288), 27, UI.INK)
			UI.tier(ci, t, Vector2(mid, 288), 46, 3.0)
		else: UI.circle(ci, Vector2(mid, 288), 44, UI.INK); UI.circle(ci, Vector2(mid, 288), 37, UI.PLUM_3); UI.tier(ci, t, Vector2(mid, 288), 42, 3.0, true)
		UI.text(ci, Vector2(mid, 350), d.name if d.name.length() < 11 else String(d.name).get_slice(" ", 1), 21, UI.CREAM if open else UI.MUTE, 1, UI.black)
		if GameState.giants(): UI.text(ci, Vector2(mid, 242), "Tier %d, %d, %d" % [t + 1, t + 6, t + 11], 16, UI.CREAM_2 if open else UI.MUTE, 1, UI.black)
		_draw_drops(ci, x, d, open)
		if not open:
			Glyphs.draw(ci, "lock", Vector2(mid, 476), 54, UI.GOLD if t == s.unlocked else UI.PLUM_3, 5)
			if t == s.unlocked:
				var cost: Dictionary = s.unlock_cost(); var y := 633.0; var n := 0
				for r in Economy.KEYS:
					if int(cost.get(r, 0)) > 0: UI.cost(ci, Vector2(mid, y + n * 27), {r: cost[r]}, 21, UI.CREAM, 1); n += 1
				UI.text(ci, Vector2(mid, 520), "$%d each" % int(d.usd), 22, UI.GOLD, 1)
			else: UI.text(ci, Vector2(mid, 520), "Locked", 22, UI.MUTE, 1)
			continue
		# Ten light segments
		var seg := TUBE_H / 10.0
		UI.rr(ci, Rect2(mid - 40, TUBE_Y - 6, 80, TUBE_H - 34 + 12), 14, UI.INK)
		seg = (TUBE_H - 34) / 10.0
		for i in 10:
			var lit := clampf(_mix_shown[t] / 10.0 - i, 0, 1); var r := Rect2(mid - 32, TUBE_Y + (9 - i) * seg + 2, 64, seg - 4)
			UI.rr(ci, r, 5, UI.PLUM_2.lerp(c, lit))
			if lit > 0.6: UI.rr(ci, Rect2(r.position + Vector2(6, 3), Vector2(24, 4)), 2, c.lightened(0.45))
		# The handle of the slider.
		if s.unlocked > 1:
			var hy := TUBE_Y + (TUBE_H - 34.0) * (1.0 - _mix_shown[t] / 100.0); var hw := 52.0 if _tube == t else 47.0
			UI.rr(ci, Rect2(mid - hw - 4, hy - 13, hw * 2 + 8, 28), 13, UI.INK); UI.rr(ci, Rect2(mid - hw, hy - 9, hw * 2, 19), 9, UI.CREAM_2); UI.rr(ci, Rect2(mid - hw, hy - 9, hw * 2, 15), 8, UI.GOLD if _tube == t else UI.CREAM)
			for q in 3: UI.rr(ci, Rect2(mid - 12 + q * 10, hy - 6, 4, 10), 2, UI.PLUM_3)
		# How much tougher this kind has become by dying so often.
		var used := Game.horde.learned(t) if Game.horde else 1.0
		if used >= 1.1:
			var w := "x%s" % (("%.1f" % used).trim_suffix(".0") if used < 10.0 else str(roundi(used))); var wide := UI.width(w, 22, UI.black) + 18
			UI.rr(ci, Rect2(x + COL_W - wide - 3, 302, wide + 6, 32), 12, UI.INK); UI.rr(ci, Rect2(x + COL_W - wide, 305, wide, 25), 9, UI.RED); UI.text(ci, Vector2(x + COL_W - wide * 0.5, 317), w, 22, UI.CREAM, 1, UI.black)
		UI.text(ci, Vector2(mid, 628 if s.unlocked > 1 else 654), "%d%%" % s.mix[t], 33 if s.unlocked > 1 else 40, c.lightened(0.15) if s.mix[t] > 0 else UI.MUTE, 1, UI.black)
	# Mix bar
	var bar := Rect2(COL_X + 6, 740, 5 * (COL_W + 6) - 18, 42); var x := bar.position.x
	UI.rr(ci, bar.grow(6), 18, UI.INK)
	for t in 5:
		var w := bar.size.x * _mix_shown[t] / 100.0
		if w < 2.0: continue
		var r := Rect2(x, bar.position.y, w, bar.size.y); var c := UI.tier_color(t)
		UI.rr(ci, r.grow_individual(-1.5, 0, -1.5, 0), 9, UI.dark(c)); UI.rr(ci, Rect2(r.position + Vector2(1.5, 0), Vector2(w - 3, 33)), 9, c)
		if w > 40: UI.tier(ci, t, Vector2(r.get_center().x, bar.position.y + 19), 30, 3.0)
		x += w

func _draw_bottom(ci: RID, s: SirenController) -> void:
	var r := Rect2(COL_X + 2, 796, 316, 108)
	UI.plate(ci, r, UI.CREAM, {"r": 18, "lip": 9.0, "inset": UI.INK, "inset_w": 2.0, "seed": 15, "shine": false})
	Glyphs.draw(ci, "zed", r.position + Vector2(44, 48), 62, UI.tier_color(0), 4, sin(clock * minf(18.0, 2.0 + _rate * 0.1)) * 0.12 if _rate > 0.05 else 0.0)
	# What this setting is worth: zombies and coins a minute, and when the million would be done.
	UI.text(ci, r.position + Vector2(82, 22), "%s a minute" % UI.commas(roundi(_rate * 60.0)), 27, UI.RED if _rate > 0.05 else UI.INK, 0, UI.black)
	var usd := 0.0
	for t in 5: usd += s.mix[t] / 100.0 * DB.tiers[t].usd
	UI.text(ci, r.position + Vector2(82, 49), "$%s a minute" % Economy.short(roundi(_rate * 60.0 * usd * s.usd_mult())), 21, UI.PLUM_3)
	var left := maxf(0.0, GameState.goal - GameState.kills) / maxf(_rate, 0.001)
	UI.text(ci, r.position + Vector2(82, 73), "%s in %s" % [GameState.goal_words(), HudAuto.span(left)] if _rate > 0.05 and left < 360000.0 and not GameState.full() else "not counted right now" if GameState.full() else "nobody is coming" if _rate < 0.05 else "turn it up for more", 21, UI.PLUM_3)
	if _why_t > 0.0:
		# Refusals land here: the toasts are dimmed behind the console.
		var ww := UI.rich(RID(), Vector2.ZERO, _why, 28, Color.TRANSPARENT) + 120; UI.plate(ci, Rect2(960 - ww * 0.5, 974, ww, 66), UI.CREAM, {"r": 18, "lip": 8.0, "seed": 4, "inset": UI.RED, "inset_gap": 6.0, "shine": false})
		Glyphs.draw(ci, "warn", Vector2(1002 - ww * 0.5, 1003), 40, UI.RED, 4, sin(_why_t * 30.0) * 0.2 * clampf(_why_t - 2.0, 0, 1)); UI.rich(ci, Vector2(984, 1004), _why, 28, UI.INK, 1)
	elif Game.hud == null or not Game.hud.steps.over():
		var od := "Overdrive: %d%% more zombeans" % int(DB.siren.overdrive.boost)
		UI.rich(ci, Vector2(960, 1004), "[D-pad left] [D-pad right] or spin [RS]: turn the dial    [X] %s    [Y] Upgrade    Hold [siren_console]: emergency stop    [B] Close" % od if Pad.active else "Turn the dial, or [\u2190] [\u2192]    [O] %s    [U] Upgrade    [siren_cut] Emergency stop    [Esc] Close" % od, 24, UI.CREAM, 1, 5)
