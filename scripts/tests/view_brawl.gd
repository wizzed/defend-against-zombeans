extends Node
## Single zombies against a player: the blows, the lob, the fuse, the pounce, and how they run at the far end and walk at yours.
##   tools/gd.sh <box> res://scripts/tests/view_brawl.tscn --resolution 1280x720 -- --test --out=C:/.../brawl [--map=ring]
var _cam: Camera3D
var h: HordeManager
var p: PlayerController
func _wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _g(x: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z), z)
func _snap(id: String, from: Vector3, at: Vector3, fov := 60.0) -> void:
	_cam.fov = fov; _cam.global_position = from; _cam.look_at(at); _cam.make_current()
	for k in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), id]); print("SHOT ", id)
func _put(t: int, x: float, z: float, v := 0) -> int:
	var i := h.spawn(t, x, z, v); h.rise[i] = 0.0; h.stun_t[i] = 0.0; return i

func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().physics_frame
	_cam = Camera3D.new(); _cam.far = 1200; add_child(_cam); Game.hud.guide.skip(); Game.hud.hide(); Game.build.town_hall.hp = 1e8
	h = Game.horde; p = Game.player; p.max_hp = 1e6; p.hp = 1e6; p.virtual_input = true; var d := Game.director; d.process_mode = PROCESS_MODE_DISABLED; Game.siren.process_mode = PROCESS_MODE_DISABLED; Game.turrets.process_mode = PROCESS_MODE_DISABLED; h.relaxed = false
	var z := -72.0; var eye := _g(7, z + 6) + Vector3.UP * 3.5; var mid := _g(0, z - 1) + Vector3.UP * 1.2
	for k: Array in [[4, "slam"], [3, "bash"]]:
		h.clear(); p.teleport(_g(0, z)); await _wait(0.2); var i := _put(k[0], 0, z - 3.0)
		for n in 200:
			if h.act[i] == HordeBrawl.WIND: break
			await get_tree().physics_frame
		await _wait(0.45); await _snap(k[1] + "_windup", eye, mid); await _wait(0.55 if k[0] == 4 else 0.2); await _snap(k[1] + "_hit", eye, mid)
	h.clear(); p.teleport(_g(0, z)); await _wait(0.2); var s := _put(2, 0, z - 1.6, 3); await _wait(0.7); await _snap("fuse", eye, mid); await _wait(0.45); await _snap("fuse_boom", eye, mid)
	h.clear(); p.teleport(_g(0, z)); await _wait(0.2); s = _put(2, 0, z - 14, 2); d._spitters[s] = 0.0; d.process_mode = PROCESS_MODE_INHERIT; await _wait(1.1); await _snap("lob", _g(9, z + 7) + Vector3.UP * 5, _g(0, z - 5)); await _wait(0.9); await _snap("puddle", eye, mid)
	h.clear(); d.process_mode = PROCESS_MODE_DISABLED; p.teleport(_g(0, z)); await _wait(0.2); s = _put(1, 0, z - 9, 1); await _wait(0.75); await _snap("pounce", _g(9, z + 2) + Vector3.UP * 3, _g(0, z - 4))
	# The same rank at the far end and at the base, nobody near.
	p.teleport(_g(0, 20))
	for q: Array in [["far", -142.0 if Terrain.canyon() else -125.0], ["near", -34.0]]:
		h.clear(); for k in 30: _put([0, 0, 1, 2, 3, 4][k % 6], -14.5 + k % 10 * 3.0, q[1] - 6.0 - k / 10 * 3.0)
		await _wait(1.6); await _snap("pace_" + q[0], _g(-9, q[1] + 13) + Vector3.UP * 4, _g(0, q[1]) + Vector3.UP * 1.0)
	h.clear(); p.teleport(_g(0, z)); for k in 90: _put(k % 2, -30 + k % 15 * 4.0, z - 22.0 - k / 15 * 4.0)
	await _wait(1.2); await _snap("pack", p.global_position + Vector3(0, 7, 12), _g(0, z - 16))
	print("VIEW done"); get_tree().quit()
