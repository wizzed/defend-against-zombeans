extends PlayKit
## The end of a village (HallFall): the hall really comes down, whoever struck last dances, Esc goes straight to the card.
##   Needs a window: tools/gd.sh <box> res://scripts/tests/test_fall.tscn -- --test --moments [--map=ring] [--boss] [--skip] [--out=C:/.../x]
func real(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func snap(n: String) -> void:
	if Game.arg("out") == "": return
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); im.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.save_png("%s_%s.png" % [Game.arg("out"), n])

func play() -> void:
	await fresh(); Game.hud.guide.off = true; await real(1.0); wake(); var at := hall().global_position; var door := maxf(hall().data.size.x, hall().data.size.y) * 0.5
	for k in 260: h.spawn([0, 0, 0, 1, 1, 2, 3][k % 7], at.x + cos(k * 2.4) * (door + 2.0 + k * 0.05), at.z + sin(k * 2.4) * (door + 2.0 + k * 0.05))
	hall().hp = 25.0 if not Game.flag("boss") else hall().max_hp()
	if Game.flag("boss"): Game.bosses.spawn_miniboss("hulk", at + Vector3(door + 7.0, 0, 4)); await real(1.0); hall().hp = 1.0; Game.bosses.active[0].wreck(hall(), 1e6)
	for k in 1200:
		if GameState.phase == GameState.Phase.DEFEAT: break
		await get_tree().process_frame
	check(GameState.phase == GameState.Phase.DEFEAT, "the hall falls"); await get_tree().process_frame
	var f := HallFall.now; check(f != null and get_viewport().get_camera_3d() == f._cam and p.away and not Game.hud.visible, "the drone takes over")
	if f == null: return
	check(not f._star.is_empty() and f._star.has("big") == Game.flag("boss"), "somebody did it: %s" % str(f._star)); var n := h.alive_count; var model := hall().model.position.y
	if Game.flag("boss"): check(f._big == Game.bosses.active[0], "the Hulk itself")
	else: check(f._foot.distance_to(at) < door + 5.0, "a zombean at the wall of the hall (%.1f m)" % f._foot.distance_to(at)); check(h.live[int(f._star.i)] == 0 or h.pos_of(int(f._star.i)).distance_to(f._foot) > 1.0, "it is there only once")
	if Game.flag("skip"):
		await real(1.0); var e := InputEventKey.new(); e.physical_keycode = KEY_ESCAPE; e.keycode = KEY_ESCAPE; e.pressed = true; Input.parse_input_event(e); await real(0.4)
		check(Game.hud.screen_name == "defeat" and Game.hud.visible and is_equal_approx(Engine.time_scale, 1.0), "Esc: straight to the card"); await snap("skip"); return
	await real(0.5); await snap("1"); await real(1.4); await snap("2"); check(hall().model.position.y < model - 0.5, "the hall has come down (%.1f m)" % (hall().model.position.y - model))
	await real(2.0); await snap("3"); await real(1.4); check(is_equal_approx(Engine.time_scale, 1.0), "normal speed again"); await snap("4"); await real(0.9); await snap("5")
	check(Audio.loop_playing(&"hall_dance") and f._beat() > 2.0, "music, and %.1f beats of dance" % f._beat())
	var close := 0
	for i in h.in_radius(f._foot, f._wide + 1.4): close += 1
	check(close <= 1, "it has room to dance (%d in the way)" % close); check(n == h.alive_count, "nobody dies at the party"); check(Game.hud.screen_name == "", "no card yet")
	await real(4.6); await snap("6"); check(Game.hud.screen_name == "defeat" and Game.hud.visible, "then the card"); check(not Audio.loop_playing(&"hall_dance"), "and quiet")
