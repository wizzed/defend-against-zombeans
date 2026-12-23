extends Node3D
## Pictures of the automation: tools/gd.sh auto res://scripts/tests/view_auto.tscn --resolution 1600x900 -- --view=line --shot=C:/.../shots/auto_line.png --shot_at=4
## --view: line (one of every turret firing), squad, squadfar, drones, relax, strike, orbital
func _ready() -> void:
	GameState.reset(11); GameState.phase = GameState.Phase.PLAYING; Economy.reset(); Economy.bank.usd = 99999
	for c in [Terrain, EnvironmentController, FXManager, HordeManager, BuildSystem, LootManager, TurretSystem, UnitManager]: add_child(c.new())
	Game.build.setup(); Game.horde.nav.poll(true)
	var v := Game.arg("view", "line"); var h := Game.horde; var bs := Game.build
	h.relaxed = v == "relax"
	var lvl := int(Game.arg("lvl", "2"))
	var cam := Camera3D.new(); add_child(cam); cam.fov = 65; cam.current = true
	match v:
		"line", "strike", "orbital":
			var ids := ["flamer", "gatling", "frost", "watchtower", "tesla", "laser", "railsniper", "mortar", "artillery"]
			for k in ids.size(): bs.place_free(ids[k], Vector3(-32 + k * 8, 0, 34), 4, lvl)
			if v == "orbital": bs.place_free("orbital_beacon", Vector3(0, 0, 22), 4, 1)
			_crowd(260, -40, 40, 47, 95)
			_at(cam, Vector3(-24, 9, 20), Vector3(4, 1, 52))
			if Game.flag("side"): _at(cam, Vector3(-46, 8, 46), Vector3(0, 2, 40))
			if v == "strike": _at(cam, Vector3(0, 14, 14), Vector3(0, 2, 80)); _later(2.5, func(): Game.turrets.artillery_strike(Vector3(0, 0, 75), 1))
			if v == "orbital": _at(cam, Vector3(-10, 10, 14), Vector3(0, 8, 75)); _later(2.0, func(): Game.turrets.orbital_strike(Vector3(0, 0, 75), 1))
		"squad", "squadfar", "relax":
			bs.place_free("barracks", Vector3(-8, 0, 34), 4, lvl); bs.place_free("breach_squad", Vector3(0, 0, 34), 4, lvl); bs.place_free("rocket_bay", Vector3(8, 0, 34), 4, lvl)
			if v != "relax": _later(5.0, func(): _crowd(90, -25, 25, 60, 78))
			_at(cam, Vector3(-9, 3.2, 53), Vector3(1, 1, 43))
			if v == "squadfar": _at(cam, Vector3(-16, 8, 32), Vector3(2, 1, 52))
			if v == "relax": _at(cam, Vector3(-6, 3.5, 46), Vector3(0, 1, 37))
			if Game.flag("near"): _at(cam, Vector3(-4, 1.6, 47), Vector3(-6, 1, 42))
		"drones":
			bs.place_free("scavenger_hub", Vector3(-6, 0, 30), 4, 3); bs.place_free("repair_bay", Vector3(4, 0, 30), 4, 3)
			for k in 6: bs.place_free("wood_wall", Vector3(-10 + k * 4, 0, 40), 0, 2)
			for b in bs.of_kind("wall"): b.hp = 60.0
			_later(1.0, func():
				for k in 60: Game.loot.drop(Vector3(randf_range(-20, 20), 0, randf_range(42, 60)), ["usd", "usd", "scr", "cor", "hrt"][k % 5], 6))
			_at(cam, Vector3(-9, 6, 47), Vector3(0, 2.5, 34))
	if Game.flag("cam"):
		var n := Game.arg("cam").split_floats(","); _at(cam, Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]))

func _at(c: Camera3D, from: Vector3, to: Vector3) -> void: c.position = from; c.look_at(to)
func _later(t: float, f: Callable) -> void: get_tree().create_timer(t).timeout.connect(f)
func _crowd(n: int, x0: float, x1: float, z0: float, z1: float) -> void:
	for k in n:
		var i := Game.horde.spawn([0, 0, 0, 0, 1, 1, 2, 3, 4][k % 9], randf_range(x0, x1), randf_range(z0, z1))
		# Slow and sturdy, so they pose for the camera instead of eating the set.
		Game.horde.hp[i] *= 20.0; Game.horde.spd[i] *= 0.12
