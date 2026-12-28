extends Node
## Player options, saved to user://settings.cfg. Also owns the input map.
signal changed(key: String)
const PATH := "user://settings.cfg"
var values := {
	"sensitivity": 1.0, "invert_y": false, "top_view": false, "view_told": false, "fov": 90.0, "shake": 1.0, "toggle_aim": false,
	# Comfort. flash scales bright light effects, hud_scale the size of the HUD, camera_bob the sway of walking, strafing and
	# landing, speed_fov every change of the view angle that comes from moving. With shake at 0 and both off, only you move the camera.
	"flash": 1.0, "hud_scale": 1.0, "camera_bob": true, "speed_fov": true,
	# For streams: no network address may be readable on screen.
	"hide_addresses": false,
	# The host lets the router open the game's port, see NetDoor.
	"open_door": false,
	# The starter guide has been read to the end or sent away.
	"master": 0.8, "sfx": 0.9, "alerts": 0.9, "music": 0.7, "voice": 0.8, "siren_comfort": 0.7, "mono": false,
	# window_mode: 0 window, 1 borderless, 2 exclusive. window_size only counts for 0. See DisplayOptions.
	"window_mode": 1, "window_size": Vector2i(1600, 900), "vsync": true, "max_fps": 60, "shadows": 2, "render_scale": 1.0,
	# detail: 0 the least a scene can do with, 3 everything: ground, grass, edges, far things. steady: fewer pixels while a scene is too heavy.
	# auto_quality: the game still picks the quality by itself, see Thrift. Touching any of these rows ends that.
	"detail": 2, "steady": true, "auto_quality": true, "quality_picked": false,
	"glow": true, "fog": true, "damage_numbers": true, "turret_numbers": true, "checklist": true, "show_fps": false, "colorblind": false,
	"pad_sens_x": 1.0, "pad_sens_y": 1.0, "pad_deadzone": 0.15, "pad_invert_y": false, "aim_assist": 1, "rumble": 1.0,
	# pad_icons: 0 by the name of the pad, 1 Xbox, 2 PlayStation, 3 Nintendo.
	"pad_icons": 0,
	# background_play: with the window away a village that runs itself goes on. 0 never, 1 until just before The Colossus, 2 always.
	"background_play": 1,
	# Alone, the Armory and the Siren console stop the world. With friends it never stops.
	"pause_shopping": true,
	"sound_in_background": true,
	"player_name": "Bean", "hand_color": 0, "bean": "plain", "banner": 0,
}
## A small screen, a small battery and a small graphics chip.
const DECK := {"shadows": 1, "render_scale": 0.8, "glow": true, "fog": true, "detail": 1, "max_fps": 40, "auto_quality": false}
const BINDS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "dash": [KEY_CTRL, -8], "fire": [-1], "alt_fire": [-2],
	"reload": [KEY_R], "interact": [KEY_E], "siren_console": [KEY_F], "siren_cut": [KEY_X],
	"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3], "slot_4": [KEY_4],
	"build_mode": [KEY_B], "watch": [KEY_L], "ping": [KEY_Q, -3], "gadget": [KEY_G],
	"rotate_build": [KEY_R], "sell": [KEY_T], "build_upgrade": [KEY_E], "build_fix": [KEY_C], "build_move": [KEY_G], "build_undo": [KEY_Z], "next_item": [-5], "prev_item": [-4], "emote": [KEY_C], "chat": [KEY_ENTER, KEY_KP_ENTER],
	"pause": [KEY_ESCAPE], "scoreboard": [KEY_TAB], "recall": [KEY_N], "boons": [KEY_ALT], "view": [KEY_V],
}
## Controller side of the same actions. Kept apart from BINDS so saved keys and saved buttons never disturb
## each other. Codes: pad_button(b) and pad_axis(axis, sign), both below the mouse range.
## build_prev, build_next and tab_* exist only here: the keyboard has other ways to say them.
const PAD_BINDS := {
	"move_left": [-200], "move_right": [-201], "move_forward": [-202], "move_back": [-203],
	"alt_fire": [-209], "fire": [-211],
	"jump": [-100], "dash": [-101], "reload": [-102], "interact": [-102], "next_item": [-103], "rotate_build": [-103], "sell": [-102],
	"scoreboard": [-104], "pause": [-106], "sprint": [-107], "ping": [-108], "gadget": [-109], "siren_console": [-110],
	"build_mode": [-111], "view": [-112], "prev_item": [-113], "slot_4": [-114], "build_prev": [-113], "build_next": [-114],
	"build_undo": [-102], "build_move": [-103], "build_fix": [-107], "build_upgrade": [-100],  # Tap and hold pairs, see PlayerController._orders().
	"tab_prev": [-109], "tab_next": [-110], "slot_1": [], "slot_2": [], "slot_3": [], "emote": [], "recall": [], "siren_cut": [],  # Hold the Siren button, or LB in the console.
}
## Buttons that only mean something while building, and those that only do outside it. The two sets may share.
const PAD_BUILD: Array[String] = ["rotate_build", "sell", "build_prev", "build_next", "tab_prev", "tab_next", "build_undo", "build_move", "build_fix", "build_upgrade"]
const PAD_FIGHT: Array[String] = ["jump", "sprint", "dash", "reload", "interact", "next_item", "prev_item", "slot_1", "slot_2", "slot_3", "slot_4", "gadget", "siren_console", "ping", "emote", "view"]  # Not siren_cut: it works while building too, so it shares a button with nothing.
const PAD_NAMES: Array[String] = ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right", "Share", "P1", "P2", "P3", "P4", "Touchpad"]
const PAD_AXES := {-200: "LS", -201: "LS", -202: "LS", -203: "LS", -204: "RS", -205: "RS", -206: "RS", -207: "RS", -209: "LT", -211: "RT"}
var custom_binds := {}
var custom_pad := {}
## Seconds until a change is written. Sliders and typing change a value many times in a row.
var _save_in := 0.0

func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in values: values[k] = cf.get_value("settings", k, values[k])
		# Files from before these options existed: keep the window and the loudness people had.
		if not cf.has_section_key("settings", "window_mode"): values.window_mode = 1 if cf.get_value("settings", "fullscreen", false) else 0
		if not cf.has_section_key("settings", "alerts"): values.alerts = values.sfx
		if not cf.has_section_key("settings", "background_play") and not cf.get_value("settings", "play_in_background", true): values.background_play = 0
		# Files from before the game picked the quality: whoever had moved a row keeps it, everybody else gets the new way.
		if not cf.has_section_key("settings", "auto_quality"):
			values.auto_quality = values.shadows == 2 and is_equal_approx(values.render_scale, 1.0) and values.glow and values.fog
			if int(values.max_fps) == 0: values.max_fps = 60
		custom_binds = cf.get_value("settings", "binds", {})
		custom_pad = cf.get_value("settings", "pad_binds", {})
	# First start on a Steam Deck. Everything stays open to change afterwards.
	elif OS.get_environment("SteamDeck") == "1": values.merge(DECK, true)
	apply_all()

func apply_all() -> void:
	for a in BINDS: apply_bind(a)
	for a in PAD_BINDS: if not BINDS.has(a): apply_bind(a)
func has_action(a: String) -> bool: return BINDS.has(a) or PAD_BINDS.has(a)
func key_codes(a: String) -> Array: return custom_binds.get(a, BINDS.get(a, []))
func pad_codes(a: String) -> Array: return custom_pad.get(a, PAD_BINDS.get(a, []))
static func pad_button(b: int) -> int: return -100 - b
static func pad_axis(axis: int, dir: float) -> int: return -200 - axis * 2 - (1 if dir > 0.0 else 0)

func apply_bind(action: String) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for code: int in key_codes(action) + pad_codes(action): InputMap.action_add_event(action, make_event(code))
	# Sticks use the player's deadzone, triggers a fixed one that a resting finger does not cross.
	InputMap.action_set_deadzone(action, float(values.pad_deadzone) if action.begins_with("move_") else 0.3)

## Positive codes are physical keys, -1 to -99 mouse buttons, -100 to -199 pad buttons, -200 and below pad axes.
static func make_event(code: int) -> InputEvent:
	if code <= -200:
		var a := InputEventJoypadMotion.new(); a.device = -1; a.axis = ((-200 - code) / 2) as JoyAxis; a.axis_value = 1.0 if (-200 - code) % 2 else -1.0; return a
	if code <= -100:
		var b := InputEventJoypadButton.new(); b.device = -1; b.button_index = (-100 - code) as JoyButton; return b
	if code < 0:
		var m := InputEventMouseButton.new(); m.button_index = -code as MouseButton; return m
	var k := InputEventKey.new(); k.physical_keycode = code as Key; return k

func rebind(action: String, codes: Array) -> void:
	custom_binds[action] = codes; apply_bind(action); save(); changed.emit("binds")
func rebind_pad(action: String, codes: Array) -> void:
	custom_pad[action] = codes; apply_bind(action); save(); changed.emit("binds")

## What to press for an action, on whatever the player used last. "" when that device has no button for it.
func key_text(action: String) -> String:
	var c := pad_codes(action) if Pad.active else key_codes(action)
	return "" if c.is_empty() else code_text(c[0])
func code_text(code: int) -> String:
	if code <= -200: return PAD_AXES.get(code, "Axis")
	if code <= -100: return PAD_NAMES[-100 - code] if -100 - code < PAD_NAMES.size() else "Button %d" % (-100 - code)
	if code < 0: return {-1: "LMB", -2: "RMB", -3: "MMB", -4: "Wheel Up", -5: "Wheel Down", -8: "Mouse 4", -9: "Mouse 5"}.get(code, "Mouse %d" % -code)
	return OS.get_keycode_string(code)

func get_v(key: String): return values.get(key)
## Number of a slider, or 1 / 0 for a switch: ready to multiply with.
func amount(key: String) -> float: return float(values.get(key, 1.0))
func set_v(key: String, v) -> void:
	values[key] = v
	if key == "pad_deadzone": for a in ["move_forward", "move_back", "move_left", "move_right"]: InputMap.action_set_deadzone(a, float(v))
	_save_in = 0.6; changed.emit(key)
func _process(dt: float) -> void:
	if _save_in <= 0.0: return
	_save_in -= dt
	if _save_in <= 0.0: save()
func _notification(what: int) -> void:
	if _save_in > 0.0 and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE, NOTIFICATION_CRASH]: save()
func save() -> void:
	_save_in = 0.0
	var cf := ConfigFile.new()
	for k in values: cf.set_value("settings", k, values[k])
	cf.set_value("settings", "binds", custom_binds)
	cf.set_value("settings", "pad_binds", custom_pad)
	write_file(PATH, cf.encode_to_text())
## The old file stays whole until the new one is on disk.
func write_file(path: String, text: String) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return false
	f.store_string(text); f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK
