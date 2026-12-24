class_name BossManager extends Node3D
## Spawns, syncs and buries the big ones, and directs the finale from the last kill to Victory.
signal boss_started(big: BigEnemy)
signal boss_phase(phase: int)
signal part_broken(part_name: String)
signal boss_defeated
signal miniboss_started(big: BigEnemy)
signal miniboss_defeated(big: BigEnemy)
## Everything has gone quiet. Music and ambience should stop dead for this long.
signal dead_silence(seconds: float)

const SYNC := 0.1
## How far out it stands up on the round map. It walks slowly.
const ROAR_AT := 125.0
const BLAST_AFTERMATH := 0.9
const SILENCE := 2.0
enum Finale { NONE, OVERLOAD, SILENCE, MARCH, DONE }
## Who comes at each milestone (GameState.MINIBOSS_AT). They share one purse.
const CALLS: Array[Array] = [["hulk"], ["hulk", "hulk"], ["broodmother"], ["dreadnought"], ["broodmother", "hulk", "hulk"], ["dreadnought", "dreadnought"],
	["broodmother", "dreadnought"], ["dreadnought", "dreadnought", "hulk"], ["broodmother", "dreadnought", "dreadnought"]]
## Mini-boss health by kills, times the number in its own file. Measured: a village that is on par, and one player who knows how,
## need about half a minute of fire for whoever comes at a gate. Half the guns need twice that, and then it is furious.
const GROWTH: Array[Vector2] = [Vector2(50, 0.15), Vector2(2000, 1.5), Vector2(5000, 6.0), Vector2(25000, 8.0), Vector2(75000, 30.0), Vector2(200000, 80.0), Vector2(450000, 180.0), Vector2(750000, 330.0), Vector2(5000000, 780.0)]
## The owner wants them vicious, for everybody and in every length: nobody is catered for, talents are what makes up for it.
const VICIOUS := 1.35
## Their damage by kills: an early one dents a level 1 Town Hall, a late one opens a fortress.
const MIGHT: Array[Vector2] = [Vector2(50, 0.15), Vector2(2000, 0.25), Vector2(5000, 1.0), Vector2(25000, 1.2), Vector2(75000, 1.6), Vector2(200000, 2.4), Vector2(450000, 3.5), Vector2(750000, 6.5)]
## No blow of a mini-boss takes more than this share of the Town Hall, and all of them together need HALL_LASTS seconds for a
## full one. The Colossus is held to its own pair of numbers while no Dawn Engine shields the hall (see BuildSystem.SUN_LASTS).
const HALL_BLOW := 0.25
const HALL_LASTS := 45.0
## The same for a village that runs itself with nobody there: it cannot dodge, bait or patch, and it is promised to win.
const HALL_LASTS_AWAY := 110.0
const HALL_BLOW_AWAY := 0.12
## Remembered while nobody comes back: the first thing a boss flattens may be one of the machines that make it run.
var _alone := false
const FINAL_BLOW := 0.15
const FINAL_LASTS := 110.0
## The same for the shortest games: few guns, a small hall, and it stands in front of it for half the fight.
const FINAL_LASTS_SHORT := 340.0
## A purse is this many seconds of what the village earns right now, or this times the root of the kills so far, whichever is more.
const PURSE := 20.0
const PURSE_LEAST := 28.0
## Seconds the relit Dawn Engine is left in peace.
const SUN_REST := 45.0
## What a village on par has when it rings for The Colossus, by goal: guns counted GUN by level, all of it worth STAGE more for
## each stage of the Dawn Engine and MARK more for each mark of the best gun in anybody's hands. Set a little under the weakest
## saves of runs that won: 1M 48 to 154 guns, 300K 40 to 91, 50K 30 to 40 and no engine yet.
const PAR: Array[Vector2] = [Vector2(50000, 60), Vector2(300000, 330), Vector2(1000000, 440), Vector2(5000000, 550)]
const GUN: Array[float] = [0.0, 1.0, 1.9, 3.3]
const STAGE := 0.12
const MARK := 0.03
## Bodies that answer each roar.
const SURGE := 200.0
## Enraged, this many times as many, and a tier up.
const SURGE_RAGE := 1.5

var colossus: Colossus
## Every living big enemy, the Colossus included.
var active: Array[BigEnemy] = []
var finale := Finale.NONE
var _uid := 0
var _sync_t := 0.0
var _fin_t := 0.0
var _horn_haste := 1.0
var _horn_t := 0.0
var _muted := false
var _slowmo := false
var _slowmo_end := 0
var _calls: Array[Dictionary] = []
var _corpses: Array[BigEnemy] = []
## Players its health is made for. Follows the roster.
var _crew := 1
var _hall_room := 1e9
var _spared := 0.0
## Coins earned so far, one entry a second for the last PURSE seconds.
var _income: Array[float] = []
var _income_t := 0.0
## Purses so far. They are not income, or each would make the next one bigger.
var _purses := 0.0
var _rise_at := 0.0
var _tally_t := 0.0

func _enter_tree() -> void: Game.bosses = self
func _exit_tree() -> void:
	_unmute()
	if _slowmo: Engine.time_scale = 1.0; _slowmo = false
	if Game.bosses == self: Game.bosses = null

func _ready() -> void:
	GameState.goal_reached.connect(count_full); GameState.gate_reached.connect(func() -> void: if Net.is_host(): host_event(&"ev_gate_full", []))
	GameState.phase_changed.connect(_on_phase)

func host_event(ev: StringName, args: Array) -> void: Net.broadcast(&"bosses", ev, args)
func by_uid(uid: int) -> BigEnemy:
	for b in active:
		if b.uid == uid: return b
	return null

# ---------------------------------------------------------------- difficulty

static func _coop() -> float: return DB.coop_boss_hp[clampi(Net.player_count() - 1, 0, 3)]
## Short runs meet a smaller base: a 10k demo fights at about 13% health.
static func goal_scale() -> float: return clampf(pow(GameState.goal / float(GameState.GOAL), 0.45), 0.04, 1.0)
static func might_scale() -> float: return lerpf(0.35, 1.2, goal_scale())
static func _progress() -> float: return GameState.kills / float(maxi(1, GameState.goal))
static func mini_growth() -> float: return WaveDirector.curve(GROWTH, maxf(50.0, GameState.kills))
static func mini_might() -> float: return VICIOUS * WaveDirector.curve(MIGHT, maxf(50.0, GameState.kills))

## The roster changed: everything big keeps its share of health, out of what the crew that is left has to face. Host only.
func set_player_count(n: int) -> void:
	n = clampi(n, 1, 4)
	if not Net.is_host() or n == _crew: return
	var k := float(DB.coop_boss_hp[n - 1]) / float(DB.coop_boss_hp[_crew - 1]); _crew = n
	for b in active: host_event(&"ev_resize", [b.uid, k])
func ev_resize(uid: int, k: float) -> void:
	var b := by_uid(uid)
	if b == null: return
	b.max_hp *= k; b.hp *= k
	for p in b.parts: p.hp *= k

## How much of a blow on the Town Hall lands. Host only.
func hall_blow(amount: float, final: bool) -> float:
	if final and Game.dawn and Game.dawn.lit and (colossus == null or colossus.ready_for >= 0.99): return amount
	var got := minf(amount, _hall_room); _hall_room -= got
	return got
func _hall_tick(dt: float) -> void:
	var hall := Game.build.town_hall if Game.build else null
	if hall == null: return
	var final := finale != Finale.NONE; var top := hall.max_hp()
	# Every fight is felt, but the lower the hall stands the less a blow finds to break.
	var firm := clampf(hall.ratio() / (0.7 if final else 0.4), 0.1, 1.0)
	if Game.auto == null or Game.auto.crew_idle() < SirenKeeper.AWAY: _alone = false
	elif Game.auto.running(): _alone = true
	var lasts := HALL_LASTS_AWAY if _alone else HALL_LASTS
	_hall_room = minf(_hall_room + firm * top / (lerpf(FINAL_LASTS_SHORT, FINAL_LASTS, goal_scale()) if final else lasts) * dt, top * firm * (FINAL_BLOW if final else HALL_BLOW_AWAY if _alone else HALL_BLOW))
	if Game.dawn: _spared = SUN_REST if Game.dawn.dim else maxf(0.0, _spared - dt)
## The Dawn Engine is out, or has only just been lit again.
func sun_spared() -> bool: return _spared > 0.0 or (Game.dawn != null and Game.dawn.dim)
## What the village earns in PURSE seconds at the moment.
func income() -> float: return maxf(0.0, _income[-1] - _income[0]) if _income.size() > 1 else 0.0

# ---------------------------------------------------------------- mini-bosses

## Who waits behind gate k.
static func who_at(k: int) -> Array:
	# The smallest game meets each kind once.
	if GameState.goal < 100_000: k = [0, 2, 3][clampi(k, 0, 2)]
	return CALLS[clampi(k, 0, CALLS.size() - 1)].map(SeedTwist.boss)
## The same in words: "Acid Broodmother and two Siege Hulks".
static func names_at(k: int) -> String:
	if k >= GameState.boss_count(): return "The Colossus"
	var n := {}; var out := PackedStringArray()
	for w: String in who_at(k): n[w] = int(n.get(w, 0)) + 1
	for w: String in n:
		var t: String = {"hulk": "Siege Hulk", "broodmother": "Acid Broodmother", "dreadnought": "War-Horn Dreadnought"}[w]
		out.append(t if n[w] == 1 else ("%s %ss" % ["two" if n[w] == 2 else "three", t]) if not out.is_empty() else ("%s %ss" % ["Two" if n[w] == 2 else "Three", t]))
	return " and ".join(out)
static func next_names() -> String: return names_at(GameState._next_ms)

## Somebody rang for the boss of this gate. The count goes on once it is dead, see _physics_process.
var called := false
func ring_gate() -> void:
	if not Net.is_host() or finale != Finale.NONE or not GameState.waiting(): return
	# A silent Siren calls nobody, and what it calls would lie down again.
	if Game.siren and Game.siren.volume <= 0: Net.broadcast(&"siren", &"ev_volume", [SirenController.STEP])
	host_event(&"ev_called", [true]); milestone(GameState._next_ms)
func ev_called(on: bool) -> void:
	called = on
	if on and Game.hud and not Game.automated(): Audio.play(&"miniboss_warn")
func ev_gate_full() -> void:
	if Game.hud: Game.hud.banner("RING THE SIREN", "%s next. Until then kills do not count" % next_names(), UI.RED, "horns")
func ev_gate_open() -> void:
	called = false; GameState.pass_gate()
	if GameState.grit() > 1.0 and Game.hud: Game.hud.toast("The horde learned from that: %d%% tougher now" % roundi((GameState.grit() - 1.0) * 100.0), UI.RED)

func milestone(gate: int) -> void:
	if not Net.is_host() or finale != Finale.NONE: return
	# The first gate of a short run comes late, to a village that has grown past a single Hulk.
	var who := who_at(gate); var lone := (1.35 if GameState.goal < 100_000 else 1.7) if gate == 0 and GameState.goal < GameState.GOAL else 1.0
	for k in who.size(): _calls.append({"t": 1.0 + k * 2.5, "kind": who[k], "scale": [lone, 0.75, 0.65][who.size() - 1] * SeedTwist.boss_hp(who[k]), "purse": 1.0 / who.size()})

## kind: hulk | broodmother | dreadnought. fists: scale of its damage, as small as its health unless told otherwise. Host only.
func spawn_miniboss(kind: String, pos := Vector3.INF, scale_hp := 1.0, purse := -1.0, fists := -1.0) -> void:
	if not Net.is_host() or finale != Finale.NONE: return
	if pos == Vector3.INF: pos = Game.director.pick_site(90.0) if Game.director else Vector3(0, 0, -90)
	var proto := _make(kind); var hp := proto.max_hp * _coop() * mini_growth() * scale_hp * Boons.mult(&"boss_hp"); proto.free()
	_uid += 1; _crew = clampi(Net.player_count(), 1, 4)
	host_event(&"ev_spawn", [kind, _uid, _free_slot(), pos, hp, mini_might() * (fists if fists >= 0.0 else minf(scale_hp, 1.0)), purse if purse >= 0.0 else scale_hp, atan2(pos.x, pos.z)])

static func _make(kind: String) -> BigEnemy:
	match kind:
		"broodmother": return AcidBroodmother.new()
		"dreadnought": return WarHornDreadnought.new()
		"colossus": return Colossus.new()
	return SiegeHulk.new()

## Same negative id on every machine, late joiners included.
func _free_slot() -> int:
	if Game.horde == null: return 0
	var k := Game.horde.bigs.find(null)
	return k if k >= 0 else Game.horde.bigs.size()

func ev_spawn(kind: String, uid: int, slot: int, pos: Vector3, hp: float, might: float, purse: float, yaw: float) -> void:
	var b := _make(kind)
	b.uid = uid; b.name = "%s_%d" % [kind, uid]; b.max_hp = hp; b.hp = hp; b.might = might;
	for k in b.loot: b.loot[k] = b.loot[k] * purse
	b.position = pos; b.rotation.y = yaw
	_uid = maxi(_uid, uid)
	var scene := BossIntro.wanted()
	add_child(b); active.append(b)
	if not RunSave.loading and active.size() == 1 and not b.final_boss: _cry = 1.2
	if Game.horde:
		while Game.horde.bigs.size() <= slot: Game.horde.bigs.append(null)
		Game.horde.bigs[slot] = b; b.horde_id = -slot - 2
	b.part_broken.connect(func(n: String) -> void: part_broken.emit(n))
	if b.final_boss:
		colossus = b; finale = Finale.MARCH; b.meet(readiness())
		b.phase_changed.connect(func(p: int) -> void: boss_phase.emit(p))
		boss_started.emit(b)
	else:
		if Game.fx: Game.fx.shockwave(pos + Vector3.UP, 30.0, Color("#e8423a"), 1.4)
		if not RunSave.loading:
			if Game.hud and not scene: Game.hud.toast("%s incoming" % b.display_name, Color("#ffb62e"))
			Audio.play(&"miniboss_warn")
		miniboss_started.emit(b)
	if scene: BossIntro.play(b)

func fighting() -> bool: return not active.is_empty()

## A mini-boss drives the whole horde on: while one lives they run, hit and last this much more, RAGE.x at the first gate up to
## RAGE.y at the last one. The Siren keeps calling meanwhile, so the crew turns it down or holds against both. The Colossus
## brings a rush of its own instead (surge_up), and the gates are shut by then.
const RAGE := Vector2(0.1, 0.5)
func rage() -> float:
	if active.is_empty() or finale != Finale.NONE: return 0.0
	return snappedf(lerpf(RAGE.x, RAGE.y, clampf(GameState.gates() / maxf(1.0, GameState.boss_count() - 1), 0.0, 1.0)), 0.01)
## Seconds of play until the crew is told. The scene of its arrival comes first.
var _cry := 0.0
func _tell_rage(dt: float) -> void:
	if _cry <= 0.0: return
	_cry -= dt
	if _cry > 0.0 or rage() <= 0.0 or Game.hud == null: return
	var loud := Game.siren != null and Game.siren.volume > 0
	Game.hud.banner("THE HORDE RAGES", "%d%% faster and stronger until the boss falls%s" % [roundi(rage() * 100.0), ". Fight, or turn the Siren down" if loud else ""], Color("#ffc93c"), "horns", 4, &"")

func ev_act(uid: int, a: StringName, to: Vector3, seconds: float) -> void:
	var b := by_uid(uid)
	if b: b.begin_act(a, to, seconds)
func ev_break(uid: int, part_name: String) -> void:
	var b := by_uid(uid)
	if b: b.break_part(part_name)
func ev_phase(uid: int, p: int) -> void:
	var b := by_uid(uid)
	if b is Colossus: b.enter_phase(p)
func ev_sync(list: Array) -> void:
	if Net.is_host(): return
	for a: Array in list:
		var b := by_uid(a[0])
		if b: b.net_unpack(a)

func ev_die(uid: int) -> void:
	var b := by_uid(uid)
	if b == null: return
	b.die(); active.erase(b)
	if b.final_boss: _fall(b)
	else:
		if Net.is_host(): _pay(b)
		_corpses.append(b)
		Audio.play_at(&"miniboss_die", b.aim_point(), 6.0)
		miniboss_defeated.emit(b)
		# Its fire goes into the lens.
		if Game.dawn and Game.dawn.running() and not Game.dawn.sweeping and b.loot.get("pay", 0.0) >= 0.3: Game.dawn.charge = 1.0

## The overload takes the ones still walking. No purse and no banner: this silence belongs to somebody else.
func ev_leave(uid: int) -> void:
	var b := by_uid(uid)
	if b == null: return
	b.die(); active.erase(b); _corpses.append(b)

func _bury(b: BigEnemy) -> void:
	if not is_instance_valid(b): return
	if Game.horde: Game.horde.remove_big(b)
	b.queue_free()

## Coins burst out for the magnet and the drones. Rare parts go straight to the bank:
## a Titan Heart lost in the woods would be cruel.
func _pay(b: BigEnemy) -> void:
	var usd := maxf(PURSE_LEAST * sqrt(maxf(50.0, GameState.kills)) * (Game.siren.usd_mult() if Game.siren else 1.0), income()) * float(b.loot.get("pay", 0.0)) * Boons.mult(&"boss_pay")
	_purses += usd
	var rich := clampf(sqrt(GameState.kills / 150000.0), 0.35, 3.0)
	if Game.loot:
		for k in 12: Game.loot.drop(b.global_position + Vector3(cos(k * 0.52), 0, sin(k * 0.52)) * randf_range(2.0, 6.0), "usd", int(usd / 12.0))
	else: Economy.earn("usd", usd)
	for k: String in ["scr", "cor", "hrt"]:
		if b.loot.has(k): var n: float = b.loot[k] * rich; Economy.earn(k, maxf(1.0, n) if k != "hrt" or n >= 1.0 else n)

func war_horn(haste: float, seconds: float) -> void: _horn_haste = haste; _horn_t = seconds

# ---------------------------------------------------------------- finale

## Suites that are about the fight itself do not ring: with --test (or --ring) the Siren goes off with the last kill.
static var patient := false
## The last kill. Nothing changes but the score, which is closed: the horde keeps coming until somebody rings
## (SirenController.cmd_ring). Host only.
func count_full() -> void:
	if not Net.is_host() or finale != Finale.NONE or not GameState.active(): return
	host_event(&"ev_counted", [])
	if not GameState._gated: start_finale()
func ev_counted() -> void:
	GameState.goal_time = GameState.run_time
	if Game.hud: Game.hud.messages.million()
	# Whoever left the village to itself is called back by the taskbar.
	if DisplayServer.get_name() != "headless" and not get_window().has_focus(): get_window().request_attention()

## Somebody rang. Overload, two seconds of nothing, then the horizon stands up. Host only, runs once.
func start_finale() -> void:
	if not Net.is_host() or finale != Finale.NONE or not GameState.active(): return
	_calls.clear()
	for b in active.duplicate(): host_event(&"ev_leave", [b.uid])
	host_event(&"ev_overload", [])
	if Game.siren: Game.siren.overload()

func ev_overload() -> void: finale = Finale.OVERLOAD; _fin_t = SirenController.REDLINE_TIME + BLAST_AFTERMATH

func ev_silence() -> void:
	finale = Finale.SILENCE; _fin_t = SILENCE
	if not AudioServer.is_bus_mute(0): AudioServer.set_bus_mute(0, true); _muted = true
	# Even the dead stop and turn their heads.
	if Game.horde: Game.horde.stun_area(Vector3.ZERO, 400.0, SILENCE + 1.0)
	dead_silence.emit(SILENCE)

func _unmute() -> void:
	if _muted: AudioServer.set_bus_mute(0, false); _muted = false

func ev_rise() -> void:
	_unmute(); _rise_at = GameState.run_time
	GameState.set_phase(GameState.Phase.BOSS)

func _raise_colossus() -> void:
	host_event(&"ev_rise", [])
	# It steps out of the middle gate, past the veil, where the whole village can see it.
	var pos := Vector3(0, 0, Terrain.DREAD + 4.0)
	if not Terrain.canyon():
		# In front of the host's eyes if possible: this is the shot everybody waited for.
		var a := randf_range(-PI, PI)
		if Game.player and Game.player.camera:
			var f := -Game.player.camera.global_basis.z
			if Vector2(f.x, f.z).length() > 0.2: a = atan2(f.x, f.z)
		pos = Vector3(sin(a), 0, cos(a)) * ROAR_AT
	if Game.terrain: pos.y = Game.terrain.height_at(pos.x, pos.z)
	_uid += 1; _crew = clampi(Net.player_count(), 1, 4)
	var hp := Colossus.HP * _coop() * goal_scale()
	host_event(&"ev_spawn", ["colossus", _uid, _free_slot(), pos, hp, might_scale(), 0.0, atan2(pos.x, pos.z)])
	# With a scene the camera gives the sign for it.
	if not is_instance_valid(BossIntro.now): host_event(&"ev_act", [_uid, &"roar", pos, 0.0])

static func arms() -> float:
	var guns := 0.0; var stage := 0; var mark := 0
	if Game.build == null: return 0.0
	for x: Building in Game.build.working("turret"): if not x.dead: guns += GUN[clampi(x.level, 1, 3)]
	for x: Building in Game.build.of_kind("dawn"): if not x.dead: stage = maxi(stage, x.level)
	if Game.gadgets is GadgetSystem: for id: int in Game.gadgets.marks: for w: String in Game.gadgets.marks[id]: mark = maxi(mark, int(Game.gadgets.marks[id][w]))
	return guns * (1.0 + STAGE * stage) * (1.0 + MARK * mark)
## 1: ready for The Colossus. Down to 0.3: nowhere near. It is settled when it stands up, so nothing lost in the fight counts twice.
static func readiness() -> float: return clampf((arms() / WaveDirector.curve(PAR, GameState.goal) - 0.75) / 0.2, 0.3, 1.0)

## It roars and they come: a wave out of every gate, or from behind it on every side it can see. Host only.
func surge_up() -> void:
	var d := Game.director
	if d == null or colossus == null or not Net.is_host(): return
	var n := SURGE * might_scale(); var t := clampi(colossus.phase - 1, 0, 1); n *= SURGE_RAGE if t else 1.0; var at := colossus.global_position
	for k in 3:
		var from := Vector3((k - 1) * Land.GATE_STEP, 0, WaveDirector.SPAWN_NEAR - 6.0)
		if not Terrain.canyon():
			from = Vector3(at.x, 0, at.z).rotated(Vector3.UP, (k - 1) * 0.4); from = from.normalized() * minf(from.length() + 14.0, Land.valley - 23.0)
		d.spawn_group(from, 12.0, roundi(n * 0.24), t); d.spawn_group(from, 12.0, roundi(n * 0.1), t + 1)
	d.surge.emit(); Audio.play_at(&"horde_roar", at)

## Numbers for the summary that only the host counts.
func ev_tally(after: int, goal_time: float, boss_time: float) -> void: GameState.after = after; GameState.goal_time = goal_time; GameState.boss_time = boss_time

func _fall(b: BigEnemy) -> void:
	finale = Finale.DONE; GameState.boss_time = GameState.run_time - _rise_at
	# Slow motion for the stagger, real time again as it hits the ground.
	_slowmo = true; Engine.time_scale = 0.28; _slowmo_end = Time.get_ticks_msec() + 2600
	_fin_t = b.act_len + 0.6
	boss_defeated.emit()

func ev_victory() -> void: GameState.set_phase(GameState.Phase.VICTORY)

func _on_phase(p: GameState.Phase) -> void:
	if p == GameState.Phase.DEFEAT:
		_calls.clear()
		if colossus and is_instance_valid(colossus) and not colossus.dead: colossus.begin_act(&"gloat")

# ---------------------------------------------------------------- ticking

func _process(_dt: float) -> void:
	if _slowmo and Time.get_ticks_msec() >= _slowmo_end: Engine.time_scale = 1.0; _slowmo = false

func _physics_process(dt: float) -> void:
	if Game.horde and not is_instance_valid(HallFall.now): Game.horde.halt = -1.0
	_tell_rage(dt)
	_horn_t = maxf(0.0, _horn_t - dt)
	if Game.horde: Game.horde.rage = rage(); Game.horde.haste = _haste()
	if colossus and is_instance_valid(colossus) and colossus.dead: _sweep(dt)
	for i in range(_corpses.size() - 1, -1, -1):
		if _corpses[i].act_t > _corpses[i].act_len + 0.2: _bury(_corpses[i]); _corpses.remove_at(i)
	if not Net.is_host(): return
	_hall_tick(dt)
	if called and _calls.is_empty() and active.is_empty() and finale == Finale.NONE: host_event(&"ev_gate_open", [])
	_income_t += dt
	if _income_t >= 1.0:
		_income_t = 0.0; _income.append(float(Economy.total_earned.usd) - _purses)
		if _income.size() > int(PURSE) + 1: _income.pop_front()
	if finale != Finale.NONE:
		_tally_t += dt
		if _tally_t > 0.5 and Net.is_online(): _tally_t = 0.0; Net.broadcast_others(&"bosses", &"ev_tally", [GameState.after, GameState.goal_time, GameState.boss_time])
	if finale == Finale.DONE and _fin_t > 0.0:
		_fin_t -= dt
		if _fin_t <= 0.0 and GameState.phase == GameState.Phase.BOSS: host_event(&"ev_victory", [])
	for i in range(_calls.size() - 1, -1, -1):
		_calls[i].t -= dt
		if _calls[i].t <= 0.0: var c := _calls[i]; _calls.remove_at(i); spawn_miniboss(c.kind, Vector3.INF, c.scale, c.purse, 1.0)
	if (finale == Finale.OVERLOAD or finale == Finale.SILENCE) and GameState.active():
		_fin_t -= dt
		if _fin_t <= 0.0:
			if finale == Finale.OVERLOAD: host_event(&"ev_silence", [])
			else: _raise_colossus()
	_sync_t += dt
	if _sync_t >= SYNC and not active.is_empty():
		_sync_t = 0.0
		if Net.is_online():
			var out := []
			for b in active: out.append(b.net_pack())
			Net.broadcast_others(&"bosses", &"ev_sync", [out])

## They keep a little behind the giant, then break into a run with it.
func _haste() -> float:
	var h := 1.0
	if colossus and is_instance_valid(colossus) and not colossus.dead: h = [0.85, 0.85, 1.1][colossus.phase]
	if Game.director: h *= Game.director.pace()
	h *= Boons.mult(&"zombie_speed") * (1.0 + rage())
	return maxf(h, _horn_haste * (1.0 + rage())) if _horn_t > 0.0 else h

var _sweep_r := 0.0
## When it falls, so does everything that followed it, in a widening ring.
func _sweep(dt: float) -> void:
	if colossus.act_t < 2.7 or Game.horde == null or not Net.is_host(): return
	_sweep_r += dt * 130.0
	if _sweep_r < 300.0: Game.horde.damage_area(colossus.global_position, _sweep_r, 1e9, HordeManager.Src.CHEAT, 0, 0.0, 1.0)

# ---------------------------------------------------------------- saving (see run_save.gd)

## Plain variables of the big ones worth keeping. Add new timers here; a kind that lacks one is fine.
const SAVED_BIG: Array[String] = ["loot", "asleep", "_heat", "_slow_v", "_slow_t", "_look_t", "_rest_t", "_brood", "_hatch_t", "_spit_t", "_horn_t", "_swat_t", "_slam_t", "_escort",
	"struck", "_pains", "_steady_t", "_angry_t", "_turn", "_hunt", "_smash_t", "_chase_t", "_spray_t", "_called", "furious", "_alive", "ready_for", "smash", "dealt", "_pool_t", "grit"]
func save_state() -> Dictionary:
	var bigs := {}
	for b in active:
		var weak := {}
		for p in b.parts: if p.weak: weak[p.name] = [p.hp, p.on]
		bigs[b.uid] = [RunSave.pick(b, SAVED_BIG), weak, b.keep()]
	return {"goal": GameState.goal_time, "own": RunSave.pick(self, ["_uid", "called", "_calls", "_horn_haste", "_horn_t", "_crew", "_hall_room", "_alone", "_spared", "_income", "_income_t", "_purses"]), "bigs": bigs}
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s.own); GameState.goal_time = s.get("goal", -1.0)
	for uid: int in s.bigs:
		var b := by_uid(uid)
		if b == null: continue
		RunSave.put(b, s.bigs[uid][0])
		if s.bigs[uid].size() > 2: b.bring_back(s.bigs[uid][2])
		for p in b.parts:
			if not p.weak or not s.bigs[uid][1].has(p.name): continue
			var was: Array = s.bigs[uid][1][p.name]
			p.hp = was[0]
			if was[1] and not p.on: b.set_weak(p.name, true)
			if p.on and not was[1]: b.set_weak(p.name, false); b.rig[p.name].visible = false

# ---------------------------------------------------------------- late joiners

func net_state() -> Variant:
	var list := []
	for b in active:
		var pools := {}
		for p in b.parts:
			if p.weak and (p.hp > 0.0 or p.on): pools[p.name] = p.hp
		list.append([b.kind, b.uid, -b.horde_id - 2, b.global_position, b.max_hp, b.might, b.rotation.y, b.hp, b.phase, b.broken, pools, b.act_t if b.act == &"enter" else -1.0])
	return {"finale": finale, "called": called, "bigs": list, "crew": _crew, "rise": _rise_at, "tally": [GameState.after, GameState.goal_time, GameState.boss_time]}

func net_apply(state: Variant) -> void:
	BossIntro.mute = true; _net_apply(state); BossIntro.mute = false
func _net_apply(state: Variant) -> void:
	called = state.get("called", false)
	for b in active.duplicate(): active.erase(b); _bury(b)
	for a: Array in state.bigs:
		ev_spawn(a[0], a[1], a[2], a[3], a[4], a[5], 0.0, a[6])
		var b := by_uid(a[1]); b.hp = a[7]; b.put_back(a[3], a[6], a[11] if a.size() > 11 else -1.0)
		if b is Colossus and a[8] > 1: b.enter_phase(a[8]); b.act_t = b.act_len; b._drop()
		for p in b.parts:
			if p.weak and not a[10].has(p.name) and p.name.begins_with("Knee"): p.hp = 0.0; b.set_weak(p.name, false); b.rig[p.name].visible = false
		if b is Colossus and b.kneeless(): b.bare_heart()
		b.broken = a[9]
	finale = state.finale
	if state.has("tally"): _crew = state.crew; _rise_at = state.rise; ev_tally(state.tally[0], state.tally[1], state.tally[2])
