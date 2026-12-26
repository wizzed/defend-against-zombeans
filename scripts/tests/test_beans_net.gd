extends "res://scripts/tests/test_crew_net.gd"
## Two players, two beans: a Sergeant hosts and a Lone Gun joins. Each keeps their own rules. tools/pair_test.sh test_beans_net 27931 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; Game.args["bean"] = "sergeant" if host else "lone"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins")
		check(await soon(func() -> bool: return Net.roster.values().any(func(q: Dictionary) -> bool: return q.get("bean", "") == "lone"), 5.0), "and is a Lone Gun"); Net.start_session(0, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in"); Economy.bank.usd = 90_000
	var guest: int = Net.my_id() if not host else Net.roster.keys().filter(func(q: int) -> bool: return q != 1)[0]
	check(Beans.now == ("sergeant" if host else "lone") and Beans.of(1) == "sergeant" and Beans.of(guest) == "lone", "both know who is who")
	check(int(b.price("barracks").usd) < 260, "barracks are cheap for both: %d" % b.price("barracks").usd)
	check(is_equal_approx(Game.player.weapons.damage_mult(), 0.6 if host else 1.8), "own guns x%.2f" % Game.player.weapons.damage_mult())
	if host: check(Game.boons.room(guest) > Game.boons.room(1) * 2.5, "the host gives the Lone Gun room for its hits")
	var n := b.of_kind("turret").size(); var at := b.town_hall.position + Vector3(14, 0, 8)
	if not host: Net.send_cmd(&"build", &"cmd_place", ["watchtower", b.snap(at, "watchtower", 0), 0])
	await wait(1.5); check(b.of_kind("turret").size() == n, "the Lone Gun gets no turret, not even by asking the host"); await meet("no")
	if host: Net.send_cmd(&"build", &"cmd_place", ["watchtower", b.snap(at, "watchtower", 0), 0])
	check(await soon(func() -> bool: return b.of_kind("turret").size() == n + 1, 8.0), "the Sergeant does"); await meet("yes")
	var sp := []
	if host: Game.siren.level = 6; Game.siren.ev_volume(300)
	else: Game.siren.volume = 300
	check(await soon(func() -> bool: return Game.siren.speed() > 1.5, 8.0), "both hear how fast they run: x%.2f" % Game.siren.speed())
	await meet("bye"); await wait(0.5)
