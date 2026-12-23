class_name Hype extends Node
## What effort does once the Dawn Engine is lit: the harder the crew fights by hand, the more of the horde comes
## running, up to DawnEngine.CALL. See docs/AUTOMATION.md. Host counts, everyone sees it.
##
## Two halves. Being in the fight: each hit on the crowd is worth a fraction of a second of effort, a few hits a second are
## a full second's worth, and nothing is ever worth more. That alone fills the meter to THERE, with any gun. The rest is what
## the shooting does: zombies killed by hand, all players together, HAND of them a second for a full meter. So a held trigger
## on a pistol calls in a few more, and somebody who mows them down calls in twice as many.
## Turrets, soldiers, fire and automatic sweeps never count.
signal step_changed(n: int)

## value reaches STEPS[n - 1] at step n. Step 0 has no name.
const STEPS: Array[float] = [0.2, 0.4, 0.6, 0.8, 0.98]
const NAMES: Array[String] = ["", "Warming up", "Rowdy", "Roaring", "Unstoppable", "Full Hype"]
## A step is lost only this far below its mark, so the meter does not flicker on it.
const HOLD_STEP := 0.05
## Hits on the crowd that make one second of effort. A last blow, a head and a weak point count extra.
const NEED := 5.0
const KILL := 3.0
const HEAD := 1.0
const WEAK := 4.0
## Below this a hit is a tickle, whatever a client says.
const TICKLE := 2.0
## One great shot is worth at most this many seconds of effort.
const DEEP := 1.2
## Effort is averaged over about this long, and this much of it is a full meter: shooting well for 60% of the time holds it.
const OVER := 20.0
const FULL := 0.4
## Seconds from empty to full at best, seconds of rest it forgives, seconds from full to empty after that.
const FILL := 42.0
const GRACE := 20.0
const DRAIN := 60.0
## How far being there fills it, and the kills by hand per second (over about HAND_OVER seconds) that fill the rest. The first
## ones count most: ten a second are a third of the way, not a tenth.
const THERE := 0.45
const HAND := 90.0
const HAND_OVER := 12.0
const REVIVE := 0.2
const REVIVE_GAP := 60.0
## A sweep aimed by hand that really burned something.
const SWEEP := 0.12
## A finger taped to the trigger is not effort: hits count only this long after the player last moved, looked around or
## pressed something new.
const AWAKE := 15.0
## Mouse travel in pixels that is a look and not a nudge of the desk.
const NUDGE := 120.0
const CHEER_GAP := 10.0

## 0..1. Zero until the Dawn Engine is lit.
var value := 0.0
## 0..5, see STEPS.
var step := 0

## peer -> seconds of effort not used up yet.
var _deep := {}
## peer -> effort over the last OVER seconds, 0..1.
var _busy := {}
## Zombies killed by hand a second, the whole crew.
var hand := 0.0
var _hand_n := 0
var _low := 0.0
var _seen := {}      ## peer -> revives already counted
var _thanks := 0.0   ## Until the next revive counts.
var _awake := {}     ## peer -> seconds left, see AWAKE
var _pose := {}      ## peer -> [position, yaw, pitch] they were last seen to change
var _nudge := 0.0
var _lit_t := 0.0    ## Seconds with a burning engine, and the parts of them that make up share() and full_share().
var _sum := 0.0
var _full_t := 0.0
var _sync := 0.0; var _sent := -1.0
var _to := 0.0       ## Clients glide toward what the host said.
var _cheer := 0.0
## Run seconds since this player last touched a control, counted from when the village ran itself. See hands_off().
var _still := 0.0
var _alone := false

func _enter_tree() -> void: Game.hype = self
func _exit_tree() -> void:
	if Game.hype == self: Game.hype = null
func _ready() -> void:
	if Game.dawn: Game.dawn.lit_up.connect(_lit)

# ---------------------------------------------------------------- readings

## True while Hype does anything: the engine burns.
func on() -> bool: return Game.dawn != null and Game.dawn.running()
func step_name() -> String: return NAMES[step]
## Seconds the engine has burned so far.
func lit_time() -> float: return _lit_t
## Average value since the engine was lit, 0..1. For the summary.
func share() -> float: return _sum / _lit_t if _lit_t > 0.0 else 0.0
## Part of the time since then at the top step, 0..1.
func full_share() -> float: return _full_t / _lit_t if _lit_t > 0.0 else 0.0
## Seconds this player has not touched a control since the village runs itself. A job that stops for a while (the
## Colossus steps on things) does not end it, a key, a button or a look around does.
func hands_off() -> float: return _still

# ---------------------------------------------------------------- what counts (host)

## A player's own shot, gadget, strike or aimed sweep hurt something. Called by HordeManager.damage.
func hit(peer: int, amount: float, killed: bool, head := false, weak := false) -> void:
	if peer <= 0 or not amount >= TICKLE or float(_awake.get(peer, 0.0)) <= 0.0: return
	# A sweep aimed by hand burns hundreds and has its own reward.
	if killed and not (Game.dawn and Game.dawn.sweeping and Game.dawn.shooter == peer): _hand_n += 1
	_add(peer, (1.0 + (KILL if killed else 0.0) + (HEAD if head else 0.0) + (WEAK if weak else 0.0)) / NEED)

func _add(peer: int, seconds: float) -> void:
	_deep[peer] = minf(DEEP, float(_deep.get(peer, 0.0)) + seconds)

## Straight onto the meter.
func award(amount: float) -> void:
	if on(): value = clampf(value + amount, 0.0, 1.0)

## First Light hands over a full meter, and the grace starts when its rush is over.
func _lit() -> void:
	value = 1.0; _to = 1.0; step = STEPS.size(); _low = -DawnEngine.RUSH_TIME; _cheer = 30.0
	step_changed.emit(step)

# ---------------------------------------------------------------- ticking

func _physics_process(dt: float) -> void:
	_cheer -= dt
	if not GameState.active(): return
	_nudge = maxf(0.0, _nudge - NUDGE * dt)
	if not _alone: _alone = Game.auto != null and Game.auto.running()
	else: _still += dt
	if on():
		_lit_t += dt; _sum += value * dt
		if step == STEPS.size(): _full_t += dt
	if Net.is_host(): _count(dt)
	else: value = move_toward(value, _to, dt * 0.5)
	_steps()

func _count(dt: float) -> void:
	_watch(dt)
	var sum := 0.0
	for p: int in _deep:
		var used := minf(dt, float(_deep[p])); _deep[p] = float(_deep[p]) - used
		_busy[p] = lerpf(float(_busy.get(p, 0.0)), used / dt, 1.0 - exp(-dt / OVER))
		# Everybody's effort adds up. Someone resting adds nothing and costs nothing.
		sum += float(_busy[p])
	hand = lerpf(hand, _hand_n / dt, 1.0 - exp(-dt / HAND_OVER)); _hand_n = 0
	_thanks -= dt
	for p: int in GameState.stats:
		var r := float(GameState.stats[p].get("revives", 0.0))
		if r > float(_seen.get(p, 0.0)) and _thanks <= 0.0: _thanks = REVIVE_GAP; award(REVIVE)
		_seen[p] = r
	if Game.dawn == null or not Game.dawn.lit: value = 0.0
	elif Game.dawn.dim or (Game.horde and Game.horde.relaxed): pass  # Nobody can fight for it now, so it waits.
	else:
		var want := minf(1.0, sum / FULL) * THERE + sqrt(clampf(hand / HAND, 0.0, 1.0)) * (1.0 - THERE)
		if want >= value: value = minf(want, value + dt / FILL); _low = minf(_low + dt, 0.0)
		else:
			_low += dt
			if _low > GRACE: value = maxf(want, value - dt / DRAIN)
	if not Net.is_online(): return
	_sync -= dt
	if _sync <= 0.0 and absf(value - _sent) > 0.004: _sync = 0.4; _sent = value; Net.broadcast_others(&"hype", &"ev_value", [value])
func ev_value(v: float) -> void: _to = v

## Who is really there? Judged from what the host sees of everybody, so it is the same rule for all. A view that turns the
## same way all the time is a stick somebody leaned on, and so is a body that walks one way for ever: only a change counts.
func _watch(dt: float) -> void:
	for p: int in Game.players:
		var n: Node3D = Game.players[p]
		if not is_instance_valid(n): continue
		_awake[p] = maxf(0.0, float(_awake.get(p, 0.0)) - dt)
		var tilt: Variant = n.get("pitch"); var up: float = tilt if tilt is float else 0.0
		var was: Array = _pose.get(p, [])
		if not was.is_empty():
			var at: Vector3 = was[0]; var yaw: float = was[1]; var pit: float = was[2]
			if at.distance_to(n.global_position) < 1.0 and absf(angle_difference(yaw, n.rotation.y)) < 0.05 and absf(pit - up) < 0.05: continue
			var way := [(n.global_position - at).normalized() if at.distance_to(n.global_position) >= 0.3 else Vector3.ZERO, signf(snappedf(angle_difference(yaw, n.rotation.y), 0.02)), signf(snappedf(up - pit, 0.02))]
			if was[3].is_empty() or (way[0] as Vector3).distance_to(was[3][0]) > 0.6 or way[1] != was[3][1] or way[2] != was[3][2]: _awake[p] = AWAKE
			_pose[p] = [n.global_position, n.rotation.y, up, way]
		else: _pose[p] = [n.global_position, n.rotation.y, up, []]

func _steps() -> void:
	var n := 0
	for i in STEPS.size():
		if value >= STEPS[i] - (HOLD_STEP if step > i else 0.0): n = i + 1
	if n == step: return
	var up := n > step; step = n
	step_changed.emit(n)
	if up and _cheer <= 0.0: _cheer = CHEER_GAP; _party()

## The village notices. Higher steps sound brighter.
func _party() -> void:
	Audio.play(&"act_rise" if step == STEPS.size() else &"milestone", -5.0 if step < STEPS.size() else -2.0, 0.9 + 0.06 * step)
	if Game.units: Game.units.cheer(1.2 + 0.4 * step)

## Any new key or button except pausing, and any real look around. Menus that pause the game do not get here.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_nudge += e.relative.length()
		if _nudge > NUDGE: _touch()
	elif e is InputEventJoypadMotion:
		# A stick that rests off its middle sends about the same value again and again.
		if absf(e.axis_value - float(_stick.get(e.axis, 0.0))) > 0.3:
			_stick[e.axis] = e.axis_value
			if absf(e.axis_value) > 0.5: _touch()
	elif e.is_pressed() and not e.is_echo() and not (e.is_action("pause") or e.is_action("ui_cancel")): _touch()
var _stick := {}
func _touch() -> void:
	_still = 0.0; _alone = false; _nudge = 0.0; _awake[Net.my_id()] = AWAKE

# ---------------------------------------------------------------- joining and saving

func net_state() -> Dictionary: return {"v": value, "t": _lit_t, "s": _sum, "f": _full_t}
func net_apply(s: Dictionary) -> void:
	value = s.v; _to = value; _sent = value; _lit_t = s.t; _sum = s.s; _full_t = s.f
	step = 0
	for i in STEPS.size(): if value >= STEPS[i]: step = i + 1
func save_state() -> Dictionary: return RunSave.pick(self, ["_busy", "hand", "_low", "_seen", "_thanks", "_still", "_alone"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)
