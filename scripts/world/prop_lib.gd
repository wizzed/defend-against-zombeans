class_name PropLib extends RefCounted
## Turns a prop GLB into one mesh ready for MultiMesh: parts merged, one surface per material.
## Missing models get a soft toy stand-in of about the right size, so layouts can be judged early.
const PROP_SHADER := preload("res://assets/shaders/prop.gdshader")
## Width, rise and run of the plank ramp that leads onto bridge_broken.
const RAMP := Vector3(4.6, 3.35, 10.0)
static var _meshes := {}
static var _mats := {}

static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id): return _meshes[id]
	var m := _ramp() if id == "bridge_ramp" else _merge(id) if ModelLib.has_model("props/" + id) else _stand_in(id)
	_meshes[id] = m
	return m

static func _merge(id: String) -> ArrayMesh:
	var root := ModelLib.make("props/" + id)
	var tools := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var x := mi.transform; var p := mi.get_parent()
		while p != root and p is Node3D: x = p.transform * x; p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var key := _key(src)
			if not tools.has(key):
				tools[key] = SurfaceTool.new(); tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			(tools[key] as SurfaceTool).append_from(mi.mesh, s, x)
	root.free()
	var out := ArrayMesh.new()
	for key: String in tools:
		if key == "M_vcol" and CLOTH.has(id): _dyeable(id, tools[key], out); continue
		(tools[key] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, material(key, _sway(id)))
	return out

## Props that fly the village colour, and the colour their cloth has in the model.
const CLOTH := {"banner": Color("e8423a"), "flag_home": Color("4f8a34")}
static func _dyeable(id: String, st: SurfaceTool, out: ArrayMesh) -> void:
	var arr := st.commit_to_arrays(); var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]; var hue := (CLOTH[id] as Color).h; var top := 0.01
	for i in cols.size():
		var c := cols[i].linear_to_srgb(); var off := absf(c.h - hue)
		if minf(off, 1.0 - off) < 0.035 and c.s > 0.45: top = maxf(top, maxf(cols[i].r, maxf(cols[i].g, cols[i].b))); cols[i].a = 0.0
		else: cols[i].a = 1.0
	arr[Mesh.ARRAY_COLOR] = cols; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := (material("M_vcol") as ShaderMaterial).duplicate() as ShaderMaterial; m.set_shader_parameter("cloth_max", top); _mats["cloth_" + id] = m
	out.surface_set_material(out.get_surface_count() - 1, m); fly()

## The "Village banner" setting: red, gold, green, blue. Red flags out on the field are the enemy's, so with red the flags on
## land you took keep their green and only the banners in the base are red.
static func fly() -> void:
	var k := int(Settings.get_v("banner")) % 4; var col: Color = [UI.RED, UI.GOLD, UI.GREEN, UI.BLUE][k]
	for id: String in CLOTH:
		var m: ShaderMaterial = _mats.get("cloth_" + id)
		if m: m.set_shader_parameter("dye", col); m.set_shader_parameter("dyed", 0.0 if k == 0 else 1.0)

## ModelLib.mesh() swaps shared materials into the mesh itself, so match by identity too.
static func _key(src: Material) -> String:
	if src and src.resource_name.begins_with("M_"): return src.resource_name.get_slice(".", 0)
	for k: String in ["M_glow", "M_metal", "M_glass"]:
		if src and src == ModelLib.material(k): return k
	return "M_vcol"

## Wonky planks from the ground up to the bridge deck, along +Z.
static func _ramp() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 3
	var tilt := Basis(Vector3.RIGHT, atan2(RAMP.y, RAMP.z)); var n := 13; var long := RAMP.length() + 0.6
	var wood := [Color("b5763f"), Color("c88a4e"), Color("7d4b2a"), Color("d99f5f")]
	var slab := func(size: Vector3, at: Transform3D, col: Color) -> void:
		var b := BoxMesh.new(); b.size = size; var arr := b.get_mesh_arrays()
		for i: int in arr[Mesh.ARRAY_INDEX]:
			var nn: Vector3 = arr[Mesh.ARRAY_NORMAL][i]; var c := col.srgb_to_linear() * (0.62 if nn.y < -0.5 else 1.0); c.a = 1.0
			st.set_color(c); st.set_normal(at.basis * nn); st.add_vertex(at * (arr[Mesh.ARRAY_VERTEX][i] as Vector3))
	var mid := Vector3(0, RAMP.y * 0.5, 9.0 + RAMP.z * 0.5)
	for k in n:
		var z := (k + 0.5) / n * long - long * 0.5
		slab.call(Vector3(RAMP.x + rng.randf_range(-0.3, 0.5), 0.16, long / n - 0.07), Transform3D(tilt * Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), mid + tilt * Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.03, 0.03), z)), wood[rng.randi() % 4])
	for x: float in [-1.8, 1.8]:
		slab.call(Vector3(0.3, 0.32, long), Transform3D(tilt, mid + tilt * Vector3(x, -0.22, 0)), wood[2])
		slab.call(Vector3(0.36, 2.4, 0.36), Transform3D(Basis(), Vector3(x, 0.9, 11.6)), wood[2])
	var out := st.commit(); out.surface_set_material(0, material("M_vcol"))
	return out

static func _sway(id: String) -> float:
	if id.begins_with("pine"): return 0.10
	if id.begins_with("tree_round"): return 0.12
	if id.begins_with("bush"): return 0.5
	return 0.0

## Scenery version of the shared Blender materials: wind and mood tint on the matte ones.
static func material(mat_name: String, sway := 0.0) -> Material:
	if mat_name != "M_vcol" and mat_name != "M_metal": return ModelLib.material(mat_name)
	var key := "%s%.2f" % [mat_name, sway]
	if not _mats.has(key):
		var m := ShaderMaterial.new(); m.shader = PROP_SHADER
		m.set_shader_parameter("sway", sway)
		if mat_name == "M_metal": m.set_shader_parameter("roughness", 0.45); m.set_shader_parameter("metallic", 0.45); m.set_shader_parameter("vary", 0.04)
		_mats[key] = m
	return _mats[key]

## Villagers share one material per build, so a cheer is one number.
static func folk(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/villager.gdshader"); m.set_shader_parameter("size", {"villager_a": 1.0, "villager_b": 0.95}.get(id, 0.68)); _mats[id] = m
	return _mats[id]
static func falls(lava: bool) -> ShaderMaterial:
	var key := "falls_%s" % lava
	if not _mats.has(key):
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/falls.gdshader"); m.set_shader_parameter("noise_tex", Terrain._mipped("ground_paint")); m.set_shader_parameter("lava", lava); _mats[key] = m
	return _mats[key]

static func set_mood(tint: Vector3, sat: float) -> void:
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("mood_tint", tint); m.set_shader_parameter("mood_sat", sat)

static func _stand_in(id: String) -> ArrayMesh:
	var size := Vector3(1.2, 0.9, 1.2); var col := Color("a79f97"); var cone := false
	if id.begins_with("pine"): size = Vector3(3.2, 6.5, 3.2); col = Color("3c7440"); cone = true
	elif id.begins_with("tree_round"): size = Vector3(4, 5, 4); col = Color("5fa04a")
	elif id.begins_with("tree_dead"): size = Vector3(0.8, 5, 0.8); col = Color("7d4b2a")
	elif id.begins_with("cliff"): size = Vector3(16, 22, 10); col = Color("6f6a69")
	elif id.begins_with("cloud"): size = Vector3(16, 6, 9); col = Color("fbf5ea")
	elif id.begins_with("rock"): size = Vector3(1.8, 1.3, 1.6)
	elif id.begins_with("bush"): size = Vector3(1.4, 0.9, 1.4); col = Color("5fa04a")
	elif id.begins_with("flower") or id.begins_with("mushroom"): size = Vector3(0.18, 0.3, 0.18); col = Color("ff8fb0")
	elif id.contains("wreck") or id.begins_with("container") or id.begins_with("bridge"): size = Vector3(2.4, 2.2, 5); col = Color("9c3630")
	elif id.begins_with("fence"): size = Vector3(2.4, 1.0, 0.2); col = Color("b5763f")
	elif id.contains("bone") or id.contains("altar") or id.contains("ruin"): size = Vector3(3, 3, 3); col = Color("a79f97")
	elif id == "lantern_post" or id.contains("sign") or id.contains("spike"): size = Vector3(0.4, 3, 0.4); col = Color("7d4b2a")
	var src: PrimitiveMesh
	if cone:
		var c := CylinderMesh.new(); c.top_radius = 0.0; c.bottom_radius = size.x * 0.5; c.height = size.y; c.radial_segments = 8; c.rings = 1; src = c
	else:
		var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 10; s.rings = 5; src = s
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arr := src.get_mesh_arrays(); var k := Vector3.ONE if cone else size
	for i: int in arr[Mesh.ARRAY_INDEX]:
		var v: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
		st.set_color(col.srgb_to_linear()); st.set_normal(arr[Mesh.ARRAY_NORMAL][i]); st.add_vertex(v * k + Vector3.UP * size.y * 0.5)
	var out := st.commit(); out.surface_set_material(0, material("M_vcol", _sway(id)))
	return out
