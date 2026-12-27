extends Node
## Run state: phase, kills, clocks and stats.
enum Phase { MENU, PLAYING, BOSS, VICTORY, DEFEAT }
const GOAL := 1_000_000
## The two maps, see docs/MAPS.md. map is set before the world is built and never changes during a run.
const MAPS: Dictionary[StringName, String] = {&"canyon": "The Canyon", &"ring": "Surrounded"}
const MINIBOSS_AT: Array[int] = [5_000, 25_000, 75_000, 200_000, 450_000, 750_000]

signal phase_changed(phase: Phase)
signal kills_milestone(kills: int)
signal goal_reached
## The count stands at a milestone and waits for its boss, see cap().
signal gate_reached

var phase := Phase.MENU
var kills := 0
var run_time := 0.0
var relax_time := 0.0
## Above 0: a seed somebody typed, which twists the run, see SeedTwist. Below 0: the normal game on random land.
var run_seed := 0
## The number behind the land and the cards.
func dice() -> int: return maxi(1, absi(run_seed))
## Dice of their own for one decision of a run: the same world throws the same, whatever else is rolled meanwhile (owner's rule, December
## 2026: every seed is a predictable run, only seed 0 is not). `what` names the decision and counts it: ["elites", 3].
func rolls(what: Array) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = hash([dice()] + what); return r
static func mix(list: Array, r: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1): var k := r.randi() % (i + 1); var x: Variant = list[i]; list[i] = list[k]; list[k] = x
## What players see and share.
func seed_text(n := run_seed) -> String: return str(maxi(0, n))
## Kill target for this run. The demo and tests lower it.
var goal := GOAL
var map := &"canyon": set = set_map
## How much land and how many portals, see Land. Chosen with the map.
const SIZES: Dictionary[StringName, String] = {&"small": "Small", &"medium": "Medium", &"large": "Large"}
var size := &"small": set = set_size
func set_size(s: StringName) -> void: size = s if SIZES.has(s) else &"small"
## A run from before seeds shaped the land: it keeps its straight cliffs.
var plain := false
func set_map(m: StringName) -> void: map = m if MAPS.has(m) else &"canyon"
func _ready() -> void:
	if Game.flag("map"): map = StringName(Game.arg("map"))
	if Game.flag("size"): size = StringName(Game.arg("size"))
## How often this run was loaded from a save. Goes into the records.
var continued := 0
var kps := 0.0
var peak_kps := 0.0
## Kills a second by what players fire themselves (last blow: guns, their blasts, thrown things), averaged over about
## five seconds. Host only. hand_share() is their part of the village's pace, 0..1.
var hand_kps := 0.0
var _hand_was := -1
func hand_share() -> float: return clampf(hand_kps / kps, 0.0, 1.0) if kps > 0.5 else 0.0
var peak_volume := 0.0
var overdrives := 0
var buildings_built := 0
## For the score: the most guns that ever stood at once, and how much of each boss players took down, added up.
var peak_guns := 0
## Experience of the crew, see Boons.earn().
var xp := 0.0
var boss_hand := 0.0
var boss_n := 0
var splits: Array[Dictionary] = []
## The finale, for the summary: zombies killed after the goal ("and 41,203 more"), run time at the goal, and how long
## The Colossus stood. -1 while it has not happened. See BossManager.ev_tally.
var after := 0
var goal_time := -1.0
var boss_time := -1.0
## peer id -> {kills, headshots, damage, built, looted, siren, revives, shots, name}
var stats: Dictionary[int, Dictionary] = {}
var _hist := PackedInt32Array()
var _hist_t := 0.0
var _next_ms := 0

func active() -> bool: return phase == Phase.PLAYING or phase == Phase.BOSS

func reset(seed_value := 0) -> void:
	# Restarting from the pause menu goes from PLAYING to PLAYING: end the old run first, so listeners notice.
	set_phase(Phase.MENU)
	run_seed = seed_value if seed_value != 0 else -randi_range(1, 0x7FFFFFFE)
	seed(dice())
	_gated = BossManager.patient or not (Game.flag("test") or Game.flag("ring"))
	kills = 0; run_time = 0; relax_time = 0; kps = 0; peak_kps = 0; peak_volume = 0
	overdrives = 0; buildings_built = 0; peak_guns = 0; xp = 0.0; boss_hand = 0.0; boss_n = 0; _next_ms = 0; continued = 0; after = 0; goal_time = -1.0; boss_time = -1.0
	hand_kps = 0; _hand_was = -1
	splits.clear(); stats.clear(); _hist.clear()

func set_phase(p: Phase) -> void:
	if p == phase: return
	# The run ends here, one way or another: seeds for it, while its numbers still stand.
	if active() and p != Phase.PLAYING and p != Phase.BOSS: Talents.harvest(p == Phase.VICTORY)
	if p == Phase.PLAYING: Talents.running = true
	phase = p
	phase_changed.emit(p)

func stat(peer: int, key: String, amount := 1.0) -> void:
	if not stats.has(peer): stats[peer] = {}
	stats[peer][key] = stats[peer].get(key, 0.0) + amount

## Kills at which mini-boss k comes. Short games keep an even beat and have fewer: every one of them stops the count for a while.
const SHORT_AT: Array[float] = [0.1, 0.3, 0.5, 0.7, 0.9]
const TASTE_AT: Array[float] = [0.2, 0.5, 0.8]
func boss_at(k: int) -> int:
	if goal < GOAL: return roundi((TASTE_AT if goal < 100_000 else SHORT_AT)[k] * goal)
	return MINIBOSS_AT[k] if goal == GOAL else mile(MINIBOSS_AT[k] if k < MINIBOSS_AT.size() else LONG_AT[k - MINIBOSS_AT.size()])
## More of them for the long tail of the five million, in kills of a full run.
const LONG_AT: Array[int] = [850_000, 920_000, 975_000]
func boss_count() -> int: return TASTE_AT.size() if goal < 100_000 else SHORT_AT.size() if goal < GOAL else MINIBOSS_AT.size() + (LONG_AT.size() if goal > GOAL else 0)
## Every step of a run is written down in kills of the full million; this is where it falls in the run being played. Shorter
## runs shrink all of them alike. The longer one starts with the same beat and only then stretches: its first card is not five
## times as far away, and its last step still sits right before the end.
func mile(k: float) -> int:
	var far := goal / float(GOAL)
	return ceili(k * far) if far <= 1.0 else roundi(k * (1.0 + (far - 1.0) * k / GOAL) * 0.01) * 100
## The longest game, with the bigger tiers. Won only by those who won the million.
func giants() -> bool: return goal > GOAL
func goal_words() -> String: return "One million" if goal == GOAL else "Five million" if goal == 5 * GOAL else preload("res://scripts/ui/ui.gd").commas(goal)
## Short games hold the whole arc: the big steps (late Siren levels, late horns, the Dawn Engine) cost their share.
## 0.03 at ten thousand, 0.07 at 50,000, 0.12 at a hundred thousand, 0.3 at 300,000.
func price_share() -> float:
	if goal >= GOAL: return 1.0
	var far := log(goal / float(GOAL)) / log(10.0); return maxf(0.01, pow(10.0, far * (1.0805 + 0.1595 * far)))
func priced(cost: Dictionary, big := true) -> Dictionary:
	if not big or goal >= GOAL: return cost
	var out := {}
	for k: String in cost: out[k] = maxi(1, ceili(float(cost[k]) * price_share())) if int(cost[k]) > 0 else 0
	return out

## Host only. Called by HordeManager for every death.
func add_kills(n: int, peer := 0) -> void:
	if phase == Phase.BOSS: after += n; if peer > 0: stat(peer, "kills", n)
	if phase != Phase.PLAYING: return
	if kills >= cap(): after += n; return
	# Never past the next boss, and never past the goal.
	after += maxi(0, n - (cap() - kills)); n = mini(n, cap() - kills)
	kills += n
	if peer > 0: stat(peer, "kills", n)
	while not _gated and _next_ms < boss_count() and kills >= boss_at(_next_ms):
		splits.append({"kills": boss_at(_next_ms), "time": run_time})
		_next_ms += 1
		kills_milestone.emit(kills)
	if kills >= goal: goal_reached.emit()
	elif kills >= cap(): gate_reached.emit()

## The count stops at every milestone until its boss is beaten, and somebody rings the Siren for it
## (SirenController.cmd_ring), or it comes by itself after BossManager.PATIENCE. Until then the horde comes, coins fall and the clock runs as always, but no kill counts for the
## score: they go into `after`. The goal is the last of these gates, with The Colossus behind it.
func cap() -> int: return boss_at(_next_ms) if _gated and _next_ms < boss_count() else goal
func full() -> bool: return phase == Phase.PLAYING and kills >= cap()
## Full, and nobody has rung yet.
func waiting() -> bool: return full() and not (Game.siren and Game.siren.dead) and not (Game.bosses and Game.bosses.called)
## The boss of this gate is down: the count goes on. Every machine.
## Mini-bosses beaten so far.
func gates() -> int: return clampi(_next_ms, 0, boss_count())
## From 300,000 up every mini-boss that falls leaves the horde tougher: more health, and fists that grow twice as fast. Not in the 50,000.
const GRIT := 0.06
## Every friend makes them hit harder too, in every length. Their health: coop_hp in data/zombies.json.
const FRIEND_FISTS := 0.15
func fists() -> float: return (1.0 + (grit() - 1.0) * 2.0) * (1.0 + FRIEND_FISTS * (Net.player_count() - 1)) * (1.0 + (Game.horde.rage if Game.horde else 0.0))
func grit() -> float: return 1.0 + GRIT * gates() if learning() else 1.0
## The 50,000 is the easy game: nothing makes the zombeans tougher there, and its card says so.
static func hard(kills_wanted: int) -> bool: return kills_wanted >= 300_000
func easy() -> bool: return not hard(goal)
func learning() -> bool: return not easy() and (Game.flag("grit") or not Game.flag("test"))
func pass_gate() -> void:
	if _next_ms >= boss_count(): return
	splits.append({"kills": boss_at(_next_ms), "time": run_time}); _next_ms += 1; kills_milestone.emit(kills)
## Suites that are about something else do not ring: with --test every boss comes by itself and nothing stops.
var _gated := true

func _physics_process(dt: float) -> void:
	if not active(): return
	run_time += dt
	if Game.siren and Game.siren.relaxed: relax_time += dt
	_hist_t += dt
	if _hist_t >= 0.25:
		_hist_t = 0.0
		if Game.horde:
			var by := int(Game.horde.kills_by[HordeManager.Src.PLAYER])
			if _hand_was < 0 or by < _hand_was: _hand_was = by
			hand_kps = lerpf(hand_kps, (by - _hand_was) * 4.0, 0.05); _hand_was = by
			peak_guns = maxi(peak_guns, RunScore.guns_now())
		_hist.append(kills + after)
		if _hist.size() > 13: _hist.remove_at(0)
		if _hist.size() > 1:
			kps = (_hist[-1] - _hist[0]) / (0.25 * (_hist.size() - 1))
			if _hist.size() >= 13: peak_kps = maxf(peak_kps, kps)

static func clock(t: float, tenths := true) -> String:
	var s := int(t)
	var base := "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%02d:%02d" % [s / 60, s % 60]
	return base + (".%d" % int(fmod(t, 1.0) * 10.0) if tenths else "")
