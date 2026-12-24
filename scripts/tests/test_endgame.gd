extends PlayKit
## The Dawn Engine and the big machines work. Whether they are worth it is for the balance runs.
var d: DawnEngine

func play() -> void:
	BuildSystem.mains = true; await fresh(); rich(); d = Game.dawn; Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e8; p.hp = 1e8
	if want("build"): await _build()
	if want("light"): await _light()
	if want("dim"): await _dim()
	if want("state"): await _state()
	if want("mega"): await _mega()
	if want("gap"): await _gap()
	if want("lens"): await _lens()
	if want("finale"): await _finale()
	if want("again"): await _again()

func lot() -> void: Economy.bank = {"usd": 900_000_000, "scr": 90000, "cor": 90000, "hrt": 9000}
## Ground far enough for it, and where it may stand.
func reach() -> void:
	for k in 14:
		if DawnEngine.ground_won(): break
		if Terrain.canyon(): b.place_free("citadel", Vector3([-20.0, 20.0][k % 2], 0, maxf(b.front() - 6.0, Terrain.FRONT_MAX - 6.0)))
		else: b.place_free("citadel", Vector3(0, 0, -36.0 - k * 16.0))
	await steps(3)
func spot() -> Vector3:
	for z in range(0, 60, 2): for x in range(-24, 25, 4):
		var at := b.snap(Vector3(x, 0, (b.front() + z) if Terrain.canyon() else -60.0 - z), "dawn_engine", 0); if b.why_not("dawn_engine", at, 0) == "": return at
	return Vector3.INF
func raise(to: int) -> Building:
	lot(); if d.b == null: await reach(); s.level = maxi(s.level, 5); b.place_free("dawn_engine", spot()); await steps(2)
	while d.b and d.b.level < to: cmd(&"build", &"cmd_upgrade", [d.b.uid]); await steps(1)
	return d.b

func _build() -> void:
	await sweep(); lot(); s.level = 1; var far := ground(0, -20); check(b.why_not("dawn_engine", far, 0) != "", "not with a level 1 Siren"); s.level = DawnEngine.SIREN_TO_BUILD; var no := b.why_not("dawn_engine", b.snap(far, "dawn_engine", 0), 0); check(no != "", "not before the ground is won (%s)" % no)
	var n := b.buildings.size(); cmd(&"build", &"cmd_place", ["dawn_engine", b.snap(far, "dawn_engine", 0), 0]); check(b.buildings.size() == n, "the host refuses it too"); await reach(); check(DawnEngine.ground_won(), "relays win the ground"); var at := spot(); check(at != Vector3.INF, "there is room for it")
	var data := DB.building("dawn_engine"); var bank := Economy.bank.duplicate(); cmd(&"build", &"cmd_place", ["dawn_engine", at, 0]); await steps(2); check(d.b != null and d.b.level == 1 and _paid(bank, data.cost), "stage 1 for its price"); check(b.why_not("dawn_engine", spot() if spot() != Vector3.INF else at + Vector3(20, 0, 0), 0) != "", "one per village")
	var u := b.place_free("auto_upgrader", b.snap(at + Vector3(0, 0, 12), "auto_upgrader", 0), 0, 3) if DB.buildings.has("auto_upgrader") else null; wake(); await secs(8.0); check(d.b.level == 1, "an Auto-Upgrader leaves it alone%s" % (" (none in the game)" if u == null else "")); wake(false)
	for k in range(1, DawnEngine.LIT):
		if k == DawnEngine.LIT - 1:
			s.level = DawnEngine.SIREN_TO_BUILD; cmd(&"build", &"cmd_upgrade", [d.b.uid]); check(d.b.level == k, "lighting waits for the Siren"); s.level = DawnEngine.SIREN_TO_LIGHT
		lot(); bank = Economy.bank.duplicate(); cmd(&"build", &"cmd_upgrade", [d.b.uid]); await steps(1); check(d.b.level == k + 1 and _paid(bank, data.upgrade_cost(k)), "stage %d for its price" % (k + 1))
	cmd(&"build", &"cmd_sell", [d.b.uid]); await steps(2); check(d.b != null and d.lit, "nobody sells the sun")
func _paid(was: Dictionary, cost: Dictionary) -> bool:
	for k: String in was: if was[k] - Economy.bank[k] != int(cost.get(k, 0)): return false
	return true

func _light() -> void:
	await raise(5); wake(); check(d.running() and is_equal_approx(h.fury, DawnEngine.FURY), "lit: every weapon hits x%.1f" % h.fury)
	var i := still(0, 0, d.b.position.z - 20.0); h.damage(i, 100.0); check(is_equal_approx(1e6 - h.hp[i], 100.0 * DawnEngine.FURY), "a 100 point hit does %.0f" % (1e6 - h.hp[i])); h.clear()
	Game.director.process_mode = PROCESS_MODE_INHERIT; await secs(2.0); check(Game.director.flood > 1.5, "more of them come (x%.1f)" % Game.director.flood); Game.director.process_mode = PROCESS_MODE_DISABLED
	await secs(6.0); check(Game.env == null or Game.env.dawn > 0.5, "the sky follows (%.2f)" % (Game.env.dawn if Game.env else 1.0)); check("dawn" in Audio and Audio.get("dawn") == true, "and the music")
	# The sweep, by hand.
	for k in 40: still(k % 3, -20 + k, d.b.position.z - 30.0 - k % 5, 3000.0)
	p.teleport(d.b.position + Vector3(6, 0.3, 6)); await steps(4); d.charge = 1.0; d.sweeping = false; p.bot_look(0.0, -0.1); cmd(&"dawn", &"cmd_fire"); await steps(2); check(d.sweeping and d.charge < 0.1, "a full lens fires"); await secs(DawnEngine.WINDUP + DawnEngine.BURN + 0.3); check(not d.sweeping and h.alive_count < 40, "and burns what it passes (%d of 40 left)" % h.alive_count)
	# Relax Mode puts it to sleep.
	h.clear(); wake(false); d.charge = 1.0; d._full_t = 0.0; cmd(&"dawn", &"cmd_fire"); await secs(DawnEngine.PATIENCE + 2.0); check(not d.sweeping and d.charge >= 1.0, "it does not fire in Relax Mode, by hand or alone")

func _dim() -> void:
	await raise(5); wake(); b.damage(d.b.uid, 1e9); await steps(2); check(d.b != null and d.lit and d.dim and is_equal_approx(h.fury, DawnEngine.GLOW[4]), "beaten to nothing it goes dark, and only the glow of stage 4 is left (x%.1f)" % h.fury); d.charge = 1.0; cmd(&"dawn", &"cmd_fire"); await steps(2); check(not d.sweeping, "no sweep from a dark engine")
	b.heal(d.b.uid, d.b.max_hp() * 0.5); await secs(1.0); check(not d.dim and is_equal_approx(h.fury, DawnEngine.FURY), "half repaired it burns again (x%.1f)" % h.fury)
	b.damage(d.b.uid, 1e9); await steps(2); await secs(30.0); check(not d.dim, "left alone, the crew gets it running in under half a minute (%.0f%%)" % (d.b.ratio() * 100.0))

## What a late joiner gets, and what a save keeps.
func _state() -> void:
	await raise(5); wake(); b.damage(d.b.uid, 1e9); await steps(2); d.charge = 0.6; var st := Net.snapshot()
	for x: Array in [[false, "dark"], [true, "bright"]]:
		if x[0]: d.b.hp = d.b.max_hp(); d.ev_dim(false); d.charge = 0.6; st = Net.snapshot()
		var level := d.b.level; await fresh(); check(Game.dawn.b == null and h.fury == 1.0, "a new run starts without one"); Net.apply_snapshot(bytes_to_var(var_to_bytes(st))); await steps(3); d = Game.dawn
		check(d.b != null and d.b.level == level and d.lit and d.dim != x[0] and absf(d.charge - 0.6) < 0.05 and is_equal_approx(h.fury, DawnEngine.FURY if x[0] else DawnEngine.GLOW[4]), "%s engine carries over (stage %d, charge %.2f, x%.1f)" % [x[1], d.b.level if d.b else 0, d.charge, h.fury])
	Game.director.process_mode = PROCESS_MODE_DISABLED

## Each big machine, far beyond its last model, over a long fight.
func _mega() -> void:
	await fresh(); d = Game.dawn; Game.director.process_mode = PROCESS_MODE_DISABLED; await reach(); wake(); var ids: Array = DB.buildings.keys().filter(func(id: String) -> bool: return DB.buildings[id].raw.has("endless") and id != "dawn_engine"); var made: Array[Building] = []; var bad: Array[String] = []
	for k in ids.size():
		lot(); var at := b.snap(Vector3(-36.0 + (k % 6) * 14.0, 0, -8.0 - (k / 6) * 14.0) if Terrain.canyon() else Vector3(sin(k * 1.1), 0, cos(k * 1.1)) * 24.0, ids[k], 0); var x := b.place_free(ids[k], at, 0, 1); made.append(x)
		while x.level < x.data.max_level() + 4:
			var c := x.data.upgrade_cost(x.level); var was := Economy.bank.duplicate(); lot(); was = Economy.bank.duplicate(); var l := x.level; cmd(&"build", &"cmd_upgrade", [x.uid])
			if x.level != l + 1 or not _paid(was, c): bad.append("%s level %d" % [ids[k], l]); break
	check(ids.size() >= 3 and bad.is_empty(), "%d machines go on past their last model for the price shown %s" % [ids.size(), str(bad)])
	for k in 300 - b.of_kind("turret").size(): b.place_free(["gatling", "watchtower", "tesla", "mortar"][k % 4], Vector3(-45 + (k % 19) * 5, 0, 30 - (k / 19) * 5.6), 0, 3)
	for q in [["rocket_bay", -20.0], ["breach_squad", 0.0], ["amplifier", 20.0]]: b.place_free(q[0], Vector3(q[1], 0, 24), 0, 3)
	await steps(4); var cost := 0.0; var n := 0; var saws := 0; var rockets := 0
	# Two minutes, or ten with --full, the crowd topped up all along.
	for t in 600:
		if t % 5 == 0: while h.alive_count < 3000: h.spawn(randi() % 5, randf_range(-45, 45), randf_range(-150, -125)) if Terrain.canyon() else h.spawn(randi() % 5, cos(randf() * TAU) * 120.0, sin(randf() * TAU) * 120.0)
		for x: Building in b.buildings.values(): x.hp = 1e9
		# Some that last, right in front of the machines.
		if t % 10 == 0: for k in 40: h.hp[h.spawn(3, -40.0 + k * 2, -34.0) if Terrain.canyon() else h.spawn(3, cos(k * TAU / 40.0) * 40.0, sin(k * TAU / 40.0) * 40.0)] = 40000.0
		p.hp = 1e8; await secs(1.0); saws = maxi(saws, d.works._saws.size()); rockets = maxi(rockets, d.works._rockets.size())
		if t % 20 == 10: var t0 := Time.get_ticks_usec(); d.works._physics_process(1.0 / 60.0); cost += (Time.get_ticks_usec() - t0) / 1000.0; n += 1
		if t == 119 and not Game.flag("full"): break
	note("%d kills; the machines' own work %.2f ms a frame; turrets %.2f ms, horde %.2f ms" % [GameState.kills, cost / n, Game.turrets.ms, h.sim_ms]); check(cost / n < 1.5, "the big machines cost %.2f ms with %d turrets and %d zombies" % [cost / n, b.of_kind("turret").size(), h.alive_count])
	check(saws > 0 and rockets > 0, "saws and rockets fly (%d and %d at once)" % [saws, rockets])
	check(d.works._saws.size() < 60 and d.works._rockets.size() < 600, "no shots piling up (%d saws, %d rockets)" % [d.works._saws.size(), d.works._rockets.size()]); wake(false); await secs(8.0); var a := d.works._saws.size() + d.works._rockets.size(); await secs(6.0); check(a == 0 and d.works._saws.is_empty() and d.works._rockets.is_empty(), "Relax Mode stops saws and rockets (%d)" % a)

## A mini-boss leaves its fire in the lens.
func _lens() -> void:
	await fresh(); d = Game.dawn; Game.director.process_mode = PROCESS_MODE_DISABLED; await raise(5); wake(); await secs(8.0); d.charge = 0.1; GameState.kills = 200_000
	GameState._next_ms = 4; Game.bosses.milestone(3); check(await until(func() -> bool: return not Game.bosses.active.is_empty(), 5.0), "200,000 kills call a %s" % (Game.bosses.active[0].kind if not Game.bosses.active.is_empty() else "-"))
	var x := Game.bosses.active[0]; check(x.sun() == d.b or x.hall_distance() < Vector2(d.b.position.x - x.global_position.x, d.b.position.z - x.global_position.z).length(), "it goes for the engine"); x.struck = true; h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT); await steps(2); check(x.dead and d.charge > 0.95, "its fire fills the lens (%.2f)" % d.charge)

## The last fight: nobody comes but what it calls itself, the kills count on, the sun can be lost and comes back.
func _finale() -> void:
	await fresh(); d = Game.dawn; Game.director.process_mode = PROCESS_MODE_DISABLED; await raise(5); wake(); await secs(8.0); Game.director.process_mode = PROCESS_MODE_INHERIT; s._set_relaxed(false); s.cmd_set_volume(100); await secs(1.0)
	hall().hp = 1e9; GameState.kills = GameState.goal - 1; GameState._next_ms = 99; GameState.add_kills(1); check(await until(func() -> bool: return Game.bosses.colossus != null, 25.0), "The Colossus comes"); var c := Game.bosses.colossus as Colossus; var spawned: int = Game.director.spawned_bodies
	await secs(8.0); check(Game.director.spawned_bodies == spawned, "the Siren's own horde stays away (%d on the field)" % h.alive_count)
	var after := GameState.after; for i in h.in_radius(Vector3.ZERO, 300.0): h.damage(i, 1e9, 0, HordeManager.Src.CHEAT)
	check(GameState.after > after and GameState.kills == GameState.goal, "%d more after the goal" % GameState.after)
	b.damage(d.b.uid, 1e9, &"boss"); await steps(2); check(d.dim and h.fury < DawnEngine.FURY, "a blow puts the sun out"); await secs(1.2); check(Game.bosses.sun_spared(), "and it leaves the dark engine alone"); check(await until(func() -> bool: return not d.dim, 40.0), "and the crew gets it back")
	c._pain = -1e12; h.damage(c.horde_id, 1e9, 0, HordeManager.Src.CHEAT); await steps(2); var at := c.global_position; check(c.dead and GameState.boss_time > 5.0 and GameState.goal_time > 0.0, "down after %.0f s, both splits kept" % GameState.boss_time)
	check(await until(func() -> bool: return GameState.phase == GameState.Phase.VICTORY, 25.0), "victory"); await secs(6.0); check(is_instance_valid(c) and c.global_position.distance_to(at) < 3.0 and c.model.global_position.y > c.global_position.y - 1.0, "and the body is still there")

## The quiet seconds before the Colossus belong to nobody.
func _gap() -> void:
	await fresh(10_000); wake(); GameState.add_kills(10_000); await steps(3); check(Game.bosses.finale == BossManager.Finale.OVERLOAD or Game.bosses.finale == BossManager.Finale.SILENCE, "the last kill starts the finale"); var hp := hall().hp; b.damage(1, 500.0); await steps(3); check(hall().hp == hp and GameState.active(), "the hall cannot be lost in the silence"); b.damage(1, 1e9); check(GameState.active(), "not even in one blow")
	await until(func() -> bool: return GameState.phase == GameState.Phase.BOSS, 20.0); check(Game.bosses.colossus != null or await until(func() -> bool: return Game.bosses.colossus != null, 3.0), "then The Colossus stands there"); await fresh(10_000); wake(); b.damage(1, 1e9); await steps(2); GameState.add_kills(10_000); await secs(12.0); check(GameState.phase == GameState.Phase.DEFEAT and Game.bosses.colossus == null, "a hall lost just before means no Colossus")

func _again() -> void:
	await fresh(); d = Game.dawn; await raise(5); wake(); await secs(2.0); GameState.set_phase(GameState.Phase.VICTORY); await secs(2.0); var nodes: Array[int] = []
	for k in 4: await fresh(); await secs(1.0); nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))); check(Game.dawn.b == null and not Game.dawn.lit and h.fury == 1.0 and Game.director.flood <= 1.0 and (Game.fx == null or not Game.fx.hot) and Audio.get("dawn") != true, "run %d is clean" % (k + 2))
	check(nodes[3] - nodes[1] < 40, "and nothing stays behind %s" % str(nodes))
