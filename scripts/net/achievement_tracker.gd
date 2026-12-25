class_name AchievementTracker extends Node
## Watches the run once a second and on phase changes, and unlocks what data/achievements.json
## describes. Conditions are [metric, op, value]; all of an entry must hold at the same moment.
## Bots, tests and cheated clocks never unlock anything.
const FLUSH := 15.0
var _t := 0.0
var _save_t := FLUSH
## Metrics that nothing locked depends on any more are skipped with their achievement.
var _open: Array[Dictionary] = []
var _seen := {}                  ## stat key -> value already added to the lifetime total
var _first_horn := -1.0          ## relax seconds spent before the first horn
var _in_run := false
## Things only this machine watches: highest kills per second since we came, the hall's worst moment, sleepers that got up,
## seconds in a row at the mouth of the portal and the best of them, comebacks after an emergency stop, run seconds we were not here for.
var _top := 0.0; var _hall_low := 1.0; var _woken := 0.0; var _portal := 0.0; var _portal_best := 0.0; var _recovered := 0; var _missed := 0.0
var _up := 0                     ## zombies awake at the last look
enum Stop { NONE, PULLED, QUIET }
var _stop := Stop.NONE
## Seconds at the portal with the dial at 500% or more, the hall's health when the stop was pulled, seconds under 100% after the
## first horn, kills outside among sleepers and cheap ones from inside, seconds the Siren has been quiet, when First Light came.
var _loud := 0.0; var _stop_low := 1.0; var _quiet := 0.0; var _stirred := 0.0; var _cheap := 0.0; var _calm := 0.0; var _lit_at := NEVER
var _mine_was := 0.0
## name -> run seconds they were here with us
var _crew := {}
const NEVER := 1e9
## Part of a run you must have been there for to call the win yours.
const PRESENT := 0.8
## The last run we were in, so that coming back after a crash only costs the minutes away.
var _visit := {"seed": 0, "at": 0.0, "missed": 0.0}
const SAVED: Array[String] = ["_seen", "_first_horn", "_top", "_hall_low", "_woken", "_portal", "_portal_best", "_recovered", "_missed", "_up", "_stop", "_visit", "_loud", "_stop_low", "_quiet", "_stirred", "_cheap", "_calm", "_lit_at", "_mine_was", "_crew"]

## A continued run was already counted up to here. Count first: what is added after the save would be added again after loading.
func save_state() -> Dictionary:
	if _in_run and enabled(): _totals()
	return RunSave.pick(self, SAVED)
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

func _ready() -> void:
	name = "Tracker"; add_to_group(RunSave.GROUP)
	for a: Dictionary in Platform.achievements.values():
		if not Platform.has_achievement(a.id): _open.append(a)
	GameState.phase_changed.connect(_on_phase)
	Net.peer_ready.connect(_on_peer_ready)

## What the crew did before we came, or came back, is not ours to count.
func _on_peer_ready(peer: int) -> void:
	if Net.is_host() or peer != Net.my_id(): return
	var back: bool = _visit.seed == GameState.run_seed and _visit.at <= GameState.run_time
	_missed = _visit.missed + GameState.run_time - _visit.at if back else GameState.run_time
	_seen["kills"] = float(GameState.kills); _mine_was = float(_mine().get("kills", 0.0))
	for k: String in ["headshots", "revives", "built"]: _seen[k] = float(_mine().get(k, 0.0))

func enabled() -> bool: return not Game.automated() or Game.flag("achievements")

func _on_phase(p: GameState.Phase) -> void:
	if not enabled(): return
	match p:
		GameState.Phase.PLAYING:
			_seen.clear(); _first_horn = -1.0; _in_run = true
			_top = 0.0; _hall_low = 1.0; _woken = 0.0; _portal = 0.0; _portal_best = 0.0; _recovered = 0; _missed = 0.0; _up = 0; _stop = Stop.NONE
			_loud = 0.0; _stop_low = 1.0; _quiet = 0.0; _hands_goal = -1.0; _stirred = 0.0; _cheap = 0.0; _calm = 0.0; _lit_at = NEVER; _mine_was = 0.0; _crew.clear()
			if not RunSave.loading and not Net.move.busy: Platform.add_stat("runs", 1)
		GameState.Phase.VICTORY:
			if not _in_run: return
			_in_run = false
			_totals(); Platform.add_stat("wins", 1); Platform.add_stat("bosses", 1)
			_check(true)
			# A continued run counts for your own records, but a leaderboard cannot say that it was continued.
			# Nor can it tell a run with a goal typed on the command line from a real one.
			# And a typed seed is another game: some are kinder than others.
			if not GameState.continued and not SeedTwist.on() and MainMenu.GOALS.any(func(g: Array) -> bool: return g[0] == GameState.goal):
				var board := Platform.board_name(_players(), GameState.goal); var score := int(Records.current().score)
				Platform.submit_score(board, score, _details())
				if not Talents.used(): Platform.submit_score(board + Platform.PLAIN, score, _details())
			Platform.local.save()
		GameState.Phase.DEFEAT, GameState.Phase.MENU:
			if _in_run: _totals(); Platform.local.save()
			_in_run = false

func _process(dt: float) -> void:
	if not GameState.active() or Game.world == null or not enabled(): return
	if _first_horn < 0.0 and Game.siren and not Game.siren.relaxed: _first_horn = GameState.relax_time
	_top = maxf(_top, GameState.kps)
	_t -= dt; _save_t -= dt
	if _t > 0.0: return
	_t = 1.0
	_watch(); _totals(); _check(false)
	if _save_t <= 0.0:
		_save_t = FLUSH
		if Platform.local.dirty: Platform.local.save()

## Once a second. The clock stands still in a pause, so nothing here runs then.
func _watch() -> void:
	var gone: float = clampf(GameState.run_time - _visit.at, 0.0, 2.0) if _visit.seed == GameState.run_seed else 0.0
	_visit = {"seed": GameState.run_seed, "at": GameState.run_time, "missed": _missed}
	if gone <= 0.0: return
	# Hands count as off up to the last kill: after that somebody has to ring.
	if GameState.waiting() and _hands_goal < 0.0: _hands_goal = _hands_off()
	var s := Game.siren; var h := Game.horde; var b := Game.build; var p := Game.player
	if b and is_instance_valid(b.town_hall): _hall_low = minf(_hall_low, b.town_hall.hp / maxf(1.0, b.town_hall.max_hp()))
	for id: int in Net.roster:
		if Net.roster[id].in_run: _crew[Net.roster[id].name] = float(_crew.get(Net.roster[id].name, 0.0)) + gone
	if _lit_at == NEVER and Game.dawn and Game.dawn.lit: _lit_at = GameState.run_time
	if s == null: return
	if _first_horn >= 0.0 and not s.dead and s.volume < 100: _quiet += gone
	# A client hears of its kills a few seconds late, so the first moments of quiet do not count.
	_calm = _calm + gone if s.relaxed or s.volume <= s.outing() else 0.0   # outside it never sleeps: its lowest counts
	var mine := float(_mine().get("kills", 0.0)); var fresh := maxf(0.0, mine - _mine_was); _mine_was = mine
	if fresh > 0.0 and _calm > 5.0 and b and p:
		if not b.inside_border(p.global_position): _stirred += fresh
		elif h and s.relaxed and h.stirred == 0: _cheap += fresh
	if s.cut and b and is_instance_valid(b.town_hall): _stop_low = minf(_stop_low, b.town_hall.hp / maxf(1.0, b.town_hall.max_hp()))
	# Sleepers up now that were not up a second ago.
	var up := h.stirred if h and s.relaxed else 0
	_woken += maxi(0, up - _up); _up = up
	# 100% on the dial calls like 150% from there. Nobody can hurt a player who left the game alone, so that is no feat.
	var brave := p != null and p.is_inside_tree() and not p.downed and not p.left_alone() and s.volume >= 100 and SirenController.danger_at(p.global_position) >= 0.97
	if brave and s.volume >= 500: _loud += gone
	_portal = _portal + gone if brave else 0.0; _portal_best = maxf(_portal_best, _portal)
	# Pulled the stop with the enemy at the Town Hall, saw the base go quiet, and dared to start again.
	match _stop:
		Stop.NONE: if s.cut and h and not h.in_radius(Vector3.ZERO, float(DB.siren.jam_radius), 1).is_empty(): _stop = Stop.PULLED
		Stop.PULLED:
			if s.relaxed: _stop = Stop.QUIET
			elif s.volume > 0: _stop = Stop.NONE
		Stop.QUIET: if s.volume > 0: _stop = Stop.NONE; _recovered += 1

## For the leaderboard, see Platform.submit_score.
func _details() -> PackedInt32Array:
	var t := Records.toll(Records.current())
	return PackedInt32Array(t.tiers + [t.hand, int(GameState.run_time), GameState.peak_guns]) if not t.is_empty() else PackedInt32Array()

func _mine() -> Dictionary: return GameState.stats.get(Net.my_id(), {})
## Everyone who took part, also those who left early: a four player clear is a four player clear.
func _players() -> int: return Records.players()

## Lifetime counters grow by what changed since last time.
func _totals() -> void:
	var me := _mine()
	_add("kills", GameState.kills)
	for k: String in ["headshots", "revives", "built"]: _add(k, me.get(k, 0.0))
func _add(k: String, v: float) -> void:
	var d: float = v - _seen.get(k, 0.0)
	if d > 0.0: _seen[k] = v; Platform.add_stat(k, d)

## Friends still at the controls are no hands-off win. Only the host knows when they last touched anything.
func _hands_off() -> float:
	if Game.hype == null: return 0.0
	var t := Game.hype.hands_off()
	if Net.is_host() and Game.auto:
		for id: int in Game.auto._others: t = minf(t, float(Game.auto._others[id]))
	return t

var _hands_goal := -1.0
func metrics(won: bool) -> Dictionary:
	var me := _mine(); var s := Game.siren; var b := Game.build
	var mates := 0
	for n: String in _crew: if float(_crew[n]) >= GameState.run_time * PRESENT: mates += 1
	var guns := 0; var big := 0; var mark := 0
	if Game.player and Game.player.weapons:
		for id: String in Game.player.weapons.owned:
			var w := DB.weapon(id)
			if w == null: continue
			guns += 1; big += int(w.cat != "sidearm"); mark = maxi(mark, Game.player.weapons.level(id))
	return {
		"won": 1 if won else 0, "kills": GameState.kills, "my_kills": me.get("kills", 0.0), "headshots": me.get("headshots", 0.0),
		"goal": GameState.goal, "time": GameState.run_time, "players": _players(),
		"relax_after": GameState.relax_time - maxf(0.0, _first_horn), "kps": maxf(_top, GameState.kps), "overdrives": GameState.overdrives,
		"volume": s.volume if s else 0, "horns": s.unlocked if s else 1, "relaxed": 1 if s == null or s.relaxed else 0,
		"buildings": b.buildings.size() if b else 0, "turrets": b.of_kind("turret").size() if b else 0, "hall_low": _hall_low,
		"alive": Game.horde.alive_count if Game.horde else 0, "usd": Economy.bank.usd, "earned": Economy.total_earned.usd,
		"hands_off": maxf(_hands_off(), _hands_goal), "hype_full": Game.hype.full_share() if Game.hype and Game.hype.lit_time() >= 300.0 else 0.0,
		"canyon": 1 if Terrain.canyon() else 0, "present": 1.0 - _missed / maxf(1.0, GameState.run_time),
		"crew": mates, "guns": guns, "big_guns": big, "mark": mark, "lit_at": _lit_at, "quiet": _quiet, "loud": _loud, "stop_low": _stop_low,
		"stirred_kills": _stirred, "sleeper_kills": _cheap, "woken": _woken, "portal": _portal_best, "recovered": _recovered,
		"life_kills": Platform.stat("kills"), "life_revives": Platform.stat("revives"),
	}

func _check(won: bool) -> void:
	if _open.is_empty(): return
	var m := metrics(won); var left: Array[Dictionary] = []
	for a in _open:
		if passes(a.when, m): Platform.unlock(a.id)
		else: left.append(a)
	_open = left

static func passes(conds: Array, m: Dictionary) -> bool:
	for c: Array in conds:
		if not m.has(c[0]): return false
		var v := float(m[c[0]]); var w := float(c[2])
		match c[1]:
			">=": if v < w: return false
			"<": if v >= w: return false
			"==": if not is_equal_approx(v, w): return false
			_: return false
	return true
