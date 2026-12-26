class_name ChatLine extends UiScreen
## Writing in the village: nothing to see, it only keeps the keys away from the player until the line is sent. Esc or a click leaves.
var box: ChatBox
func _ready() -> void: dim = 0.0; box = Game.hud.chat; box.write(true)
func close() -> void: box.write(false); super()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: box.turn(2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -2)
		else: close()
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]: get_viewport().set_input_as_handled(); box.turn(5 if e.keycode == KEY_PAGEUP else -5); return
	super(e)
