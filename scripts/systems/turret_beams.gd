class_name TurretBeams extends MultiMeshInstance3D
## Sustained laser beams, redrawn every tick. A white core inside a colored glow.
const CAP := 128
var _mm := MultiMesh.new()
var _n := 0

func _ready() -> void:
	var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 1.0; c.radial_segments = 8; c.rings = 1
	c.cap_top = false; c.cap_bottom = false
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true
	_mm.mesh = c; _mm.instance_count = CAP; _mm.visible_instance_count = 0
	multimesh = _mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.vertex_color_use_as_albedo = true; m.disable_receive_shadows = true
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-260, -30, -260), Vector3(520, 200, 520))

func begin() -> void: _n = 0
func add(from: Vector3, to: Vector3, width: float, color: Color) -> void:
	if _n + 2 > CAP: return
	var d := to - from; var l := d.length()
	if l < 0.1: return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	var mid := (from + to) * 0.5
	_mm.set_instance_transform(_n, Transform3D(Basis(x * width, d, z * width), mid)); _mm.set_instance_color(_n, color)
	_mm.set_instance_transform(_n + 1, Transform3D(Basis(x * width * 0.4, d, z * width * 0.4), mid)); _mm.set_instance_color(_n + 1, Color(1, 1, 1, 0.95))
	_n += 2
func finish() -> void:
	if _mm.visible_instance_count != _n: _mm.visible_instance_count = _n
