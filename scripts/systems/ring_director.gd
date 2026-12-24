class_name RingDirector extends WaveDirector
## The horde of the round valley: moving wave fronts on every side of the base, just outside the border.
## Volume, mix, surges, lures and Spitters are WaveDirector's; only where they appear differs.
## Fronts here are {a, da, w, r, t, life, ph, acc, lure}: a bearing and a radius instead of a lane.
const MIN_R := 45.0
static var MAX_R: float:
	get: return Land.valley - 7.0
## Nobody is born closer to the base than this: the far side of the meadow, so there is time to see them come.
const BORDER_GAP := 40.0
const BINS := 128
## How this map differs in numbers. Everything else is tuned on the canyon and shared.
## Every side at once: fewer come, but each one is tougher, because it has a longer edge to find a gap in.
## Shamblers stay as they are: one pistol headshot has to drop one.
const SUPPLY := 0.9
const TOUGH := 1.25
## Coins per kill. Here they die at the doorstep and every coin is picked up; in the canyon most lie far up the hill.
## By Siren level, so the first towers cost as many kills as they do there.
const PAY := [1.0, 1.0, 1.0, 1.0, 1.15, 0.95, 0.95]
var _min_r := PackedFloat32Array()
var _bin := 0
var _first := true

func _ready() -> void:
	super()
	_min_r.resize(BINS); _scan_border(BINS)
func _physics_process(dt: float) -> void:
	if Net.is_host() and Game.horde and Game.siren: _scan_border(4)
	super(dt)
func _open_night(v: float) -> void: super(v); _scan_border(BINS)

func share_of_map() -> float: return SUPPLY
func live_share() -> float: return 0.75
func _drift(f: Dictionary, dt: float) -> void:
	# A crater stays where it is. When the base comes near or somebody plugs it, they look for another.
	if f.has("src"):
		if not _open_source(f.src): f.life = 0.0
	else: f.a = wrapf(f.a + f.da * dt, -PI, PI)
func _lead_in(f: Dictionary) -> void:
	if not f.has("src"): f.r = _radius_at(f.a)
func _open_source(s: Vector4) -> bool: return border_gap(s.x, s.y) >= BORDER_GAP and not (Game.objectives and Game.objectives.shut(s.x, s.y))
## The crater or burrow for a front that wants to come from bearing a at about this radius. ZERO when none is left.
func _source(a: float, r: float) -> Vector4:
	var best := Vector4.ZERO; var low := INF
	for s in (Game.terrain.sources() if Game.terrain else [] as Array[Vector4]):
		if not _open_source(s): continue
		var far := absf(angle_difference(a, atan2(s.x, s.y))) * 70.0 + absf(Vector2(s.x, s.y).length() - r)
		for f in fronts: if f.has("src") and f.src == s: far += 90.0
		if far < low: low = far; best = s
	return best
func _line_up(f: Dictionary) -> Transform2D:
	if f.has("src"):
		# Shoulder to shoulder over the rim. A loud night boils over.
		var s: Vector4 = f.src; var k := clampf(s.z * (1.0 + _now / 260.0) / 13.0, 0.25, 1.1); var u := Vector2(s.x, s.y).normalized()
		return Transform2D(Vector2(u.y, -u.x) * k, u * k, Vector2(s.x, s.y) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * s.z * 0.3)
	var a: float = f.a + rng.randfn(0.0, 0.5) * f.w; var out := Vector2(sin(a), cos(a))
	return Transform2D(Vector2(cos(a), -sin(a)), out, out * maxf(f.r + rng.randf_range(-3, 5), _radius_at(a)))
func _ring_at(s: Vector2, _v: float) -> int: return Terrain.ring_of(s.x, s.y)

func _open_front(v: float, lure: int) -> void:
	var loud := clampf(v / 450.0, 0.0, 1.0)
	var a := _free_bearing()
	if lure >= 0: a = atan2(_lures[lure].pos.x, _lures[lure].pos.z)
	elif _first:
		# The very first zombie of a run walks in where the player is looking.
		_first = false
		if Game.player and Game.player.camera:
			var d := -Game.player.camera.global_basis.z
			if Vector2(d.x, d.z).length() > 0.2: a = atan2(d.x, d.z)
	var near := _radius_at(a)
	var far := clampf(minf(Game.siren.pull(), near + lerpf(6.0, 80.0, loud)), near, MAX_R - 4.0)
	var at := lerpf(near, far, pow(rng.randf(), 1.3)); var src := _source(a, at)
	if src != Vector4.ZERO: a = atan2(src.x, src.y); at = Vector2(src.x, src.y).length()
	fronts.append({"a": a, "da": rng.randf_range(-1, 1) * lerpf(0.008, 0.035, loud) * (0.2 if lure >= 0 else 1.0), "w": rng.randf_range(0.10, 0.20) + 0.16 * loud,
		"r": at, "t": 0.0, "life": rng.randf_range(18.0, 34.0), "ph": rng.randf() * TAU, "acc": 0.0, "lure": lure})
	if src != Vector4.ZERO: fronts[-1].src = src
	front_opened.emit(a, lure >= 0)

## Every burrow and crater that is open pours. Without any, a front every few metres of the way round.
func _all_open() -> int:
	var many := 0
	for s in (Game.terrain.sources() if Game.terrain else [] as Array[Vector4]):
		if not _open_source(s): continue
		many += 1
		if fronts.any(func(f: Dictionary) -> bool: return f.get("pin", false) and f.src == s): continue
		var a := atan2(s.x, s.y)
		fronts.append({"a": a, "da": 0.0, "w": 0.1, "r": Vector2(s.x, s.y).length(), "pin": true, "src": s, "t": 0.0, "life": INF, "ph": rng.randf() * TAU, "acc": 0.0, "lure": -1})
	return 0 if many > 0 else 14

func _free_bearing() -> float:
	var best := 0.0; var score := -INF
	for k in 10:
		var a := rng.randf_range(-PI, PI); var s := rng.randf() * 0.6
		var nearest := PI
		for f in fronts: nearest = minf(nearest, absf(angle_difference(a, f.a)))
		s += nearest
		var over := _radius_at(a) - Game.siren.pull()
		if over > 0.0: s -= 10.0 + over * 0.1
		if s > score: score = s; best = a
	return best

func _bubbles() -> Array[Dictionary]:
	var b: Array[Dictionary] = Game.build.bubbles() if Game.build else ([] as Array[Dictionary])
	if b.is_empty(): b = [{"center": Vector2.ZERO, "radius": Terrain.RINGS[0]}]
	return b

func border_gap(x: float, z: float) -> float:
	var g := INF
	for b in _bubbles(): g = minf(g, Vector2(x, z).distance_to(b.center) - b.radius)
	return g

func _scan_border(n: int) -> void:
	var bs := _bubbles()
	for k in n:
		_bin = (_bin + 1) % BINS
		var a := _bin * TAU / BINS; var d := Vector2(sin(a), cos(a)); var r := MIN_R
		for b in bs:
			# Ray against circle: far intersection of the bubble grown by the gap.
			var c: Vector2 = b.center; var along := c.dot(d); var off := c.length_squared() - along * along; var big: float = b.radius + BORDER_GAP + 0.5
			if off < big * big: r = maxf(r, along + sqrt(big * big - off))
		_min_r[_bin] = r

func _radius_at(a: float) -> float:
	var x := fposmod(a, TAU) / TAU * BINS; var i := int(x) % BINS
	return minf(maxf(_min_r[i], _min_r[(i + 1) % BINS]), MAX_R - 2.0)

func valid_spawn(x: float, z: float) -> bool:
	var r := sqrt(x * x + z * z)
	if r < MIN_R or r > MAX_R: return false
	var nav := Game.horde.nav; var c := FlowField.cell_of(x, z)
	for o: int in [0, 1, -1, FlowField.N, -FlowField.N]:
		if nav.block[c + o] != 0 or nav.haz_dps[c + o] > 0.0: return false
	if nav.version > 0 and nav.dist[c] >= FlowField.FAR: return false
	for p: Node3D in Game.players.values():
		if is_instance_valid(p) and Vector2(p.global_position.x - x, p.global_position.z - z).length() < PLAYER_GAP: return false
	# A border that covers the valley to its rim leaves the rim itself.
	return border_gap(x, z) >= BORDER_GAP or r > MAX_R - 6.0

func _settle(q: Vector2) -> Vector2:
	if q.length() < MIN_R: q = q.normalized() * (MIN_R + 0.5)
	if q.length() > MAX_R: q = q.normalized() * (MAX_R - 0.5)
	for k in 14:
		if valid_spawn(q.x, q.y): return q
		var r := q.length()
		if r + 5.0 < MAX_R and k % 4 != 3: q *= (r + 5.0) / r
		else: q = q.rotated(0.11)
	return Vector2.INF

func pick_site(want_r := 120.0) -> Vector3:
	var best := Vector2.INF
	for k in 24:
		# Straight up the north road, and only as far beside it as it takes to find room.
		var a := PI + (k + 1) / 2 * 0.06 * (1 if k % 2 == 0 else -1)
		var r := clampf(maxf(want_r, _radius_at(a) + 6.0), MIN_R, MAX_R - 6.0)
		best = _settle(Vector2(sin(a), cos(a)) * r)
		if best != Vector2.INF: break
	if best == Vector2.INF: best = Vector2(0, -want_r)
	return Vector3(best.x, Game.terrain.height_at(best.x, best.y) if Game.terrain else 0.0, best.y)
