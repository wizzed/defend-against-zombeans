extends Node
## The quality picks itself: the guess by chip, fewer pixels under load, one step down when that is not enough, and hands off once
## the player has chosen. Headless: the load is made up.
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _ready() -> void:
	GameState.reset(3); GameState.phase = GameState.Phase.PLAYING; DisplayOptions.set_preset(DisplayOptions.MEDIUM); Settings.values.auto_quality = true; Settings.values.steady = true
	var t := Thrift.new(); add_child(t); t.set_process(false); var vp := get_viewport(); Engine.max_fps = 60; Settings.values.vsync = false
	check(Thrift.limit() == 60.0, "the frame limit is what counts"); check(int(Settings.get_v("max_fps")) > 0, "and there is one from the start (%d)" % int(Settings.get_v("max_fps")))
	Thrift.show_scale(vp); var full := vp.scaling_3d_scale
	for k in 40: t.judge(0.5, 15.9, 60.0)
	check(is_equal_approx(t.scale, Thrift.FLOOR) and vp.scaling_3d_scale < full * 0.7, "a chip at its limit gets fewer pixels (%.2f of %.2f)" % [vp.scaling_3d_scale, full]); check(DisplayOptions.preset() == DisplayOptions.MEDIUM, "and keeps its quality while the game runs smoothly")
	for k in 60: t.judge(0.5, 4.0, 60.0)
	check(is_equal_approx(t.scale, 1.0), "they come back when it is quiet")
	for k in 60: t.judge(0.5, 13.0, 60.0)
	check(is_equal_approx(t.scale, 1.0), "in between it stays put (%.2f)" % t.scale); var seen := []
	for k in 400:
		t.judge(0.5, 60.0, 20.0)
		if not seen.has(DisplayOptions.preset()): seen.append(DisplayOptions.preset())
	check(seen == [DisplayOptions.MEDIUM, DisplayOptions.DECK, DisplayOptions.LOW, DisplayOptions.POTATO] or seen == [DisplayOptions.MEDIUM, DisplayOptions.LOW, DisplayOptions.POTATO], "a slide show steps down, one at a time, and ends at Potato %s" % str(seen))
	DisplayOptions.set_preset(DisplayOptions.HIGH); Settings.values.auto_quality = false
	for k in 100: t.judge(0.5, 60.0, 20.0)
	check(DisplayOptions.preset() == DisplayOptions.HIGH, "a quality the player picked is never touched")
	Settings.values.steady = false; Thrift.show_scale(vp); check(vp.scaling_3d_scale > 1.0, "nor the pixels, with the steady frame rate off")
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); get_tree().quit(fails)
