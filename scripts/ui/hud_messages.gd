class_name HudMessages extends HudPart
## Toasts, milestone banners, boss bars and the downed overlay: everything that announces.
## Kill counts worth a banner in a full run. Shorter runs get the same steps, scaled: see miles().
const MILES: Array[int] = [1000, 2500, 5000, 10_000, 25_000, 50_000, 100_000, 250_000, 500_000, 750_000, 900_000]
## The last twelve toasts, oldest first: [text, colour]. The pause screen lists them.
var recent: Array = []
## Free strip between the tally and the clock, in our own units, and the height just below the tally. Set by HUD.
var strip := Vector2(648, 1550)
## Left edge of the clock, and how far a banner may reach to each side of the middle.
var clock_x := 1562.0
var side := 560.0
var below := 222.0
## Height the first steps take at the top, see HudSteps. Everything here starts under them.
var head := 0.0
var _toasts: Array[Dictionary] = []
var _banner := {}
var _queue: Array[Dictionary] = []
var _next := 0
var _call := {}
## How much each banner matters. Unlisted ones are news (2); round kill numbers are the least.
const PRI := {"VILLAGE SAVED": 10, "THE COLOSSUS": 9, "OVERLOAD": 9, "ARMOR OFF": 9, "ENRAGED": 9, "BASE SHRANK": 5, "PUSHED FORWARD": 4, "BASE GREW": 4, "THE CANYON IS OURS": 4}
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
	_skip_miles()

static var _miles: Array[int] = []
static var _miles_goal := 0
## Kill counts with a banner in this run, smallest first. A tenth of the goal means a tenth of every step; below 100 it is noise.
static func miles() -> Array[int]:
	if _miles_goal != GameState.goal:
		_miles_goal = GameState.goal; _miles = []
		for m in MILES:
			var k := GameState.mile(m)
			if k >= 100: _miles.append(k)
	return _miles
## What the count is heading for: the next banner, or the end.
static func next_mile() -> int:
	for m in miles(): if m > GameState.kills: return m
	return GameState.goal
func _skip_miles() -> void: while _next < miles().size() and GameState.kills >= miles()[_next]: _next += 1

enum { CHAT, NEWS, WARN }
## Texts that must be read: they stay longer, sit on top and are never pushed out by chat or a refusal.
const WARNINGS: Array[String] = ["under attack", "sleep", "Siren stopped", "Out of ammo", "is down", "Knocked down", "not be saved", "Dread Tower"]
const MAX_TOASTS := 4
## pri: CHAT, NEWS or WARN. -1 looks at the text.
func toast(t: String, col: Color, pri := -1) -> void:
	if recent.is_empty() or recent[-1][0] != t: recent.append([t, col])
	if recent.size() > 12: recent.remove_at(0)
	for x in _toasts:
		if x.text == t: x.n += 1; x.t = minf(x.t, 0.25); return
	if pri < 0: pri = WARN if WARNINGS.any(func(w: String) -> bool: return t.containsn(w)) else NEWS
	# Red news is a refusal. One is enough: the newest says what is missing now.
	var no := pri == NEWS and col.h < 0.09 and col.s > 0.5
	if no: _toasts = _toasts.filter(func(x: Dictionary) -> bool: return not x.no)
	_toasts.append({"text": t, "col": col, "t": 0.0, "n": 1, "s": Vector2.ZERO, "pri": pri, "no": no, "life": 7.0 if pri == WARN else 4.0})
	if _toasts.size() <= MAX_TOASTS: return
	var out := 0
	for i in _toasts.size(): if _toasts[i].pri < _toasts[out].pri: out = i
	_toasts.remove_at(out)

## Big ribbon in the upper middle, most important first. pri -1 looks the headline up in PRI.
## sound plays when it appears; &"" for moments that already have their own.
func banner(head: String, sub := "", col := UI.GOLD, glyph := "", pri := -1, sound := &"") -> void:
	if pri < 0: pri = PRI.get(head, 2)
	var b := {"head": head, "sub": sub, "col": col, "g": glyph, "t": 0.0, "pri": pri, "age": 0.0, "snd": sound}
	for q in _queue:
		if q.head == head: q.merge(b, true); return
	var at := 0
	while at < _queue.size() and _queue[at].pri >= pri: at += 1
	_queue.insert(at, b)
	if pri >= TOP and not _banner.is_empty() and _banner.pri < pri: _banner.t = maxf(_banner.t, _life(_banner) - 0.35)
static func _life(b: Dictionary) -> float: return 5.0 if b.get("huge", false) else 3.2
## The number on the box. The Siren blows up under it, so it says that too.
func million() -> void:
	banner(GameState.goal_words().to_upper(), "Every single one. Ring for The Colossus, or it comes in 3 minutes", UI.GOLD, "crown", 10, &"")
	for q in _queue: if q.pri == 10: q.huge = true

## The count stands still: who waits, in the colour of its moon. The roar comes with it, so the sign itself is silent.
func boss_time(names: String, col: Color) -> void:
	banner("BOSS TIME", HudCounter.soon(), col, "horns", 8, &"")
	for q in _queue: if q.head == "BOSS TIME": q.dark = true

## Milestones already passed are not news: a late join or a loaded run starts from here.
func catch_up() -> void:
	_skip_miles(); _queue.clear(); _banner = {}; _call = {}

func hush() -> void:
	if not _call.is_empty(): _call.t = maxf(_call.t, 4.0)

## The line broke here. An arrow (HudAlarm) shows where. sides are HudFront sides; none means the Town Hall itself.
func callout(sides: Array[int]) -> void:
	# The boss bar already owns that spot.
	if GameState.phase == GameState.Phase.BOSS: return
	var names := HudFront.side_names(); var t := "TOWN HALL UNDER ATTACK"
	if sides.size() == names.size(): t = "BREACH ALL ALONG THE LINE" if names.size() == 3 else "BREACH ON EVERY SIDE"
	elif not sides.is_empty(): t = "BREACH " + " + ".join(sides.map(func(i: int) -> String: return names[i]))
	_call = {"text": t, "sides": sides, "t": 0.0}

func _process(dt: float) -> void:
	clock += dt
	for x in _toasts: x.t += dt; x.s = UI.spring(x.s, 1.0 if x.t < x.life - 0.4 else 0.0, dt, 300, 22)
	_toasts = _toasts.filter(func(x: Dictionary) -> bool: return x.t < x.life)
	while _next < miles().size() and GameState.kills >= miles()[_next]:
		_next += 1
		# A Dawn sweep can pass two at once: only the last one is news.
		if _next >= miles().size() or GameState.kills < miles()[_next]: banner(UI.commas(miles()[_next - 1]), "zombeans down. Next: %s" % UI.commas(next_mile()), UI.GOLD, "skull", 1)
	for q in _queue: q.age += dt
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.pri >= 4 or q.age < STALE)
	if not _call.is_empty():
		_call.t += dt
		if _call.t > 4.4: _call = {}
	if _banner.is_empty() and not _queue.is_empty():
		_banner = _queue.pop_front()
		if _banner.snd != &"": Audio.ui(_banner.snd)
	if not _banner.is_empty():
		_banner.t += dt
		if _banner.t > _life(_banner): _banner = {}
	_boss_in = UI.spring(_boss_in, 1.0 if not _bosses().is_empty() else 0.0, dt, 160, 18)
	_down = UI.spring(_down, 1.0 if Game.player and Game.player.downed else 0.0, dt, 180, 18)
	# Nothing to announce costs nothing.
	var busy := not _toasts.is_empty() or not _banner.is_empty() or _boss_in.x > 0.01 or _down.x > 0.02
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
	var ci := get_canvas_item(); var cx := size.x * 0.5; var y := 26.0 + head
	var bosses := _bosses()
	if not bosses.is_empty(): y = _draw_boss(ci, cx, bosses)
	var by := maxf(BANNER_Y, y + 80.0) + (40.0 if _banner.get("huge", false) else 0.0)
	if _banner.get("huge", false): by = maxf(by, size.y * 0.36) # The biggest sign of the run hangs in the middle of the view.
	if not _banner.is_empty(): _draw_banner(ci, Vector2(cx, by))
	# Toasts stack under the boss bar.
	var ty := y + 8.0 if bosses.is_empty() else y + 12.0
	if not _banner.is_empty(): ty = by + (150.0 if _banner.get("huge", false) else 104.0)
	# A big HUD leaves no room between the tally and the clock: then they go below.
	var room := minf(cx - strip.x, strip.y - cx) * 2.0 - 24.0
	if room < 560.0: ty = maxf(ty, below); room = 640.0
	var list := _toasts.filter(func(x: Dictionary) -> bool: return x.pri == WARN) + _toasts.filter(func(x: Dictionary) -> bool: return x.pri == NEWS) + _toasts.filter(func(x: Dictionary) -> bool: return x.pri == CHAT)
	for x: Dictionary in list:
		var s: float = clampf(x.s.x, 0.0, 1.3); var t: String = x.text + ("  \u00d7%d" % x.n if x.n > 1 else "")
		# Long ones take a second line rather than small letters.
		var fs := 26; var lines := UI.rich_lines(t, fs, room - 74.0)
		if lines.size() > 1: fs = MIN_TEXT; lines = UI.rich_lines(t, fs, room - 74.0)
		var w := 0.0; var h := 56.0 + (lines.size() - 1) * 32.0; var a := clampf(s * 1.5, 0, 1)
		for l in lines: w = maxf(w, UI.rich(ci, Vector2.ZERO, l, fs, Color.TRANSPARENT) + 74.0)
		if a > 0.3:
			var r := Rect2(cx - w * 0.5, ty - (1.0 - s) * 40.0, w, h)
			UI.soft(ci, r, UI.PLUM, {"r": 16, "lip": 6.0, "wonk": 2.0, "seed": hash(x.text), "shine": false, "ink": 4.5})
			var c: Color = x.col if x.col != Color.WHITE else UI.CREAM
			UI.rr(ci, Rect2(r.position + Vector2(9, 9), Vector2(10, h - 24.0)), 5, c)
			for i in lines.size(): UI.rich(ci, r.position + Vector2(40, 26 + i * 32), lines[i], fs, UI.CREAM)
		ty += (h + 8.0) * minf(1.0, s)
	if _down.x > 0.02: _draw_down(ci)

func _draw_banner(ci: RID, c: Vector2) -> void:
	var t: float = _banner.t; var col: Color = _banner.col; var huge: bool = _banner.get("huge", false)
	var e := 1.0 - pow(1.0 - clampf(t / 0.35, 0, 1), 3) * cos(t * 14.0); var out := clampf((t - _life(_banner) + 0.4) / 0.4, 0, 1)
	# A long second line gets smaller before the sign gets so wide that it covers the cards on the left.
	var ss := 30; var head := UI.width(_banner.head, 86, UI.black)
	while ss > MIN_TEXT and UI.width(_banner.sub, ss, UI.black) > maxf(head, 540.0): ss -= 1
	var w := maxf(head, UI.width(_banner.sub, ss, UI.black)) + (230 if _banner.g != "" else 130)
	# The whole sign springs in and out as one piece, so it is never an empty plaque.
	var k := maxf(0.0, e) * (1.0 - out * out)
	if k < 0.05: return
	if huge: k *= minf(1.55, (size.x - 480.0) / (w + 124.0)) * (1.0 + 0.015 * sin(t * 9.0))
	# A wide sign on a big HUD would cover the clock and the front panel.
	else: k *= minf(1.0, side * 2.0 / (w + 124.0))
	# Seen from above, zombeans come from right behind it: a smaller sign, further up.
	if not huge and Game.player and Game.player.from_top(): k *= 0.55; c.y -= 34.0
	UI.tilt(ci, Transform2D(0.0, Vector2(k, k), 0.0, c * (1.0 - k)))
	var r := Rect2(c.x - w * 0.5, c.y - 62, w, 124); var dark: bool = col == UI.RED or _banner.get("dark", false); var dk := UI.RED_2 if not dark else col.darkened(0.25) if col != UI.RED else UI.RED
	# Ribbon tails
	for d in [-1, 1]:
		var x: float = c.x + d * w * 0.5
		var tail := PackedVector2Array([Vector2(x - d * 30, c.y - 30), Vector2(x + d * 62, c.y - 24), Vector2(x + d * 36, c.y + 18), Vector2(x + d * 62, c.y + 62), Vector2(x - d * 30, c.y + 56)])
		UI.poly(ci, UI.inflate(tail, 6), UI.INK); UI.poly(ci, tail, dk)
	UI.plate(ci, r, UI.RED if not dark else UI.PLUM, {"r": 22, "inset": UI.CREAM if not dark else col, "wonk": 3.0, "seed": 8, "lip": 9.0, "inset_w": 3.0})
	var gx := 0.0
	if _banner.g != "": Glyphs.draw(ci, _banner.g, Vector2(r.position.x + 76, c.y - 4), 88, col, 6, sin(t * 7.0) * 0.12); gx = 42
	UI.title(ci, Vector2(c.x + gx, c.y - (20 if _banner.sub != "" else 5)), _banner.head, 78 if _banner.sub != "" else 88, col, 1)
	if _banner.sub != "": UI.text(ci, Vector2(c.x + gx, c.y + 34), _banner.sub, ss, UI.CREAM, 1, UI.black, 5)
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
	# His cards lie on it: nobody sees how he is doing, or which of them he is.
	var hid := b is PokerBean and PokerBean.trick()
	if hid: _draw_cards(ci, bar)
	else: UI.bar(ci, bar, f, UI.RED, g, UI.CREAM)
	# Phase pips
	var phases: Array = Colossus.BEANS_AT if main else []
	if b.get("phase_at") is Array: phases = b.get("phase_at")
	for p in phases:
		var x := bar.position.x + bar.size.x * float(p)
		Glyphs.draw(ci, "bolt", Vector2(x, bar.get_center().y), 34, UI.GOLD if f > p else UI.PLUM_3, 4)
	Glyphs.draw(ci, "horns", Vector2(bar.position.x - 18, bar.get_center().y - 8), 76 if main else 60, UI.RED, 6, sin(clock * 3.0) * 0.08)
	var nm := _boss_name(b)
	if main: UI.title(ci, Vector2(bar.position.x + 34, y + 22), nm, 40, UI.CREAM)
	var dist := b.hall_distance(); var way := "%dm to Town Hall" % int(dist) if main else "%dm" % int(dist)
	if hid: way = "Which one is real?"; dist = 999.0
	if not main:
		# The name has what the distance leaves.
		var fs := 28; var room := bar.size.x - 36.0 - UI.width(way, 25, UI.black) - 44.0
		while fs > 18 and UI.width(nm, fs, UI.black) > room: fs -= 1
		UI.text(ci, Vector2(bar.position.x + 28, y + 20), nm, fs, UI.CREAM, 0, UI.black); if not hid: Glyphs.draw(ci, "house", Vector2(bar.end.x - 24.0 - UI.width(way, 25, UI.black), y + 18), 30, UI.RED, 3)
	UI.text(ci, Vector2(bar.end.x - 4, y + 21), way, 25, UI.GOLD if dist > 60 else UI.RED.lightened(0.2), 2, UI.black)
	if list.size() > 1 and not hid: UI.text(ci, Vector2(bar.end.x + 34, bar.get_center().y), "+%d" % (list.size() - 1), 24, UI.CREAM, 1, UI.black, 5)
	return y + (112.0 if main else 96.0)

func _draw_cards(ci: RID, bar: Rect2) -> void:
	UI.rr(ci, bar.grow(4), 12, UI.INK); var n := 11; var w := bar.size.x / n
	for k in n:
		var up := maxf(0.0, sin(clock * 5.0 - k * 0.7)) * 3.0; var r := Rect2(bar.position + Vector2(k * w + 1.5, -up), Vector2(w - 3.0, bar.size.y)); var red := k % 2 == 0
		UI.rr(ci, r, 5, UI.CREAM); UI.rr(ci, r.grow(-3), 3, UI.RED if red else UI.PLUM_3); UI.text(ci, r.get_center() + Vector2(0, 1), "?", 19, UI.CREAM, 1, UI.black, 3)

## The emergency stop works while you lie there too (PlayerController._stop_key). "" while there is nothing to stop.
## With a boss about it only turns the Siren down, see SirenController.lowest().
static func down_stop() -> String:
	var s := Game.siren
	if s == null or s.dead or GameState.phase != GameState.Phase.PLAYING or s.volume <= s.lowest() or SirenController.is_out(Net.my_id()): return ""
	var boss := s.lowest() > 0
	if Settings.key_text("siren_cut") != "": return "[siren_cut] %s right now" % ("turns the Siren down" if boss else "stops the Siren")
	return "Hold [siren_console] to %s right now" % ("turn the Siren down" if boss else "stop the Siren") if Pad.active else ""
func _draw_down(ci: RID) -> void:
	var p := Game.player
	if p == null: return
	var c := size * 0.5 + Vector2(0, 40.0 + (1.0 - _down.x) * 300.0); var solo := Net.player_count() <= 1; var total := PlayerController.RESPAWN if p.dead else (PlayerController.ALONE if solo else PlayerController.HELP)
	var f := clampf(p.down_t / total, 0, 1); var stop := down_stop(); var out := not solo and not p.dead
	# Every line needs a row of its own. The card grows upwards: the prompt stands below.
	var rows: Array = [["Each pull of a trigger saves 0.1s" if Pad.active else "Left or right click: 0.1s faster each", UI.CREAM]]
	if out: rows.append(["Hold [interact] to give up: back in %d s" % int(PlayerController.RESPAWN), UI.MUTE])
	if stop != "": rows.append([stop, UI.GOLD])
	c.y -= 44.0 * (rows.size() - 1)
	UI.plate(ci, Rect2(c.x - 330, c.y - 40, 660, 192 + 44 * rows.size()), UI.PLUM, {"r": 34, "inset": UI.RED, "wonk": 5.0, "seed": 14, "screws": true, "shine": false})
	UI.circle(ci, c + Vector2(-216, 76), 78, UI.INK); UI.circle(ci, c + Vector2(-216, 76), 70, UI.PLUM_2)
	UI.band(ci, c + Vector2(-216, 76), 60, 14, -PI / 2, -PI / 2 + TAU * f, UI.RED if not p.dead else UI.GOLD)
	p.hurried = move_toward(p.hurried, 0.0, get_process_delta_time() * 7.0)
	Glyphs.draw(ci, "bean_down", c + Vector2(-216, 76), 88 + 16.0 * p.hurried, UI.CREAM, 4, sin(clock * 4.0) * 0.1)
	UI.title(ci, c + Vector2(-108, 34), "OUT COLD" if p.dead else "DOWN", 66, UI.RED)
	UI.text(ci, c + Vector2(-106, 92), ("Back at the Town Hall in %d" if solo or p.dead else "A teammate can get you up: %d") % maxi(0, ceili(p.down_t)), 27)
	for k in rows.size():
		var fs := 27 if k > 0 else 27 + int(3.0 * p.hurried); var line: String = rows[k][0]
		while fs > 18 and UI.rich(RID(), Vector2.ZERO, line, fs, Color.TRANSPARENT) > 412.0: fs -= 1
		UI.rich(ci, c + Vector2(-106, 140 + 44 * k), line, fs, rows[k][1])
