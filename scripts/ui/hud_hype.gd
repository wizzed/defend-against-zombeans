class_name HudHype extends HudPart
## The Hype meter, under the tally once the Dawn Engine burns: five steps, and in plain words what shooting does.
## It steps aside while building, and the friends' list moves into its place.
const H := 72.0
## Seconds the advice stays under the bar. After that the bar says enough.
const TALK := 60.0
var _talk := 0.0
var _s := Vector2.ZERO
var _v := 0.0
var _pop := 0.0
var _step := -1

func _process(dt: float) -> void:
	clock += dt
	var y := Game.hype; var p := Game.player
	var on := y != null and y.on() and GameState.active() and not (p and (p.build_mode or p.downed))
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 190, 22); visible = _s.x > 0.02
	var push: float = Game.hud.guide.push(); position.y = 372.0 + push; if on: _talk += dt
	Game.hud.team.position.y = 376.0 + push + 84.0 * clampf(_s.x, 0.0, 1.0)
	if not visible or y == null: return
	_v = lerpf(_v, y.value, 1.0 - exp(-dt * 5.0)); _pop = maxf(0.0, _pop - dt * 1.6)
	if y.step != _step:
		if y.step > _step and _step >= 0: _pop = 1.0
		_step = y.step
	paint(dt, 30.0 if _pop > 0.0 or absf(_s.y) > 0.02 else 12.0)

static func line(step: int, boss: bool) -> String:
	if boss: return "Shoot its weak points"
	return ["Shoot to call more of them", "More are on their way", "Even more are coming", "The horde speeds up", "Nearly flat out", "This is as fast as it gets"][clampi(step, 0, 5)]

func _draw() -> void:
	if Game.hype == null: return
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * 470.0; var step := maxi(_step, 0); var full := step >= 5
	var talk := _talk < TALK or GameState.phase == GameState.Phase.BOSS
	UI.plate(ci, Rect2(x, 0, 392, H if talk else 46.0), UI.PLUM, {"r": 20, "lip": 6.0, "wonk": 2.5, "seed": 83, "shine": false, "inset": UI.GOLD if full else Color.TRANSPARENT, "inset_gap": 5.0})
	Glyphs.draw(ci, "bolt", Vector2(x + 36, 32 if talk else 20), (42 if talk else 34) + _pop * 12.0, UI.GOLD if step > 0 else UI.MUTE, 4, sin(clock * 6.0) * 0.012 * step)
	UI.text(ci, Vector2(x + 66, 21), "Hype", 24, UI.CREAM, 0, UI.black)
	# Five blocks, each a step. The one being filled shows how far it is.
	var bx := x + 134.0; var w := 46.0; var lo := 0.0
	for i in 5:
		var hi: float = Hype.STEPS[i]; var f := clampf((_v - lo) / (hi - lo), 0.0, 1.0); lo = hi
		var r := Rect2(bx + i * (w + 3.0), 11, w, 19)
		UI.rr(ci, r.grow(3), 8, UI.INK); UI.rr(ci, r, 5, UI.PLUM_3)
		var col := UI.GOLD.lerp(UI.RED.lightened(0.12), i / 4.0)
		if f > 0.02: UI.rr(ci, Rect2(r.position, Vector2(maxf(5.0, w * f), r.size.y)), 5, col if f >= 1.0 else col.darkened(0.15))
	if talk: UI.text(ci, Vector2(x + 66, 49), line(step, GameState.phase == GameState.Phase.BOSS), 22, UI.CREAM if step > 0 else UI.GOLD)
