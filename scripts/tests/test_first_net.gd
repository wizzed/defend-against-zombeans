extends PlayKit
## Two new players: each has their own first steps, and who comes into a game that is going on gets only those that make sense.
##   [MAP=ring] bash tools/pair_test.sh test_first_net 27875
var host := false
var _stage := {}
func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 8.0) -> bool:
	while t > 0.0 and not what.call(): await wait(0.05); t -= 0.05
	return what.call()
@rpc("any_peer", "call_remote", "reliable")
func _mark(n: String) -> void: _stage[n] = true

func play() -> void:
	Guide.asked = true; host = Game.arg("role", "host") == "host"; Records._data().runs = {}; Records._data().furthest = {}; Records.set_flag(Guide.FLAG, false); Records.set_flag("steps_again", false); await wait(0.3)
	if host: await _host()
	else: await _client()

func _host() -> void:
	check(Net.host_game() == OK, "hosting"); Net.start_session(4242, 10_000); check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active(), 60.0), "in the village"); grab(); var g := Game.hud.guide
	await wait(1.0); check(g.id() == "siren" and not g.off, "the host starts with the Siren"); cmd(&"siren", &"cmd_set_volume", [10]); check(await soon(func() -> bool: return g.id() == "shoot"), "then the shooting"); Game.director.process_mode = PROCESS_MODE_DISABLED
	lay("watchtower", ground(6, -14)); GameState.kills = 300; p.max_hp = 1e7; p.hp = 1e7
	check(await soon(func() -> bool: return _stage.has("bye"), 200.0), "the friend is through"); check(not g.off and not Records.flag(Guide.FLAG), "whose skipping did not skip the host's (%s)" % g.id()); await wait(1.0)

func _client() -> void:
	# Late: the run is on for a while.
	await wait(6.0)
	for k in 300:
		Net.join_game("127.0.0.1"); await wait(0.6)
		if Net.online and not Net.roster.is_empty(): break
	check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active() and Net.synced, 90.0), "joined the running game"); grab(); var g := Game.hud.guide; await wait(1.5)
	check(g.id() == "gun" and not g.off, "no Siren, no shooting, no turret: those are done. First step: '%s'" % g.id()); check(Game.hud.show_.on("map") and Game.hud.show_.on("clock"), "the panels of a running game are up")
	note("the line: %s" % g.now().get("t", "")); check(g.now().get("t", "") in ["Buy a gun at the Armory", "Shoot for gold", "Pick up the gold"], "with something to do right now")
	g.skip(); check(g.off and Records.flag(Guide.FLAG), "skipped, for this player"); _mark.rpc("bye"); await wait(1.0)
