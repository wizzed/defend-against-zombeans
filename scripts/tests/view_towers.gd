extends PlayKit
## Pictures of guns and traps at work, and of their cards.
##   tools/gd.sh <box> res://scripts/tests/view_towers.tscn --resolution 1280x720 -- --test --out=C:/.../shots/towers [--map=ring]
var n := 0
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	n += 1; get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [Game.arg("out"), n, name])

func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	await fresh(); rich(); p.max_hp = 1e7; p.hp = 1e7; var z := Terrain.FRONT if Terrain.canyon() else -28.0
	for k in 9: b.place_free("steel_wall", Vector3(-16 + k * 4, 0, z + 1.0))
	p.teleport(ground(0, z + 14)); p.bot_look(0.0, -0.12); p.set_build_mode(true)
	for id: String in ["frost", "laser", "mortar", "flamer", "spikes", "tar_pit", "titan_wall"]: p.select_building(id); await secs(0.5); await snap("card_" + id)
	for k in 3: b.place_free("spikes", Vector3(-6 + k * 4, 0, z - 2.0), 0, k + 1); b.place_free("tar_pit", Vector3(-6 + k * 4, 0, z - 6.0), 0, k + 1)
	for k in 2: b.place_free("grinder", Vector3(8 + k * 4, 0, z - 1.0), 0, 1 + k * 2)
	var l := b.place_free("laser", Vector3(-6, 0, z + 9), 0, 2); b.place_free("railsniper", Vector3(6, 0, z + 9), 0, 3); b.place_free("gatling", Vector3(0, 0, z + 7), 0, 3); b.place_free("watchtower", Vector3(12, 0, z + 8), 0, 3)
	await secs(1.0); p.teleport(ground(-1.5, z + 14)); p.bot_look(0.73, 0.05); await secs(0.6); await snap("inspect"); p.set_build_mode(false)
	# From a platform outside, looking along the foot of the wall.
	var up_there := b.place_free("watchtower", Vector3(-25, 0, z - 9.0)); p.teleport(up_there.top() + Vector3.UP * 0.6); p.bot_look(-1.5, -0.3); wake()
	for k in 260: h.spawn([0, 0, 0, 1, 2][k % 5], randf_range(-14, 14), z - randf_range(8, 40))
	await secs(1.6); await snap("fight"); await secs(1.2); await snap("fight2"); h.clear(); b.cmd_sell(l.uid)
	if Terrain.canyon():
		wake(false); p.teleport(ground(-14, z + 12)); b.place_free("relay", ground(20, z - 8)); p.set_build_mode(true); p.bot_look(-0.4, -0.05); await secs(0.8); await snap("move_before"); p.bot_press("build_move"); await secs(1.2); await snap("move_after")
		print("[view] walls at ", b.of_kind("wall")[0].position.z, ", guns at ", b.of_kind("turret").map(func(x: Building) -> float: return x.position.z), ", traps at ", b.of_kind("hazard").map(func(x: Building) -> float: return x.position.z))
