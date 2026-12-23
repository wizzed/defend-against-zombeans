extends Node
## The levels of the horde next to each other, each at the distance where one takes over from the other: do they match?
##   tools/gd.sh <box> [--gpu-index 1] --resolution 1920x1080 res://scripts/tests/view_horde.tscn -- --test --map=canyon --out=C:/.../x
## Left to right: the five tiers, leaper, spitter, sapper, herald, a giant and a titan, burning, frozen. x_awake, x_run and x_asleep.
const ROWS := [[26.0, HordeView.NEAR, 2], [26.0, HordeView.LOW, 2], [26.0, HordeView.LOW, 0], [80.0, HordeView.LOW, 2], [80.0, HordeView.FAR, 2], [80.0, HordeView.FAR, 0]]
const CAST := [[0, 0, 0], [1, 0, 0], [2, 0, 0], [3, 0, 0], [4, 0, 0], [1, 1, 0], [2, 2, 0], [2, 3, 0], [3, 4, 0], [0, 0, 1], [2, 0, 2], [0, 0, 0], [3, 0, 0]]
## In the air, where no tree stands in the way.
const UP := 70.0
func _ready() -> void:
	seed(3); GameState.reset(3); add_child(GameWorld.new()); for k in 20: await get_tree().process_frame
	var h := Game.horde; Game.hud.visible = false; Game.director.process_mode = PROCESS_MODE_DISABLED; h.set_physics_process(false); h.veil_z = -INF; h.clear(); h.get_node("HordeFx").set_process(false)
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); var z := float(Game.arg("z", "-60" if Terrain.canyon() else "60"))
	for mood: String in ["awake", "run", "asleep"]:
		h.relaxed = mood == "asleep"; var all := Image.create_empty(1920, 0 + 170 * ROWS.size(), false, Image.FORMAT_RGB8); var y := 0
		for row: Array in ROWS:
			Settings.values["detail"] = row[2]; Settings.changed.emit("detail"); h.clear(); var d: float = row[0]
			cam.global_position = Vector3(0, UP + 2.0, z + d); cam.fov = rad_to_deg(2.0 * atan(24.0 * 1080 / 1920.0 / d)); cam.look_at(Vector3(0, cam.global_position.y - 0.4, z))
			for k in CAST.size():
				var c: Array = CAST[k]; var i := h.spawn(c[0], (k - CAST.size() / 2) * 3.6, z, c[1], c[2]); h.rise[i] = 0.0; h.stun_t[i] = 0.0; h.phase[i] = 0.07 * k; h.scl[i] = HordeManager.GRADE_SIZE[c[2]]; h.fsin[i] = -0.35; h.fcos[i] = -0.94
				h.vz[i] = (6.5 if mood == "run" else 1.0) * (DB.tiers[c[0]].speed / 3.6 if mood == "run" else 1.0) if mood != "asleep" else 0.0; h.py[i] = UP
				h.bits[i] = (h.bits[i] & 0x670) | (0 if mood == "asleep" else HordeManager.S_AWAKE) | (HordeManager.S_BURN if k == 11 else HordeManager.S_SLOW if k == 12 else 0)
			var v := h.view; v.aim(0)  # Takes the window's size first, or it would undo what follows.
			for t in 5: for g in 4: for l in HordeView.LEVELS: v.cut[t][g * HordeView.LEVELS + l] = -1.0 if l < row[1] else 1e9
			await get_tree().process_frame; h.look_again(); v.eye = cam.global_position
			for k in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); all.blit_rect(im, Rect2i(0, 420, 1920, 170), Vector2i(0, y)); y += 170
		all.save_png("%s_%s.png" % [Game.arg("out", "user://horde"), mood])
	get_tree().quit()
