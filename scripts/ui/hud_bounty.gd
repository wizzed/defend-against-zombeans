class_name HudBounty extends HudPart
## The bounty, right under the crosshair where the eyes are: kills in a row, what they make of the experience, and a bar that runs
## empty in BOUNTY_T seconds. Every kill fills it again. Bare letters without a plate, so it never hides anybody. See Boons.
const W := 230.0
const H := 58.0
const LEAST := 3        ## Two kills are no streak yet.
const FADE := 0.9
## What it says, for the tests.
var words := ""
var _pop := 0.0; var _was := 0; var _gone := 0.0; var _lost := 0; var _rank := 1.0

func _ready() -> void:
	(func() -> void: if Game.boons: Game.boons.broke.connect(func(n: int) -> void: if n >= 10: _lost = n; _gone = FADE)).call_deferred()

func _process(dt: float) -> void:
	clock += dt; _gone = maxf(0.0, _gone - dt); _pop = maxf(0.0, _pop - dt * 5.0)
	var b: Array = Game.boons.bounty() if Game.boons else [0, 0.0]; var n := int(b[0])
	if n > _was: _pop = maxf(_pop, 0.5)
	var m := Boons.bounty_mult(n)
	if m > _rank and n >= LEAST: _pop = 1.0; Audio.play(&"ui_unlock", -10.0)
	_rank = m; _was = n
	if n >= LEAST: _gone = 0.0
	words = "%d x%s EXP" % [n, _x(Boons.bounty_worth(n))] if n >= LEAST else "Bounty broke at %d" % _lost if _gone > 0.0 else ""
	visible = words != "" and GameState.active() and not (Game.player and Game.player.build_mode)
	if visible: paint(dt, 60.0)

static func _x(m: float) -> String: return ("%.2f" % m).rstrip("0").rstrip(".")

func _draw() -> void:
	var ci := get_canvas_item(); var b: Array = Game.boons.bounty() if Game.boons else [0, 0.0]; var n := int(b[0]); var c := Vector2(W * 0.5, 0)
	if n < LEAST:
		var a := clampf(_gone / FADE * 1.6, 0.0, 1.0)
		if a > 0.0: UI.text(ci, c + Vector2(0, 22 + (1.0 - a) * 10.0), words, 21, Color(UI.CREAM_2, a), 1, UI.black, 5, Color(UI.INK, a))
		return
	var left := clampf(float(b[1]) / Boons.bounty_time(), 0.0, 1.0); var m := Boons.bounty_mult(n); var hot := left < 0.35; var col := UI.RED if hot else UI.GOLD
	var num := UI.commas(n); var gain := "x%s EXP" % _x(Boons.bounty_worth(n)) if m > 1.0 else "BOUNTY"; var fs := roundi(30.0 * (1.0 + 0.22 * _pop)); var w := UI.width(num, 30, UI.black) + 10.0 + UI.width(gain, 20, UI.black)
	var x := c.x - w * 0.5
	UI.text(ci, Vector2(x, 16), num, fs, UI.CREAM, 0, UI.black, 6, UI.INK); UI.text(ci, Vector2(x + UI.width(num, 30, UI.black) + 10.0, 18), gain, 20, UI.GOLD if m > 1.0 else UI.CREAM_2, 0, UI.black, 5, UI.INK)
	UI.bar(ci, Rect2(c.x - 85, 38, 170, 8), left, col)
