extends PlayKit
## The game from above (TopView): a normal fight, or --boss=hulk / colossus. Pictures, and whether shots land where the pointer is.
##   tools/gd.sh <box> res://scripts/tests/view_top.tscn --resolution 1280x720 -- --test --map=canyon --out=C:/.../x [--boss=colossus]
func snap(n: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n])
func give(id: String, mk: int) -> void:
	if not id in Game.gadgets.loadout(1).weapons: Game.gadgets.loadout(1).weapons.append(id)
	p.weapons.give(id); for k in range(2, mk + 1): Game.gadgets.ev_upgraded(1, id, k)
	p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill()
func point(at: Vector3) -> void: p.set_cursor(p.camera.unproject_position(at))
func play() -> void:
	await fresh(100_000); rich(); Game.hud.guide.skip(); p.max_hp = 1e7; p.hp = 1e7; hall().hp = 1e9
	p.teleport(ground(0, -34)); p.top.set_on(true); await secs(1.0)
	match Game.arg("boss", ""):
		"": await _crowd()
		"colossus": await _giant()
		"close": await _close()
		"behind": await _behind()
		_: await _mini(Game.arg("boss"))
## Zombeans all around: how far you see behind you with the pointer ahead, behind, and with the Colossus there.
func seen(tag: String) -> void:
	var r := get_viewport().get_visible_rect().size; var g := p.global_position; var o := p.camera.global_position; var out := []
	for y: float in [0.0, r.y]:
		var d := p.camera.project_ray_normal(Vector2(r.x * 0.5, y)); var t := (g.y - o.y) / d.y; out.append((Basis(Vector3.UP, -p.top.heading) * (o + d * t - g)).z if d.y < 0.0 else -INF)
	print("SEEN %s: %.0f m ahead, %.0f m behind" % [tag, -out[0], out[1]]); await snap(tag)
func _behind() -> void:
	var mid := get_viewport().get_visible_rect().size; h.clear(); p.set_cursor(mid * Vector2(0.5, 0.35)); await secs(2.0); await seen("calm")
	p.set_cursor(mid * Vector2(0.5, 0.94)); await secs(1.5); await seen("calm_back"); wake()
	p.set_build_mode(true); await secs(1.2); await snap("build"); p.set_build_mode(false); await secs(0.8)
	p.teleport(ground(0, 6)); p.set_cursor(mid * Vector2(0.45, 0.5)); await secs(1.0); await snap("town"); p.teleport(ground(0, -34)); await secs(0.6)
	for tag: String in ["round", "round_back"]:
		h.clear(); p.set_cursor(mid * Vector2(0.5, 0.94 if tag == "round_back" else 0.35))
		for n in 4:
			for k in 40: var a := TAU * k / 40.0; var c := p.global_position; h.spawn(k % 5, c.x + sin(a) * 19.0, c.z + cos(a) * 19.0)
			await secs(0.5)
		await seen(tag)
func _crowd() -> void:
	wake(); give("carbine", 3)
	for k in 70: h.spawn([0, 0, 1, 2, 3][k % 5], randf_range(-14, 14), randf_range(-60, -42))
	await secs(0.4); var k0 := GameState.kills
	for id: String in ["carbine", "pump", "flamethrower", "grenadelauncher", "sniper", "laserchain"]:
		give(id, 3); for k in 45: h.spawn([0, 0, 1, 2][k % 4], randf_range(-12, 12), randf_range(-56, -44))
		p.bot_move(Vector2(0.7, 0.2)); k0 = GameState.kills
		for k in 90:
			var i := h.find_target(p.global_position, 40.0, 0.0)
			if h.alive(i): point(h.pos_of(i))
			p.bot_fire(h.alive(i) and (DB.weapon(id).mode in ["auto", "spray"] or k % 4 < 2)); await get_tree().physics_frame
			if k == 60: await snap(id)
		p.bot_fire(false); print("GUN %s killed %d in 1.5 s" % [id, GameState.kills - k0]); idle(); p.teleport(ground(0, -34)); await secs(0.6)
	h.clear(); await secs(0.3); p.set_build_mode(true); await secs(0.8); await snap("build"); p.set_build_mode(false); await secs(0.8); await snap("back"); check(p.top.on, "still from above after building")
	p.top.set_on(false); await secs(0.5); await snap("fps")
func _fight(x: BigEnemy, t: float, every: float, tag: String) -> void:
	var clock := 0.0; var next := 0.6; var n := 0; var caught := {}; var hp := x.hp; var off := 0.0; var small := 0
	while clock < t and is_instance_valid(x) and not x.dead:
		var w := x.weak_points(); var at := x.global_position + Vector3.UP * x.height * 0.4
		if not w.is_empty(): at = w[int(clock * 0.5) % w.size()].pos
		if not p.camera.is_position_behind(at): point(at)
		p.bot_move(Vector2(sin(clock * 0.8), cos(clock * 0.5) * 0.6)); p.bot_fire(true); p.weapons.refill(); await get_tree().physics_frame; clock += 1.0 / 60.0
		if p.top.caught != "": caught[p.top.caught] = caught.get(p.top.caught, 0) + 1
		var s := p.camera.unproject_position(p.global_position); var r := get_viewport().get_visible_rect(); if not r.has_point(s): off += 1.0 / 60.0
		if p.camera.is_position_behind(x.global_position + Vector3.UP * x.height) or not r.has_point(p.camera.unproject_position(x.global_position + Vector3.UP * x.height * 0.95)): small += 1
		if clock > next: next += every; await snap("%s%d" % [tag, n]); print("AT %.1f act %s dist %.0f phase %d" % [clock, x.act, x.global_position.distance_to(p.global_position), x.phase]); n += 1
	print("FIGHT %s: %.1f s, took %.1f%%, caught %s, bean off screen %.1f s, head off screen %.1f s, dealt %s" % [tag, clock, 100.0 * (hp - x.hp) / x.max_hp if is_instance_valid(x) else 100.0, caught, off, small / 60.0, x.dealt if is_instance_valid(x) else {}]); idle()
func _mini(id: String) -> void:
	give("carbine", 3); wake(); Game.bosses.spawn_miniboss(id, ground(0, -72)); await secs(1.0); await _fight(Game.bosses.active[-1], float(Game.arg("t", "24")), 4.0, id)
func _giant() -> void:
	give("laserchain", 5); Game.bosses.start_finale(); await until(func() -> bool: return Game.bosses.colossus != null, 20.0); await secs(3.0); await snap("start")
	var x := Game.bosses.colossus; x.global_position = ground(0, -84); await secs(1.0); await _fight(x, float(Game.arg("t", "36")), 4.0, "big")
## Things in the way: a tower, then the Colossus standing over you, then falling.
func _close() -> void:
	var roof := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(16, 0.5, 16); roof.mesh = bm; roof.material_override = ModelLib.material("M_vcol"); get_tree().current_scene.add_child(roof); roof.global_position = ground(0, -34) + Vector3.UP * 8.0
	await secs(1.2); await snap("roof"); print("ROOF at ", p.global_position, " peek ", RenderingServer.global_shader_parameter_get("peek"), " shader ", (roof.material_override as ShaderMaterial).shader.resource_path); roof.queue_free()
	var tall := ModelLib.building("titan_wall", 3, Vector3(6, 6, 2)); get_tree().current_scene.add_child(tall); tall.global_position = ground(0, -30.5); tall.scale = Vector3.ONE * 1.6
	p.bot_move(Vector2.ZERO); await secs(1.2); await snap("wall")
	RenderingServer.global_shader_parameter_set("peek", Vector4.ZERO); tall.queue_free()
	Game.bosses.start_finale(); await until(func() -> bool: return Game.bosses.colossus != null, 20.0); await secs(3.0)
	var x := Game.bosses.colossus; x.process_mode = Node.PROCESS_MODE_DISABLED; x.global_position = ground(3, -42); await secs(2.5); await snap("over")
	x.global_position = ground(2, -30); await secs(1.5); await snap("ontop"); x.visible = false; await secs(0.1); await snap("ontop_gone"); x.visible = true; print("AT ", p.global_position, " dead ", p.dead, " down ", p.downed, " model ", p.top.body._model.visible)
	x.process_mode = Node.PROCESS_MODE_INHERIT; x.global_position = ground(0, -62); await secs(0.3); x.die()
	for k in 3: await secs(1.6); await snap("fall%d" % k)
	x.visible = false; await secs(0.1); await snap("fall_gone"); print("AT ", p.global_position, " model ", p.top.body._model.visible)
