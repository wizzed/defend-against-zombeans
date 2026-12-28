extends "res://scripts/tests/test_crew_net.gd"
## One friend plays through their eyes, the other from above (TopView), in the same run. tools/pair_test.sh test_top_net 27895
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in"); var p := Game.player; var h := Game.horde
	if not host: p.top.set_on(true)
	p.teleport(Vector3(-6 if host else 6, Game.terrain.height_at(0, -20) + 0.2, -20)); await wait(1.0); await meet("placed")
	if host:
		Game.siren._set_relaxed(false); h.relaxed = false
		var i := h.spawn(0, 14.0, -30.0); h.hp[i] = 1e6; h.spd[i] = 0.0; h.stun_t[i] = 999.0; await meet("there")
		check(await soon(func() -> bool: return h.hp[i] < 1e6, 20.0), "a shot from above hurts here (%.0f)" % (1e6 - h.hp[i]))
		await wait(0.5); var f: Node3D = Game.players[friend()]; var to := h.pos_of(i) - f.global_position
		check(absf(angle_difference(f.rotation.y, atan2(-to.x, -to.z))) < 0.15, "and the friend is seen looking at it")
		p.bot_look(0.0, 0.0); check(not p.from_top() and p.facing() == p.rotation.y, "while this one stays in first person")
	else:
		await meet("there"); await wait(1.5); var i := -1
		for k in h.in_radius(Vector3(14, 0, -30), 5.0, 5): i = k
		check(i >= 0, "the zombean is here too")
		for k in 240:
			if i >= 0: p.set_cursor(p.camera.unproject_position(h.pos_of(i)))
			p.bot_fire(k % 6 < 3); await get_tree().physics_frame
		p.bot_fire(false); check(p.from_top() and p.top.target.distance_to(h.pos_of(i)) < 1.0, "the pointer is on it (%.1f m off)" % p.top.target.distance_to(h.pos_of(i)))
	await meet("bye"); await wait(0.5)
