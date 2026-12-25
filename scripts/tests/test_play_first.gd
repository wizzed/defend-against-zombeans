extends PlayKit
## A new player's first minutes, straight from the title: does what the line at the top says, then what the next goal says.

func play() -> void:
	Guide.asked = true; Records._data().runs = {}; Records._data().furthest = {}; Guide.forget(); Records.set_flag("steps_again", false)
	await secs(0.5)
	check(main.menu is MainMenu, "the game opens on the title")
	main.menu.go("solo"); await secs(0.3); press(main.menu, "Crank the Siren"); await secs(0.5)
	grab()
	var g: Guide = Game.hud.guide
	check(g.step == 0 and not g.off, "the first steps start at the first one"); var arm := b.of_kind("armory")[0]
	await secs(3.0); p.bot_press("siren_console"); await secs(0.5); check(Game.hud.screen_name == "siren", "F opens the console at the spawn")
	press(Game.hud.screen, "+10"); await secs(0.2); press(Game.hud.screen, "Set it!"); await secs(0.2); var t0 := GameState.run_time; check(s.volume == 10, "one press turns the dial to 10")
	Game.hud.close_all()
	await until(func() -> bool: return h.alive_count > 0, 20.0); check(GameState.run_time - t0 < 3.0, "somebody hears it at once")
	await until(func() -> bool: return not h.in_radius(Vector3.ZERO, 25.0, 1).is_empty(), 60.0); check(GameState.run_time - t0 < (40.0 if Terrain.canyon() else 20.0), "first zombie at the village %.0f s after the dial" % (GameState.run_time - t0))
	var last := ""; var at := {}
	for k in 295:
		if g.now().get("t", "") == "Pick up the gold": await walk(g.now().at, 1.5, 3.0); await secs(0.5)
		else: await hunt(3.0)
		if not GameState.active(): break
		var id := g.id() if not g.off else "end"
		if id != last: last = id; at[id] = GameState.run_time; note("step %s: %s" % [id, g.now().get("t", "")])
		if k % 10 == 0: note("kills %d bank %s hp %.0f hall %.0f vol %d alive %d" % [GameState.kills, Economy.bank, p.hp, hall().hp, s.volume, h.alive_count])
		if not is_instance_valid(arm): note("the Armory fell"); arm = lay("armory", Vector3(-11, 0, -6), 0, 10.0)
		if not g.off: await _next(g, arm)
		else:
			# The goal line asks for the second horn. What comes in after that goes into towers, all around.
			if s.unlocked < 2 and Economy.can_afford(s.unlock_cost()): cmd(&"siren", &"cmd_unlock"); cmd(&"siren", &"cmd_shift_mix", [1, 10]); await steps(3); at.runner = GameState.run_time; note("second horn")
			elif s.unlocked >= 2 and Economy.bank.usd > 200 and b.count("watchtower") + b.count("gatling") < 12: lay("gatling" if Economy.bank.usd > 900 else "watchtower", Vector3(-24 + (b.buildings.size() * 14) % 50, 0, -24) if Terrain.canyon() else Vector3(0, 0, -16).rotated(Vector3.UP, (b.buildings.size() * 2.4)))
		if hall().ratio() < 0.6: for q in 5: cmd(&"build", &"cmd_repair", [1, 60.0])
		if at.has("runner") and GameState.run_time > 420.0: break
	# When the steps got to one, or past it.
	var order: Array[String] = ["siren", "shoot", "turret", "gun", "loud", "end", "runner"]
	var reached := func(id: String) -> float: return at.keys().filter(func(k: String) -> bool: return order.find(k) >= order.find(id)).map(func(k: String) -> float: return at[k]).reduce(func(a: float, c: float) -> float: return minf(a, c), 1e9)
	check(reached.call("turret") < 80.0, "ten kills in good time (%.0f s)" % reached.call("turret")); check(reached.call("gun") < 95.0, "the starting purse buys a Watchtower (%.0f s)" % reached.call("gun")); check(reached.call("loud") < 180.0, "first gun within three minutes (%.0f s)" % reached.call("loud"))
	check(reached.call("end") < 240.0, "the first steps end within four minutes (%.0f s)" % reached.call("end")); check(reached.call("runner") < 330.0, "second horn within five and a half (%.0f s)" % reached.call("runner")); check(GameState.active(), "and the village stands after %.0f s" % GameState.run_time)

func _next(g: Guide, arm) -> void:
	match g.id():
		"turret":
			p.select_building("watchtower"); await secs(0.2)
			for a in 12:
				p.bot_look(a * TAU / 12.0, -0.35); await steps(4)
				if b.why_not("watchtower", b.snap(p.build_point(), "watchtower", 0), 0) == "": p.bot_press("fire"); await steps(8); break
			p.set_build_mode(false)
		"gun": if arm and Economy.can_afford(DB.weapon("revolvers").cost): await _shop(arm, func() -> void: p.weapons.buy("revolvers"))
		"loud": cmd(&"siren", &"cmd_set_volume", [Guide.LOUD])

func _shop(arm: Building, what: Callable) -> void:
	await walk(arm.global_position, 5.0); face(arm.center()); await secs(0.3); p.bot_press("interact"); await secs(0.3)
	if check(Game.hud.screen_name == "armory", "E opens the Armory"): what.call(); await secs(0.2); Game.hud.close_all()
	await walk(Vector3(0, 0, -13), 2.0)
