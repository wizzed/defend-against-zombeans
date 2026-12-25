class_name HudAuto extends HudPart
## The six jobs of a village that runs itself, from act 3 on: small while fighting, and then only for a
## moment after something changed or while the village waits (six icons, or one line once all six run, plus the one thing
## that is wrong), the full list with live numbers while building and on the pause screen.
## Also works out how long the rest of the count takes (drawn by HudCounter), gives the two tips, and keeps the
## numbers for the summary.
const W := 240.0
const WIDE := 330.0
const TOP := 40.0
const ROW := 42.0
const SMALL := 46.0
const LINE := 22.0
const FULL := TOP + ROW * 6.0 + 12.0
const ICON := {&"collect": "bag", &"repair": "wrench", &"rebuild": "hammer", &"upgrade": "up", &"siren": "horn", &"strike": "star"}
## Seconds of kills the estimate looks back on: about one sweep of the Dawn Engine, so a sweep does not make it jump.
const BACK := 48.0
const STEP := 1.5
## Seconds between changes of the text.
const CALM := 3.0

## "One million in 8 min, 13 if you rest", "" while there is nothing honest to say.
var eta := ""
## Seconds that takes, INF when unknown.
var left := INF
## The same if this pace were nobody's, and if everybody fought for all they are worth.
var left_idle := INF
var left_best := INF
## This run: seconds the village ran itself, and how many of them this player rested.
var auto_t := 0.0
var idle_t := 0.0
var _said := {}
var _jobs: Array = []
var _s := Vector2.ZERO
var _open := Vector2.ZERO
var _report: Control
var _duck := 0.0
var _hist := PackedInt32Array()
var _hist_t := 0.0; var _calm_t := 0.0; var _read_t := 0.0; var _lit_t := 0.0

func _ready() -> void:
	pivot_offset = Vector2(size.x, 0); name = "HudAuto"; add_to_group(RunSave.GROUP)
	_link.call_deferred()
	_report = Control.new(); _report.name = "JobsReport"; _report.mouse_filter = MOUSE_FILTER_IGNORE; _report.visible = false; _report.draw.connect(_draw_report)
	_report.z_index = 5; Game.hud.root.add_child(_report)
## On the pause screen: under the village report, where the settings page leaves it free.
func _pause_list() -> void:
	var m := Game.hud.screen as PauseMenu; var on := m != null and m._settings == null and _show() and not _jobs.is_empty()
	_report.visible = on
	if not on: return
	visible = false  # The big one takes over.
	var o := (Game.hud.root.size - Vector2(1920, 1080)) * 0.5
	_report.position = o + Vector2(940, 846); _report.size = Vector2(940, TOP + 2.0 * ROW + 12.0); _report.queue_redraw()
## The last messages of the pause menu stand below it then.
func reports() -> bool: return _report != null and _report.visible
func _draw_report() -> void:
	var ci := _report.get_canvas_item(); var r := Rect2(Vector2.ZERO, _report.size)
	UI.plate(ci, r, UI.PLUM, {"r": 22, "lip": 8.0, "wonk": 3.0, "seed": 72, "shine": false})
	rows(ci, r, _jobs, 3)
	if Game.hud.background.held: UI.text(ci, Vector2(720.0, -632), "Held here while you were away: The Colossus is next", 28, UI.GOLD, 2, UI.black, 5)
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
	if on and _once("all"):
		Game.hud.banner("HANDS FREE", "The village runs itself. Shoot to win sooner.", UI.GOLD, "crown", 5)
		Game.hud.toast("[watch] Sit back and watch from above" if not Pad.active else "[pause] then Watch the village: see it from above", UI.GOLD)

func _process(dt: float) -> void:
	clock += dt
	_read_t -= dt
	if _read_t <= 0.0: _read_t = 0.25; _read()
	_pause_list()
	if get_tree().paused: return
	_estimate(dt)
	var all := Game.auto != null and Game.auto.running()
	if GameState.active():
		if all:
			auto_t += dt
			if Game.hud.idle and Game.hud.idle.resting(): idle_t += dt
		if Game.dawn and Game.dawn.running():
			_lit_t += dt
			# After First Light has had its moment.
			if _lit_t > 14.0 and _once("shoot"): Game.hud.toast("Keep shooting: more zombeans come and you win sooner", UI.GOLD)
			if _lit_t > 60.0 and all and not Game.auto.treasury.feed and _once("feed"): Game.hud.toast("Coins to spare? Feed the sun: Treasury, at the Town Hall", UI.GOLD)
	_open = UI.spring(_open, 1.0 if Game.player and Game.player.build_mode else 0.0, dt, 190, 24)
	var on := GameState.active() and _show()
	if on and _s.x < 0.01 and not all and _once("list"): Game.hud.toast("A village can run itself. The list shows while you build", UI.GOLD)
	_s = UI.spring(_s, 1.0 if on and _fresh(dt) else 0.0, dt, 170, 22); visible = _s.x > 0.02
	# A wide banner needs the room.
	_duck = move_toward(_duck, 1.0 if _crowded() else 0.0, dt * 5.0)
	if visible: paint(dt, 30.0 if absf(_s.y) > 0.02 or absf(_open.y) > 0.02 or (_duck > 0.0 and _duck < 1.0) else 5.0)

## A fight needs the room: the small plate says what is new and leaves again.
const NEWS := 10.0
var _news := 0.0; var _state := ""
func _fresh(dt: float) -> bool:
	var now := "".join(_jobs.map(func(j: Dictionary) -> String: return ("t" if j.thin else "1") if j.on else "0"))
	if now != _state: _state = now; _news = NEWS
	_news -= dt
	return _news > 0.0 or _open.x > 0.02 or (Game.player != null and Game.player.build_mode) or (Game.auto != null and Game.auto.waiting())
func _show() -> bool:
	if Game.auto == null: return false
	return (Game.siren != null and Game.siren.level >= 4) or _jobs.any(func(j: Dictionary) -> bool: return j.on)
func _crowded() -> bool:
	var h := Game.hud
	var b: Dictionary = h.messages._banner
	if b.is_empty(): return false
	return h.messages.size.x * 0.5 + maxf(UI.width(b.head, 86, UI.black), UI.width(b.sub, 30)) * 0.5 + 180.0 > position.x + size.x - plate_width()

func _read() -> void:
	if Game.auto: _jobs = Game.auto.jobs()

# ---------------------------------------------------------------- how long still

const SHARE := 0.6
## This is a short game. A pace that needs longer than this is one the crew is about to change, so nothing is said about it.
const LONG := 3600.0
func _estimate(dt: float) -> void:
	var d := Game.dawn
	# The rush after First Light is not the pace of the rest of the run.
	if GameState.phase != GameState.Phase.PLAYING or GameState.full() or d == null or not d.lit or d._rush > 0.0 or d._show >= 0.0:
		_hist.clear(); _hist_t = 0.0; _calm_t = 0.0; eta = ""; left = INF; left_idle = INF; left_best = INF; return
	_hist_t -= dt; _calm_t -= dt
	if _hist_t <= 0.0:
		_hist_t += STEP; _hist.append(GameState.kills)
		if _hist.size() > int(BACK / STEP) + 1: _hist.remove_at(0)
	if _calm_t > 0.0 or _hist.size() < 6: return
	_calm_t = CALM
	var rate := (_hist[-1] - _hist[0]) / (STEP * (_hist.size() - 1))
	# Every boss still to come stops the count for about a minute.
	left = (GameState.goal - GameState.kills) / rate + 70.0 * (GameState.boss_count() - GameState._next_ms) if rate > 5.0 else INF
	eta = ""
	if left > LONG: left = INF
	if left == INF: left_idle = INF; left_best = INF; return
	# The call says what the same village does with nobody at the guns, or with everybody. Not one to one: whole games with
	# about 1.9 times the crowd had about 1.5 times the kills (SHARE).
	var more := DawnEngine.CALL_STEP * maxi(0, d.b.level - DawnEngine.LIT) if is_instance_valid(d.b) else 0.0; var call_ := d.call_now() + more
	left_idle = left * pow(call_ / (DawnEngine.CALL_IDLE + more), SHARE); left_best = left * pow(call_ / (DawnEngine.CALL + more), SHARE)
	var what := GameState.goal_words(); var rest := span(left_idle); var best := span(left_best)
	if Game.hype and Game.hype.value >= 0.35 and rest != span(left) and left_idle <= LONG: eta = "%s in %s, %s if you rest" % [what, span(left), rest]
	elif best != span(left): eta = "%s in %s, %s if you shoot" % [what, span(left), best]
	else: eta = "%s in about %s" % [what, span(left)]
## Rounded the way a person would say it.
static func span(s: float) -> String:
	if s >= 5400.0: return "%.1f h" % (s / 3600.0)
	if s >= 90.0: return "%d min" % roundi(s / 60.0)
	return "%d s" % (maxi(1, ceili(s / 10.0)) * 10)

# ---------------------------------------------------------------- picture

## Height of the plate right now.
func list_height() -> float: return lerpf(SMALL + (LINE if _note() != "" else 0.0), FULL, clampf(_open.x, 0.0, 1.0))
func plate_width() -> float: return lerpf(W, WIDE, clampf(_open.x, 0.0, 1.0))

## The one thing worth saying on the small plate, "" when all is well.
func _note() -> String:
	if Game.auto and Game.auto.waiting(): return SirenKeeper.line(Game.auto.work.now.keeper)
	for j: Dictionary in _jobs: if j.on and j.thin: return "%s: %s" % [j.name, String(j.text).to_lower() if String(j.text).begins_with("Reaches") else j.text]
	return ""
static func _fit(t: String, fs: int, w: float) -> int:
	while fs > 12 and UI.width(UI.steady(t), fs) > w: fs -= 1
	return fs
## Green runs, amber runs but does little, grey is missing.
## The pictures keep their own colors, so a small lamp says how the job is going.
static func _lamp(ci: RID, at: Vector2, j: Dictionary) -> void:
	if j.on: UI.circle(ci, at, 6.5, UI.INK); UI.circle(ci, at, 4.0, _tint(j))
static func _tint(j: Dictionary) -> Color: return UI.PLUM_3.lightened(0.15) if not j.on else UI.GOLD if j.thin else UI.GREEN

func _draw() -> void:
	modulate.a = clampf(_s.x, 0.0, 1.0) * (1.0 - _duck)
	if _jobs.is_empty() or _duck >= 1.0: return
	var ci := get_canvas_item(); var f := clampf(_open.x, 0.0, 1.0); var w := plate_width(); var x := size.x - w; var h := list_height()
	UI.plate(ci, Rect2(x, 0, w, h), UI.PLUM, {"r": 18, "lip": 6.0, "wonk": 2.0, "seed": 71, "shine": false})
	if f > 0.5: rows(ci, Rect2(x, 0, w, h), _jobs, 1)
	else: _small(ci, x, w)

func _small(ci: RID, x: float, w: float) -> void:
	var note := _note(); var all := Game.auto != null and Game.auto.running(); var stuck := Game.auto != null and Game.auto.waiting()
	if all or stuck:
		Glyphs.draw(ci, "warn" if stuck else "check", Vector2(x + 26, 20), 26, UI.GOLD if stuck else UI.GREEN, 3.0)
		UI.text(ci, Vector2(x + 48, 20), "Village waits" if stuck else "Village runs itself", 20, UI.CREAM, 0, UI.black)
	else:
		for k in _jobs.size(): Glyphs.draw(ci, ICON.get(_jobs[k].id, "gear"), Vector2(x + 26 + k * 37, 20), 27, _tint(_jobs[k]), 2.5); _lamp(ci, Vector2(x + 36 + k * 37, 30), _jobs[k])
	if note != "": UI.text(ci, Vector2(x + 16, 47), note, _fit(note, 17, w - 30.0), UI.GOLD)

## The full list, for the HUD and the pause screen. cols: how many jobs side by side.
static func rows(ci: RID, r: Rect2, jobs: Array, cols: int) -> void:
	var n := 0
	for j: Dictionary in jobs: n += int(j.on)
	var stuck := Game.auto != null and Game.auto.waiting(); var head := "Village waits" if stuck else "Village runs itself" if n == jobs.size() else "Runs itself"
	UI.text(ci, r.position + Vector2(16, 21), head, 20, UI.GOLD if stuck else UI.CREAM, 0, UI.black)
	UI.text(ci, r.position + Vector2(r.size.x - 16, 21), "%d of %d" % [n, jobs.size()], 20, UI.GOLD if n > 0 else UI.MUTE, 2, UI.black)
	@warning_ignore("integer_division")
	var per := (jobs.size() + cols - 1) / cols; var cw := r.size.x / cols
	for k in jobs.size():
		@warning_ignore("integer_division")
		var at := r.position + Vector2((k / per) * cw, TOP + (k % per) * ROW); var j: Dictionary = jobs[k]; var t: String = j.text if j.on else j.hint
		Glyphs.draw(ci, ICON.get(j.id, "gear"), at + Vector2(27, 19), 28, _tint(j), 2.5); _lamp(ci, at + Vector2(38, 29), j)
		UI.text(ci, at + Vector2(52, 10), j.name, 19, UI.CREAM if j.on else UI.MUTE, 0, UI.black)
		if not j.on: UI.text(ci, at + Vector2(cw - 16, 10), "missing", 16, UI.MUTE, 2)
		UI.text(ci, at + Vector2(52, 30), t, _fit(t, 17, cw - 66.0), UI.GOLD if j.on and j.thin else UI.CREAM_2)
