class_name GoalCard extends BaseButton
## Pick a run length. Shows your best for it.
var data: Array = []; var players := 1; var selected := false; var strict := false; var map := &"canyon"
var _s := Vector2.ZERO
func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func(): Audio.ui(&"ui_hover")); pressed.connect(func(): Audio.ui(&"ui_slider"))
func _process(dt: float) -> void:
	_s = UI.spring(_s, 1.0 if selected else (0.4 if Pad.hot(self) and not disabled else 0.0), dt, 300, 18); pivot_offset = size * 0.5; scale = Vector2.ONE * (0.95 + _s.x * 0.05); rotation_degrees = -_s.x * 1.0; queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var cx := size.x * 0.5; var fg := UI.INK if selected else UI.CREAM
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.CREAM if selected else UI.PLUM_2, {"r": 30, "lip": 12.0, "ink": 7.0, "inset": UI.RED if selected else UI.PLUM_3, "inset_w": 4.0, "inset_gap": 10.0, "wonk": 4.0, "seed": data[0] % 97, "ink_color": UI.GOLD if Pad.focus_on(self) else UI.INK, "shine": false})
	var n: int = {1_000_000: 5, 100_000: 3, 10_000: 1}[data[0]]
	for i in n: Glyphs.draw(ci, "zed", Vector2(cx + (i - (n - 1) * 0.5) * 48, 66 - absf(sin(Time.get_ticks_msec() * 0.004 + i)) * (6.0 if selected else 0.0)), 62, UI.tier_color(i), 4)
	UI.title(ci, Vector2(cx, 132), UI.commas(data[0]), 50, UI.GOLD if not selected else UI.RED, 1, 4.0, 6)
	UI.text(ci, Vector2(cx, 178), data[1], 27, fg, 1, UI.black)
	UI.para(ci, Vector2(24, 194), data[2], size.x - 48, 19, UI.PLUM_3 if selected else UI.MUTE, null, HORIZONTAL_ALIGNMENT_CENTER)
	var b := Records.best(players, data[0], strict, map)
	UI.text(ci, Vector2(cx, size.y - 38), "Best " + GameState.clock(b.time, false) if not b.is_empty() else "No time yet", 21, (UI.GREEN_2 if selected else UI.GREEN) if not b.is_empty() else (UI.PLUM_3 if selected else UI.MUTE), 1, UI.black)
