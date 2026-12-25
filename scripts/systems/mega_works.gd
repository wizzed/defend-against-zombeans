class_name MegaWorks extends Node3D
## What the big machines do besides standing there: thrown saws, aegis novas, rocket barrages, shield slams, bass drops,
## overtime. The host times and aims them and sends one small event (DawnEngine.ev_mega); every machine plays it, and
## damage only counts on the host. All area effects, no per-zombie nodes.
const SAW_SPEED := 27.0
const SAW_REACH := 66.0
const SAW_R := 3.4
const BASS_SPEED := 62.0
const BASS_REACH := 160.0
const SEE := 110.0

## uid -> seconds until the machine acts again. "bass" is shared by all amplifiers.
var _cd := {}
var _saws: Array[Dictionary] = []
var _rockets: Array[Dictionary] = []
var _bass := -1.0; var _bass_t := 0.0
var _t := 0.0; var _zap_t := 0.0; var _wave_t := 0.0
## uid of an Auto-Upgrader on overtime -> seconds left.
var _overtime := {}

func _sys() -> BuildSystem: return Game.build
func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0
func _say(kind: String, uid: int, at := Vector3.ZERO, seed_ := 0) -> void: Net.broadcast(&"dawn", &"ev_mega", [kind, uid, at, seed_])
## True when this machine is due. A machine with nothing to do looks again in half a second.
func _due(key: Variant, dt: float) -> bool: _cd[key] = float(_cd.get(key, 2.0)) - dt; return _cd[key] <= 0.0

func _physics_process(dt: float) -> void:
	_t += dt
	_fly_saws(dt); _fly_rockets(dt); _roll_bass(dt); _clock_overtime(dt)
	if Game.build == null or Game.horde == null or Game.horde.relaxed or not GameState.active(): return
	_echo(dt)
	if Net.is_host(): _grinders(dt); _domes(dt); _bays(dt); _breachers(dt); _amps(dt)

## One event for all of them. On the host first, then everywhere.
func play(kind: String, uid: int, at: Vector3, seed_: int) -> void:
	var b: Building = Game.build.buildings.get(uid) if Game.build else null
	if b == null: return
	match kind:
		"saw": _throw_saw(b, at)
		"nova": _nova(b)
		"volley": _volley(b, at, seed_)
		"slam": _slam(b, at)
		"bass": _bass = 0.0; _bass_t = 0.0; Audio.play_at(&"overdrive_on", b.top(), 4.0, 0.55)
		"overtime": _start_overtime(b)

# ---------------------------------------------------------------- Mega Meat-Grinder: thrown saws

func _grinders(dt: float) -> void:
	for g in _sys().of_kind("hazard"):
		if not g.data.raw.has("saw") or not _due(g.uid, dt): continue
		var id := Game.horde.find_target(g.position, SAW_REACH, 6.0, HordeManager.Mode.DENSEST)
		if id == HordeManager.NONE: _cd[g.uid] = 0.5; continue
		_cd[g.uid] = float(g.data.lv("saw_every", g.level, 5.0)); _say("saw", g.uid, Game.horde.pos_of(id))

func _throw_saw(b: Building, at: Vector3) -> void:
	var d := at - b.position; d.y = 0.0
	var n := ModelLib.make("props/mega_saw", Vector3(0.4, 4.4, 4.4), Color("8b95a3")); add_child(n)
	n.rotation.y = atan2(-d.x, -d.z)
	_saws.append({"n": n, "a": b.position, "d": d.normalized(), "u": 0.0, "bite": 0.0, "dmg": float(b.data.lv("saw", b.level)), "roll": 0.0})
	Audio.play_at(&"wall_break", b.center(), 4.0, 1.5); Audio.play_at(&"turret_heavy", b.center(), 6.0, 0.6)
	if Game.fx: Game.fx.muzzle(b.center(), d.normalized(), 5.0); Game.fx.shake(0.5, b.position)

## Out through the crowd, then home again.
func _fly_saws(dt: float) -> void:
	for k in range(_saws.size() - 1, -1, -1):
		var s := _saws[k]; s.u += dt * SAW_SPEED; s.bite += dt; s.roll += dt * 14.0
		var n: Node3D = s.n
		if s.u >= SAW_REACH * 2.0: n.queue_free(); _saws.remove_at(k); continue
		var far: float = s.u if s.u < SAW_REACH else SAW_REACH * 2.0 - s.u
		var p: Vector3 = s.a + s.d * far; p.y = _ground(p) + 1.9 + absf(sin(s.u * 0.12)) * 0.7
		n.position = p; n.rotation.x = -s.roll if s.u < SAW_REACH else s.roll
		if s.bite < 0.1: continue
		s.bite = 0.0
		if Game.horde: Game.horde.damage_area(p, SAW_R, s.dmg, HordeManager.Src.HAZARD, 0, 0.2, 0.5, 9.0)
		if Game.fx: Game.fx.impact(p - Vector3.UP * 1.6, Color(1.0, 0.7, 0.25), 14); Game.fx.build_puff(p - Vector3.UP * 1.8, Vector2(2, 2))

# ---------------------------------------------------------------- Aegis: it burns what leans on it, and hits back

func _domes(dt: float) -> void:
	_zap_t += dt
	var zap := _zap_t >= 0.5
	for s in _sys().working("shield"):
		if s.shield_down: continue
		if zap: Game.horde.damage_area(s.position, float(s.data.p("radius")) + 1.5, float(s.data.lv("zap", s.level, 0.0)) * _zap_t, HordeManager.Src.HAZARD, 0, 0.0, 0.5, 0.0)
		# Every quarter of a dome it soaks comes back out as a shockwave.
		if float(s.get_meta(&"soaked", 0.0)) >= BuildPassives.shield_max(s) * 0.25: s.set_meta(&"soaked", 0.0); _say("nova", s.uid)
	if zap: _zap_t = 0.0

func _nova(s: Building) -> void:
	var r := float(s.data.p("radius")) + 16.0
	if Game.fx:
		for k in 3: Game.fx.shockwave(s.position + Vector3.UP * (0.4 + 4.0 * k), r + 6.0 * k, Color(0.4, 0.85, 1.0), 0.7 + 0.15 * k)
		Game.fx.explosion(s.top(), 8.0, &"emp"); Game.fx.shake(0.8, s.position)
	Audio.play_at(&"explosion_emp", s.position, 8.0, 0.6)
	if Game.horde:
		Game.horde.slow_area(s.position, r, 0.5, 2.5)
		Game.horde.damage_area(s.position, r, float(s.data.lv("nova", s.level, 0.0)), HordeManager.Src.BLAST, 0, 0.3, 0.5, 14.0)

# ---------------------------------------------------------------- Rocket Bay: the roof opens

func _bays(dt: float) -> void:
	for b in _sys().working("barracks"):
		if not b.data.raw.has("volley") or not _due(b.uid, dt): continue
		var id := Game.horde.find_target(b.position, SEE, 14.0, HordeManager.Mode.DENSEST)
		if id == HordeManager.NONE: _cd[b.uid] = 0.5; continue
		_cd[b.uid] = float(b.data.lv("volley_every", b.level, 14.0)); _say("volley", b.uid, Game.horde.pos_of(id) + Game.horde.vel_of(id) * 1.6, randi())

func _volley(b: Building, at: Vector3, seed_: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	for k in int(b.data.lv("volley", b.level, 8)):
		var a := r.randf() * TAU; var q := at + Vector3(cos(a), 0, sin(a)) * 11.0 * sqrt(r.randf()); q.y = _ground(q)
		_rockets.append({"t": 0.3 + 0.075 * k, "b": b, "to": q, "side": Vector3(r.randf_range(-1.6, 1.6), 0, r.randf_range(-1.6, 1.6)), "dmg": float(b.data.lv("volley_dmg", b.level, 250.0))})
	Audio.play_at(&"artillery_whistle", b.center(), 2.0, 1.3)

func _fly_rockets(dt: float) -> void:
	for k in range(_rockets.size() - 1, -1, -1):
		var s := _rockets[k]; s.t -= dt
		if s.t > 0.0: continue
		_rockets.remove_at(k)
		if not is_instance_valid(s.b) or s.b.dead or Game.units == null: continue
		var m: Vector3 = s.b.top() + s.side; var far := m.distance_to(s.to)
		Game.units.rockets.launch(m, s.to, clampf(far / 42.0, 0.9, 2.4), clampf(far * 0.3, 9.0, 30.0), TurretShells.Kind.MORTAR, 5.0, s.dmg, HordeManager.Src.UNIT)
		if Game.fx: Game.fx.muzzle(m, Vector3.UP, 2.6)
		Audio.play_at(&"fire_rocketpod", m, 2.0, Audio.dice.randf_range(0.8, 1.0))

# ---------------------------------------------------------------- Breach Squad: shields down, everybody down

func _breachers(dt: float) -> void:
	for b in _sys().working("barracks"):
		if not b.data.raw.has("slam") or Game.units == null or not _due(b.uid, dt): continue
		_cd[b.uid] = 0.5
		for q in Game.units._squads:
			if q.b != b: continue
			for s in q.men:
				if s == null or s.st == Soldier.St.DEAD or Game.horde.in_radius(s.pos, 6.0, 5).size() < 5: continue
				_cd[b.uid] = float(b.data.p("slam_every", 7.0)); _say("slam", b.uid, s.pos); break

func _slam(b: Building, at: Vector3) -> void:
	const R := 9.0
	if Game.fx: Game.fx.shockwave(at + Vector3.UP * 0.3, R * 1.5, Color("ffc93c"), 0.45); Game.fx.build_puff(at, Vector2(5, 5)); Game.fx.shake(0.5, at)
	Audio.play_at(&"explosion_medium", at, 3.0, 0.7)
	if Game.horde == null: return
	Game.horde.damage_area(at, R, float(b.data.lv("slam", b.level, 200.0)), HordeManager.Src.UNIT, 0, 0.3, 0.3, 14.0)
	if Net.is_host(): Game.horde.stun_area(at, R, 1.2)

# ---------------------------------------------------------------- Amplifier: the bass drop

func _amps(dt: float) -> void:
	var list := _sys().working("amplifier"); var n := mini(list.size(), BuildPassives.MAX_AMPS)
	if n == 0 or not _due("bass", dt): return
	_cd["bass"] = float(list[0].data.p("bass_every", 15.0)) / n
	_say("bass", list[randi() % n].uid)

## A wall of sound rolls over the whole map and leaves the crowd reeling. Slowed this hard, they also take 35% more.
func _roll_bass(dt: float) -> void:
	if _bass < 0.0: return
	_bass_t += dt
	if _bass_t < 0.12: return
	var from := _bass; _bass += BASS_SPEED * _bass_t; _bass_t = 0.0
	var c := Game.siren.global_position if Game.siren else Vector3.ZERO
	if Game.fx and int(from / 20.0) != int(_bass / 20.0): Game.fx.shockwave(c + Vector3.UP * 0.6, _bass + 14.0, Color("ff7a2a"), 0.8)
	var h := Game.horde
	if h and Net.is_host():
		for l in h.lists:
			for i in l:
				var d := Vector2(h.px[i] - c.x, h.pz[i] - c.z).length()
				if h.live[i] == 1 and d >= from and d < _bass: h.slow(i, 0.55, 3.0); h.stun_for(i, 0.35)
	if _bass > BASS_REACH: _bass = -1.0

# ---------------------------------------------------------------- Satellite Siren: rings that say where the money dies

func _echo(dt: float) -> void:
	_wave_t -= dt
	if _wave_t > 0.0 or Game.fx == null: return
	_wave_t = 2.4
	for l in _sys().working("lure"):
		Game.fx.shockwave(l.position + Vector3.UP * 0.4, float(l.data.lv("bounty_radii", l.level, 20.0)), Color("ffc93c"), 1.4); Game.fx.shockwave(l.top(), 12.0, Color("e8423a"), 1.0)

# ---------------------------------------------------------------- Auto-Upgrader: overtime

## Called by BuildPassives when nothing around a relay needs upgrading. Host only.
func overtime(b: Building) -> void:
	if _overtime.has(b.uid) or Game.horde == null or Game.horde.relaxed or Economy.bank.usd < 100000: return
	# Half a percent of the bank: always affordable, never the reason you cannot buy the next thing.
	if not Treasury.may(&"upgrade") or int(Economy.bank.usd * 0.995) < Treasury.least(&"upgrade"): return
	if Treasury.pay(&"upgrade", {"usd": int(Economy.bank.usd * 0.005)}): _say("overtime", b.uid)

func _start_overtime(b: Building) -> void:
	_overtime[b.uid] = float(b.data.p("overtime", 20.0)); Game.build.passives.refresh()
	Audio.play_at(&"overdrive_on", b.top(), -2.0, 1.3)
	if Game.fx == null: return
	Game.fx.shockwave(b.top(), float(b.data.p("radius")), Color("8fd14f"), 1.2)
	var n := 0
	for x in Game.build.in_radius(b.position, float(b.data.p("radius")), "turret"):
		if n >= 14: break
		n += 1; Game.fx.beam(b.top(), x.center(), Color("8fd14f"), 0.22, 0.5)

func _clock_overtime(dt: float) -> void:
	for uid: int in _overtime.keys():
		_overtime[uid] -= dt
		if _overtime[uid] > 0.0: continue
		_overtime.erase(uid)
		if Game.build: Game.build.passives.refresh()

## Fire rate bonus at a building, for BuildPassives.
func overtime_at(p: Vector3) -> float:
	for uid: int in _overtime:
		var b: Building = Game.build.buildings.get(uid)
		if b and BuildPassives._flat(b.position, p) <= float(b.data.p("radius")): return float(b.data.p("overtime_boost", 0.25))
	return 0.0
