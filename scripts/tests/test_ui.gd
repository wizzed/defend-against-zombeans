extends Node
## Interface logic in a real world: tools/gd.sh <box> --headless res://scripts/tests/test_ui.tscn -- --test
var fails := 0
func ok(c: bool, what: String) -> void:
	print("  ok   " if c else "  FAIL ", what)
	if not c: fails += 1
func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = down; Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame
func click(at: Vector2, down := true, up := true) -> void:
	for d in ([true] if down else []) + ([false] if up else []):
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
		await get_tree().process_frame

func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	Records._data().runs = {}; Records.set_flag(Guide.FLAG, false); Guide.asked = true
	ok(UI.commas(1000000) == "1,000,000" and UI.commas(-1234) == "-1,234" and UI.commas(7) == "7", "commas")
	for id: String in DB.buildings: if BuildBar.stats(DB.buildings[id]).is_empty(): ok(false, "stats for " + id)
	for n in preload("res://scripts/tests/view_ui_kit.gd").NAMES:
		for p in Glyphs._build(n): if Geometry2D.triangulate_polygon(p[0]).is_empty(): ok(false, "glyph %s has a broken polygon" % n)
	for r in [Rect2(0, 0, 0, 10), Rect2(0, 0, 0.001, 0.001), Rect2(3, 3, 18, 18), Rect2(0, 0, 400, 1)]:
		var t := UI.tin(r, 99.0, 1.0); ok(t.is_empty() or not Geometry2D.triangulate_polygon(t).is_empty(), "plate %s is drawable" % r)
	GameState.reset(5); GameState.goal = GameState.GOAL
	var w := GameWorld.new(); add_child(w); await wait(0.3)
	var h := Game.hud; var p := Game.player; var s := Game.siren
	ok(h != null and not h.any_open(), "HUD is up, nothing open")
	h.prompt("Hold E to travel"); ok(h.reticle.prompt_text == "Hold [interact] to travel", "prompt finds the key"); h.prompt("E  Armory"); ok(h.reticle.prompt_text == "[interact] Armory", "prompt finds a leading key")
	h.prompt("")
	# Siren
	h.open_siren(); await wait(0.7); ok(h.any_open() and p.ui_open, "siren opens and blocks play"); ok(not get_tree().paused, "siren does not pause")
	await key(KEY_RIGHT); await key(KEY_RIGHT); var con := h.screen as SirenConsole; ok(con._now() == 20 and s.volume == 0 and con.drafted(), "arrow keys turn the dial, and nobody hears it yet (%d, %d)" % [con._now(), s.volume])
	var o := con.stage.get_global_transform() * SirenConsole.DIAL
	var a := con._angle(60.0); await click(o + Vector2.from_angle(a) * 262.0 * con.stage.scale.x); await wait(0.1); ok(con._now() == 60, "click on the scale (%d)" % con._now())
	# Drag the knob a quarter turn back
	con._stage_input(_mb(SirenConsole.DIAL + Vector2(0, -150), true)); con._stage_input(_mm(SirenConsole.DIAL + Vector2.from_angle(-PI * 0.75) * 150.0)); con._stage_input(_mb(Vector2.ZERO, false))
	await wait(0.1); var turned := con._now(); ok(turned > 30 and turned < 60 and s.volume == 0, "drag turns the knob back (%d)" % turned)
	Economy.bank.usd = 5000; con._unlock.pressed.emit(); await wait(0.1); ok(s.unlocked == 2, "unlock button")
	con._plus[1].pressed.emit(); await wait(0.1); ok(con._shares()[1] == 10 and con._shares()[0] == 90 and s.mix[1] == 0, "mix +10")
	# The tubes are sliders, with a real mouse.
	var tube := func(share: float) -> Vector2: return con.stage.get_global_transform() * Vector2(SirenConsole.COL_X + SirenConsole.COL_W * 1.5 + 6.0, SirenConsole.TUBE_Y + (SirenConsole.TUBE_H - 34.0) * (1.0 - share))
	await click(tube.call(0.3), true, false); ok(con._shares()[1] == 30, "a click in the tube sets it (%s)" % con._shares())
	for f: float in [0.5, 0.72, 0.78]:
		var mv := InputEventMouseMotion.new(); mv.position = tube.call(f); mv.global_position = mv.position; mv.button_mask = MOUSE_BUTTON_MASK_LEFT; get_viewport().push_input(mv, true); await get_tree().process_frame
	await click(tube.call(0.78), false, true); ok(con._shares()[1] == 80 and con._shares()[0] == 20 and s.mix[1] == 0, "and it can be dragged (%s)" % con._shares())
	# One press for all of it, with the key or the mouse.
	await wait(0.1); ok(not con._set.disabled, "the big button is lit"); await key(KEY_ENTER); ok(s.volume == turned and s.mix[1] == 80 and not con.drafted(), "Enter sets dial and mix in one go (%d, %s)" % [s.volume, s.mix])
	await wait(1.6); ok(con._set.disabled, "and the button is quiet again"); await key(KEY_RIGHT); await wait(0.1); await click(con._set.get_global_rect().get_center()); ok(s.volume == turned + 10, "a click sets it as well (%d)" % s.volume)
	await key(KEY_ENTER); ok(s.volume == turned + 10, "Enter with nothing to set does nothing")
	con._up.pressed.emit(); await wait(0.1); ok(s.level == 2, "tower upgrade")
	var stood := s.volume; await key(KEY_RIGHT); await key(KEY_RIGHT)
	await key(KEY_ESCAPE); await wait(0.05); ok(not h.any_open() and not p.ui_open, "Esc closes the siren")
	ok(s.volume == stood and h.messages.recent.any(func(r: Array) -> bool: return r[0] == "Siren unchanged"), "what was not set is thrown away, and it says so")
	await wait(1.6); ok(h.guide.step == 1 and h.guide.now().get("t", "") == "Shoot the zombeans", "the first steps moved on to the shooting (%d, %s)" % [h.guide.step, h.guide.now().get("t", "")])
	# A slider follows the mouse with the button held, also outside its own row, and stops when it is let go.
	h.close_all(); h.open_pause(); await wait(0.2); var sp := SettingsPanel.new(); h.screen.add_child(sp); await wait(0.1); sp.show_tab(3); await wait(0.1)
	var sl: TinSlider = sp._into.get_children().filter(func(c: Node) -> bool: return c is TinSlider)[3]; var kept: float = Settings.get_v("music")
	var spot := func(f: float, dy := 0.0) -> Vector2: return sl.get_global_transform() * Vector2(sl._track().position.x + sl._track().size.x * f, sl.size.y * 0.5 + dy)
	await click(spot.call(0.2), true, false); ok(is_equal_approx(sl.value, 0.2), "press on a slider (%.2f)" % sl.value)
	for f in [0.35, 0.5, 0.7]:
		var mv := InputEventMouseMotion.new(); mv.position = spot.call(f, 60.0); mv.global_position = mv.position; mv.button_mask = MOUSE_BUTTON_MASK_LEFT; get_viewport().push_input(mv, true); await get_tree().process_frame
	ok(is_equal_approx(sl.value, 0.7) and is_equal_approx(float(Settings.get_v("music")), 0.7), "it can be dragged (%.2f)" % sl.value)
	await click(spot.call(0.7), false, true); var mv2 := InputEventMouseMotion.new(); mv2.position = spot.call(0.1); mv2.global_position = mv2.position; get_viewport().push_input(mv2, true); await get_tree().process_frame
	ok(is_equal_approx(sl.value, 0.7), "and let go"); Settings.set_v("music", kept); sp.queue_free(); h.close_all(); await wait(0.1)
	# Armory
	p.global_position = Game.build.of_kind("armory")[0].global_position + Vector3(0, 0.3, 4)
	h.open_armory(); await wait(0.2); var ar := h.screen as ArmoryScreen
	for c in ar._cards: if c.id == "pump": ar._select(c)
	ar._on_buy(); await wait(0.2); ok("pump" in p.weapons.owned, "armory buys a gun"); ok(ar._sel.equipped(), "and it is in hand")
	ar._show(1); ar._show(2); await wait(0.1); ok(ar._cards.size() == 15, "gear tab has 15 cards")
	for c in ar._cards: if c.id == "vest" and c.level == 1: ar._select(c)
	ar._on_buy(); await wait(0.2); ok(int(p.gear.vest) == 1, "armory buys gear")
	h.close_all(); await wait(0.05)
	# Build bar
	p.set_build_mode(true); await wait(0.05); ok(p.build_id != "", "build mode picks something"); ok(not h.any_open(), "build mode is not a screen")
	await key(KEY_5); ok(DB.building(p.build_id).cat == 5, "5 picks turrets"); var first := p.build_id; await key(KEY_5); ok(p.build_id != first and DB.building(p.build_id).cat == 5, "5 again walks the row")
	h.build_bar.select_id("gate"); ok(p.build_id == "gate" and h.build_bar.cat == 4, "select by id"); h.build_bar.step(-1); ok(p.build_id == "wood_wall", "wheel steps back")
	await key(KEY_ESCAPE); ok(not p.build_mode and not h.any_open(), "Esc leaves build mode first")
	var had: int = Game.build._counts.get("tesla", 0); Game.build._counts["tesla"] = 0; var p0: int = BuildBar.price("tesla").usd; Game.build._counts["tesla"] = 12; var p1: int = BuildBar.price("tesla").usd
	ok(p1 > p0 and p1 == int(Game.build.price("tesla").usd), "build bar shows the climbing price (%d, then %d)" % [p0, p1]); Game.build._counts["tesla"] = had
	ok(UI._amt(3_500_000) == "3.50M" and UI._amt(9_500) == "9,500", "long prices are shortened")
	h.open_siren(); Game.siren.ev_denied("Jammed"); ok((h.screen as SirenConsole)._why == "Jammed", "console shows why it refused"); h.close_all(); await wait(0.05)
	h.messages._queue.clear(); Game.bosses.boss_phase.emit(2); Game.bosses.part_broken.emit("KneeL"); await get_tree().process_frame
	ok((h.messages._queue.any(func(x: Dictionary) -> bool: return x.head == "ENRAGED") or h.messages._banner.get("head", "") == "ENRAGED") and h.messages._toasts.any(func(x: Dictionary) -> bool: return x.text == "Knee smashed"), "boss phase and broken part are announced")
	# Pause
	await key(KEY_ESCAPE); await wait(0.05); ok(h.screen_name == "pause" and get_tree().paused, "Esc pauses solo"); (h.screen as PauseMenu)._show_settings()
	for t in 4: (h.screen as PauseMenu)._settings.show_tab(t); await wait(0.03)
	await key(KEY_ESCAPE); await wait(0.05); ok(not get_tree().paused, "and unpauses")
	# Travel
	Game.build.place_free("relay", Vector3(0, 0, 40)); h.open_travel(Game.build.town_hall); await wait(0.1); (h.screen as TravelScreen).go(1); await wait(1.4); ok(p.global_position.distance_to(Vector3(0, 0, 40)) < 6.0 and not h.any_open(), "zip to the relay")
	# Achievement pin and breach feedback
	Platform.achievement_unlocked.emit("first_blood"); await wait(0.3); ok(h.badge._id == "first_blood" and h.badge.visible, "achievement pin shows")
	for id: String in Platform.achievements: if Glyphs._build(HudBadge.glyph(id)).is_empty(): ok(false, "no symbol for " + id)
	var hall := Game.build.town_hall; Game.build.breached.emit(hall); Game.build.struck.emit(hall, false); await wait(0.05); ok(h.radar._breach.has(hall.uid) and h.reticle._breach.size() > 0, "breach reaches radar and reticle")
	# End of run
	GameState.stats = {1: {"kills": 50.0, "siren": 2.0}} as Dictionary[int, Dictionary]; GameState.run_time = 100.0
	ok(Records.submit(Records.current()).is_empty(), "first record has no rival"); GameState.run_time = 90.0; ok(is_equal_approx(Records.submit(Records.current()).time, 100.0), "second meets the first"); GameState.run_time = 95.0; Records.submit(Records.current()); ok(is_equal_approx(Records.best(1, GameState.GOAL).time, 90.0), "slower run does not overwrite")
	GameState.set_phase(GameState.Phase.VICTORY); await wait(4.4); ok(h.screen_name == "summary", "victory card appears")
	await key(KEY_ESCAPE); ok(h.any_open(), "Esc does not dismiss the result")
	w.free(); await wait(0.1); ok(Game.hud == null, "HUD unregisters")
	# Second world, defeat path
	GameState.reset(6); w = GameWorld.new(); add_child(w); await wait(0.2); GameState.set_phase(GameState.Phase.DEFEAT); await wait(2.6); ok(Game.hud.screen_name == "defeat", "defeat card appears"); w.free()
	# Menu
	var m: MainMenu = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(m); await wait(0.2)
	for g in ["solo", "coop", "records", "badges", "settings", "credits"]: m.go(g); await wait(0.05); ok(m.page == g, "menu page " + g)
	m.go("solo"); await wait(0.1); var dice: Array = m._page.get_children().filter(func(c: Node) -> bool: return c is TinButton and c.tooltip_text == "Random world"); ok(dice.size() == 1, "the solo page has a dice")
	if dice.size() == 1: dice[0].pressed.emit(); var rolled := m.parse_seed(); dice[0].pressed.emit(); ok(rolled > 0 and m.parse_seed() > 0 and m.parse_seed() != rolled, "it rolls a new world each time (%d, %d)" % [rolled, m.parse_seed()])
	m._seed_edit.text = "#4821"; ok(m.parse_seed() == 4821, "numeric seed"); m._seed_edit.text = "tuesday"; ok(m.parse_seed() == m.parse_seed() and m.parse_seed() > 0, "word seed"); m._seed_edit.text = ""; ok(m.parse_seed() == 0, "empty seed is random")
	m.free()
	print("UI TEST ", "PASSED" if fails == 0 else "FAILED %d" % fails); get_tree().quit(fails)
func _mb(at: Vector2, down: bool) -> InputEventMouseButton: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; return e
func _mm(at: Vector2) -> InputEventMouseMotion: var e := InputEventMouseMotion.new(); e.position = at; return e
