extends PlayKit
## Lava Beans: a whole crowd out of the Colossus's belly, all around it, and every one of them after the nearest player.
func play() -> void:
	await fresh(1_000_000); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); BossIntro.mute = true
	GameState.kills = 1_000_000; Game.bosses.start_finale(); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0)
	var g := Game.bosses.active[0] as Colossus; await secs(4.0); g.global_position = ground(0, -80); g.rotation.y = PI; hall().hp = 1e12; p.max_hp = 1e9; p.hp = 1e9
	var at := ground(0, -44); p.teleport(at); h.clear(); g.hold(0.0); g._roar_t = 99.0; g._move_t = 99.0; g._hurl_t = 99.0; g._swat_t = 99.0; g._smash_t = 99.0; g._rage_t = 1e9; await secs(0.2); g.hp = g.max_hp * 0.92; await secs(2.0); check(g.act != &"erupt", "nothing above 90%"); g.hp = g.max_hp * 0.89
	check(await until(func() -> bool: return g.act == &"erupt", 6.0), "it holds its belly"); check(g.exposed("Crown"), "and bares the Crown meanwhile")
	await secs(1.6); check(h.var_counts[5] == 0, "still in the air"); await secs(3.0); var n: int = h.var_counts[5]; check(n > 180, "%d Lava Beans came down" % n)
	var ids: Array[int] = []; for i in HordeManager.MAX: if h.live[i] == 1 and h.variant[i] == 5: ids.append(i)
	check(ids.all(func(i: int) -> bool: return h.tier[i] == 1 and h.bossed[i] == 1 and h.bits[i] & 96 == 96), "Runners with both marks, not hurried by the Siren")
	# All the way across the field, further than anybody else notices a player.
	h.clear(); p.teleport(ground(-20, -30)); var far: Array[int] = []
	h.owned = true; for k in 40: far.append(h.spawn(1, 12.0 + k % 8 * 3.0, -138.0 - k / 8 * 3.0, 5, 0))
	h.owned = false; g.hold(30.0);
	var a: float = gap(far); await secs(6.0); var c: float = gap(far); check(c < a - 22.0, "from far away straight at the player: %.0f m, then %.0f m" % [a, c])
	p.teleport(ground(24, -34)); await secs(12.0); var d: float = gap(far); check(d < 14.0, "and after them when they move: %.0f m" % d)
	var hurt := p.hp; await secs(4.0); check(p.hp < hurt, "they hit: %.0f in 4 s" % (hurt - p.hp))
	# Somebody who runs straight on runs into it. One dash, 4.6 m, always has room to land between the discs.
	await until(func() -> bool: return not p.downed and not p.dead, 20.0); var burnt := 0; var before := 0.0; var least := 99
	for nth in 5:
		h.clear(); g.hold(0.0); g.begin_act(&"walk"); p.teleport(ground(-16, -40)); p.set_physics_process(false); p.hp = p.max_hp; await steps(3); g._dropped = 0; g.act = &"crush"; g.act_len = 99.0; g.act_t = float(BigEnemy.ACTS[&"crush"][1]) - 0.03; before = p.hp
		for k in 100:
			p.velocity = Vector3(8.0, 0, 0); var to := p.global_position + p.velocity / 60.0; to.y = Game.terrain.height_at(to.x, to.z); p.global_position = to; await steps(1)
			if k != 70: continue
			var wet: Array[Vector3] = []; for r: Node in g.get_parent().get_children(): if r is LavaRain: wet.append_array(Array(r._to))
			least = mini(least, range(32).filter(func(w: int) -> bool: var land := p.global_position + Vector3(cos(w * TAU / 32.0), 0, sin(w * TAU / 32.0)) * 4.6; return wet.all(func(o: Vector3) -> bool: return Vector2(o.x - land.x, o.z - land.z).length() > LavaRain.R + 0.2)).size())
		burnt += int(p.hp < before - 0.1 * p.max_hp); g.begin_act(&"walk"); p.set_physics_process(true); await secs(0.3)
	check(burnt == 5, "straight on is into the rain: %d of 5 times" % burnt); check(least >= 6 and least < 33, "and a dash gets out of it: %d of 32 directions at worst" % least)
	# The volley: one after another, at the player. Dodged, shot, or taken.
	h.clear(); g.hold(0.0); g._rage_t = 1e9; g._spat = 99; g._roar_t = 99.0; g.begin_act(&"walk"); p.teleport(ground(0, -48)); p.hp = p.max_hp; await secs(0.3); var hp0 := p.hp; g.do_act(&"pelt", p.global_position, g._long(&"pelt")); var flown := {}; var shot := 0
	for k in 60 * 8:
		await steps(1)
		for q in g._pelts.size():
			if g._pelts[q].on and not flown.has(q):
				flown[q] = g._t; if q >= 2: h.damage(g.horde_id, 50.0, 0, HordeManager.Src.PLAYER, 1, 0.0, "Rock%d" % q); shot += int(not g._pelts[q].on)
	check(flown.size() == 8 and flown[7] - flown[0] < 3.2, "eight boulders in %.1f s" % (flown.get(7, 99.0) - flown.get(0, 0.0))); check(shot == 6, "%d shot out of the air" % shot)
	check(hp0 - p.hp > 0.5 * p.max_hp and hp0 - p.hp < 1.2 * p.max_hp, "the two others hit somebody who stands still: %.0f%%" % ((hp0 - p.hp) / p.max_hp * 100.0)); check(not g.exposed("Rock0"), "all gone")
	# The rain: one drop after another, for seconds on end, painted, with room between them.
	for ph: int in [1, 2]:
		await until(func() -> bool: return not p.downed and not p.dead, 20.0); await secs(3.0); h.clear(); g.phase = ph; g.begin_act(&"walk"); p.teleport(ground(0, -48)); p.hp = p.max_hp; await secs(0.3); hp0 = p.hp; g.do_act(&"crush", p.global_position, g._long(&"crush")); var seen := {}; var tight := 0; var discs := 0; var first := -1.0; var last_at := 0.0; var most := 0
		for k in 60 * 10:
			await steps(1); var lying: Array[Vector3] = []
			for r: Node in g.get_parent().get_children():
				if not r is LavaRain: continue
				lying.append_array(Array(r._to).filter(func(o: Vector3) -> bool: return Vector2(o.x, o.z).distance_to(Vector2(p.global_position.x, p.global_position.z)) > 0.6))
				if not seen.has(r.get_instance_id()): seen[r.get_instance_id()] = true; discs += r._to.size(); last_at = k / 60.0; if first < 0.0: first = last_at
			most = maxi(most, lying.size()); for x in lying.size(): for y in x: if lying[x].distance_to(lying[y]) < LavaRain.R * 2.0 + 1.0: tight += 1
		var took: float = last_at - first; check(took > 3.0 and took < 6.3 and took / seen.size() < 0.35, "phase %d: %d drops in %.1f s, %d discs, %d at once at most" % [ph, seen.size(), took, discs, most]); check(tight == 0, "room between them (%d too close)" % tight)
		check(hp0 - p.hp > 0.6 * p.max_hp, "standing still costs %.0f%%" % ((hp0 - p.hp) / p.max_hp * 100.0))
	await _dodge(g)
	g.phase = 1; await until(func() -> bool: return not p.downed and not p.dead, 20.0)
	# What stands nearer is torn down first.
	h.clear(); p.teleport(ground(30, -20)); var hut := b.place_free("wood_wall", ground(-24, -60)); await secs(1.0); check(hut != null, "a wall far from the player"); var full := hut.hp; h.owned = true; for k in 12: h.spawn(1, -28.0 + k * 0.7, -70.0, 5, 0)
	h.owned = false; await secs(5.0); check(hut.dead or hut.hp < full, "they fall on the wall beside them (%.0f of %.0f)" % [hut.hp, full])
	# Saved and loaded they are still what they were.
	var was: int = h.var_counts[5]; var s := bytes_to_var(var_to_bytes(h.save_state())) as Dictionary; h.clear(); h.save_apply(s); check(h.var_counts[5] == was and was > 0, "%d after loading" % h.var_counts[5])
	# Shoot the Crown and nothing comes out.
	h.clear(); g.hold(0.0); g.begin_act(&"walk"); g._steady_t = 0.0; p.teleport(ground(g.global_position.x, g.global_position.z + 34.0)); g.rotation.y = PI; g.hp = g.max_hp * 0.89; g._spat = 0; await until(func() -> bool: return g.act == &"erupt", 6.0); await secs(0.4)
	for k in 12: h.damage(g.horde_id, g.max_hp * 0.002, 0, HordeManager.Src.PLAYER, 1, 0.0, "Crown")
	check(g.act == &"dazed", "a burst on the Crown stops it (%s)" % g.act); await secs(4.0); check(h.var_counts[5] == 0, "and nobody comes")
	# Four marks in one blow: one burst, and none of them comes later.
	h.clear(); g.begin_act(&"walk"); g._spat = 0; g._rage_t = 1e9; g.hp = g.max_hp * 0.40; var bursts := 0; var last := &""
	for k in 60 * 12:
		await steps(1); if g.act == &"erupt" and last != &"erupt": bursts += 1
		last = g.act
	check(bursts == 1, "skipping four marks: %d burst" % bursts); check(h.var_counts[5] < 300, "of the ordinary size (%d)" % h.var_counts[5])
	# Its rage: at some moment, never the same, however healthy it is.
	h.clear(); g.hp = g.max_hp; g._spat = 0; g._rage_t = INF; g.begin_act(&"walk"); await secs(0.3); var at_t := g._rage_t - g._t; check(at_t > 23.0 and at_t < 51.0, "enraged in %.0f s" % at_t); var other := {}; for k in 12: g._rage_t = INF; g._think(0.0); other[roundi(g._rage_t - g._t)] = true
	check(other.size() > 4, "another moment every time %s" % str(other.keys())); g._rage_t = g._t; await secs(1.0); check(g.phase == 2 and g.hp > g.max_hp * 0.99, "enraged at full health"); 
	# A drop that burnt a soldier used to stop every later one from ending: they burnt on for good.
	var one := Node3D.new(); var gone := Node3D.new(); add_child(one); LavaRain._burnt[one] = Engine.get_physics_frames() / 60.0 + 1.2; LavaRain._burnt[gone] = 0.0; gone.free()
	LavaRain.pour(g, g.global_position + Vector3.UP * 20.0, PackedVector2Array([Vector2(60, -60)])); await secs(LavaRain.AIR + 1.5)
	check(g.get_parent().get_children().filter(func(q: Node) -> bool: return q is LavaRain and q._t > LavaRain.AIR + 0.2).is_empty() and LavaRain._burnt.keys().all(func(k: Variant) -> bool: return typeof(k) != TYPE_OBJECT or is_instance_valid(k)), "a drop ends, soldiers burnt or not"); one.queue_free(); await _fight()

## Somebody who looks down and runs, 8 m a second, no dash: it can be done.
func _dodge(g: Colossus) -> void:
	for ph: int in [1, 2]:
		await until(func() -> bool: return not p.downed and not p.dead, 20.0); await secs(3.0); h.clear(); g.phase = ph; g.begin_act(&"walk"); p.teleport(ground(0, -44)); p.hp = p.max_hp; await secs(0.3); var hp0 := p.hp; g.do_act(&"crush", p.global_position, g._long(&"crush")); p.set_physics_process(false); var way := 0
		for k in 60 * 9:
			var falls: Array[Vector3] = []; for r: Node in g.get_parent().get_children(): if r is LavaRain: for o: Vector3 in r._to: falls.append(Vector3(o.x, o.z, LavaRain.AIR - r._t))
			var best := way; var least_bad := 1e9
			for q in 17:
				var w := (way + q) % 17; var d := Vector2.ZERO if w == 16 else Vector2.from_angle(w * TAU / 16.0) * 8.0; var bad := 0.0; var here := Vector2(p.global_position.x, p.global_position.z)
				for o in falls: if (here + d * o.z).distance_to(Vector2(o.x, o.y)) < LavaRain.R + 0.4: bad += 1.0
				if (here + d).distance_to(Vector2(0, -44)) > 16.0: bad += 0.5
				if bad < least_bad: least_bad = bad; best = w
			way = best; var go := Vector2.ZERO if way == 16 else Vector2.from_angle(way * TAU / 16.0) * 8.0; p.velocity = Vector3(go.x, 0, go.y); var to := p.global_position + p.velocity / 60.0; to.y = Game.terrain.height_at(to.x, to.z); p.global_position = to; await steps(1)
		p.set_physics_process(true); check(hp0 - p.hp < 0.5 * p.max_hp, "phase %d, dodging on foot costs %.0f%%" % [ph, (hp0 - p.hp) / p.max_hp * 100.0])

## What a burst does to somebody with a good gun who fights, and to somebody who just stands there.
func _fight() -> void:
	for lazy: bool in [true, false]:
		h.clear(); Game.bosses.active[0].hold(90.0); p.max_hp = 100.0; p.hp = 100.0; p.teleport(ground(0, -44)); if not "minigun" in Game.gadgets.loadout(1).weapons: Game.gadgets.loadout(1).weapons.append("minigun"); p.weapons.give("minigun")
		for q in 3: Game.gadgets.ev_upgraded(1, "minigun", q + 2)
		p.weapons.equip(DB.weapon("minigun").slot, "minigun"); p.weapons.refill(); (Game.bosses.active[0] as Colossus)._spill(); var low := 100.0; var t := 0.0
		await secs(2.0)
		while t < 20.0 and not p.downed:
			if lazy: await secs(0.5)
			else: await hunt(0.5)
			t += 0.5; low = minf(low, p.hp)
		note("%s: %s after %.0f s, lowest %.0f of %.0f, %d of them left" % ["standing still" if lazy else "fighting", "down" if p.downed else "up", t, low, p.max_hp, h.var_counts[5]]); if p.downed: await until(func() -> bool: return not p.downed and not p.dead, 20.0)

func gap(far: Array[int]) -> float:
	var s := 0.0; var m := 0
	for i in far: if h.live[i] == 1: s += Vector2(h.px[i] - p.global_position.x, h.pz[i] - p.global_position.z).length(); m += 1
	return s / maxi(m, 1)
