class_name DefeatScreen extends UiScreen
const LINES := ["The hall is gone. The beans are fine.", "They were only here for the bell.", "Quieter next time. Or louder.", "The Siren still works, for what it's worth."]
var _t := 0.0; var _line := ""
func _ready() -> void:
	closable = false; dim = 0.8; stage.draw.connect(_draw_card); _line = LINES[GameState.kills % LINES.size()]
	var x := 640.0
	if Net.is_host():
		var b := TinButton.make("Try again", UI.RED, func(): RunFlow.retry(false), "play", 42); UI.place(b, stage, Rect2(x, 846, 400, 112)); focus(b); x += 424
	UI.place(TinButton.make("Lobby" if Net.player_count() > 1 else "Title", UI.CREAM, func(): RunFlow.leave(), "left", 32), stage, Rect2(x, 846, 220, 112))
	UI.slide(stage, Vector2(0, -260), 0.6)
func _input(e: InputEvent) -> void:
	# Instant restart, no hunting for the button.
	if e.is_action_pressed("reload") and Net.is_host() and _t > 0.4: get_viewport().set_input_as_handled(); RunFlow.retry(false)
func pad_hints() -> String: return "[A] Select"
func _process(dt: float) -> void: super(dt); _t += dt; stage.queue_redraw()
func _draw_card() -> void:
	var ci := stage.get_canvas_item()
	# The sign hangs from one screw.
	var sw := sin(_t * 2.2) * 0.02 * exp(-_t * 0.25) - 0.035; var piv := Vector2(520, 230)
	UI.tilt(ci, Transform2D(sw, piv) * Transform2D(0, -piv))
	UI.plate(ci, Rect2(480, 180, 960, 200), UI.RED, {"r": 40, "lip": 16.0, "ink": 10.0, "inset": UI.CREAM, "inset_w": 5.0, "inset_gap": 14.0, "wonk": 5.0, "seed": 41}); UI.screw(ci, Vector2(522, 222), 12)
	UI.title(ci, Vector2(966, 270), "OVERRUN", 138, UI.CREAM, 1)
	UI.tilt(ci)
	UI.plate(ci, Rect2(560, 430, 800, 370), UI.PLUM, {"r": 36, "lip": 14.0, "ink": 8.0, "inset": UI.PLUM_3, "inset_gap": 12.0, "wonk": 5.0, "seed": 42, "shine": false})
	UI.text(ci, Vector2(960, 486), _line, 28, UI.MUTE, 1)
	UI.title(ci, Vector2(960, 560), UI.commas(GameState.kills), 96, UI.GOLD, 1)
	UI.text(ci, Vector2(960, 638), "of %s zombies in %s" % [UI.commas(GameState.goal), GameState.clock(GameState.run_time, false)], 28, UI.CREAM, 1)
	UI.bar(ci, Rect2(640, 676, 640, 20), clampf(GameState.kills / float(GameState.goal), 0, 1), UI.GOLD)
	for i in 3:
		var r: Array = [["horn", "%d%%" % roundi(GameState.peak_volume), "peak volume"], ["skull", UI.commas(roundi(GameState.peak_kps)), "peak kills/s"], ["hammer", UI.commas(GameState.buildings_built), "buildings"]][i]; var x := 700.0 + i * 220
		Glyphs.draw(ci, r[0], Vector2(x, 742), 48, UI.RED, 4); UI.text(ci, Vector2(x + 34, 732), r[1], 28, UI.CREAM, 0, UI.black); UI.text(ci, Vector2(x + 34, 758), r[2], 19, UI.MUTE)
	if Net.is_host(): UI.rich(ci, Vector2(960, 1000), "[reload] Restart right now", 26, UI.CREAM, 1, 5)
	else: UI.text(ci, Vector2(960, 1000), "Waiting for the host", 26, UI.CREAM, 1, null, 5)
