class_name FXPool extends MultiMeshInstance3D
## A fixed ring of effect instances. emit() writes one instance; the shader does all the motion.
## When a frame asks for more than its share, or every slot is still alive, the call is dropped.
var cap := 0
var per_frame := 0
var mat: ShaderMaterial
var dropped := 0
var emitted := 0
var _head := 0
var _used := 0
var _high := 0
var _dead_at := PackedFloat32Array()
var _all_dead := 0.0

func setup(mesh: Mesh, shader: String, capacity: int, frame_budget: int, params := {}) -> FXPool:
	cap = capacity; per_frame = frame_budget; _dead_at.resize(cap); name = shader
	mat = ShaderMaterial.new(); mat.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k: String in params: mat.set_shader_parameter(k, params[k])
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = cap; mm.visible_instance_count = 0
	multimesh = mm; material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 500, 800))
	return self

func tick(now: float) -> void:
	_used = 0
	mat.set_shader_parameter("now", now)
	# Once everything faded, start from slot 0 again so quiet moments draw nothing.
	if _high > 0 and now > _all_dead: _high = 0; _head = 0; multimesh.visible_instance_count = 0

func emit(now: float, t: Transform3D, color: Color, life: float, param := 0.0) -> bool:
	if _used >= per_frame or _dead_at[_head] > now + life * 0.35: dropped += 1; return false
	var i := _head; _head = (_head + 1) % cap; _used += 1; emitted += 1
	_dead_at[i] = now + life; _all_dead = maxf(_all_dead, now + life)
	multimesh.set_instance_transform(i, t)
	multimesh.set_instance_color(i, color)
	multimesh.set_instance_custom_data(i, Color(now, randf(), life, param))
	if i >= _high: _high = i + 1; multimesh.visible_instance_count = _high
	return true
