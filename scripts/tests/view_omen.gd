extends Node
## Boss time in pictures: every boss that waits, from the village, the wall, over the shoulder of the hall and from high up.
##   tools/gd.sh omen_view res://scripts/tests/view_omen.tscn --resolution 1600x900 -- --test --out=C:/.../shots/omen/c [--map=ring] [--low] [--gates=0,2,3,6] [--views=eye,wall] [--vol=300] [--size=large]
var cam: Camera3D
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	BossManager.patient = true
	if Game.flag("low"): DisplayOptions.set_preset(DisplayOptions.POTATO)
	elif Game.flag("best"): DisplayOptions.set_preset(4)
	if Game.flag("pad"): Pad.use(true)
	GameState.goal = int(Game.arg("goal", "1000000")); GameState.reset(int(Game.arg("seed", "4"))); var w := GameWorld.new(); add_child(w); await get_tree().physics_frame
	Game.hud.guide.off = true; await secs(0.5); Game.hud.messages._queue.clear(); Game.hud.messages._banner = {}
	cam = Camera3D.new(); cam.fov = 75; cam.far = 900; add_child(cam)
	var p := Game.player; p.max_hp = 1e7; p.hp = 1e7; p.virtual_input = true; var c := Terrain.canyon(); Game.build.town_hall.hp = 1e7
	if Game.flag("village"):
		for k in 22: Game.build.place_free("wood_wall" if k % 7 != 3 else "gate", Game.build.snap(Vector3(-42.0 + k * 4.0, 0, -27), "wood_wall", 0), 0, 1)
	if Game.flag("vol"): Game.siren.level = 5; Game.siren.unlocked = 5; Game.siren.ev_mix(PackedInt32Array([30, 30, 20, 10, 10])); Game.siren.ev_volume(int(Game.arg("vol"))); await secs(14.0)
	if Game.flag("cost"): await _cost(); return
	var at := {"eye": [Vector3(3, 1.8, 12), Vector3(0, 12, -100)], "wall": [Vector3(3, 5.5, -24), Vector3(0, 14, -120)], "south": [Vector3(0, 5, -20), Vector3(0, 0, 30)],
		"top": [Vector3(0, 60, 40), Vector3(0, 0, -60)], "field": [Vector3(8, 4, -70), Vector3(0, 22, -180)], "map": [Vector3(0, 200, -60), Vector3(0, 0, -61)]}
	for g in Game.arg("gates", "0,1,2,3,6").split(","):
		var k := int(g); GameState._next_ms = k; GameState.kills = GameState.cap() - 40; Game.hud.counter.shown = GameState.kills; Game.hud.counter._last_kills = GameState.kills; Game.hud.messages._next = 99
		await secs(1.0); Game.env.snap()
		if k == int(Game.arg("gates", "0,1,2,3,6").split(",")[0]) and Game.flag("before"): p.teleport(Vector3(2, 0.3, -14 if c else 14)); p.bot_look(0.0, 0.1); await secs(0.3); await _snap("%d_hud_before" % k)
		GameState.add_kills(60); await secs(0.1); cam.clear_current(); p.camera.make_current(); p.teleport(Vector3(2, 0.3, -14 if c else 14)); p.bot_look(0.0, 0.1); await secs(1.0 if not Game.flag("late_sign") else 6.0)
		if Game.flag("hud"): await _snap("%d_hud_moment" % k); await secs(5.0); await _snap("%d_hud" % k)
		else: await secs(3.0)
		Game.hud.visible = false; cam.make_current()
		for v in Game.arg("views", "eye,wall,field,top,south").split(",", false):
			var a: Vector3 = at[v][0]; a.y += Game.terrain.height_at(a.x, a.z); cam.global_position = a; cam.look_at(at[v][1], Vector3.UP if v != "map" else Vector3.FORWARD); await secs(0.4); await _snap("%d_%s" % [k, v])
		print("OMEN gate=", k, " who=", w.get_node("Omen").who, " tall=", w.get_node("Omen")._tall, " foot=", w.get_node("Omen")._foot, " fps=", Engine.get_frames_per_second())
		if Game.flag("ring"):
			# With --intro: from the bell to the real one. The world may stand still, so these clocks run on.
			Game.hud.visible = true; cam.clear_current(); p.camera.make_current(); await secs(0.5); Net.send_cmd(&"siren", &"cmd_ring")
			for i in 12: await get_tree().create_timer(0.35, true, false, true).timeout; await _snap("%d_ring_%02d" % [k, i])
			get_tree().quit(); return
		Game.hud.visible = true; GameState._next_ms = 99; GameState.kills = 0; await secs(3.5)
	get_tree().quit()
## --cost --old=<folder with the shaders as they were>: milliseconds of the graphics chip and of BossOmen, without and with a boss that waits.
func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; Game.hud.visible = false; cam.global_position = Vector3(3, 6.5, -24); cam.look_at(Vector3(0, 10, -120)); cam.make_current()
	Thrift.it.set_process(false); var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); var o: BossOmen = Game.world.get_node("Omen"); var new := {}; var e := Game.env
	var mats: Array = [[e._sky, "sky_dome"], [Game.terrain._mats[0], "ground" if int(Settings.get_v("detail")) >= 2 else "ground_lite"], [Game.terrain._mats[1], "grass"], [Game.terrain._mats[2], "grass"], [Game.terrain._mats[3], "grass"]]
	for m: Array in mats: new[m[1]] = m[0].shader
	for round_ in 3:
		for mode: String in ["old", "none", "waits"]:
			for m: Array in mats:
				var s: Shader = new[m[1]]
				if mode == "old": s = Shader.new(); s.code = FileAccess.get_file_as_string("%s/%s.gdshader" % [Game.arg("old"), m[1]])
				m[0].shader = s
			GameState._next_ms = 0; GameState.kills = GameState.cap() if mode == "waits" else 0; await secs(4.0); e.mood = Vector4(1, 0, 0, 0)
			var gpu := 0.0; var cpu := 0.0
			for k in 300:
				await get_tree().process_frame; gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			var t := Time.get_ticks_usec(); for k in 200: o._process(0.0001)
			print("COST %s gpu %.3f ms, draw cpu %.3f ms, script %.4f ms" % [mode, gpu / 300.0, cpu / 300.0, (Time.get_ticks_usec() - t) / 200000.0])
	get_tree().quit()
func _snap(id: String) -> void:
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), id])
