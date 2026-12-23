class_name FXMeshes extends RefCounted
## Tiny procedural meshes for FXManager. UV.x is a seed per part, UV.y the part type, UV2.x its index.

static func burst(bits: int, puffs: int, core := false, chunky := false) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in bits: _bean(st, Vector2((k + 0.5) / bits, 0), k, chunky)
	for k in puffs: _ball(st, 1.0, Vector2((k + 0.5) / puffs * 0.97 + 0.013, 1), k, 9, 6)
	if core: _ball(st, 1.0, Vector2(0.5, 2), 0, 12, 8)
	return st.commit()
static func balls(n: int, seg := 9, rings := 6) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n: _ball(st, 1.0, Vector2((k + 0.5) / n, 0), k, seg, rings)
	return st.commit()
static func quad() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: _v(st, Vector3(c.x - 0.5, c.y - 0.5, 0), Vector3.BACK, c, 0)
	return st.commit()
## Ribbon layers for fx_line: [segments per layer].
static func ribbon(layers: Array[int]) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in layers.size():
		var n := layers[l]
		for k in n:
			var a := float(k) / n; var b := float(k + 1) / n
			for c: Vector2 in [Vector2(0, a), Vector2(1, a), Vector2(1, b), Vector2(0, a), Vector2(1, b), Vector2(0, b)]: _v(st, Vector3(c.x, 0, c.y), Vector3.UP, c, l)
	st.index()
	return st.commit()
## Polar grid for fx_ground.
static func disc(around: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		for i in around:
			var a := float(i) / around; var b := float(i + 1) / around; var r := float(j) / rings; var s := float(j + 1) / rings
			for c: Vector2 in [Vector2(a, r), Vector2(b, r), Vector2(b, s), Vector2(a, r), Vector2(b, s), Vector2(a, s)]: _v(st, Vector3(c.x, c.y, 0), Vector3.UP, c, 0)
	st.index()
	return st.commit()

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, index: int) -> void:
	st.set_normal(n); st.set_uv(uv); st.set_uv2(Vector2(index, 0)); st.add_vertex(p)
static func _ball(st: SurfaceTool, r: float, uv: Vector2, index: int, seg: int, rings: int, stretch := Vector3.ONE) -> void:
	var p := func(i: int, j: int) -> Vector3:
		var a := i * TAU / seg; var b := j * PI / rings
		return Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
	for j in rings:
		for i in seg:
			var q: Array[Vector3] = [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			for k: int in ([0, 2, 1, 0, 3, 2] if j > 0 and j < rings - 1 else ([0, 3, 2] if j == 0 else [0, 2, 1])):
				_v(st, q[k] * r * stretch, (q[k] / stretch).normalized(), uv, index)
## Confetti bean, or a blocky chunk for explosions.
static func _bean(st: SurfaceTool, uv: Vector2, index: int, chunky: bool) -> void:
	if chunky: _ball(st, 0.11, uv, index, 4, 3, Vector3(1.0, 1.3, 0.85))
	else: _ball(st, 0.075, uv, index, 6, 4, Vector3(0.9, 1.75, 0.9))
