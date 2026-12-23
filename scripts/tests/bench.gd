extends Node
## How long loading takes and what a frame costs, stage by stage.
##   tools/gd.sh <box> res://scripts/tests/bench.tscn --resolution 1920x1080 [--gpu-index 1] -- --test --map=canyon [--stages=start,mid,late] [--secs=4] [--out=C:/.../x] [--set=shadows:0,render_scale:0.5]
## cpu: whole frame on the main thread; sim: 60 Hz game steps; rcpu, rgpu: drawing, by the processor and by the graphics chip.
var _t0 := 0
func ms() -> int: return Time.get_ticks_msec() - _t0
func _ready() -> void:
	_t0 = Time.get_ticks_msec(); print("BENCH engine up after %d ms on %s, %s" % [_t0, RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	for kv in Game.arg("set", "").split(",", false): var q := kv.split(":"); Settings.values[q[0]] = str_to_var(q[1])
	# --real: as a player gets it, with the frame limit and Thrift at work. Then "busy" says how hard the chips work, which is what makes a laptop hot.
	if Game.flag("real"): Engine.max_fps = 60
	if Game.arg("preset", "") != "": Settings.values.merge(DisplayOptions.PRESETS[int(Game.arg("preset"))], true); print("BENCH quality ", DisplayOptions.NAMES[int(Game.arg("preset"))])
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	if Game.flag("menu"):
		var m: Node = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(m); print("BENCH menu built %d ms" % ms()); await get_tree().process_frame; await RenderingServer.frame_post_draw; print("BENCH menu first picture %d ms" % ms())
		await _measure("menu"); m.queue_free(); await get_tree().process_frame; _t0 = Time.get_ticks_msec()
	seed(5); GameState.reset(5); var w := GameWorld.new(); add_child(w); print("BENCH world built %d ms" % ms()); await get_tree().process_frame; await RenderingServer.frame_post_draw; print("BENCH world first picture %d ms" % ms())
	for k in 10: await get_tree().process_frame
	print("BENCH ten pictures later %d ms" % ms()); Game.hud.guide.off = true; Game.player.max_hp = 1e9; Game.player.hp = 1e9
	for s in Game.arg("stages", "start,mid,late").split(","):
		if s != "start": _village(s)
		await _measure(s)
		if Game.flag("strip"): await _strip(s)
	get_tree().quit()
## Takes one thing after the other out of the picture and says what that saved.
func _gpu() -> Array:
	var rid := get_viewport().get_viewport_rid(); for k in 4: await get_tree().process_frame
	var sum := 0.0; var n := 0; var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 350 or n < 6: await get_tree().process_frame; sum += RenderingServer.viewport_get_measured_render_time_gpu(rid); n += 1
	return [sum / n, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
func _strip(stage: String) -> void:
	var w := Game.world; var e := Game.env.env; var vp := get_viewport(); var base := await _gpu(); print("STRIP %s all %.1f ms" % [stage, base[0]])
	var steps := {
		"sky": [func() -> void: Game.env._dome.visible = false, func() -> void: Game.env._dome.visible = true], "glints": [func() -> void: e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED, func() -> void: e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY],
		"ssao": [func() -> void: e.ssao_enabled = false, func() -> void: e.ssao_enabled = true], "glow": [func() -> void: e.glow_enabled = false, func() -> void: e.glow_enabled = true],
		"msaa 3d": [func() -> void: vp.msaa_3d = Viewport.MSAA_DISABLED, func() -> void: vp.msaa_3d = Viewport.MSAA_2X], "msaa 2d": [func() -> void: vp.msaa_2d = Viewport.MSAA_DISABLED, func() -> void: vp.msaa_2d = Viewport.MSAA_4X],
		"sun shadow": [func() -> void: Game.env.sun.shadow_enabled = false, func() -> void: Game.env.sun.shadow_enabled = true],
		"half size": [func() -> void: vp.scaling_3d_scale *= 0.5, func() -> void: vp.scaling_3d_scale *= 2.0], "hud": [func() -> void: Game.hud.visible = false, func() -> void: Game.hud.visible = true], "all 3d": [func() -> void: vp.disable_3d = true, func() -> void: vp.disable_3d = false]}
	for k: String in ["Env", "FX", "Horde", "Build", "Loot", "Turrets", "Units"]:
		var o := w.get_node_or_null(k); if o is Node3D: steps[k] = [func() -> void: o.visible = false, func() -> void: o.visible = true]
	var ground: Array = []; var n := 0
	for o in w.get_node("Terrain").get_children(): if o is MeshInstance3D: ground.append(o)
	steps["ground"] = [func() -> void: for o in ground: o.visible = false, func() -> void: for o in ground: o.visible = true]
	for o in w.get_node("Terrain").get_children(): if o is Node3D and not o is MeshInstance3D: n += 1; steps["Terrain %s %d" % [o.name, n]] = [func() -> void: o.visible = false, func() -> void: o.visible = true]
	for k: String in ["Wall", "Spurs"]: var o: Node3D = w.get_node("Terrain/Scenery").get_node_or_null(k); if o: steps["Scenery " + k] = [func() -> void: o.visible = false, func() -> void: o.visible = true]
	for k: String in ["Clouds"]: steps[k] = [func() -> void: for c in Game.env._clouds: c.visible = false, func() -> void: for c in Game.env._clouds: c.visible = true]
	for k in Game.arg("skip", "").split(","): steps.erase(k)
	for k: String in steps:
		steps[k][0].call(); var r := await _gpu(); steps[k][1].call()
		if absf(base[0] - r[0]) > base[0] * 0.01 or base[1] - r[1] > 20: print("STRIP %-7s without %-28s %6.1f ms saved  %5dk triangles  %4d draws" % [stage, k, base[0] - r[0], base[1] - r[1], base[2] - r[2]])
func _village(stage: String) -> void:
	var late := stage == "late"; var b := Game.build; Economy.bank = {"usd": 9e6, "scr": 9000, "cor": 9000, "hrt": 900}; b.town_hall.hp = 1e12
	var kinds := ["gatling", "tesla", "watchtower", "mortar", "frost", "gatling", "watchtower", "tesla", "artillery", "railsniper", "laser", "gatling"]; var n := 0; var want := 70 if late else 22
	for z in range(int(b.front()) + 4, 40, 6):
		for x in range(-42, 43, 7):
			if n >= want: break
			var id: String = kinds[(n * 5) % kinds.size()]; var p := b.snap(Vector3(x, 0, z), id, 0)
			if b.why_not(id, p, 0) == "": b.place_free(id, p, 0, 3 if late else 2); n += 1
	for id in ["barracks", "scavenger_hub"]:
		for k in 80:
			var p := b.snap(Vector3(randf_range(-40, 40), 0, randf_range(-20, 40)), id, 0)
			if b.why_not(id, p, 0) == "": b.place_free(id, p, 0, 2); break
	var s := Game.siren; s.unlocked = 5 if late else 3; s.mix = PackedInt32Array([35, 30, 17, 12, 6] if late else [50, 35, 15, 0, 0]); s.level = 6 if late else 3
	# A crowd that is already on its way, spread over the whole march.
	var live := int(Game.arg("live", "5000")) if late else 1200
	for k in live:
		var p := Vector3(randf_range(-40, 40), 0, randf_range(-230, b.front() - 14.0)) if Terrain.canyon() else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(70, 200)
		Game.horde.spawn(k % (5 if late else 3), p.x, p.z)
	s.cmd_set_volume(600 if late else 200); Game.horde.relaxed = false; print("BENCH %s: %d buildings, %d zombies" % [stage, b.buildings.size(), Game.horde.alive_count])
func _measure(what: String) -> void:
	var rid := get_viewport().get_viewport_rid(); if Game.flag("real") and Thrift.it: Thrift.it.set_process(true); await get_tree().create_timer(5.0).timeout
	await get_tree().create_timer(1.5).timeout
	var t := Time.get_ticks_usec(); var n := 0; var sum := {"proc": 0.0, "sim": 0.0, "rcpu": 0.0, "rgpu": 0.0, "setup": 0.0}; var worst := PackedFloat32Array(); var last := t; var end := t + int(float(Game.arg("secs", "4")) * 1e6)
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame; var now := Time.get_ticks_usec(); worst.append((now - last) / 1000.0); last = now; n += 1
		sum.proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; sum.sim += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		sum.rcpu += RenderingServer.viewport_get_measured_render_time_cpu(rid); sum.rgpu += RenderingServer.viewport_get_measured_render_time_gpu(rid); sum.setup += RenderingServer.get_frame_setup_time_cpu()
	worst.sort(); var el := (Time.get_ticks_usec() - t) / 1e6; var pm := Performance
	print("BENCH %-6s fps %5.0f | worst 1%% %5.1f ms | process %5.2f sim %5.2f rcpu %5.2f setup %5.2f rgpu %6.2f | draws %d prims %dk objects %d nodes %d | vram %d MB | live %d" % [what, n / el, worst[int(worst.size() * 0.99)], sum.proc / n, sum.sim / n, sum.rcpu / n, sum.setup / n, sum.rgpu / n,
		pm.get_monitor(pm.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), pm.get_monitor(pm.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, pm.get_monitor(pm.RENDER_TOTAL_OBJECTS_IN_FRAME), pm.get_monitor(pm.OBJECT_NODE_COUNT), pm.get_monitor(pm.RENDER_VIDEO_MEM_USED) / 1048576, Game.horde.alive_count if Game.horde else 0])
	print("BENCH %-6s busy: graphics %d%%, main thread %d%% | render scale %.2f" % [what, roundi(sum.rgpu / n * (n / el) / 10.0), roundi((sum.proc + 0.0) / n * (n / el) / 10.0), get_viewport().scaling_3d_scale])
	if Game.arg("out", "") != "": get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), what])
