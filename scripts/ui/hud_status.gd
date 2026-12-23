class_name HudStatus extends HudPart
## Top right, top to bottom: run clock, Town Hall health (the one bar that loses the run), the Siren pill, and the chip that
## says whether you stand in the base or outside. Beside the pill: the way out while zombies are in the base.
const H := 246.0
## Seconds the pill says JAMMED after the dial refused to go to zero.
const JAM_SHOWN := 3.0
var _jam_t := 0.0
var _stop_t := 0.0
## Metres past the border, with a little slack so the chip does not flicker on the line.
var outside := false
signal crossed(out: bool)

func _ready() -> void:
	rotation_degrees = 1.0; pivot_offset = Vector2(size.x, 0)
	_link.call_deferred()
func _link() -> void:
	if Game.siren: Game.siren.denied.connect(func(_why: String) -> void: if Game.siren.deny_code == &"jam": _jam_t = JAM_SHOWN)
func _process(dt: float) -> void:
	clock += dt; _jam_t -= dt; _stop_t -= dt
	var p := Game.player; var s := Game.siren
	if p and p.is_inside_tree() and Game.build:
		var d := Game.build.border_distance(p.global_position); var was := outside
		outside = d > (0.0 if outside else 0.6)
		if was != outside: crossed.emit(outside)
	if s and s.volume > 0 and not s.dead and Game.hud and (Game.hud.front.inside > 0 or s._hall_hurt < 1.0 or _jam_t > 0.0) and not (Game.auto and Game.auto.running()): _stop_t = 2.5
	paint(dt, 20.0)

## Is the way out on screen? The toasts keep clear of it.
func stop_shown() -> bool: return _stop_t > 0.0 and Game.siren != null and Game.siren.volume > 0 and not Game.siren.dead
## On a controller the Siren button does it, held down.
static func stop_text() -> String: return "Hold [siren_console] to stop it" if Pad.active else "[siren_cut] Emergency stop"
func stop_width() -> float: return UI.rich(RID(), Vector2.ZERO, stop_text(), MIN_TEXT, Color.TRANSPARENT) + 34.0

func _draw() -> void:
	var ci := get_canvas_item(); var w := size.x; var x := w - 330.0
	UI.plate(ci, Rect2(x, 0, 330, 66), UI.PLUM, {"r": 22, "inset": UI.PLUM_3, "inset_gap": 6.0, "wonk": 3.0, "seed": 4, "shine": false})
	Glyphs.draw(ci, "clock", Vector2(x + 40, 30), 42, UI.GOLD, 4)
	var t := GameState.clock(GameState.run_time); var tenth := "." + t.get_slice(".", 1)
	UI.text(ci, Vector2(w - 24 - UI.width(tenth, 28, UI.black), 30), t.get_slice(".", 0), 44, UI.CREAM, 2, UI.black)
	UI.text(ci, Vector2(w - 22, 35), tenth, 28, UI.MUTE, 2, UI.black)
	var s := Game.siren
	if Game.hud and Game.hud.quiet > 0.5: return
	_hall(ci, Rect2(x + 36, 84, 288, 32))
	if s == null: return
	_pill(ci, Rect2(x, 134, 330, 58), s)
	_chip(ci, Rect2(x, 204, 330, 42), s)

## Town Hall: big, always in the same place, shaking when it is hit and beating when it is low.
func _hall(ci: RID, bar: Rect2) -> void:
	if Game.hud == null: return
	var f := Game.hud.front; var h := f._hall_b(); var low := f._hall < 0.3
	bar.position.x += sin(clock * 60.0) * f._hurt * 8.0
	UI.bar(ci, bar, f._hall, UI.GREEN if f._hall > 0.6 else (UI.GOLD if not low else UI.RED), f._ghost, UI.CREAM)
	Glyphs.draw(ci, "house", bar.position + Vector2(-12, 14), 54 + f._hurt * 14.0 + (absf(sin(clock * 5.0)) * 9.0 if low else 0.0), UI.RED, 5, -0.06)
	var v := ceili(h.hp) if h else 0
	UI.text(ci, bar.get_center() + Vector2(10, 0), "Town Hall  %s" % (UI.commas(v) if v < 1000000 else Economy.short(v)), MIN_TEXT, UI.CREAM, 1, UI.black, 5)

## RELAX, SIREN, OVERDRIVE or STOPPING: what the Siren does. JAMMED only right after the dial refused.
func _pill(ci: RID, pill: Rect2, s: SirenController) -> void:
	var face := UI.GREEN; var txt := "RELAX"; var big := "0%"; var g := "horn_off"; var zeds := false
	var od: Dictionary = DB.siren.overdrive; var on := s.overdrive > 0.0 and not s.dead; var n := Game.horde.alive_count if Game.horde else 0
	if s.dead: face = UI.PLUM_3; txt = "KAPUT"; big = ""
	elif Game.bosses and Game.bosses.fighting(): face = UI.PLUM_3; txt = "THEY WATCH"; big = ""; g = "horns"
	elif s.volume > 0:
		face = UI.RED.lerp(UI.RED.lightened(0.28), 0.5 + 0.5 * sin(clock * (4.0 + s.effective() * 0.012))); txt = "SIREN"; big = "%d%%" % roundi(s.effective()); g = "horn"
		if _jam_t > 0.0: txt = "JAMMED"; g = "warn"
		elif on: face = Color("e8661a"); txt = "OVERDRIVE"; g = "bolt"
	elif not s.relaxed: face = UI.GOLD; txt = "STOPPING"; big = UI.commas(n); g = "warn"; zeds = true
	elif n > 0: big = "%s asleep" % UI.commas(n)
	var amp := sin(clock * 9.0) * 1.5 if g != "horn_off" else 0.0
	UI.plate(ci, pill.grow(amp * 0.5), face, {"r": 28, "wonk": 1.0, "seed": 9, "lip": 7.0})
	var fg := UI.on(face) if face in [UI.GREEN, UI.GOLD, UI.PLUM_3] else UI.CREAM
	Glyphs.draw(ci, g, pill.position + Vector2(38, 26), 46, (UI.RED if face == UI.GOLD else UI.GOLD) if g in ["bolt", "warn"] else UI.CREAM, 4, amp * 0.05)
	var tw := UI.text(ci, pill.position + Vector2(70, 26 if not on else 21), txt, 23 if on else 28, fg, 0, UI.black)
	# How many are still on their way, or how many sleep out there.
	var right := pill.end.x - 22.0
	if zeds: Glyphs.draw(ci, "zed", Vector2(right - 12, pill.position.y + 25), 40, UI.tier_color(0), 4); right -= 38.0
	var fs := 38 if big.length() < 5 else 32
	while fs > MIN_TEXT - 2 and UI.width(UI.steady(big), fs, UI.black) > right - pill.position.x - 80.0 - tw: fs -= 1
	UI.text(ci, Vector2(right, pill.position.y + 26), big, fs, fg, 2, UI.black)
	if stop_shown():
		var sw := stop_width(); var r := Rect2(pill.position.x - sw - 14.0, pill.position.y + 4, sw, 48)
		UI.plate(ci, r, UI.PLUM, {"r": 16, "lip": 6.0, "ink": 4.0, "wonk": 1.5, "seed": 13, "shine": false, "inset": UI.RED, "inset_gap": 4.0})
		UI.rich(ci, Vector2(r.position.x + 17, r.position.y + 21), stop_text(), MIN_TEXT, UI.CREAM)
	if s.level < int(od.min_level) or s.dead: return
	# Overdrive: the bolt charges while it cools down, and a strip runs out while it lasts.
	if on and txt == "OVERDRIVE": UI.bar(ci, Rect2(pill.position + Vector2(72, 40), Vector2(tw - 4, 5)), s.overdrive / float(od.duration), UI.GOLD)
	elif txt == "SIREN":
		var f := clampf(1.0 - s.overdrive_cd / float(od.cooldown), 0.0, 1.0); var c := pill.position + Vector2(92 + tw, 26)
		if big.length() > 4: return
		UI.circle(ci, c, 19, UI.INK); UI.circle(ci, c, 16, UI.PLUM_2)
		if f < 1.0: UI.band(ci, c, 13, 5, -PI / 2, -PI / 2 + TAU * f, UI.GOLD)
		Glyphs.draw(ci, "bolt", c, 22 if f < 1.0 else 34 + sin(clock * 4.0) * 2.0, UI.GOLD if f >= 1.0 else UI.MUTE, 3)

## In the base or outside: three rules hang on it, so it is always written down.
func _chip(ci: RID, r: Rect2, s: SirenController) -> void:
	var more := roundi(SirenController.DANGER * 100.0 * s.danger); var loud := not s.relaxed and not s.dead and s.volume > 0
	var t := "IN BASE"; var hot := UI.GREEN; var g := "house"; var n: int = Game.hud.front.inside if Game.hud else 0
	if outside:
		g = "warn"; hot = UI.GOLD.lerp(UI.RED.lightened(0.15), s.danger)
		t = "OUTSIDE  +%d%%" % more if loud and more > 0 else ("OUTSIDE: sleepers wake" if s.relaxed else "OUTSIDE")
	elif s.cut and n > 0: t = "%s left in the base" % UI.commas(n); g = "warn"; hot = UI.GOLD
	# The Siren counts the boldest of the crew, and that need not be you.
	elif loud and more > 0: t = "FRIEND OUTSIDE  +%d%%" % more; hot = UI.GOLD
	var p := 0.5 + 0.5 * sin(clock * (3.0 + 6.0 * s.danger)) if outside else 0.0
	UI.plate(ci, r, UI.PLUM, {"r": 15, "lip": 5.0, "ink": 4.0, "wonk": 1.0, "seed": 12, "inset": hot.lerp(UI.PLUM_3, 0.4 * p), "inset_gap": 4.0, "shine": false})
	Glyphs.draw(ci, g, r.position + Vector2(30, 18), 30, hot, 3)
	# Paid for the danger: a dial in the red zone, and kills by hand out there. The tag shows both together.
	var pay := (1.0 + (SirenController.RED_PAY if s.in_red() else 0.0)) * (Objectives.danger_pay(Net.my_id()) if loud else 1.0) - 1.0
	var fs := MIN_TEXT
	while fs > 20 and UI.width(UI.steady(t), fs, UI.black) > r.size.x - (70.0 if pay < 0.05 else 186.0): fs -= 1
	UI.text(ci, r.position + Vector2(54, 19), t, fs, UI.CREAM if not outside else hot.lightened(0.25), 0, UI.black)
	if pay >= 0.05:
		var tag := Rect2(size.x - 118, 200, 106, 34)
		UI.plate(ci, tag, UI.GOLD, {"r": 10, "lip": 4.0, "ink": 4.0, "wonk": 1.5, "seed": 23, "shine": false, "shadow": false})
		Glyphs.draw(ci, "usd", Vector2(tag.position.x + 19, tag.get_center().y - 2), 27, UI.GOLD_2, 3)
		UI.text(ci, tag.get_center() + Vector2(12, -2), "+%d%%" % roundi(pay * 100.0), 22, UI.INK, 1, UI.black)
