class_name HudMessages extends HudPart
## Toasts, milestone banners, boss bars and the downed overlay: everything that announces.
const MILES: Array[int] = [1000, 10_000, 50_000, 100_000, 250_000, 500_000, 750_000, 900_000]
var _toasts: Array[Dictionary] = []
var _banner := {}
var _queue: Array[Dictionary] = []
var _next := 0
var _call := {}
## How much each banner matters. Unlisted ones are news (2); round kill numbers are the least.
const PRI := {"VILLAGE SAVED": 10, "THE COLOSSUS": 9, "OVERLOAD": 9, "ARMOR OFF": 9, "ENRAGED": 9, "GROUND LOST": 5, "PUSHED FORWARD": 4, "MORE GROUND": 4, "THE CANYON IS OURS": 4}
## From here up a banner cuts in on whatever is showing.
const TOP := 9
## News nobody had time for after this many seconds is dropped.
const STALE := 7.0
## Low enough to clear the tally on the left.
const BANNER_Y := 238.0
var _was_busy := false
var _boss_ghost := {}
var _boss_in := Vector2.ZERO
var _down := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	while _next < MILES.size() and GameState.kills >= MILES[_next]: _next += 1

func toast(t: String, col: Color) -> void:
	for x in _toasts:
		if x.text == t: x.n += 1; x.t = minf(x.t, 0.25); return
	_toasts.append({"text": t, "col": col, "t": 0.0, "n": 1, "s": Vector2.ZERO})
	if _toasts.size() > 4: _toasts.remove_at(0)

## Big ribbon in the upper middle, most important first. pri -1 looks the headline up in PRI.
## sound plays when it appears; &"" for moments that already have their own.
func banner(head: String, sub := "", col := UI.GOLD, glyph := "", pri := -1, sound := &"milestone") -> void:
	if pri < 0: pri = PRI.get(head, 2)
	var b := {"head": head, "sub": sub, "col": col, "g": glyph, "t": 0.0, "pri": pri, "age": 0.0, "snd": sound}
	for q in _queue:
		if q.head == head: q.merge(b, true); return
	var at := 0
	while at < _queue.size() and _queue[at].pri >= pri: at += 1
	_queue.insert(at, b)
	if pri >= TOP and not _banner.is_empty() and _banner.pri < pri: _banner.t = maxf(_banner.t, 2.85)

## Milestones already passed are not news: a late join or a loaded run starts from here.
func catch_up() -> void:
	while _next < MILES.size() and GameState.kills >= MILES[_next]: _next += 1
	_queue.clear(); _banner = {}; _call = {}

func hush() -> void:
	if not _call.is_empty(): _call.t = maxf(_call.t, 4.0)

## Alarm plate at the top: where the line broke. sides are HudFront sides; none means the Town Hall itself.
func callout(sides: Array[int]) -> void:
	# The boss bar already owns that spot.
	if GameState.phase == GameState.Phase.BOSS: return
	var names := HudFront.side_names(); var t := "TOWN HALL UNDER ATTACK"
	if sides.size() == names.size(): t = "BREACH ALL ALONG THE LINE" if names.size() == 3 else "BREACH ON EVERY SIDE"
	elif not sides.is_empty(): t = "BREACH " + " + ".join(sides.map(func(i: int) -> String: return names[i]))
	_call = {"text": t, "sides": sides, "n": names.size(), "t": 0.0, "s": _call.get("s", Vector2.ZERO)}

func _process(dt: float) -> void:
	clock += dt
	for x in _toasts: x.t += dt; x.s = UI.spring(x.s, 1.0 if x.t < 3.6 else 0.0, dt, 300, 22)
	_toasts = _toasts.filter(func(x: Dictionary) -> bool: return x.t < 4.0)
	while _next < MILES.size() and GameState.kills >= MILES[_next]:
		if MILES[_next] < GameState.goal: banner(UI.commas(MILES[_next]), "zombies down", UI.GOLD, "skull", 1)
		_next += 1
	for q in _queue: q.age += dt
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.pri >= 4 or q.age < STALE)
	if not _call.is_empty():
		_call.t += dt; _call.s = UI.spring(_call.s, 1.0 if _call.t < 4.0 else 0.0, dt, 320, 20)
		if _call.t > 4.4: _call = {}
	if _banner.is_empty() and not _queue.is_empty():
		_banner = _queue.pop_front()
		if _banner.snd != &"": Audio.ui(_banner.snd)
	if not _banner.is_empty():
		_banner.t += dt
		if _banner.t > 3.2: _banner = {}
	_boss_in = UI.spring(_boss_in, 1.0 if not _bosses().is_empty() else 0.0, dt, 160, 18)
	_down = UI.spring(_down, 1.0 if Game.player and Game.player.downed else 0.0, dt, 180, 18)
	# Nothing to announce costs nothing.
	var busy := not _toasts.is_empty() or not _call.is_empty() or not _banner.is_empty() or _boss_in.x > 0.01 or _down.x > 0.02
	if busy or _was_busy: queue_redraw()
	_was_busy = busy

func _bosses() -> Array:
	var out: Array = []
	if Game.horde == null: return out
	for b in Game.horde.bigs:
		if is_instance_valid(b) and not b.dead: out.append(b)
	out.sort_custom(func(a: BigEnemy, b: BigEnemy) -> bool: return a.max_hp > b.max_hp)
	return out

func _draw() -> void:
	var ci := get_canvas_item(); var cx := size.x * 0.5; var y := 26.0
	var bosses := _bosses()
	if not bosses.is_empty(): y = _draw_boss(ci, cx, bosses)
	if not _call.is_empty(): y = _draw_call(ci, cx, y + (12.0 if not bosses.is_empty() else 0.0))
	if not _banner.is_empty(): _draw_banner(ci, Vector2(cx, maxf(BANNER_Y, y + 80.0)))
	# Toasts stack under the boss bar.
	var ty := y + 8.0 if bosses.is_empty() or not _call.is_empty() else y + 12.0
	if not _banner.is_empty(): ty = maxf(BANNER_Y, y + 80.0) + 104.0
	for x in _toasts:
		var s: float = clampf(x.s.x, 0.0, 1.3); var t: String = x.text + ("  \u00d7%d" % x.n if x.n > 1 else "")
		# The gap between the tally and the clock is 600 wide on a 16:9 screen.
		var fs := 26
		while fs > 18 and UI.rich(ci, Vector2.ZERO, t, fs, Color.TRANSPARENT) > 520.0: fs -= 1
		var w := UI.rich(ci, Vector2.ZERO, t, fs, Color.TRANSPARENT) + 74; var a := clampf(s * 1.5, 0, 1)
		if a > 0.3:
			var r := Rect2(cx - w * 0.5, ty - (1.0 - s) * 40.0, w, 56)
			UI.plate(ci, r, UI.PLUM, {"r": 16, "lip": 6.0, "wonk": 2.0, "seed": hash(x.text), "shine": false, "ink": 4.5})
			var c: Color = x.col if x.col != Color.WHITE else UI.CREAM
			UI.rr(ci, Rect2(r.position + Vector2(9, 9), Vector2(10, 32)), 5, c)
			UI.rich(ci, r.position + Vector2(40, 26), t, fs, UI.CREAM)
		ty += 64.0 * minf(1.0, s)
	if _down.x > 0.02: _draw_down(ci)

## A tiny map of the line with the broken parts lit, then the word. Returns where the next thing goes.
func _draw_call(ci: RID, cx: float, y: float) -> float:
	var s: float = clampf(_call.s.x, 0.0, 1.2)
	if s < 0.05: return y
	var n: int = _call.n; var hall: bool = _call.sides.is_empty(); var iw := 60.0 if hall or n == 4 else 108.0
	var w := UI.width(_call.text, 34, UI.black) + iw + 62.0; var r := Rect2(cx - w * 0.5, y - (1.0 - s) * 110.0, w, 66)
	UI.plate(ci, r, UI.RED if _call.t > 1.2 or int(_call.t * 5.0) % 2 == 0 else UI.RED_2, {"r": 18, "lip": 8.0, "wonk": 2.0, "seed": 19, "shine": false})
	var c := r.position + Vector2(22 + iw * 0.5, 29)
	if hall: Glyphs.draw(ci, "house", c, 48, UI.CREAM, 4)
	else:
		for i in n:
			var at: Vector2 = c + (Vector2((i - 1) * 36.0, 0) if n == 3 else [Vector2(0, -17), Vector2(19, 0), Vector2(0, 17), Vector2(-19, 0)][i])
			var sz := Vector2(30, 30) if n == 3 else Vector2(17, 13); var lit: bool = i in _call.sides
			UI.rr(ci, Rect2(at - sz * 0.5, sz).grow(3), 7, UI.INK); UI.rr(ci, Rect2(at - sz * 0.5, sz), 5, UI.GOLD if lit else UI.RED_2)
			if lit and n == 3: Glyphs.draw(ci, "arrow", at, 20, UI.INK, 0, PI)
	UI.text(ci, Vector2(r.position.x + iw + 38, r.position.y + 29), _call.text, 34, UI.CREAM, 0, UI.black)
	return y + 78.0 * minf(1.0, s)

func _draw_banner(ci: RID, c: Vector2) -> void:
	var t: float = _banner.t; var col: Color = _banner.col
	var e := 1.0 - pow(1.0 - clampf(t / 0.35, 0, 1), 3) * cos(t * 14.0); var out := clampf((t - 2.8) / 0.4, 0, 1)
	var w := maxf(UI.width(_banner.head, 86, UI.black), UI.width(_banner.sub, 30)) + (230 if _banner.g != "" else 130)
	# The whole sign springs in and out as one piece, so it is never an empty plaque.
	var k := maxf(0.0, e) * (1.0 - out * out)
	if k < 0.05: return
	UI.tilt(ci, Transform2D(0.0, Vector2(k, k), 0.0, c * (1.0 - k)))
	var r := Rect2(c.x - w * 0.5, c.y - 62, w, 124); var dk := UI.RED_2 if col != UI.RED else UI.RED
	# Ribbon tails
	for d in [-1, 1]:
		var x: float = c.x + d * w * 0.5
		var tail := PackedVector2Array([Vector2(x - d * 30, c.y - 30), Vector2(x + d * 62, c.y - 24), Vector2(x + d * 36, c.y + 18), Vector2(x + d * 62, c.y + 62), Vector2(x - d * 30, c.y + 56)])
		UI.poly(ci, UI.inflate(tail, 6), UI.INK); UI.poly(ci, tail, dk)
	UI.plate(ci, r, UI.RED if col != UI.RED else UI.PLUM, {"r": 22, "inset": UI.CREAM if col != UI.RED else UI.RED, "wonk": 3.0, "seed": 8, "lip": 9.0, "inset_w": 3.0})
	var gx := 0.0
	if _banner.g != "": Glyphs.draw(ci, _banner.g, Vector2(r.position.x + 76, c.y - 4), 88, col, 6, sin(t * 7.0) * 0.12); gx = 42
	UI.title(ci, Vector2(c.x + gx, c.y - (20 if _banner.sub != "" else 5)), _banner.head, 78 if _banner.sub != "" else 88, col, 1)
	if _banner.sub != "": UI.text(ci, Vector2(c.x + gx, c.y + 34), _banner.sub, 30, UI.CREAM, 1, UI.black, 5)
	UI.tilt(ci)

func _boss_name(b: BigEnemy) -> String:
	if Game.bosses and b == Game.bosses.colossus: return "THE COLOSSUS"
	return b.display_name.to_upper()

func _draw_boss(ci: RID, cx: float, list: Array) -> float:
	var b: BigEnemy = list[0]; var main := Game.bosses != null and b == Game.bosses.colossus
	var w := 780.0 if main else 520.0; var y := 30.0 - (1.0 - _boss_in.x) * 160.0
	var f := clampf(b.hp / b.max_hp, 0, 1); var id := b.get_instance_id(); var g: float = maxf(f, move_toward(_boss_ghost.get(id, f), f, 0.004)); _boss_ghost = {id: g}
	UI.plate(ci, Rect2(cx - w * 0.5 - 34, y - 10, w + (68 if list.size() < 2 else 100), 104 if main else 88), UI.PLUM, {"r": 28, "inset": UI.RED, "wonk": 3.0, "seed": 60, "shine": false, "screws": main})
	var bar := Rect2(cx - w * 0.5 + 20, y + (48 if main else 42), w - 26, 26 if main else 20)
	UI.bar(ci, bar, f, UI.RED, g, UI.CREAM)
	# Phase pips
	var phases: Array = [0.66, 0.33] if main else []
	if b.get("phase_at") is Array: phases = b.get("phase_at")
	for p in phases:
		var x := bar.position.x + bar.size.x * float(p)
		Glyphs.draw(ci, "bolt", Vector2(x, bar.get_center().y), 34, UI.GOLD if f > p else UI.PLUM_3, 4)
	Glyphs.draw(ci, "horns", Vector2(bar.position.x - 18, bar.get_center().y - 8), 76 if main else 60, UI.RED, 6, sin(clock * 3.0) * 0.08)
	var nm := _boss_name(b)
	if main: UI.title(ci, Vector2(bar.position.x + 34, y + 22), nm, 40, UI.CREAM)
	else: UI.text(ci, Vector2(bar.position.x + 28, y + 20), nm, 28, UI.CREAM, 0, UI.black)
	var dist := b.hall_distance()
	UI.text(ci, Vector2(bar.end.x - 4, y + 21), "%dm to Town Hall" % int(dist), 25, UI.GOLD if dist > 60 else UI.RED.lightened(0.2), 2, UI.black)
	if list.size() > 1: UI.text(ci, Vector2(bar.end.x + 34, bar.get_center().y), "+%d" % (list.size() - 1), 24, UI.CREAM, 1, UI.black, 5)
	return y + (112.0 if main else 96.0)

func _draw_down(ci: RID) -> void:
	var p := Game.player
	if p == null: return
	var c := size * 0.5 + Vector2(0, 40.0 + (1.0 - _down.x) * 300.0); var solo := Net.player_count() <= 1; var total := 10.0 if p.dead else (5.0 if solo else 25.0)
	var f := clampf(p.down_t / total, 0, 1)
	UI.plate(ci, Rect2(c.x - 330, c.y - 40, 660, 236), UI.PLUM, {"r": 34, "inset": UI.RED, "wonk": 5.0, "seed": 14, "screws": true, "shine": false})
	UI.circle(ci, c + Vector2(-216, 76), 78, UI.INK); UI.circle(ci, c + Vector2(-216, 76), 70, UI.PLUM_2)
	UI.band(ci, c + Vector2(-216, 76), 60, 14, -PI / 2, -PI / 2 + TAU * f, UI.RED if not p.dead else UI.GOLD)
	Glyphs.draw(ci, "bean_down", c + Vector2(-216, 76), 88, UI.CREAM, 4, sin(clock * 4.0) * 0.1)
	UI.title(ci, c + Vector2(-108, 34), "OUT COLD" if p.dead else "DOWN", 66, UI.RED)
	UI.text(ci, c + Vector2(-106, 92), ("Back at the Town Hall in %d" if solo or p.dead else "A teammate can get you up: %d") % maxi(0, ceili(p.down_t)), 27)
	if not solo and not p.dead: UI.rich(ci, c + Vector2(-106, 140), "[ping] Call for help", 25, UI.MUTE)
	else: UI.text(ci, c + Vector2(-106, 136), "You keep every gun and coin.", 24, UI.MUTE)
