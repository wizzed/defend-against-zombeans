class_name Automation extends Node
## The six jobs a village can do without its people, and the Siren Keeper's judgement. See docs/AUTOMATION.md.
## The host decides; job states go out as events, so HUD, tests and late joiners only read them here.
signal job_changed(id: StringName, on: bool)
## All six jobs run (or stopped doing so).
signal self_running(on: bool)

const JOBS: Array[StringName] = [&"collect", &"repair", &"rebuild", &"upgrade", &"siren", &"strike"]
const NAMES := {&"collect": "Collect", &"repair": "Repair", &"rebuild": "Rebuild", &"upgrade": "Upgrade", &"siren": "Siren", &"strike": "Strike"}
const HINTS := {&"collect": "Loot left lying banks at half. Build a Drone Hub", &"repair": "Build an Auto-Repair Bay", &"rebuild": "Upgrade a Repair Bay to level 2",
	&"upgrade": "Build an Auto-Upgrader", &"siren": "Build a Siren Keeper", &"strike": "Light the Dawn Engine"}

## This player's body is safe after this long without input, while the village runs itself.
const REST_AFTER := 20.0

## Bit per job, in the order of JOBS.
var _on := 0
var _t := 0.0
## Host only: what the Siren Keeper thinks and what the rebuilding crew is up to.
var keeper := SirenKeeper.new()
var crew := RebuildCrew.new()
## What the machines may spend, and what they do. Everyone has these two, the host fills them.
var treasury := Treasury.new()
var work := VillageWork.new()
## Seconds since the player on this machine touched anything, their own clock.
var _idle := 0.0
var _look_was := Vector2.ZERO
## Host: other players -> seconds since they last touched anything. Clients report while they are awake.
var _others := {}
var _tell_t := 0.0
var _said := {}

func _enter_tree() -> void:
	Game.auto = self
	keeper.auto = self; crew.auto = self
func _exit_tree() -> void:
	if Game.auto == self: Game.auto = null
func _ready() -> void:
	if Game.build == null: return
	Game.build.removed.connect(func(b: Building, destroyed: bool) -> void:
		if destroyed and Net.is_host(): keeper.lost_one(); crew.fell(b))
	Game.build.border_changed.connect(keeper.border_moved)

# ---------------------------------------------------------------- readings

## [{id: StringName, name: String, on: bool, hint: String, text: String, thin: bool}], always six, always in this order.
## hint says what is missing, "" for a running job. text says what a running job does right now, thin that it is not much:
## less than half of the base in reach, or waiting.
func jobs() -> Array:
	var out := []
	for id in JOBS: out.append({"id": id, "name": NAMES[id], "on": on(id), "hint": "" if on(id) else String(HINTS[id]), "text": work.line(id) if on(id) else "", "thin": on(id) and work.thin(id)})
	return out
## The Siren is silent and the Siren Keeper waits for its moment: the village does not run right now.
func waiting() -> bool: return on(&"siren") and not work.now.is_empty() and work.now.keeper[0] in [SirenKeeper.CUT, SirenKeeper.HUSH]
## For the summary: [{id, name, text}], what each job did in the whole run. Jobs that never did anything are left out.
func report() -> Array:
	var out := []
	for id in JOBS: if work.whole(id) != "": out.append({"id": id, "name": NAMES[id], "text": work.whole(id)})
	return out
func on(id: StringName) -> bool: return (_on >> JOBS.find(id)) & 1 == 1
func running() -> bool: return _on == (1 << JOBS.size()) - 1

## Seconds without any input from the player on this machine.
func idle() -> float: return _idle
## The same for whoever touched something last, in the whole crew. Host only.
func crew_idle() -> float:
	var out := _idle
	for p: int in _others: out = minf(out, _others[p])
	return out
## Nothing chases or hurts this machine's player now: they are away, and the village runs itself.
func resting() -> bool: return _idle >= REST_AFTER and running()
## Auto-Upgraders let the rebuilding crew go first, and never spend what it needs.
func rebuilding() -> bool: return crew.first()
func owed() -> Dictionary: return crew.owed
## What upgraders leave in the bank: the bill of the rebuilding crew, and what the Treasury keeps.
func held() -> Dictionary:
	var out := crew.owed.duplicate(); BuildPlan.add(out, treasury.leave(&"upgrade"))
	return out
## More zombies in the base than it can live with. Host only.
func crowded() -> bool: return Game.build != null and Game.build.town_hall != null and keeper.inside() > keeper.room()

# ---------------------------------------------------------------- the player

func _input(e: InputEvent) -> void:
	if Game.automated() or _watching(): return
	if e is InputEventMouseMotion and e.relative.length() < 2.0: return
	if e is InputEventJoypadMotion and absf(e.axis_value) < 0.35: return
	_idle = 0.0

## Changing the picture of the Watch view is not a hand on the village.
static func _watching() -> bool: return Game.hud != null and Game.hud.idle != null and Game.hud.idle.watching

## Held keys and sticks send no events, and bots send none at all, so what the body does is watched too.
func _watch(dt: float) -> void:
	_idle += dt; _tell_t -= dt
	var p := Game.player
	if p:
		var at := Vector2(p.yaw, p.pitch)
		if at.distance_to(_look_was) > 0.002 or p._move_input().length() > 0.1: _idle = 0.0
		_look_was = at
	if not Game.automated() and Input.is_anything_pressed() and not _watching(): _idle = 0.0
	if Net.is_host():
		for k: int in _others.keys():
			if Game.players.has(k): _others[k] = float(_others[k]) + dt
			else: _others.erase(k)
		for k: int in Game.players: if k != Net.my_id() and not _others.has(k): _others[k] = 0.0
	elif _idle < 5.0 and _tell_t <= 0.0: _tell_t = 5.0; Net.send_cmd(&"auto", &"cmd_awake")

func cmd_awake() -> void:
	if Net.is_host() and Net.cmd_sender != Net.my_id(): _others[Net.cmd_sender] = 0.0

# ---------------------------------------------------------------- host

func _physics_process(dt: float) -> void:
	if not GameState.active(): return
	_watch(dt)
	if not Net.is_host(): return
	_t -= dt
	if _t > 0.0 or Game.build == null: return
	_t = 0.5
	var now := _look()
	if now != _on: Net.broadcast(&"auto", &"ev_jobs", [now])
	keeper.tick(0.5, on(&"siren"))
	crew.tick(0.5)
	treasury.tick(0.5)
	if work.tick(0.5, self) and Net.is_online(): Net.broadcast_others(&"auto", &"ev_work", [work.now, work.sum])

func ev_work(now: Dictionary, sum: Dictionary) -> void: work.now = now; work.sum = sum

## One setting of the Treasury card, from anybody.
func cmd_treasury(key: String, v: int) -> void:
	if Net.is_host() and treasury.change(key, v): Net.broadcast(&"auto", &"ev_treasury", [treasury.state(), Net.cmd_sender])
func ev_treasury(s: Dictionary, peer: int) -> void:
	treasury.set_state(s)
	if peer != Net.my_id() and Game.hud: Game.hud.toast("%s changed the Treasury" % Net.name_of(peer), Color("#ffc93c"))

## Called by the Siren when a person turned the dial or the mix, before it moves. 0 is the emergency stop or a dial at zero:
## the Keeper remembers what they had and waits.
func dial_by_hand(v: int) -> void: keeper.by_hand(v)
func mix_by_hand() -> void: keeper.mix_by_hand()

## One quiet line on every machine, never the same kind twice in 20 seconds.
func say(what: String, v: int) -> void:
	if GameState.run_time - float(_said.get(what, -99.0)) < 20.0: return
	_said[what] = GameState.run_time; Net.broadcast(&"auto", &"ev_say", [what, v])

func _look() -> int:
	var b := Game.build
	if b == null: return 0
	var have: Array[bool] = [not b.working("scavenger").is_empty() or not b.working("magnet").is_empty(), not b.working("repair").is_empty(),
		b.working("repair").any(func(x: Building) -> bool: return x.level >= 2), not b.working("upgrader").is_empty(), not b.working("keeper").is_empty(), Game.dawn != null and Game.dawn.lit]
	var bits := 0
	for i in have.size(): if have[i]: bits |= 1 << i
	return bits

func ev_jobs(bits: int) -> void:
	var was := _on; var ran := running(); _on = bits
	for i in JOBS.size(): if (was ^ bits) >> i & 1: job_changed.emit(JOBS[i], (bits >> i) & 1 == 1)
	if running() != ran: self_running.emit(running())

func ev_say(what: String, v: int) -> void:
	if Game.hud == null: return
	match what:
		"down": Game.hud.toast("Siren Keeper: too much at %d, turning it down" % v, Color("#ffb62e"))
		"back": Game.hud.toast("Siren Keeper: all clear, back at %d" % v, Color("#8fd14f"))
		"learn": Game.hud.toast("Siren Keeper: holding %d for a few minutes" % v, Color("#ffb62e"))
		"again": Game.hud.toast("Siren Keeper: all clear and nobody here, back to %d" % v, Color("#8fd14f"))
		"ring": Game.hud.toast("Siren Keeper: nobody here, so it rings for the boss", Color("#ffc93c"))
		"away": Game.hud.toast("Siren Keeper: nobody at the dial, heading for %d" % v, Color("#ffc93c"))

func ev_rebuilt(from: Vector3, at: Vector3) -> void:
	if Game.fx: Game.fx.beam(from, at + Vector3.UP * 1.5, Color("#8fd14f"), 0.25, 0.4)

func net_state() -> Dictionary: return {"on": _on, "bank": treasury.state(), "sum": work.sum}
func net_apply(s: Dictionary) -> void:
	_on = int(s.on); treasury.set_state(s.get("bank", {})); work.sum.merge(s.get("sum", {}), true)
func save_state() -> Dictionary:
	return {"keeper": RunSave.pick(keeper, SirenKeeper.SAVED), "crew": RunSave.pick(crew, RebuildCrew.SAVED), "bank": RunSave.pick(treasury, Treasury.SAVED), "t": _t}
func save_apply(s: Dictionary) -> void:
	RunSave.put(keeper, s.get("keeper", {})); RunSave.put(crew, s.get("crew", {})); RunSave.put(treasury, s.get("bank", {})); _t = s.get("t", 0.0)
	keeper.border_moved(); _idle = 0.0
