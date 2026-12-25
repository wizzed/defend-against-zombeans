extends "res://scripts/tests/test_crew_net.gd"
## Boss time with two players: both get the sign, the night and the same shape from the count alone; a guest who comes in while the
## count stands finds it there at once and without the sign; when one rings it goes for both. tools/pair_test.sh test_omen_net 27845 [ring]
func omen() -> BossOmen: return Game.world.get_node("Omen")
func signs() -> int: var m := Game.hud.messages; return int(m._banner.get("head", "") == "BOSS TIME") + m._queue.filter(func(q: Dictionary) -> bool: return q.head == "BOSS TIME").size()
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; BossManager.patient = true; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8
	if host: hall().hp = 1e9
	check(omen().get_child_count() == 0, "nothing there yet"); await meet("full"); Game.hud.messages._queue.clear(); Game.hud.messages._banner = {}; await meet("clear")
	if host: GameState.add_kills(6_000, 1)
	check(await soon(func() -> bool: return GameState.waiting() and omen().who == ["hulk"], 5.0), "the Hulk stands there (%s)" % [omen().who]); check(signs() == 1, "with one sign (%d)" % signs())
	check(await soon(func() -> bool: return Game.env.omen == 1.0, 6.0), "and its night"); await meet("seen"); await meet("leave")
	if not host:
		await wait(1.0); Net.leave(); await wait(1.0); await _join(); await _arrive(); p.max_hp = 1e8; p.hp = 1e8
		check(await soon(func() -> bool: return omen().who == ["hulk"], 3.0) and omen().rise == 1.0 and Game.env.omen == 1.0, "whoever comes back finds it standing there"); check(signs() == 0, "without a second sign")
	else: check(await soon(func() -> bool: return mate() == null, 10.0), "the guest goes"); check(await soon(func() -> bool: return mate() != null, 60.0), "and comes back")
	await wait(1.0); await meet("ring"); if not host: cmd(&"siren", &"cmd_ring")
	check(await soon(func() -> bool: return Game.bosses.active.size() == 1, 8.0), "it comes when the guest rings"); check(omen()._shapes.is_empty(), "and is one, not two"); check(await soon(func() -> bool: return Game.env.omen == 0.0 and omen().get_child_count() == 0, 6.0), "the night is over")
	await meet("bye"); await wait(0.5)
