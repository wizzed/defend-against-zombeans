extends Node
## Whatever floats in the world shows in front of the open sky too: damage numbers, words, names, beams and flashes.
## Needs a window:  tools/gd.sh <box> --resolution 640x360 res://scripts/tests/test_sky.tscn -- --test --map=canyon|ring [--out=C:/.../shots/sky/a]
const TINT := Color(1.0, 0.0, 1.0)
var fails := 0
var cam: Camera3D
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func secs(t: float) -> void: await get_tree().create_timer(t).timeout

## How much of the picture is pink.
func _pink(name := "") -> int:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); var n := 0
	if name != "" and Game.arg("out", "") != "": im.save_png("%s_%s.png" % [Game.arg("out", ""), name])
	for y in range(0, im.get_height(), 2):
		for x in range(0, im.get_width(), 2):
			var c := im.get_pixel(x, y)
			if minf(c.r, c.b) - c.g > 0.22: n += 1
	return n

func _ready() -> void:
	GameState.reset(4); add_child(GameWorld.new()); await get_tree().physics_frame; Game.hud.visible = false
	cam = Camera3D.new(); cam.fov = 60; add_child(cam); cam.make_current(); cam.global_position = Vector3(3, Game.terrain.height_at(3, 12) + 6.0, 12); await secs(1.0)
	for q in ([DisplayOptions.POTATO, 2, 4] if not Game.flag("one") else [2]):
		DisplayOptions.set_preset(q); await secs(1.0)
		for way: Array in [["the ground", -0.7], ["the sky", 0.75]]:
			cam.rotation = Vector3(way[1], 0, 0); await secs(0.3); var none := await _pink(); var at := cam.global_position - cam.global_basis.z * 8.0; var tag := "%d_%s" % [q, String(way[0]).right(3).strip_edges()]
			if way[1] > 0.0: var im := get_viewport().get_texture().get_image(); im.resize(32, 18, Image.INTERPOLATE_LANCZOS); var c := im.get_pixel(16, 3); check(c.get_luminance() > 0.2 and c.b > c.r, "quality %d: the sky itself is there, and blue %s" % [q, c.to_html(false)])
			Game.fx._show(Game.fx._labels[0], at, "1234", TINT, 5.0, 2.0); await secs(0.25); var n := await _pink("number_" + tag); check(n - none > 60, "quality %d: a damage number in front of %s (%d)" % [q, way[0], n - none]); Game.fx._labels[0].t = 9.0; Game.fx._labels[0].l.visible = false
			var l := Label3D.new(); l.text = "BEAN"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 96; l.pixel_size = 0.02; l.modulate = TINT; add_child(l); l.global_position = at; await secs(0.2)
			n = await _pink("name_" + tag); check(n - none > 60, "quality %d: a name in front of %s (%d)" % [q, way[0], n - none]); l.free()
			var side := cam.global_basis.x * 3.0; Game.fx.beam(at - side, at + side, TINT, 0.6, 1.5); await secs(0.12); n = await _pink("beam_" + tag); check(n - none > 60, "quality %d: a beam in front of %s (%d)" % [q, way[0], n - none]); await secs(1.6)
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails); get_tree().quit(fails)
