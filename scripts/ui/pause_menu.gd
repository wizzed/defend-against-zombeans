class_name PauseMenu extends UiScreen
var _menu: Control; var _settings: SettingsPanel; var _sure := false
## This run is saved on the way out, so leaving costs nothing.
var _keep := false
## What the right side shows: the list of steps, the cards taken, all keys, or who is here. A new player gets the keys first.
var _page := ""; var _tabs: Dictionary = {}; var _list_b: TinButton
const PAGES := {"crew": "Players", "list": "Checklist", "cards": "Your cards", "keys": "Keys"}
var _team: Control; var _who := ""; var _sure_of := 0
func _init() -> void: super(); shrink = air()
func _ready() -> void:
	dim = 0.7; stage.draw.connect(_draw_stage)
	_menu = Control.new(); _menu.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_menu, stage, Rect2(0, 0, 1920, 1080))
	var solo := Net.player_count() <= 1; var y := 400.0; var next := Net.name_of(Net.move.heir) if Net.move.can_hand_over() else ""
	var items := [["Keep going", UI.GREEN, close, "play"], ["Settings", UI.CREAM, _show_settings, "gear"]]
	_page = "keys" if Game.hud.guide.busy() else "crew" if Net.online else "list"
	# Coming back in the middle of a fight one has forgotten is no fun.
	if RunSave.fresh and solo and Game.siren and Game.siren.volume > 0: items.insert(1, ["Keep going, Siren off", UI.CREAM, func() -> void: close(); Net.send_cmd(&"siren", &"cmd_cut"), "horn"])
	# The only way to the Watch key for a pad, whose buttons are all taken.
	if Game.hud.idle and Game.hud.background.steady(): items.append(["Watch the village", UI.CREAM, func() -> void: close(); Game.hud.idle.watch.call_deferred(), "play"])
	if Net.is_host(): items.append(["Start over", UI.CREAM, _restart, "clock"])
	_keep = solo and RunSave.blocked() == ""
	if not solo and Net.is_host(): items.append(["All to the lobby", UI.CREAM, _lobby, "bean"])
	items.append(["Save and leave" if _keep else "Leave the run" if solo else "Leave the game", UI.RED, _leave, "left"])
	var step := minf(118.0, 572.0 / maxi(1, items.size() - 1))
	for i in items.size():
		var it: Array = items[i]; var b := TinButton.make(it[0], it[1], it[2], it[3], 36); b.tilt = [-0.8, 0.7, -0.5, 0.9, -0.6, 0.5, -0.7, 0.6][i]
		if next != "" and it[0] == "Leave the game": b.sub = "%s takes over" % next.left(16)
		UI.place(b, _menu, Rect2(250, y, 470, 96)); y += step; UI.slide(b, Vector2(-300, 0), 0.4, i * 0.04)
		if i == 0: focus(b)
	_team = Control.new(); _team.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_team, stage, Rect2(0, 0, 1920, 1080))
	Net.peers_changed.connect(_crew); _crew()
	var tabs := PAGES.keys().filter(func(k: String) -> bool: return k != "crew" or Net.online)
	for i in tabs.size():
		var k: String = tabs[i]; var b := TinButton.make(PAGES[k], UI.CREAM, _turn.bind(k), "", 27); UI.place(b, _menu, Rect2(1300 + (i - tabs.size() * 0.5) * 226.0 + 6.0, 118, 214, 62)); _tabs[k] = b
	_list_b = TinButton.make("", UI.CREAM_2, func() -> void: Settings.set_v("checklist", not Settings.get_v("checklist")); _mark(), "", 24)
	UI.place(_list_b, _menu, Rect2(1680, 766, 200, 58)); _mark()

# ---------------------------------------------------------------- who is here

## Everybody in the game, then those the host removed: [peer, name, color, person].
func _rows() -> Array:
	var out := []; var ids := Net.roster.keys(); ids.sort_custom(func(a: int, b: int) -> bool: return Net.roster[a].slot < Net.roster[b].slot)
	for id: int in ids: out.append([id, Net.roster[id].name, int(Net.roster[id].color), {}])
	for q in Net.removed(): out.append([0, q.name, 0, q])
	return out.slice(0, 5)
## The host's buttons. Built again whenever somebody comes or goes.
func _crew() -> void:
	var rows := _rows() if Net.online else []; var sig := str(rows.map(func(r: Array) -> Array: return r.slice(0, 2))) + str(_sure_of) + str(_settings != null) + _page
	if sig == _who: return
	_who = sig
	for c in _team.get_children(): c.queue_free()
	if not Net.online or not Net.is_host() or _settings or _page != "crew": return
	var dial := str(Net.lobby.get("dial", "all")); UI.place(TinButton.make("Dial: everyone" if dial == "all" else "Dial: only you", UI.CREAM_2, func() -> void: Net.set_dial("host" if dial == "all" else "all"); _who = ""; _crew(), "horn", 20), _team, Rect2(940, 738, 230, 52))
	UI.place(TinButton.make("Copy address", UI.CREAM_2, func() -> void: DisplayServer.clipboard_set(MainMenu.address()), "", 20), _team, Rect2(1186, 738, 200, 52))
	for i in rows.size():
		var id: int = rows[i][0]; var q: Dictionary = rows[i][3]; var at := Rect2(1410, 390 + i * 62, 200, 54)
		if not q.is_empty(): UI.place(TinButton.make("Let in", UI.GREEN, func() -> void: Net.let_in(q), "", 24), _team, at)
		elif id != 1: UI.place(TinButton.make("Kick" if _sure_of != id else "Really?", UI.RED if _sure_of != id else UI.GOLD, _kick.bind(id), "", 24), _team, at)
func _kick(id: int) -> void:
	if _sure_of != id: _sure_of = id; _crew(); return
	_sure_of = 0; Net.remove_player(id)
func _turn(k: String) -> void:
	if _settings: _show_settings()
	_page = k; Audio.ui(&"ui_slider"); _mark(); _crew()
func _mark() -> void:
	for k: String in _tabs: _tabs[k].color = UI.GOLD if k == _page and _settings == null else UI.CREAM
	_list_b.visible = _page == "list" and _settings == null; _list_b.text = "Turn it off" if Settings.get_v("checklist") else "Turn it on"
## Every card taken in this run, with what it does.
func _draw_cards(ci: RID) -> void:
	var r := Rect2(780, 196, 1100, 836); var list: Array = Game.boons.taken if Game.boons else []
	UI.plate(ci, r, UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.GOLD, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(r.get_center().x, 250), "Your cards" if list.is_empty() else "Your cards: %d" % list.size(), 44, UI.INK, 1, UI.black)
	var own: Array = Game.player.stats if Game.player else []; var told := PackedStringArray()
	for k in Boons.STATS.size(): if own.has(Boons.STATS[k][0]): told.append("%s %s" % [Boons.STATS[k][1], Boons.stat_words(k, Boons.stat_sum(own, Boons.STATS[k][0]))])
	if not told.is_empty(): var t := ",  ".join(told); UI.text(ci, Vector2(r.get_center().x, 290), t, HudAuto._fit(t, 20, 1010.0), UI.PLUM_3, 1)
	if list.is_empty(): UI.text(ci, r.get_center(), "None yet. You pick one every few levels.", 28, UI.PLUM_3, 1); return
	var rows := maxi(6, ceili(list.size() / 2.0)); var gap := 688.0 / rows
	for i in list.size():
		var id: String = list[i]; var g := Game.boons.grade(i); var c := Rect2(r.position.x + 44 + (i % 2) * 512, 312 + (i / 2) * gap, 500, gap - 10.0); var col: Color = BoonScreen.RARITY[Boons.by_id[id].rarity][1]; var d := minf(74.0, c.size.y - 22.0)
		UI.rr(ci, c, 18, UI.INK); UI.rr(ci, c.grow(-3.0), 15, col); UI.rr(ci, c.grow(-7.0), 12, UI.CREAM)
		BoonScreen.pin_at(ci, id, Vector2(c.position.x + 56, c.get_center().y), d, 0.0, g if g > 1 else 0)
		var x := c.position.x + 104.0; var w := c.size.x - 122.0; UI.text(ci, Vector2(x, c.position.y + 27), Boons.title(id, g), 25, UI.INK, 0, UI.black)
		var ts := 20; var lines := UI.rich_lines(Boons.text(id, g), ts, w); var most := maxi(1, int((c.size.y - 46.0) / 23.0))
		while lines.size() > most and ts > 15: ts -= 1; lines = UI.rich_lines(Boons.text(id, g), ts, w)
		for k in lines.size(): UI.text(ci, Vector2(x, c.position.y + 55 + k * (ts + 3.0)), lines[k], ts, UI.PLUM_3)
## Every key there is, as it is bound right now, or every button while a pad is in hand.
func _draw_keys(ci: RID) -> void:
	var list: Array = SettingsPanel.PAD_ACTIONS if Pad.active else SettingsPanel.ACTIONS; var r := Rect2(780, 196, 1100, 836)
	UI.plate(ci, r, UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.RED, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(r.get_center().x, 250), "All buttons" if Pad.active else "All keys", 44, UI.INK, 1, UI.black)
	if Pad.active: list = list.filter(func(a: Array) -> bool: return Settings.key_text(a[0]) != "" or a[0] in ["emote", "siren_cut"])
	var rows := ceili(list.size() / 2.0); var gap := minf(42.0, 690.0 / rows)
	for i in list.size():
		var a: String = list[i][0]; var at := Vector2(r.position.x + 196 + (i / rows) * 530, 306 + (i % rows) * gap); var k := Settings.key_text(a); var pre := ""
		if k == "" and Pad.active and a in ["emote", "siren_cut"]: k = Settings.key_text({"emote": "ping", "siren_cut": "siren_console"}[a]); pre = "Hold "
		if k == "": UI.text(ci, at, "None", 22, UI.PLUM_3, 2)
		else: var w := UI.keycap(ci, at, k, 33, 2); if pre != "": UI.text(ci, at - Vector2(w + 8, 0), pre.strip_edges(), 22, UI.PLUM_3, 2)
		UI.text(ci, at + Vector2(22, 0), list[i][1], 24, UI.INK)
func _show_settings() -> void:
	if _settings: _settings.queue_free(); _settings = null; _crew(); _mark(); return
	_settings = SettingsPanel.new(); UI.place(_settings, stage, Rect2(790, 200, 1080, 800)); UI.slide(_settings, Vector2(200, 0), 0.4); _crew(); _mark()
	Pad.nav.refocus()
func pad_default() -> Control: return _settings.pad_first() if _settings else _menu.get_child(0)
func pad_back() -> void:
	if _settings: Audio.ui(&"ui_close"); _show_settings(); Pad.nav.refocus()
	else: close()
func pad_tab(d: int) -> void: if _settings: _settings.pad_tab(d)
func pad_hints() -> String: return _settings.pad_hints() if _settings else super()
func _confirm(b: String, what: Callable) -> void:
	if GameState.kills < 50 or _sure: what.call(); return
	_sure = true
	for c in _menu.get_children(): if c is TinButton and c.text == b: c.text = "Really? Press again"; c.color = UI.GOLD
func _restart() -> void: _confirm("Start over", func(): RunFlow.retry(false))
func _lobby() -> void: _confirm("All to the lobby", func(): RunFlow.leave())
func _leave() -> void:
	if _keep: RunFlow.leave(); return
	_confirm("Leave the run" if Net.player_count() <= 1 else "Leave the game", func(): RunFlow.hand_over())
func _draw_stage() -> void:
	var ci := stage.get_canvas_item()
	UI.title(ci, Vector2(250, 250), ("READY?" if RunSave.fresh else "PAUSED") if not Net.online else "MENU", 118, UI.CREAM)
	UI.text(ci, Vector2(256, 334), "%s zombeans in %s" % [UI.commas(GameState.kills), GameState.clock(GameState.run_time, false)] if Net.player_count() <= 1 else "The horde does not wait for menus", 30, UI.GOLD, 0, UI.black, 5)
	if GameState.active(): UI.text(ci, Vector2(256, 367), RunSave.status(), 22, UI.CREAM, 0, null, 5)
	var me := "%s%s" % [Beans.title(Beans.now), ", weekly challenge" if Weekly.on() else ""] if Beans.now != "plain" or Weekly.on() else ""
	var ru := SeedTwist.rules(GameState.run_seed) if SeedTwist.on() else {}
	if me != "" or not ru.is_empty(): var ls := UI.rich_lines(".  ".join(PackedStringArray(([me] if me != "" else []) + ru.get("good", []) + ru.get("bad", []))) + ".", 21, 680.0); for i in ls.size(): UI.text(ci, Vector2(256, 176 - (ls.size() - 1 - i) * 28), ls[i], 21, UI.CREAM, 0, null, 5)
	if _settings: return
	match _page:
		"keys": _draw_keys(ci)
		"cards": _draw_cards(ci)
		"crew": _draw_recent(ci); _draw_crew(ci)
		_: _draw_recent(ci); RoadPage.draw(ci, Rect2(940, 220, 720, 610))

## The last few messages, for whoever was busy when they came by. The HUD keeps them: [text, color], newest last.
func _draw_recent(ci: RID) -> void:
	var low := Game.hud.auto.reports(); if low: Game.hud.auto.draw_report(ci)
	var log_: Variant = Game.hud.messages.get("recent") if Game.hud and Game.hud.messages else null
	if not log_ is Array or log_.is_empty(): return
	var y := 1000.0 if low else 940.0 if _page == "list" else 872.0; var gap := 26.0 if low else 36.0
	UI.text(ci, Vector2(940, y), "Recent", 26, UI.GOLD, 0, UI.black, 5); var last: Array = log_.slice(-3 if low else -4)
	for i in last.size(): UI.text(ci, Vector2(1060, y + i * gap), str(last[i][0]).left(64), 23, last[i][1], 0, null, 5)
## Would the others find the next host? See HostMove.
func _reach() -> bool: return Net.move.reach.get(Net.move.heir, true) if Net.is_host() else bool(Net.move.line.get("reach", true))
func _draw_crew(ci: RID) -> void:
	UI.plate(ci, Rect2(900, 270, 760, 560), UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.GREEN_2, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(1280, 336), "Players", 46, UI.INK, 1, UI.black)
	var rows := _rows()
	if not _reach() and rows.size() > 2: UI.text(ci, Vector2(1280, 370), "If the host leaves, only the next one can play on: the others cannot reach them.", 18, UI.RED_2, 1)
	for i in rows.size():
		var y := 416.0 + i * 62; var id: int = rows[i][0]; var r: Dictionary = Net.roster.get(id, {})
		Glyphs.draw(ci, "bean", Vector2(976, y), 50, PlayerController.HAND_COLORS[posmod(int(rows[i][2]), PlayerController.HAND_COLORS.size())] if id else UI.PLUM_3, 4)
		UI.text(ci, Vector2(1016, y), str(rows[i][1]).left(14), 29, UI.INK, 0, UI.black)
		UI.text(ci, Vector2(1390, y), "Removed" if id == 0 else "Host" if id == 1 else "Joining" if not r.get("in_run", false) else ("Next host" if _reach() else "Next, alone") if id == (Net.move.heir if Net.is_host() else int(Net.move.line.get("peer", 0))) else "", 22, UI.PLUM_3, 2)
func _process(dt: float) -> void: super(dt); stage.queue_redraw()
