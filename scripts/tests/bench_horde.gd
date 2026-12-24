extends "res://scripts/tests/bench.gd"
## The horde alone: what it costs to draw from two places, and what every system costs per 60 Hz step in a full siege.
##   tools/gd.sh <box> [--gpu-index 1] --resolution 1920x1080 res://scripts/tests/bench_horde.tscn -- --test --map=canyon [--only=sim|gpu] [--live=5000] [--warm=6] [--preset=0] [--set=shadows:0] [--out=C:/.../x]
## sim: main-thread ms per step for each system; "threads" is what one horde tick costs all workers together.
var _cost := {}
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	for kv in Game.arg("set", "").split(",", false): var q := kv.split(":"); Settings.values[q[0]] = str_to_var(q[1])
	if Game.arg("preset", "") != "": Settings.values.merge(DisplayOptions.PRESETS[int(Game.arg("preset"))], true)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	seed(5); GameState.reset(5); add_child(GameWorld.new())
	for k in 10: await get_tree().process_frame
	while not Audio._warm.is_empty(): await get_tree().process_frame  # Sounds load bit by bit after the start: not part of a siege.
	Game.hud.guide.off = true; Game.player.max_hp = 1e9; Game.player.hp = 1e9; _village("late")
	# --spare=60 draws what the game drew before it kept to the camera's cone.
	Game.horde.view.spare = deg_to_rad(float(Game.arg("spare", "0")))
	var only := Game.arg("only", "")
	for k in int(float(Game.arg("warm", "6")) * 60.0): await get_tree().physics_frame
	if only != "gpu": await _sim_cost()
	if only != "sim": await _gpu_cost()
	get_tree().quit()

func _walk(n: Node, out: Array[Node], drawn: Array[Node]) -> void:
	if n != self and n.is_physics_processing() and n.get_script() and n.has_method("_physics_process"): out.append(n)
	if n != self and n.is_processing() and n.get_script() and n.has_method("_process"): drawn.append(n)
	for c in n.get_children(): _walk(c, out, drawn)

func _sim_cost() -> void:
	var all: Array[Node] = []; var drawn: Array[Node] = []; _walk(get_tree().root, all, drawn); var look := {}
	for n in all: n.set_physics_process(false)
	for n in drawn: n.set_process(false)
	var h := Game.horde; var steps := int(Game.arg("steps", "240")); var most := 0.0; var worst := 0.0; var sum := 0.0
	for s in steps:
		await get_tree().physics_frame; var step := 0.0
		for n in all:
			if not is_instance_valid(n): continue
			var key: String = (n.get_script() as Script).resource_path.get_file(); var t := Time.get_ticks_usec(); n._physics_process(1.0 / 60.0); var c := Time.get_ticks_usec() - t
			_cost[key] = float(_cost.get(key, 0.0)) + c; step += c
		worst = maxf(worst, step); sum += step
		# One frame for each step, as at 60 fps.
		for n in drawn:
			if not is_instance_valid(n): continue
			var key: String = (n.get_script() as Script).resource_path.get_file(); var t := Time.get_ticks_usec(); n._process(1.0 / 60.0); look[key] = float(look.get(key, 0.0)) + Time.get_ticks_usec() - t
	most = sum / steps / 1000.0; var keys := _cost.keys(); keys.sort_custom(func(a: String, b: String) -> bool: return _cost[a] > _cost[b])
	print("BENCH sim %s: %.2f ms a step, worst %.2f, live %d, kills %d" % ["canyon" if Terrain.canyon() else "ring", most, worst / 1000.0, h.alive_count, GameState.kills])
	for k: String in keys.slice(0, 9): print("BENCH   %-24s %6.3f ms" % [k, _cost[k] / steps / 1000.0])
	var most2 := 0.0; for k: String in look: most2 += look[k]
	var top := look.keys(); top.sort_custom(func(a: String, b: String) -> bool: return look[a] > look[b])
	print("BENCH drawing side: %.2f ms a frame: %s" % [most2 / steps / 1000.0, ", ".join(top.slice(0, 8).map(func(k: String) -> String: return "%s %.3f" % [k.trim_suffix(".gd"), look[k] / steps / 1000.0]))])
	if h.get("cost"): print("BENCH   one horde tick: before %.2f, workers %.2f, pictures %.2f, grid %.2f, results %.2f ms" % Array(h.cost.slice(0, 5)))
	# The workers' jobs one after the other on this thread: what they cost together.
	var sum1 := 0; var jobs := 0
	for k in 12:
		jobs = h.call("_hand_out"); var t0 := Time.get_ticks_usec()
		for j in jobs: h._sim(j)
		sum1 += Time.get_ticks_usec() - t0; h.tick(); h.tick()
	print("BENCH   the workers' part, one core: %.2f ms for %d jobs" % [sum1 / 12000.0, jobs])
	if h.get("view"): print("BENCH   drawn: lens %d, near %d, low %d, far %d" % Array(h.view.drawn))
	for n in all: if is_instance_valid(n): n.set_physics_process(true)
	for n in drawn: if is_instance_valid(n): n.set_process(true)

func _gpu_ms(secs: float) -> float:
	var rid := get_viewport().get_viewport_rid(); for k in 4: await get_tree().process_frame
	var l := PackedFloat32Array(); var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0 or l.size() < 6: await get_tree().process_frame; l.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	l.sort(); return l[l.size() / 2]

## Everything stands still; the horde is switched on and off in turns, so a drifting clock cannot fool us.
func _gpu_cost() -> void:
	var h := Game.horde; var cam := Camera3D.new(); add_child(cam); var line := Game.build.front(); var eye := Vector3(0, 0, line - 2.0) if Terrain.canyon() else Vector3(0, 0, -Game.build.border_distance(Vector3.ZERO) * -1.0 - 2.0)
	eye.y = Game.terrain.height_at(eye.x, eye.z) + 4.5; get_tree().paused = true; h.process_mode = Node.PROCESS_MODE_INHERIT
	for v: String in Game.arg("views", "base,wall,away").split(","):
		if v != "base": cam.global_position = eye; cam.rotation = Vector3(-0.08, 0 if v == "wall" else PI, 0); cam.far = 600.0; cam.fov = 75.0; cam.make_current()
		if h.has_method("look_again"): h.call("look_again")
		var on := 0.0; var off := 0.0; var prims := 0; var draws := 0; const N := 3
		for k in N:
			h.visible = true; on += await _gpu_ms(0.7) / N; prims = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)); draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			h.visible = false; off += await _gpu_ms(0.7) / N
		prims -= int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)); draws -= int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); h.visible = true
		print("BENCH gpu %-5s all %6.2f ms, horde %6.2f ms, %5dk triangles, %3d draws" % [v, on, on - off, prims / 1000, draws])
		for k in 3: await get_tree().process_frame
		if Game.arg("out", "") != "": get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), v])
	get_tree().paused = false
