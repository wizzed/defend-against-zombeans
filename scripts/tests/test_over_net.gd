extends "res://scripts/tests/test_crew_net.gd"
## A co-op game that is over is over: whoever leaves the card at the end cannot come back in, until there is a new game.
## tools/pair_test.sh test_over_net 27895 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host: check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 50_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await _lost(); await _again(); await _won()

func _knock() -> void:
	await wait(1.0); Net.leave(); await wait(1.0); Net.last_error = ""; Net.join_game("127.0.0.1")
	await soon(func() -> bool: return Net.last_error != "" or not Net.roster.is_empty(), 12.0)
func _alone(what: String) -> void:
	check(await soon(func() -> bool: return Net.roster.size() == 1, 20.0), "the guest leaves"); var top := [1]; var end := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < end: top[0] = maxi(top[0], Net.roster.size()); await wait(0.05)
	check(top[0] == 1, "and does not get back into the %s game" % what)

func _lost() -> void:
	if not host: check(not Records.last_game().is_empty(), "a way back while the game runs")
	await meet("lose"); if host: b.damage(1, 1e12)
	check(await soon(func() -> bool: return GameState.phase == GameState.Phase.DEFEAT, 15.0), "lost on both"); await wait(0.5)
	check(not RunSave.exists(RunSave.COOP), "nobody keeps a copy"); await meet("lost")
	if host: await _alone("lost")
	else: check(Records.last_game().is_empty(), "no way back any more"); await _knock(); check(Net.last_error == Net.OVER and not Net.online, "refused: %s" % Net.last_error)

func _again() -> void:
	if host:
		await wait(1.0); Net.end_session(); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 60.0), "back in the lobby the door is open"); _stage.clear(); Net.start_session(4243, 50_000)
	else: await wait(7.0); _stage.clear(); await _join(); check(Net.online, "in the lobby again"); Net.set_ready(true)
	await _arrive(); if not host: check(not Records.last_game().is_empty(), "and a way back into the new one")

func _won() -> void:
	await meet("win"); if host: GameState.set_phase(GameState.Phase.VICTORY)
	check(await soon(func() -> bool: return GameState.phase == GameState.Phase.VICTORY, 15.0), "won on both"); await wait(0.5); await meet("won")
	if host: await _alone("won")
	else: await _knock(); check(Net.last_error == Net.OVER and not Net.online, "refused: %s" % Net.last_error)
