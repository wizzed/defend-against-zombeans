extends "res://scripts/tests/test_crew_net.gd"
## New rules with two players: the guest reads what a boss really lost, both know how tough each kind has become, and a relay moves
## the line for both. Needs --grit. XARGS=--grit tools/pair_test.sh test_rules_net 27885 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in")
	# Toughness travels.
	if host: Game.horde.met = PackedInt64Array([50_000, 0, 0, 0, 0])
	check(await soon(func() -> bool: return Game.horde.learned(0) > 2.0, 12.0), "Shamblers are x%.1f here" % Game.horde.learned(0)); check(Game.horde.learned(1) < 1.1, "Runners are not")
	await meet("met")
	# The village line.
	var line := b.front(); var size := b.yard().get_area()
	if host: Economy.bank.usd = 5000; Economy.bank.scr = 50; Net.send_cmd(&"build", &"cmd_place", ["relay", b.snap(Vector3(6, 0, line - 7.0) if Terrain.canyon() else Vector3(0, 0, -46.0), "relay", 0), 0])
	check(await soon(func() -> bool: return b.yard().get_area() > size * 1.05, 8.0), "the relay moves the line: %.0f to %.0f" % [line, b.front()])
	await meet("line")
	# A boss that stands still.
	var at := Vector3(0, 0, -20)
	if host:
		Game.bosses.spawn_miniboss("hulk", at); await wait(0.5); var x: BigEnemy = Game.bosses.active[0]; x.set_physics_process(false); x.struck = true
	check(await soon(func() -> bool: return not Game.bosses.active.is_empty(), 8.0), "a Hulk stands there"); var y: BigEnemy = Game.bosses.active[0]
	await meet("boss")
	if host:
		var had := y.hp; await meet("shot"); await wait(0.5); var lost := had - y.hp; check(lost > 0.0, "the guest took %.1f off it" % lost)
	else:
		var w := Game.player.weapons; var h := Game.horde; var spot: String = y.parts.filter(func(q: Dictionary) -> bool: return q.weak and q.on)[0].name; w.big_hit.connect(func(a: float, k: bool) -> void: got.append({"amount": a, "weak": k}))
		for part: String in ["", spot]: w._begin(DB.weapon("pistol")); w._hit(y.horde_id, 10.0, false, part, y.global_position); w._flush(0.0, {}); await wait(0.6)
		check(got.size() >= 2 and got[1].weak and not got[0].weak and got[1].amount > got[0].amount, "the guest is told both numbers: %s" % [got]); await meet("shot"); await wait(1.5)
	await meet("bye"); await wait(0.5)
var got: Array[Dictionary] = []
