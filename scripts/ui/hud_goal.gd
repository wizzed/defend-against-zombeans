class_name HudGoal extends HudPart
## One quiet line under the tally: the next thing worth saving for. Takes over where the first-run guide ends.
## It is worked out from the state of the run every time, so losing a relay brings the relay back.
## It never blinks or beeps, and it gets out of the way while the line is breaking.
## How far north the line should be before each Siren level is worth more than ground, and the same in relays on the ring map.
const WANT_Z: Array[float] = [-50.0, -74.0, -98.0, -118.0, -118.0, -118.0]
const WANT_N: Array[int] = [1, 3, 5, 7, 8, 8]
var goal := {}
var _s := Vector2.ZERO
var _tick := 0.0
var _t := 0.0
var _praised := ""

## "Runner" -> "Runners", "Armored Heavy" -> "Heavies": the last word, more than one.
static func more(n: String) -> String: var w := n.get_slice(" ", n.get_slice_count(" ") - 1); return w.trim_suffix("y") + "ies" if w.ends_with("y") else w + "s"
## Is it the enemy's banners that are asked for? Then they shine.
func for_banners() -> bool: return String(goal.get("id", "")).begins_with("banner")

## {id, g: glyph, t: title, d: line below, cost, key: action that gets you there, f: progress 0..1}
static func pick() -> Dictionary:
	var s := Game.siren; var b := Game.build
	if s == null or b == null: return {}
	if GameState.phase == GameState.Phase.BOSS:
		var c := Game.bosses.colossus if Game.bosses else null
		if not is_instance_valid(c): return {"id": "boss", "g": "horns", "t": "Get ready", "d": "Something big is on its way", "cost": {}, "key": ""}
		return {"id": "boss", "g": "horns", "t": "Stop The Colossus", "d": "Shoot the eyes and the crown" if c.phase > 1 else "Shoot the heart" if c.exposed("Heart") else "Shoot its glowing knees", "cost": {}, "key": ""}
	if GameState.waiting(): return {"id": "ring", "g": "horns", "t": "Ring the Siren", "d": "%s. Until then kills do not count" % BossManager.next_names(), "cost": {}, "key": "siren_console"}
	var last := {"id": "count", "g": "crown", "t": "Finish the count", "d": "%s to go" % UI.commas(GameState.goal - GameState.kills), "cost": {}, "key": "", "f": GameState.kills / float(maxi(1, GameState.goal))}
	if s.dead or GameState.kills >= GameState.goal * 0.85: return last
	var out: Array[Dictionary] = []
	if s.unlocked < DB.tiers.size(): out.append({"id": "tier%d" % (s.unlocked + 1), "g": "tier%d" % (s.unlocked + 1), "t": "Call %s: $%d each" % [more(DB.tiers[s.unlocked].name), int(DB.tiers[s.unlocked].usd)], "cost": s.unlock_cost(), "key": "siren_console"})
	if s.level < DB.siren.levels.size(): out.append({"id": "siren%d" % (s.level + 1), "g": "horn", "t": "Siren to level %d" % (s.level + 1), "cost": s.upgrade_cost(), "key": "siren_console"})
	# A louder Siren wants a sturdier hall: level 2 for Siren 3, up to level 4 for Siren 5.
	var hall := b.town_hall
	if hall and hall.level < mini(4, s.level - 1): out.append({"id": "hall%d" % (hall.level + 1), "g": "house", "t": "Town Hall to level %d" % (hall.level + 1), "cost": hall.data.upgrade_cost(hall.level), "key": ""})
	var sun := _sun(b, s.level)
	if not sun.is_empty(): out.append(sun)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.cost.get("usd", 0)) < int(y.cost.get("usd", 0)))
	var ground := _ground(b, s.level)
	# Banners cost nothing but the way there. They come when the relay behind them would.
	var price := int((ground.cost if not ground.get("cost", {}).is_empty() else b.price("relay")).get("usd", 0)) if not ground.is_empty() else 0
	if not ground.is_empty() and (out.is_empty() or int(out[0].cost.get("usd", 0)) > price): return ground
	return out[0] if not out.is_empty() else last

## The Dawn Engine, one stage at a time, and only when that stage may really be built.
static func _sun(b: BuildSystem, level: int) -> Dictionary:
	if b.count("dawn_engine") == 0:
		if level < DawnEngine.SIREN_TO_BUILD or not DawnEngine.ground_won(): return {}
		return {"id": "sun0", "g": "star", "t": "Build the Dawn Engine", "cost": b.price("dawn_engine"), "key": "build_mode"}
	var x: Building = b.of_kind("dawn")[0] if not b.of_kind("dawn").is_empty() else null
	if x == null or x.level >= DawnEngine.LIT or DawnEngine.why_not_raise(x) != "": return {}
	return {"id": "sun%d" % x.level, "g": "star", "t": "Light the Dawn Engine" if x.level == DawnEngine.LIT - 1 else "Raise the Dawn Engine", "cost": x.data.upgrade_cost(x.level), "key": ""}

static func _ground(b: BuildSystem, level: int) -> Dictionary:
	var t := ""; var id := ""; var want := clampi(level - 1, 0, WANT_N.size() - 1)
	if Terrain.canyon():
		var z := b.front(); var best: float = Game.hud.front.best if Game.hud and Game.hud.front else z
		if z <= WANT_Z[want] + 1.0: return {}
		var o := Game.objectives; var k := o.taken if o else 9
		if o and o.held_line() > z - 6.0:
			if o.zone_locked() != "": return {}
			return {"id": "banner%d" % k, "g": "skull", "t": "Tear down %d banner%s: %s" % [o.banners_left(), "" if o.banners_left() == 1 else "s", o.zone_name()], "d": "At the red lights. Then the base grows", "cost": {}, "key": ""}
		t = ("Win back the %s" if z > best + 3.0 else "Push to the %s") % HudFront.zone(maxf(z - 24.0, Terrain.FRONT_MAX)); id = "ground%d" % roundi(z)
	else:
		var n := 0
		for r in b.of_kind("relay"):
			if r.connected: n += 1
		var far := level >= DawnEngine.SIREN_TO_BUILD and not DawnEngine.ground_won()
		if n >= WANT_N[want] and not far: return {}
		t = "Make the base bigger" if far else "Grow the base: relay %d of %d" % [n + 1, WANT_N[want]]; id = "ground%d" % n
	return {"id": id, "g": "flag", "t": t, "cost": b.price("relay"), "key": "build_mode"}

## The key that gets you there, "" while it would do something else: a pad changes tabs with the Siren button when building,
## and the build key would stop building.
func key_now() -> String:
	var key: String = goal.get("key", "")
	return "" if Game.player and Game.player.build_mode and (Pad.active or key == "build_mode") else key

func _reached(id: String) -> bool:
	var s := Game.siren; var b := Game.build
	if s == null or b == null: return false
	if id.begins_with("tier"): return s.unlocked >= int(id.trim_prefix("tier"))
	if id.begins_with("siren"): return s.level >= int(id.trim_prefix("siren"))
	if id.begins_with("hall"): return b.town_hall != null and b.town_hall.level >= int(id.trim_prefix("hall"))
	if id.begins_with("sun"): return not b.of_kind("dawn").is_empty() and b.of_kind("dawn")[0].level > int(id.trim_prefix("sun"))
	if id.begins_with("banner"): return Game.objectives != null and Game.objectives.taken > int(id.trim_prefix("banner"))
	if id.begins_with("ground"):
		var n := int(id.trim_prefix("ground"))
		return b.front() < n - 3.0 if Terrain.canyon() else b.of_kind("relay").size() > n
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
	var ready := f >= 1.0 and not cost.is_empty()
	UI.plate(ci, Rect2(x, 0, 392, 70), UI.PLUM if not ok else UI.GREEN, {"r": 20, "lip": 6.0, "wonk": 2.5, "seed": 52, "shine": false, "inset": UI.GOLD if ready and not ok else Color.TRANSPARENT, "inset_gap": 5.0})
	var c := Vector2(x + 38, 32)
	if not ok and (not cost.is_empty() or goal.has("f")):
		UI.ring(ci, c, 24, UI.PLUM_3, 5); UI.band(ci, c, 24, 5, -PI / 2, -PI / 2 + TAU * clampf(f, 0.0, 0.999), UI.GOLD)
	var gl: String = goal.g
	Glyphs.draw(ci, "check" if ok else gl, c, 32, UI.CREAM if ok else (UI.tier_color(int(gl.right(1)) - 1) if gl.begins_with("tier") else (UI.GOLD if gl in ["star", "crown"] else UI.RED)), 3.5)
	var key := key_now() if ready and not ok else ""; var room := 306.0 - (62.0 if key != "" else 0.0); var fs := 24
	while fs > 20 and UI.width(UI.steady(goal.t), fs, UI.black) > room: fs -= 1
	UI.text(ci, Vector2(x + 72, 21), goal.t, fs, UI.INK if ok else UI.CREAM, 0, UI.black)
	if ok: UI.text(ci, Vector2(x + 72, 47), "Done", 22, UI.INK)
	elif cost.is_empty():
		var ds := 22; var d: String = goal.get("d", "")
		while ds > 17 and UI.width(d, ds) > 306.0: ds -= 1
		UI.text(ci, Vector2(x + 72, 47), d, ds, UI.MUTE)
	else: UI.cost(ci, Vector2(x + 72, 48), cost, 21, UI.MUTE if not ready else UI.CREAM, 0, false)
	if key != "": UI.rich(ci, Vector2(x + 376, 32), "[%s]" % key, 24, UI.CREAM, 2)
