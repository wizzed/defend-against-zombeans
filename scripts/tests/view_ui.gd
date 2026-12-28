extends Node
## Captures every screen with believable fake data.
## --pad shows everything as a controller player sees it.
##   tools/gd.sh <box> res://scripts/tests/view_ui.tscn --resolution 1920x1080 -- --test --out=C:/.../shots/ui [--only=hud,siren] [--tag=720]
var world: GameWorld
var hud: HUD
var out := ""
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); out = Game.arg("out"); var only := Game.arg("only").split(",", false)
	_records(); if Game.flag("pad"): Pad.use(true)
	var shots := [["menu", _menu.bind("")], ["menu_solo", _menu.bind("solo")], ["menu_tip0", _goal_tips.bind(0)], ["menu_tip3", _goal_tips.bind(3)], ["menu_seed", _menu_seed], ["lobby_seed", _lobby_seed], ["menu_beans", _menu.bind("beans")], ["menu_weekly", _menu.bind("weekly")], ["menu_coop", _menu.bind("coop")], ["menu_lobby", _menu.bind("lobby")], ["menu_talents", _talents.bind(false)], ["menu_talents_grown", _talents.bind(true)], ["menu_records", _menu.bind("records")], ["menu_top", _menu_top], ["menu_badges", _badges], ["menu_settings", _menu.bind("settings")], ["menu_sound", _menu.bind("sound")], ["menu_controls", _menu.bind("controls")], ["menu_credits", _menu.bind("credits")], ["menu_controller", _menu.bind("controller")], ["menu_keyboard", _keyboard],
		["hud_start", _hud_start], ["wheel", _wheel], ["wheel_tap", _wheel.bind(true)], ["scores", _scores], ["carry", _carry], ["pause_busy", _pause_busy.bind("list")], ["pause_busy_crew", _pause_busy.bind("crew")], ["pause_busy_cards", _pause_busy.bind("cards")], ["pause_busy_keys", _pause_busy.bind("keys")], ["hud", _hud_mid], ["hud_fight", _hud_fight], ["build", _build], ["pick_hall", _pick.bind("town_hall")], ["pick_bay", _pick.bind("repair_bay")], ["pick_none", _pick.bind("")], ["build_over", _build_over], ["boss_ready", _boss_ready], ["siren_boss", _siren_boss], ["siren_boss_on", _siren_boss_on], ["siren_draft", _siren_draft], ["siren_first", _siren_first], ["siren_pad", _siren_pad], ["siren_low", _siren_low], ["bounty", _bounty.bind(74, 1.1)], ["bounty_low", _bounty.bind(8, 0.4)], ["pick_foot", _pick_foot], ["pick_over", _pick_over], ["place_foot", _place_foot], ["place_over", _place_over], ["sell_wrench", _sell_wrench], ["sell_build", _sell_build], ["build_rich", _build_rich], ["build_cards", _build_cards], ["build_pad", _build_pad], ["siren_rich", _siren_rich], ["inspect", _inspect], ["siren_start", _siren_start], ["siren", _siren], ["siren_jam", _siren_jam], ["armory_mine", _armory_mine], ["marks", _marks], ["orbital", _orbital], ["lift", _lift], ["armory", _armory.bind(0)], ["armory_gadgets", _armory.bind(1)], ["armory_gear", _armory.bind(2)], ["travel", _travel], ["boss", _boss], ["down", _down], ["down_quiet", _down_quiet], ["down_boss", _down_boss], ["down_team", _down_team], ["down_out", _down_out], ["chat", _chat], ["chat_write", _chat.bind(true)], ["chat_build", _chat_build], ["chat_lobby", _chat_lobby], ["chat_big", _chat_big], ["team", _team], ["badge", _badge], ["pause", _pause], ["pause_world", _pause_world], ["pause_settings", _pause_settings], ["summary", _summary], ["summary_coop", _summary_coop], ["defeat", _defeat], ["defeat_first", _defeat_first], ["defeat_tree", _defeat_tree]]
	for s in shots:
		if only.size() > 0 and not s[0] in only: continue
		await s[1].call()
		await get_tree().create_timer(1.3, true, false, true).timeout
		GameState._hist.clear() # The staged kill count is not a kill rate.
		if Game.flag("perf"): await _perf(s[0])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, s[0], Game.arg("tag")]); print("SHOT ", s[0], " fps=", Engine.get_frames_per_second())
		_clear()
		await get_tree().process_frame
	get_tree().quit()

## Frame time with and without the interface.
func _perf(n: String) -> void:
	var r := []
	for on in [true, false, true, false]:
		if hud: hud.root.visible = on; hud.root.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		for i in 10: await get_tree().process_frame
		var t := Time.get_ticks_usec()
		for i in 60: await get_tree().process_frame
		r.append((Time.get_ticks_usec() - t) / 60000.0)
	if hud: hud.root.visible = true; hud.root.process_mode = Node.PROCESS_MODE_INHERIT
	if hud and Game.flag("parts"):
		var base: float = minf(r[0], r[2])
		for c: Control in hud._board.get_children() + ([hud.screen] if hud.screen else []):
			c.visible = false; c.process_mode = Node.PROCESS_MODE_DISABLED
			for i in 5: await get_tree().process_frame
			var t := Time.get_ticks_usec()
			for i in 80: await get_tree().process_frame
			print("PERF    without ", c.get_script().get_global_name(), " saves %.2f ms" % (base - (Time.get_ticks_usec() - t) / 80000.0)); c.visible = true; c.process_mode = Node.PROCESS_MODE_INHERIT
	print("PERF %s with %.2f / %.2f ms, without %.2f / %.2f ms" % [n, r[0], r[2], r[1], r[3]])
func _records() -> void:
	Records._data().runs = {}; Records.set_flag(Guide.FLAG, false)
	var sp := []; for i in 6: sp.append({"kills": GameState.MINIBOSS_AT[i], "time": 1500.0 + i * 520})
	Records._d.runs["1p_1000000"] = {"time": 4712.4, "relax": 372.0, "kps": 1284.0, "volume": 640.0, "built": 214, "usd": 1843220, "seed": 48213, "splits": sp}
	Records._d.runs["1p_10000"] = {"time": 312.8, "relax": 41.0, "kps": 61.0, "volume": 120.0, "built": 18, "usd": 12220, "seed": 7, "splits": []}
	Records._d.runs["2p_1000000"] = {"time": 3511.2, "relax": 122.0, "kps": 1502.0, "volume": 700.0, "built": 340, "usd": 2843220, "seed": 991, "splits": []}

var _m: MainMenu
func _menu(page: String) -> void:
	# A made-up address (reserved for examples).
	if page == "lobby": Net.door.ip = "203.0.113.42"; Net.door.state = int(Game.arg("door", "0")); Net.online = false; Net.roster = {1: {"name": "Pim", "color": 1, "ready": true}, 7: {"name": "Gravy", "color": 3, "ready": true}, 9: {"name": "Professor Toast", "color": 6, "ready": false}} as Dictionary[int, Dictionary]
	_m = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(_m)
	await get_tree().create_timer(0.8).timeout
	_m.go("settings" if page in ["controls", "controller", "sound"] else page)
	if page == "sound": _m._page.get_child(0).show_tab(3)
	if page == "controller":
		_m._page.get_child(0).show_tab(2); await get_tree().process_frame
		for i in int(Game.arg("down", "0")): await get_tree().process_frame; Pad.nav.step(Vector2i.DOWN)
	if page == "controls": _m._page.get_child(0).show_tab(1)
	if page == "coop": _m.note("No answer. Check the address.")

func _menu_seed() -> void:
	await _menu("solo"); _m._seed_edit.text = Game.arg("world", "beans")
func _lobby_seed() -> void:
	await _menu("lobby"); Net.lobby.seed = 4242; _m.go("lobby", true)
func _keyboard() -> void:
	await _menu("coop"); await get_tree().create_timer(0.6).timeout; _m._addr.text = "192.168.1.2"; Pad.nav.focus(_m._addr); Pad.nav.press()
func _build_over() -> void:
	await _build(); Game.player._set_overhead(true); await get_tree().create_timer(0.5).timeout
func _clear() -> void:
	if Pad.nav.keys: Pad.nav.keys.free(); Pad.nav.keys = null
	if _m: _m.free(); _m = null; Net.roster.clear()
	if world: world.free(); world = null
	Net.online = false; Net.roster.clear()
	get_tree().paused = false

func _start() -> void:
	GameState.reset(7); GameState.goal = GameState.GOAL
	world = GameWorld.new(); add_child(world); hud = Game.hud
	GameState._next_ms = 99
	await get_tree().create_timer(0.3).timeout

func _hud_start() -> void:
	await _start(); hud.prompt("E  Siren console")
	await get_tree().create_timer(1.4).timeout

func _mid() -> void:
	await _start()
	GameState.kills = 412880; hud.counter.shown = 412880; hud.counter._last_kills = 412880; hud.messages._next = 99; hud.messages._queue.clear(); hud.messages._banner = {}
	GameState.run_time = 3127.4; GameState.relax_time = 372; GameState.peak_kps = 611; GameState.peak_volume = 288; GameState.buildings_built = 143; GameState.peak_guns = 34; GameState.boss_hand = 3.1; GameState.boss_n = 5
	Economy.bank = {"usd": 48213}; Economy.total_earned.usd = 843220
	for k in Economy.KEYS: hud.vitals._shown[k] = Economy.bank[k]
	var s := Game.siren; s.level = 3; s.unlocked = 4; s.volume = 240; s.relaxed = false; s.mix = PackedInt32Array([40, 30, 20, 10, 0]); s.overdrive_cd = 62.0
	var p := Game.player; p.gear = {"vest": 2, "boots": 2, "magnet": 1, "gloves": 1}; p.max_hp = 220; p.hp = 164
	for id in ["carbine", "magnum", "minigun", "pump"]: p.weapons.give(id)
	p.weapons.give_gadget("frag"); p.weapons.equip(1, "carbine"); p.weapons.ammo["carbine"] = 21
	for i in 14:
		var a := i * TAU / 14; Game.build.place_free("watchtower" if i % 3 else "gatling", Vector3(cos(a) * 21, 0, sin(a) * 21), 0, 1 + i % 3) if Game.build.has_method("place_free") else null
	if Game.build.has_method("place_free"): Game.build.place_free("relay", Vector3(0, 0, 40)); Game.build.place_free("relay", Vector3(48, 0, 22)); Game.build.place_free("citadel", Vector3(-46, 0, 38)); Game.build.place_free("barracks", Vector3(-14, 0, 14))
	for i in 700:
		var a := randf() * TAU; var r := randf_range(34, 90); Game.horde.spawn([0, 0, 0, 1, 1, 2, 3][randi() % 7], cos(a) * r, sin(a) * r)
	hud.guide.step = 6
	await get_tree().create_timer(0.8).timeout
	p.hp = 164
func _hud_mid() -> void: await _mid()
func _hud_fight() -> void:
	await _mid(); var p := Game.player; hud.guide.skip()
	Game.siren.overdrive = 31.0; Game.siren.overdrive_cd = 160.0; GameState.kps = 742; hud.counter._kps = 742; p.weapons.equip(3, "minigun")
	await get_tree().create_timer(0.7).timeout
	p.hp = 40; p.hurt.emit(24.0, p.global_position + Vector3(-9, 0, 3)); p.hurt.emit(12.0, p.global_position + Vector3(4, 0, -9)); hud.radar._breach[1] = 6.0
	hud.messages.callout([0, 2] as Array[int]); hud.toast("Not enough. Needs $480", UI.GOLD); hud.banner("400,000", "zombeans down", UI.GOLD, "skull"); Economy.earned.emit("usd", 1240)
	hud.reticle._hits.append({"t": -1.2, "k": true, "h": true, "n": 1, "c": false})
	hud.vitals._process(0.0); await get_tree().create_timer(0.1).timeout
## A tower ahead that is hit, one behind the back that is nearly gone.
func _marks() -> void:
	await _mid(); hud.guide.skip(); var p := Game.player; var f := p.aim_dir(); var made := []
	for d: Vector3 in [Vector3(f.x, 0, f.z).normalized() * 14.0, Vector3(-f.z, 0, f.x).normalized() * -16.0, Vector3(f.x, 0, f.z).normalized() * -14.0]:
		var t := Game.build.place_free("watchtower", Game.build.snap(p.global_position + d, "watchtower", 0)); if t: made.append(t)
	await get_tree().create_timer(0.3).timeout; Game.build._struck_at.clear()
	for t: Building in made: Game.build.damage(t.uid, t.max_hp() * (0.2 if t != made.back() else 0.85)); Game.build._struck_at.clear()
	await get_tree().create_timer(0.4).timeout; print("MARKS ", made.map(func(t: Building) -> String: return "%s %.2f" % [t.data.id, t.ratio()]), " ", hud.reticle._breach.map(func(x: Dictionary) -> String: return "%s %.2f %s" % [x.b.data.id, x.b.ratio(), Reticle._red(x)]))
## A tower in hand above the village.
func _lift() -> void:
	await _mid(); hud.guide.skip(); var p := Game.player; var t: Building = Game.build.of_kind("turret")[0]; p.select_building("watchtower"); await get_tree().create_timer(1.5).timeout
	p._over_pos = t.position; await get_tree().create_timer(0.3).timeout; p.set_cursor(p.camera.unproject_position(t.center())); await get_tree().create_timer(0.2).timeout
	p.bot_press("fire"); await get_tree().create_timer(0.3).timeout; p.set_cursor(p.camera.unproject_position(t.position + Vector3(9, 0, 4))); await get_tree().create_timer(0.6).timeout
## The sky falls into a crowd thirty metres ahead.
func _orbital() -> void:
	await _mid(); hud.guide.skip(); var p := Game.player; var f := p.aim_dir(); var at := p.global_position + Vector3(f.x, 0, f.z).normalized() * 32.0
	for k in 60: var i := Game.horde.spawn(k % 5, at.x + randf_range(-13, 13), at.z + randf_range(-9, 9)); Game.horde.rise[i] = 0.0; Game.horde.hp[i] = 1e9
	Game.turrets.orbital_strike(at); await get_tree().create_timer(1.2).timeout
func _build() -> void:
	await _mid(); hud.guide.skip(); Game.player.bot_look(0.6, -0.25); Game.player.set_build_mode(true); hud.build_bar.select_id("tesla")
## From above with a mouse: a building is selected, or nothing at all.
func _pick(id: String) -> void:
	await _mid(); hud.guide.skip(); var p := Game.player; p.virtual_input = false; var b := Game.build.town_hall if id != "repair_bay" else Game.build.place_free("repair_bay", Game.build.snap(Vector3(-9, 0, 14), "repair_bay", 0))
	p.set_build_mode(true); await get_tree().create_timer(1.0).timeout; p.build_id = ""; p.picked(); p._over_pos = b.position; p.set_cursor(Vector2(700, 420)); if id != "": p._choose(b)
	await get_tree().create_timer(1.0).timeout
func _inspect() -> void:
	await _mid(); hud.guide.skip(); Game.player.weapons.equip(4, "wrench"); var b := Game.build.town_hall; b.hp = b.max_hp() * 0.55
	hud.inspect._b = b; hud.inspect.set_meta("on", true); hud.inspect._t = 99.0; hud.prompt("E  Upgrade Town Hall")
func _tower() -> Building:
	hud.guide.skip(); var p := Game.player; var t := Game.build.place_free("watchtower", Game.build.snap(Vector3(-9, 0, 14), "watchtower", 0)); p.teleport(Vector3(-9, 0, 19)); await get_tree().create_timer(0.3).timeout
	var d := t.center() - p.eye_pos(); p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); return t
func _sell_wrench() -> void: await _mid(); await _tower(); Game.player.weapons.equip(4, "wrench"); await get_tree().create_timer(1.0).timeout
func _sell_build() -> void: await _mid(); await _tower(); Game.player.set_build_mode(true); hud.build_bar.select_id("tesla"); await get_tree().create_timer(1.0).timeout
func _boss_ready() -> void: await _mid(); hud.guide.skip(); GameState._next_ms = 4; GameState.kills = GameState.cap(); await get_tree().create_timer(0.8).timeout; print("WAITING ", GameState.waiting())
func _siren_boss() -> void: await _boss_ready(); hud.open_siren(); await get_tree().create_timer(0.8).timeout
func _siren_boss_on() -> void: await _siren_boss(); var c := hud.screen as SirenConsole; c._ring.mouse_entered.emit(); c._on = 1.0; c.set_process(false); c.queue_redraw(); c._face.queue_redraw(); await get_tree().create_timer(0.3).timeout
func _siren_draft() -> void: await _siren_rich(); var c := hud.screen as SirenConsole; c._dial_to(420); c._shift(2, 20); Game.siren.overdrive_cd = 0.0; c._pull()
func _siren_first() -> void: await _start(); hud.open_siren(); await get_tree().create_timer(0.3).timeout; (hud.screen as SirenConsole)._dial_to(10)
func _siren_pad() -> void: Pad.active = true; await _siren_draft(); Pad.active = true
func _siren_low() -> void: await _siren_rich(); Game.bosses.spawn_miniboss("hulk"); await get_tree().create_timer(1.0).timeout; (hud.screen as SirenConsole)._dial_to(0)
func _pick_foot() -> void: await _mid(); Game.player.virtual_input = false; Game.player.set_build_mode(true); hud.build_bar.select_cat(5); await get_tree().create_timer(0.9).timeout
func _pick_over() -> void: await _pick_foot(); Game.player._set_overhead(true); await get_tree().create_timer(0.9).timeout
func _place_foot() -> void: await _pick_foot(); Game.player.picked(); await get_tree().create_timer(0.9).timeout
func _place_over() -> void: await _pick_over(); Game.player.picked(); await get_tree().create_timer(0.9).timeout
func _menu_top() -> void:
	var was: Variant = Records._data().get("tops"); Records._d.tops = {}
	for q: Array in [[0.7, 12, 0.9, 4210.4], [0.45, 26, 0.7, 3820.0], [0.25, 45, 0.5, 3105.7], [0.1, 88, 0.2, 2890.2], [0.02, 160, 0.0, 2604.9]]:
		var k: Array = []; for t: float in [0.5, 0.25, 0.15, 0.08, 0.02]: k.append_array([roundi(1e6 * t * (1.0 - q[0])), roundi(1e6 * t * q[0])])
		var r := {"kinds": k, "guns": q[1], "boss": q[2], "time": q[3], "goal": 1_000_000, "continued": 0, "auto": 0.0, "idle": 0.0, "seed": 7, "date": "2026-12-24"}; r.score = int(RunScore.of(r).total); Records._list(Records.key(1, 1_000_000), r)
	await _menu("top"); await get_tree().create_timer(0.3).timeout; (func() -> void: Records._d.tops = was if was is Dictionary else {}).call_deferred()
func _bounty(n: int, left: float) -> void:
	await _mid(); await get_tree().create_timer(0.6).timeout; Game.boons.set_physics_process(false); Game.boons.streaks[1] = [n, left]; await get_tree().create_timer(0.5).timeout
func _siren_start() -> void: await _start(); hud.open_siren()
func _siren() -> void: await _mid(); Game.horde.met = PackedInt64Array([190000, 60000, 21000, 3000, 0]); Settings.values["show_fps"] = true; Game.siren.overdrive_cd = 0.0; hud.open_siren()
func _siren_jam() -> void:
	await _mid(); Game.siren.level = 6; Game.siren.unlocked = 5; Game.siren.volume = 640; Game.siren.mix = PackedInt32Array([10, 20, 20, 30, 20]); Game.siren.overdrive = 40.0; Game.siren.overdrive_cd = 170.0
	Game.horde.spawn(0, 5, 5); Game.horde.spawn(0, -6, 3); hud.open_siren()
func _armory_mine() -> void: await _armory(0); var a := hud.screen as ArmoryScreen; for c in a._cards: if c.id == Game.arg("gun", "carbine"): a._select(c)
func _armory(t: int) -> void: await _mid(); hud.open_armory(); (hud.screen as ArmoryScreen)._show(t)
func _travel() -> void: await _mid(); hud.open_travel(Game.build.town_hall)
func _boss() -> void:
	await _mid(); hud.guide.skip(); GameState.kills = 1000000; GameState.phase = GameState.Phase.BOSS
	var b := Colossus.new(); b.max_hp = 900000; b.hp = 560000; world.add_child(b); b.global_position = Vector3(0, 0, -96); Game.bosses.colossus = b; Game.horde.add_big(b)
	var c := BigEnemy.new(); c.max_hp = 40000; c.hp = 22000; world.add_child(c); c.global_position = Vector3(60, 0, -40); Game.horde.add_big(c)
	hud.banner("THE COLOSSUS", "One million woke it up", UI.RED, "horns")
func _down() -> void: await _mid(); hud.guide.skip(); Game.player.call("_go_down")
func _down_quiet() -> void: await _down(); Game.siren.volume = 0
func _down_boss() -> void: await _down(); Game.siren.volume = Game.siren.cap(); Game.bosses._calls.append({"t": 99.0}); Game.bosses.called = true
func _lines() -> void:
	Net.chats.clear(); for m in [[1, "Hey everyone"], [7, "I'll take the left side, somebody watch the portal"], [9, "ok"], [0, "Marmalade joined"], [9, "Who turned the Siren up to 240%??"], [1, "Not me"], [7, "It was me. Sorry! We need the coins for the big tower though"], [9, "Boss in 2 minutes, come home and repair the walls"]]: Net.ev_chat(m[0], m[1])
func _chat(write := false) -> void:
	await _team(); hud.scores.remove_meta("hold"); _lines(); await get_tree().create_timer(0.5).timeout
	if write: hud._open(ChatLine.new(), "chat"); await get_tree().create_timer(0.3).timeout; hud.chat.line.text = "On my way"
func _chat_big() -> void:
	Settings.set_v("hud_scale", 1.5); await _chat(); Net.roster[12] = {"name": "Marmalade", "color": 5, "in_run": false}; await get_tree().create_timer(1.0).timeout
func _wheel(tap := false) -> void:
	await _chat(); Input.action_press("emote"); EmoteWheel.open("emote"); EmoteWheel.now.latched = tap; await get_tree().process_frame; EmoteWheel.now.aim(Vector2.from_angle(-PI * 0.5 + TAU * (3 if tap else 1) / 7.0) * 100.0); await get_tree().create_timer(0.7).timeout
func _scores() -> void: await _chat(); hud.scores.set_meta("hold", true); await get_tree().create_timer(0.7).timeout
func _chat_build() -> void: await _chat(); Game.player.set_build_mode(true); hud.build_bar.select_id("tesla"); await get_tree().create_timer(1.0).timeout
func _chat_lobby() -> void: await _menu("lobby"); _lines()
func _down_out() -> void: await _down_team(); Game.player.pass_out()
func _down_team() -> void: await _team(); Game.player.call("_go_down"); hud.scores.set_meta("hold", false)
func _team() -> void:
	await _mid(); hud.guide.skip()
	Net.roster = {1: {"name": "Pim", "color": 1, "in_run": false}, 7: {"name": "Gravy", "color": 3, "in_run": false}, 9: {"name": "Professor Toast", "color": 6, "in_run": false}} as Dictionary[int, Dictionary]
	GameState.stats = {1: {"kills": 21430.0, "built": 214.0, "siren": 31.0, "headshots": 9120.0}, 7: {"kills": 45100.0, "looted": 40.0}, 9: {"kills": 8000.0, "looted": 9100.0, "built": 20.0, "revives": 4.0}} as Dictionary[int, Dictionary]
	Net.online = true; hud.scores.set_meta("hold", true); hud.team.visible = true
func _badge() -> void:
	await _mid(); hud.guide.skip(); Platform.achievement_unlocked.emit("no_relax"); await get_tree().create_timer(1.2).timeout
func _talents(grown: bool) -> void:
	Platform.local.garden = {"seeds": 260 if grown else 29, "planted": {"steady_hands": 5, "light_boots": 3, "thick_skin": 5, "itchy_finger": 4, "good_eye": 2, "drill": 5, "hearty_soup": 4, "tax_day": 2, "good_timber": 1} if grown else {}}
	await _menu("talents"); var page: TalentPage = _page_of(TalentPage)
	if grown and page:
		page.fly("gunner"); await get_tree().create_timer(0.9).timeout; get_viewport().warp_mouse(Vector2.ZERO); page.by["good_eye"].grab_focus()
func _page_of(kind: Variant) -> Node:
	for c in get_tree().root.find_children("*", "", true, false): if is_instance_of(c, kind): return c
	return null
func _badges() -> void:
	Platform.local.unlocked = {}
	for id in ["first_blood", "kills_1k", "kills_10k", "solo_win", "close_call"]: Platform.local.unlocked[id] = true
	_menu("badges")
## Late-run prices, seven figures long.
func _build_rich() -> void:
	await _build()
	for id: String in DB.buildings: Game.build._counts[id] = 45
	Economy.bank.usd = 48_213_000; hud.vitals._shown.usd = 48_213_000.0
func _build_pad() -> void:
	Pad.active = true; await _build(); Pad.active = true; hud.build_bar.select_id("wood_wall")
## Every building's card on one sheet, saved next to the other pictures. Says which texts had to shrink.
func _build_cards() -> void:
	await _build(); var ids: Array = []; var shots: Array[Image] = []; var bar: BuildBar = hud.build_bar
	for l: Array in bar._lists.values(): ids.append_array(l)
	for id: String in ids:
		bar.select_id(id); await get_tree().create_timer(0.35, true, false, true).timeout; await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image(); shots.append(im.get_region(Rect2i(560, 550, 550, 180)))
		if UI.width(DB.building(id).p("desc", ""), 20, UI.bold) > 584.0: print("LONG ", id)
	var sheet := Image.create(550 * 3, 180 * ceili(shots.size() / 3.0), false, shots[0].get_format())
	for i in shots.size(): sheet.blit_rect(shots[i], Rect2i(0, 0, 550, 180), Vector2i(i % 3 * 550, i / 3 * 180))
	sheet.save_png(out + "_cards_sheet.png")
func _siren_rich() -> void:
	await _mid(); Game.siren.level = 5; Game.siren.unlocked = 4; hud.open_siren(); await get_tree().create_timer(0.8).timeout
func _pause() -> void: await _mid(); hud.open_pause()
## Late in a run: helpers at work and long messages, on every page.
func _pause_busy(page: String) -> void:
	await _mid(); Game.siren.level = 5; hud.guide.off = true; hud.messages.recent = [["The horde learned from that: 42% tougher now", UI.RED], ["A boss is here: 450% is the loudest", UI.RED], ["The boss is gone: the Siren goes quiet", UI.GOLD]]
	Game.auto._on = 0b101111; await get_tree().create_timer(0.4).timeout; hud.open_pause(); (hud.screen as PauseMenu)._turn(page)
func _pause_settings() -> void: await _mid(); hud.open_pause(); (hud.screen as PauseMenu)._show_settings()
func _summary() -> void:
	await _mid(); Game.horde.kills_kind = PackedInt64Array([401200, 92100, 210400, 71300, 98600, 31200, 52400, 18100, 19500, 5200]); GameState.run_time = 4451.7; GameState.kills = 1000000; GameState.peak_kps = 1420; GameState.peak_volume = 640
	for i in 6: GameState.splits.append({"kills": GameState.MINIBOSS_AT[i], "time": 1440.0 + i * 495})
	GameState.stats = {1: {"kills": 21430.0, "built": 214.0, "siren": 31.0, "looted": 900.0}} as Dictionary[int, Dictionary]
	hud._open(SummaryScreen.new(), "summary"); await get_tree().create_timer(0.8).timeout
func _summary_coop() -> void:
	await _mid(); Game.horde.kills_kind = PackedInt64Array([401200, 92100, 210400, 71300, 98600, 31200, 52400, 18100, 19500, 5200]); GameState.run_time = 3601.7; GameState.kills = 1000000
	Net.roster = {1: {"name": "Pim", "color": 1, "in_run": false}, 7: {"name": "Gravy", "color": 3, "in_run": false}, 9: {"name": "Professor Toast", "color": 6, "in_run": false}} as Dictionary[int, Dictionary]
	GameState.stats = {1: {"kills": 21430.0, "built": 214.0, "siren": 31.0}, 7: {"kills": 45100.0, "looted": 40.0, "name": "Gravy"}, 9: {"kills": 8000.0, "looted": 9100.0, "built": 20.0, "name": "Professor Toast"}} as Dictionary[int, Dictionary]
	hud._open(SummaryScreen.new(), "summary"); await get_tree().create_timer(0.8).timeout
## The first game somebody loses, and the tree over the same card.
func _defeat_first() -> void:
	await _mid(); GameState.goal = 50_000; GameState.kills = 569; Game.boons.taken.clear(); Platform.local.garden = {"seeds": 4, "planted": {}, "given": {}, "shape": Talents.SHAPE}
	hud.tale.story = {"cause": "Hundreds of zombeans, mostly Shamblers,", "tip": "Too many at once: turn the Siren down before it is too late, or hit the emergency stop.", "side": "middle", "time": 342.0, "volume": 120, "loud": 120, "who": ""}; Talents.gained = 4; hud._open(DefeatScreen.new(), "defeat")
func _defeat_tree() -> void: await _defeat_first(); await get_tree().create_timer(0.8).timeout; (hud.screen as DefeatScreen)._grow()
func _defeat() -> void: await _mid(); hud.tale.story = {"cause": "Hundreds of zombeans, mostly Shamblers,", "tip": "Too many at once: turn the Siren down before it is too late, or hit the emergency stop.", "side": "middle", "time": 342.0, "volume": 120, "loud": 120, "who": ""}; Talents.gained = 1; hud._open(DefeatScreen.new(), "defeat")
## The tip below a run length, as if somebody pointed at it.
func _goal_tips(k: int) -> void:
	await _menu("solo"); var n := 0
	for c in find_children("*", "GoalCard", true, false) + get_tree().root.find_children("*", "GoalCard", true, false):
		if n == k: (c as Control).grab_focus(); break
		n += 1
func _pause_world() -> void:
	await _pause(); GameState.run_seed = Weekly.seed_of(4); Beans.now = "boomer"
## Out in the meadow with gold on the back.
func _carry() -> void:
	await _hud_mid(); var t := Game.terrain; var at: Vector3 = t.nodes[1].pos; Game.player.teleport(at + (Vector3(0, 0.4, 0) - at).normalized() * 3.0 + Vector3.UP * 0.5); await get_tree().create_timer(0.6).timeout
	Net.send_cmd(&"terrain", &"cmd_harvest", [1]); Game.objectives.carry(1, {"usd": 4600}, true); await get_tree().create_timer(1.6).timeout
