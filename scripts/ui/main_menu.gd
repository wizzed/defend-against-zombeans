class_name MainMenu extends CanvasLayer
## Title screen over the live village, with every page the player needs before a run.
const GOALS := [[50_000], [300_000], [1_000_000], [5_000_000]]
## The longest one has to be earned (Records.won_million). In a crew the host's win counts for everybody.
static func open(goal: int) -> bool: return goal <= GameState.GOAL or Game.flag("unlock") or Records.won_million()
var root: Control; var stage: Control
var page := ""
var _page: Control
var _nav: Array[TinButton] = []
var _dio: Diorama
var _t := 0.0
var _goal := 2; var _map := GameState.map; var _size := GameState.size; var _seed_edit: LineEdit; var _seed_text := ""; var _addr: LineEdit
var _note := ""; var _note_t := 0.0; var _busy := false
var _roster_sig := ""
## The saved run, see RunSave.slot(). Empty when there is none, and then there is no Continue button either.
var _slot := {}; var _sure := false
const TILT: Array[float] = [-1.1, 0.8, -0.6, 0.7, -0.5, 0.6, -0.4, 0.5]

func _ready() -> void:
	layer = 5; Thrift.first_pick(); Thrift.dress(get_viewport()); DisplayOptions.apply()
	if not Game.automated(): Input.mouse_mode = Pad.free_cursor()
	Pad.nav.menu = self
	if not Game.flag("nodio"): _dio = Diorama.new(); add_child(_dio)
	root = Control.new(); root.theme = UI.theme(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = Control.new(); stage.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(stage); stage.draw.connect(_draw_stage)
	# The title hugs the left edge at every aspect ratio; only the height is centred.
	root.resized.connect(_fit); _fit.call_deferred()
	var items := [["Play solo", UI.RED, func(): go("solo"), "play", 40], ["Co-op", UI.GOLD, func(): go("lobby" if Net.online and not Net.roster.is_empty() else "coop"), "bean", 36], ["Talents", UI.GREEN, func(): go("talents"), "leaf", 34], ["Records", UI.CREAM, func(): go("records"), "crown", 32], ["Settings", UI.CREAM, func(): go("settings"), "gear", 32], ["Credits", UI.CREAM, func(): go("credits"), "heart", 32], ["Quit", UI.PLUM_2, _quit, "", 28]]
	var y := 462.0; var gap := 15.0; var hs := [88.0, 72.0, 66.0, 60.0, 60.0, 60.0, 52.0]; var ws := [430.0, 400.0, 370.0, 340.0, 340.0, 340.0, 220.0]
	_slot = RunSave.slot()
	if _new(): _goal = 0
	if not _slot.is_empty():
		# One more plate on the same wall: the others move up and shrink a little.
		items.push_front(["Continue", UI.GREEN if _slot.why == "" else UI.PLUM_2, _continue, "play" if _slot.why == "" else "warn", 38])
		items[1][1] = UI.CREAM; items[1][3] = "horn"
		y = 458.0; gap = 13.0; hs = [84.0, 64.0, 60.0, 58.0, 52.0, 52.0, 52.0, 46.0]; ws = [470.0, 400.0, 380.0, 370.0, 340.0, 340.0, 340.0, 220.0]
	for i in items.size():
		var it: Array = items[i]; var b := TinButton.make(it[0], it[1], it[2], it[3], it[4]); var h: float = hs[i]; var w: float = ws[i]
		b.align_left = true; b.tilt = TILT[i]
		if it[0] == "Continue": b.sub = "%s, %s" % [GameState.MAPS[StringName(_slot.data.head.map)], GameState.clock(_slot.data.head.time, false)] if _slot.why == "" else "Cannot be opened"
		UI.place(b, stage, Rect2(112, y, w, h)); y += h + gap; _nav.append(b); UI.slide(b, Vector2(-420, 0), 0.5, 0.15 + i * 0.05)
	if not Game.automated(): _nav[0].grab_focus.call_deferred()
	Net.peers_changed.connect(_on_peers); Net.session_failed.connect(_on_failed)
	if Net.has_signal("lobby_changed"): Net.lobby_changed.connect(_on_lobby); Net.lan.changed.connect(_draw_near)
	if Net.last_error != "": note(Net.last_error); Net.last_error = ""
	if Net.move.busy: go.call_deferred("moving")
	elif Net.online: go.call_deferred("lobby")
	elif _note != "" and not Records.last_game().is_empty(): go.call_deferred("coop")  # The way back in is right there.

## A little smaller than the screen, except for the tree, which fills it.
func _fit() -> void:
	var k := UiScreen.air(0.88) if page != "talents" else 1.0
	stage.size = Vector2(1920, 1080); stage.scale = Vector2.ONE * k; stage.position = Vector2(0, (root.size.y - 1080.0 * k) * 0.5)
func note(t: String) -> void: _note = t; _note_t = 6.0
func _on_failed(why: String) -> void: _busy = false; note(why); Net.last_error = ""; if page in ["lobby", "coop", "moving"]: go("coop", true)
func _on_peers() -> void:
	if Net.move.busy: return
	if Net.online: _busy = false; go("lobby", true)
	elif page == "lobby": go("coop")
## Only a new goal or map needs a new page. The seed is drawn fresh each frame, and a rebuild would interrupt whoever types it.
func _on_lobby() -> void:
	if page != "lobby" or GOALS[_goal][0] != int(Net.lobby.goal) or _map != StringName(Net.lobby.get("map", &"canyon")) or _size != StringName(Net.lobby.get("size", &"small")): _on_peers()
func _quit() -> void: get_tree().quit()

func _process(dt: float) -> void:
	_t += dt; _note_t -= dt; stage.queue_redraw()
	if _page: _page.queue_redraw()
	if _dio: _dio.aside = 1.0 if page != "" else 0.0
	_logo = lerpf(_logo, 0.68 if page != "" else 1.0, 1.0 - exp(-14.0 * dt))
## The logo steps back beside an open page, or the page would cover half of its name.
var _logo := 1.0

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and page != "" and page != "lobby" and page != "moving": Audio.ui(&"ui_close"); go(_up())

func go(p: String, refresh := false) -> void:
	if p == page and not refresh: p = "" if p != "lobby" else p
	var typing := page == "lobby" and p == "lobby" and is_instance_valid(_seed_edit) and _seed_edit.has_focus(); var caret := _seed_edit.caret_column if typing else 0
	if _page: _page.hide(); _page.queue_free(); _page = null  # Hidden first: a page on its way out must not draw again.
	var was := page; page = p; _fit()
	_sure = false; Net.lan.listen(p == "coop")
	for i in _nav.size(): _nav[i].tilt = TILT[i]; _nav[i].visible = not p in ["talents", "lobby"]
	_talk(p == "lobby")
	if not refresh or was != p: Pad.nav.refocus()
	if p == "": _back_to = was; return
	_page = Control.new(); _page.mouse_filter = Control.MOUSE_FILTER_IGNORE; UI.place(_page, stage, Rect2(778, 100, 1120, 880))
	match p:
		"solo": _solo()
		"beans": _beans()
		"weekly": _weekly()
		"coop": _coop()
		"lobby": _lobby()
		"moving": _moving()
		"records":
			_page.draw.connect(_draw_records)
			var flip := TinButton.make(GameState.MAPS[_map], UI.CREAM, func(): pass, "", 22); UI.place(flip, _page, Rect2(526, 4, 176, 76))
			flip.pressed.connect(func() -> void: _map = &"ring" if _map == &"canyon" else &"canyon"; flip.text = GameState.MAPS[_map])
			_size_flip(Rect2(404, 4, 114, 76), 22, func() -> void: _page.queue_redraw())
			UI.place(TinButton.make("Top 10", UI.CREAM, func(): go("top"), "crown", 22), _page, Rect2(710, 4, 170, 76))
			UI.place(TinButton.make("Badges", UI.GOLD, func(): go("badges"), "star", 22), _page, Rect2(888, 4, 176, 76))
		"top": _top()
		"badges":
			_page.draw.connect(_draw_badges); _leaf = mini(_leaf, _leaves() - 1)
			if _leaves() > 1:
				var turn := TinButton.make("Page %d of %d" % [_leaf + 1, _leaves()], UI.CREAM, func(): pass, "", 26); UI.place(turn, _page, Rect2(560, 4, 270, 76))
				turn.pressed.connect(func() -> void: _leaf = (_leaf + 1) % _leaves(); turn.text = "Page %d of %d" % [_leaf + 1, _leaves()])
			UI.place(TinButton.make("Times", UI.GOLD, func(): go("records"), "crown", 28), _page, Rect2(850, 4, 210, 76))
		"talents":
			# The tree takes the whole window.
			_page.position = Vector2.ZERO; var tree := TalentPage.new(); tree.leave = pad_back; UI.place(tree, _page, Rect2(0, 0, 1920, 1080))
		"settings": UI.place(SettingsPanel.new(), _page, Rect2(20, 40, 1080, 800))
		"credits": _page.draw.connect(_draw_credits)
	if typing: _seed_edit.grab_focus(); _seed_edit.caret_column = caret
	if (not refresh or was != p) and p != "talents": UI.slide(_page, Vector2(260, 0), 0.42)

# ---------------------------------------------------------------- controller, see PadNav

var _back_to := ""
func pad_default() -> Control:
	if _page:
		for c in _page.get_children(): if (c is GoalCard or c is BeanCard) and c.selected and not c.disabled: return c
		for c in _page.get_children():
			if c is SettingsPanel: return c.pad_first()
			if c is TalentPage: return c.pods[0]
			if c is TinButton: return c
			if c is LineEdit: continue
	var at := page if page != "" else _back_to
	var k := ["solo", "coop", "talents", "records", "settings", "credits"].find({"lobby": "coop", "moving": "coop", "badges": "records", "top": "records", "beans": "solo", "weekly": "solo"}.get(at, at))
	return _nav[0 if k < 0 else k + (0 if _slot.is_empty() else 1)]
## Where Escape and B lead from here.
func _up() -> String: return "records" if page in ["badges", "top"] else ("lobby" if Net.online else "solo") if page in ["beans", "weekly"] else ""
func pad_back() -> void:
	if page in ["", "lobby", "moving"]: return
	Audio.ui(&"ui_close"); go(_up())
func pad_tab(d: int) -> void:
	if page == "settings": (_page.get_child(0) as SettingsPanel).pad_tab(d)
	elif page == "talents": _tree().next_branch(d)
	elif page in ["records", "top", "badges"]:
		# Times, the ten best, then every page of badges, round and round.
		var n := _leaves() + 2; var at := posmod((0 if page == "records" else 1 if page == "top" else _leaf + 2) + d, n); Audio.ui(&"ui_click")
		if at > 1: _leaf = at - 2
		go("records" if at == 0 else "top" if at == 1 else "badges", true)
func _tree() -> TalentPage: return _page.get_child(0) as TalentPage
func pad_focused(c: Control) -> void: if page == "talents": _tree().follow(c)
func pad_button(b: int) -> bool: return page == "talents" and _tree().pad_button(b)
func pad_hints() -> String:
	if page == "settings": return (_page.get_child(0) as SettingsPanel).pad_hints()
	if page == "talents": return "[A] Plant     [X] Take back     [LB] [RB] Branch     [Y] Whole tree     [B] Back"
	if page in ["records", "top", "badges"]: return "[LB] [RB] Times, top 10, badges     [A] Change     [B] Back"
	return "[A] Select" + ("     [B] Back" if not page in ["", "lobby", "moving"] else "")

func _board(title: String, col := UI.RED, h := 860.0) -> void:
	var ci := _page.get_canvas_item()
	UI.plate(ci, Rect2(0, 40, 1120, h - 40), UI.PLUM, {"r": 44, "lip": 16.0, "ink": 8.0, "inset": UI.PLUM_3, "inset_gap": 13.0, "inset_w": 3.0, "wonk": 5.0, "seed": hash(title) % 100, "screws": true, "shine": false})
	var w := UI.width(title, 60, UI.black) + 110
	UI.plate(ci, Rect2(60, 0, w, 100), col, {"r": 26, "lip": 11.0, "ink": 8.0, "inset": UI.CREAM, "inset_w": 3.5, "wonk": 4.0, "seed": 3}); UI.title(ci, Vector2(60 + w * 0.5, 44), title, 60, UI.CREAM, 1)

# ---------------------------------------------------------------- solo

func _map_cards(y: float, h: float, cb: Callable, enabled := true, w := 503.0) -> void:
	var i := 0
	for m in GameState.MAPS:
		var b := MapCard.make(m, m == _map, func() -> void:
			_map = m
			for o in _page.get_children():
				if o is MapCard: o.selected = o.map == m
				elif o is GoalCard: o.map = m
			cb.call())
		b.disabled = not enabled; UI.place(b, _page, Rect2(50 + i * (w + 16.0), y, w, h)); i += 1
## Three buttons in a row: how much land.
func _size_row(y: float, x: float, w: float, h: float) -> void:
	var all: Array[TinButton] = []
	for s in GameState.SIZES:
		var b := TinButton.make(GameState.SIZES[s], UI.CREAM if s == _size else UI.PLUM_3, func(): pass, "", 26); all.append(b)
		b.pressed.connect(func() -> void:
			_size = s
			for o in all: o.color = UI.CREAM if o == b else UI.PLUM_3
			for o in _page.get_children(): if o is GoalCard: o.land = s)
		UI.place(b, _page, Rect2(x + (all.size() - 1) * (w + 10.0), y, w, h))
## One button that turns to the next size.
func _size_flip(r: Rect2, fs: int, cb: Callable, enabled := true, head := "") -> void:
	var b := TinButton.make(head + GameState.SIZES[_size], UI.CREAM, func(): pass, "", fs); b.disabled = not enabled; b.tooltip_text = "Size of the map"; UI.place(b, _page, r)
	b.pressed.connect(func() -> void:
		var all := GameState.SIZES.keys(); _size = all[(all.find(_size) + 1) % all.size()]; b.text = head + GameState.SIZES[_size]
		for o in _page.get_children(): if o is GoalCard: o.land = _size
		cb.call())
func _goal_cards(y: float, players: int, cb: Callable, enabled := true) -> void:
	for i in GOALS.size():
		var b := GoalCard.new(); b.data = GOALS[i]; b.players = players; b.selected = i == _goal; b.locked = not open(GOALS[i][0]) and enabled; b.disabled = not enabled; b.map = _map; b.land = _size
		b.pressed.connect(func() -> void:
			if b.locked: note("Win a game of 1,000,000 to open this one."); return
			_goal = i
			for o in _page.get_children(): if o is GoalCard: o.selected = o == b
			cb.call())
		UI.place(b, _page, Rect2(50 + i * 260, y, 244, 290))
## Nobody has played here yet. Their first run is the short one, unless they choose otherwise.
func _new() -> bool: return Game.flag("firstrun") or not Game.automated() and Platform.stat("runs") == 0
var _go_b: TinButton
func _solo() -> void:
	_page.draw.connect(func() -> void:
		_board("Play solo", UI.RED, 892.0); var ci := _page.get_canvas_item()
		UI.text(ci, Vector2(60, 643), "World", 28, UI.CREAM, 0, UI.black); _draw_rules(ci, Vector2(60, 676), parse_seed(), 660.0); UI.text(ci, Vector2(60, 575), "Size", 28, UI.CREAM, 0, UI.black))
	_size_row(546, 330, 236, 62)
	_map_cards(116, 108, func(): pass)
	_goal_cards(238, 1, func(): pass)
	_seed_edit = LineEdit.new(); _seed_edit.placeholder_text = "0"; _seed_edit.max_length = 10; UI.place(_seed_edit, _page, Rect2(740, 624, 244, 62)); _dice(Rect2(994, 620, 68, 68))
	_go_b = TinButton.make("Crank the Siren", UI.RED, func(): _crank(), "horn", 36); UI.place(_go_b, _page, Rect2(384, 772, 400, 98)); _go_b.tilt = -0.6
	_bean_b(Rect2(50, 776, 316, 90)); var w := TinButton.make("Weekly", UI.GOLD, func(): go("weekly"), "star", 30); w.sub = "%d day%s left" % [Weekly.days_left(), "" if Weekly.days_left() == 1 else "s"]; UI.place(w, _page, Rect2(802, 776, 262, 90))
## The bean this player goes in as, and the way to pick another.
func _bean_b(r: Rect2) -> void:
	var b := TinButton.make(Beans.title(Beans.chosen()), UI.CREAM, func(): go("beans"), Beans.by_id[Beans.chosen()].icon, 28); b.sub = "Change your bean"; UI.place(b, _page, r)
## What a world does, in words: the kind thing green, the mean one gold.
func _draw_rules(ci: RID, at: Vector2, sd: int, w: float) -> void:
	var r := SeedTwist.rules(sd)
	if r.is_empty(): UI.text(ci, at, "0 is the normal game. Any other number or word has its own rules.", 21, UI.MUTE); return
	for row: Array in [[". ".join(r.good) + ".", UI.GREEN, "leaf"], [". ".join(r.bad) + ".", UI.GOLD, "skull"], [r.more, UI.MUTE, "sale"]]:
		Glyphs.draw(ci, row[2], at + Vector2(12, 0), 24, row[1], 2.5); var fs := 21
		while fs > 15 and UI.width(row[0], fs) > w - 34.0: fs -= 1
		UI.text(ci, at + Vector2(34, 0), row[0], fs, row[1]); at.y += 28.0
func _beans() -> void:
	var back := "lobby" if Net.online else "solo"; Beans.load_data()
	_page.draw.connect(func() -> void: _board("Pick your bean", UI.GREEN, 892.0))
	for i in Beans.all.size():
		var c := BeanCard.new(); c.bean = Beans.all[i]; c.selected = Beans.all[i].id == Beans.chosen(); UI.place(c, _page, Rect2(48 + (i % 2) * 516, 122 + (i / 2) * 218, 502, 204))
		c.pressed.connect(func() -> void: Beans.choose(c.bean.id); go(back))
	UI.place(TinButton.make("Back", UI.CREAM, func(): go(back), "", 28), _page, Rect2(460, 784, 200, 76))
func _weekly() -> void:
	var sd := Weekly.seed_of(); var id := Weekly.bean(sd); var b: Dictionary = Beans.by_id[id]
	_page.draw.connect(func() -> void:
		_board("Weekly challenge", UI.GOLD_2, 892.0); var ci := _page.get_canvas_item(); var n := Weekly.days_left()
		UI.text(ci, Vector2(1060, 118), "%d day%s left" % [n, "" if n == 1 else "s"], 24, UI.GOLD, 2, UI.black)
		UI.text(ci, Vector2(60, 158), "Everybody plays the same world with the same bean. A new one every Monday.", 24, UI.CREAM)
		UI.plate(ci, Rect2(48, 196, 1024, 176), UI.PLUM_2, {"r": 28, "lip": 10.0, "seed": 5, "shine": false}); Glyphs.draw(ci, "bean", Vector2(140, 278), 128, Color(b.color), 6); Glyphs.draw(ci, b.icon, Vector2(178, 314), 56, Color(b.color), 4)
		UI.text(ci, Vector2(236, 236), "You play the %s" % b.name, 34, UI.CREAM, 0, UI.black); UI.text(ci, Vector2(236, 286), b.good, 20 if UI.width(b.good, 23) > 800.0 else 23, UI.GREEN); UI.text(ci, Vector2(236, 322), b.bad, 23, UI.GOLD)
		UI.plate(ci, Rect2(48, 392, 1024, 190), UI.PLUM_2, {"r": 28, "lip": 10.0, "seed": 6, "shine": false}); UI.text(ci, Vector2(80, 432), "The world", 30, UI.CREAM, 0, UI.black); _draw_rules(ci, Vector2(80, 474), sd, 960.0)
		UI.text(ci, Vector2(60, 632), "%s, %s zombeans" % [GameState.MAPS[Weekly.map()], UI.commas(Weekly.GOAL)], 30, UI.CREAM, 0, UI.black)
		var best := Weekly.best(); UI.text(ci, Vector2(60, 676), "Your best score: %s" % UI.commas(best) if best >= 0 else "You have not finished this one yet.", 26, UI.GOLD if best >= 0 else UI.MUTE); var was := Weekly.best(Weekly.week() - 1)
		if was >= 0: UI.text(ci, Vector2(60, 712), "Last week: %s" % UI.commas(was), 22, UI.MUTE))
	UI.place(TinButton.make("Back", UI.CREAM, func(): go("solo"), "", 28), _page, Rect2(50, 776, 200, 90))
	_go_b = TinButton.make("Take the challenge", UI.RED, func(): _crank(), "horn", 38); UI.place(_go_b, _page, Rect2(560, 768, 500, 104)); _go_b.tilt = -0.6
## A new run takes the place of the saved one, so ask first.
func _crank() -> void:
	if _sure or not RunSave.exists():
		if page == "weekly": Weekly.start()
		else: start(false)
		return
	_sure = true
	_go_b.text = "Lose the saved run?"; _go_b.sub = "Press again to start over"; _go_b.font_size = 36; _go_b.color = UI.GOLD
## Rolls a number into the seed box.
func _dice(r: Rect2) -> void:
	var b := TinButton.make("", UI.GOLD, func() -> void:
		_seed_edit.text = str(randi_range(1, 999_999)); _seed_edit.text_changed.emit(_seed_edit.text); _seed_edit.caret_column = 99, "dice", 26)
	b.tooltip_text = "Random world"; UI.place(b, _page, r)
func parse_seed() -> int:
	if _seed_edit == null or not is_instance_valid(_seed_edit): return 0
	var s := _seed_edit.text.strip_edges().trim_prefix("#")
	# Words work too: friends share seeds like "tuesday".
	return 0 if s == "" else (absi(int(s)) if s.is_valid_int() else maxi(1, absi(hash(s)) % 0x7FFFFFFE))
func start(_coop_run: bool) -> void: RunFlow.start(parse_seed() if page == "solo" else int(Net.lobby.seed), GOALS[_goal][0], _map, _size)

# ---------------------------------------------------------------- co-op

## The host is gone and we look for the next one, see HostMove. The other buttons wait.
func _moving() -> void:
	for b in _nav: b.disabled = b.text != "Quit"
	_page.draw.connect(func() -> void:
		_board("Co-op", UI.GOLD_2, 560); var ci := _page.get_canvas_item()
		for i in 3: Glyphs.draw(ci, "bean", Vector2(430 + i * 130, 222 - absf(sin(_t * 4.0 - i * 0.7)) * 26.0), 104, PlayerController.HAND_COLORS[i], 6)
		UI.text(ci, Vector2(560, 322), Net.move.head, 44, UI.GOLD, 1, UI.black); UI.text(ci, Vector2(560, 374), Net.move.what + ".".repeat(1 + int(_t * 2.0) % 3), 27, UI.CREAM, 1))
	UI.place(TinButton.make("Give up", UI.CREAM, func(): Net.move.give_up(), "", 28), _page, Rect2(430, 420, 260, 84))

func _rejoin() -> void:
	if _busy: return
	_busy = true; var at: String = await Net.move.find(str(Records.last_game().get("address", "")))
	# Three seconds are long enough to have started something else.
	if not is_inside_tree() or Net.online or page != "coop": _busy = Net.online; return
	_busy = Net.join_game(at) == OK

## Games on the local network, one button each. Not a new page: somebody may be typing an address.
var _near: Array[TinButton] = []
func _draw_near() -> void:
	if page != "coop" or _page == null: return
	for b in _near: if is_instance_valid(b): b.queue_free()
	_near.clear(); var i := 0
	for at: String in Net.lan.found:
		var g: Dictionary = Net.lan.found[at]; var b := TinButton.make("Join %s" % str(g.name).left(16), UI.GREEN, func() -> void: _busy = Net.join_game(at) == OK, "", 28)
		b.sub = "On your network, %d of 4%s" % [g.n, ", playing" if g.playing else ""]; b.disabled = int(g.n) >= 4; UI.place(b, _page, Rect2(56 + i * 518, 786, 490, 86)); _near.append(b); i += 1
func _coop() -> void:
	_near.clear(); _draw_near.call_deferred()
	for b in _nav: b.disabled = false
	var back := Records.last_game(); var kept := RunSave.slot(RunSave.COOP); var doors: Array[TinButton] = []
	if not back.is_empty():
		var b := TinButton.make("Rejoin %s" % str(back.name).left(16), UI.GOLD, _rejoin, "play", 32); b.sub = "" if hidden() else str(back.address); doors.append(b)
	if not kept.is_empty() and kept.why == "":
		var h: Dictionary = kept.data.head
		var b := TinButton.make("Continue co-op run", UI.GREEN, func() -> void: RunFlow.resume(RunSave.COOP), "play", 32); b.sub = "You host. %s kills in %s, %s" % [UI.commas(h.kills), GameState.clock(h.time, false), _ago(int(h.when))]; doors.append(b)
	for i in doors.size(): UI.place(doors[i], _page, Rect2(270 if doors.size() == 1 else 56 + i * 518, 664, 580 if doors.size() == 1 else 490, 104))
	_page.draw.connect(func() -> void:
		_board("Co-op", UI.GOLD_2, 910 if not _near.is_empty() else 700 if doors.is_empty() else 820); var ci := _page.get_canvas_item()
		UI.text(ci, Vector2(60, 142), "Up to four beans. One bank, one Siren, somebody always touching it.", 26, UI.MUTE)
		UI.plate(ci, Rect2(56, 184, 490, 400), UI.PLUM_2, {"r": 28, "lip": 10.0, "seed": 5, "shine": false}); UI.plate(ci, Rect2(574, 184, 490, 400), UI.PLUM_2, {"r": 28, "lip": 10.0, "seed": 6, "shine": false})
		Glyphs.draw(ci, "house", Vector2(300, 270), 112, UI.RED, 7, -0.05); UI.text(ci, Vector2(300, 358), "Host the village", 34, UI.CREAM, 1, UI.black); UI.text(ci, Vector2(300, 398), "Friends join your address, UDP port %d" % Net.PORT, 21, UI.MUTE, 1)
		Glyphs.draw(ci, "bean", Vector2(780, 270), 106, UI.GREEN, 6, -0.12); Glyphs.draw(ci, "bean", Vector2(850, 280), 90, UI.GOLD, 6, 0.12); UI.text(ci, Vector2(818, 358), "Join a friend", 34, UI.CREAM, 1, UI.black)
		if _busy: UI.text(ci, Vector2(560, 626), "Knocking on the gate" + ".".repeat(1 + int(_t * 2.0) % 3), 26, UI.GOLD, 1, UI.black)
		else: UI.text(ci, Vector2(560, 626), "You are %s. Change name and color in Settings." % str(Settings.get_v("player_name")), 23, UI.MUTE, 1))
	UI.place(TinButton.make("Host", UI.RED, _host, "", 34), _page, Rect2(160, 464, 280, 92))
	_addr = LineEdit.new(); _addr.placeholder_text = "Address, like 192.168.1.20"; _addr.secret = hidden(); _addr.text = str(Records._data().get("last_address", "")); _addr.text_submitted.connect(func(_s: String): _join()); UI.place(_addr, _page, Rect2(610, 386, 418, 62))
	UI.place(TinButton.make("Join", UI.GREEN, _join, "", 34), _page, Rect2(678, 464, 280, 92))
func _host() -> void:
	if Platform.host_online() != OK: return
	# A Steam lobby takes a moment to open; peers_changed brings us there.
	if Net.online: go("lobby", true)
	else: _busy = true
func _join() -> void:
	if _addr.text.strip_edges() == "": note("Type the host's address first."); return
	Records._data()["last_address"] = _addr.text.strip_edges(); Records._save()
	_busy = Net.join_game(_addr.text) == OK

## In the lobby the chat takes the place of the menu. It outlives the page, which is built again whenever somebody presses a button.
var _chat: ChatBox; var _chat_keys: Array[TinButton] = []
func _talk(on: bool) -> void:
	if on and _chat == null:
		_chat = ChatBox.new(); _chat.lobby = true; UI.place(_chat, stage, Rect2(56, 330, 690, 540))
		for a: Array in [["Send", UI.GREEN, _chat.send, "", 24, Rect2(634, 808, 106, 56)], ["Talents", UI.GREEN, func(): go("talents"), "leaf", 28, Rect2(56, 892, 240, 72)], ["Settings", UI.CREAM, func(): go("settings"), "gear", 28, Rect2(312, 892, 240, 72)]]:
			var b := TinButton.make(a[0], a[1], a[2], a[3], a[4]); UI.place(b, stage, a[5]); _chat_keys.append(b)
	if _chat: _chat.visible = on; _chat.set_process(on)
	for b in _chat_keys: b.visible = on
func _lobby() -> void:
	var host := Net.is_host()
	for i in GOALS.size(): if GOALS[i][0] == int(Net.lobby.goal): _goal = i
	_map = StringName(Net.lobby.get("map", &"canyon")); _size = StringName(Net.lobby.get("size", &"small"))
	var share := func(): if host: Net.set_lobby(GOALS[_goal][0], int(Net.lobby.seed), _map, _size)
	_map_cards(414, 72, share, host, 416.0); _size_flip(Rect2(914, 414, 158, 72), 20, share, host, "Size: ")
	_page.draw.connect(_draw_lobby)
	_goal_cards(498, maxi(1, Net.roster.size()), share, host)
	if host:
		_ip = ""
		if _seed_text == "" and int(Net.lobby.seed) != 0: _seed_text = str(int(Net.lobby.seed))
		_seed_edit = LineEdit.new(); _seed_edit.placeholder_text = "0"; _seed_edit.max_length = 10; _seed_edit.text = _seed_text; UI.place(_seed_edit, _page, Rect2(424, 50, 190, 54)); _dice(Rect2(620, 48, 56, 58))
		_seed_edit.text_changed.connect(func(t: String) -> void: _seed_text = t; Net.set_lobby(GOALS[_goal][0], parse_seed(), _map, _size))
		var dial := str(Net.lobby.get("dial", "all")); UI.place(TinButton.make("Dial: everyone" if dial == "all" else "Dial: only you", UI.CREAM, func() -> void: Net.set_dial("host" if dial == "all" else "all"); go("lobby", true), "horn", 22), _page, Rect2(50, 808, 250, 72))
		if Platform.can_invite(): UI.place(TinButton.make("Invite", UI.GOLD, func(): Platform.invite(), "", 24), _page, Rect2(940, 48, 126, 54))
		else: UI.place(TinButton.make("Copy", UI.GOLD, func() -> void: DisplayServer.clipboard_set(address()); note("Address copied."), "", 22), _page, Rect2(970, 48, 96, 54))
	var seat := Net.roster.keys(); seat.sort(); UI.place(TinButton.make(Beans.title(Beans.chosen()), UI.GOLD, func(): go("beans"), "", 19), _page, Rect2(83 + seat.find(Net.my_id()) * 258, 344, 180, 38))
	var me: Dictionary = Net.roster.get(Net.my_id(), {}); var rd := bool(me.get("ready", false))
	if host:
		var b := TinButton.make("Start", UI.RED if Net.all_ready() else UI.PLUM_3, func(): if Net.all_ready(): start(true) else: note("Someone is not ready yet."), "play", 40); UI.place(b, _page, Rect2(770, 798, 290, 96))
		var out := Net.removed()
		var peers := Net.roster.keys(); peers.sort()
		# Whoever was sent away waits at the first open seat.
		if not out.is_empty() and peers.size() < 4: UI.place(TinButton.make("Let %s in" % str(out[0].name).left(12), UI.GREEN, func(): Net.let_in(out[0]), "", 20), _page, Rect2(56 + peers.size() * 258, 330, 234, 62))
		if not Platform.can_invite(): _door = TinButton.make("", UI.CREAM, _turn_door, "", 22); UI.place(_door, _page, Rect2(312, 804, 236, 80)); _dress_door()
		for i in mini(4, peers.size()):
			var p: int = peers[i]
			if p != 1: UI.place(TinButton.make("", UI.RED, func(): Net.remove_player(p), "cross", 20), _page, Rect2(50 + i * 258 + 192, 116, 60, 60))
	else: UI.place(TinButton.make("Ready" if not rd else "Not ready", UI.GREEN if not rd else UI.CREAM, func(): Net.set_ready(not rd), "check" if not rd else "cross", 36), _page, Rect2(740, 798, 320, 96))
	UI.place(TinButton.make("Leave", UI.CREAM, func(): Net.leave(); go("coop"), "", 28), _page, Rect2(560 if host else 530, 804, 190, 80))
func _draw_lobby() -> void:
	var sd := int(Net.lobby.seed); _board("Lobby", UI.GOLD_2, 926 if sd == 0 else 972); var ci := _page.get_canvas_item(); var peers := Net.roster.keys(); peers.sort()
	if sd != 0: var ru := SeedTwist.rules(sd); var t := "+ %s.   - %s." % [". ".join(ru.good), ". ".join(ru.bad)]; UI.text(ci, Vector2(560, 922), t, 21 if UI.width(t, 21) < 1000.0 else 18, UI.GOLD, 1)
	for i in 4:
		var r := Rect2(50 + i * 258, 126, 246, 276)
		if i >= peers.size():
			UI.plate(ci, r, UI.PLUM_2, {"r": 26, "lip": 9.0, "seed": i, "shine": false}); Glyphs.draw(ci, "bean", r.get_center() - Vector2(0, 30), 120, UI.PLUM_3, 5); UI.text(ci, Vector2(r.get_center().x, r.end.y - 48), "Open seat", 24, UI.MUTE, 1); continue
		var p: Dictionary = Net.roster[peers[i]]; var col: Color = PlayerController.HAND_COLORS[posmod(int(p.color), 8)]; var rd: bool = p.ready or peers[i] == 1
		UI.plate(ci, r, UI.CREAM, {"r": 26, "lip": 11.0, "seed": 10 + i, "inset": UI.GREEN if rd else UI.CREAM_2, "inset_w": 5.0, "inset_gap": 9.0, "shine": false})
		Glyphs.draw(ci, "bean", r.get_center() - Vector2(0, 54 + absf(sin(_t * 4.0 + i)) * (8.0 if rd else 0.0)), 120, col, 6, sin(_t * 2.0 + i) * 0.04)
		UI.text(ci, Vector2(r.get_center().x, r.end.y - 112), str(p.name).left(16), 26, UI.INK, 1, UI.black)
		if peers[i] != Net.my_id(): UI.text(ci, Vector2(r.get_center().x, r.end.y - 47), Beans.title(str(p.get("bean", "plain"))), 21, UI.PLUM_3, 1, UI.black)
		UI.text(ci, Vector2(r.get_center().x, r.end.y - 82), "Host" if peers[i] == 1 else ("Ready" if p.ready else "Not ready"), 23, UI.GREEN_2 if rd else UI.RED_2, 1, UI.black)
	if Net.is_host():
		UI.text(ci, Vector2(412, 77), "World", 24, UI.CREAM, 2, UI.black)
		if not Platform.can_invite():
			var d := Net.door; var far := d.ip if d.ip != "" else "looking" + ".".repeat(1 + int(_t * 2.0) % 3) if d.looking else "unknown"
			UI.text(ci, Vector2(956, 64), "Internet: %s" % ("hidden" if hidden() else far), 23, UI.GOLD, 2, UI.black)
			UI.text(ci, Vector2(956, 95), "Same house: %s" % ("hidden" if hidden() else _my_ip()), 18, UI.MUTE, 2)
			if is_instance_valid(_door) and _door_was != d.state * 2 + int(d.behind): _dress_door()
	else: UI.text(ci, Vector2(1060, 77), ("World %d.  " % int(Net.lobby.seed) if int(Net.lobby.seed) != 0 else "") + ("Everyone may turn the dial" if Net.lobby.get("dial", "all") == "all" else "The host turns the dial"), 22, UI.GOLD, 2, UI.black)
## Streamers keep addresses off the screen.
static func hidden() -> bool: return Settings.get_v("hide_addresses") == true
## What a friend types: the internet address as long as there is one. At home both work through the list of games nearby.
static func address() -> String: return (Net.door.ip if Net.door.ip != "" else _my_ip()) + (":%d" % Net.port() if Net.port() != Net.PORT else "")
var _door: TinButton; var _door_was := -1
## The way in from outside, see NetDoor.
func _dress_door() -> void:
	var d := Net.door; _door_was = d.state * 2 + int(d.behind)
	_door.text = ["Let internet in", "Internet: asking", "Internet: open", "Internet: blocked"][d.state]
	_door.sub = ["Asks your router to open", "Talking to your router", "Friends can join", "Another router is in front" if d.behind else "Open UDP %d on the router" % Net.port()][d.state]
	_door.color = [UI.CREAM, UI.GOLD, UI.GREEN, UI.RED][d.state]
func _turn_door() -> void:
	var open := Net.door.state in [NetDoor.OPEN, NetDoor.WAIT]; Settings.set_v("open_door", not open)
	if open: Net.door.shut()
	else: Net.door.open()
static var _ip := ""
## This machine in its own network. The adapters of virtual machines come last: no friend can reach those.
static func _my_ip() -> String:
	if _ip != "": return _ip
	var spare := ""
	for n in IP.get_local_interfaces():
		var nick := (str(n.friendly) + str(n.name)).to_lower(); var fake := ["virtual", "vmware", "vethernet", "wsl", "docker"].any(func(w: String) -> bool: return nick.contains(w))
		for a: String in n.addresses:
			if not a in HostMove.homes(): continue
			if not fake: _ip = a; return a
			if spare == "": spare = a
	_ip = spare if spare != "" else "127.0.0.1"
	return _ip

# ---------------------------------------------------------------- records, credits

func _draw_records() -> void:
	_board("Records", UI.GREEN_2); var ci := _page.get_canvas_item()
	var wide := 786.0 / GOALS.size()
	for g in GOALS.size(): UI.text(ci, Vector2(261 + (g + 0.5) * wide, 148), UI.commas(GOALS[g][0]), 32, UI.GOLD, 1, UI.black)
	for p in 4:
		var y := 180.0 + p * 158
		for k in p + 1: Glyphs.draw(ci, "bean", Vector2(94 + k * 34, y + 48), 62, PlayerController.HAND_COLORS[k], 4)
		UI.text(ci, Vector2(74, y + 106), ["Solo", "Two beans", "Three beans", "Four beans"][p], 24, UI.CREAM, 0, UI.black)
		for g in GOALS.size():
			var b := Records.best(p + 1, GOALS[g][0], _map, _size); var r := Rect2(268 + g * wide, y, wide - 14.0, 142)
			UI.plate(ci, r, UI.CREAM if not b.is_empty() else UI.PLUM_2, {"r": 22, "lip": 8.0, "seed": p * 3 + g, "shine": false})
			if b.is_empty(): UI.text(ci, r.get_center() - Vector2(0, 4), "Not yet", 24, UI.MUTE, 1); continue
			UI.text(ci, Vector2(r.get_center().x, y + 40), GameState.clock(b.time, false), 36, UI.INK, 1, UI.black)
			var hi := Records.top(p + 1, GOALS[g][0], _map, &"score", _size); UI.text(ci, Vector2(r.get_center().x, y + 78), "Score " + Records.score_text(hi[0], &"score") if not hi.is_empty() and RunScore.total(hi[0]) >= 0 else "%s kills/s" % UI.commas(roundi(b.kps)), 19, UI.RED_2, 1, UI.black); UI.text(ci, Vector2(r.get_center().x, y + 104), "#%d%s" % [int(b.seed), ", continued" if int(b.get("continued", 0)) > 0 else ""], 19, UI.PLUM_3, 1)
			if Records.how(b) != "": UI.text(ci, Vector2(r.get_center().x, y + 124), Records.how(b), 17, UI.PLUM_3, 1)
## The ten best runs of one kind. Four buttons say which kind and what counts.
const BY := {&"score": "Highest score first", &"time": "Fastest first", &"kinds": "Toughest horde first", &"hand": "Most by hand first"}
var _crew_n := 1; var _plain := false; var _by := &"score"; var _best: Array[Dictionary] = []
func _top() -> void:
	var fill := func() -> void: _best = Records.top(_crew_n, GOALS[_goal][0], _map, _by, _size, _plain)
	var words := [func() -> String: return UI.commas(GOALS[_goal][0]), func() -> String: return ["Solo", "Two beans", "Three beans", "Four beans"][_crew_n - 1], func() -> String: return GameState.MAPS[_map], func() -> String: return GameState.SIZES[_size], func() -> String: return BY[_by], func() -> String: return "No talents" if _plain else "All runs"]
	var turn := [func() -> void: _goal = (_goal + 1) % GOALS.size(), func() -> void: _crew_n = _crew_n % 4 + 1, func() -> void: _map = &"ring" if _map == &"canyon" else &"canyon", func() -> void: _size = GameState.SIZES.keys()[(GameState.SIZES.keys().find(_size) + 1) % 3], func() -> void: _by = Records.ORDERS[(Records.ORDERS.find(_by) + 1) % Records.ORDERS.size()], func() -> void: _plain = not _plain]
	var x := 50.0
	for i in 6:
		var w: float = [148.0, 142.0, 176.0, 118.0, 236.0, 150.0][i]; var b := TinButton.make(words[i].call(), UI.CREAM if i < 4 else UI.GREEN, func(): pass, "", 20)
		b.pressed.connect(func() -> void: turn[i].call(); b.text = words[i].call(); fill.call()); UI.place(b, _page, Rect2(x, 112, w, 62)); x += w + 10
	UI.place(TinButton.make("Overview", UI.GOLD, func(): go("records"), "crown", 26), _page, Rect2(822, 4, 240, 76))
	fill.call(); _page.draw.connect(_draw_top)
func _draw_top() -> void:
	_board("Top 10", UI.GREEN_2, 890); var ci := _page.get_canvas_item()
	UI.text(ci, Vector2(118, 206), "Score and time", 20, UI.MUTE)
	for t in 5: Glyphs.draw(ci, "zed", Vector2(322 + t * 84, 206), 38, UI.tier_color(t), 4)
	UI.text(ci, Vector2(760, 206), "Players / village", 19, UI.MUTE, 1); UI.text(ci, Vector2(1062, 206), "Date", 20, UI.MUTE, 2)
	if _best.is_empty(): UI.text(ci, Vector2(560, 480), "Nobody has finished this one yet.", 28, UI.CREAM, 1)
	for i in _best.size():
		var r := _best[i]; var y := 254.0 + i * 57; var toll := Records.toll(r)
		UI.plate(ci, Rect2(48, y - 25, 1026, 51), UI.PLUM_2 if i > 0 else UI.PLUM_3, {"r": 14, "lip": 4.0, "seed": i, "shine": false})
		UI.text(ci, Vector2(82, y), str(i + 1), 25, UI.GOLD, 1, UI.black); UI.text(ci, Vector2(118, y - 10), Records.score_text(r, &"score"), 25, UI.GOLD if _by == &"score" else UI.CREAM, 0, UI.black); UI.text(ci, Vector2(118, y + 13), GameState.clock(r.time), 17, UI.GOLD if _by == &"time" else UI.CREAM_2)
		for t in 5: UI.text(ci, Vector2(322 + t * 84, y), Economy.short(toll.tiers[t]) if not toll.is_empty() else "-", 20, UI.CREAM_2, 1)
		UI.text(ci, Vector2(760, y), "%d / %d%%" % [roundi(float(toll.share) * 100.0), 100 - roundi(float(toll.share) * 100.0)] if not toll.is_empty() else "-", 22, UI.GOLD if _by == &"hand" else UI.CREAM, 1, UI.black)
		UI.text(ci, Vector2(1062, y - 10), str(r.get("date", "")), 18, UI.CREAM_2, 2); UI.text(ci, Vector2(1062, y + 12), Records.score_text(r, _by) if _by == &"kinds" else Records.mark(r), 16, UI.GOLD if _by == &"kinds" else UI.MUTE, 2)
	var far := Records.furthest(GOALS[_goal][0], _map, _size)
	UI.text(ci, Vector2(560, 838), "A kill by hand counts ten times one by a tower. Few towers, beating bosses yourself and speed multiply it.", 19, UI.CREAM_2, 1)
	if _crew_n == 1 and not far.is_empty(): UI.text(ci, Vector2(560, 864), "Furthest without winning: %s in %s" % [UI.commas(far.kills), GameState.clock(far.time, false)], 21, UI.MUTE, 1)
const BADGES := 24               ## on one page: three columns of eight, tall enough for three lines
var _leaf := 0
func _leaves() -> int: return maxi(1, ceili(Platform.achievements.size() / float(BADGES)))
func _draw_badges() -> void:
	_board("Badges", UI.GREEN_2); var ci := _page.get_canvas_item(); var i := 0; var got := 0; var k := -1
	for id: String in Platform.achievements:
		var a := Platform.achievements[id]; var on := Platform.has_achievement(id); got += int(on); k += 1
		if k / BADGES != _leaf: continue
		var at := Vector2(48 + (i % 3) * 346, 122 + (i / 3) * 88); i += 1
		HudBadge.pin_at(ci, id, at + Vector2(30, 31), 54, on)
		UI.text(ci, at + Vector2(68, 13), a.name, 21, UI.CREAM if on else UI.MUTE, 0, UI.black)
		UI.para(ci, at + Vector2(68, 24), a.desc, 272, 17, UI.CREAM_2 if on else UI.MUTE)
	UI.text(ci, Vector2(500, 72), "%d of %d" % [got, Platform.achievements.size()], 26, UI.GOLD, 2, UI.black)
func _draw_credits() -> void:
	_board("Credits", UI.BLUE_2, 720); var ci := _page.get_canvas_item()
	var l := [["Defend against Zombeans", 44, UI.GOLD, UI.black], ["Every model, sound, letter and zombean here was made for this game by its own scripts.", 25, UI.CREAM, null], ["", 20, UI.CREAM, null], ["Built with", 24, UI.MUTE, null], ["Godot Engine and Blender", 34, UI.CREAM, UI.black], ["", 20, UI.CREAM, null], ["Typeface", 24, UI.MUTE, null], ["Tin Bean, drawn in code", 34, UI.CREAM, UI.black], ["", 20, UI.CREAM, null], ["No zombeans were harmed. They pop.", 25, UI.MUTE, null]]
	var y := 176.0
	for r in l: UI.text(ci, Vector2(560, y), r[0], r[1], r[2], 1, r[3]); y += r[1] * 1.55
	for i in 9: Glyphs.draw(ci, "zed", Vector2(140 + i * 105, 640 - absf(sin(_t * 3.0 + i * 0.7)) * 16.0), 64, UI.tier_color(i % 5), 5, sin(_t * 3.0 + i) * 0.1)

# ---------------------------------------------------------------- continue

func _continue() -> void:
	if _slot.why != "": note(_slot.why)
	elif Net.online: note("Leave the lobby first.")
	else: RunFlow.resume()
## What is waiting behind the Continue button.
func _draw_slot(ci: RID) -> void:
	var r := Rect2(1250, 560, 600, 386)
	if _slot.why != "":
		UI.plate(ci, Rect2(1250, 716, 600, 230), UI.PLUM, {"r": 32, "lip": 13.0, "ink": 7.0, "seed": 21, "shine": false})
		Glyphs.draw(ci, "warn", Vector2(1318, 780), 58, UI.GOLD, 5); UI.text(ci, Vector2(1364, 780), "Saved run", 34, UI.CREAM, 0, UI.black)
		UI.para(ci, Vector2(1290, 822), _slot.why, 520, 24, UI.CREAM_2); return
	var h: Dictionary = _slot.data.head
	UI.plate(ci, r, UI.CREAM, {"r": 32, "lip": 13.0, "ink": 7.0, "inset": UI.GREEN_2, "inset_gap": 11.0, "inset_w": 4.0, "wonk": 5.0, "seed": 21, "screws": true, "shine": false})
	UI.text(ci, Vector2(1296, 612), GameState.MAPS[StringName(h.map)] + ("" if str(h.get("size", "small")) == "small" else ", " + String(GameState.SIZES.get(StringName(h.size), "")).to_lower()), 34, UI.INK, 0, UI.black)
	UI.text(ci, Vector2(1804, 612), _ago(int(h.when)), 22, UI.PLUM_3, 2)
	UI.title(ci, Vector2(1296, 676), UI.commas(h.kills), 68, UI.GOLD)
	UI.text(ci, Vector2(1804, 684), "of %s" % UI.commas(h.goal), 24, UI.PLUM_3, 2)
	UI.bar(ci, Rect2(1296, 722, 508, 18), clampf(h.kills / float(h.goal), 0.0, 1.0), UI.GOLD)
	var rows := [["clock", GameState.clock(h.time, false)], ["horn", "Level %d at %d%%" % [h.siren, h.volume]], ["house", "Hall at %d%%" % roundi(h.hall * 100.0)], ["hammer", "%d buildings" % h.buildings], ["usd", "$" + Economy.short(h.usd)], ["bag", "%d gun%s" % [h.guns, "" if h.guns == 1 else "s"]]]
	for i in rows.size():
		var at := Vector2(1318 + (i % 2) * 256, 780 + (i / 2) * 50)
		Glyphs.draw(ci, rows[i][0], at, 38, UI.GOLD if rows[i][0] == "usd" else UI.RED, 4); UI.text(ci, at + Vector2(32, 0), rows[i][1], 25, UI.INK, 0, UI.black)
static func _ago(when: int) -> String:
	var m := maxi(0, int(Time.get_unix_time_from_system()) - when) / 60
	return "just now" if m < 2 else "%d minutes ago" % m if m < 60 else "%d hour%s ago" % [m / 60, "" if m < 120 else "s"] if m < 1440 else "%d day%s ago" % [m / 1440, "" if m < 2880 else "s"]

# ---------------------------------------------------------------- title

func _draw_stage() -> void:
	if page == "talents": return
	var ci := stage.get_canvas_item()
	# Two lines of the same lettering. The big word has a head for its O, and only that head moves.
	UI.tilt(ci, Transform2D(-0.03, Vector2(_logo, _logo), 0.0, Vector2(96, 112)))
	UI.title(ci, Vector2(14, 44), "DEFEND AGAINST", 86, UI.CREAM, 0, 12.0, 9)
	UI.tilt(ci, Transform2D(-0.03, Vector2(_logo, _logo), 0.0, Vector2(96, 122)))
	var x := UI.title(ci, Vector2(8, 184), "Z", 166, UI.GOLD, 0, 15.0, 17) + 8.0; var ow := 128.0
	UI.title(ci, Vector2(x + ow + 2, 184), "MBEANS", 166, UI.GOLD, 0, 15.0, 17)
	Glyphs.draw(ci, "zed", Vector2(x + ow * 0.5, 178 - absf(sin(_t * 2.4)) * 7.0), 176, UI.tier_color(0), 14, sin(_t * 1.7) * 0.07)
	UI.tilt(ci)
	# Something could grow: how many seeds wait, on a pip beside the button.
	if page != "talents" and Talents.ripe():
		var b: TinButton = _nav[2 if _slot.is_empty() else 3]; var q := b.position + Vector2(b.size.x + 14, b.size.y * 0.45); var n := "%d" % Talents.left(); var bw := UI.width(n, 26, UI.black) + 66.0
		if page == "": UI.plate(ci, Rect2(q.x, q.y - 24, bw, 48), UI.GOLD, {"r": 22, "lip": 6.0, "ink": 5.0, "seed": 7, "shine": false}); Glyphs.draw(ci, "seed", Vector2(q.x + 26, q.y - 3), 32, UI.CREAM, 3); UI.text(ci, Vector2(q.x + 48, q.y - 3), n, 26, UI.INK, 0, UI.black)
	if page == "" and not _slot.is_empty(): _draw_slot(ci)
	if _note_t > 0.0 and _note != "":
		var w := UI.width(_note, 26) + 110; var c := Vector2(1280, 1012)
		UI.plate(ci, Rect2(c.x - w * 0.5, c.y - 34, w, 66), UI.CREAM, {"r": 18, "lip": 8.0, "seed": 4, "inset": UI.RED, "inset_gap": 6.0, "shine": false}); Glyphs.draw(ci, "warn", Vector2(c.x - w * 0.5 + 42, c.y - 5), 40, UI.RED, 4); UI.text(ci, Vector2(c.x + 24, c.y - 4), _note, 26, UI.INK, 1)
	UI.text(ci, stage.get_transform().affine_inverse() * (root.size - Vector2(30, 26)), _version(), 20, UI.CREAM, 2, null, 4)

## The number and the day of this build, see tools/export.sh. Straight from the project there is no day.
static func _version() -> String:
	var day := str(ProjectSettings.get_setting("application/config/built", "")); return "v" + Net.version() + ("" if day == "" else "  ·  " + day)
