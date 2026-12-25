extends "res://scripts/tests/test_crew_net.gd"
## Experience with two players: one level for both, a bounty for each. The guest shoots, the host counts, the guest sees its own bar.
## Needs --xp. XARGS=--xp tools/pair_test.sh test_xp_net 27915 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in")
	var o := Game.boons; o.next = Boons.CARDS_AT.size(); var broke := []; o.broke.connect(func(n: int) -> void: broke.append(n)); var most := 0
	if host:
		var guest: int = Net.roster.keys().filter(func(k: int) -> bool: return k != 1)[0]; var h := Game.horde; var was := GameState.xp
		for k in 12:
			var i := h.spawn(0, 20.0, -30.0); h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, guest); await wait(0.25)
			most = maxi(most, int(o.streaks.get(guest, [0])[0]))
		check(most == 12 and GameState.xp > was, "the host counts the guest's twelve (%d), %d experience" % [most, GameState.xp - was]); check(int(o.bounty()[0]) == 0, "and none of its own")
	else:
		var said := ""; var t := 0.0
		while t < 9.0 and broke.is_empty():
			await wait(0.05); t += 0.05; most = maxi(most, int(o.bounty()[0])); if most == 12 and said == "": said = Game.hud.bounty.words
		check(most == 12, "the guest sees its own bounty grow to %d (%s)" % [most, said]); check(broke == [12], "and break by itself %s" % [broke])
	await meet("bounty")
	if host: GameState.xp = Boons.need(10) + 5.0
	check(await soon(func() -> bool: return o.level == 10, 8.0), "one level for both: %d" % o.level); check(is_equal_approx(Game.player.weapons.damage_mult(), 1.0 + 9.0 * Boons.DAMAGE), "and everybody hits harder: x%.2f" % Game.player.weapons.damage_mult())
	await meet("bye"); await wait(0.5)
