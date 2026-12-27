extends Node
## Lookout Platforms among turrets: from the ground, from above, and what you see when you stand up there.
func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().physics_frame; Economy.bank = {"usd": 9_000_000}; var b := Game.build
	for k in 9: b.place_free("steel_wall", b.snap(Vector3(-16 + k * 4.0, 0, -28), "steel_wall", 0), 0, 2)
	for k in 6: b.place_free(["watchtower", "gatling", "frost", "tesla", "railsniper", "flamer"][k], b.snap(Vector3(-15 + k * 6.0, 0, -23), "gatling", 0), 0, 1)
	for q: Array in [[-6, 1], [-2, 1], [6, 2], [13, 3]]: b.place_free("platform", b.snap(Vector3(q[0], 0, -17), "platform", 0), 0, q[1])
	var s := Game.siren; s.level = 4; s.unlocked = 4; s.mix = PackedInt32Array([80, 20, 0, 0, 0]); s.cmd_set_volume(100); Game.hud.guide.skip(); Game.player.teleport(b.snap(Vector3(-2, 0, -17), "platform", 0) + Vector3(0, 5.3, 0)); await get_tree().create_timer(9.0).timeout
	var cam := Camera3D.new(); cam.fov = 65; cam.far = 1200; add_child(cam)
	for i in 4:
		if i < 3: cam.make_current(); Game.hud.hide(); cam.look_at_from_position([Vector3(3, 1.8, -5), Vector3(20, 12, -4), Vector3(-15, 3, -9)][i], [Vector3(1, 3, -20), Vector3(-1, 2, -21), Vector3(0, 3, -19)][i])
		else: cam.queue_free(); Game.player.camera.make_current(); Game.hud.show(); Game.player.bot_look(0.0, -0.08)
		await get_tree().create_timer(0.5).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d.png" % [Game.arg("out", "p"), i])
	get_tree().quit()
