extends Node
## Run state: phase, kills, clocks and stats.
enum Phase { MENU, PLAYING, BOSS, VICTORY, DEFEAT }
const GOAL := 1_000_000
## The two maps, see docs/MAPS.md. map is set before the world is built and never changes during a run.
const MAPS: Dictionary[StringName, String] = {&"canyon": "The Canyon", &"ring": "Surrounded"}
const MINIBOSS_AT: Array[int] = [150_000, 300_000, 450_000, 600_000, 750_000, 900_000]

signal phase_changed(phase: Phase)
signal kills_milestone(kills: int)
signal goal_reached

var phase := Phase.MENU
var kills := 0
var run_time := 0.0
var relax_time := 0.0
var run_seed := 0
## Kill target for this run. The demo and tests lower it.
var goal := GOAL
var strict_bodies := false
var map := &"canyon": set = set_map
func set_map(m: StringName) -> void: map = m if MAPS.has(m) else &"canyon"
func _ready() -> void:
	if Game.flag("map"): map = StringName(Game.arg("map"))
## How often this run was loaded from a save. Goes into the records.
var continued := 0
var kps := 0.0
var peak_kps := 0.0
var peak_volume := 0.0
var overdrives := 0
var buildings_built := 0
var splits: Array[Dictionary] = []
## peer id -> {kills, headshots, damage, built, looted, siren, revives, shots, name}
var stats: Dictionary[int, Dictionary] = {}
var _hist := PackedInt32Array()
var _hist_t := 0.0
var _next_ms := 0

func active() -> bool: return phase == Phase.PLAYING or phase == Phase.BOSS

func reset(seed_value := 0) -> void:
	# Restarting from the pause menu goes from PLAYING to PLAYING: end the old run first, so listeners notice.
	set_phase(Phase.MENU)
	run_seed = seed_value if seed_value != 0 else randi_range(1, 0x7FFFFFFE)
	seed(run_seed)
	kills = 0; run_time = 0; relax_time = 0; kps = 0; peak_kps = 0; peak_volume = 0
	overdrives = 0; buildings_built = 0; _next_ms = 0; continued = 0
	splits.clear(); stats.clear(); _hist.clear()

func set_phase(p: Phase) -> void:
	if p == phase: return
	phase = p
	phase_changed.emit(p)

func stat(peer: int, key: String, amount := 1.0) -> void:
	if not stats.has(peer): stats[peer] = {}
	stats[peer][key] = stats[peer].get(key, 0.0) + amount

## Host only. Called by HordeManager for every death.
func add_kills(n: int, peer := 0) -> void:
	if phase != Phase.PLAYING: return
	# The last pack may be bigger than what was left to do.
	n = mini(n, goal - kills)
	kills += n
	if peer > 0: stat(peer, "kills", n)
	while _next_ms < MINIBOSS_AT.size() and kills >= int(MINIBOSS_AT[_next_ms] * (goal / float(GOAL))):
		splits.append({"kills": MINIBOSS_AT[_next_ms], "time": run_time})
		_next_ms += 1
		kills_milestone.emit(kills)
	if kills >= goal: goal_reached.emit()

func _physics_process(dt: float) -> void:
	if not active(): return
	run_time += dt
	if Game.siren and Game.siren.relaxed: relax_time += dt
	_hist_t += dt
	if _hist_t >= 0.25:
		_hist_t = 0.0
		_hist.append(kills)
		if _hist.size() > 13: _hist.remove_at(0)
		if _hist.size() > 1:
			kps = (_hist[-1] - _hist[0]) / (0.25 * (_hist.size() - 1))
			if _hist.size() >= 13: peak_kps = maxf(peak_kps, kps)

static func clock(t: float, tenths := true) -> String:
	var s := int(t)
	var base := "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%02d:%02d" % [s / 60, s % 60]
	return base + (".%d" % int(fmod(t, 1.0) * 10.0) if tenths else "")
