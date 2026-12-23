extends PlayKit
## Trailer footage without a saved village. --cut=giants | title | early | siren | march (from straight above; also --map=ring)
func play() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	if Game.arg("cut") == "title":
		var m: MainMenu = main.menu
		await steps(30); for c in m.stage.get_children(): if c is Control: c.visible = false
		await secs(12.0); return
	await fresh(5_000_000 if Game.arg("cut") == "giants" else 1_000_000); rich()
	if Game.arg("cut") == "early":
		for k in 7: b.place_free("wood_wall", b.snap(Vector3(-24.0 + k * 8.0, 0, -23.0), "wood_wall", 0), 0, 1)
		for x in [-14.0, 14.0]: b.place_free("watchtower", b.snap(Vector3(x, 0, -16.0), "watchtower", 0), 0, 1)
		b.place_free("gatling", b.snap(Vector3(0, 0, -17.0), "gatling", 0), 0, 1); Economy.bank = {"usd": 385, "scr": 14, "cor": 0, "hrt": 0}
		wake(); Game.hud.messages.visible = false; p.teleport(ground(4, -26)); p.max_hp = 1e6; p.hp = 1e6
		for k in 70: h.spawn(0 if k % 6 else 1, randf_range(-14, 20), randf_range(-70, -42))
		var yaw := 0.0; var pitch := 0.0; var id := -1
		for k in 60 * 14:
			if not h.alive(id): id = h.find_target(p.global_position, 60.0)
			if h.alive(id):
				var to := h.pos_of(id) + Vector3.UP * 1.2 - p.camera.global_position; var w := atan2(-to.x, -to.z); yaw = lerp_angle(yaw, w, 0.09); pitch = lerpf(pitch, atan2(to.y, Vector2(to.x, to.z).length()), 0.09)
				p.bot_look(yaw, pitch); p.bot_fire(absf(angle_difference(yaw, w)) < 0.03 and k % 14 < 4)
			p.bot_move(Vector2(sin(k * 0.02) * 0.5, 0)); await steps(1)
		return
	if Game.arg("cut") == "siren":
		Game.hud.visible = false; Game.director.process_mode = PROCESS_MODE_DISABLED; for l in [2, 3]: s.ev_level(l)
		var at: Vector3 = b.siren.position if "siren" in b and b.siren else Vector3(11, 0, -8); var e := Camera3D.new(); add_child(e); e.far = 900.0; e.fov = 58.0; e.make_current(); s.ev_volume(10)
		for k in 60 * 10:
			var u := k / 600.0; e.look_at_from_position(at + Vector3(lerpf(9, 5, u), lerpf(2.4, 4.0, u), lerpf(-19, -14, u)), at + Vector3.UP * 9.5); if k == 150: s.ev_volume(120)
			if k == 330: s.ev_volume(300)
			await steps(1)
		return
	if Game.arg("cut") == "march": await _march(); return
	p.max_hp = 1e8; p.hp = 1e8; s.level = 6; wake(); p.teleport(ground(0, 30)); Game.hud.visible = false
	for k in 1500: h.spawn([0, 0, 1, 1, 2, 3, 4][k % 7], randf_range(-40, 40), randf_range(-170, -62), 0, [0, 1, 1, 2][k % 4])
	var c := Camera3D.new(); add_child(c); c.far = 900.0; c.fov = 58.0; c.make_current()
	for k in 60 * 9:
		var u := k / 540.0; c.look_at_from_position(ground(lerpf(-10, 10, u), -30.0) + Vector3.UP * lerpf(1.6, 5.0, u), ground(0, -70.0) + Vector3.UP * 3.0); await steps(1)

## Thousands on their way to the town, seen from straight above. Nobody shoots: this is about the walk.
func _march() -> void:
	Game.hud.visible = false; p.max_hp = 1e8; p.hp = 1e8; p.teleport(ground(0, 6)); hall().hp = 1e9; s.level = 4; var ring := not Terrain.canyon()
	if ring:
		for k in 40: var a := TAU * k / 40.0; b.place_free("wood_wall", b.snap(Vector3(sin(a), 0, cos(a)) * 24.0, "wood_wall", 0), posmod(roundi(a / (TAU / 8.0)), 8), 2)
	else:
		for k in 11: b.place_free("wood_wall", b.snap(Vector3(-40.0 + k * 8.0, 0, -24.0), "wood_wall", 0), 0, 2)
	for q: Array in [["watchtower", -16, -16], ["watchtower", 16, -16], ["gatling", -7, -17], ["gatling", 7, -17], ["watchtower", -16, 14], ["watchtower", 16, 14], ["barracks", 0, 17]]: b.place_free(q[0], b.snap(Vector3(q[1], 0, q[2]), q[0], 0), 0, 1)
	for t: Building in b.of_kind("turret"): t.process_mode = PROCESS_MODE_DISABLED
	wake(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k in 6800:
		var tier: int = [0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 4][k % 13]
		if ring: var a := rng.randf() * TAU; var r := sqrt(rng.randf_range(70.0 * 70.0, 200.0 * 200.0)); h.spawn(tier, sin(a) * r, cos(a) * r, 0, 0)
		else: h.spawn(tier, rng.randf_range(-44, 44), rng.randf_range(-184, -52), 0, 0)
	var c := Camera3D.new(); add_child(c); c.far = 900.0; c.fov = 45.0; c.make_current(); print("MARCH %d" % h.alive_count); var n := int(60 * float(Game.arg("secs", "16")))
	for k in n:
		var u := k / float(n); var e := u * u * (3.0 - 2.0 * u); p.hp = 1e8
		if ring: c.look_at_from_position(Vector3(0, lerpf(70, 190, e), 0.01), Vector3.ZERO, Vector3.FORWARD.rotated(Vector3.UP, u * 0.5))
		else: var z := lerpf(-128, -26, e); c.look_at_from_position(Vector3(0, lerpf(58, 96, e), z + 6.0), Vector3(0, 0, z), Vector3.FORWARD)
		if k % 120 == 0: print("MARCH t=%.0f alive=%d hall=%.0f" % [k / 60.0, h.alive_count, hall().hp])
		await steps(1)
