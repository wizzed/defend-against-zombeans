extends Node
## What the detailed bosses cost the graphics chip: the Colossus filling the picture, light against detailed, everything else the same. Needs a window.
##   tools/gd.sh <box> --resolution 1920x1080 res://scripts/tests/bench_boss_art.tscn -- --test
func _ready() -> void:
	GameState.reset(4); BossIntro.mute = true; add_child(GameWorld.new()); await get_tree().process_frame
	Engine.max_fps = 0; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Game.hud.visible = false; Game.director.process_mode = PROCESS_MODE_DISABLED
	var cam := Camera3D.new(); add_child(cam); cam.position = Vector3(0, 7, -38); cam.look_at(Vector3(0, 5, -60)); cam.far = 900.0; cam.current = true
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); await get_tree().create_timer(3.0).timeout
	print("BENCH chip %s" % RenderingServer.get_video_adapter_name())
	for turn in 2:
		for fine: String in ["", "_hi", "_hi dressed"]:
			var all: Array[Node3D] = []
			for i in 1:
				var m := ModelLib.make("boss/colossus" + fine.get_slice(" ", 0)); if "dressed" in fine: ModelLib.dress(m)
				add_child(m); m.position = Vector3(-13 + 13 * i, Game.terrain.height_at(-13 + 13 * i, -60), -60); m.rotation.y = PI; all.append(m)
			await get_tree().create_timer(1.5).timeout; var gpu := 0.0; var cpu := 0.0
			for k in 240: await get_tree().process_frame; cam.current = true; gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			print("BENCH %s: %.2f ms on the graphics chip, %.2f ms to prepare, %d triangles in the picture" % [(fine if fine else "light").rpad(12), gpu / 240.0, cpu / 240.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			for m in all: m.queue_free()
	get_tree().quit()
