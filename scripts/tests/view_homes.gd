extends Node
## The villagers' houses and the pictures on them.
##   tools/gd.sh <box> res://scripts/tests/view_homes.tscn --resolution 1600x900 -- --test --out=C:/.../h
func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().physics_frame
	Game.siren.relaxed = true; Game.hud.guide.skip(); await get_tree().create_timer(5.0).timeout
	var cam := Camera3D.new(); cam.fov = 60; cam.far = 1200; add_child(cam); cam.make_current(); Game.hud.hide(); var n := 0
	var shots := [[Vector3(0, 20, -26), Vector3(0, 0, 12)], [Vector3(0, 1.7, 8), Vector3(0, 2, 30)]]
	for h: Building in Game.build.of_kind("home"):
		for sg: int in [-1, 1]: shots.append([h.position + h.basis * Vector3(sg * 4.6, 1.9, -1.6), h.position + Vector3(0, 1.5, 0)])
	for s: Array in shots:
		cam.look_at_from_position(s[0], s[1]); await get_tree().create_timer(0.4).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [Game.arg("out", "h"), n]); n += 1
	get_tree().quit()
