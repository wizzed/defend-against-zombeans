class_name CrewTalk extends UiScreen
## Co-op: the line to write on for whoever holds a pad. The emote wheel leads here. With a keyboard Enter is shorter, see ChatBox.
var _line: LineEdit

func _ready() -> void:
	dim = 0.25
	_line = LineEdit.new(); _line.max_length = Net.CHAT_LEN; _line.placeholder_text = "Say something, Enter sends it"; _line.text_submitted.connect(_say)
	UI.place(_line, stage, Rect2(610, 830, 700, 66))
	UI.place(TinButton.make("Send", UI.GREEN, func() -> void: _say(_line.text), "", 26), stage, Rect2(1322, 824, 140, 76))
	if Pad.active: Pad.nav.type_into.call_deferred(_line)
func _say(t: String) -> void: Net.say(t); close()
func pad_default() -> Control: return _line
