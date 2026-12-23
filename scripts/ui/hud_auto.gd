class_name HudAuto extends HudPart
## The six jobs of a village that runs itself: a quiet list from act 3 on, one line once all six run.
## Also works out how long the rest of the count takes (drawn by HudCounter), gives the two tips, and keeps the
## numbers for the summary.
const W := 240.0
const TOP := 38.0
const ROW := 26.0
const HINT := 18.0
const ICON := {&"collect": "bag", &"repair": "wrench", &"rebuild": "hammer", &"upgrade": "up", &"siren": "horn", &"strike": "star"}
## Seconds of kills the estimate looks back on: about one sweep of the Dawn Engine, so a sweep does not make it jump.
const BACK := 48.0
const STEP := 1.5
## Seconds between changes of the text.
const CALM := 3.0

## "One million in about 14 min", "" while there is nothing honest to say.
var eta := ""
## Seconds that takes, INF when unknown.
var left := INF
## This run: seconds the village ran itself, and how many of them this player rested.
var auto_t := 0.0
var idle_t := 0.0
var _said := {}
var _jobs: Array = []
var _s := Vector2.ZERO
var _fold := Vector2.ZERO
var _whole := 0.0
var _duck := 0.0
var _hist := PackedInt32Array()
var _hist_t := 0.0; var _calm_t := 0.0; var _read_t := 0.0; var _lit_t := 0.0

func _ready() -> void:
	pivot_offset = Vector2(size.x, 0); name = "HudAuto"; add_to_group(RunSave.GROUP)
	_link.call_deferred()
func _link() -> void:
	if Game.auto: Game.auto.self_running.connect(_on_running)
func save_state() -> Dictionary: return RunSave.pick(self, ["_said", "auto_t", "idle_t"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)
## Joined a run that is already going: what it can do is not news.
func catch_up() -> void:
	if Game.auto and Game.auto.running(): _said = {"list": true, "all": true, "shoot": true}

func _once(what: String) -> bool:
	if _said.has(what) or RunSave.loading: return false
	_said[what] = true
	return true
func _on_running(on: bool) -> void:
	if on and _once("all"): Game.hud.banner("HANDS FREE", "The village runs itself. Shoot to win sooner.", UI.GOLD, "crown", 5)

func _process(dt: float) -> void:
	clock += dt
	if get_tree().paused: return
	_read_t -= dt
	if _read_t <= 0.0: _read_t = 0.25; _read()
	_estimate(dt)
	var all := Game.auto != null and Game.auto.running()
	if GameState.active():
		if all:
			auto_t += dt
			if Game.hud.idle and Game.hud.idle.resting(): idle_t += dt
		if Game.dawn and Game.dawn.running():
			_lit_t += dt
			# After First Light has had its moment.
			if _lit_t > 14.0 and _once("shoot"): Game.hud.toast("Keep shooting: more zombies come and you win sooner", UI.GOLD)
	# A job that comes and goes does not make the list jump.
	_whole = _whole + dt if all else 0.0
	_fold = UI.spring(_fold, 1.0 if _whole > 4.0 else 0.0, dt, 150, 22)
	var on := GameState.active() and _show()
	if on and _s.x < 0.01 and not all and _once("list"): Game.hud.toast("A village can run itself. See the list, top right", UI.GOLD)
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 170, 22); visible = _s.x > 0.02
	# The front map swells when ground changes hands, and a wide banner needs the room.
	_duck = move_toward(_duck, 1.0 if _crowded() else 0.0, dt * 5.0)
	if visible: paint(dt, 30.0 if absf(_s.y) > 0.02 or absf(_fold.y) > 0.02 or (_duck > 0.0 and _duck < 1.0) else 5.0)

func _show() -> bool:
	if Game.auto == null: return false
	return (Game.siren != null and Game.siren.level >= 4) or _jobs.any(func(j: Dictionary) -> bool: return j.on)
func _crowded() -> bool:
	var h := Game.hud
	if h.front._moment > 0.0 or h.front._grow.x > 0.05: return true
	var b: Dictionary = h.messages._banner
	if b.is_empty(): return false
	return h.messages.size.x * 0.5 + maxf(UI.width(b.head, 86, UI.black), UI.width(b.sub, 30)) * 0.5 + 180.0 > position.x + size.x - W

func _read() -> void:
	if Game.auto: _jobs = Game.auto.jobs()

# ---------------------------------------------------------------- how long still

func _estimate(dt: float) -> void:
	var d := Game.dawn
	# The rush after First Light is not the pace of the rest of the run.
	if GameState.phase != GameState.Phase.PLAYING or d == null or not d.lit or d._rush > 0.0 or d._show >= 0.0:
		_hist.clear(); _hist_t = 0.0; _calm_t = 0.0; eta = ""; left = INF; return
	_hist_t -= dt; _calm_t -= dt
	if _hist_t <= 0.0:
		_hist_t += STEP; _hist.append(GameState.kills)
		if _hist.size() > int(BACK / STEP) + 1: _hist.remove_at(0)
	if _calm_t > 0.0 or _hist.size() < 6: return
	_calm_t = CALM
	var rate := (_hist[-1] - _hist[0]) / (STEP * (_hist.size() - 1))
	left = (GameState.goal - GameState.kills) / rate if rate > 5.0 else INF
	eta = "" if left == INF else "%s in about %s" % ["One million" if GameState.goal == GameState.GOAL else UI.commas(GameState.goal), span(left)]
## Rounded the way a person would say it.
static func span(s: float) -> String:
	if s >= 5400.0: return "%.1f h" % (s / 3600.0)
	if s >= 90.0: return "%d min" % roundi(s / 60.0)
	return "%d s" % (maxi(1, ceili(s / 10.0)) * 10)

# ---------------------------------------------------------------- picture

## Height of the open list right now.
func list_height() -> float:
	var h := TOP + 8.0
	for j: Dictionary in _jobs: h += ROW + (HINT if not j.on else 0.0)
	return h
func _draw() -> void:
	modulate.a = clampf(_s.x, 0.0, 1.0) * (1.0 - _duck)
	if _jobs.is_empty() or _duck >= 1.0: return
	var ci := get_canvas_item(); var f := clampf(_fold.x, 0.0, 1.0); var n := 0
	for j: Dictionary in _jobs: n += int(j.on)
	var x := size.x - W; var h := lerpf(list_height(), 46.0, f)
	UI.plate(ci, Rect2(x, 0, W, h), UI.PLUM, {"r": 18, "lip": 6.0, "wonk": 2.0, "seed": 71, "shine": false})
	if f > 0.5:
		Glyphs.draw(ci, "check", Vector2(x + 26, 20), 26, UI.GREEN, 3.0)
		UI.text(ci, Vector2(x + 48, 20), "Village runs itself", 20, UI.CREAM, 0, UI.black)
		return
	UI.text(ci, Vector2(x + 16, 21), "Runs itself", 20, UI.CREAM, 0, UI.black)
	UI.text(ci, Vector2(x + W - 16, 21), "%d of %d" % [n, _jobs.size()], 20, UI.GOLD if n > 0 else UI.MUTE, 2, UI.black)
	var y := TOP
	for j: Dictionary in _jobs:
		var rh := ROW + (HINT if not j.on else 0.0)
		if y + rh > h - 2.0: break
		Glyphs.draw(ci, ICON.get(j.id, "gear"), Vector2(x + 27, y + 12), 24, UI.GOLD if j.on else UI.PLUM_3.lightened(0.15), 2.5)
		UI.text(ci, Vector2(x + 48, y + 12), j.name, 20, UI.CREAM if j.on else UI.MUTE, 0, UI.black)
		if j.on: Glyphs.draw(ci, "check", Vector2(x + W - 27, y + 12), 21, UI.GREEN, 2.5)
		else:
			UI.text(ci, Vector2(x + W - 16, y + 12), "off", 18, UI.MUTE, 2)
			var fs := 17
			while fs > 13 and UI.width(j.hint, fs) > W - 62.0: fs -= 1
			UI.text(ci, Vector2(x + 48, y + 30), j.hint, fs, UI.CREAM_2)
		y += rh
