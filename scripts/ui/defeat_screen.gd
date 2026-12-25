class_name DefeatScreen extends UiScreen
## The Town Hall is gone: what did it, when, how loud it was and who asked for it, one tip, and the ways on.
const LINES := ["The hall is gone. The beans are fine.", "They were only here for the bell.", "Quieter next time. Or louder.", "The Siren still works, for what it's worth."]
## Restarting takes a hold: a reload pressed in the last second of a fight must not throw this card away.
const HOLD := 0.8
var _t := 0.0; var _line := ""; var _hold := 0.0; var _fresh := false
var _first: TinButton
func pad_default() -> Control: return _first if _tree == null else _tree.pods[0]
var _story := {}; var _far := {}
func _ready() -> void:
	closable = false; dim = 0.8; stage.draw.connect(_draw_card); _line = LINES[GameState.kills % LINES.size()]
	if Game.hud and Game.hud.tale:
		if Game.hud.tale.story.is_empty(): Game.hud.tale.fell()
		_story = Game.hud.tale.story
	_far = Records.furthest(GameState.goal)
	var row: Array[Array] = []
	if Net.is_host():
		row.append(["Try again", UI.RED, func() -> void: RunFlow.retry(false), "play", 40, 350])
		row.append(["Same world", UI.CREAM, func() -> void: RunFlow.retry(true), "flag", 30, 260])
		var back := RunSave.back_points()
		if not back.is_empty() and RunSave.enabled(): row.append(["Back to Siren level %d" % back[-1], UI.CREAM, func() -> void: RunFlow.back_to(back[-1]), "horn", 28, 410])
	row.append(["Lobby" if Net.player_count() > 1 else "Title", UI.CREAM, func() -> void: RunFlow.leave(), "left", 30, 210])
	# Something can grow: the tree is one click away, and nobody has to leave the crew for it.
	if Talents.ripe(): row.insert(1 if Net.is_host() else 0, ["Grow a talent", UI.GREEN, _grow, "leaf", 34, 360])
	var w := -20.0
	for r in row: w += r[5] + 20.0
	var x := 960.0 - w * 0.5
	for i in row.size():
		var b := TinButton.make(row[i][0], row[i][1], row[i][2], row[i][3], row[i][4]); UI.place(b, stage, Rect2(x, 872, row[i][5], 104)); x += row[i][5] + 20.0; _row.append(b)
		if i == 0: focus(b); _first = b
	seed_copy(stage, Vector2(1262, 802), 21)
	UI.slide(stage, Vector2(0, -260), 0.6)
## The button beside a seed. Shared with the victory card.
static func seed_copy(to: Control, at: Vector2, fs: int) -> TinButton:
	var b := TinButton.make("Copy", UI.GOLD, Callable(), "", fs); b.custom_minimum_size = Vector2.ZERO; UI.place(b, to, Rect2(at.x, at.y - fs, 110, fs * 2))
	b.pressed.connect(func() -> void:
		if not Game.automated(): DisplayServer.clipboard_set(GameState.seed_text())
		b.text = "Copied"; b.color = UI.GREEN)
	return b
func pad_hints() -> String: return "[A] Select" if _tree == null else "[A] Plant     [X] Take back     [LB] [RB] Branch     [Y] Whole tree     [B] Back"

## The great tree over this card, the same page as in the menu.
var _tree: TalentPage; var _hold_tree: Control
var _row: Array[TinButton] = []
func _grow() -> void:
	if _tree: return
	_hold_tree = Control.new(); _hold_tree.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_hold_tree, stage, Rect2(0, 0, 1920, 1080))
	_tree = TalentPage.new(); _tree.leave = _shut; UI.place(_tree, _hold_tree, Rect2(0, 0, 1920, 1080)); _show_card(false)
func _shut() -> void:
	if _tree == null: return
	Audio.ui(&"ui_close"); _hold_tree.hide(); _hold_tree.queue_free(); _tree = null; _show_card(true)
func _show_card(on: bool) -> void:
	for c in stage.get_children(): if c != _hold_tree: c.visible = on
	stage.queue_redraw(); Pad.nav.refocus()
	if on: focus(_first)
func _input(e: InputEvent) -> void:
	if _tree and e.is_action_pressed("pause") and not e.is_echo(): get_viewport().set_input_as_handled(); _shut(); return
	super(e)
func pad_back() -> void: _shut()
func pad_tab(d: int) -> void: if _tree: _tree.next_branch(d)
func pad_focused(c: Control) -> void: if _tree: _tree.follow(c)
func pad_button(b: int) -> bool: return _tree != null and _tree.pad_button(b)
func _process(dt: float) -> void:
	super(dt)
	if _tree: _hold = 0.0; _fresh = false; return
	_t += dt; stage.queue_redraw()
	# Somebody who died reloading has to let go first.
	var down := Input.is_action_pressed("reload") and Net.is_host()
	if not down: _fresh = true
	_hold = _hold + dt if down and _fresh else 0.0
	if _hold >= HOLD: _hold = -INF; RunFlow.retry(false)

func _what() -> String:
	var c: String = _story.get("cause", ""); var from: String = _story.get("side", "")
	if c == "": return "The Town Hall fell"
	return "%s broke the Town Hall%s" % [c, "" if from == "" else ", from the " + from if from != "middle" else ", up the middle"]
func _when() -> String:
	var t := "After %s." % GameState.clock(_story.get("time", GameState.run_time), false); var v := int(_story.get("volume", 0)); var who: String = _story.get("who", ""); var loud := int(_story.get("loud", 0))
	if v <= 0: t += " The Siren was resting."
	else: t += " Siren at %d%%" % v + ("." if who == "" else ", turned up by %s." % who if v == loud else ". %s turned it up to %d%% before." % [who.left(1).to_upper() + who.substr(1), loud])
	return t
static func _squeeze(t: String, fs: int, w: float, f: Font = null) -> int:
	while fs > 18 and UI.width(t, fs, f) > w: fs -= 1
	return fs

func _draw_card() -> void:
	if _tree: return
	var ci := stage.get_canvas_item()
	# The sign hangs from one screw.
	var sw := sin(_t * 2.2) * 0.02 * exp(-_t * 0.25) - 0.035; var piv := Vector2(520, 140)
	UI.tilt(ci, Transform2D(sw, piv) * Transform2D(0, -piv))
	UI.plate(ci, Rect2(480, 90, 960, 190), UI.RED, {"r": 40, "lip": 16.0, "ink": 10.0, "inset": UI.CREAM, "inset_w": 5.0, "inset_gap": 14.0, "wonk": 5.0, "seed": 41}); UI.screw(ci, Vector2(522, 132), 12)
	UI.title(ci, Vector2(966, 175), "OVERRUN", 132, UI.CREAM, 1)
	UI.tilt(ci)
	UI.plate(ci, Rect2(500, 318, 920, 526), UI.PLUM, {"r": 36, "lip": 14.0, "ink": 8.0, "inset": UI.PLUM_3, "inset_gap": 12.0, "wonk": 5.0, "seed": 42, "shine": false})
	var what := _what(); UI.text(ci, Vector2(960, 368), what, _squeeze(what, 34, 850, UI.black), UI.CREAM, 1, UI.black)
	var when := _when(); UI.text(ci, Vector2(960, 408), when, _squeeze(when, 26, 850), UI.CREAM_2, 1)
	UI.title(ci, Vector2(960, 480), UI.commas(GameState.kills), 88, UI.GOLD, 1)
	UI.text(ci, Vector2(960, 546), "of %s zombeans%s" % [UI.commas(GameState.goal), "" if _far.is_empty() else ". The furthest you ever got" if int(_far.kills) <= GameState.kills else ". Your furthest: %s" % UI.commas(int(_far.kills))], 26, UI.CREAM, 1)
	UI.bar(ci, Rect2(640, 574, 640, 20), clampf(GameState.kills / float(GameState.goal), 0, 1), UI.GOLD)
	var toll := Records.toll(Records.current())
	if not toll.is_empty(): SummaryScreen.tolls(ci, Rect2(560, 608, 800, 84), toll, false)
	else: for i in 3:
		var r: Array = [["horn", "%d%%" % roundi(GameState.peak_volume), "loudest"], ["skull", UI.commas(roundi(GameState.peak_kps)), "best kills/s"], ["hammer", UI.commas(GameState.buildings_built), "buildings"]][i]; var x := 680.0 + i * 220
		Glyphs.draw(ci, r[0], Vector2(x, 636), 48, UI.RED, 4); UI.text(ci, Vector2(x + 36, 625), r[1], 28, UI.CREAM, 0, UI.black); UI.text(ci, Vector2(x + 36, 652), r[2], 22, UI.MUTE)
	UI.plate(ci, Rect2(536, 694, 848, 78), UI.CREAM, {"r": 20, "lip": 7.0, "ink": 5.0, "wonk": 2.0, "seed": 43, "shine": false})
	Glyphs.draw(ci, "star", Vector2(580, 730), 44, UI.GOLD, 4)
	var tip: String = _story.get("tip", HudTale.TIPS.none); var lines := UI.rich_lines(tip, 25, 760)
	UI.rich_para(ci, Vector2(618, 730 - (lines.size() - 1) * 16.0), tip, 760, 25, UI.INK, 0, 0, 1.28)
	if Talents.gained > 0: SummaryScreen.seeds(ci, Vector2(1452, 296), _t)
	if Talents.ripe():
		var n := Talents.left(); Glyphs.draw(ci, "seed", Vector2(560, 799), 34, UI.GOLD, 3); UI.text(ci, Vector2(584, 802), "%d seed%s! Grow something for next time." % [n, "" if n == 1 else "s"], 24, UI.GOLD, 0, UI.black)
	else: UI.text(ci, Vector2(548, 802), _line, 22, UI.MUTE)
	UI.text(ci, Vector2(1246, 802), "World " + GameState.seed_text(), 26, UI.CREAM, 2, UI.black)
	if Game.boons: BoonScreen.shelf(ci, Game.boons.taken, Game.boons.grades, Vector2(1630, 400), 390, _t, UI.CREAM, stage.get_local_mouse_position())
	if Net.is_host():
		var w := UI.rich(ci, Vector2(960, 1024), "Hold [reload] to restart right now", 26, UI.CREAM, 1, 5)
		if _hold > 0.0: UI.bar(ci, Rect2(960 - w * 0.5, 1048, w, 14), _hold / HOLD, UI.GOLD)
	else: UI.text(ci, Vector2(960, 1024), "Waiting for the host", 26, UI.CREAM, 1, null, 5)
