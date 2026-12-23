class_name HudBadge extends HudPart
## An enamel pin that swings in when an achievement unlocks. Sits above every screen, because many come with the win.
const HOLD := 4.6
var _queue: Array[String] = []
var _id := ""
var _s := Vector2.ZERO
var _t := 0.0

func _ready() -> void:
	Platform.achievement_unlocked.connect(func(id: String) -> void: _queue.append(id))

## The symbol for an achievement follows from what it counts.
static func glyph(id: String) -> String:
	var a: Dictionary = Platform.achievements.get(id, {})
	for w: Array in a.get("when", []):
		var k := str(w[0])
		for m in [["headshot", "star"], ["kill", "skull"], ["built", "hammer"], ["build", "hammer"], ["loot", "bag"], ["reviv", "heart"], ["volume", "horn"], ["siren", "horn"], ["relax", "bean"], ["time", "clock"], ["players", "bean"], ["strict", "check"], ["won", "crown"]]:
			if k.contains(m[0]) and (k != "won" or a.when.size() == 1): return m[1]
	return "star"

## The pin itself, shared with the achievements page.
static func pin_at(ci: RID, id: String, c: Vector2, d: float, got: bool, rot := 0.0) -> void:
	UI.tilt(ci, Transform2D(rot, c))
	UI.rr(ci, Rect2(-d * 0.5, -d * 0.5 + d * 0.05, d, d), d * 0.5, UI.INK)
	UI.rr(ci, Rect2(-d * 0.5, -d * 0.5, d, d), d * 0.5, UI.BRASS if got else UI.PLUM_3)
	UI.rr(ci, Rect2(-d * 0.41, -d * 0.41, d * 0.82, d * 0.82), d * 0.41, UI.RED if got else UI.PLUM_2)
	UI.tilt(ci)
	Glyphs.draw(ci, glyph(id) if got else "lock", c, d * 0.56, UI.CREAM if got else UI.PLUM_3, 3.0, rot)

func _process(dt: float) -> void:
	if _id == "":
		if _queue.is_empty(): visible = false; return
		_id = _queue.pop_front(); _t = 0.0; _s = Vector2.ZERO; Audio.ui(&"ui_unlock")
	_t += dt; visible = true
	_s = UI.spring(_s, 1.0 if _t < HOLD else 0.0, dt, 170, 15)
	if _t > HOLD + 0.5: _id = ""
	queue_redraw()

func _draw() -> void:
	if _id == "": return
	var ci := get_canvas_item(); var a: Dictionary = Platform.achievements.get(_id, {}); var x := (_s.x - 1.0) * 1060.0
	var w := clampf(maxf(UI.width(str(a.get("name", "")), 32, UI.black), UI.width(str(a.get("desc", "")), 21)) + 190.0, 380.0, 1000.0)
	UI.plate(ci, Rect2(x + 34, 10, w, 104), UI.CREAM, {"r": 26, "lip": 9.0, "ink": 6.0, "inset": UI.BRASS, "inset_w": 4.0, "seed": 12})
	UI.text(ci, Vector2(x + 146, 43), str(a.get("name", "")), 32, UI.INK, 0, UI.black)
	UI.text(ci, Vector2(x + 146, 79), str(a.get("desc", "")), 21, UI.PLUM_3)
	pin_at(ci, _id, Vector2(x + 74, 60), 124.0, true, (1.0 - _s.x) * 2.4 + sin(_t * 5.0) * 0.09 * exp(-_t))
