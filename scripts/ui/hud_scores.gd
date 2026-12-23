class_name HudScores extends HudPart
## Held open with the scoreboard key: who did what this run.
const COLS := [["kills", "By hand", "skull"], ["headshots", "Headshots", "star"], ["built", "Built", "hammer"], ["looted", "Looted", "bag"], ["siren", "Dial", "horn"], ["revives", "Revives", "heart"]]
var _s := Vector2.ZERO
func _process(dt: float) -> void:
	var on := Input.is_action_pressed("scoreboard") and GameState.active() and Game.player != null and not Game.player.ui_open and not BoonScreen.on_pad()
	_s = UI.spring(_s, 1.0 if on or has_meta("hold") else 0.0, dt, 320, 24)
	visible = _s.x > 0.03
	if visible: scale = Vector2.ONE * (0.8 + 0.2 * _s.x); modulate.a = clampf(_s.x * 1.4, 0, 1); queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var peers: Array = Net.roster.keys() if Net.online or Net.roster.size() > 1 else [Net.my_id()]
	peers.sort_custom(func(a: int, b: int) -> bool: return GameState.stats.get(a, {}).get("kills", 0.0) > GameState.stats.get(b, {}).get("kills", 0.0))
	var h := 176.0 + peers.size() * 82; var y := (size.y - h) * 0.5
	UI.plate(ci, Rect2(0, y, size.x, h), UI.PLUM, {"r": 36, "lip": 14.0, "ink": 7.0, "inset": UI.PLUM_3, "inset_gap": 11.0, "wonk": 5.0, "seed": 80, "shine": false})
	UI.plate(ci, Rect2(40, y - 34, 330, 82), UI.RED, {"r": 22, "lip": 9.0, "ink": 6.0, "inset": UI.CREAM, "seed": 81}); UI.title(ci, Vector2(205, y + 3), "THE CREW", 44, UI.CREAM, 1)
	for i in COLS.size(): Glyphs.draw(ci, COLS[i][2], Vector2(438 + i * 104, y + 62), 38, UI.GOLD, 4); UI.text(ci, Vector2(438 + i * 104, y + 96), COLS[i][1], 19, UI.MUTE, 1)
	for k in peers.size():
		var p: int = peers[k]; var ry := y + 150 + k * 82; var info: Dictionary = Net.roster.get(p, {"name": str(Settings.get_v("player_name")), "color": int(Settings.get_v("hand_color"))}); var st: Dictionary = GameState.stats.get(p, {})
		UI.rr(ci, Rect2(26, ry - 34, size.x - 52, 68), 18, UI.PLUM_2)
		Glyphs.draw(ci, "bean", Vector2(70, ry - 2), 62, PlayerController.HAND_COLORS[posmod(int(info.color), PlayerController.HAND_COLORS.size())], 4)
		UI.text(ci, Vector2(110, ry), str(info.name).left(18), 27, UI.CREAM if p != Net.my_id() else UI.GOLD, 0, UI.black)
		for i in COLS.size(): UI.text(ci, Vector2(438 + i * 104, ry), Economy.short(float(st.get(COLS[i][0], 0.0))), 27, UI.CREAM, 1, UI.black)
