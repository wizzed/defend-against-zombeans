class_name MapCard extends BaseButton
## Pick a map: a small enamel plan of who comes from where.
const WORDS := {&"canyon": "One front. Push it to their gate.", &"ring": "They come from every side."}
var map := &"canyon"; var selected := false
var _s := Vector2.ZERO
var _t := 0.0
static func make(m: StringName, on: bool, cb: Callable) -> MapCard:
	var c := MapCard.new(); c.map = m; c.selected = on; c.pressed.connect(cb); return c
func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func(): Audio.ui(&"ui_hover")); pressed.connect(func(): Audio.ui(&"ui_slider"))
func _process(dt: float) -> void:
	_t += dt; _s = UI.spring(_s, 1.0 if selected else (0.4 if Pad.hot(self) and not disabled else 0.0), dt, 300, 18); pivot_offset = size * 0.5; scale = Vector2.ONE * (0.97 + _s.x * 0.03); queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var h := size.y
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.CREAM if selected else UI.PLUM_2, {"r": 26, "lip": 9.0, "ink": 6.0, "inset": UI.RED if selected else UI.PLUM_3, "inset_w": 3.5, "inset_gap": 8.0, "wonk": 3.0, "seed": 7 if map == &"canyon" else 8, "ink_color": UI.GOLD if Pad.focus_on(self) else UI.INK, "shine": false})
	var c := Vector2(66, h * 0.5 - 3); var k := (h - 34.0) / 70.0; var step := fposmod(_t * (0.9 if selected else 0.35), 1.0)
	if map == &"canyon":
		RenderingServer.canvas_item_add_rect(ci, Rect2(c + Vector2(-25, -35) * k, Vector2(50, 70) * k), UI.INK)
		RenderingServer.canvas_item_add_rect(ci, Rect2(c + Vector2(-21, -31) * k, Vector2(42, 12) * k), Color("7a2440"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(c + Vector2(-21, 8) * k, Vector2(42, 23) * k), UI.GREEN)
		for i in 3: for j in 2: UI.circle(ci, c + Vector2(-13 + i * 13, -16 + (j + step) * 11.0) * k, 3.6 * k, UI.RED)
	else:
		UI.circle(ci, c, 36 * k, UI.INK); UI.circle(ci, c, 32 * k, Color("5e4a44")); UI.circle(ci, c, 14 * k, UI.GREEN)
		for i in 8: UI.circle(ci, c + Vector2.from_angle(TAU * i / 8.0 + 0.2) * (30.0 - step * 11.0) * k, 3.6 * k, UI.RED)
	var x := 122.0; var one := h < 84.0
	UI.text(ci, Vector2(x, h * 0.5 - 4 if one else h * 0.5 - 19), GameState.MAPS[map], 30 if not one else 27, UI.INK if selected else UI.CREAM, 0, UI.black)
	if map == &"ring": UI.text(ci, Vector2(size.x - 26, h * 0.5 - 4 if one else h * 0.5 - 19), "Harder", 22, UI.RED_2 if selected else UI.GOLD, 2, UI.black)
	if not one: UI.text(ci, Vector2(x, h * 0.5 + 15), WORDS[map], 19, UI.PLUM_3 if selected else UI.MUTE)
