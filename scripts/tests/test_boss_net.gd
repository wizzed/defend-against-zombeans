extends "res://scripts/tests/test_crew_net.gd"
## The two bosses with a trick, on two machines: both see the mole go down and come up in the same place, and the guest's bullet sets off
## the bombs. Whoever joins in the middle sees it right. tools/pair_test.sh test_boss_net 27875 [ring]
func big() -> BigEnemy: return Game.bosses.active[0] if not Game.bosses.active.is_empty() else null
func play() -> void:
	Game.args["order"] = "1"; seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host: check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8
	if host: hall().hp = 1e9; cmd(&"siren", &"cmd_set_volume", [10])
	check(await soon(func() -> bool: return not h.relaxed), "the horn is on"); Game.director.process_mode = PROCESS_MODE_DISABLED
	var mine := str(range(6).map(func(k: int) -> Array: return BossManager.who_at(k))); _tell.rpc("order", mine); check(await hear("order") == mine, "the same bosses on both machines: %s" % mine)
	await _mole(); await _bombs(); await meet("bye"); await wait(0.5)

func _mole() -> void:
	p.teleport(ground(4 if host else -4, -36)); await meet("mole")
	if host: h.clear(); Game.bosses.spawn_miniboss("burrower", ground(0, -72))
	check(await soon(func() -> bool: return big() != null), "the Tunnel Digger is here"); var x := big(); if host: x.max_hp *= 1000.0; x.hp = x.max_hp
	check(await soon(func() -> bool: return x.buried, 40.0), "it goes down"); await wait(0.4); check(not x.model.visible and x._mound.visible, "a mound on this machine")
	check(await soon(func() -> bool: return x.act == &"emerge", 15.0), "it comes up"); check(x._later.size() > 0, "painted here"); _tell.rpc("at", x.act_to); var at: Vector3 = await hear("at"); check(at.distance_to(x.act_to) < 0.1, "in the same place")
	check(await soon(func() -> bool: return x.opened() and not x.buried, 6.0) and x.model.visible, "open, on both")
	if not host: await wait(0.2); check(x.exposed("Lamp"), "lamp on")
	await meet("up")
	if not host:
		check(await soon(func() -> bool: return x.buried, 30.0), "down again"); Net.leave(); await wait(1.0); await _join(); await _arrive(); p.max_hp = 1e8; p.hp = 1e8; check(big() != null and big().kind == "burrower", "whoever comes back finds it")
		var y := big(); var bad := 0.0; var worst := 0.0; var heard := {}
		for i in 400:
			await wait(0.05); _ask.rpc_id(1); if _said.has("low"): heard[_said.low] = true
			bad = bad + 0.05 if _said.has("low") and _said.low != y.buried and y.act != &"emerge" else 0.0; worst = maxf(worst, bad)
		check(worst < 1.3 and heard.size() == 2, "and sees it where the host does (%.1f s apart at worst)" % worst)
	else: check(await soon(func() -> bool: return mate() == null, 60.0), "the guest goes"); check(await soon(func() -> bool: return mate() != null, 60.0), "and comes back")
	await meet("mole done"); if host: Game.bosses.host_event(&"ev_die", [big().uid])
	check(await soon(func() -> bool: return Game.bosses.active.is_empty(), 6.0), "it falls on both")
@rpc("any_peer", "call_remote", "reliable")
func _ask() -> void: if big() and mate(): _tell.rpc("low", big().buried)

func _bombs() -> void:
	await wait(5.0); p.teleport(ground(6 if host else 0, -44)); await meet("bombs")
	if host: h.clear(); Game.bosses.spawn_miniboss("juggler", ground(0, -72))
	check(await soon(func() -> bool: return big() != null), "the Bomb Juggler is here"); var x := big() as BombJuggler; if host: x.struck = true
	check(await soon(func() -> bool: return x.act == &"juggle" and x._bombs[0].on, 40.0), "bombs over its head"); await wait(0.5); var hp := x.max_hp  # Nobody but the guest shoots, and maybe already has.
	if not host:
		# One bullet at a time, straight at the nearest bomb, the way a gun would find it.
		for i in 30:
			if x.act == &"dazed": break
			for o in x._bombs:
				if not o.on or o.t > -0.1: continue
				var from := p.eye_pos(); var hit := h.raycast(from, (o.node.global_position - from).normalized(), 90.0, 1)
				if not hit.is_empty() and String(hit[0].part).begins_with("Bomb"): cmd(&"horde", &"cmd_hits", [PackedInt32Array([hit[0].id]), PackedFloat32Array([10.0]), 0, 0.0, PackedStringArray([hit[0].part])]); break
			await wait(0.1)
	check(await soon(func() -> bool: return x.act == &"dazed", 12.0), "the guest shoots one: it reels here"); await wait(0.4); check(x._bombs.all(func(o: Dictionary) -> bool: return not o.on or o.t > 0.0), "nothing left in its hands"); check(x.hp < hp - x.max_hp * 0.07, "and it is hurt (%.0f%%)" % ((hp - x.hp) / x.max_hp * 100.0))
	await meet("boom"); if host: Game.bosses.host_event(&"ev_die", [x.uid])
	check(await soon(func() -> bool: return Game.bosses.active.is_empty(), 6.0), "it falls on both")
