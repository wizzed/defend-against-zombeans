extends Node
## The Town Hall comes down on defeat: three frames of it.
##   tools/gd.sh <box> res://scripts/tests/view_fall.tscn --resolution 1280x720 -- --test --out=C:/.../fall
func _ready() -> void:
	GameState.reset(4); var w := GameWorld.new(); add_child(w)
	await get_tree().physics_frame
	Game.hud.guide.skip(); await get_tree().create_timer(2.0).timeout
	var cam := Camera3D.new(); cam.fov = 60; add_child(cam); cam.global_position = Vector3(13, 9, 21); cam.look_at(Vector3(0, 4, 0)); cam.make_current(); Game.hud.hide()
	await _snap("0_before")
	Net.broadcast(&"build", &"ev_defeat"); Game.hud.hide()
	await get_tree().create_timer(0.8).timeout; await _snap("1_falling")
	await get_tree().create_timer(3.0).timeout; Game.hud.hide(); await _snap("2_ruin")
	print("FALL phase=%d" % GameState.phase); get_tree().quit()

func _snap(n: String) -> void:
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + n + ".png")
