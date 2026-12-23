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

## A continued run was already counted up to here. Count first: what is added after the save would be added again after loading.
func save_state() -> Dictionary:
	if _in_run and enabled(): _totals()
	return RunSave.pick(self, ["_seen", "_first_horn"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

func _ready() -> void:
	name = "Tracker"; add_to_group(RunSave.GROUP)
	for a: Dictionary in Platform.achievements.values():
		if not Platform.has_achievement(a.id): _open.append(a)
	GameState.phase_changed.connect(_on_phase)

func enabled() -> bool: return not Game.automated() or Game.flag("achievements")

func _on_phase(p: GameState.Phase) -> void:
	if not enabled(): return
	match p:
		GameState.Phase.PLAYING:
			_seen.clear(); _first_horn = -1.0; _in_run = true
			if not RunSave.loading: Platform.add_stat("runs", 1)
		GameState.Phase.VICTORY:
			if not _in_run: return
			_in_run = false
			_totals(); Platform.add_stat("wins", 1); Platform.add_stat("bosses", 1)
			_check(true)
			# A continued run counts for your own records, but a leaderboard cannot say that it was continued.
			if not GameState.continued: Platform.submit_time(Platform.board_name(_players(), GameState.goal, GameState.strict_bodies), GameState.run_time)
			Platform.local.save()
		GameState.Phase.DEFEAT, GameState.Phase.MENU:
			if _in_run: _totals(); Platform.local.save()
			_in_run = false

func _process(dt: float) -> void:
	if not GameState.active() or Game.world == null or not enabled(): return
	if _first_horn < 0.0 and Game.siren and not Game.siren.relaxed: _first_horn = GameState.relax_time
	_t -= dt; _save_t -= dt
	if _t > 0.0: return
	_t = 1.0
	_totals(); _check(false)
	if _save_t <= 0.0:
		_save_t = FLUSH
		if Platform.local.dirty: Platform.local.save()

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

func metrics(won: bool) -> Dictionary:
	var me := _mine(); var s := Game.siren; var b := Game.build
	var far := 0.0; var hall := 1.0
	if b:
		for r in b.of_kind("relay"): far = maxf(far, Vector2(r.global_position.x, r.global_position.z).length())
		if b.town_hall: hall = b.town_hall.hp / maxf(1.0, b.town_hall.max_hp())
	return {
		"won": 1 if won else 0, "kills": GameState.kills, "my_kills": me.get("kills", 0.0), "headshots": me.get("headshots", 0.0),
		"goal": GameState.goal, "time": GameState.run_time, "players": _players(), "strict": 1 if GameState.strict_bodies else 0,
		"relax_after": GameState.relax_time - maxf(0.0, _first_horn), "kps": GameState.kps, "overdrives": GameState.overdrives,
		"volume": s.volume if s else 0, "horns": s.unlocked if s else 1, "relaxed": 1 if s == null or s.relaxed else 0,
		"buildings": b.buildings.size() if b else 0, "turrets": b.of_kind("turret").size() if b else 0, "relay_dist": far, "hall": hall,
		"alive": Game.horde.alive_count if Game.horde else 0, "usd": Economy.bank.usd, "hearts": Economy.total_earned.hrt,
		"hands_off": Game.hype.hands_off() if Game.hype else 0.0, "hype_full": Game.hype.full_share() if Game.hype and Game.hype.lit_time() >= 300.0 else 0.0,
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
