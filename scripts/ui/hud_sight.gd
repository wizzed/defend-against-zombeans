class_name HudSight extends HudPart
## Over the crosshair while you shoot The Colossus from outside his circle of light, where a hit does 1 damage (owner's rule).
## Silent, also the owner's rule: it stands there as long as you keep shooting from out there.
const STAY := 1.4
var _left := 0.0; var _in := 0.0
func warn() -> void: _left = STAY
func showing() -> bool: return _left > 0.0
func _process(dt: float) -> void:
	_left = maxf(0.0, _left - dt)
	var p := Game.player; var c := Game.bosses.colossus if Game.bosses else null
	if not is_instance_valid(c) or c.dead or p == null or p.downed or c.notices(p.global_position): _left = 0.0
	_in = move_toward(_in, 1.0 if _left > 0.0 else 0.0, dt * 7.0); visible = _in > 0.0
	if visible: sig(int(_in * 20.0))
func _draw() -> void:
	var ci := get_canvas_item(); var a := "Only 1 damage from here"; var b := "Go into his circle of light"
	var w := maxf(UI.width(a, 36, UI.black), UI.width(b, 26, UI.black)) + 64.0; modulate.a = _in
	UI.soft(ci, Rect2(size.x * 0.5 - w * 0.5, 0, w, 96), UI.PLUM, {"r": 20, "lip": 5.0, "ink": 4.0, "shine": false, "wonk": 1.5, "seed": 4})
	UI.text(ci, Vector2(size.x * 0.5, 33), a, 36, Color("#ffc93c"), 1, UI.black); UI.text(ci, Vector2(size.x * 0.5, 68), b, 26, UI.CREAM, 1, UI.black)
