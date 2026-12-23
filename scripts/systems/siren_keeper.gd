class_name SirenKeeper extends RefCounted
## The judgement of the Siren Keeper. It holds the dial the crew chose, backs off while the base is in trouble and
## comes back step by step. A volume that fails twice gets a rest one step lower. Host only, ticked by Automation.
## It never picks silence, never unlocks anything and never fires Overdrive.
const FLOOR := 10
## Seconds a dial turned by a person is left alone, whatever happens.
const RESPECT := 12.0
## Bodies this deep behind the border are inside, not at the wall.
const DEEP := 7.0
## With nobody around for AWAY seconds: how far it climbs back before the Dawn Engine is lit, and what it aims for after.
## The first keeps idling from winning early, the second keeps a dial left low from stalling a won run.
const AWAY := 60.0
const AWAY_DARK := 240
const AWAY_LIT := 500
const RECALL := 360.0
const REST := 240.0

var auto: Automation
## What the crew wants. 0: they chose silence, or nobody has touched the Siren yet.
var want := 0
var mix := PackedInt32Array([100, 0, 0, 0, 0])
## The heavy tiers are switched off for now.
var soft := false
## The volume this node last saw or set. Anything else came from outside.
var _last := 0
var _known := false
var _hand_t := 0.0; var _hold_t := 0.0; var _bad_t := 0.0; var _clear_t := 0.0
## True from the first step down until the crew's volume is back.
var _down := false
## It was calm since the last failure: one long siege counts once.
var _calm := true
var _ceil := 9999; var _ceil_until := 0.0; var _rest := REST
## [volume, run time] of recent failures, and run times of recent building losses.
var _fails: Array = []
var _losses: Array = []
var _cells := PackedInt32Array()

static func step_of(v: int) -> int: return maxi(10, int(v * 0.01) * 10)

## Somebody turned the dial. That is the new target, and it wipes every lesson.
func by_hand(v: int) -> void:
	want = v; _last = v; _known = true; _hand_t = RESPECT; _hold_t = 0.0; _bad_t = 0.0; _down = false; _calm = true
	_fails.clear(); _ceil = 9999; _rest = REST
	if soft: _harden()
func mix_by_hand() -> void: mix = Game.siren.mix.duplicate(); soft = false

func lost_one() -> void: _losses.append(GameState.run_time)
func border_moved() -> void: _cells.clear()

func tick(dt: float, here: bool) -> void:
	var s := Game.siren
	if s == null or s.dead or GameState.phase != GameState.Phase.PLAYING: return
	if s.volume != _last:
		# Not a person at the console and not us. A new volume is a new wish, silence is an accident to be mended.
		if s.volume > 0: want = s.volume
		_last = s.volume
	if not soft: mix = s.mix.duplicate()
	if not here:
		if not _known: want = s.volume
		return
	_known = true
	if want <= 0: return
	_hand_t -= dt; _hold_t -= dt
	if _ceil < 9999 and GameState.run_time > _ceil_until: _ceil = 9999
	var bad := trouble()
	if bad > 0: _bad_t += dt; _clear_t = 0.0
	else: _bad_t = maxf(0.0, _bad_t - dt); _clear_t += dt
	if _hand_t > 0.0: return
	var lit := Game.dawn != null and Game.dawn.lit; var away := auto.crew_idle() >= AWAY; var most := mini(AWAY_LIT, s.cap())
	if lit and away and want < most: want = most; auto.say("away", want)
	if s.volume <= 0:
		if _clear_t >= 5.0: _dial(mini(30, goal(lit, away)))
	elif bad > 0: _back_off(bad)
	elif _clear_t >= 8.0 and _hold_t <= 0.0: _come_back(lit, away)

func _back_off(bad: int) -> void:
	if _hold_t > 0.0 or (bad == 1 and _bad_t < 3.0): return
	var v := Game.siren.volume
	if _calm: _calm = false; _learn(v)
	if not _down: _down = true; auto.say("down", v)
	_hold_t = 6.0
	if v > FLOOR: _dial(int(v * (0.5 if bad == 2 else 0.75) / 10.0) * 10)
	elif _bad_t > 20.0 and not soft: _soften()

func _come_back(lit: bool, away: bool) -> void:
	_calm = true
	var v := Game.siren.volume; var g := goal(lit, away)
	if v < g: _hold_t = 2.5 if lit else 4.0; _dial(mini(g, v + step_of(g)))
	elif v > g: _dial(g)
	elif soft: _hold_t = 10.0; _harden()
	elif _down and v >= mini(want, Game.siren.cap()): _down = false; auto.say("back", v)

## The volume to be at when all is well right now.
func goal(lit: bool, away: bool) -> int:
	var g := mini(mini(want, _ceil), Game.siren.cap())
	return g if lit or not away else mini(g, maxi(AWAY_DARK, Game.siren.volume))

func _dial(v: int) -> void:
	v = clampi(v, FLOOR, Game.siren.cap())
	if v == Game.siren.volume: return
	_last = v; Net.broadcast(&"siren", &"ev_volume", [v])

func _learn(v: int) -> void:
	var now := GameState.run_time; var gap := step_of(v)
	_fails = _fails.filter(func(f: Array) -> bool: return now - float(f[1]) < RECALL)
	if not _fails.any(func(f: Array) -> bool: return absi(int(f[0]) - v) <= gap): _fails.append([v, now]); return
	_fails.clear()
	_ceil = maxi(FLOOR, v - gap); _ceil_until = now + _rest; _rest = minf(_rest * 1.5, REST * 2.5)
	auto.say("learn", _ceil)

## At the bottom of the dial and still losing: the big ones stay home too.
func _soften() -> void:
	var m := Game.siren.mix.duplicate(); var move := m[2] + m[3] + m[4]
	if move <= 0: return
	soft = true; m[2] = 0; m[3] = 0; m[4] = 0; m[0] += move
	Net.broadcast(&"siren", &"ev_mix", [m])
func _harden() -> void: soft = false; Net.broadcast(&"siren", &"ev_mix", [mix])

## 0 fine, 1 more than the base can take, 2 about to go wrong.
func trouble() -> int:
	var b := Game.build; var h := Game.horde; var now := GameState.run_time; var out := 0
	if b == null or h == null or b.town_hall == null: return 0
	if Game.siren._hall_hurt < 1.5: out = 2 if b.town_hall.ratio() < 0.6 else 1
	var room := 8.0 + 0.6 * b.of_kind("turret").size(); var n := inside()
	if n > room: out = maxi(out, 2 if n > room * 3.0 else 1)
	while not _losses.is_empty() and now - float(_losses[0]) > 12.0: _losses.pop_front()
	var many := maxf(3.0, b.buildings.size() * 0.02)
	if _losses.size() >= many: out = maxi(out, 2 if _losses.size() >= many * 3.0 else 1)
	if Game.dawn and Game.dawn.lit and Game.dawn.dim: out = maxi(out, 1)
	return out

## Bodies well behind the border. The grid is coarse (8 m), so its cells are picked once per border.
func inside() -> int:
	if _cells.is_empty():
		var k := HordeManager.HN; var size := HordeManager.HCELL
		for c in k * k:
			@warning_ignore("integer_division")
			var at := Vector3((c % k) * size - HordeManager.HALF + size * 0.5, 0, (c / k) * size - HordeManager.HALF + size * 0.5)
			if Game.build.border_distance(at) < -DEEP: _cells.append(c)
	var n := 0
	for c in _cells: n += Game.horde._count[c]
	return n

const SAVED: Array[String] = ["want", "mix", "soft", "_last", "_known", "_hand_t", "_hold_t", "_bad_t", "_clear_t", "_down", "_calm", "_ceil", "_ceil_until", "_rest", "_fails", "_losses"]
