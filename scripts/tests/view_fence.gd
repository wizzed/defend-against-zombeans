extends PlayKit
## Fences right in front of towers, every kind, a corner and a diagonal; from the player's eyes, from above, and with zombeans at them.
##   tools/gd.sh <box> res://scripts/tests/view_fence.tscn --resolution 1280x720 -- --test --map=canyon --out=C:/.../x
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), name])
func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	await fresh(); rich(); Game.hud.guide.skip(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e9
	var z := b.plan.line_z() if Terrain.canyon() else -22.0; var kinds := ["wood_wall", "steel_wall", "titan_wall", "gate", "hush_wall"]
	for k in 5:
		var x := -16.0 + k * 8.0
		for d in 2: b.place_free(kinds[k], ground(x + d * 4.0, z), 0, 1 + d * 2)
		b.place_free(["watchtower", "gatling", "watchtower", "gatling", "watchtower"][k], ground(x + 1, z + 1)); b.place_free("gatling", ground(x + 3, z + 1))
	b.place_free("wood_wall", ground(-18, z + 2), 2); b.place_free("wood_wall", ground(23.5, z + 1.5), 3)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 50.0; cam.position = ground(-4, z - 11) + Vector3.UP * 5.0; cam.look_at(ground(0, z) + Vector3.UP); cam.make_current(); await secs(1.5); await snap("front")
	cam.position = ground(-14, z - 5) + Vector3.UP * 3.0; cam.look_at(ground(-10, z + 1) + Vector3.UP); await secs(0.2); await snap("near")
	cam.position = ground(-23, z) + Vector3.UP * 2.0; cam.look_at(ground(0, z) + Vector3.UP); await secs(0.2); await snap("along")
	p.camera.make_current(); p.teleport(ground(-8, z + 9)); p.set_build_mode(true); p.picked(); p.select_building("wood_wall"); await secs(1.0); await snap("build")
	p.set_build_mode(false); cam.make_current(); cam.position = ground(-14, z + 2) + Vector3.UP * 5.0; cam.look_at(ground(-6, z - 1)); h.relaxed = false
	for k in 90: h.spawn(0, randf_range(-14, 14), z - randf_range(5, 9))
	await secs(1.3); await snap("fight")
