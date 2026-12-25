extends PlayKit
## Reasons to go outside: each objective by hand, carrying goods home, zones taken on foot, the recall, the grace before the line
## falls back, craters as sources, and nowhere to hide from the horde. Both maps: --map=ring or canyon, --only=<part>.
var o: Objectives

func play() -> void:
	for part: Array in [["kinds", _kinds], ["carry", _carry], ["spots", _spots], ["zones", _zones], ["grace", _grace], ["recall", _recall], ["share", _share], ["save", _save], ["sources", _sources], ["spurs", _spurs], ["ends", _ends]]:
		if want(part[0]): await _new(); await (part[1] as Callable).call()

func _new() -> void:
	await fresh(); rich(); o = Game.objectives; wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7; o._next_at = 1e9
## Somewhere outside with nothing in the way, d metres from the edge of the base.
func out(d: float, x := -34.0) -> Vector3: return ground(x, b.front() - d) if Terrain.canyon() else ground(0.6 * (28.0 + d), 0.8 * (28.0 + d))
func home() -> Vector3: return ground(3, 14)
## Holds E until it is done. False when nothing happened.
func hold_e(uid: int, t := 8.0) -> bool:
	p.bot_hold("interact", true); var ok := await until(func() -> bool: return not o.items.has(uid), t); p.bot_hold("interact", false); await steps(2); return ok

func _kinds() -> void:
	for k in Objectives.ROVING:
		await _new(); var at := out(20.0); var uid := o.open(k, at); await steps(3)
		check(o.items.has(uid) and o.view._nodes.has(uid) and o.items[uid].pos == at, "%s opens where it should" % k)
		var need := float(Objectives.cfg().hold[k]); p.teleport(at + Vector3(2.8, 0.3, 0)); await secs(0.4)
		check(p._target.get("kind", "") == "goal" and is_equal_approx(p._target.hold, need), "%s: the prompt says '%s'" % [k, p._target.get("text", "")])
		var t0 := o.clock; var bank := Economy.bank.duplicate(); check(await hold_e(uid) and o.clock - t0 > need - 0.1, "%s takes %.1f s by hand" % [k, o.clock - t0])
		var l := o.load_of(1); check(not l.is_empty() and Economy.bank == bank, "%s: on the back, not in the bank: %s" % [k, l])
		if k == "raid": check(o._rally_on and o.rate_at(Vector3.ZERO) >= 0.25 and o.driven.is_empty(), "its fall rallies the guns and frees the lane")
		if k == "crater": check(o.shut(at.x, at.z) and (not Terrain.canyon() or o.shut_gate(-28.0)), "nothing comes from there for a while")
		p.teleport(home()); await secs(0.5); var paid := true
		for r in l: if r != "crate": paid = paid and Economy.bank[r] == bank[r] + l[r]
		check(paid and o.load_of(1).is_empty(), "%s: banked at home" % k)
	await _new(); var r := o.open("raid", out(20.0)); await steps(2); check(o.driven.size() > 8, "a Dread Banner drives on %d cells" % o.driven.size()); o.items[r].until = 0.0; await secs(0.6); check(not o.items.has(r) and o.driven.is_empty(), "nobody came: it is gone")

func _carry() -> void:
	var at := out(30.0); p.teleport(at); await steps(2); o.carry(1, {"usd": 4600}); var bank := Economy.bank.duplicate(); await secs(1.0); check(Economy.bank == bank and o.load_of(1) == {"usd": 4600}, "goods stay on the back outside")
	p.max_hp = 100.0; p.hp = 100.0; p.take_damage(500.0, &"hit"); await secs(0.6); check(p.downed and o.load_of(1).is_empty(), "knocked down: they are gone from the back")
	var bag := o.items.values().filter(func(q: Dictionary) -> bool: return q.kind == "bag"); check(bag.size() == 1 and bag[0].pos.distance_to(at) < 4.0 and Economy.bank == bank, "and lie where you fell")
	await until(func() -> bool: return not p.downed, 12.0); p.max_hp = 1e7; p.hp = 1e7
	if bag.size() == 1: p.teleport(bag[0].pos + Vector3(1.5, 0.3, 0)); await secs(0.3); check(await hold_e(bag[0].uid) and o.load_of(1) == {"usd": 4600}, "picked up again"); p.teleport(home()); await secs(0.5); check(Economy.bank.usd == bank.usd + 4600, "and brought home")
	# Salvage obeys the same rule, and what lies outside fills up again.
	var n := -1; for i in Game.terrain.nodes.size(): if Game.terrain.nodes[i].res == "cor": n = i; break
	p.teleport(Game.terrain.nodes[n].pos + Vector3(2, 0.3, 0)); await steps(3); bank = Economy.bank.duplicate(); cmd(&"terrain", &"cmd_harvest", [n]); check(Economy.bank == bank and o.load_of(1).get("usd", 0) == Game.terrain.worth(n), "salvage is carried too"); p.teleport(home()); await secs(0.5); check(Economy.bank.usd == bank.usd + Game.terrain.worth(n), "and banked")
	o._refill(); check(not Game.terrain.nodes[n].taken, "the fissure has filled up again")

## A whole run of them: legal places, further out as you go, better near the enemy.
func _spots() -> void:
	# A draw may find nothing, then the game just tries again later (half of all seeds have one or more in 60).
	var bad: Array[String] = []; var none := 0; var near := 0.0; var far := 0.0
	for k in 60:
		var kind: String = Objectives.ROVING[k % 5]; o.done = 0 if k < 30 else 20; var q := o.find_spot(kind)
		if q == Vector3.INF: none += 1; continue
		o._last_pos = q; var d := b.border_distance(q); if k < 30: near += d / 30.0
		else: far += d / 30.0
		if d < 10.0 or not Terrain.inside(q.x, q.z, 5.0) or Terrain.on_spur(q.x, q.z) or (Terrain.canyon() and q.z < Terrain.DREAD): bad.append("%s at %s" % [kind, q])
	check(bad.is_empty() and none <= 6, "60 places, all legal %s, %d draws without one" % [str(bad.slice(0, 4)), none]); check(far > near + 15.0, "each one done sends the next further out (%.0f m, later %.0f m)" % [near, far])
	check(Objectives.prize("raid", 1.0, 4).usd > Objectives.prize("raid", 0.0, 4).usd and Objectives.prize("wreck", 0.5, 6).usd > Objectives.prize("wreck", 0.5, 1).usd, "more near the enemy, more later in the run")
	o._next_at = 0.0; await secs(1.0); check(o.roving() == 1, "they open by themselves"); for k in 6: o._next_at = 0.0; await secs(0.5)
	check(o.roving() == o.want(), "and never more than %d at once" % o.want())
	p.teleport(out(60.0)); await steps(2); var far_one := h.spawn(0, p.global_position.x + 5.0, p.global_position.z); h.last_hit[far_one] = 1; h.bits[far_one] |= HordeManager.S_AWAKE
	check(h._share(far_one, HordeManager.Src.PLAYER) > 1.2 and h._share(far_one, HordeManager.Src.TURRET) == 1.0, "and the horde pays it: x%.2f by hand, x1 by a gun tower" % h._share(far_one, HordeManager.Src.PLAYER)); h.clear()
	check(Objectives.danger_pay(1) > 1.2 and Objectives.danger_pay(1) <= 1.5 and Objectives.danger_pay(0) == 1.0, "kills out here pay x%.2f" % Objectives.danger_pay(1)); p.teleport(home()); await steps(2); check(Objectives.danger_pay(1) == 1.0, "and x1 at home")

func _zones() -> void:
	if not Terrain.canyon(): check(o.held_line() == -INF and o.items.is_empty(), "no zones in the valley"); return
	check(o.items.size() == 12 and o.taken == 0, "twelve flags in four zones"); check(o.items.values().all(func(q: Dictionary) -> bool: return not (o.view._nodes[q.uid].node as Node3D).find_children("Rim", "MeshInstance3D", true, false).is_empty()), "each with an outline"); var gifts: Array[int] = []
	s.level = 1
	# By hand first: the Meadow falls to somebody who runs out, and the line stays where it is until a relay stands. A flag further
	# out can be pulled down before it.
	for q in o.items.values().filter(func(q: Dictionary) -> bool: return q.zone == 1).slice(0, 1):
		p.teleport(q.pos + Vector3(2.2, 0.3, 0)); await secs(0.3); check(o.near == 1 and o._told.has(1) and o.view.listed(q), "whoever walks into a zone is told, and sees its flags"); var says: String = p._target.get("text", ""); check(says.contains("Pines: 3 left") and await hold_e(q.uid), "any flag can be pulled down: '%s'" % says); check(o.taken == 0 and o.flags_in(1) == 2 and o.next_zone() == 0, "the Pines have two left, the Meadow is next")
	for q in o.items.values().filter(func(q: Dictionary) -> bool: return q.zone == 0):
		p.teleport(q.pos + Vector3(2.2, 0.3, 0)); await secs(0.3); check(await hold_e(q.uid), "a banner falls")
	await steps(3); check(o.taken == 1, "the Meadow is taken by hand"); gifts.append(o.view._posts.size() + 10 * o.guardians().size())
	# Nothing can be built beyond the line, and only pulling flags moves it.
	for k in [1, 2, 3]:
		var line := b.front(); var out_there := b.snap(Vector3(6, 0, line - 7.0), "relay", 0)
		check(b.why_not("relay", out_there, 0) == BuildSystem.NOT_OURS and b.why_not("wood_wall", b.snap(Vector3(-8, 0, line - 7.0), "wood_wall", 0), 0) == BuildSystem.NOT_OURS, "nothing goes up beyond %.0f" % line)
		cmd(&"build", &"cmd_place", ["relay", b.snap(Vector3(6, 0, line + 9.0), "relay", 0), 0]); await steps(4); check(b.count("relay") == k and b.front() == line, "a relay inside it leaves it where it is")
		for q in o.items.values().filter(func(q: Dictionary) -> bool: return q.zone == k):
			p.teleport(q.pos + Vector3(2.2, 0.3, 0)); await secs(0.3); check(await hold_e(q.uid), "a flag of zone %d falls" % k)
		await steps(4); check(o.taken == k + 1 and b.front() < line - 8.0, "zone %d is ours: from %.0f to %.0f" % [k, line, b.front()]); gifts.append(o.view._posts.size() + 10 * o.guardians().size())
	check(gifts == [2, 12, 14, 24], "watch posts and guardians %s" % str(gifts)); check(b.front() <= Terrain.FRONT_MAX + 12.0, "the line is near its end (%.0f)" % b.front()); check(o.tower_rest() > 1.5 and o.rate_at(ground(-40, -44)) > 0.1, "the guardians work")
	# The posts shoot, the guardian slows.
	wake(); var at := ground(30, -62); var id := still(0, at.x, at.z, 50.0); await secs(4.0); check(not h.alive(id), "a watch post shot it")
	var z := still(1, -40, -48); o.view._pulse = 0.2; await steps(20); check(h.slow_t[z] > 0.0, "the guardian slows them")

func _grace() -> void:
	var q := Vector3(12, 0, Terrain.FRONT - 7.0) if Terrain.canyon() else Vector3(0, 0, -46.0); var r := b.place_free("relay", q); await steps(4); var edge := ground(q.x, q.z)
	if Terrain.canyon():
		b.damage(r.uid, 1e6); await secs(2.0); check(b.inside_border(edge) and b.failing.is_empty(), "a relay falls: won land stays won"); _names(); return
	check(b.inside_border(edge), "a relay holds its ground"); b.damage(r.uid, 1e6); await secs(2.0); check(b.inside_border(edge) and b.failing.size() == 1, "it fell: the ground still holds")
	b.place_free("relay", q); await secs(3.0); check(b.inside_border(edge) and b.failing.is_empty(), "rebuilt in time: nothing is lost"); b.damage(b.of_kind("relay")[0].uid, 1e6); b.clock += 298.0; await secs(1.0); check(b.inside_border(edge), "299 s"); await secs(1.5); check(not b.inside_border(edge), "after five minutes the line falls back")
	r = b.place_free("relay", q); await steps(3); cmd(&"build", &"cmd_sell", [r.uid]); await steps(3); check(not b.inside_border(edge), "one that is sold goes at once"); _names()
func _names() -> void:
	for x in ([Vector3(12, 0, -37), Vector3(-12, 0, -37), Vector3(12, 0, -58)] if Terrain.canyon() else [Vector3(0, 0, -44), Vector3(44, 0, 0), Vector3(0, 0, -84)]): b.place_free("relay", x)
	var names := Objectives.relay_names(b.of_kind("relay")).values(); note("relays are called %s" % str(names)); check(names.size() == 3 and names[0] != names[1] and names[1] != names[2] and names[0] != names[2] and not names.any(func(t: String) -> bool: return t.contains("1") or t.contains("2")), "every relay has a name of its own")

func _recall() -> void:
	p.teleport(home()); await secs(0.2); p.bot_hold("recall", true); await secs(3.5); check(p.global_position.distance_to(home()) < 2.0 and o.recall.cooldown == 0.0, "no recall at home"); p.bot_hold("recall", false)
	var far := out(45.0); p.teleport(far); await secs(0.2); p.bot_hold("recall", true); await secs(2.0); check(o.recall.progress() > 0.5 and p.global_position.distance_to(far) < 2.0, "two of three seconds"); p.take_damage(20.0, &"hit"); await secs(1.6); check(p.global_position.distance_to(far) < 3.0, "a blow breaks it"); await secs(3.5); check(b.inside_border(p.global_position), "held again: home"); p.bot_hold("recall", false)
	check(o.recall.cooldown > 25.0, "then it rests %.0f s" % o.recall.cooldown); p.teleport(far); await secs(0.2); p.bot_hold("recall", true); await secs(3.6); p.bot_hold("recall", false); check(p.global_position.distance_to(far) < 2.0, "and does nothing until then")
	var q := Vector3(-12, 0, Terrain.FRONT - 7.0) if Terrain.canyon() else Vector3(26, 0, 36); b.place_free("relay", q); await steps(4); var to := Recall.nearest(ground(q.x * 1.6, q.z * 1.6)); check(Vector2(to.x - q.x, to.z - q.z).length() < 4.0, "to the nearest relay, not always the hall")

## Two players on one host: the second one's goods are theirs, and the state survives the trip.
func _share() -> void:
	var at := out(20.0); o.open("wreck", at); o.open("crate", at + Vector3(0, 0, 30 if not Terrain.canyon() else -30)); o.carry(1, {"usd": 5}); o.ev_plug(at, 50.0); p.teleport(at); await steps(3)
	var a := o.net_state(); o.net_apply(bytes_to_var(var_to_bytes(a))); var c := o.net_state(); a.erase("fail"); c.erase("fail"); var same := str(a.items.map(func(r: Array) -> Array: return [r[0], r[1], r[2], r[4], r[6]])) == str(c.items.map(func(r: Array) -> Array: return [r[0], r[1], r[2], r[4], r[6]])); check(same and a.taken == c.taken and a.carried == c.carried and c.plugs.size() == 1, "a client is told everything")
	check(o.view._nodes.size() == o.items.size(), "and sees it"); var u: int = o.items.keys()[-1]; o.items[u].pos = at; Net.cmd_sender = 77; o.cmd_take(u); check(not o.items.has(u), "taken by somebody who has just left: no error"); Net.cmd_sender = 1; check(o.load_of(77).is_empty(), "nobody carries it")

func _save() -> void:
	if Terrain.canyon(): o.claim_to(-60.0)
	b.place_free("relay", Vector3(6, 0, -37) if Terrain.canyon() else Vector3(0, 0, -46)); o.open("raid", out(26.0)); o.done = 7; await secs(1.0); var line := b.front(); var d := RunSave.gather(); var n := o.items.size(); var tk := o.taken
	check(d.own.has("+Objectives") and d.net.sys.has(&"objectives"), "part of the save"); RunSave.restore(bytes_to_var(var_to_bytes(d))); await steps(5); grab(); o = Game.objectives; check(o.items.size() == n and o.taken == tk and o.done == 7 and absf(b.front() - line) < 0.1 and o.raids().size() == 1, "back as it was: %d objectives, %d zones, line %.0f" % [o.items.size(), o.taken, b.front()])
	# From before there were banners.
	d.net.sys.erase(&"objectives"); d.own.erase("+Objectives"); RunSave.restore(bytes_to_var(var_to_bytes(d))); await steps(5); grab(); o = Game.objectives; check(b.inside_border(ground(0, -46)), "an old save keeps the land around its relays (%.0f)" % b.front())

## The valley: everybody climbs out of a hole, no nearer than 40 m.
func _sources() -> void:
	if Terrain.canyon(): check(Game.terrain.sources().is_empty(), "the canyon has its gates"); return
	var src := Game.terrain.sources(); note("%d sources" % src.size()); var sides := [0, 0, 0, 0]; for q in src: sides[HudFront.side_of(Vector3(q.x, 0, q.y))] += 1
	check(sides.min() >= 7, "holes on every side %s" % str(sides)); Game.director.process_mode = PROCESS_MODE_INHERIT; s._set_relaxed(false); h.relaxed = false
	for v: int in [10, 100, 400]:
		s.level = 6; s.cmd_set_volume(v); h.clear(); Game.director.known = 900.0; var seen := {}; var close := 1e9; var stray := 0.0; var births := 0; var flat := 0
		for t in 60 * (40 if v == 10 else 14):
			await get_tree().physics_frame
			for i in HordeManager.MAX:
				if v > 200 and i % 7 != 0: continue
				if h.live[i] == 0: seen.erase(i); continue
				if seen.has(i): continue
				seen[i] = 1
				if h.rise[i] <= HordeManager.RISE - 0.2: continue
				births += 1; var at := Vector3(h.px[i], 0, h.pz[i]); close = minf(close, b.border_distance(at)); var d := 1e9
				for q in src: d = minf(d, Vector2(q.x - at.x, q.y - at.z).length() - q.z)
				stray = maxf(stray, d); if h.rise[i] <= 0.0: flat += 1
			p.hp = 1e7; hall().hp = 1e9
		check(births > 0 and close > 39.0 and flat == 0, "volume %d: %d climbed out, none nearer than %.0f m" % [v, births, close]); check(stray < (10.0 if v < 200 else 26.0), "and none further than %.0f m from a hole" % stray)

## The rocks: a way up, zombies that follow, walls that close over them, and a horde that goes round.
func _spurs() -> void:
	if not Terrain.canyon(): check(not Terrain.on_spur(21, -84), "no rocks in the valley"); return
	wake()
	for k in 3:
		var q := Terrain.SPURS[k]; var x := Terrain.SPUR_X * (1 if k % 2 == 0 else -1); p.teleport(ground(x, -q.x + 4.0)); await steps(5); check(await walk(ground(x, -(q.y + 3.0)), 1.5, 12.0) and p.global_position.y > ground(x, -q.x + 4.0).y + 2.0, "spur %d: one walks up the ramp" % k)
		var ids: Array[int] = []; for n in 12: ids.append(h.spawn(n % 5, x * 1.0 + (n - 6) * 2.4, -(q.z + 16.0))); h.hp[ids[-1]] = 1e6; h.rise[ids[-1]] = 0.0; h.stun_t[ids[-1]] = 0.0
		var hp := p.hp; var bit := await until(func() -> bool: return p.hp < hp - 5.0, 25.0); check(bit, "and the horde gets up there after you"); h.clear(); p.hp = 1e7
	# Down the middle, left and right of the rocks: nobody goes over the top on the way to the hall.
	p.teleport(home()); await steps(3); var ids2: Array[int] = []; for n in 90: ids2.append(h.spawn(n % 2, -44.0 + n, -125.0)); 
	var over := {}; for t in 60 * 26:
		await get_tree().physics_frame; hall().hp = 1e9; p.hp = 1e7
		if t % 10 == 0: for i in ids2: if h.live[i] == 1 and Terrain.spur(h.px[i], h.pz[i]) > 2.0: over[i] = 1
	check(over.size() < 9, "the horde goes round (%d of 90 went over)" % over.size()); h.clear()

## A wall from cliff to cliff, dragged like a player drags it, at every line the front stops on: nobody slips past at x = 48 to 50, and the rocks leave no hole.
func _ends() -> void:
	if not Terrain.canyon(): check(true, "no cliff ends in the valley"); return
	for q: Array in [[-30.0, 48], [-30.0, 46], [-50.0, 46], [-60.0, 48], [-72.0, 46], [-84.0, 46], [-94.0, 48], [-106.0, 46], [-118.0, 46]]:
		var want_line: float = q[0]; var end: float = q[1]
		await _new(); wake(); p.teleport(home())
		for k in 30:
			if b.front() <= want_line + 0.5: break
			b.place_free("relay", Vector3([-8.0, 8.0][k % 2], 0, maxf(b.front() - 7.0, want_line + 14.0)))
		await steps(3); var z := b.plan.line_z()
		for x: float in [-end, end]: cmd(&"build", &"cmd_place_run", ["steel_wall", b.snap(Vector3(x, 0, z), "steel_wall", 0), 0, 0 if x < 0.0 else 4, 13])
		await steps(2); var row := b.of_kind("wall").filter(func(w: Building) -> bool: return absf(w.position.z - z) < 1.1); var lo := 0.0; var hi := 0.0; for w: Building in row: w.hp = 1e9; lo = minf(lo, w.position.x - 2.0); hi = maxf(hi, w.position.x + 2.0)
		var ids: Array[int] = []; for k in 48: ids.append(h.spawn(k % 2, ((48.6 if k % 4 < 2 else 45.0) if k < 32 else Terrain.SPUR_X + k % 5 - 2) * (1 if k % 2 == 0 else -1), z - 8.0 - k % 6)); h.rise[ids[-1]] = 0.0; h.stun_t[ids[-1]] = 0.0
		var past := {}
		for t in 60 * 14:
			await get_tree().physics_frame
			for w in b.of_kind("wall"): w.hp = 1e9
			for i in ids: if h.live[i] == 1 and h.pz[i] > z + 1.2 and not past.has(i): past[i] = snappedf(h.px[i], 0.1)
		check(past.is_empty() and row.size() >= 24, "line %.0f: %d walls from %.0f to %.0f, %d got past, at x = %s" % [z, row.size(), lo, hi, past.size(), str(past.values().slice(0, 8))])
