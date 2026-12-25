extends PlayKit
## Pictures of a boss that waits (countdown on the counter, the goal and the desk) and of the portals, sealed and open.
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [Game.arg("out"), GameState.map, n]); print("SHOT ", n)
func play() -> void:
	BossManager.patient = true; await fresh(int(Game.arg("goal", "1000000"))); rich(); p.max_hp = 1e9; p.hp = 1e9; hall().hp = 1e9; Game.hud.guide.off = true
	s.level = 5; s.unlocked = 5; s.cmd_set_volume(300); Game.director.heard = 300.0; h.relaxed = false
	p.teleport(ground(0, -20)); p.bot_look(0.0, 0.05); await secs(5.0); await shot("play")
	if Terrain.canyon():
		var cam := Camera3D.new(); cam.fov = 60; cam.far = 900; add_child(cam); cam.global_position = Vector3(0, 26, Terrain.DREAD + 14.0); cam.look_at(Vector3(0, 8, Terrain.GATE_Z)); cam.make_current(); Game.hud.visible = false
		await secs(0.6); await shot("sealed"); cam.clear_current(); p.camera.make_current(); Game.hud.visible = true
	GameState._next_ms = int(Game.arg("gate", "0")); GameState.kills = GameState.cap() - 5; GameState.add_kills(5, 1); await secs(2.0); await shot("sign"); await secs(5.0); await shot("wait")
	Game.hud.open_siren(); await secs(1.0); await shot("desk"); Game.hud.close_all(); Game.bosses.wait_t = 14.0; await secs(5.0); await shot("hurry")
	if Terrain.canyon():
		for uid: int in Game.objectives.items.keys(): if Game.objectives.items[uid].zone >= 0 and Game.objectives.items[uid].zone < 3: Game.objectives.items.erase(uid)
		Game.objectives.ev_zone(3); await secs(1.5); Game.bosses.wait_t = 100.0; await shot("last_flag")
		var cam := Camera3D.new(); cam.fov = 60; cam.far = 900; add_child(cam); cam.global_position = Vector3(0, 26, Terrain.DREAD + 14.0); cam.look_at(Vector3(0, 8, Terrain.GATE_Z)); cam.make_current(); Game.hud.visible = false
		await secs(3.0); await shot("open")
	get_tree().quit()
