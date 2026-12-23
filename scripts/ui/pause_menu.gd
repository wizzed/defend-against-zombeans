class_name PauseMenu extends UiScreen
var _menu: Control; var _settings: SettingsPanel; var _sure := false
## This run is saved on the way out, so leaving costs nothing.
var _keep := false
## The list of all keys instead of the report. A new player gets it first.
var _keys := false; var _keys_b: TinButton
var _team: Control; var _who := ""; var _sure_of := 0
func _ready() -> void:
	dim = 0.7; stage.draw.connect(_draw_stage)
	_menu = Control.new(); _menu.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_menu, stage, Rect2(0, 0, 1920, 1080))
	var solo := Net.player_count() <= 1; var y := 400.0; var next := Net.name_of(Net.move.heir) if Net.move.can_hand_over() else ""
	var items := [["Keep going", UI.GREEN, close, "play"], ["Settings", UI.CREAM, _show_settings, "gear"], ["Keys", UI.CREAM, _show_keys, "keyboard"]]
	_keys = Game.hud.guide.busy()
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
		if it[3] == "keyboard": _keys_b = b; b.text = "Report" if _keys else "Keys"
		if next != "" and it[0] == "Leave the game": b.sub = "%s takes over" % next.left(16)
		UI.place(b, _menu, Rect2(250, y, 470, 96)); y += step; UI.slide(b, Vector2(-300, 0), 0.4, i * 0.04)
		if i == 0: focus(b)
	_team = Control.new(); _team.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_team, stage, Rect2(0, 0, 1920, 1080))
	Net.peers_changed.connect(_crew); _crew()

# ---------------------------------------------------------------- who is here

## Everybody in the game, then those the host removed: [peer, name, color, person].
func _rows() -> Array:
	var out := []; var ids := Net.roster.keys(); ids.sort_custom(func(a: int, b: int) -> bool: return Net.roster[a].slot < Net.roster[b].slot)
	for id: int in ids: out.append([id, Net.roster[id].name, int(Net.roster[id].color), {}])
	for q in Net.removed(): out.append([0, q.name, 0, q])
	return out.slice(0, 5)
## The host's buttons. Built again whenever somebody comes or goes.
func _crew() -> void:
	var rows := _rows() if Net.online else []; var sig := str(rows.map(func(r: Array) -> Array: return r.slice(0, 2))) + str(_sure_of) + str(_settings != null) + str(_keys)
	if sig == _who: return
	_who = sig
	for c in _team.get_children(): c.queue_free()
	if not Net.online or not Net.is_host() or _settings or _keys: return
	var dial := str(Net.lobby.get("dial", "all")); UI.place(TinButton.make("Dial: everyone" if dial == "all" else "Dial: only you", UI.CREAM_2, func() -> void: Net.set_dial("host" if dial == "all" else "all"); _who = ""; _crew(), "horn", 20), _team, Rect2(940, 738, 230, 52))
	UI.place(TinButton.make("Copy address", UI.CREAM_2, func() -> void: DisplayServer.clipboard_set("%s:%d" % [MainMenu._my_ip(), Net.port()]), "", 20), _team, Rect2(1186, 738, 200, 52))
	for i in rows.size():
		var id: int = rows[i][0]; var q: Dictionary = rows[i][3]; var at := Rect2(1410, 390 + i * 62, 200, 54)
		if not q.is_empty(): UI.place(TinButton.make("Let in", UI.GREEN, func() -> void: Net.let_in(q), "", 24), _team, at)
		elif id != 1: UI.place(TinButton.make("Kick" if _sure_of != id else "Really?", UI.RED if _sure_of != id else UI.GOLD, _kick.bind(id), "", 24), _team, at)
func _kick(id: int) -> void:
	if _sure_of != id: _sure_of = id; _crew(); return
	_sure_of = 0; Net.remove_player(id)
func _show_keys() -> void:
	if _settings: _show_settings(); _keys = true
	else: _keys = not _keys
	_keys_b.text = "Report" if _keys else "Keys"; _crew()
## Every key there is, as it is bound right now, or every button while a pad is in hand.
func _draw_keys(ci: RID) -> void:
	var list: Array = SettingsPanel.PAD_ACTIONS if Pad.active else SettingsPanel.ACTIONS; var r := Rect2(780, 196, 1100, 836)
	UI.plate(ci, r, UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.RED, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(r.get_center().x, 250), "All buttons" if Pad.active else "All keys", 44, UI.INK, 1, UI.black)
	var rows := ceili(list.size() / 2.0); var gap := minf(42.0, 690.0 / rows)
	for i in list.size():
		var a: String = list[i][0]; var at := Vector2(r.position.x + 196 + (i / rows) * 530, 306 + (i % rows) * gap); var k := Settings.key_text(a); var pre := ""
		if k == "" and Pad.active and a in ["emote", "siren_cut"]: k = Settings.key_text({"emote": "ping", "siren_cut": "siren_console"}[a]); pre = "Hold "
		if k == "": UI.text(ci, at, "None", 22, UI.PLUM_3, 2)
		else: var w := UI.keycap(ci, at, k, 33, 2); if pre != "": UI.text(ci, at - Vector2(w + 8, 0), pre.strip_edges(), 22, UI.PLUM_3, 2)
		UI.text(ci, at + Vector2(22, 0), list[i][1], 24, UI.INK)
func _show_settings() -> void:
	if _settings: _settings.queue_free(); _settings = null; _crew(); return
	_settings = SettingsPanel.new(); UI.place(_settings, stage, Rect2(790, 200, 1080, 800)); UI.slide(_settings, Vector2(200, 0), 0.4); _crew()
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
	UI.text(ci, Vector2(256, 340), "%s zombeans in %s" % [UI.commas(GameState.kills), GameState.clock(GameState.run_time, false)] if Net.player_count() <= 1 else "The horde does not wait for menus", 30, UI.GOLD, 0, UI.black, 5)
	if GameState.active(): UI.text(ci, Vector2(256, 376), RunSave.status(), 22, UI.CREAM, 0, null, 5)
	if _settings == null and _keys: _draw_keys(ci); return
	if _settings == null: _draw_recent(ci)
	if _settings == null and Game.boons: BoonScreen.shelf(ci, Game.boons.taken, Vector2(1240, 140), 620, Time.get_ticks_msec() / 1000.0, UI.CREAM, stage.get_local_mouse_position(), 46)
	if _settings == null and Net.online: _draw_crew(ci)
	elif _settings == null and RunSave.fresh: _draw_next(ci)
	elif _settings == null:
		# Something to read while the kettle boils: the state of the village.
		UI.plate(ci, Rect2(940, 270, 720, 560), UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.RED, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
		UI.text(ci, Vector2(1300, 336), "Village report", 46, UI.INK, 1, UI.black)
		var s := Game.siren; var rows := [["skull", "Best pace", "%s kills/s" % UI.commas(roundi(GameState.peak_kps))], ["horn", "Loudest siren", "%d%%" % roundi(GameState.peak_volume)], ["hammer", "Buildings raised", UI.commas(GameState.buildings_built)], ["usd", "Coins earned", "$" + UI.commas(int(Economy.total_earned.usd))], ["bean", "Time relaxing", GameState.clock(GameState.relax_time, false)], ["flag", "World", GameState.seed_text()]]
		if s == null: rows.remove_at(1)
		for i in rows.size():
			var y := 412.0 + i * 64
			Glyphs.draw(ci, rows[i][0], Vector2(1024, y), 46, UI.RED if rows[i][0] != "usd" else UI.GOLD, 4); UI.text(ci, Vector2(1064, y), rows[i][1], 29, UI.PLUM_3); UI.text(ci, Vector2(1588, y), rows[i][2], 32, UI.INK, 2, UI.black)
## A saved run was just opened: what was I doing?
func _draw_next(ci: RID) -> void:
	UI.plate(ci, Rect2(940, 270, 720, 560), UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.GREEN_2, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(1300, 336), "Where you were", 46, UI.INK, 1, UI.black)
	var g := HudGoal.pick(); var rows := []
	if not g.is_empty(): rows.append([g.g, "Next", g.t]); if not g.cost.is_empty(): rows.append(["usd", "It costs", "$%s of $%s" % [Economy.short(minf(Economy.bank.usd, g.cost.get("usd", 0))), Economy.short(g.cost.get("usd", 0))]])
	rows.append(["skull", "Kills", "%s of %s" % [Economy.short(GameState.kills), Economy.short(GameState.goal)]])
	if Game.siren: rows.append(["horn", "Siren", "Level %d at %d%%" % [Game.siren.level, Game.siren.volume]])
	if Game.auto: rows.append(["gear", "Jobs that run themselves", "%d of %d" % [Automation.JOBS.filter(func(j: StringName) -> bool: return Game.auto.on(j)).size(), Automation.JOBS.size()]])
	if Game.build:
		var sun := Game.build.of_kind("dawn"); rows.append(["star", "Dawn Engine", "Not built" if sun.is_empty() else "Lit" if sun[0].level >= DawnEngine.LIT else "Stage %d of %d" % [sun[0].level, DawnEngine.LIT]])
	for i in rows.size():
		var y := 412.0 + i * 64
		Glyphs.draw(ci, rows[i][0], Vector2(1024, y), 46, UI.RED if rows[i][0] != "usd" else UI.GOLD, 4); UI.text(ci, Vector2(1064, y), rows[i][1], 27, UI.PLUM_3); UI.text(ci, Vector2(1612, y), rows[i][2], 27, UI.INK, 2, UI.black)

## The last few messages, for whoever was busy when they came by. The HUD keeps them: [text, color], newest last.
func _draw_recent(ci: RID) -> void:
	var log_: Variant = Game.hud.messages.get("recent") if Game.hud and Game.hud.messages else null
	if not log_ is Array or log_.is_empty(): return
	var low := Game.hud.auto.reports(); var y := 1000.0 if low else 872.0; var gap := 29.0 if low else 36.0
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
