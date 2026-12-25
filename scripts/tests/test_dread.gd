extends PlayKit
## The enemy's end of the canyon: the veil, the Evil Towers, and nowhere to camp.
var g: DreadGate

func play() -> void:
	if not Terrain.canyon(): print("NOTE  no Dread Gate on this map"); check(Game.dread == null, "no gate"); return
	BuildSystem.mains = true; await fresh(); rich(); g = Game.dread; Game.director.process_mode = PROCESS_MODE_DISABLED
	p.max_hp = 1e7; p.hp = 1e7
	if want("veil"): await _veil()
	if want("towers"): await _towers()
	if want("camp"): await _camp()
	if want("end"): await _end()

func veiled(z := Terrain.DREAD - 5.0) -> Array[int]:
	var out: Array[int] = []
	for k in 12: out.append(still(k % 5, -11.0 + k * 2, z - k % 3 * 2.0))
	return out
func lost(ids: Array[int]) -> float:
	var t := 0.0
	for i in ids: t += 1e6 - h.hp[i] if h.live[i] else 1e6
	return t

## Nothing north of the line can be seen, aimed at or hurt, by anything.
func _veil() -> void:
	wake(); p.teleport(ground(0, 26)); await steps(4)
	var ids := veiled(); await steps(4)
	var eye := ground(0, -130) + Vector3.UP * 1.5; var d := (h.pos_of(ids[5]) + Vector3.UP - eye).normalized(); var seen: Array[String] = []
	if h.find_target(eye, 60.0) != HordeManager.NONE: seen.append("nearest")
	for m in [HordeManager.Mode.STRONGEST, HordeManager.Mode.DENSEST]: if h.find_target(eye, 60.0, 0.0, m) != HordeManager.NONE: seen.append("mode %d" % m)
	if not h.raycast(eye, d, 90.0, 9, 1.0).is_empty(): seen.append("raycast")
	if not h.in_radius(h.pos_of(ids[5]), 20.0).is_empty(): seen.append("in_radius")
	if not h.in_cone(eye, Vector3.FORWARD, 60.0, 60.0).is_empty(): seen.append("in_cone")
	if h.densest_point() != Vector3.INF: seen.append("densest_point")
	Game.bosses.spawn_miniboss("hulk", ground(0, -166)); await steps(3); var big := Game.bosses.active[0]; big.set_physics_process(false); var bhp := big.hp
	if not h.raycast(eye, (big.aim_point() - eye).normalized(), 90.0, 9, 1.0).is_empty(): seen.append("raycast at a boss")
	if not h.in_cone(eye, Vector3.FORWARD, 60.0, 60.0).is_empty(): seen.append("in_cone at a boss")
	if h.find_target(eye, 60.0) != HordeManager.NONE: seen.append("a boss")
	check(seen.is_empty(), "the horde behind the veil cannot be found %s" % str(seen))
	for src in [HordeManager.Src.PLAYER, HordeManager.Src.TURRET, HordeManager.Src.BLAST]: h.damage(ids[0], 5000, 0, src, 1); h.damage(big.horde_id, 5000, 0, src, 1)
	h.damage_area(h.pos_of(ids[5]), 30.0, 5000); cmd(&"horde", &"cmd_hits", [PackedInt32Array(ids), PackedFloat32Array([500.0]), 0, 1.0, [], {"burn": [50.0, 5.0], "slow": [0.5, 3.0], "acid": [0.5, 3.0], "push": [0, 9.0]}])
	h.chain(ids[0], 8, 12.0, 500.0); await secs(2.0)
	check(lost(ids) == 0.0 and big.hp == bhp, "nor hurt by a direct order (%.0f, boss %.0f)" % [lost(ids), bhp - big.hp])
	# The real things, one by one, aimed as far north as they go.
	for q in [["artillery", Vector3(0, 0, -124)], ["mortar", Vector3(8, 0, -124)], ["railsniper", Vector3(-8, 0, -124)], ["laser", Vector3(-14, 0, -124)], ["citadel", Vector3(14, 0, -124)], ["orbital_beacon", Vector3(0, 0, -112)]]: b.place_free(q[0], q[1], 0, 3)
	for x: Building in b.buildings.values(): x.hp = 1e9
	Game.turrets.artillery_strike(ground(0, Terrain.DREAD - 8.0), 1); Game.turrets.orbital_strike(ground(0, Terrain.DREAD - 8.0), 1); await secs(8.0)
	check(lost(ids) == 0.0 and big.hp == bhp, "turrets, a flare and an orbital strike do nothing there (%.0f)" % lost(ids))
	p.teleport(ground(0, Terrain.DREAD + 2.0)); await steps(4)
	for id in ["rocketpod", "flamethrower", "arccannon", "railgun", "grenadelauncher"]:
		p.weapons.give(id); p.weapons.equip(DB.weapon(id).slot, id); await secs(0.5); face(h.pos_of(ids[5]) + Vector3.UP * 0.6); p.bot_fire(true); await secs(1.5); p.bot_fire(false); p.hp = 1e7
	for id in ["frag", "cryomine", "decoy"]:
		if DB.gadgets.has(id): p.weapons.give_gadget(id); p.weapons.equip(4, id); await secs(0.5); p.bot_look(0, 0.1); p.bot_press("fire"); await secs(0.4)
	await secs(6.0); check(lost(ids) == 0.0 and big.hp == bhp, "guns and gadgets fired across the line do nothing (%.0f, boss %.0f)" % [lost(ids), bhp - big.hp])
	# One step over it, and they are fair game.
	h.pz[ids[5]] = Terrain.DREAD + 1.0; h.cell[ids[5]] = FlowField.cell_of(h.px[ids[5]], h.pz[ids[5]]); h.hcell[ids[5]] = h._hc(h.px[ids[5]], h.pz[ids[5]]); await steps(4)
	check(h.damage(ids[5], 50.0) == false and h.hp[ids[5]] < 1e6, "south of the line they bleed again")
	big.set_physics_process(true); p.teleport(ground(0, 26)); await sweep()

func bolts(t: float) -> int:
	# Shots already on their way belong to whatever happened before.
	await secs(2.5); var n := 0; var had := g._bolts.size()
	for k in ceili(t * 60.0):
		await get_tree().physics_frame
		if g._bolts.size() > had: n += g._bolts.size() - had
		had = g._bolts.size()
	return n

func _towers() -> void:
	# The boss of the part before has lifted the dial, and it goes back to nothing now.
	await sweep(); await until(func() -> bool: return s.volume == 0 and s.relaxed, 30.0); wake(); p.max_hp = 1e7
	p.teleport(ground(0, -112)); await secs(2.5); p.hp = 1e7; var n := await bolts(8.0); check(n == 0 and p.hp == 1e7, "at the last front line nobody is shot at (%d bolts)" % n)
	p.teleport(ground(0, -132)); n = await bolts(8.0); check(n > 4 and p.hp < 1e7 - 100.0, "standing still at -132: %d bolts, %.0f damage" % [n, 1e7 - p.hp])
	# Before the line you can dodge, past it you cannot.
	await secs(2.0); p.hp = 1e7; p.teleport(ground(-20, Terrain.DREAD - 4.0)); p.bot_look(-PI / 2.0, 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1)); n = 0; var missed := 0; var flying: Array = []
	for k in 432:
		if k == 360: idle()
		await get_tree().physics_frame; p.hp = maxf(p.hp, 5e6); if k < 360 and k % 80 == 0: p.bot_look(PI / 2.0 * (1.0 if (k / 80) % 2 else -1.0), 0.0)
		for o in flying: if not g._bolts.has(o): n += 1; missed += int((o.b as Vector3).distance_to(p.global_position) > DreadGate.BLAST)
		flying = g._bolts.duplicate()
	check(n > 4 and missed == 0, "running past the line: %d bolts landed, %d missed" % [n, missed]); var did := 1e7 - p.hp; check(absf(did - n * DreadGate.HURT) < DreadGate.HURT * 1.5, "every bolt lands in full: %.0f damage of %.0f" % [did, n * DreadGate.HURT])
	# Relax Mode.
	wake(false); p.hp = 1e7; p.teleport(ground(0, -132)); n = await bolts(5.0); check(n == 0, "Relax Mode is a ceasefire up to the line (%d bolts)" % n)
	p.teleport(ground(0, Terrain.DREAD - 4.0)); n = await bolts(5.0); check(n > 3, "and not beyond it (%d bolts)" % n)
	# Buildings and soldiers.
	p.teleport(ground(0, 26)); await secs(1.5); var w := b.place_free("steel_wall", Vector3(30, 0, -128)); n = await bolts(4.0); check(n == 0 and w.hp == w.max_hp(), "buildings are left alone in Relax Mode"); wake(); w.hp = 1e6; n = await bolts(5.0); check(n > 0 and w.hp < 1e6, "and shelled outside it (%.0f)" % (1e6 - w.hp)); b.ev_removed(w.uid, false)
	b.place_free("barracks", Vector3(0, 0, -116), 0, 1); b.place_free("rally_flag", Vector3(0, 0, -134)); for x: Building in b.buildings.values(): x.hp = 1e9
	await secs(8.0); var low := 1e9; var m0: Soldier = Game.units._men[0]
	for k in 300: m0.pos = ground(0, -136); await get_tree().physics_frame; low = minf(low, m0.hp / m0.max_hp if m0.st != Soldier.St.DEAD else 0.0)
	check(low < 1.0, "soldiers sent up there are shot at (lowest %.0f%%)" % (low * 100.0)); await sweep()
	# Down players are left alone.
	p.hp = 1e7; p.teleport(ground(0, -140)); await secs(0.5); p.max_hp = 100; p.hp = 100; p.take_damage(1e6, &"hit"); await secs(0.2); n = 0; var fell := p.downed; for k in 120: await get_tree().physics_frame; if p.downed and not p.dead: n = maxi(n, g.towers.filter(func(t: Dictionary) -> bool: return t.len > 0.0 and t.peer == 1).size())
	check(fell and n == 0, "nobody shoots at the fallen (%d bolts)" % n)
	await until(func() -> bool: return not p.downed and not p.dead, 30.0); await secs(4.0); p.max_hp = 1e7; p.hp = 1e7

## No legal place to farm from.
func _camp() -> void:
	var blind: Array[Vector2] = []
	for x in range(-49, 50, 2):
		for z in range(int(Terrain.TOP) + 1, int(Terrain.FRONT_MAX) - 10, 2):
			if not DreadGate.spots().any(func(t: Vector2) -> bool: return t.distance_to(Vector2(x, z)) < DreadGate.RANGE): blind.append(Vector2(x, z))
	check(blind.is_empty(), "every step past %.0f is under a tower %s" % [Terrain.FRONT_MAX - 10.0, str(blind.slice(0, 4))])
	# The furthest a building may go, whatever the relays do.
	await sweep(); wake(false); p.teleport(ground(0, 26)); await steps(3); var chain := 0
	for k in 10: if b.place_free("citadel", Vector3([-20.0, 0.0, 20.0][k % 3], 0, maxf(b.front() - 8.0, Terrain.FRONT_MAX - 8.0))): chain += 1
	check(b.front() == Terrain.FRONT_MAX, "relays carry the line to %.0f and no further" % b.front())
	var top := 0.0; var hot: Array[String] = []
	for id: String in DB.buildings:
		if DB.buildings[id].preplaced: continue
		for x in range(-46, 47, 4):
			for z in range(-150, -116, 2):
				var spot := b.snap(Vector3(x, 0, z), id, 0)
				if b.why_not(id, spot, 0) == "": top = minf(top, spot.z); if DreadGate.spots().any(func(t: Vector2) -> bool: return t.distance_to(Vector2(spot.x, spot.z)) < DreadGate.RANGE) and not id in hot: hot.append(id)
	check(top > Terrain.DREAD + 15.0, "nothing can be placed north of %.0f" % top); note("can be placed within the towers' reach: %s" % str(hot))
	await sweep()

func _end() -> void:
	Game.objectives.taken = 0  # The second guardian halves their fire once the canyon is won.
	wake(); p.hp = 1e7; p.teleport(ground(0, -140)); await secs(3.0); var had := await bolts(3.0); GameState.set_phase(GameState.Phase.VICTORY); await steps(2); check(g.fallen, "the towers fall with the Colossus"); var hp := p.hp; var n := await bolts(5.0)
	check(had > 0 and n == 0 and p.hp >= hp, "and never shoot again (%d before, %d after)" % [had, n])
