extends "res://scripts/tests/test_crew_net.gd"
## The guest salvages with the Siren off: the pack comes, both hear it, and gold from outside counts once the guest is home.
## tools/pair_test.sh test_salvage_net 27895 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host: check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8; if host: hall().hp = 1e9
	var t := Game.terrain; var o := Game.objectives; var n := -1
	for i in t.nodes.size(): if t.nodes[i].res == "cor": n = i; break
	var at: Vector3 = t.nodes[n].pos; var guest := 0
	for k: int in Net.roster: if k != 1: guest = k
	if not host: p.teleport(at + Vector3(2, 0.4, 0))
	await meet("there"); await wait(1.0); var had := h.alive_count; var bank: int = Economy.bank.usd
	if not host: cmd(&"terrain", &"cmd_harvest", [n])
	check(await soon(func() -> bool: return t.nodes[n].taken, 6.0), "the pile is taken on both"); check(await soon(func() -> bool: return h.alive_count - had >= 10, 6.0), "a pack on both: %d" % (h.alive_count - had))
	check(Game.siren.danger > 0.15, "the noise counts on both (%.2f)" % Game.siren.danger); var worth := t.worth(n)
	check(await soon(func() -> bool: return int(o.load_of(guest).get("usd", 0)) >= worth, 6.0), "on the guest's back, for both"); await meet("packed")
	if host: Game.loot.drop(at + Vector3(2, 0, 0), "usd", 90)
	check(await soon(func() -> bool: return int(o.load_of(guest).get("usd", 0)) >= worth + 90, 10.0), "coins as well (%s)" % o.load_of(guest)); check(o.load_of(1).is_empty(), "not on the host's"); await meet("coins")
	if not host: check(Game.hud.outside._had >= worth + 90, "the guest's card shows it"); p.teleport(Vector3(0, 0.4, 14))
	check(await soon(func() -> bool: return o.load_of(guest).is_empty() and Economy.bank.usd >= bank + worth + 90, 10.0), "home: banked for the crew (+%d)" % (Economy.bank.usd - bank))
	await meet("bye"); await wait(0.5)
