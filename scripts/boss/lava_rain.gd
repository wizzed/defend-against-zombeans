class_name LavaRain extends Node3D
## One drop of the boulder the Colossus crushed over its head: thin streaks of lava, each onto a red disc of its own. Every machine
## draws them by its own clock, the host counts the burns. Light on purpose: one mesh for all streaks, no body, no light.
const AIR := 1.3
const R := 1.7
const SHARE := 0.16
const HIGH := 16.0
## Seconds until the same player can be burnt again.
const AGAIN := 0.4
static var _burnt := {}
static var _heard := 0
var _from := Vector3.ZERO
var _to := PackedVector3Array()
var _boss: BigEnemy
var _t := 0.0
var _mm: MultiMesh
static var _streak: ArrayMesh

static func pour(boss: BigEnemy, from: Vector3, at: PackedVector2Array) -> void:
	if at.is_empty() or boss.get_parent() == null: return
	var s := LavaRain.new(); s._from = from; s._boss = boss
	for q in at: s._to.append(Vector3(q.x, Game.terrain.height_at(q.x, q.y) if Game.terrain else 0.0, q.y))
	boss.get_parent().add_child(s)
	for q in s._to: GroundWarn.disc(boss.get_parent(), q, R, AIR)

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	if _streak == null:
		var c := CapsuleMesh.new(); c.radius = 0.1; c.height = 3.4; c.radial_segments = 6; c.rings = 2; _streak = ArrayMesh.new(); _streak.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays())
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(3.0, 0.8, 0.1); _streak.surface_set_material(0, m)
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = _streak; _mm.instance_count = _to.size()
	var i := MultiMeshInstance3D.new(); i.multimesh = _mm; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(i); _draw_at(0.0)

func _way(k: int, u: float) -> Vector3: return _from.lerp(_to[k], u) + Vector3.UP * sin(u * PI) * HIGH * (0.8 + 0.4 * fposmod(k * 0.37, 1.0))
func _draw_at(u: float) -> void:
	for k in _to.size():
		var at := _way(k, u); var up := (_way(k, u + 0.02) - at).normalized(); var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		_mm.set_instance_transform(k, Transform3D(Basis(side, up, side.cross(up)), at))

func _physics_process(dt: float) -> void:
	_t += dt
	if _t < AIR:
		if _mm: _draw_at(_t / AIR)
		return
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second); var hurt := {}
	# Players go by number, soldiers by themselves, and one of those may be gone by now.
	for id: Variant in _burnt.keys():
		if (typeof(id) == TYPE_OBJECT and not is_instance_valid(id)) or now < float(_burnt[id]) or now - float(_burnt[id]) >= AGAIN: _burnt.erase(id)
		else: hurt[id] = true
	var had := hurt.keys()
	for k in _to.size():
		if Game.fx: Game.fx.puff(_to[k] + Vector3.UP * 0.3, Vector3.UP * 2.0, 0.6, Color("#ff7a2e"), 0.35)
		if is_instance_valid(_boss) and not _boss.dead: _boss.maul(_to[k] + Vector3.UP * 0.6, R, SHARE, hurt); _boss.wreck_area(_to[k], R, 60.0 * _boss.might)
	for id: Variant in hurt: if not id in had: _burnt[id] = now
	# A patter, not a drum roll.
	_heard += 1
	if _heard % 3 == 0: Audio.play_at(&"spit_land", _to[0], -2.0, randf_range(0.65, 0.85))
	queue_free()
