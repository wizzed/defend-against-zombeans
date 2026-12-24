class_name HordeView extends Node3D
## How the horde is drawn: three meshes per tier, by how large a body is on the screen, and nothing behind the camera's back.
## The simulation's workers (HordeManager._sim) pick a level for each body and write its twelve floats into their own scrap of paper (pics);
## deal() glues those together per tier and level. Local and only looks: two players see the same horde from different distances.
## LENS touches the camera (screen door, needs a discard), NEAR is the full mesh, LOW about 100 triangles, FAR a paper doll of a dozen. LOW and FAR are updated every other tick.
enum { LENS, NEAR, LOW, FAR }
const LEVELS := 4
const FLOATS := 12
const SPAN := HordeManager.CHUNK * FLOATS
## Metres at which a Shambler goes from NEAR to LOW and from LOW to FAR when the 3D picture is 540 lines high. More lines, more metres: it is the size on the screen
## that counts. Bigger bodies go later. No level comes closer than the third number.
const CUT := [26.0, 80.0]
const CUT_MIN := [22.0, 60.0]
const CUT_MAX := [70.0, 230.0]
## A level is left this much later than it is entered, in both directions.
const HOLD := 0.06
## Only what the camera faces is drawn: a cone around the corners of the picture and SPARE more, wider while we turn, since a pick holds for
## up to HOLDS seconds. Whoever turns out of the cone all the same gets a new pick at once, see jumped(). Within BACK metres everybody is drawn:
## their shadows and shoulders reach into the picture.
const BACK := 9.0
const SPARE := deg_to_rad(16.0)
const HOLDS := 0.09
const MOST := deg_to_rad(125.0)
## By the detail setting: how the meshes are called, the shaders and the two borders above. At 0 everybody is a ball with two hands, near ones too.
const SHADERS: Array[Array] = [["zombie_ball", "zombie_ball", "zombie_ball", "zombie_far"], ["zombie", "zombie_near", "zombie_near", "zombie_far"]]
const MESHES: Array[Array] = [["_ball", "_ball", "_ball", "_ball_far"], ["", "", "_low", "_far"]]
const NEARER: Array[Array] = [[0.8, 0.7], [0.65, 0.8], [1.0, 1.0], [1.3, 1.3]]

var horde: HordeManager
## [tier][level]
var mats: Array[Array] = []
var pics: Array[PackedFloat32Array] = []
## How many floats each job wrote: job * LEVELS + level.
var wrote := PackedInt32Array()
## Per tier: squared distances at which [grade * LEVELS + level] ends, below (towards us) and above, and the plain border between two.
var lo: Array[PackedFloat32Array] = []; var hi: Array[PackedFloat32Array] = []; var cut: Array[PackedFloat32Array] = []
var eye := Vector3.ZERO; var look := Vector3.FORWARD
## Cosine of the cone's half angle for this pick. The far levels may still show the pick before it.
var cone := -0.5
## Added to SPARE. Benches set it to compare.
var spare := 0.0
var _wide := MOST; var _look_was := Vector3.FORWARD; var _wide_was := MOST
var _turn := 0.0; var _seen := Vector3.FORWARD; var _seen_at := 0
## Bodies drawn per level, for tests and benches.
var drawn := PackedInt32Array([0, 0, 0, 0])
var _mm: Array[MultiMesh] = []; var _mi: Array[MultiMeshInstance3D] = []
var _lines := 0.0
var _set := {}
var _detail := -1

func setup(h: HordeManager) -> HordeView:
	horde = h; name = "HordeView"
	for t in 5:
		mats.append([]); lo.append(PackedFloat32Array()); hi.append(PackedFloat32Array()); cut.append(PackedFloat32Array())
		var d := DB.tiers[t]; var arm: Array = d.p("shoulder", [d.radius * 0.95, d.height * 0.55])
		for l in LEVELS:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			# Without this the engine measures all of them again at every upload.
			mm.custom_aabb = AABB(Vector3(-260, -20, -260), Vector3(520, 80, 520))
			var m := ShaderMaterial.new(); m.set_shader_parameter("height", d.height); m.set_shader_parameter("stride", 6.0 + d.speed * 1.1); m.set_shader_parameter("wide", d.radius)
			m.set_shader_parameter("shoulder", Vector2(arm[0], arm[1])); m.set_shader_parameter("hip", Vector2(d.radius * 0.42, 0.1)); m.set_shader_parameter("tier_color", d.color)
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.visible = false; mi.custom_aabb = mm.custom_aabb
			if l == FAR: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi); _mm.append(mm); _mi.append(mi); mats[t].append(m)
	_dress(); Settings.changed.connect(func(key: String) -> void: if key == "detail": _dress())
	return self

## Meshes and shaders for the detail setting, also in the middle of a run.
func _dress() -> void:
	var d := clampi(int(Settings.get_v("detail")), 0, 3)
	if d == _detail: return
	var style := mini(d, 1); var other := _detail < 0 or style != mini(_detail, 1); _detail = d; _measure(maxf(_lines, 540.0))
	if not other: return
	tell(&"chill", 0.38 if d == 0 else 0.65)
	for t in 5:
		for l in LEVELS:
			var path := "zombies/" + DB.tiers[t].id + String(MESHES[style][l]); var mesh := _mesh(t) if MESHES[style][l] == "" or not ModelLib.has_model(path) else _plain(ModelLib.mesh(path))
			_mm[t * LEVELS + l].mesh = mesh; mats[t][l].shader = load("res://assets/shaders/%s.gdshader" % SHADERS[style][l])

func _mesh(t: int) -> Mesh:
	var d := DB.tiers[t]
	if ModelLib.has_model("zombies/" + d.id): return ModelLib.mesh("zombies/" + d.id)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := CapsuleMesh.new(); cap.radius = d.radius; cap.height = d.height; cap.radial_segments = 10; cap.rings = 3
	var arr := cap.get_mesh_arrays(); var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(d.color); st.set_uv(Vector2(0.03, 0.0)); st.set_normal(arr[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(arr[Mesh.ARRAY_VERTEX][i] + Vector3.UP * d.height * 0.5)
	return st.commit()

## The same mesh without the import's own distance levels: ours are enough.
static func _plain(m: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count(): out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s))
	return out

func _measure(lines: float) -> void:
	_lines = lines
	for t in 5:
		var d := DB.tiers[t]; var a := PackedFloat32Array(); var b := PackedFloat32Array(); var c := PackedFloat32Array()
		for g in 4:
			var size := HordeManager.GRADE_SIZE[mini(g, 2)]; var tall := d.height / 1.7 * size; var at: Array[float] = [d.height * size * 1.1 + 3.2]
			for k in 2: at.append(clampf(CUT[k] * lines / 540.0, CUT_MIN[k], CUT_MAX[k]) * sqrt(tall) * NEARER[_detail][k])
			at[1] = maxf(at[1], at[0])
			at.append(1e6)
			for l in LEVELS: c.append(at[l] * at[l]); b.append(pow(at[l] * (1.0 + HOLD), 2.0)); a.append(pow(at[l - 1] * (1.0 - HOLD), 2.0) if l > 0 else -1.0)
		lo[t] = a; hi[t] = b; cut[t] = c

## A cut to another camera, or a leap across the map: the last tick chose its levels for a place we are no longer at.
func jumped() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var now := -cam.global_basis.z; var t := Time.get_ticks_usec(); var dt := (t - _seen_at) / 1e6
	# How fast we turn: up at once, down slowly, or a mouse that stutters would narrow the cone in between.
	if dt > 0.0005: _turn = maxf(_seen.angle_to(now) / maxf(dt, 0.004), _turn * exp(-dt * 8.0)); _seen = now; _seen_at = t
	if horde.alive_count == 0: return false
	if cam.global_position.distance_squared_to(eye) > 64.0: return true
	var need := corner(cam) + EDGE
	return minf(look.angle_to(now) + need, PI) > _wide + 0.001 or minf(_look_was.angle_to(now) + need, PI) > _wide_was + 0.001

## A body on the rim of the picture is this wide, as an angle, from BACK metres on.
const EDGE := deg_to_rad(5.0)
## Half the angle from corner to corner of what a camera shows.
static func corner(cam: Camera3D) -> float:
	if cam.projection != Camera3D.PROJECTION_PERSPECTIVE: return PI
	var s := cam.get_viewport().get_visible_rect().size; var a := tan(deg_to_rad(cam.fov) * 0.5); var r := s.x / maxf(s.y, 1.0)
	return atan(a * sqrt(1.0 + r * r)) if cam.keep_aspect == Camera3D.KEEP_HEIGHT else atan(a * sqrt(1.0 + 1.0 / (r * r)))

## Before the workers start: where we look from, and paper for each of them.
func aim(jobs: int) -> void:
	var vp := get_viewport(); var cam := vp.get_camera_3d()
	_look_was = look; _wide_was = _wide
	if cam:
		eye = cam.global_position; look = -cam.global_basis.z; var need := corner(cam) + SPARE + spare
		_wide = need + minf(_turn * HOLDS, 1.2)
		# As wide as half the world: then all of it, and nothing to check again.
		if need >= PI or _wide >= MOST and need < MOST: _wide = MOST if need < PI else PI
		cone = cos(minf(_wide, PI))
	var lines := vp.get_visible_rect().size.y * vp.scaling_3d_scale if vp is SubViewport else get_window().size.y * vp.scaling_3d_scale
	if absf(lines - _lines) > 20.0: _measure(lines)
	while pics.size() < jobs: var p := PackedFloat32Array(); p.resize(SPAN * LEVELS); pics.append(p)
	wrote.resize(jobs * LEVELS); wrote.fill(0)

## A pick for every level at once: nobody shows an older one.
func settle() -> void: _look_was = look; _wide_was = _wide

## After the workers: jobs lists [tier, from, to] of each. far: the tiers whose LOW and FAR are due, one bit each.
func deal(jobs: PackedInt32Array, far: int) -> void:
	var j := 0; var n := jobs.size() / 3; drawn[0] = 0; drawn[1] = 0
	for t in 5:
		var first := j
		while j < n and jobs[j * 3] == t: j += 1
		for l in LEVELS:
			if l >= LOW and far >> t & 1 == 0: continue
			var all := PackedFloat32Array()
			for k in range(first, j):
				var w := wrote[k * LEVELS + l]
				if w > 0: all.append_array(pics[k].slice(l * SPAN, l * SPAN + w))
			_put(t * LEVELS + l, all)
			if l < LOW and _mi[t * LEVELS + l].visible: drawn[l] += _mm[t * LEVELS + l].visible_instance_count
	for l in [LOW, FAR]:
		drawn[l] = 0
		for t in 5: if _mi[t * LEVELS + l].visible: drawn[l] += _mm[t * LEVELS + l].visible_instance_count

func _put(k: int, all: PackedFloat32Array) -> void:
	var mm := _mm[k]; var mi := _mi[k]; var n := all.size() / FLOATS
	if mi.visible != (n > 0): mi.visible = n > 0
	if n == 0: return
	# Room in steps: a new size means a new buffer on the graphics card.
	var room := mm.instance_count
	if n > room or n * 3 < room - 192: room = (n + n / 4 + 64) / 64 * 64; mm.visible_instance_count = 0; mm.instance_count = room
	all.resize(room * FLOATS); mm.buffer = all; mm.visible_instance_count = n

func clear() -> void:
	for mi in _mi: mi.visible = false

## A number every material needs, sent only when it changes.
func tell(key: StringName, v: float) -> void:
	if _set.get(key, INF) == v: return
	_set[key] = v
	for l in mats: for m: ShaderMaterial in l: m.set_shader_parameter(key, v)

## a: how far we are between the last two horde ticks. far: which tiers' LOW and FAR came with the last one; the others are one tick further on their way.
func blend(a: float, far: int) -> void:
	for t in 5:
		for l in LEVELS:
			if _mi[t * LEVELS + l].visible: mats[t][l].set_shader_parameter(&"alpha", a if l < LOW else a * 0.5 + (0.0 if far >> t & 1 else 0.5))
