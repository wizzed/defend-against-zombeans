extends PlayKit
## Pictures of the road: the chapter being announced, the card with a job, with a price, and ready for the boss. --out=<path>
## --lines: only the card, at full size, with every line it can say.
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); print("SHOT ", n)
## The upper left corner with this on the card. The last thing it said is not praised.
func line(n: String) -> void:
	var g := Game.hud.goal; g.goal = {}; g._tick = 0.0; g._t = 0.0; await secs(0.8); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().get_region(Rect2i(0, 0, 560, 330)).save_png("%s_%s.png" % [Game.arg("out"), n]); print("LINE %s: %s | %s %s %s" % [n, g.goal.t, g.goal.get("n", ""), g.goal.d, g.goal.cost])
func lines() -> void:
	await fresh(50_000); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7; Game.hud.guide.off = true; Game.objectives._next_at = INF
	var j := Game.journey; j._told = 0; Economy.bank = {"usd": 7}; await secs(1.0); await line("a0")
	for q: Array in [[0, 1], [1, 2], [2, 4]]:
		for k in range(q[0], q[1]): var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
		await line("a%d" % q[1])
	Economy.bank.usd = 900; await line("a4_rich"); j.got = 1; await line("a_tier"); j.got = 3; await line("a_siren"); j.got = 7
	Economy.bank.usd = 0; await line("b_heads"); hall().hp = hall().max_hp() * 0.42; await line("b_hall"); hall().hp = hall().max_hp(); Economy.bank.usd = 5000; await line("b_gun"); p.weapons.give("revolvers"); p.weapons.give("pump"); await line("b_mark")
	Game.gadgets.ev_upgraded(1, "pump", 2); await line("b_wall"); Economy.bank.usd = 0
	for kind: String in Objectives.ROVING: Game.objectives.items.clear(); Game.objectives.open(kind, ground(6, b.front() - 20.0) if Terrain.canyon() else ground(6, -60)); await line("b_find_" + kind)
	for q: Building in b.of_kind("ammo").duplicate(): b.ev_removed(q.uid, false)
	Economy.bank.usd = 500; await line("b_crate"); GameState.kills = 9000; await line("c_fill"); GameState._gated = true; GameState.kills = GameState.cap(); await line("c_ring"); Game.bosses._calls.append({"t": 99.0}); Game.bosses.called = true; await line("d_called"); Game.bosses.called = false; Game.bosses._calls.clear()
	for kind: String in ["hulk", "broodmother", "dreadnought"]:
		Game.bosses.spawn_miniboss(kind); await until(func() -> bool: return BossIntro.now == null, 12.0); await line("d_" + kind); var big := HudGoal.beast(); big.set_process(false); big.set_physics_process(false)
		for n: String in {"broodmother": ["Throat"], "dreadnought": ["Horn"]}.get(kind, []): big.set_weak(n, true); await line("d_%s_open" % kind)
		if kind == "dreadnought": for n: String in ["Horn", "KneeL", "KneeR"]: big.set_weak(n, false)
		if kind == "dreadnought": await line("d_%s_late" % kind)
		for x in Game.bosses.active.duplicate(): Game.bosses.active.erase(x); Game.bosses._bury(x)
		await secs(0.5)
	var c := Colossus.new(); c.max_hp = 900000; c.hp = 560000; Game.world.add_child(c); c.global_position = ground(0, -96); Game.bosses.colossus = c; GameState.phase = GameState.Phase.BOSS; c.set_process(false); c.set_physics_process(false); await secs(1.0); await line("e_knees")
func play() -> void:
	if Game.flag("lines"): await lines(); return
	await fresh(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7; Game.hud.guide.off = true
	var j := Game.journey; Economy.bank.usd = 640; j._told = -1; await secs(4.5); await shot("start"); await secs(4.0); await shot("guns")
	s.unlocked = 2; s.level = 2; GameState.kills = 3120
	for k in 8: var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
	await secs(1.2); await shot("done"); await secs(5.0); await shot("ready"); GameState.pass_gate(); await secs(2.0); await shot("next"); await secs(5.0); await shot("land")
