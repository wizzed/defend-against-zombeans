class_name HudCounter extends HudPart
## Kill counter as a mechanical tally: enamel plate, rolling number drums, progress rail and kills per second.
const CELL := Vector2(41, 60)
const DRUM_AT := Vector2(92, 17)
var shown := 0.0
var _n := 7
var _win: Control; var _over: Control
var _kick := Vector2.ZERO
var _kps := 0.0
var _away := Vector2.ZERO
var _last_kills := 0
var _x: Array[float] = []
## A cheer when the drums roll over: 1 for every hundredth of the goal (10,000), 2 for every tenth (100,000). Fades to 0.
var _cheer := 0.0; var _cheer_big := false; var _cheered := false; var _step := -1
## The count is held for a boss: 0 free, 1 held. The drums go dark, the number takes the colour of the boss, and the row below
## says what to do instead of how fast it goes.
var _held := Vector2.ZERO; var _held_col := UI.RED

func _ready() -> void:
	_win = Control.new(); _win.clip_contents = true; _win.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_win); _win.draw.connect(_draw_digits)
	_over = Control.new(); _over.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_over); _over.draw.connect(_draw_glass)
	rotation_degrees = -1.2; pivot_offset = Vector2.ZERO
	shown = GameState.kills
	_layout()

func _layout() -> void:
	_n = str(GameState.goal).length(); _x.clear()
	var x := 0.0
	for i in _n:
		_x.append(x); x += CELL.x + 3
		if (_n - i - 1) % 3 == 0 and i < _n - 1: x += 13
	_win.position = DRUM_AT; _win.size = Vector2(x, CELL.y); _over.position = DRUM_AT; _over.size = _win.size
	queue_redraw()

func _process(dt: float) -> void:
	clock += dt
	# The tally is done once The Colossus walks: make room for its health bar.
	_away = UI.spring(_away, 1.0 if GameState.phase == GameState.Phase.BOSS else 0.0, dt, 120, 20)
	position.y = 26.0 - _away.x * 240.0
	if str(GameState.goal).length() != _n: _layout()
	var k := GameState.kills
	var held := GameState.full()
	if held and _held.x < 0.05: _held_col = BossOmen.color_now(); _kick.y += 5.0
	_held = UI.spring(_held, float(held), dt, 170, 17) if absf(_held.x - float(held)) + absf(_held.y) > 0.002 else Vector2(float(held), 0.0)
	if k < shown - 5: shown = k
	var d := k - shown
	shown = k if absf(d) < 0.02 else shown + d * (1.0 - exp(-dt * 9.0))
	if d < 1.0 and d > 0.0: shown = minf(k, shown + dt * 5.0)
	if k > _last_kills: _kick.y += minf(4.0, (k - _last_kills) * 0.4); _last_kills = k
	@warning_ignore("integer_division")
	var st := int(shown) / maxi(1, GameState.goal / 100)
	# A loaded run, a late join or a fresh one jumps by more than a step or two: no cheer for that.
	if st > _step and _step >= 0 and st - _step < 4 and st < 100:
		_cheer_big = st / 10 > _step / 10; _cheer = 1.0; _kick.y += 5.0 if _cheer_big else 2.5
		if _cheer_big: Audio.play(&"milestone", -8.0)
	_step = st; _cheer = maxf(0.0, _cheer - dt * (0.5 if _cheer_big else 1.1))
	_kick = UI.spring(_kick, 0.0, dt, 300, 14)
	_kps = lerpf(_kps, GameState.kps, 1.0 - exp(-dt * 4.0))
	var look := Vector2(shown, snappedf(_held.x, 0.02))
	if _win.get_meta("v", Vector2(-1, 0)) != look: _win.set_meta("v", look); _win.queue_redraw()
	if _cheer > 0.0 or _cheered: _cheered = _cheer > 0.0; _over.queue_redraw()
	sig([snappedf(shown / GameState.goal, 0.0005), roundi(_kps * (10 if _kps < 10 else 1)), roundi(_kick.x * 30), GameState.goal, roundi(_cheer * 40.0), snappedf(Game.hud.show_.k("track"), 0.01), Game.hud.auto.eta, Game.hype != null and Game.hype.step >= 3, snappedf(_held.x, 0.02), ask() + left() if held else "", roundi(sin(clock * 4.0) * 6.0) if held else 0])

func _draw() -> void:
	var ci := get_canvas_item(); var w := DRUM_AT.x + _win.size.x + 196
	UI.plate(ci, Rect2(0, 0, w, 106), UI.PLUM, {"r": 24, "inset": UI.PLUM_3.lerp(UI.GOLD, minf(1.0, _cheer * 1.6)).lerp(_held_col, hold()), "inset_gap": 6.0, "wonk": 3.0, "seed": 11, "shine": false})
	if hold() < 0.5: Glyphs.draw(ci, "zed", Vector2(48, 48 - _kick.x * 3.0), 70, UI.tier_color(0), 5, _kick.x * 0.12 - 0.08)
	else: Glyphs.draw(ci, "horns", Vector2(48, 46 - _kick.x * 3.0), 74 + sin(clock * 4.0) * 2.5, _held_col, 5, _kick.x * 0.12)
	for i in _n:
		var r := Rect2(DRUM_AT + Vector2(_x[i], 0), CELL)
		UI.rr(ci, r.grow(4), 10, UI.INK)
		UI.rr(ci, r, 7, UI.CREAM.lerp(UI.PLUM_2, hold()))
		if (_n - i - 1) % 3 == 0 and i < _n - 1: UI.text(ci, r.position + Vector2(CELL.x + 3.5, CELL.y - 15), ",", 44, UI.CREAM, 0, UI.black)
	UI.text(ci, DRUM_AT + Vector2(_win.size.x + 14, 20), "of", 22, UI.MUTE)
	UI.text(ci, DRUM_AT + Vector2(_win.size.x + 14, 46), UI.commas(GameState.goal), 28, UI.CREAM, 0, UI.black)
	if hold() > 0.02: _draw_hold(ci, w)
	# The road to the end, once there is something on it.
	var tr := Game.hud.show_.k("track")
	if tr < 0.02: return
	if tr != 1.0: UI.tilt(ci, Transform2D(0.0, Vector2(tr, tr), 0.0, Vector2(w * 0.5, 112.0) * (1.0 - tr)))
	_draw_road(ci, w); UI.tilt(ci)

func _draw_road(ci: RID, w: float) -> void:
	var rail := Rect2(10, 118, w - 20, 20)
	UI.bar(ci, rail, along(shown), UI.GOLD)
	for m in HudMessages.miles():
		var mx := rail.position.x + rail.size.x * along(m)
		if m > shown: UI.circle(ci, Vector2(mx, rail.get_center().y), 3.0, UI.CREAM_3)
	for i in GameState.boss_count():
		var done := shown >= GameState.boss_at(i)
		var p := Vector2(rail.position.x + rail.size.x * (i + 1.0) / (GameState.boss_count() + 1.0), rail.get_center().y)
		Glyphs.draw(ci, "check" if done else "horns", p + Vector2(0, -1), 20 if done else 27, UI.GREEN if done else UI.RED, 3.5)
	Glyphs.draw(ci, "crown", Vector2(rail.end.x - 4, rail.get_center().y - 3), 38, UI.GOLD, 4.5)
	if hold() > 0.02: return
	# Kills per second: grows and warms with the pace.
	var heat := clampf(_kps / 600.0, 0, 1); var size := int(30 + clampf(log(maxf(1.0, _kps / 60.0)) / log(30.0), 0, 1) * 16)
	var col := UI.CREAM.lerp(UI.GOLD, minf(1, heat * 2.0)) if heat < 0.5 else UI.GOLD.lerp(UI.RED.lightened(0.15), heat * 2.0 - 1.0)
	var t := "%.1f" % _kps if _kps < 10.0 else UI.commas(roundi(_kps))
	var tw := UI.text(ci, Vector2(16, 168 + (size - 30) * 0.2), t, size, col, 0, UI.black, 6)
	tw = 24 + tw + UI.text(ci, Vector2(24 + tw, 171 + (size - 30) * 0.45), "kills/s", 24, UI.CREAM, 0, null, 5)
	# How long at this pace. Gold while your own shooting makes it shorter.
	var eta := Game.hud.auto.eta; var es := 25
	if eta == "":
		# Early on: the next number worth a banner, so there is always one within reach.
		UI.text(ci, Vector2(w - 12, 171), "Next: %s" % UI.commas(HudMessages.next_mile()), MIN_TEXT, UI.CREAM, 2, UI.black, 5)
		return
	while es > 18 and UI.width(UI.steady(eta), es, UI.black) > w - 30.0 - tw + UI.width(t, size, UI.black) - UI.width(UI.steady(t), size, UI.black): es -= 1
	UI.text(ci, Vector2(w - 12, 171), eta, es, UI.GOLD if Game.hype and Game.hype.step >= 3 else UI.CREAM, 2, UI.black, 5)

func hold() -> float: return clampf(_held.x, 0.0, 1.0)
## Until the boss comes by itself: "2:41".
static func left() -> String:
	var t := ceili(Game.bosses.wait_t) if Game.bosses else 0; @warning_ignore("integer_division") return "%d:%02d" % [t / 60, t % 60]
## The only words at boss time: "Arriving in 3 minutes", and seconds in the last one.
static func soon() -> String:
	var t := ceili(Game.bosses.wait_t) if Game.bosses else 0; var n := t if t < 60 else ceili(t / 60.0)
	return "Arriving in %d %s%s" % [n, "second" if t < 60 else "minute", "" if n == 1 else "s"]
func ask() -> String: return soon() if GameState.waiting() else "Beat the boss"
## A lock on the drums, and one row in place of the pace. Kills do not count now, so no number moves here at all.
func _draw_hold(ci: RID, w: float) -> void:
	var k := clampf(_held.x, 0.0, 1.15); var r := Rect2(10, 148, w - 20, 46)
	Glyphs.draw(ci, "lock", DRUM_AT + Vector2(_win.size.x + 66, 16), 38 * k, _held_col, 4, _kick.x * 0.2)
	UI.tilt(ci, Transform2D(0.0, Vector2(k, k), 0.0, Vector2(r.get_center().x, r.position.y) * (1.0 - k)))
	UI.plate(ci, r, UI.PLUM, {"r": 16, "lip": 6.0, "ink": 4.0, "wonk": 1.5, "seed": 21, "shine": false, "inset": _held_col, "inset_gap": 4.0})
	var clocked := GameState.waiting() and Game.bosses != null
	if clocked:
		# Its patience: how long, and a bar that runs empty, red and beating at the end.
		var hurry := Game.bosses.wait_t < 30.0; var col := UI.RED.lerp(UI.CREAM, 0.5 + 0.5 * sin(clock * 9.0)) if hurry else _held_col
		UI.text(ci, Vector2(r.get_center().x, r.position.y + 16), soon(), MIN_TEXT + 2, col if hurry else UI.CREAM, 1, UI.black)
		UI.bar(ci, Rect2(r.position.x + 20, r.end.y - 11, r.size.x - 40, 4), Game.bosses.wait_t / BossManager.PATIENCE, col); UI.tilt(ci); return
	var tw := UI.rich(ci, Vector2(r.position.x + 18, r.position.y + 20), ask(), MIN_TEXT, UI.CREAM); var why := "Kills don't count"
	# Short games have a short plate.
	if tw + UI.width(why, MIN_TEXT, UI.black) > r.size.x - 56.0: why = "On hold"
	if tw + UI.width(why, MIN_TEXT, UI.black) < r.size.x - 56.0: UI.text(ci, Vector2(r.end.x - 18, r.position.y + 20), why, MIN_TEXT, _held_col, 2, UI.black)
	UI.tilt(ci)

func _draw_digits() -> void:
	var ci := _win.get_canvas_item(); var lead := true
	for i in _n:
		var k := _n - 1 - i; var unit := pow(10.0, k); var v := shown / unit
		var base := floorf(v); var f := v - base
		var roll := f if k == 0 else maxf(0.0, (f - (1.0 - 1.0 / unit)) * unit)
		var d := int(base) % 10
		if base > 0 or k == 0: lead = false
		var ink := UI.INK.lerp(_held_col, hold()); var col := ink if not lead else Color(UI.CREAM_3, 0.8 - 0.55 * hold())
		for j in 2:
			var y := CELL.y * 0.5 + (j - roll) * CELL.y
			if j == 1 and roll <= 0.001: break
			UI.text(ci, Vector2(_x[i] + CELL.x * 0.5, y), str((d + j) % 10), 52, col if j == 0 or not lead else ink, 1, UI.black)

## The rail is a road with a boss at every bend, not a ruler: equal stretches between the marks, so some part of it always moves.
static func along(k: float) -> float:
	var n := GameState.boss_count() + 1; var lo := 0.0
	for i in n:
		var hi := float(GameState.boss_at(i) if i < n - 1 else GameState.goal)
		if k < hi: return (i + clampf((k - lo) / maxf(1.0, hi - lo), 0.0, 1.0)) / n
		lo = hi
	return 1.0

func _draw_glass() -> void:
	var ci := _over.get_canvas_item()
	if _cheer > 0.0:
		# Stars fly off the drums.
		for i in 12 if _cheer_big else 5:
			var a := -PI + (i + 0.5) * PI / (12.0 if _cheer_big else 5.0); var far := (1.0 - _cheer * _cheer) * (110.0 if _cheer_big else 50.0)
			Glyphs.draw(ci, "star", _over.size * 0.5 + Vector2(cos(a) * _over.size.x * 0.5, 20.0) + Vector2.from_angle(a) * far, (40.0 if _cheer_big else 26.0) * minf(1.0, _cheer * 1.5), UI.GOLD, 3.0, clock * 3.0 + i)
	for i in _n:
		var r := Rect2(_x[i], 0, CELL.x, CELL.y)
		UI.rr(ci, Rect2(r.position, Vector2(r.size.x, 9)), 4, Color(0.1, 0.05, 0.08, 0.28))
		UI.rr(ci, Rect2(r.position + Vector2(0, r.size.y - 9), Vector2(r.size.x, 9)), 4, Color(0.1, 0.05, 0.08, 0.28))
