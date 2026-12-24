class_name HudOutside extends HudPart
## What you carry, over the bank, and the way home, over the hotbar once you have something to lose. Empty and invisible inside the base.
## Is there a line over the hotbar?
func says() -> bool:
	if not visible or Game.objectives == null or Game.player == null: return false
	var r := Game.objectives.recall
	return (r.showing() and r.held > 0.0) or ((r.cooldown > 0.0 or not Game.objectives.load_of(Net.my_id()).is_empty() or Game.player.hp < Game.player.max_hp * 0.5) and Game.build != null and Game.build.border_distance(Game.player.global_position) > 6.0)
func _process(dt: float) -> void:
	clock += dt
	var o := Game.objectives; var p := Game.player
	visible = o != null and p != null and GameState.active() and not p.build_mode
	if not visible: return
	var l := o.load_of(Net.my_id()); var r := o.recall
	var out := Game.build != null and Game.build.border_distance(p.global_position) > 6.0
	sig([str(l), int(r.progress() * 60.0) if r.showing() else -1, int(r.cooldown), out, p.hp < p.max_hp * 0.5, Pad.active, Settings.key_text("recall")])

func _draw() -> void:
	var o := Game.objectives
	if o == null: return
	var ci := get_canvas_item(); var l := o.load_of(Net.my_id()); var r := o.recall; var mid := size.x * 0.5
	if not l.is_empty():
		# Over what the bank holds, where one looks for money. The middle belongs to the prompt.
		var t := Economy.cost_text(l); var w := UI.width(t, 24, UI.black) + 160.0; var box := Rect2(28.0 - global_position.x / maxf(0.01, get_global_transform().get_scale().x), -34, w, 44)
		UI.plate(ci, box, UI.PLUM, {"r": 18, "lip": 5.0, "ink": 4.0, "shine": false, "wonk": 1.5, "seed": 9})
		Glyphs.draw(ci, "bag", box.position + Vector2(27, 20), 32, Color("ffe27a"), 3.5)
		UI.text(ci, box.position + Vector2(50, 21), t, 24, UI.CREAM, 0, UI.black); UI.text(ci, Vector2(box.end.x - 16, box.position.y + 21), "carried", 20, UI.MUTE, 2, UI.black)
	if r.showing() and r.held > 0.0:
		var bar := Rect2(mid - 130, 54, 260, 20); UI.bar(ci, bar, r.progress(), UI.BLUE, r.progress(), UI.CREAM); UI.text(ci, bar.get_center(), "Back to base", 18, UI.CREAM, 1, UI.black, 5)
	elif (r.cooldown > 0.0 or not l.is_empty() or Game.player.hp < Game.player.max_hp * 0.5) and Game.build and Game.build.border_distance(Game.player.global_position) > 6.0:
		var how := "Recall in %d s" % int(r.cooldown) if r.cooldown > 0.0 else "Hold [%s]  Recall" % ("interact" if Pad.active else "recall")
		UI.rich(ci, Vector2(mid, 64), how, 20, UI.CREAM, 1, 5)
