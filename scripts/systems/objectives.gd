class_name Objectives extends Node3D
## Reasons to leave the base. Two or three are open at a time, marked by a beam, on the radar and on the travel map: a wreck to
## strip, a core fissure, an enemy banner that drives the horde on until it is torn down, a crate to carry home, a crater to plug.
## The closer to the enemy, the better the prize, and every one that is taken sends the next one further out.
## What they give is carried: it counts once you are back inside the base and lies where you fell if you go down.
##
## In the canyon there are four zones between the village and the hill, each marked by three enemy flags. A zone is taken when they
## are down: somebody runs out and pulls them, in any order. The base reaches as far as the zones from the village on are ours, and
## nobody builds beyond that, relay or not. The first zone taken hands over the first gift, whichever it is. No other flags stand
## out there, so every one that looks like the enemy's can be pulled down.
##
## The host decides everything (cmd_), every machine shows it (ev_). Numbers: data/objectives.json.
signal changed
signal zone_taken(k: int)
signal banked(peer: int, loot: Dictionary)

## Where each zone starts, and what it is called.
static var ZONES: Array[float] = [-30.0, -52.0, -74.0, -96.0]  # Terrain.measure() moves them in a longer canyon.
const ZONE_NAMES: Array[String] = ["Meadow", "Pines", "Scrap yard", "Hilltop"]
const GIFTS: Array[String] = ["The watch posts shoot for you now", "The stone guardian slows the horde", "Two more watch posts shoot for you", "No land left for them. From now on they come through the portals"]
## What the next zone taken will give, said when somebody walks into one.
const PRIZES: Array[String] = ["its watch posts will shoot for you", "the stone guardian will slow the horde", "two more watch posts will shoot for you", "the second guardian will slow the Dread Towers"]
const COMPASS: Array[String] = ["North", "North-east", "East", "South-east", "South", "South-west", "West", "North-west"]
const REACH := 4.6
## The host allows for lag.
const SLACK := 5.0
const LOOKS := {
	"wreck": {"name": "Old wreck", "do": "strip the wreck", "glyph": "hammer", "color": Color("ffb45c")},
	"fissure": {"name": "Crystal fissure", "do": "break out the crystals", "glyph": "star", "color": Color("c77bff")},
	"raid": {"name": "Dread Flag", "do": "pull it down", "glyph": "skull", "color": Color("ff3b5c")},
	"crate": {"name": "Supply drop", "do": "pick it up", "glyph": "bag", "color": Color("5fc8ff")},
	"crater": {"name": "Open crater", "do": "plug the crater", "glyph": "warn", "color": Color("ff7a2e")},
	"banner": {"name": "Enemy flag", "do": "pull it down", "glyph": "skull", "color": Color("ff3b5c")},
	"bag": {"name": "What you dropped", "do": "pick it up", "glyph": "bag", "color": Color("ffe27a")},
}
const ROVING: Array[String] = ["wreck", "fissure", "raid", "crate", "crater"]

static var _cfg := {}
static func cfg() -> Dictionary:
	if _cfg.is_empty(): _cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/objectives.json"))
	return _cfg

## uid -> {uid, kind, pos, risk, zone (-1 outside the campaign), until (clock), loot}
var items: Dictionary[int, Dictionary] = {}
## How many zones of the canyon are ours.
var taken := 0
## The enemy zone the player of this machine stands in, -1 at home and on ground that is ours.
var near := -1
var _told := {}
## peer -> {res: amount} on their back, "crate": 1 with a supply drop.
var carried := {}
var clock := 0.0
## Objectives finished this run. Sends the next ones further out.
var done := 0
## Clock at which the guns' rally ends.
var rally_until := 0.0
## Plugged craters: {pos, until}. RingDirector asks shut().
var plugs: Array[Dictionary] = []
var _next := 1
var _next_at := 0.0
var _last_kind := ""
## Jobs opened so far: each has dice of its own.
var _opened := 0
var _last_pos := Vector3.INF
var _fresh := true
var _t := 0.0
var _near_t := 0.0
var _crater_t := 0.0
var _refill_t := 0.0
var _rally_on := false
var view: ObjectivesView
var recall: Recall
## Horde grid cells (8 m) whose walkers a Dread Banner drives on.
var driven := PackedInt32Array()

func _enter_tree() -> void: Game.objectives = self; add_to_group(RunSave.GROUP)
func _exit_tree() -> void:
	if Game.objectives == self: Game.objectives = null

func _ready() -> void:
	changed.connect(_drive)
	_next_at = float(cfg().first); _refill_t = float(cfg().refill)
	recall = Recall.new(); recall.name = "Recall"; add_child(recall)
	view = ObjectivesView.new(); view.name = "View"; view.sys = self; add_child(view)
	if Terrain.canyon(): _plant_banners()
	_update_nav.call_deferred()

# ---------------------------------------------------------------- questions

## Coins for a kill made by this player: 1 inside the base, up to 1.5 at the portal. HordeManager._share() may multiply with it.
static func danger_pay(peer: int) -> float:
	var who: Node3D = Game.players.get(peer) if peer > 0 and is_instance_valid(Game.players.get(peer)) else null
	return 1.0 if who == null else 1.0 + float(cfg().danger_pay) * SirenController.danger_at(who.global_position)

## Where the next zone nobody has taken begins. -INF once the canyon is ours, and on the round map.
func held_line() -> float: return ZONES[next_zone()] if Terrain.canyon() and next_zone() < ZONES.size() else -INF
## How far north the land is ours: up to the first zone with a flag in it, and to the foot of the hill once all are down.
func land_line() -> float: return ZONES[next_zone()] if next_zone() < ZONES.size() else Terrain.FRONT_MAX
## Flags still up in a zone.
func flags_in(k: int) -> int: return items.values().filter(func(o: Dictionary) -> bool: return o.zone == k).size()
## The one closest to home that is not ours yet.
func next_zone() -> int:
	for k in ZONES.size(): if flags_in(k) > 0: return k
	return ZONES.size()
func banners_left() -> int: return flags_in(next_zone())
func zone_name() -> String: return ZONE_NAMES[next_zone()] if next_zone() < ZONES.size() else ""
## The front line has moved: banners behind it are flattened, and a zone with none left is ours. Host only, by BuildSystem.
func overrun() -> void:
	if not Terrain.canyon() or not Net.is_host() or Game.build == null or RunSave.loading: return
	var line := Game.build.front()
	for k in ZONES.size():
		if flags_in(k) == 0: continue
		var left := 0
		for o: Dictionary in items.values():
			if o.zone != k: continue
			if o.pos.z > line: Net.broadcast(&"objectives", &"ev_flat", [o.uid])
			else: left += 1
		if left == 0: Net.broadcast(&"objectives", &"ev_zone", [k])

## Bonus fire rate of a turret here, from a rally and from an awake guardian. BuildPassives adds it.
func rate_at(p: Vector3) -> float:
	var out := float(cfg().rally) if _rally_on else 0.0
	for g in guardians(): if Vector2(g.x - p.x, g.z - p.z).length() < float(cfg().guardian.radius): out += float(cfg().guardian.rate); break
	return out
## The stone guardians that woke up for us.
func guardians() -> Array[Dictionary]:
	var w := Game.terrain.scenery.wall if Game.terrain and Game.terrain.scenery else null
	var out: Array[Dictionary] = []
	if w: for i in w.guardians.size(): if taken >= (2 if i == 0 else 4): out.append(w.guardians[i])
	return out
## Evil Towers reload this much slower while the second guardian stares at them.
func tower_rest() -> float: return float(cfg().tower_rest) if Terrain.canyon() and taken >= 4 else 1.0
## A Dread Banner drives on whoever runs past it. See HordeManager._haste.
func raids() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for o: Dictionary in items.values(): if o.kind == "raid": out.append(o.pos)
	return out
## Nothing climbs out here for a while.
func shut(x: float, z: float, r := 12.0) -> bool:
	for q in plugs: if Vector2(q.pos.x - x, q.pos.z - z).length() < r: return true
	return false
func shut_gate(x: float) -> bool: return Terrain.canyon() and plugs.any(func(q: Dictionary) -> bool: return absf(q.gate - x) < Land.gate_step * 0.46)

## Nearest thing to hold E at, for PlayerController. {} when there is none.
func use_target(p: Vector3, key: String) -> Dictionary:
	var best := {}; var bd := REACH
	for o: Dictionary in items.values():
		var d := Vector2(o.pos.x - p.x, o.pos.z - p.z).length()
		if d < bd: bd = d; best = o
	if best.is_empty(): return {}
	var more := "" if best.zone < 0 else "  (%s: %d left)" % [ZONE_NAMES[best.zone], flags_in(best.zone)]
	return {"kind": "goal", "text": "Hold %s to %s%s" % [key, LOOKS[best.kind].do, more], "hold": float(cfg().hold[best.kind]), "uid": best.uid}

func load_of(peer: int) -> Dictionary: return carried.get(peer, {})

# ---------------------------------------------------------------- names

## What people call this place: a zone of the canyon, or a side of the valley.
static func place(p: Vector3) -> String:
	if not Terrain.canyon(): return COMPASS[posmod(roundi(atan2(p.x, -p.z) / (TAU / 8.0)), 8)]
	if p.z > ZONES[0]: return "Village"
	for i in range(ZONES.size() - 1, -1, -1): if p.z <= ZONES[i]: return ZONE_NAMES[i]
	return ZONE_NAMES[0]
## uid -> name of every relay, each its own, without numbers.
static func relay_names(list: Array[Building]) -> Dictionary:
	var by := {}; var out := {}
	for b in list: by.get_or_add(place(b.position), []).append(b)
	for w: String in by:
		var l: Array = by[w]
		if Terrain.canyon(): l.sort_custom(func(a: Building, b: Building) -> bool: return a.position.x < b.position.x)
		else: l.sort_custom(func(a: Building, b: Building) -> bool: return a.position.length_squared() < b.position.length_squared())
		for i in l.size():
			var word := "Citadel" if l[i].data.id == "citadel" else "relay"; var tag := ""
			if l.size() > 1:
				if Terrain.canyon(): tag = ["left", "right"][i] if l.size() == 2 else ["left", "middle", "right", "far right"][mini(i, 3)]
				else: tag = ["near", "far"][i] if l.size() == 2 else ["near", "middle", "far", "outer"][mini(i, 3)]
			out[l[i].uid] = "%s %s%s" % [w, word, ", " + tag if tag != "" else ""]
	return out

# ---------------------------------------------------------------- commands (host)

func cmd_take(uid: int) -> void:
	if not Net.is_host() or not items.has(uid) or not GameState.active(): return
	var o := items[uid]; var peer := Net.cmd_sender; var who: Node3D = Game.players.get(peer)
	if who and (who.get("downed") or Vector2(who.global_position.x - o.pos.x, who.global_position.z - o.pos.z).length() > REACH + SLACK): return
	Net.broadcast(&"objectives", &"ev_taken", [uid, peer])
	if o.zone >= 0:
		if flags_in(o.zone) == 0: Net.broadcast(&"objectives", &"ev_zone", [o.zone])
		return
	carry(peer, o.loot)
	if o.kind == "bag": return
	Ambush.spring(o.kind, o.pos)
	done += 1; _next_at = maxf(_next_at, clock + GameState.rolls(["rest", done]).randf_range(cfg().gap[0], cfg().gap[1])); _last_pos = o.pos
	match o.kind:
		"raid": Net.broadcast(&"objectives", &"ev_rally", [float(cfg().rally_time)])
		"crater": Net.broadcast(&"objectives", &"ev_plug", [o.pos, float(cfg().plug_time)])

## Puts goods on a player's back; inside the base they count at once. False when this machine has nobody to carry them.
## quiet: coins off the grass, which come all the time.
func carry(peer: int, loot: Dictionary, quiet := false) -> bool:
	if not Net.is_host() or not is_instance_valid(Game.players.get(peer)): return false
	var got := {}
	for k: String in loot: if int(loot[k]) > 0: got[k] = int(loot[k])
	if got.is_empty(): return true
	Net.broadcast(&"objectives", &"ev_carry", [peer, _sum(load_of(peer), got), {} if quiet else got])
	return true
static func _sum(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b: out[k] = int(out.get(k, 0)) + int(b[k])
	return out

## Zones south of this line count as taken, without news: loaded runs, scripted set pieces.
func claim_to(z: float) -> void:
	if not Terrain.canyon() or not Net.is_host(): return
	for k in ZONES.size(): if z < ZONES[k] - 3.0 and flags_in(k) > 0: Net.broadcast(&"objectives", &"ev_zone", [k, true])

# ---------------------------------------------------------------- events (every machine)

func ev_new(uid: int, kind: String, pos: Vector3, risk: float, zone: int, left: float, loot: Dictionary) -> void:
	_next = maxi(_next, uid + 1)
	items[uid] = {"uid": uid, "kind": kind, "pos": pos, "risk": risk, "zone": zone, "until": clock + left, "loot": loot}
	view.show_item(items[uid], true); changed.emit()
	if zone < 0 and kind != "bag" and Game.hud and not Game.hud.guide.busy(): Game.hud.toast("%s: %s" % [LOOKS[kind].name, where(pos)], LOOKS[kind].color)
	if kind == "raid": Audio.play_at(&"dread_charge", pos, 4.0, 0.8)

## "north, 60 m out"
func where(p: Vector3) -> String:
	var side: String = ["left", "middle", "right"][HudFront.side_of(p)] if Terrain.canyon() else place(p).to_lower()
	return "%s, %d m out" % [side, maxi(0, roundi((Game.build.border_distance(p) if Game.build else 0.0) / 5.0) * 5)]

func ev_taken(uid: int, peer: int) -> void:
	if not items.has(uid): return
	var o := items[uid]; items.erase(uid)
	view.finish(o, peer); changed.emit(); GameState.stat(peer, "objectives")
	if o.zone < 0 and o.kind != "bag": Ambush.heard(o.pos)
	var left := flags_in(o.zone) if o.zone >= 0 else 0
	if left > 0 and Game.hud: Game.hud.toast("%s: %d flag%s left" % [ZONE_NAMES[o.zone], left, "" if left == 1 else "s"], LOOKS.banner.color)
func ev_flat(uid: int) -> void:
	if not items.has(uid): return
	var o := items[uid]; items.erase(uid); view.finish(o, 0); changed.emit()
func ev_gone(uid: int) -> void:
	if not items.has(uid): return
	view.drop(uid); items.erase(uid); changed.emit()

var _said_home := false
var _banked_t := -99.0
func ev_carry(peer: int, all: Dictionary, got: Dictionary) -> void:
	carried[peer] = all; changed.emit()
	if peer == Net.my_id() and got.is_empty() and Game.hud and all.get("usd", 0) > 0 and not _said_home:
		_said_home = true; Game.hud.toast("Gold from outside counts once you are home. Go down and you drop it", Color("ffe27a"))
	if peer == Net.my_id() and not got.is_empty() and Game.build and Game.build.border_distance(Game.player.global_position if Game.player else Vector3.ZERO) > 0.0 and Game.hud:
		Game.hud.toast("%s. Bring it to the base" % Economy.cost_text(got), Color("ffe27a"))
func ev_banked(peer: int) -> void:
	var l := load_of(peer); carried.erase(peer); banked.emit(peer, l); changed.emit()
	if l.is_empty(): return
	var who: Node3D = Game.players.get(peer)
	if is_instance_valid(who):
		if Game.fx: Game.fx.shockwave(who.global_position, 4.0, Color("ffe27a"), 0.5); Game.fx.text(who.global_position + Vector3.UP * 2.2, "+" + Economy.cost_text(l), Color("ffe27a"))
		Audio.play_at(&"harvest", who.global_position)
	if l.has("crate") and Game.player:
		# A supply drop has something for everybody.
		Game.player.weapons.refill(); Game.player.heal(1000.0)
		if Game.hud: Game.hud.toast("Supplies delivered: full ammo and health for everybody", LOOKS.crate.color)
	elif peer == Net.my_id() and Game.hud and clock - _banked_t > 6.0: _banked_t = clock; Game.hud.toast("Banked: " + Economy.cost_text(l), Color("8fd14f"))
## They went down: everything lies there now, as an item of its own.
func ev_fell(peer: int) -> void:
	carried.erase(peer); changed.emit()
	if peer == Net.my_id() and Game.hud: Game.hud.toast("You dropped what you carried. It lies where you fell", Color("e8423a"))

## Zone k is ours: its last flag is down.
func ev_zone(k: int, quiet := false) -> void:
	var was := taken
	for uid: int in items.keys(): if items[uid].zone == k: view.drop(uid); items.erase(uid)
	taken = range(ZONES.size()).filter(func(i: int) -> bool: return flags_in(i) == 0).size()
	near = -1 if near == k else near; view.zones(quiet); _refresh(); changed.emit()
	if quiet or taken <= was: return
	zone_taken.emit(k)
	if Game.hud: Game.hud.banner("%s TAKEN" % ZONE_NAMES[k].to_upper(), GIFTS[taken - 1], Color("8fd14f"), "flag", 4, &"front_push")

## Which zone am I in? The first step into one says whose land it is, how to take it and what for.
func _look_around() -> void:
	var p := Game.player; near = -1
	if p == null or not Terrain.canyon() or Game.build == null or Game.build.border_distance(p.global_position) <= 0.0: return
	for i in range(ZONES.size() - 1, -1, -1):
		if p.global_position.z <= ZONES[i]: near = i if flags_in(i) > 0 else -1; break
	if near < 0 or _told.has(near) or Game.hud == null or Game.hud.guide.busy() or (Game.bosses and Game.bosses.fighting()): return
	_told[near] = true; var n := flags_in(near)
	Game.hud.banner("ENEMY LAND: %s" % ZONE_NAMES[near].to_upper(), "Pull down %s to take it, and %s" % ["its last flag" if n == 1 else "its %d flags" % n, PRIZES[mini(taken, 3)]], Color("ffc93c"), "flag", 3, &"")

func ev_rally(seconds: float) -> void:
	rally_until = clock + seconds; _rally_on = true; _refresh()
	if Game.hud: Game.hud.banner("RALLY", "The guns fire %d%% faster for %d s" % [int(100.0 * cfg().rally), int(seconds)], Color("ffc93c"), "bolt", 3, &"")
func ev_plug(pos: Vector3, seconds: float) -> void:
	var gate := 0.0
	for x in Terrain.GATES: if absf(x - pos.x) < absf(gate - pos.x): gate = x
	plugs.append({"pos": pos, "until": clock + seconds, "gate": gate})
	if Game.hud: Game.hud.toast("Plugged. Nobody comes from %s for %d s" % ["that gate" if Terrain.canyon() else "there", int(seconds)], LOOKS.crater.color)
	view.plugged(pos, seconds)

## In the canyon a Dread Banner drives its whole lane, in the valley everything around it and on the way in.
func _drive() -> void:
	driven.clear()
	for p in raids():
		var side := HudFront.side_of(p)
		for c in HordeManager.HN * HordeManager.HN:
			var q := Vector3((c % HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0, 0, (c / HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0)
			if Terrain.canyon():
				if q.x > Land.at(Land.west, q.z) - 2.0 and q.x < Land.at(Land.east, q.z) + 2.0 and q.z < Terrain.FRONT and q.z > Terrain.TOP and HudFront.side_of(q) == side: driven.append(c)
			elif Vector2(q.x - p.x, q.z - p.z).length() < float(cfg().raid_reach) * 1.5: driven.append(c)

func _refresh() -> void: if Game.build: Game.build._after_change()

## A relay is down, but its ground holds a little longer. Called by BuildSystem on every machine.
func relay_fell(b: Building, dark := 0) -> void:
	if Game.hud == null or RunSave.loading: return
	var names := relay_names([b] as Array[Building])
	Game.hud.banner("%s DOWN" % String(names[b.uid]).to_upper(), ("%d machines lost power. Rebuild it" % dark if dark > 1 else "Rebuild it, or the base shrinks" if not Terrain.canyon() else "What it powered stands still"), Color("e8423a"), "flag", 4, &"front_lost")

# ---------------------------------------------------------------- running (host)

func _physics_process(dt: float) -> void:
	clock += dt
	# A supply drop is heavy: short sprints only.
	if load_of(Net.my_id()).has("crate") and Game.player: Game.player.stamina = minf(Game.player.stamina, 0.4)
	if _rally_on and clock >= rally_until: _rally_on = false; _refresh()
	if not plugs.is_empty(): plugs = plugs.filter(func(q: Dictionary) -> bool: return clock < q.until)
	if _fresh:
		# A run from before there were banners, or a bot's snapshot: the land it had stays its own.
		_fresh = false
		var far := INF
		if Game.build: for b in Game.build.of_kind("relay"): far = minf(far, b.position.z - BuildSystem.carry(b.data))
		if far < INF: claim_to(far)
	_near_t -= dt
	if _near_t <= 0.0 and GameState.active(): _near_t = 0.25; _look_around()
	if not Net.is_host() or not GameState.active(): return
	_t -= dt; _crater_t -= dt; _refill_t -= dt
	if _crater_t <= 0.0: _crater_t = float(cfg().crater_every); _climb()
	if _t > 0.0: return
	_t = 0.25
	_watch_carriers()
	for uid: int in items.keys():
		var o := items[uid]
		if o.zone < 0 and clock > o.until and not _someone_near(o.pos, 14.0): Net.broadcast(&"objectives", &"ev_gone", [uid])
	if _refill_t <= 0.0: _refill_t = float(cfg().refill); _refill()
	if GameState.phase == GameState.Phase.PLAYING and clock >= _next_at and roving() < want(): _open_one()

func roving() -> int: return items.values().filter(func(o: Dictionary) -> bool: return o.zone < 0 and o.kind != "bag").size()
func want() -> int: return int(cfg().active[clampi((Game.siren.level if Game.siren else 1) - 1, 0, 5)])

func _watch_carriers() -> void:
	for peer: int in carried.keys():
		var l := load_of(peer)
		if l.is_empty(): carried.erase(peer); continue
		var who = Game.players.get(peer)
		if not is_instance_valid(who) or not (who as Node3D).is_inside_tree():
			# Lost the line, or the host changed: it is kept for them.
			if not Net.may_return(peer): carried.erase(peer)
			continue
		var at: Vector3 = who.global_position
		if who.get("downed"):
			# Nobody can hold on to a heart with both hands on the ground.
			Net.broadcast(&"objectives", &"ev_fell", [peer])
			var out := Terrain.hold(at, 3.0)
			_add("bag", Vector3(out.x, Game.terrain.height_at(out.x, out.z), out.z), -1, 150.0, l)
		elif Game.build and Game.build.border_distance(at) <= 0.0:
			var pay := l.duplicate(); pay.erase("crate"); Economy.earn_all(pay)
			Net.broadcast(&"objectives", &"ev_banked", [peer])

func _someone_near(p: Vector3, r: float) -> bool:
	for q: Node3D in Game.players.values(): if is_instance_valid(q) and Vector2(q.global_position.x - p.x, q.global_position.z - p.z).length() < r: return true
	return false

func _add(kind: String, pos: Vector3, zone: int, left: float, loot: Dictionary) -> int:
	var uid := _next; _next += 1
	Net.broadcast(&"objectives", &"ev_new", [uid, kind, pos, SirenController.danger_at(pos), zone, left, loot])
	return uid

## Prize for a kind at this risk (0 at the edge of the base, 1 at the portal).
static func prize(kind: String, risk: float, level: int) -> Dictionary:
	var out := {}; var t: Dictionary = cfg().loot.get(kind, {}); var m := lerpf(cfg().near, cfg().far, clampf(risk, 0.0, 1.0))
	for k: String in t:
		var n := roundi(float(t[k][clampi(level - 1, 0, 5)]) * m)
		if n > 0: out[k] = n
	if kind == "crate": out.crate = 1
	return out

func _open_one() -> void:
	var kinds := ROVING.filter(func(k: String) -> bool: return k != _last_kind and not items.values().any(func(o: Dictionary) -> bool: return o.kind == k))
	if done == 0 and items.values().all(func(o: Dictionary) -> bool: return o.zone >= 0): kinds = ["wreck"]
	_opened += 1; var dice := GameState.rolls(["job", _opened]); GameState.mix(kinds, dice)
	for k: String in kinds:
		var at := find_spot(k, dice)
		if at == Vector3.INF: continue
		open(k, at); return
	_next_at = clock + 5.0
## Opens one now, at this place. Also for tests and set pieces.
func open(kind: String, at: Vector3) -> int:
	_last_kind = kind; _next_at = maxf(_next_at, clock + GameState.rolls(["gap", _opened]).randf_range(cfg().gap[0], cfg().gap[1]))
	return _add(kind, at, -1, float(cfg().lasts), prize(kind, SirenController.danger_at(at), Game.siren.level if Game.siren else 1))

## How far out the next one may lie, 0 at the edge of the base, 1 as far as it goes. Every one taken pushes it on.
func depth() -> float: return clampf(0.05 + 0.07 * done + 0.06 * ((Game.siren.level if Game.siren else 1) - 1), 0.0, 0.65)
func find_spot(kind: String, dice := RandomNumberGenerator.new()) -> Vector3:
	var b := Game.build; var t := Game.terrain
	if b == null or t == null: return Vector3.INF
	var pools := t.sources().duplicate() if kind == "crater" and not Terrain.canyon() else []
	GameState.mix(pools, dice)
	for k in 80:
		var d := clampf(depth() + dice.randf() * 0.35, 0.0, 1.0); var p := Vector3.ZERO
		if not pools.is_empty():
			var s: Vector4 = pools[k % pools.size()]; p = Vector3(s.x, 0, s.y)
			var gap := b.border_distance(p)
			if gap < 30.0 or gap > 60.0 + 110.0 * d: continue
		elif Terrain.canyon():
			var near := minf(b.front(), ZONES[0]) - 14.0
			var pz := lerpf(near, Terrain.DREAD + 5.0, d); p = Vector3(dice.randf_range(Land.at(Land.west, pz) + 7.0, Land.at(Land.east, pz) - 7.0), 0, pz)
			if absf(p.x) < 6.0 and kind != "crater": continue
		else:
			var a := dice.randf() * TAU; var r := 40.0; var want_gap := lerpf(24.0, 110.0, d)
			while r < Land.valley - 24.0 and b.border_distance(Vector3(sin(a), 0, cos(a)) * r) < want_gap: r += 4.0
			p = Vector3(sin(a), 0, cos(a)) * minf(r, Land.valley - 24.0)
		if not Terrain.inside(p.x, p.z, 6.0) or b.border_distance(p) < 10.0 or Terrain.on_spur(p.x, p.z, 4.0): continue
		if _last_pos != Vector3.INF and _last_pos.distance_to(p) < 30.0: continue
		if items.values().any(func(o: Dictionary) -> bool: return Vector2(o.pos.x - p.x, o.pos.z - p.z).length() < (16.0 if o.zone < 0 else 8.0)): continue  # The zone banners stand close together.
		if pools.is_empty() and k < 64 and not t.scenery.clear_spot(p.x, p.z, 3.0): continue
		p.y = t.height_at(p.x, p.z)
		return p
	return Vector3.INF

## Something climbs out of an open crater while the Siren calls and somebody is close enough to care.
func _climb() -> void:
	var h := Game.horde
	if h == null or h.relaxed or h.capacity_left() < 200 or (Game.bosses and Game.bosses.fighting()): return
	for o: Dictionary in items.values():
		if o.kind != "crater" or not _someone_near(o.pos, 60.0) or h.in_radius(o.pos, 14.0).size() >= int(cfg().crater_max): continue
		for k in 1 + (Game.siren.level if Game.siren else 1) / 2:
			var a := randf() * TAU; var id := h.spawn(Game.director._roll_tier(Game.siren.mix) if Game.director else 0, o.pos.x + cos(a) * 2.2, o.pos.z + sin(a) * 2.2)
			if id >= 0 and h.rise[id] <= 0.0: h.rise[id] = HordeManager.RISE; h.stun_t[id] = HordeManager.RISE

## Fissures and altars out there fill up again.
func _refill() -> void:
	var t := Game.terrain; var list := PackedInt32Array()
	for i in t.nodes.size():
		var n: Dictionary = t.nodes[i]
		if n.taken and n.res != "scr" and Game.build.border_distance(n.pos) > 4.0 and not _someone_near(n.pos, 20.0): list.append(i)
	if not list.is_empty(): Net.broadcast(&"terrain", &"ev_refilled", [list])

# ---------------------------------------------------------------- the zones

func _plant_banners() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = GameState.dice() * 13 + 7
	for k in ZONES.size():
		for lane in 3:
			var x := (lane - 1) * 33.0 + rng.randf_range(-3.0, 3.0); var z := ZONES[k] - rng.randf_range(12.0, 17.0)
			# The middle one stands beside the road.
			if lane == 1: x = Game.terrain.road_point(3, -z, 5.0 if Game.terrain.road_point(3, -z).x < 0.0 else -5.0).x if Game.terrain else 0.0
			var uid := _next; _next += 1
			var p := Vector3(x, Game.terrain.height_at(x, z) if Game.terrain else 0.0, z)
			items[uid] = {"uid": uid, "kind": "banner", "pos": p, "risk": 0.0, "zone": k, "until": INF, "loot": {}}
			view.show_item(items[uid], false)

## Wait until the other systems stand: the land around a banner is kept clear of nothing, but nobody builds on one.
func _update_nav() -> void:
	_refresh()

# ---------------------------------------------------------------- sharing and saving

func net_state() -> Dictionary:
	var rows := []
	for o: Dictionary in items.values(): rows.append([o.uid, o.kind, o.pos, o.risk, o.zone, o.until - clock if o.until != INF else -1.0, o.loot])
	var fail := []
	if Game.build: for f in Game.build.failing: fail.append([f.uid, f.z, f.center, f.border, f.until - Game.build.clock])
	return {"items": rows, "taken": taken, "carried": carried.duplicate(true), "rally": maxf(0.0, rally_until - clock), "fail": fail,
		"plugs": plugs.map(func(q: Dictionary) -> Array: return [q.pos, q.until - clock, q.gate])}
func net_apply(s: Dictionary) -> void:
	_fresh = false
	for uid: int in items.keys(): view.drop(uid, true)
	items.clear(); plugs.clear(); carried = s.carried.duplicate(true); taken = s.taken
	for r: Array in s.items:
		items[r[0]] = {"uid": r[0], "kind": r[1], "pos": r[2], "risk": r[3], "zone": r[4], "until": clock + r[5] if r[5] >= 0.0 or r[4] < 0 else INF, "loot": r[6]}
		_next = maxi(_next, r[0] + 1); view.show_item(items[r[0]], false)
	for q: Array in s.plugs: plugs.append({"pos": q[0], "until": clock + q[1], "gate": q[2]}); view.plugged(q[0], q[1])
	rally_until = clock + s.rally; _rally_on = s.rally > 0.0
	if Game.build:
		Game.build.failing.clear()
		for f: Array in s.fail: Game.build.failing.append({"uid": f[0], "z": f[1], "center": f[2], "border": f[3], "until": Game.build.clock + f[4]})
	view.zones(true); _refresh(); changed.emit()

func save_state() -> Dictionary: return {"done": done, "next": _next, "wait": _next_at - clock, "last": _last_kind, "opened": _opened, "refill": _refill_t}
func save_apply(s: Dictionary) -> void:
	done = s.done; _next = s.next; _next_at = clock + s.wait; _last_kind = s.last; _opened = s.get("opened", done); _refill_t = s.refill
