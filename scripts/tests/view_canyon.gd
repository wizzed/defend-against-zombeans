extends Node
## World art from the player's eye, the wall, high up and far up the hill: before, during and after the push north.
##   tools/gd.sh <box> res://scripts/tests/view_canyon.tscn --resolution 1600x900 -- --test --out=C:/.../canyon [--map=ring]
var cam: Camera3D
func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4")))
	var w := GameWorld.new(); add_child(w)
	await get_tree().physics_frame
	Game.hud.guide.skip(); Game.hud.hide()
	cam = Camera3D.new(); cam.fov = 70; cam.far = 1200; add_child(cam); cam.make_current()
	await get_tree().create_timer(1.5).timeout
	await _snap("1_eye", Vector3(3, 1.7, 10), Vector3(0, 4, -40)); await _snap("1_wall", Vector3(3, 4.5, -20), Vector3(0, 8, -120)); await _snap("1_top", Vector3(0, 150, -40), Vector3(0, 0, -81))
	await _snap("1_side", Vector3(-20, 6, -26), Vector3(50, 9, -52))
	# A full village and a front that has gone all the way.
	var b := Game.build; b.town_hall.level = 4
	if Terrain.canyon(): b._yard = Rect2(-Terrain.YARD_W, Terrain.FRONT_MAX, Terrain.YARD_W * 2.0, Terrain.YARD_BACK - Terrain.FRONT_MAX); b.border_changed.emit()
	await get_tree().create_timer(2.2).timeout
	await _snap("2_sweep", Vector3(0, 46, -20), Vector3(0, 0, -100))
	await get_tree().create_timer(8.0).timeout
	Game.terrain.life.party(20.0)
	await get_tree().create_timer(0.7).timeout
	await _snap("2_village", Vector3(16, 5, 26), Vector3(-4, 2, -4)); await _snap("2_base", Vector3(0, 46, 62), Vector3(0, 0, -60)); await _snap("2_street", Vector3(2, 1.9, -9), Vector3(-6, 5, 30))
	await _snap("2_healed", Vector3(4, 5, -40), Vector3(0, 9, -130)); await _snap("2_top", Vector3(0, 150, -40), Vector3(0, 0, -81)); await _snap("2_hill", Vector3(12, 14, -92), Vector3(0, 12, -190))
	print("CANYON fps=%d props=%d life=%d" % [Engine.get_frames_per_second(), Game.terrain.scenery.count, Game.terrain.life._items.size()])
	get_tree().quit()
func _snap(id: String, at: Vector3, to: Vector3) -> void:
	cam.global_position = at; cam.look_at(to, Vector3.UP if not id.ends_with("top") else Vector3.FORWARD)
	for k in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + id + ".png")
