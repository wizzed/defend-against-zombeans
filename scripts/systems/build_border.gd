class_name BuildBorder extends MeshInstance3D
## The glowing chalk line: the village rectangle, laid on the terrain. The north edge is the front line.
const SHADER := preload("res://assets/shaders/border.gdshader")
const STEP := 0.9
var sys: BuildSystem
var mat := ShaderMaterial.new()
var _energy := 0.4
var _heat := 0.0
var _wave := 0.0
var _t := 0.0

## Pickets along the edge of the land that is ours, so everybody sees where it ends. They stand in nobody's way.
var _fence: Array[MultiMeshInstance3D] = []
const PICKET := 2.45
func _pickets() -> void:
	if _fence.is_empty():
		for id: String in ["fence", "fence_broken"]:
			var mi := MultiMeshInstance3D.new(); mi.multimesh = MultiMesh.new(); mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D; mi.multimesh.mesh = PropLib.mesh(id)
			mi.visibility_range_end = 190.0; add_child(mi); _fence.append(mi)
	var rows: Array[Array] = [[], []]; var t := Game.terrain
	var put := func(x: float, z: float, yaw: float) -> void:
		# The road stays open, and a post here and there has seen better days.
		if t == null or t.path_dist(x, z) < 4.5 or not Terrain.inside(x, z, 0.8): return
		# Where a real one stands, this one has done its job.
		for w in sys.in_radius(Vector3(x, 0, z), 3.4): if BuildSystem.is_wall(w.data) and w.edge_distance(Vector3(x, 0, z)) < 1.3: return
		var worn := posmod(hash(Vector2i(roundi(x * 3.0), roundi(z * 3.0))), 100)
		rows[1 if worn < 18 else 0].append(Transform3D(Basis(Vector3.UP, yaw + (worn % 7 - 3) * 0.012), Vector3(x, t.height_at(x, z), z)))
	if Terrain.canyon():
		var z := sys.front() - 0.9; var e := Terrain.yard_at(z); var n := int((e.y - e.x) / PICKET)
		for k in n: put.call((k - (n - 1) * 0.5) * PICKET + (e.x + e.y) * 0.5, z, 0.0)
	else:
		var list := sys.bubbles()
		for i in list.size():
			var c: Vector2 = list[i].center; var r: float = list[i].radius + 0.9
			for span: Vector2 in open_arcs(list, i):
				var n := int((span.y - span.x) * r / PICKET)
				for k in n: var a := span.x + (k + 0.5) * (span.y - span.x) / n; put.call(c.x + cos(a) * r, c.y + sin(a) * r, PI * 0.5 - a)
	for k in 2:
		_fence[k].multimesh.instance_count = rows[k].size()
		for i in rows[k].size(): _fence[k].multimesh.set_instance_transform(i, rows[k][i])

## A wall came or went: the pickets beside it go or come back, once for a whole row.
var _due := false
func _wall_changed(b: Building) -> void:
	if _due or _fence.is_empty() or not BuildSystem.is_wall(b.data) or absf(sys.border_distance(b.position)) > 5.0: return
	_due = true; (func() -> void: _due = false; _pickets()).call_deferred()

func _ready() -> void:
	mat.shader = SHADER
	sys.built.connect(_wall_changed); sys.removed.connect(func(b: Building, _destroyed: bool) -> void: _wall_changed(b))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0

## Canyon: the circles the relays power, thin, only where they leave the village's own ground.
var _rings: MeshInstance3D
var _drawn := []
var _cut := 0.0
func circles() -> void:
	var list: Array[Dictionary] = []
	for r in sys.of_kind("relay"): list.append({"center": Vector2(r.position.x, r.position.z), "radius": BuildSystem.power_radius(r.data)})
	var north := sys.front()
	if list == _drawn and is_equal_approx(north, _cut): return
	_drawn = list; _cut = north
	if _rings == null: _rings = MeshInstance3D.new(); _rings.material_override = mat; _rings.cast_shadow = cast_shadow; _rings.extra_cull_margin = 4.0; add_child(_rings)
	var im := Strip.new(); var home := sys.home_line()
	for i in list.size():
		var c: Vector2 = list[i].center; var r: float = list[i].radius
		for span: Vector2 in open_arcs(list, i):
			var from := span.x
			while from < span.y - 0.01:
				var to := minf(from + 0.15, span.y); var q := c + Vector2.from_angle((from + to) * 0.5) * r
				if q.y < home and q.y > north and Terrain.inside(q.x, q.y, 0.5): im.arc(c, r, from, to, 0.35, 0.8)
				from = to
	_rings.mesh = im.commit()

func rebuild() -> void:
	_pickets()
	if not Terrain.canyon(): _rebuild_round(); return
	var y := sys.yard(); var im := Strip.new(); var front := y.position.y; var back := y.end.y; var e := Terrain.yard_at(front); var f := Terrain.yard_at(back)
	im.line(Vector2(e.x, front), Vector2(e.y, front), 0.7, 2.4); im.line(Vector2(f.y, back), Vector2(f.x, back), 0.3, 0.9)
	# Both sides follow the cliffs, straight as long as those are.
	var z := front
	while z < back - 0.01:
		var to := back if z >= -34.0 else minf(z + 8.0, -34.0); e = Terrain.yard_at(z); f = Terrain.yard_at(to)
		im.line(Vector2(e.y, z), Vector2(f.y, to), 0.3, 0.9); im.line(Vector2(f.x, to), Vector2(e.x, z), 0.3, 0.9); z = to
	mesh = im.commit()
	_wave = 1.0

func _rebuild_round() -> void:
	var list := sys.bubbles()
	var im := Strip.new()
	for i in list.size():
		var c: Vector2 = list[i].center; var r: float = list[i].radius
		for span: Vector2 in open_arcs(list, i): im.arc(c, r, span.x, span.y, 0.45, 1.5)
	mesh = im.commit()
	_wave = 1.0

## Parts of circle i that no other circle covers, as (from, to) angles.
static func open_arcs(list: Array[Dictionary], i: int) -> Array[Vector2]:
	var c: Vector2 = list[i].center; var r: float = list[i].radius
	var cut: Array[Vector2] = []
	for j in list.size():
		if j == i: continue
		var o: Vector2 = list[j].center; var q: float = list[j].radius; var d := c.distance_to(o)
		if d >= r + q or d + q <= r: continue
		# Twins: only the first one draws.
		if d + r <= q:
			if d < 0.01 and is_equal_approx(r, q) and i < j: continue
			return []
		var half := acos(clampf((r * r + d * d - q * q) / (2.0 * r * d), -1.0, 1.0))
		var mid := fposmod((o - c).angle(), TAU)
		var a := fposmod(mid - half, TAU); var b := a + half * 2.0
		cut.append(Vector2(a, minf(b, TAU)))
		if b > TAU: cut.append(Vector2(0.0, b - TAU))
	cut.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out: Array[Vector2] = []; var at := 0.0
	for s in cut:
		if s.x > at + 0.001: out.append(Vector2(at, s.x))
		at = maxf(at, s.y)
	if at < TAU - 0.001: out.append(Vector2(at, TAU))
	return out

## Follows the Siren: a faint chalk line in Relax Mode, a hot pulsing one at high volume.
func _process(dt: float) -> void:
	_t += dt; _wave = maxf(0.0, _wave - dt * 0.8)
	var s := Game.siren
	var calm := s == null or s.relaxed
	var vol := 0.0 if calm else s.effective()
	_energy = lerpf(_energy, 0.45 if calm else 0.75 + minf(vol / 700.0, 1.0) * 0.6, minf(1.0, dt * 1.5))
	_heat = lerpf(_heat, 0.0 if calm else 0.25 + clampf(vol / 400.0, 0.0, 1.0) * 0.75, minf(1.0, dt * 1.5))
	mat.set_shader_parameter("energy", _energy + _wave)
	mat.set_shader_parameter("heat", _heat)
	mat.set_shader_parameter("cover", 0.4 * (1.0 - _heat))

## Collects ribbons that hug the ground: a flat band plus a curtain of light standing on it.
class Strip:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	func line(from: Vector2, to: Vector2, width: float, tall: float) -> void:
		var n := maxi(2, int(ceilf(from.distance_to(to) / STEP))); var d := from.direction_to(to); var side := Vector2(-d.y, d.x)
		for k in n + 1:
			var p := from.lerp(to, float(k) / n); var along := float(k) / n * from.distance_to(to)
			var i := v.size()
			for e: Array in [[-width, 0.05, -1.0, 0.0], [width, 0.05, 1.0, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, tall, 0.0, 1.0]]:
				var x: float = p.x + side.x * e[0]; var z: float = p.y + side.y * e[0]
				v.append(Vector3(x, (Game.terrain.height_at(x, z) if Game.terrain else 0.0) + e[1], z))
				uv.append(Vector2(along, e[2])); uv2.append(Vector2(e[3], 1.0 if e[1] != 0.05 else 0.0))
			if k == n: break
			idx.append_array([i, i + 4, i + 1, i + 1, i + 4, i + 5])
			if tall > 0.0: idx.append_array([i + 2, i + 6, i + 3, i + 3, i + 6, i + 7])
	func arc(c: Vector2, r: float, from: float, to: float, width: float, tall: float) -> void:
		var n := maxi(2, int(ceilf((to - from) * r / STEP)))
		for k in n + 1:
			var a := lerpf(from, to, float(k) / n); var d := Vector2(cos(a), sin(a)); var along := a * r
			var i := v.size()
			for e: Array in [[r - width, 0.05, -1.0, 0.0], [r + width, 0.05, 1.0, 0.0], [r, 0.0, 0.0, 0.0], [r, tall, 0.0, 1.0]]:
				var x: float = c.x + d.x * e[0]; var z: float = c.y + d.y * e[0]
				v.append(Vector3(x, (Game.terrain.height_at(x, z) if Game.terrain else 0.0) + e[1], z))
				uv.append(Vector2(along, e[2])); uv2.append(Vector2(e[3], 1.0 if e[1] != 0.05 else 0.0))
			if k == n: break
			idx.append_array([i, i + 4, i + 1, i + 1, i + 4, i + 5])
			if tall > 0.0: idx.append_array([i + 2, i + 6, i + 3, i + 3, i + 6, i + 7])
	func commit() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty(): return m
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m
