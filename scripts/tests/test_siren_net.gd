extends "res://scripts/tests/test_crew_net.gd"
## The Siren desk with two players: a guest sets a whole draft with one command, the host hears one change by name, a draft outlives
## what the other one sets, and a boss holds the dial up for both. Pairs of processes: tools/pair_test.sh test_siren_net 27925 [ring].
func recent(t: String) -> int: return Game.hud.messages.recent.filter(func(r: Array) -> bool: return String(r[0]).contains(t)).size()
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8
	if host: hall().hp = 1e9; Net.broadcast(&"siren", &"ev_level", [3]); Net.broadcast(&"siren", &"ev_unlocked", [3]); cmd(&"siren", &"cmd_set_volume", [40]); Game.director.process_mode = PROCESS_MODE_DISABLED
	check(await soon(func() -> bool: return s.volume == 40 and s.level == 3 and s.unlocked == 3), "both start at 40"); await wait(2.0); await meet("start")
	var heard := []; s.volume_changed.connect(func(v: int) -> void: heard.append(v)); var con: SirenConsole
	if not host:
		Game.hud.open_siren(); con = Game.hud.screen; await wait(0.1)
		for k in 12: con._dial_to(con._now() + 10); await wait(0.05)
		con._shift(1, 40); await wait(1.0); check(con._now() == 160 and s.volume == 40, "the guest turns to %d and nothing happens" % con._now())
	else: await wait(2.0)
	check(heard.is_empty() and s.mix[1] == 0, "nobody has heard any of it"); await meet("draft")
	# The host sets something else while the guest holds the draft.
	if host: Game.hud.messages.recent.clear(); cmd(&"siren", &"cmd_set_volume", [70])
	check(await soon(func() -> bool: return s.volume == 70), "the host sets 70"); await wait(0.3)
	if not host: check(con._now() == 160 and con._shares()[1] == 40 and con.drafted(), "the guest's draft is still the guest's")
	await wait(2.0); heard.clear(); await meet("other")
	if not host: con._set_it(); check(con._set.disabled or con._wait > 0.0, "sent"); con._set_it()
	check(await soon(func() -> bool: return s.volume == 160 and s.mix[1] == 40), "now both hear 160 and the mix"); await wait(1.0); check(heard == [160], "as one change (%s)" % [heard])
	# Whoever did it is not told.
	var line := "%s turned the Siren from 70%% to 160%%" % Net.name_of(friend() if host else Net.my_id()); await soon(func() -> bool: return host and recent(line) > 0, 6.0); await wait(1.0)
	check(recent(line) == int(host) and recent("turned the Siren") == (1 if host else 2), "told once and by name: %s" % str(Game.hud.messages.recent.map(func(r: Array) -> String: return r[0])))
	if not host: check(not con.drafted(), "the guest's desk is clean"); con._dial_to(200); Game.hud.close_all(); await wait(0.3); check(s.volume == 160 and recent("Siren unchanged") == 1, "closing throws a draft away")
	await meet("set")
	# A host who keeps the dial keeps the button.
	if host: Net.set_dial("host")
	await wait(1.0)
	if not host: Game.hud.open_siren(); con = Game.hud.screen; con._dial_to(100); con._set_it(); await wait(1.0); check(s.volume == 160 and con.drafted() and con._why.contains("Only the host"), "only the host: %s" % con._why); Game.hud.close_all()
	await meet("only"); if host: Net.set_dial("all")
	await wait(0.6)
	# A boss.
	if host: cmd(&"siren", &"cmd_set_volume", [60]); await wait(0.5); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await wait(0.3); for x in Game.bosses.active: x.set_physics_process(false)
	check(await soon(func() -> bool: return s.volume == 150 and s.lowest() == 150), "a boss lifts it to 150 for both (%d, %d)" % [s.volume, s.lowest()]); await meet("boss")
	if not host: Game.hud.messages.recent.clear(); cmd(&"siren", &"cmd_set_volume", [200]); await soon(func() -> bool: return s.volume == 200); cmd(&"siren", &"cmd_cut"); check(await soon(func() -> bool: return s.volume == 150), "the guest's stop goes down to 150"); await wait(0.5); check(recent("150% is the lowest") == 1 and not s.cut, "and says why"); cmd(&"siren", &"cmd_set_volume", [60]); await wait(0.6); check(s.volume == 150, "the dial as well")
	await meet("stop")
	if host: for k in 20:
		for x in Game.bosses.active.duplicate(): h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT)
		await wait(0.2)
		if not s.boss_here(): break
	check(await soon(func() -> bool: return s.volume == 60 and s.lowest() == 0, 10.0), "it falls: back to the 60 that was wished for last (%d)" % s.volume); await meet("bye"); await wait(0.5)
