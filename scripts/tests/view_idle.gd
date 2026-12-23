extends PlayKit
## The hands-off comforts in a finished base: job list, Hype meter, idle camera and what brings the player back.
##   tools/gd.sh <box> res://scripts/tests/view_idle.tscn --resolution 1920x1080 -- --test --map=ring --out=C:/.../shots/idle_ring [--only=panel,meter,cam,boss,back]
## Without --out (or headless) it only checks.
const SIZES: Array[Vector2i] = [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(3440, 1440)]

func snap(n: String) -> void:
	if not Game.flag("out") or DisplayServer.get_name() == "headless": return
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); print("SHOT ", n)
func put(id: String, x: float, z: float, lv := 1, rot := 0) -> Building: return b.place_free(id, b.snap(Vector3(x, 0, z), id, rot), rot, lv)

## A late base on either map with everything but the Siren Keeper and the lit engine.
func base() -> void:
	await fresh(); p.virtual_input = false; rich(); Game.hud.guide.off = true; Game.hud.idle.wait = 1e9
	var guns: Array[String] = ["gatling", "tesla", "laser", "mortar", "frost", "artillery", "railsniper", "flamer"]; var f := 0.0
	if Terrain.canyon():
		for k in 4: put("relay", -12.0 + 24.0 * (k % 2), -38.0 - k * 23.0)
		await secs(0.5); f = b.front()
		for k in 22: put("titan_wall" if k % 7 != 3 else "gate", -42.0 + k * 4.0, f + 3.0, 2)
		for r in 4: for k in 10: put(guns[(k + r * 3) % 8], -40.0 + k * 8.8, f + 12.0 + r * 11.0, 3)
		put("dawn_engine", 0, f + 24.0, 4)
	else:
		for r: float in [44.0, 74.0]: for k in 6: put("citadel", sin(k * TAU / 6.0) * r, cos(k * TAU / 6.0) * r, 3)
		await secs(0.5); put("dawn_engine", 6, -72, 4)
		for r: float in [26.0, 40.0, 58.0, 82.0]:
			for k in int(TAU * r / 11.0): var a := k * 11.0 / r; if b.building_at(ground(sin(a) * r, cos(a) * r), 3.0) == null: put(guns[k % 8], sin(a) * r, cos(a) * r, 3)
		for k in 60: var a := TAU * k / 60.0; put("steel_wall", sin(a) * 94.0, cos(a) * 94.0, 3, posmod(roundi(a / (TAU / 8.0)), 8))
	for q: Array in [["scavenger_hub", -18], ["repair_bay", -8], ["auto_upgrader", 16]]: put(q[0], q[1], 16, 1)
	s.level = 6; s.unlocked = 5; s.mix = PackedInt32Array([30, 30, 20, 10, 10]); s.cmd_set_volume(500); Game.director.heard = 500.0
	p.teleport(ground(4, f + 34.0) if Terrain.canyon() else ground(4, -50)); p.bot_look(0, 0); GameState.kills = 412_000; Game.hud.messages._next = 99; GameState._next_ms = 99
	await secs(1.0)
func finish() -> void:
	for x: Building in b.of_kind("repair"): b._set_level(x, 2)
	put("siren_keeper", 24, 12); Net.broadcast(&"build", &"ev_upgraded", [b.of_kind("dawn")[0].uid, 5, 0])
	await secs(1.0)
func clear_news() -> void: Game.hud.messages._queue.clear(); Game.hud.messages._banner = {}; Game.hud.messages._toasts.clear()
func key(code: Key, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func mouse(down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()

## Nothing on the HUD touches anything else, at three sizes, fighting, building and with a pad.
func overlaps(when: String) -> void:
	var u := Game.hud
	for sz in SIZES:
		get_window().size = sz; await steps(6)
		for mode: String in ["fight", "build", "pad"]:
			Pad.use(mode == "pad"); p.set_build_mode(mode != "fight")
			if mode != "fight": p.select_building("steel_wall")
			await secs(0.6)
			var r := {"tally": Rect2(u.counter.global_position, Vector2(650, 192)), "clock": u.status.get_global_rect(), "front": u.front.get_global_rect(), "vitals": u.vitals.get_global_rect(), "radar": u.radar.get_global_rect(), "goal": Rect2(u.goal.global_position, Vector2(392, 74)), "inspect": u.inspect.get_global_rect()}
			if u.auto.visible: r.jobs = Rect2(u.auto.global_position + Vector2(u.auto.size.x - u.auto.plate_width(), 0), Vector2(u.auto.plate_width(), u.auto.list_height()))
			if u.hype.visible: r.hype = Rect2(u.hype.global_position, Vector2(392, HudHype.H))
			r.team = Rect2(u.team.global_position + Vector2(24, 8), Vector2(262, 202))
			for x in u._board.get_children():
				if x is HudDawn: r.dawn = Rect2((x as Control).global_position, Vector2(400, 58))
				if x is BuildOrders and mode != "fight": r.orders = (x as Control).get_global_rect()
			var bad: Array[String] = []; var names := r.keys()
			for i in names.size(): for j in range(i + 1, names.size()):
				var a: Rect2 = r[names[i]]; var c: Rect2 = r[names[j]]
				if (names[i] in ["jobs", "hype", "team"] or names[j] in ["jobs", "hype", "team"]) and a.intersects(c): bad.append("%s %s / %s %s" % [names[i], a, names[j], c])
			check(bad.is_empty(), "%s %s %s: nothing overlaps %s" % [when, sz, mode, bad])
			if mode != "pad" or sz.x == 1280: await snap("%s_%s_%d" % [when, mode, sz.x])
	Pad.use(false); p.set_build_mode(false); get_window().size = SIZES[1]; await secs(0.5)

## --real_focus, in a real window (not --headless): what happens when the player looks elsewhere.
##   tools/gd.sh <box> res://scripts/tests/view_idle.tscn --resolution 1920x1080 -- --test --real_focus
func tell(what: int) -> void: get_tree().notification(what)
func pad_off() -> void: Pad.use(true); Input.joy_connection_changed.emit(Pad.device, false); await secs(0.4)
func _focus() -> void:
	const OUT := NOTIFICATION_APPLICATION_FOCUS_OUT; const IN := NOTIFICATION_APPLICATION_FOCUS_IN
	await secs(1.0); check(not DisplayServer.screen_is_kept_on(), "title: the screen may sleep"); await base(); var u := Game.hud; var g := u.background
	check(not Game.auto.running() and DisplayServer.screen_is_kept_on(), "in a run it may not"); var full := Engine.max_fps
	tell(OUT); await secs(0.4); check(get_tree().paused and u.screen_name == "pause", "before all six run, losing the window pauses"); check(not DisplayServer.screen_is_kept_on(), "paused, the screen may sleep"); tell(IN); u.close_all(); await secs(0.4)
	await pad_off(); check(get_tree().paused, "and so does a pad that switches off"); u.close_all(); await secs(0.4)
	await finish(); await secs(2.0); check(Game.auto.running(), "all six jobs run"); var t := GameState.run_time; var k := GameState.kills
	tell(OUT); await secs(4.0); var fps := Engine.get_frames_per_second(); check(not get_tree().paused and GameState.run_time > t + 3.0 and GameState.kills > k, "now it plays on (%.1f s, %d kills)" % [GameState.run_time - t, GameState.kills - k])
	check(Engine.max_fps == Background.FPS and fps <= Background.FPS + 1.0, "at the low rate (%.0f fps)" % fps); check(DisplayServer.screen_is_kept_on(), "with the screen awake")
	mouse(true); await secs(0.3); mouse(false); check(g.away and p.input_blocked(), "input meant for another window is ignored")
	var shots := [0]; p.weapons.fired.connect(func(_id: String) -> void: shots[0] += 1)
	tell(IN); mouse(true); await secs(0.8); check(shots[0] == 0, "the click that brings it back does not shoot, even when held"); mouse(false); await secs(0.4); mouse(true); await secs(0.4); mouse(false); check(shots[0] > 0, "the next one does")
	await secs(1.5); check(Engine.max_fps == full and Engine.get_frames_per_second() > Background.FPS + 5.0, "full rate again (limit %d, %.0f fps)" % [Engine.max_fps, Engine.get_frames_per_second()])
	await pad_off(); check(not get_tree().paused and not Pad.active, "a pad that switches off does not pause"); clear_news(); Input.joy_connection_changed.emit(Pad.device, true); await secs(0.2)
	check(u.messages._toasts.any(func(x: Dictionary) -> bool: return x.text == "Controller is back"), "and is greeted when it returns")
	Settings.values.sound_in_background = false; tell(OUT); await secs(0.1); check(AudioServer.is_bus_mute(0), "sound setting off: silent in the background"); tell(IN); await secs(0.1); check(not AudioServer.is_bus_mute(0), "and back"); Settings.values.sound_in_background = true
	Settings.values.background_play = 0; tell(OUT); await secs(0.4); check(get_tree().paused and Engine.max_fps == full, "setting off: pauses as before"); tell(IN); u.close_all(); await secs(0.4)
	await pad_off(); check(get_tree().paused, "setting off: a lost pad pauses too"); Settings.values.background_play = 1; u.close_all(); await secs(0.4)
	tell(OUT); await secs(0.4); check(not get_tree().paused, "until the finale: plays on"); GameState.kills = GameState.goal - 1500; await secs(0.6); check(get_tree().paused and g.held and u.screen_name == "pause", "and holds just before The Colossus"); await snap("held"); tell(IN); GameState.kills = 500_000; u.close_all(); await secs(0.4); check(not g.held, "a look at it is enough"); u.open_pause(); await secs(0.4)
	(u.screen as PauseMenu)._show_settings(); await secs(1.0); await snap("settings_game"); u.close_all(); await secs(0.4)
	RunFlow.leave(); await secs(1.0); check(GameState.phase == GameState.Phase.MENU and not DisplayServer.screen_is_kept_on(), "back in the menu the screen may sleep")

func play() -> void:
	if Game.flag("real_focus"): await _focus(); return
	await base(); var u := Game.hud
	if want("panel"):
		check(u.auto.visible, "the list shows from act 3 on"); check(Game.auto.jobs().filter(func(j: Dictionary) -> bool: return j.on).size() == 3, "three of six jobs run"); clear_news(); await overlaps("list")
	if want("card"):
		p.select_building("steel_wall"); u.inspect.prices = {"usd": 99_900_000, "scr": 99_900, "cor": 99_900, "hrt": 9_900}
		for sz: Vector2i in [SIZES[0], SIZES[1]]: get_window().size = sz; await secs(0.6); await snap("inspect_%d" % sz.x)
		u.inspect.prices = {}; await secs(0.3); await snap("inspect_real"); p.set_build_mode(false)
		if Game.arg("only") == "card": return
	await finish(); check(Game.auto.running(), "all six jobs run"); await secs(3.0); await snap("banner"); await secs(4.0)
	if want("meter"):
		await secs(38.0); clear_news(); note("estimate '%s' (%.0f s), Hype %.2f" % [u.auto.eta, u.auto.left, Game.hype.value]); check(u.auto.eta != "", "says how long it takes"); check(u.auto.list_height() < 80.0, "the list is small"); await overlaps("meter")
	if want("bank"): await _bank()
	if want("ends"): await _cards()
	if want("watch"): await _watch_key()
	if want("cam"): await _cam()
	if want("back"): await _back()
	if want("boss"): await _boss()

## Bridges, wagons, guardians and towers near a point, measured here and not by the camera's own check.
var _solid: Array = []
func buried(at: Vector3, r := 2.0) -> String:
	if _solid.is_empty():
		var roots: Array = []; var w: Node = Game.terrain.scenery.get("wall")
		if w: roots = (w._spans + w.guardians).map(func(q: Dictionary) -> Node: return q.node)
		if Game.dread: roots += Game.dread.towers.map(func(q: Dictionary) -> Node: return q.node)
		for n: Node in roots: for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): if m.mesh and m.mesh.get_surface_count() > 0: _solid.append([m, m.mesh.generate_triangle_mesh()])
		_solid.append([null, null])
	for q: Array in _solid:
		if q[0] == null or not (q[0] as Node3D).is_visible_in_tree(): continue
		var inv := (q[0] as Node3D).global_transform.affine_inverse()
		for k in 40:
			var y := 1.0 - (k + 0.5) / 20.0; var s := sqrt(1.0 - y * y); var d := Vector3(cos(k * 2.4) * s, y, sin(k * 2.4) * s)
			if not (q[1] as TriangleMesh).intersect_segment(inv * at, inv * (at + d * r)).is_empty(): return str(q[0].name)
	return ""

## Every shot from both sides, planned and then walked. With the giant all along its road, the bridges falling as it passes.
## --blind switches the camera's own check off: then this has to fail.
func _sweep(ids: Array, road: Array) -> void:
	var c := Game.hud.idle; if c._tops.is_empty(): c._survey()
	if Game.flag("blind"): c._big.clear()
	var g: BigEnemy = Game.bosses.colossus if Game.bosses else null; var home := g.global_position if is_instance_valid(g) else Vector3.ZERO
	var w: Node = Game.terrain.scenery.get("wall"); var spans: Array = w._spans if w else []; var up := spans.map(func(q: Dictionary) -> bool: return q.node.visible)
	var keep := [c._path, c._look, c._len, c._y.duplicate()]; var fits := {}; var bad := []; var none := []; var slow := 0.0
	for z: float in road:
		var any := false
		if is_instance_valid(g) and ids.has("giant"):
			g.global_position = Vector3(home.x, Game.terrain.height_at(home.x, z), z)
			for q: Dictionary in spans: q.node.visible = float(q.z) > z + g.radius + 3.0
		for id: String in ids:
			for side: float in [1.0, -1.0]:
				var t0 := Time.get_ticks_usec(); var ok: bool = c._fits(id, side); slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
				if not ok: continue
				any = true; fits[id] = int(fits.get(id, 0)) + 1
				for i in c.SAMPLES + 1:
					var at: Vector3 = c._path.call(i / float(c.SAMPLES)); at = Terrain.hold(at, c.MARGIN); at.y = c._y[i]; var hit := buried(at)
					if hit != "": bad.append("%s %d at z %d in %s" % [id, side, z, hit]); break
		if not any: none.append(z)
	if is_instance_valid(g): g.global_position = home
	for k in spans.size(): spans[k].node.visible = up[k]
	c._path = keep[0]; c._look = keep[1]; c._len = keep[2]; c._y = keep[3]
	note("slowest check of one shot: %.1f ms" % slow); check(bad.is_empty(), "no planned path goes through a bridge, wagon or tower: %s" % str(bad.slice(0, 8))); check(none.is_empty(), "something always fits: %s, nothing at %s" % [fits, none])

func _cam() -> void:
	_sweep(["line", "sun", "charge", "village", "high"], [0.0])
	var u := Game.hud; var c := u.idle; clear_news(); c.wait = 2.0; c.still = 0.0; await secs(3.0); check(c.flying and p.away and not p.camera.current, "the camera took off (%s)" % c.shot)
	var seen := {}; var worst := INF; var rim := -INF; var hits := 0; var ball := SphereShape3D.new(); ball.radius = 0.8; var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 3
	for k in 1500:
		await secs(0.1)
		if not c.flying: check(false, "it stopped by itself after '%s'" % c.shot); break
		var at := c.cam.global_position; worst = minf(worst, at.y - c._roof(at)); rim = maxf(rim, Terrain.rim(at.x, at.z)); q.transform = Transform3D(Basis(), at)
		if not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or buried(at) != "": hits += 1
		if c._t > c._len * 0.45 and not seen.has(c.shot): seen[c.shot] = true; note("%s at %s" % [c.shot, at.round()]); await snap("cam_" + c.shot)
		if seen.size() >= 6: break
	check(seen.size() >= 4, "shots seen: %s" % str(seen.keys())); check(hits == 0 and worst > 0.5 and rim < -4.0, "never inside anything: %.1f m above the roofs, %.1f m from the cliffs, %d touches" % [worst, -rim, hits])
	c.stop(); await secs(0.3)

func _bank() -> void:
	var u := Game.hud; p.set_build_mode(true); await secs(3.0); clear_news(); await snap("list_full"); p.set_build_mode(false); u.open_pause(); await get_tree().create_timer(0.8, true).timeout; await snap("pause"); u.close_all(); await secs(0.3)
	Game.auto.treasury.feed = true; TreasuryScreen.open(); await secs(1.2); await snap("treasury"); check(u.screen_name == "treasury", "the Treasury opens"); u.close_all(); await secs(0.3)
	cmd(&"siren", &"cmd_cut"); await secs(4.0); clear_news(); await snap("waits"); check(Game.auto.waiting(), "after a cut the list says that the village waits"); s.cmd_set_volume(500); await secs(1.0)

func _watch_key() -> void:
	var u := Game.hud; var c := u.idle; c.wait = 1e9; await secs(1.0); key(KEY_L); key(KEY_L, false); await secs(1.5); check(c.flying and c.watching and p.away, "the Watch key flies at once (%s)" % c.shot); var was := c.shot
	var e := InputEventMouseMotion.new(); e.relative = Vector2(60, 3); Input.parse_input_event(e); Input.flush_buffered_events(); await secs(0.3); check(c.flying, "a bump of the mouse changes nothing")
	key(KEY_RIGHT); key(KEY_RIGHT, false); await secs(0.8); check(c.flying and c.shot != was, "right: next picture (%s)" % c.shot); await secs(3.0); await snap("watch"); key(KEY_LEFT); key(KEY_LEFT, false); await secs(0.8); check(c.flying, "left: the one before (%s, was %s)" % [c.shot, was])
	key(KEY_L); key(KEY_L, false); await secs(1.5); check(not c.flying and not p.away and u.counter.modulate.a > 0.95, "again: back, with everything on screen")
	# A pad has no button left for it: the pause menu.
	Pad.use(true); await secs(0.3); u.open_pause(); await get_tree().create_timer(0.8, true).timeout; await snap("pause_pad"); var hit: TinButton = null
	for x in (u.screen as PauseMenu)._menu.get_children(): if x is TinButton and x.text == "Watch the village": hit = x
	check(hit != null, "pad: the pause menu has it"); if hit == null: return
	for k in 8: if Pad.nav.cur != hit: await joy(JOY_BUTTON_DPAD_DOWN)
	check(Pad.nav.cur == hit, "pad: the D-pad gets there"); await joy(JOY_BUTTON_A); await get_tree().create_timer(1.6, true).timeout; check(c.flying and c.watching and u.screen_name == "", "pad: it flies (%s)" % c.shot); was = c.shot
	await joy(JOY_BUTTON_DPAD_RIGHT); await secs(0.8); check(c.flying and c.shot != was, "pad: next picture (%s)" % c.shot); await secs(2.0); await snap("watch_pad")
	await joy(JOY_BUTTON_B); await secs(1.5); check(not c.flying and not p.away, "pad: B comes back"); Pad.use(false)
func joy(k: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new(); e.device = maxi(Pad.device, 0); e.button_index = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events(); await get_tree().create_timer(0.1, true).timeout

func _back() -> void:
	var u := Game.hud; var c := u.idle
	for how: String in ["click", "key", "escape", "mouse", "pad"]:
		c.wait = 1.0; c.still = 0.0; await secs(1.6); if not check(c.flying, "%s: flying first" % how): continue
		var ammo: int = p.weapons.mag.get(p.weapons.current_id(), -1) if "mag" in p.weapons and p.weapons.get("mag") is Dictionary else -1; var shots := [0]; var count := func(_id: String) -> void: shots[0] += 1
		p.weapons.fired.connect(count); c.wait = 45.0
		match how:
			"click": mouse(true)
			"key": key(KEY_B)
			"escape": key(KEY_ESCAPE)
			"mouse": var e := InputEventMouseMotion.new(); e.relative = Vector2(12, 3); Input.parse_input_event(e); Input.flush_buffered_events()
			"pad": var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_X; e.pressed = true; Input.parse_input_event(e); Input.flush_buffered_events()
		await get_tree().process_frame; await get_tree().process_frame
		check(not c.flying and p.camera.current and not p.away, "%s: back at once" % how); await secs(0.6)
		check(shots[0] == 0 and not p.build_mode and not u.any_open(), "%s: and nothing else happened (%d shots, ammo %d)" % [how, shots[0], ammo])
		mouse(false); key(KEY_B, false); key(KEY_ESCAPE, false); var r := InputEventJoypadButton.new(); r.button_index = JOY_BUTTON_X; r.pressed = false; Input.parse_input_event(r); await secs(0.2)
		if how == "click": mouse(true); await secs(0.4); check(shots[0] > 0, "the next click shoots"); mouse(false)
		p.weapons.fired.disconnect(count); Pad.use(false)
	c.wait = 1.0; c.still = 0.0; p.set_build_mode(true); await secs(1.6); check(not c.flying, "not while building"); p.set_build_mode(false)
	u.open_siren(); await secs(1.6); check(not c.flying, "not in a menu"); u.close_all(); await secs(1.6); check(c.flying, "but afterwards"); u.open_pause(); await get_tree().process_frame; await get_tree().process_frame; check(not c.flying, "a menu ends it"); u.close_all()
	Game.auto._idle = 0.0; p.take_damage(1e5, &"hit"); await secs(1.6); check(p.downed and not c.flying, "not while down (down %s, hp %.0f, away %s, flying %s)" % [p.downed, p.hp, p.away, c.flying]); c.wait = 45.0; await secs(5.0)

func _boss() -> void:
	var c := Game.hud.idle; c.wait = 1.0; GameState.kills = GameState.goal - 1; await until(func() -> bool: return GameState.phase == GameState.Phase.BOSS, 20.0)
	await until(func() -> bool: return is_instance_valid(Game.bosses.colossus), 20.0); await secs(16.0); check(c.flying, "still flying when it comes (%s)" % c.shot); var seen := {}
	_sweep(["giant", "under"], range(-190, -49, 10) if Terrain.canyon() else [Game.bosses.colossus.global_position.z]); var inside := {}
	for k in 700:
		await secs(0.1); var hit := buried(c.cam.global_position) if c.flying else ""
		if hit != "": inside[c.shot + " in " + hit] = c.cam.global_position.round()
		if c._t > c._len * 0.4 and not seen.has(c.shot): seen[c.shot] = true; await snap("boss_" + c.shot)
		if k > 450 and seen.has("giant"): break
	check(inside.is_empty(), "never inside a bridge, wagon or tower while it films: %s" % inside)
	check(seen.has("giant"), "it films the giant: %s" % str(seen.keys()))
	Game.bosses.colossus.hp = 1.0; Game.bosses.colossus._pain = -1e12
	for k in 200:
		if Game.bosses.colossus == null or Game.bosses.colossus.dead: break
		h.damage(Game.bosses.colossus.horde_id, 1e5, 0, HordeManager.Src.PLAYER, 1); await secs(0.1)
	await until(func() -> bool: return Game.hud.screen_name == "summary", 40.0); await secs(3.0); await snap("summary"); check(Game.hud.screen_name == "summary", "and it was won: %s" % Records.how(Records.current()))

## The Keeper's line in the Siren console, and what the village did on the victory card.
func _cards() -> void:
	print("KEEPER ", SirenKeeper.line(Game.auto.work.now.get("keeper", [])), " running=", Game.auto.running())
	Game.hud._open(SirenConsole.new(), "siren"); await secs(1.0); await snap("console"); Game.hud.close_all(); await secs(0.3)
	var w := Game.auto.work.sum; w.coins = 8.4e6; w.loads = 900; w.mended = 214_000.0; w.rebuilt = 31; w.upgraded = 127; w.turns = 14
	GameState.stats[1] = {"kills": 21_430, "headshots": 3_120, "built": 214, "siren": 31, "looted": 900}
	Game.hud._open(SummaryScreen.new(), "summary"); await secs(3.0); await snap("card"); check(Game.auto.report().size() >= 3, "the village has something to report: %s" % [Game.auto.report().map(func(j: Dictionary) -> String: return j.text)])
