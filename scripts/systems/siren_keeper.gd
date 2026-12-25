class_name SirenKeeper extends RefCounted
## The judgement of the Siren Keeper. It holds the dial the crew chose, backs off while the base is in trouble and
## comes back step by step. A volume that fails twice gets a rest one step lower. Host only, ticked by Automation.
## It never picks silence, never unlocks anything and never fires Overdrive. After an emergency stop it keeps the wish and
## waits: once the base is clear and nobody is at the controls it starts the Siren again.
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
## A mini-boss drives the horde on. With nobody around it goes down to this until the boss has fallen.
const AWAY_BOSS := 40
const RECALL := 360.0
## After a cut: seconds the base has to be clear, the volume it starts again with, and when a stray sleeper in the base
## no longer keeps it waiting.
const CLEAR := 20.0
const AGAIN := 30
const ENOUGH := 240.0
## Scratches on a hall healthier than this are no trouble.
const SCRATCH := 0.9
## Somebody out at the portal calls more than the dial says (SirenController.danger): nothing to learn from that.
const LURED := 0.1
## How much the crew wants it to dare: times the bodies and losses it lives with.
const STANCES: Array[String] = ["Careful", "Steady", "Greedy"]
const DARE: Array[float] = [0.7, 1.0, 1.5]
enum { HOLD, LOW, CUT, HUSH, OFF, DONE }
const REST := 240.0

var auto: Automation
## What the crew wants. 0: nobody has touched the Siren yet. Silence does not change it, see hush.
var want := 0
## 0, or why the Siren is silent: 1 the emergency stop, 2 somebody turned the dial to zero.
var hush := 0
var _hush_t := 0.0; var _quiet_t := 0.0
## What it last backed off from: &"hall", &"inside", &"losses", &"dark", and the count and limit then.
var why := &""
var _n := 0; var _room := 0
var _see := &""; var _see_n := 0; var _see_room := 0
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

## Somebody turned the dial. That is the new target, and it wipes every lesson. Silence is a pause: the target stays.
func by_hand(v: int) -> void:
	if v <= 0:
		if hush == 0: hush = 2; _hush_t = 0.0; _quiet_t = 0.0
		if want <= 0: want = Game.siren.volume
		_last = 0; _known = true; _down = false; _hold_t = 0.0
		return
	hush = 0; want = v; _last = v; _known = true; _hand_t = RESPECT; _hold_t = 0.0; _bad_t = 0.0; _down = false; _calm = true
	_fails.clear(); _ceil = 9999; _rest = REST
	if soft: _harden()
## The dial moved for a reason that is nobody's wish: a boss came or went, see SirenController._mind_boss.
func moved(v: int) -> void: _last = v
func mix_by_hand() -> void: mix = Game.siren.mix.duplicate(); soft = false

func lost_one() -> void: _losses.append(GameState.run_time)
func border_moved() -> void: _cells.clear()

func tick(dt: float, here: bool) -> void:
	var s := Game.siren
	if s == null or s.dead or GameState.phase != GameState.Phase.PLAYING: return
	if s.volume != _last:
		# Not a person at the console and not us. A new volume is a new wish, silence is an accident to be mended.
		if s.volume > 0: want = s.volume; hush = 0
		_last = s.volume
	if hush == 2 and s.cut: hush = 1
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
	var lit := Game.dawn != null and Game.dawn.lit; var away := auto.crew_idle() >= AWAY; var most := mini(AWAY_LIT, s.cap() - 10)  # Never the very end: there the portals flood, and that is for somebody who watches.
	_ring(dt, bad, lit, away)
	if hush > 0: _wait(dt, bad, lit, away); return
	if _hand_t > 0.0: return
	if lit and away and want < most: want = most; auto.say("away", want)
	if away and _raging() and s.volume > _least(AWAY_BOSS): _down = true; _dial(AWAY_BOSS); return
	if s.volume <= 0:
		if _clear_t >= 5.0: _dial(mini(30, goal(lit, away)))
	elif bad > 0: _back_off(bad)
	elif _clear_t >= 8.0 and _hold_t <= 0.0: _come_back(lit, away)

## Silent because somebody wanted it. A cut always ends once they rest. A dial turned to zero is only overruled in a
## village that runs itself: that one has to win with nobody there.
func _wait(dt: float, bad: int, lit: bool, away: bool) -> void:
	_hush_t += dt; _quiet_t = _quiet_t + dt if bad == 0 and inside() == 0 else 0.0
	if not away or (hush == 2 and not auto.running()): return
	if _quiet_t < CLEAR and (bad > 0 or _hush_t < ENOUGH): return
	hush = 0; _down = true; _calm = true; _hold_t = 4.0; _clear_t = 0.0
	_dial(mini(AGAIN, goal(lit, away))); auto.say("again", want)

## Nobody is here and the count stands at a milestone: a village that runs itself rings for that boss too, once it is whole.
## Never for The Colossus. That one is left to its own clock.
const RING_AFTER := 20.0
var _ring_t := 0.0
func _ring(dt: float, bad: int, lit: bool, away: bool) -> void:
	var hall := Game.build.town_hall if Game.build else null
	var fit := GameState.waiting() and GameState.kills < GameState.goal and away and (lit or auto.running()) and bad == 0 and hall != null and hall.ratio() > 0.85
	_ring_t = _ring_t + dt if fit else 0.0
	if _ring_t >= RING_AFTER: _ring_t = 0.0; auto.say("ring", 0); Game.siren.ring()

func _back_off(bad: int) -> void:
	if _hold_t > 0.0 or (bad == 1 and _bad_t < 3.0): return
	var v := Game.siren.volume
	why = _see; _n = _see_n; _room = _see_room
	if _calm:
		_calm = false
		if Game.siren.danger <= LURED: _learn(v)
	if not _down: _down = true; auto.say("down", v)
	_hold_t = 6.0
	if v > _least(FLOOR): _dial(int(v * (0.5 if bad == 2 else 0.75) / 10.0) * 10)
	elif _bad_t > 20.0 and not soft: _soften()

func _come_back(lit: bool, away: bool) -> void:
	_calm = true
	var v := Game.siren.volume; var g := goal(lit, away)
	if v < g: _hold_t = 2.5 if lit else 4.0; _dial(mini(g, v + step_of(g)))
	elif v > g: _dial(g)
	elif soft: _hold_t = 10.0; _harden()
	elif _down and v >= mini(want, Game.siren.cap() - (10 if away else 0)): _down = false; auto.say("back", v)

## The volume to be at when all is well right now.
func goal(lit: bool, away: bool) -> int:
	# Nobody is there: a notch below the end, or every portal would pour (WaveDirector.full).
	var g := mini(mini(want, _ceil), Game.siren.cap() - (10 if away else 0))
	if away and _raging(): return mini(g, _least(AWAY_BOSS))
	return g if lit or not away else mini(g, maxi(AWAY_DARK, Game.siren.volume))

static func _raging() -> bool: return Game.bosses != null and Game.bosses.rage() > 0.0

## A boss keeps the dial up for the Keeper as well.
static func _least(v: int) -> int: return maxi(v, Game.siren.lowest())
func _dial(v: int) -> void:
	v = clampi(v, _least(FLOOR), Game.siren.cap())
	if v == Game.siren.volume: return
	Game.siren.own = SirenController.LEAVE
	auto.work.count("turns")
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
	_see = &""
	if Game.siren._hall_hurt < 1.5 and b.town_hall.ratio() < SCRATCH: out = 2 if b.town_hall.ratio() < 0.6 else 1; _see = &"hall"
	var most := room(); var n := inside()
	if n > most: out = maxi(out, 2 if n > most * 3.0 else 1); _see = &"inside"; _see_n = n; _see_room = int(most)
	while not _losses.is_empty() and now - float(_losses[0]) > 12.0: _losses.pop_front()
	var many := maxf(3.0, b.buildings.size() * 0.02 * DARE[auto.treasury.stance])
	if _losses.size() >= many: out = maxi(out, 2 if _losses.size() >= many * 3.0 else 1); _see = &"losses" if _see == &"" else _see; _see_n = _losses.size() if _see == &"losses" else _see_n
	if Game.dawn and Game.dawn.lit and Game.dawn.dim: out = maxi(out, 1); _see = &"dark" if _see == &"" else _see
	return out

## Bodies in the base that it lives with.
func room() -> float: return (8.0 + 0.6 * Game.build.of_kind("turret").size()) * DARE[auto.treasury.stance]

# ---------------------------------------------------------------- what it says

## [state, volume now, volume wanted, ceiling or 0, seconds the ceiling or the wait still lasts, why, count, limit]. Plain
## values: the host sends them, line() turns them into words on every machine.
func status() -> Array:
	var s := Game.siren; var now := GameState.run_time
	if s == null or s.dead or GameState.phase != GameState.Phase.PLAYING: return [DONE, 0, 0, 0, 0, "", 0, 0]
	if hush > 0 and s.volume <= 0:
		var left := maxf(AWAY - auto.crew_idle(), CLEAR - _quiet_t)
		return [CUT if hush == 1 else HUSH, 0, want, 0, ceili(maxf(0.0, left)), "rest" if hush == 1 or auto.running() else "", 0, 0]
	if want <= 0: return [OFF, 0, 0, 0, 0, "", 0, 0]
	var low := s.lowest()
	if low > 0 and s.volume <= low and (want > low or hush > 0): return [LOW, s.volume, mini(want, s.cap()), 0, 0, "boss", 0, 0]
	var full := mini(want, s.cap()); var lid := _ceil if _ceil < full else 0
	return [HOLD if s.volume >= full else LOW, s.volume, full, lid, ceili(_ceil_until - now) if lid > 0 else 0, String(why), _n, _room]
static func line(st: Array) -> String:
	if st.size() < 8: return ""
	match int(st[0]):
		HOLD: return "Holding your %d%%" % st[1]
		CUT, HUSH:
			if st[5] == "": return "Silent until you turn the dial"
			return ("You cut it. " if st[0] == CUT else "Silent. ") + ("Back in %s" % GameState.clock(st[4], false) if st[4] < int(AWAY) else "Back when you rest a minute")
		OFF: return "Turn the dial once, it holds it"
		DONE: return "Its work is done"
	var out := "At %d of %d%%: " % [st[1], st[2]]
	match String(st[5]):
		"hall": out += "Town Hall hurt"
		"inside": out += "%d inside, limit %d" % [st[6], st[7]]
		"losses": out += "%d buildings lost" % st[6]
		"boss": out += "a boss is here"
		"dark": out += "the sun is out"
		_: out += "climbing"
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

const SAVED: Array[String] = ["hush", "_hush_t", "_quiet_t", "why", "_n", "_room", "want", "mix", "soft", "_last", "_known", "_hand_t", "_hold_t", "_bad_t", "_clear_t", "_down", "_calm", "_ceil", "_ceil_until", "_rest", "_fails", "_losses"]
