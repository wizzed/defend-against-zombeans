extends "res://scripts/tests/test_crew_net.gd"
## Two machines and one elite squad: clock, warning, looks, health and the count of who is left.
##   XARGS=--elites bash tools/pair_test.sh test_elites_net 28300 canyon
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); var e := Game.elites; var told := [0]; e.warned.connect(func(_n: int) -> void: told[0] += 1)
	if host: Game.director.process_mode = PROCESS_MODE_DISABLED; cmd(&"siren", &"cmd_set_volume", [10])
	check(await soon(func() -> bool: return e.on), "the clock runs here"); await wait(0.5)
	if host: cmd(&"siren", &"cmd_set_volume", [0])
	await meet("set")
	if host: e.t = 6.0
	check(await soon(func() -> bool: return told[0] == 1 and e.t < 7.0, 12.0), "warned")
	check(await soon(func() -> bool: return e.left() > 0, 15.0), "the squad is here"); await wait(2.0)
	await meet("came"); var i: int = e.living.keys()[0]; var mine := [e.left(), e.n, h.scl[i] > 1.4, h.grade(i), roundi(e.living[i]), h.awake(i)]
	if host: _tell.rpc("squad", mine); _tell.rpc("id", i)
	else:
		var his: Array = await hear("squad"); i = await hear("id"); mine = [e.left(), e.n, h.scl[i] > 1.4, h.grade(i), roundi(e.living[i]), h.awake(i)]
		check(mine == his, "the same squad on both: %s and %s" % [mine, his]); check(absf(e.t - Elites.every()) < 12.0, "the clock starts over here too: %.0f s" % e.t)
	await meet("seen")
	if host: h.hp[i] *= 0.4
	check(await soon(func() -> bool: return h.hp[i] / e.living[i] < 0.45, 5.0), "its wounds show here: %.0f%%" % (h.hp[i] / e.living[i] * 100.0))
	await meet("hurt"); var many := e.left()
	if host: h.rise[i] = 0.0; h.pz[i] = maxf(h.pz[i], h.veil_z + 1.0); for q in 6: h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1, 1.0)
	check(await soon(func() -> bool: return e.left() == many - 1, 5.0), "one less: %d left" % e.left())
	if host: _tell.rpc("t", e.t)
	else: var t: float = await hear("t"); check(absf(t - e.t) < 1.5, "both clocks agree: %.1f and %.1f" % [t, e.t])
	var s := bytes_to_var(var_to_bytes(e.net_state())) as Dictionary; check(s.n == e.n and s.full.size() == e.left(), "a late friend is told number, clock and squad")
	await meet("end"); await wait(1.0)
