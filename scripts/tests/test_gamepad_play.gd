extends PadDriver
## How the controller feels in play: sticks, aim help, shared buttons, building from above, rumble.
func _ready() -> void: outlive()
func run() -> void:
	await wait(0.8); RunFlow.start(7, 10_000); await wait(1.6)
	var p := Game.player; var h := Game.horde; var hud := Game.hud
	p.teleport(Vector3(0, 0.3, -30)); p.yaw = 0.0; p.pitch = 0.0; await wait(0.2)
	# Walk and look
	var z := p.global_position.z; stick(false, Vector2(0, -1)); await wait(0.5); ok(p.global_position.z < z - 1.5 and Pad.active, "left stick walks (%.1f m)" % (z - p.global_position.z))
	ok(not p.sprinting, "without running"); await tap(JOY_BUTTON_LEFT_STICK); await wait(0.4); ok(p.sprinting, "one L3 click keeps running"); stick(false, Vector2.ZERO); await wait(0.2); stick(false, Vector2(0, -1)); await wait(0.2); ok(not p.sprinting, "until you stop"); stick(false, Vector2.ZERO)
	var y := p.yaw; stick(true, Vector2(0.4, 0)); await wait(0.4); var slow := absf(p.yaw - y); stick(true, Vector2.ZERO); await wait(0.2); y = p.yaw; stick(true, Vector2(1, 0)); await wait(0.4); var fast := absf(angle_difference(p.yaw, y)); stick(true, Vector2.ZERO)
	ok(slow > 0.02 and fast > slow * 5.0, "a curve, not a switch (%.2f, %.2f rad)" % [slow, fast]); await wait(0.1); y = p.yaw; stick(true, Vector2(0.1, 0.1)); await wait(0.3); ok(p.yaw == y, "deadzone holds still")
	stick(true, Vector2(0, -1)); await wait(0.2); stick(true, Vector2.ZERO); ok(p.pitch > 0.1, "up looks up"); Settings.set_v("pad_invert_y", true); var pp := p.pitch; stick(true, Vector2(0, -1)); await wait(0.2); stick(true, Vector2.ZERO); ok(p.pitch < pp, "and down when inverted"); Settings.set_v("pad_invert_y", false)
	# Aim assist
	p.teleport(Vector3(0, 0.3, -30)); await wait(0.2); var turned := []
	for on in [false, true]:
		Settings.set_v("aim_assist", on); h.clear(); var id := h.spawn(0, 0.0, -42.0); await frames(2); p.yaw = 0.0
		var to := h.pos_of(id) - p.eye_pos(); p.pitch = atan2(to.y, Vector2(to.x, to.z).length()); p.yaw = atan2(-to.x, -to.z); await get_tree().physics_frame; await get_tree().physics_frame
		y = p.yaw; stick(true, Vector2(0.6, 0)); await frames(6); turned.append(absf(angle_difference(y, p.yaw))); stick(true, Vector2.ZERO); await frames(2)
	ok(turned[1] < turned[0] * 0.75 and turned[1] > 0.0, "assist slows the turn on a target (%.3f, off %.3f)" % [turned[1], turned[0]])
	var full := []
	for how in [0, 1, 2]:
		Settings.set_v("aim_assist", how); h.clear(); var id := h.spawn(0, 0.0, -42.0); await frames(2); p.yaw = 0.0
		var to := h.pos_of(id) - p.eye_pos(); p.pitch = atan2(to.y, Vector2(to.x, to.z).length()); p.yaw = atan2(-to.x, -to.z); await frames(2)
		y = p.yaw; stick(true, Vector2(1, 0)); await frames(3); full.append(absf(angle_difference(y, p.yaw))); stick(true, Vector2.ZERO); await wait(0.2)
	ok(full[1] > full[0] * 0.95 and full[2] > full[0] * 0.95, "a full push is never slowed (%.3f, light %.3f, strong %.3f)" % full); Settings.set_v("aim_assist", 1)
	h.clear(); var small := h.spawn(0, 0.0, -40.0); var tall := h.spawn(3, 0.9, -42.0); h.hp[small] = 1e6; h.hp[tall] = 1e6; await frames(2); var aim_at := h.pos_of(small) - p.eye_pos(); p.pitch = atan2(aim_at.y, Vector2(aim_at.x, aim_at.z).length()); p.yaw = atan2(-aim_at.x, -aim_at.z); await frames(3)
	ok(p._as_id == tall, "between a Shambler and a Heavy it helps with the Heavy")
	h.clear(); var t := h.spawn(0, 0.55, -42.0); await frames(2); p.yaw = 0.0; p.pitch = -0.05; await frames(20); ok(is_zero_approx(p.yaw), "never aims by itself")
	stick(false, Vector2(-0.4, 0)); await frames(12); stick(false, Vector2.ZERO); ok(not h.alive(t) or p.yaw < -0.002, "leans after it while you move (%.4f)" % p.yaw); h.clear()
	# X: tap or hold
	p.teleport(Vector3(0, 0.3, -30)); p.weapons.give("carbine"); await wait(0.5); p.weapons.ammo["carbine"] = 3; button(JOY_BUTTON_X, true); await frames(3); ok(p.weapons.reloading > 0.0, "nothing near: X reloads on the press"); button(JOY_BUTTON_X, false); await wait(1.6)
	p.teleport(Game.build.of_kind("siren")[0].global_position + Vector3(0, 0.3, 5.5)); await wait(0.4); p.weapons.ammo["carbine"] = 3
	button(JOY_BUTTON_X, true); await frames(5); ok(p.weapons.reloading <= 0.0 and p.hold_progress > 0.0, "near the Siren the press waits, with a ring"); button(JOY_BUTTON_X, false); await frames(4); ok(p.weapons.reloading > 0.0 and not hud.any_open(), "let go early: reload"); await wait(1.6)
	button(JOY_BUTTON_X, true); await wait(0.55); ok(hud.screen_name == "siren", "held: console"); button(JOY_BUTTON_X, false); await wait(0.4); await tap(JOY_BUTTON_B); await wait(0.1); ok(not hud.any_open(), "closed again")
	p.weapons.equip(2, "pistol"); await wait(0.3); button(JOY_BUTTON_X, true); await frames(4); ok(hud.screen_name == "siren", "a gun that never reloads: the console opens on the press"); button(JOY_BUTTON_X, false); await wait(0.3); await tap(JOY_BUTTON_B); await wait(0.2); ok(not hud.any_open(), "and closes")
	# Weapons
	p.weapons.equip(2, "pistol"); p.weapons.give_gadget("frag"); await wait(0.3); var w0 := p.weapons.current; await tap(JOY_BUTTON_Y); ok(p.weapons.current != w0, "Y next weapon"); await tap(JOY_BUTTON_DPAD_LEFT); ok(p.weapons.current == w0, "D-pad left goes back")
	await tap(JOY_BUTTON_DPAD_RIGHT); ok(p.weapons.current == 4, "D-pad right takes the gadget"); var g0 := p.weapons.current_id(); await tap(JOY_BUTTON_DPAD_RIGHT); ok(p.weapons.current_id() != g0, "and again walks through them"); await tap(JOY_BUTTON_Y); await wait(0.3)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await wait(0.3); ok(p.weapons.aim > 0.9, "LT aims"); axis(JOY_AXIS_TRIGGER_LEFT, 0.0); await wait(0.3); await tap(JOY_BUTTON_LEFT_SHOULDER); ok(p.weapons.gadget_cd("frag") > 0.0, "LB throws")
	# Dash, scoreboard, ping
	p.teleport(Vector3(0, 0.3, -34)); p.yaw = 0.0; await wait(0.3); await tap(JOY_BUTTON_B); ok(p.dash_cd <= 0.0, "B alone does nothing without the boots"); p.set_gear("boots", 3); var dz := p.global_position; await tap(JOY_BUTTON_B); await wait(0.3); ok(p.dash_cd > 0.0 and p.global_position.distance_to(dz) > 2.0, "with them it dashes")
	button(JOY_BUTTON_BACK, true); await wait(0.4); ok(hud.scores.visible, "Back shows the crew"); await wait(0.8); ok(hud.guide.off, "held on, it skips the guide"); button(JOY_BUTTON_BACK, false)
	await tap(JOY_BUTTON_RIGHT_STICK); await wait(0.1); ok(get_tree().root.find_children("*", "PingMarker", true, false).size() == 1, "R3 pings"); await wait(0.5); await tap(JOY_BUTTON_RIGHT_STICK, 0.5); ok(get_tree().root.find_children("*", "PingMarker", true, false).size() == 1, "held, it emotes instead")
	# The wheel of faces: alone nobody sees it, so it is opened by hand here
	p.teleport(Vector3(0, 0.3, 16)); p.hp = p.max_hp; await wait(0.3); var yaw := p.yaw; button(JOY_BUTTON_RIGHT_STICK, true); await wait(0.1); EmoteWheel.open("ping"); await wait(0.3); stick(true, Vector2(0.95, 0.0)); await wait(0.2); ok(EmoteWheel.now.pick == 2, "the right stick points at a face (%d)" % EmoteWheel.now.pick); ok(is_equal_approx(p.yaw, yaw), "and does not turn the player")
	button(JOY_BUTTON_RIGHT_STICK, false); await wait(0.2); ok(not EmoteWheel.up(), "letting go sends it"); stick(true, Vector2.ZERO); await wait(0.2)
	EmoteWheel.open("ping"); await wait(0.3); ok(EmoteWheel.up() and EmoteWheel.now.latched, "let go with none picked: it stays"); dz = p.global_position; p.dash_cd = 0.0; await tap(JOY_BUTTON_B); await wait(0.2); ok(not EmoteWheel.up() and p.global_position.distance_to(dz) < 0.5, "B closes it and does not dash")
	# Rumble
	await wait(0.4); ok(Pad.motor == Vector2.ZERO, "still when nothing happens"); p.weapons.equip(1, "carbine"); await wait(0.3)
	var light := await _peak(func() -> void: p._rumble_shot("scrapsmg")); var heavy := await _peak(func() -> void: p._rumble_shot("sniper")); ok(light > 0.0 and heavy > light * 2.0, "a heavy gun kicks harder (%.2f, %.2f)" % [light, heavy])
	ok(await _peak(func() -> void: axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)) > 0.0, "RT is felt"); axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait(0.3)
	ok(await _peak(func() -> void: p.take_damage(20.0, &"hit")) > 0.2, "so is a hit"); ok(await _peak(func() -> void: Game.fx.explosion(p.global_position + Vector3(6, 0, 0), 6.0)) > 0.1, "an explosion"); ok(await _peak(func() -> void: Game.fx.shake(0.6, p.global_position + Vector3(20, 0, 0))) > 0.2, "a Colossus step")
	p.teleport(Vector3(11, 0.3, -2)); await wait(0.2); ok(await _peak(func() -> void: Game.siren.pulsed.emit(0.5)) > 0.05, "a Siren pulse")
	Settings.set_v("rumble", 0.0); ok(await _peak(func() -> void: Game.fx.shake(1.0)) == 0.0, "none when it is off"); Settings.set_v("rumble", 1.0)
	# Building from above
	p.hp = p.max_hp; Economy.bank.usd = 90000; p.teleport(Vector3(0, 0.3, -18)); p.yaw = 0.0; await wait(0.2)
	await tap(JOY_BUTTON_DPAD_UP); await wait(0.8); ok(p.build_mode and p.overhead, "D-pad up builds from above"); var c := p.cursor(); stick(true, Vector2(0.8, 0)); await wait(0.15); stick(true, Vector2.ZERO); ok(p.cursor().x > c.x + 20.0, "right stick moves the pointer")
	var o := p._over_pos; stick(false, Vector2(-1, 0)); await wait(0.2); stick(false, Vector2.ZERO); ok(p._over_pos.x < o.x - 1.0, "left stick moves the view"); hud.build_bar.select_id("watchtower")
	Game.horde.clear(); var n := Game.build.count("watchtower"); await trigger(JOY_AXIS_TRIGGER_RIGHT); await wait(0.2); ok(Game.build.count("watchtower") == n + 1, "RT places at the pointer (%s)" % hud.reticle.prompt_text)
	await tap(JOY_BUTTON_X); await wait(0.1); ok(Game.build.count("watchtower") == n, "tapping X takes the last one back"); await wait(0.3); await trigger(JOY_AXIS_TRIGGER_RIGHT); await wait(0.2); ok(Game.build.count("watchtower") == n + 1, "and RT builds it again"); await tap(JOY_BUTTON_X, 0.5); await wait(0.2); ok(Game.build.count("watchtower") == n, "holding X sells what you point at")
	await trigger(JOY_AXIS_TRIGGER_RIGHT); await wait(0.2); var tw: Building = Game.build.of_kind("turret").filter(func(q: Building) -> bool: return q.data.id == "watchtower")[-1]; hud.build_bar.select_id(""); await wait(0.1)
	await tap(JOY_BUTTON_A); await wait(0.2); ok(tw.level == 2, "tapping A upgrades the one you point at (level %d)" % tw.level)
	Game.horde.clear(); tw.hp = tw.max_hp() * 0.4; for q: Building in Game.build.buildings.values(): q.last_hurt = -1000.0
	await tap(JOY_BUTTON_LEFT_STICK); await wait(0.2); ok(tw.hp > tw.max_hp() * 0.4, "an L3 click fixes it (%.0f of %.0f)" % [tw.hp, tw.max_hp()])
	await tap(JOY_BUTTON_B); await wait(0.1); ok(not p.overhead and not p.build_mode, "B comes down and stops building")
	# Unplugged
	Input.joy_connection_changed.emit(0, false); await wait(0.1); ok(hud.screen_name == "pause" and get_tree().paused and not Pad.active, "pulling the plug pauses")
	await key(KEY_ESCAPE); ok(not hud.any_open(), "Esc still works")
	done("GAMEPAD PLAY")
func _peak(what: Callable) -> float:
	await wait(0.5); what.call(); var top := 0.0
	for i in 12: await get_tree().process_frame; top = maxf(top, Pad.motor.length())
	return top
