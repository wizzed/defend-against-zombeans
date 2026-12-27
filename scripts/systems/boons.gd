class_name Boons extends Node
## The crew's level, 1 to 30, and the cards that come with it. The level is read from GameState.xp, never stored: saves and
## late joiners need no care. Every level gives health and damage, some deal cards: the crew picks one of
## three boons for the rest of the run. This node deals them, runs the vote and holds what was taken. What a boon does is
## data (data/boons.json): "mul" are factors, "add" are sums, both for a card of grade I. Later hands are of a higher grade
## and do more, see effect(). The sentence on the card is filled in from the same numbers, see text().
##
## Every other system reads them through a few functions that are neutral while nothing is taken:
##   Boons.mult(&"gun_rate")      a factor, 1.0 without boons
##   Boons.plus(&"squad")         a sum, 0.0 without boons
## and the helpers under "readings" for boons that need to know more. New boon: a line in the data, a read where it
## matters, a line in scripts/tests/test_boons.gd.
##
## Host decides, everybody sees it (ev_). The same seed deals the same cards: a run draws all of them at the start.
signal offered
signal voted
signal taken_changed(id: String)
## The bounty of the player at this machine broke; it stood at this many kills.
signal broke(kills: int)
## The crew went up to this level, and this much health came with it. Not for a run that was joined or loaded.
signal leveled(level: int, health: float)

## Experience (owner's rule, December 2026): every kill gives some, each kind its own, and more the tougher it has become. The crew
## shares it. What a player shoots counts in full and times the bounty, what the village shoots counts VILLAGE.
const XP_TIER: Array[float] = [10.0, 16.0, 28.0, 45.0, 80.0]
const XP_GRADE: Array[float] = [1.0, 2.0, 4.0, 30.0]  ## Plain, giant, titan, elite.
const XP_TOUGH := 0.5     ## Twice the health is 1.41 times the experience.
const XP_VILLAGE := 0.35
const XP_BOSS := 0.5      ## Of the step to the next level.
## The bounty: kills in a row by one player, none more than BOUNTY_T seconds after the one before. [from this many kills, experience x]
const BOUNTY_T := 1.5
const BOUNTY: Array = [[0, 1.0], [10, 1.25], [25, 1.5], [60, 2.0], [150, 2.5], [400, 3.0]]
## What a level adds by itself to the damage of a player's guns: 1.7 times as much at level 30. The rest is what everybody picks, see STATS.
const DAMAGE := 0.025
## And to the damage of every turret (owner's rule, December 2026: turrets grow with the player): 2.45 times at level 30. Guns with
## all their picks stay ahead, 3.2 times. Only 2% for the levels past 30.
const TOWERS := 0.05
const TOWERS_BEYOND := 0.02
## What a kill is worth on average by the time of a level, measured in full games (tools/fit_xp.py): [level, experience]. The hard
## games give more, because their zombeans get tougher. Whoever keeps the bounty going is ahead of the kills in LEVELS.
const RATE_EASY: Array = [[1, 9.0], [20, 9.0], [30, 20.0]]
const RATE_HARD: Array = [[1, 6.0], [5, 7.5], [11, 15.0], [18, 24.0], [30, 32.0]]
## Kills an even game has at each level, for a goal of a million. need() makes experience of them.
const LEVELS: Array[int] = [0, 1_000, 1_700, 2_500, 3_800, 5_500, 7_500, 9_700, 12_200, 15_000, 21_000, 27_600, 35_000, 42_700, 51_000,
	60_000, 71_500, 84_800, 100_000, 115_500, 132_000, 150_000, 177_000, 210_000, 250_000, 293_000, 343_000, 400_000, 530_000, 700_000]
## The levels that deal a hand of cards when the last one is 30, see card_level(). The place in this list is the number of the hand, which saves remember.
const CARDS_AT: Array[int] = [2, 4, 7, 10, 13, 16, 19, 22, 25, 28, 30]
## Health a level adds, as a share of what a bean has without a vest: 1.6 times as much at level 30.
const HEALTH := 0.02
## Levels past 30, which only veteran talents open, add this much health and damage.
const BEYOND := 0.01
## First level of each grade of cards. The same card is worth this much more: its good side, and the price of a risky one.
const GRADES: Array[int] = [1, 10, 20]
const GOOD: Array[float] = [1.0, 1.5, 2.1]
const BAD: Array[float] = [1.0, 1.2, 1.4]
## As far as one card goes. LEAST for factors that shrink something, MOST for everything that grows.
const LEAST := {"hurt": 0.5, "armor": 0.1, "runner_speed": 0.55, "siren_cost": 0.65, "overdrive_wait": 0.3, "gadget_wait": 0.4, "build_cost": 0.75, "player_hp": 0.4, "wall_hp": 0.5}
const MOST := {"jump": 1.8, "cold_lead": 0.6, "shambler_pop": 0.7, "cashback": 0.5, "porcupine": 0.5}
## As far as cards, talents and a twisted seed go together: a card never pushes a factor below this.
const FLOOR := {"hurt": 0.35, "armor": 0.1, "runner_speed": 0.5, "siren_cost": 0.5, "overdrive_wait": 0.2, "gadget_wait": 0.25, "build_cost": 0.6, "player_hp": 0.4, "wall_hp": 0.35}
const CARDS := 3
## Coins for three other cards, once per pick, by hand.
const REROLL: Array[int] = [250, 600, 2_000, 4_000, 12_000, 30_000, 80_000, 150_000, 400_000, 900_000, 2_000_000]
## Seconds a crew has to vote, and seconds without a touch on the controls after which the cards pick themselves.
const VOTE := 15.0
const AFK := 25.0
## Bosses, new Siren levels and First Light have the stage to themselves for this long.
const QUIET := 6.0
## How likely each rarity is, in the first hand and in the last.
const WEIGHT := {"common": [1.0, 0.35], "rare": [0.45, 1.0], "epic": [0.2, 1.3]}
const TRADE := "trade"
## Pops, fires and chills handled per tick. A crowd that dies at once goes off like a string of crackers, not in one frame.
const BUDGET := 24
const BACKLOG := 96
const STILL_POPS := 3

static var all: Array[Dictionary] = []
static var by_id: Dictionary[String, Dictionary] = {}
static var _mul: Dictionary[StringName, float] = {}
static var _add: Dictionary[StringName, float] = {}
## Quick answers for the hot paths of the horde.
static var always := false  ## Deal even in a test run.
static var shocking := false
static var thorny := false

## peer -> [kills in a row, seconds left]. The host knows everybody's, a guest only its own.
var streaks: Dictionary[int, Array] = {}
var _told_t := 0.0; var _told := {}
var _tough := PackedFloat64Array(); var _tough_t := 0.0
## The crew's level. Follows the experience, see _rise().
var level := 1
## Taken so far, in order, of which grade, and when (run seconds).
var taken: Array[String] = []
var grades: Array[int] = []
var times: Array[float] = []
## The cards on the table, empty when there is nothing to pick. n is the number of the hand.
var offer: Array[String] = []
var offer_n := -1
var offer_t := 0.0
var rerolled := false
## peer -> card 0..2
var votes: Dictionary[int, int] = {}
## The next hand that was not dealt yet.
var next := 0

var _deal: Array = []      ## one list of cards per hand
var _spare: Array[String] = []
var _dealt_for := 0
## Just joined: the level the others have is no news.
var _joining := false
var _quiet := QUIET
var _still := 0.0
var _shot := 0; var _jack := 0
var _pops: Array[Array] = []  ## [kind, point, radius, amount, peer]
var _wall_t := 0.0; var _near_t := 0.0

func _enter_tree() -> void:
	Game.boons = self; load_data(); _forget(); _sum()
func _exit_tree() -> void:
	_forget()
	if Game.boons == self: Game.boons = null

static func load_data() -> void:
	if not all.is_empty(): return
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/boons.json"))
	assert(rows is Array, "Bad JSON: data/boons.json")
	for d: Dictionary in rows: all.append(d); by_id[String(d.id)] = d

func _ready() -> void:
	GameState.kills_milestone.connect(func(_k: int) -> void: _hush())
	_listen.call_deferred()
	# Measuring: --boons=none turns them off, --boons=all or a list of ids takes them at the start.
	var want := Game.arg("boons", "")
	# Tests of other systems count coins and shots: no surprises there. test_boons sets always.
	if want == "none" or (Game.flag("test") and want == "" and not always): next = CARDS_AT.size()
	elif want != "":
		for d in all:
			if want == "all" or String(d.id) in want.split(","): taken.append(String(d.id)); times.append(0.0); grades.append(clampi(int(Game.arg("grade", "1")), 1, 3))
		_spread.call_deferred()
		_sum()
func _listen() -> void:
	if Game.siren: Game.siren.level_changed.connect(func(_l: int) -> void: _hush()); Game.siren.unlocked_changed.connect(func(_n: int) -> void: _hush())
	if Game.bosses: Game.bosses.miniboss_started.connect(func(_b: BigEnemy) -> void: _hush())
	if Game.dawn: Game.dawn.lit_up.connect(_hush)
	if Game.build: Game.build.removed.connect(_wall_fell); Game.build.removed.connect(func(_b: Building, _d: bool) -> void: _cache = {}); Game.build.built.connect(func(_b: Building) -> void: _cache = {})
func _hush() -> void: _quiet = QUIET

static func _forget() -> void:
	_mul.clear(); _add.clear(); shocking = false; thorny = false; _cache = {}

# ---------------------------------------------------------------- levels

## Experience that makes this level in the run being played.
## With a higher last level the same road is cut into more steps: the last one always takes as much as level 30 does without.
static func need(l: int) -> int:
	var want := [GameState.goal, top()]
	if _road_of != want:
		_road_of = want; _road.clear(); var n := top()
		for q in n: var u := 1.0 + q * (LEVELS.size() - 1.0) / (n - 1.0); _road.append(roundi(lerpf(_need(floori(u + 0.0001)), _need(ceili(u - 0.0001)), clampf(u - floorf(u + 0.0001), 0.0, 1.0)) * 0.1) * 10)
	return _road[clampi(l, 1, _road.size()) - 1]
static var _road: Array[int] = []; static var _road_of := []
## The last level of this run: 30, and up to 100 with veteran talents.
static func top() -> int: return LEVELS.size() + int(plus(&"levels"))
## The level that deals a hand: spread over however many levels there are.
static func card_level(n: int) -> int: return ceili(1.0 + (CARDS_AT[clampi(n, 0, CARDS_AT.size() - 1)] - 1.0) * (top() - 1.0) / (LEVELS.size() - 1.0) - 0.0001)
static func _need(l: int) -> int:
	l = clampi(l, 1, LEVELS.size()); var per := RATE_EASY if GameState.easy() else RATE_HARD; var k := 1
	while l > int(per[k][0]): k += 1
	return roundi(GameState.mile(LEVELS[l - 1]) * remap(l, per[k - 1][0], per[k][0], per[k - 1][1], per[k][1]) * 0.1) * 10
static func level_of(xp: float) -> int:
	need(1); return clampi(_road.bsearch(int(xp), false), 1, _road.size())
## How far it is to the next level, 0..1. 1 at the top.
static func progress(xp: float) -> float:
	var l := level_of(xp); var a := need(l)
	return 1.0 if l >= top() else clampf((xp - a) / maxf(1.0, need(l + 1) - a), 0.0, 1.0)
## The experience a run from before there was any would have by now: the same level, as far on the way to the next.
static func from_kills(kills: int) -> float:
	var l := 1
	while l < LEVELS.size() and kills >= GameState.mile(LEVELS[l]): l += 1
	if l >= LEVELS.size(): return _need(l)
	var a := GameState.mile(LEVELS[l - 1]); return lerpf(_need(l), _need(l + 1), clampf((kills - a) / maxf(1.0, GameState.mile(LEVELS[l]) - a), 0.0, 0.99))
## Tests of guns and prices count hits and coins: nobody levels up there.
static func learning() -> bool: return not Game.flag("test") or always or Game.flag("xp")
## What a kind gives right now: its own worth, more the more health they are born with.
func xp_of(h: HordeManager, t: int, g := 0) -> float:
	if _tough_t <= 0.0 or _tough.is_empty():
		_tough_t = 0.5; _tough.resize(5)
		for k in 5: _tough[k] = pow(maxf(1.0, h.birth_hp(k) / DB.tiers[k].hp), XP_TOUGH)
	return XP_TIER[t] * XP_GRADE[g] * _tough[t]
## Host: one kill. Whoever shot it keeps the bounty going, the village never does.
func earn(h: HordeManager, i: int, src: int) -> void:
	if not learning() or not GameState.active(): return
	var peer := h.last_hit[i]; var by := XP_VILLAGE * mult(&"xp_village")
	if src == HordeManager.Src.PLAYER and peer > 0: by = bounty_worth(_streak(peer, h.many[i]))
	GameState.xp += xp_of(h, h.tier[i], h.grade(i)) * h.many[i] * HordeManager.KILLS[h.tier[i]] * by * mult(&"xp")
## Host: a boss is worth half a level.
func boss_down() -> void:
	# Half a level of thirty, whatever the last one is.
	var l := clampi(roundi(1.0 + (level - 1.0) * (LEVELS.size() - 1.0) / (top() - 1.0)), 1, LEVELS.size() - 1)
	if learning() and level < top(): GameState.xp += (_need(l + 1) - _need(l)) * XP_BOSS * mult(&"xp") * mult(&"xp_boss")

# ---------------------------------------------------------------- what every bean picks

## At every level that deals no cards each bean picks two different ones of these for itself, always the same six (owner's rule,
## December 2026). Nobody votes and nothing runs out: what is not picked waits. [id, name, icon, colour, what one is worth, most, words]
const STATS: Array = [["hp", "Health", "heart", Color("#e8423a"), 0.04, 999, "%s%%"], ["speed", "Move speed", "boots", Color("#6cc3ff"), 0.015, 20, "%s%%"], ["dmg", "Gun damage", "target", Color("#ff8f4a"), 0.03, 999, "%s%%"],
	["rate", "Attack speed", "rifle", Color("#ffc93c"), 0.02, 25, "%s%%"], ["ammo", "Max ammo", "bag", Color("#c9b0ff"), 0.1, 20, "%s%%"], ["regen", "Healing", "leaf", Color("#8fd46a"), 0.002, 25, "%s%%/s"]]
const PER_LEVEL := 2
## With more levels than 30 there are more picks, so each is worth a little less.
static func stat_step(k: int) -> float: return snappedf(float(STATS[k][4]) * minf(1.0, sqrt((LEVELS.size() - 1.0) / (top() - 1.0))), 0.0001)
static func stat_at(id: String) -> int: return STATS.find_custom(func(q: Array) -> bool: return q[0] == id)
static func stat_sum(list: Array, id: String) -> float: return (list.count(id) + (list.count("reload") if id == "ammo" else 0)) * stat_step(stat_at(id))  # "reload" is what older saves call it.
static func stat_words(k: int, v: float) -> String: return "+" + STATS[k][6] % str(snappedf(v * 100.0, 0.1)).trim_suffix(".0")
## Picks that the crew's level has brought so far.
func stat_all() -> int:
	var n := level - 1
	for q in CARDS_AT.size(): if card_level(q) <= level: n -= 1
	return n * PER_LEVEL
func stat_left(list: Array) -> int: return maxi(0, stat_all() - list.size())
## Why this one cannot be picked now, or nothing. The two of a level are different ones.
static func stat_no(list: Array, id: String) -> String:
	var k := stat_at(id)
	return "No such thing" if k < 0 else "At its best" if list.count(id) >= int(STATS[k][5]) else "Picked" if list.size() % PER_LEVEL == 1 and list[-1] == id else ""
func cmd_stat(id: String) -> void:
	if not Net.is_host() or Game.gadgets == null or not GameState.active(): return
	var l: Dictionary = Game.gadgets.loadout(Net.cmd_sender); var list: Array = l.get_or_add("stats", [])
	if stat_left(list) == 0 or stat_no(list, id) != "": return
	list.append(id); Net.send_to(Net.cmd_sender, &"boons", &"ev_stats", [list.duplicate(), id])
signal stat_picked(id: String)
func ev_stats(list: Array, id: String) -> void:
	var p := Game.player
	if p == null: return
	var was := p._max_hp(); p.stats.assign(list); _sum(); p.grow(p._max_hp() - was)
	if id != "": stat_picked.emit(id)
static func _mine() -> Array: return Game.player.stats if is_instance_valid(Game.player) else []
## Host: what a friend's own picks make of their damage and fire rate, against those of the player at this machine.
static func stat_against(peer: int, id: String) -> float:
	if peer == Net.my_id() or Game.gadgets == null: return 1.0
	return (1.0 + stat_sum(Game.gadgets.loadout(peer).get("stats", []), id)) / (1.0 + stat_sum(_mine(), id))

# ---------------------------------------------------------------- the bounty

func _streak(peer: int, by := 1) -> int:
	var s: Array = streaks.get_or_add(peer, [0, 0.0]); s[0] += by; s[1] = bounty_time(); return s[0]
## The talent Long Bounty gives it another half second.
static func bounty_time() -> float: return BOUNTY_T + (0.5 if _long else 0.0)
static var _long := false
static func bounty_mult(n: int) -> float:
	var m := 1.0
	for q: Array in BOUNTY: if n >= int(q[0]): m = q[1]
	return m
## With what Hot Streak makes of it.
static func bounty_worth(n: int) -> float: return 1.0 + (bounty_mult(n) - 1.0) * mult(&"xp_bounty")
## The bounty of the player at this machine: [kills, seconds left].
func bounty() -> Array: return streaks.get(Net.my_id(), [0, 0.0])
func _count_down(dt: float) -> void:
	_tough_t -= dt
	for peer: int in streaks.keys():
		var s := streaks[peer]; s[1] -= dt
		if s[1] > 0.0: continue
		streaks.erase(peer)
		if peer == Net.my_id(): broke.emit(int(s[0]))
	if not Net.online or not Net.is_host(): return
	# Everybody sees their own bar, ten times a second at most.
	_told_t -= dt
	if _told_t > 0.0: return
	_told_t = 0.1
	for peer: int in streaks:
		if peer == 1 or _told.get(peer, 0) == streaks[peer][0] or not Net.roster.has(peer): continue
		_told[peer] = streaks[peer][0]; Net.send_to(peer, &"boons", &"ev_bounty", [streaks[peer][0], streaks[peer][1]])
	for peer: int in _told.keys(): if not streaks.has(peer): _told.erase(peer)
func ev_bounty(n: int, t: float) -> void: streaks[Net.my_id()] = [n, minf(t, bounty_time())]
## What the crew's level makes of a bean's own health.
static func vigor() -> float: return 1.0 + _gain(HEALTH)
static func _gain(each: float) -> float: var l: int = Game.boons.level if Game.boons else 1; return each * (mini(l, LEVELS.size()) - 1) + BEYOND * maxi(0, l - LEVELS.size())
## And of the damage of whatever a bean fires.
static func might() -> float: return 1.0 + _gain(DAMAGE)
## And of whatever a turret fires.
static func towers() -> float: var l: int = Game.boons.level if Game.boons else 1; return 1.0 + TOWERS * (mini(l, LEVELS.size()) - 1) + TOWERS_BEYOND * maxi(0, l - LEVELS.size())

## Every machine by itself: all of them have the same experience. The new health comes filled.
func _rise() -> void:
	var l := level_of(GameState.xp)
	if l == level and not _joining: return
	var up := l > level and not _joining; var p := Game.player; var was := p._max_hp() if p else 0.0
	level = l; _joining = false
	var more := p._max_hp() - was if p else 0.0
	if p and p.is_node_ready(): p.grow(more)
	if not up: return
	# A hand of cards has a sound of its own.
	if not range(CARDS_AT.size()).any(func(n: int) -> bool: return card_level(n) == l) or _busy(): Audio.play(&"upgrade", -8.0)
	leveled.emit(l, more)

# ---------------------------------------------------------------- what a card does

## Grade of a hand, 1 to 3.
static func grade_of(n: int) -> int:
	var l := CARDS_AT[clampi(n, 0, CARDS_AT.size() - 1)]; var g := 1
	while g < GRADES.size() and l >= GRADES[g]: g += 1
	return g
## Grade of a card that was taken.
func grade(i: int) -> int: return grades[i] if i < grades.size() else 1
## Cards from before there were grades are grade I.
func _plain() -> void: while grades.size() < taken.size(): grades.append(1)

## What a card of this grade does: {"mul": {key: factor}, "add": {key: sum}}, rounded to what its sentence says.
static func effect(id: String, g := 1) -> Dictionary:
	var d: Dictionary = by_id.get(id, {}); var out := {"mul": {}, "add": {}}; g = clampi(g, 1, GOOD.size()) - 1
	for k: String in d.get("mul", {}):
		var v := snappedf(1.0 + (float(d.mul[k]) - 1.0) * (BAD if k in d.get("bad", []) else GOOD)[g], 0.01)
		out.mul[k] = maxf(v, LEAST.get(k, 0.1)) if v < 1.0 else minf(v, MOST.get(k, INF))
	for k: String in d.get("add", {}):
		var v := float(d.add[k])
		# "Every 6th" gets better by getting smaller. Whole things round up, shares go by the hundredth.
		if k == "gun_pop": out.add[k] = maxf(2.0, roundf(v / GOOD[g]))
		elif v >= 1.0: out.add[k] = ceilf(v * GOOD[g] - 0.001)
		else: out.add[k] = minf(snappedf(v * GOOD[g], 0.01), MOST.get(k, INF))
	return out

static var _texts := {}
static var _token: RegEx
## The sentence on a card. The data has places for the numbers: {key} as it is, {key%} in percent, {key#} as in "6th",
## {key|one|many} the word that goes with the number.
static func text(id: String, g := 1) -> String:
	var at := "%s%d" % [id, g]
	if _texts.has(at): return _texts[at]
	if _token == null: _token = RegEx.create_from_string("\\{(\\w+)([%#]?)(?:\\|([^|}]*)\\|([^}]*))?\\}")
	var t := String(by_id.get(id, {}).get("text", "")); var e := effect(id, g); var out := t
	for m in _token.search_all(t):
		var k := m.get_string(1); var factor: bool = e.mul.has(k); var v: float = e.mul[k] if factor else e.add.get(k, 0.0); var s := ""
		if m.get_string(3) != "": s = m.get_string(3) if v == 1.0 else m.get_string(4)
		elif m.get_string(2) == "%": s = "%d%%" % roundi((absf(v - 1.0) if factor else v) * 100.0)
		elif m.get_string(2) == "#": s = "%d%s" % [int(v), {1: "st", 2: "nd", 3: "rd"}.get(int(v) % 10, "th") if int(v) / 10 % 10 != 1 else "th"]
		else: s = str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
		out = out.replace(m.get_string(), s)
	_texts[at] = out
	return out
## "Long Nails", "Long Nails II".
static func title(id: String, g := 1) -> String: return String(by_id[id].name) + ("" if g <= 1 else " " + WeaponData.roman(g))

# ---------------------------------------------------------------- readings

static func mult(key: StringName) -> float: return _mul.get(key, 1.0)
static func plus(key: StringName) -> float: return _add.get(key, 0.0)

## More zombies per bullet for a gun.
static func pierce(w: WeaponData) -> int: return int(plus(&"pistol_pierce")) if w.cat == "sidearm" else 0
static func pellets(w: WeaponData) -> int: return int(plus(&"pellets")) if w.cat == "shotgun" else 0
## The gun's own ricochet with the boon's on top.
static func bounce(w: WeaponData) -> Dictionary:
	var own: Dictionary = w.fx.get("ricochet", {}); var n := int(plus(&"bounce"))
	if n == 0 or w.mode == "rail": return own
	if own.is_empty(): return {"n": n, "range": 8.0, "frac": 0.6}
	var more := own.duplicate(); more.n = int(own.n) + n
	return more
## What bullets leave behind. e is the effect of one trigger pull, see HordeManager._hit_effect.
static func shot_effect(e: Dictionary, w: WeaponData) -> void:
	if plus(&"hot_lead") > 0.0 and not e.has("burn"): e.burn = [w.volley() * 0.4, plus(&"hot_lead")]
	if plus(&"cold_lead") > 0.0 and not e.has("slow"): e.slow = [plus(&"cold_lead"), 2.0]
	if plus(&"acid_lead") > 0.0 and not e.has("acid"): e.acid = [plus(&"acid_lead"), 3.0]
	linger(e)
## The talents of the elements: hotter and longer, for whatever a gun leaves behind.
static func linger(e: Dictionary) -> void:
	if e.has("burn"): e.burn = [e.burn[0] * mult(&"burn_power"), minf(8.0, e.burn[1] + plus(&"burn_time"))]
	if e.has("slow"): e.slow = [e.slow[0], minf(8.0, e.slow[1] + plus(&"slow_time"))]
	if e.has("acid"): e.acid = [e.acid[0], minf(8.0, e.acid[1] + plus(&"acid_time"))]
## The element of a gun, as the talents name them.
const ELEMENT := {"flamethrower": &"fire_guns", "autoflak": &"fire_guns", "grenadelauncher": &"fire_guns", "rocketpod": &"fire_guns", "cryo": &"frost_guns", "autopistol": &"frost_guns",
	"plasmasmgs": &"storm_guns", "pulsedmr": &"storm_guns", "arccannon": &"storm_guns", "railgun": &"storm_guns", "laserchain": &"storm_guns", "acidhose": &"acid_guns", "magnum": &"acid_guns"}
const CLASS := {"pistol": &"pistol", "revolvers": &"pistol", "magnum": &"pistol", "autopistol": &"pistol", "pump": &"shotgun", "doublebarrel": &"shotgun", "autoflak": &"shotgun", "scrapsmg": &"smg", "vector": &"smg", "plasmasmgs": &"smg",
	"carbine": &"rifle", "marksman": &"rifle", "pulsedmr": &"rifle", "sniper": &"sniper", "railgun": &"sniper", "flamethrower": &"sprayer", "cryo": &"sprayer", "acidhose": &"sprayer", "grenadelauncher": &"heavy", "minigun": &"heavy", "rocketpod": &"heavy", "arccannon": &"heavy", "laserchain": &"heavy"}
static func gun_mult(id: String) -> float: return (mult(ELEMENT[id]) if ELEMENT.has(id) else 1.0) * (mult(StringName(CLASS[id] + "_dmg")) if CLASS.has(id) else 1.0) * steady(Net.my_id(), id)
static func gun_rate(id: String) -> float: return (mult(StringName(CLASS[id] + "_rate")) if CLASS.has(id) else 1.0) * (0.7 if tip("cold_blood", id) else 1.0)
## The big talents at the tips each change one class of guns.
const TIP := {"showdown": &"pistol", "point_blank": &"shotgun", "let_it_rain": &"smg", "full_power": &"rifle", "cold_blood": &"sniper", "flood_gates": &"sprayer", "walking_fortress": &"heavy"}
static func tip(what: String, id: String, peer := 0) -> bool: return CLASS.get(id, &"") == TIP[what] and (Talents.has(what) if peer == 0 else Talents.of(peer, what))
## Those of them that are simply more damage.
static func steady(peer: int, id: String) -> float: return 1.8 if tip("cold_blood", id, peer) else 1.35 if tip("walking_fortress", id, peer) else 1.0
## Host: a gun's damage in somebody else's hands, for what the host reckons itself: rockets, grenades, lightning.
static func gun_of(peer: int, id: String) -> float:
	var k := mult(&"gun_damage"); var key: StringName = ELEMENT.get(id, &"")
	if peer == Net.my_id(): return k * gun_mult(id)
	k *= Beans.factor(peer, &"gun_damage") / Beans.factor(Net.my_id(), &"gun_damage") * stat_against(peer, "dmg")
	return k / Talents.factor(Net.my_id(), &"gun_damage") * Talents.factor(peer, &"gun_damage") * (Talents.factor(peer, key) if key != &"" else 1.0) * (Talents.factor(peer, StringName(CLASS[id] + "_dmg")) if CLASS.has(id) else 1.0) * steady(peer, id)
## What one of your shots does more to this one: bosses, and whoever burns, freezes or melts already.
static func prey(h: HordeManager, id: int) -> float:
	if id <= -2: return mult(&"boss_guns")
	if id < 0 or h == null: return 1.0
	return (mult(&"prey_burn") if h.burn_t[id] > 0.0 else 1.0) * (mult(&"prey_slow") if h.slow_t[id] > 0.0 else 1.0) * (mult(&"prey_acid") if h.acid_t[id] > 0.0 else 1.0)
## Room the host leaves a client on top of what its guns can do, see HordeManager._hit_limits.
static func room(peer: int) -> float:
	var k := 1.0; var me := Net.my_id()
	for key: StringName in [&"gun_damage", &"gun_rate"]: k *= Beans.factor(peer, key) / Beans.factor(me, key)
	# The cards that look at the moment: in the air, standing still, a rested gun, the end of a magazine, a loud Siren.
	k *= loud(_loud_guns) * (1.0 + plus(&"air_shot")) * (1.0 + plus(&"still_rate")) * (1.0 + plus(&"last_rounds")) * maxf(1.0, plus(&"first_shot"))
	k *= stat_against(peer, "dmg") * stat_against(peer, "rate")
	return k * might() * Talents.room(peer) * mult(&"gun_rate") * mult(&"gun_damage") * mult(&"head") * (1.0 + 0.5 * (plus(&"pistol_pierce") + plus(&"bounce")) + 0.15 * plus(&"pellets") + (0.5 if Talents.kits.get(peer, {}).has("spark_plugs") else 0.0))

## Burning and slowed at the same time.
static func shock(h: HordeManager, id: int) -> float: return mult(&"shock") if h.burn_t[id] > 0.0 and h.slow_t[id] > 0.0 else 1.0
static func tier_speed(t: int) -> float: return mult(&"runner_speed") if t == 1 else 1.0
## What this zombie had when it was born.
static func full(h: HordeManager, i: int) -> float: return h.birth_hp(h.tier[i], h.grade(i)) * h.many[i]
## Coins for one kill. HAZARD is every death nobody aimed: traps, fire and pops.
static func pay(src: int) -> float: return mult(&"coins") * (mult(&"trap_coins") if src == HordeManager.Src.HAZARD else 1.0)
## A price with this many coins off. Rare parts stay.
static func cheaper(cost: Dictionary, key: StringName) -> Dictionary:
	var k := mult(key)
	if k == 1.0 or not cost.has("usd"): return cost
	var out := cost.duplicate(); out.usd = int(snappedf(float(cost.usd) * k, 5.0 if cost.usd < 10000 else 100.0))
	return out
static func cashback(cost: Dictionary) -> void:
	if plus(&"cashback") > 0.0: Economy.earn("usd", float(cost.get("usd", 0)) * plus(&"cashback"))
static func wall_hp(d: BuildingData) -> float: return mult(&"wall_hp") if BuildSystem.is_wall(d) else 1.0

const TOWER := {TurretRig.Fx.BULLET: &"tower_bullet", TurretRig.Fx.FLAME: &"tower_flame", TurretRig.Fx.FROST: &"tower_frost", TurretRig.Fx.RAIL: &"tower_rail", TurretRig.Fx.ARC: &"tower_arc", TurretRig.Fx.SHELL: &"tower_shell", TurretRig.Fx.LASER: &"tower_laser"}
## Stats of a turret, right after they were read from the data.
static func tune(r: TurretRig) -> void:
	r.reach *= mult(&"turret_reach"); var k := mult(TOWER[r.fx]); r.shot *= k; r.claim *= k
	if r.fx == TurretRig.Fx.SHELL: r.aoe *= mult(&"shell_size")
	elif r.fx == TurretRig.Fx.ARC: r.jumps += int(plus(&"arc_jumps"))
static var _loud_guns := 0.0; static var _loud_towers := 0.0; static var _booms := false
## What a card about a loud Siren makes of it: nothing while it hums, all of `most` when it screams.
static func loud(most: float) -> float: return 1.0 + most * clampf((Game.siren.speed() - 1.0) / (SirenController.HURRY[-1].y - 1.0), 0.0, 1.0) if most > 0.0 and Game.siren else 1.0
## Coins for what a player shoots in a long row, see the card Hot Hands.
func streak_pay(src: int, peer: int) -> float: return 1.0 + plus(&"streak_coins") if src == HordeManager.Src.PLAYER and int(streaks.get(peer, [0])[0]) >= STREAK_AT else 1.0
const STREAK_AT := 60
## Fire rate of a turret standing here, asked twice a second.
static func turret_rate(eye: Vector3) -> float:
	var k := mult(&"turret_rate") * loud(_loud_towers) * (Beans.FOREMAN_RATE if Beans.near("foreman", eye, Beans.FOREMAN_REACH) else 1.0); var near := plus(&"near_rate"); var last := plus(&"last_stand")
	if near > 0.0:
		for p: Node3D in Game.players.values():
			if is_instance_valid(p) and Vector2(p.global_position.x - eye.x, p.global_position.z - eye.z).length() < 20.0: k *= 1.0 + near; break
	if last > 0.0 and Game.build and Game.build.town_hall and Game.build.town_hall.ratio() < 0.5: k *= 1.0 + last
	return k

static var _cache := {}
## Called for every zombie that is chewing on something. Each is pricked twice a second, so it flinches instead of flickering.
static func prick(h: HordeManager, i: int, uid: int) -> void:
	if (h._frame / 2 + i) % 15 != 0: return
	if not _cache.has(uid):
		var b: Building = Game.build.buildings.get(uid) if Game.build else null
		_cache[uid] = b != null and BuildSystem.is_wall(b.data)
	if _cache[uid]: h.damage(i, full(h, i) * plus(&"thorns") * 0.5 / h.fury, HordeManager.NO_FX, HordeManager.Src.HAZARD, 0, 1.0)

# ---------------------------------------------------------------- the deal

## Kills at which hand n comes.
static func at(n: int) -> int: return need(card_level(n))
static func reroll_price(n: int) -> int: return int(snappedf(maxf(50.0, REROLL[clampi(n, 0, REROLL.size() - 1)] * minf(2.0, GameState.goal / float(GameState.GOAL))), 10.0))

## All cards of a run: [[three ids per hand], [the rest, for new cards]]. No boon is dealt twice.
static func deal(run_seed: int) -> Array:
	load_data()
	var rng := RandomNumberGenerator.new(); rng.seed = hash([run_seed, "boons"])
	var pool: Array[Dictionary] = all.filter(func(d: Dictionary) -> bool: return not d.get("old", false)); var hands := []
	for n in CARDS_AT.size():
		var hand: Array[String] = []; var cats := {}
		while hand.size() < CARDS:
			var d := _draw(pool, rng, n, cats)
			hand.append(String(d.id)); cats[d.cat] = true; pool.erase(d)
		hands.append(hand)
	var rest: Array[String] = []
	while not pool.is_empty():
		var d: Dictionary = pool.pop_at(rng.randi() % pool.size()); rest.append(String(d.id))
	return [hands, rest]

## One card, the rare ones more likely later on. Three cards of a hand are about three different things.
static func _draw(pool: Array[Dictionary], rng: RandomNumberGenerator, n: int, cats: Dictionary) -> Dictionary:
	var f := n / float(CARDS_AT.size() - 1)
	for strict: bool in [true, false]:
		var sum := 0.0; var w: Array[float] = []
		for d in pool:
			var k: float = lerpf(WEIGHT[d.rarity][0], WEIGHT[d.rarity][1], f)
			if int(d.get("from", 0)) > n or (strict and cats.has(d.cat)): k = 0.0
			w.append(k); sum += k
		if sum <= 0.0: continue
		var x := rng.randf() * sum
		for i in pool.size():
			x -= w[i]
			if x < 0.0 and w[i] > 0.0: return pool[i]
	return pool[-1]

func _cards(n: int) -> Array[String]:
	if _dealt_for != GameState.run_seed:
		var d := deal(GameState.dice()); _deal = d[0]; _spare = d[1]; _dealt_for = GameState.run_seed
	return _deal[n]
## Three others: from the spares and from what earlier hands left lying.
func _others(n: int) -> Array[String]:
	var now := _cards(n); var pool: Array[String] = []; var out: Array[String] = []
	for id in _spare:
		if not id in taken and not id in now and int(by_id[id].get("from", 0)) <= n: pool.append(id)
	for k in n:
		for id: String in _deal[k]: if not id in taken and not id in pool: pool.append(id)
	# One fixed row per hand, and the first three of it that can still come: what was picked before changes as little as it can.
	var row := by_id.keys(); row.sort(); GameState.mix(row, GameState.rolls(["again", n]))
	for id: String in row: if out.size() < CARDS and id in pool: out.append(id)
	return out

## The people who vote.
func voters() -> Array[int]:
	var out: Array[int] = []
	if Net.online:
		for p: int in Net.roster: if Net.roster[p].in_run: out.append(p)
	if out.is_empty(): out.append(Net.my_id())
	return out

func _busy() -> bool: return _quiet > 0.0 or (Game.bosses != null and not Game.bosses._calls.is_empty())

func _physics_process(dt: float) -> void:
	if not GameState.active() or RunSave.loading: return
	_quiet -= dt; _still += dt; _count_down(dt); _rise()
	if not offer.is_empty(): offer_t += dt
	if not Net.is_host(): return
	_work(dt)
	# Measuring: a bot takes them in turn.
	if Game.flag("bot") and Game.player and stat_left(Game.player.stats) > 0: Net.send_cmd(&"boons", &"cmd_stat", [["dmg", "hp", "rate", "speed"][Game.player.stats.size() % 4]])
	if not offer.is_empty(): _settle()
	elif next < CARDS_AT.size() and GameState.phase == GameState.Phase.PLAYING and GameState.xp >= at(next) and not _busy():
		Net.broadcast(&"boons", &"ev_offer", [next, _cards(next), false])

## Time to close the vote?
func _settle() -> void:
	if Net.move.gathering(): return
	var who := voters(); var cast := {}
	for p in who: if votes.has(p): cast[p] = votes[p]
	if not cast.is_empty() and (cast.size() >= who.size() or offer_t >= VOTE): _take(majority(cast), "vote" if who.size() > 1 else "hand"); return
	var idle := minf(offer_t, _still)
	if who.size() > 1 and Game.auto: idle = minf(idle, Game.auto.crew_idle())
	if idle >= AFK: _take(_safest(), "self")

## Most votes win. A tie goes to the card that was dealt first.
static func majority(v: Dictionary) -> int:
	var n: Array[int] = [0, 0, 0]
	for p: int in v: n[clampi(int(v[p]), 0, 2)] += 1
	return n.find(n.max())
## What the cards pick by themselves: the rarest one that is no gamble.
func _safest() -> int:
	var best := 0; var top := -1
	for k in offer.size():
		var d: Dictionary = by_id[offer[k]]; var v: int = -1 if d.cat == TRADE else ["common", "rare", "epic"].find(d.rarity)
		if v > top: top = v; best = k
	return best
func _take(k: int, how: String) -> void: Net.broadcast(&"boons", &"ev_taken", [offer[clampi(k, 0, offer.size() - 1)], offer_n, how])

# ---------------------------------------------------------------- commands (host)

## n says which hand is meant: a late click must not pick from the next one.
func cmd_pick(n: int, k: int) -> void:
	if not Net.is_host() or offer.is_empty() or n != offer_n or k < 0 or k >= offer.size() or not GameState.active(): return
	var who := Net.cmd_sender
	if not who in voters() or votes.get(who, -1) == k: return
	var v := votes.duplicate(); v[who] = k
	Net.broadcast(&"boons", &"ev_votes", [v]); _settle()

func cmd_reroll(n: int) -> void:
	if not Net.is_host() or offer.is_empty() or n != offer_n or not GameState.active(): return
	if rerolled: _deny("New cards only once per pick"); return
	var price := {"usd": reroll_price(n)}
	if not Economy.spend(price): _deny("New cards cost %s" % Economy.cost_text(price)); return
	Net.broadcast(&"boons", &"ev_offer", [n, _others(n), true])
func _deny(why: String) -> void: Net.send_to(Net.cmd_sender, &"boons", &"ev_denied", [why])

# ---------------------------------------------------------------- events (everyone)

func ev_offer(n: int, cards: Array, again: bool) -> void:
	offer.assign(cards); offer_n = n; next = n + 1; offer_t = 0.0; _still = 0.0; rerolled = again; votes.clear()
	Audio.play(&"act_rise" if not again else &"ui_slider", -6.0)
	offered.emit()
func ev_votes(v: Dictionary) -> void: votes.assign(v); voted.emit()
func ev_denied(why: String) -> void:
	Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast(why, Color("#e8423a"))
func ev_taken(id: String, n: int, how: String) -> void:
	offer.clear(); votes.clear(); rerolled = false
	if not by_id.has(id) or id in taken: return
	var g := grade_of(n); _plain(); taken.append(id); grades.append(g); times.append(GameState.run_time)
	var walls := mult(&"wall_hp")
	_sum(); _spread(mult(&"wall_hp") / walls)
	Audio.play(&"unlock", -2.0)
	if Game.hud: Game.hud.toast("%s: %s" % [title(id, g), text(id, g)] if how != "self" else "Picked for you: %s" % title(id, g), UI.GOLD)
	taken_changed.emit(id)
## Pictures of pops on every machine.
func ev_pops(kinds: PackedInt32Array, pts: PackedVector3Array, r: PackedFloat32Array) -> void:
	if Game.fx == null: return
	for k in pts.size():
		if kinds[k] == POP: Game.fx.explosion(pts[k], r[k], &"fire", 0.15)
		elif kinds[k] == GOO: Game.fx.explosion(pts[k], r[k], &"acid", 0.15)
	Audio.play_at(&"explosion_small", pts[0], -8.0, Audio.dice.randf_range(1.1, 1.4))

# ---------------------------------------------------------------- what is taken

func _sum() -> void:
	_mul.clear(); _add.clear()
	var own := SeedTwist.factors(); var bean := Beans.effects()
	for k: StringName in own: _mul[k] = own[k]
	for k: String in bean: _mul[StringName(k)] = mult(StringName(k)) * float(bean[k])
	var grown := Talents.effects("mul"); var more := Talents.effects("add")
	for k: StringName in grown: _mul[k] = mult(k) * float(grown[k])
	for k: StringName in more: _add[k] = plus(k) + float(more[k])
	var own_stats := _mine()
	if not own_stats.is_empty():
		for q: Array in [["hp", &"player_hp"], ["speed", &"walk"], ["dmg", &"gun_damage"], ["rate", &"gun_rate"]]: _mul[q[1]] = mult(q[1]) * (1.0 + stat_sum(own_stats, q[0]))
		_mul[&"mag"] = mult(&"mag") * (1.0 + stat_sum(own_stats, "ammo")); _add[&"regen"] = plus(&"regen") + stat_sum(own_stats, "regen")
	for i in taken.size():
		var e := effect(taken[i], grade(i))
		for k: String in e.mul:
			var was := mult(k); var now: float = was * e.mul[k]
			_mul[StringName(k)] = maxf(now, minf(was, FLOOR.get(k, 0.1))) if now < was else now
		for k: String in e.add: _add[StringName(k)] = plus(k) + float(e.add[k])
	shocking = _mul.has(&"shock"); thorny = _add.has(&"thorns"); _cache = {}
	_long = Talents.has("long_bounty"); _claps = Talents.anybody("thunderclap"); _melts = Talents.anybody("meltdown")
	_loud_guns = plus(&"loud_guns"); _loud_towers = plus(&"loud_towers"); _booms = Beans.anybody("boomer")
	_deadly = _booms or ["shambler_pop", "bloater_pop", "gun_pop", "wildfire", "cold_shoulder", "jackpot"].any(func(k: String) -> bool: return _add.has(StringName(k)))

## Systems that keep a copy of their numbers read them again. walls: how much their health has just changed.
func _spread(walls := 1.0) -> void:
	if Game.turrets:
		for r in Game.turrets._rigs: if not r.gone: r.load_stats()
	if Game.units:
		for q in Game.units._squads: q.level = 0
		Game.units._dirty = true
	if walls != 1.0 and Game.build:
		for b: Building in Game.build.buildings.values(): if BuildSystem.is_wall(b.data): b.hp *= walls
	var p := Game.player
	if p and p.is_node_ready(): var f := p.hp / p.max_hp; p.max_hp = p._max_hp(); p.hp = p.max_hp * f

# ---------------------------------------------------------------- boons that do things of their own (host)

enum { POP, GOO, FIRE, CHILL, CLAP, SPLASH, RUIN }
var _deadly := false
var _bursting := false

## A zombie has just died. Up to 1,500 times a second.
func on_kill(h: HordeManager, i: int, src: int) -> void:
	if src != HordeManager.Src.CHEAT: earn(h, i, src)
	if (_claps or _melts) and src == HordeManager.Src.PLAYER: _flower(h, i)
	if not _deadly or src == HordeManager.Src.CHEAT: return
	var t := h.tier[i]; var p := Vector3(h.px[i], h.py[i], h.pz[i]); var peer := h.last_hit[i]
	if t == 0 and not _bursting and _add.has(&"shambler_pop"): _queue(POP, p, 2.5, full(h, i) * plus(&"shambler_pop"), peer)
	# Whoever a burst kills does not burst in turn, or one Bloater clears the field.
	if t == 2 and not _bursting and _add.has(&"bloater_pop"): _queue(GOO, p, 3.8, plus(&"bloater_pop"), peer)
	if _booms and src == HordeManager.Src.PLAYER and Beans.of(peer) == "boomer":
		_boom[peer] = int(_boom.get(peer, 0)) + 1
		if _boom[peer] % Beans.BOOM_EVERY == 0: _queue(POP, p, 3.8, full(h, i) * 1.15, peer)
	if src == HordeManager.Src.PLAYER and _add.has(&"gun_pop"):
		_shot += 1
		if _shot % int(plus(&"gun_pop")) == 0: _queue(POP, p, 3.5, full(h, i) * 0.8, peer)
	if h.burn_t[i] > 0.0 and h.caught[i] == 0 and _add.has(&"wildfire"): _queue(FIRE, p, 3.0, h.burn_v[i], peer)
	if h.slow_t[i] > 0.0 and _add.has(&"cold_shoulder"): _queue(CHILL, p, 3.0, h.slow_v[i], peer)
	if _add.has(&"jackpot"):
		_jack += h.many[i]
		if _jack >= 100:
			_jack -= 100
			if Game.loot: Game.loot.drop(p, "usd", int(DB.tiers[t].usd * plus(&"jackpot") * pay(src) * (Game.siren.usd_mult() if Game.siren else 1.0)))

var _boom: Dictionary[int, int] = {}
## The cards Heavy Landing and Blowback, asked for by whoever lands or swaps guns. Not more often than this.
const THUMP_EVERY := {"stomp": 1.5, "reload_blast": 4.0}
var _thumped := {}
func cmd_thump(what: String) -> void:
	var peer := Net.cmd_sender; var h := Game.horde; var who: Node3D = Game.players.get(peer); var key := "%d %s" % [peer, what]
	if h == null or who == null or not what in ["stomp", "reload_blast"] or plus(StringName(what)) <= 0.0 or GameState.run_time < float(_thumped.get(key, -99.0)): return
	_thumped[key] = GameState.run_time + float(THUMP_EVERY[what]); var p := who.global_position; var r := plus(StringName(what))
	for i in h.in_radius(p, r, 90):
		var x := h.px[i] - p.x; var z := h.pz[i] - p.z; var d := sqrt(x * x + z * z) + 0.1
		if what == "stomp": h.jolt(i, x / d * 3.0, z / d * 3.0, 0.5, 1.2)
		else: h.jolt(i, x / d * 13.0, z / d * 13.0, 0.6, 0.4)
	Net.broadcast(&"boons", &"ev_thump", [what, p, r])
func ev_thump(what: String, p: Vector3, r: float) -> void:
	if Game.fx: Game.fx.shockwave(p, r, Color("e0b27a") if what == "stomp" else Color("ffd27a"), 0.45)
	Audio.play_at(&"explosion_medium" if what == "stomp" else &"explosion_small", p, -6.0)
## The card Going Out With a Bang: what a wall takes along when it falls.
func _wall_fell(b: Building, destroyed: bool) -> void:
	if destroyed and Net.is_host() and Game.horde and plus(&"wall_boom") > 0.0 and BuildSystem.is_wall(b.data): _queue(RUIN, b.position, 6.0, plus(&"wall_boom"), 0)

var _claps := false; var _melts := false
var _toll: Dictionary[int, int] = {}
## The flowers Thunderclap and Meltdown answer a kill by hand. What they kill themselves counts as a trap, so neither feeds itself.
func _flower(h: HordeManager, i: int) -> void:
	var peer := h.last_hit[i]; var p := Vector3(h.px[i], h.py[i], h.pz[i])
	if _claps and Talents.of(peer, "thunderclap"):
		_toll[peer] = _toll.get(peer, 0) + 1
		if _toll[peer] % 30 == 0: _queue(CLAP, p, 9.0, 0.7, peer)
	if _melts and h.acid_t[i] > 0.0 and Talents.of(peer, "meltdown"): _queue(SPLASH, p, 4.0, h.acid_v[i], peer)
## The flowers Phoenix, Cold Snap and Aftershock, asked for by the player they save. Each at most every ten seconds.
const SAVES: Array[String] = ["phoenix", "cold_snap", "aftershock"]
const SAVE_EVERY := 10.0
var _saved := {}
func cmd_save(what: String) -> void:
	var peer := Net.cmd_sender; var h := Game.horde; var who: Node3D = Game.players.get(peer); var key := "%d %s" % [peer, what]
	if h == null or who == null or not what in SAVES or not Talents.of(peer, what) or GameState.run_time < float(_saved.get(key, -99.0)): return
	_saved[key] = GameState.run_time + SAVE_EVERY; var p := who.global_position
	for i in h.in_radius(p, 9.0, 120):
		var x := h.px[i] - p.x; var z := h.pz[i] - p.z; var d := sqrt(x * x + z * z) + 0.1
		match what:
			"phoenix": h.jolt(i, x / d * 9.0, z / d * 9.0, 0.5, 0.4); h.burn(i, full(h, i) * 0.2, 4.0); h.last_hit[i] = peer; h.damage(i, full(h, i) * 0.4 / h.fury, 0, HordeManager.Src.HAZARD, peer, 1.0)
			"cold_snap": h.slow(i, 0.7, 5.0); h.stun_for(i, 3.0)
			"aftershock": h.jolt(i, x / d * 14.0, z / d * 14.0, 0.8, 1.2)
	Net.broadcast(&"boons", &"ev_saved", [what, p])
func ev_saved(what: String, p: Vector3) -> void:
	if Game.fx == null: return
	match what:
		"phoenix": Game.fx.explosion(p, 8.0, &"fire", 0.5); Game.fx.shockwave(p, 9.0, Color("ff8a3c"), 0.6); Audio.play_at(&"explosion_big", p, -4.0)
		"cold_snap": Game.fx.explosion(p, 6.0, &"frost", 0.3); Game.fx.shockwave(p, 9.0, Color("9fe6ff"), 0.6); Audio.play_at(&"explosion_frost", p)
		"aftershock": Game.fx.shockwave(p, 9.0, Color("e0b27a"), 0.6); Audio.play_at(&"explosion_medium", p, -2.0)

func _queue(kind: int, p: Vector3, r: float, amount: float, peer: int) -> void:
	if _pops.size() < BACKLOG: _pops.append([kind, p, r, amount, peer])

func _work(dt: float) -> void:
	var h := Game.horde
	if h == null: return
	if not _pops.is_empty(): _go_off(h)
	_wall_t += dt; _near_t += dt
	if _wall_t >= 1.0:
		_wall_t = 0.0
		if plus(&"wall_heal") > 0.0 and Game.build:
			for kind: String in ["wall", "gate"]:
				for b in Game.build.of_kind(kind):
					if b.hp < b.max_hp() and Game.build.clock - b.last_hurt > 3.0: b.hp = minf(b.max_hp(), b.hp + b.max_hp() * plus(&"wall_heal")); Game.build._dirty[b.uid] = true
		if Game.build and Talents.has("night_shift") and Game.bosses and Game.bosses.active.is_empty() and Game.bosses.colossus == null:
			for b: Building in Game.build.buildings.values():
				if not b.dead and b.data.kind != "core" and b.hp < b.max_hp() and Game.build.clock - b.last_hurt > 5.0: b.hp = minf(b.max_hp(), b.hp + b.max_hp() * Talents.NIGHT_HEAL); Game.build._dirty[b.uid] = true
	if _near_t >= 0.25:
		_near_t = 0.0
		if plus(&"porcupine") > 0.0 and not h.relaxed:
			for peer: int in Game.players:
				var p: Node3D = Game.players[peer]
				if not is_instance_valid(p) or p.get(&"downed") or p.get(&"away"): continue
				for i in h.in_radius(p.global_position, 2.5, 30): h.damage(i, full(h, i) * plus(&"porcupine") * 0.25 / h.fury, HordeManager.NO_FX, HordeManager.Src.HAZARD, peer, 1.0)

func ev_clap(arcs: PackedVector3Array) -> void:
	if Game.fx == null: return
	for k in range(0, arcs.size() - 1, 2): Game.fx.arc(PackedVector3Array([arcs[k], arcs[k + 1]]), Color("c9b0ff"))
	Audio.play_at(&"explosion_emp", arcs[1], -4.0)

func _go_off(h: HordeManager) -> void:
	var kinds := PackedInt32Array(); var pts := PackedVector3Array(); var rs := PackedFloat32Array()
	var now := _pops.slice(0, BUDGET); _pops = _pops.slice(BUDGET)
	for o: Array in now:
		match int(o[0]):
			POP, GOO:
				# The sun makes everybody's weapons stronger, but a pop is what the card says.
				_bursting = true; h.damage_area(o[1], o[2], o[3] / h.fury, HordeManager.Src.HAZARD, o[4], 0.0, 1.0, 3.0); _bursting = false
				if pts.size() < STILL_POPS: kinds.append(o[0]); pts.append(o[1]); rs.append(o[2])
			FIRE: for i in h.in_radius(o[1], o[2], int(plus(&"wildfire"))): h.burn(i, o[3], 2.5, true)
			CLAP:
				var arcs := PackedVector3Array(); var top_ := (o[1] as Vector3) + Vector3.UP * 9.0
				for i in h.in_radius(o[1], o[2], 8): arcs.append(top_); arcs.append(h.pos_of(i)); h.damage(i, full(h, i) * o[3] / h.fury, 0, HordeManager.Src.HAZARD, o[4], 1.0)
				if not arcs.is_empty(): Net.broadcast(&"boons", &"ev_clap", [arcs])
			SPLASH: for i in h.in_radius(o[1], o[2], 4): h.acid(i, o[3], 3.0); h.damage(i, full(h, i) * 0.25 / h.fury, HordeManager.NO_FX, HordeManager.Src.HAZARD, o[4], 1.0)
			RUIN:
				_bursting = true
				for i in h.in_radius(o[1], o[2], 80): h.damage(i, full(h, i) * o[3] / h.fury, 0, HordeManager.Src.HAZARD, 0, 1.0)
				_bursting = false
				if pts.size() < STILL_POPS: kinds.append(POP); pts.append(o[1]); rs.append(o[2])
			CHILL: for i in h.in_radius(o[1], o[2], int(plus(&"cold_shoulder"))): h.slow(i, o[3], 2.0)
	if not pts.is_empty(): Net.broadcast(&"boons", &"ev_pops", [kinds, pts, rs])

## Any key, button, stick or real look around means somebody is there.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.relative.length() < 2.0: return
	if e is InputEventJoypadMotion and absf(e.axis_value) < 0.35: return
	_still = 0.0

# ---------------------------------------------------------------- joining and saving

func net_state() -> Dictionary: return {"taken": taken.duplicate(), "grades": range(taken.size()).map(grade), "times": times.duplicate(), "offer": offer.duplicate(), "n": offer_n, "t": offer_t, "again": rerolled, "votes": votes.duplicate(), "next": next, "vet": Talents.veterans(Talents.team)}
## A friend came in and brought better veteran talents. More levels at once are possible, and the news is theirs.
func ev_veteran(d: Dictionary) -> void: Talents.lend(d); _sum()
func net_apply(s: Dictionary) -> void:
	# A run saved before there were grades: every card is what it was, grade I.
	Talents.lend(s.get("vet", {}))
	taken.assign(s.taken); grades.assign(s.get("grades", [])); _plain(); times.assign(s.times); _joining = true; offer.assign(s.offer); offer_n = s.n; offer_t = s.t; rerolled = s.again; votes.assign(s.votes); next = s.next
	_sum(); _spread()
	if not offer.is_empty(): offered.emit()
func save_state() -> Dictionary: return RunSave.pick(self, ["_quiet", "_still", "_shot", "_jack"])
## The kills are back by now, and the player reads their health right after this.
func save_apply(s: Dictionary) -> void: RunSave.put(self, s); level = level_of(GameState.xp); _joining = false
