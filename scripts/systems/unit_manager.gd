class_name UnitManager extends Node3D
## Barracks soldiers and all drones. One loop, no per-unit _process.
const CAP := 48
const LEASH := 20.0
const NEAR := 55.0
const CLOSE := 22.0
const St := Soldier.St
## The line in the canyon: how far behind the front each trade stands, and how far past its post it may push.
const RANK := {"breacher": 2.5, "rifle": 5.5, "rocketeer": 10.0}
const PUSH := {"breacher": 12.0, "rifle": 6.0, "rocketeer": 3.0}
const SPACING := 2.1
## Extra room kept to the reach of an Evil Tower.
const TOWER_GAP := 3.0

class Squad:
	var b: Building; var kind := "rifle"; var level := 0
	var men: Array[Soldier] = []
	## Seconds until each empty slot refills; 0 when filled.
	var timers := PackedFloat32Array()
	var post := Vector3.ZERO; var out := Vector3.FORWARD; var base := 0
	var boost := 1.0
	## One spot per soldier. flagged: a rally flag holds them, so they may roam the full leash.
	var posts := PackedVector3Array(); var flagged := false; var placed := false
	## Seconds left of falling back to a line that moved toward the hall.
	var fall_t := 0.0
	## Round map only: the eighth of the compass this squad was sent to help, or -1 for its own.
	var side := -1

var fleet := DroneFleet.new()
var rockets := TurretShells.new()
## Average cost of a tick, milliseconds.
var ms := 0.0
var force_near := false
var _squads: Array[Squad] = []
var _men: Array[Soldier] = []
var _tick := 0; var _t := 0.0
var _plan_t := 0.0
var _tents: Array[Building] = []
var _dirty := true
var _was_relaxed := true; var _peak := 0; var _bigs := 0
var _heard: Dictionary[StringName, float] = {}

func _enter_tree() -> void: Game.units = self
func _exit_tree() -> void:
	if Game.units == self: Game.units = null

func _ready() -> void:
	add_child(fleet); add_child(rockets)
	var bs := Game.build
	if bs == null: return
	bs.built.connect(func(_b: Building): _dirty = true)
	bs.upgraded.connect(func(_b: Building): _dirty = true)
	bs.removed.connect(func(b: Building, _d: bool): _dirty = true; if b.dead: _drop_squad(b))  # Not dead: it only moves with its wall line, and its men walk after it.
	bs.border_changed.connect(func(): _plan_t = 0.0)
	bs.power_changed.connect(func(_l: Array[Building], _on: bool): _dirty = true)

# ---------------------------------------------------------------- public

func soldier_positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in _men:
		if s.st != St.DEAD: out.append(s.pos)
	return out
func drone_positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for d in fleet.drones: out.append(d.pos)
	return out
func soldier_count() -> int: return soldier_positions().size()
## Closest living soldier within reach, or null. The Evil Towers ask.
func nearest_unit(from: Vector3, reach: float) -> Node3D:
	var best: Node3D = null; var bd := reach * reach
	for s in _men:
		if s.st == St.DEAD: continue
		var dx := s.pos.x - from.x; var dz := s.pos.z - from.z; var d2 := dx * dx + dz * dz
		if d2 < bd: bd = d2; best = s
	return best

## Medic tents and the like. Host only effect.
func heal_area(pos: Vector3, radius: float, amount: float) -> void:
	for s in _men:
		if s.st != St.DEAD and s.pos.distance_squared_to(pos) < radius * radius: s.heal(amount)

func cheer(time := 2.6) -> void:
	for s in _men:
		if s.st != St.DEAD: s.cheer_t = time + randf() * 0.6; s.nap = 0.0; s.calm_t = 0.0

## Host only: a soldier ran out of hearts.
func soldier_down(s: Soldier) -> void: Net.broadcast(&"units", &"ev_soldier_down", [s.uid, s.slot])

func ev_soldier_down(uid: int, slot: int) -> void:
	for q in _squads:
		if q.b.uid != uid or slot >= q.men.size() or q.men[slot] == null: continue
		var s := q.men[slot]
		if s.st == St.DEAD: return
		s.st = St.DEAD; s.dead_t = 0.0; s.target = -1; s.emote("emote_dizzy"); s.mood(Soldier.Mood.DIZZY)
		q.timers[slot] = float(q.b.data.p("respawn", 10.0))
		if Game.fx: Game.fx.impact(s.pos + Vector3.UP * 0.8, Color("a8d4ff"), 6)
		Audio.play_at(&"soldier_down", s.pos)
		return

# ---------------------------------------------------------------- squads

func _drop_squad(b: Building) -> void:
	for q in _squads.duplicate():
		if q.b != b: continue
		for s in q.men:
			if s:
				if Game.fx: Game.fx.build_puff(s.pos, Vector2.ONE)
				_men.erase(s); s.queue_free()
		_squads.erase(q)

func _rebuild() -> void:
	_dirty = false
	if Game.build == null: return
	_tents = Game.build.working("medic")
	var hubs: Array[Building] = []
	hubs.append_array(Game.build.working("scavenger")); hubs.append_array(Game.build.working("repair"))
	fleet.sync(hubs)
	for b in Game.build.of_kind("barracks"):
		var q: Squad = null
		for o in _squads:
			if o.b == b: q = o
		if q == null: q = Squad.new(); q.b = b; q.kind = b.data.p("unit", "rifle"); _squads.append(q)
		if q.level == b.level: continue
		q.level = b.level
		for s in q.men:
			if s: s.set_level(b.level)
		q.men.resize(int(b.data.lv("squad", b.level, 2)) + int(Boons.plus(&"squad")))
		while q.timers.size() < q.men.size(): q.timers.append(0.4 * (q.timers.size() + 1))
	_plan_t = 0.0

## Where the ground we hold ends on the enemy's side of p, pulled back by inset meters.
func edge(p: Vector3, inset: float) -> Vector3:
	var bs := Game.build
	if bs == null: return p
	if Terrain.canyon(): return Vector3(p.x, 0, bs.front() + inset)
	var out := bs.outward(p); var q := out * 8.0
	for k in 70:
		var n := q + out * 2.0
		if bs.border_distance(n) > -inset: break
		q = n
	return q

## Furthest north a soldier may go at this x: past it an Evil Tower would see them.
func _tower_z(x: float) -> float:
	var g := Game.dread as DreadGate; var lim := -INF
	if g == null or g.fallen: return lim
	const FAR := DreadGate.RANGE + TOWER_GAP
	for t in DreadGate.spots():
		var dx := x - t.x
		if absf(dx) < FAR: lim = maxf(lim, t.y + sqrt(FAR * FAR - dx * dx))
	return lim
func _safe(p: Vector3) -> Vector3: return Vector3(p.x, p.y, maxf(p.z, _tower_z(p.x)))

## A free spot at p, looking toward the hall first so nobody is posted outside the wall.
func _stand(p: Vector3, out: Vector3) -> Vector3:
	for k in 5:
		var q := p - out * (k * 2.0)
		if not blocked(q.x, q.z): return q
	return _free_spot(p)

## Posts for everyone. A squad goes to the nearest rally flag; without one it joins the line along the front,
## or on the round map guards its own barracks and helps out where a side is under attack.
func _plan() -> void:
	var bs := Game.build
	if bs == null: return
	var flags := bs.working("rally"); var used := {}; var loose: Array[Squad] = []; var line: Array[Squad] = []
	for q in _squads:
		var c := q.b.global_position
		q.boost = TurretSystem.rate_mult(c); q.fall_t = maxf(0.0, q.fall_t - 1.0)
		var flag: Building = null; var bd := INF
		for f in flags:
			# The line fell back past this one: do not die for a flag in the open.
			if bs.border_distance(f.global_position) > 12.0: continue
			var d := f.global_position.distance_squared_to(c)
			if d < bd: bd = d; flag = f
		q.flagged = flag != null
		if flag: _place(q, flag.global_position, bs.outward(flag.global_position), flag.uid, used)
		elif Terrain.canyon(): line.append(q)
		else: loose.append(q)
	if not line.is_empty(): _line_up(line)
	if not loose.is_empty(): _guard(loose, used)

## A short block of ranks around one spot. Squads that share the spot queue up behind each other.
func _place(q: Squad, spot: Vector3, out: Vector3, key: int, used: Dictionary) -> void:
	q.base = used.get(key, 0); used[key] = q.base + q.men.size()
	var side := Vector3(-out.z, 0, out.x); var posts := PackedVector3Array()
	var fore: float = {"breacher": 3.0, "rocketeer": -2.0}.get(q.kind, 0.0)
	for i in q.men.size():
		var k := q.base + i
		posts.append(spot + side * ((k % 6) - 2.5) * 1.8 + out * (fore - (k / 6) * 1.9 + 0.35 * (k & 1)))
	_post(q, spot, out, posts)

## Shoulder to shoulder along the front, one row per trade, spread over the width of the canyon.
func _line_up(squads: Array[Squad]) -> void:
	squads.sort_custom(func(a: Squad, b: Squad) -> bool: return a.b.global_position.x < b.b.global_position.x)
	var ends := Terrain.yard_at(Game.build.front()); var half := (ends.y - ends.x) * 0.5 - 5.0; var mid := (ends.x + ends.y) * 0.5
	for kind: String in RANK:
		var row: Array[Squad] = []
		for q in squads:
			if q.kind == kind: row.append(q)
		var n := row.size(); var from := -half
		for k in n:
			var q := row[k]; var w := q.men.size() * SPACING
			# Between where their barracks is and an even share of the front.
			var even := (float(k) + 0.5) / n * 2.0 - 1.0
			var x := lerpf(q.b.global_position.x - mid, even * half * 0.75, 0.6)
			x = clampf(x, minf(from + w * 0.5, half - w * 0.5), half - w * 0.5); from = x + w * 0.5 + 1.0
			var z := edge(q.b.global_position, RANK[kind]).z; var posts := PackedVector3Array()
			x += mid
			for i in q.men.size(): posts.append(Vector3(x + (i - (q.men.size() - 1) * 0.5) * SPACING, 0, z + 0.5 * (i & 1)))
			_post(q, Vector3(x, 0, z), Game.build.outward(q.b.global_position), posts)

## Round map: how many zombies are close to the border in each eighth of the compass.
func _pressure() -> PackedInt32Array:
	var out := PackedInt32Array(); out.resize(8)
	var h := Game.horde
	if h == null or h.relaxed: return out
	for c in h._count.size():
		var n := h._count[c]
		if n == 0: continue
		var p := Vector3((c % HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0, 0, (c / HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0)
		if Game.build.border_distance(p) < 40.0: out[_eighth(p)] += n
	return out
static func _eighth(p: Vector3) -> int: return posmod(roundi(atan2(p.x, p.z) / (TAU / 8.0)), 8)
static func _near_eighth(a: int, b: int) -> bool: return posmod(a - b + 1, 8) <= 2

func _guard(squads: Array[Squad], used: Dictionary) -> void:
	var press := _pressure()
	for q in squads:
		if q.side >= 0 and press[q.side] < 3: q.side = -1
	var hot: Array[int] = []
	for k in 8:
		if press[k] >= 6: hot.append(k)
	hot.sort_custom(func(a: int, b: int) -> bool: return press[a] > press[b])
	for k in hot:
		var manned := false; var pick: Squad = null; var bd := INF
		var at := edge(Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0)) * 10.0, 6.0)
		for q in squads:
			var own := _eighth(q.b.global_position)
			if _near_eighth(q.side if q.side >= 0 else own, k): manned = true; break
			# Only squads with a quiet side of their own can be spared.
			if q.side >= 0 or press[own] + press[(own + 1) % 8] + press[(own + 7) % 8] >= 6: continue
			var d := q.b.global_position.distance_squared_to(at)
			if d < bd: bd = d; pick = q
		if not manned and pick: pick.side = k
	for q in squads:
		var c := q.b.global_position; var out := Game.build.outward(c); var spot := c + out * 8.0; var key := -q.b.uid
		if q.side >= 0:
			out = Vector3(sin(q.side * TAU / 8.0), 0, cos(q.side * TAU / 8.0)); spot = edge(out * 10.0, 6.0); key = -1000000 - q.side
		_place(q, spot, out, key, used)

func _post(q: Squad, spot: Vector3, out: Vector3, posts: PackedVector3Array) -> void:
	var step := (spot - q.post).dot(out)
	# The line moved: run back to the new one, or cheer and walk up to it.
	if q.placed and q.out.dot(out) > 0.9:
		if step < -3.0: q.fall_t = 6.0
		elif step > 3.0:
			q.fall_t = 0.0
			for s in q.men:
				if s and s.st != St.DEAD: s.cheer_t = 0.8 + randf() * 0.5
	q.placed = true; q.out = out; q.post = _safe(spot)
	for i in posts.size(): posts[i] = _stand(_safe(posts[i]), out)
	q.posts = posts

func _spawn(q: Squad, slot: int) -> void:
	if _men.size() >= CAP: q.timers[slot] = 2.0; return
	var s := Soldier.new(); s.setup(q.kind, q.level, q.b.uid, slot)
	# The door is on the model's -Z side, whichever way the enemy is.
	var front := -q.b.global_transform.basis.z
	var door := q.b.global_position + front * (q.b.data.size.y * 0.5 + 0.9)
	s.leap_a = q.b.global_position + front * (q.b.data.size.y * 0.5 - 0.6); s.leap_b = _free_spot(door); s.leap = 0.0; s.leap_h = 0.8
	s.pos = s.leap_a; s.pos.y = _ground(s.pos); s.yaw = atan2(-front.x, -front.z)
	s.post = _slot_pos(q, slot); s.dest = s.post
	add_child(s); s.position = s.pos
	q.men[slot] = s; q.timers[slot] = 0.0; _men.append(s)
	if Game.fx: Game.fx.build_puff(s.leap_b, Vector2.ONE)
	Audio.play_at(&"soldier_spawn", s.pos)

func _slot_pos(q: Squad, slot: int) -> Vector3: return q.posts[slot] if slot < q.posts.size() else q.post

# ---------------------------------------------------------------- saving (see run_save.gd)

## Who stands where, how hurt, and who is still on the way. Drones simply take off again from their hubs.
func save_state() -> Dictionary:
	var out := {}
	for q in _squads:
		var men := []
		for s in q.men: men.append([s.pos, s.hp, s.yaw] if s and s.st != St.DEAD else [])
		out[q.b.uid] = [men, q.timers]
	return out
func save_apply(st: Dictionary) -> void:
	_rebuild(); _plan()
	for q in _squads:
		if not st.has(q.b.uid): continue
		var men: Array = st[q.b.uid][0]; var wait: PackedFloat32Array = st[q.b.uid][1]
		for i in mini(q.men.size(), men.size()):
			if men[i].is_empty(): q.timers[i] = wait[i]; continue
			_spawn(q, i)
			var s := q.men[i]
			if s: s.leap = -1.0; s.pos = men[i][0]; s.hp = minf(men[i][1], s.max_hp); s.yaw = men[i][2]; s.from = s.pos; s.position = s.pos; s.rotation.y = s.yaw

# ---------------------------------------------------------------- main loop

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick += 1; _t += dt; _plan_t -= dt
	var h := Game.horde
	if h == null: return
	if _dirty: _rebuild()
	if _plan_t <= 0.0: _plan_t = 1.0; _plan()
	_watch(h)
	for q in _squads:
		for i in q.men.size():
			var s := q.men[i]
			if s != null and s.st != St.DEAD: continue
			if q.b.powered: q.timers[i] -= dt  # Nobody new comes out of a dark barracks.
			if s != null:
				s.dead_t += dt
				if s.dead_t > 1.4 and s.visible: s.visible = false
			if q.timers[i] <= 0.0:
				if s: _men.erase(s); s.queue_free(); q.men[i] = null
				_spawn(q, i)
	var cam := get_viewport().get_camera_3d(); var cp := cam.global_position if cam else Vector3(0, 1e6, 0)
	for q in _squads:
		for s in q.men:
			if s == null: continue
			# Soldiers think at 30 Hz, half of them on each tick.
			if (_tick + s.slot) & 1:
				if s.near and s.st != St.DEAD: s.position = s.pos
				if s.close and s.visible: s.animate(dt, _t)
				continue
			var d := dt * mini(_tick - s.last_tick, 4); s.last_tick = _tick; s.from = s.pos
			if s.st != St.DEAD:
				s.think -= d; s.cheer_t -= d; s.wow_t -= d
				if s.think <= 0.0:
					var cd := s.pos.distance_squared_to(cp)
					s.think = 0.2; s.near = force_near or cd < NEAR * NEAR; s.close = force_near or cd < CLOSE * CLOSE
					_think(q, s, h)
				_move(q, s, h, d)
				_shoot(q, s, h, d)
				# The horde samples attractors every other tick, and so does this loop.
				if not h.relaxed: h.add_attractor(s.pos, 12.0 if q.kind == "breacher" else 8.0, s, 0.5)
			s.position = (s.from + s.pos) * 0.5 if s.near else s.pos
			s.rotation.y = s.yaw
			if s.near and s.visible: s.animate(dt if s.close else d, _t)
	fleet.step(dt, Vector3.INF if force_near else cp)
	rockets.step(dt)
	ms = lerpf(ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)

## Party when a wave is over, gasp when something huge walks in.
func _watch(h: HordeManager) -> void:
	_peak = maxi(_peak, h.alive_count)
	if _tick % 12 != 0: return
	if (h.alive_count == 0 and _peak >= 20) or (h.relaxed and not _was_relaxed and _peak >= 20): _peak = 0; cheer()
	if not h.relaxed and _was_relaxed:
		for s in _men: s.wow_t = maxf(s.wow_t, 1.7 if s.nap > 0.0 else 0.0); s.nap = 0.0; s.calm_t = 0.0
	_was_relaxed = h.relaxed
	var n := 0
	for b in h.bigs:
		if b and not b.dead: n += 1
	if n > _bigs:
		for s in _men:
			if s.st != St.DEAD: s.wow_t = 2.0; s.nap = 0.0
	_bigs = n

func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0

## True where a soldier cannot stand. Gates open for friends.
func blocked(x: float, z: float) -> bool:
	var uid := Game.horde.nav.block[FlowField.cell_of(x, z)]
	if uid <= 0: return false
	var b: Building = Game.build.buildings.get(uid) if Game.build else null
	return b == null or b.data.kind != "gate"

func _free_spot(p: Vector3) -> Vector3:
	if not blocked(p.x, p.z): return p
	for r: float in [2.0, 4.0, 6.0, 9.0, 12.0]:
		for k in 10:
			var a := TAU * k / 10.0; var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			if not blocked(q.x, q.z): return q
	return p

# ---------------------------------------------------------------- one soldier

func _think(q: Squad, s: Soldier, h: HordeManager) -> void:
	s.post = _slot_pos(q, s.slot); s.hurt_t += 0.2
	# Elites come with the Siren off too, and whoever woke up is fair game.
	if h.relaxed and h.stirred == 0: _rest(q, s); return
	s.calm_t = 0.0; s.nap = 0.0
	if s.hurt_t > 6.0: s.heal(1.2)
	# Badly hurt: walk to a medic tent and stay until nearly whole.
	if s.st == St.HEAL or s.hp < s.max_hp * 0.35:
		var tent := _tent(s.pos)
		if tent and s.hp < s.max_hp * 0.92:
			s.st = St.HEAL
			var side := (s.pos - tent.global_position); side.y = 0.0
			s.dest = tent.global_position + side.normalized() * 4.2
		else: s.st = St.HOLD
	var t := h.find_target(s.pos, s.reach + (12.0 if s.reach < 12.0 else 6.0), 0.0, s.mode)
	s.target = t
	if t == HordeManager.NONE:
		if s.st != St.HEAL: s.st = St.HOLD; _patrol(s)
	elif s.st != St.HEAL:
		s.st = St.FIGHT
		var p := h.pos_of(t); var to := p - s.pos; to.y = 0.0; var d := to.length(); var n := to / maxf(d, 0.01)
		if d > s.reach * 0.92: s.dest = p - n * s.reach * 0.75
		elif d < s.kite: s.dest = s.pos - n * 3.0
		elif s.kind == "breacher" and d > 4.0: s.dest = p - n * 3.0
		else: s.dest = s.pos
		var off := s.dest - s.post; off.y = 0.0
		if off.length() > LEASH - 2.0: s.dest = s.post + off.normalized() * (LEASH - 2.0)
		# Holding a line: shoot from it, do not run out into the horde.
		var ahead := (s.dest - s.post).dot(q.out) - float(PUSH[s.kind])
		if ahead > 0.0 and not q.flagged and Terrain.canyon(): s.dest -= q.out * ahead
	s.hurry = 1.0
	if q.fall_t > 0.0 and s.st != St.HEAL and (s.pos - s.post).dot(q.out) > 3.0: s.dest = s.post; s.hurry = 1.4
	s.dest = _safe(s.dest)
	if s.wow_t > 0.0: s.mood(Soldier.Mood.SURPRISED); s.emote("emote_surprised")
	else:
		s.mood(Soldier.Mood.HAPPY if s.cheer_t > 0.0 else (Soldier.Mood.ANGRY if s.st == St.FIGHT else Soldier.Mood.CALM)); s.emote("")
	# Personal space.
	var push := Vector3.ZERO
	for o in _men:
		if o == s: continue
		var dx := s.pos.x - o.pos.x; var dz := s.pos.z - o.pos.z; var d2 := dx * dx + dz * dz
		if d2 < 2.0: var k := (1.42 - sqrt(d2)) / (sqrt(d2) + 0.05); push.x += dx * k; push.z += dz * k
	s.push = push * 2.2

func _patrol(s: Soldier) -> void:
	s.idle -= 0.2
	if s.idle > 0.0: return
	s.idle = randf_range(2.5, 6.0)
	var a := randf() * TAU; var r := randf_range(0.0, 5.0)
	var p := s.post + Vector3(cos(a) * r, 0, sin(a) * r)
	s.dest = s.post if blocked(p.x, p.z) else p

## Relax Mode: stroll home, then nod off on the lawn.
func _rest(q: Squad, s: Soldier) -> void:
	s.target = -1; s.st = St.HOLD; s.push = Vector3.ZERO; s.heal(4.0); s.calm_t += 0.2
	var home := q.b.global_position + q.out * (q.b.data.size.length() * 0.5 + 2.0)
	var i := s.slot; var side := Vector3(-q.out.z, 0, q.out.x)
	s.dest = _free_spot(home + side * ((i % 4) - 1.5) * 1.9 + q.out * (i / 4) * 2.0)
	var there := Vector2(s.dest.x - s.pos.x, s.dest.z - s.pos.z).length() < 1.2
	if there and s.calm_t > 5.0 + s.phase and s.cheer_t <= 0.0: s.nap = minf(1.0, s.nap + 0.12)
	s.mood(Soldier.Mood.HAPPY if s.cheer_t > 0.0 else (Soldier.Mood.SLEEPY if s.nap > 0.3 else Soldier.Mood.CALM))
	s.emote("emote_sleepy" if s.nap > 0.6 else "")

func _tent(p: Vector3) -> Building:
	var best: Building = null; var bd := 70.0 * 70.0
	for b in _tents:
		if not is_instance_valid(b): continue
		var d := b.global_position.distance_squared_to(p)
		if d < bd: bd = d; best = b
	return best

func _move(q: Squad, s: Soldier, h: HordeManager, dt: float) -> void:
	if s.leap >= 0.0:
		s.leap += dt / 0.65
		var u := minf(s.leap, 1.0); s.pos = s.leap_a.lerp(s.leap_b, u)
		s.pos.y = _ground(s.pos) + sin(u * PI) * s.leap_h
		s.vel = Vector3.ZERO
		if s.leap >= 1.0: s.leap = -1.0; s.stuck = 0.0; s.pos.y = _ground(s.pos)
		return
	var dx := s.dest.x - s.pos.x; var dz := s.dest.z - s.pos.z; var d := sqrt(dx * dx + dz * dz)
	var wx := 0.0; var wz := 0.0
	if d > 0.35 and s.nap <= 0.0:
		var sp := s.speed * s.hurry * (0.45 if s.st == St.HOLD and d < 7.0 else 1.0) * minf(1.0, d * 1.4)
		wx = dx / d * sp; wz = dz / d * sp
		s.side_t -= dt
		if s.side_t > 0.0:
			# Follow the wall for a moment before trying the straight line again.
			var ox := wx; wx = -wz * s.side + ox * 0.25; wz = ox * s.side + wz * 0.25
	wx += s.push.x; wz += s.push.z
	var k := minf(1.0, dt * 9.0)
	s.vel.x += (wx - s.vel.x) * k; s.vel.z += (wz - s.vel.z) * k
	var nx := s.pos.x + s.vel.x * dt; var nz := s.pos.z + s.vel.z * dt
	if nz < Terrain.FRONT_MAX + 6.0 and nz < s.pos.z and nz < _tower_z(nx): nz = s.pos.z; s.vel.z = 0.0
	if absf(s.vel.x) + absf(s.vel.z) > 0.02:
		if blocked(nx, nz) and not blocked(s.pos.x, s.pos.z):
			if not blocked(nx, s.pos.z): nz = s.pos.z; s.vel.z = 0.0
			elif not blocked(s.pos.x, nz): nx = s.pos.x; s.vel.x = 0.0
			else: nx = s.pos.x; nz = s.pos.z; s.vel = Vector3.ZERO
			if s.side_t <= 0.0:
				s.side = 1.0 if randf() < 0.5 else -1.0; s.side_t = 0.9
			s.stuck += dt * 1.5
		s.pos.x = nx; s.pos.z = nz
	s.stuck = maxf(0.0, s.stuck - dt * 0.12) if d > 2.0 else 0.0
	# No way round: vault it. Cheaper than a path search and much funnier.
	if s.stuck > 0.9: _vault(s, dx / maxf(d, 0.01), dz / maxf(d, 0.01), d)
	s.pos.y = lerpf(s.pos.y, _ground(s.pos), minf(1.0, dt * 14.0))
	var face := s.yaw
	if s.target != -1 and h.alive(s.target):
		var p := h.pos_of(s.target); face = atan2(s.pos.x - p.x, s.pos.z - p.z)
	elif s.vel.x * s.vel.x + s.vel.z * s.vel.z > 0.3: face = atan2(-s.vel.x, -s.vel.z)
	elif not h.relaxed: face = atan2(-q.out.x, -q.out.z)
	s.yaw += wrapf(face - s.yaw, -PI, PI) * minf(1.0, dt * 10.0)

func _vault(s: Soldier, nx: float, nz: float, d: float) -> void:
	s.stuck = 0.0
	var seen := false
	for k in range(1, 10):
		var r := k * 1.5
		if r > d + 2.0: return
		var x := s.pos.x + nx * r; var z := s.pos.z + nz * r
		if z < s.pos.z and z < _tower_z(x): return
		if blocked(x, z): seen = true
		elif seen: s.leap_h = 3.4; s.leap_a = s.pos; s.leap_b = Vector3(x, 0, z); s.leap = 0.0; return

func _sfx(id: StringName, p: Vector3) -> void:
	if _t - _heard.get(id, -9.0) < 0.07: return
	_heard[id] = _t; Audio.play_at(id, p, -3.0, Audio.dice.randf_range(0.93, 1.08))

func _shoot(q: Squad, s: Soldier, h: HordeManager, dt: float) -> void:
	s.cd -= dt
	if s.cd > 0.0: return
	if s.target == -1 or s.leap >= 0.0 or not h.alive(s.target): s.cd = 0.0; return
	var p := h.pos_of(s.target); var dx := p.x - s.pos.x; var dz := p.z - s.pos.z; var d2 := dx * dx + dz * dz
	var out := s.reach + (h.big(s.target).radius if s.target <= -2 else 0.0)
	if d2 > out * out or absf(wrapf(atan2(-dx, -dz) - s.yaw, -PI, PI)) > 0.35: s.cd = 0.0; return
	s.cd = maxf(s.cd + 1.0 / (s.rate * q.boost), 0.0); s.kick = 1.0
	var m := s.gun_pos() if s.near else s.pos + Vector3.UP
	var dir := (p - m).normalized(); var fx := Game.fx
	match s.kind:
		"breacher":
			for i in h.in_cone(s.pos, dir, s.reach, 26.0):
				h.damage(i, s.punch(), 0, HordeManager.Src.UNIT)
				if i >= 0:
					var ex := h.px[i] - s.pos.x; var ez := h.pz[i] - s.pos.z; var l := sqrt(ex * ex + ez * ez) + 0.1
					h.push(i, ex / l * 8.0, ez / l * 8.0)
			if fx:
				fx.muzzle(m, dir, 1.6)
				for k in 4: fx.tracer(m, m + dir.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * s.reach * randf_range(0.6, 1.0))
			_sfx(&"fire_pump", s.pos)
		"rocketeer":
			var flight := clampf(sqrt(d2) / 45.0, 0.25, 0.8)
			var at := p + h.vel_of(s.target) * flight; at.z = maxf(at.z, h.veil_z + 1.0); at.y = _ground(at)
			rockets.launch(m, at, flight, 1.2, TurretShells.Kind.ROCKET, 3.5, s.punch(), HordeManager.Src.UNIT, 0, 5.0, q.level)
			if fx: fx.muzzle(m, dir, 1.4 + 0.3 * q.level)
			_sfx(&"fire_rocketpod", s.pos)
		_:
			h.damage(s.target, s.punch(), 0, HordeManager.Src.UNIT)
			if Game.turrets:
				# Same pools as the turrets, so a full garrison never eats into the players' own effects.
				var art := Game.turrets.art; var ice := Color(0.75, 0.9, 1.0)
				art.tracer(m, p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), 0), ice, 0.03 + 0.016 * q.level)
				if s.near: art.muzzle(m, dir, 0.6 + 0.2 * q.level, ice)
			_sfx(&"fire_carbine", s.pos)
