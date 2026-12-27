class_name HudGoal extends HudPart
## The checklist in one quiet card under the tally: which one this is, and the step to do next (see Journey). It can be turned off:
## then only bosses are left on it.
## When all three are done there is a small thing worth doing at a time, and close to the boss how far it is; when the count is
## full, that somebody has to ring; while a boss lives, where to shoot it.
## It is worked out from the state of the run every time, so losing ground brings the ground back.
## It never blinks or beeps, and it gets out of the way while the line is breaking.
var goal := {}
var _s := Vector2.ZERO
var _tick := 0.0
var _t := 0.0
var _praised := {}
## Seconds the small thing on the card has stood there. It keeps its place for HOLD, or coins going up and down would swap it.
var _since := 0.0
const HOLD := 15.0

## "Runner" -> "Runners", "Armored Heavy" -> "Heavies": the last word, more than one.
static func more(n: String) -> String: var w := n.get_slice(" ", n.get_slice_count(" ") - 1); return w.trim_suffix("y") + "ies" if w.ends_with("y") else w + "s"
## Is it the enemy's banners that are asked for? Then they shine.
func for_banners() -> bool: return bool(goal.get("banner", false))

## {id, step: the number asked for, g: glyph, t: title, d: line below, n: words before the cost, cost, key: action that gets you there, f: progress 0..1}
## keep: the id of a small thing that may stay although another one would do as well.
static func pick(keep := "") -> Dictionary:
	var s := Game.siren; var b := Game.build
	if s == null or b == null: return {}
	if GameState.phase == GameState.Phase.BOSS:
		var c := Game.bosses.colossus if Game.bosses else null
		if not is_instance_valid(c): return {"id": "boss", "g": "horns", "t": "Get ready", "d": "Something big is on its way", "cost": {}, "key": ""}
		return {"id": "boss", "g": "horns", "t": "The Colossus hunts you" if c.seen() == Game.player and Game.player else "It hasn't noticed you", "d": aim(c), "cost": {}, "key": ""}
	var big := beast()
	if big: return {"id": "beast", "g": "horns", "t": "Stop the %s" % big.display_name, "d": aim(big), "cost": {}, "key": ""}
	if Game.bosses and Game.bosses.called: return {"id": "beast", "g": "horns", "t": "Get ready", "d": "Something big is on its way", "cost": {}, "key": ""}
	if GameState.waiting(): return {"id": "ring", "g": "horns", "t": "Ring the Siren", "d": HudCounter.soon(), "cost": {}, "key": "siren_console"}
	var j := Game.journey; var last := {"id": "count", "g": "crown", "t": "Finish the count", "d": "%s to go" % UI.commas(GameState.goal - GameState.kills), "cost": {}, "key": "", "f": GameState.kills / float(maxi(1, GameState.goal))}
	if j == null or s.dead: return last
	for i in j.jobs().size():
		if j.is_done(i): continue
		var x := _way(j.jobs()[i], b, s); x.id = "job%d_%d" % [j.at, i]; return x
	var out := last if GameState.gates() >= GameState.boss_count() else _fill(j)
	var small := {} if _leg() > NEAR else _pick_small(keep)
	return out if small.is_empty() else small
static func _fill(j: Journey) -> Dictionary:
	var from := GameState.boss_at(GameState.gates() - 1) if GameState.gates() > 0 else 0; var to := GameState.boss_at(GameState.gates())
	return {"id": "fill%d" % j.at, "g": "horns", "t": "Ready for the boss", "d": "%s more, then ring for it" % UI.commas(maxi(0, to - GameState.kills)), "cost": {}, "key": "", "f": clampf((GameState.kills - from) / float(maxi(1, to - from)), 0.0, 1.0)}

## The biggest one that is up, the same that the bar at the top shows.
static func beast() -> BigEnemy:
	var out: BigEnemy = null
	if Game.bosses: for x: BigEnemy in Game.bosses.active: if is_instance_valid(x) and not x.dead and (out == null or x.max_hp > out.max_hp): out = x
	return out
## Where to shoot it, by what is open right now. What opens only for a moment goes first.
static func aim(x: BigEnemy) -> String:
	if PokerBean.trick(): return "Smallest number = the real one"
	if x.exposed("Throat"): return "Shoot her throat, now!"
	if x.exposed("Horn"): return "Shoot the horn, now!"
	if x.exposed("Lamp"): return "Shoot the lamp, now!"
	if x is Colossus and range(Colossus.PELT[2]).any(func(k: int) -> bool: return x.exposed("Rock%d" % k)): return "Dodge the boulders or shoot them!"
	if x.exposed("Bomb0") or x.exposed("Bomb1") or x.exposed("Bomb2"): return "Shoot the bombs!"
	if x.exposed("Crown"): return "Shoot the eyes and the crown" if x.exposed("Eyes") else "Shoot the crown, now!"
	if x.exposed("Heart"): return "Shoot the heart"
	if x.exposed("KneeL") or x.exposed("KneeR"): return "Shoot its glowing knees"
	if x.exposed("Eyes"): return "Shoot her eyes" if x.kind == "broodmother" else "Shoot its eyes"
	return "Shoot the horn when it glows" if x.kind == "dreadnought" else "Shoot it"

# ---------------------------------------------------------------- small things on the long way to a boss

## Past this share of the way there the boss is the goal.
const NEAR := 0.85
## 0..1 between the last boss and the next, or the end.
static func _leg() -> float:
	var k := GameState.gates(); var from := GameState.boss_at(k - 1) if k > 0 else 0; var to := GameState.boss_at(k) if k < GameState.boss_count() else GameState.goal
	return (GameState.kills - from) / float(maxi(1, to - from))
## How far they have come. The game counts all of it anyway.
static func have(id: String) -> int:
	var b := Game.build; var p := Game.player
	if b == null or p == null or p.weapons == null: return 0
	match id:
		"small_hall": return floori(b.town_hall.ratio() * 100.0) if is_instance_valid(b.town_hall) else 100
		"small_crate": return b.of_kind("ammo").size()
		"small_gun": return p.weapons.owned.size()
		"small_mark": return p.weapons.owned.reduce(func(n: int, w: String) -> int: return maxi(n, p.weapons.level(w)), 1)
		"small_wall": return b.of_kind("wall").size()
		"small_find": return int(GameState.stats.values().reduce(func(n: float, q: Dictionary) -> float: return n + float(q.get("objectives", 0.0)), 0.0))
		"small_heads": return int(GameState.stats.get(Net.my_id(), {}).get("headshots", 0.0))
	return 0
## What is worth doing now, best first. Every stretch asks for a little more. Mostly for the player's own hands: guns and trips,
## not ever more turrets.
static func smalls() -> Array[Dictionary]:
	var out: Array[Dictionary] = []; var b := Game.build; var p := Game.player; var k := GameState.gates() + 1
	if b == null or p == null or p.weapons == null: return out
	var add := func(id: String, step: int, g: String, t: String, more: Dictionary) -> void:
		var n := have("small_" + id)
		if n < step: out.append({"id": "small_" + id, "step": step, "g": g, "t": t, "d": "%d of %d" % [n, step], "cost": {}, "key": ""}.merged(more, true))
	add.call("hall", 70, "house", "Mend the Town Hall", {"d": "%d%% left. Use the wrench" % have("small_hall"), "f": have("small_hall") / 100.0})
	add.call("crate", 1, "bag", "Build an ammo crate", {"cost": b.price("ammo_crate"), "key": "build_mode"})
	var gun := Guide.first_gun(); var last: String = p.weapons.owned[-1] if not p.weapons.owned.is_empty() else ""
	if gun: add.call("gun", k + 2, "bag", "Get the %s" % gun.name, {"n": "Armory", "cost": SeedTwist.gun_cost(gun)})
	if last != "" and not p.weapons.next_cost(last).is_empty(): add.call("mark", mini(k + 1, WeaponData.MAX_MK), "up", "%s to %s" % [DB.weapon(last).name, WeaponData.mark(p.weapons.level(last) + 1)], {"n": "Armory", "cost": p.weapons.next_cost(last)})
	add.call("wall", 4, "cat4", "Have 4 walls", {"n": "%d of 4" % have("small_wall"), "cost": b.price("wood_wall"), "key": "build_mode"})
	var trip := _trip()
	if not trip.is_empty(): add.call("find", k * 2, trip.g, trip.t, {"d": trip.d})
	add.call("heads", k * 25, "zed", "Land %d headshots" % (k * 25), {"f": have("small_heads") / (k * 25.0)})
	return out
## The nearest thing to go and get outside.
static func _trip() -> Dictionary:
	var o := Game.objectives; var best := {}; var low := INF
	if o == null: return best
	for x: Dictionary in o.items.values():
		var pos: Vector3 = x.pos; var d := pos.distance_squared_to(Game.player.global_position)
		if x.zone < 0 and x.kind != "bag" and d < low: low = d; best = x
	if best.is_empty(): return best
	var look: Dictionary = Objectives.LOOKS[best.kind]; return {"g": look.glyph, "t": "Get to the %s" % (look.name if best.kind == "raid" else String(look.name).to_lower()), "d": o.where(best.pos).left(1).to_upper() + o.where(best.pos).substr(1)}
## The one that stands there, else one that can be paid right now, else one that costs nothing, else one to save for.
static func _pick_small(keep: String) -> Dictionary:
	var list := smalls()
	for x in list: if x.id == keep or x.id == "small_hall": return x
	for x in list: if not x.cost.is_empty() and Economy.can_afford(x.cost): return x
	for x in list: if x.cost.is_empty(): return x
	return list[0] if not list.is_empty() else {}

## The next step towards a job: what it costs, which key gets there and how far it is.
static func _way(job: Array, b: BuildSystem, s: SirenController) -> Dictionary:
	var w := Journey.words(job); var m := Journey.measure(job); var out := {"id": "", "g": w.g, "t": w.t, "d": "", "cost": {}, "key": ""}; var n: Variant = job[1]
	match String(job[0]):
		"guns", "big":
			# In small steps, each with the price of the next one: eight at once is a wall for somebody with 7 gold.
			var to := Journey.rung(m[0], m[1]); out.t = Journey.words([job[0], to]).t; out.step = to; out.n = "%d of %d" % [m[0], to]; out.key = "build_mode"
			out.cost = _cheapest(b, Journey.cfg().big if job[0] == "big" else DB.buildings.keys().filter(func(id: String) -> bool: return DB.buildings[id].kind == "turret"))
		"build": out.cost = b.price(n); out.key = "build_mode"
		"wall": out.n = "%d of %d" % m; out.cost = b.price("wood_wall"); out.key = "build_mode"
		"relay": out.n = "%d of %d" % m; out.cost = b.price("relay"); out.key = "build_mode"
		"gun": out.n = "Armory"; var next := Guide.first_gun(); out.cost = SeedTwist.gun_cost(next) if next else {}; out.d = "At the Armory" if out.cost.is_empty() else ""
		"mark":
			# The gun that is closest to it.
			var best := ""; var w_ := Game.player.weapons if Game.player else null
			if w_: for id: String in w_.owned: if best == "" or w_.level(id) >= w_.level(best): best = id
			out.n = "Armory"; out.cost = w_.next_cost(best) if best != "" else {}; out.d = "At the Armory" if out.cost.is_empty() else ""
			if best != "" and not out.cost.is_empty(): out.t = "%s to %s" % [DB.weapon(best).name, WeaponData.mark(w_.level(best) + 1)]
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

static func _cheapest(b: BuildSystem, ids: Array) -> Dictionary:
	var out := {}
	for id: String in ids: var c := b.price(id); if out.is_empty() or int(c.get("usd", 0)) < int(out.get("usd", 0)): out = c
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

## The next piece of land: pull down its flags, they shine meanwhile. On the round map a relay makes the base bigger.
static func _ground(b: BuildSystem, far := false) -> Dictionary:
	if not Terrain.canyon():
		var n := Journey.relays(); return {"g": "flag", "t": "Make the base bigger" if far else "Grow the base: relay %d" % (n + 1), "cost": b.price("relay"), "key": "build_mode"}
	var o := Game.objectives
	if o == null or o.banners_left() <= 0: return {"g": "flag", "t": "All the land is yours", "d": "Keep it", "cost": {}, "key": ""}
	return {"g": "flag", "banner": true, "t": "Pull down %d red flag%s" % [o.banners_left(), "" if o.banners_left() == 1 else "s"], "d": "In the %s, see your map" % o.zone_name(), "cost": {}, "key": ""}

## The key that gets you there, "" while it would do something else: a pad changes tabs with the Siren button when building,
## and the build key would stop building.
func key_now() -> String:
	var key: String = goal.get("key", "")
	return "" if Game.player and Game.player.build_mode and (Pad.active or key == "build_mode") else key

func _reached(was: Dictionary) -> bool:
	var j := Game.journey; var b := Game.build; var id: String = was.get("id", "")
	if j == null or b == null: return false
	if id.begins_with("small"): return have(id) >= int(was.get("step", 0))
	if id.begins_with("job"):
		var q := id.trim_prefix("job").split("_"); var i := int(q[1])
		return int(q[0]) == j.at and (j.is_done(i) or (was.has("step") and int(Journey.measure(j.jobs()[i])[0]) >= int(was.step)))
	return false
static func _same(a: Dictionary, b: Dictionary) -> bool: return a.get("id", "") == b.get("id", "") and a.get("step", 0) == b.get("step", 0)

func _process(dt: float) -> void:
	clock += dt; _t -= dt; _since += dt; _tick = maxf(0.0, _tick - dt)
	var h := Game.hud
	if h == null or h.guide.busy() or h.guide.tip_on(): visible = false; return
	if _t <= 0.0 and _tick <= 0.0:
		_t = 0.25; var g := pick(goal.get("id", "") if _since < HOLD else "")
		if not Settings.get_v("checklist") and not g.get("id", "") in ["boss", "beast", "ring"]: g = {}; goal = {}
		# Praised once, then on to the next.
		if not goal.is_empty() and not _same(g, goal) and not _same(_praised, goal) and _reached(goal): _tick = 2.5; _praised = goal
		else:
			if not _same(g, goal): _since = 0.0
			goal = g; _praised = {}
	# The boss breaks the line by itself: that is no reason to hide where to shoot it.
	var on: bool = GameState.active() and not goal.is_empty() and (h.front.state != HudFront.BREAK or GameState.phase == GameState.Phase.BOSS or goal.get("id", "") == "beast") and not (Game.player and Game.player.downed)
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 170, 22); visible = _s.x > 0.02
	# The tally slides away for The Colossus: move up into its place.
	position.y = 222.0 - clampf(h.counter._away.x, 0.0, 1.0) * 194.0
	visible = visible and not goal.is_empty()
	if visible: paint(dt, 30.0 if _tick > 0.0 or absf(_s.y) > 0.02 else 5.0)

func _draw() -> void:
	if goal.is_empty(): return
	var ci := get_canvas_item(); var x := (minf(_s.x, 1.05) - 1.0) * 470.0; var ok := _tick > 0.0; var cost: Dictionary = goal.cost
	var f: float = goal.get("f", 1.0)
	for k: String in cost:
		if int(cost[k]) > 0: f = minf(f, float(Economy.bank.get(k, 0)) / float(cost[k]))
	var ready := f >= 1.0 and not cost.is_empty(); var j := Game.journey; var y := 30.0 if j else 0.0
	UI.soft(ci, Rect2(x, 0, 392, 70 + y), UI.PLUM if not ok else UI.GREEN, {"r": 20, "lip": 6.0, "wonk": 2.5, "seed": 52, "shine": false, "inset": UI.GOLD if ready and not ok else Color.TRANSPARENT, "inset_gap": 5.0})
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
	# A long name matters more than the key everybody knows by then.
	if key != "" and UI.width(UI.steady(goal.t), 18, UI.black) > room: key = ""; room = 306.0
	while fs > 18 and UI.width(UI.steady(goal.t), fs, UI.black) > room: fs -= 1
	UI.text(ci, Vector2(x + 72, 21 + y), goal.t, fs, UI.INK if ok else UI.CREAM, 0, UI.black)
	if ok: UI.text(ci, Vector2(x + 72, 47 + y), "Done", 22, UI.INK)
	elif cost.is_empty():
		var ds := 22; var d: String = goal.get("d", "")
		while ds > 17 and UI.width(d, ds) > room: ds -= 1
		UI.text(ci, Vector2(x + 72, 47 + y), d, ds, UI.MUTE)
	else:
		var n: String = goal.get("n", ""); var nw := UI.text(ci, Vector2(x + 72, 47 + y), n, 21, UI.MUTE) + 16.0 if n != "" else 0.0
		UI.cost(ci, Vector2(x + 72 + nw, 48 + y), cost, 21, UI.MUTE if not ready else UI.CREAM, 0, false)
	if key != "": UI.rich(ci, Vector2(x + 376, 32 + y), "[%s]" % key, 24, UI.CREAM, 2)
