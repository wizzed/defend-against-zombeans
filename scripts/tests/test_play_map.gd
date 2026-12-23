extends PlayKit
## The valley itself: zombies that never arrive, players who fall out of it.

func play() -> void:
	if want("stuck"): await _stuck()
	if want("edge"): await _edge()

## Every ring, every tier: does everybody arrive?
func _stuck() -> void:
	for sd in [3, 21]:
		await fresh(1_000_000, sd); wake(); b.damage(1, 0.0); hall().hp = 1e9; p.teleport(ground(0, 9)); p.set_physics_process(false)
		var ids := []
		for k in 700:
			var a := k * 2.39996; var r := 60.0 + 170.0 * sqrt(k / 700.0); var at := Vector2(cos(a), sin(a)) * r
			# The canyon: from every corner of the hill and the way down, cliffs and props included.
			if Terrain.canyon(): at = Vector2(fposmod(k * 7.31, 95.0) - 47.5, lerpf(Terrain.TOP + 14.0, -44.0, k / 700.0))
			ids.append(h.spawn(k % 5, at.x, at.y))
		var was := {}; var stood := {}
		for t in 110:
			await secs(1.0); hall().hp = 1e9; p.hp = p.max_hp
			for i: int in ids:
				if h.live[i] == 0: continue
				var at := Vector2(h.px[i], h.pz[i]); if at.length() < 16.0: was.erase(i); stood.erase(i); continue
				if was.has(i) and was[i].distance_to(at) < 1.0: stood[i] = stood.get(i, 0) + 1
				else: was[i] = at; stood[i] = 0
		var bad := stood.keys().filter(func(i: int) -> bool: return stood[i] > 30 and Vector2(h.px[i], h.pz[i]).length() > 24.0)
		check(bad.is_empty(), "seed %d: nobody stands still for half a minute (%d do) %s" % [sd, bad.size(), str(bad.slice(0, 6).map(func(i: int) -> String: return "%s t%d block %d" % [h.pos_of(i), h.tier[i], h.nav.block[h.cell[i]]]))])
		var home := ids.filter(func(i: int) -> bool: return h.live[i] == 1 and Vector2(h.px[i], h.pz[i]).length() < 24.0).size()
		check(home > ids.size() * 0.97, "seed %d: %d of %d stand at the hall after 110 s" % [sd, home, ids.size()])
		p.set_physics_process(true)

## Runs at the cliffs and into everything. No holes, no traps.
func _edge() -> void:
	if Terrain.canyon(): await _edge_canyon(); return
	await fresh(); wake(false); Economy.bank.usd = 0; var bad := []; p.set_gear("boots", 3)
	for k in 24:
		var a := k * TAU / 24.0; p.teleport(ground(cos(a) * 205.0, sin(a) * 205.0)); await steps(3); p.bot_look(atan2(-cos(a), -sin(a)), 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1))
		for j in 12: p.bot_press("jump"); await secs(0.5)
		idle(); await secs(0.5); var at := p.global_position; var r := Vector2(at.x, at.z).length()
		if r > 238.0 or at.y < Game.terrain.height_at(at.x, at.z) - 0.6: bad.append("%.0f deg r %.0f y %.1f" % [rad_to_deg(a), r, at.y])
		p.bot_look(atan2(cos(a), sin(a)), 0.0); p.bot_move(Vector2(0, -1)); await secs(1.5); idle(); if p.global_position.distance_to(at) < 3.0: bad.append("%.0f deg stuck" % rad_to_deg(a))
	check(bad.is_empty(), "nobody leaves the map %s" % str(bad)); bad = []
	for k in 30:
		var a := k * 2.4; var to := ground(cos(a) * (40 + k * 5), sin(a) * (40 + k * 5)); p.teleport(ground(cos(a + 0.5) * (44 + k * 5), sin(a + 0.5) * (44 + k * 5)) + Vector3.UP); await steps(20)
		if not await walk(to, 3.0, 30.0): bad.append("%s stuck at %s" % [to, p.global_position])
	check(bad.size() <= 1, "walks across the map without getting stuck %s" % str(bad))

## Four cliffs, 60 runs at them with jumps and hovers. The towers shoot, so this one has nine lives and more.
func _edge_canyon() -> void:
	await fresh(); wake(false); Economy.bank.usd = 0; var bad := []; p.set_gear("boots", 3); p.max_hp = 1e8
	var runs: Array[Array] = []
	for k in 14: var z := lerpf(Terrain.TOP + 6.0, Terrain.BACK - 4.0, k / 13.0); runs.append([Vector2(42, z), Vector2(1, 0)]); runs.append([Vector2(-42, z), Vector2(-1, 0)])
	for k in 6: var x := -40.0 + k * 16.0; runs.append([Vector2(x, Terrain.BACK - 8.0), Vector2(0, 1)]); runs.append([Vector2(x, Terrain.TOP + 26.0), Vector2(0, -1)])
	for q in runs:
		var from: Vector2 = q[0]; var d: Vector2 = q[1]; p.hp = 1e8; p.teleport(ground(from.x, from.y)); await steps(3); p.bot_look(atan2(-d.x, -d.y), 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1)); p.bot_hold("jump", true)
		for j in 6: await secs(0.4); p.bot_hold("jump", j % 2 == 0)
		idle(); await secs(0.8); var at := p.global_position
		if not Terrain.inside(at.x, at.z, -0.7) or at.y < Game.terrain.height_at(at.x, at.z) - 0.6 or at.y > Game.terrain.height_at(at.x, at.z) + 8.0: bad.append("%s: %s" % [from, at])
		p.hp = 1e8; p.bot_look(atan2(d.x, d.y), 0.0); p.bot_move(Vector2(0, -1)); await secs(1.2); idle(); if p.global_position.distance_to(at) < 2.0: bad.append("%s stuck at %s" % [from, at])
	check(bad.is_empty(), "nobody leaves the canyon %s" % str(bad)); bad = []
	for k in 24:
		var z0 := lerpf(20.0, -140.0, k / 23.0); p.hp = 1e8; p.teleport(ground(-40 + (k * 37) % 80, z0) + Vector3.UP); await steps(20)
		var to := ground(-40 + (k * 53) % 80, z0 - 18.0); if not await walk(to, 3.0, 25.0): bad.append("%s stuck at %s" % [to, p.global_position])
	check(bad.size() <= 1, "walks up the canyon without getting stuck %s" % str(bad))
