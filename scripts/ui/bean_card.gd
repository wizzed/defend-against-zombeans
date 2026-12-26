class_name BeanCard extends BaseButton
## One bean to play as: its face, its name, what it is good at and what it cannot do.
var bean := {}
var selected := false: set = _pick
func _pick(v: bool) -> void: selected = v; queue_redraw()
func _ready() -> void:
	focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; pivot_offset = size * 0.5
	mouse_entered.connect(func() -> void: Audio.ui(&"ui_hover"); queue_redraw()); mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw); pressed.connect(func() -> void: Audio.ui(&"ui_click"))
func _draw() -> void:
	var ci := get_canvas_item(); var hot := is_hovered() or Pad.focus_on(self)
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.CREAM if selected else UI.PLUM_3 if hot else UI.PLUM_2, {"r": 26, "lip": 10.0, "ink": 6.0, "inset": UI.RED if selected else UI.PLUM_3, "inset_w": 3.5, "inset_gap": 8.0, "wonk": 2.0, "seed": hash(bean.id) % 60, "shine": false})
	var c := Vector2(78, 82); Glyphs.draw(ci, "bean", c, 108, Color(bean.color), 5)
	if bean.id != "plain": Glyphs.draw(ci, bean.icon, c + Vector2(34, 34), 50, Color(bean.color), 4)
	var ink := UI.INK if selected else UI.CREAM; UI.text(ci, Vector2(144, 40), bean.name, 32, ink, 0, UI.black)
	var y := 76.0; var w := size.x - 168.0
	for row: Array in [[bean.good, UI.GREEN_2 if selected else UI.GREEN], [bean.bad, UI.RED_2 if selected else UI.GOLD]]:
		for l: String in UI.rich_lines(row[0], 20, w): UI.text(ci, Vector2(144, y), l, 20, row[1]); y += 23.0
		y += 5.0
