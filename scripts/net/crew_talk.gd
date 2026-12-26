class_name CrewTalk extends UiScreen
## Co-op: seven faces on a small wheel, and a line of text for whoever holds a pad. The emote key opens it and, pressed again,
## sends the last face. With a keyboard Enter is shorter, see ChatBox.
var _line: LineEdit
static var last := 0

func _ready() -> void:
	dim = 0.25; var mid := Vector2(960, 500); var n := RunSync.EMOTES.size()
	for i in n:
		var at := mid + Vector2.from_angle(-PI * 0.5 + TAU * i / n) * Vector2(330, 220)
		var b := TinButton.make("%d  %s" % [i + 1, RunSync.EMOTES[i].capitalize()], UI.GOLD if i == last else UI.CREAM, _send.bind(i), "", 26); UI.place(b, stage, Rect2(at - Vector2(110, 38), Vector2(220, 76)))
	_line = LineEdit.new(); _line.max_length = 140; _line.placeholder_text = "Say something, Enter sends it"; _line.text_submitted.connect(_say)
	UI.place(_line, stage, Rect2(610, 830, 700, 66))
	UI.place(TinButton.make("Send", UI.GREEN, func() -> void: _say(_line.text), "", 26), stage, Rect2(1322, 824, 140, 76))
func _send(i: int) -> void: last = i; Net.send_cmd(&"net", &"cmd_emote", [i]); close()
func _say(t: String) -> void:
	Net.say(t)
	close()
func _input(e: InputEvent) -> void:
	if _line.has_focus():
		if e.is_action_pressed("pause"): get_viewport().set_input_as_handled(); close()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode < KEY_1 + RunSync.EMOTES.size(): get_viewport().set_input_as_handled(); _send(e.physical_keycode - KEY_1); return
	if e is InputEventKey and e.is_action_pressed("emote") and not e.is_echo(): get_viewport().set_input_as_handled(); _send(last); return
	super(e)
func pad_default() -> Control: return stage.get_child(last)
