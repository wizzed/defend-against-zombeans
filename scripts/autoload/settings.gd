extends Node
## Player options, saved to user://settings.cfg. Also owns the input map.
signal changed(key: String)
const PATH := "user://settings.cfg"
var values := {
	"sensitivity": 1.0, "invert_y": false, "fov": 90.0, "shake": 1.0, "toggle_aim": false,
	"master": 0.8, "sfx": 0.9, "music": 0.7, "siren_comfort": 0.7,
	"fullscreen": false, "vsync": true, "max_fps": 0, "shadows": 2, "render_scale": 1.0,
	"glow": true, "fog": true, "damage_numbers": true, "colorblind": false,
	"pad_sens_x": 1.0, "pad_sens_y": 1.0, "pad_deadzone": 0.15, "pad_invert_y": false, "aim_assist": true, "rumble": 1.0,
	"play_in_background": true, "sound_in_background": true,
	"player_name": "Bean", "hand_color": 0, "banner": 0,
}
const BINDS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "fire": [-1], "alt_fire": [-2],
	"reload": [KEY_R], "interact": [KEY_E], "siren_console": [KEY_F, KEY_TAB],
	"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3], "slot_4": [KEY_4],
	"build_mode": [KEY_B], "build_cam": [KEY_V], "ping": [KEY_Q], "gadget": [KEY_G],
	"rotate_build": [KEY_R], "sell": [KEY_X], "build_upgrade": [KEY_E], "build_fix": [KEY_C], "build_move": [KEY_G], "build_undo": [KEY_Z], "next_item": [-5], "prev_item": [-4], "emote": [KEY_T],
	"pause": [KEY_ESCAPE], "scoreboard": [KEY_CAPSLOCK],
}
## Controller side of the same actions. Kept apart from BINDS so saved keys and saved buttons never disturb
## each other. Codes: pad_button(b) and pad_axis(axis, sign), both below the mouse range.
## dash, build_* and tab_* exist only here: the keyboard has other ways to say them.
const PAD_BINDS := {
	"move_left": [-200], "move_right": [-201], "move_forward": [-202], "move_back": [-203],
	"alt_fire": [-209], "fire": [-211],
	"jump": [-100], "dash": [-101], "reload": [-102], "interact": [-102], "next_item": [-103], "rotate_build": [-103], "sell": [-102],
	"scoreboard": [-104], "pause": [-106], "sprint": [-107], "ping": [-108], "gadget": [-109], "siren_console": [-110],
	"build_mode": [-111], "build_cam": [-112], "prev_item": [-113], "slot_4": [-114], "build_prev": [-113], "build_next": [-114],
	"build_undo": [-102], "build_move": [-103], "build_fix": [-108], "build_upgrade": [-108],  # Tap and hold pairs, see PlayerController._orders().
	"tab_prev": [-109], "tab_next": [-110], "slot_1": [], "slot_2": [], "slot_3": [], "emote": [],
}
## Buttons that only mean something while building, and those that only do outside it. The two sets may share.
const PAD_BUILD: Array[String] = ["rotate_build", "sell", "build_prev", "build_next", "tab_prev", "tab_next", "build_undo", "build_move", "build_fix", "build_upgrade"]
const PAD_FIGHT: Array[String] = ["dash", "reload", "interact", "next_item", "prev_item", "slot_1", "slot_2", "slot_3", "slot_4", "gadget", "siren_console", "ping", "emote"]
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
		custom_binds = cf.get_value("settings", "binds", {})
		custom_pad = cf.get_value("settings", "pad_binds", {})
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
	if code < 0: return {-1: "LMB", -2: "RMB", -3: "MMB", -4: "Wheel Up", -5: "Wheel Down"}.get(code, "Mouse %d" % -code)
	return OS.get_keycode_string(code)

func get_v(key: String): return values.get(key)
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
