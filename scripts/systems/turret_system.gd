class_name TurretSystem extends Node3D
## Aims and fires every turret building from one loop; also artillery flares and orbital strikes.
## Damage is host only inside HordeManager, so clients run this same code as pictures.
const Fx := TurretRig.Fx
const NONE := HordeManager.NONE
const NEAR := 48.0
## Target searches allowed per tick. When a crowd dies at once the rest simply wait a tick.
const SEARCHES := 28
const LASER := Color(1.0, 0.25, 0.45, 0.55)

var shells := TurretShells.new()
var beams := TurretBeams.new()
var art := TurretFx.new()
## Average cost of a tick, milliseconds.
var ms := 0.0
## Tests set this to animate everything without a camera.
var force_near := false
var _rigs: Array[TurretRig] = []
var _by_uid: Dictionary[int, TurretRig] = {}
var _busy := false; var _sweep_up := false
var _tick := 0; var _t := 0.0
var _budget := 0
## Damage every zombie is about to take from guns already aiming at it. Guns skip whoever is as good as dead.
var _due := PackedFloat32Array()
## Patches a frost turret or coil chose a moment ago: cell or big id -> until when.
var _marks: Dictionary[int, float] = {}
## Crowded cells, fullest first, shared by everything that lobs shells.
var _hot_c := PackedInt32Array(); var _hot_n := PackedFloat32Array()
var _beacons: Dictionary[int, float] = {}
var _orbitals: Array[Dictionary] = []
var _heard: Dictionary[StringName, float] = {}
var _cam := Vector3(0, 1e6, 0); var _look := Vector3.ZERO; var _ease_on := true

func _enter_tree() -> void: Game.turrets = self
func _exit_tree() -> void:
	if Game.turrets == self: Game.turrets = null

func _ready() -> void:
	add_child(shells); add_child(beams); add_child(art)
	_due.resize(HordeManager.MAX)
	var bs := Game.build
	if bs == null: return
	bs.built.connect(add_building)
	bs.removed.connect(func(b: Building, _destroyed: bool): remove_building(b))
	bs.upgraded.connect(add_building)
	for s: Signal in [bs.built, bs.upgraded]: s.connect(_wall_changed)
	bs.removed.connect(func(b: Building, _destroyed: bool): _wall_changed(b))
	for uid in bs.buildings: add_building(bs.buildings[uid])

func count() -> int: return _by_uid.size()

## Goes up with every wall that comes, goes or grows. Guns look again within half a second, see _refresh().
var _walls_v := 0
var _tallest := 0.0; var _tallest_v := -1
func _wall_changed(b: Building) -> void: if BuildSystem.is_wall(b.data): _walls_v += 1

func _look_over(r: TurretRig) -> void:
	r.walls_v = _walls_v
	if _tallest_v != _walls_v:
		_tallest_v = _walls_v; _tallest = 0.0
		for k: String in ["wall", "gate"]: for b in Game.build.of_kind(k): _tallest = maxf(_tallest, b.height())
	var near: Array[Building] = []
	# Shells come down from above.
	if r.fx != Fx.SHELL and _tallest > r.b.height() + 0.05:
		for b in Game.build.in_radius(r.eye, r.reach): if BuildSystem.is_wall(b.data): near.append(b)
	r.look_over(near)

## Also called on upgrade: reloads the stats of a turret it already knows.
func add_building(b: Building) -> void:
	if b.data.kind == "orbital" and not _beacons.has(b.uid): _beacons[b.uid] = float(b.data.lv("interval", b.level, 60.0)) * 0.5
	if not b.data.raw.has("turret"): return
	var r: TurretRig = _by_uid.get(b.uid)
	if r == null:
		r = TurretRig.new(); r.b = b
		r.phase = randf() * TAU; r.parity = _rigs.size() & 1; r.acq = randf() * 0.25; r.last_tick = _tick
		# Everyone starts out watching the way the enemy comes.
		var out := outward(b.global_position); r.yaw = wrapf(atan2(-out.x, -out.z) - b.global_rotation.y, -PI, PI)
		_rigs.append(r); _by_uid[b.uid] = r
	r.load_stats(); r.bind_model(); _refresh(r)

func remove_building(b: Building) -> void:
	_beacons.erase(b.uid)
	var r: TurretRig = _by_uid.get(b.uid)
	if r == null: return
	# A shot can pop a Bloater that takes turrets down with it, in the middle of the loop.
	# The list must not shrink then; the next tick sweeps up.
	_by_uid.erase(b.uid); r.gone = true; _let_go(r)
	if _busy: _sweep_up = true
	else: _rigs.erase(r)

# ---------------------------------------------------------------- main loop

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick += 1; _t += dt; _budget = SEARCHES
	var h := Game.horde
	if h == null: return
	var cam := get_viewport().get_camera_3d()
	if cam: _cam = cam.global_position; _look = -cam.global_basis.z
	_ease_on = force_near or int(Settings.get_v("detail")) > 0
	if _tick % 15 == 1: _find_crowds(h)
	if _tick % 600 == 0: _marks.clear()
	beams.begin()
	if _sweep_up: _sweep_up = false; _rigs = _rigs.filter(func(r: TurretRig) -> bool: return not r.gone)
	_busy = true
	var relaxed := h.relaxed and h.stirred == 0
	# Rotate who goes first so a tight search budget is shared fairly.
	var n := _rigs.size(); var start := (_tick * 37) % maxi(n, 1)
	for k in n:
		var i := start + k
		if i >= n: i -= n
		var r := _rigs[i]
		if r.gone: continue
		if (_tick + i) % 30 == 0: _refresh(r)
		if not r.b.powered: r.beam_w = 0.0; r.jet_t = 0.0; r.target = NONE; r.last_tick = _tick; continue  # No relay, no gun.
		# Thinking runs at 30 Hz, the same rate as the zombies. Close ones show an in-between
		# pose on the ticks they skip, so barrels still move at 60.
		if (_tick + r.parity) & 1:
			if r.near:
				if _ease_on: _ease(r)
				if r.jet_t > 0.0: _jet(r, dt)
			if r.beam_w > 0.0: beams.add(r.beam_a, r.beam_b, r.beam_w, r.beam_c)
			continue
		var d := dt * (_tick - r.last_tick); r.last_tick = _tick; r.beam_w = 0.0
		if r.strike_t > 0.0: _aim_strike(r, d)
		elif relaxed: _idle(r, d)
		else: _step(r, d, h)
		if r.gone: continue
		_pose(r, d)
		if r.jet_t > 0.0: _jet(r, dt)
	beams.finish()
	shells.step(dt)
	_step_orbitals(dt, h)
	_busy = false
	ms = lerpf(ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)

## Behind the camera's back and not close: nobody will see it. What a gun does there is worked out as always, only not shown.
func _hidden(p: Vector3) -> bool: return (p - _cam).dot(_look) < -10.0 and not force_near

func _refresh(r: TurretRig) -> void:
	if not is_instance_valid(r.b): return
	if r.b.level != r.level or r.grown != Boons.towers(): r.load_stats()
	if r.b.model != r.model: r.bind_model()
	if r.walls_v != _walls_v and Game.build: _look_over(r)
	r.cam_d = _cam.distance_to(r.eye)
	r.near = force_near or r.cam_d < NEAR
	r.boost = (1.0 + r.b.rate_bonus) * Boons.turret_rate(r.eye)
	var out := outward(r.eye); r.home = wrapf(atan2(-out.x, -out.z) - r.base_yaw, -PI, PI)

## 1.0, or more near an Overclock Beacon.
static func rate_mult(p: Vector3) -> float:
	if Game.build == null or not Game.build.has_method(&"rate_bonus"): return 1.0
	var v: float = Game.build.call(&"rate_bonus", p)
	return v if v >= 1.0 else 1.0 + v

func _step(r: TurretRig, dt: float, h: HordeManager) -> void:
	r.cd -= dt; r.acq -= dt
	var t := r.target
	var p: Vector3
	if t != NONE:
		if h.alive(t) and not (t <= -2 and h.big(t).buried):
			p = h.pos_of(t)
			var dx := p.x - r.eye.x; var dz := p.z - r.eye.z; var d2 := dx * dx + dz * dz
			var out := r.reach + (h.big(t).radius if t <= -2 else 0.0)
			if d2 > out * out or d2 < r.min_reach * r.min_reach or p.z < h.veil_z or (t >= 0 and not r.mask.is_empty() and r.hides(dx, dz, d2)) or (t >= 0 and not h.awake(t)): t = NONE
		else: t = NONE
		if t == NONE:
			_let_go(r); r.target = NONE
			# Lobbing guns look again just before they can fire: the crowd will have moved on by then.
			r.acq = maxf(0.0, r.cd - 0.7) if r.fx == Fx.SHELL else 0.0
	if r.acq <= 0.0 and _budget > 0:
		# Slow guns choose once per shot.
		if t == NONE or r.done or r.fx <= Fx.FLAME:
			t = _search(r, h)
			r.target = t; r.done = false
			if t != NONE: p = h.pos_of(t)
		r.acq = 0.25 if t == NONE else 0.5
	if t == NONE:
		if r.cd < 0.0: r.cd = 0.0
		# A laser stays hot from one target to the next and cools down only while it has nothing to burn.
		r.heat = maxf(0.0, r.heat - 0.25 * dt)
		# A barrel that just fired stays up while it reloads.
		if r.fx != Fx.SHELL or r.cd <= 0.0: _sweep(r, dt)
		return
	var e := _aim_at(r, r.spot if r.fx == Fx.SHELL else p, dt)
	if r.fx == Fx.LASER:
		if e < r.tol: _laser(r, p, dt, h)
		return
	if r.cd > 0.0: return
	if e > r.tol: r.cd = 0.0; return
	if r.fx == Fx.SHELL:
		_lead(r, h, t)
		# They are about to walk in under the barrel: pick others instead of shelling our own wall.
		if Vector2(r.spot.x - r.eye.x, r.spot.z - r.eye.z).length() < r.min_reach * 0.75: r.cd = 0.0; r.target = NONE; r.acq = 0.1; return
	r.cd = maxf(r.cd + 1.0 / (r.rate * r.boost), 0.0)
	if audit and t >= 0 and r.fx != Fx.SHELL:
		var wide: float = {Fx.BULLET: 1.0 + THROUGH * minf(r.pierce - 1, 1.0), Fx.FLAME: r.reach * 2.0, Fx.FROST: r.aoe, Fx.RAIL: r.reach * 2.0, Fx.ARC: r.jumps * r.jump_reach}.get(r.fx, 0.5)
		audited(r.id, p, wide, _fire.bind(r, t, p, h))
	else: _fire(r, t, p, h)

## Turns toward a point. Returns how far off the aim still is, in radians.
func _aim_at(r: TurretRig, p: Vector3, dt: float) -> float:
	# Coils and prisms fire in any direction.
	if r.yaw_n == null and r.model != null and r.fx != Fx.SHELL: r.yaw = atan2(r.eye.x - p.x, r.eye.z - p.z) - r.base_yaw; return 0.0
	var dx := p.x - r.eye.x; var dz := p.z - r.eye.z; var dy := p.y - r.eye.y
	var flat := sqrt(dx * dx + dz * dz)
	if r.fx == Fx.SHELL: dy += _arc_height(flat) * 4.0
	var lim := r.slew * dt; var k := minf(1.0, dt * 16.0)
	var ey := wrapf(atan2(-dx, -dz) - r.base_yaw - r.yaw, -PI, PI)
	var ep := atan2(dy, flat) - r.pitch
	var sy := clampf(ey * k, -lim, lim); var sp := clampf(ep * k, -lim, lim)
	r.yaw += sy; r.pitch += sp
	return absf(ey - sy) + absf(ep - sp)

static func _arc_height(dist: float) -> float: return clampf(dist * 0.32, 7.0, 42.0)

## Slow lazy look around, toward where they come from, while there is nothing to shoot.
func _sweep(r: TurretRig, dt: float) -> void:
	var want := r.home + sin(_t * 0.35 + r.phase) * 0.4
	var rest := r.rest_pitch - 0.04
	r.yaw += clampf(wrapf(want - r.yaw, -PI, PI), -0.9 * dt, 0.9 * dt)
	r.pitch += clampf(rest - r.pitch, -0.8 * dt, 0.8 * dt)

## Relax Mode: barrels droop and sway like flowers.
func _idle(r: TurretRig, dt: float) -> void:
	r.target = NONE; r.heat = 0.0; r.cd = maxf(r.cd - dt, 0.0); _let_go(r)
	var want := r.home + sin(_t * 0.22 + r.phase) * 0.7
	var rest := r.rest_pitch - 0.22 + sin(_t * 0.7 + r.phase) * 0.05
	r.yaw += clampf(wrapf(want - r.yaw, -PI, PI), -0.5 * dt, 0.5 * dt)
	r.pitch += clampf(rest - r.pitch, -0.5 * dt, 0.5 * dt)

func _pose(r: TurretRig, dt: float) -> void:
	if r.yaw_n == null and r.pitch_n == null: return
	# Moving a barrel is dear: every piece of the model hears of it. Far off every other step will do, out of sight none.
	if ((not r.near or not _ease_on) and (_tick >> 1) + r.barrel & 1) or _hidden(r.eye): r.kick = maxf(0.0, r.kick - dt / r.kick_time); return
	if absf(r.yaw - r.shown_yaw) > 0.002:
		var y := (r.yaw + r.shown_yaw) * 0.5 if r.near and r.shown_yaw < 90.0 else r.yaw
		r.shown_yaw = y
		if r.yaw_n: r.yaw_n.rotation.y = y
	if r.pitch_n == null: return
	var x := (r.pitch + r.shown_pitch) * 0.5 if r.near and r.shown_pitch < 90.0 else r.pitch
	var bucking := r.kick > 0.0
	if bucking:
		r.kick = maxf(0.0, r.kick - dt / r.kick_time)
		var k := r.kick * r.kick
		r.pitch_n.position = r.pitch_rest + r.pitch_n.basis.z * (k * r.kick_len)
		# The mount of a big gun slides back on its carriage too.
		if r.heft > 1.1 and r.yaw_n: r.yaw_n.position = r.yaw_rest + r.yaw_n.basis.z * (k * r.kick_len * 0.3)
	if bucking or absf(r.pitch - r.shown_pitch) > 0.002:
		r.shown_pitch = x; r.pitch_n.rotation.x = x + r.kick * r.kick * r.climb
	if not r.rolls.is_empty():
		var want := 26.0 if r.target != NONE else 0.0
		r.spin = lerpf(r.spin, want, minf(1.0, dt * (6.0 if want > 0.0 else 1.2)))
		if r.near and r.spin > 0.1:
			for n in r.rolls: n.rotate_object_local(Vector3.RIGHT, r.spin * dt)

func _ease(r: TurretRig) -> void:
	if r.yaw_n and absf(r.yaw - r.shown_yaw) > 0.002: r.shown_yaw = r.yaw; r.yaw_n.rotation.y = r.yaw
	if r.pitch_n and r.kick <= 0.0 and absf(r.pitch - r.shown_pitch) > 0.002: r.shown_pitch = r.pitch; r.pitch_n.rotation.x = r.pitch

# ---------------------------------------------------------------- targeting

## Flat direction the enemy comes from: up the canyon, or away from the hall on the round map.
static func outward(p: Vector3) -> Vector3: return Game.build.outward(p) if Game.build else Vector3.FORWARD

## Crowded cells, minus the people the shells already in the air will take care of. Also recounts the claims.
func _find_crowds(h: HordeManager) -> void:
	_hot_c.clear(); _hot_n.clear(); _due.fill(0.0)
	for r in _rigs:
		if r.due_id >= 0: _due[r.due_id] += r.due_v
	if h.relaxed or h.alive_count == 0: return
	var HN := HordeManager.HN
	var cover := {}
	for s in shells.live():
		if s.keep >= 1.0: continue
		# The people it will land on, where they stand now.
		var p := s.b - s.drift * (1.0 - s.t) * s.flight; var r := s.radius * 0.8
		for z in range(maxi(0, int((p.z - r + HordeManager.HALF) * 0.125)), mini(HN - 1, int((p.z + r + HordeManager.HALF) * 0.125)) + 1):
			for x in range(maxi(0, int((p.x - r + HordeManager.HALF) * 0.125)), mini(HN - 1, int((p.x + r + HordeManager.HALF) * 0.125)) + 1):
				var c := z * HN + x; cover[c] = float(cover.get(c, 1.0)) * s.keep
	var keys: Array[int] = []
	var cnt := h._count
	for c in range(HN, HN * HN - HN):
		var n := cnt[c]
		if n == 0: continue
		# Neighbours count a little, so the middle of a crowd beats a lone clump.
		var w := n + 0.25 * (cnt[c - 1] + cnt[c + 1] + cnt[c - HN] + cnt[c + HN])
		if cover.has(c): w *= float(cover[c])
		keys.append(int(w * 4.0) * 8192 + c)
	keys.sort(); keys.reverse()
	for i in mini(keys.size(), 96): _hot_c.append(keys[i] & 8191); _hot_n.append((keys[i] >> 13) * 0.25)

func _search(r: TurretRig, h: HordeManager) -> int:
	_budget -= 1
	_let_go(r)
	if (h.relaxed and h.stirred == 0) or (h.alive_count == 0 and h.bigs.is_empty()): return NONE
	var t := NONE
	# Somebody woke the sleepers: guns pick off those who are up, one by one, and let the others lie.
	if h.dozing(): return _seen(r, h, h.find_target(r.eye, r.reach, r.min_reach)) if r.fx != Fx.SHELL else NONE
	match r.fx:
		Fx.SHELL: t = _pick_crowd(r, h)
		Fx.FROST, Fx.ARC: t = _pick_cell(r, h)
		_: t = _pick_tough(r, h) if r.mode == HordeManager.Mode.STRONGEST else _pick_near(r, h)
	if t == NONE and r.fx == Fx.SHELL:
		# No crowd anywhere: whoever is closest.
		t = h.find_target(r.eye, r.reach, r.min_reach, HordeManager.Mode.NEAREST)
		if t != NONE: _lead(r, h, t)
	# Sprays and shells hit whoever is there; only aimed shots are promised to somebody.
	if t >= 0 and r.fx != Fx.FLAME and r.fx != Fx.FROST and r.fx != Fx.SHELL:
		r.due_id = t; r.due_v = r.claim; _due[t] += r.claim
	return t

## A target found by somebody who does not know about walls. Giants stick out above them.
func _seen(r: TurretRig, h: HordeManager, t: int) -> int:
	if t < 0 or r.mask.is_empty(): return t
	var dx := h.px[t] - r.eye.x; var dz := h.pz[t] - r.eye.z
	return NONE if r.hides(dx, dz, dx * dx + dz * dz) else t

func _let_go(r: TurretRig) -> void:
	if r.due_id >= 0: _due[r.due_id] = maxf(0.0, _due[r.due_id] - r.due_v); r.due_id = NONE

func _big_near(r: TurretRig, h: HordeManager) -> BigEnemy:
	for b in h.bigs:
		if b and not b.dead and not b.buried and b.global_position.z > h.veil_z:
			var d := Vector2(b.global_position.x - r.eye.x, b.global_position.z - r.eye.z).length()
			if d - b.radius < r.reach and d > r.min_reach: return b
	return null

## Closest zombie in the gun's own lane that is not already as good as dead. Guns side by side pick different ones.
func _pick_near(r: TurretRig, h: HordeManager) -> int:
	var HN := HordeManager.HN
	var ex := r.eye.x; var ez := r.eye.z; var best := NONE; var bs := 1e9
	var big := _big_near(r, h)
	if big: best = big.horde_id; bs = maxf(0.0, Vector2(big.global_position.x - ex, big.global_position.z - ez).length() - big.radius) * 0.6
	var out := outward(r.eye); var ox := out.x; var oz := out.z
	var r2 := r.reach * r.reach; var m2 := r.min_reach * r.min_reach; var old := r.target; var seen := 0
	var head := h._head; var next := h._next; var masked := not r.mask.is_empty(); var due := _due
	var live := h.live; var px := h.px; var pz := h.pz; var hp := h.hp; var bits := h.bits
	var cx := clampi(int((ex + HordeManager.HALF) * 0.125), 0, HN - 1); var cz := clampi(int((ez + HordeManager.HALF) * 0.125), 0, HN - 1)
	for k in int(ceilf(r.reach * 0.125)) + 2:
		if best != NONE and ((k - 1) * 8.0 > bs + 4.0 or seen > 36): break
		for z in range(maxi(0, cz - k), mini(HN - 1, cz + k) + 1):
			var edge := z == cz - k or z == cz + k; var x := cx - k
			while x <= cx + k:
				if x >= 0 and x < HN:
					var i := head[z * HN + x]; var left := 12
					while i >= 0 and left > 0:
						left -= 1
						if live[i] == 1:
							var dx := px[i] - ex; var dz := pz[i] - ez; var d2 := dx * dx + dz * dz
							if d2 <= r2 and d2 >= m2 and not (masked and r.hides(dx, dz, d2)):
								seen += 1
								var s := sqrt(d2) + absf(dx * oz - dz * ox) * 0.35
								if due[i] >= hp[i]: s += 14.0
								if bits[i] & HordeManager.S_ATTACK: s -= 5.0
								if i == old: s -= 4.0
								if s < bs: bs = s; best = i
						i = next[i]
				x += 1 if edge or k == 0 else 2 * k
	return best

## Big single shots: the toughest target that will feel all of it.
func _pick_tough(r: TurretRig, h: HordeManager) -> int:
	var big := _big_near(r, h)
	if big: return big.horde_id
	var masked := not r.mask.is_empty(); var best := NONE; var bu := -1e9; var r2 := r.reach * r.reach; var m2 := r.min_reach * r.min_reach
	for t in range(4, -1, -1):
		var l := h.lists[t]; var n := l.size()
		if n == 0: continue
		var start := randi() % n; var full := NONE; var fl := -1.0; var seen := 0
		# A laser chooses ten times a second, so it looks at fewer.
		for k in mini(n, 14 if r.fx == Fx.LASER else 32):
			var i := l[(start + k) % n]
			if h.live[i] == 0 or h.pz[i] < h.veil_z: continue
			var dx := h.px[i] - r.eye.x; var dz := h.pz[i] - r.eye.z; var d2 := dx * dx + dz * dz
			if d2 > r2 or d2 < m2 or (masked and r.hides(dx, dz, d2)): continue
			var u := minf(h.hp[i] - _due[i], r.claim); seen += 1
			# Among equals, the one with the longest queue behind it: the shot goes on through them.
			var load := _queue(r, h, dx, dz, d2) if r.pierce > 1 and seen <= 4 else 0.0
			if u >= r.claim:
				if load > fl: fl = load; full = i
				if seen >= 4: break
			elif u + load * 8.0 > bu: bu = u + load * 8.0; best = i
		if full != NONE: return full
	# A thin sample can miss the few in reach.
	return best if best != NONE else _seen(r, h, h.find_target(r.eye, r.reach, r.min_reach, HordeManager.Mode.NEAREST))

## Roughly how many stand on the line from a gun through a zombie at (dx, dz) and on to the end of its reach.
func _queue(r: TurretRig, h: HordeManager, dx: float, dz: float, d2: float) -> float:
	var d := sqrt(d2) + 0.01; var ux := dx / d; var uz := dz / d; var n := 0.0; var far := minf(r.reach, d + (LANE if r.fx == Fx.RAIL else BEAM))
	while d < far:
		n += h._count[HordeManager._hc(r.eye.x + ux * d, r.eye.z + uz * d)]; d += 8.0
	return n * 0.25

## How far a shot goes on behind its target, by weapon.
const THROUGH := 9.0
const BEAM := 16.0
const LANE := 110.0
## Zombies on the line through a target, from a little before it to `far` meters behind it, nearest first, n at most.
## The target itself is left out. quick looks at a sample of every cell only: for guns that fire many times a second.
var _line_i := PackedInt32Array(); var _line_d := PackedFloat32Array()
func _behind(h: HordeManager, t: int, p: Vector3, ux: float, uz: float, before: float, far: float, n: int, quick: bool) -> PackedInt32Array:
	_line_i.clear(); _line_d.clear()
	if n <= 0: return _line_i
	var cells := PackedInt32Array(); var s := -before
	while true:
		for k: float in [-0.9, 0.9]:
			var c := HordeManager._hc(p.x + ux * s - uz * k, p.z + uz * s + ux * k)
			if not c in cells: cells.append(c)
		if s >= far: break
		s = minf(s + 4.0, far)
	var head := h._head; var next := h._next; var live := h.live; var px := h.px; var pz := h.pz
	for c in cells:
		var i := head[c]; var left := 24 if quick else 200
		while i >= 0 and left > 0:
			left -= 1
			if live[i] == 1 and i != t:
				var dx := px[i] - p.x; var dz := pz[i] - p.z; var along := dx * ux + dz * uz
				if along >= -before and along <= far and absf(dx * uz - dz * ux) < 0.95 and (_line_i.size() < n or along < _line_d[-1]):
					var at := _line_d.bsearch(along); _line_d.insert(at, along); _line_i.insert(at, i)
					if _line_i.size() > n: _line_i.resize(n); _line_d.resize(n)
			i = next[i]
	return _line_i

## Frost and lightning set up the other guns. Frost goes for warm, sturdy crowds that others are shooting at;
## lightning for chilled ones (they take 35% more) with enough neighbours to jump through.
func _pick_cell(r: TurretRig, h: HordeManager) -> int:
	var cold := r.fx == Fx.FROST
	var big := _big_near(r, h)
	# One chill at a time is enough for a giant.
	if big and (not cold or float(_marks.get(big.horde_id, 0.0)) < _t):
		if cold: _marks[big.horde_id] = _t + r.slow_time * 0.7
		return big.horde_id
	var HN := HordeManager.HN
	var ex := r.eye.x; var ez := r.eye.z; var r2 := r.reach * r.reach; var m2 := r.min_reach * r.min_reach
	var enough := 26.0 if cold else r.jumps * 1.5
	var best := NONE; var bs := 0.0; var bc := -1; var masked := not r.mask.is_empty(); var due := _due
	var head := h._head; var next := h._next; var count := h._count; var live := h.live; var px := h.px; var pz := h.pz; var hp := h.hp; var slow_t := h.slow_t; var slow_v := h.slow_v
	for z in range(maxi(0, int((ez - r.reach + HordeManager.HALF) * 0.125)), mini(HN - 1, int((ez + r.reach + HordeManager.HALF) * 0.125)) + 1):
		for x in range(maxi(0, int((ex - r.reach + HordeManager.HALF) * 0.125)), mini(HN - 1, int((ex + r.reach + HordeManager.HALF) * 0.125)) + 1):
			var c := z * HN + x; var n := count[c]
			if n == 0: continue
			var i := head[c]; var left := 7; var sum := 0.0; var got := 0; var pick := NONE; var pv := -1.0; var pd := 0.0
			while i >= 0 and left > 0:
				left -= 1
				if live[i] == 1:
					var dx := px[i] - ex; var dz := pz[i] - ez; var d2 := dx * dx + dz * dz
					if d2 <= r2 and d2 >= m2 and not (masked and r.hides(dx, dz, d2)):
						var v := 1.0
						if cold: v = 0.1 if slow_t[i] > 0.7 and slow_v[i] >= r.slow else 1.0 + minf(hp[i] / 150.0, 2.0) + (0.8 if due[i] > 0.0 else 0.0)
						else: v = 1.0 + (0.8 if slow_t[i] > 0.0 and slow_v[i] >= 0.5 else 0.0) - (0.6 if due[i] >= hp[i] else 0.0)
						sum += v; got += 1
						if v > pv: pv = v; pick = i; pd = d2
				i = next[i]
			if got == 0: continue
			var s := sum / got * minf(n, enough) * (1.3 - 0.3 * sqrt(pd) / r.reach)
			# Someone of the same kind just chose this patch.
			if float(_marks.get(c if cold else c + 8192, 0.0)) > _t: s *= 0.3
			if s > bs: bs = s; best = pick; bc = c
	if bc >= 0: _marks[bc if cold else bc + 8192] = _t + 0.45
	elif big: return big.horde_id
	return best

## The fullest cell in reach, discounted for every shell already on its way there.
func _pick_crowd(r: TurretRig, h: HordeManager) -> int:
	var big := _big_near(r, h)
	if big: _lead(r, h, big.horde_id); return big.horde_id
	var best := -1; var bs := 0.0; var far := maxf(r.reach - 3.0, 0.0); var r2 := far * far
	var m2 := (r.min_reach + 3.0) * (r.min_reach + 3.0) if r.min_reach > 0.0 else 0.0
	for k in _hot_c.size():
		var s := _hot_n[k]
		if s <= bs: continue
		var c := _hot_c[k]
		var dx := (c % HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0 - r.eye.x; var dz := (c / HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0 - r.eye.z
		var d2 := dx * dx + dz * dz
		if d2 < r2 and d2 >= m2: best = k; bs = s
	if best < 0: return NONE
	var i := h._head[_hot_c[best]]
	while i >= 0:
		if h.live[i] == 1:
			var dx := h.px[i] - r.eye.x; var dz := h.pz[i] - r.eye.z; var d2 := dx * dx + dz * dz
			if d2 <= r.reach * r.reach and d2 >= r.min_reach * r.min_reach:
				_lead(r, h, i); _hot_n[best] *= r.keep
				return i
		i = h._next[i]
	_hot_n[best] = 0.0
	return NONE

## Where the crowd around t will be when a shell fired now comes down, and how much of it the shell will leave.
func _lead(r: TurretRig, h: HordeManager, t: int) -> void:
	r.keep = 1.0; r.drift = Vector3.ZERO
	if t < 0: r.spot = h.pos_of(t); r.spot.y = _ground(r.spot); return
	var i := h._head[h.hcell[t]]; var left := 40; var n := 0.0; var x := 0.0; var z := 0.0; var vx := 0.0; var vz := 0.0; var hp := 0.0
	while i >= 0 and left > 0:
		left -= 1
		if h.live[i] == 1: n += 1.0; x += h.px[i]; z += h.pz[i]; vx += h.vx[i]; vz += h.vz[i]; hp += h.hp[i]
		i = h._next[i]
	if n == 0.0: n = 1.0; x = h.px[t]; z = h.pz[t]; vx = h.vx[t]; vz = h.vz[t]; hp = h.hp[t]
	x /= n; z /= n; vx /= n; vz /= n
	r.keep = 1.0 - 0.85 * clampf(r.shot * 0.7 * n / maxf(hp, 1.0), 0.15, 1.0)
	# Walk with them a little at a time: they slow down after the sprint, and stop at whatever is in the way.
	var x0 := x; var z0 := z; var run := h.pace_at(x, z); var step := r.flight * 0.25
	for k in 4:
		var m := (h.pace_at(x, z) / run if h.bossed[t] == 0 else 1.0) * step; var nx := x + vx * m; var nz := z + vz * m
		if h.nav.block[FlowField.cell_of(nx, nz)] > 0: break
		x = nx; z = nz
	r.drift = Vector3(x - x0, 0, z - z0) / maxf(r.flight, 0.1)
	r.spot = Vector3(x, 0, maxf(z, h.veil_z + 2.0)); r.spot.y = _ground(r.spot)

# ---------------------------------------------------------------- audit

## Testers set this to count wasted damage. It costs time, so it is off in play.
var audit := false
## Per weapon: {shots, dealt, wasted, kills, empty}. dealt is health actually removed, wasted what went past zero.
var tally: Dictionary[String, Dictionary] = {}

## Runs a shot and books what it did to every zombie within r of p.
func audited(kind: String, p: Vector3, r: float, shot: Callable) -> void:
	var h := Game.horde; var ids := h.in_radius(p, r); var was := PackedFloat32Array()
	for i in ids: was.append(h.hp[i])
	shot.call()
	if not tally.has(kind): tally[kind] = {"shots": 0, "dealt": 0.0, "wasted": 0.0, "kills": 0, "empty": 0}
	var o := tally[kind]; var any := false
	for k in ids.size():
		var left := h.hp[ids[k]]
		if left >= was[k]: continue
		any = true; o.dealt += was[k] - maxf(left, 0.0)
		if left <= 0.0: o.kills += 1; o.wasted -= left
	o.shots += 1
	if not any: o.empty += 1

## Share of all audited damage that was wasted, 0..1.
func overkill() -> float:
	var d := 0.0; var w := 0.0
	for k in tally: d += tally[k].dealt; w += tally[k].wasted
	return w / maxf(d + w, 1.0)

# ---------------------------------------------------------------- firing

func _sfx(id: StringName, p: Vector3, cam_d: float, gap := 0.06, reach := 90.0) -> void:
	if cam_d > reach or _t - _heard.get(id, -9.0) < gap: return
	_heard[id] = _t; Audio.play_at(id, p, 0.0, Audio.dice.randf_range(0.94, 1.07))

func _fire(r: TurretRig, t: int, p: Vector3, h: HordeManager) -> void:
	var fx := Game.fx; var see := fx != null and (r.cam_d < 130.0 or force_near) and not (_hidden(r.eye) and _hidden(p))
	r.barrel += 1; r.shots += 1; r.kick = 1.0
	match r.fx:
		Fx.BULLET:
			var end := p
			if r.pierce > 1:
				var dx := p.x - r.eye.x; var dz := p.z - r.eye.z; var d := sqrt(dx * dx + dz * dz) + 0.01
				for i in _behind(h, t, p, dx / d, dz / d, 0.0, THROUGH, r.pierce - 1, true).duplicate():
					end = h.pos_of(i); _hold(r, i, h)
					h.damage(i, r.shot, 0, HordeManager.Src.TURRET, 0, r.armor_ignore)
			if see and _draw(r): _show_bullet(r, p, end)
			_hold(r, t, h)
			h.damage(t, r.shot, 0, HordeManager.Src.TURRET, 0, r.armor_ignore)
			_sfx(&"turret_bullet", r.eye, r.cam_d)
		Fx.FLAME:
			var dir := r.aim_dir()
			var lit := h.in_cone(r.eye, dir, r.reach, r.cone)
			if not r.mask.is_empty():
				# Fire does not go through a wall it cannot reach over.
				var free := PackedInt32Array()
				for i in lit: if _seen(r, h, i) != NONE: free.append(i)
				lit = free
			for i in _nearest(h, lit, r.eye, r.cap):
				h.burn(i, r.burn, 2.5)
				h.damage(i, r.shot, HordeManager.NO_FX, HordeManager.Src.TURRET, 0, r.armor_ignore)
			r.jet_t = 1.3 / (r.rate * r.boost)
			_sfx(&"turret_flame", r.eye, r.cam_d, 0.15, 60.0)
		Fx.FROST: _frost(r, t, p, h, see)
		Fx.RAIL: _rail(r, t, p, h, see)
		Fx.ARC:
			var pts := h.chain(t, r.jumps, r.jump_reach, r.shot)
			if see and not pts.is_empty():
				var m := r.muzzle_pos(); var l := clampi(r.level - 1, 0, 2)
				var c: Color = [Color(0.55, 0.82, 1.0), Color(0.66, 0.78, 1.0), Color(0.86, 0.74, 1.0)][l]
				pts.insert(0, m); fx.arc(pts, c)
				# A stronger coil throws a second and a third bolt at the first in line.
				for k in l: fx.arc(PackedVector3Array([m, pts[1]]), c)
				art.muzzle(m, Vector3.UP, 1.3 * TurretFx.BRIGHT[l], c)
				if l == 2 and r.cam_d < 60.0: fx.shockwave(p, 3.2, c, 0.3)
			_sfx(&"turret_arc", r.eye, r.cam_d)
			# The next bolt chooses its own crowd.
			r.done = true; r.acq = 0.0
		Fx.SHELL:
			var m := r.muzzle_pos(); var big := r.id == "artillery"
			var s := shells.launch(m, r.spot, r.flight, _arc_height(Vector2(r.spot.x - m.x, r.spot.z - m.z).length()), TurretShells.Kind.ARTILLERY if big else TurretShells.Kind.MORTAR, r.aoe, r.shot, HordeManager.Src.TURRET, 0, 5.0, r.level)
			s.keep = r.keep; s.drift = r.drift; s.cap = r.cap
			_shell_flash(r, m, big)
			r.done = true; r.acq = maxf(0.0, r.cd - 0.7)

## Suppressing fire: whoever is hit stumbles for a moment. It never stretches a real chill.
func _hold(r: TurretRig, i: int, h: HordeManager) -> void:
	if r.slow > 0.0 and i >= 0 and (h.slow_t[i] <= 0.0 or h.slow_v[i] <= r.slow): h.slow(i, r.slow, r.slow_time)

## The n of these closest to a point, giants always among them.
static func _nearest(h: HordeManager, ids: PackedInt32Array, at: Vector3, n: int) -> PackedInt32Array:
	if ids.size() <= n: return ids
	var far := PackedFloat32Array(); far.resize(ids.size())
	for k in ids.size():
		if ids[k] <= -2: far[k] = -1.0; continue
		var dx := h.px[ids[k]] - at.x; var dz := h.pz[ids[k]] - at.z; far[k] = dx * dx + dz * dz
	var row := far.duplicate(); row.sort(); var edge := row[n]; var out := PackedInt32Array()
	for k in ids.size(): if far[k] < edge: out.append(ids[k])
	return out

## Which of its shots a gun draws: all of them up close, a share when it is fast or far away.
func _draw(r: TurretRig) -> bool:
	if force_near: return true
	var every := 1 if r.rate < 5.0 or r.level >= 3 else 2
	if r.cam_d > 60.0: every *= 2
	return r.shots % every == 0

## last: where the round finally stops, behind p when it went through somebody.
func _show_bullet(r: TurretRig, p: Vector3, last: Vector3) -> void:
	var l := clampi(r.level - 1, 0, 2); var m := r.muzzle_pos(); var dir := r.aim_dir()
	var end := last + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2))
	var wide := 0.075 * r.heft * TurretFx.WIDE[l]
	art.tracer(m, end, TurretFx.HOT[l], wide)
	# Level 3 fires both barrels at once.
	if l == 2 and r.muzzles.size() > 1 and r.cam_d < 70.0: art.tracer(r.muzzle_at(1), end, TurretFx.FLARE[l], wide * 0.8)
	art.roar(m, 0.35 * r.heft)
	if r.cam_d > 90.0 and not force_near: return
	art.muzzle(m, dir, 1.3 * r.heft * TurretFx.BRIGHT[l], TurretFx.FLARE[l])
	art.hit(p, dir, TurretFx.HOT[l], clampf((r.heft - 0.5) * 0.7 + 0.12 * l, 0.0, 1.0))
	if r.cam_d < 20.0 and r.shots % 3 == 0: art.brass(m - dir * 0.9, dir.cross(Vector3.UP))

## Flames are drawn continuously between the bites of damage.
func _jet(r: TurretRig, dt: float) -> void:
	r.jet_t -= dt
	if Game.fx == null or (r.cam_d > 130.0 and not force_near) or (_hidden(r.eye) and _hidden(r.eye + r.aim_dir() * r.reach)): return
	# Thin at level 1, a wall of fire at level 3.
	r.puffs += 1
	if r.puffs % ((4 - r.level if r.level < 3 else 1) * (2 if r.cam_d > 60.0 else 1)) == 0:
		var m := r.muzzle_pos()
		Game.fx.spray(m, r.aim_dir(), r.reach, &"fire")
		if r.level >= 3 and r.puffs % 6 == 0: art.muzzle(m, r.aim_dir(), 1.5, Color(0.6, 0.75, 1.0)); art.roar(m, 0.8)
	r.barrel += 1

func _shell_flash(r: TurretRig, m: Vector3, big: bool) -> void:
	if Game.fx and r.cam_d < 220.0:
		var l := clampi(r.level - 1, 0, 2); var dir := r.aim_dir(); var size := 1.7 * r.heft * TurretFx.BRIGHT[l]
		art.muzzle(m, dir, size, TurretFx.FLARE[l]); art.roar(m, 2.0 * r.heft)
		if r.cam_d < 90.0:
			# Smoke rolls out ahead of the barrel, more of it from a bigger gun.
			for k in (2 if big else 1) + l: Game.fx.puff(m + dir * (0.3 + 0.5 * k), dir * (3.5 + 1.5 * k) + Vector3.UP * 0.6, (0.42 if big else 0.26) * (1.0 + 0.2 * l), Color(0.86, 0.80, 0.74), 0.8, 0.25, 3.5)
			if big: Game.fx.shockwave(r.b.global_position, 3.2 + l, Color(0.95, 0.82, 0.62), 0.35)
		if big: Game.fx.shake(0.18 + 0.05 * l, m)
	_sfx(&"turret_heavy" if big else &"turret_shell", r.eye, r.cam_d, 0.05, 260.0 if big else 120.0)

func _frost(r: TurretRig, t: int, p: Vector3, h: HordeManager, see: bool) -> void:
	# The cold reaches everybody in the circle, the bite only the nearest.
	var all := h.in_radius(p, r.aoe); var bitten := _nearest(h, all, p, r.cap)
	if bitten.size() < all.size(): for i in all: h.slow(i, r.slow, r.slow_time)
	for i in bitten:
		var dx := h.px[i] - p.x; var dz := h.pz[i] - p.z
		var a := r.shot * (1.0 - 0.5 * sqrt(dx * dx + dz * dz) / r.aoe)
		# Chilled zombies take 35% more from everything. That gift is for the other guns, not for frost itself.
		if h.slow_v[i] >= 0.5 and h.slow_t[i] > 0.0: a /= 1.35
		if not h.damage(i, a, HordeManager.NO_FX, HordeManager.Src.TURRET): h.slow(i, r.slow, r.slow_time)
	if t <= -2: h.damage(t, r.shot, 0, HordeManager.Src.TURRET); h.slow(t, r.slow, r.slow_time)
	if see:
		var m := r.muzzle_pos(); var ice := Color(0.66, 0.9, 1.0); var l := clampi(r.level - 1, 0, 2)
		Game.fx.beam(m, p, ice, [0.09, 0.14, 0.2][l], 0.2 if l == 2 else 0.12); art.muzzle(m, r.aim_dir(), 1.2 * TurretFx.BRIGHT[l], ice)
		if r.cam_d < 90.0 or r.shots % 2 == 0: Game.fx.explosion(p, r.aoe * [0.45, 0.58, 0.72][l], &"frost")
		if l == 2: Game.fx.shockwave(p, r.aoe, ice, 0.35)
	_sfx(&"turret_frost", r.eye, r.cam_d)
	r.done = true; r.acq = 0.0

func _rail(r: TurretRig, t: int, p: Vector3, h: HordeManager, see: bool) -> void:
	var m := r.muzzle_pos(); var to := p - m; var d := to.length(); var dir := to / maxf(d, 0.01)
	var flat := Vector2(to.x, to.z); var span := flat.length(); flat /= maxf(span, 0.01); var end := p
	# The marked target always takes the slug. It comes down from the tower, so it passes over whoever stands far in
	# front of that one, and then skims along the ground through everybody behind.
	for i in _behind(h, t, p, flat.x, flat.y, minf(12.0, span), maxf(0.0, minf(LANE, r.reach - span)), r.pierce - 1, false).duplicate():
		var q := h.pos_of(i)
		if (q - p).dot(end - p) >= 0.0 and q.distance_squared_to(p) > end.distance_squared_to(p) and (q.x - p.x) * flat.x + (q.z - p.z) * flat.y > 0.0: end = q
		h.damage(i, r.shot, 0, HordeManager.Src.TURRET, 0, r.armor_ignore)
	h.damage(t, r.shot, 0, HordeManager.Src.TURRET, 0, r.armor_ignore)
	if see:
		# Level 1 is a clean line; from level 2 the slug drags a spiral behind it.
		var l := clampi(r.level - 1, 0, 2); var c := Color(0.45, 0.95, 1.0)
		Game.fx.beam(m, p, c, [0.11, 0.17, 0.26][l], 0.35); art.muzzle(m, dir, 1.8 * r.heft * TurretFx.BRIGHT[l], c)
		if end != p: Game.fx.beam(p, end, c, [0.09, 0.14, 0.22][l], 0.35); art.hit(end, dir, c, 0.3)
		art.roar(m, r.heft); art.hit(p, dir, c, 0.5 + 0.25 * l)
		if l == 2: Game.fx.shockwave(p, 2.4, c, 0.3)
	_sfx(&"turret_rail", r.eye, r.cam_d, 0.06, 160.0)
	r.done = true; r.acq = 0.0

func _laser(r: TurretRig, p: Vector3, dt: float, h: HordeManager) -> void:
	r.heat = minf(1.0, r.heat + dt / r.ramp_time)
	var dx := p.x - r.eye.x; var dz := p.z - r.eye.z; var d := sqrt(dx * dx + dz * dz) + 0.01
	if (r.cam_d < 200.0 or force_near) and not (_hidden(r.eye) and _hidden(p)):
		r.beam_w = lerpf(0.10, 0.34, r.heat) * [0.75, 1.0, 1.35][clampi(r.level - 1, 0, 2)] * (1.0 + 0.12 * sin(_t * 40.0 + r.phase))
		r.beam_a = r.muzzle_pos(); r.beam_b = p + Vector3(dx / d, 0, dz / d) * r.beam_far; r.beam_c = LASER.lerp(Color(1.0, 0.75, 0.3, 0.75), r.heat)
		beams.add(r.beam_a, r.beam_b, r.beam_w, r.beam_c)
	if r.cd > 0.0: return
	r.cd = maxf(r.cd + 1.0 / (r.rate * r.boost), 0.0)
	r.shots += 1
	if audit and r.target >= 0: audited(r.id, p, BEAM + 1.0, _burn_line.bind(r, p, dx / d, dz / d, h))
	else: _burn_line(r, p, dx / d, dz / d, h)
	if r.cam_d < 100.0 and r.shots % 2 == 0: art.hit(p, r.aim_dir(), Color(1, 0.6, 0.5), 0.2 + 0.2 * r.level * r.heat)
	_sfx(&"turret_laser", r.eye, r.cam_d, 0.3)

## The beam bores on through the row behind its target, as deep as the last one it reached.
func _burn_line(r: TurretRig, p: Vector3, ux: float, uz: float, h: HordeManager) -> void:
	var a := r.shot * lerpf(1.0, r.ramp, r.heat); var far := 0.0
	for i in _behind(h, r.target, p, ux, uz, 2.0, BEAM, r.pierce - 1, true).duplicate():
		far = maxf(far, (h.px[i] - p.x) * ux + (h.pz[i] - p.z) * uz)
		h.damage(i, a, HordeManager.NO_FX, HordeManager.Src.TURRET, 0, r.armor_ignore)
	r.beam_far = lerpf(r.beam_far, far, 0.5)
	h.damage(r.target, a, HordeManager.NO_FX, HordeManager.Src.TURRET, 0, r.armor_ignore)

func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0

# ---------------------------------------------------------------- saving (see run_save.gd)

## Reloads and beacon timers. Shells already in the air are not kept.
func save_state() -> Dictionary:
	var each := {}
	for uid in _by_uid: each[uid] = RunSave.pick(_by_uid[uid], ["cd", "heat", "yaw", "pitch", "shots", "barrel"])
	return {"each": each, "beacons": _beacons, "orbitals": _orbitals}
func save_apply(s: Dictionary) -> void:
	for uid: int in s.each:
		if _by_uid.has(uid): RunSave.put(_by_uid[uid], s.each[uid])
	for uid: int in s.beacons:
		if _beacons.has(uid): _beacons[uid] = s.beacons[uid]
	_orbitals.assign(s.orbitals)

# ---------------------------------------------------------------- called-in strikes

func has_artillery() -> bool:
	for r in _rigs:
		if r.id == "artillery" and not r.gone and r.b.powered: return true
	return false

func has_orbital() -> bool: return not _beacons.is_empty()

## Every Artillery Battery fires at pos. Host only.
func artillery_strike(pos: Vector3, peer := 0) -> void:
	# The veil swallows shells, so a flare thrown past it is answered at its edge.
	if Game.horde: pos.z = maxf(pos.z, Game.horde.veil_z + 4.0)
	if has_artillery(): Net.broadcast(&"turrets", &"ev_artillery", [pos, peer, randi()])

func ev_artillery(pos: Vector3, peer: int, rand: int) -> void:
	Audio._after(0.85, Audio.play_at.bind(&"artillery_whistle", pos))  # It ends as the shells land.
	var rng := RandomNumberGenerator.new(); rng.seed = rand
	for r in _rigs:
		if r.id != "artillery" or r.gone or not r.b.powered: continue
		r.strike_t = 1.6; r.strike_pos = pos; r.barrel = 0; r.cd = maxf(r.cd, 1.8)
		# Three shells per battery: one dead on, two around it. All land in one drumroll.
		for k in 3:
			var off := Vector3.ZERO
			if k > 0:
				var a := rng.randf() * TAU
				off = Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 8.0)
			var at := pos + off; at.y = _ground(at)
			_salvo.append({"t": 0.55 + 0.16 * k, "r": r, "at": at, "peer": peer})

## Shells of a strike waiting for the barrels to come round: {t, r, at, peer}.
var _salvo: Array[Dictionary] = []

func _aim_strike(r: TurretRig, dt: float) -> void:
	r.strike_t -= dt; r.cd = maxf(r.cd - dt, 0.0); r.target = NONE
	var keep := r.slew; r.slew = 9.0
	_aim_at(r, r.strike_pos, dt)
	r.slew = keep

func _step_salvo(dt: float) -> void:
	for k in range(_salvo.size() - 1, -1, -1):
		var s := _salvo[k]; s.t -= dt
		if s.t > 0.0: continue
		_salvo.remove_at(k)
		var r: TurretRig = s.r
		if r.gone or not is_instance_valid(r.b): continue
		var m := r.muzzle_pos(); r.barrel += 1; r.kick = 1.0
		var at: Vector3 = s.at
		shells.launch(m, at, r.flight, _arc_height(Vector2(at.x - m.x, at.z - m.z).length()), TurretShells.Kind.ARTILLERY, r.aoe, r.shot, HordeManager.Src.BLAST, s.peer, 5.0, r.level)
		_shell_flash(r, m, true)

## Beam from the sky. Host only.
func orbital_strike(pos: Vector3, peer := 0) -> void:
	if Game.horde: pos.z = maxf(pos.z, Game.horde.veil_z + 4.0)
	pos.y = _ground(pos)
	Net.broadcast(&"turrets", &"ev_orbital", [pos, peer])

func ev_orbital(pos: Vector3, peer: int) -> void:
	var d := DB.building("orbital_beacon"); var lv := 1
	for uid in _beacons:
		if Game.build and Game.build.buildings.has(uid): lv = maxi(lv, Game.build.buildings[uid].level)
	# The column walks along the crowd, toward the emptier side of the map, the same way on every machine.
	var out := Game.build.outward(pos) if Game.build else Vector3.FORWARD; var drift := Vector3(-out.z, 0, out.x) * float(d.p("walk", 0.0)) * (-1.0 if Vector3(-out.z, 0, out.x).dot(pos) > 0.0 else 1.0)
	_orbitals.append({"p": pos, "peer": peer, "left": float(d.p("time", 4.0)), "r": float(d.p("radius", 14.0)), "dps": float(d.lv("dps", lv, 4000.0)), "v": drift, "t": 0.0, "wait": FXManager.ORBITAL_CHARGE})
	if Game.fx: Game.fx.orbital(pos, d.p("radius", 14.0), d.p("time", 4.0), drift)
	Audio.play_at(&"orbital_beam", pos)

## Beacon dishes drift around the sky and swing toward a strike while it burns.
func _turn_dishes(dt: float) -> void:
	for uid in _beacons:
		var b: Building = Game.build.buildings.get(uid) if Game.build else null
		if b == null or b.model == null: continue
		var dish := b.model.find_child("Yaw", true, false) as Node3D
		if dish == null: continue
		if _orbitals.is_empty(): dish.rotation.y += 0.25 * dt
		else:
			var to: Vector3 = _orbitals[-1].p - b.global_position
			dish.rotation.y += wrapf(atan2(-to.x, -to.z) - b.global_rotation.y - dish.rotation.y, -PI, PI) * minf(1.0, dt * 4.0)

func _step_orbitals(dt: float, h: HordeManager) -> void:
	_step_salvo(dt); _turn_dishes(dt)
	for k in range(_orbitals.size() - 1, -1, -1):
		var o := _orbitals[k]
		# The targeting thread hangs there for a moment before the sky falls.
		if o.wait > 0.0: o.wait -= dt; continue
		o.t += dt; o.p += o.v * dt
		# Ten bites a second; the last one takes whatever time is left.
		if o.t >= 0.1 or o.t >= o.left:
			var bite: float = minf(o.t, o.left)
			h.damage_area(o.p, o.r, o.dps * bite, HordeManager.Src.BLAST, o.peer, 0.0, 0.8, 0.0)
			o.left -= bite; o.t = 0.0
			if o.left <= 0.001: _orbitals.remove_at(k)
	if h.relaxed or not Net.is_host(): return
	for uid in _beacons:
		_beacons[uid] -= dt
		if _beacons[uid] > 0.0: continue
		if h.alive_count < 5: _beacons[uid] = 2.0; continue
		var b: Building = Game.build.buildings.get(uid) if Game.build else null
		_beacons[uid] = float(DB.building("orbital_beacon").lv("interval", b.level if b else 1, 60.0))
		var p := h.densest_point()
		if p != Vector3.INF: orbital_strike(p)
