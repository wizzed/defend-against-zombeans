class_name PauseMenu extends UiScreen
var _menu: Control; var _settings: SettingsPanel; var _sure := false
## This run is saved on the way out, so leaving costs nothing.
var _keep := false
func _ready() -> void:
	dim = 0.7; stage.draw.connect(_draw_stage)
	_menu = Control.new(); _menu.mouse_filter = MOUSE_FILTER_IGNORE; UI.place(_menu, stage, Rect2(0, 0, 1920, 1080))
	var solo := Net.player_count() <= 1; var y := 400.0
	var items := [["Keep going", UI.GREEN, close, "play"], ["Settings", UI.CREAM, _show_settings, "gear"]]
	if Net.is_host(): items.append(["Start over", UI.CREAM, _restart, "clock"])
	_keep = RunSave.blocked() == ""
	items.append(["Save and leave" if _keep else "Leave the run" if solo or Net.is_host() else "Leave the game", UI.RED, _leave, "left"])
	for i in items.size():
		var it: Array = items[i]; var b := TinButton.make(it[0], it[1], it[2], it[3], 36); b.tilt = [-0.8, 0.7, -0.5, 0.9][i]
		UI.place(b, _menu, Rect2(250, y, 470, 96)); y += 118; UI.slide(b, Vector2(-300, 0), 0.4, i * 0.04)
		if i == 0: focus(b)
func _show_settings() -> void:
	if _settings: _settings.queue_free(); _settings = null; return
	_settings = SettingsPanel.new(); UI.place(_settings, stage, Rect2(790, 200, 1080, 800)); UI.slide(_settings, Vector2(200, 0), 0.4)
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
func _leave() -> void:
	if _keep: RunFlow.leave(); return
	_confirm("Leave the run" if Net.player_count() <= 1 or Net.is_host() else "Leave the game", func(): RunFlow.leave())
func _draw_stage() -> void:
	var ci := stage.get_canvas_item()
	UI.title(ci, Vector2(250, 250), ("READY?" if RunSave.fresh else "PAUSED") if Net.player_count() <= 1 else "MENU", 118, UI.CREAM)
	UI.text(ci, Vector2(256, 340), "%s zombies in %s" % [UI.commas(GameState.kills), GameState.clock(GameState.run_time, false)] if Net.player_count() <= 1 else "The horde does not wait for menus", 30, UI.GOLD, 0, UI.black, 5)
	if GameState.active(): UI.text(ci, Vector2(256, 376), RunSave.status(), 22, UI.CREAM, 0, null, 5)
	if _settings == null:
		# Something to read while the kettle boils: the state of the village.
		UI.plate(ci, Rect2(940, 270, 720, 560), UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.RED, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
		UI.text(ci, Vector2(1300, 336), "Village report", 46, UI.INK, 1, UI.black)
		var s := Game.siren; var rows := [["skull", "Best pace", "%s kills/s" % UI.commas(roundi(GameState.peak_kps))], ["horn", "Loudest siren", "%d%%" % roundi(GameState.peak_volume)], ["hammer", "Buildings raised", UI.commas(GameState.buildings_built)], ["usd", "Coins earned", "$" + UI.commas(int(Economy.total_earned.usd))], ["bean", "Time relaxing", GameState.clock(GameState.relax_time, false)], ["flag", "Seed", "#%d" % GameState.run_seed]]
		if s == null: rows.remove_at(1)
		for i in rows.size():
			var y := 412.0 + i * 64
			Glyphs.draw(ci, rows[i][0], Vector2(1024, y), 46, UI.RED if rows[i][0] != "usd" else UI.GOLD, 4); UI.text(ci, Vector2(1064, y), rows[i][1], 29, UI.PLUM_3); UI.text(ci, Vector2(1588, y), rows[i][2], 32, UI.INK, 2, UI.black)
func _process(dt: float) -> void: super(dt); stage.queue_redraw()
