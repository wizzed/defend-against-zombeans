extends Node
## Burn marks over a ledge, for looking at: tools/gd.sh <box> --resolution 1280x720 res://scripts/tests/view_mark.tscn -- --test --map=canyon --out=C:/.../shots/mark/a [--shader=file]
func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().physics_frame; Game.hud.visible = false; Game.horde.clear()
	if Game.arg("shader", "") != "":
		var sh := Shader.new(); sh.code = FileAccess.get_file_as_string(Game.arg("shader", "")); (Game.fx._scorch.material_override as ShaderMaterial).shader = sh
	# The steepest step of the land a player can walk up to.
	var t := Game.terrain; var best := 0.0; var at := Vector2.ZERO; var way := Vector2.UP
	for z in range(-62, -30, 1):
		for x in range(-34, 35, 1):
			for d: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
				var q := Vector2(x, z); var up := t.height_at(x, z) - t.height_at(x + d.x * 2.0, z + d.y * 2.0)
				if up > best and up < 7.0: best = up; at = q; way = d
	print("NOTE  a step of %.1f m at %s" % [best, at])
	var foot := at + way * 10.0 + way.orthogonal() * 5.0; var cam := Camera3D.new(); cam.fov = 70; add_child(cam); cam.make_current()
	cam.global_position = Vector3(foot.x, t.height_at(foot.x, foot.y) + 5.0, foot.y); cam.look_at(Vector3(at.x, t.height_at(at.x, at.y) - best * 0.4, at.y)); await get_tree().create_timer(1.5).timeout
	for k in 5:
		var q := at + way * (k - 2) * 1.5 + way.orthogonal() * (k - 2) * 3.0; Game.fx.explosion(Vector3(q.x, t.height_at(q.x, q.y) + 0.3, q.y), 6.0)
	for s: Array in [["hot", 0.35], ["later", 2.6]]:
		await get_tree().create_timer(s[1]).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out", ""), s[0]])
	get_tree().quit()
