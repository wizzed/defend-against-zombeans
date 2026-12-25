class_name HudStatus extends HudPart
## Top right, top to bottom: run clock, Town Hall health (the one bar that loses the run) and the Siren pill with its key.
## Beside the pill: what that key is good for while the Siren rests, and how to stop it while it calls.
## Clock and hall come with the first horn, see HudShow; until then the pill stands at the top.
const H := 200.0
## Seconds the pill says CAN'T RELAX after the dial refused to go to zero.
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
	clock += dt; _jam_t -= dt; _stop_t -= dt; _pound = maxf(0.0, _pound - dt * 3.0)
	var p := Game.player; var s := Game.siren
	if p and p.is_inside_tree() and Game.build:
		var d := Game.build.border_distance(p.global_position); var was := outside
		outside = d > (0.0 if outside else 0.6)
		if was != outside: crossed.emit(outside)
	if s and s.volume > 0 and not s.dead and Game.hud and (Game.hud.front.inside > 0 or s._hall_hurt < 1.0 or _jam_t > 0.0) and not (Game.auto and Game.auto.running()): _stop_t = 2.5
	paint(dt, 20.0)

## Is the way out on screen? The toasts keep clear of it.
func stop_shown() -> bool: return _stop_t > 0.0 and not outside and Game.siren != null and Game.siren.volume > 0 and not Game.siren.dead
## On a controller the Siren button does it, held down.
static func stop_text() -> String: return "Hold [siren_console] to stop it" if Pad.active else "[siren_cut] Emergency stop"
## The words beside the pill, "" for none.
func side_text() -> String:
	var s := Game.siren; var p := Game.player
	if s == null or s.dead or not GameState.active(): return ""
	if stop_shown(): return stop_text()
	# There is no stop for somebody out there.
	if s.volume > 0 and outside and not GameState.waiting(): return ""
	if s.volume > 0 and not GameState.waiting(): return "Hold [siren_console] Stop" if Pad.active else "[siren_cut] Stop"
	if Game.bosses and Game.bosses.fighting(): return ""
	# Too far out nobody hears the key.
	if outside and p and not p.has_remote() or not Guide.may_dial(): return ""
	return "" if key() == "" else "Ring for the boss" if GameState.waiting() else "Ring the Siren"
func side_width() -> float: return UI.rich(RID(), Vector2.ZERO, side_text(), MIN_TEXT, Color.TRANSPARENT) + 34.0
## The key of the console. A pad turns the shelves with that button while building.
static func key() -> String: return "" if Pad.active and Game.player and Game.player.build_mode else Settings.key_text("siren_console")
## Where pill and side plate are now, in our own units.
func pill_rect() -> Rect2:
	var u := Game.hud.show_; return Rect2(size.x - 330.0, 134.0 - 84.0 * (1.0 - u.k("clock")) - 50.0 * (1.0 - u.k("hall")), 330, 58)
func side_rect() -> Rect2: var r := pill_rect(); var w := side_width(); return Rect2(r.position.x - w - (34.0 if key() != "" else 14.0), r.position.y + 4.0, w, 48)

func _draw() -> void:
	var ci := get_canvas_item(); var w := size.x; var x := w - 330.0
	if Game.hud == null: return
	var u := Game.hud.show_; var c0 := u.k("clock"); var h0 := u.k("hall"); x += (1.0 - c0) * 420.0; w += (1.0 - c0) * 420.0
	UI.plate(ci, Rect2(x, 0, 330, 66), UI.PLUM, {"r": 22, "inset": UI.PLUM_3, "inset_gap": 6.0, "wonk": 3.0, "seed": 4, "shine": false})
	Glyphs.draw(ci, "clock", Vector2(x + 40, 30), 42, UI.GOLD, 4)
	var t := GameState.clock(GameState.run_time); var tenth := "." + t.get_slice(".", 1)
	UI.text(ci, Vector2(w - 24 - UI.width(tenth, 28, UI.black), 30), t.get_slice(".", 0), 44, UI.CREAM, 2, UI.black)
	UI.text(ci, Vector2(w - 22, 35), tenth, 28, UI.MUTE, 2, UI.black)
	var s := Game.siren
	if Game.hud.quiet > 0.5: return
	if h0 > 0.02: _hall(ci, Rect2(size.x - 294.0 + (1.0 - h0) * 420.0, 84.0 - 84.0 * (1.0 - c0), 288, 32))
	if s: _pill(ci, pill_rect(), s)

## Town Hall: big, always in the same place, shaking when it is hit and beating when it is low.
var _pound := 0.0
## A blow on the hall, 0.4 to 1: the bar jumps.
func pound(k: float) -> void: _pound = maxf(_pound, k)
func _hall(ci: RID, bar: Rect2) -> void:
	if Game.hud == null: return
	var f := Game.hud.front; var h := f._hall_b(); var low := f._hall < 0.3
	bar.position += Vector2(sin(clock * 60.0) * (f._hurt * 8.0 + _pound * 9.0), -_pound * _pound * 7.0); bar = bar.grow(_pound * 5.0)
	if _pound > 0.0: UI.rr(ci, bar.grow(7.0 + 6.0 * _pound), 20, Color(UI.RED, 0.7 * _pound))
	UI.bar(ci, bar, f._hall, UI.GREEN if f._hall > 0.6 else (UI.GOLD if not low else UI.RED), f._ghost, UI.CREAM)
	Glyphs.draw(ci, "house", bar.position + Vector2(-12, 14), 54 + f._hurt * 14.0 + (absf(sin(clock * 5.0)) * 9.0 if low else 0.0), UI.RED, 5, -0.06)
	UI.text(ci, bar.get_center() + Vector2(10, 0), "Town Hall  %d%%" % (ceili(h.ratio() * 100.0) if h else 0), MIN_TEXT, UI.CREAM, 1, UI.black, 5)

## The count stands still until somebody rings: rings of light run out from the pill.
func _call(ci: RID, pill: Rect2) -> void:
	for i in 3:
		var f := fposmod(clock * 0.7 + i / 3.0, 1.0)
		UI.rr(ci, pill.grow(4.0 + f * 26.0), 30 + int(f * 20.0), Color(UI.GOLD, (1.0 - f) * 0.45))

## RELAX, SIREN, OVERDRIVE or STOPPING: what the Siren does. CAN'T RELAX only right after the dial refused.
func _pill(ci: RID, pill: Rect2, s: SirenController) -> void:
	var face := UI.GREEN; var txt := "RELAX"; var big := "0%"; var g := "horn_off"; var zeds := false
	var od: Dictionary = DB.siren.overdrive; var on := s.overdrive > 0.0 and not s.dead; var n := Game.horde.alive_count if Game.horde else 0
	if s.dead: face = UI.PLUM_3; txt = "KAPUT"; big = ""
	elif GameState.waiting() and not (Game.bosses and Game.bosses.fighting()): face = UI.GOLD.lerp(UI.CREAM, 0.35 + 0.35 * sin(clock * 6.0)); txt = "BOSS"; big = "READY"; g = "horns"; _call(ci, pill)
	elif s.volume > 0:
		face = UI.RED.lerp(UI.RED.lightened(0.28), 0.5 + 0.5 * sin(clock * (4.0 + s.effective() * 0.012))); txt = "SIREN"; big = "%d%%" % roundi(s.effective()); g = "horn"
		if _jam_t > 0.0: txt = "CAN'T RELAX"; g = "warn"
		elif Game.horde and Game.horde.rage > 0.0: txt = "RAGE +%d%%" % roundi(Game.horde.rage * 100.0); g = "horns"
		elif on: face = Color("e8661a"); txt = "OVERDRIVE"; g = "bolt"
	elif not s.relaxed: face = UI.GOLD; txt = "STOPPING"; big = UI.commas(n); g = "warn"; zeds = true
	elif n > 0: big = "%s asleep" % UI.commas(n)
	var amp := sin(clock * 9.0) * 1.5 if g != "horn_off" else 0.0
	UI.plate(ci, pill.grow(amp * 0.5), face, {"r": 28, "wonk": 1.0, "seed": 9, "lip": 7.0})
	var fg := UI.on(face) if face in [UI.GREEN, UI.GOLD, UI.PLUM_3] else UI.INK if big == "READY" else UI.CREAM
	Glyphs.draw(ci, g, pill.position + Vector2(54, 26), 46, (UI.RED if face == UI.GOLD else UI.GOLD) if g in ["bolt", "warn"] else UI.RED if big == "READY" else UI.CREAM, 4, amp * 0.05)
	UI.keycap(ci, pill.position + Vector2(4, 27), key(), 44, 1)
	var tw := UI.text(ci, pill.position + Vector2(84, 26 if not on else 21), txt, 23 if on or txt.length() > 9 else 28, fg, 0, UI.black)
	# How many are still on their way, or how many sleep out there.
	var right := pill.end.x - 22.0
	if zeds: Glyphs.draw(ci, "zed", Vector2(right - 12, pill.position.y + 25), 40, UI.tier_color(0), 4); right -= 38.0
	var fs := 38 if big.length() < 5 else 32
	while fs > MIN_TEXT - 2 and UI.width(UI.steady(big), fs, UI.black) > right - pill.position.x - 94.0 - tw: fs -= 1
	UI.text(ci, Vector2(right, pill.position.y + 26), big, fs, fg, 2, UI.black)
	var side := side_text()
	if side != "":
		var r := side_rect()
		var ask := GameState.waiting() and not stop_shown()
		if ask: r.position.x -= 5.0 + 5.0 * sin(clock * 6.0)
		UI.plate(ci, r, UI.RED if ask else UI.PLUM, {"r": 16, "lip": 6.0, "ink": 4.0, "wonk": 1.5, "seed": 13, "shine": false, "inset": UI.GOLD if ask else UI.RED if stop_shown() else UI.GREEN if s.volume == 0 else UI.PLUM_3, "inset_gap": 4.0})
		UI.rich(ci, Vector2(r.position.x + 17, r.position.y + 21), side, MIN_TEXT, UI.CREAM)
	if s.level < int(od.min_level) or s.dead: return
	# Overdrive: the bolt charges while it cools down, and a strip runs out while it lasts.
	if on and txt == "OVERDRIVE": UI.bar(ci, Rect2(pill.position + Vector2(86, 40), Vector2(tw - 4, 5)), s.overdrive / float(od.duration), UI.GOLD)
	elif txt == "SIREN":
		var f := clampf(1.0 - s.overdrive_cd / float(od.cooldown), 0.0, 1.0); var c := pill.position + Vector2(106 + tw, 26)
		if big.length() > 4: return
		UI.circle(ci, c, 19, UI.INK); UI.circle(ci, c, 16, UI.PLUM_2)
		if f < 1.0: UI.band(ci, c, 13, 5, -PI / 2, -PI / 2 + TAU * f, UI.GOLD)
		Glyphs.draw(ci, "bolt", c, 22 if f < 1.0 else 34 + sin(clock * 4.0) * 2.0, UI.GOLD if f >= 1.0 else UI.MUTE, 3)
