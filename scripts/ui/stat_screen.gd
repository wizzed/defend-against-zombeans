class_name StatScreen extends HudPart
## What a bean picks for itself at every level that deals no cards: always the same six small cards, two of them per level (see
## Boons.STATS). They stand where the boon cards stand, on the same key, and never at the same time: those go first.
const CARD := Vector2(146, 92)
const GAP := 8.8
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
var cards: BoonScreen
var _up := Vector2.ZERO; var _badge := Vector2.ZERO; var _peek := 0.0
var _hot: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## The one the D-pad stands on.
var _at := 0

func _ready() -> void: _link.call_deferred()
func _link() -> void:
	if Game.boons == null: return
	Game.boons.leveled.connect(func(_l: int, _hp: float) -> void: if waiting(): _peek = BoonScreen.PEEK)
	Game.boons.stat_picked.connect(func(id: String) -> void: _hot[Boons.stat_at(id)] = 1.0; _peek = maxf(_peek, 2.5); Audio.ui(&"upgrade"); Pad.rumble(0.4, 0.2, 0.08))
static func left() -> int: return Game.boons.stat_left(Game.player.stats) if Game.boons and Game.player else 0
## Something to pick, no boon cards on the table and nothing in the way?
static func waiting() -> bool: return left() > 0 and Game.boons.offer.is_empty() and GameState.active() and Game.hud != null and not Game.hud.any_open()

func _input(e: InputEvent) -> void:
	if not waiting() or not BoonScreen.held() or not e.is_pressed() or e.is_echo(): return
	var k := -1
	if e is InputEventJoypadButton:
		var step := int(e.button_index == JOY_BUTTON_DPAD_RIGHT) - int(e.button_index == JOY_BUTTON_DPAD_LEFT)
		if step != 0: _at = posmod(_at + step, KEYS.size()); Audio.ui(&"ui_hover"); get_viewport().set_input_as_handled(); Game.player.eat(e); return
		if e.button_index == JOY_BUTTON_DPAD_UP: k = _at
	elif e is InputEventKey: k = KEYS.find(e.physical_keycode)
	if k < 0: return
	get_viewport().set_input_as_handled(); Game.player.eat(e)
	if Boons.stat_no(Game.player.stats, Boons.STATS[k][0]) != "": Audio.ui(&"ui_deny"); return
	Net.send_cmd(&"boons", &"cmd_stat", [Boons.STATS[k][0]])

func _process(dt: float) -> void:
	clock += dt; _peek -= dt
	if Game.boons == null or Game.player == null: visible = false; return
	var open: bool = waiting() and (cards == null or cards._up.x < 0.05)
	# The last pick stays in sight for a moment.
	var hot: float = _hot.max(); var up: bool = (open and (BoonScreen.held() or (_peek > 0.0 and not Game.player.build_mode))) or (left() == 0 and hot > 0.25 and Game.boons.offer.is_empty() and _up.x > 0.1)
	_up = UI.spring(_up, 1.0 if up else 0.0, dt, 240, 21); _badge = UI.spring(_badge, 1.0 if open and not up else 0.0, dt, 260, 18)
	for i in _hot.size(): _hot[i] = move_toward(_hot[i], 0.0, dt * 1.1)
	visible = _up.x > 0.02 or _badge.x > 0.02
	if visible: paint(dt, 60.0 if absf(_up.y) > 0.05 or absf(_badge.y) > 0.05 or hot > 0.0 else 20.0)

func _draw() -> void:
	if Game.boons == null or Game.player == null: return
	var ci := get_canvas_item()
	if _up.x > 0.02: _draw_row(ci)
	if _badge.x > 0.02: _draw_badge(ci)

func _draw_row(ci: RID) -> void:
	var mine: Array = Game.player.stats; var n := left(); var now := 2 - mine.size() % 2
	var at := cards.spot() if cards else Transform2D(0.0, Vector2(500, 860)); at.origin.y += (1.0 - _up.x) * (size.y - at.origin.y + 60.0); UI.tilt(ci, at)
	if n > 0:
		var w := UI.rich(ci, Vector2(4, -21), (("Pick %d: hold [%s] and press" if mine.size() % 2 == 0 else "Pick %d more: hold [%s] and press") % [mini(n, now), "scoreboard" if Pad.active else "boons"]) + (" [D-pad up]" if Pad.active else ""), 22, UI.CREAM, 0, 5)
		if n > now: UI.text(ci, Vector2(w + 26, -21), "%d waiting" % n, 22, UI.GOLD, 0, UI.black, 5)
	for i in Boons.STATS.size(): _draw_card(ci, Rect2(Vector2(i * (CARD.x + GAP), -9.0 * sin(clampf(_hot[i] * 1.6, 0.0, 1.0) * PI)), CARD), i, mine)
	UI.tilt(ci)

func _draw_card(ci: RID, r: Rect2, i: int, mine: Array) -> void:
	var s: Array = Boons.STATS[i]; var no := Boons.stat_no(mine, s[0]) if left() > 0 else ""; var on: bool = _hot[i] > 0.0 or (Pad.active and i == _at); var o := r.position
	UI.plate(ci, r, UI.CREAM if no == "" or _hot[i] > 0.3 else UI.CREAM_3, {"r": 16, "lip": 6.0, "ink": 5.0, "inset": s[3], "inset_gap": 4.0, "inset_w": 3.0, "wonk": 1.2, "seed": 90 + i, "shine": false, "lip_color": UI.GOLD if on else UI.dark(UI.CREAM)})
	Glyphs.draw(ci, s[2], o + Vector2(27, 27), 31.0 * (1.0 + 0.25 * _hot[i]), s[3], 3.0)
	UI.text(ci, o + Vector2(13, 54), s[1], HudAuto._fit(s[1], 18, CARD.x - 24.0), UI.INK, 0, UI.black)
	var has := Boons.stat_sum(mine, s[0]); UI.text(ci, o + Vector2(13, 71), no if no != "" and no != "Picked" else "now " + Boons.stat_words(i, has) if has > 0.0 else "nothing yet", 15, UI.PLUM_3)
	var kw := 0.0 if Pad.active else UI.keycap(ci, o + Vector2(CARD.x - 10, 24), str(i + 1), 26.0, 2)
	var t := Boons.stat_words(i, Boons.stat_step(i)); UI.text(ci, o + Vector2(48, 27), t, HudAuto._fit(t, 23, CARD.x - 62.0 - kw), UI.INK, 0, UI.black)

## The same badge as that of the boon cards, in the same place.
func _draw_badge(ci: RID) -> void:
	var z := Game.hud.zoom; var building: bool = Game.player.build_mode; var n := left()
	UI.tilt(ci, Transform2D(0.0, Vector2(z, z), 0.0, Vector2(Game.hud._bc.position.x + 226.0 * z, size.y - (570.0 if building else 74.0) * z + (1.0 - _badge.x) * 200.0)))
	UI.plate(ci, Rect2(0, 0, 208, 56), UI.GREEN, {"r": 16, "lip": 6.0, "ink": 5.0, "inset": UI.CREAM, "inset_w": 2.0, "seed": 67})
	Glyphs.draw(ci, "heart", Vector2(30, 25), 32.0 * (1.0 + 0.04 * maxf(0.0, sin(clock * 2.4))), UI.RED, 4.0)
	UI.rich(ci, Vector2(56, 26), "[%s]  %d to pick" % ["scoreboard" if Pad.active else "boons", n], 20, UI.INK); UI.tilt(ci)
