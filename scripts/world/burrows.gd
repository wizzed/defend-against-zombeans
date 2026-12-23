class_name Burrows extends Node3D
## What the horde of the round valley climbs out of (Terrain.sources): a ring of torn earth around a dark hole in the
## meadows, and the same dark hole at the bottom of the craters by the cliffs. Looks only. Those the base has grown over are gone.
var terrain: Terrain
var _mm: MultiMesh
var _shown := PackedByteArray()
var _t := 0.0

func build(t: Terrain) -> void:
	terrain = t; var list := t.sources()
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = hole(); _mm.instance_count = list.size()
	_shown.resize(list.size()); _shown.fill(1)
	for i in list.size(): _place(i, true)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-250, -10, -250), Vector3(500, 60, 500)); add_child(mi)

func _place(i: int, on: bool) -> void:
	var s := terrain.sources()[i]; var at := Vector3(s.x, terrain.height_at(s.x, s.y), s.y); var up := terrain.normal_at(s.x, s.y)
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, i * 1.7) * Basis.from_scale(Vector3(s.z, 2.2 if s.w > 0.0 else 1.6, s.z) / 3.4)
	_mm.set_instance_transform(i, Transform3D(b if on else Basis.from_scale(Vector3.ONE * 0.0001), at if on else at + Vector3.DOWN * 40.0))

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or Game.build == null: return
	_t = 0.7
	for i in _shown.size():
		var s := terrain.sources()[i]; var p := Vector3(s.x, 0, s.y)
		var on := 1 if Game.build.border_distance(p) > 3.0 else 0
		if on == _shown[i]: continue
		_shown[i] = on; _place(i, on == 1)

## Lumps of earth in a ring, 3.4 m wide, and a black floor with a violet glow at its edge.
static var _hole: ArrayMesh
static func hole() -> ArrayMesh:
	if _hole: return _hole
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (c - a).cross(b - a).normalized(); var l := col.srgb_to_linear(); l.a = 1.0
		for q: Vector3 in [a, b, c]: st.set_normal(n); st.set_color(l); st.add_vertex(q)
	const N := 13; var out: Array[PackedVector3Array] = []
	for lv: Vector2 in [Vector2(4.7, -0.35), Vector2(3.9, 0.36), Vector2(3.2, 0.42), Vector2(2.5, 0.06)]:
		var ring := PackedVector3Array()
		for i in N: var a := i * TAU / N; var r := lv.x * rng.randf_range(0.88, 1.12); ring.append(Vector3(cos(a) * r, lv.y * rng.randf_range(0.5, 1.7), sin(a) * r))
		out.append(ring)
	var cols: Array[Color] = [Color("5b4238"), Color("7a5a47"), Color("33222f")]
	for lv in 3:
		for i in N:
			var j := (i + 1) % N; var col := cols[lv].lightened(rng.randf_range(0.0, 0.08))
			tri.call(out[lv][i], out[lv][j], out[lv + 1][j], col); tri.call(out[lv][i], out[lv + 1][j], out[lv + 1][i], col)
	for i in N: tri.call(out[3][i], out[3][(i + 1) % N], Vector3(0, 0.05, 0), Color("0d060f"))
	_hole = st.commit(); _hole.surface_set_material(0, PropLib.material("M_vcol"))
	return _hole
