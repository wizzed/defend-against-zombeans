class_name RoundHandsRig extends Node3D
## Two round floating hands and whatever they hold. No skeleton, no animation files:
## every motion is a spring or a short keyframe track layered on a resting pose.
## Lives under the camera, so all positions are in view space (-Z is forward).
const FOV := 60.0
const HAND_R := 0.105
const VM := preload("res://assets/shaders/viewmodel.gdshader")
const HOLO := preload("res://assets/shaders/hologram.gdshader")
const SCOPE := preload("res://assets/shaders/scope.gdshader")

## Critically damped-ish vector spring.
class Spring:
	var x := Vector3.ZERO; var v := Vector3.ZERO; var k := 200.0; var d := 20.0
	func _init(stiff: float, damp: float) -> void: k = stiff; d = damp
	func step(dt: float, to := Vector3.ZERO) -> Vector3:
		var n := maxi(1, ceili(dt / 0.006)); var h := dt / n
		for i in n: v += ((to - x) * k - v * d) * h; x += v * h
		return x

## One thing being held, plus its moving parts.
class Held:
	var root: Node3D; var model: Node3D
	var muzzle := Vector3(0, 0.1, -0.4); var hand_r := Vector3(0, -0.06, 0.01); var hand_l := Vector3(-0.03, -0.02, -0.3)
	var top := 0.2; var length := 0.5
	var pump: Node3D; var cylinder: Node3D; var barrels: Node3D; var glow: Node3D; var core: Node3D; var halo: Node3D
	var lamp: ShaderMaterial; var lamp_e := 1.0
	var pump_z := 0.0; var rockets: Array[Node3D] = []; var tubes: Array[Vector3] = []
	var flash: MeshInstance3D
	var kick := Spring.new(330.0, 24.0); var twist := Spring.new(270.0, 20.0)

## Resting pose by category: position, rotation in degrees.
const POSE := {
	"sidearm": [Vector3(0.215, -0.235, -0.60), Vector3(1.5, 4.0, 0.0)],
	"smg": [Vector3(0.225, -0.245, -0.60), Vector3(1.0, 4.5, 0.0)],
	"shotgun": [Vector3(0.225, -0.25, -0.58), Vector3(1.5, 5.0, 0.0)],
	"rifle": [Vector3(0.225, -0.25, -0.60), Vector3(1.0, 5.0, 0.0)],
	"spray": [Vector3(0.24, -0.26, -0.60), Vector3(1.0, 5.0, 0.0)],
	"heavy": [Vector3(0.25, -0.29, -0.64), Vector3(1.0, 5.0, 0.0)],
	"energy": [Vector3(0.25, -0.27, -0.64), Vector3(1.0, 5.0, 0.0)],
	"dual": [Vector3(0.26, -0.24, -0.62), Vector3(1.0, 4.0, -3.0)],
}
## Big silhouettes sit lower and further out so they never eat the view.
const NUDGE := {"rocketpod": Vector3(0.075, -0.08, -0.10), "minigun": Vector3(0.02, -0.02, -0.06), "laserchain": Vector3(0.02, -0.04, -0.06), "sniper": Vector3(0.02, -0.05, -0.07), "marksman": Vector3(0.01, -0.03, -0.04),
	"railgun": Vector3(0.06, -0.075, -0.06), "arccannon": Vector3(0.02, -0.03, -0.06), "pulsedmr": Vector3(0.01, -0.03, -0.04), "flamethrower": Vector3(0.02, -0.02, -0.04),
	"autoflak": Vector3(0.02, -0.03, -0.03), "grenadelauncher": Vector3(0.02, -0.035, -0.03)}
## First person only: big guns are held smaller, so that they frame the target and do not stand in front of it.
const SIZE := {"minigun": 0.70, "laserchain": 0.70, "rocketpod": 0.66, "railgun": 0.78, "arccannon": 0.80, "plasmasmgs": 0.74, "revolvers": 0.9, "flamethrower": 0.88, "autoflak": 0.9, "grenadelauncher": 0.88}
## On top of that every gun is held smaller, and pulled back toward the hip while it is not aimed: the view belongs to the horde.
var trim := 0.76; var back := Vector3(0.05, -0.062, 0.07)
const HAND_SIZE := 0.84
const GADGET_POSE := {
	"wrench": [Vector3(0.27, -0.27, -0.58), Vector3(8, 14, -14)],
	"frag": [Vector3(0.25, -0.13, -0.58), Vector3(10, -28, -6)],
	"flare": [Vector3(0.25, -0.22, -0.58), Vector3(-12, 0, -14)],
	"orbital": [Vector3(0.24, -0.24, -0.60), Vector3(2, 8, 0)],
	"decoy": [Vector3(0.02, -0.33, -0.72), Vector3(12, 172, 0)],
	"cryomine": [Vector3(0.02, -0.21, -0.70), Vector3(24, 0, 0)],
}

## Reload tracks. Each key: [time 0..1, gun offset, gun degrees, left hand in gun space or null
## for its rest spot, prop shown]. Extra list: [time, kick back, kick degrees].
const R := null
const TRACKS := {
	"mag": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.14, Vector3(-0.05, 0.05, 0.03), Vector3(16, 14, -26), Vector3(-0.02, -0.17, -0.10), 1],
		[0.24, Vector3(-0.05, 0.06, 0.03), Vector3(18, 14, -28), Vector3(-0.05, -0.24, -0.09), 1], [0.38, Vector3(-0.05, 0.05, 0.03), Vector3(15, 12, -24), Vector3(-0.16, -0.62, 0.10), 0],
		[0.40, Vector3(-0.05, 0.05, 0.03), Vector3(15, 12, -24), Vector3(-0.16, -0.62, 0.10), 1], [0.56, Vector3(-0.05, 0.05, 0.03), Vector3(17, 13, -27), Vector3(-0.04, -0.27, -0.09), 1],
		[0.63, Vector3(-0.05, 0.075, 0.03), Vector3(20, 13, -26), Vector3(-0.01, -0.14, -0.10), 0], [0.76, Vector3(-0.02, 0.01, 0.0), Vector3(2, 10, 14), Vector3(-0.09, 0.15, -0.02), 0],
		[0.84, Vector3(-0.02, 0.0, 0.03), Vector3(4, 10, 12), Vector3(-0.10, 0.15, 0.10), 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.63, -0.02, 7.0], [0.85, 0.05, -5.0]]],
	"twirl": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.16, Vector3(0.0, -0.05, 0.05), Vector3(38, 0, -14), R, 0], [0.30, Vector3(0.0, -0.09, 0.05), Vector3(46, 0, -18), R, 0],
		[0.72, Vector3(0.0, 0.05, 0.0), Vector3(-374, 0, 4), R, 0], [0.82, Vector3(0.0, 0.03, 0.0), Vector3(-352, 0, 0), R, 0], [1.0, Vector3.ZERO, Vector3(-360, 0, 0), R, 0]],
		[[0.16, 0.03, 6.0], [0.82, 0.03, 5.0]]],
	"dual": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.18, Vector3(-0.03, 0.05, 0.02), Vector3(28, 12, 26), R, 0], [0.38, Vector3(-0.02, -0.42, 0.12), Vector3(-10, 10, 10), R, 0],
		[0.52, Vector3(-0.02, -0.42, 0.12), Vector3(-10, 10, 10), R, 0], [0.72, Vector3(-0.05, 0.07, 0.0), Vector3(20, 14, 22), R, 0], [0.80, Vector3(-0.09, 0.05, 0.0), Vector3(10, 16, 14), R, 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.79, 0.04, 9.0]]],
	"shells": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.12, Vector3(-0.05, 0.06, 0.04), Vector3(14, 16, -34), Vector3(-0.18, -0.30, 0.0), 1],
		[0.21, Vector3(-0.05, 0.07, 0.04), Vector3(16, 16, -36), Vector3(-0.02, -0.02, -0.16), 1], [0.25, Vector3(-0.05, 0.07, 0.04), Vector3(15, 16, -36), Vector3(-0.02, 0.0, -0.22), 0],
		[0.35, Vector3(-0.05, 0.06, 0.04), Vector3(14, 16, -34), Vector3(-0.18, -0.30, 0.0), 1], [0.44, Vector3(-0.05, 0.07, 0.04), Vector3(16, 16, -36), Vector3(-0.02, -0.02, -0.16), 1],
		[0.48, Vector3(-0.05, 0.07, 0.04), Vector3(15, 16, -36), Vector3(-0.02, 0.0, -0.22), 0], [0.58, Vector3(-0.05, 0.06, 0.04), Vector3(14, 16, -34), Vector3(-0.18, -0.30, 0.0), 1],
		[0.67, Vector3(-0.05, 0.07, 0.04), Vector3(16, 16, -36), Vector3(-0.02, -0.02, -0.16), 1], [0.71, Vector3(-0.05, 0.07, 0.04), Vector3(15, 16, -36), Vector3(-0.02, 0.0, -0.22), 0],
		[0.82, Vector3(-0.02, 0.03, 0.0), Vector3(6, 6, 0), R, 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.24, -0.012, 3.0], [0.47, -0.012, 3.0], [0.70, -0.012, 3.0], [0.88, 0.05, 8.0]]],
	"break": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.16, Vector3(-0.06, 0.03, 0.05), Vector3(-34, 12, -10), Vector3(-0.05, -0.02, -0.34), 0], [0.26, Vector3(-0.06, 0.05, 0.05), Vector3(-38, 12, -12), Vector3(-0.16, -0.34, 0.12), 1],
		[0.50, Vector3(-0.06, 0.05, 0.05), Vector3(-38, 12, -12), Vector3(-0.03, 0.26, 0.04), 1], [0.60, Vector3(-0.06, 0.04, 0.05), Vector3(-36, 12, -12), Vector3(-0.02, 0.18, -0.06), 0],
		[0.76, Vector3(-0.04, 0.05, 0.04), Vector3(-34, 10, -10), Vector3(-0.03, -0.05, -0.34), 0], [0.86, Vector3(-0.02, 0.06, 0.0), Vector3(14, 6, 4), R, 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.15, 0.03, -8.0], [0.59, -0.01, -4.0], [0.85, 0.04, 12.0]]],
	"tank": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.15, Vector3(-0.07, 0.04, 0.02), Vector3(10, 26, -16), Vector3(-0.08, 0.22, -0.06), 0], [0.24, Vector3(-0.07, 0.05, 0.02), Vector3(12, 26, -20), Vector3(-0.13, 0.24, 0.02), 1],
		[0.40, Vector3(-0.07, 0.02, 0.02), Vector3(8, 24, -14), Vector3(-0.40, -0.40, 0.14), 1], [0.58, Vector3(-0.07, 0.03, 0.02), Vector3(8, 24, -16), Vector3(-0.13, 0.25, 0.02), 1],
		[0.68, Vector3(-0.07, 0.01, 0.02), Vector3(6, 26, -18), Vector3(-0.07, 0.20, -0.06), 0], [0.78, Vector3(-0.07, 0.02, 0.02), Vector3(6, 26, -12), Vector3(-0.10, 0.21, 0.0), 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.23, -0.01, 6.0], [0.67, 0.0, -9.0], [0.78, 0.01, 4.0]]],
	"drum": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.13, Vector3(-0.08, 0.04, 0.05), Vector3(12, 24, -20), Vector3(-0.13, -0.10, -0.24), 0], [0.24, Vector3(-0.08, 0.05, 0.05), Vector3(14, 24, -24), Vector3(-0.20, -0.18, -0.22), 1],
		[0.38, Vector3(-0.08, 0.02, 0.05), Vector3(10, 22, -18), Vector3(-0.34, -0.55, 0.05), 1], [0.58, Vector3(-0.08, 0.03, 0.05), Vector3(12, 24, -22), Vector3(-0.22, -0.18, -0.22), 1],
		[0.66, Vector3(-0.07, 0.05, 0.05), Vector3(15, 22, -18), Vector3(-0.12, -0.10, -0.24), 0], [0.76, Vector3(-0.05, 0.02, 0.03), Vector3(4, 16, 4), Vector3(-0.12, 0.20, -0.10), 0], [0.84, Vector3(-0.04, 0.0, 0.05), Vector3(6, 14, 2), Vector3(-0.12, 0.20, 0.06), 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.66, -0.02, 8.0], [0.85, 0.05, -6.0]]],
	"rockets": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.12, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(-0.30, -0.25, -0.40), 1], [0.22, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(-0.09, 0.24, -0.80), 1], [0.27, Vector3(-0.10, -0.02, 0.12), Vector3(18, 22, -10), Vector3(-0.09, 0.24, -0.70), 0],
		[0.36, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(-0.30, -0.25, -0.40), 1], [0.46, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(0.0, 0.24, -0.80), 1], [0.51, Vector3(-0.10, -0.02, 0.12), Vector3(18, 22, -10), Vector3(0.0, 0.24, -0.70), 0],
		[0.60, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(-0.30, -0.25, -0.40), 1], [0.70, Vector3(-0.10, -0.02, 0.10), Vector3(20, 22, -10), Vector3(-0.06, 0.12, -0.80), 1], [0.76, Vector3(-0.10, -0.02, 0.13), Vector3(17, 22, -10), Vector3(-0.06, 0.12, -0.68), 0],
		[1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.27, 0.03, 4.0], [0.51, 0.03, 4.0], [0.76, 0.05, 6.0]]],
	"cell": [[[0.0, Vector3.ZERO, Vector3.ZERO, R, 0], [0.16, Vector3(-0.07, 0.02, 0.05), Vector3(4, 20, 22), Vector3(-0.10, 0.24, -0.30), 0], [0.26, Vector3(-0.07, 0.02, 0.05), Vector3(2, 20, 24), Vector3(-0.16, 0.36, -0.26), 1], [0.40, Vector3(-0.07, 0.0, 0.05), Vector3(4, 20, 20), Vector3(-0.42, -0.36, 0.0), 1],
		[0.60, Vector3(-0.07, 0.02, 0.05), Vector3(2, 20, 24), Vector3(-0.12, 0.38, -0.28), 1], [0.70, Vector3(-0.07, -0.01, 0.05), Vector3(-3, 20, 22), Vector3(-0.06, 0.24, -0.30), 0], [0.80, Vector3(-0.05, 0.01, 0.03), Vector3(2, 12, 10), Vector3(-0.08, 0.27, -0.30), 0], [1.0, Vector3.ZERO, Vector3.ZERO, R, 0]],
		[[0.69, 0.0, -9.0]]],
}
const TRACK_OF := {"revolvers": "twirl", "plasmasmgs": "dual", "pump": "shells", "doublebarrel": "break", "autoflak": "drum", "flamethrower": "tank", "cryo": "tank", "acidhose": "tank",
	"grenadelauncher": "drum", "minigun": "drum", "rocketpod": "rockets", "railgun": "cell", "pulsedmr": "cell", "laserchain": "cell"}
const PROP_OF := {"shells": ["tube", "e8423a"], "break": ["tube", "e8423a"], "tank": ["tank", "e8423a"], "drum": ["drum", "5b5560"], "rockets": ["rocket", "e8423a"], "cell": ["cell", "7fe8ff"], "mag": ["mag", "4a4550"]}

var player: PlayerController
var gun := Held.new()
var off := Held.new()
var dual := false
var item := ""
var is_gadget := false
var hand_r: Node3D
var hand_l: Node3D
var holo: Node3D

var _next := ""; var _swap := 0.0; var _swapped := true
var _pose := Vector3(0.22, -0.6, -0.6); var _rot := Vector3.ZERO; var _blend_sprint := 0.0; var _blend_relax := 0.0; var _blend_build := 0.0
var _sway := Spring.new(120.0, 15.0); var _bump := Spring.new(150.0, 14.0)
var _hl := Spring.new(900.0, 52.0); var _hr := Spring.new(1600.0, 70.0)
var _t := 0.0; var _idle := 0.0
var _track: Array = []; var _events: Array = []; var _rt := 0.0; var _rdur := 0.0; var _ev := 0; var _lift := 0.0
var _pump_t := 9.0; var _cyl := 0.0; var _cyl_to := 0.0; var _bar := 0.0
var _flash_t := 0.0; var _light: OmniLight3D
var _prop: Node3D; var _prop_kind := ""
var _swing := 9.0; var _toss := 9.0; var _grab := 9.0; var _clap := 9.0; var _toss_body: Node3D; var _hide_item := 0.0
var _holo_id := ""; var _holo_h := 0.1
var _scope: ColorRect
static var _mats := {}
static var _star: ArrayMesh

func setup(p: PlayerController) -> void:
	player = p
	for h: Held in [gun, off]:
		h.root = Node3D.new(); add_child(h.root)
		h.flash = MeshInstance3D.new(); h.flash.mesh = _star_mesh(); h.flash.visible = false; h.flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new(); m.shader = VM; m.set_shader_parameter("emission_strength", 1.3); h.flash.material_override = m
		h.root.add_child(h.flash)
	hand_r = _make_hand(false); hand_l = _make_hand(true)
	_light = OmniLight3D.new(); _light.omni_range = 9.0; _light.light_energy = 0.0; _light.position = Vector3(0.15, 0.05, -1.2); add_child(_light)
	var layer := CanvasLayer.new(); layer.layer = -1; add_child(layer)
	_scope = ColorRect.new(); _scope.set_anchors_preset(Control.PRESET_FULL_RECT); _scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new(); sm.shader = SCOPE; _scope.material = sm; _scope.visible = false; layer.add_child(_scope)
	refresh_colors()

func _make_hand(mirror: bool) -> Node3D:
	var n: Node3D
	if ModelLib.has_model("characters/hand"): n = ModelLib.make("characters/hand")
	else:
		n = Node3D.new(); var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = HAND_R; s.height = HAND_R * 2.0; mi.mesh = s
		var m := StandardMaterial3D.new(); m.albedo_color = Color("ffe0b0"); mi.material_override = m; n.add_child(mi)
	if mirror:
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): _mirror(mi)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.scale *= HAND_SIZE
	_dress(n); add_child(n)
	return n

## A real mirrored mesh. Negative scale would turn the normals inside out.
static func _mirror(mi: MeshInstance3D) -> void:
	var out := ArrayMesh.new(); var mats: Array[Material] = []
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		for ch: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			var v: PackedVector3Array = a[ch]
			for i in v.size(): v[i].x = -v[i].x
			a[ch] = v
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3): var q := ix[i]; ix[i] = ix[i + 1]; ix[i + 1] = q
		a[Mesh.ARRAY_INDEX] = ix; a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); mats.append(mi.get_active_material(s))
	mi.mesh = out
	for s in mats.size(): mi.set_surface_override_material(s, mats[s])

func refresh_colors() -> void:
	# The mesh is painted peach, so the default color is a plain white tint.
	var k := clampi(int(Settings.get_v("hand_color")), 0, PlayerController.HAND_COLORS.size() - 1)
	var c := Color.WHITE if k == 0 else PlayerController.HAND_COLORS[k]
	for h in [hand_r, hand_l]:
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false): mi.set_instance_shader_parameter("tint", c)

# ---------------------------------------------------------------- materials

## Swap shared world materials for first-person twins, once per material.
static func _dress(n: Node, over: Material = null) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		if over: mi.material_override = over; continue
		if mi.material_override: mi.material_override = _twin(mi.material_override)
		else:
			for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, _twin(mi.get_active_material(s)))

static func _twin(m: Material) -> Material:
	if m == null: return null
	if _mats.has(m): return _mats[m]
	var t: Material
	if m is ShaderMaterial:
		var sm := ShaderMaterial.new(); sm.shader = VM; sm.set_shader_parameter("view_fov", FOV)
		for k in ["roughness", "metallic", "emission_strength"]:
			var v = m.get_shader_parameter(k)
			if v != null: sm.set_shader_parameter(k, v)
		t = sm
	else:
		t = m.duplicate()
		if t is BaseMaterial3D: t.use_fov_override = true; t.fov_override = FOV; t.use_z_clip_scale = true; t.z_clip_scale = 0.2
	_mats[m] = t
	return t

static func _star_mesh() -> ArrayMesh:
	if _star: return _star
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spikes: Array[Vector3] = [Vector3(0, 0, -1.7)]
	for k in 6: var a := TAU * k / 6.0; spikes.append(Vector3(cos(a), sin(a), -0.35) * (1.0 if k % 2 == 0 else 0.66))
	for s in spikes:
		var d := s.normalized(); var u := d.cross(Vector3(0.3, 1, 0.2)).normalized(); var w := d.cross(u)
		for k in 4:
			var a := TAU * k / 4.0; var b := TAU * (k + 1) / 4.0
			for v: Vector3 in [(u * cos(a) + w * sin(a)) * 0.26, s, (u * cos(b) + w * sin(b)) * 0.26]:
				st.set_color(Color(1, 1, 1) if v != s else Color(1, 0.75, 0.45)); st.set_normal(d); st.add_vertex(v)
	_star = st.commit()
	return _star

# ---------------------------------------------------------------- what is in hand

## Dip, swap models out of sight, rise.
func show_item(id: String) -> void:
	_next = id; _swap = 0.0; _swapped = false
	reload_cancel()
	if item == "": _mount()

func _mount() -> void:
	_swapped = true; item = _next
	for h: Held in [gun, off]:
		if h.model: h.model.queue_free(); h.model = null
		h.rockets.clear(); h.tubes.clear(); h.pump = null; h.cylinder = null; h.barrels = null; h.glow = null; h.core = null; h.halo = null; h.lamp = null
	var w := DB.weapon(item)
	is_gadget = w == null
	dual = w != null and bool(w.p("dual", false))
	if item == "": return
	_load(gun)
	if dual: _load(off)
	off.root.visible = dual
	_cyl = 0.0; _cyl_to = 0.0; _pump_t = 9.0; _hide_item = 0.0

func _load(h: Held) -> void:
	h.model = GadgetSystem.make_body(item) if is_gadget else ModelLib.make("weapons/" + item, Vector3(0.1, 0.14, 0.6), Color("8a7f8c"))
	h.root.add_child(h.model)
	h.muzzle = _spot(h.model, "Muzzle", Vector3(0, 0.1, -0.5))
	h.hand_r = _spot(h.model, "HandR", Vector3(0, -0.06, 0.01)); h.hand_l = _spot(h.model, "HandL", Vector3(-0.03, -0.02, -0.3))
	h.pump = h.model.find_child("Pump", true, false); h.cylinder = h.model.find_child("Cylinder", true, false)
	h.barrels = h.model.find_child("Barrels", true, false)
	if h.barrels == null: h.barrels = h.model.find_child("Spin", true, false)
	h.glow = h.model.find_child("Glow", true, false); h.core = h.model.find_child("Core", true, false)
	if h.pump: h.pump_z = h.pump.position.z
	for k in 4:
		var r := h.model.find_child("Rocket%d" % (k + 1), true, false)
		if r: h.rockets.append(r); h.tubes.append(_spot(h.model, "Muzzle%d" % (k + 2), h.muzzle))
	h.top = 0.0; h.length = 0.3
	for mi: MeshInstance3D in h.model.find_children("*", "MeshInstance3D", true, false):
		var bb := mi.get_aabb(); h.top = maxf(h.top, bb.end.y + mi.position.y); h.length = maxf(h.length, -(bb.position.z + mi.position.z))
	# Trim goes on last: aiming height is measured on the bare gun.
	if not is_gadget: h.halo = WeaponKit.dress(h.model, item, player.weapons.level(item))
	var k: float = SIZE.get(item, 1.0) * (1.0 if is_gadget else trim)
	h.model.scale = Vector3.ONE * k; h.muzzle *= k; h.hand_r *= k; h.hand_l *= k; h.top *= k; h.length *= k
	for i in h.tubes.size(): h.tubes[i] *= k
	_dress(h.model)
	# The burst pistol has three lights on its back that look like rounds left, and it never runs dry. They say "ready" instead.
	if item == "autopistol":
		for mi: MeshInstance3D in h.model.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				if mi.get_active_material(s) == _twin(ModelLib.material("M_glow")):
					h.lamp = mi.get_active_material(s).duplicate(); mi.set_surface_override_material(s, h.lamp)

static func _spot(m: Node, n: String, fallback: Vector3) -> Vector3:
	var x: Node3D = m.find_child(n, true, false)
	return x.position if x else fallback

## Where shots should appear to start, in world space. The gun is drawn with its own field of
## view, so the point is moved to match what is on screen.
func muzzle_pos(left := false) -> Vector3:
	var h := off if left and dual else gun
	var at := h.muzzle
	# The pod fires from whichever tube just emptied.
	if not h.tubes.is_empty(): at = h.tubes[clampi(int(player.weapons.ammo.get(item, 0)), 0, h.tubes.size() - 1)]
	var p := h.root.transform * at
	var cam := player.camera
	if player.weapons.scoped(): p = Vector3(0.0, -0.12, -0.9)
	var r := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(FOV) * 0.5)
	return cam.global_transform * Vector3(p.x * r, p.y * r, p.z)

# ---------------------------------------------------------------- impulses

func add_sway(rel: Vector2) -> void:
	_sway.v += Vector3(-rel.x, rel.y, -rel.x) * 0.011
	_sway.v = _sway.v.limit_length(3.2)
func jump() -> void: _bump.v += Vector3(0, -0.75, 0)
func land(hit: float) -> void: _bump.v += Vector3(0, -1.5, 0.25) * hit
func dash() -> void: _bump.v += Vector3(0, -0.4, 1.7)
func flinch() -> void: gun.twist.v += Vector3(-50, randf_range(-50, 50), randf_range(-60, 60))
func slam() -> void: _clap = 0.0
func grab() -> void: _grab = 0.0
func wrench_swing() -> void: _swing = 0.0
func vent() -> void: gun.twist.v += Vector3(220, 0, 90); gun.kick.v += Vector3(0, 0.6, 0.6)
func build_changed() -> void: _holo_id = "\u0001"

func toss(id: String) -> void:
	_toss = 0.0
	if _toss_body: _toss_body.queue_free()
	_toss_body = GadgetSystem.make_body(id); _dress(_toss_body); hand_l.add_child(_toss_body) if not is_gadget else hand_r.add_child(_toss_body)
	_toss_body.position = Vector3(0, 0.12, -0.04); _toss_body.visible = not is_gadget
	if is_gadget: _hide_item = 0.55

func fire(id: String, f: Array, left: bool) -> void:
	var h := off if left and dual else gun
	_idle = 0.0
	var w := player.weapons.data(id); var heft: float = WeaponController.HEFT.get(id, 0.3)
	var a := lerpf(1.0, 0.55, player.weapons.aim) * (1.1 + 0.3 * heft)
	h.kick.x += Vector3(randf_range(-0.12, 0.12) * f[0], f[0] * 0.18, f[0]) * a
	h.kick.v += Vector3(0, 0, f[0] * 6.0) * a
	h.twist.x += Vector3(f[1] * 0.55, randf_range(-0.22, 0.22) * f[1], randf_range(-0.3, 0.3) * f[1]) * a
	h.twist.v += Vector3(f[1] * 9.0, 0, 0) * a
	h.kick.x = h.kick.x.limit_length(0.30); h.twist.x = h.twist.x.limit_length(38.0)
	_hl.v += Vector3(-0.2, 0.3, 1.2) * f[0] * 3.0
	if h.pump: _pump_t = -0.10
	if h.cylinder: _cyl_to += 60.0
	var col := WeaponController.shot_color(w); var big := 1.12 + 0.09 * (w.mk - 1)
	if w.mode != "spray":
		_flash_t = 0.05 + 0.02 * heft; h.flash.visible = true; h.flash.position = h.muzzle
		h.flash.rotation = Vector3(0, 0, randf() * TAU); h.flash.scale = Vector3.ONE * 0.105 * float(f[4 + 1]) * randf_range(0.85, 1.2) * big * FXManager.star()
		h.flash.set_instance_shader_parameter("tint", col)
		_light.light_color = col; _light.light_energy = minf((1.7 + 0.8 * heft) * float(f[5]) * big, 4.0) * FXManager.soft()
	else: _light.light_color = col; _light.light_energy = (1.7 + 0.25 * sin(Time.get_ticks_msec() * 0.015)) * FXManager.soft()

# ---------------------------------------------------------------- reload

func reload(id: String, time: float) -> void:
	var name_ := String(TRACK_OF.get(id, "mag"))
	_track = TRACKS[name_][0]; _events = TRACKS[name_][1]; _rt = 0.0; _rdur = time; _ev = 0
	if _prop: _prop.queue_free(); _prop = null
	if PROP_OF.has(name_):
		_prop_kind = PROP_OF[name_][0]
		var c := Color(PROP_OF[name_][1])
		if id == "cryo": c = Color("8fdcff")
		elif id == "acidhose": c = Color("a8f04a")
		_prop = _make_prop(_prop_kind, c); hand_l.add_child(_prop); _prop.visible = false

func reload_cancel() -> void:
	_track = []; _rdur = 0.0
	if _prop: _prop.visible = false

func _make_prop(kind: String, c: Color) -> Node3D:
	var n := Node3D.new(); var brass := Color("d9a53a"); var dark := Color("3a333c")
	match kind:
		"mag": GadgetSystem._part(n, GadgetSystem._box(0.05, 0.17, 0.08), c, Vector3(0.0, 0.13, 0)); GadgetSystem._part(n, GadgetSystem._box(0.058, 0.03, 0.09), Color("ffc93c"), Vector3(0, 0.06, 0))
		"tube":
			for x: float in [-0.03, 0.03]: GadgetSystem._part(n, GadgetSystem._tin(0.026, 0.10), c, Vector3(x, 0.13, -0.02)); GadgetSystem._part(n, GadgetSystem._tin(0.028, 0.03), brass, Vector3(x, 0.08, -0.02))
		"tank":
			GadgetSystem._part(n, GadgetSystem._tin(0.062, 0.17), c, Vector3(0, 0.16, 0)); GadgetSystem._part(n, GadgetSystem._tin(0.066, 0.03), Color("ffc93c"), Vector3(0, 0.19, 0))
			GadgetSystem._part(n, GadgetSystem._tin(0.045, 0.03), dark, Vector3(0, 0.255, 0)); GadgetSystem._part(n, GadgetSystem._tin(0.022, 0.05), Color("d9a53a"), Vector3(0, 0.285, 0))
		"drum":
			GadgetSystem._part(n, GadgetSystem._tin(0.11, 0.11), c, Vector3(0, 0.14, 0)); GadgetSystem._part(n, GadgetSystem._tin(0.115, 0.03), Color("ffc93c"), Vector3(0, 0.14, 0))
		"rocket": var b := GadgetSystem.make_body("rocketpod"); b.scale = Vector3.ONE * 0.42; b.position = Vector3(0, 0.05, -0.14); n.add_child(b)
		"cell":
			GadgetSystem._part(n, GadgetSystem._box(0.08, 0.13, 0.08), c, Vector3(0, 0.15, 0)); GadgetSystem._part(n, GadgetSystem._box(0.09, 0.03, 0.09), dark, Vector3(0, 0.09, 0)); GadgetSystem._part(n, GadgetSystem._box(0.09, 0.03, 0.09), dark, Vector3(0, 0.215, 0))
			var m: StandardMaterial3D = n.get_child(0).material_override; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 1.6
	_dress(n)
	return n

## Sample the reload track: [gun offset, gun degrees, hand spot or null, blend from rest 0..1, prop].
func _sample(t: float) -> Array:
	var i := 0
	while i < _track.size() - 2 and _track[i + 1][0] <= t: i += 1
	var a: Array = _track[i]; var b: Array = _track[i + 1]
	var u := smoothstep(0.0, 1.0, clampf((t - a[0]) / maxf(0.001, b[0] - a[0]), 0.0, 1.0))
	var ha: Vector3 = a[3] if a[3] != null else _rest_l(); var hb: Vector3 = b[3] if b[3] != null else _rest_l()
	return [a[1].lerp(b[1], u), a[2].lerp(b[2], u), ha.lerp(hb, u), a[4] == 1]

func _rest_l() -> Vector3: return gun.hand_l + (Vector3(0, 0, gun.pump.position.z - gun.pump_z) if gun.pump else Vector3.ZERO)

# ---------------------------------------------------------------- every frame

static func _arc(t: float, dur: float) -> float: return sin(clampf(t / dur, 0.0, 1.0) * PI)
static func _deg(v: Vector3) -> Basis: return Basis.from_euler(v * (PI / 180.0))

func update(dt: float) -> void:
	if player == null or player.weapons == null: return
	var wc := player.weapons; var w := DB.weapon(item)
	_t += dt; _idle += dt; _swing += dt; _toss += dt; _grab += dt; _clap += dt; _pump_t += dt; _hide_item -= dt
	var ease := func(rate: float) -> float: return 1.0 - exp(-rate * dt)
	# Swap: 0.09 s down, models change, then up.
	_swap += dt
	if not _swapped and _swap > 0.09: _mount(); w = DB.weapon(item)
	var dip := smoothstep(0.0, 0.09, _swap) if not _swapped else 1.0 - smoothstep(0.09, 0.27, _swap)
	var relax := Game.siren != null and Game.siren.relaxed and _idle > 2.5 and wc.aim < 0.1 and wc.reloading <= 0.0
	_blend_relax = lerpf(_blend_relax, 1.0 if relax and not player.build_mode else 0.0, ease.call(3.5))
	_blend_sprint = lerpf(_blend_sprint, 1.0 if player.sprinting and wc.reloading <= 0.0 else 0.0, ease.call(10.0))
	_blend_build = lerpf(_blend_build, 1.0 if player.build_mode else 0.0, ease.call(13.0))
	var aim := smoothstep(0.0, 1.0, wc.aim)
	var steady := 1.0 - aim * 0.85

	# Resting pose.
	var pose: Array = GADGET_POSE.get(item, GADGET_POSE.wrench) if is_gadget else POSE["dual" if dual else (w.cat if w else "rifle")]
	var pos: Vector3 = pose[0] + NUDGE.get(item, Vector3.ZERO) + (Vector3.ZERO if is_gadget else back); var rot: Vector3 = pose[1]
	pos = pos.lerp(Vector3(0.0 if not dual else 0.13, -gun.top - 0.022, pose[0].z + 0.04), aim); rot = rot.lerp(Vector3(0.6, 0, 0), aim)
	# Breathing, walk bob, sprint, relax.
	var br := sin(_t * 1.7); var ph := player.bob_phase(); var amt := player.bob_amount() * steady
	pos += Vector3(sin(_t * 0.9) * 0.0022, br * 0.0045, 0) * steady; rot += Vector3(br * 0.35, sin(_t * 0.8) * 0.3, 0) * steady
	pos += Vector3(cos(ph) * 0.020, -absf(sin(ph)) * 0.022 + 0.008, 0) * amt
	rot += Vector3(-absf(sin(ph)) * 1.6, cos(ph) * 1.5, cos(ph) * 2.0) * amt
	var sp := _blend_sprint
	pos += Vector3(-0.05, -0.05, 0.05) * sp + Vector3(cos(ph) * 0.028, sin(ph * 2.0) * 0.012, 0) * sp * Settings.amount("camera_bob")
	rot += Vector3(-9, 32, 14) * sp
	pos += Vector3(0.01, -0.075, 0.03) * _blend_relax; rot += Vector3(-11 + sin(_t * 1.1) * 1.4, 9, 3) * _blend_relax
	# Mouse lag, jumps, strafing lean.
	var sw := _sway.step(dt); sw = sw.limit_length(0.12)
	var bp := _bump.step(dt)
	pos += Vector3(sw.x * 0.45, sw.y * 0.4, 0) * steady + bp; rot += Vector3(sw.y * -55.0, sw.x * 60.0, sw.z * 60.0) * steady
	rot.x += bp.y * 90.0
	var side := (player.global_basis.inverse() * player.velocity).x
	rot.z -= side * 0.5 * steady; pos.x -= side * 0.0012
	if not player.is_on_floor(): pos.y += clampf(-player.velocity.y * 0.0035, -0.035, 0.05)
	# Down and swap.
	var drop := maxf(dip, _blend_build)
	if player.downed: drop = maxf(drop, 0.75)
	pos += Vector3(0.02, -0.42, 0.06) * drop; rot += Vector3(-38, 0, 12) * drop
	# Minigun rattle.
	if wc.spin > 0.0: pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.0028 * wc.spin; rot.z += randf_range(-0.5, 0.5) * wc.spin

	# Reload track and its little impacts.
	var hand_at := _rest_l(); var show_prop := false; var track_off := Vector3.ZERO; var track_rot := Vector3.ZERO; var busy := false
	if not _track.is_empty() and _rdur > 0.0:
		_rt += dt / _rdur
		# The gun's clock is the truth: long frames must not leave the hands behind.
		var due := 1.0 - wc.reloading / _rdur
		if absf(due - _rt) > 0.03: _rt = due
		if _rt >= 1.0: reload_cancel()
		else:
			busy = true
			while _ev < _events.size() and _rt >= _events[_ev][0]:
				gun.kick.v += Vector3(0, 0, _events[_ev][1] * 26.0); gun.twist.v += Vector3(_events[_ev][2] * 16.0, 0, 0)
				if dual: off.twist.v += Vector3(_events[_ev][2] * 16.0, 0, 0)
				if gun.pump and _events[_ev][0] > 0.8: _pump_t = 0.0
				_ev += 1
			var s := _sample(_rt)
			track_off = s[0]; track_rot = s[1]; hand_at = s[2]; show_prop = s[3]
	if _prop: _prop.visible = show_prop and busy

	# Gun transforms.
	var g_pos := pos + track_off; var g_rot := rot + track_rot
	if is_gadget and item == "wrench":
		var k := _arc(_swing, 0.24)
		g_pos += Vector3(-0.10, 0.03, -0.16) * k; g_rot += Vector3(-58, 14, 10) * k
	if is_gadget and _toss < 0.4 and _hide_item > 0.0:
		var k := _arc(_toss, 0.36); g_pos += Vector3(-0.08, 0.12, -0.30) * k; g_rot += Vector3(-50, 0, 0) * k
	_apply(gun, g_pos, g_rot, dt, 1.0)
	gun.root.visible = item != "" and _blend_build < 0.9
	if gun.model: gun.model.visible = not (is_gadget and item != "wrench" and (_hide_item > 0.0 or wc.gadget_cd(item) > 0.0))
	if dual: _apply(off, Vector3(-g_pos.x, g_pos.y - 0.004, g_pos.z), Vector3(g_rot.x, -g_rot.y, -g_rot.z), dt, -1.0)
	_parts(dt, wc, w)

	# Hands.
	var rb := gun.root.basis
	var want_r := gun.root.transform * gun.hand_r; var rot_r := rb
	var want_l: Vector3; var rot_l := rb
	if dual: want_l = off.root.transform * off.hand_r; rot_l = off.root.basis
	elif is_gadget and item != "decoy" and item != "cryomine":
		# Free hand hangs low and swings a little.
		want_l = Vector3(-0.30, -0.34, -0.56) + Vector3(-cos(ph) * 0.03 * amt, br * 0.006, sin(ph) * 0.05 * amt) + bp * 0.8 + Vector3(0, -0.10, 0) * _blend_relax - Vector3(0, 0.3, 0) * drop
		rot_l = _deg(Vector3(10, -20, 12))
	elif is_gadget: want_l = gun.root.transform * gun.hand_l; rot_l = _deg(Vector3(0, -30, 20))
	else: want_l = gun.root.transform * hand_at
	if is_gadget and item in ["decoy", "cryomine"]:
		# These face the player, so left and right trade places.
		if want_r.x < want_l.x: var q := want_r; want_r = want_l; want_l = q
		rot_r = _deg(Vector3(0, 30, -20))
	if _grab < 0.4 and not dual: want_l = want_l.lerp(Vector3(-0.06, -0.10, -0.86), _arc(_grab, 0.4))
	if not is_gadget and _toss < 0.42:
		# Overarm lob with the free hand.
		var u := _toss / 0.42
		var path := Vector3(-0.32, -0.16, -0.42).lerp(Vector3(-0.09, -0.02, -0.92), smoothstep(0.25, 0.55, u))
		want_l = want_l.lerp(path, smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.6, 1.0, u))); rot_l = _deg(Vector3(-60.0 * smoothstep(0.25, 0.55, u) + 30.0, 0, 0))
		if u > 0.5 and _toss_body: _toss_body.queue_free(); _toss_body = null
	elif _toss > 0.42 and _toss_body: _toss_body.queue_free(); _toss_body = null
	# Build mode: palm up with a hologram, clap on placement.
	if _blend_build > 0.01:
		var e := _blend_build
		var bob := Vector3(cos(ph) * 0.016, -absf(sin(ph)) * 0.016, 0) * amt + bp + Vector3(sw.x * 0.4, sw.y * 0.35, 0) + Vector3(0, br * 0.005, 0)
		# Low and far out on the right, away from the tray. The left one holds nothing: it waits below the screen and comes up to clap.
		var pr := Vector3(0.44, -0.33, -0.95) + bob; var pl := Vector3(-0.42, -0.75, -0.80) + Vector3(-bob.x, bob.y, 0)
		if player.picking: pr.y -= 0.6  # The menu is up: nothing to hold yet.
		var c := 0.0
		if _clap < 0.36: c = smoothstep(0.0, 0.08, _clap) * (1.0 - smoothstep(0.13, 0.36, _clap))
		pr = pr.lerp(Vector3(0.40, -0.27, -0.95), c); pl = pl.lerp(Vector3(0.21, -0.27, -0.95), c)
		want_r = want_r.lerp(pr, e); want_l = want_l.lerp(pl, e)
		rot_r = rot_r.slerp(_deg(Vector3(10, 0, -70.0 * c)), e); rot_l = rot_l.orthonormalized().slerp(_deg(Vector3(10, 0, 70.0 * c)), e)
		_hologram(dt, pr, c)
	elif holo: holo.visible = false
	_hr.step(dt, want_r); _hl.step(dt, want_l)
	# Springs may lag, but a hand on a grip must not visibly let go.
	_hr.x = want_r + (_hr.x - want_r).limit_length(0.02)
	_hl.x = want_l + (_hl.x - want_l).limit_length(0.05 if busy or _toss < 0.5 or _clap < 0.4 else 0.022)
	hand_r.transform = Transform3D(rot_r.orthonormalized(), _hr.x)
	hand_l.transform = Transform3D(rot_l.orthonormalized(), _hl.x)

	# Flash, light, scope.
	_flash_t -= dt
	if _flash_t <= 0.0: gun.flash.visible = false; off.flash.visible = false
	_light.light_energy = lerpf(_light.light_energy, 0.0, ease.call(24.0))
	var zoomed := w != null and float(w.p("zoom", 1.0)) >= 2.5
	_scope.visible = zoomed and wc.aim > 0.3
	if _scope.visible:
		var a := smoothstep(0.35, 1.0, wc.aim); var sz := _scope.size
		(_scope.material as ShaderMaterial).set_shader_parameter("amount", a); (_scope.material as ShaderMaterial).set_shader_parameter("aspect", sz.x / maxf(sz.y, 1.0))
	var see := not (zoomed and wc.aim > 0.75)
	hand_r.visible = see; hand_l.visible = see
	if not see: gun.root.visible = false

func _apply(h: Held, pos: Vector3, rot: Vector3, dt: float, s: float) -> void:
	var k := h.kick.step(dt); var t := h.twist.step(dt)
	# Turn around a point behind the grip, so recoil lifts the muzzle and not the hand.
	var b := _deg(rot + Vector3(t.x, t.y * s, t.z * s))
	h.root.transform = Transform3D(b, pos + Vector3(k.x * s, k.y, k.z))

func _parts(dt: float, wc: WeaponController, w: WeaponData) -> void:
	if w == null: return
	var frac := 1.0 if w.endless else clampf(float(wc.ammo.get(item, 0)) / maxf(1.0, wc.mag_size(item)), 0.0, 1.0)
	if w.heats(): frac = wc.heat
	for h: Held in ([gun, off] if dual else [gun]):
		if h.glow:
			h.glow.scale.y = maxf(0.04, frac)
			var hot := frac > 0.75 if w.heats() else frac < 0.25
			var c := Color.WHITE
			if hot: c = Color(1.0, 0.25, 0.2).lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 16.0)) if wc.overheated or frac <= 0.0 else Color(1.0, 0.4, 0.3)
			if h.glow is MeshInstance3D: h.glow.set_instance_shader_parameter("tint", c)
		if h.halo:
			# Idles like a planet ring, whirls when the gun fires.
			var rush := exp(-wc._since * 5.0); h.halo.rotation.z += dt * (1.3 + 22.0 * rush); h.halo.scale = Vector3.ONE * (1.0 + 0.22 * rush)
		if h.lamp: h.lamp_e = clampf(wc._since * w.rate, 0.0, 1.0); h.lamp.set_shader_parameter("emission_strength", 2.2 * h.lamp_e * h.lamp_e)
		if h.barrels: _bar += dt * 34.0 * wc.spin; h.barrels.rotation.z = _bar
		if h.cylinder: _cyl = lerpf(_cyl, _cyl_to, 1.0 - exp(-22.0 * dt)); h.cylinder.rotation.z = deg_to_rad(_cyl)
		if h.core:
			# Collapses with the shot, then swells back while it recharges.
			var charge := clampf(wc._since * w.rate, 0.0, 1.0)
			h.core.rotation.y += dt * (3.0 + 30.0 * (1.0 - charge)); h.core.scale = Vector3.ONE * lerpf(0.35, 1.0, smoothstep(0.0, 1.0, charge))
		if h.pump:
			# Rack: back fast, forward firm.
			var p := smoothstep(0.0, 0.11, _pump_t) - smoothstep(0.17, 0.30, _pump_t)
			h.pump.position.z = h.pump_z + 0.13 * p
			gun.twist.v.x += p * dt * 260.0
		for k in h.rockets.size():
			var full: bool = int(wc.ammo.get(item, 0)) > k
			if not _track.is_empty(): full = full or _rt > 0.27 + 0.16 * k
			h.rockets[k].visible = full

func _hologram(dt: float, palm: Vector3, clap: float) -> void:
	if _holo_id != player.build_id:
		_holo_id = player.build_id
		if holo: holo.queue_free(); holo = null
		var d := DB.building(_holo_id)
		if d:
			holo = Node3D.new(); add_child(holo)
			var m := ModelLib.building(d.id, 1, Vector3(d.size.x, d.h, d.size.y))
			var mat := ShaderMaterial.new(); mat.shader = HOLO; mat.set_shader_parameter("view_fov", FOV)
			_dress(m, mat); holo.add_child(m)
			_holo_h = 0.11 / maxf(maxf(d.size.x, d.size.y), d.h * 0.85)
			m.scale = Vector3.ONE * _holo_h
			holo.set_meta("pop", 0.0)
	if holo == null: return
	var pop: float = minf(1.0, holo.get_meta("pop") + dt * 5.0); holo.set_meta("pop", pop)
	var s := smoothstep(0.0, 1.0, pop) * (1.0 + sin(pop * PI) * 0.25) * _blend_build
	holo.visible = true
	holo.position = palm + Vector3(0, 0.085 + sin(_t * 2.2) * 0.006, -0.01)
	holo.rotation = Vector3(0.16, _t * 0.9 + player.build_rot * PI * 0.25, 0)
	holo.scale = Vector3(s, maxf(0.05, s * (1.0 - clap)), s) if s > 0.02 else Vector3.ONE * 0.02
