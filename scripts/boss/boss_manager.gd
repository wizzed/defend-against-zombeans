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
const ROAR_AT := 190.0
const BLAST_AFTERMATH := 0.9
const SILENCE := 2.0
enum Finale { NONE, OVERLOAD, SILENCE, MARCH, DONE }

var colossus: BigEnemy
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

func _enter_tree() -> void: Game.bosses = self
func _exit_tree() -> void:
	_unmute()
	if _slowmo: Engine.time_scale = 1.0; _slowmo = false
	if Game.bosses == self: Game.bosses = null

func _ready() -> void:
	GameState.goal_reached.connect(start_finale)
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
static func might_scale() -> float: return lerpf(0.35, 1.0, goal_scale())
static func _progress() -> float: return GameState.kills / float(maxi(1, GameState.goal))

## Overdrive calls whatever the current stretch of the run would call.
func overdrive_kind() -> String:
	var p := _progress()
	return "hulk" if p < 0.375 else "broodmother" if p < 0.675 else "dreadnought"
## An early Overdrive brings a runt, with a runt's purse.
func overdrive_scale() -> float: return clampf(0.3 + 0.12 * (Game.siren.level if Game.siren else 1) + _progress(), 0.4, 1.0)

# ---------------------------------------------------------------- mini-bosses

## A 150k step was crossed. frac is kills / goal.
func milestone(frac: float) -> void:
	if not Net.is_host() or finale != Finale.NONE: return
	if frac < 0.375:
		# Twins share one purse.
		for k in 2: _calls.append({"t": 1.0 + k * 2.5, "kind": "hulk", "scale": 1.0, "purse": 0.5})
	else: _calls.append({"t": 1.0, "kind": "broodmother" if frac < 0.675 else "dreadnought", "scale": 1.0, "purse": 1.0})

## kind: hulk | broodmother | dreadnought. Host only.
func spawn_miniboss(kind: String, pos := Vector3.INF, scale_hp := 1.0, purse := -1.0) -> void:
	if not Net.is_host() or finale != Finale.NONE: return
	if pos == Vector3.INF: pos = Game.director.pick_site(110.0) if Game.director else Vector3(0, 0, -110)
	var proto := _make(kind); var hp := proto.max_hp * _coop() * maxf(goal_scale(), 0.12) * scale_hp; proto.free()
	_uid += 1
	host_event(&"ev_spawn", [kind, _uid, _free_slot(), pos, hp, might_scale(), purse if purse >= 0.0 else scale_hp, atan2(pos.x, pos.z)])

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
	b.uid = uid; b.name = "%s_%d" % [kind, uid]; b.max_hp = hp; b.hp = hp; b.might = might
	for k in b.loot: b.loot[k] = b.loot[k] * purse
	b.position = pos; b.rotation.y = yaw
	_uid = maxi(_uid, uid)
	add_child(b); active.append(b)
	if Game.horde:
		while Game.horde.bigs.size() <= slot: Game.horde.bigs.append(null)
		Game.horde.bigs[slot] = b; b.horde_id = -slot - 2
	b.part_broken.connect(func(n: String) -> void: part_broken.emit(n))
	if b.final_boss:
		colossus = b; finale = Finale.MARCH
		b.phase_changed.connect(func(p: int) -> void: boss_phase.emit(p))
		boss_started.emit(b)
	else:
		if Game.fx: Game.fx.shockwave(pos + Vector3.UP, 30.0, Color("#e8423a"), 1.4)
		if not RunSave.loading:
			if Game.hud: Game.hud.toast("%s incoming" % b.display_name, Color("#ffb62e"))
			Audio.play(&"miniboss_warn")
		miniboss_started.emit(b)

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

func _bury(b: BigEnemy) -> void:
	if not is_instance_valid(b): return
	if Game.horde: Game.horde.remove_big(b)
	b.queue_free()

## Coins burst out for the magnet and the drones. Rare parts go straight to the bank:
## a Titan Heart lost in the woods would be cruel.
func _pay(b: BigEnemy) -> void:
	var usd := float(b.loot.get("usd", 0)) * (Game.siren.usd_mult() if Game.siren else 1.0)
	if Game.loot:
		for k in 12: Game.loot.drop(b.global_position + Vector3(cos(k * 0.52), 0, sin(k * 0.52)) * randf_range(2.0, 6.0), "usd", int(usd / 12.0))
	else: Economy.earn("usd", usd)
	for k: String in ["scr", "cor", "hrt"]:
		if b.loot.has(k): Economy.earn(k, maxf(1.0, b.loot[k]) if k != "hrt" or b.loot[k] >= 1.0 else b.loot[k])

func war_horn(haste: float, seconds: float) -> void: _horn_haste = haste; _horn_t = seconds

# ---------------------------------------------------------------- finale

## Overload, two seconds of nothing, then the horizon stands up. Host only, runs once.
func start_finale() -> void:
	if not Net.is_host() or finale != Finale.NONE or not GameState.active(): return
	_calls.clear()
	for b in active.duplicate(): host_event(&"ev_die", [b.uid])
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
	_unmute()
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
	_uid += 1
	var hp := Colossus.HP * _coop() * goal_scale()
	host_event(&"ev_spawn", ["colossus", _uid, _free_slot(), pos, hp, might_scale(), 0.0, atan2(pos.x, pos.z)])
	host_event(&"ev_act", [_uid, &"roar", pos, 0.0])
	if Game.director:
		var n := roundi(110.0 * might_scale()); var back := pos + pos.normalized() * 12.0
		Game.director.spawn_group(back, 22.0, n, 0); Game.director.spawn_group(back, 18.0, ceili(n * 0.4), 1)

func _fall(b: BigEnemy) -> void:
	finale = Finale.DONE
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
	_horn_t = maxf(0.0, _horn_t - dt)
	if Game.horde: Game.horde.haste = _haste()
	if colossus and is_instance_valid(colossus) and colossus.dead: _sweep(dt)
	for i in range(_corpses.size() - 1, -1, -1):
		if _corpses[i].act_t > _corpses[i].act_len + 0.2: _bury(_corpses[i]); _corpses.remove_at(i)
	if not Net.is_host(): return
	if finale == Finale.DONE and _fin_t > 0.0:
		_fin_t -= dt
		if _fin_t <= 0.0 and GameState.phase == GameState.Phase.BOSS: host_event(&"ev_victory", [])
	for i in range(_calls.size() - 1, -1, -1):
		_calls[i].t -= dt
		if _calls[i].t <= 0.0: var c := _calls[i]; _calls.remove_at(i); spawn_miniboss(c.kind, Vector3.INF, c.scale, c.purse)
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

## The escort marches at the giant's pace, then breaks into a run with it.
func _haste() -> float:
	var h := 1.0
	if colossus and is_instance_valid(colossus) and not colossus.dead: h = [0.6, 0.6, 1.0, 1.25][colossus.phase]
	return maxf(h, _horn_haste) if _horn_t > 0.0 else h

var _sweep_r := 0.0
## When it falls, so does everything that followed it, in a widening ring.
func _sweep(dt: float) -> void:
	if colossus.act_t < 2.7 or Game.horde == null or not Net.is_host(): return
	_sweep_r += dt * 130.0
	if _sweep_r < 300.0: Game.horde.damage_area(colossus.global_position, _sweep_r, 1e9, HordeManager.Src.CHEAT, 0, 0.0, 1.0)

# ---------------------------------------------------------------- saving (see run_save.gd)

## Plain variables of the big ones worth keeping. Add new timers here; a kind that lacks one is fine.
const SAVED_BIG: Array[String] = ["loot", "asleep", "_heat", "_slow_v", "_slow_t", "_look_t", "_rest_t", "_brood", "_hatch_t", "_spit_t", "_horn_t", "_swat_t", "_slam_t", "_escort"]
func save_state() -> Dictionary:
	var bigs := {}
	for b in active:
		var weak := {}
		for p in b.parts: if p.weak: weak[p.name] = [p.hp, p.on]
		bigs[b.uid] = [RunSave.pick(b, SAVED_BIG), weak]
	return {"own": RunSave.pick(self, ["_uid", "_calls", "_horn_haste", "_horn_t"]), "bigs": bigs}
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s.own)
	for uid: int in s.bigs:
		var b := by_uid(uid)
		if b == null: continue
		RunSave.put(b, s.bigs[uid][0])
		for p in b.parts:
			if not p.weak or not s.bigs[uid][1].has(p.name): continue
			var was: Array = s.bigs[uid][1][p.name]
			p.hp = was[0]
			if p.on and not was[1]: b.set_weak(p.name, false); b.rig[p.name].visible = false

# ---------------------------------------------------------------- late joiners

func net_state() -> Variant:
	var list := []
	for b in active:
		var pools := {}
		for p in b.parts:
			if p.weak and (p.hp > 0.0 or p.on): pools[p.name] = p.hp
		list.append([b.kind, b.uid, -b.horde_id - 2, b.global_position, b.max_hp, b.might, b.rotation.y, b.hp, b.phase, b.broken, pools, b.act_t if b.act == &"enter" else -1.0])
	return {"finale": finale, "bigs": list}

func net_apply(state: Variant) -> void:
	for b in active.duplicate(): active.erase(b); _bury(b)
	for a: Array in state.bigs:
		ev_spawn(a[0], a[1], a[2], a[3], a[4], a[5], 0.0, a[6])
		var b := by_uid(a[1]); b.hp = a[7]; b.put_back(a[3], a[6], a[11] if a.size() > 11 else -1.0)
		if b is Colossus and a[8] > 1: b.enter_phase(a[8]); b.act_t = b.act_len
		for p in b.parts:
			if p.weak and not a[10].has(p.name) and p.name.begins_with("Knee"): b.set_weak(p.name, false); b.rig[p.name].visible = a[8] > 1
		b.broken = a[9]
	finale = state.finale
