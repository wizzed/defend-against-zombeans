class_name CanyonSpurs extends Node3D
## The stone around the rock spurs (see Terrain.SPURS): a ring of blocks that hides the steep cells of the height map.
## The way up is a grass ramp at the south end of each. Only looks and collision live here, the height itself is terrain.
const TOP := 0.22
## What a step over the rocks costs the horde: enough to go round when there is a way round, never a wall.
const COST := 7.0
## Clambering up the side takes them this much of their speed.
const CLIMB := 0.55

func build(t: Terrain, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value * 71 + 29
	for k in Land.rocks.size():
		var was := get_child_count(); _spur(t, rng, Land.rocks[k][0], Land.rocks[k][1])
		for i in range(was, get_child_count()): get_child(i).set_meta(&"rock", k)

func _spur(t: Terrain, rng: RandomNumberGenerator, x0: float, s: Vector4) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; add_child(body)
	# Both flanks, then the two blunt corners of the north end.
	for side: float in [-1.0, 1.0]:
		var at := s.x + 1.6
		while at < s.z + 1.4:
			var w := minf(rng.randf_range(2.6, 4.2), s.z + 1.6 - at)
			if s.z + 1.6 - at - w < 1.2: w = s.z + 1.6 - at
			_block(t, rng, body, st, Vector2(x0 + side * 4.0, -(at + w * 0.5)), Vector2(1.15, w * 0.5 + 0.06), Vector2(side, 0), Vector2(x0 + side * 2.6, -(at + w * 0.5)))
			at += w
	for k in 3: _block(t, rng, body, st, Vector2(x0 + (k - 1) * 2.7, -(s.z + 1.0)), Vector2(1.45, 1.1), Vector2(0, -1), Vector2(x0 + (k - 1) * 2.0, -(s.z - 0.4)))
	var mesh := st.commit()
	if mesh.get_surface_count() == 0: return  # Not one stone was tall enough.
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = PropLib.material("M_vcol"); add_child(mi)

## One stone: a box leaning inward with a cut top edge. top: the place on the crest whose height it reaches.
func _block(t: Terrain, rng: RandomNumberGenerator, body: StaticBody3D, out: SurfaceTool, at: Vector2, half: Vector2, face: Vector2, top: Vector2) -> void:
	var low := minf(t.height_at(at.x + face.x * 2.0, at.y + face.y * 2.0), t.height_at(at.x, at.y)) - 0.7
	var high := t.height_at(top.x, top.y) + TOP * rng.randf_range(0.5, 1.6)
	if high - low < 0.95: return
	var push := rng.randf_range(0.0, 0.4); var rings: Array[PackedVector3Array] = []; var hull := PackedVector3Array()
	for lv: Vector2 in [Vector2(0.0, 1.0), Vector2(0.72, 0.93), Vector2(1.0, 0.74)]:
		var y := lerpf(low, high, lv.x); var ring := PackedVector3Array()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := at + q * half * Vector2(lv.y, lv.y) + face * (push + (0.25 - 0.75 * lv.x)) + Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
			ring.append(Vector3(p.x, y + rng.randf_range(-0.05, 0.05) * lv.x, p.y))
		rings.append(ring); hull.append_array(ring)
	var north := -at.y; var stone := CanyonWall.rock(north).darkened(rng.randf_range(0.0, 0.10)); var green := CanyonWall.moss(north)
	for lv in 2:
		var col := stone.darkened(0.16) if lv == 0 else stone.lightened(0.05)
		for i in 4: var j := (i + 1) % 4; _tri(out, rings[lv][i], rings[lv][j], rings[lv + 1][j], col); _tri(out, rings[lv][i], rings[lv + 1][j], rings[lv + 1][i], col)
	_tri(out, rings[2][0], rings[2][1], rings[2][2], green); _tri(out, rings[2][0], rings[2][2], rings[2][3], green)
	var shape := ConvexPolygonShape3D.new(); shape.points = hull; var cs := CollisionShape3D.new(); cs.shape = shape; body.add_child(cs)

static func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# Seen from outside, whichever way round the corners came.
	var nn := (c - a).cross(b - a).normalized(); var lin := col.srgb_to_linear(); lin.a = 1.0
	for q: Vector3 in [a, b, c]: out.set_normal(nn); out.set_color(lin); out.add_vertex(q)

## The horde splits around the rocks. Whoever chases a player up there climbs, slowly.
static var steep := PackedInt32Array()
static func register_nav(nav: FlowField) -> void:
	steep.clear()
	for cell in FlowField.N * FlowField.N:
		var p := FlowField.cell_pos(cell)
		if Terrain.spur(p.x, p.y) < 0.4: continue
		if nav.block[cell] == 0: nav.extra[cell] = maxf(nav.extra[cell], COST)
		if absf(Terrain.spur(p.x + 1.0, p.y) - Terrain.spur(p.x - 1.0, p.y)) > 1.5 or Terrain.spur(p.x, p.y + 1.0) - Terrain.spur(p.x, p.y - 1.0) > 1.5: steep.append(cell)
	nav.add_hazard(steep, 0.0, CLIMB)
