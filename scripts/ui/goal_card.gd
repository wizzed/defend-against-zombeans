class_name GoalCard extends BaseButton
## Pick a run length: how many zombeans, and your record time. Nothing else, the owner wants it bare. Only the 50,000 says that it is the easy one.
## Point at a card: it gets a gold rim, and a tip below it says how hard it is. The two always come and go together.
var data: Array = []; var players := 1; var selected := false; var map := &"canyon"; var land := &""
## Not earned yet, see MainMenu.open().
var locked := false
var _s := Vector2.ZERO; var _tip := Vector2.ZERO
func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func(): Audio.ui(&"ui_hover")); pressed.connect(func(): Audio.ui(&"ui_slider"))
func _process(dt: float) -> void:
	_s = UI.spring(_s, 1.0 if selected else (0.4 if Pad.hot(self) and not disabled else 0.0), dt, 300, 18); _tip = UI.spring(_tip, 1.0 if Pad.hot(self) else 0.0, dt, 320, 22); z_index = 5 if _tip.x > 0.02 else 0; pivot_offset = size * 0.5; scale = Vector2.ONE * (0.95 + _s.x * 0.05); rotation_degrees = -_s.x * 1.0; queue_redraw()
## How hard it is, for whoever points at the card: [word, color, what makes it so].
static func tip(goal: int) -> Array:
	if not GameState.hard(goal): return ["Easy", UI.GREEN, "A short game. Zombeans never get tougher."]
	if goal < 1_000_000: return ["Normal", UI.GOLD, "The more you kill of one kind, the tougher that kind gets."]
	if goal <= 1_000_000: return ["Hard", Color("f08a3c"), "Every kind gets tougher, and every boss makes them tougher still."]
	return ["Brutal", UI.RED, "Giant zombeans from the first minute, and nine bosses before the last one."]
func _draw_tip(ci: RID) -> void:
	var t := tip(data[0]); var w := 400.0; var words: String = t[2] + (" Win 1,000,000 to open it." if locked else "")
	var h := 62.0 + 25.0 * ceilf(UI.width(words, 20) / (w - 60.0)); var k := clampf(_tip.x, 0.0, 1.1)
	# Below the card, and never past the edge of the board.
	var x := clampf(size.x * 0.5 - w * 0.5, 44.0 - position.x, 1078.0 - position.x - w); var r := Rect2(x, size.y + 10.0 + (1.0 - k) * 14.0, w, h)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	UI.plate(ci, r, UI.CREAM, {"r": 18, "lip": 7.0, "ink": 5.0, "wonk": 2.0, "seed": 12, "shine": false, "inset": t[1], "inset_gap": 6.0, "inset_w": 3.0})
	UI.text(ci, r.position + Vector2(26, 31), t[0], 27, t[1] if t[1] != UI.GOLD else UI.BRASS, 0, UI.black); UI.para(ci, r.position + Vector2(26, 48), words, w - 52.0, 20, UI.PLUM_3)

func _draw() -> void:
	var ci := get_canvas_item(); var cx := size.x * 0.5; var fg := UI.INK if selected else UI.CREAM
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.CREAM if selected else UI.PLUM_2, {"r": 30, "lip": 12.0, "ink": 7.0, "inset": UI.RED if selected else UI.PLUM_3, "inset_w": 4.0, "inset_gap": 10.0, "wonk": 4.0, "seed": data[0] % 97, "ink_color": UI.GOLD if Pad.hot(self) else UI.INK, "shine": false})
	var n := 1 if data[0] < 100_000 else 3 if data[0] < 1_000_000 else 5; var big := 1.0 if data[0] <= 1_000_000 else 1.35
	if locked: Glyphs.draw(ci, "lock", Vector2(cx, 82), 84, UI.GOLD, 5)
	else: for i in n: Glyphs.draw(ci, "zed", Vector2(cx + (i - (n - 1) * 0.5) * 38, 88 - absf(sin(Time.get_ticks_msec() * 0.004 + i)) * (6.0 if selected else 0.0)), 58 * big, UI.tier_color(i), 4)
	UI.title(ci, Vector2(cx, 166), UI.commas(data[0]), 43, UI.GOLD if not selected else UI.RED, 1, 4.0, 6)
	if _tip.x > 0.02: _draw_tip(ci)
	if locked: return
	if not GameState.hard(data[0]):
		UI.text(ci, Vector2(cx, 205), "EASY MODE", 25, UI.GREEN_2 if selected else UI.GREEN, 1, UI.black); UI.text(ci, Vector2(cx, 228), "Zombeans don't get tougher", 16, UI.PLUM_3 if selected else UI.CREAM_2, 1, UI.black)
	var b := Records.best(players, data[0], map, land)
	UI.text(ci, Vector2(cx, 228 if GameState.hard(data[0]) else 255), GameState.clock(b.time, false) if not b.is_empty() else "No record", 32 if not b.is_empty() else 24, (UI.GREEN_2 if selected else UI.GREEN) if not b.is_empty() else (UI.PLUM_3 if selected else UI.MUTE), 1, UI.black)
