extends PadDriver
## Settings, rebinding, typing, live prompts and the end screens by controller.
func _ready() -> void: outlive()
func run() -> void:
	await wait(1.0); var m := get_tree().current_scene; var menu: MainMenu = m.menu; pad_id = 2
	# Prompts follow the last device
	ok(Settings.key_text("interact") == "E" and Settings.key_text("fire") == "LMB", "keys while on keyboard")
	axis(JOY_AXIS_LEFT_X, 0.1); await frames(2); ok(not Pad.active, "a drifting stick is not a player"); axis(JOY_AXIS_LEFT_X, 0.0)
	await tap(JOY_BUTTON_DPAD_DOWN); ok(Pad.active and Pad.device == 2, "any pad works, not only the first"); ok(Settings.key_text("interact") == "X" and Settings.key_text("fire") == "RT", "buttons on a pad (%s, %s)" % [Settings.key_text("interact"), Settings.key_text("fire")])
	await key(KEY_F9); ok(not Pad.active and cur() == null and Settings.key_text("interact") == "E", "and back on the next key")
	for a: String in Settings.PAD_BINDS:
		for c: int in Settings.pad_codes(a): if not PadGlyph.known(Settings.code_text(c)): ok(false, "a drawing for %s (%s)" % [a, Settings.code_text(c)])
	# Boon cards open with the scoreboard button on a pad.
	for a: String in ["sell", "build_fix", "jump"]: ok(load("res://scripts/ui/settings_panel.gd")._pad_clash("siren_cut", a), "the emergency stop shares no button with " + a)
	for a: String in Settings.BINDS: if Settings.pad_codes(a).is_empty() and not a in ["slot_1", "slot_2", "slot_3", "emote", "chat", "recall", "siren_cut", "boons", "watch"]: ok(false, "a button for " + a)
	for g in ["pad_trigger", "pad_stick", "pad_click", "pad_cross", "pad_arm", "pad_start", "pad_back"]:
		for q in Glyphs._build(g): if Geometry2D.triangulate_polygon(q[0]).is_empty(): ok(false, "glyph %s has a broken polygon" % g)
	# Stick shaping
	ok(Pad.shape(Vector2(0.1, 0.05), 0.15) == Vector2.ZERO and is_equal_approx(Pad.shape(Vector2(0, 1), 0.15).y, 1.0), "deadzone and full tilt"); var half := Pad.shape(Vector2(0.5, 0), 0.15).x; ok(half > 0.1 and half < 0.4, "gentle in the middle (%.2f)" % half)
	# Settings
	await tap(JOY_BUTTON_DPAD_DOWN); ok(await walk(JOY_BUTTON_DPAD_DOWN, "Settings"), "to Settings"); await tap(JOY_BUTTON_A); await wait(0.6)
	var sp: SettingsPanel = menu._page.get_child(0); ok(cur() is LineEdit, "lands on the name field (%s)" % cur_text())
	await tap(JOY_BUTTON_A); await wait(0.4); ok(Pad.nav.typing(), "A opens the keyboard"); var was: String = Settings.get_v("player_name")
	for i in was.length(): await tap(JOY_BUTTON_X)
	ok(Settings.get_v("player_name") == "", "X erases"); var q0 := (cur() as TinButton).text; await tap(JOY_BUTTON_LEFT_STICK); await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_DPAD_RIGHT); await tap(JOY_BUTTON_LEFT_STICK); await tap(JOY_BUTTON_A)
	ok(q0 == "q" and Settings.get_v("player_name") == "Qw", "types into the field (%s)" % Settings.get_v("player_name")); await tap(JOY_BUTTON_B); await wait(0.1); ok(not Pad.nav.typing() and cur() is LineEdit and menu.page == "settings", "B leaves only the keyboard")
	Settings.set_v("player_name", was)
	await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_DOWN); ok(cur() is TinSlider, "down reaches a slider (%s)" % cur_text())
	var v: float = Settings.get_v("sensitivity"); await tap(JOY_BUTTON_DPAD_RIGHT); ok(Settings.get_v("sensitivity") > v, "right raises it"); button(JOY_BUTTON_DPAD_LEFT, true); await wait(1.0); button(JOY_BUTTON_DPAD_LEFT, false); await frames(3); ok(Settings.get_v("sensitivity") < v - 0.1, "holding left repeats (%.2f)" % Settings.get_v("sensitivity")); Settings.set_v("sensitivity", v)
	await tap(JOY_BUTTON_DPAD_DOWN); var inv: bool = Settings.get_v("invert_y"); await tap(JOY_BUTTON_A); ok(cur() is TinToggle and Settings.get_v("invert_y") != inv, "A flips a switch"); await tap(JOY_BUTTON_A)
	for t in 5: await tap(JOY_BUTTON_RIGHT_SHOULDER); ok(sp.tab == (t + 1) % 5 and cur() != null, "RB: page %d, %s picked" % [sp.tab, cur_text()])
	await tap(JOY_BUTTON_RIGHT_SHOULDER); await tap(JOY_BUTTON_RIGHT_SHOULDER); ok(sp.tab == 2 and cur() is TinSlider, "controller page")
	await tap(JOY_BUTTON_DPAD_RIGHT); ok(Settings.get_v("pad_sens_x") > 1.0, "turn speed"); Settings.set_v("pad_sens_x", 1.0)
	Settings.set_v("pad_deadzone", 0.3); ok(is_equal_approx(InputMap.action_get_deadzone("move_left"), 0.3), "deadzone reaches the walking stick"); Settings.set_v("pad_deadzone", 0.15)
	# Rebinding: jump (A) to R3, whose ping swaps to A
	for i in 9:
		if not cur() is TinButton: await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_DPAD_LEFT); ok(cur_text() == "RT", "down to the button list (%s)" % cur_text()); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_DOWN); ok(cur_text() == "A", "jump row"); ok(sp._scroll.scroll_vertical > 0, "the list scrolls along")
	await tap(JOY_BUTTON_A); ok(sp._wait == "jump", "waits for a button"); await tap(JOY_BUTTON_RIGHT_STICK); await wait(0.1)
	ok(Settings.pad_codes("jump") == [Settings.pad_button(JOY_BUTTON_RIGHT_STICK)] and Settings.pad_codes("ping") == [Settings.pad_button(JOY_BUTTON_A)], "takes it, and the two swap"); ok(cur_text() == "R3" and Settings.key_codes("jump") == [KEY_SPACE], "same row still picked, keyboard untouched (%s)" % cur_text())
	await tap(JOY_BUTTON_A); await trigger(JOY_AXIS_TRIGGER_LEFT); ok(Settings.pad_codes("jump") == [-209] and Settings.pad_codes("alt_fire") == [Settings.pad_button(JOY_BUTTON_RIGHT_STICK)], "triggers can be bound"); await tap(JOY_BUTTON_A); await wait(5.3); ok(sp._wait == "", "waiting cancels")
	var cf := ConfigFile.new(); cf.load(Settings.PATH); ok(cf.get_value("settings", "pad_binds", {}).has("jump") and cf.get_value("settings", "binds", {}).is_empty(), "saved beside the keys, not over them")
	ok(await walk(JOY_BUTTON_DPAD_DOWN, "Reset buttons", 20), "list ends at Reset (%s)" % cur_text()); await tap(JOY_BUTTON_A); await wait(0.1); ok(Settings.pad_codes("jump") == [-100], "reset")
	await tap(JOY_BUTTON_B); await wait(0.1); ok(menu.page == "" and cur_text() == "Settings", "B: back on the Settings button (%s)" % cur_text())
	# The other pages never trap or lose the highlight
	for g in ["coop", "records", "badges", "credits", "solo"]:
		menu.go(g); await wait(0.5); ok(cur() != null and cur().is_visible_in_tree(), "%s: %s" % [g, cur_text()])
		var seen := {cur(): true}
		for d: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT]: await tap(d); seen[cur()] = true
		ok(seen.size() > 1, "%s: moves about (%d places)" % [g, seen.size()]); await tap(JOY_BUTTON_B); if g == "badges": await tap(JOY_BUTTON_B)
		ok(menu.page == "", "%s: B leaves" % g)
	# Travel map and the result cards
	RunFlow.start(5, 10_000); await wait(1.6); var h := Game.hud; var p := Game.player
	Game.build.place_free("relay", Vector3(0, 0, 40)); Game.build.place_free("relay", Vector3(38, 0, 0)); h.open_travel(Game.build.town_hall); await wait(0.6); ok(cur() is PadSpot, "travel picks a flag")
	var tr := h.screen as TravelScreen; var way := "%d" % tr._hot; await tap(JOY_BUTTON_DPAD_DOWN); way += ", down %d" % tr._hot; ok(tr._hot >= 0 and way != "%d, down %d" % [tr._hot, tr._hot], "flag lights up (%s of %d)" % [way, tr._stops.size()]); var to: Vector3 = tr._stops[tr._hot].b.global_position; var here: bool = tr._stops[tr._hot].b == Game.build.town_hall
	await tap(JOY_BUTTON_A); await wait(1.4); ok(not here and p.global_position.distance_to(to) < 8.0, "A zips there")
	Game.build.place_free("portal", Vector3(-20, 0, 0)); p.teleport(Vector3(0, 0.3, 7.5)); await wait(0.4); ok(h.reticle.prompt_text == "Hold [interact] to travel", "at the hall one hold does it all (%s)" % h.reticle.prompt_text)
	await tap(JOY_BUTTON_X, 0.5); await wait(0.5); ok(h.screen_name == "travel", "map opens")
	for c in h.screen.find_children("*", "Control", true, false): if c is PadSpot and (h.screen as TravelScreen)._stops[c.get_meta("stop")].has("portal"): Pad.nav.focus(c)
	await tap(JOY_BUTTON_A); await wait(0.5); ok(not h.any_open() and p.global_position.distance_to(Vector3(-20, 0, 0)) < 8.0, "the portal is on the map (%s)" % p.global_position)
	for q: Building in Game.build.of_kind("portal"): q.powered = false
	Game.build._awake.clear()
	h.open_travel(Game.build.town_hall); await wait(0.4); ok((h.screen as TravelScreen)._stops.all(func(s: Dictionary) -> bool: return not s.has("portal")), "but not while it has no power"); h.close_all(); await wait(0.2)
	for q: Building in Game.build.of_kind("portal"): q.powered = true
	Game.build._awake.clear()
	GameState.set_phase(GameState.Phase.DEFEAT); await wait(2.9); ok(h.screen_name == "defeat" and cur_text() == "Try again", "defeat card (%s)" % cur_text()); await tap(JOY_BUTTON_B); ok(h.any_open(), "B does not dismiss it")
	await tap(JOY_BUTTON_X); await wait(0.4); ok(h.screen_name == "defeat", "a tap on X does not"); await tap(JOY_BUTTON_X, 1.0); await wait(1.5); ok(GameState.active() and not Game.hud.any_open(), "holding X restarts")
	GameState.set_phase(GameState.Phase.VICTORY); await wait(4.8); ok(Game.hud.screen_name == "summary" and cur_text() == "Go again", "victory card (%s)" % cur_text())
	ok(await walk(JOY_BUTTON_DPAD_RIGHT, "Title"), "right to Title"); await tap(JOY_BUTTON_A); await wait(1.0); ok(m.menu is MainMenu, "home")
	done("GAMEPAD MENUS")
