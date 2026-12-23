extends PlayKit
## The canyon's edge from the inside, the growing village, and the land that heals. The same on two machines: test_build_feel_net.
func play() -> void:
	await _new()
	for part: Array in [["edge", _edge], ["town", _town], ["room", _room], ["land", _land], ["again", _again], ["spans", _spans]]:
		if want(part[0]): await _new(); await (part[1] as Callable).call()
func _new() -> void: await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e7; p.hp = 1e7; await steps(3)
func life() -> VillageLife: return Game.terrain.life
func shown(kind: int) -> int: return life()._items.filter(func(i: Dictionary) -> bool: return i.kind == kind and i.to > 0.5).size()
## Its size on screen. (Without a renderer a MultiMesh forgets what it was told.)
func drawn(it: Dictionary) -> bool: return it.s > 0.5
func hit(from: Vector3, to: Vector3) -> Dictionary: return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

## Every metre of the way round: rays for holes, then a player who pushes against the wall all the way and jumps.
func _edge() -> void:
	var ring: Array[Vector2] = []
	if Terrain.canyon():
		for k in range(int(Terrain.BACK) - 3, int(Terrain.TOP) + 3, -1): ring.append(Vector2(46.5, k))
		for k in range(46, -47, -1): ring.append(Vector2(k, Terrain.TOP + 3.5))
		for k in range(int(Terrain.TOP) + 4, int(Terrain.BACK) - 3): ring.append(Vector2(-46.5, k))
		for k in range(-46, 47): ring.append(Vector2(k, Terrain.BACK - 3.5))
	else:
		for k in 720: ring.append(Vector2.from_angle(k * TAU / 720.0) * (Terrain.VALLEY_R - 4.0))
	var holes: Array[Vector2] = []; var low: Array[Vector2] = []
	for q in ring:
		var out := Vector3(q.x, 0, q.y).normalized() if not Terrain.canyon() else (Vector3(signf(q.x), 0, 0) if absf(q.x) == 46.5 else Vector3(0, 0, signf(q.y)))
		# From chest height the way out ends in stone or a slope nobody climbs.
		var at := ground(q.x, q.y) + Vector3.UP * 1.4; var r := hit(at, at + out * 26.0); if r.is_empty(): holes.append(q)
		var top := Game.terrain.height_at(q.x + out.x * 17.0, q.y + out.z * 17.0) - at.y; if top < 6.0: low.append(q)
	check(holes.is_empty(), "no hole in %d places around the edge %s" % [ring.size(), str(holes.slice(0, 6))]); check(low.is_empty(), "and high ground behind it %s" % str(low.slice(0, 6)))
	# Walk it. Pushing outward at 45 degrees, sprinting, with a jump now and then.
	if Game.dread: Game.dread.process_mode = PROCESS_MODE_DISABLED
	var stuck: Array[Vector2] = []; var gone: Array[Vector3] = []; var high := 0.0; var dist := 0.0; var bumps: Array[Vector2] = []; p.set_gear("boots", 2)
	var way: Array = [[Vector3(44, 0, 36), Vector3(0, 0, -1), Vector3(1, 0, 0), 230.0], [Vector3(44, 0, -194), Vector3(-1, 0, 0), Vector3(0, 0, -1), 88.0], [Vector3(-44, 0, -194), Vector3(0, 0, 1), Vector3(-1, 0, 0), 230.0], [Vector3(-44, 0, 36), Vector3(1, 0, 0), Vector3(0, 0, 1), 88.0]] if Terrain.canyon() else [[Vector3(232, 0, 0), Vector3.ZERO, Vector3.ZERO, 1400.0]]
	for leg: Array in way:
		p.teleport(ground(leg[0].x, leg[0].z)); await steps(4); var start := p.global_position; var last := p.global_position; var slow := 0; var t := 0; var mark := start; var mark_t := 0
		while t < 60 * 300:
			t += 1; var me := p.global_position; var along: Vector3 = leg[1]; var out: Vector3 = leg[2]; if not Terrain.canyon(): out = Vector3(me.x, 0, me.z).normalized(); along = Vector3(-out.z, 0, out.x)
			var go := (along + out * (0.8 if t % 240 < 170 else 0.0)).normalized()
			if slow > 30: go = (along - out * 0.6).normalized()
			p.bot_look(atan2(-go.x, -go.z), 0.0); p.bot_move(Vector2(0, -1)); p.bot_hold("sprint", true); p.stamina = 1.0
			if t % 90 == 0: p.bot_press("jump")
			await get_tree().physics_frame
			var v := Vector2(p.global_position.x - me.x, p.global_position.z - me.z).length(); dist += v; slow = slow + 1 if v < 0.02 else maxi(0, slow - 2)
			# No progress for 3 s: something juts out. Fine, as long as one can walk away from it.
			if absf((me - mark).dot(along)) > 3.0 or me.distance_to(mark) > 8.0: mark = me; mark_t = t
			elif t - mark_t > 180:
				bumps.append(Vector2(me.x, me.z)); if not await walk(ground(me.x - out.x * 9.0, me.z - out.z * 9.0), 1.5, 5.0): stuck.append(Vector2(me.x, me.z))
				var on := me - out * 5.0 + along * 7.0; p.teleport(ground(on.x, on.z)); await steps(3); mark = p.global_position; mark_t = t; slow = 0
			high = maxf(high, p.global_position.y - Game.terrain.height_at(p.global_position.x, p.global_position.z))
			if not Terrain.inside(p.global_position.x, p.global_position.z, 0.3) or p.global_position.y < Game.terrain.height_at(p.global_position.x, p.global_position.z) - 0.6: gone.append(p.global_position)
			if (Terrain.canyon() and absf((p.global_position - start).dot(along)) > float(leg[3]) - 4.0) or (not Terrain.canyon() and dist > 1400.0): break
		idle(); check(t < 60 * 300, "leg %s walked in %.0f s" % [leg[0], t / 60.0])
	check(stuck.size() == 0, "nowhere to get stuck %s" % str(stuck)); check(gone.is_empty(), "no way out or under %s" % str(gone.slice(0, 3))); note("%.0f m walked, never higher than %.1f m above the ground. Had to walk round something at %s" % [dist, high, bumps])
	# Rocket boots and jump pads: still inside.
	p.set_gear("boots", 3); var far := -INF
	for k in 12:
		var a := k * TAU / 12.0; var at := Vector3(cos(a) * 44.0, 0, -80.0 + sin(a) * 110.0) if Terrain.canyon() else Vector3(cos(a), 0, sin(a)) * 230.0; at = Terrain.hold(at, 4.0); p.teleport(ground(at.x, at.z)); await steps(2); var out := Vector3(signf(at.x), 0, 0) if Terrain.canyon() else at.normalized()
		p.launch(out * 24.0 + Vector3.UP * 16.0); await secs(2.0); far = maxf(far, Terrain.rim(p.global_position.x, p.global_position.z))
		await until(func() -> bool: return p.is_on_floor(), 4.0); if not p.is_on_floor(): gone.append(p.global_position)
	check(far < 0.0 and gone.is_empty(), "thrown at the wall 12 times, still inside (%.1f m)" % far)
	# Zombies cross the whole length too.
	wake(); h.clear(); var ids: Array[int] = []; for k in 40: ids.append(h.spawn(1, lerpf(-44, 44, k / 39.0) if Terrain.canyon() else cos(k * TAU / 40) * 225.0, Terrain.DREAD - 4.0 if Terrain.canyon() else sin(k * TAU / 40) * 225.0))
	await secs(9.0); var idle_n := 0; for i in ids: if h.alive(i) and h.bits[i] & HordeManager.S_ATTACK == 0 and Vector2(h.vx[i], h.vz[i]).length() < 0.15: idle_n += 1
	check(idle_n <= 2, "zombies along the edge keep moving (%d of 40 stand still)" % idle_n)

func _town() -> void:
	var town: Array[int] = []; var folk: Array[int] = []; Game.siren._set_relaxed(true)
	for lv in 4:
		if lv > 0: cmd(&"build", &"cmd_upgrade", [1])
		if hall().level != lv + 1: note("the hall stops at level %d" % hall().level); break
		await secs(7.0); town.append(shown(VillageLife.Kind.TOWN)); folk.append(shown(VillageLife.Kind.FOLK)); check(life()._items.all(func(i: Dictionary) -> bool: return drawn(i) == (i.to > 0.5)), "level %d: what should be there is drawn, the rest is not" % (lv + 1))
	var grows := true; for k in town.size() - 1: grows = grows and town[k + 1] > town[k] and folk[k + 1] > folk[k]
	check(grows and town.size() >= 3, "things by hall level %s, people %s" % [town, folk])
	wake(); await secs(9.0); var brave := life()._items.filter(func(i: Dictionary) -> bool: return i.kind == VillageLife.Kind.FOLK and i.to > 0.5).all(func(i: Dictionary) -> bool: return i.brave); check(brave, "with the Siren on only those up on the cliffs stay out"); wake(false); await secs(3.0); check(shown(VillageLife.Kind.FOLK) == folk[-1], "and they come back")

## Decorations make way for buildings and return.
func _room() -> void:
	for k in 3: cmd(&"build", &"cmd_upgrade", [1])
	await secs(8.0); var was := life()._items.map(func(i: Dictionary) -> float: return i.to)
	var bad: Array[String] = []; var tried := 0
	for id: String in ["wood_wall", "gatling", "mortar", "watchtower"]:
		for it in life()._items.filter(func(i: Dictionary) -> bool: return i.to > 0.5 and not i.cells.is_empty() and i.kind != VillageLife.Kind.BLIGHT and b.border_distance(i.at) < -3.0).slice(0, 60):
			var at := b.snap(it.at, id, 0); if b.why_not(id, at, 0) != "": continue
			tried += 1; var paid := purse(); cmd(&"build", &"cmd_place", [id, at, 0]); var x := b.building_at(at); if x == null: bad.append("refused " + it.id); continue
			await secs(0.7); for o in life()._items: if o.to > 0.5 and o.at.y > -1.0 and x.edge_distance(o.at) < 0.05 and not o.cells.is_empty(): bad.append("%s inside %s" % [o.id, id])
			cmd(&"build", &"cmd_undo"); await secs(0.35)
			if not Economy.bank == paid: bad.append("money")
			if tried % 4 == 0 and tried > 40: break
	await secs(2.0); var lost := 0; for k in was.size(): if life()._items[k].to != was[k]: lost += 1
	check(bad.is_empty() and tried > 20, "%d buildings on top of things: they step aside %s" % [tried, str(bad.slice(0, 4))]); check(lost == 0, "and all return (%d missing)" % lost)
	# Two buildings side by side, one goes: nothing pops up inside the other.
	bad.clear(); var pairs := 0
	for rot in [0, 1, 2, 3]:
		for it in life()._items.filter(func(i: Dictionary) -> bool: return i.to > 0.5 and i.cells.size() > 0 and b.border_distance(i.at) < -4.0 and i.kind != VillageLife.Kind.BLIGHT).slice(0, 40):
			var arm := BuildSystem.wall_arm(rot); var a := b.snap(it.at, "wood_wall", rot); if b.why_not("wood_wall", a, rot) != "": continue
			var c := b.snap(a + arm * 2.0, "wood_wall", rot); if b.why_not("wood_wall", c, rot) != "": continue
			pairs += 1; var x := b.place_free("wood_wall", a, rot); var y := b.place_free("wood_wall", c, rot)
			await steps(40); for o in life()._items: if o.to > 0.5 and not o.cells.is_empty() and maxf(deep(x, o.at), deep(y, o.at)) > 0.3: bad.append("%s in a new wall (rot %d)" % [o.id, rot])
			for z: Building in [x, y]:
				var other := y if z == x else x; b.ev_removed(z.uid, false); await steps(20)
				for o in life()._items: if o.to > 0.5 and not o.cells.is_empty() and deep(other, o.at) > 0.3: bad.append("%s in a wall (rot %d)" % [o.id, rot])
				if z == x: x = b.place_free("wood_wall", a, rot)
			for z: Building in b.of_kind("wall").duplicate(): b.ev_removed(z.uid, false)
			await steps(16)
			if pairs % 12 == 0: break
	check(bad.is_empty() and pairs > 10, "%d pairs of walls, one sold: %s" % [pairs, str(bad.slice(0, 4)) if not bad.is_empty() else "clear"])
func purse() -> Dictionary: return Economy.bank.duplicate()
## Metres inside the footprint. Brushing against a slanted wall is fine.
func deep(x: Building, at: Vector3) -> float: var q := x.to_local(at); return minf(x.data.size.x * 0.5 - absf(q.x), x.data.size.y * 0.5 - absf(q.z))

func _land() -> void:
	await secs(1.0); var bloom := shown(VillageLife.Kind.BLOOM); var blight := shown(VillageLife.Kind.BLIGHT); var was := life()._items.map(func(i: Dictionary) -> float: return i.to if i.kind >= VillageLife.Kind.BLOOM else 0.0); var glow := _glows()
	var relays: Array[Building] = []; var steps_b: Array[int] = [bloom]; var steps_t: Array[int] = [blight]
	for z: float in ([-36.0, -54.0, -72.0, -90.0] if Terrain.canyon() else [-44.0, -88.0]): relays.append(b.place_free("relay", ground(2, z))); await secs(6.5); steps_b.append(shown(VillageLife.Kind.BLOOM)); steps_t.append(shown(VillageLife.Kind.BLIGHT))
	var up_ok := true; for k in steps_b.size() - 1: up_ok = up_ok and steps_b[k + 1] > steps_b[k] and steps_t[k + 1] < steps_t[k]
	check(up_ok, "relay by relay it flowers %s and the thorns go %s" % [steps_b, steps_t])
	var odd := 0; for it in life()._items: if not it.blocked and it.kind == VillageLife.Kind.BLIGHT and it.to > 0.5 and b.border_distance(it.at) < -7.0: odd += 1
	check(odd == 0, "no thorns well inside the border (%d)" % odd); if Terrain.canyon(): check(_glows() == 1 and glow == 0, "the guardian beside taken land lights up (%d)" % _glows())
	b.grace = 0.0  # The 20 s the land holds are test_objectives' business.
	for x in relays: b.damage(x.uid, 1e6)
	await secs(7.5); var now := life()._items.map(func(i: Dictionary) -> float: return i.to if i.kind >= VillageLife.Kind.BLOOM else 0.0); var diff := 0; for k in now.size(): if now[k] != was[k]: diff += 1
	check(diff == 0 and _glows() == glow, "all relays lost: the land is as it was (%d differ)" % diff)
	# Quick changes in the middle of the sweep.
	for k in 6: var x := b.place_free("relay", ground(2, -36 if Terrain.canyon() else -44)); await secs(0.7); b.damage(x.uid, 1e6); await secs(0.4)
	await secs(7.5); now = life()._items.map(func(i: Dictionary) -> float: return i.to if i.kind >= VillageLife.Kind.BLOOM else 0.0); diff = 0; for k in now.size(): if now[k] != was[k]: diff += 1
	check(diff == 0 and life()._items.all(func(i: Dictionary) -> bool: return drawn(i) == (i.to > 0.5)), "back and forth in a hurry ends right (%d differ)" % diff)
func _glows() -> int: var w := Game.terrain.scenery.wall; return 0 if w == null else w.guardians.filter(func(g: Dictionary) -> bool: return g.glow != null and g.glow.visible).size()

## Six runs one after the other, on both maps in turn.
func _again() -> void:
	var here := GameState.map; var counts: Array = []; await secs(1.0); GameState.map = here
	for k in 6:
		await _new(); await secs(1.0); if k % 2 == 1: b.place_free("relay", ground(2, -36)); await secs(1.0)
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), GameState.kills_milestone.get_connections().size(), GameState.phase_changed.get_connections().size(), get_tree().root.find_children("*", "VillageLife", true, false).size(), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	note("nodes, orphans, listeners, listeners, villages, resources: %s" % str(counts)); var a: Array = counts[1]; var z: Array = counts[5]
	check(z[0] <= a[0] + 12 and z[1] <= a[1] + 4, "no nodes left behind (%d then %d, orphans %d then %d)" % [a[0], z[0], a[1], z[1]]); check(z[2] == a[2] and z[3] == a[3] and z[4] == 1, "nobody listens from the grave"); check(z[5] <= a[5] + 60, "no pile of meshes (%d then %d)" % [a[5], z[5]])
	var other := &"ring" if here == &"canyon" else &"canyon"
	RunFlow.start(77, 1_000_000, other); await steps(6); grab(); await secs(1.0); check(Terrain.canyon() == (other == &"canyon") and life()._items.size() > 100 and (Game.terrain.scenery.wall != null) == Terrain.canyon(), "straight into the other map"); GameState.map = here; RunFlow.start(77, 1_000_000, here); await steps(6); grab(); await secs(0.5); check(GameState.map == here and life()._items.size() > 100, "and back")

func _spans() -> void:
	if not Terrain.canyon(): check(Game.terrain.scenery.wall == null, "no canyon wall in the valley"); return
	var w := Game.terrain.scenery.wall; check(w._spans.size() == 2 and w._spans.all(func(q: Dictionary) -> bool: return q.node.visible), "three bridges stand"); Game.siren.level = 6; GameState.kills = GameState.goal - 1; GameState.add_kills(1); await secs(1.0)
	check(await until(func() -> bool: return is_instance_valid(Game.bosses.colossus), 40.0), "the Colossus comes"); var c: BigEnemy = Game.bosses.colossus
	if c == null: return
	var broke: Array[float] = []
	for q in w._spans: c.global_position = Vector3(0, Game.terrain.height_at(0, q.z), q.z); await secs(0.6); if not q.node.visible: broke.append(q.z)
	check(broke.size() == 2, "it goes through all of them %s" % str(broke)); await secs(2.0); await _new(); check(Game.terrain.scenery.wall._spans.all(func(q: Dictionary) -> bool: return q.node.visible), "a new run has them again")
