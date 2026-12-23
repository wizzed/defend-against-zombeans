class_name TurretShells extends Node3D
## Lobbed shells and rockets: a flight time, a ballistic picture, then area damage on arrival.
## Used by TurretSystem and by rocketeer soldiers. Two draw calls however many are in the air.
enum Kind { MORTAR, ARTILLERY, ROCKET }
const CAP := 256
const SIZE: Array[float] = [0.75, 1.25, 0.5]
## Looks by level. The damage radius never changes, only the picture.
const GROW: Array[float] = [0.85, 1.0, 1.2]
const BLAST: Array[float] = [0.8, 0.95, 1.1]

class Shell:
	var a: Vector3; var b: Vector3
	var t := 0.0; var flight := 1.0; var arc := 8.0
	var kind := 0; var radius := 4.0; var dmg := 0.0; var peer := 0; var src := 0; var knock := 5.0
	## Building level, for the size of the trail and the blast you see.
	var lvl := 1
	## What this shell leaves alive where it lands (0..1), and how that crowd is walking. Gunners read it to pick another spot.
	var keep := 1.0; var drift := Vector3.ZERO
	## Most zombies one blast can hurt, those nearest the middle first.
	var cap := 100000

var _live: Array[Shell] = []
var _pool: Array[Shell] = []
var _body := MultiMesh.new(); var _trail := MultiMesh.new()

func _ready() -> void:
	_setup(_body, _shell_mesh(), ModelLib.material("M_vcol"))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false; m.disable_receive_shadows = true
	_setup(_trail, _trail_mesh(), m)

func _setup(mm: MultiMesh, mesh: Mesh, mat: Material) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = CAP; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-260, -30, -260), Vector3(520, 200, 520))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func live() -> Array[Shell]: return _live
func count() -> int: return _live.size()

func launch(from: Vector3, to: Vector3, flight: float, arc: float, kind: Kind, radius: float, dmg: float, src: int, peer := 0, knock := 5.0, lvl := 1) -> Shell:
	var s: Shell = Shell.new() if _pool.is_empty() else _pool.pop_back()
	s.a = from; s.b = to; s.t = 0.0; s.flight = flight; s.arc = arc; s.kind = kind
	s.radius = radius; s.dmg = dmg; s.src = src; s.peer = peer; s.knock = knock
	s.lvl = clampi(lvl, 1, 3); s.keep = 1.0; s.drift = Vector3.ZERO; s.cap = 100000
	_live.append(s)
	return s

## Direction a barrel must point to throw this arc.
static func launch_dir(from: Vector3, to: Vector3, arc: float) -> Vector3:
	return (to - from + Vector3.UP * arc * 4.0).normalized()

func step(dt: float) -> void:
	if _live.is_empty():
		if _body.visible_instance_count > 0: _body.visible_instance_count = 0; _trail.visible_instance_count = 0
		return
	var k := 0
	while k < _live.size():
		var s := _live[k]
		s.t += dt / s.flight
		if s.t >= 1.0:
			_live[k] = _live[-1]; _live.pop_back(); _pool.append(s)
			_land(s)
		else: k += 1
	var n := mini(_live.size(), CAP)
	_body.visible_instance_count = n; _trail.visible_instance_count = n
	for i in n:
		var s := _live[i]; var u := s.t
		var d := s.b - s.a
		var p := s.a + d * u + Vector3.UP * (4.0 * s.arc * u * (1.0 - u))
		var v := d + Vector3.UP * (4.0 * s.arc * (1.0 - 2.0 * u))
		var bs := _look(v)
		var z := SIZE[s.kind] * GROW[s.lvl - 1]
		_body.set_instance_transform(i, Transform3D(bs.scaled_local(Vector3.ONE * z), p))
		# The trail grows out of the barrel instead of popping in behind it.
		var speed := v.length() / s.flight
		_trail.set_instance_transform(i, Transform3D(bs.scaled_local(Vector3(z, z, clampf(speed * (0.12 + 0.04 * s.lvl), 1.0, 14.0) * clampf(u * 6.0, 0.05, 1.0))), p))

static func _look(v: Vector3) -> Basis:
	var up := Vector3.UP if absf(v.x) + absf(v.z) > 0.01 else Vector3.RIGHT
	return Basis.looking_at(v, up)

func _land(s: Shell) -> void:
	var h := Game.horde
	if h and Game.turrets and Game.turrets.audit: Game.turrets.audited("artillery" if s.kind == Kind.ARTILLERY else ("mortar" if s.kind == Kind.MORTAR else "rocket"), s.b, s.radius, _burst.bind(h, s))
	elif h: _burst(h, s)
	if Game.fx:
		var see: float = s.radius * BLAST[s.lvl - 1]
		Game.fx.explosion(s.b, see, &"shell" if s.kind != Kind.ROCKET else &"fire")
		if s.lvl >= 3 and s.kind != Kind.ROCKET: Game.fx.shockwave(s.b, see * 1.7, Color(1.0, 0.72, 0.34), 0.45)
		if s.kind == Kind.ARTILLERY: Game.fx.shake(0.35, s.b)
	Audio.play_at([&"explosion_medium", &"explosion_big", &"explosion_small"][s.kind], s.b)

## The blast throws everybody about, but only the nearest s.cap are hurt.
static func _burst(h: HordeManager, s: Shell) -> void:
	var ids := h.in_radius(s.b, s.radius)
	if ids.size() <= s.cap: h.damage_area(s.b, s.radius, s.dmg, s.src, s.peer, 0.5, 0.0, s.knock); return
	var far := PackedFloat32Array(); far.resize(ids.size())
	for k in ids.size():
		var dx := h.px[ids[k]] - s.b.x; var dz := h.pz[ids[k]] - s.b.z; far[k] = dx * dx + dz * dz
	var row := far.duplicate(); row.sort(); var edge := row[s.cap]
	for k in ids.size():
		var d := sqrt(far[k]) + 0.01; var i := ids[k]
		if s.knock > 0.0: h.push(i, (h.px[i] - s.b.x) / d * s.knock, (h.pz[i] - s.b.z) / d * s.knock)
		if far[k] < edge: h.damage(i, s.dmg * (1.0 - 0.5 * d / s.radius), 0, s.src, s.peer)
	for b in h.bigs:
		if b and not b.dead and Vector2(b.global_position.x - s.b.x, b.global_position.z - s.b.z).length() < s.radius + b.radius: h.damage(b.horde_id, s.dmg, 0, s.src, s.peer)

# ---------------------------------------------------------------- meshes

static func _ring(st: SurfaceTool, prof: Array, seg: int) -> void:
	# prof: [radius, z, color]. Nose is -Z.
	for k in prof.size() - 1:
		var p: Array = prof[k]; var q: Array = prof[k + 1]
		for i in seg:
			var a := TAU * i / seg; var b := TAU * (i + 1) / seg
			var v := [Vector3(cos(a) * p[0], sin(a) * p[0], p[1]), Vector3(cos(b) * p[0], sin(b) * p[0], p[1]), Vector3(cos(b) * q[0], sin(b) * q[0], q[1]), Vector3(cos(a) * q[0], sin(a) * q[0], q[1])]
			var c := [p[2], p[2], q[2], q[2]]
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[j]); st.set_normal(Vector3(v[j].x, v[j].y, 0.001).normalized()); st.add_vertex(v[j])

static func _shell_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color("e8423a"); var gun := Color("4a5160"); var cream := Color("fbf5ea"); var brass := Color("e2b04a")
	_ring(st, [[0.0, -0.62, red], [0.16, -0.5, red], [0.26, -0.28, red], [0.28, -0.2, cream], [0.29, -0.08, cream], [0.29, -0.06, gun], [0.29, 0.34, gun], [0.32, 0.36, brass], [0.3, 0.46, brass], [0.0, 0.48, brass]], 10)
	return st.commit()

static func _trail_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring(st, [[0.24, 0.1, Color(1, 0.82, 0.45, 0.85)], [0.2, 0.3, Color(1, 0.95, 0.85, 0.5)], [0.1, 0.65, Color(1, 0.97, 0.92, 0.22)], [0.0, 1.0, Color(1, 1, 1, 0.0)]], 8)
	return st.commit()
