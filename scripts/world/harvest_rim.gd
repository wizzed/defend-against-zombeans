class_name HarvestRim
## The soft outline of everything out there that E does something to: scrap, crates, fissures, altars, wrecks, supply drops, enemy
## flags and open craters. What has no outline cannot be used. One extra draw for each, with a hull that is made once per model and shared.
const SHADER := preload("res://assets/shaders/harvest_rim.gdshader")
const COLORS := {"scr": Color("ffc542"), "cor": Color("ffd257"), "hrt": Color("ffe27a")}
const FAR := 122.0
static var _hulls := {}
static var _mats := {}

## Puts the outline around model n. key names the model: the same key shares one hull.
static func wrap(n: Node3D, key: String, col: Color) -> MeshInstance3D:
	if not _hulls.has(key): _hulls[key] = _hull(n)
	var r := MeshInstance3D.new(); r.name = "Rim"; r.mesh = _hulls[key]; r.material_override = _mat(col)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.visibility_range_end = FAR; r.extra_cull_margin = 2.0
	n.add_child(r); return r
static func show(n: Node, on: bool) -> void:
	for r: Node3D in n.find_children("Rim", "MeshInstance3D", true, false): r.visible = on

static func _mat(col: Color) -> ShaderMaterial:
	if not _mats.has(col): var m := ShaderMaterial.new(); m.shader = SHADER; m.set_shader_parameter("tint", col); _mats[col] = m
	return _mats[col]
## All meshes of a model as one, its corners welded: with the hard edges of our models a blown up hull would tear apart.
static func _hull(n: Node3D) -> ArrayMesh:
	var at := {}; var v := PackedVector3Array(); var nor := PackedVector3Array(); var idx := PackedInt32Array()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var t := Transform3D.IDENTITY; var up: Node = mi
		while up != n: t = (up as Node3D).transform * t; up = up.get_parent()
		for f in _faces(mi.mesh, t):
			var face: Array = [0, 0, 0]
			var out: Vector3 = (f[2] - f[0]).cross(f[1] - f[0])
			for k in 3:
				var q := Vector3i((f[k] * 100.0).round())
				if not at.has(q): at[q] = v.size(); v.append(f[k]); nor.append(Vector3.ZERO)
				face[k] = at[q]; nor[face[k]] += out
			if face[0] != face[1] and face[1] != face[2] and face[0] != face[2]: idx.append_array(PackedInt32Array(face))
	var m := ArrayMesh.new()
	if idx.is_empty(): return m
	for i in nor.size(): nor[i] = nor[i].normalized() if nor[i].length_squared() > 1e-16 else Vector3.UP
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func _faces(mesh: Mesh, t: Transform3D) -> Array:
	var f := mesh.get_faces(); var out := []; out.resize(f.size() / 3)
	for i in out.size(): out[i] = [t * f[i * 3], t * f[i * 3 + 1], t * f[i * 3 + 2]]
	return out
