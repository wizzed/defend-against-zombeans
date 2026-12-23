extends "res://scripts/tests/test_crew_net.gd"
## The village falls with two players: both see the same zombean dance, and each skips for themselves.
##   WIN=1 XARGS="--moments" bash tools/pair_test.sh test_fall_net 27845 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); p.max_hp = 1e8; p.hp = 1e8; await meet("full"); var at := hall().global_position
	if host:
		for k in 90: h.spawn(k % 4, at.x + cos(k * 2.4) * (7.0 + k * 0.05), at.z + sin(k * 2.4) * (7.0 + k * 0.05))
		hall().hp = 60.0; cmd(&"siren", &"cmd_set_volume", [10])
	check(await soon(func() -> bool: return GameState.phase == GameState.Phase.DEFEAT, 40.0), "the hall falls for both"); await get_tree().process_frame
	var f := HallFall.now; check(f != null and not f._star.is_empty(), "both see the film"); if f == null: return
	print("STAR %s %s at %.1f %.1f" % [Net.my_id() == 1, f._star.n, f._foot.x, f._foot.z]); check(is_equal_approx(Engine.time_scale, 1.0), "no slow motion in co-op")
	await wait(7.0); check(is_instance_valid(f) and f._beat() > 2.0 and h.in_radius(f._foot, 0.6).is_empty(), "one dancer, not two (%.1f beats)" % f._beat())
	if not host: f._finish(); await wait(0.3); check(Game.hud.screen_name == "defeat", "the guest skips")
	else: await wait(0.3); check(Game.hud.screen_name == "", "the host still watches"); check(await soon(func() -> bool: return Game.hud.screen_name == "defeat", 8.0), "then gets the card")
	await wait(2.0)
