class_name PadDriver extends Node
## Base for the controller tests: presses real joypad events through the input pipeline.
var fails := 0
var pad_id := 0
func ok(c: bool, what: String) -> void:
	print("PASS " if c else "FAIL ", what)
	if not c: fails += 1
func done(what: String) -> void:
	print("RESULT %s %s" % [what, "PASSED" if fails == 0 else "FAILED %d" % fails]); get_tree().quit(fails)
## Game time, in frames: run with --fixed-fps 60. Timers that ignore the time scale count real seconds and lose presses on a busy machine.
func wait(t: float) -> void: await frames(maxi(1, roundi(t * 60.0)))
func frames(n: int) -> void: for i in n: await get_tree().process_frame

func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new(); e.device = pad_id; e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0; Input.parse_input_event(e)
func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = pad_id; e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func stick(right: bool, v: Vector2) -> void: axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, v.x); axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, v.y)
func tap(b: JoyButton, held := 0.06) -> void:
	button(b, true); await wait(held); button(b, false); await frames(3)
func trigger(a: JoyAxis, held := 0.1) -> void:
	axis(a, 1.0); await wait(held); axis(a, 0.0); await frames(3)
func key(code: Key) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = d; Input.parse_input_event(e); await frames(2)

func cur() -> Control: return Pad.nav.cur
func cur_text() -> String: return (cur() as TinButton).text if cur() is TinButton else ("-" if cur() == null else str(cur().get_script().get_global_name() if cur().get_script() else cur().get_class()))
## Walks the highlight to a button by its caption, one D-pad press at a time.
func walk(dir: JoyButton, caption: String, limit := 12) -> bool:
	for i in limit:
		if cur_text() == caption: return true
		await tap(dir)
	return cur_text() == caption

## Main has to be the current scene, so the test steps out of its way first. Call from _ready.
func outlive() -> void:
	if get_tree().current_scene != self: return
	(func() -> void:
		var n: Node = (get_script() as GDScript).new(); n.process_mode = PROCESS_MODE_ALWAYS; get_tree().root.add_child(n); n.call("run")
		get_tree().change_scene_to_file("res://scenes/main.tscn")).call_deferred()
