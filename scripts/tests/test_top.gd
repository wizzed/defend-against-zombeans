extends PlayKit
## The view from above in one game: the key, the glide, the memory, the hole, and lying beside a friend. One map is enough.
func tap_view() -> void:
	var e := InputEventAction.new(); e.action = "view"; e.pressed = true; Input.parse_input_event(e); await get_tree().physics_frame
func play() -> void:
	await fresh(100_000); rich(); Game.hud.guide.skip(); p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, -34)); await secs(0.5)
	Settings.changed.connect(func(k: String) -> void: if k == "top_view": p.top.set_on(Settings.get_v("top_view")))  # A scripted run does not listen by itself.
	Settings.values.top_view = false
	for up: bool in [true, false]:
		await tap_view(); await get_tree().process_frame
		check(p.top.on == up and Settings.get_v("top_view") == up, "the key switches and is remembered (%s)" % ["down", "up"][int(up)])
		var most := 0.0; var turn := 0.0; var total := 0.0; var way := p.camera.global_transform; var n := 0
		while n < 66:
			n += 1
			await get_tree().process_frame; var now := p.camera.global_transform; var d := now.origin.distance_to(way.origin)
			most = maxf(most, d); total += d; turn = maxf(turn, rad_to_deg(now.basis.get_rotation_quaternion().angle_to(way.basis.get_rotation_quaternion()))); way = now
		check(total > 15.0 and most < total * 0.25, "the camera glides: %.0f m in all, at most %.1f m and %.1f degrees in a frame" % [total, most, turn])
	check(ModelLib.material("M_vcol").shader == ModelLib.VCOL, "the materials have their quick shader back"); check(p.rig.visible, "and the hands are back")
	p.set_build_mode(true); await secs(0.3); await tap_view(); check(not p.top.on, "not while building"); p.set_build_mode(false); await secs(0.6)
	p.top.set_on(true); await secs(1.0); check(ModelLib.material("M_vcol").shader != ModelLib.VCOL, "from above things in the way open up")
	var c := p.camera.global_position; var b := p.global_position + Vector3.UP
	check(p.top._open(c.lerp(b, 0.5)) and not p.top._open(b) and not p.top._open(c.lerp(b, 0.5) + p.camera.global_basis.x * 9.0), "the hole is around the bean, not beside or behind it")
	p.top.set_on(false); await secs(0.8)
	var f := RemotePlayer.new(); f.peer = 7; get_tree().current_scene.add_child(f); f.set_process(false); f.set_physics_process(false); f.downed = true; f.global_position = p.global_position
	for k in 40: f._animate(0.05)
	for q: Array in [[Vector3(0, 0, 1.2), false], [Vector3(0.4, 0, 0.3), false], [Vector3(3, 0, 1), true]]:
		f.global_position = p.camera.global_position - q[0] - Vector3.UP * 0.55; f._animate(0.05); check(f._model.visible == q[1], "a friend lying %s is %s" % [q[0], "seen" if q[1] else "not all you see"])
	f.queue_free()
