extends Node
## What each part of the scenery costs, switched off and on in turn within one run, so a busy PC cannot skew it.
##   tools/gd.sh <box> res://scripts/tests/view_cost.tscn --resolution 1920x1080 -- --test [--map=ring]
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	GameState.reset(4); var w := GameWorld.new(); add_child(w)
	await get_tree().physics_frame
	Economy.bank = {"usd": 9_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
	var s := Game.siren; s.level = 4; s.unlocked = 4; s.mix = PackedInt32Array([50, 30, 10, 10, 0]); s.cmd_set_volume(200); Game.director.heard = 200.0
	Game.hud.guide.skip()
	await get_tree().create_timer(8.0).timeout
	var cam := Camera3D.new(); cam.fov = 75; cam.far = 1200; add_child(cam); cam.make_current()
	cam.global_position = Vector3(3, 6, -14); cam.look_at(Vector3(0, 8, -120))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Engine.time_scale = 0.0001
	var parts := {}
	for n in w.find_children("*", "Node3D", true, false):
		var sc: Script = n.get_script(); var id := sc.resource_path.get_file() if sc else ""
		if id in ["canyon_wall.gd", "village_life.gd", "scenery.gd", "scenery_ring.gd", "dread_gate.gd", "horde_manager.gd", "build_system.gd"]: parts[id] = n
	print("COST nothing hidden: ", await _measure())
	for id in parts:
		var gain := Vector3.ZERO
		for k in 3:
			var on := await _measure(); parts[id].hide(); var off := await _measure(); parts[id].show(); gain += (on - off) / 3.0
		print("COST %-20s gpu %.2f ms  cpu %.2f ms  draws %d" % [id, gain.x, gain.y, gain.z])
	print("COST live=%d" % Game.horde.alive_count); get_tree().quit()
## gpu ms, render cpu ms, draw calls: medians over 24 frames.
func _measure() -> Vector3:
	var g := []; var c := []; var v := get_viewport().get_viewport_rid()
	for k in 6: await get_tree().process_frame
	for k in 24:
		await get_tree().process_frame
		g.append(RenderingServer.viewport_get_measured_render_time_gpu(v)); c.append(RenderingServer.viewport_get_measured_render_time_cpu(v))
	g.sort(); c.sort()
	return Vector3(g[12], c[12], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
