extends Node
## The Armory's turntable shows every gun whole, also while you play from above, where the world's materials get a hole.
## Compares each gun's picture in first person with the one from above. Needs a window:
##   tools/gd.sh <box> res://scripts/tests/test_preview.tscn --resolution 1280x720 -- --test --map=canyon [--out=C:/.../x]
var _bad := 0
func _ready() -> void:
	GameState.reset(7); add_child(GameWorld.new()); var p := Game.player; p.virtual_input = true
	for k in 10: await get_tree().physics_frame
	if Game.hud.guide: Game.hud.guide.skip()
	var v := ModelPreview.new(); v.size = Vector2(295, 123); v.spin = 0.0; var layer := CanvasLayer.new(); layer.layer = 90; add_child(layer); layer.add_child(v)
	var ids: Array = DB.weapons.keys(); ids.append_array(DB.gadgets.keys())
	ids = ids.filter(func(id: String) -> bool: return ModelLib.has_model("weapons/" + id))
	var seen := {}
	for from_top: bool in [false, true]:
		p.top.set_on(from_top); await get_tree().create_timer(2.0).timeout
		for id: String in ids:
			v.show_model("weapons/" + id, 5); v._pop = Vector2(1, 0); v.set_process(false); v._pivot.rotation.y = -2.5; v._pivot.scale = Vector3.ONE
			for k in 3: await RenderingServer.frame_post_draw
			var im := v._vp.get_texture().get_image()
			if Game.flag("out"): im.save_png("%s_%s_%s.png" % [Game.arg("out"), "top" if from_top else "fps", id])
			var n := 0
			for y in im.get_height(): for x in im.get_width(): if im.get_pixel(x, y).a > 0.5: n += 1
			if not from_top: seen[id] = n; continue
			var ok: bool = n > 200 and absf(float(n) / seen[id] - 1.0) < 0.02
			if not ok: _bad += 1
			print("%s %s: %d of %d pixels" % ["PASS" if ok else "FAIL", id, n, seen[id]])
	print("RESULT %d models, %d failed" % [ids.size(), _bad]); get_tree().quit(1 if _bad else 0)
