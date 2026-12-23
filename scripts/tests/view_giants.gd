extends PlayKit
## Pictures of the fifteen tiers side by side, and of a crowd of them. --out=<path without name>
func shot(n: String, from: Vector3, to: Vector3, fov := 50.0) -> void:
	var c := Camera3D.new(); add_child(c); c.fov = fov; c.look_at_from_position(from, to); c.make_current(); Game.hud.visible = false
	for k in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); c.queue_free()
func play() -> void:
	await fresh(5_000_000); rich(); p.max_hp = 1e8; p.hp = 1e8; p.teleport(ground(0, 30)); Game.director.process_mode = PROCESS_MODE_DISABLED; s.level = 6; wake(); var z := -34.0
	for g in 3: for t in 5:
		var i := h.spawn(t, -14.0 + t * 7.0 , z - g * 9.0, 0, g); h.spd[i] = 0.02; h.hp[i] = 1e9; h.fsin[i] = 0.0; h.fcos[i] = -1.0
	await secs(1.0); var y := Game.terrain.height_at(0, z); await shot("rows", Vector3(0, y + 9.0, z + 24.0), Vector3(0, y + 1.0, z - 9.0))
	h.clear(); for k in 500: h.spawn(k % 5, randf_range(-34, 34), randf_range(-95, -45))
	await secs(1.5); await shot("crowd", Vector3(0, y + 8.0, -26.0), Vector3(0, y, -70.0), 65.0)
