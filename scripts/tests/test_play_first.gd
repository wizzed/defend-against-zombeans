extends PlayKit
## A new player's first minutes, straight from the title.

func play() -> void:
	Records._data().runs = {}; Records.set_flag("guide_done", false)
	await secs(0.5)
	check(main.menu is MainMenu, "the game opens on the title")
	main.menu.go("solo"); await secs(0.3); press(main.menu, "Crank the Siren"); await secs(0.5)
	grab()
	var g: Guide = Game.hud.guide
	check(g.step == 0 and not g.off, "the guide starts at the first task")
	var arm := b.of_kind("armory")[0]; var side := (Basis(Vector3.UP, p.yaw).inverse() * (arm.position - hall().position)).x
	var word := func(k: int) -> String: return Guide.STEPS[k].ring if Guide.STEPS[k].has("ring") and not Terrain.canyon() else Guide.STEPS[k].d
	check(("right of" if side > 0.0 else "left of") in word.call(_step("gun")), "the guide points to the side the Armory is on")
	side = (Basis(Vector3.UP, p.yaw).inverse() * (b.of_kind("siren")[0].position - p.global_position)).x
	check(("your right" if side > 0.0 else "your left") in word.call(0), "and to the side the Siren is on")
	await secs(3.0); p.bot_press("siren_console"); await secs(0.5); check(Game.hud.screen_name == "siren", "F opens the console at the spawn")
	press(Game.hud.screen, "+10"); await secs(0.2); var t0 := GameState.run_time; check(s.volume == 10, "one press turns the dial to 10")
	Game.hud.close_all()
	await until(func() -> bool: return h.alive_count > 0, 20.0); check(GameState.run_time - t0 < 3.0, "somebody hears it at once")
	await until(func() -> bool: return not h.in_radius(Vector3.ZERO, 25.0, 1).is_empty(), 60.0); check(GameState.run_time - t0 < (40.0 if Terrain.canyon() else 20.0), "first zombie at the village %.0f s after the dial" % (GameState.run_time - t0))
	var last := -1; var at := {}
	for k in 295:
		await hunt(3.0)
		if not GameState.active(): break
		if g.step != last: last = g.step; at[last] = GameState.run_time; note("guide step %d: %s" % [g.step, Guide.STEPS[g.step].t if g.step < Guide.STEPS.size() else "done"])
		if k % 10 == 0: note("kills %d bank %s hp %.0f hall %.0f vol %d alive %d" % [GameState.kills, Economy.bank, p.hp, hall().hp, s.volume, h.alive_count])
		if not is_instance_valid(arm): note("the Armory fell"); arm = lay("armory", Vector3(-11, 0, -6), 0, 10.0)
		await _next(g, arm)
		# A new player spends what comes in on towers, all around.
		if String(Guide.STEPS[mini(g.step, Guide.STEPS.size() - 1)].id) in ["runner", "wall"] and Economy.bank.usd > 500 and b.count("watchtower") + b.count("gatling") < 12:
			lay("gatling" if Economy.bank.usd > 900 else "watchtower", Vector3(-24 + (b.buildings.size() * 14) % 50, 0, -24) if Terrain.canyon() else Vector3(0, 0, -16).rotated(Vector3.UP, (b.buildings.size() * 2.4)))
		if hall().ratio() < 0.6: for q in 5: cmd(&"build", &"cmd_repair", [1, 60.0])
		if g.off: at[99] = GameState.run_time; break
	# When the guide got to a step, or past it.
	var reached := func(id: String) -> float: return at.keys().filter(func(k: int) -> bool: return k >= _step(id)).map(func(k: int) -> float: return at[k]).reduce(func(a: float, c: float) -> float: return minf(a, c), 1e9)
	check(reached.call("hall") < 60.0, "five kills within a minute (%.0f s)" % reached.call("hall")); check(reached.call("loud") < 80.0, "the starting purse buys a Watchtower (%.0f s)" % reached.call("loud")); check(reached.call("mark") < 180.0, "first gun within three minutes (%.0f s)" % reached.call("mark"))
	check(reached.call("runner") < 330.0, "second horn within five and a half (%.0f s)" % reached.call("runner")); check(GameState.active(), "and the village stands"); check(g.off, "the guide ends within a quarter of an hour (step %d, %.0f s)" % [g.step, GameState.run_time])

static func _step(id: String) -> int: return Guide.STEPS.find_custom(func(t: Dictionary) -> bool: return t.id == id)

func _next(g: Guide, arm) -> void:
	match String(Guide.STEPS[g.step].id if g.step < Guide.STEPS.size() else ""):
		"tower":
			p.select_building("watchtower"); await secs(0.2)
			for a in 12:
				p.bot_look(a * TAU / 12.0, -0.35); await steps(4)
				if b.why_not("watchtower", b.snap(p.build_point(), "watchtower", 0), 0) == "": p.bot_press("fire"); await steps(8); break
			p.set_build_mode(false)
		"gun": if arm and Economy.can_afford(DB.weapon("revolvers").cost): await _shop(arm, func() -> void: p.weapons.buy("revolvers"))
		"mark": if arm and Economy.can_afford(DB.weapon("revolvers").upgrade_cost(1)): await _shop(arm, func() -> void: GadgetSystem.cmd(&"cmd_upgrade_weapon", ["revolvers"]))
		"runner":
			if Economy.can_afford(s.unlock_cost()): cmd(&"siren", &"cmd_unlock"); cmd(&"siren", &"cmd_shift_mix", [1, 10])
			elif s.volume < 20: cmd(&"siren", &"cmd_set_volume", [20])
		"wall": if Economy.can_afford(b.price("wood_wall")): lay("wood_wall", Vector3(-6 + b.of_kind("wall").size() * 4, 0, Terrain.FRONT + 2.0 if Terrain.canyon() else -22.0), 0, 6.0)
		"relay": if Economy.can_afford(b.price("relay")): lay("relay", Vector3(0, 0, Terrain.FRONT - 6.0 if Terrain.canyon() else -45.0))
		"more": if Economy.can_afford(b.price("watchtower")): lay("watchtower", Vector3(-9 + b.of_kind("turret").size() * 6, 0, Terrain.FRONT + 7.0) if Terrain.canyon() else Vector3(0, 0, -16).rotated(Vector3.UP, b.of_kind("turret").size() * 1.6))
		"loud": cmd(&"siren", &"cmd_set_volume", [30])
		"louder": if Economy.can_afford(s.upgrade_cost()): cmd(&"siren", &"cmd_upgrade")

func _shop(arm: Building, what: Callable) -> void:
	await walk(arm.global_position, 5.0); await secs(0.3); p.bot_press("interact"); await secs(0.3)
	if check(Game.hud.screen_name == "armory", "E opens the Armory"): what.call(); await secs(0.2); Game.hud.close_all()
	await walk(Vector3(0, 0, -13), 2.0)
