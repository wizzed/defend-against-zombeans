class_name Journey extends Node
## The checklists of a run. Every stretch up to a boss has one with a name, a reason and three easy steps that show a new player what
## to do next; the last one ends with The Colossus. HudGoal shows one step at a time, the pause screen the whole list with how to do it.
## Nobody is forced: a chapter ends when its boss falls, done or not. All three jobs done pays a purse, once.
## The host ticks the jobs off (a job stays done even if the thing is lost later), everybody shows them. Words and numbers: data/journey.json.
signal ticked(i: int)

static var _cfg := {}
static func cfg() -> Dictionary:
	if _cfg.is_empty(): _cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey.json"))
	return _cfg
## The chapters of the run being played, in order. One more than there are mini-bosses.
static func road() -> Array:
	return cfg()["taste" if GameState.goal < 100_000 else "short" if GameState.goal < GameState.GOAL else "full" if GameState.goal == GameState.GOAL else "long"]
static func chapter(k: int) -> Dictionary: return cfg().chapters[road()[clampi(k, 0, road().size() - 1)]]

## The chapter the ticks below belong to.
var at := 0
## A bit per job of this chapter.
var got := 0
## Chapters whose purse was paid, one bit each.
var paid := 0
## This machine: the chapter that has been announced.
var _told := -1
var _t := 0.0

func _enter_tree() -> void: Game.journey = self
func _exit_tree() -> void: if Game.journey == self: Game.journey = null

func now() -> Dictionary: return chapter(at)
func jobs() -> Array: return now().jobs
func is_done(i: int) -> bool: return (got >> i) & 1 == 1
func ready_for_boss() -> bool: return got == (1 << jobs().size()) - 1

# ---------------------------------------------------------------- jobs

static func _built(ids: Array) -> int:
	var n := 0; for id: String in ids: n += Game.build.count(id)
	return n
static func relays() -> int: return Game.build.of_kind("relay").filter(func(r: Building) -> bool: return r.connected).size()
## [how far, how much] of a job.
static func measure(job: Array) -> Array:
	var b := Game.build; var s := Game.siren; var n: Variant = job[1]
	if b == null or s == null: return [0, 1]
	# What nobody here can do is nobody's job.
	if Beans.everybody("lone") and (String(job[0]) in ["guns", "big"] or job[1] is String and DB.building(job[1]) != null and DB.building(job[1]).kind == "turret") or Beans.everybody("foreman") and String(job[0]) in ["gun", "mark"]: return [1, 1]
	match String(job[0]):
		"guns": return [b.of_kind("turret").size(), int(n)]
		"big": return [_built(cfg().big), int(n)]
		"build": return [b.count(n), 1]
		"wall": return [b.of_kind("wall").size(), int(n)]
		"relay": return [relays(), int(n)]
		# The best of the crew counts.
		"gun": return [_guns(func(peer: int) -> int: return Game.gadgets.loadout(peer).weapons.size() - 1), int(n)]
		"mark": return [_guns(func(peer: int) -> int: return Game.gadgets.loadout(peer).weapons.reduce(func(m: int, w: String) -> int: return maxi(m, Game.gadgets.mk_of(peer, w)), 1)), int(n)]
		"tier": return [s.unlocked, int(n)]
		"siren": return [s.level, int(n)]
		"hall": return [b.town_hall.level if b.town_hall else 0, int(n)]
		"auto": return [int(Game.auto != null and Game.auto.on(StringName(n))), 1]
		"jobs": return [Automation.JOBS.filter(func(j: StringName) -> bool: return Game.auto != null and Game.auto.on(j)).size(), int(n)]
		"ground": return [Game.objectives.taken if Game.objectives else 0, int(n)] if Terrain.canyon() else [relays(), int(cfg().relays[int(n)])]
		"dawn": return [b.of_kind("dawn")[0].level if not b.of_kind("dawn").is_empty() else 0, int(n)]
	return [0, 1]
static func _guns(f: Callable) -> int:
	var best := 0
	if Game.gadgets: for peer: int in Game.players: best = maxi(best, f.call(peer))
	return best
## A big number is reached in small steps: the next one after this many.
const STEPS: Array[int] = [2, 4, 8, 15, 25, 40, 55, 70, 90]
static func rung(have: int, of: int) -> int:
	for n in STEPS: if n > have: return mini(n, of)
	return of
static func met(job: Array) -> bool: var m := measure(job); return m[0] >= m[1]
## {g: glyph, t: words}
static func words(job: Array) -> Dictionary:
	var n: Variant = job[1]
	match String(job[0]):
		"guns": return {"g": "cat5", "t": "Have %d turrets" % n}
		"big": return {"g": "cat5", "t": "Have %d big turrets" % n}
		"wall": return {"g": "cat4", "t": "Have %d walls" % n}
		"relay": return {"g": "cat3", "t": "Have %d relays" % n}
		"gun": return {"g": "bag", "t": "Buy a new gun" if int(n) == 1 else "Buy %d new guns" % n}
		"mark": return {"g": "up", "t": "Upgrade a gun to %s" % WeaponData.mark(int(n))}
		"build": return {"g": "hammer", "t": "Build the %s" % DB.building(n).name}
		"tier": return {"g": "tier%d" % n, "t": "Call %s" % HudGoal.more(DB.tiers[int(n) - 1].name)}
		"siren": return {"g": "horn", "t": "Siren to level %d" % n}
		"hall": return {"g": "house", "t": "Town Hall to level %d" % n}
		"auto": return {"g": "gear", "t": {"collect": "Get help picking up coins", "repair": "Get help repairing", "rebuild": "Get help rebuilding", "upgrade": "Get help upgrading", "siren": "Get help with the Siren"}[String(n)]}
		"jobs": return {"g": "gear", "t": "Get every helper"}
		"ground":
			# Zones fall in any order: the one that is next has a name, the ones after it are a number.
			var o := Game.objectives
			if Terrain.canyon() and o and o.taken == int(n) - 1: return {"g": "flag", "t": "Take the %s: %d flag%s" % [o.zone_name(), o.banners_left(), "" if o.banners_left() == 1 else "s"]}
			return {"g": "flag", "t": ("Take %d of %d enemy areas" % [int(n), Objectives.ZONES.size()]) if Terrain.canyon() else "Grow the base: %d relays" % int(cfg().relays[int(n)])}
		"dawn": return {"g": "star", "t": "Build the Dawn Engine" if int(n) <= 1 else "Light the Dawn Engine"}
	return {"g": "star", "t": ""}

## How it is done, in one short line. For the list on the pause screen.
static func how(job: Array) -> String:
	var n: Variant = job[1]; var canyon := Terrain.canyon()
	match String(job[0]):
		"guns": return "Press [build_mode] and pick a turret. It shoots for you."
		"big": return "[build_mode], then a sniper, coil, mortar or laser turret."
		"wall": return "Press [build_mode], pick a wall and drag a row of them."
		"relay": return "[build_mode], then the relay. It powers machines around it."
		"gun": return "Walk up to the Armory and press [interact]."
		"mark": return "At the Armory, pick your gun and press Upgrade."
		"build": return "Press [build_mode] and find it on the shelves."
		"tier": return "Open the Siren with [siren_console] and unlock it. They pay more."
		"siren": return "Open the Siren with [siren_console]. Louder means more gold."
		"hall": return "Press [build_mode], point at the Town Hall, then [build_upgrade]."
		"auto": return "Press [build_mode] and build the %s." % DB.building({"collect": "scavenger_hub", "repair": "repair_bay", "rebuild": "repair_bay", "upgrade": "auto_upgrader", "siren": "siren_keeper"}[String(n)]).name
		"ground": return "Run out and pull down the red flags on your map." if canyon else "[build_mode], then relays close to the edge of the base."
		"dawn": return "Own all the land, then build it from the last shelf." if canyon else "Grow the base, then build it from the last shelf."
	return ""

# ---------------------------------------------------------------- the host

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	if not GameState.active() or Game.build == null or Game.siren == null: return
	_tell()
	if not Net.is_host(): return
	var k := mini(GameState.gates(), road().size() - 1); var bits := got if k == at else 0; var js: Array = chapter(k).jobs
	for i in js.size(): if met(js[i]): bits |= 1 << i
	if k == at and bits == got: return
	var full := bits == (1 << js.size()) - 1; var pay := 0
	if full and (paid >> k) & 1 == 0:
		pay = purse(k); Economy.earn("usd", pay)
	Net.broadcast(&"journey", &"ev_road", [k, bits, paid | (1 << k) if pay > 0 else paid, pay])
## What a chapter pays when all of it is done: a few seconds of what the village earns, never less than a floor.
static func purse(k: int) -> int:
	var least: Array = cfg().least; var low := float(least[mini(k, least.size() - 1)]) * lerpf(1.0, GameState.price_share(), 0.7)
	var v := maxf(low, Game.bosses.income() * float(cfg().purse) if Game.bosses else 0.0); return maxi(10, int(snappedf(v, pow(10.0, maxf(1.0, floorf(log(v) / log(10.0)) - 1.0)))))
func ev_road(k: int, bits: int, paid_: int, pay: int) -> void:
	var fresh := bits & ~got if k == at else bits; at = k; got = bits; paid = paid_
	for i in jobs().size(): if (fresh >> i) & 1 == 1: ticked.emit(i)
	if pay > 0 and Game.hud:
		Game.hud.toast("%s: all done. +$%s" % [now().t, Economy.short(pay)], UI.GOLD); Audio.play(&"milestone", -8.0, 1.15)
## Every machine says it for itself, as soon as the first steps are over and nothing big is on the screen.
func _tell() -> void:
	var h := Game.hud
	if h == null or h.guide == null or h.guide.busy() or RunSave.loading or GameState.phase != GameState.Phase.PLAYING: return
	if not Settings.get_v("checklist"): return
	if _told == at or at != mini(GameState.gates(), road().size() - 1): return
	# Halfway through (joined, loaded): no news.
	var late := _told < 0 and (at > 0 or GameState.kills > 0.5 * GameState.boss_at(0)) and Game.hud.goal != null; _told = at
	if not late: h.banner(String(now().t).to_upper(), now().why, UI.GOLD, now().g, 4)

func net_state() -> Dictionary: return {"at": at, "got": got, "paid": paid, "v": int(cfg().v)}
func net_apply(s: Dictionary) -> void: at = int(s.get("at", 0)); got = int(s.get("got", 0)) if int(s.get("v", 1)) == int(cfg().v) else 0; paid = int(s.get("paid", 0)); _told = at
