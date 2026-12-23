class_name WatchStrip extends HudPart
## One slim line of numbers under the idle camera: what the machine is doing while nobody plays. With the Watch key on it
## also says how to change the picture and how to come back.
const H := 58.0
var _a := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); offset_top = -H - 26.0; offset_bottom = -26.0
func _process(dt: float) -> void:
	clock += dt
	var on := Game.hud != null and Game.hud.idle != null and Game.hud.idle.flying and GameState.active()
	_a = move_toward(_a, 1.0 if on else 0.0, dt * (1.5 if on else 8.0)); modulate.a = _a; visible = _a > 0.01
	if visible: paint(dt, 4.0)

## [glyph, number, word] from left to right.
static func cells() -> Array:
	var out := []; var w: Dictionary = Game.auto.work.now if Game.auto else {}
	if w.is_empty(): return out
	if Game.hud.idle.watching:
		var auto := Game.hud.auto
		out.append(["zed", UI.commas(GameState.kills), "%s left" % HudAuto.span(auto.left) if auto.left < INF else "of %s" % UI.commas(GameState.goal)])
	var names := ["Sun", "Turrets", "Soldiers", "You" if Net.player_count() <= 1 else "Players"]; var icons := ["star", "cat5", "cat6", "gloves"]
	for i in 4:
		if i == 0 and (Game.dawn == null or not Game.dawn.lit): continue
		if w.kps[i] >= 0.5: out.append([icons[i], UI.commas(roundi(w.kps[i])), "%s /s" % names[i]])
	out.append(["usd", "$" + Economy.short(w.coins), "/min"])
	if w.mend >= 1.0: out.append(["wrench", UI.commas(roundi(w.mend)), "health/s"])
	if int(w.wait) > 0: out.append(["hammer", str(w.wait), "to rebuild"])
	if Game.siren and GameState.phase == GameState.Phase.PLAYING: out.append(["horn", "%d%%" % Game.siren.volume, "Siren"])
	var hall := Game.build.town_hall if Game.build else null
	if hall: out.append(["house", "%d%%" % roundi(hall.ratio() * 100.0), "Town Hall"])
	return out

func _draw() -> void:
	var ci := get_canvas_item(); var list := cells(); var total := 0.0; var wide: Array[float] = []
	for c: Array in list: var k := 40.0 + UI.width(c[1], 26, UI.black) + 8.0 + UI.width(c[2], 18) + 26.0; wide.append(k); total += k
	if list.is_empty(): return
	var x := (size.x - total - 20.0) * 0.5
	UI.plate(ci, Rect2(x, 0, total + 20.0, 50), Color(UI.PLUM, 0.88), {"r": 18, "lip": 5.0, "wonk": 1.5, "seed": 91, "shine": false})
	x += 18.0
	for i in list.size():
		Glyphs.draw(ci, list[i][0], Vector2(x + 14, 23), 28, UI.GOLD, 3)
		var t := UI.text(ci, Vector2(x + 36, 23), list[i][1], 26, UI.CREAM, 0, UI.black)
		UI.text(ci, Vector2(x + 44 + t, 25), list[i][2], 18, UI.MUTE); x += wide[i]
	var how := "[D-pad left] [D-pad right] Next picture     [B] Back" if Pad.active else "[\u2190] [\u2192] Next picture     [watch] Back"
	if Game.hud.idle.watching: UI.rich(ci, Vector2(size.x * 0.5, -22), how, 20, UI.CREAM, 1, 5)
