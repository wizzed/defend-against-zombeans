class_name FpsMeter extends CanvasLayer
## Frames a second at the top left, beside the counter, over everything, menus included. The "Show FPS" setting. Next to it the slowest moment
## of the last second as a rate: an average of 60 can still stutter.
var _l := Label.new(); var _t := 0.0; var _n := 0; var _worst := 0.0; var _at := 0
func _ready() -> void:
	layer = 120; process_mode = PROCESS_MODE_ALWAYS; add_child(_l); _l.position = Vector2(12, 6); _l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_l.add_theme_font_override("font", UI.black); _l.add_theme_font_size_override("font_size", 20); _l.add_theme_color_override("font_color", UI.GREEN)
	_l.add_theme_color_override("font_outline_color", UI.INK); _l.add_theme_constant_override("outline_size", 7)
func _process(_dt: float) -> void:
	visible = Settings.get_v("show_fps"); _l.position = Vector2(get_viewport().get_visible_rect().size.x * 0.292, 6)
	# Real time: slow motion and pauses change the delta.
	var now := Time.get_ticks_usec(); var d := (now - _at) / 1e6; _at = now
	if not visible or d > 5.0: _t = 0.0; _n = 0; _worst = 0.0; return
	_t += d; _n += 1; _worst = maxf(_worst, d)
	if _t < 1.0: return
	var fps := roundi(_n / _t); _l.text = "%d FPS   low %d" % [fps, mini(fps, roundi(1.0 / _worst))]
	_l.add_theme_color_override("font_color", UI.GREEN if fps >= 50 else UI.GOLD if fps >= 30 else UI.RED); _t = 0.0; _n = 0; _worst = 0.0
