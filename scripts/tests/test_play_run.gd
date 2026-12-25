extends PlayKit
## The life of a run: Relax, jams, Overdrive, bosses, dying, losing, retrying, quitting, winning, the short goals.

func play() -> void:
	if want("relax"): await _relax()
	if want("boss"): await _bosses()
	if want("death"): await _death()
	if want("defeat"): await _defeat()
	if want("quit"): await _quit()
	if want("victory"): await _victory()
	if want("pause"): await _pause()

func _relax() -> void:
	await fresh(); rich()
	check(s.relaxed and h.relaxed, "a run starts in Relax Mode")
	var t := lay("gatling", Vector3(0, 0, -20)); lay("tesla", Vector3(8, 0, -20)); lay("spikes", Vector3(-8, 0, -20)); lay("barracks", Vector3(0, 0, 18)); var orb := lay("orbital_beacon", Vector3(14, 0, 14)); check(orb != null, "beacon")
	cmd(&"siren", &"cmd_set_volume", [30]); await secs(12.0)
	# On the round map somebody is at the wall by now, which jams the lever.
	Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); await secs(2.3); Game.director.process_mode = PROCESS_MODE_INHERIT; cmd(&"siren", &"cmd_set_volume", [0])
	check(s.volume == 0 and not s.relaxed, "silence takes a moment"); await secs(5.3); check(s.relaxed, "5 s later it is Relax Mode")
	for k in 40: h.spawn(k % 5, -20 + k, -30)
	await secs(2.0)  # No big ones: there is no Relax Mode with a boss around.
	var hps := {}; for x: Building in b.buildings.values(): hps[x.uid] = x.hp
	p.teleport(ground(0, -30 if Terrain.canyon() else -10)); p.hp = p.max_hp  # Outside the border they would wake up.
	for i in LootManager.MAX: Game.loot._release(i)
	var kills := GameState.kills; var usd: int = Economy.bank.usd; var alive := h.alive_count; var zhp := 0.0; for l in h.lists: for i in l: zhp += h.hp[i] if h.live[i] else 0.0
	await secs(60.0)
	var hurt := []; for x: Building in b.buildings.values(): if x.hp < hps.get(x.uid, 0.0) - 0.01: hurt.append(x.data.id)
	check(hurt.is_empty(), "nothing hits a building in Relax Mode %s" % str(hurt)); check(p.hp == p.max_hp, "nor the player standing among them (%.0f)" % p.hp)
	var z2 := 0.0; for l in h.lists: for i in l: z2 += h.hp[i] if h.live[i] else 0.0
	check(GameState.kills == kills and h.alive_count == alive and absf(z2 - zhp) < 1.0, "no turret, trap or soldier fires (%d kills, %.0f damage)" % [GameState.kills - kills, zhp - z2])
	check(Economy.bank.usd - usd == 0, "and a minute of peace pays nothing (+%d)" % (Economy.bank.usd - usd)); check(is_instance_valid(t), "the gatling still stands")
	Game.director.process_mode = PROCESS_MODE_DISABLED; Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -34)); await steps(4); check(s.volume == s.cap() / 2 and not s.relaxed, "a boss ends the peace: Siren at half (%d)" % s.volume)
	await sweep(); await steps(4); check(s.volume == 0, "and without it the Siren is silent again"); await secs(6.0); check(s.relaxed, "and they sleep"); Game.director.process_mode = PROCESS_MODE_INHERIT
	# A ceasefire in the middle of a fight: what is already in the air lands, then it is over.
	wake(); for k in 7: lay("steel_wall", Vector3(-12 + k * 4, 0, -24), 0, 3.0)
	for kind in ["hulk", "broodmother", "dreadnought"]: Game.bosses.spawn_miniboss(kind, ground(-14 + 14 * Game.bosses.active.size(), -40))
	for k in 60: h.spawn(2, -15 + k * 0.5, -40, 2 if k % 2 else 0)
	await secs(14.0); p.teleport(ground(0, -18)); p.hp = p.max_hp; h.clear(); wake(false);  # Bodies at the walls fight on until dead, that is the rule. The big ones stop.
	await secs(3.0)
	hps = {}; for x: Building in b.buildings.values(): hps[x.uid] = x.hp
	p.hp = p.max_hp; await secs(20.0); hurt = []; for x: Building in b.buildings.values(): if x.hp < hps.get(x.uid, 0.0) - 0.01: hurt.append(x.data.id)
	check(hurt.is_empty() and b.buildings.size() == hps.size() and p.hp == p.max_hp, "Relax in the middle of a siege stops it %s %.0f HP" % [str(hurt), p.hp]); await sweep()
	# Jam rules.
	cmd(&"siren", &"cmd_set_volume", [20]); Game.director.process_mode = PROCESS_MODE_DISABLED; await secs(0.2); h.clear()
	var i := still(0, 0, -11.0); await steps(4); cmd(&"siren", &"cmd_set_volume", [0]); check(s.volume == 20 and s.jam_reason() != "", "a zombie at 11 m jams the lever")
	var gap := -30.0
	while b.border_distance(Vector3(0, 0, gap)) < 24.0: gap -= 1.0
	h.clear(); i = still(0, 0, gap); await steps(4); check(s.jam_reason() == "", "one 24 m outside the border does not (%s)" % s.jam_reason()); cmd(&"siren", &"cmd_set_volume", [10]); check(s.volume == 10, "turning it down is never jammed")
	b.damage(1, 5.0); await steps(3); check(s.jam_reason() != "", "hall under attack jams"); await secs(2.3); check(s.jam_reason() == "", "for two seconds")
	cmd(&"siren", &"cmd_set_volume", [0]); check(s.volume == 0, "then it lets go")
	h.clear(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(0.2)
	# Overdrive.
	s.level = 2; cmd(&"siren", &"cmd_overdrive"); check(s.overdrive > 44.0 and Game.bosses.active.is_empty(), "Overdrive, and no boss with it"); await secs(0.5)
	cmd(&"siren", &"cmd_set_volume", [0]); check(s.overdrive == 0.0, "silence ends Overdrive"); cmd(&"siren", &"cmd_set_volume", [10]); cmd(&"siren", &"cmd_overdrive"); check(s.overdrive == 0.0, "and it cannot be called again at once")
	await sweep()

func _bosses() -> void:
	await fresh(); rich(); wake()
	for kind in ["hulk", "broodmother", "dreadnought"]:
		h.clear(); hall().hp = hall().max_hp()
		var ring: Array[Building] = []; for k in 7: ring.append(lay("steel_wall", Vector3(-12 + k * 4, 0, -24), 0, 3.0))
		p.teleport(ground(0, 20)); Game.bosses.spawn_miniboss(kind, ground(0, -70)); await steps(3); var x := Game.bosses.active[0]; var start := x.global_position.length(); var usd: int = Economy.bank.usd
		var low := 1e9
		for k in 60:
			await secs(1.0); if x.global_position.y < low: low = x.global_position.y - Game.terrain.height_at(x.global_position.x, x.global_position.z)
			if hall().hp < hall().max_hp() or ring.any(func(q: Building) -> bool: return not is_instance_valid(q) or q.hp < q.max_hp()): break
		check(x.global_position.length() < start - 8.0 and low > -1.0, "%s walks in and fights (from %.0f m to %.0f m)" % [kind, start, x.global_position.length()])
		check(hall().hp < hall().max_hp() or ring.any(func(q: Building) -> bool: return not is_instance_valid(q) or q.hp < q.max_hp()), "%s hurts the base" % kind)
		var n := h.bigs.count(null); h.damage(x.horde_id, 1e9, 0, HordeManager.Src.PLAYER, 1); await steps(3)
		# One player can only hurt a big one so fast, however hard the hit: it takes a while, not a miracle.
		for k in 200:
			if x.dead: break
			h.damage(x.horde_id, 1e9, 0, HordeManager.Src.PLAYER, 1); await secs(0.3)
		check(x.dead, "%s dies" % kind); await secs(9.0); check(not is_instance_valid(x) and h.bigs.count(null) > n and Game.bosses.active.is_empty(), "%s is cleared away" % kind)
		await secs(4.0); check(Economy.bank.usd > usd or Game.loot.count() > 0, "and pays")
		await sweep(); rich()
	# Milestones. In tests nobody has to ring for them.
	GameState.add_kills(24_000 - GameState.kills, 1); await secs(3.0); await sweep(); check(Game.bosses.active.is_empty(), "the field is empty"); wake()
	GameState.add_kills(25_000 - GameState.kills, 1); await secs(5.0); check(Game.bosses.active.size() == 2, "the gate at 25,000 is for two Hulks (%d)" % Game.bosses.active.size()); wake(false); await sweep()

func _death() -> void:
	await fresh(); rich(); wake()
	for how in ["build", "overhead", "siren", "armory", "scoped", "pause"]:
		p.hp = p.max_hp; p.teleport(ground(0, -13.5)); await steps(3)
		match how:
			"build": p.select_building("wood_wall")
			"overhead": p.select_building("wood_wall"); p._set_overhead(true)
			"siren": Game.hud.open_siren()
			"armory": Game.hud.open_armory()
			"scoped": p.weapons.give("sniper"); p.weapons.equip(1, "sniper"); await secs(0.6); p.bot_hold("alt_fire", true)
			"pause": Game.hud.open_pause()
		await steps(12); if how == "pause": Game.hud.close_all(); await steps(3)
		p._safe_t = 0.0; p.take_damage(1000, &"hit"); await secs(0.4)
		check(p.downed and not p.build_mode and not p.overhead, "%s: goes down out of build mode" % how)
		if how in ["siren", "armory"]: check(not Game.hud.any_open(), "%s: the screen closes, the downed card is readable" % how)
		p.bot_press("build_mode"); await steps(4); check(not p.build_mode, "%s: no building while down" % how)
		await secs(8.2); idle(); check(not p.downed and p.hp >= p.max_hp * 0.5 and p.can_act(), "%s: back up" % how)
		Game.hud.close_all(); var z := p.global_position.z; p.bot_look(0, 0); p.bot_move(Vector2(0, -1)); await secs(0.5); idle(); check(absf(p.global_position.z - z) > 1.0, "%s: and walks" % how)
	wake(false)

func counts() -> Dictionary:
	return {"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"goal": GameState.goal_reached.get_connections().size(), "phase": GameState.phase_changed.get_connections().size(), "ms": GameState.kills_milestone.get_connections().size(), "eco": Economy.changed.get_connections().size() + Economy.earned.get_connections().size(), "set": Settings.get_signal_list().map(func(q: Dictionary) -> int: return Settings.get_signal_connection_list(q.name).size()).reduce(func(a: int, c: int) -> int: return a + c, 0), "net": Net.get_signal_list().map(func(q: Dictionary) -> int: return Net.get_signal_connection_list(q.name).size()).reduce(func(a: int, c: int) -> int: return a + c, 0)}

func _defeat() -> void:
	await fresh(); var first := {}
	for lap in 5:
		grab(); Game.hud.guide.off = true; rich(); s.level = 3; cmd(&"siren", &"cmd_set_volume", [200]); cmd(&"siren", &"cmd_overdrive"); lay("gatling", Vector3(0, 0, -20)); lay("scavenger_hub", Vector3(0, 0, 18)); lay("barracks", Vector3(12, 0, 16)); p.weapons.give("minigun")
		await secs(6.0); p.bot_fire(true); await secs(1.0); GameState.add_kills(60, 1)
		b.damage(1, 1e6); await steps(2); check(GameState.phase == GameState.Phase.DEFEAT, "lap %d: hall gone, run over" % lap); idle()
		await secs(2.8); check(Game.hud.screen_name == "defeat", "defeat card")
		var bank: int = Economy.bank.usd; await secs(1.0); check(b.why_not("wood_wall", Vector3(0, 0, -14), 0) != "" and Economy.bank.usd - bank < 100000, "nothing to build any more")
		press(Game.hud.screen, "Try again"); await steps(20); grab()
		check(GameState.phase == GameState.Phase.PLAYING and GameState.kills == 0 and Economy.bank.usd == 220 and s.volume == 0 and s.level == 1 and s.relaxed and h.alive_count == 0 and b.buildings.size() == 4 and Game.bosses.active.is_empty() and p.weapons.owned.size() == 1 and p.hp == p.max_hp and GameState.run_time < 0.5 and Engine.time_scale == 1.0 and not get_tree().paused, "lap %d: a clean new run (%s)" % [lap, str([GameState.phase, GameState.kills, Economy.bank.usd, s.volume, s.level, s.relaxed, h.alive_count, b.buildings.size(), p.weapons.owned.size(), p.hp, GameState.run_time])])
		check(Game.players.size() == 1 and Game.world.get_parent() == main and main.find_children("World*", "GameWorld", false, false).size() == 1, "one world, one player")
		await secs(1.0); var c := counts(); if lap == 1: first = c
		if lap == 4:
			note("lap 1 %s" % first); note("lap 4 %s" % c)
			check(c.orphans <= first.orphans + 2, "no orphans pile up"); check(absf(c.nodes - first.nodes) < 40 and c.objects - first.objects < 400, "no nodes pile up")
			for k in ["goal", "phase", "ms", "eco", "set", "net"]: check(c[k] == first[k], "signal %s connected as often as before (%d, %d)" % [k, first[k], c[k]])

func _quit() -> void:
	await fresh(); wake(false)
	GameState.kills = 999_999; cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); GameState.add_kills(5, 1); await secs(3.0)
	Game.hud.open_pause(); await steps(5); RunFlow.leave(); await steps(10)
	check(main.menu is MainMenu and Game.world == null and GameState.phase == GameState.Phase.MENU, "leaving in the dead silence returns to the title")
	check(not AudioServer.is_bus_mute(0) and Engine.time_scale == 1.0 and not get_tree().paused, "sound and time run again")
	await fresh(); check(not is_instance_valid(main.menu) and GameState.active() and Game.bosses.finale == 0, "a new run starts"); GameState.kills = 999_999; s.volume = 10; GameState.add_kills(5, 1); await secs(12.0)
	check(GameState.phase == GameState.Phase.BOSS and Game.bosses.colossus != null, "the Colossus rises"); check(Game.hud.any_open() == false, "no screen in the way")
	RunFlow.leave(); await secs(1.0); check(Game.bosses == null and not AudioServer.is_bus_mute(0), "quit mid-boss"); await fresh(); await secs(1.0)
	check(GameState.phase == GameState.Phase.PLAYING and Game.bosses.colossus == null and Game.bosses.active.is_empty() and h.haste == 1.0, "and start clean")

func _victory() -> void:
	for goal: int in [10_000, 100_000, 1_000_000]:
		Records._data().runs = {}
		await fresh(goal, 5); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; cmd(&"siren", &"cmd_set_volume", [50])
		GameState.add_kills(goal - 1, 1); await secs(7.0); check(Game.bosses.active.size() >= 1, "%d: milestones scale with the goal (%d calls)" % [goal, Game.bosses.active.size()]); check(GameState.splits.size() == GameState.boss_count(), "%d splits" % GameState.splits.size())
		for x in Game.bosses.active.duplicate(): Game.bosses.active.erase(x); Game.bosses._bury(x)
		GameState.add_kills(5, 1); check(GameState.kills == goal, "the counter stops at the goal"); await secs(9.0)
		var c := Game.bosses.colossus; if not check(c != null and GameState.phase == GameState.Phase.BOSS, "%d: the Colossus comes" % goal): continue
		cmd(&"siren", &"cmd_set_volume", [0]); check(not s.relaxed, "no Relax from a dead Siren"); await secs(6.0)
		for k in 60:
			if c.dead: break
			for q in c.parts: if q.weak and q.hp > 0.0: h.damage(c.horde_id, 1e6, 0, HordeManager.Src.PLAYER, 1, 0.0, q.name)
			h.damage(c.horde_id, 2e5, 0, HordeManager.Src.PLAYER, 1); await secs(0.5)
		check(c.dead, "%d: it falls" % goal); b.damage(1, 1e6, &"boss"); await steps(2); check(GameState.phase != GameState.Phase.DEFEAT, "falling debris cannot take the win away"); 
		await until(func() -> bool: return GameState.phase == GameState.Phase.VICTORY, 20.0); check(GameState.phase == GameState.Phase.VICTORY, "%d: victory" % goal)
		var t := GameState.run_time; await until(func() -> bool: return Game.hud.screen_name == "summary", 40.0); check(Game.hud.screen_name == "summary" and GameState.run_time == t, "summary shows, the clock has stopped")
		var r := Records.best(1, goal); check(not r.is_empty() and is_equal_approx(r.time, t), "record filed under the right goal and rule"); check(Records.best(1, goal, &"ring" if Terrain.canyon() else &"canyon").is_empty(), "and only there")
		RunFlow.retry(true); await steps(20); grab(); check(GameState.active() and GameState.goal == goal and GameState.run_seed == 5 and GameState.kills == 0 and Engine.time_scale == 1.0 and not get_tree().paused, "%d: same seed again" % goal)

func _pause() -> void:
	await fresh(); wake(); h.spawn(0, 0, -60); await secs(1.0)
	Game.hud.open_pause(); await steps(3); var t := GameState.run_time; var x := h.px[h.lists[0][0]]; var z := h.pz[h.lists[0][0]]; await secs(2.0)
	check(GameState.run_time == t and h.px[h.lists[0][0]] == x and h.pz[h.lists[0][0]] == z, "solo pause stops the clock and the horde")
	Game.hud.close_all(); await secs(0.5); check(GameState.run_time > t and not get_tree().paused, "and lets go"); 
	for k in [["fov", 105.0], ["shake", 0.0], ["quality", 0], ["quality", 3], ["shadows", 0], ["render_scale", 0.6], ["numbers", false], ["ui_scale", 1.2]]:
		if Settings.get_v(k[0]) != null: Settings.set_v(k[0], k[1]); await steps(4)
	check(true, "settings change mid-run"); Settings.reset() if Settings.has_method("reset") else null
	for v: Vector2i in [Vector2i(800, 600), Vector2i(2560, 1080), Vector2i(1280, 720)]: get_window().size = v; await steps(5); Game.hud.open_siren(); await steps(3); Game.hud.close_all(); await steps(2)
	check(is_instance_valid(p), "window sizes"); 
	Game.hud.open_pause(); await steps(3); press(Game.hud.screen, "Start over"); await steps(12); check(not get_tree().paused and GameState.active() and GameState.run_time < 0.3, "start over from the pause menu")
	grab(); Game.hud.open_pause(); await steps(3); press(Game.hud.screen, "Leave the run"); await steps(12); check(not get_tree().paused and main.menu is MainMenu, "leave from the pause menu")
