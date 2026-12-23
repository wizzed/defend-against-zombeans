class_name PadSpot extends Control
## An invisible place for the controller highlight on something a screen paints itself: a dial, a lever, a map flag.
signal accepted
## Called with -1 or 1 for left and right. Leave empty to let the highlight move on instead.
var adjust := Callable()
static func make(on_press := Callable(), on_adjust := Callable(), circle := false) -> PadSpot:
	var s := PadSpot.new()
	s.adjust = on_adjust
	if on_press.is_valid(): s.accepted.connect(on_press)
	if circle: s.set_meta("pad_round", true)
	return s
func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE
func pad_press() -> void: accepted.emit()
func pad_adjust(d: int) -> void: adjust.call(d)
