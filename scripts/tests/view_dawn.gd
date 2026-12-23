extends Node
## Stages the last front line, raises the Dawn Engine and takes pictures of the moment it is lit. Adds the mega buildings.
##   tools/gd.sh <box> res://scripts/tests/view_dawn.tscn --resolution 1600x900 -- --test --out=C:/.../dawn [--map=ring] [--boss]
func _put(id: String, p: Vector3, lv := 3) -> Building:
	var b := Game.build
	for k in 40:
		var q := b.snap(p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * k * 0.6, id, 0)
		if b._overlap(DB.building(id), q, 0) == null and Terrain.inside(q.x, q.z, 3.0): return b.place_free(id, q, 0, mini(lv, DB.building(id).max_level()))
	return null

func _ready() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	GameState.reset(int(Game.arg("seed", "4"))); add_child(GameWorld.new())
	await get_tree().physics_frame
	var b := Game.build; var out := Vector3.FORWARD; Economy.bank = {"usd": 9_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
	for z in [38, 52, 66, 80, 94, 106]: _put("relay", out * z + Vector3(9, 0, 0), 2)
	print("DAWN front=%.0f ground=%s" % [b.front() if Terrain.canyon() else -b.border_distance(Vector3.ZERO), DawnEngine.ground_won()])
	var s := Game.siren
	for k in 4: s.cmd_upgrade()
	Economy.bank.usd = 9_000_000
	var at := b.snap(out * 104.0, "dawn_engine", 0); print("DAWN why_not='%s'" % b.why_not("dawn_engine", at, 0))
	Net.send_cmd(&"build", &"cmd_place", ["dawn_engine", at, 0])
	var e := Game.dawn.b; print("DAWN placed=", e != null)
	var kinds := ["gatling", "tesla", "mortar", "frost", "gatling", "artillery", "laser", "gatling", "flamer", "tesla"]
	for r in 5:
		for k in 10: _put(kinds[(k * 3 + r) % 10], out * (112.0 - r * 9.0) + Vector3(-41 + k * 9.0, 0, 0))
	for id: String in ["mega_grinder", "rocket_bay", "breach_squad", "aegis", "orbital_beacon", "auto_upgrader"]: _put(id, out * 88.0 + Vector3(randf_range(-30, 30), 0, 8))
	_put("amplifier", Vector3(16, 0, -14)); _put("satellite_siren", out * 112.0 + Vector3(26, 0, 0))
	s.unlocked = 5; s.mix = PackedInt32Array([40, 30, 15, 10, 5]); s.cmd_set_volume(500); Game.director.heard = 500.0
	Game.hud.guide.skip()
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 1200; add_child(cam); cam.make_current()
	cam.global_position = out * 72.0 + Vector3(17, 17, 0); cam.look_at(out * 130.0 + Vector3(-4, 7, 0))
	await _wait(16.0); _stat("before"); await _shot("0_before")
	for k in 3: Net.send_cmd(&"build", &"cmd_upgrade", [e.uid])
	await _wait(1.0); await _shot("1_stage4")
	Net.send_cmd(&"build", &"cmd_upgrade", [e.uid]); print("DAWN level=%d lit=%s fury=%.1f" % [e.level, Game.dawn.lit, Game.horde.fury])
	await _wait(2.6); await _shot("2_first_light"); await _wait(9.0)
	_stat("after"); print("DAWN charge=%.2f" % Game.dawn.charge)
	Net.send_cmd(&"dawn", &"cmd_fire"); await _wait(2.2); print("DAWN sweeping=", Game.dawn.sweeping); await _shot("3_sweep")
	cam.global_position = out * 30.0 + Vector3(-20, 26, 0); cam.look_at(out * 130.0 + Vector3(0, 0, 0)); await _wait(8.0); await _shot("4_from_base"); _stat("later")
	if Game.flag("boss"):
		GameState.kills = GameState.goal - 1; await _wait(24.0); await _shot("5_colossus")
		var c := Game.bosses.colossus; print("BOSS hp=%.0f/%.0f phase=%d z=%.0f" % [c.hp, c.max_hp, c.phase, c.global_position.z])
		Game.bosses.host_event(&"ev_die", [c.uid]); await _wait(4.5); await _shot("6_party")
	get_tree().quit()

func _stat(n: String) -> void: print("DAWN %s live=%d kps=%.0f kills=%d fps=%d sim=%.1f turrets=%.1f bld=%d" % [n, Game.horde.alive_count, GameState.kps, GameState.kills, Engine.get_frames_per_second(), Game.horde.sim_ms, Game.turrets.ms, Game.build.buildings.size()])
func _wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _shot(n: String) -> void:
	if not Game.flag("out") or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + n + ".png")
