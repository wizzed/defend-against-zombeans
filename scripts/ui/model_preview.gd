class_name ModelPreview extends SubViewportContainer
## Turntable for one model in its own little lit world.
var _vp: SubViewport; var _pivot: Node3D; var _cam: Camera3D; var _model: Node3D
var spin := 0.6
var _face := false; var _t := 0.0
var _path := ""; var _mk := 1; var _halo: Node3D
var _pop := Vector2.ZERO
func _init() -> void: stretch = true; mouse_filter = MOUSE_FILTER_IGNORE
func _ready() -> void:
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = true; _vp.msaa_3d = Viewport.MSAA_4X; add_child(_vp)
	_vp.add_child(make_stage())
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	_cam = Camera3D.new(); _cam.projection = Camera3D.PROJECTION_PERSPECTIVE; _cam.fov = 28; _vp.add_child(_cam)
	_cam.current = true
	if _path != "": show_model(_path, _mk)
## Warm key, cool fill and a rim: the lighting every icon and preview shares.
static func make_stage() -> Node3D:
	var n := Node3D.new()
	for l in [[Vector3(-42, 38, 0), Color("fff0d8"), 1.35], [Vector3(-14, -72, 0), Color("b9a8ff"), 0.45], [Vector3(-24, 172, 0), Color("ffd0a0"), 0.9]]:
		var d := DirectionalLight3D.new(); d.rotation_degrees = l[0]; d.light_color = l[1]; d.light_energy = l[2]; n.add_child(d)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("c9b8c8"); e.ambient_light_energy = 0.55; w.environment = e; n.add_child(w)
	return n
static func bounds(n: Node3D) -> AABB:
	var out := AABB(); var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var xf := m.transform; var p := m.get_parent()
		while p != n and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
		var b := xf * m.get_aabb(); out = b if first else out.merge(b); first = false
	return out
func show_model(path: String, mk := 1) -> void:
	_path = path; _mk = mk
	if _vp == null: return
	if _model: _model.queue_free(); _model = null
	if path == "" or not ModelLib.has_model(path): return
	_model = ModelLib.make(path); _pivot.add_child(_model)
	_halo = WeaponKit.dress(_model, path.get_file(), mk) if DB.weapons.has(path.get_file()) else null
	var b := bounds(_model); _model.position = -b.get_center(); _pop = Vector2(0.6, 0)
	var r := maxf(0.05, Vector2(b.size.x, b.size.z).length() * 0.5); var rr := maxf(r / maxf(1.0, size.x / maxf(1.0, size.y) * 0.92), b.size.y * 0.72)
	_cam.position = Vector3(0, 0.34, 1).normalized() * rr / tan(deg_to_rad(_cam.fov * 0.5)) * 1.12; _cam.look_at(Vector3.ZERO)
	# Guns read best from the side and turn all the way. Gadgets have a face: sway around it instead.
	_face = DB.gadgets.has(path.get_file()); _t = 0.0; _pivot.rotation.y = PI if _face else -2.5
func has_model() -> bool: return _model != null
func _process(dt: float) -> void:
	if _pivot == null: return
	_t += dt
	if _face: _pivot.rotation.y = PI + 0.35 + sin(_t * 0.9) * 0.6
	else: _pivot.rotation.y += spin * dt
	if is_instance_valid(_halo): _halo.rotation.z += dt * 2.0
	_pop = UI.spring(_pop, 1.0, dt, 240, 14); _pivot.scale = Vector3.ONE * maxf(0.05, _pop.x)
