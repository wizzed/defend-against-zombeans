class_name DisplayOptions
## Applies window options from Settings. Rendering quality is read by the environment itself.
static func apply() -> void:
	if Game.blind(): return
	var full := bool(Settings.get_v("fullscreen")); var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if full != is_full: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_v("vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(Settings.get_v("max_fps"))
