class_name SirenConsole extends UiScreen
## The Master Siren's control desk: a brass and red enamel machine with a dial you turn by hand.
## Dial, mix and Overdrive are only a draft until somebody presses the big button: the village hears one change, not every click.
## Quiet, the emergency stop, whatever costs money and the bell for the boss happen at once.
const DIAL := Vector2(560, 494)
const A0 := -225.0
const A1 := 45.0
const COL_X := 998.0
const COL_W := 122.0
const TUBE_Y := 444.0
const TUBE_H := 194.0
## What this player is about to set. Untouched parts (LEAVE, empty, false) follow the Siren, whoever turns it.
var _vol := SirenController.LEAVE; var _mix := PackedInt32Array(); var _over := false
## Sent like this and not heard back yet, and seconds left before it may be sent again. A friend's desk hears from the host a
## moment later.
var _told := false; var _wait := 0.0
## Just set: seconds left of saying so.
var _done := 0.0
var _needle := Vector2.ZERO           ## spring: shown volume
var _drag := false; var _drag_v := 0.0; var _drag_a := 0.0
var _lever := Vector2.ZERO; var _lever_drag := false
var _pulse := 0.0; var _deny := 0.0
var _mix_shown: Array[float] = [0, 0, 0, 0, 0]
## The tube somebody drags, and the share it was last sent.
var _tube := -1; var _sent := -1
var _risk := SirenController.Risk.QUIET; var _risk_t := 0.0
var _plus: Array[TinButton] = []; var _minus: Array[TinButton] = []
var _unlock: TinButton; var _up: TinButton
var _rate := 0.0
var _hot := ""
## The first steps point at this one: +10, and then the button that sets it.
var more: TinButton:
	get: return _set if Game.hud and Game.hud.steps._c.get("set", false) else _plus10
var _plus10: TinButton; var _set: TinButton; var _key: Control
const SET_AT := Rect2(780, 798, 210, 102)
var _spot: PadSpot; var _spin := 0.0; var _spin_a := INF

var _why := ""; var _why_t := 0.0
func _denied(why: String) -> void: _why = why + (".   " + HudStatus.stop_text() if Game.siren.deny_code == &"jam" else ""); _why_t = 3.5
func _init() -> void: super(); shrink = air()
func _ready() -> void:
	Game.siren.denied.connect(_denied)
	close_action = "siren_console"
	var s := Game.siren
	if s == null: return
	_needle.x = s.volume
	for t in 5: _mix_shown[t] = s.mix[t]
	s.pulsed.connect(func(k: float) -> void: _pulse = maxf(_pulse, k)) if s.has_signal("pulsed") else null
	if s.has_signal("denied"): s.denied.connect(func(_r: String) -> void: _deny = 1.0; _told = false; _wait = 0.0)
	s.volume_changed.connect(func(_n: int) -> void: _heard()); s.mix_changed.connect(_heard); s.overdrive_changed.connect(func(_on: bool) -> void: _heard())
	# Whoever stops it means it: nothing louder stays ready behind that. Somebody else's stop leaves this draft alone.
	s.stopped.connect(func(peer: int) -> void: if peer == Net.my_id(): _forget())
	stage.draw.connect(_draw_machine); stage.mouse_filter = MOUSE_FILTER_PASS
	stage.gui_input.connect(_stage_input)
	# One button for quiet: it turns the dial to Relax, and becomes the emergency stop while that is blocked.
	_quiet = TinButton.make("RELAX", UI.GREEN, _hush, "", 30); _quiet.focus_mode = FOCUS_NONE; UI.place(_quiet, stage, Rect2(262, 812, 248, 84))
	var row := [["-10", func(): _dial_to(_now() - 10), 74], ["+10", func(): _dial_to(_now() + 10), 74], ["MAX", func(): _dial_to(s.cap()), 86]]
	var x := 518.0
	for r in row:
		var b := TinButton.make(r[0], UI.CREAM, r[1], "", 28); b.focus_mode = FOCUS_NONE
		if r[0] == "+10": _plus10 = b
		UI.place(b, stage, Rect2(x, 816, r[2], 76)); x += r[2] + 7
	_set = TinButton.make("Set it!", UI.GOLD, _set_it, "", 46); _set.focus_mode = FOCUS_NONE; UI.place(_set, stage, SET_AT); _set.pivot_offset = SET_AT.size * 0.5
	_key = Control.new(); _key.mouse_filter = MOUSE_FILTER_IGNORE; _key.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _set.add_child(_key)
	_key.draw.connect(func() -> void: if not _set.disabled: UI.keycap(_key.get_canvas_item(), Vector2(SET_AT.size.x - 40.0, 2.0), _set_key(), 36.0, 1))
	for t in 5:
		var cx := COL_X + t * (COL_W + 6)
		var m := TinButton.make("-10", UI.CREAM, func(): _shift(t, -10), "", 22); m.focus_mode = FOCUS_NONE; UI.place(m, stage, Rect2(cx + 5, 652, 52, 54)); _minus.append(m)
		var p := TinButton.make("+10", UI.CREAM, func(): _shift(t, 10), "", 22); p.focus_mode = FOCUS_NONE; UI.place(p, stage, Rect2(cx + 65, 652, 52, 54)); _plus.append(p)
	_unlock = TinButton.make("Open", UI.GOLD, func(): Net.send_cmd(&"siren", &"cmd_unlock"), "", 24); _unlock.focus_mode = FOCUS_NONE; stage.add_child(_unlock)
	_up = TinButton.make("Siren level", UI.GOLD, func(): Net.send_cmd(&"siren", &"cmd_upgrade"), "", 27); _up.show_cost = true; _up.focus_mode = FOCUS_NONE
	UI.place(_up, stage, Rect2(1330, 802, 304, 94))
	# Only once the count is full, over everything else on the desk.
	_ring = TinButton.make("", UI.GOLD, _ring_it, "", 54); _ring.focus_mode = FOCUS_NONE; UI.place(_ring, stage, RING_AT); _ring.visible = false; _ring.pivot_offset = RING_AT.size * 0.5; _face = Control.new(); _face.mouse_filter = MOUSE_FILTER_IGNORE; _face.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _face.draw.connect(_draw_ring_face); _ring.add_child(_face)
	add_close(Vector2(1690, 84))
	_spot = PadSpot.make(_set_it, func(d: int) -> void: _dial_to(_now() + d * 10), true); UI.place(_spot, stage, Rect2(DIAL - Vector2(302, 302), Vector2(604, 604)))
	UI.place(PadSpot.make(_pull), stage, Rect2(879, 262, 104, 446))
	UI.slide(stage, Vector2(0, 160), 0.45)

var _quiet: TinButton
var _ring: TinButton
## 0..1: the pointer is on it.
var _on := 0.0
## Over the name plate, the one bright thing on a dimmed desk: nobody may wonder why the count stands still.
const RING_AT := Rect2(520, 18, 880, 176)
## The call and who comes, in the middle, between a devil and the key.
var _face: Control
func _draw_ring_face() -> void:
	var ci := _face.get_canvas_item(); var w := RING_AT.size.x; var t := BossManager.next_names(); var fs := 34
	while fs > 20 and UI.width(t, fs, UI.black) > w - 330.0: fs -= 1
	UI.text(ci, Vector2(w * 0.5, 62), "RING FOR THE BOSS", 58, UI.INK, 1, UI.black)
	UI.text(ci, Vector2(w * 0.5, 112), t, fs, UI.RED_2, 1, UI.black)
	UI.text(ci, Vector2(w * 0.5, 147), HudCounter.soon(), 24, UI.INK, 1, UI.black)
	Glyphs.draw(ci, "horns", Vector2(84, 84), 112 + 8.0 * sin(clock * 6.0), UI.RED, 6, 0.08 * sin(clock * 9.0))
	Glyphs.draw(ci, "horns", Vector2(w - 84, 84), 112 + 8.0 * sin(clock * 6.0), UI.RED, 6, -0.08 * sin(clock * 9.0))
func _draw_ring(ci: RID) -> void:
	UI.poly(ci, UI.tin(Rect2(210, 150, 1500, 806), 70, 5.0, 3), Color(UI.INK, 0.5))
	var c := RING_AT.get_center(); var n := 18
	for i in n:
		var a := TAU * i / n + clock * 0.35; var far := 620.0 + 40.0 * sin(clock * 3.0 + i)
		var u := Vector2.from_angle(a - 0.085); var v := Vector2.from_angle(a + 0.085)
		var low := clampf(minf(u.y, v.y) * 5.0, 0.0, 1.0)  # Only over the desk, not across the screen behind it.
		if low > 0.0: UI.poly(ci, PackedVector2Array([c, c + Vector2(u.x, u.y * 0.62) * far, c + Vector2(v.x, v.y * 0.62) * far]), Color(UI.GOLD, (0.30 if i % 2 == 0 else 0.16) * low))
	UI.rr(ci, RING_AT.grow(20.0 + 6.0 * sin(clock * 6.0) + 22.0 * _on), 46 + 16 * _on, Color(UI.GOLD.lerp(Color.WHITE, _on), 0.55 + 0.3 * _on)); UI.rr(ci, RING_AT.grow(14.0 + 8.0 * _on), 40, UI.INK)
	# Bulbs around it that chase each other.
	var r := RING_AT.grow(7.0 + 8.0 * _on); var all := 2.0 * (r.size.x + r.size.y); var bulbs := 44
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
	_forget()
	if _jammed() or Game.siren.lowest() > 0: _cut()
	elif Game.siren.volume > 0: Audio.ui(&"ui_slider"); Net.send_cmd(&"siren", &"cmd_set_volume", [0])
func _cut() -> void: Net.send_cmd(&"siren", &"cmd_cut")

# ---------------------------------------------------------------- the draft

func _now() -> int: return _vol if _vol >= 0 else Game.siren.volume
func _shares() -> PackedInt32Array: return _mix if not _mix.is_empty() else Game.siren.mix
func _rush() -> bool: return _over or Game.siren.overdrive > 0.0
## Is there anything to set?
func drafted() -> bool:
	var s := Game.siren
	return s != null and not s.dead and (_now() != s.volume or _shares() != s.mix or (_over and s.overdrive <= 0.0))
func _forget() -> void: _vol = SirenController.LEAVE; _mix = PackedInt32Array(); _over = false; _told = false; _wait = 0.0; _risk_t = 0.0
func _dial_to(v: int) -> void:
	var low := Game.siren.lowest(); v = clampi(int(roundf(v / 10.0)) * 10, 0, Game.siren.cap())
	if v < low:
		v = low
		if _now() == low and _why_t < 2.0: _denied(Game.siren.lowest_text()); Audio.ui(&"ui_deny")
	if v == _now() or Game.siren.dead: return
	# Turned back to where the Siren stands: that is no wish any more, and the dial follows it again.
	_vol = v if v != Game.siren.volume else SirenController.LEAVE; _told = false; _risk_t = 0.0; Audio.ui(&"ui_slider")
	if v == 0: _over = false
func _shift(t: int, d: int) -> void:
	var s := Game.siren
	if s.dead or t >= s.unlocked or s.unlocked < 2: return
	var m := SirenController.shifted(_shares(), t, d, s.unlocked)
	_mix = m if m != s.mix else PackedInt32Array(); _told = false; _risk_t = 0.0
## The Overdrive lever: down with the next press of the big button, and up again by a second pull. What cannot work says so at once.
func _pull() -> void:
	var s := Game.siren
	if s.dead or s.overdrive > 0.0: return
	var why := s.overdrive_why(_now()) if not _over else ""
	if why != "": s.ev_denied(why); return
	_over = not _over; _told = false; _risk_t = 0.0; Audio.ui(&"ui_slider")
func _set_it() -> void:
	if not drafted() or _wait > 0.0: return
	_told = true; _wait = 2.0; Net.send_cmd(&"siren", &"cmd_set_volume", [_vol, _mix, _over])
## The Siren changed. Was it what we sent? Then nothing is left to set. A friend's change moves the marks and leaves the draft alone.
func _heard() -> void:
	var s := Game.siren; _risk_t = 0.0
	if not _told or (_vol >= 0 and _vol != s.volume) or _shares() != s.mix or (_over and s.overdrive <= 0.0): return
	_forget(); _done = 1.3
func _exit_tree() -> void: _drop()
func close() -> void: _drop(); super()
func _drop() -> void:
	if drafted() and not _told and Game.hud and GameState.active(): Game.hud.toast("Siren unchanged", UI.CREAM)
	_forget()
## A on the dial or the button itself, LB from anywhere else on the desk.
func _set_key() -> String:
	if not Pad.active: return "Enter"
	return "A" if Pad.focus_on(_set) or Pad.focus_on(_spot) else "LB"

func _angle(v: float) -> float: return deg_to_rad(lerpf(A0, A1, clampf(v / Game.siren.cap(), 0, 1.03)))

## Which open tube is here, -1 for none.
func _tube_at(at: Vector2) -> int:
	if Game.siren.unlocked < 2 or Game.siren.dead or at.y < TUBE_Y - 16.0 or at.y > TUBE_Y + TUBE_H - 18.0: return -1
	var t := floori((at.x - COL_X) / (COL_W + 6)); return t if at.x >= COL_X and t < Game.siren.unlocked else -1
func _slide(y: float) -> void:
	var v := clampi(roundi((TUBE_Y + TUBE_H - 34.0 - y) / (TUBE_H - 34.0) * 10.0) * 10, 0, 100)
	if v == _sent: return
	_sent = v; Audio.ui(&"ui_slider"); _shift(_tube, v - _shares()[_tube])

func _stage_input(e: InputEvent) -> void:
	var s := Game.siren
	if s == null: return
	if e is InputEventMouseMotion: stage.mouse_default_cursor_shape = CURSOR_VSIZE if _tube >= 0 or _tube_at(e.position) >= 0 else CURSOR_ARROW
	if e is InputEventMouseButton:
		var at: Vector2 = e.position
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var d := 10 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -10
			var t := int((at.x - COL_X) / (COL_W + 6))
			if at.x > COL_X and t < s.unlocked and at.y > 230 and at.y < 730: _shift(t, d)
			else: _dial_to(_now() + d)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and _tube_at(at) >= 0: _tube = _tube_at(at); _sent = _shares()[_tube]; _slide(at.y)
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
					_lever_drag = false; _pull()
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
			KEY_HOME, KEY_0, KEY_R: _hush()
			KEY_END: _dial_to(Game.siren.cap())
			KEY_O: if not e.echo: _pull()
			# Never the bell: that one is rung on purpose, with the mouse or on a pad.
			KEY_ENTER, KEY_KP_ENTER: get_viewport().set_input_as_handled(); if not e.echo: _set_it()
			KEY_U: Net.send_cmd(&"siren", &"cmd_upgrade")

func pad_default() -> Control: return _ring if _ring and GameState.waiting() else _spot
func pad_button(b: int) -> bool:
	if b == JOY_BUTTON_X: _pull(); return true
	if b == JOY_BUTTON_Y: Net.send_cmd(&"siren", &"cmd_upgrade"); return true
	return false
func pad_tab(d: int) -> void: if d < 0: _set_it()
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
	_wait = maxf(0.0, _wait - dt); _done = maxf(0.0, _done - dt); _pulse = maxf(0.0, _pulse - dt * 2.0); _deny = maxf(0.0, _deny - dt * 1.6)
	if not s.has_signal("pulsed") and not s.relaxed: _pulse = 0.5 + 0.5 * sin(clock * 3.0)
	_needle = UI.spring(_needle, maxf(_drag_v, s.lowest()) if _drag else float(_now()), dt, 240, 17)
	if not _lever_drag: _lever = UI.spring(_lever, 1.0 if _rush() else 0.0, dt, 240, 16)
	var mix := _shares()
	for t in 5: _mix_shown[t] = lerpf(_mix_shown[t], mix[t], 1.0 - exp(-dt * 12.0))
	# The figures belong to what stands on the desk, set or not, so one can compare before setting it.
	var due := s.due(_now(), mix, _rush())
	_risk_t -= dt
	if _risk_t <= 0.0: _risk_t = 0.3; _risk = s.risk(_now(), mix, _rush())
	_why_t -= dt
	_rate = lerpf(_rate, due, 1.0 - exp(-dt * 8.0))
	for t in 5:
		_plus[t].visible = t < s.unlocked and s.unlocked > 1; _minus[t].visible = _plus[t].visible
		_plus[t].disabled = mix[t] >= 100 or s.dead; _minus[t].disabled = mix[t] <= 0 or s.dead
	_unlock.visible = s.unlocked < 5
	if _unlock.visible:
		_unlock.position = Vector2(COL_X + s.unlocked * (COL_W + 6) + 4, 548); _unlock.size = Vector2(COL_W - 8, 60)
		_unlock.color = UI.GOLD if Economy.can_afford(_ucost()) else UI.PLUM_3
	var maxed: bool = s.level >= DB.siren.levels.size()
	# A boss that comes in meanwhile lifts a draft like it lifts the dial.
	var low := s.lowest()
	if _vol >= 0 and _vol < low: _vol = low if low != s.volume else SirenController.LEAVE
	var jam := _jammed() and low == 0; _quiet.text = "EMERGENCY STOP" if jam else "RELAX" if low == 0 else "DOWN TO %d%%" % low; _quiet.color = UI.RED if jam else UI.GREEN; _quiet.font_size = 25 if jam else 32 if low == 0 else 27; _quiet.disabled = s.dead
	_ring.visible = GameState.waiting()
	if _ring.visible: _face.queue_redraw(); _on = move_toward(_on, 1.0 if _ring.is_hovered() or Pad.focus_on(_ring) else 0.0, dt * 8.0); _ring.scale = Vector2.ONE * (1.0 + 0.025 * sin(clock * 6.0) + 0.05 * _on)
	var ready := drafted() and _wait <= 0.0
	_set.disabled = not ready and _done <= 0.0; _set.text = "Set!" if _done > 0.0 and not ready else "Set it!"; _set.color = UI.GREEN if _done > 0.0 and not ready else UI.GOLD
	if ready: _set.scale = Vector2.ONE * (1.0 + 0.022 * sin(clock * 6.0) + (0.04 if Pad.hot(_set) else 0.0))
	_key.visible = ready; _key.queue_redraw()
	for b in stage.get_children(): if b is TinButton and b != _ring and not (b == _set and ready): b.modulate = Color(0.62, 0.58, 0.62) if _ring.visible else Color.WHITE
	if ready: _set.modulate = Color.WHITE
	var far := 196.0 if jam else 302.0  # Around the knob while the jam lamp is on: the highlight would run across its words.
	_spot.position = DIAL - Vector2(far, far); _spot.size = Vector2(far, far) * 2.0
	_up.text = "Full power" if maxed else "Level %d: up to %d%%" % [s.level + 1, DB.siren.levels[s.level].cap]; _up.disabled = maxed or s.dead; _up.show_cost = not maxed
	if not maxed:
		_up.cost = s.upgrade_cost(); _up.color = UI.GOLD if Economy.can_afford(_up.cost) else UI.PLUM_3
	stage.queue_redraw()
	# The whole desk hums along with the volume.
	var hum := (0.0 if s.relaxed else minf(1.0, s.effective() / 500.0) * 1.6) + _deny * 7.0
	stage.position = (size - stage.size * shrink) * 0.5 + Vector2(sin(clock * 71.0), cos(clock * 53.0)) * hum if clock > 0.5 else stage.position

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
	if not _set.disabled and _done <= 0.0: _glow(ci, SET_AT)
	if _ring.visible: _draw_ring(ci)

## The next thing to press.
func _glow(ci: RID, r: Rect2) -> void:
	UI.rr(ci, r.grow(8.0 + 2.5 * sin(clock * 6.0)), 34, UI.INK); UI.rr(ci, r.grow(4.0 + 2.5 * sin(clock * 6.0)), 30, UI.CREAM)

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

const RISK_COLOR: Array[Color] = [UI.GREEN, UI.GOLD, Color("ff8a2b"), UI.RED]
func _label_step(cap: int) -> int: return 20 if cap <= 160 else (40 if cap <= 240 else (50 if cap <= 500 else 100))
func _draw_dial(ci: RID, s: SirenController) -> void:
	var cap := s.cap(); var c := DIAL
	# The rim has the colour of the word in the middle: how risky this is.
	UI.circle(ci, c + Vector2(0, 8), 304, UI.RED_2); UI.circle(ci, c, 304, UI.INK); UI.circle(ci, c, 298, RISK_COLOR[_risk] if not s.dead else UI.PLUM_3)
	# Red on a red desk is hard to see, and not everybody sees red: danger has stripes.
	if _risk == SirenController.Risk.DANGEROUS and not s.dead: for k in 36: UI.band(ci, c, 292, 12, TAU * k / 36.0, TAU * (k + 0.42) / 36.0, UI.CREAM)
	UI.circle(ci, c, 286, UI.INK); UI.circle(ci, c, 281, UI.CREAM)
	# Scale: green relax notch, plain middle, red zone
	UI.band(ci, c, 262, 34, deg_to_rad(A0) - 0.13, _angle(0) + 0.045, UI.GREEN)
	var red := cap * SirenController.RED_FROM; var low := s.lowest()
	UI.band(ci, c, 262, 34, _angle(cap * 0.1), _angle(red), UI.CREAM_2)
	UI.band(ci, c, 262, 34, _angle(red), deg_to_rad(A1) + 0.05, UI.RED)
	var st := _label_step(cap); var minor := 10 if cap <= 350 else 20
	for v in range(0, cap + 1, minor):
		if v > red and v % st != 0: continue
		var a := _angle(v); var big: bool = v % st == 0; var d := Vector2.from_angle(a)
		RenderingServer.canvas_item_add_line(ci, c + d * (246 if v < red else 273), c + d * (278 if big or v >= red else 262), UI.INK, 6.0 if big else 3.5)
		if big and v > 0: UI.text(ci, c + d * 224, str(v), 27 if cap < 400 else 24, UI.INK if v <= red else UI.RED_2, 1, UI.black)
	# With a boss around this part is shut.
	if low > 0:
		var end := _angle(low); UI.band(ci, c, 264, 32, deg_to_rad(A0) - 0.13, end, UI.PLUM_3)
		for k in 9: var a := lerpf(deg_to_rad(A0) - 0.09, end - 0.05, k / 8.0); RenderingServer.canvas_item_add_line(ci, c + Vector2.from_angle(a - 0.035) * 248.0, c + Vector2.from_angle(a + 0.035) * 279.0, UI.PLUM, 9.0)
		RenderingServer.canvas_item_add_line(ci, c + Vector2.from_angle(end) * 236.0, c + Vector2.from_angle(end) * 281.0, UI.RED, 8.0)
	# What the red is good for, written along it.
	var pay := "+%d%% coins" % roundi(SirenController.RED_PAY * 100.0); var pa := lerpf(_angle(red), deg_to_rad(A1), 0.5) - UI.width(pay, 24, UI.black) * 0.5 / 260.0
	for ch in pay:
		var cw := UI.width(ch, 24, UI.black) / 260.0
		UI.tilt(ci, Transform2D(pa + cw * 0.5 + PI * 0.5, c + Vector2.from_angle(pa + cw * 0.5) * 260.0)); UI.text(ci, Vector2.ZERO, ch, 24, UI.CREAM, 1, UI.black); pa += cw
	UI.tilt(ci)
	var ra := c + Vector2.from_angle(deg_to_rad(A0)) * 214
	Glyphs.draw(ci, "bean", ra + Vector2(6, -4), 46, UI.GREEN, 4)
	# Effective volume rider on the rim
	var mine := _now(); var live := s.volume; var eff := mine * s.call_mult(_rush()) if mine != live or _over else s.effective(); var ea := _angle(eff) + (sin(clock * 40) * 0.012 if eff > cap else 0.0)
	if eff > 0.0 and absf(eff - mine) > 1.0: Glyphs.draw(ci, "arrow", c + Vector2.from_angle(ea) * 300, 46, UI.GOLD, 5, ea - PI / 2)
	# Where the Siren stands while the hand is somewhere else: a small horn on the scale.
	if mine != live:
		var at := c + Vector2.from_angle(_angle(live)) * 262.0
		UI.circle(ci, at, 23, UI.INK); UI.circle(ci, at, 18, UI.GOLD); Glyphs.draw(ci, "horn", at, 27, UI.INK, 0.0)
	# Knob
	var na := _angle(_needle.x) + sin(clock * 60.0) * (0.0 if s.relaxed or mine != live else minf(0.012, s.effective() * 0.00003))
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
	UI.circle(ci, c, 128, UI.INK); UI.circle(ci, c, 119, UI.CREAM if mine > 0 or _needle.x > 5 else UI.GREEN)
	UI.line(ci, UI.arc_pts(c, 108, 0, TAU), UI.CREAM_2 if mine > 0 else UI.CREAM, 3)
	if s.dead: UI.text(ci, c, "KAPUT", 56, UI.RED, 1, UI.black)
	elif mine == 0:
		if live > 0: UI.text(ci, c + Vector2(0, -12), "RELAX", 58, UI.INK, 1, UI.black); UI.text(ci, c + Vector2(0, 34), "now %d%%" % live, 26, UI.INK, 1)
		elif s.spin_down > 0.0: UI.text(ci, c + Vector2(0, -14), "%.1f" % s.spin_down, 72, UI.INK, 1, UI.black); UI.text(ci, c + Vector2(0, 42), "winding down", 24, UI.INK, 1)
		else: UI.text(ci, c + Vector2(0, -12), "RELAX", 58, UI.INK, 1, UI.black); UI.text(ci, c + Vector2(0, 34), "they sleep", 26, UI.INK, 1)
	else:
		# With Overdrive the number is what they hear.
		var top := roundi(mine * s.call_mult(_rush()))
		var small := "now %d%%" % live if mine != live else ""; var up := 10.0 if small != "" else 0.0
		UI.text(ci, c + Vector2(0, -20 - up), "%d%%" % top, 82 if top < 100 else 72, UI.RED if top > red else UI.INK, 1, UI.black)
		_draw_risk(ci, c + Vector2(0, 44 - up))
		if small != "": UI.text(ci, c + Vector2(0, 68), small, 20, UI.PLUM_3, 1, UI.black)
		var fast := SirenController.speed_at(mine * s.call_mult(_rush()))
		if fast > 1.02: UI.text(ci, c + Vector2(0, 92 if small != "" else 82), "Speed x%.1f" % fast, 20 if small != "" else 22, UI.RED_2, 1, UI.black)
	# While the Keeper has the dial it says what it is up to. The top of the scale shows the maximum anyway.
	var keeps := SirenKeeper.line(Game.auto.work.now.get("keeper", [])) if Game.auto and Game.auto.running() else ""
	if low > 0: UI.text(ci, c + Vector2(0, 214), ("Boss here: %d%% is the lowest" if s.boss_here() else "Somebody is outside: %d%% is the lowest") % low, 21, UI.RED_2, 1, UI.black)
	elif keeps == "": UI.text(ci, c + Vector2(0, 214), "max %d%% at level %d" % [cap, s.level], 24, UI.PLUM_3, 1)
	else: keeps = "Keeper: " + keeps.left(1).to_lower() + keeps.substr(1); UI.text(ci, c + Vector2(0, 214), keeps, HudAuto._fit(keeps, 24, 440.0), UI.PLUM_3, 1)
	# Jam lamp hangs below the dial
	var why := s.jam_reason() if s.volume > 0 and low == 0 else ""
	if why != "":
		var r := Rect2(c.x - 262, 738, 524, 58)
		UI.plate(ci, r, UI.GOLD if int(clock * 3.0) % 2 == 0 else UI.GOLD.lightened(0.3), {"r": 14, "lip": 6.0, "ink": 5.0, "seed": 5, "shine": false})
		Glyphs.draw(ci, "warn", r.position + Vector2(38, 25), 42, UI.RED, 4); UI.text(ci, r.position + Vector2(66, 26), why, 25 if UI.width(why, 25, UI.black) < 446 else 21, UI.INK, 0, UI.black)

func _draw_risk(ci: RID, at: Vector2) -> void:
	var t := SirenController.RISK[_risk]; var col := RISK_COLOR[_risk]; var r := Rect2(at - Vector2(UI.width(t, 27, UI.black) * 0.5 + 15.0, 20.0), Vector2(UI.width(t, 27, UI.black) + 30.0, 40.0))
	UI.rr(ci, r.grow(4.0), 20, UI.INK); UI.rr(ci, r, 16, col); UI.text(ci, at, t, 27, UI.on(col), 1, UI.black)

func _draw_lever(ci: RID, s: SirenController) -> void:
	var o: Dictionary = DB.siren.overdrive; var locked := s.level < int(o.min_level); var on := s.overdrive > 0.0; var lit := on or _over
	var x := 931.0
	UI.plate(ci, Rect2(x - 52, 262, 104, 446), UI.PLUM, {"r": 30, "lip": 8.0, "inset": UI.BRASS, "seed": 12, "shine": false})
	Glyphs.draw(ci, "bolt", Vector2(x, 306), 58, (UI.GOLD if not lit else Color("ff7a1f")) if not locked else UI.PLUM_3, 4, sin(clock * 20.0) * 0.1 if on else 0.0)
	var slot := Rect2(x - 11, 350, 22, 236); UI.rr(ci, slot.grow(5), 16, UI.BRASS_2); UI.rr(ci, slot, 11, UI.INK)
	var cd := s.overdrive_cd / float(o.cooldown)
	if not locked and cd > 0.0 and not on: UI.rr(ci, Rect2(slot.position.x + 4, slot.position.y + slot.size.y * cd, 14, slot.size.y * (1.0 - cd)), 6, UI.GOLD_2)
	if on: UI.rr(ci, Rect2(slot.position.x + 4, slot.end.y - slot.size.y * s.overdrive / float(o.duration), 14, slot.size.y * s.overdrive / float(o.duration)), 6, Color("ff7a1f"))
	var ky := lerpf(376, 562, clampf(_lever.x, -0.05, 1.05)) + (sin(clock * 45) * 2.0 if on else 0.0)
	UI.rr(ci, Rect2(x - 42, ky - 15, 84, 30), 12, UI.INK); UI.rr(ci, Rect2(x - 36, ky - 10, 72, 20), 8, UI.BRASS)
	var ready := not locked and s.overdrive_cd <= 0.0 and _now() > 0
	var kc := (UI.RED if ready or on else UI.PLUM_3) if not locked else UI.PLUM_3
	UI.circle(ci, Vector2(x, ky), 35, UI.INK); UI.circle(ci, Vector2(x, ky + 2), 28, UI.dark(kc)); UI.circle(ci, Vector2(x, ky - 1), 26, kc); UI.circle(ci, Vector2(x - 9, ky - 11), 6, kc.lightened(0.5))
	UI.text(ci, Vector2(x, 622), "OVER", 23, UI.CREAM, 1, UI.black); UI.text(ci, Vector2(x, 646), "DRIVE", 23, UI.CREAM, 1, UI.black)
	var t := "Level %d" % int(o.min_level) if locked else ("ON %ds" % ceili(s.overdrive) if on else ("+%d%%" % int(o.boost) if s.overdrive_cd <= 0.0 else "IN %ds" % ceili(s.overdrive_cd)))
	UI.text(ci, Vector2(x, 676), t, 23, UI.GOLD if ready or on else UI.MUTE, 1, UI.black)

static func odds(p: float) -> String: return ("%.1f" % (p * 100.0)).trim_suffix(".0") + "%"
## Why a higher horn is worth it: what each of them pays, and how often one pays five times that.
func _draw_drops(ci: RID, x: float, d: ZombieTierData, open: bool, t: int) -> void:
	var c := UI.CREAM if open else UI.CREAM_3; var y := 377.0; var n := HordeManager.KILLS[t]
	for l: Array in [["skull", UI.CREAM, "%d kill%s" % [n, "" if n == 1 else "s"]], ["usd", UI.GOLD, UI.commas(int(d.usd) * n)], ["star", UI.GOLD, odds(d.lucky * Boons.mult(&"lucky"))]]:
		Glyphs.draw(ci, l[0], Vector2(x + 28, y), 23, l[1], 2.5); UI.text(ci, Vector2(x + 46, y), l[2], 21, c, 0, UI.black); y += 25.0

func _draw_columns(ci: RID, s: SirenController) -> void:
	var mix := _shares()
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
		_draw_drops(ci, x, d, open, t)
		if not open:
			Glyphs.draw(ci, "lock", Vector2(mid, 476), 54, UI.GOLD if t == s.unlocked else UI.PLUM_3, 5)
			if t == s.unlocked:
				var cost: Dictionary = s.unlock_cost(); var y := 633.0; var n := 0
				for r in Economy.KEYS:
					if int(cost.get(r, 0)) > 0: UI.cost(ci, Vector2(mid, y + n * 27), {r: cost[r]}, 21, UI.CREAM, 1); n += 1
				UI.text(ci, Vector2(mid, 520), "Open it", 22, UI.GOLD, 1)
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
			# What it really is while the handle stands elsewhere.
			if mix[t] != s.mix[t]:
				var ly := TUBE_Y + (TUBE_H - 34.0) * (1.0 - s.mix[t] / 100.0)
				for q: float in [-1.0, 1.0]: var a := PackedVector2Array([Vector2(mid + q * 41, ly), Vector2(mid + q * 57, ly - 10), Vector2(mid + q * 57, ly + 10)]); UI.poly(ci, UI.inflate(a, 4), UI.INK); UI.poly(ci, a, UI.GOLD)
		# How much tougher this kind has become by dying so often.
		var used := Game.horde.learned(t) if Game.horde else 1.0
		if used >= 1.1:
			var w := "x%s" % (("%.1f" % used).trim_suffix(".0") if used < 10.0 else str(roundi(used))); var wide := UI.width(w, 22, UI.black) + 18
			UI.rr(ci, Rect2(x + COL_W - wide - 3, 302, wide + 6, 32), 12, UI.INK); UI.rr(ci, Rect2(x + COL_W - wide, 305, wide, 25), 9, UI.RED); UI.text(ci, Vector2(x + COL_W - wide * 0.5, 317), w, 22, UI.CREAM, 1, UI.black)
		UI.text(ci, Vector2(mid, 628 if s.unlocked > 1 else 654), "%d%%" % mix[t], 33 if s.unlocked > 1 else 40, c.lightened(0.15) if mix[t] > 0 else UI.MUTE, 1, UI.black)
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
	# What this setting is worth, and what the village has now to compare it with. How long the whole run takes is no question for
	# a dial that is turned every minute.
	# Above 200% fewer come, and each stands for several.
	var worth := WaveDirector.bundled(_now() * s.call_mult(_rush()))
	var small := ""
	if GameState.full(): small = "not counted right now"
	elif drafted(): small = "now %s a minute" % UI.commas(roundi(s.due(s.volume, s.mix, s.overdrive > 0.0) * 60.0))
	elif _rate < 0.05: small = "nobody is coming"
	elif worth >= 1.5: small = "each counts as %d" % roundi(worth)
	elif Net.is_host() and Game.director and absf(Game.director.real - _rate) > _rate * 0.2: small = "now coming: %s" % UI.commas(roundi(Game.director.real * 60.0))
	var y := 0.0 if small != "" else 12.0; var usd := "$%s a minute" % Economy.short(roundi(_rate * 60.0 * s.due_usd(_now(), _shares(), _rush())))
	UI.text(ci, r.position + Vector2(82, 22 + y), "%s a minute" % UI.commas(roundi(_rate * 60.0)), 27, UI.RED if _rate > 0.05 else UI.INK, 0, UI.black)
	UI.text(ci, r.position + Vector2(82, 49 + y * 1.4), usd, 21, UI.PLUM_3)
	if small != "": UI.text(ci, r.position + Vector2(82, 73), small, 21, UI.PLUM_3)
	if _why_t > 0.0:
		# Refusals land here: the toasts are dimmed behind the console.
		var ww := UI.rich(RID(), Vector2.ZERO, _why, 28, Color.TRANSPARENT) + 120; UI.plate(ci, Rect2(960 - ww * 0.5, 974, ww, 66), UI.CREAM, {"r": 18, "lip": 8.0, "seed": 4, "inset": UI.RED, "inset_gap": 6.0, "shine": false})
		Glyphs.draw(ci, "warn", Vector2(1002 - ww * 0.5, 1003), 40, UI.RED, 4, sin(_why_t * 30.0) * 0.2 * clampf(_why_t - 2.0, 0, 1)); UI.rich(ci, Vector2(984, 1004), _why, 28, UI.INK, 1)
	elif Game.hud == null or not Game.hud.steps.over():
		var od := "Overdrive: %d%% more zombeans" % int(DB.siren.overdrive.boost)
		UI.rich(ci, Vector2(960, 1004), "[D-pad left] [D-pad right] or spin [RS]: turn the dial    [LB] Set it    [X] %s    [Y] Upgrade    Hold [siren_console]: emergency stop    [B] Close" % od if Pad.active else "Turn the dial, or [\u2190] [\u2192]    [Enter] Set it    [O] %s    [U] Upgrade    [siren_cut] Emergency stop    [Esc] Close" % od, 24, UI.CREAM, 1, 5)
