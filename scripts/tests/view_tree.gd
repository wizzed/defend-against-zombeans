extends Node
## Pictures of the talent tree at every distance, and what a frame of it costs.
##   tools/gd.sh <box> --resolution 1600x900 res://scripts/tests/view_tree.tscn -- --test --out=/abs/path/prefix [--fps]
func _ready() -> void:
	Talents.load_data(); var out := Game.arg("out", "user://tree"); var g := {}; var k := 0
	for t in Talents.all: if t.branch in ["trunk", "fire", "storm", "gunner"] or (t.branch in ["frost", "earth", "wind"] and hash(t.id) % 3 > 0): g[t.id] = int(t.ranks) if hash(t.id) % 4 else 1
	Platform.local.garden = {"seeds": 1000, "planted": Talents._rooted(g), "given": {}, "shape": Talents.SHAPE}
	var m := MainMenu.new(); add_child(m); await get_tree().create_timer(0.6).timeout; m.go("talents"); await get_tree().create_timer(0.8).timeout
	var page: TalentPage = m._page.get_child(0)
	for s: Array in [["all", "", 0.0], ["fire", "fire", 0.0], ["near", "storm", 1.0], ["frost", "frost", 0.0], ["gunner", "gunner", 0.0], ["mid", "wind", 0.42], ["acid", "acid", 0.0], ["again", "", 0.0]]:
		page.fly(s[1]); if s[2] > 0.0: page.want = s[2]
		await get_tree().create_timer(1.0).timeout
		if s[0] == "near": Input.parse_input_event(InputEventMouseMotion.new()); page.by["spark_plugs"].grab_focus(); await get_tree().create_timer(0.4).timeout
		var n := Engine.get_frames_drawn(); var t0 := Time.get_ticks_usec(); var gpu := 0.0; RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		for q in 30: await RenderingServer.frame_post_draw; gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 30.0
		print("TREE %-7s zoom %.2f  %.0f fps  gpu %.2f ms  script %.2f ms" % [s[0], page.zoom, 30e6 / (Time.get_ticks_usec() - t0), gpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, s[0]]); k += 1
	# With a controller: the ring, the hints, and the shoulder buttons from branch to branch.
	Pad.active = true; page.fly("", true); await get_tree().create_timer(0.3).timeout; page.next_branch(1); page.next_branch(1); await get_tree().create_timer(1.0).timeout; get_viewport().get_texture().get_image().save_png("%s_pad.png" % out)
	get_tree().quit()
