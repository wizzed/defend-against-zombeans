extends PlayKit
## Pictures of the moments a player sees, taken from the real game.
##   tools/gd.sh shots res://scripts/tests/view_play.tscn --resolution 1280x720 -- --test --out=C:/.../shots/play [--only=first,build]
var n := 0
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	n += 1; get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [Game.arg("out"), n, name])

func _grab() -> Image: await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; return get_viewport().get_texture().get_image()
static func _differ(a: Image, c: Image) -> float:
	var n_ := 0; var all := 0
	for y in range(0, a.get_height(), 6):
		for x in range(0, a.get_width(), 6): var d := a.get_pixel(x, y) - c.get_pixel(x, y); all += 1; n_ += int(absf(d.r) + absf(d.g) + absf(d.b) > 0.12)
	return 100.0 * n_ / all
func play() -> void:
	if want("first"):
		await secs(2.0); await snap("title"); main.menu.go("solo"); await secs(1.0); await snap("solo"); press(main.menu, "Crank the Siren"); await secs(1.5); grab(); Game.hud.guide.off = false; await snap("spawn")
		p.bot_press("siren_console"); await secs(1.0); await snap("console"); press(Game.hud.screen, "+10"); await secs(0.3); Game.hud.close_all(); await hunt(12.0); await snap("fight"); await hunt(8.0); await snap("fight2")
		p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); face(b.of_kind("armory")[0].center()); await secs(0.5); await snap("armory_prompt"); p.bot_press("interact"); await secs(1.0); await snap("armory"); Game.hud.close_all()
	if Game.arg("only") == "held":
		# Every gun in the hands, and how much of the picture it takes: as it was, and as it is.
		await fresh(); p.teleport(ground(0, -7.5)); p.bot_look(0, 0.0); Game.hud.visible = false; var rig := p.rig; var now := [rig.trim, rig.back]
		for id: String in ["pistol", "revolvers", "pump", "scrapsmg", "carbine", "sniper", "flamethrower", "minigun", "rocketpod", "plasmasmgs", "railgun", "arccannon"]:
			var part := []
			for set_: Array in [[1.0, Vector3.ZERO], now]:
				rig.trim = set_[0]; rig.back = set_[1]; rig.show_item(id); await secs(0.6); rig._idle = 0.0; rig._blend_relax = 0.0; await secs(0.1); get_tree().paused = true; var a := await _grab(); rig.visible = false; var bare := await _grab(); rig.visible = true; get_tree().paused = false; part.append(_differ(a, bare))
				a.save_png("%s_%s_%s.png" % [Game.arg("out"), id, "now" if set_ == now else "was"])
			note("%s covers %.1f%% -> %.1f%%" % [id, part[0], part[1]])
		Game.hud.visible = true
	if want("guide"):
		# Every step as it looks on screen, with a keyboard and with a pad.
		await fresh(); p.teleport(ground(0, -7.5)); p.bot_look(0, 0.0)
		for pad: bool in [false, true]:
			Pad.use(pad)
			for k in Guide.STEPS.size():
				var g: Guide = Game.hud.guide; g.off = false; g.step = k; g._done = 0.0; g._s = Vector2(1, 0); g.set_process(false); g.visible = true; g.queue_redraw(); await secs(0.05); await snap("guide_%s_%s" % [Guide.STEPS[k].id, "pad" if pad else "key"])
		Pad.use(false); Game.hud.guide.set_process(true)
	if want("map"):
		await fresh(); rich(); p.teleport(ground(0, -7.5)); p.bot_look(0, 0.0); await secs(1.0); await snap("spawn")
		var out := Vector3(12, 0, Terrain.FRONT - 6.0) if Terrain.canyon() else Vector3(0, 0, -44); lay("relay", out); lay("relay", out + (Vector3(-24, 0, -22) if Terrain.canyon() else Vector3(26, 0, 14))); await secs(5.0)
		Game.hud.open_travel(hall()); await secs(1.0); await snap("travel"); Game.hud.close_all(); p.select_building("watchtower"); p._set_overhead(true); await secs(1.2); await snap("overhead"); p._set_overhead(false); p.set_build_mode(false)
		wake(); for k in 120: h.spawn(k % 5, -40.0 + k * 0.66, b.front() - 12.0 - k % 30) if Terrain.canyon() else h.spawn(k % 5, cos(k * 2.4) * 50.0, sin(k * 2.4) * 50.0)
		p.teleport(ground(2, b.front() + 14.0) if Terrain.canyon() else ground(0, -20)); await secs(1.5); await snap("front")
	if want("build"):
		await fresh(); rich(); p.teleport(ground(0, -8)); p.bot_look(0, -0.25); p.select_building("wood_wall"); await secs(0.6); await snap("ghost"); p.select_building("watchtower"); p.bot_look(0.4, -0.3); await secs(0.6); await snap("ghost_tower"); p.set_build_mode(false)
		await ring_of(); await secs(1.5); await snap("ring"); p.teleport(ground(4, -14)); p.bot_look(0.2, -0.05); await secs(0.6); await snap("ring_close"); p.select_building("gate"); p._set_overhead(true); await secs(1.5); await snap("overhead"); p.set_build_mode(false)
		# On the worst slope inside a relay's reach.
		var best := Vector3.ZERO; var steep := 0.0
		for k in 400: var q := ground(cos(k * 2.4) * (30 + k * 0.05), sin(k * 2.4) * (30 + k * 0.05)); var d := absf(Game.terrain.height_at(q.x + 2, q.z) - Game.terrain.height_at(q.x - 2, q.z)) + absf(Game.terrain.height_at(q.x, q.z + 2) - Game.terrain.height_at(q.x, q.z - 2)); if d > steep: steep = d; best = q
		note("steepest %s %.2f m over 4 m" % [best, steep]); lay("relay", best * 1.15, 0, 20.0)
		for id in ["watchtower", "steel_wall", "refinery", "tesla", "spikes"]: lay(id, best, 0, 16.0)
		p.teleport(best * 0.75 + Vector3.UP * 1.5); face(best + Vector3.UP); await secs(1.0); await snap("slope")
	if want("relax"):
		await fresh(); rich(); lay("gatling", Vector3(0, 0, -20)); for k in 40: h.spawn(k % 5, -14 + k * 0.7, -30 - k % 3 * 3)
		p.teleport(ground(0, -12)); p.bot_look(0, 0); await secs(3.0); await snap("relax")
	if want("downed"):
		await fresh(); wake(); for k in 20: h.spawn(0, -4 + k * 0.4, -22)
		await secs(2.0); p.take_damage(500, &"hit"); await secs(1.0); await snap("downed"); await secs(5.0); await snap("up")
	if want("defeat"):
		await fresh(); rich(); lay("gatling", Vector3(0, 0, -20)); cmd(&"siren", &"cmd_set_volume", [60]); await hunt(14.0); GameState.add_kills(300, 1); b.damage(1, 1e6); await secs(0.6); await snap("falling"); await secs(3.5); await snap("defeat")
	if want("victory"):
		await fresh(10_000, 5); rich(); GameState.add_kills(9_999, 1); cmd(&"siren", &"cmd_set_volume", [10]); await secs(3.0); GameState.add_kills(5, 1); await secs(1.0); await snap("overload"); await secs(6.0); face(Game.bosses.colossus.aim_point()); await secs(0.5); await snap("colossus"); await secs(18.0); var c := Game.bosses.colossus; face(c.aim_point()); await secs(0.3); await snap("colossus_near")
		for k in 60:
			if c.dead: break
			c._pain = -1e12
			for q in c.parts: if q.weak and q.hp > 0.0: h.damage(c.horde_id, 1e6, 0, HordeManager.Src.PLAYER, 1, 0.0, q.name)
			h.damage(c.horde_id, 2e5, 0, HordeManager.Src.PLAYER, 1); await secs(0.4)
		await secs(0.8); face(c.aim_point()); await secs(0.2); await snap("fall"); await until(func() -> bool: return Game.hud.screen_name == "summary", 30.0); await secs(2.0); await snap("summary")

func ring_of() -> void:
	for side in 4:
		var q := Basis(Vector3.UP, -side * PI * 0.5)
		for k in 3: _put("steel_wall" if k != 1 else "gate", q * Vector3(-4 + k * 4, 0, -21), side * 2)
		for k in 5: _put("wood_wall", q * Vector3(7.5 + k * 3, 0, -19.5 + k * 3), side * 2 + 7)
	for q in [["watchtower", 0.0], ["gatling", 1.0], ["tesla", 2.0], ["mortar", -1.0], ["flamer", -2.0]]: lay(q[0], Vector3(0, 0, -16).rotated(Vector3.UP, q[1]))
func _put(id: String, at: Vector3, rot: int) -> void:
	var spot := b.snap(at, id, rot)
	if b.why_not(id, spot, rot) == "": cmd(&"build", &"cmd_place", [id, spot, rot])
