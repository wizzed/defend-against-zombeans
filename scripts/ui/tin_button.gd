class_name TinButton extends BaseButton
## A pressable tin plate: optional glyph, caption, second line and cost. Springs on hover, sinks on press.
var text := "": set = _set_text
var sub := "": set = _set_sub
var glyph := "": set = _set_glyph
var glyph_color := Color.TRANSPARENT: set = _set_glyph_color
var color := UI.CREAM: set = _set_color
var cost := {}: set = _set_cost
## When true an unaffordable cost dims the plate (it can still be pressed: the game explains why not).
var show_cost := false: set = _set_show_cost
var font_size := 30: set = _set_font_size
var align_left := false
var tilt := 0.0
var _s := Vector2(0, 0)
var _down := Vector2(0, 0)
var _seed := randi()
var _last := -1.0

static func make(t: String, col := UI.CREAM, cb := Callable(), g := "", fs := 30) -> TinButton:
	var b := TinButton.new(); b.text = t; b.color = col; b.glyph = g; b.font_size = fs
	if cb.is_valid(): b.pressed.connect(cb)
	return b

func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(64, 64)
	mouse_entered.connect(func(): if not disabled: Audio.ui(&"ui_hover"))
	pressed.connect(func(): Audio.ui(&"ui_click"))
func _set_text(v: String) -> void: if v != text: text = v; queue_redraw()
## Everything that is drawn asks for a new picture when it changes. Forget one, and the button shows old news until the mouse comes by.
func _set_glyph(v: String) -> void: if v != glyph: glyph = v; queue_redraw()
func _set_glyph_color(v: Color) -> void: if v != glyph_color: glyph_color = v; queue_redraw()
func _set_cost(v: Dictionary) -> void: if v != cost: cost = v.duplicate(); queue_redraw()
func _set_show_cost(v: bool) -> void: if v != show_cost: show_cost = v; queue_redraw()
func _set_font_size(v: int) -> void: if v != font_size: font_size = v; queue_redraw()
func _set_sub(v: String) -> void: if v != sub: sub = v; queue_redraw()
func _set_color(v: Color) -> void: if v != color: color = v; queue_redraw()

func _process(dt: float) -> void:
	var hot := Pad.hot(self) and not disabled
	_s = UI.spring(_s, 1.0 if hot else 0.0, dt)
	_down = UI.spring(_down, 1.0 if button_pressed or is_pressed() or Pad.nav.pressing(self) else 0.0, dt, 700, 40)
	var k := _s.x + _down.x * 7.0
	if absf(k - _last) > 0.002:
		_last = k; pivot_offset = size * 0.5
		scale = Vector2.ONE * (1.0 + _s.x * minf(0.05, 9.0 / maxf(size.x, 1.0))); rotation_degrees = tilt - _s.x * minf(1.4, 240.0 / maxf(size.x, 1.0))
		queue_redraw()

func _draw() -> void:
	var ci := get_canvas_item(); var col := color
	if disabled: col = UI.PLUM_3
	var lip := minf(9.0, size.y * 0.14); var down := clampf(_down.x, 0, 1)
	UI.plate(ci, Rect2(Vector2.ZERO, size), col, {"lip": lip, "r": minf(20.0, size.y * 0.3), "wonk": 2.2, "seed": _seed, "down": down, "ink_color": UI.GOLD if Pad.focus_on(self) else UI.INK, "shine": size.y > 40})
	var fg := UI.on(col) if not disabled else UI.MUTE
	var cy := (size.y - lip) * 0.5 + lip * down; var pad := size.y * 0.32
	var tw := UI.width(text, font_size, UI.black) if text != "" else 0.0
	var gs := minf(size.y * 0.58, font_size * 1.5) if glyph != "" else 0.0; var gap := font_size * 0.4 if gs > 0 and (text != "" or show_cost) else 0.0
	var cw := UI.cost(ci, Vector2(-9999, 0), cost, int(font_size * 0.8), fg, 0) if show_cost and text == "" else 0.0
	var total := gs + gap + maxf(tw, cw)
	var x := pad if align_left else (size.x - total) * 0.5
	if gs > 0: Glyphs.draw(ci, glyph, Vector2(x + gs * 0.5, cy), gs, glyph_color if glyph_color.a > 0 else (fg if disabled or fg == UI.CREAM or not Glyphs.pictured(glyph, gs) else UI.CREAM), 0.0 if glyph_color.a == 0 else 3.0); x += gs + gap
	var two := sub != "" or (show_cost and text != "")
	if text != "": UI.text(ci, Vector2(x, cy - (font_size * 0.42 if two else 0.0)), text, font_size, fg, 0, UI.black)
	if sub != "": UI.text(ci, Vector2(x if align_left else size.x * 0.5 + (gs + gap) * 0.5, cy + font_size * 0.52), sub, int(font_size * 0.68), Color(fg, 0.75), 0 if align_left else 1)
	elif show_cost:
		# Four kinds of money get smaller letters rather than hang over the edge.
		var fs := int(font_size * 0.8)
		while fs > 14 and UI.cost(ci, Vector2(-9999, 0), cost, fs, fg, 0) > size.x - 24.0: fs -= 1
		UI.cost(ci, Vector2(x if align_left or text == "" else size.x * 0.5 + (gs + gap) * 0.5, cy + (font_size * 0.55 if text != "" else 0.0)), cost, fs, fg, 0 if align_left or text == "" else 1)
