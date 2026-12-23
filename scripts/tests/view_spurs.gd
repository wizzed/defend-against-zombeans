extends Node
## The rock spurs of the Canyon and, on both maps, the landmarks and sources: from the ground, a spur's top and high up.
##   tools/gd.sh <box> res://scripts/tests/view_spurs.tscn --resolution 1280x720 -- --test --out=C:/.../world/spurs [--map=ring]
var cam: Camera3D
func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4")))
	add_child(GameWorld.new())
	await get_tree().physics_frame
	Game.hud.guide.skip(); Game.hud.hide()
	cam = Camera3D.new(); cam.fov = 75; cam.far = 1200; add_child(cam); cam.make_current()
	await get_tree().create_timer(1.5).timeout
	if Terrain.canyon():
		await _snap("eye", _up(4, -40), Vector3(4, 5, -120)); await _snap("lane", _up(-34, -44), Vector3(-30, 4, -110)); await _snap("crest", _up(21, -86), Vector3(10, 3, -130))
		await _snap("ramp", _up(20, -47), Vector3(21, 4, -70)); await _snap("gap", _up(2, -73), Vector3(30, 3, -73)); await _snap("top", Vector3(0, 78, -82), Vector3(0, 0, -83))
	else:
		for k in 4: var d := Vector3(sin(k * PI * 0.5), 0, -cos(k * PI * 0.5)); await _snap("side_" + "NESW"[k], _up(d.x * 13.0, d.z * 13.0), d * 120.0 + Vector3.UP * 8.0)
		await _snap("top", Vector3(0, 330, 1), Vector3.ZERO)
	get_tree().quit()
func _up(x: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z) + 1.7, z)
func _snap(id: String, at: Vector3, to: Vector3) -> void:
	cam.global_position = at; cam.look_at(to, Vector3.UP if id != "top" else Vector3.FORWARD)
	for k in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + id + ".png")
