extends PlayKit
## Pictures of every objective, of what one carries, the maps, and of a zone changing hands.
##   tools/gd.sh <box> res://scripts/tests/view_objectives.tscn --resolution 1280x720 -- --test --out=C:/.../world/obj [--map=ring] [--only=kinds,maps]
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), name])
func play() -> void:
	await fresh(1_000_000, 4); rich(); var o := Game.objectives; o._next_at = 1e9; p.max_hp = 1e7; p.hp = 1e7; p.weapons.give("carbine"); var cy := Terrain.canyon()
	if want("kinds"):
		wake(false)
		for k in Objectives.ROVING.size():
			var kind: String = Objectives.ROVING[k]; var at := ground([-9.0, 10.0, -13.0, 12.0, -8.0][k], [-66.0, -71.0, -88.0, -92.0, -101.0][k]) if cy else ground(sin(k * 1.25 + 0.4) * 74.0, -cos(k * 1.25 + 0.4) * 74.0)
			var uid := o.open(kind, at); p.teleport(at + ((Vector3(1.5, 0.4, 8) if cy else -at.normalized() * 8.0 + Vector3.UP * 0.4))); await secs(3.6); face(at + Vector3.UP * 1.6); await secs(0.4); await snap("kind_" + kind)
			p.teleport(at + (Vector3(0.6, 0.4, 3.6) if cy else -at.normalized() * 3.6 + Vector3.UP * 0.4)); face(at + Vector3.UP); p.bot_hold("interact", true); await secs(0.8); await snap("hold_" + kind); await secs(5.0); p.bot_hold("interact", false); await secs(0.3); await snap("done_" + kind)
	if want("maps"):
		p.teleport(home()); await secs(0.5); o.open("raid", ground(-30, -70) if cy else ground(-60, -50)); o.open("wreck", ground(28, -60) if cy else ground(75, 20)); o.open("crate", ground(12, -120) if cy else ground(10, 90)); b.place_free("relay", Vector3(6, 0, -37) if cy else Vector3(0, 0, -46)); await secs(4.0)
		p.teleport(ground(3, -26) if cy else ground(0, -24)); face(Vector3(0, 6, -90)); await secs(0.6); await snap("from_wall")
		p.teleport(ground(8, -66) if cy else ground(-64, -30)); o.carry(1, {"scr": 40, "cor": 12}); face(Vector3(0, 4, -120)); p.bot_hold("recall", true); await secs(1.6); await snap("recall"); p.bot_hold("recall", false)
		Game.hud.open_travel(hall()); await secs(1.0); await snap("travel"); Game.hud.close_all()
	if want("zones") and cy:
		await fresh(1_000_000, 4); rich(); o = Game.objectives; o._next_at = 1e9; p.max_hp = 1e7; p.hp = 1e7
		s.level = 4; o.claim_to(-30.0); p.teleport(ground(2, -34)); face(Vector3(0, 5, -80)); await secs(0.6); await snap("zone_before")
		while o.taken < 1: cmd(&"objectives", &"cmd_take", [_next_banner(o)])
		p.teleport(ground(2, -34)); face(Vector3(0, 5, -80)); await secs(1.0); await snap("zone_taken"); p.teleport(ground(20, -20)); face(Game.terrain.scenery.wall.ledge(1, -26.0, 1, 1.6).origin); await secs(0.5); await snap("post")
	# Walking into enemy land: the hint, the outlined flags, the words at one.
	if want("hint") and cy:
		await fresh(1_000_000, 2); rich(); o = Game.objectives; o._next_at = 1e9; p.max_hp = 1e7; p.hp = 1e7; Game.hud.guide.off = true
		p.teleport(ground(2, -32)); face(Vector3(0, 3, -60)); await until(func() -> bool: return String(Game.hud.messages._banner.get("head", "")).begins_with("ENEMY LAND"), 25.0); await secs(0.8); await snap("hint")
		var u := _next_banner(o); var q: Vector3 = o.items[u].pos; p.teleport(q + Vector3(3.0, 0.3, 3.4)); face(q + Vector3.UP * 2.2); await secs(5.0); await snap("at_flag")
		cmd(&"objectives", &"cmd_take", [u]); await secs(3.4); await snap("ours")
	if want("horde"):
		# How the horde splits, and what a crater looks like when they climb out.
		o.claim_to(-30.0); wake(); if cy: for k in 700: h.spawn(k % 4, -45.0 + fposmod(k * 7.3, 90.0), -158.0 + (k % 100) * 0.6)
		else: s._set_relaxed(false); h.relaxed = false; Game.director.process_mode = PROCESS_MODE_INHERIT; s.level = 4; s.cmd_set_volume(200); Game.director.known = 900.0
		p.teleport(home()); await secs(7.0); var cam := Camera3D.new(); cam.fov = 75; cam.far = 1200; add_child(cam); cam.make_current(); Game.hud.hide()
		cam.global_position = Vector3(0, 62, -44) if cy else Vector3(0, 90, 20); cam.look_at(Vector3(0, 0, -100) if cy else Vector3(0, 0, -70)); await secs(1.0); await snap("horde")
		if not cy:
			var f: Dictionary = Game.director.fronts[0]; var at := ground(f.src.x, f.src.y); cam.global_position = at + Vector3.UP * 13.0 + Vector3(3, 0, 6); cam.look_at(at); await secs(1.0); await snap("source")
func home() -> Vector3: return ground(3, 14)
func _next_banner(o: Objectives) -> int:
	for q: Dictionary in o.items.values(): if q.zone == o.next_zone(): p.teleport(q.pos + Vector3(1.5, 0.3, 0)); return q.uid
	return -1
