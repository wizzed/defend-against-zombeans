extends "res://scripts/tests/test_crew_net.gd"
## A milestone with two players: both see the count stop, the guest may ring, both get the scene, a guest who comes back in the
## middle finds everything as it is, and the count goes on for both. Needs --intro. tools/pair_test.sh test_gate_net 27835 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; BossManager.patient = true; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8; var m := Game.bosses
	if host: rich(); hall().hp = 1e9; cmd(&"siren", &"cmd_set_volume", [10])
	await meet("full"); if host: GameState.add_kills(6_000, 1)
	check(await soon(func() -> bool: return GameState.kills == 5_000 and GameState.waiting()), "both stand at 5,000 (%d)" % GameState.kills); check(await soon(func() -> bool: return GameState.after >= 1_000), "with %d uncounted" % GameState.after)
	if host: m.wait_t = 100.0
	check(await soon(func() -> bool: return m.wait_t < 100.5, 6.0), "both see the same clock (%.0f s)" % m.wait_t)
	await meet("ring"); if not host: cmd(&"siren", &"cmd_ring")
	check(await soon(func() -> bool: return m.called and m.active.size() == 1), "the guest rings and it comes"); check(await soon(func() -> bool: return BossIntro.now != null and get_tree().paused, 3.0), "the world stops here")
	check(await soon(func() -> bool: return BossIntro.now == null and not get_tree().paused, 9.0), "and goes on"); var big := m.active[0]; var at := big.global_position; await meet("seen"); await wait(2.0); check(big.global_position.distance_to(at) > 0.5, "it walks here"); check(not GameState.waiting() and GameState.full(), "nobody can ring twice")
	await meet("leave")
	if not host:
		await wait(2.0); Net.leave(); await wait(1.0); await _join(); await _arrive(); m = Game.bosses; p.max_hp = 1e8; p.hp = 1e8
		check(m.called and m.active.size() == 1 and BossIntro.now == null and GameState.full() and not GameState.waiting(), "back in the middle of it, without a scene"); check(not get_tree().paused, "and nothing stands still")
	else: check(await soon(func() -> bool: return mate() == null, 10.0), "the guest goes"); check(await soon(func() -> bool: return mate() != null, 60.0), "and comes back")
	await wait(1.0); await meet("down")
	if host:
		for k in 60:
			if m.active.is_empty(): break
			h.damage(m.active[0].horde_id, 1e9, 0, HordeManager.Src.CHEAT); await wait(0.3)
	check(await soon(func() -> bool: return not m.called and GameState.cap() == 25_000, 20.0), "it falls and the gate opens (%d)" % GameState.cap()); check(await soon(func() -> bool: return GameState.splits.size() == 1), "one split"); await meet("on"); if host: GameState.add_kills(500, 1)
	check(await soon(func() -> bool: return GameState.kills >= 5_500), "both count on: %d" % GameState.kills); await meet("bye"); await wait(0.5)
