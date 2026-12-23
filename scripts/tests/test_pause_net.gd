extends "res://scripts/tests/test_crew_net.gd"
## A menu never stops a multiplayer game: not for a host who is still alone, not with a friend in the village.
## XARGS=--pause_shopping tools/pair_test.sh test_pause_net 27865 [ring]
func _open(what: String) -> void:
	match what:
		"pause": Game.hud.open_pause()
		"siren": Game.hud.open_siren()
		"armory": Game.hud.open_armory()
func _runs(tag: String) -> void:
	for what in ["pause", "siren", "armory"]:
		_open(what); await wait(0.1); var was := GameState.run_time; await wait(0.8)
		check(Game.hud.any_open() and not get_tree().paused and GameState.run_time > was + 0.3, "%s: the game goes on behind the %s menu (%.1f s)" % [tag, what, GameState.run_time - was]); Game.hud.close_all(); await wait(0.1)
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in")
	if host: await _runs("host")
	await meet("turn")
	if not host: await _runs("guest")
	await meet("bye")
	if host:
		check(await soon(func() -> bool: return Net.player_count() == 1, 20.0), "the friend leaves"); check(Net.online, "still a multiplayer game"); await _runs("host alone")
	else: await wait(1.5); Net.leave()
	await wait(0.5)
