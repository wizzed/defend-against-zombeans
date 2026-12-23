class_name PingMarker extends Node3D
## A teammate's ping: bobbing arrow, label and distance, readable through walls.
const LIFE := 7.0
const COLORS := {"danger": Color("e8423a"), "boss": Color("e8423a"), "help": Color("e8423a"), "defend": Color("ffc93c"), "relay": Color("ffc93c"), "push": Color("8fd14f"), "loot": Color("ffc93c")}
var peer := 0
var kind := ""
var _t := 0.0
var _text := ""
var _label: Label3D
var _arrow: MeshInstance3D
var _ring: MeshInstance3D
var _mat: StandardMaterial3D

func setup(p: int, k: String, text: String, who: String, tint: Color) -> void:
	peer = p; kind = k; _text = text + ("\n" + who if who != "" else "")
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mat.no_depth_test = true; _mat.render_priority = 10
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mat.albedo_color = COLORS.get(k, tint)
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone := CylinderMesh.new(); cone.top_radius = 0.42; cone.bottom_radius = 0.0; cone.height = 0.8; cone.radial_segments = 12
	_arrow = MeshInstance3D.new(); _arrow.mesh = cone; _arrow.material_override = _mat; add_child(_arrow)
	var tor := TorusMesh.new(); tor.inner_radius = 0.82; tor.outer_radius = 1.0; tor.rings = 24; tor.ring_segments = 6
	_ring = MeshInstance3D.new(); _ring.mesh = tor; _ring.material_override = _mat; _ring.position.y = 0.1; add_child(_ring)
	_label = Label3D.new(); _label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _label.no_depth_test = true; _label.fixed_size = true
	_label.pixel_size = 0.0011; _label.font_size = 40; _label.outline_size = 14; _label.outline_modulate = Color("241b22")
	_label.modulate = tint.lerp(Color.WHITE, 0.35); _label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; _label.render_priority = 11
	add_child(_label)
	for m: GeometryInstance3D in [_arrow, _ring]: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(dt: float) -> void:
	_t += dt
	if _t > LIFE: queue_free(); return
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 20.0
	# Keep the arrow about the same size on screen.
	var s := clampf(d * 0.045, 0.7, 7.0) * minf(1.0, _t * 6.0) * (1.0 + 0.35 * exp(-_t * 5.0) * sin(_t * 22.0))
	_arrow.scale = Vector3.ONE * maxf(s, 0.01); _arrow.position.y = s * (0.9 + 0.22 * absf(sin(_t * 3.2))); _arrow.rotation.y = _t * 1.6
	_ring.scale = Vector3.ONE * (0.6 + fmod(_t, 1.2) * 1.3)
	_label.position.y = s * 1.75
	_label.text = "%s\n%d m" % [_text, roundi(d)]
	var a := clampf(LIFE - _t, 0.0, 1.0)
	_mat.albedo_color.a = a * 0.9; _label.modulate.a = a; _label.outline_modulate.a = a
	_ring.transparency = clampf(fmod(_t, 1.2) / 1.2, 0.0, 1.0)
