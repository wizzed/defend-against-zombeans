class_name HudTeam extends HudPart
## Teammates: bean in their colour, name, health, and what they are doing. Below them the keys for talking to them. Hidden in solo.
func _process(dt: float) -> void:
	clock += dt; visible = Net.player_count() > 1
	if visible: paint(dt, 15.0)
func _draw() -> void:
	var ci := get_canvas_item(); var y := 0.0
	for id in Net.roster:
		if id == Net.my_id(): continue
		var o: Node3D = Game.players.get(id); var info: Dictionary = Net.roster[id]
		if o != null and not is_instance_valid(o): o = null
		var f := clampf(o.hp / maxf(1.0, o.max_hp), 0, 1) if o else 0.0; var down: bool = o != null and o.downed
		UI.plate(ci, Rect2(24, y + 8, 262, 54), UI.PLUM if not down else UI.RED_2, {"r": 18, "lip": 6.0, "ink": 4.0, "shine": false, "wonk": 2.0, "seed": id, "shadow": false})
		var col: Color = PlayerController.HAND_COLORS[posmod(int(info.get("color", 0)), PlayerController.HAND_COLORS.size())]
		Glyphs.draw(ci, "bean_down" if down else "bean", Vector2(30, y + 32), 62, col, 4, sin(clock * 9.0) * 0.12 if down else -0.06)
		UI.text(ci, Vector2(64, y + 23), str(info.name).left(14), 22, UI.CREAM, 0, UI.black)
		if o == null: UI.text(ci, Vector2(64, y + 44), "Joining", 20, UI.MUTE)
		elif down: UI.text(ci, Vector2(64, y + 44), "Needs a hand!", 21, UI.GOLD)
		else: UI.bar(ci, Rect2(66, y + 40, 206, 8), f, UI.GREEN if f > 0.4 else UI.RED)
		y += 74
	if Game.player and Game.player.build_mode: return
	UI.rich(ci, Vector2(26, y + 16), "[ping] Point, hold: faces   [scoreboard] Crew" if Pad.active else "[ping] Point  [emote] Faces  [scoreboard] Crew", 20, UI.CREAM, 0, 5)
