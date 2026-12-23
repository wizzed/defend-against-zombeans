class_name Diorama extends Node3D
## The village at dusk behind the title: beans keep watch, shamblers lean on the fence.
## Uses the real valley and sky, but no game systems.
const ORBIT := 0.022
var cam: Camera3D
var _t := 0.0
var _zeds: Array[MultiMesh] = []
var _beans: Array[Node3D] = []
var _spins: Array[Node3D] = []
var _beacon: SpotLight3D
## 0 title framing, 1 pulled aside for a page.
var aside := 0.0; var _a := 0.0

func _ready() -> void:
	add_child(Terrain.new())
	var env := EnvironmentController.new(); env.pinned = "low"; add_child(env)
	_put("buildings/town_hall_l2", Vector3.ZERO, 0); _put("buildings/siren_l3", Vector3(11, 0, -8), 0); _put("buildings/armory_l1", Vector3(-11, 0, -6), 0.3)
	_put("buildings/watchtower_l2", Vector3(-13, 0, 11), 0.4); _put("buildings/watchtower_l1", Vector3(14, 0, 9), -0.4); _put("buildings/gatling_l1", Vector3(9.5, 0, 13.5), 0.0)
	# A ring of wall, open toward nobody.
	var r := 19.0; var n := 29
	for i in n:
		var a := TAU * i / n; var p := Vector3(sin(a), 0, cos(a)) * r
		_put("buildings/gate_l1" if i == 0 else ("buildings/steel_wall_l1" if i % 7 == 3 else "buildings/wood_wall_l2"), p, a)
	# Beans, doing bean things
	for b in [["characters/player", Vector3(-2.2, 0, 9), 2.9, Color("8fd14f")], ["characters/player", Vector3(0.4, 0, 10), 3.5, Color("ffd9b0")], ["characters/soldier_rifle", Vector3(-6, 0, 14.6), PI, Color.WHITE], ["characters/soldier_rifle", Vector3(5, 0, 15.6), PI, Color.WHITE], ["characters/soldier_rifle", Vector3(12.8, 0, 11.8), 2.4, Color.WHITE], ["characters/player", Vector3(7.5, 0, 5.0), 2.2, Color("ff9a5c")]]:
		if not ModelLib.has_model(b[0]): continue
		var m := _put(b[0], b[1], b[2]); _beans.append(m)
	_horde(r)
	env.snap.call_deferred()
	_beacon = SpotLight3D.new(); _beacon.position = Vector3(11, 12.5, -8); _beacon.light_color = Color("ff4a3a"); _beacon.light_energy = 14.0; _beacon.spot_range = 70.0; _beacon.spot_angle = 22.0; add_child(_beacon)
	cam = Camera3D.new(); cam.fov = 42; cam.far = 900; add_child(cam); cam.current = true
	_process(0.0)

func _put(path: String, p: Vector3, yaw: float) -> Node3D:
	# Keep trees and flowers from growing through the houses.
	if path.begins_with("buildings/") and Game.terrain.has_method("clear_props"):
		var d := DB.building(path.get_slice("/", 1).get_slice("_l", 0))
		if d: Game.terrain.clear_props(FlowField.rect_cells(p, d.size, yaw))
	var m := ModelLib.make(path); add_child(m); m.position = p + Vector3.UP * Game.terrain.height_at(p.x, p.z); m.rotation.y = yaw
	for s: Node3D in m.find_children("Spin*", "Node3D", true, false): _spins.append(s)
	return m

func _horde(r: float) -> void:
	var shader: Shader = load("res://assets/shaders/zombie.gdshader"); var rng := RandomNumberGenerator.new(); rng.seed = 7
	var counts := [150, 46, 14, 8, 2]
	for t in 5:
		var d := DB.tiers[t]
		if not ModelLib.has_model("zombies/" + d.id): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = ModelLib.mesh("zombies/" + d.id); mm.instance_count = counts[t]
		var mat := ShaderMaterial.new(); mat.shader = shader
		mat.set_shader_parameter("tier_color", d.color); mat.set_shader_parameter("height", d.height); mat.set_shader_parameter("hip", Vector2(d.radius * 0.42, 0.1)); mat.set_shader_parameter("stride", 6.0 + d.speed * 1.1)
		mat.set_shader_parameter("shoulder", Vector2(d.p("shoulder", [d.radius * 0.95, d.height * 0.55])[0], d.p("shoulder", [0, d.height * 0.55])[1]))
		for i in counts[t]:
			var a := rng.randf() * TAU; var row := pow(rng.randf(), 1.6); var dist := r + 1.9 + d.radius + row * (17.0 if t < 3 else 24.0) + t * 0.8
			var p := Vector3(sin(a), 0, cos(a)) * dist; p.y = Game.terrain.height_at(p.x, p.z)
			var yaw := a + rng.randf_range(-0.25, 0.25); var s := rng.randf_range(0.9, 1.1)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))
			mm.set_instance_custom_data(i, Color(0, 0, rng.randf(), 8.0 if row < 0.16 else 0.0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 20, 120)); add_child(mi); _zeds.append(mm)

func _process(dt: float) -> void:
	_t += dt; _a = lerpf(_a, aside, 1.0 - exp(-dt * 3.0))
	var ang := 0.42 + sin(_t * ORBIT * 4.0) * 0.38
	cam.position = Vector3(sin(ang) * 41.0, 10.5 + sin(_t * 0.11) * 1.4 + _a * 2.0, cos(ang) * 41.0)
	cam.look_at(Vector3(0, 4.6, 0)); cam.h_offset = -7.6 - _a * 2.0; cam.v_offset = 0.4
	for i in _beans.size():
		var b := _beans[i]; var k := absf(sin(_t * (2.2 + i * 0.23) + i * 1.7)); b.scale = Vector3(1.0 + 0.03 * (1.0 - k), 1.0 + 0.05 * (k - 0.5), 1.0 + 0.03 * (1.0 - k))
	for s in _spins: s.rotate_object_local(Vector3.UP, dt * 1.6)
	_beacon.rotation = Vector3(-0.32, _t * 1.3, 0)
