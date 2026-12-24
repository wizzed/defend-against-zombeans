class_name CanyonWall extends Node3D
## The canyon's walls: three stacked rows of stone blocks and a broken crown, one closed ribbon around the map, so nothing
## can float. Also what lives on them: plants, falls, watch posts, bridges, guardians, and the forest on the plateau.
## Canyon map only. Looks come from the seed; only the two lower rows collide.
const TIERS: Array[Vector2] = [Vector2(0.34, 0.7), Vector2(0.68, 4.2), Vector2(1.0, 7.8), Vector2(1.2, 12.6)]  # height share, metres behind the foot
const CORNER := 3.0
const LEDGE := 7.5
## Places with a shape of their own: x side, z, half width, how far the rock steps back.
## All of them as in the small canyon; a longer one draws them out and adds MORE.
const FALLS: Array = [[-1, 14.0, false], [1, -46.0, false], [-1, -80.0, false], [1, -138.0, true], [-1, -166.0, true]]
const NICHES: Array = [[-1, -44.0], [1, -107.0]]
const POSTS: Array = [[1, -26.0, 1], [-1, -28.0, 1], [1, -70.0, 1], [-1, -104.0, 1]]
## Spans tell you how far you have pushed: [model, z, deck height over the canyon floor].
const SPANS: Array = [["span_rail", -90.0, 15.5], ["span_bones", -122.0, 13.0]]
## Falls, watch posts and spans that only a longer canyon has room for, by size, where they stand there.
const MORE: Array[Array] = [[[], [], []], [[[1, -128.0, false]], [[-1, -78.0, 1]], []], [[[-1, -108.0, false], [1, -172.0, false]], [[-1, -92.0, 1], [1, -194.0, 1]], [["span_rail", -106.0, 15.5]]]]
var falls: Array = []
var niches: Array = []
var posts: Array = []
var spans: Array = []
static func _placed(list: Array, more: Array) -> Array:
	var out := []
	for q: Array in list: var o := q.duplicate(); o[1] = -Land.north(-float(q[1])); out.append(o)
	return out + more

var terrain: Terrain
## {node: Node3D, z: float, x: float}: their `Glow` lights once the land before them is ours (see VillageLife).
var guardians: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _p := PackedVector2Array()
var _n := PackedVector2Array()
var _west := 0
var _rows: Array[Array] = []
var _spans: Array[Dictionary] = []
var _check := 0.0

func build(t: Terrain, seed_value: int) -> void:
	terrain = t; _rng.seed = seed_value * 53 + 17; var extra := MORE[Land.step()]
	falls = _placed(FALLS, extra[0]); niches = _placed(NICHES, []); posts = _placed(POSTS, extra[1]); spans = _placed(SPANS, extra[2])
	_trace(); _lay_blocks(); LoadingScreen.beat("wall"); _mesh(); LoadingScreen.beat("wall mesh"); _dress(); _falls(); LoadingScreen.beat("falls"); _landmarks(); _plateau(); LoadingScreen.beat("plateau"); _smoulder()

# ---------------------------------------------------------------- the line of the cliff

## The foot of the wall every half metre, walked east side north, across, down the west side, and back.
func _trace() -> void:
	var w := Terrain.HALF_W; var n := Terrain.TOP; var s := Terrain.BACK; var c := CORNER
	var leg := func(a: Vector2, b: Vector2, out: Vector2) -> void:
		var steps := int(a.distance_to(b) * 2.0)
		for k in steps: _p.append(a.lerp(b, float(k) / steps)); _n.append(out)
	var bend := func(at: Vector2, a0: float) -> void:
		for k in 10: var o := Vector2.from_angle(a0 - k * PI / 20.0); _p.append(at + o * c); _n.append(o)
	# The sides follow Land: a point every half metre of the way north, whatever the cliff does sideways.
	var side := func(line: PackedFloat32Array, from: float, to: float, way: float) -> void:
		var steps := int(absf(to - from) * 2.0)
		for k in steps:
			var z := lerpf(from, to, float(k) / steps); _p.append(Vector2(Land.at(line, z), z)); _n.append(Vector2(way, Land.lean(line, z)).normalized())
	side.call(Land.east, s - c, n + c, 1.0); bend.call(Vector2(w - c, n + c), 0.0)
	leg.call(Vector2(w - c, n), Vector2(-w + c, n), Vector2(0, -1)); bend.call(Vector2(-w + c, n + c), -PI * 0.5)
	_west = _p.size()
	side.call(Land.west, n + c, s - c, -1.0); w = 50.0; bend.call(Vector2(-w + c, s - c), PI)
	leg.call(Vector2(-w + c, s), Vector2(w - c, s), Vector2(0, 1)); bend.call(Vector2(w - c, s - c), PI * 0.5)
func _at(side: int, z: float) -> float: return (Terrain.BACK - CORNER - z) * 2.0 if side > 0 else _west + (z - Terrain.TOP - CORNER) * 2.0
func _pos(s: float, out: float, y: float) -> Vector3:
	var i := posmod(int(s), _p.size()); var v := _p[i] + _n[i] * out
	return Vector3(v.x, y, v.y)
func _yaw(s: float) -> float: var o := _n[posmod(int(s), _n.size())]; return atan2(o.x, o.y)
func _foot(s: float) -> float: var p := _p[posmod(int(s), _p.size())]; return terrain.height_at(p.x, p.y)

## Each row is cut into blocks of its own, so the joints never line up.
func _lay_blocks() -> void:
	var fixed: Array[Dictionary] = []
	for f: Array in falls: var s := _at(f[0], f[1]); fixed.append({"a": s - 9.0, "b": s + 9.0, "push": 1.6, "kind": "fall"})
	for f: Array in niches: var s := _at(f[0], f[1]); fixed.append({"a": s - 15.0, "b": s + 15.0, "push": 5.4, "kind": "niche"})
	fixed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.a < b.a)
	var total := float(_p.size())
	for t in TIERS.size():
		var row: Array[Dictionary] = []; var at := 0.0; var next := 0
		while at < total - 0.5:
			var stop: float = fixed[next].a if next < fixed.size() else total; var b := {}
			if at >= stop - 0.5:
				b = {"a": at, "b": fixed[next].b, "push": fixed[next].push, "kind": fixed[next].kind}; next += 1
			else:
				var w := _rng.randf_range(11.0, 25.0)
				if stop - at < w * 1.6: w = stop - at
				b = {"a": at, "b": at + w, "push": _rng.randf_range(-0.3, 1.5), "kind": ""}
			at = b.b; _size(b, t); row.append(b)
		_rows.append(row)

func _size(b: Dictionary, t: int) -> void:
	var mid: float = (b.a + b.b) * 0.5; var foot := _foot(mid); var rise := 0.0
	for s: float in [b.a + 1.0, mid, b.b - 1.0]:
		for o: float in [13.0, 17.0]: var q := _pos(s, o, 0); rise = maxf(rise, terrain.height_at(q.x, q.z) - foot)
	var share := TIERS[t].x
	if b.kind == "": share *= _rng.randf_range(0.90, 1.12)
	# The crown is broken: some blocks tower, some are barely there.
	if t == 3: share = 1.06 if b.kind != "" else [1.05, 1.12, 1.30, 1.48][_rng.randi() % (4 if _p[posmod(int(mid), _p.size())].y < Terrain.BACK - 4.0 else 2)]  # Low at the back, where the overhead camera hangs.
	b.mid = mid; b.out = TIERS[t].y + float(b.push) * (1.0 if t < 3 else 0.6); b.top = foot + rise * share + (0.6 if t >= 2 else 0.0)
	b.low = foot + rise * (TIERS[t - 1].x if t > 0 else 0.0) * 0.75 - 4.0; b.t = t; b.tone = _rng.randf()

## The block of a row at this spot.
func block(side: int, z: float, tier: int) -> Dictionary:
	var s := _at(side, z)
	for b: Dictionary in _rows[tier]: if s >= b.a and s < b.b: return b
	return _rows[tier][0]
## Standing place on a ledge near (side, z), facing into the canyon. lean pushes it out over the edge.
func ledge(side: int, z: float, tier: int, lean := 0.0) -> Transform3D:
	var b := block(side, z, tier); var s := clampf(_at(side, z), b.a + 5.0, maxf(b.a + 5.0, b.b - 5.0))
	return Transform3D(Basis(Vector3.UP, _yaw(s)), _pos(s, float(b.out) + 3.4 - lean, float(b.top) + 0.15))

# ---------------------------------------------------------------- stone

static func _ramp(stops: Array, d: float) -> Color:
	var n := Land.drawn(d)
	for i in range(1, stops.size()):
		if n < stops[i][0]: return (stops[i - 1][1] as Color).lerp(stops[i][1], clampf((n - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]), 0.0, 1.0))
	return stops[-1][1]
## Warm sandstone at home, grey in the pines, rust in the scrap yard, burnt purple on the hill.
static func rock(n: float) -> Color: return _ramp([[-60.0, Color("d0aa84")], [40.0, Color("c79f7b")], [66.0, Color("a39a8c")], [86.0, Color("99908a")], [100.0, Color("b06f4c")], [118.0, Color("8c5344")], [138.0, Color("503a4c")], [170.0, Color("35253c")]], n)
static func moss(n: float) -> Color: return _ramp([[-60.0, Color("8abb52")], [50.0, Color("7fae4c")], [72.0, Color("5b8f49")], [92.0, Color("7f8a4a")], [108.0, Color("a07a4c")], [130.0, Color("5d4b55")], [170.0, Color("43343f")]], n)

func _mesh() -> void:
	var PARTS := 14 + 4 * Land.step()
	var v: Array[PackedVector3Array] = []; var n: Array[PackedVector3Array] = []; var c: Array[PackedColorArray] = []
	for k in PARTS: v.append(PackedVector3Array()); n.append(PackedVector3Array()); c.append(PackedColorArray())
	var solid := PackedVector3Array(); var total := float(_p.size())
	const RISE: Array[float] = [0.0, 0.42, 0.66, 0.84, 0.95, 1.0]; const BACK: Array[float] = [0.0, 0.35, 0.45, 0.75, 0.95, 1.7]
	for row: Array in _rows:
		var cols: Array[Dictionary] = []
		for b: Dictionary in row:
			var w: float = b.b - b.a; var inner := maxi(2, ceili((w - 4.0) / 8.0) + 1)
			# Corners are cut back, so every joint reads as a crack.
			cols.append({"s": b.a, "in": 1.5, "b": b})
			for k in inner: cols.append({"s": lerpf(b.a + 2.2, b.b - 2.2, float(k) / (inner - 1)), "in": _rng.randf_range(-0.35, 0.35), "b": b})
			cols.append({"s": b.b, "in": 1.5, "b": b})
		cols.append(cols[0].merged({"s": cols[0].s + total}, true))
		var pts: Array[PackedVector3Array] = []
		for q in cols:
			var b: Dictionary = q.b; var line := PackedVector3Array(); var h: float = b.top - b.low
			for k in 6: line.append(_pos(q.s, b.out + q["in"] + BACK[k], b.low + h * RISE[k]))
			line.append(_pos(q.s, b.out + LEDGE + (3.0 if b.t == 3 else 0.0), b.top + (0.25 if b.t < 2 else -2.5 if b.t == 3 else -0.4)))
			pts.append(line)
		for i in cols.size() - 1:
			var b: Dictionary = cols[i].b; var part := mini(PARTS - 1, int(float(cols[i].s) / total * PARTS))
			for k in 6:
				var a := pts[i][k]; var d := pts[i + 1][k]; var e := pts[i + 1][k + 1]; var f := pts[i][k + 1]
				var north := -(a.z + e.z) * 0.5; var base := rock(north); var col: Color
				if k >= 4: col = moss(north).lerp(base, 0.55 if k == 4 else 0.0)
				else:
					# Strata follow height across blocks, like real beds.
					var bed := sin((a.y + f.y) * 0.62 + sin(north * 0.05) * 1.4)
					col = base.lerp(Color("6e4f48") if bed < -0.25 else Color("f0dcb8"), 0.30 if bed < -0.25 else 0.22 if bed > 0.45 else 0.0)
					col = col.darkened([0.42, 0.18, 0.08, 0.0][k])
				col = col.lightened(0.05 * float(b.tone)).srgb_to_linear(); col.a = 1.0
				for tri: Array in [[a, d, e], [a, e, f]]:
					var nn: Vector3 = ((tri[2] as Vector3) - tri[0]).cross(tri[1] - tri[0])
					if nn.length_squared() < 1e-6: continue
					nn = nn.normalized()
					for q: Vector3 in tri: v[part].append(q); n[part].append(nn); c[part].append(col)
					if b.t < 2: solid.append_array(PackedVector3Array(tri))
	for k in PARTS:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v[k]; arr[Mesh.ARRAY_NORMAL] = n[k]; arr[Mesh.ARRAY_COLOR] = c[k]
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = PropLib.material("M_vcol"); add_child(mi)
	var body := StaticBody3D.new(); body.name = "Cliffs"; body.collision_layer = 1; body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new(); shape.set_faces(solid); var cs := CollisionShape3D.new(); cs.shape = shape; body.add_child(cs); add_child(body)

# ---------------------------------------------------------------- on the ledges

## Draws a list of transforms per model as MultiMeshes, split so the camera can cull them.
func _scatter(spots: Dictionary, shadow := true) -> void:
	for id: String in spots:
		var parts := {}
		for t: Transform3D in spots[id]:
			var key := Vector2i(signi(int(t.origin.x)), int(floorf(t.origin.z / 90.0)))
			if not parts.has(key): parts[key] = []
			parts[key].append(t)
		for key: Vector2i in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = PropLib.mesh(id); mm.instance_count = parts[key].size()
			for i in mm.instance_count: mm.set_instance_transform(i, parts[key][i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static func _add(spots: Dictionary, id: String, t: Transform3D) -> void:
	if not spots.has(id): spots[id] = []
	spots[id].append(t)

func _dress() -> void:
	var spots := {}
	for row: Array in _rows:
		for b: Dictionary in row:
			if b.kind != "": continue
			var north := Land.drawn(-_pos(b.mid, 0, 0).z); var w: float = (b.b - b.a) * 0.5
			if b.t < 3 and _rng.randf() < (0.62 if north < 94.0 else 0.0 if north < 112.0 else 0.5):
				var s: float = b.mid + _rng.randf_range(-0.3, 0.3) * w; var k := _rng.randf_range(0.8, 1.25)
				_add(spots, "vine" if north < 94.0 else "vine_dead", Transform3D(Basis(Vector3.UP, _yaw(s)).scaled(Vector3(clampf(w / 6.0, 0.7, 1.5), k, 1.0)), _pos(s, b.out + 0.9, b.top - 0.1)))
			for k in _rng.randi_range(0, 3 if b.t < 3 else 2):
				var s := _rng.randf_range(b.a + 2.0, b.b - 2.0); var at := _pos(s, b.out + _rng.randf_range(2.1, 3.2), b.top - 0.05); var id: String; var size := _rng.randf_range(0.8, 1.25)
				if north < 60.0: id = ["bush_a", "bush_b", "far_round", "far_round", "far_pine"][_rng.randi() % 5]
				elif north < 94.0: id = ["far_pine", "far_pine", "bush_b", "far_pine"][_rng.randi() % 4]
				elif north < 116.0: id = ["far_dead", "rock_b", "bush_b", "far_dead"][_rng.randi() % 4]
				else: id = ["far_dead", "crater_spike", "far_dead"][_rng.randi() % 3]
				if id.begins_with("far"): size *= 0.72
				_add(spots, id, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), at))
	# Fallen stones soften the line where wall meets floor.
	for k in roundi(150 * (1.0 + Land.longer / 242.0)):
		var s := _rng.randf() * _p.size(); var at := _pos(s, _rng.randf_range(-0.6, 0.8), 0.0); at.y = terrain.height_at(at.x, at.z) - 0.15
		_add(spots, ["rock_a", "rock_b"][_rng.randi() % 2] if Land.drawn(-at.z) < 100.0 else "rock_d", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.5, 0.95)), at))
	for q: Array in posts: _add(spots, "watchpost", ledge(q[0], q[1], q[2], 1.6))
	_scatter(spots)

# ---------------------------------------------------------------- falls

func _falls() -> void:
	for f: Array in falls:
		var s := _at(f[0], f[1]); var hot: bool = f[2]; var line: Array[Vector2] = []; var feet: Array[Vector3] = []
		for t in [2, 1, 0]:
			var b := block(f[0], f[1], t); var down: float = float(block(f[0], f[1], t - 1).top) + 0.35 if t > 0 else _foot(s) + 0.1
			if t == 2: line.append(Vector2(b.out + 7.5, b.top + 0.5))
			line.append_array([Vector2(b.out + 1.5, b.top + 0.4), Vector2(b.out + 0.1, b.top - 0.1), Vector2(b.out - 0.55, b.top - 1.3), Vector2(b.out - 0.8, down)])
			feet.append(_pos(s, b.out - 1.0, down))
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var run := 0.0; var prev: Array[Vector3] = []; const COLS := 6
		for i in line.size():
			if i > 0: run += line[i].distance_to(line[i - 1])
			var now: Array[Vector3] = []; var half := lerpf(3.0, 4.6, float(i) / line.size())
			for k in COLS + 1: now.append(_pos(s + lerpf(-half, half, float(k) / COLS), line[i].x, line[i].y))
			if i > 0:
				var r0 := run - line[i].distance_to(line[i - 1]); var up := Vector3.UP if line[i].y > line[i - 1].y - 0.8 else -Vector3(_n[int(s)].x, 0, _n[int(s)].y)
				for k in COLS:
					var u0 := float(k) / COLS; var u1 := float(k + 1) / COLS
					for q: Array in [[prev[k], u0, r0], [prev[k + 1], u1, r0], [now[k + 1], u1, run], [prev[k], u0, r0], [now[k + 1], u1, run], [now[k], u0, run]]:
						st.set_normal(up); st.set_uv(Vector2(q[1], q[2])); st.add_vertex(q[0])
			prev = now
		# A fan of water spreads over the canyon floor, following the ground.
		var c := _p[int(s)] - _n[int(s)] * 1.0; const FAN := 18
		for k in FAN:
			var a := k * TAU / FAN; var b := (k + 1) * TAU / FAN
			for q: Vector2 in [Vector2(0, 0), Vector2(a, 1), Vector2(b, 1)]:
				var r := (4.4 + sin(q.x * 3.0) * 0.7) * q.y; var x := c.x + cos(q.x) * r; var z := c.y + sin(q.x) * r * 1.3
				st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 200.0 + q.y * 5.0)); st.add_vertex(Vector3(x, terrain.height_at(x, z) + 0.1, z))
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = PropLib.falls(hot); add_child(mi)
		for k in feet.size(): _mist(feet[k], 1.4 + k * 0.5, hot)

func _mist(at: Vector3, r: float, hot: bool) -> void:
	var p := _particles(14, 1.8, Vector3(1.6, 0.2, 1.6), Color(1.0, 0.42, 0.12, 0.20) if hot else Color(0.95, 1.0, 1.0, 0.34), r, Vector3(0, 0.9, 0), 0.5)
	p.position = at; add_child(p)

# ---------------------------------------------------------------- landmarks

func _landmarks() -> void:
	for q: Array in spans:
		var n := ModelLib.make("props/" + q[0]); n.position = Vector3((Land.at(Land.west, q[1]) + Land.at(Land.east, q[1])) * 0.5, terrain.height_at(0, q[1]) + q[2], q[1]); n.scale.x = (Land.at(Land.east, q[1]) - Land.at(Land.west, q[1])) / 100.0; add_child(n); _spans.append({"node": n, "z": q[1]})
	for q: Array in niches:
		var s := _at(q[0], q[1]); var g := ModelLib.make("props/guardian"); g.position = _pos(s, 3.9, _foot(s) + 0.5); g.rotation.y = _yaw(s); add_child(g)
		var glow := g.find_child("Glow", true, false) as Node3D
		if glow: glow.hide()
		guardians.append({"node": g, "glow": glow, "x": g.position.x * 0.8, "z": float(q[1])})

## The Colossus is taller than the bridges. It does not duck.
func _process(dt: float) -> void:
	_check -= dt
	if _check > 0.0 or Game.horde == null: return
	_check = 0.2
	for b in Game.horde.bigs:
		if b == null or not is_instance_valid(b) or b.height < 16.0: continue
		for q in _spans:
			if (q.node as Node3D).visible and absf(b.global_position.z - float(q.z)) < b.radius + 3.0:
				(q.node as Node3D).hide()
				if Game.fx:
					for k in 5: Game.fx.explosion((q.node as Node3D).position + Vector3((k - 2) * 16.0, -1.0, 0), 4.0, &"fire")
					Game.fx.shake(0.6, b.global_position)

# ---------------------------------------------------------------- above and behind

## The plateau is wooded, thinning to dead trunks and black spires toward the gate.
func _plateau() -> void:
	var spots := {}; var clump := FastNoiseLite.new(); clump.seed = terrain.seed_value + 21; clump.frequency = 0.02; clump.fractal_octaves = 2
	for k in roundi(5200 * (1.0 + Land.longer / 424.0)):
		var x := _rng.randf_range(-190.0, 190.0); var z := _rng.randf_range(-254.0 - Land.longer, 170.0); var e := Terrain.rim(x, z); var north := Land.drawn(-z)
		if e < 19.0 or _rng.randf() > 1.12 - e / 150.0 or clump.get_noise_2d(x, z) + 0.22 < _rng.randf_range(-0.05, 0.22) + smoothstep(90.0, 130.0, north) * 0.24: continue
		var id := "far_round" if _rng.randf() < 0.7 - north / 90.0 else "far_pine"
		if _rng.randf() < smoothstep(88.0, 122.0, north): id = "far_dead"
		_add(spots, id, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 1.9)), Vector3(x, terrain.height_at(x, z), z)))
	for k in 90:
		var x := _rng.randf_range(-150.0, 150.0); var z := _rng.randf_range(-252.0 - Land.longer, 110.0); var e := Terrain.rim(x, z); var near := Land.drawn(-z) < 109.0
		if e < 22.0 or (near and k % 3 > 0): continue
		_add(spots, "spire_a" if near else "spire_b", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7)), Vector3(x, terrain.height_at(x, z), z)))
	_scatter(spots, false)

## Smoke behind the gates, embers and falling ash over the hill.
func _smoulder() -> void:
	for x: float in [-58.0, 6.0, 64.0]:
		var p := _particles(46, 17.0, Vector3(9, 2, 5), Color(0.15, 0.09, 0.15, 0.42), 34.0, Vector3(1.3, 4.6, 0.6), 0.5); var z := Terrain.TOP - 22.0; p.position = Vector3(x, terrain.height_at(x, z) + 3.0, z); add_child(p)
	var ash := _particles(260, 9.0, Vector3(Terrain.HALF_W - 2.0, 9, 38), Color(0.62, 0.55, 0.58, 0.85), 0.16, Vector3(0.5, -0.9, 0.5), 0.5); ash.position = Vector3(0, 15.0, Terrain.DREAD + 4.0); add_child(ash)
	var hot := _particles(200, 6.0, Vector3(Terrain.HALF_W - 3.0, 2, 36), Color(4.0, 1.1, 0.25, 1.0), 0.15, Vector3(0.7, 1.7, 0.5), 0.8); hot.position = Vector3(0, 8.5, Terrain.DREAD + 2.0); add_child(hot)

func _particles(amount: int, life: float, box: Vector3, col: Color, size: float, drift: Vector3, turb: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = amount; p.lifetime = life; p.preprocess = life; p.fixed_fps = 0
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = box
	pm.direction = drift.normalized(); pm.spread = 14.0; pm.initial_velocity_min = drift.length() * 0.7; pm.initial_velocity_max = drift.length() * 1.3; pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = turb > 0.6; pm.scale_min = 0.6; pm.scale_max = 1.4
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0, 0.18, 0.6, 1]); g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]); var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_ramp = gt
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.45)); grow.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = grow; pm.scale_curve = ct
	p.process_material = pm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_color = col
	var dot := GradientTexture2D.new(); dot.fill = GradientTexture2D.FILL_RADIAL; dot.fill_from = Vector2(0.5, 0.5); dot.fill_to = Vector2(1.0, 0.5); dot.width = 48; dot.height = 48
	var dg := Gradient.new(); dg.offsets = PackedFloat32Array([0.0, 0.5, 1.0]); dg.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)]); dot.gradient = dg; m.albedo_texture = dot
	var q := QuadMesh.new(); q.size = Vector2.ONE * size; q.material = m; p.draw_pass_1 = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-box - Vector3.ONE * (size + drift.length() * life), (box + Vector3.ONE * (size + drift.length() * life)) * 2.0)
	return p
