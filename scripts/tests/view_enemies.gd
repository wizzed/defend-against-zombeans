extends Node
## Everything the enemy does that is worth looking at, in one run of pictures.
##   tools/gd.sh <box> res://scripts/tests/view_enemies.tscn --resolution 1600x900 -- --test --out=C:/.../enemies [--map=ring] [--only=tower,hulk]
var _cam: Camera3D

func _snap(id: String, from: Vector3, at: Vector3, fov := 65.0) -> void:
	_cam.fov = fov; _cam.global_position = from; _cam.look_at(at); _cam.make_current()
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), id]); print("SHOT ", id, " live=", Game.horde.alive_count)
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _want(id: String) -> bool: return not Game.flag("only") or id in Game.arg("only").split(",")
func _boss() -> BigEnemy: return Game.bosses.active[-1] if not Game.bosses.active.is_empty() else null
func _side(b: BigEnemy, d: float, up: float) -> Vector3: return b.global_position + b.inward() * d + b.global_basis.x * d * 0.55 + Vector3.UP * up

func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4"))); add_child(GameWorld.new())
	await get_tree().physics_frame
	_cam = Camera3D.new(); _cam.far = 1200; add_child(_cam)
	Game.hud.guide.skip(); Game.hud.hide(); Game.build.town_hall.hp = 1e8
	var can := Terrain.canyon(); var s := Game.siren; var p := Game.player; var h := Game.horde
	s.level = 5; s.unlocked = 5; s.mix = PackedInt32Array([42, 24, 14, 14, 6]); s.cmd_set_volume(330); Game.director.heard = 330.0; Game.director.known = 330.0
	for k in (12 if can else 0): Game.build.place_free("steel_wall", Game.build.snap(Vector3(-44 + k * 8.0, 0, -29), "steel_wall", 0), 0, 3)
	var n := Vector3(0, 0, -1) if can else Vector3(0, 0, -1)
	await _wait(9.0)
	if _want("gate"):
		for k in 3: await _wait(0.35); await _snap("gate%d" % k, Vector3(-6, 20, -146) if can else n * 60.0 + Vector3.UP * 5.0, Vector3(4, 15, -190) if can else n * 130.0)
	if _want("hill"):
		await _wait(3.0); await _snap("hill", Vector3(10, 9, -84) if can else n * 40.0 + Vector3.UP * 6.0, Vector3(0, 8, -150) if can else n * 120.0)
		await _snap("trail", Vector3(-20, 16, -52), Vector3(5, 0, -92))
	if _want("line"):
		# One of each, side by side at 60 m: can you still tell them apart?
		var kinds := [[0, 0], [1, 0], [1, 1], [2, 0], [2, 2], [2, 3], [3, 0], [3, 4], [4, 0]]; var z0 := -96.0
		h.clear(); s.cmd_set_volume(0); await _wait(0.2); s.cmd_set_volume(20)
		for q: float in [0.0, 4.0]:
			for k in kinds.size(): h.spawn(kinds[k][0], -20.0 + k * 5.0, z0 - q, kinds[k][1])
		await _wait(0.6); await _snap("line60", Vector3(0, 4.0, z0 + 58.0), Vector3(0, 5, z0), 60.0); await _snap("line_near", Vector3(0, 4.0, z0 + 21.0), Vector3(0, 2, z0), 60.0)
		s.cmd_set_volume(330)
	if _want("tower") and Game.dread:
		p.global_position = Vector3(9, Game.terrain.height_at(9, -131) + 0.2, -131)
		for k in 6: await _wait(0.3); p.hp = p.max_hp; await _snap("tower%d" % k, p.global_position + Vector3(3.5, 3.4, 9), Vector3(6, 14, -166), 75.0)
		p.global_position = Vector3(0, Game.terrain.height_at(0, -156) + 0.2, -156)
		for k in 2: await _wait(0.45); p.hp = p.max_hp; await _snap("camp%d" % k, p.global_position + Vector3(3, 3.4, 10), p.global_position + Vector3(0, 6, -14), 75.0)
		p.global_position = Vector3(0, 0.3, -8)
	for kind: String in ["hulk", "broodmother", "dreadnought"]:
		if not _want(kind): continue
		p.hp = p.max_hp; Game.bosses.spawn_miniboss(kind); var b := _boss()
		await _wait(1.5); await _snap(kind + "_enter0", _side(b, 30.0, 9.0), b.global_position + Vector3.UP * b.height * 0.5)
		await _wait(2.0); await _snap(kind + "_enter1", _side(b, 22.0, 6.0), b.global_position + Vector3.UP * b.height * 0.5)
		await _wait(1.2)
		var at: Vector3 = {"hulk": Vector3(12, 0, -62), "broodmother": Vector3(30, 0, -58), "dreadnought": Vector3(-6, 0, -96)}[kind]
		b.global_position = at + Vector3.UP * Game.terrain.height_at(at.x, at.z)
		var act: StringName = {"hulk": &"windup", "broodmother": &"spit", "dreadnought": &"horn"}[kind]
		if kind == "dreadnought": await _wait(5.0); b.set("_horn_t", 0.0)
		for k in 900:
			if b.act == act: break
			await get_tree().physics_frame
		await _wait(0.8); await _snap(kind + "_attack0", _side(b, 24.0, 8.0), b.global_position + b.inward() * 5.0 + Vector3.UP * b.height * 0.4, 45.0)
		await _wait(1.0); await _snap(kind + "_attack1", _side(b, 24.0, 8.0), b.global_position + b.inward() * 5.0 + Vector3.UP * b.height * 0.4)
		Game.bosses.host_event(&"ev_die", [b.uid]); var look := b.global_position + b.inward() * 4.0 + Vector3.UP * b.height * 0.4; var eye := _side(b, 26.0, 9.0)
		for k in 4: await _wait(0.85); await _snap("%s_die%d" % [kind, k], eye, look)
	print("VIEW done fps=", Engine.get_frames_per_second(), " sim=%.2f ms" % h.sim_ms); get_tree().quit()
