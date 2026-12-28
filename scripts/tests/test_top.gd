extends PlayKit
## The view from above in one game: the key, the glide, the memory, the hole, and lying beside a friend. One map is enough.
func tap_view() -> void:
	var e := InputEventAction.new(); e.action = "view"; e.pressed = true; Input.parse_input_event(e); await get_tree().physics_frame
## Building and back, also in a hurry: per 1/60 s the camera may not jump, swing or pump its zoom.
func b_twice(tag: String) -> void:
	h.clear(); var size := get_viewport().get_visible_rect().size; p.set_cursor(size * Vector2(0.75, 0.6)); await secs(2.0)
	var far := 0.0; var turn := 0.0; var zoom := 0.0; var way := p.camera.global_transform; var f := p.camera.fov; var lo := f; var hi := f
	for k in 300:
		if k in [5, 70, 130, 142, 150, 230]: p.set_build_mode(not p.build_mode); p.set_cursor(size * Vector2(0.75, 0.6))
		if k in [30, 160]: p._over_pos += Vector3(9, 0, 4)
		await get_tree().process_frame; var now := p.camera.global_transform; var pan := k in [30, 31, 160, 161]
		if not pan: far = maxf(far, now.origin.distance_to(way.origin)); turn = maxf(turn, rad_to_deg(now.basis.get_rotation_quaternion().angle_to(way.basis.get_rotation_quaternion())))
		zoom = maxf(zoom, absf(p.camera.fov - f)); f = p.camera.fov; lo = minf(lo, f); hi = maxf(hi, f); way = now
	check(far < 3.0 and turn < 6.0 and zoom < 3.5, "B and B again, %s: at most %.1f m, %.1f degrees and %.1f zoom in a frame (zoom %.0f to %.0f)" % [tag, far, turn, zoom, lo, hi])
	if p.build_mode: p.set_build_mode(false)
	await secs(0.8)
func play() -> void:
	await fresh(100_000); rich(); Game.hud.guide.skip(); p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, -34)); await secs(0.5)
	Settings.changed.connect(func(k: String) -> void: if k == "top_view": p.top.set_on(Settings.get_v("top_view")))  # A scripted run does not listen by itself.
	Settings.values.top_view = false; await b_twice("your own eyes"); p.top.set_on(true); await secs(1.0); await b_twice("from above"); p.top.set_on(false); await secs(1.0)
	if Game.flag("only_b"): return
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
	# Who has the mouse, through every screen, also those that stop the world.
	p.virtual_input = false; await secs(0.2)
	for n: String in ["pause", "armory", "siren", "build", "pause"]:
		match n:
			"pause": Game.hud.open_pause()
			"armory": Game.hud.open_armory()
			"siren": Game.hud.open_siren()
			"build": p.set_build_mode(true)
		for k in 6: await get_tree().process_frame
		check(Pad.mouse() == Input.MOUSE_MODE_VISIBLE, "%s: the arrow is there" % n)
		if n == "build": p.set_build_mode(false)
		else: Game.hud.close_all()
		await secs(0.1); check(Pad.mouse() == Input.MOUSE_MODE_CONFINED_HIDDEN, "%s closed: the pointer moves again" % n)
	Pad.set_mouse(Input.MOUSE_MODE_CAPTURED); await secs(0.1); check(Pad.mouse() == Input.MOUSE_MODE_CONFINED_HIDDEN, "whoever takes the mouse, it comes back")
	var over := Panel.new(); over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); Game.hud.root.add_child(over)
	var mo := InputEventMouseMotion.new(); mo.position = Vector2(300, 200); mo.global_position = mo.position; get_viewport().push_input(mo, true); await get_tree().process_frame
	check(p.cursor().distance_to(Vector2(300, 200)) < 1.0, "a box on the screen does not hold the pointer: %s" % p.cursor()); over.queue_free(); p.virtual_input = true
	var size := get_viewport().get_visible_rect().size
	var back := func() -> float:  # meters of ground in the picture behind the bean
		var d := p.camera.project_ray_normal(size * Vector2(0.5, 1.0)); var o := p.camera.global_position; return (Basis(Vector3.UP, -p.top.heading) * (o + d * ((p.global_position.y - o.y) / d.y) - p.global_position)).z
	h.clear(); p.set_cursor(size * Vector2(0.5, 0.35)); await secs(4.5); var calm: float = back.call()
	p.set_cursor(size * Vector2(0.5, 0.94)); await secs(1.2); var look: float = back.call(); p.set_cursor(size * Vector2(0.5, 0.35)); await secs(1.2)
	check(p._me_glow.is_visible_in_tree() and p._me_glow.global_basis.get_scale().x < 1.0, "a small light at the feet")
	for k in 12: h.spawn(0, p.global_position.x + k - 6.0, p.global_position.z + 15.0)
	await secs(1.3); var chased: float = back.call()
	check(calm > 7.0 and look > 17.0 and chased > 13.0, "you see behind you: %.0f m, %.0f m with the pointer there, %.0f m with zombeans there" % [calm, look, chased])
	h.clear(); await secs(4.5); check(absf(back.call() - calm) < 1.0, "and the view settles again")
	var c := p.camera.global_position; var b := p.global_position + Vector3.UP
	check(p.top._open(c.lerp(b, 0.5)) and not p.top._open(b) and not p.top._open(c.lerp(b, 0.5) + p.camera.global_basis.x * 9.0), "the hole is around the bean, not beside or behind it")
	p.top.set_on(false); await secs(0.8)
	var f := RemotePlayer.new(); f.peer = 7; get_tree().current_scene.add_child(f); f.set_process(false); f.set_physics_process(false); f.downed = true; f.global_position = p.global_position
	for k in 40: f._animate(0.05)
	for q: Array in [[Vector3(0, 0, 1.2), false], [Vector3(0.4, 0, 0.3), false], [Vector3(3, 0, 1), true]]:
		f.global_position = p.camera.global_position - q[0] - Vector3.UP * 0.55; f._animate(0.05); check(f._model.visible == q[1], "a friend lying %s is %s" % [q[0], "seen" if q[1] else "not all you see"])
	f.queue_free()
