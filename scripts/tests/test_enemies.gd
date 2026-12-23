extends PlayKit
## Mini-bosses and what hits you: damage once, attacks that can be stopped, towers that play fair. The gate itself: test_dread.

func play() -> void:
	await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED
	if want("once"): await _once()
	if want("fair") and Terrain.canyon(): await _fair()
	if want("stagger"): await _stagger()
	if want("brood"): await _brood()
	if want("cost"): await _cost()

func boss(kind: String, at: Vector3) -> BigEnemy:
	Game.bosses.spawn_miniboss(kind, at); await steps(2); var x := Game.bosses.active[-1]; x.global_position = Vector3(at.x, x.global_position.y, at.z); return x

## A blast near a player and a squad takes its amount once from each.
func _once() -> void:
	await sweep(); wake(); p.set_gear("vest", 0); p.max_hp = 1000; p.hp = 1000; p.teleport(ground(0, -20)); var q := b.place_free("barracks", Vector3(8, 0, 6), 0, 1); await secs(9.0)
	var m: Soldier = Game.units._men[0]; m.set_physics_process(false); m.pos = p.global_position + Vector3(1.5, 0, 0); m.max_hp = 1e5; m.hp = 1e5; await steps(6); m.pos = p.global_position + Vector3(1.5, 0, 0); p.hp = 1000.0; var a := p.hp; var c := m.hp
	h.hurt_attractors(p.global_position + Vector3.UP * 0.8, 3.0, 40.0); check(is_equal_approx(a - p.hp, 40.0), "a 40 point blast costs a player %.1f" % (a - p.hp)); check(is_equal_approx(c - m.hp, 40.0), "and a soldier %.1f" % (c - m.hp))
	p.hp = 1000.0; h.hurt_attractors(p.global_position + Vector3(9, 0.8, 0), 3.0, 40.0); check(p.hp == 1000.0, "and nobody 9 m away"); await sweep()

## The towers' shots can be read: leave the disc and it misses, past the line it does not.
func _fair() -> void:
	await sweep(); wake(); var g: DreadGate = Game.dread; p.max_hp = 1e6; p.set_gear("boots", 0)
	p.teleport(ground(9, -131)); await secs(3.0); p.hp = 1e6; var known: Array = g._bolts.duplicate(); var n := 0; var hit := 0
	for k in 60 * 16:
		await get_tree().physics_frame
		for o in known: if not g._bolts.has(o): hit += int((o.b as Vector3).distance_to(p.global_position) < DreadGate.BLAST)
		for o in g._bolts: if not known.has(o): n += 1
		known = g._bolts.duplicate()
		# Reading the disc: whichever lands first and has me inside, away from its middle. Otherwise drift back.
		var run := Vector2.ZERO; var soon := 9.0
		for o in known:
			var off := Vector2(p.global_position.x - o.b.x, p.global_position.z - o.b.z); var left: float = o.d - o.t
			if off.length() < DreadGate.BLAST + 1.2 and left < soon: soon = left; run = off.normalized() if off.length() > 0.2 else Vector2(1, 0)
		if run == Vector2.ZERO and absf(p.global_position.x - 9.0) > 8.0: run = Vector2(-signf(p.global_position.x - 9.0), 0)
		if run == Vector2.ZERO: idle(); continue
		if p.global_position.z < -140.0: run.y = absf(run.y)
		p.bot_look(atan2(-run.x, -run.y), 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1))
	idle(); check(n > 6 and hit < n * 0.35, "at (9, -131) stepping out of the disc saves you: %d bolts, %d hit" % [n, hit])
	p.teleport(ground(0, 26)); await secs(5.0); p.hp = 1e6; p.teleport(ground(9, -156)); var early := 0; var late := 0; known = g._bolts.duplicate()
	for k in 60 * 18:
		await get_tree().physics_frame; p.hp = 1e6; p.bot_look(-PI / 2.0 if (k / 40) % 2 == 0 else PI / 2.0, 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1)); p.global_position.z = minf(p.global_position.z, -154.0)
		for o in g._bolts: if not known.has(o): early += int(k < 240); late += int(k >= 840)
		known = g._bolts.duplicate()
	idle(); check(early > 2 and late > early * 1.25, "past the line they lose patience: %d bolts in the first 4 s, %d in the last" % [early, late]); await secs(1.5)
	p.teleport(ground(0, 26)); await secs(2.0); var w := b.place_free("steel_wall", Vector3(38, 0, -117)); w.hp = w.max_hp(); await secs(8.0); check(w.hp == w.max_hp(), "a wall on the finished front line is never shot at (%.0f of %.0f)" % [w.hp, w.max_hp()]); await sweep()

## Real shots into the lit spot during the wind-up.
func _stagger() -> void:
	for q: Array in [["hulk", &"windup", "Eyes"], ["broodmother", &"spit", "Throat"], ["dreadnought", &"horn", "Horn"]]:
		for hit: bool in [true, false]:
			await sweep(); wake(); p.max_hp = 1e6; p.hp = 1e6; p.set_gear("gloves", 3); var x := await boss(q[0], ground(0, -46)); await until(func() -> bool: return x.act != &"enter", 6.0); x.max_hp = 4000.0; x.hp = 4000.0
			x.global_position = ground(0, -46); x.rotation.y = PI; p.teleport(ground(0, -31)); p.weapons.give("carbine"); p.weapons.equip(DB.weapon("carbine").slot, "carbine"); await secs(0.8); x.do_act(q[1], hall().position if q[1] == &"slam" else p.global_position); await steps(2)
			var got := false; var spots := 0; var n := 0
			for k in 150:
				var lit: Array = x.parts.filter(func(o: Dictionary) -> bool: return o.weak and o.on and (q[2] == "" or o.name == q[2])); spots = maxi(spots, lit.size())
				if not lit.is_empty(): face((lit[0].node as Node3D).global_position)
				p.bot_fire(hit and not lit.is_empty()); await get_tree().physics_frame; n += 1
				if x.act == &"dazed": got = true; break
				if x.act != q[1]: break
			p.bot_fire(false)
			if hit: check(got, "%s: shots into the %s stop its %s after %.2f s" % [q[0], q[2] if q[2] != "" else "lit part", q[1], n / 60.0])
			else: check(not got and spots > 0, "%s: left alone, the %s goes through" % [q[0], q[1]])
	await sweep()

## Never more spawn than she is allowed, however long she lives and however often slots are reused.
func _brood() -> void:
	await sweep(); wake(); p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 26)); var x := await boss("broodmother", ground(0, -70)); x.max_hp = 1e8; x.hp = 1e8; hall().hp = 1e9; var top := 0; var born := 0; var last := {}
	for k in 90:
		await secs(1.0); x.hp = 1e8; hall().hp = 1e9; p.hp = 1e7; var mine: Dictionary = x.get("_brood"); top = maxi(top, mine.size()); for i in mine: if not last.has(i): born += 1
		last = mine.duplicate()
		# Kill some, and fill their slots with ordinary people.
		if k % 6 == 0:
			var some := mine.keys().slice(0, 40); for i: int in some: h.damage(i, 1e6, 0, HordeManager.Src.CHEAT)
			for j in 30: h.spawn(0, -40 + j * 2, -100.0)
	check(top <= AcidBroodmother.BROOD_MAX and born > AcidBroodmother.BROOD_MAX, "at most %d of hers alive at once (%d born, limit %d)" % [top, born, AcidBroodmother.BROOD_MAX]); await sweep()

## What the crowd effects cost with 4,000 out, on and off, in turns.
func _cost() -> void:
	await sweep(); wake(); p.teleport(ground(0, 20)); hall().hp = 1e9; for k in 4000: h.spawn(k % 3, -46.0 + (k * 7.3) - floorf(k * 7.3 / 92.0) * 92.0, -60.0 - (k % 90)) if Terrain.canyon() else h.spawn(k % 3, cos(k * 2.4) * (60 + k % 100), sin(k * 2.4) * (60 + k % 100))
	var fx := h.get_node("HordeFx") as HordeFx; fx.set_process(false); var sum := 0.0; var worst := 0.0; await steps(60)
	for k in 300: var t := Time.get_ticks_usec(); fx._process(1.0 / 60.0); var d := (Time.get_ticks_usec() - t) / 1000.0; sum += d; worst = maxf(worst, d); hall().hp = 1e9; await get_tree().physics_frame
	fx.set_process(true); note("horde_fx with %d zombies: %.3f ms a frame, worst %.2f; the horde itself %.2f ms" % [h.alive_count, sum / 300.0, worst, h.sim_ms]); check(sum / 300.0 < 1.0, "crowd effects stay under a millisecond"); await sweep()
