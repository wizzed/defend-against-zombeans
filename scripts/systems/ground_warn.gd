class_name GroundWarn extends MeshInstance3D
## A warning painted on the ground: a lane something will charge down, or a disc something will land on.
## The fill reaches the far end at the moment it hurts. Cosmetic and local: every machine draws its own.
const SHADER := preload("res://assets/shaders/ground_warn.gdshader")
const RED := Color("#ff2d45")
## Get out of red. Jump over what comes out of gold.
const GOLD := Color("#ffc226")
static var _lane_mesh: ArrayMesh
static var _disc_mesh: ArrayMesh
var mat := ShaderMaterial.new()
## Seconds until it hurts; 0 = somebody else moves the fill with set_fill().
var fuse := 0.0
## Seconds before it shows at all. A second wave appears when the first has fallen, or nobody could see where it is safe.
var wait := 0.0
var _t := 0.0
var _a := Vector2.ZERO; var _b := Vector2.ZERO; var _w := 1.0; var _half := PI; var _mid := 0.0; var _tint := RED; var _round := false

static func lane(up: Node, from: Vector3, to: Vector3, half: float, seconds := 0.0, tint := RED) -> GroundWarn:
	if _lane_mesh == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 40:
			for j in 4:
				for c: Vector2 in [Vector2(k, j), Vector2(k + 1, j), Vector2(k + 1, j + 1), Vector2(k, j), Vector2(k + 1, j + 1), Vector2(k, j + 1)]:
					st.set_uv(c / Vector2(40, 4)); st.add_vertex(Vector3(c.x, 0, c.y))
		st.index(); _lane_mesh = st.commit()
	return _make(up, _lane_mesh, false, from, to, half, seconds, tint)
static func disc(up: Node, at: Vector3, r: float, seconds := 0.0, tint := RED) -> GroundWarn:
	if _disc_mesh == null: _disc_mesh = FXMeshes.disc(40, 5)
	return _make(up, _disc_mesh, true, at, at, r, seconds, tint)

## A slice of a disc. dir: which way it opens, half: half its angle in radians.
static func cone(up: Node, at: Vector3, dir: Vector3, r: float, half: float, seconds := 0.0, tint := RED) -> GroundWarn:
	var g := disc(up, at, r, seconds, tint); g._mid = atan2(dir.z, dir.x); g._half = half
	g.mat.set_shader_parameter("arc", Vector2(g._mid, half))
	return g

## The same shapes for whoever deals the damage, so that what is painted is what hurts.
static func in_lane(p: Vector2, a: Vector2, b: Vector2, half: float) -> bool:
	var d := (b - a).normalized(); var v := p - a; var along := v.dot(d)
	return along >= 0.0 and along <= a.distance_to(b) and absf(v.cross(d)) <= half
static func in_cone(p: Vector2, at: Vector2, mid: float, r: float, half: float) -> bool:
	return p.distance_to(at) <= r and absf(angle_difference(mid, (p - at).angle())) <= half
## Does it cover this spot, give or take a margin? For test players.
func covers(p: Vector2, margin := 0.0) -> bool:
	if not _round: return in_lane(p, _a - (_b - _a).normalized() * margin, _b + (_b - _a).normalized() * margin, _w + margin)
	if _half >= PI: return p.distance_to(_a) <= _w + margin
	return in_cone(p, _a, _mid, _w + margin, _half + margin / maxf(p.distance_to(_a), 1.0))
func left() -> float: return fuse - _t
func to_leave() -> bool: return _tint != GOLD

## Not before this many seconds.
func later(seconds: float) -> GroundWarn: wait = seconds; visible = seconds <= 0.0; return self

static func _make(up: Node, m: Mesh, circle: bool, from: Vector3, to: Vector3, w: float, seconds: float, tint: Color) -> GroundWarn:
	var g := GroundWarn.new(); g.mesh = m; g.material_override = g.mat; g.fuse = seconds; g._round = circle; g._w = w; g._tint = tint
	g.mat.shader = SHADER; g.mat.set_shader_parameter("disc", circle); g.mat.set_shader_parameter("width", w); g.mat.set_shader_parameter("tint", tint)
	if Game.terrain: g.mat.set_shader_parameter("height_tex", Game.terrain.height_texture())
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.top_level = true
	# The shader places it, so the box only has to be big enough never to be culled.
	g.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 200, 600))
	g.sorting_offset = -5.0
	g.span(from, to); up.add_child(g)
	return g

func span(from: Vector3, to: Vector3) -> void:
	_a = Vector2(from.x, from.z); _b = Vector2(to.x, to.z)
	mat.set_shader_parameter("a", Vector2(from.x, from.z)); mat.set_shader_parameter("b", Vector2(to.x, to.z))
func set_fill(u: float) -> void: mat.set_shader_parameter("fill", u)
func set_locked(on: bool) -> void: mat.set_shader_parameter("locked", 1.0 if on else 0.0)
func set_power(p: float) -> void: mat.set_shader_parameter("power", p)

func _process(dt: float) -> void:
	if fuse <= 0.0: return
	_t += dt; visible = _t >= wait; set_fill(clampf((_t - wait) / maxf(fuse - wait, 0.01), 0.0, 1.0))
	if _t > fuse: set_power(maxf(0.0, 1.0 - (_t - fuse) * 5.0))
	if _t > fuse + 0.2: queue_free()
