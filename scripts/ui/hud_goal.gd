class_name HudGoal extends HudPart
## The road of the run in one quiet card under the tally: which chapter this is, and the one job to do next (see Journey).
## When all three are done it says how far it is to the boss; when the count is full, that somebody has to ring.
## It is worked out from the state of the run every time, so losing ground brings the ground back.
## It never blinks or beeps, and it gets out of the way while the line is breaking.
var goal := {}
var _s := Vector2.ZERO
var _tick := 0.0
var _t := 0.0
var _praised := ""

## "Runner" -> "Runners", "Armored Heavy" -> "Heavies": the last word, more than one.
static func more(n: String) -> String: var w := n.get_slice(" ", n.get_slice_count(" ") - 1); return w.trim_suffix("y") + "ies" if w.ends_with("y") else w + "s"
## Is it the enemy's banners that are asked for? Then they shine.
func for_banners() -> bool: return bool(goal.get("banner", false))

## {id, g: glyph, t: title, d: line below, cost, key: action that gets you there, f: progress 0..1}
static func pick() -> Dictionary:
	var s := Game.siren; var b := Game.build
	if s == null or b == null: return {}
	if GameState.phase == GameState.Phase.BOSS:
		var c := Game.bosses.colossus if Game.bosses else null
		if not is_instance_valid(c): return {"id": "boss", "g": "horns", "t": "Get ready", "d": "Something big is on its way", "cost": {}, "key": ""}
		return {"id": "boss", "g": "horns", "t": "Stop The Colossus", "d": "Shoot the eyes and the crown" if c.phase > 1 else "Shoot the heart" if c.exposed("Heart") else "Shoot its glowing knees", "cost": {}, "key": ""}
	if GameState.waiting(): return {"id": "ring", "g": "horns", "t": "Ring the Siren", "d": "%s. Until then kills do not count" % BossManager.next_names(), "cost": {}, "key": "siren_console"}
	var j := Game.journey; var last := {"id": "count", "g": "crown", "t": "Finish the count", "d": "%s to go" % UI.commas(GameState.goal - GameState.kills), "cost": {}, "key": "", "f": GameState.kills / float(maxi(1, GameState.goal))}
	if j == null or s.dead: return last
	# Ground that was won and lost comes before everything else.
	if Terrain.canyon() and Game.hud and Game.hud.front and b.front() > Game.hud.front.best + 3.0:
		return {"id": "back%d" % roundi(b.front()), "g": "flag", "t": "Win back the %s" % HudFront.zone(maxf(b.front() - 24.0, Terrain.FRONT_MAX)), "cost": b.price("relay"), "key": "build_mode"}
	for i in j.jobs().size():
		if j.is_done(i): continue
		var x := _way(j.jobs()[i], b, s); x.id = "job%d_%d" % [j.at, i]; return x
	if GameState.gates() >= GameState.boss_count(): return last
	var from := GameState.boss_at(GameState.gates() - 1) if GameState.gates() > 0 else 0; var to := GameState.boss_at(GameState.gates())
	return {"id": "fill%d" % j.at, "g": "horns", "t": "Ready for the boss", "d": "%s more, then ring for it" % UI.commas(maxi(0, to - GameState.kills)), "cost": {}, "key": "", "f": clampf((GameState.kills - from) / float(maxi(1, to - from)), 0.0, 1.0)}

## The next step towards a job: what it costs, which key gets there and how far it is.
static func _way(job: Array, b: BuildSystem, s: SirenController) -> Dictionary:
	var w := Journey.words(job); var m := Journey.measure(job); var out := {"id": "", "g": w.g, "t": w.t, "d": "", "cost": {}, "key": ""}; var n: Variant = job[1]
	match String(job[0]):
		"guns", "big":
			out.d = "%d of %d" % m; out.f = float(m[0]) / maxf(1.0, m[1]); out.key = "build_mode"
		"build": out.cost = b.price(n); out.key = "build_mode"
		"tier": out.t = "Call %s: $%d each" % [more(DB.tiers[s.unlocked].name), int(DB.tiers[s.unlocked].usd)]; out.g = "tier%d" % (s.unlocked + 1); out.cost = s.unlock_cost(); out.key = "siren_console"
		"siren": out.t = "Siren to level %d" % (s.level + 1); out.cost = s.upgrade_cost(); out.key = "siren_console"
		"hall": out.t = "Town Hall to level %d" % (b.town_hall.level + 1); out.cost = b.town_hall.data.upgrade_cost(b.town_hall.level)
		"auto": out.merge(_machine(String(n), b), true)
		"jobs":
			for k in Automation.JOBS:
				if Game.auto and not Game.auto.on(k): out = _machine(String(k), b) if k != &"strike" else out.merged({"d": "Light the Dawn Engine"}, true); break
		"ground": out.merge(_ground(b), true)
		"dawn": out.merge(_sun(b, s), true)
	return out

## What a job the village should do by itself still needs.
static func _machine(k: String, b: BuildSystem) -> Dictionary:
	var id: String = {"collect": "scavenger_hub", "repair": "repair_bay", "rebuild": "repair_bay", "upgrade": "auto_upgrader", "siren": "siren_keeper"}[k]
	var out := {"id": "", "g": "gear", "t": Journey.words(["auto", k]).t, "d": "", "cost": {}, "key": ""}
	if b.count(id) == 0: out.t = "Build the %s" % DB.building(id).name; out.cost = b.price(id); out.key = "build_mode"; return out
	var x: Building = b.of_kind(DB.building(id).kind)[0]
	if k == "rebuild" and x.level < 2: out.t = "%s to level 2" % DB.building(id).name; out.cost = x.data.upgrade_cost(x.level); return out
	out.d = Automation.HINTS[StringName(k)]
	return out

## The Dawn Engine, one stage at a time, and only when that stage may really be built.
static func _sun(b: BuildSystem, s: SirenController) -> Dictionary:
	if b.count("dawn_engine") == 0:
		if s.level < DawnEngine.SIREN_TO_BUILD: return {"g": "horn", "t": "Siren to level %d" % (s.level + 1), "cost": s.upgrade_cost(), "key": "siren_console"}
		if not DawnEngine.ground_won(): return _ground(b, true)
		return {"t": "Build the Dawn Engine", "cost": b.price("dawn_engine"), "key": "build_mode"}
	if b.of_kind("dawn").is_empty(): return {}
	var x: Building = b.of_kind("dawn")[0]; var why := DawnEngine.why_not_raise(x)
	if why != "": return {"g": "horn", "t": "Siren to level %d" % (s.level + 1), "d": why, "cost": s.upgrade_cost(), "key": "siren_console"}
	return {"t": "Light the Dawn Engine" if x.level == DawnEngine.LIT - 1 else "Raise the Dawn Engine", "cost": x.data.upgrade_cost(x.level), "key": ""}

## The next piece of land. In the canyon the enemy's banners come first, then the relay that keeps it.
static func _ground(b: BuildSystem, far := false) -> Dictionary:
	if not Terrain.canyon():
		var n := Journey.relays(); return {"g": "flag", "t": "Make the base bigger" if far else "Grow the base: relay %d" % (n + 1), "cost": b.price("relay"), "key": "build_mode"}
	var o := Game.objectives; var z := b.front()
	if o and o.held_line() > z - 6.0:
		if o.zone_locked() != "": var s := Game.siren; return {"g": "horn", "t": "Siren to level %d" % (s.level + 1), "cost": s.upgrade_cost(), "key": "siren_console"}
		return {"g": "skull", "banner": true, "t": "Tear down %d banner%s: %s" % [o.banners_left(), "" if o.banners_left() == 1 else "s", o.zone_name()], "d": "At the red lights. Then the base grows", "cost": {}, "key": ""}
	return {"g": "flag", "t": "Push to the %s" % HudFront.zone(maxf(z - 24.0, Terrain.FRONT_MAX)), "cost": b.price("relay"), "key": "build_mode"}

## The key that gets you there, "" while it would do something else: a pad changes tabs with the Siren button when building,
## and the build key would stop building.
func key_now() -> String:
	var key: String = goal.get("key", "")
	return "" if Game.player and Game.player.build_mode and (Pad.active or key == "build_mode") else key

func _reached(id: String) -> bool:
	var j := Game.journey; var b := Game.build
	if j == null or b == null: return false
	if id.begins_with("job"): var q := id.trim_prefix("job").split("_"); return int(q[0]) == j.at and j.is_done(int(q[1]))
	if id.begins_with("back"): return b.front() < int(id.trim_prefix("back")) - 3.0
	return false

func _process(dt: float) -> void:
	clock += dt; _t -= dt; _tick = maxf(0.0, _tick - dt)
	var h := Game.hud
	if h == null or h.guide.busy() or h.guide.tip_on(): visible = false; return
	if _t <= 0.0 and _tick <= 0.0:
		_t = 0.25; var g := pick()
		# Praised once, then on to the next.
		if not goal.is_empty() and g.get("id", "") != goal.id and _praised != goal.id and _reached(goal.id): _tick = 2.5; _praised = goal.id
		else: goal = g; _praised = ""
	var on := GameState.active() and not goal.is_empty() and (h.front.state != HudFront.BREAK or GameState.phase == GameState.Phase.BOSS) and not (Game.player and Game.player.downed)
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 170, 22); visible = _s.x > 0.02
	# The tally slides away for The Colossus: move up into its place.
	position.y = 222.0 - clampf(h.counter._away.x, 0.0, 1.0) * 194.0
	if visible: paint(dt, 30.0 if _tick > 0.0 or absf(_s.y) > 0.02 else 5.0)

func _draw() -> void:
	if goal.is_empty(): return
	var ci := get_canvas_item(); var x := (minf(_s.x, 1.05) - 1.0) * 470.0; var ok := _tick > 0.0; var cost: Dictionary = goal.cost
	var f: float = goal.get("f", 1.0)
	for k: String in cost:
		if int(cost[k]) > 0: f = minf(f, float(Economy.bank.get(k, 0)) / float(cost[k]))
	var ready := f >= 1.0 and not cost.is_empty(); var j := Game.journey; var y := 30.0 if j else 0.0
	UI.plate(ci, Rect2(x, 0, 392, 70 + y), UI.PLUM if not ok else UI.GREEN, {"r": 20, "lip": 6.0, "wonk": 2.5, "seed": 52, "shine": false, "inset": UI.GOLD if ready and not ok else Color.TRANSPARENT, "inset_gap": 5.0})
	if j:
		# The chapter, and a dot for each of its jobs.
		var js := j.jobs().size(); var cs := 19
		var head := "%d. %s" % [j.at + 1, j.now().t]
		while cs > 15 and UI.width(head, cs, UI.black) > 280.0: cs -= 1
		UI.text(ci, Vector2(x + 18, 20), head, cs, UI.INK if ok else UI.GOLD, 0, UI.black)
		for i in js: var at := Vector2(x + 372 - (js - 1 - i) * 22, 20); UI.circle(ci, at, 8, UI.INK); UI.circle(ci, at, 5.5, UI.GREEN if j.is_done(i) and not ok else UI.CREAM if j.is_done(i) else UI.PLUM_3)
	var c := Vector2(x + 38, 32 + y)
	if not ok and (not cost.is_empty() or goal.has("f")):
		UI.ring(ci, c, 24, UI.PLUM_3, 5); UI.band(ci, c, 24, 5, -PI / 2, -PI / 2 + TAU * clampf(f, 0.0, 0.999), UI.GOLD)
	var gl: String = goal.g
	Glyphs.draw(ci, "check" if ok else gl, c, 32, UI.CREAM if ok else (UI.tier_color(int(gl.right(1)) - 1) if gl.begins_with("tier") else (UI.GOLD if gl in ["star", "crown"] else UI.RED)), 3.5)
	var key := key_now() if (ready or cost.is_empty()) and not ok else ""; var room := 306.0 - (62.0 if key != "" else 0.0); var fs := 24
	while fs > 18 and UI.width(UI.steady(goal.t), fs, UI.black) > room: fs -= 1
	UI.text(ci, Vector2(x + 72, 21 + y), goal.t, fs, UI.INK if ok else UI.CREAM, 0, UI.black)
	if ok: UI.text(ci, Vector2(x + 72, 47 + y), "Done", 22, UI.INK)
	elif cost.is_empty():
		var ds := 22; var d: String = goal.get("d", "")
		while ds > 17 and UI.width(d, ds) > room: ds -= 1
		UI.text(ci, Vector2(x + 72, 47 + y), d, ds, UI.MUTE)
	else: UI.cost(ci, Vector2(x + 72, 48 + y), cost, 21, UI.MUTE if not ready else UI.CREAM, 0, false)
	if key != "": UI.rich(ci, Vector2(x + 376, 32 + y), "[%s]" % key, 24, UI.CREAM, 2)
