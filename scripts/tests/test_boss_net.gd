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
	await _mole(); await _bombs(); await _cards(); await _lava(); await meet("bye"); await wait(0.5)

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

## Several of him: the same ones in the same places on both, nothing gives him away, and the guest can find him by the numbers alone.
func _cards() -> void:
	await wait(5.0); p.teleport(ground(6 if host else 0, -40)); await meet("cards")
	if host: h.clear(); Game.bosses.spawn_miniboss("poker", ground(0, -72))
	check(await soon(func() -> bool: return big() != null), "the Poker Bean is here"); var x := big() as PokerBean; if host: x.struck = true; x._trick_t = 0.0; x._crew_t = 99.0
	check(await soon(func() -> bool: return Game.bosses.active.size() == PokerBean.FAKES + 1, 40.0) and PokerBean.trick(), "three of him"); await wait(0.6)
	var all := {}; for y: BigEnemy in Game.bosses.active: all[y.uid] = [Vector2(y.global_position.x, y.global_position.z), y.display_name, y.act]
	_tell.rpc("cards", all); var other: Dictionary = await hear("cards")
	check(other.size() == all.size() and all.keys().all(func(u: int) -> bool: return other.has(u) and other[u][0].distance_to(all[u][0]) < 1.5 and other[u][1] == all[u][1]), "in the same places here and there"); await meet("cards seen")
	if not host:
		# One shot each, and only the numbers that come back.
		var lost := {}
		for y: PokerBean in Game.bosses.active.duplicate(): var was := y.hp; cmd(&"horde", &"cmd_hits", [PackedInt32Array([y.horde_id]), PackedFloat32Array([100.0]), 0, 0.0, PackedStringArray(["Body"])]); await wait(0.8); lost[y] = was - y.hp
		var guess: PokerBean = lost.keys()[0]; for y: PokerBean in lost: if lost[y] < lost[guess]: guess = y
		check(not guess.fake and lost.values().all(func(v: float) -> bool: return v > 0.0), "the smallest number is the real one: %s" % str(lost.values()))
		for k in 60:
			if not PokerBean.trick(): break
			cmd(&"horde", &"cmd_hits", [PackedInt32Array([guess.horde_id]), PackedFloat32Array([guess.max_hp * 0.02]), 0, 0.0, PackedStringArray(["Body"])]); await wait(0.1)
	check(await soon(func() -> bool: return not PokerBean.trick() and x.act == &"dazed", 20.0), "called: the others are gone, he sees stars"); await meet("called")
	if host: x._crew(6)
	check(await soon(func() -> bool: return PokerCrew.count() >= 4, 6.0), "little ones, dressed on this machine"); await wait(0.3)
	var small := 0; for i in HordeManager.MAX: if h.live[i] == 1 and h.bossed[i] == 1 and h.scl[i] < 0.85: small += 1
	check(small >= 4, "and small here too (%d)" % small)
	await meet("crew"); if host: Game.bosses.host_event(&"ev_die", [x.uid])
	check(await soon(func() -> bool: return Game.bosses.active.is_empty(), 6.0), "it falls on both")

## Lava Beans: the same crowd on both, in the same colours, and they come for the players.
func _lava() -> void:
	await wait(5.0); p.teleport(ground(6 if host else 0, -40)); await meet("lava")
	if host: Game.bosses.host_event(&"ev_rise", [])
	check(await soon(func() -> bool: return Game.terrain.lava != null and Game.terrain.lava.done), "the land is flat and burns on this machine"); await meet("flat")
	if host: h.clear(); Game.bosses.host_event(&"ev_spawn", ["colossus", 900, Game.bosses._free_slot(), ground(0, -80), 1e9, 1.0, 0.0, PI])
	check(await soon(func() -> bool: return big() is Colossus), "the Colossus is here"); var x := big() as Colossus; if host: x.hold(60.0); await wait(0.5); x._spill()
	check(await soon(func() -> bool: return LavaSpout.count() > 150, 12.0), "%d Lava Beans on this machine" % LavaSpout.count()); await wait(1.0)
	var all := 0; for i in HordeManager.MAX: if h.live[i] == 1 and h.variant[i] == HordeManager.LAVA and h.bits[i] & 96 == 96: all += 1
	_tell.rpc("lava", all); var his: int = await hear("lava"); check(absi(his - all) < 25, "as many here as there: %d and %d" % [all, his])
	# The volley and the rain: painted on both machines, as often here as there.
	for deed: StringName in [&"pelt", &"crush"]:
		await meet(String(deed))
		if host: h.clear(); x.hold(0.0); x._rage_t = 1e9; x._spat = 99; x._roar_t = 99.0; x._move_t = 99.0; x._swat_t = 99.0; x._smash_t = 99.0; x._hurl_t = 99.0; x._slam_t = 99.0; x._shock_t = 99.0; x.begin_act(&"walk"); x.do_act(deed, p.global_position, x._long(deed))
		var seen := {}; var until_ms := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < until_ms:
			for r: Node in x.get_parent().get_children(): if r is LavaRain: seen[r.get_instance_id()] = true
			for k in x._pelts.size(): if x._pelts[k].on: seen[k] = true
			await get_tree().physics_frame
		_tell.rpc(String(deed), seen.size()); var theirs: int = await hear(String(deed)); check(seen.size() >= (5 if deed == &"pelt" else 20) and absi(theirs - seen.size()) <= 2, "%s: %d here, %d there" % [deed, seen.size(), theirs])
	await meet("lava seen"); if host: h.clear(); Game.bosses.host_event(&"ev_die", [x.uid])
	await wait(1.0)

func _bombs() -> void:
	await wait(5.0); p.teleport(ground(6 if host else 0, -44)); await meet("bombs")
	if host: h.clear(); Game.bosses.spawn_miniboss("juggler", ground(0, -72))
	check(await soon(func() -> bool: return big() != null), "the Bomb Jester is here"); var x := big() as BombJuggler; if host: x.struck = true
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
