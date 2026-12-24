extends Node
## Draws the title once and saves it as pictures, for the engine's own boot splash and for the loading screen:
##   tools/gd.sh splash res://scripts/tests/bake_splash.tscn -- --test --out=C:/.../assets/ui
## --big=3 saves only a title three times the size, for the Steam pictures (tools/steam).
func _ready() -> void:
	var big := int(Game.arg("big", "1"))
	var at := LoadingScreen.logo_at(); var v := SubViewport.new(); v.size = Vector2i(at.size) * big; v.transparent_bg = true; v.msaa_2d = Viewport.MSAA_8X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var c := Node2D.new(); c.scale = Vector2.ONE * big; v.add_child(c)
	c.draw.connect(func() -> void:
		var ci := c.get_canvas_item(); var k := 1.06
		UI.tilt(ci, Transform2D(-0.03, Vector2(k, k), 0.0, Vector2(26, 66))); UI.title(ci, Vector2(14, 44), "DEFEND AGAINST", 86, UI.CREAM, 0, 12.0, 9)
		var x := UI.title(ci, Vector2(8, 194), "Z", 166, UI.GOLD, 0, 15.0, 17) + 8.0; var ow := 128.0
		UI.title(ci, Vector2(x + ow + 2, 194), "MBEANS", 166, UI.GOLD, 0, 15.0, 17); Glyphs.draw(ci, "zed", Vector2(x + ow * 0.5, 188), 176, UI.tier_color(0), 14)
		UI.tilt(ci))
	for k in 6: await RenderingServer.frame_post_draw
	var logo := v.get_texture().get_image(); logo.convert(Image.FORMAT_RGBA8); print("LOGO used ", logo.get_used_rect()); logo.save_png(Game.arg("out") + "/logo.png")
	if big > 1: get_tree().quit(); return
	var full := Image.create(1920, 1080, false, Image.FORMAT_RGBA8); full.fill(UI.PLUM); full.blend_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), Vector2i(at.position)); full.convert(Image.FORMAT_RGB8); full.save_png(Game.arg("out") + "/splash.png")
	get_tree().quit()
