class_name UiScreen extends Control
## Base for full screen interfaces. Layout happens on `stage`, a fixed 1920x1080 board that stays centred,
## because the canvas is never smaller than that at any window size.
signal closed
var stage: Control
## Boards drawn to the edges looked huge (user): on a normal screen they leave room around them. A small screen needs every pixel
## to stay readable. 1 for what has to line up with the rest of the screen.
const AIR := 0.86
static func air(k := AIR) -> float: return k if DisplayServer.window_get_size().y >= 1000 else 1.0
var shrink := 1.0
var dim := 0.62
var clock := 0.0
## Action that also closes this screen, e.g. "siren_console".
var close_action := ""
var closable := true

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP; set_anchors_preset(PRESET_FULL_RECT); process_mode = Node.PROCESS_MODE_ALWAYS
	stage = Control.new(); stage.mouse_filter = MOUSE_FILTER_IGNORE; stage.size = Vector2(1920, 1080)
func _enter_tree() -> void:
	if theme == null: theme = UI.theme()
	if stage.get_parent() == null: add_child(stage)
	_fit(); if not resized.is_connected(_fit): resized.connect(_fit)
func _fit() -> void:
	stage.size = Vector2(1920, 1080); stage.scale = Vector2.ONE * shrink; stage.position = (size - stage.size * shrink) * 0.5 if size.x > 0 else Vector2.ZERO
func _process(dt: float) -> void: clock += dt; queue_redraw()
func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(UI.PLUM.darkened(0.3), dim))
func close() -> void:
	Audio.ui(&"ui_close"); closed.emit(); queue_free()
## Key handling shared by all screens: Esc, or the key that opened it.
func _input(e: InputEvent) -> void:
	if Pad.nav.typing() and Pad.nav.keys != self: return
	if not closable or not is_visible_in_tree() or e.is_echo(): return
	if e.is_action_pressed("pause") or (close_action != "" and e.is_action_pressed(close_action)):
		get_viewport().set_input_as_handled(); close()
func focus(c: Control) -> void:
	if not Game.automated(): c.grab_focus.call_deferred()

# ---------------------------------------------------------------- controller, see PadNav

## Where the highlight starts. null: top left.
func pad_default() -> Control: return null
func pad_back() -> void: if closable: close()
## Bumpers: -1 or 1.
func pad_tab(_d: int) -> void: pass
func pad_focused(_c: Control) -> void: pass
## Any other button. True when it did something.
func pad_button(_b: int) -> bool: return false
func pad_hints() -> String: return "[A] Select     [B] Back" if closable else "[A] Select"

## Red cross in the corner of a board.
func add_close(at: Vector2) -> TinButton:
	var b := TinButton.make("", UI.RED, close, "cross"); UI.place(b, stage, Rect2(at, Vector2(72, 72))); b.focus_mode = FOCUS_NONE
	return b
