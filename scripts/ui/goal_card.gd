class_name GoalCard extends BaseButton
## Pick a run length. Shows your best for it.
var data: Array = []; var players := 1; var selected := false; var map := &"canyon"
## Where somebody new should begin.
var start := false
## Not earned yet, see MainMenu.open().
var locked := false
var _s := Vector2.ZERO
func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func(): Audio.ui(&"ui_hover")); pressed.connect(func(): Audio.ui(&"ui_slider"))
func _process(dt: float) -> void:
	_s = UI.spring(_s, 1.0 if selected else (0.4 if Pad.hot(self) and not disabled else 0.0), dt, 300, 18); pivot_offset = size * 0.5; scale = Vector2.ONE * (0.95 + _s.x * 0.05); rotation_degrees = -_s.x * 1.0; queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var cx := size.x * 0.5; var fg := UI.INK if selected else UI.CREAM
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.CREAM if selected else UI.PLUM_2, {"r": 30, "lip": 12.0, "ink": 7.0, "inset": UI.RED if selected else UI.PLUM_3, "inset_w": 4.0, "inset_gap": 10.0, "wonk": 4.0, "seed": data[0] % 97, "ink_color": UI.GOLD if Pad.focus_on(self) else UI.INK, "shine": false})
	var n := 1 if data[0] < 100_000 else 3 if data[0] < 1_000_000 else 5; var big := 1.0 if data[0] <= 1_000_000 else 1.35
	if locked: Glyphs.draw(ci, "lock", Vector2(cx, 62), 70, UI.GOLD, 5)
	else: for i in n: Glyphs.draw(ci, "zed", Vector2(cx + (i - (n - 1) * 0.5) * 36, 66 - absf(sin(Time.get_ticks_msec() * 0.004 + i)) * (6.0 if selected else 0.0)), 50 * big, UI.tier_color(i), 4)
	UI.title(ci, Vector2(cx, 132), UI.commas(data[0]), 41, UI.GOLD if not selected else UI.RED, 1, 4.0, 6)
	UI.text(ci, Vector2(cx, 178), data[1], 25, fg, 1, UI.black)
	UI.para(ci, Vector2(20, 192), data[2] if not locked else "Win the million once to open it.", size.x - 40, 19, UI.PLUM_3 if selected else UI.MUTE, null, HORIZONTAL_ALIGNMENT_CENTER)
	if start: UI.plate(ci, Rect2(cx - 82, -16, 164, 40), UI.GOLD, {"r": 16, "lip": 5.0, "ink": 5.0, "seed": 3, "shine": false}); UI.text(ci, Vector2(cx, 2), "Start here", 22, UI.INK, 1, UI.black)
	if locked: return
	UI.text(ci, Vector2(cx, size.y - 64), data[3], 20, UI.PLUM_3 if selected else UI.CREAM_2, 1)
	var b := Records.best(players, data[0], map)
	UI.text(ci, Vector2(cx, size.y - 38), "Best " + GameState.clock(b.time, false) if not b.is_empty() else "No time yet", 21, (UI.GREEN_2 if selected else UI.GREEN) if not b.is_empty() else (UI.PLUM_3 if selected else UI.MUTE), 1, UI.black)
