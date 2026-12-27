extends Node
## A boss in the plain skin (left) and in the detailed one (right), standing in the canyon: whole, chest, face.  --id=colossus --mood=high
func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().process_frame; Game.hud.visible = false; Game.director.process_mode = PROCESS_MODE_DISABLED; var id := Game.arg("id", "colossus")
	var e: Node = Game.world.find_children("*", "EnvironmentController", true, false)[0]; e.pinned = Game.arg("mood", "high"); e.snap(); var tall := 1.0; var at := Game.terrain.height_at(0, -70)
	for k in 2:
		var m := ModelLib.make("boss/%s_hi" % id); if k: ModelLib.dress(m)
		add_child(m); var top := m.find_child("Top", true, false) as Node3D; m.position = Vector3.ZERO; tall = top.global_position.y if top else 10.0; m.position = Vector3((k * 2 - 1) * tall * 0.5, at, -70); m.rotation.y = PI
	var cam := Camera3D.new(); cam.far = 900.0; add_child(cam); cam.make_current(); await get_tree().create_timer(2.0).timeout
	var t := tall; var c := Vector3(0, at, -70); var i := 0
	for v: Array in [[Vector3(0, t * 0.30, t * 1.55), Vector3(0, t * 0.45, 0), 55.0], [Vector3(0, t * 0.55, t * 1.0), Vector3(0, t * 0.62, 0), 50.0], [Vector3(t * 0.62, t * 0.85, t * 0.62), Vector3(t * 0.5, t * 0.80, 0), 45.0], [Vector3(t * 0.1, t * 0.2, t * 0.75), Vector3(t * 0.52, t * 0.40, 0), 50.0]]:
		cam.fov = v[2]; cam.look_at_from_position(c + v[0], c + v[1]); await get_tree().create_timer(0.4).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d.png" % [Game.arg("out", "p"), i]); i += 1
	get_tree().quit()
