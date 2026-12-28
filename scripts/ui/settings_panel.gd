class_name SettingsPanel extends Control
## Every option in Settings.values, on five tabs, plus key rebinding. Used by the main and pause menus.
const TABS := [["Game", "gear"], ["Controls", "keyboard"], ["Controller", "gamepad"], ["Sound", "horn"], ["Video", "screen"]]
const ACTIONS := [["move_forward", "Forward"], ["move_back", "Back"], ["move_left", "Left"], ["move_right", "Right"], ["sprint", "Sprint"], ["jump", "Jump"], ["dash", "Dash"], ["fire", "Fire / place"], ["alt_fire", "Aim / alt fire"], ["interact", "Interact"],
	["siren_console", "Siren console"], ["siren_cut", "Emergency stop"], ["build_mode", "Build mode"], ["watch", "Watch the village"], ["rotate_build", "Rotate building"], ["sell", "Sell building"], ["build_upgrade", "Upgrade (hold: line)"], ["build_fix", "Rebuild and repair"], ["build_move", "Move wall line"], ["build_undo", "Take back"], ["slot_1", "Slot 1"], ["slot_2", "Slot 2"], ["slot_3", "Slot 3"], ["slot_4", "Slot 4"], ["next_item", "Next item"], ["prev_item", "Previous item"],
	["gadget", "Throw gadget"], ["ping", "Ping"], ["emote", "Emote wheel (hold)"], ["chat", "Chat"], ["recall", "Recall to base (hold)"], ["scoreboard", "Scoreboard (hold)"], ["boons", "Boon cards (hold)"], ["view", "Switch view"], ["reload", "Restart after losing (hold)"], ["pause", "Pause"]]
const PAD_ACTIONS := [["fire", "Fire / place"], ["alt_fire", "Aim / alt fire"], ["jump", "Jump"], ["dash", "Dash / back out"], ["interact", "Interact"], ["next_item", "Next weapon"], ["prev_item", "Previous weapon"], ["slot_1", "Slot 1"], ["slot_2", "Slot 2"], ["slot_3", "Slot 3"], ["slot_4", "Gadget in hand"], ["gadget", "Throw gadget"], ["sprint", "Sprint"], ["siren_console", "Siren console"], ["siren_cut", "Emergency stop"],
	["build_mode", "Build mode"], ["build_prev", "Build: previous"], ["build_next", "Build: next"], ["tab_prev", "Build: last shelf"], ["tab_next", "Build: next shelf"], ["rotate_build", "Build: turn"], ["sell", "Build: sell (hold)"], ["build_undo", "Build: take back (tap)"], ["build_move", "Build: move line (hold)"], ["build_fix", "Build: fix (tap)"], ["build_upgrade", "Upgrade (hold: line)"], ["ping", "Ping (tap)"], ["emote", "Emote wheel"], ["scoreboard", "Scoreboard (hold)"], ["view", "Switch view"], ["reload", "Restart after losing (hold)"], ["pause", "Pause"]]
const FPS := [0, 30, 40, 45, 60, 90, 120, 144, 240]
var tab := 0
var _tabs: Array[TinButton] = []
var _body: Control
var _wait := ""; var _wait_b: TinButton
var _wait_pad := false; var _wait_t := 0.0
var _scroll: ScrollContainer
## Rows go here; the Controller tab scrolls, so it is not always the body.
var _into: Control

func _init() -> void: size = Vector2(1080, 800); mouse_filter = MOUSE_FILTER_PASS
func _ready() -> void:
	for i in TABS.size():
		var b := TinButton.make(TABS[i][0], UI.CREAM, func(): show_tab(i), TABS[i][1], 25); b.focus_mode = FOCUS_NONE; b.set_meta("pad_skip", true); UI.place(b, self, Rect2(36 + i * 203, 26, 195, 70)); _tabs.append(b)
	show_tab(0)
func _draw() -> void:
	UI.plate(get_canvas_item(), Rect2(0, 60, size.x, size.y - 60), UI.PLUM, {"r": 36, "lip": 14.0, "ink": 7.0, "inset": UI.PLUM_3, "inset_gap": 12.0, "wonk": 4.0, "seed": 17, "shine": false})
func show_tab(i: int) -> void:
	tab = i; _wait = ""
	for k in _tabs.size(): _tabs[k].color = UI.RED if k == i else UI.CREAM; _tabs[k].tilt = -1.2 if k == i else 0.0
	var keep := _scroll.scroll_vertical if is_instance_valid(_scroll) and _body and _body.get_meta("tab", -1) == i else 0
	if _body: _body.queue_free()
	_scroll = null
	_body = Control.new(); _body.mouse_filter = MOUSE_FILTER_PASS; UI.place(_body, self, Rect2(48, 124, size.x - 96, size.y - 170)); _body.set_meta("tab", i); _into = _body
	match i:
		0: _game()
		1: _controls()
		2: _controller()
		3: _sound()
		4: _video()
	if keep > 0 and _scroll: _scroll.set_deferred("scroll_vertical", keep)
var _row := 0
## Height of a row. The Game and Video tabs have more of them.
var _gap := 66.0
func _line(label: String, c: Control, hint := "") -> void:
	var y := _row * _gap; _row += 1
	var l := UI.label(label, 27); UI.place(l, _into, Rect2(12, y + 10, 460, 36))
	if hint != "":
		l.position.y = y + 1; var h := UI.label(hint, 19, UI.MUTE); UI.place(h, _into, Rect2(12, y + 33, 480, 26))
	UI.place(c, _into, Rect2(520, y + 1, (460 if _into == _body else 424) if not c is TinToggle else 150, 56))
func _slider(key: String, lo: float, hi: float, step: float, f: Callable) -> TinSlider:
	var s := TinSlider.new(); s.min_v = lo; s.max_v = hi; s.step = step; s.value = float(Settings.get_v(key)); s.fmt = f
	s.value_changed.connect(func(v: float) -> void: _put(key, v)); return s
func _toggle(key: String) -> TinToggle: return TinToggle.make(bool(Settings.get_v(key)), func(on: bool) -> void: _put(key, on))
func _put(key: String, v: Variant) -> void:
	Settings.set_v(key, v)
	if key in ["window_mode", "window_size", "vsync", "max_fps"]: DisplayOptions.apply(key.begins_with("window"))
	if DisplayOptions.PRESETS[0].has(key): Settings.set_v("auto_quality", false)  # Chosen by hand: the game keeps its hands off.
	if is_instance_valid(_quality) and DisplayOptions.PRESETS[0].has(key): _show_quality()
	if key in ["player_name", "hand_color"] and Net.has_method("update_me"): Net.update_me()
var _pct := func(v: float) -> String: return "%d%%" % roundi(v * 100)

func _head(text: String) -> void:
	UI.place(UI.label(text, 30, UI.GOLD, true), _into, Rect2(12, _row * _gap + 14, 460, 40)); _row += 1
func _game() -> void:
	_row = 0; _gap = 62.0; _into = _list(23 * _gap, 624)
	var e := LineEdit.new(); e.max_length = 20; e.text = str(Settings.get_v("player_name")); e.text_changed.connect(func(t: String) -> void: _put("player_name", t)); _line("Name", e, "Shown to your teammates")
	var p := TinPicker.make(["Bean", "Lime", "Clay", "Sky", "Plum", "Gold", "Rose", "Chalk"], int(Settings.get_v("hand_color")), func(i: int) -> void: _put("hand_color", i)); p.chips = PlayerController.HAND_COLORS; _line("Hand color", p)
	var b := TinPicker.make(["Red", "Gold", "Green", "Blue"], int(Settings.get_v("banner")) % 4, func(i: int) -> void: _put("banner", i)); b.chips = [UI.RED, UI.GOLD, UI.GREEN, UI.BLUE]; _line("Village banner", b)
	_line("Mouse sensitivity", _slider("sensitivity", 0.1, 3.0, 0.05, func(v: float) -> String: return "%.2f" % v))
	_line("Invert vertical look", _toggle("invert_y")); _line("Toggle aim", _toggle("toggle_aim"), "Right click switches instead of holding")
	_head("Comfort")
	_line("Flash strength", _slider("flash", 0.0, 1.0, 0.05, _pct), "Gunfire, lightning and big blasts")
	_line("Screen shake", _slider("shake", 0.0, 1.5, 0.05, _pct), "0% and both switches off: a still view")
	_line("Camera sway", _toggle("camera_bob"), "Walking, strafing and landing"); _line("Speed zoom", _toggle("speed_fov"), "The view widens when you run or dash")
	_line("HUD size", _slider("hud_scale", 0.8, 1.5, 0.05, _pct), "Counters, map and messages")
	_line("Colorblind zombean colors", _toggle("colorblind"), "Zombeans always differ by shape too")
	_head("Playing")
	_line("View", TinPicker.make(["Your own eyes", "From above"], int(Settings.get_v("top_view")), func(i: int) -> void: _put("top_view", i == 1)), "No headshots from above")
	_line("Damage numbers", _toggle("damage_numbers"), "What you hit"); _line("Turret damage numbers", _toggle("turret_numbers"), "What your turrets hit, in blue")
	_line("Checklist", _toggle("checklist"), "Easy steps at the top left"); _line("Hide network addresses", _toggle("hide_addresses"), "For streams and recordings")
	_line("Pause while shopping", _toggle("pause_shopping"), "Armory and Siren console, when you play alone")
	_line("Play with the window away", TinPicker.make(["Never", "Until the finale", "Always"], int(Settings.get_v("background_play")), func(i: int) -> void: _put("background_play", i)), "Only once every helper is at work")
	var g := TinButton.make("Show again", UI.CREAM, Callable(), "", 24)
	g.pressed.connect(func() -> void: Guide.again(); g.text = "On its way"; g.disabled = true)
	_line("Starter guide", g, "From the first step, with all the tips"); _gap = 66.0
func _sound() -> void:
	_row = 0
	_line("Everything", _slider("master", 0, 1, 0.05, _pct)); _line("Effects", _slider("sfx", 0, 1, 0.05, _pct))
	_line("Warnings", _slider("alerts", 0, 1, 0.05, _pct), "Breaches, giants, a horde close by"); _line("Music", _slider("music", 0, 1, 0.05, _pct))
	_line("Siren", _slider("siren_comfort", 0.0, 1.0, 0.05, _pct), "Lower is softer and duller, 0% is silent")
	_line("Bean voices", _slider("voice", 0, 1, 0.05, _pct), "Beans say their chat out loud, 0% is off")
	_line("Mono sound", _toggle("mono"), "The same in both ears")
	_line("Sound in the background", _toggle("sound_in_background"), "While another window is in front")
var _quality: TinPicker
func _show_quality() -> void:
	var q := DisplayOptions.preset()
	_quality.items = DisplayOptions.NAMES if q >= 0 else DisplayOptions.NAMES + ["Custom"]; _quality.index = q if q >= 0 else DisplayOptions.NAMES.size()
func _video() -> void:
	_row = 0; _gap = 62.0; _into = _list(14 * _gap, 624)
	_quality = TinPicker.make([], 0, func(i: int) -> void:
		if i < DisplayOptions.NAMES.size(): Settings.set_v("auto_quality", false); DisplayOptions.set_preset(i); show_tab.call_deferred(4))
	_show_quality(); _line("Quality", _quality, "Sets detail, shadows, render scale and glow")
	_line("Pick quality for me", _toggle("auto_quality"), "By your graphics chip, and lower if it struggles")
	_line("Window mode", TinPicker.make(["Window", "Borderless", "Fullscreen"], int(Settings.get_v("window_mode")), func(i: int) -> void: _put("window_mode", i)))
	var sizes := DisplayOptions.sizes()
	_line("Window size", TinPicker.make(sizes.map(func(v: Vector2i) -> String: return "%d x %d" % [v.x, v.y]), maxi(0, sizes.find(Settings.get_v("window_size"))), func(i: int) -> void: _put("window_size", sizes[i])), "Only when the mode is Window")
	_line("Vertical sync", _toggle("vsync"))
	_line("Frame limit", TinPicker.make(FPS.map(func(v: int) -> String: return "None" if v == 0 else str(v)), maxi(0, FPS.find(int(Settings.get_v("max_fps")))), func(i: int) -> void: _put("max_fps", FPS[i])))
	_line("Show FPS", _toggle("show_fps"), "Frames a second, at the top of the screen")
	_line("Field of view", _slider("fov", 65, 115, 1, func(v: float) -> String: return "%d" % roundi(v)))
	_line("Shadows", TinPicker.make(["Off", "Low", "Medium", "High"], int(Settings.get_v("shadows")), func(i: int) -> void: _put("shadows", i)))
	_line("Render scale", _slider("render_scale", 0.5, 1.5, 0.05, _pct), "Lower runs faster on small machines")
	_line("Detail", TinPicker.make(["Least", "Low", "Medium", "High"], int(Settings.get_v("detail")), func(i: int) -> void: _put("detail", i)), "Grass, ground and far things")
	_line("Steady frame rate", _toggle("steady"), "Fewer pixels for a moment when it gets busy")
	_line("Glow", _toggle("glow")); _line("Fog and haze", _toggle("fog")); _gap = 66.0
func _controls() -> void:
	var rows := ceili(ACTIONS.size() / 2.0); var g := _list(rows * 64.0); _into = g
	for i in ACTIONS.size():
		var col := i / rows; var y := (i % rows) * 64.0; var a: String = ACTIONS[i][0]
		UI.place(UI.label(ACTIONS[i][1], 24), g, Rect2(10 + col * 484, y + 12, 260, 34))
		var b := TinButton.make(Settings.code_text(Settings.key_codes(a)[0]), UI.CREAM, Callable(), "", 23); b.pressed.connect(func(): _listen(a, b)); UI.place(b, g, Rect2(260 + col * 484, y + 3, 196, 54))
	var rb := TinButton.make("Reset keys", UI.PLUM_3, func():
		Settings.custom_binds.clear()
		for a in Settings.BINDS: Settings.apply_bind(a)
		Settings.save(); Settings.changed.emit("binds"); show_tab(1), "", 25)
	UI.place(rb, _body, Rect2(724, 558, 240, 66)); UI.place(UI.label("Click a key, then press the new one. Esc cancels.", 22, UI.MUTE), _body, Rect2(12, 576, 700, 30))
func _list(h: float, tall := 540.0) -> Control:
	_scroll = ScrollContainer.new(); _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; UI.place(_scroll, _body, Rect2(0, 0, 984, tall))
	var g := Control.new(); g.custom_minimum_size = Vector2(950, h); g.mouse_filter = MOUSE_FILTER_PASS; _scroll.add_child(g)
	return g
func _controller() -> void:
	_row = 0; var rows := ceili(PAD_ACTIONS.size() / 2.0); var top := 7 * 66.0 + 60.0
	_into = _list(top + rows * 64.0)
	var plain := func(v: float) -> String: return "%.2f" % v
	_line("Turn speed", _slider("pad_sens_x", 0.2, 3.0, 0.05, plain)); _line("Look up and down speed", _slider("pad_sens_y", 0.2, 3.0, 0.05, plain))
	_line("Invert vertical look", _toggle("pad_invert_y")); _line("Stick deadzone", _slider("pad_deadzone", 0.02, 0.4, 0.01, _pct), "Raise it if the view drifts by itself")
	_line("Aim assist", TinPicker.make(["Off", "Light", "Strong"], clampi(int(Settings.get_v("aim_assist")), 0, 2), func(i: int) -> void: _put("aim_assist", i)), "Slows near a zombean, never at full stick"); _line("Rumble", _slider("rumble", 0.0, 1.0, 0.1, _pct))
	_line("Button pictures", TinPicker.make(["Automatic", "Xbox", "PlayStation", "Nintendo"], int(Settings.get_v("pad_icons")), func(i: int) -> void: _put("pad_icons", i); show_tab.call_deferred(2)))
	UI.place(UI.label("Buttons", 30, UI.GOLD, true), _into, Rect2(12, top - 48, 400, 40))
	for i in PAD_ACTIONS.size():
		var col := i / rows; var y := top + (i % rows) * 64.0; var a: String = PAD_ACTIONS[i][0]
		UI.place(UI.label(PAD_ACTIONS[i][1], 24), _into, Rect2(10 + col * 484, y + 12, 260, 34))
		var b := TinButton.make(_pad_name(a), UI.CREAM, Callable(), "", 23); b.pressed.connect(func(): _listen(a, b, true)); UI.place(b, _into, Rect2(260 + col * 484, y + 3, 196, 54))
	var rb := TinButton.make("Reset buttons", UI.PLUM_3, func():
		Settings.custom_pad.clear(); Settings.apply_all()
		Settings.save(); Settings.changed.emit("binds"); show_tab(2), "", 25)
	UI.place(rb, _body, Rect2(724, 558, 240, 66)); UI.place(UI.label("Pick a row, then press the new button. Wait to cancel.", 22, UI.MUTE), _body, Rect2(12, 576, 700, 30))
func _pad_name(a: String) -> String:
	var c := Settings.pad_codes(a)
	if c.is_empty(): return "Hold " + _pad_name({"emote": "ping", "siren_cut": "siren_console"}[a]) if a in ["emote", "siren_cut"] else "None"
	return PadGlyph.label(Settings.code_text(c[0]))
func _listen(a: String, b: TinButton, pad := false) -> void:
	if _wait_b and is_instance_valid(_wait_b) and _wait != "": _wait_b.text = _pad_name(_wait) if _wait_pad else Settings.code_text(Settings.key_codes(_wait)[0]); _wait_b.color = UI.CREAM
	_wait = a; _wait_b = b; _wait_pad = pad; _wait_t = 5.0; b.text = "Press..."; b.color = UI.GOLD
func _process(dt: float) -> void:
	if _wait == "": return
	_wait_t -= dt
	# Every button can be bound, so none is left to mean cancel. A key wait started from a pad ends the same way.
	if _wait_t <= 0.0 and (_wait_pad or Pad.active): _wait = ""; Audio.ui(&"ui_close"); show_tab(tab)

## First row of the open tab, for the controller highlight.
func pad_first() -> Control:
	for c in (_into if _into else _body).get_children(): if PadNav._takes(c): return c
	return null
func pad_tab(d: int) -> void:
	if _wait == "": Audio.ui(&"ui_click"); show_tab(posmod(tab + d, TABS.size())); Pad.nav.refocus()
func pad_hints() -> String: return "[LB] [RB] Page     [D-pad left] [D-pad right] Change     [A] Select     [B] Back" if _wait == "" else ("Press a button for this" if _wait_pad else "Press a key for this")

func _input_pad(e: InputEvent) -> void:
	var code := 0
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: _wait = ""; show_tab.call_deferred(2)
	elif e is InputEventJoypadButton and e.pressed: code = Settings.pad_button(e.button_index)
	elif e is InputEventJoypadMotion and e.axis >= JOY_AXIS_TRIGGER_LEFT and e.axis_value > 0.6: code = Settings.pad_axis(e.axis, 1.0)
	elif not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion): return
	get_viewport().set_input_as_handled()
	if code == 0: return
	var mine := Settings.pad_codes(_wait)
	# Swapping with a row that has no button would leave the game without a pause button.
	if mine.is_empty() and code in Settings.pad_codes("pause"): Audio.ui(&"ui_deny"); return
	# One button, one job, except where the two jobs never meet: building and fighting, or a tap and a hold.
	for o: String in Settings.PAD_BINDS:
		if o != _wait and code in Settings.pad_codes(o) and _pad_clash(o, _wait): Settings.rebind_pad(o, mine.slice(0, 1))
	Settings.rebind_pad(_wait, [code])
	_wait = ""; Audio.ui(&"ui_click"); show_tab.call_deferred(2)
static func _pad_clash(a: String, b: String) -> bool:
	for pair in [["reload", "interact"], ["ping", "emote"], ["sell", "build_undo"], ["rotate_build", "build_move"], ["build_fix", "build_upgrade"]]: if a in pair and b in pair: return false
	return not ((a in Settings.PAD_BUILD and b in Settings.PAD_FIGHT) or (b in Settings.PAD_BUILD and a in Settings.PAD_FIGHT))

func _input(e: InputEvent) -> void:
	if _wait == "" or not is_visible_in_tree(): return
	if _wait_pad: _input_pad(e); return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion: get_viewport().set_input_as_handled(); return
	var code := 0
	if e is InputEventKey and e.pressed: code = e.physical_keycode
	elif e is InputEventMouseButton and e.pressed: code = -e.button_index
	if code == 0: return
	get_viewport().set_input_as_handled()
	if code != KEY_ESCAPE:
		# One key, one job: whoever had it before swaps to our old key. Build mode shares keys with combat on purpose.
		var mine: Array = Settings.custom_binds.get(_wait, Settings.BINDS[_wait]); var build := ["rotate_build", "sell", "build_upgrade", "build_fix", "build_move", "build_undo"]
		for o in Settings.BINDS:
			var c: Array = Settings.custom_binds.get(o, Settings.BINDS[o])
			if o != _wait and code in c and ((o in build) == (_wait in build) or "siren_cut" in [o, _wait]): Settings.rebind(o, [mine[0]])
		Settings.rebind(_wait, [code])
	_wait = ""; Audio.ui(&"ui_click"); show_tab.call_deferred(1)
