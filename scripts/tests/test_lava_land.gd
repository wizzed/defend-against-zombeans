extends PlayKit
## The Siren bursts and the land goes flat and turns to lava, see LavaLand: what stood on it is gone, what is built stays where it was,
## people, zombeans, coins and bodies all agree on the new ground. --map=ring|canyon
func tall() -> float:
	var worst := 0.0
	for q: Array in Land.rocks:
		var s: Vector4 = q[1]; worst = maxf(worst, Game.terrain.height_at(q[0], -s.y - 1.0) - Game.terrain.height_at(float(q[0]) + 8.0, -s.y - 1.0))
	return worst
func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	if Game.flag("size"): GameState.size = StringName(Game.arg("size"))
	await fresh(); rich(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e9; var t := Game.terrain; var can := Terrain.canyon()
	var tower := b.place_free("watchtower", ground(8, -24)); var ty := tower.position.y; var under := t.height_at(8, -24)
	var spot := Vector3(Land.rocks[0][0], 0, -(Land.rocks[0][1] as Vector4).y - 1.0) if can else Vector3(0, 0, -190)
	var was := t.height_at(spot.x, spot.z); if can: check(tall() > 2.0, "rocks before: %.1f m" % tall()); p.teleport(ground(spot.x, spot.z)); Game.loot.drop(ground(spot.x + 1.0, spot.z), "usd", 5); await secs(1.0)
	var trees := t.scenery._props.filter(func(q: Dictionary) -> bool: return not q.off).size(); check(t.lava == null, "%d things stand about" % trees)
	Game.bosses.start_finale(); await secs(0.2); check(t.lava != null and not t.lava.done, "it begins with the burst")
	var t0 := Time.get_ticks_usec(); t.lava._apply(); var one := (Time.get_ticks_usec() - t0) / 1000.0; t0 = Time.get_ticks_usec(); t.lava.finish(); note("a step takes %.1f ms, the last one %.0f ms, %d cells" % [one, (Time.get_ticks_usec() - t0) / 1000.0, t.lava._cells.size()])
	check(await until(func() -> bool: return Game.bosses.colossus != null, 12.0) and t.lava.done, "done before he comes"); var x := Game.bosses.colossus
	var left := t.scenery._props.filter(func(q: Dictionary) -> bool: return not q.off).size(); check(left < trees * 0.6, "%d still stand" % left)
	if can:
		check(tall() < 0.3, "rocks after: %.2f m" % tall()); var top := 0.0
		for z in range(60, 148): top = maxf(top, absf(t.height_at(0, -z) - t.height_at(0, -z - 2.0)))
		check(top < 0.5, "no step higher than %.2f m on the way" % top); var far := absf(x.global_position.z) - absf(Game.director.land_z); check(far > 50.0 or x.global_position.z < Terrain.DREAD, "he starts %.0f m behind their first area" % far)
	else: check(x.hall_distance() > 180.0, "he starts %.0f m away" % x.hall_distance())
	check(is_equal_approx(tower.position.y, ty) and absf(t.height_at(8, -24) - under) < 0.05, "the tower stands as it stood")
	x.hold(60.0); await secs(1.5); var low := t.height_at(spot.x, spot.z); check(absf(p.global_position.y - t.height_at(p.global_position.x, p.global_position.z)) < 0.6, "you stand on it (%.1f m, before %.1f)" % [low, was])
	var worst := 0.0
	for k in 40:
		var at := Vector3(randf_range(-40, 40), 0, randf_range(-140, -45)); var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 20.0, 1))
		if not hit.is_empty() and hit.collider.name == "Ground": worst = maxf(worst, absf(hit.position.y - t.height_at(at.x, at.z)))
	check(worst < 0.2, "bodies and pictures agree within %.2f m" % worst)
	var off := 0.0
	for c in FlowField.N * FlowField.N: var q := FlowField.cell_pos(c); if Terrain.inside(q.x, q.y): off = maxf(off, absf(h.nav.height[c] - t.height_at(q.x, q.y)))
	check(off < 0.1, "so do the zombeans"); var i := h.spawn(0, spot.x + 6.0, spot.z - 3.0); await secs(0.5); check(i < 0 or h.live[i] == 0 or absf(h.pos_of(i).y - t.height_at(h.px[i], h.pz[i])) < 2.0, "and walk on it")
