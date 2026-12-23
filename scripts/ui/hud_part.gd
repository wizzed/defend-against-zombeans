class_name HudPart extends Control
## A HUD widget that redraws only when what it shows has changed.
var _sig: Variant
var clock := 0.0
## Seconds between repaints while a screen covers the HUD. Set by HUD.
static var lazy := 0.0
var _due := 0.0
## Repaint at most `hz` times a second. Widgets stay on screen between repaints for free.
func paint(dt: float, hz := 30.0) -> void:
	_due -= dt
	if _due <= 0.0: _due = maxf(1.0 / hz, lazy) + minf(_due, 0.0) * 0.5; queue_redraw()
## Smallest letters for a hint, warning or instruction: 16 px on a 1280x800 screen, where the 1920 wide board is drawn at two thirds.
const MIN_TEXT := 24
func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE
func sig(v: Variant) -> void:
	if v != _sig: _sig = v; queue_redraw()
## Pins the widget to a corner or edge of the screen. at is the offset from that anchor point.
func pin(ax: float, ay: float, at: Vector2, sz: Vector2) -> HudPart:
	anchor_left = ax; anchor_right = ax; anchor_top = ay; anchor_bottom = ay
	offset_left = at.x; offset_top = at.y; offset_right = at.x + sz.x; offset_bottom = at.y + sz.y
	pivot_offset = sz * 0.5
	return self
