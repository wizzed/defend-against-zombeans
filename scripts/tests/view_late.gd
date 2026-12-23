extends Node
## A late-game base under full assault, for looks and frame time.
##   tools/gd.sh <box> res://scripts/tests/view_late.tscn --resolution 1600x900 -- --bot --shot=... [--vol=500] [--boss]
func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4")))
	var w := GameWorld.new(); add_child(w)
	await get_tree().physics_frame
	var b := Game.build; Economy.bank = {"usd": 9_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
	for q in [[1, 0], [-1, 0], [0, 1], [0, -1]]: b.place_free("citadel", Vector3(q[0] * 44, 0, q[1] * 44), 0, 3)
	var kinds := ["gatling", "tesla", "flamer", "mortar", "frost", "watchtower", "gatling", "tesla", "artillery", "railsniper", "laser", "gatling"]
	for r: float in [22.0, 34.0, 48.0, 58.0]:
		var n := int(TAU * r / 9.0)
		for k in n:
			var a := TAU * k / n; var id: String = kinds[(k * 5 + int(r)) % kinds.size()]; var p := Vector3(cos(a) * r, 0, sin(a) * r)
			if b.why_not(id, b.snap(p, id, 0), 0) == "": b.place_free(id, b.snap(p, id, 0), 0, 3)
	for k in 48:
		var a := TAU * k / 48.0; var p := Vector3(cos(a) * 66, 0, sin(a) * 66)
		b.place_free("steel_wall", b.snap(p, "steel_wall", 0), posmod(int(round(-a / (TAU / 8.0))) + 2, 8), 3)
	for id: String in ["barracks", "rocket_bay", "breach_squad", "scavenger_hub", "aegis", "orbital_beacon", "mega_grinder"]:
		for k in (300 if Game.flag("boss") else 60):
			var p := b.snap(Vector3(randf_range(-40, 40), 0, randf_range(-40, 40)), id, 0)
			if b.why_not(id, p, 0) == "": b.place_free(id, p, 0, 3); break
	var s := Game.siren
	s.unlocked = 5; s.mix = PackedInt32Array([30, 30, 20, 10, 10])
	for k in 5: s.cmd_upgrade()
	Economy.bank.usd = 900000
	if Game.flag("boss"): GameState.kills = GameState.goal - 1
	s.cmd_set_volume(int(Game.arg("vol", "500")))
	Game.director.heard = float(Game.arg("vol", "500"))
	print("LATE buildings=%d turrets=%d siren=%d" % [b.buildings.size(), b.of_kind("turret").size(), s.level])
	for k in (300 if Game.flag("boss") else 60):
		await get_tree().create_timer(2.0).timeout
		var c := Game.bosses.colossus
		if GameState.phase == GameState.Phase.BOSS and is_instance_valid(c) and k % 5 == 0: print("BOSS t=%d hp=%.0f/%.0f phase=%s dist=%.0f hall=%.2f bld=%d live=%d php=%d" % [GameState.run_time, c.hp, c.max_hp, c.get("phase"), c.global_position.length(), b.town_hall.ratio(), b.buildings.size(), Game.horde.alive_count, Game.player.hp])
		if not GameState.active(): print("LATE END ", GameState.Phase.keys()[GameState.phase]); await get_tree().create_timer(6.0).timeout; get_tree().quit(); return
		if not Game.flag("boss"): print("LATE t=%d live=%d kps=%.0f kills=%d hall=%.2f fps=%d sim=%.2f turrets=%.2f draw=%d prims=%dk gpu=%.1f" % [GameState.run_time, Game.horde.alive_count, GameState.kps, GameState.kills, b.town_hall.ratio(), Engine.get_frames_per_second(), Game.horde.sim_ms, Game.turrets.ms,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
