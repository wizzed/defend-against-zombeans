class_name TinToggle extends BaseButton
## Tin switch: a knob in a slot, with ON/OFF lettering so colour is not the only cue.
var _s := Vector2.ZERO
func _init() -> void: toggle_mode = true; custom_minimum_size = Vector2(150, 56); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
static func make(on: bool, cb: Callable) -> TinToggle:
	var t := TinToggle.new(); t.button_pressed = on; t._s.x = 1.0 if on else 0.0; t.toggled.connect(cb); t.pressed.connect(func(): Audio.ui(&"ui_click"))
	return t
func _process(dt: float) -> void:
	var p := _s; _s = UI.spring(_s, 1.0 if button_pressed else 0.0, dt, 420, 24)
	if (p - _s).length() > 0.0005: queue_redraw()
func _notification(w: int) -> void: if w in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]: queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var r := Rect2(6, size.y * 0.5 - 21, 128, 42); var f := clampf(_s.x, 0, 1)
	UI.rr(ci, r.grow(5), 26, UI.GOLD if Pad.focus_on(self) else UI.INK)
	UI.rr(ci, r, 21, UI.PLUM_2.lerp(UI.GREEN, f))
	UI.text(ci, r.get_center() + Vector2(-20 if button_pressed else 20, 0), "ON" if button_pressed else "OFF", 22, UI.INK if button_pressed else UI.MUTE, 1, UI.black)
	var k := Vector2(lerpf(r.position.x + 21, r.end.x - 21, _s.x), r.get_center().y)
	UI.circle(ci, k, 26, UI.INK); UI.circle(ci, k + Vector2(0, 2), 21, UI.CREAM_2); UI.circle(ci, k - Vector2(0, 1), 20, UI.CREAM)
