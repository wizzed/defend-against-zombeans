extends Node
## The canyon from its telling angles, with a crowd coming down the hill.
##   tools/gd.sh <box> res://scripts/tests/view_map.tscn --resolution 1600x900 -- --test --out=C:/.../map
func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4"))); var w := GameWorld.new(); add_child(w)
	await get_tree().physics_frame
	Economy.bank = {"usd": 9_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
	var b := Game.build
	if Terrain.canyon():
		for k in 14: b.place_free("wood_wall" if k != 7 else "gate", b.snap(Vector3(-26 + k * 4.0, 0, -28), "wood_wall", 0), 0, 1)
		for k in 6: b.place_free(["watchtower", "gatling", "watchtower", "mortar", "tesla", "watchtower"][k], b.snap(Vector3(-25 + k * 10.0, 0, -22), "gatling", 0), 0, 1)
	else:
		for k in 38:
			var a := TAU * k / 38.0; b.place_free("wood_wall", b.snap(Vector3(sin(a), 0, cos(a)) * 25.0, "wood_wall", roundi(a / TAU * 8.0)), roundi(a / TAU * 8.0), 1)
		for k in 8:
			var a := TAU * k / 8.0 + 0.2; var id: String = ["watchtower", "gatling", "mortar", "tesla"][k % 4]
			b.place_free(id, b.snap(Vector3(sin(a), 0, cos(a)) * 19.5, id, 0), 0, 1)
	var s := Game.siren; s.level = int(Game.arg("level", "4")); s.unlocked = mini(5, s.level); s.mix = PackedInt32Array([50, 30, 10, 10, 0]); s.cmd_set_volume(int(Game.arg("volume", "300"))); Game.director.heard = float(s.volume)
	Game.hud.guide.skip()
	await get_tree().create_timer(float(Game.arg("wait", "17"))).timeout
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 1200; add_child(cam); cam.make_current(); Game.hud.hide()
	var shots := [["wall", Vector3(3, 4.5, -20), Vector3(0, 6, -120)], ["hill", Vector3(12, 14, -92), Vector3(0, 10, -190)], ["base", Vector3(0, 46, 62), Vector3(0, 0, -60)], ["top", Vector3(0, 150, -40), Vector3(0, 0, -81)], ["gate", Vector3(-10, 14, -140), Vector3(0, 18, -190)]]
	if Terrain.canyon() and Game.flag("long"):
		var l := Land.longer
		shots = [["wall", Vector3(3, 6.5, -20), Vector3(0, 8, -120)], ["hill", Vector3(9, 20, -100 - l), Vector3(0, 14, -196 - l)], ["gates", Vector3(0, 30, -138 - l), Vector3(0, 16, -200 - l)], ["fly", Vector3(0, 62, 60), Vector3(0, 0, -90 - l * 0.6)]]
	if not Terrain.canyon():
		shots = [["wall", Vector3(-4, 5, 20), Vector3(10, 5, 90)], ["base", Vector3(0, 62, 74), Vector3(0, 0, -6)], ["top", Vector3(0, 190, 0.1), Vector3.ZERO]]
	if Game.flag("all"):
		cam.far = 3000; Game.env.process_mode = Node.PROCESS_MODE_DISABLED; for e: WorldEnvironment in Game.env.find_children("*", "WorldEnvironment", true, false): e.environment.fog_enabled = false
		shots = [["all", Vector3(0, 300.0 if Terrain.canyon() else Land.valley * 1.55, -75.0 if Terrain.canyon() else 0.1), Vector3(0, 0, -75.2 if Terrain.canyon() else 0.0)], ["hill", Vector3(12, 34, -40), Vector3(0, 4, -170)] if Terrain.canyon() else ["wall", Vector3(-4, 9, 20), Vector3(10, 5, 90)]]
	for q in shots:
		cam.global_position = q[1]; cam.look_at(q[2], Vector3.UP if q[0] != "top" else Vector3.FORWARD)
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + q[0] + ".png")
	print("MAP live=%d fps=%d props=%d" % [Game.horde.alive_count, Engine.get_frames_per_second(), Game.terrain.scenery.count])
	get_tree().quit()
