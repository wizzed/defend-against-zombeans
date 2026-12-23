extends Node
## Every settings tab, on its own, at whatever window size: the long ones also scrolled to the end.
##   tools/gd.sh <box> res://scripts/tests/view_settings.tscn --resolution 1280x800 -- --test --out=C:/.../shots/set_800
func _ready() -> void:
	# --asked: only says whether the window counts as asked for on the command line, and changes nothing.
	if Game.flag("asked"): print("RESULT asked ", DisplayOptions.asked_for_window(), " ", DisplayServer.window_get_size(), " screen ", DisplayServer.screen_get_size()); get_tree().quit(); return
	var l := CanvasLayer.new(); add_child(l); var bg := ColorRect.new(); bg.color = Color("5a7a4a"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); l.add_child(bg)
	var c := Control.new(); c.theme = UI.theme(); c.set_anchors_preset(Control.PRESET_FULL_RECT); l.add_child(c)
	var p := SettingsPanel.new(); c.add_child(p); await get_tree().process_frame; p.position = (c.size - p.size) * 0.5
	for t in SettingsPanel.TABS.size():
		p.show_tab(t); await _snap("%d" % t)
		if p._scroll: p._scroll.scroll_vertical = 99999; await _snap("%d_end" % t)
	Records.set_flag("guide_done", true); p.show_tab(0); await get_tree().process_frame
	for b in p.find_children("*", "TinButton", true, false): if b.text == "Show again": b.pressed.emit()
	print("RESULT guide comes back: ", not Records.flag("guide_done"))
	if Game.flag("icons"):
		Pad.active = true
		for k in 3: Settings.values.pad_icons = k + 1; p.show_tab(2); p._scroll.set_deferred("scroll_vertical", 500); await _snap("icons_%d" % k)
		var d := Control.new(); d.set_anchors_preset(Control.PRESET_FULL_RECT); p.visible = false; c.add_child(d)
		d.draw.connect(func() -> void:
			for k in 3:
				Settings.values.pad_icons = k + 1; var x := 60.0
				for n: String in ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "L3", "RS", "Start", "Back", "D-pad up"]: x += PadGlyph.draw(d.get_canvas_item(), Vector2(x, 160 + k * 200), n, 90) + 24)
		d.queue_redraw(); await _snap("glyphs")
	get_tree().quit()
func _snap(n: String) -> void:
	for k in 25: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n])
