class_name HudStatus extends HudPart
## Top right: run clock and the Siren pill, which also carries Overdrive and the dial jam.
## Town Hall health lives in HudFront, just below.
func _ready() -> void: rotation_degrees = 1.0; pivot_offset = Vector2(size.x, 0)
func _process(dt: float) -> void: clock += dt; paint(dt, 20.0)

func _draw() -> void:
	var ci := get_canvas_item(); var w := size.x
	# Clock
	UI.plate(ci, Rect2(w - 330, 0, 330, 84), UI.PLUM, {"r": 24, "inset": UI.PLUM_3, "inset_gap": 6.0, "wonk": 3.0, "seed": 4, "shine": false})
	Glyphs.draw(ci, "clock", Vector2(w - 288, 38), 50, UI.GOLD, 4)
	var t := GameState.clock(GameState.run_time)
	UI.text(ci, Vector2(w - 24 - UI.width("." + t.get_slice(".", 1), 32, UI.black), 39), t.get_slice(".", 0), 52 if t.length() < 9 else 44, UI.CREAM, 2, UI.black)
	UI.text(ci, Vector2(w - 22, 45), "." + t.get_slice(".", 1), 32, UI.MUTE, 2, UI.black)
	# Siren
	var s := Game.siren
	if s == null or (Game.hud and Game.hud.quiet > 0.5): return
	var pill := Rect2(w - 330, 100, 330, 58); var face := UI.GREEN; var txt := "RELAX"; var big := "0%"; var g := "horn_off"
	var od: Dictionary = DB.siren.overdrive; var on := s.overdrive > 0.0 and not s.dead
	if s.dead: face = UI.PLUM_3; txt = "SIREN DEAD"; big = ""
	elif not s.relaxed or s.volume > 0:
		face = UI.RED.lerp(UI.RED.lightened(0.28), 0.5 + 0.5 * sin(clock * (4.0 + s.effective() * 0.012))); txt = "SIREN"; big = "%d%%" % roundi(s.effective()); g = "horn"
		if s.spin_down > 0.0: face = UI.GOLD; txt = "CALMING"; big = "%.1fs" % s.spin_down
		elif on: face = Color("e8661a"); txt = "OVERDRIVE"; g = "bolt"
		elif s.volume > 0 and s.jam_reason() != "": txt = "JAMMED"; g = "warn"
	var amp := sin(clock * 9.0) * 1.5 if g != "horn_off" else 0.0
	UI.plate(ci, pill.grow(amp * 0.5), face, {"r": 28, "wonk": 1.0, "seed": 9, "lip": 7.0})
	var fg := UI.on(face) if face in [UI.GREEN, UI.GOLD, UI.PLUM_3] else UI.CREAM
	Glyphs.draw(ci, g, pill.position + Vector2(38, 26), 46, UI.GOLD if g in ["bolt", "warn"] else UI.CREAM, 4, amp * 0.05)
	var tw := UI.text(ci, pill.position + Vector2(70, 26 if not on else 21), txt, 23 if on else 28, fg, 0, UI.black)
	UI.text(ci, Vector2(pill.end.x - 22, pill.position.y + 26), big, 38, fg, 2, UI.black)
	if s.level < int(od.min_level) or s.dead: return
	# Overdrive: the bolt charges while it cools down, and a strip runs out while it lasts.
	if on: UI.bar(ci, Rect2(pill.position + Vector2(72, 40), Vector2(tw - 4, 5)), s.overdrive / float(od.duration), UI.GOLD)
	elif txt in ["SIREN", "RELAX"]:
		var f := clampf(1.0 - s.overdrive_cd / float(od.cooldown), 0.0, 1.0); var c := pill.position + Vector2(96 + tw, 26)
		UI.circle(ci, c, 19, UI.INK); UI.circle(ci, c, 16, UI.PLUM_2)
		if f < 1.0: UI.band(ci, c, 13, 5, -PI / 2, -PI / 2 + TAU * f, UI.GOLD)
		Glyphs.draw(ci, "bolt", c, 22 if f < 1.0 else 34 + sin(clock * 4.0) * 2.0, UI.GOLD if f >= 1.0 else UI.MUTE, 3)
