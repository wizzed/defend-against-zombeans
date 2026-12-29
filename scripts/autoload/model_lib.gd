extends Node
## Loads GLB models and gives them the shared game materials.
## A missing model becomes a labelled placeholder box, so systems never wait for art.
const VCOL := preload("res://assets/shaders/vcol.gdshader")
var _scenes := {}
var _mats := {}

## Path under assets/meshes without extension, e.g. "buildings/watchtower_l1".
func has_model(path: String) -> bool: return ResourceLoader.exists("res://assets/meshes/%s.glb" % path)

func make(path: String, placeholder := Vector3.ONE, tint := Color(0.7, 0.6, 0.5)) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load("res://assets/meshes/%s.glb" % path) if has_model(path) else null
	if _scenes[path]:
		var n: Node3D = _scenes[path].instantiate()
		_swap(n)
		return n
	var root := Node3D.new()
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new()
	bm.size = placeholder; mi.mesh = bm; mi.position.y = placeholder.y * 0.5
	var m := StandardMaterial3D.new(); m.albedo_color = tint; mi.material_override = m
	root.add_child(mi)
	return root

## Highest art level that exists for a building: watchtower_l3, else _l2, else _l1.
## The art sits in a node of its own, scaled there, so whoever takes the result may stretch and bounce it freely.
func building(id: String, level: int, size: Vector3) -> Node3D:
	for l in range(level, 0, -1):
		if not has_model("buildings/%s_l%d" % [id, l]): continue
		var root := Node3D.new(); var n := make("buildings/%s_l%d" % [id, l]); var d := DB.building(id)
		if d: n.scale *= d.art
		root.add_child(n); return root
	return make("buildings/%s_l1" % id, size)

## First mesh inside a GLB, for MultiMesh use.
func mesh(path: String) -> Mesh:
	var n := make(path)
	var found := n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = found[0].mesh if found.size() > 0 else null
	n.free()
	# MultiMesh has no per-surface override, so the mesh itself carries the shared materials.
	if m:
		for s in m.get_surface_count():
			var src := m.surface_get_material(s)
			if src and src.resource_name.begins_with("M_"): m.surface_set_material(s, material(src.resource_name))
	return m

## Shared material by Blender material name: M_vcol, M_glow, M_metal, M_glass, M_card, M_photo.
func material(mat_name: String) -> Material:
	var key := mat_name.get_slice(".", 0)
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new(); m.shader = VCOL
	match key:
		"M_glow": m.set_shader_parameter("emission_strength", 2.2)
		"M_card": m.shader = preload("res://assets/shaders/card.gdshader"); m.set_shader_parameter("print", preload("res://assets/textures/cards.png"))
		"M_photo": m.shader = preload("res://assets/shaders/card.gdshader"); m.set_shader_parameter("print", preload("res://assets/textures/photos.png"))
		"M_metal":
			m.set_shader_parameter("roughness", 0.38); m.set_shader_parameter("metallic", 0.65)
		"M_glass":
			var g := StandardMaterial3D.new()
			g.vertex_color_use_as_albedo = true; g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(1, 1, 1, 0.45); g.roughness = 0.1
			_mats[key] = g
			return g
	_mats[key] = m
	return m

## The skin of a detailed boss: real rock, fuzzy moss, crawling heat, wet eyes. For models of Medium quality and up.
var _rock: Texture2D
func dress(n: Node) -> void:
	for c: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in c.mesh.get_surface_count():
			var key := c.mesh.surface_get_material(s).resource_name.get_slice(".", 0) if c.mesh.surface_get_material(s) else ""
			if key == "M": key = "M_vcol"   # the importer takes "_vcol" for an order to itself and cuts it off
			if key in ["M_vcol", "M_glow", "M_metal"]: c.set_surface_override_material(s, _fine(key, c.name.begins_with("Eyes")))
func _fine(key: String, eye: bool) -> Material:
	var id := "fine_%s%s" % [key, "_eye" if eye else ""]
	if _mats.has(id): return _mats[id]
	if _rock == null:
		# Made here, not on import: far away the grain has to melt together instead of sparkling.
		var im: Image = (load("res://assets/textures/rock.png") as Texture2D).get_image(); im.decompress(); im.generate_mipmaps(); _rock = ImageTexture.create_from_image(im)
	var m := ShaderMaterial.new(); m.shader = preload("res://assets/shaders/boss_fine.gdshader"); m.set_shader_parameter("rock", _rock)
	if key == "M_glow": m.set_shader_parameter("emission_strength", 2.2); m.set_shader_parameter("wet", 1.0 if eye else 0.0)
	if key == "M_metal": m.set_shader_parameter("roughness", 0.42); m.set_shader_parameter("metallic", 0.65); m.set_shader_parameter("bump", 0.35)
	_mats[id] = m; return m

## Seen from above (TopView), whatever stands between the camera and your bean gets a hole you see through, with a grainy rim.
## Only then: a shader that throws pixels away is slower, so the materials trade theirs and get it back.
const PEEK := """
global uniform vec4 peek;
global uniform float peek_past;  // how far short of the bean the hole ends, in meters; below 0 it goes on behind
global uniform vec3 peek_eye;   // where the game's own camera is: a gun on the Armory's turntable has another one and stays whole
void see(vec3 v, vec2 dot_at, mat4 view, mat4 proj, vec3 eye) {
	if (peek.w <= 0.0 || proj[3][3] > 0.5 || distance(eye, peek_eye) > 2.0) return;  // the sun's shadow stays whole
	vec3 b = (view * vec4(peek.xyz, 1.0)).xyz; float t = dot(v, b) / dot(b, b);
	if (t > 1.0 - peek_past / length(b)) return;
	float k = min(smoothstep(peek.w * 0.7, peek.w, length(v / max(t, 0.001) - b)), smoothstep(4.0, 9.0, length(v)));
	if (k <= fract(52.9829189 * fract(dot(floor(dot_at), vec2(0.06711056, 0.00583715))))) discard;
}
void fragment() {
	see(VERTEX, FRAGCOORD.xy, VIEW_MATRIX, PROJECTION_MATRIX, INV_VIEW_MATRIX[3].xyz);"""
var _holed := {}; var _whole := {}; var _more: Array[WeakRef] = []
## Somebody's own copy of a material, to open up like the shared ones.
func also(m: Material) -> void: if not _more.any(func(w: WeakRef) -> bool: return w.get_ref() == m): _more.append(weakref(m))
## The shader as it is without the hole.
func whole(s: Shader) -> Shader: return _whole.get(s, s)
func see_through(on: bool) -> void:
	_more = _more.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	for m: Material in _mats.values() + PropLib._mats.values() + _more.map(func(w: WeakRef) -> Material: return w.get_ref()):
		var sm := m as ShaderMaterial
		if sm == null or sm.shader == null: continue
		if not on:
			if _whole.has(sm.shader): sm.shader = _whole[sm.shader]
			continue
		if _whole.has(sm.shader) or not sm.shader.resource_path.get_file() in ["vcol.gdshader", "prop.gdshader", "boss_fine.gdshader", "slab_plain.gdshader"]: continue
		if not _holed.has(sm.shader):
			var s := Shader.new(); s.code = sm.shader.code.replace('#include "', '#include "res://assets/shaders/').replace("void fragment() {", PEEK); _holed[sm.shader] = s; _whole[s] = sm.shader
		sm.shader = _holed[sm.shader]
	if not on: RenderingServer.global_shader_parameter_set("peek", Vector4.ZERO)

func _swap(n: Node) -> void:
	for c: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in c.mesh.get_surface_count():
			var src := c.mesh.surface_get_material(s)
			if src and src.resource_name.begins_with("M_"): c.set_surface_override_material(s, material(src.resource_name))
