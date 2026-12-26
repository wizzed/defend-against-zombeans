class_name Beans
## Who you play. Every player picks a bean in the menu, each with one rule that changes how a run goes. Data: data/beans.json.
## A bean belongs to its player: what it cannot do, friends still can. In a weekly challenge everybody plays the bean of the week.
const FOREMAN_REACH := 20.0
const FOREMAN_RATE := 2.0
const SERGEANT_REACH := 25.0
const SERGEANT_HIT := 2.0
const SERGEANT_TAKE := 0.5
const SERGEANT_PRICE := 0.6
const COFFEE_HEAL := 2.0
const BOOM_EVERY := 3

static var all: Array[Dictionary] = []
static var by_id: Dictionary[String, Dictionary] = {}
## This player's bean in the run being played.
static var now := "plain"
static var _host := "plain"
static var _forced := ""

static func load_data() -> void:
	if not all.is_empty(): return
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/beans.json")).beans: all.append(d); by_id[String(d.id)] = d
static func known(id: Variant) -> String: load_data(); return String(id) if id is String and by_id.has(id) else "plain"
## The one picked in the menu. Scripted runs play the plain one unless they ask: --bean=lone.
static func chosen() -> String: return known(Game.arg("bean", "plain") if Game.automated() else str(Settings.get_v("bean")))
static func choose(id: String) -> void: Settings.set_v("bean", known(id)); Net.tell_bean()
static func title(id: String) -> String: return String(by_id[known(id)].name)

## s: the session, the same on every machine. The host's bean travels with it and with a save.
static func begin(s: Dictionary) -> void:
	_forced = Weekly.bean(int(s.get("seed", 0))); _host = known(s.get("talents", {}).get("bean", "plain"))
	now = _forced if _forced != "" else _host if Net.is_host() else chosen()
static func of(peer: int) -> String:
	if _forced != "": return _forced
	if peer == Net.my_id(): return now
	return _host if peer == 1 else known(Net.roster.get(peer, {}).get("bean", "plain"))
static func anybody(id: String) -> bool:
	if now == id: return true
	for peer: int in Game.players: if of(peer) == id: return true
	return false
## Nobody here is anything else: jobs this bean cannot do are nobody's.
static func everybody(id: String) -> bool:
	if now != id: return false
	for peer: int in Game.players: if of(peer) != id: return false
	return true
static func effects() -> Dictionary: load_data(); return by_id[now].mul
static func factor(peer: int, key: StringName) -> float: load_data(); return float(by_id[of(peer)].mul.get(String(key), 1.0))
## Why this player may not place that, "" when they may.
static func why_not(peer: int, d: BuildingData) -> String:
	load_data(); var id := of(peer)
	return "The %s builds no %s" % [title(id), {"turret": "turrets", "barracks": "barracks"}.get(d.kind, "such thing")] if d.kind in by_id[id].get("block", []) else ""
static func near(id: String, at: Vector3, reach: float) -> bool:
	for peer: int in Game.players:
		if of(peer) != id: continue
		var p: Node3D = Game.players[peer]
		if is_instance_valid(p) and not p.get(&"downed") and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < reach: return true
	return false
