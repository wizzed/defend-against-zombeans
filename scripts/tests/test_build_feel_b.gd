extends "res://scripts/tests/test_build_feel.gd"
## The second half: taking back, fixing, group upgrades, moving the wall line, and proof that no order of clicks makes money.
func play() -> void:
	BuildSystem.homes = false
	await start()
	for part: Array in [["undo", _undo], ["fix", _fix], ["group", _group], ["move", _move], ["fuzz", _fuzz]]:
		if want(part[0]): await start(); await (part[1] as Callable).call()

func order(id: String, at: Vector3, rot: int, dir: int, n: int) -> void: cmd(&"build", &"cmd_place_run", [id, b.snap(at, id, rot), rot, dir, n])
func undo() -> void: cmd(&"build", &"cmd_undo")
func denied() -> String: var t: Array = Game.hud.messages._toasts; return t[-1].text if not t.is_empty() else ""
func hush() -> void: Game.hud.messages._toasts.clear()

func _undo() -> void:
	var at := Vector3(-14, 0, row_z()); var was := purse(); order("steel_wall", at, 0, 0, 6); check(walls().size() == 6 and b.plan.mine.n == 6, "6 walls, 6 to take back"); await secs(5.7); undo(); check(walls().is_empty() and same(purse(), was), "after 5.7 s all of it comes back")
	hush(); undo(); check(same(purse(), was) and denied() == "Nothing to take back", "but only once")
	order("steel_wall", at, 0, 0, 6); var paid := purse(); await secs(7.0); hush(); undo(); check(walls().size() == 6 and same(purse(), paid) and denied() == "Nothing to take back", "after 7 s it stays")
	await sweep(); order("steel_wall", at, 0, 0, 6); paid = purse(); b.damage(walls()[3].uid, 5.0); hush(); undo(); check(walls().size() == 6 and same(purse(), paid) and denied() != "", "not once one is bitten: '%s'" % denied())
	await sweep(); order("steel_wall", at, 0, 0, 6); cmd(&"build", &"cmd_upgrade", [walls()[0].uid]); paid = purse(); undo(); check(walls().size() == 6 and same(purse(), paid), "not once one is upgraded")
	await sweep(); order("steel_wall", at, 0, 0, 6); cmd(&"build", &"cmd_sell", [walls()[0].uid]); paid = purse(); undo(); check(walls().size() == 5 and same(purse(), paid), "not once one is sold")
	await sweep(); order("steel_wall", at, 0, 0, 6); b.damage(walls()[0].uid, 1e6); paid = purse(); undo(); check(walls().size() == 5 and same(purse(), paid), "not once one fell")
	# Orders come back newest first.
	await sweep(); was = purse(); order("wood_wall", at, 0, 0, 3); order("wood_wall", at + Vector3(12, 0, 0), 0, 0, 2); cmd(&"build", &"cmd_place", ["watchtower", b.snap(ground(1, 20), "watchtower", 0), 0]); check(b.buildings.size() == 9, "three orders"); undo(); check(b.count("watchtower") == 0 and walls().size() == 5, "newest first"); undo(); check(walls().size() == 3, "then the one before"); undo(); check(walls().is_empty() and same(purse(), was), "then the first, every coin back")
	# A swap gives the old wall back as it was.
	order("wood_wall", at, 0, 0, 3); var w := walls()[1]; up(w, 2); w.hp = w.max_hp() * 0.4; age(); was = purse(); var worth := b.sell_value(w); cmd(&"build", &"cmd_place_run", ["gate", w.position, 0, 0, 1]); check(b.count("gate") == 1, "a gate in a level 2 wall"); undo()
	var old: Building = walls().filter(func(x: Building) -> bool: return x.level == 2)[0] if walls().any(func(x: Building) -> bool: return x.level == 2) else null
	check(b.count("gate") == 0 and old != null and absf(old.ratio() - 0.4) < 0.01 and same(purse(), was), "taken back: level 2, 40% health, all the money"); check(old != null and same(b.sell_value(old), worth), "and worth what it was worth before (%s, was %s)" % [b.sell_value(old) if old else {}, worth])
	# Standing in the doorway when the wall comes back.
	await sweep(); order("steel_wall", at, 0, 0, 5); age(); w = walls()[2]; var spot := w.position; cmd(&"build", &"cmd_place_run", ["gate", spot, 0, 0, 1]); p.set_build_mode(false); p.teleport(spot + Vector3(0, 0.2, 0)); await secs(0.4); undo(); await secs(0.5); p.bot_look(0.0, 0.0); p.bot_move(Vector2(0, 1)); await secs(1.2); idle()
	# Which side they were let out on is up to the wall.
	if p.global_position.distance_to(spot) <= 1.6: p.bot_move(Vector2(0, -1)); await secs(1.2); idle()
	check(p.global_position.distance_to(spot) > 1.6, "a wall that comes back does not hold whoever stood in the gate (%.1f m away, %s, velocity %s)" % [p.global_position.distance_to(spot), p.global_position - spot, p.velocity])

func _fix() -> void:
	var at := Vector3(-14, 0, row_z()); order("steel_wall", at, 0, 0, 7); for x in walls(): up(x, 2)
	age(); var w := walls(); for k: int in [1, 2, 4]: b.damage(w[k].uid, 1e6)
	b.damage(w[5].uid, w[5].max_hp() * 0.5); w[6].hp = w[6].max_hp() * 0.75; w[6].last_hurt = -100.0; p.teleport(ground(0, row_z() + 12)); var me := p.global_position; await steps(4)
	hush(); var was := purse(); cmd(&"build", &"cmd_fix", [me, 34.0]); check(spent(was).is_empty() and walls().size() == 4 and denied() == "Not while they are attacking", "nothing is rebuilt while one is still under attack: '%s'" % denied()); await secs(4.2)
	var plan := b.plan.plan_fix(me, BuildPlan.HERE); check(plan.lost == 3 and plan.hot == 0 and plan.hurt == 2 and plan.wait == "", "4 s of peace: 3 lost, 2 broken (%d, %d, %d)" % [plan.lost, plan.hurt, plan.hot])
	var full: int = w[6].invested().usd; var want_usd := 3 * full + ceili(full * 0.1 * 0.25) + ceili(full * 0.05); was = purse(); cmd(&"build", &"cmd_fix", [me, 34.0]); check(walls().size() == 7 and walls().all(func(x: Building) -> bool: return x.level == 2), "all 7 stand again at level 2"); check(spent(was).usd == want_usd, "for the price of new ones and the wrench's 10%% ($%d, expected $%d)" % [spent(was).usd, want_usd]); check(w[5].ratio() > 0.999, "the one that was under attack is whole again"); check(w[6].ratio() > 0.999, "the broken one is whole")
	hush(); was = purse(); cmd(&"build", &"cmd_fix", [me, 34.0]); check(spent(was).is_empty() and denied() == "Nothing is broken here", "and then there is nothing to do")
	# Same price as the wrench.
	w = walls(); w[0].hp = w[0].max_hp() * 0.5; w[0].last_hurt = -100.0; was = purse(); for k in 60: b.heal(w[0].uid, 50.0)
	check(absi(int(spent(was).get("usd", 0)) - ceili(full * 0.05)) <= 1, "the wrench asks the same ($%d)" % spent(was).get("usd", 0))
	# Reach: the whole village.
	await sweep(); b.plan.lost.clear(); var far := b.place_free("wood_wall", ground(-20, 14)); var near := b.place_free("wood_wall", ground(12, 14)); b.damage(far.uid, 1e6); b.damage(near.uid, 1e6); cmd(&"build", &"cmd_fix", [ground(16, 14), BuildPlan.HERE]); check(walls().size() == 2, "one order for the whole village (%d stand)" % walls().size())
	# Not enough for all: holes first.
	await sweep(); b.plan.lost.clear(); Economy.bank.usd = 60; for k in 4: var x := b.place_free("wood_wall", ground(-14 + k * 4, row_z())); b.damage(x.uid, 1e6)
	was = purse(); cmd(&"build", &"cmd_fix", [me, 34.0]); check(walls().size() == 2 and Economy.bank.usd == 10, "$60 closes two holes of four, $%d left" % Economy.bank.usd); undo(); check(walls().is_empty() and same(purse(), was), "and that can be taken back"); check(b.plan.lost.size() == 4, "the holes are still remembered (%d of 4)" % b.plan.lost.size())
	# The Armory.
	rich(); b.plan.lost.clear(); b.damage(b.of_kind("armory")[0].uid, 1e7); await steps(3); check(b.count("armory") == 0, "the Armory falls"); cmd(&"build", &"cmd_fix", [ground(-6, -6), 34.0]); check(b.count("armory") == 1, "and is rebuilt"); undo(); was = purse(); cmd(&"build", &"cmd_fix", [ground(-6, -6), 34.0]); check(b.count("armory") == 1, "also after changing your mind in between")
	# Through a save: the bytes on disk, then a build system that has forgotten them.
	await sweep(); b.plan.lost.clear(); for k in 3: var y := b.place_free("wood_wall", ground(-14 + k * 4, row_z()), 0, 2); b.damage(y.uid, 1e6)
	b.plan.lost[0].t -= 200.0; p.teleport(ground(0, row_z() + 9)); var disk: Dictionary = bytes_to_var(var_to_bytes(b.save_state())); var had := b.plan.lost.duplicate(true); b.plan.lost.clear(); b.clock += 40.0; b.save_apply(disk); check(b.plan.lost == had, "a save remembers what was lost, where, how good it was and when"); p.select_building("wood_wall"); await secs(0.5); check(b.ghost._memo.size() == 3, "it shows as ghosts (%d)" % b.ghost._memo.size()); p.set_build_mode(false); cmd(&"build", &"cmd_fix", [me, 34.0]); check(walls().size() == 3 and walls().all(func(q: Building) -> bool: return q.level == 2), "and can be rebuilt")
	disk.erase("lost"); b.save_apply(disk); check(b.plan.lost.is_empty(), "an older save without the list loads too")
	# Five minutes later nobody remembers.
	await sweep(); b.plan.lost.clear(); var x := b.place_free("wood_wall", ground(-14, row_z())); b.damage(x.uid, 1e6); b.plan.lost[0].t -= 301.0; hush(); cmd(&"build", &"cmd_fix", [me, 34.0]); check(walls().is_empty(), "losses older than 5 minutes stay lost")

func _group() -> void:
	var at := Vector3(-14, 0, row_z()); order("wood_wall", at, 0, 0, 7); var t1 := b.place_free("watchtower", ground(-1, row_z() + 6)); var t2 := b.place_free("watchtower", ground(1, row_z() + 6)); await steps(3)
	var w := walls(); up(w[0]); up(w[1], 2); p.teleport(ground(0, row_z() + 13)); p.select_building("wood_wall"); await secs(0.3); await over(w[5].position); await secs(0.4)
	check(p.orders.name == "this line" and p.orders.up.total == 6, "aimed at the line: 6 of 7 can go up (%s, %d)" % [p.orders.name, p.orders.up.total]); var was := purse(); p.bot_hold("build_upgrade", true); await secs(0.6); p.bot_hold("build_upgrade", false); await steps(3)
	var levels := walls().map(func(x: Building) -> int: return x.level); check(levels == [3, 3, 2, 2, 2, 2, 2], "one level each %s" % str(levels)); var c1 := DB.building("wood_wall").upgrade_cost(1); var c2 := DB.building("wood_wall").upgrade_cost(2); check(int(spent(was).usd) == 5 * int(c1.usd) + int(c2.usd), "for the sum of the single prices ($%d)" % spent(was).usd); check(t1.level == 1 and t2.level == 1, "towers are left alone")
	# Money for some: weakest first.
	for x in walls(): b._set_level(x, 1)
	b._set_level(walls()[0], 2); Economy.bank = {"usd": int(c1.usd) * 2 + 1}; cmd(&"build", &"cmd_upgrade_many", [BuildPlan.uids(walls())]); levels = walls().map(func(x: Building) -> int: return x.level); check(levels == [2, 2, 2, 1, 1, 1, 1] and Economy.bank.usd == 1, "short of money: weakest first, whole levels only %s, $%d left" % [levels, Economy.bank.usd])
	rich(); await over(t1.position); await secs(0.4); check(p.orders.name == "every Watchtower in view" and p.orders.up.total == 2, "aimed at a tower: %s, %d" % [p.orders.name, p.orders.up.total])
	was = purse(); cmd(&"build", &"cmd_upgrade_many", [PackedInt32Array([1, 2, 3, 99999, -4, t1.uid, t1.uid, t1.uid])]); check(b.town_hall.level == 1 and t1.level == 2 and same(spent(was), DB.building("watchtower").upgrade_cost(1)), "the hall, strangers and repeats in the list do nothing")

func _move() -> void:
	if not Terrain.canyon():
		var x := b.place_free("wood_wall", ground(-14, -19)); hush(); var before := purse(); cmd(&"build", &"cmd_move_line", [x.uid]); check(x.position == b.buildings[x.uid].position and spent(before).is_empty() and denied() != "", "no line to move here: '%s'" % denied())
		p.select_building("wood_wall"); await steps(20); check(p.orders.move.is_empty(), "and none is offered"); return
	var z := row_z(); order("steel_wall", Vector3(-46, 0, z), 0, 0, 24); age(); var w := walls(); cmd(&"build", &"cmd_place_run", ["gate", w[11].position, 0, 0, 1]); age(); w = walls(); up(w[0], 3); up(w[1], 2); w[2].hp = w[2].max_hp() * 0.3; var n := w.size()
	var had := {}; for x in w: had[x.uid] = [x.level, x.hp, x.position.x]
	await steps(3); check(b.plan.plan_move(null).why != "", "on the front already: '%s'" % b.plan.plan_move(null).why); await secs(3.0)
	# With zombies chewing on it.
	wake(); for k in 24: h.spawn(k % 3, -22.0 + k * 1.9, z - 3.0)
	check(await until(func() -> bool: return w.any(func(x: Building) -> bool: return not x.dead and b.clock - x.last_hurt < 0.5), 15.0), "zombies are chewing on it"); hush(); b.place_free("relay", ground(4, -36)); await steps(6)
	var plan := b.plan.plan_move(null); check(plan.walls == n and plan.dz < -8.0 and plan.why == "", "a relay: the line can move %d m" % plan.dz); check(denied().contains("moves %d walls" % n), "and the player is told: '%s'" % denied())
	var fee := 0; for x in w: fee += int(x.invested().usd) - int(b.sell_value(x, false).usd)
	check(int(plan.cost.usd) == fee, "20%% of what they cost: $%d" % fee)
	b.damage(w[7].uid, 1e6); w = walls(); n = w.size(); had.clear(); for x in w: had[x.uid] = [x.level, x.hp, x.position.x]
	var was := purse(); var cells := PackedInt32Array(); for x in w: cells.append_array(x.cells)
	plan = b.plan.plan_move(null); cmd(&"build", &"cmd_move_line", [0]); check(same(spent(was), plan.cost), "moved for the price shown: %s" % spent(was)); var line := b.plan.line_z(); check(w.all(func(x: Building) -> bool: return x.position.z == line and had[x.uid] == [x.level, x.hp, x.position.x]), "same walls, levels and damage, now at %.0f" % line)
	check(Array(cells).all(func(c: int) -> bool: return h.nav.block[c] == 0), "the old place is open"); var shut := true; for x in w: for c in x.cells: shut = shut and h.nav.block[c] != 0
	check(shut and w.all(func(x: Building) -> bool: return b.nearest(x.position, 1.0) == x and x.body != null and absf(x.body.global_position.z - line) < 0.1), "the new one is shut, for zombies and people")
	hush(); undo(); check(same(purse(), was) and w.all(func(x: Building) -> bool: return absf(x.position.z - z) < 0.1), "and it can be taken back for all of it"); undo(); check(same(purse(), was), "once")
	cmd(&"build", &"cmd_move_line", [w[0].uid]); await secs(5.0); h.clear(); await steps(3); check(walls().size() >= n - 3, "life goes on for 5 s with zombies between the lines (%d of %d stand)" % [walls().size(), n]); var hole: Vector3 = b.plan.lost[-1].pos if not b.plan.lost.is_empty() else Vector3.ZERO; check(absf(hole.z - line) < 1.0, "holes moved along (%.0f)" % hole.z)
	# Someone stands where it should land; no money; things in the way.
	b.place_free("relay", ground(4, -54)); await steps(5); line = b.plan.line_z(); p.set_build_mode(false); p.teleport(ground(walls()[0].position.x, line)); await steps(3); was = purse(); hush(); cmd(&"build", &"cmd_move_line", [0]); check(spent(was).is_empty() and denied() == "Step off the new line first", "with somebody there: '%s'" % denied()); p.teleport(ground(0, 12)); await steps(3)
	Economy.bank = {"usd": 3}; hush(); var z2 := walls()[0].position.z; cmd(&"build", &"cmd_move_line", [0]); check(walls()[0].position.z == z2 and Economy.bank.usd == 3, "no money, no move: '%s'" % denied()); rich()
	var block := b.place_free("barracks", ground(walls()[1].position.x, line)); await steps(3); plan = b.plan.plan_move(null); was = purse(); cmd(&"build", &"cmd_move_line", [0]); check(plan.stay >= 1 and same(spent(was), plan.cost) and walls().any(func(x: Building) -> bool: return x.position.z == z2) and walls().any(func(x: Building) -> bool: return x.position.z == line), "something in the way: %d stay behind, the rest go" % plan.stay); b.ev_removed(block.uid, false)
	# The front falls back again.
	b.grace = 0.0  # The 20 s it holds are test_objectives' business.
	for x: Building in b.of_kind("relay").duplicate(): b.damage(x.uid, 1e6)
	await steps(6); plan = b.plan.plan_move(null); check(plan.dz == 0.0 and plan.why != "", "relays lost: the front stays where the flags were (%s)" % plan.why); was = purse(); cmd(&"build", &"cmd_move_line", [0]); check(same(spent(was), plan.cost) and walls().any(func(x: Building) -> bool: return x.position.z == row_z()), "which works the same way")
	var over_top := 0; for x in walls(): for y in walls(): if x.uid < y.uid and BuildSystem.boxes_touch(x.position, x.data.size, x.yaw(), y.position, y.data.size, y.yaw(), 0.4): over_top += 1
	check(over_top == 0, "nothing landed inside anything else (%d)" % over_top)

## Wealth: the bank plus what everything standing would sell for. No click may ever raise it above where it started,
## nor the bank plus everything ever paid for what stands.
func _fuzz() -> void:
	var ids: Array[String] = ["wood_wall", "wood_wall", "steel_wall", "titan_wall", "gate", "spikes", "watchtower"]; var bad: Array[String] = []; var done := {}
	for round_n in 6:
		await sweep(); seed(100 + round_n); wake(round_n % 2 == 1); b.plan._orders.clear(); b.plan.lost.clear()
		if Terrain.canyon(): b.place_free("relay", ground(4, -36))
		for k in 10: b.place_free(["wood_wall", "steel_wall"][k % 2], ground(-20 + k * 4, row_z()), 0, 1 + k % 3)
		age(); await steps(2); rich(); var sell0 := _wealth(false); var paid0 := _wealth(true); var log: Array[String] = []
		for k in 220:
			var what: String = ["run", "run", "run", "undo", "undo", "sell", "up", "many", "fix", "move", "wait", "hurt"][randi() % 12]; var all := walls(); all.append_array(b.of_kind("hazard")); all.append_array(b.of_kind("turret")); var x: Building = all[randi() % all.size()] if not all.is_empty() else null; var ran := purse(); done[what] = int(done.get(what, 0)) + 1
			match what:
				"run":
					var id: String = ids[randi() % ids.size()]; var at: Vector3 = x.position if x and randf() < 0.7 else ground(randf_range(-24, 24), randf_range(-40, 20)); var rot := randi() % 8; what += " " + id
					if BuildPlan.can_run(DB.building(id)): cmd(&"build", &"cmd_place_run", [id, at, rot, randi() % 8, randi_range(1, 8)])
					else: cmd(&"build", &"cmd_place", [id, at, rot])
				"undo": undo()
				"sell": if x: cmd(&"build", &"cmd_sell", [x.uid])
				"up": if x: cmd(&"build", &"cmd_upgrade", [x.uid])
				"many": cmd(&"build", &"cmd_upgrade_many", [BuildPlan.uids(walls().slice(0, 6))])
				"fix": cmd(&"build", &"cmd_fix", [ground(0, row_z() + 6), 34.0])
				"move":
					if Terrain.canyon() and randf() < 0.3 and b.count("relay") > 0: b.ev_removed(b.of_kind("relay")[0].uid, false)
					elif Terrain.canyon() and b.count("relay") == 0: b.place_free("relay", ground(4, -36)); b.of_kind("relay")[0].placed_at = -1000.0
					cmd(&"build", &"cmd_move_line", [x.uid if x and randf() < 0.5 else 0])
				"wait": await secs(randf_range(0.1, 2.5))
				"hurt": if x: b.damage(x.uid, x.max_hp() * randf_range(0.1, 1.1))
			log.append(what)
			for r: Dictionary in [{"n": "sale value", "was": sell0, "now": _wealth(false)}, {"n": "money paid", "was": paid0, "now": _wealth(true)}]:
				for q: String in Economy.KEYS: if int(r.now[q]) > int(r.was[q]): bad.append("round %d step %d %s: %s of %s rose by %d after %s" % [round_n, k, what, r.n, q, int(r.now[q]) - int(r.was[q]), log.slice(-4)]); sell0 = _wealth(false); paid0 = _wealth(true); break
			for q: String in Economy.KEYS: if int(Economy.bank[q]) < 0: bad.append("negative " + q)
			if bad.size() > 4: break
	check(bad.is_empty(), "1,300 random clicks never make a coin %s" % "\n      ".join(bad)); note("what was clicked: %s" % done)
	var twice := {}; for x: Building in b.buildings.values(): twice[x.uid] = true
	check(twice.size() == b.buildings.size() and b.of_kind("wall").all(func(x: Building) -> bool: return b.buildings.get(x.uid) == x), "the books agree with what stands")
func _wealth(paid: bool) -> Dictionary:
	var out := purse()
	for x: Building in b.buildings.values(): if x.data.kind != "relay": BuildPlan.add(out, x.invested() if paid else b.sell_value(x))
	return out
