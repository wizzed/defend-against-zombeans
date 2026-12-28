class_name HudCounter extends HudPart
## Kill counter: rolling numbers straight on the picture, a thin rail and kills per second. No plate, so it hides nothing.
const CELL := Vector2(28, 46)
const DRUM_AT := Vector2(62, 4)
## Digits that are not there yet: the number starts at its first one.
var _skip := 0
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
		_x.append(x); x += CELL.x
		if (_n - i - 1) % 3 == 0 and i < _n - 1: x += 12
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
	_step = st; _cheer = maxf(0.0, _cheer - dt * (0.5 if _cheer_big else 1.1))
	_kick = UI.spring(_kick, 0.0, dt, 300, 14)
	_kps = lerpf(_kps, GameState.kps, 1.0 - exp(-dt * 4.0))
	var skip := maxi(0, _n - str(int(shown)).length())
	if skip != _skip: _skip = skip; queue_redraw(); _win.queue_redraw()
	var look := Vector2(shown, snappedf(_held.x, 0.02))
	if _win.get_meta("v", Vector2(-1, 0)) != look: _win.set_meta("v", look); _win.queue_redraw()
	if _cheer > 0.0 or _cheered: _cheered = _cheer > 0.0; _over.queue_redraw()
	sig([snappedf(shown / GameState.goal, 0.0005), roundi(_kps * (10 if _kps < 10 else 1)), roundi(_kick.x * 30), GameState.goal, roundi(_cheer * 40.0), snappedf(Game.hud.show_.k("track"), 0.01), Game.hud.auto.eta, Game.hype != null and Game.hype.step >= 3, snappedf(_held.x, 0.02), ask() + left() if held else "", roundi(sin(clock * 4.0) * 6.0) if held else 0])

func _draw() -> void:
	var ci := get_canvas_item(); var w := DRUM_AT.x + _win.size.x + 170
	if hold() < 0.5: Glyphs.draw(ci, "zed", Vector2(30, 28 - _kick.x * 3.0), 50, UI.tier_color(0), 4, _kick.x * 0.12 - 0.08)
	else: Glyphs.draw(ci, "horns", Vector2(30, 27 - _kick.x * 3.0), 54 + sin(clock * 4.0) * 2.5, _held_col, 4, _kick.x * 0.12)
	for i in range(_skip, _n - 1):
		if (_n - i - 1) % 3 == 0: UI.text(ci, DRUM_AT + Vector2(_x[i] - _x[_skip] + CELL.x - 1.0, CELL.y * 0.5), ",", 38, ink_now(), 0, UI.black, 5)
	UI.text(ci, DRUM_AT + Vector2(_win.size.x - _x[_skip] + 10, CELL.y * 0.5 + 6), "/ " + UI.commas(GameState.goal), 22, UI.CREAM, 0, UI.black, 4)
	if hold() > 0.02: _draw_hold(ci, w)
	# The road to the end, once there is something on it.
	var tr := Game.hud.show_.k("track")
	if tr < 0.02: return
	if tr != 1.0: UI.tilt(ci, Transform2D(0.0, Vector2(tr, tr), 0.0, Vector2(w * 0.5, 62.0) * (1.0 - tr)))
	_draw_road(ci, w); UI.tilt(ci)

func _draw_road(ci: RID, w: float) -> void:
	var rail := Rect2(10, 62, w - 20, 9)
	UI.thin(ci, rail, along(shown), UI.GOLD)
	for m in HudMessages.miles():
		var mx := rail.position.x + rail.size.x * along(m)
		if m > shown: UI.circle(ci, Vector2(mx, rail.get_center().y), 3.0, UI.CREAM_3)
	for i in GameState.boss_count():
		var done := shown >= GameState.boss_at(i)
		var p := Vector2(rail.position.x + rail.size.x * (i + 1.0) / (GameState.boss_count() + 1.0), rail.get_center().y)
		Glyphs.draw(ci, "check" if done else "horns", p + Vector2(0, -1), 17 if done else 23, UI.GREEN if done else UI.RED, 3.5)
	Glyphs.draw(ci, "crown", Vector2(rail.end.x - 4, rail.get_center().y - 3), 30, UI.GOLD, 4)
	if hold() > 0.02: return
	# Kills per second: grows and warms with the pace.
	var heat := clampf(_kps / 600.0, 0, 1); var size := int(26 + clampf(log(maxf(1.0, _kps / 60.0)) / log(30.0), 0, 1) * 10)
	var col := UI.CREAM.lerp(UI.GOLD, minf(1, heat * 2.0)) if heat < 0.5 else UI.GOLD.lerp(UI.RED.lightened(0.15), heat * 2.0 - 1.0)
	var t := "%.1f" % _kps if _kps < 10.0 else UI.commas(roundi(_kps))
	var tw := UI.text(ci, Vector2(12, 98 + (size - 26) * 0.2), t, size, col, 0, UI.black, 6)
	var edge := 20.0 + tw + UI.text(ci, Vector2(20 + tw, 100 + (size - 26) * 0.4), "kills/s", 22, UI.CREAM, 0, null, 5)
	# Measured with the widest digits, so the words do not change with every kill.
	var room := w - 12.0 - APART - edge - UI.width(UI.steady(t), size, UI.black) + UI.width(t, size, UI.black)
	# How long at this pace, gold while your own shooting makes it shorter. Early on there is no telling: then the next number
	# worth a banner, so there is always one within reach.
	var eta := Game.hud.auto.eta; var next := UI.commas(HudMessages.next_mile())
	var row := fit(sayings(eta) if eta != "" else PackedStringArray(["Next: " + next, next]), room)
	gap = w - 12.0 - UI.width(row[0], row[1], UI.black) - edge
	UI.text(ci, Vector2(w - 12, 100), row[0], row[1], UI.GOLD if eta != "" and Game.hype and Game.hype.step >= 3 else UI.CREAM, 2, UI.black, 5)

## Free space between the pace and the words on its right, at least and as last drawn.
const APART := 14.0
var gap := INF
## The estimate in fewer and fewer words: "Five million in 58 min, 52 min if you shoot", "58 min, 52 min if you shoot", "58 min left".
static func sayings(eta: String) -> PackedStringArray:
	var at := eta.find(" in "); if at < 0: return [eta]
	var time := eta.substr(at + 4); return [eta, time, time.get_slice(",", 0) + " left", time.get_slice(",", 0)]
## The longest of them that fits, and its size. Nothing if not even the shortest does.
static func fit(all: PackedStringArray, room: float) -> Array:
	for t in all:
		for z in range(22, 17, -1): if UI.width(UI.steady(t), z, UI.black) <= room: return [t, z]
	return ["", 18]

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
	var k := clampf(_held.x, 0.0, 1.15); var r := Rect2(10, 82, w - 20, 42)
	Glyphs.draw(ci, "lock", DRUM_AT + Vector2(_win.size.x + 150, 22), 32 * k, _held_col, 4, _kick.x * 0.2)
	UI.tilt(ci, Transform2D(0.0, Vector2(k, k), 0.0, Vector2(r.get_center().x, r.position.y) * (1.0 - k)))
	UI.soft(ci, r, UI.PLUM, {"r": 14, "lip": 6.0, "ink": 4.0, "wonk": 1.5, "seed": 21, "shine": false, "inset": _held_col, "inset_gap": 4.0})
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

func ink_now() -> Color: return UI.CREAM.lerp(_held_col, hold())
func _draw_digits() -> void:
	var ci := _win.get_canvas_item(); var lead := true
	for i in _n:
		var k := _n - 1 - i; var unit := pow(10.0, k); var v := shown / unit
		var base := floorf(v); var f := v - base
		var roll := f if k == 0 else maxf(0.0, (f - (1.0 - 1.0 / unit)) * unit)
		var d := int(base) % 10
		if base > 0 or k == 0: lead = false
		var ink := ink_now(); var col := ink
		if i < _skip or lead: continue
		for j in 2:
			var y := CELL.y * 0.5 + (j - roll) * CELL.y
			if j == 1 and roll <= 0.001: break
			UI.text(ci, Vector2(_x[i] - _x[_skip] + CELL.x * 0.5, y), str((d + j) % 10), 42, col, 1, UI.black, 5)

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
