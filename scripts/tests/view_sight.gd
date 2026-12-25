extends Node
## The Colossus' cone on the ground, far out, half way and in the village, from the player's eyes and from above.
##   tools/gd.sh sight res://scripts/tests/view_sight.tscn --resolution 1600x900 -- --test --out=C:/.../shots/cone/c [--map=ring] [--low]
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	BossManager.patient = true
	if Game.flag("low"): DisplayOptions.set_preset(DisplayOptions.POTATO)
	GameState.goal = 1_000_000; GameState.reset(4); var w := GameWorld.new(); add_child(w); await get_tree().physics_frame
	Game.hud.guide.off = true; Game.hud.messages._queue.clear(); Game.hud.messages._banner = {}
	var cam := Camera3D.new(); cam.fov = 75; cam.far = 900; add_child(cam); var p := Game.player; p.max_hp = 1e9; p.hp = 1e9; p.virtual_input = true; Game.build.town_hall.hp = 1e9
	var m := Game.bosses; GameState.phase = GameState.Phase.BOSS; m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -115), 1e12, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH
	var x := m.colossus; x.set_physics_process(false); await secs(1.0)
	for s: Array in [["far", -115.0, Vector3(6, 0.3, -82)], ["near", -75.0, Vector3(24, 0.3, -62)], ["home", -22.0, Vector3(15, 0.3, 8)], ["miss", -115.0, Vector3(-30, 0.3, -98)], ["edge", -115.0, Vector3(10, 0.3, -58)]]:
		var at := Vector3(0, 0, s[1]); at.y = Game.terrain.height_at(0, s[1]); x.global_position = at; x.rotation.y = PI
		var q: Vector3 = s[2]; q.y += Game.terrain.height_at(q.x, q.z); p.teleport(q); var to := at - q
		p.bot_look(atan2(-to.x, -to.z), -0.05); cam.clear_current(); p.camera.make_current(); Game.hud.visible = true; await secs(2.5)
		print("SIGHT ", s[0], " degrees=", roundi(rad_to_deg(x.sight_half() * 2.0)), " noticed=", x.seen() != null); await _snap(s[0])
		Game.hud.visible = false; cam.global_position = at + Vector3(0, 95, 45); cam.look_at(at + Vector3(0, 0, 12)); cam.make_current(); await secs(0.3); await _snap(s[0] + "_top")
	get_tree().quit()
func _snap(id: String) -> void:
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), id])
