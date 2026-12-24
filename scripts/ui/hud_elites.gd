class_name HudElites extends HudPart
## The elites' clock, under the Siren pill from the first ring on: who comes next and a bar that runs empty until they do.
## In the last seconds it turns red and beats. While a squad lives the words say how many are left; the bar already runs for the
## next one. During a boss fight it stands still and says so. See Elites.
const H := 64.0
const W := 330.0
## Gap under the pill.
const GAP := 14.0
## 0 away, 1 there.
var shown := 0.0
## What it says, for the tests.
var words := ""
var _hit := 0.0; var _was := 0

func _process(dt: float) -> void:
	clock += dt; var e := Game.elites; var s: HudStatus = Game.hud.status if Game.hud else null
	if e == null or s == null: visible = false; return
	shown = move_toward(shown, 1.0 if e.state() != Elites.REST and GameState.active() and GameState.kills < GameState.goal else 0.0, dt * 3.0)
	visible = shown > 0.01
	if not visible: return
	_hit = maxf(0.0, _hit - dt * 3.0)
	if e.left() < _was: _hit = 1.0
	_was = e.left()
	# The pill moves up while clock and hall are not there yet.
	position.y = s.position.y + s.pill_rect().end.y + GAP
	paint(dt, 30.0 if e.soon() or _hit > 0.0 else 10.0)

func _draw() -> void:
	var e := Game.elites; var ci := get_canvas_item()
	if e == null: return
	var x := (1.0 - smoothstep(0.0, 1.0, shown)) * 420.0; var held := e.state() == Elites.HELD; var soon := e.soon(); var beat := 0.5 + 0.5 * sin(clock * 9.0)
	var many := e.left(); var face := UI.PLUM.lerp(UI.RED, 0.45 + 0.4 * beat) if soon else UI.PLUM
	var r := Rect2(x, 0, W, H).grow(beat * 1.5 if soon else 0.0)
	UI.plate(ci, r, face, {"r": 20, "wonk": 2.0, "seed": 21, "shine": false, "inset": UI.GOLD if many > 0 else UI.PLUM_3, "inset_gap": 5.0})
	var icon := 40.0 + (beat * 6.0 if soon else 0.0) + _hit * 8.0
	Glyphs.draw(ci, "crown", Vector2(x + 36, 28), icon, UI.MUTE if held and many == 0 else UI.GOLD, 4)
	# With a squad about the words need the room; the bar tells the time.
	var side := "" if many > 0 else "Paused" if held else GameState.clock(e.t).get_slice(".", 0)
	words = "Elites are here: %d left" % many if many > 0 else Elites.title(e.n)
	var sw := UI.width(side, 22, UI.black); var fs := 23
	while fs > 16 and UI.width(words, fs, UI.black) > W - 66.0 - (30.0 if sw > 0.0 else 20.0) - sw: fs -= 1
	UI.text(ci, Vector2(x + 66, 21), words, fs, UI.GOLD if many > 0 else UI.CREAM, 0, UI.black)
	if side != "": UI.text(ci, Vector2(x + W - 18, 21), side, 22, UI.MUTE if held else UI.CREAM, 2, UI.black)
	UI.bar(ci, Rect2(x + 70, 40, W - 92, 9), e.share(), UI.MUTE if held else UI.RED.lerp(UI.CREAM, beat * 0.5) if soon else UI.GOLD)
