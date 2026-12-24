extends Node
## Only zombeans the camera faces are sent to the graphics chip, and nobody in the picture is ever missing: slow and fast turns, a scope, a
## drone from above. Needs a window:  tools/gd.sh <box> --resolution 480x270 res://scripts/tests/test_cone.tscn -- --test --map=canyon|ring
var fails := 0
var h: HordeManager
var cam: Camera3D
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func _ready() -> void:
	GameState.reset(7); GameState.phase = GameState.Phase.PLAYING; add_child(Terrain.new()); h = HordeManager.new(); add_child(h); h.process_priority = 10; h.relaxed = false
	cam = Camera3D.new(); add_child(cam); cam.fov = 75; cam.make_current(); var canyon := Terrain.canyon(); var c := Vector3(0, 0, -60) if canyon else Vector3.ZERO
	for k in 3000: h.spawn(k % 5, randf_range(-44, 44) if canyon else randf_range(-130, 130), randf_range(-160, 38) if canyon else randf_range(-130, 130))
	cam.position = Vector3(c.x, Game.terrain.height_at(c.x, c.z) + 1.8, c.z)
	await get_tree().create_timer(1.0).timeout
	for q: Array in [["standing still", 0.0, 75.0, 1.0], ["looking round", 120.0, 75.0, 2.0], ["a quick turn", 500.0, 75.0, 2.0], ["a wild flick", 1400.0, 75.0, 2.0], ["through a scope", 60.0, 18.0, 1.5]]: await _go(q[0], q[1], q[2], q[3])
	await _stops(); await _zoom()
	cam.position = Vector3(c.x, 60, c.z); cam.rotation = Vector3(-1.45, 0, 0); await _go("a drone looking down", 40.0, 70.0, 1.5, false)
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails); get_tree().quit(fails)

var _missing := 0; var _frames := 0; var _seen := 0; var _drawn := 0; var _again := 0; var _worst := 0
## After everything has moved: is each body in the picture among the instances?
func _look() -> void:
	var have := {}
	for k in h.view._mm.size():
		if not h.view._mi[k].visible: continue
		var mm := h.view._mm[k]; var b := mm.buffer; _drawn += mm.visible_instance_count
		for n in mm.visible_instance_count: var o := n * 12; have[Vector2i(roundi(b[o + 3]), roundi(b[o + 11]))] = true
	var gone := 0
	for l in h.lists:
		for i in l:
			var at := h.pos_of(i) + Vector3.UP * 0.8
			if h.live[i] == 0 or not cam.is_position_in_frustum(at) or cam.global_position.distance_to(at) > 200.0: continue
			_seen += 1; var found := false; var p := Vector2i(roundi(at.x), roundi(at.z))
			for dx in [0, -1, 1]:
				for dz in [0, -1, 1]: if have.has(p + Vector2i(dx, dz)): found = true
			if not found: gone += 1
	_missing += gone; _worst = maxi(_worst, gone); _frames += 1
func _start() -> void: _missing = 0; _frames = 0; _seen = 0; _drawn = 0; _worst = 0
func _tell(what: String, most := 1.0) -> void:
	var share := float(_drawn) / _frames / maxf(h.alive_count, 1)
	check(_missing == 0 and _seen > _frames, "%s: nobody in the picture is missing (%d frames, %d seen in each, %d missing, %d in the worst)" % [what, _frames, _seen / _frames, _missing, _worst])
	check(share < most, "%s: %.0f%% of the horde is drawn" % [what, share * 100.0])
func _go(what: String, speed: float, fov: float, secs: float, narrow := true) -> void:
	cam.fov = fov; _start(); await get_tree().create_timer(0.4).timeout; var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		cam.rotate_y(deg_to_rad(speed) * get_process_delta_time()); await _drawn_now(); _look()
	_tell(what, 0.65 if fov < 30.0 else 0.6 if speed < 200.0 and narrow else 1.01)
## The horde picks in its own _process, after ours; the picture comes right after that.
func _drawn_now() -> void: await RenderingServer.frame_pre_draw
## From rest to a flick and back, again and again: the hardest case, no speed to go by.
func _stops() -> void:
	cam.fov = 75.0; _start()
	for k in 14:
		for f in 12: await _drawn_now(); _look()
		for f in 5: cam.rotate_y(deg_to_rad(28.0)); await _drawn_now(); _look()
	_tell("flicks out of nowhere", 1.01)
func _zoom() -> void:
	_start()
	for k in 6:
		cam.fov = 15.0; for f in 14: await _drawn_now(); _look()
		cam.fov = 90.0; for f in 14: await _drawn_now(); _look()
	_tell("in and out of the scope", 1.01)
