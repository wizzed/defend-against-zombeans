class_name TinBox extends StyleBox
## StyleBox version of UI.plate(), for stock controls in the theme.
var color := UI.PLUM
var radius := 18.0
var lip := 7.0
var ink := 5.0
var ink_color := UI.INK
var wonk := 2.0
var inset := Color.TRANSPARENT
var shine := true
var shadow := true
var screws := false

static func make(c: Color, margin := 20.0) -> TinBox:
	var b := TinBox.new(); b.color = c
	b.content_margin_left = margin; b.content_margin_right = margin
	b.content_margin_top = margin * 0.7; b.content_margin_bottom = margin * 0.7 + b.lip
	return b

func _draw(ci: RID, rect: Rect2) -> void:
	UI.plate(ci, rect, color, {"lip": lip, "ink": ink, "ink_color": ink_color, "r": radius, "wonk": wonk, "inset": inset, "shine": shine, "shadow": shadow, "screws": screws, "seed": 5})
func _get_draw_rect(rect: Rect2) -> Rect2: return rect.grow(ink + 8.0)
