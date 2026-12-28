class_name BigEnemy extends Node3D
## Base for mini-bosses and The Colossus. Registered with HordeManager so every gun,
## turret and explosion can hit them through the same API (ids are negative).
##
## The host thinks and moves; acts (slam, kneel, roar...) reach every machine through
## BossManager.ev_act and play out locally, so animation and effects never lag the network.
## Animation is fully procedural: a planted walk cycle plus one pose per act.
signal died(big: BigEnemy)
signal phase_changed(phase: int)
signal part_broken(part_name: String)

## act -> [seconds, moment the blow lands (-1 none), how snappily limbs follow]
const ACTS := {
	&"walk": [0.0, -1.0, 9.0], &"roar": [3.4, 0.7, 6.0], &"swat": [2.9, 1.5, 13.0], &"slam": [3.2, 1.7, 13.0],
	&"shock": [3.4, 1.7, 13.0], &"kneel": [7.0, 0.55, 7.0], &"rip": [3.8, 1.7, 8.0], &"rage": [3.6, 1.6, 7.0],
	&"horn": [4.2, 1.7, 6.0], &"enter": [4.4, 3.0, 9.0], &"windup": [1.4, -1.0, 7.0], &"charge": [4.0, -1.0, 12.0], &"dazed": [2.8, 0.05, 7.0],
	&"hurl": [2.8, 1.3, 13.0], &"bash": [2.2, 1.2, 14.0], &"smash": [3.0, 1.5, 11.0], &"sweep": [3.4, 1.9, 11.0], &"barrage": [3.4, 1.5, 11.0], &"crack": [3.2, 1.7, 11.0], &"spray": [3.1, 1.7, 9.0], &"spit": [1.9, 0.95, 9.0], &"intro": [3.6, 0.9, 6.0],
	&"dive": [1.7, 1.4, 10.0], &"dig": [8.0, -1.0, 9.0], &"emerge": [2.5, 1.6, 14.0], &"juggle": [3.1, 1.6, 12.0], &"shuffle": [2.3, 1.9, 13.0], &"flourish": [1.5, 0.6, 12.0], &"deal": [2.3, 1.35, 13.0], &"pocket": [2.6, 1.4, 12.0], &"leap": [3.4, 2.2, 14.0], &"erupt": [3.4, 1.5, 11.0], &"pelt": [5.2, 1.2, 14.0], &"crush": [5.0, 1.7, 13.0], &"gloat": [9999.0, 1.0, 4.0], &"die": [4.6, 2.7, 6.0]}
const PART_NAMES: Array[String] = ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "ShinL", "ShinR", "KneeL", "KneeR", "ForeL", "ForeR", "Chest", "Heart", "RibL", "RibR", "Eyes", "Crown", "Horn", "Sacs", "Lamp"]
## Who carries whom. Art may ship flat; this makes the limbs follow.
const PARENT := {"Head": "Body", "ArmL": "Body", "ArmR": "Body", "Chest": "Body", "Heart": "Chest", "RibL": "Chest", "RibR": "Chest", "Eyes": "Head", "Crown": "Head", "KneeL": "LegL", "KneeR": "LegR", "ShinL": "LegL", "ShinR": "LegR", "ForeL": "ArmL", "ForeR": "ArmR", "Horn": "Body", "Sacs": "Body", "Lamp": "Head"}
const STANCE := 0.6
## It drops its attack when its weak spot takes this share of its health during the wind-up.
const STAGGER := 0.04
## Everything hurts this much more while it kneels or sees stars. That is what weak points and staggers are for.
const OPEN := 2.5
## Until its first blow has fallen it braces: below this share of its health only a tenth gets through.
const BRACE := 0.4
## Fed up with being shot at, a braced one hurries: this much faster, and it gives up on bracing after so many seconds.
const HURRY := 1.8
const BRACE_TIME := 25.0
## In the canyon one steps out of the dark in front of its gate: where it stands then, and how far that is.
static var ENTRY_Z: float:
	get: return Terrain.DREAD + 2.0
const ENTRY_WALK := 10.0
## On foot none of them but The Colossus is ever as fast as a Shambler (3.6), not even in the middle of a step. Painted charges are.
const PACE := 3.4

var horde_id := 0
var uid := 0
## What it does next is thrown with these: the same world has the same fight in it. Saved, so loading changes nothing.
var roll := RandomNumberGenerator.new()
var roll_at: int:
	get: return roll.state
	set(v): roll.state = v
var kind := ""
var display_name := "Monster"
var hp := 1000.0
var max_hp := 1000.0
var radius := 2.0
var height := 6.0
## Hit spheres: {name: String, node: Node3D, radius: float, mult: float, on: bool, weak: bool, hp: float, halo: Node3D}
var parts: Array[Dictionary] = []
var dead := false
var phase := 1
## Meters per second before slows, breaks and rage.
var base_speed := 2.0
var broken := 0
## Share of ordinary damage the hide lets through. Weak points ignore it.
var hide := 1.0
## Automation needs at least about this many seconds to bring it down; of what comes past that rate leak gets through.
## 0: no such limit, only base_take. What a player fires always lands in full, however big the gun.
var grit := 36.0
var base_take := 1.0
var leak := 0.03
## Who did it: hands, base and sun, and "open" for the part that fell while it was down. Host only.
var dealt := {"hands": 0.0, "base": 0.0, "sun": 0.0, "open": 0.0}
## Its first blow has fallen, or somebody was good enough to stop it.
var struck := false
## Damage scale for short runs with small bases.
var might := 1.0
var slow_take := 0.7
## Paid out on death.
var loot := {}
var final_boss := false
## Seconds left on its mark, see hold(). _on_mark until it has been let go.
var _hold := 0.0
## What its feet do to whoever stands under them.
var tread := 18.0
## Its fists on buildings, times this.
var smash := 1.0
## Whoever is ready for a mini-boss has it down by now. Whoever is not meets it furious: from here on it hits this much harder, and
## every blow sends a ring through the village.
const FURY_AT := 50.0
const FURY := 2.5
const QUAKE_R := 24.0
const QUAKE_AFTER := 0.9
var furious := false
var _alive := 0.0
var _on_mark := false
## Painted blows still to fall, on every machine: {t, marks, f}. Whatever brings it down takes them back.
var _later: Array[Dictionary] = []

var act: StringName = &"walk"
var act_t := 0.0
var act_len := 0.0
var act_to := Vector3.ZERO
var asleep := false
## Under the ground: nothing aims at it and nothing hurts it there. Every machine.
var buried := false

var model: Node3D
var rig: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _rot: Dictionary[String, Vector3] = {}
var _pos: Dictionary[String, Vector3] = {}
var _want_rot: Dictionary[String, Vector3] = {}
var _want_pos: Dictionary[String, Vector3] = {}
var _meshes: Array[MeshInstance3D] = []
var _landed := false
var _queue: Array = []
var _t := 0.0
var _cycle := 0.0
var _leg := 2.0
var _stride := 1.0
var _walk_w := 0.0
## Two-bone legs: thigh and shin length, 0 when this one has stumps.
var _thigh := 0.0
## Per side: wanted foot (forward, lift), and how much the pose overrides the planted foot.
var _foot := {"L": Vector2.ZERO, "R": Vector2.ZERO}
var _fk := {"L": 0.0, "R": 0.0}
var _want_fk := {"L": 0.0, "R": 0.0}
var _last := Vector3.ZERO
var _flash := 0.0
var _slow_v := 0.0
var _slow_t := 0.0
var _heat := 0.0
## Seconds until it can be staggered again, and since it began to hurry.
var _steady_t := 0.0
var _angry_t := 0.0
## This blow is the Dawn Engine's: no bucket holds it back.
var _sunlit := false
var _bump_t := 0.0
var _stalled := false
var _rings: Array[Dictionary] = []
var _net_pos := Vector3.INF
var _net_yaw := 0.0
var _open_ribs := 0.0
var _hall := Vector3.ZERO
var _poise := 0.0
## Digs itself out of the ground instead of walking out of a gate.
var _digs := false

var _puff_t := 0.0

# ---------------------------------------------------------------- setup

func _ready() -> void:
	process_physics_priority = 5
	_build_rig()
	_setup()
	_enter()
	_last = global_position

## Subclass hook: weak points and tuning, after the rig exists.
func _setup() -> void: pass

## Mini-bosses arrive in style: ducking out of the nearest gate, or clawing up out of the ground where there are none.
## Every machine works the same path out from the spawn position; the host's positions take over afterwards.
func _enter() -> void:
	if final_boss or Game.horde == null: return
	if Terrain.canyon():
		if global_position.z >= Terrain.DREAD: return
		# Always the middle one.
		global_position.x = 0.0; global_position.z = ENTRY_Z - ENTRY_WALK; rotation.y = PI
	elif hall_distance() < 80.0: return
	else: _digs = true; _pos.Root = Vector3(0, -height * 1.15, 0)
	begin_act(&"enter", global_position)

## Late joiners and loaded saves: it stands where it stood. entered: seconds into its entrance, -1 when that is behind it.
## What a saved run needs besides plain numbers, and the way back.
func keep() -> Dictionary: return {}
func bring_back(_d: Dictionary) -> void: pass

func put_back(pos: Vector3, yaw: float, entered := -1.0) -> void:
	global_position = pos; rotation.y = yaw; _last = pos
	if act != &"enter": return
	if entered >= 0.0: act_t = entered; _landed = entered >= float(ACTS[act][1]); return
	act = &"walk"; act_t = 0.0; _digs = false; _pos.Root = Vector3.ZERO

## Its introduction. It stands in the open for this long from now on: the pose and the roar play, but no step, no attack, no
## call, no timer, and nothing hurts it. 0 lets it go at once. The host decides, the others see it stand.
func hold(seconds: float) -> void: _out(); _hold = maxf(0.0, seconds); _on_mark = true
func held() -> bool: return _hold > 0.0
## Held, or the game stands still for the scene (on every machine): nothing but its pose may go on.
func standing() -> bool: return held() or get_tree().paused
## Subclass hook: the introduction is over. Host only.
func _released() -> void: pass
## Every machine: up on its feet and roar, each in its own way.
func intro_roar() -> void:
	if dead: return
	_out(); _queue.clear(); begin_act(&"intro", global_position, 5.5 if final_boss else 0.0)
	Audio.play(&"boss_appear")
## One sound for every boss that comes and one for every boss that falls (owner's rule, December 2026): boss_appear and boss_die, each heard
## once. This is only what it shouts during the fight.
func voice() -> StringName: return &"colossus_roar" if final_boss else StringName("miniboss_roar_" + (kind if kind != "" else "hulk"))
## Skips the climb out of the ground or the walk out of the gate.
func _out() -> void:
	if act != &"enter": return
	var at := global_position
	if not _digs: at.z = ENTRY_Z
	if Game.terrain: at.y = Game.terrain.height_at(at.x, at.z)
	put_back(at, rotation.y); _landed = true

func _entering(dt: float) -> void:
	_puff_t -= dt
	var beat := _puff_t <= 0.0
	if beat: _puff_t = 0.16
	if _digs:
		if beat and act_t < 3.0 and Game.fx:
			var a := randf() * TAU; var at := global_position + Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.5, 1.1)
			Game.fx.puff(at, Vector3(cos(a), randf_range(1.5, 3.0), sin(a)) * 1.6, radius * randf_range(0.14, 0.3), Color("#5a4030"), 1.0)
			Game.fx.shake(0.18, global_position)
		return
	if act_t < 3.2: global_position.z += dt * ENTRY_WALK / 3.2
	if beat and act_t < 2.0 and Game.dread: Game.dread.splash((Terrain.GATES.size() - 1) / 2, 1.0)

## The moment it stands in the open. Every machine.
func _arrive() -> void:
	if Game.fx:
		Game.fx.shake(0.9, global_position); Game.fx.build_puff(global_position, Vector2.ONE * radius * 1.6)
		for k in 2: Game.fx.shockwave(global_position + Vector3.UP * (0.5 + height * 0.4 * k), 16.0 + 10.0 * k, Color("#ff3b5c"), 0.9)

## Flat unit vector toward the village from here, right on both maps.
func inward() -> Vector3:
	return -Game.build.outward(global_position) if Game.build else -Vector3(global_position.x, 0, global_position.z).normalized()

## Who wears the detailed skin, see ModelLib.dress().
const FINE: Array[String] = ["colossus"]
## Two of everything: the light model, and one with many times the polygons (tools/blender/char_hi.py) from Medium quality on.
static func art(id: String) -> String:
	var fine := "boss/%s_hi" % id
	return fine if int(Settings.get_v("detail")) >= 2 and ModelLib.has_model(fine) else "boss/" + id

## Where a boss can be hit comes from the light model on every machine, or players of one crew would shoot at different shapes.
static var _boxes := {}
static func boxes(id: String) -> Dictionary:
	if _boxes.has(id): return _boxes[id]
	var out := {}
	if ModelLib.has_model("boss/" + id):
		var m := ModelLib.make("boss/" + id)
		for n in PART_NAMES:
			var f := m.find_child(n, true, false) as Node3D
			if f: out[n] = _box_of(f, Transform3D.IDENTITY, AABB(), true)[0]
		m.free()
	_boxes[id] = out; return out
static func _box_of(n: Node, t: Transform3D, box: AABB, first: bool) -> Array:
	if n is MeshInstance3D and n.mesh: var b: AABB = t * n.mesh.get_aabb(); box = b if first else box.merge(b); first = false
	for c in n.get_children():
		if c is Node3D and not PART_NAMES.has(String(c.name)): var r := _box_of(c, t * c.transform, box, first); box = r[0]; first = r[1]
	return [box, first]

func _build_rig() -> void:
	model = ModelLib.make(art(kind)) if ModelLib.has_model("boss/" + kind) else _box_rig()
	if kind in FINE and art(kind).ends_with("_hi") and not Game.flag("plain"): ModelLib.dress(model)
	model.name = "Model"; add_child(model)
	for n in PART_NAMES:
		var f := model.find_child(n, true, false) as Node3D
		if f: rig[n] = f
	# Parents before children, so nothing gets moved twice.
	for n in PART_NAMES:
		if not rig.has(n): continue
		var up: String = PARENT.get(n, "")
		while up != "" and not rig.has(up): up = PARENT.get(up, "")
		var to: Node3D = rig[up] if up != "" else model
		if rig[n].get_parent() != to: rig[n].reparent(to, true)
	for n in rig: _rest[n] = rig[n].transform; _rot[n] = Vector3.ZERO; _pos[n] = Vector3.ZERO
	for n: String in ["Root"]: _rot[n] = Vector3.ZERO; _pos[n] = Vector3.ZERO
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false): _meshes.append(m)
	_leg = maxf(to_local(rig.LegL.global_position).y, height * 0.15) if rig.has("LegL") else height * 0.3
	if rig.has("ShinL") and rig.has("ShinR"): _thigh = absf(_rest.ShinL.origin.y)
	_stride = 2.0 * _reach() / STANCE
	_auto_spheres()

## Boxy stand-in with the right names and joints until the art exists.
func _box_rig() -> Node3D:
	var root := Node3D.new(); var h := height; var w := radius
	var skin := {"hulk": Color("#5b8fd6"), "broodmother": Color("#a94fe0"), "dreadnought": Color("#5a1220"), "burrower": Color("#7b5a4a"), "juggler": Color("#c9343c"), "poker": Color("#1f9a5b")}.get(kind, Color("#6b2b3a")) as Color
	var add := func(n: String, up: Node3D, at: Vector3, size: Vector3, off: Vector3, c: Color) -> Node3D:
		var j := Node3D.new(); j.name = n; j.position = at; up.add_child(j)
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b; mi.position = off
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8; mi.material_override = m
		j.add_child(mi)
		return j
	var gold := Color("#ffb62e"); var red := Color("#ff3557")
	var body: Node3D = add.call("Body", root, Vector3(0, h * 0.3, 0), Vector3(w * 1.7, h * 0.44, w * 1.2), Vector3(0, h * 0.22, 0), skin)
	var head: Node3D = add.call("Head", body, Vector3(0, h * 0.44, -w * 0.15), Vector3(w * 0.95, h * 0.2, w * 0.9), Vector3(0, h * 0.1, 0), skin.lightened(0.15))
	add.call("Eyes", head, Vector3(0, h * 0.11, -w * 0.46), Vector3(w * 0.6, h * 0.03, w * 0.08), Vector3.ZERO, gold)
	add.call("Crown", head, Vector3(0, h * 0.2, 0), Vector3(w * 0.8, h * 0.06, w * 0.7), Vector3(0, h * 0.03, 0), gold)
	var chest: Node3D = add.call("Chest", body, Vector3(0, h * 0.26, -w * 0.6), Vector3(w * 0.9, h * 0.2, w * 0.1), Vector3.ZERO, skin.darkened(0.5))
	add.call("Heart", chest, Vector3(0, 0, -w * 0.05), Vector3(w * 0.4, h * 0.1, w * 0.2), Vector3.ZERO, red)
	for s: float in [-1.0, 1.0]:
		var e := "L" if s < 0.0 else "R"
		add.call("Rib" + e, chest, Vector3(s * w * 0.5, 0, -w * 0.2), Vector3(w * 0.5, h * 0.2, w * 0.1), Vector3(-s * w * 0.25, 0, 0), Color("#e8dcc0"))
		add.call("Arm" + e, body, Vector3(s * w * 1.0, h * 0.38, 0), Vector3(w * 0.42, h * 0.46, w * 0.5), Vector3(s * w * 0.1, -h * 0.21, 0), skin.darkened(0.12))
		var leg: Node3D = add.call("Leg" + e, root, Vector3(s * w * 0.45, h * 0.32, 0), Vector3(w * 0.62, h * 0.32, w * 0.72), Vector3(0, -h * 0.16, 0), skin.darkened(0.25))
		add.call("Knee" + e, leg, Vector3(0, -h * 0.14, -w * 0.4), Vector3(w * 0.4, h * 0.07, w * 0.2), Vector3.ZERO, gold)
	return root

func _reach() -> float: return _leg * (0.33 if _thigh > 0.0 else 0.42)

# ---------------------------------------------------------------- hit spheres

func _own_box(n: Node3D) -> AABB:
	if boxes(kind).has(String(n.name)): return boxes(kind)[String(n.name)]
	var out := AABB(); var first := true; var inv := n.global_transform.affine_inverse()
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		if x is MeshInstance3D and x.mesh:
			var b: AABB = (inv * x.global_transform) * x.mesh.get_aabb()
			out = b if first else out.merge(b); first = false
		for c in x.get_children():
			if not rig.values().has(c): stack.append(c)
	return out

func _sphere(n: String, node: Node3D, at: Vector3, r: float, mult := 1.0, weak := false, on := true) -> Dictionary:
	var m := Node3D.new(); m.name = "Hit" + n; node.add_child(m); m.position = at
	var p := {"name": n, "node": m, "radius": r, "mult": mult, "on": on, "weak": weak, "hp": 0.0, "halo": null}
	parts.append(p)
	return p

## Plain body, head and limbs, sized from whatever the artist made.
func _auto_spheres() -> void:
	for n: String in ["Body", "Head", "ArmL", "ArmR", "ForeL", "ForeR", "LegL", "LegR", "ShinL", "ShinR"]:
		if not rig.has(n): continue
		var b := _own_box(rig[n]); var s := b.size; var c := b.get_center()
		var r := (s.x + s.z) * 0.25 * (0.95 if n == "Body" else 1.0)
		var k := clampi(roundi(s.y / maxf(r * 1.5, 0.1)), 1, 4)
		for i in k:
			var y := b.position.y + s.y * (i + 0.5) / k if k > 1 else c.y
			_sphere(n if i == 0 else n + str(i + 1), rig[n], Vector3(c.x, y, c.z), r)

## Turn a named node into a weak point with a glowing halo. pool > 0 makes it breakable.
func weak_point(n: String, mult: float, color: Color, on := true, pool := 0.0, min_r := 0.0, halo := true, max_r := 99.0) -> void:
	if not rig.has(n): return
	var b := _own_box(rig[n]); var r := minf(maxf(maxf(b.size.x, b.size.y) * 0.5, min_r), max_r)
	var p := _sphere(n, rig[n], b.get_center(), r, mult, true, on)
	p.hp = pool
	p.color = color
	p.skin = [] as Array[MeshInstance3D]
	for m: MeshInstance3D in rig[n].find_children("*", "MeshInstance3D", true, false): p.skin.append(m)
	if rig[n] is MeshInstance3D: p.skin.append(rig[n])
	set_weak(n, on)
	if halo: _shine(p, color, on)
## A weak point with no mesh of its own, such as a throat that only opens before a spit.
func soft_spot(n: String, on_part: String, at: Vector3, r: float, mult: float, color: Color) -> void:
	if not rig.has(on_part): return
	var p := _sphere(n, rig[on_part], at, r, mult, true, false)
	p.color = color; p.skin = [] as Array[MeshInstance3D]; _shine(p, color, false)
func _shine(p: Dictionary, color: Color, on: bool) -> void:
	var r: float = p.radius
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * r * 3.0; q.mesh = qm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = _halo_shader(); m.set_shader_parameter("tint", color); m.set_shader_parameter("lift", r * 1.3)
	q.material_override = m; q.visible = on
	(p.node as Node3D).add_child(q)
	p.halo = q
	# And a mark that no smoke or beam can cover: the goal says "shoot the knees", so the knees must be seen.
	var k := MeshInstance3D.new(); var km := QuadMesh.new(); km.size = Vector2.ONE; k.mesh = km; k.name = "Mark"; k.extra_cull_margin = 8.0
	k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.sorting_offset = 60.0
	var mat := ShaderMaterial.new(); mat.shader = preload("res://assets/shaders/weak_mark.gdshader"); mat.render_priority = 40
	mat.set_shader_parameter("tint", color); mat.set_shader_parameter("size", r * 1.15); k.material_override = mat
	q.add_child(k)

static var _halo: Shader
static func _halo_shader() -> Shader:
	if _halo == null:
		_halo = Shader.new()
		_halo.code = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color; uniform float power = 1.0; uniform float lift = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].xyz -= normalize(MODELVIEW_MATRIX[3].xyz) * lift;
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float glow = pow(max(0.0, 1.0 - d), 2.2);
	float ring = smoothstep(0.10, 0.0, abs(d - 0.62)) * 0.35;
	ALBEDO = tint.rgb * (glow * 1.5 + ring) * power;
}"
	return _halo

func part(n: String) -> Dictionary:
	for p in parts:
		if p.name == n: return p
	return {}
func set_weak(n: String, on: bool) -> void:
	var p := part(n)
	if p.is_empty(): return
	p.on = on
	if p.halo: p.halo.visible = on
	# Only what can be hurt right now may shine: a knee that no longer matters goes dull.
	if n.begins_with("Knee"):
		for m: MeshInstance3D in p.skin: m.set_instance_shader_parameter(&"tint", Color.WHITE if on else Color(0.16, 0.12, 0.12))

## For the HUD and bots: what glows right now.
func weak_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in parts:
		if p.weak and p.on and not dead: out.append({"name": p.name, "pos": (p.node as Node3D).global_position, "mult": p.mult, "radius": p.radius})
	return out
## Does a hit on this part land on something that glows right now?
func exposed(n: String) -> bool:
	var p := part(n) if n != "" and not dead else {}
	return not p.is_empty() and p.weak and p.on
func hall_distance() -> float: return Vector2(global_position.x - _hall.x, global_position.z - _hall.z).length()

# ---------------------------------------------------------------- damage

## part is "" for area and turret damage. Returns true when this killed it. Host only.
## What the last blow really took, the number to show.
var took := 0.0
func take_damage(amount: float, part_name := "", _flags := 0, _src := 0, peer := 0) -> bool:
	took = 0.0
	if dead or amount <= 0.0 or (held() and _src != HordeManager.Src.CHEAT): return false
	var p := part(part_name) if part_name != "" else {}
	var weak: bool = not p.is_empty() and p.weak and p.on
	var sure := _src == HordeManager.Src.CHEAT
	if not sure and not _sunlit: var who := "raw_hands" if peer > 0 else "raw_base"; dealt[who] = dealt.get(who, 0.0) + amount * (float(p.mult) if weak else hide)
	if weak: amount *= p.mult
	else: amount *= hide
	if asleep: amount *= 0.1
	if peer <= 0 and not _sunlit and not sure:
		amount *= base_take
		# A leaky bucket, one second deep.
		if grit > 0.0:
			var got := minf(amount, maxf(0.0, max_hp / grit - _heat))
			_heat += got; amount = got + (amount - got) * leak
	if opened() and not _sunlit: amount *= open_mult()
	if not struck and not final_boss and not sure: amount = _brace(amount)
	took = amount; hp -= amount
	dealt["sun" if _sunlit else "hands" if peer > 0 else "base"] += amount
	if opened(): dealt.open += amount
	_flash = maxf(_flash, 0.8 if weak else 0.35)
	if hp > 0.0:
		if weak and _steady_t <= 0.0 and _open_guard():
			_poise += amount
			if _poise >= max_hp * stagger_at(): _stagger()
		if weak and p.hp > 0.0: _wear(p, amount)
		elif not weak and not _sunlit:
			# Bases can break knees too, just far more slowly than a good shot.
			for q in parts:
				if q.weak and q.on and q.hp > 0.0: _wear(q, amount * (0.2 if String(q.name).ends_with("L") else 0.14))
		_hurt_check()
		return false
	hp = 0.0; _felled(peer)
	return true

## Its health is gone. Host only.
func _felled(peer: int) -> void:
	if final_boss == false: GameState.add_kills(1, peer)
	if Game.bosses: Game.bosses.host_event(&"ev_die", [uid])
	else: die()
## Not a boss, only the picture of one: no scene, no purse, no kill.
func decoy() -> bool: return false
## What BossManager._make has to be told to get another one like this.
func role() -> String: return kind

## Daylight takes this share of its full health, whatever its hide. Host only.
func scorch(share: float, peer := 0) -> void:
	_sunlit = true; take_damage(max_hp * share / maxf(hide, 0.1), "", 0, HordeManager.Src.BLAST, peer); _sunlit = false

## On its knees or seeing stars: hit it now. Every machine knows, the HUD may ask.
func open_mult() -> float: return OPEN
func opened() -> bool: return act in [&"kneel", &"dazed"] and busy() and not dead

## It never dies before it has done its one trick. Hurt enough on the way in, it stops strolling.
func _brace(amount: float) -> float:
	var free := maxf(0.0, hp - max_hp * BRACE); var over := maxf(0.0, amount - free)
	amount = minf(minf(amount, free) + over * 0.1, maxf(0.0, hp - max_hp * 0.1))
	if _angry_t <= 0.0 and hp - amount < max_hp * 0.7: _angry_t = 0.01; _provoked()
	return amount
## Subclass hook: somebody is shooting it to pieces before it got anywhere.
func _provoked() -> void: pass

func stagger_at() -> float: return STAGGER
func stagger_time() -> float: return 0.0
func _stagger() -> void:
	_poise = 0.0; struck = true; _steady_t = 12.0; _staggered()
	do_act(&"dazed", global_position, stagger_time())
## Subclass hook: a good shot stopped the attack. Host only.
func _staggered() -> void: pass

func _wear(p: Dictionary, amount: float) -> void:
	p.hp -= amount
	if p.hp > 0.0: return
	p.hp = 0.0
	if Game.bosses: Game.bosses.host_event(&"ev_break", [uid, p.name])
	else: break_part(p.name)

## Subclass hook: is it winding up something a good shot can stop?
func _open_guard() -> bool: return false
## Subclass hook: phase changes. Host only.
func _hurt_check() -> void: pass

## Every machine.
func break_part(n: String) -> void:
	var p := part(n)
	if p.is_empty() or not p.on: return
	p.hp = 0.0; set_weak(n, false); broken += 1
	var at: Vector3 = p.node.global_position
	if rig.has(n): rig[n].visible = false
	if Game.fx:
		Game.fx.explosion(at, radius * 0.9, &"shell"); Game.fx.impact(at, Color("#ffb62e"), 24)
		Game.fx.shake(0.7, global_position)
	Audio.play_at(&"wall_break", at)
	part_broken.emit(n)
	begin_act(&"kneel", at, kneel_time())
func kneel_time() -> float: return 7.0

func apply_slow(factor: float, time: float) -> void:
	_slow_v = maxf(clampf(factor, 0.0, 0.8) * slow_take, _slow_v if _slow_t > 0.0 else 0.0); _slow_t = maxf(_slow_t, minf(time, 4.0))
## Where turrets should aim.
func aim_point() -> Vector3: return global_position + Vector3.UP * height * 0.5

func die() -> void:
	if dead: return
	dead = true; hp = 0.0; _queue.clear(); _rings.clear(); _drop()
	for p in parts: set_weak(p.name, false)
	begin_act(&"die", global_position)
	died.emit(self)

# ---------------------------------------------------------------- acts

## Host: everybody plays this act now. Queued while another heavy act is running.
func do_act(a: StringName, to := Vector3.ZERO, seconds := 0.0) -> void:
	if not Net.is_host(): return
	if Game.bosses and uid > 0: Game.bosses.host_event(&"ev_act", [uid, a, to, seconds])
	else: begin_act(a, to, seconds)

## Every machine.
func begin_act(a: StringName, to := Vector3.ZERO, seconds := 0.0) -> void:
	if dead and a != &"die" : return
	if a != &"die" and busy() and act in [&"kneel", &"rip", &"rage"] and a in [&"kneel", &"rip", &"rage"]:
		_queue.append([a, to, seconds]); return
	if a in [&"kneel", &"dazed", &"rip", &"rage"]: _drop()
	act = a; act_t = 0.0; act_to = to; _landed = false; _poise = 0.0
	act_len = seconds if seconds > 0.0 else float(ACTS[a][0])
	if a == &"rage" and not final_boss and not furious:
		furious = true; might *= FURY; Audio.play_at(voice(), aim_point(), 8.0, 0.88)
		if Game.hud: Game.hud.toast("%s is furious" % display_name, Color("#e8423a"))
	_begin(a)

## Something falls after so many seconds, and its marks have been on the ground since now. Call it on every machine, from _begin.
func blow(after: float, marks: Array, f: Callable) -> void: _later.append({"t": after, "marks": marks, "f": f})
func blow_disc(at: Vector3, r: float, after: float, amount: float, share: float) -> void:
	blow(after, [GroundWarn.disc(get_parent(), at, r, after)], strike.bind(at, r, amount, share))
## Gold: this one is jumped over.
func blow_ring(at: Vector3, max_r: float, seconds: float, after: float, amount: float, share: float, wait := 0.0) -> void:
	blow(after, [GroundWarn.disc(get_parent(), at, max_r, after, GroundWarn.GOLD).later(wait)], ring.bind(at, max_r, seconds, amount, share))
## A slice in front of it, from where it stands toward a spot.
func blow_cone(to: Vector3, r: float, half: float, after: float, amount: float, share: float, tint := GroundWarn.RED, wait := 0.0) -> void:
	var at := global_position; var dir := _flat(to - at); var mid := atan2(dir.z, dir.x); var me := Vector2(at.x, at.z)
	blow(after, [GroundWarn.cone(get_parent(), at, dir, r, half, after, tint).later(wait)], func() -> void:
		var inside := func(q: Vector2) -> bool: return GroundWarn.in_cone(q, me, mid, r, half)
		maul_if(inside, share); wreck_if(inside, r, amount)
		if Game.fx:
			Game.fx.shake(clampf(height * 0.03, 0.2, 1.0), at)
			for k in 9:
				var d := dir.rotated(Vector3.UP, (k / 4.0 - 1.0) * half); Game.fx.build_puff(at + d * r * (0.55 if k % 2 else 0.9), Vector2.ONE * r * 0.3))
func _flat(v: Vector3) -> Vector3: v.y = 0.0; return v.normalized() if v.length() > 0.1 else forward()
func _drop() -> void:
	for o in _later: for m in o.marks: if is_instance_valid(m): m.queue_free()
	_later.clear()
func _tick_later(dt: float) -> void:
	var due: Array[Callable] = []
	for i in range(_later.size() - 1, -1, -1):
		_later[i].t -= dt
		if _later[i].t <= 0.0: due.append(_later[i].f); _later.remove_at(i)
	due.reverse()
	for f in due: f.call()

func busy() -> bool: return act != &"walk" and act_t < act_len
## Hooks: act started, blow landed. Both run on every machine; only the host deals damage.
func _begin(_a: StringName) -> void: pass
func _land(_a: StringName) -> void: pass

func _tick_act(dt: float) -> void:
	if act == &"walk": return
	act_t += dt
	var hit: float = ACTS[act][1]
	if not _landed and hit >= 0.0 and act_t >= hit: 
		_landed = true
		if act == &"enter": _arrive()
		elif act == &"intro":
			if Game.fx:
				Game.fx.shake(1.3, global_position)
				for k in 3: Game.fx.shockwave(global_position + Vector3.UP * (1.0 + height * 0.28 * k), height * (1.8 + 0.7 * k), Color("#e8423a"), 1.4 + 0.3 * k)
		else:
			if not act in [&"dazed", &"kneel", &"horn", &"roar", &"dive"]: struck = true
			_land(act)
			if furious and not dead and not act in [&"rage", &"intro"]: blow_ring(global_position + forward() * radius, QUAKE_R, 1.2, QUAKE_AFTER, 240.0, 0.35)
	if act_t >= act_len and act != &"die":
		act = &"walk"; act_t = 0.0
		if not _queue.is_empty():
			var q: Array = _queue.pop_front(); begin_act(q[0], q[1], q[2])

# ---------------------------------------------------------------- moving and thinking

func speed() -> float: return base_speed * (1.0 - (_slow_v if _slow_t > 0.0 else 0.0)) * (HURRY if _angry_t > 0.0 and not struck else 1.0)
func forward() -> Vector3: return -global_basis.z
## The fastest it ever goes on foot, and how quickly it turns on the way.
func pace() -> float: return PACE
func nimble() -> float: return 0.9

func _physics_process(dt: float) -> void:
	_t += dt
	if standing():
		_hold = maxf(0.0, _hold - dt); _tick_act(dt); _last = global_position; _walk_w = lerpf(_walk_w, 0.0, 1.0 - exp(-dt * 5.0))
		return
	if _on_mark: _on_mark = false; if Net.is_host() and not dead: _released()
	if grit > 0.0: _heat = maxf(0.0, _heat - max_hp / grit * dt)
	_steady_t = maxf(0.0, _steady_t - dt)
	if _angry_t > 0.0 and not struck and not asleep:
		_angry_t += dt
		if _angry_t > BRACE_TIME: struck = true
	_slow_t = maxf(0.0, _slow_t - dt)
	asleep = not final_boss and Game.horde != null and Game.horde.relaxed
	_tick_act(dt)
	if not dead: _tick_later(dt)
	if act == &"enter" and not dead: _entering(dt)
	if not dead:
		if Net.is_host():
			_tick_rings(dt)
			if not asleep and not final_boss: _alive += dt
			if _alive > FURY_AT and not furious and not asleep and not busy(): do_act(&"rage", global_position)
			if not asleep and GameState.active() and not busy(): _think(dt)
			elif not asleep and act == &"charge": _think(dt)
		elif _net_pos != Vector3.INF and act != &"enter":
			global_position = global_position.lerp(_net_pos, 1.0 - exp(-dt * 8.0)); rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-dt * 8.0))
	if Game.terrain and not dead: global_position.y = lerpf(global_position.y, Game.terrain.height_at(global_position.x, global_position.z), 1.0 - exp(-dt * 6.0))
	var d := Vector2(global_position.x - _last.x, global_position.z - _last.z).length(); _last = global_position
	_walk_w = lerpf(_walk_w, 1.0 if d > 0.002 and not dead else 0.0, 1.0 - exp(-dt * 5.0))
	var was := _cycle
	_cycle += d / _stride
	if d < 10.0:
		if floorf(_cycle) > floorf(was): _plant(-1.0)
		if floorf(_cycle + 0.5) > floorf(was + 0.5): _plant(1.0)

## Subclass brain. Host only, not called while an act is running.
func _think(_dt: float) -> void: pass

func turn_to(to: Vector3, dt: float, rate := 1.2) -> float:
	var want := atan2(-(to.x - global_position.x), -(to.z - global_position.z))
	var diff := angle_difference(rotation.y, want)
	rotation.y += clampf(diff, -rate * dt, rate * dt)
	return absf(diff)

## Heavy things do not glide: they surge off each planted foot.
func advance(to: Vector3, v: float, dt: float) -> void:
	var off := turn_to(to, dt, nimble())
	if off > 1.2: return
	var surge := 1.0 + 0.45 * sin(_cycle * TAU * 2.0 + 0.6)
	var d := to - global_position; d.y = 0.0
	var dir := forward() if d.length() > radius * 2.0 else d.normalized()
	global_position += dir * minf(minf(v * surge, pace()) * dt, d.length())

func _plant(side: float) -> void:
	var at := global_position + global_basis.x * side * radius * 0.5 + forward() * _leg * 0.4
	if Game.fx:
		Game.fx.shake(clampf(height * 0.018, 0.08, 0.6), at)
		Game.fx.build_puff(at, Vector2.ONE * radius * 0.9)
	Audio.play_at(&"colossus_step", at, lerpf(-8.0, 2.0, clampf(height / 32.0, 0, 1)), clampf(1.3 - height * 0.015, 0.75, 1.2))
	if Net.is_host() and Game.horde and tread > 0.0: Game.horde.hurt_attractors(at, radius * 0.6, tread * minf(might, 1.0))

## Push through whatever is touching us. wall_dps INF crushes walls outright; Titan walls always
## have to be chewed down. Returns true while something still stands in the way.
func bump(dt: float, wall_dps: float, other_dps: float) -> bool:
	_bump_t -= dt
	if _bump_t > 0.0 or Game.build == null: return _stalled
	const EVERY := 0.15
	_bump_t = EVERY; _stalled = false
	var ahead := global_position + forward() * radius * 0.45
	for b: Building in Game.build.in_radius(ahead, radius + 6.0):
		if b.dead or b.data.walkable or b.data.kind in ["siren", "core"] or b.get_meta(&"dim", false) or b.edge_distance(ahead) > radius * 0.75: continue
		var wall := b.data.kind in ["wall", "gate"]; var amount := other_dps * EVERY
		if wall:
			# An Aegis dome can still hold a crushed wall for a moment, so this is not infinite.
			if wall_dps == INF and b.data.id != "titan_wall": amount = b.max_hp() * 3.0
			elif b.data.id == "titan_wall": amount = (1500.0 if wall_dps == INF else wall_dps * 0.6) * EVERY * might
			else: amount = wall_dps * EVERY
		if wall and Game.fx: Game.fx.impact(b.center(), Color("#c88a4e"), 6)
		wreck(b, amount)
		# The sun cannot be hurt while it is spared: whoever waited for it to fall stood there for the better part of a minute.
		if not b.dead and b.data.kind != "dawn": _stalled = true
	return _stalled

# ---------------------------------------------------------------- what it is after

## The burning Dawn Engine draws them while it lies ahead of them. Once put out it is left alone for a while, so a
## village nobody minds always gets its sun back.
func sun() -> Building:
	var d := Game.dawn
	if d == null or not d.running() or not is_instance_valid(d.b) or d.b.dead or (Game.bosses and Game.bosses.sun_spared()): return null
	return d.b if Vector2(d.b.position.x - global_position.x, d.b.position.z - global_position.z).length() < hall_distance() + 6.0 else null

## The nearest player worth its while: on their feet, and not leaving the village to itself.
func prey(reach: float) -> Node3D:
	var best: Node3D = null; var bd := reach
	for id: int in Game.players:
		var p := DreadGate._target(id)
		if p == null: continue
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if d < bd: bd = d; best = p
	return best

## Smaller games and early bosses hit softer.
func bite() -> float: return lerpf(0.7, 1.0, clampf(might, 0.0, 1.0))

## Players in the circle lose this share of their full health, before their vest. once: those hit already, for blows that last.
func maul(at: Vector3, r: float, share: float, once := {}) -> void:
	if not Net.is_host() or share <= 0.0: return
	for id: int in Game.players:
		var p: Node3D = Game.players[id]
		if once.has(id) or not is_instance_valid(p) or not p.is_inside_tree() or p.global_position.distance_to(at) > r: continue
		once[id] = true; _punched(share); p.call(&"take_damage", float(p.get(&"max_hp")) * share * bite(), &"hit", at)
	# Soldiers and lures are made of simpler stuff.
	if Game.horde:
		for a: Dictionary in Game.horde._att:
			if a.n and is_instance_valid(a.n) and not a.n is PlayerController and not a.n is RemotePlayer and not once.has(a.n) and a.p.distance_to(at) < r + a.b: once[a.n] = true; a.n.take_damage(80.0 * share)

## For test runs: how often it hit a player, and with how much of their health in all.
func _punched(share: float) -> void: dealt["hits"] = dealt.get("hits", 0) + 1; dealt["hurt"] = dealt.get("hurt", 0.0) + share * bite()
## Players inside a painted shape, and buildings that stand in it.
func maul_if(inside: Callable, share: float) -> void:
	if not Net.is_host(): return
	for id: int in Game.players:
		var p: Node3D = Game.players[id]
		if not is_instance_valid(p) or not p.is_inside_tree() or not inside.call(Vector2(p.global_position.x, p.global_position.z)): continue
		_punched(share); p.call(&"take_damage", float(p.get(&"max_hp")) * share * bite(), &"hit", global_position)
	if Game.horde:
		for a: Dictionary in Game.horde._att:
			if a.n and is_instance_valid(a.n) and not a.n is PlayerController and not a.n is RemotePlayer and inside.call(Vector2(a.p.x, a.p.z)): a.n.take_damage(80.0 * share)
func wreck_if(inside: Callable, reach: float, amount: float) -> void:
	if Game.build == null or not Net.is_host(): return
	for b: Building in Game.build.in_radius(global_position, reach + BuildSystem.REACH):
		if not b.data.walkable and inside.call(Vector2(b.position.x, b.position.z)): wreck(b, amount * might, true)

## Share of the Dawn Engine's health that one well-aimed blow takes.
func sun_blow() -> float: return 0.2

## All damage of ours to one building goes through here. aimed: a fist, not a footstep.
func wreck(b: Building, amount: float, aimed := false) -> void:
	if Game.build == null or b.dead: return
	if b.data.kind == "dawn" and Game.dawn and Game.dawn.lit:
		if Game.bosses and Game.bosses.sun_spared(): return
		if aimed: amount = maxf(amount, b.max_hp() * sun_blow())
	elif b == Game.build.town_hall and Game.bosses: amount = Game.bosses.hall_blow(amount, final_boss)
	Game.build.striker = -1 - uid
	if amount > 0.0: Game.build.damage(b.uid, amount * (smash if b != Game.build.town_hall else 1.0), &"boss")
func wreck_area(at: Vector3, r: float, amount: float, aimed := true) -> void:
	if Game.build == null or amount <= 0.0: return
	for b: Building in Game.build.in_radius(at, r + BuildSystem.REACH):
		var d := b.edge_distance(at)
		if d <= r: wreck(b, amount * (1.0 - 0.5 * d / maxf(r, 0.01)), aimed)

## Best nearby thing to swat: the sun, then turrets. Walls are crushed by walking.
func swat_target(reach: float) -> Building:
	if Game.build == null: return null
	var best: Building = null; var score := INF
	for b: Building in Game.build.in_radius(global_position, reach + 4.0):
		if b.dead or b.data.walkable or b.data.kind in ["siren", "core", "wall", "gate"] or b.get_meta(&"dim", false): continue
		var d := b.edge_distance(global_position)
		if d > reach or (b.data.kind == "dawn" and Game.bosses and Game.bosses.sun_spared()): continue
		var side := (b.global_position - global_position).normalized().dot(forward())
		if side < -0.2: continue
		var s := d - (40.0 if b.data.kind == "dawn" else 12.0 if b.data.kind == "turret" else 0.0) - side * 4.0
		if s < score: score = s; best = b
	return best

## A blow on the ground: buildings, and a share of the health of players. Host deals, everyone sees.
func strike(at: Vector3, r: float, amount: float, share: float) -> void:
	if Game.fx:
		Game.fx.explosion(at, r, &"shell"); Game.fx.shockwave(at + Vector3.UP * 0.3, r * 2.2, Color("#ffcf8a"), 0.7)
		Game.fx.build_puff(at, Vector2.ONE * r); Game.fx.shake(clampf(height * 0.035, 0.2, 1.1), at)
	Audio.play_at(&"explosion_big", at)
	if not Net.is_host(): return
	wreck_area(at, r, amount * might)
	maul(at + Vector3.UP, r, share)

## Expanding ring along the ground. Players can jump it, and lose this share of their health if they do not.
func ring(at: Vector3, max_r: float, seconds: float, amount: float, share: float, color := Color("#ff4a2a")) -> void:
	if Game.fx: Game.fx.jump_ring(at + Vector3.UP * 0.5, max_r, color, seconds); Game.fx.shake(1.0, at)
	if Net.is_host(): _rings.append({"at": at, "r": 0.0, "max": max_r, "v": max_r / seconds, "dmg": amount * might, "share": share, "hit": {}})

func _tick_rings(dt: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		var g := _rings[i]; var from: float = g.r; g.r += g.v * dt
		if Game.build:
			for b: Building in Game.build.in_radius(g.at, g.r):
				if g.hit.has(b.uid) or b.data.walkable: continue
				g.hit[b.uid] = true
				wreck(b, g.dmg * (1.0 - 0.6 * g.r / g.max))
		for id in Game.players:
			var p: Node3D = Game.players[id]
			if not is_instance_valid(p) or g.hit.has(-id): continue
			var d := Vector2(p.global_position.x - g.at.x, p.global_position.z - g.at.z).length()
			if d < from or d > g.r + 0.6: continue
			g.hit[-id] = true
			var ground := Game.terrain.height_at(p.global_position.x, p.global_position.z) if Game.terrain else 0.0
			if p.global_position.y - ground < 0.7 and p.has_method(&"take_damage"): _punched(float(g.share)); p.call(&"take_damage", float(p.get(&"max_hp")) * float(g.share) * bite(), &"hit", g.at)
		if g.r >= g.max: _rings.remove_at(i)

# ---------------------------------------------------------------- network state

func net_pack() -> Array: return [uid, global_position.x, global_position.z, rotation.y, hp]
## Something only this kind does, on every machine. See BossManager.ev_do.
func told(_what: StringName, _args: Array) -> void: pass
func net_unpack(a: Array) -> void:
	_net_pos = Vector3(a[1], global_position.y, a[2]); _net_yaw = a[3]
	if a[4] < hp: _flash = 0.6
	hp = a[4]

# ---------------------------------------------------------------- animation

func want(n: String, rot: Vector3, pos := Vector3.ZERO) -> void:
	if not _rot.has(n): return
	_want_rot[n] = _want_rot.get(n, Vector3.ZERO) + rot; _want_pos[n] = _want_pos.get(n, Vector3.ZERO) + pos

func _process(dt: float) -> void:
	_want_rot.clear(); _want_pos.clear(); _want_fk.L = 0.0; _want_fk.R = 0.0
	_walk_pose()
	_pose(act, clampf(act_t / maxf(act_len, 0.01), 0.0, 1.0))
	if asleep and not dead and act != &"enter": _sleep_pose()
	if act == &"dazed" and Game.fx and randf() < dt * 9.0:
		# Seeing stars.
		var a := _t * 5.0 + randf() * 2.0; Game.fx.glint((rig.Head.global_position if rig.has("Head") else aim_point()) + Vector3(cos(a) * radius * 0.7, radius * 0.8, sin(a) * radius * 0.7), "usd")
	want("RibL", Vector3(0, 1.75 * _open_ribs, 0)); want("RibR", Vector3(0, -1.75 * _open_ribs, 0))
	var k := 1.0 - exp(-dt * float(ACTS[act][2]))
	for n: String in _rot:
		_rot[n] = _rot[n].lerp(_want_rot.get(n, Vector3.ZERO), k); _pos[n] = _pos[n].lerp(_want_pos.get(n, Vector3.ZERO), k)
	for n in rig:
		var rest := _rest[n]; var b := Basis.from_euler(_rot[n]); var at := rest.origin + _pos[n]
		if n == "Body":
			# Lean from the hips, wherever the artist put the origin.
			var hip := Vector3(0, _leg - rest.origin.y, 0); at += hip - b * hip
		rig[n].transform = Transform3D(b * rest.basis, at)
	model.position = _pos.Root; model.rotation = _rot.Root
	if _thigh > 0.0:
		for s: String in ["L", "R"]: _fk[s] = lerpf(_fk[s], _want_fk[s], k); _solve_leg(s)
	_glow(dt)

## Two-bone reach for the planted foot, so knees bend whenever the hips drop.
func _solve_leg(s: String) -> void:
	var a := _thigh; var b := _leg - a; var f: Vector2 = _foot[s]
	var down := maxf(_leg + _pos.Root.y - f.y, a * 0.35)
	var d := clampf(sqrt(f.x * f.x + down * down), absf(a - b) + 0.02, (a + b) * 0.9995)
	var hip := atan2(f.x, down) + acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee := acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0)) - PI
	var w: float = _fk[s]
	hip = lerpf(hip, 0.0, w); knee = lerpf(knee, 0.0, w)
	for x: Array in [["Leg" + s, hip], ["Shin" + s, knee], ["Knee" + s, knee * 0.5]]:
		var n: String = x[0]
		if rig.has(n): rig[n].transform = Transform3D(Basis.from_euler(_rot[n] + Vector3(x[1], 0, 0)) * _rest[n].basis, _rest[n].origin + _pos[n])

func _glow(dt: float) -> void:
	if _flash > 0.0 or dead:
		_flash = maxf(0.0, _flash - dt * 6.0)
		for m in _meshes: m.set_instance_shader_parameter(&"flash", _flash * 0.6)
	elif furious:
		for m in _meshes: m.set_instance_shader_parameter(&"flash", 0.12 + 0.08 * sin(_t * 7.0))
	for p in parts:
		if not p.weak or not p.on: continue
		var beat := 0.5 + 0.5 * sin(_t * (3.0 + phase * 1.6))
		if p.halo == null:
			for m: MeshInstance3D in p.skin: m.set_instance_shader_parameter(&"flash", maxf(_flash * 0.6, 0.28 * beat))
			continue
		(p.halo as Node3D).scale = Vector3.ONE * (0.85 + 0.25 * beat)
		((p.halo as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", 0.3 + 0.45 * beat)
		_show_mark(p, beat)
	if rig.has("Heart"): rig.Heart.transform = rig.Heart.transform.scaled_local(Vector3.ONE * (1.0 + 0.14 * _open_ribs * pow(maxf(0.0, sin(_t * 5.5)), 4.0)))

## The mark shows from the front only, and for small ones only close by. Nobody aiming (a resting camera), no mark.
func _show_mark(p: Dictionary, beat: float) -> void:
	var k := (p.halo as Node3D).get_node_or_null(^"Mark") as MeshInstance3D
	if k == null: return
	var me := Game.player; var cam := get_viewport().get_camera_3d(); var a := 0.0
	if cam and me and me.camera == cam and not asleep:
		var to := cam.global_position - global_position; var d := to.length(); to.y = 0.0
		a = clampf(to.normalized().dot(forward()) * 3.0 + 1.0, 0.0, 1.0) * (1.0 if final_boss else 1.0 - smoothstep(45.0, 70.0, d))
	k.visible = a > 0.02
	var m: ShaderMaterial = k.material_override; m.set_shader_parameter("power", a * 0.95); m.set_shader_parameter("beat", beat)

func _walk_pose() -> void:
	var w := _walk_w; var h := height; var reach := _reach()
	for s: Array in [["LegL", 0.0], ["LegR", 0.5]]:
		var u := fposmod(_cycle + s[1], 1.0); var x: float; var lift := 0.0
		if u < STANCE: x = lerpf(reach, -reach, u / STANCE)
		else:
			var k := (u - STANCE) / (1.0 - STANCE)
			x = lerpf(-reach, reach, k * k * (3.0 - 2.0 * k)); lift = sin(k * PI) * _leg * 0.22
		if _thigh > 0.0: _foot[(s[0] as String).right(1)] = Vector2(x, lift * 1.3) * w
		else: want(s[0], Vector3(asin(clampf(x / _leg, -0.9, 0.9)) * w, 0, 0), Vector3(0, lift * w, 0))
	var c := cos(_cycle * TAU); var sn := sin(_cycle * TAU)
	var idle := sin(_t * 1.3) * (1.0 - w)
	# Weight rolls over the planted foot, shoulders twist against the hips, the head lags behind.
	want("Root", Vector3.ZERO, Vector3(0, (absf(sn) - 0.6) * h * 0.012 * w - _leg * 0.06 * (w if _thigh > 0.0 else 0.0), 0))
	want("Body", Vector3(-0.07 * w + idle * 0.012, -0.10 * c * w, -0.055 * sn * w), Vector3(-sn * h * 0.012 * w, idle * h * 0.004, 0))
	want("Head", Vector3(0.05 * w + 0.03 * sin(_cycle * TAU * 2.0) * w, 0.07 * c * w, 0.05 * sn * w))
	want("ArmL", Vector3(-0.42 * c * w + idle * 0.03, 0, -0.10)); want("ArmR", Vector3(0.42 * c * w + idle * 0.03, 0, 0.10))
	want("ForeL", Vector3(0.22 + 0.2 * maxf(0.0, -c) * w, 0, 0)); want("ForeR", Vector3(0.22 + 0.2 * maxf(0.0, c) * w, 0, 0))

## 0..1 ramp that starts at a and is done at b.
static func ramp(u: float, a: float, b: float) -> float: return smoothstep(a, b, u)

func _sleep_pose() -> void:
	var br := sin(_t * 1.1)
	want("Root", Vector3.ZERO, Vector3(0, -_leg * 0.55, 0))
	_want_fk.L = 1.0; _want_fk.R = 1.0
	want("LegL", Vector3(1.25, 0, -0.2)); want("LegR", Vector3(1.25, 0, 0.2))
	want("Body", Vector3(-0.22 + br * 0.025, 0, 0)); want("Head", Vector3(-0.45 + br * 0.03, 0, 0.12))

## Pose library shared by all of them. u is 0..1 through the act.
func _pose(a: StringName, u: float) -> void:
	var t := act_t; var h := height
	var shake := Vector3(sin(t * 41.0), 0, sin(t * 53.0))
	match a:
		&"intro":
			var k := ramp(t, 0.0, 0.7) * (1.0 - ramp(t, act_len - 0.7, act_len)); var wind := ramp(t, 0.0, 0.6) * (1.0 - ramp(t, 0.7, 1.0)); var beat := absf(sin(t * 8.5)) * ramp(t, 0.9, 1.1)
			want("Head", Vector3(0.55 * k - 0.5 * wind, 0.14 * sin(t * 2.4) * k, 0) + shake * 0.025 * k)
			match kind:
				"hulk":
					# Beats its chest.
					want("Body", Vector3(0.3 * k - 0.4 * wind, 0.12 * sin(t * 8.5) * k, 0)); want("ArmL", Vector3(1.0 * k, 0, 0.15 - 0.7 * beat) * k); want("ArmR", Vector3(1.0 * k, 0, 0.7 * beat - 0.15) * k)
					want("ForeL", Vector3(1.5 * k, 0, 0)); want("ForeR", Vector3(1.5 * k, 0, 0))
				"broodmother":
					# Rears up, and everything on her wobbles.
					want("Body", Vector3(0.5 * k - 0.5 * wind, 0, 0.08 * sin(t * 7.0) * k)); want("Sacs", Vector3(0, 0, 0.2 * sin(t * 11.0) * k), Vector3(0, 0.12 * height * 0.2 * beat * k, 0))
					want("ArmL", Vector3(1.6 * k, 0, -1.1 * k)); want("ArmR", Vector3(1.6 * k, 0, 1.1 * k))
				"dreadnought":
					# The horn first, then the other fist.
					want("Body", Vector3(0.28 * k, 0, 0) + shake * 0.01 * k); want("ArmR", Vector3(1.7 * k, 0, 0.15 * k)); want("ForeR", Vector3(1.0 * k, 0, 0)); want("ArmL", Vector3(2.4 * k, 0, -0.4 * k - 0.15 * beat))
				"burrower":
					# Shakes the dirt off, both shovels up.
					want("Body", Vector3(0.34 * k - 0.5 * wind, 0.22 * sin(t * 13.0) * k * (1.0 - ramp(t, 1.8, 2.4)), 0)); want("ArmL", Vector3(1.9 * k + 0.3 * beat, 0, -0.7 * k)); want("ArmR", Vector3(1.9 * k + 0.3 * beat, 0, 0.7 * k))
				"juggler":
					# Laughs until he has to hold his belly.
					want("Body", Vector3(0.38 * k - 0.45 * wind + 0.09 * beat * k, 0, 0.07 * sin(t * 4.0) * k)); want("ArmL", Vector3(2.5 * k, 0, -0.8 * k - 0.2 * beat)); want("ForeL", Vector3(0.5 * k, 0, 0))
					want("ArmR", Vector3(0.7 * k, 0, -0.5 * k)); want("ForeR", Vector3(1.4 * k, 0, -0.5 * k))
				_:
					want("Body", Vector3(0.3 * k - 0.6 * wind, 0, 0) + shake * 0.014 * k); want("ArmL", Vector3(1.5 * k, 0, -1.1 * k)); want("ArmR", Vector3(1.5 * k, 0, 1.1 * k))
			want("LegL", Vector3(0, 0, -0.12 * k)); want("LegR", Vector3(0, 0, 0.12 * k))
		&"roar", &"rage", &"gloat":
			var k := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, act_len - 0.6, act_len)); var wind := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, 0.5, 0.8))
			want("Body", Vector3(0.26 * k - 0.5 * wind, 0, 0) + shake * 0.012 * k)
			want("Head", Vector3(0.5 * k - 0.4 * wind, 0.12 * sin(t * 2.2) * k, 0) + shake * 0.02 * k)
			var up := 1.9 if a == &"rage" else 2.5 if a == &"gloat" else 0.7
			want("ArmL", Vector3(up * k, 0, -0.75 * k)); want("ArmR", Vector3(up * k, 0, 0.75 * k))
			want("LegL", Vector3(0, 0, -0.12 * k)); want("LegR", Vector3(0, 0, 0.12 * k))
		&"swat", &"hurl":
			var arm := "ArmR" if to_local(act_to).x >= 0.0 else "ArmL"; var s := 1.0 if arm == "ArmR" else -1.0
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.2); var hit := ramp(t, at - 0.15, at + 0.03); var back := ramp(t, at + 0.55, act_len)
			want(arm, Vector3(2.7 * up - 1.7 * hit, 0, s * 0.5 * (up - hit)) * (1.0 - back))
			want("Fore" + arm.right(1), Vector3(0.9 * (up - hit) - 0.2 * hit, 0, 0) * (1.0 - back))
			want("Body", Vector3(0.16 * up - 0.72 * hit, s * (-0.35 * up + 0.6 * hit), 0) * (1.0 - back))
			want("Head", Vector3(-0.1, s * -0.2, 0) * up * (1.0 - back))
		&"sweep":
			# One arm all the way out, held there, then round in front of it. Enraged it comes back the same way.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.35); var hit := ramp(t, at - 0.2, at + 0.1); var back := ramp(t, act_len - 0.9, act_len)
			var again := ramp(t, at + 1.0, at + 1.3) if act_len > 4.0 else 0.0; var turn := -0.75 * up + 1.6 * hit - 1.5 * again
			want("ArmR", Vector3(1.0 * up + 0.3 * hit, 0, 1.25 * up - 0.5 * hit) * (1.0 - back)); want("ForeR", Vector3(0.15 * up, 0, 0) * (1.0 - back))
			want("ArmL", Vector3(-0.4 * up, 0, -0.5 * up) * (1.0 - back))
			want("Body", Vector3(-0.3 * up, turn, 0) * (1.0 - back)); want("Head", Vector3(-0.15 * up, -turn * 0.5, 0) * (1.0 - back))
		&"crack":
			# One foot goes up. Everybody knows what comes next.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.25); var hit := ramp(t, at - 0.12, at + 0.03); var back := ramp(t, at + 0.6, act_len)
			if _thigh > 0.0: _foot["R"] = Vector2(_thigh * 0.8 * up, _leg * 0.42 * up * (1.0 - hit)) * (1.0 - back)
			want("Body", Vector3(0.22 * up - 0.5 * hit, 0, 0.1 * up * (1.0 - hit)) * (1.0 - back)); want("Head", Vector3(-0.25 * up, 0, 0) * (1.0 - back))
			want("ArmL", Vector3(0.3 * up, 0, -0.9 * up + 0.5 * hit) * (1.0 - back)); want("ArmR", Vector3(0.3 * up, 0, 0.9 * up - 0.5 * hit) * (1.0 - back))
		&"barrage":
			# Both hands full, high above its head, and away with it.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.25); var hit := ramp(t, at - 0.15, at + 0.05); var back := ramp(t, at + 0.7, act_len)
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(3.0 * up - 1.5 * hit, 0, s * 0.35 * up) * (1.0 - back)); want("ForeL" if s < 0.0 else "ForeR", Vector3(0.6 * (up - hit), 0, 0) * (1.0 - back))
			want("Body", Vector3(0.4 * up - 0.65 * hit, 0, 0) * (1.0 - back)); want("Head", Vector3(0.3 * up, 0, 0) * (1.0 - back))
		&"spray":
			# A deep breath, then a whole sweep of the head.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.3); var out := ramp(t, at - 0.2, at); var back := ramp(t, at + 0.7, act_len)
			want("Body", Vector3(0.45 * up - 0.7 * out, 0, 0) * (1.0 - back)); want("Head", Vector3(0.5 * up - 0.7 * out, sin((t - at) * 9.0) * 0.7 * out, 0) * (1.0 - back))
		&"slam", &"shock", &"bash", &"smash":
			var hit_at: float = ACTS[a][1]
			var up := ramp(t, 0.0, hit_at - 0.2); var hit := ramp(t, hit_at - 0.14, hit_at + 0.03); var back := ramp(t, hit_at + 0.6, act_len)
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(2.9 * up - 1.6 * hit, 0, s * -0.22 * up) * (1.0 - back))
				want("ForeL" if s < 0.0 else "ForeR", Vector3(0.7 * (up - hit) - 0.2 * hit, 0, 0) * (1.0 - back))
			want("Body", Vector3(0.24 * up - 0.95 * hit, 0, 0) * (1.0 - back)); want("Head", Vector3(0.2 * up + 0.3 * hit, 0, 0) * (1.0 - back))
			want("Root", Vector3.ZERO, Vector3(0, (0.02 if _thigh > 0.0 else 0.1) * _leg * up - _leg * 0.3 * hit, 0) * (1.0 - back))
		&"crush":
			# Both hands lift a boulder over its head and close on it.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.45) * (1.0 - ramp(t, act_len - 0.9, act_len)); var shut := ramp(t, at - 0.2, at)
			var tremble := 0.05 * sin(t * 42.0) * up * (1.0 - shut)
			for s: float in [-1.0, 1.0]:
				var e := "L" if s < 0.0 else "R"; want("Arm" + e, Vector3(2.75 * up, 0, s * (0.3 - 0.45 * shut) * up + tremble)); want("Fore" + e, Vector3((0.35 + 0.3 * shut) * up, 0, 0))
			want("Body", Vector3(-0.16 * up + 0.1 * shut * up, 0, 0)); want("Head", Vector3(-0.3 * up, 0, 0))
		&"pelt":
			# One hand after the other, up and over, as fast as it can.
			var at: float = ACTS[a][1]; var k := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, act_len - 0.6, act_len)); var gap := Colossus.PELT_GAP
			for s: float in [-1.0, 1.0]:
				var turn := fposmod((t - at) / (gap * 2.0) + (0.0 if s < 0.0 else 0.5), 1.0); var up := smoothstep(0.3, 0.92, turn)
				want("ArmL" if s < 0.0 else "ArmR", Vector3((0.7 + 2.1 * up) * k, 0, s * 0.3 * k)); want("ForeL" if s < 0.0 else "ForeR", Vector3((0.2 + 0.8 * up) * k, 0, 0))
			want("Body", Vector3(-0.12 * k, 0.22 * sin((t - at) / gap * PI) * k, 0)); want("Head", Vector3(0.1 * k, 0, 0))
		&"leap":
			# Down on its haunches, off the ground, and down again with both fists. The model flies, the shadow walks.
			var u0 := Colossus.CROUCH; var at: float = ACTS[a][1]; var down := ramp(t, 0.0, u0 - 0.15) * (1.0 - ramp(t, u0 - 0.1, u0 + 0.05)); var air := clampf((t - u0) / (at - u0), 0.0, 1.0)
			var up := ramp(t, u0 - 0.1, u0 + 0.2) * (1.0 - ramp(t, at - 0.15, at + 0.03)); var hit := ramp(t, at - 0.12, at + 0.03) * (1.0 - ramp(t, at + 0.35, act_len))
			want("Root", Vector3.ZERO, Vector3(0, -_leg * 0.42 * down + sin(air * PI) * height * 0.75 - _leg * 0.4 * hit, 0))
			want("Body", Vector3(-0.5 * down + 0.3 * up - 0.75 * hit, 0, 0)); want("Head", Vector3(0.35 * down - 0.2 * up + 0.3 * hit, 0, 0))
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(-0.8 * down + 2.8 * up + 1.1 * hit, 0, s * 0.35 * up)); want("ForeL" if s < 0.0 else "ForeR", Vector3(0.7 * up, 0, 0))
				if _thigh > 0.0: _foot["L" if s < 0.0 else "R"] = Vector2(_thigh * 0.45 * s * up, _leg * 0.3 * up)
		&"erupt":
			# It holds its belly, leans far back, and out it comes.
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.25); var hit := ramp(t, at - 0.12, at + 0.12); var back := ramp(t, act_len - 0.8, act_len)
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(0.7 * up - 0.5 * hit, 0, s * (-0.1 * up + 1.35 * hit)) * (1.0 - back))
				want("ForeL" if s < 0.0 else "ForeR", Vector3(1.2 * up * (1.0 - hit), s * 0.7 * up * (1.0 - hit), 0) * (1.0 - back))
			want("Body", Vector3(-0.32 * up + 0.66 * hit, 0, 0) * (1.0 - back) + shake * (0.03 * up * (1.0 - hit) + 0.015 * hit * (1.0 - back))); want("Head", Vector3(-0.3 * up + 0.7 * hit, 0, 0) * (1.0 - back))
		&"kneel":
			var k := ramp(t, 0.0, 0.55) * (1.0 - ramp(t, act_len - 1.2, act_len)); var s := -1.0 if to_local(act_to).x < 0.0 else 1.0
			var bad := "LegL" if s < 0.0 else "LegR"; var good := "LegR" if s < 0.0 else "LegL"
			if _thigh > 0.0:
				# One knee on the ground, the other foot planted in front.
				want("Root", Vector3.ZERO, Vector3(0, -(_leg - _thigh * 1.25) * k, 0))
				_want_fk[bad.right(1)] = k; want(bad, Vector3(-0.12 * k, 0, 0)); want("Shin" + bad.right(1), Vector3(-1.5 * k, 0, 0))
				_foot[good.right(1)] = Vector2(_thigh * 0.85 * k, 0)
			else:
				want("Root", Vector3.ZERO, Vector3(0, -_leg * 0.42 * k, 0))
				want(bad, Vector3(-1.15 * k, 0, 0)); want(good, Vector3(0.95 * k, 0, 0), Vector3(0, _leg * 0.06 * k, 0))
			want("Body", Vector3(-0.42 * k + 0.03 * sin(t * 3.0) * k, 0, -s * 0.14 * k)); want("Head", Vector3(-0.3 * k, 0, s * 0.15 * k))
			want("ArmL", Vector3(0.55 * k, 0, 0)); want("ArmR", Vector3(0.55 * k, 0, 0))
		&"rip":
			# Both hands claw at the chest, strain, then tear outward.
			var grab := ramp(t, 0.0, 0.8); var tear := ramp(t, 1.45, 1.75); var back := ramp(t, act_len - 0.7, act_len)
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(0.75 * grab + 0.35 * tear, 0, s * (-0.12 * grab + 1.5 * tear)) * (1.0 - back))
				want("ForeL" if s < 0.0 else "ForeR", Vector3(1.35 * grab * (1.0 - tear * 0.5), s * 0.75 * grab * (1.0 - tear), 0) * (1.0 - back))
			want("Body", Vector3(-0.4 * grab + 0.72 * tear, 0, 0) * (1.0 - back) + shake * 0.02 * grab * (1.0 - back))
			want("Head", Vector3(-0.35 * grab + 0.9 * tear, 0, 0) * (1.0 - back))
		&"horn":
			var k := ramp(t, 0.0, 0.6) * (1.0 - ramp(t, act_len - 0.6, act_len))
			want("ArmR", Vector3(1.6 * k, 0, 0.15 * k)); want("ForeR", Vector3(1.0 * k, 0, 0)); want("Body", Vector3(0.2 * k, 0, 0) + shake * 0.006 * k); want("Head", Vector3(0.45 * k, 0, 0))
		&"windup":
			var k := ramp(u, 0.0, 0.5)
			want("Body", Vector3(-0.55 * k, 0, 0) + shake * 0.015 * k); want("Head", Vector3(0.35 * k, 0, 0)); want("Root", Vector3.ZERO, Vector3(0, -_leg * 0.12 * k, _leg * 0.25 * k))
			want("LegR", Vector3(-0.5 + 0.5 * sin(t * 9.0), 0, 0) * k); want("ArmL", Vector3(-0.7 * k, 0, 0)); want("ArmR", Vector3(-0.7 * k, 0, 0))
		&"enter":
			if _digs:
				# One arm over the edge, then the other, then all of it.
				var out := ramp(t, 0.3, 2.7)
				want("Root", Vector3(0, 0, 0.12 * sin(t * 7.0) * (1.0 - out)), Vector3(0, -height * 1.15 * (1.0 - out), 0))
				var hold := 1.0 - ramp(t, 2.3, 2.9)
				want("ArmL", Vector3((2.5 + 0.5 * sin(t * 6.0)) * hold, 0, -0.3)); want("ArmR", Vector3((2.5 - 0.5 * sin(t * 6.0)) * hold, 0, 0.3))
			else:
				# Mind your head.
				var duck := (1.0 - ramp(t, 1.5, 2.3)) * clampf((height - 4.0) / 6.0, 0.35, 1.0)
				want("Body", Vector3(-0.75 * duck, 0, 0)); want("Head", Vector3(-0.2 * duck, 0, 0)); want("Root", Vector3.ZERO, Vector3(0, -_leg * 0.3 * duck, 0))
			var k := ramp(t, 2.7, 3.1) * (1.0 - ramp(t, act_len - 0.5, act_len))
			want("Body", Vector3(0.28 * k, 0, 0) + shake * 0.012 * k); want("Head", Vector3(0.45 * k, 0.12 * sin(t * 2.6) * k, 0))
			want("ArmL", Vector3(1.1 * k, 0, -0.9 * k)); want("ArmR", Vector3(1.1 * k, 0, 0.9 * k))
		&"charge":
			want("Body", Vector3(-0.5, 0, 0)); want("Head", Vector3(0.1, 0, 0)); want("ArmL", Vector3(0.9, 0, 0.2)); want("ArmR", Vector3(0.9, 0, -0.2))
		&"dazed":
			var k := 1.0 - ramp(u, 0.75, 1.0)
			want("Body", Vector3(0.16 + 0.08 * sin(t * 4.0), 0, 0.12 * sin(t * 3.1)) * k); want("Head", Vector3(0.1, 0.5 * sin(t * 5.0), 0.25 * cos(t * 5.0)) * k)
			want("ArmL", Vector3(0.2, 0, -0.5) * k); want("ArmR", Vector3(0.2, 0, 0.5) * k)
		&"spit":
			var up := ramp(t, 0.0, 0.8); var out := ramp(t, 0.85, 1.0); var back := ramp(t, 1.3, act_len)
			want("Body", Vector3(0.3 * up - 0.62 * out, 0, 0) * (1.0 - back)); want("Head", Vector3(0.55 * up - 0.85 * out, 0, 0) * (1.0 - back))
		&"die":
			_want_fk.L = ramp(t, 1.5, 2.0); _want_fk.R = _want_fk.L
			var stagger := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, 1.3, 1.9)); var fall := pow(clampf((t - 1.5) / 1.2, 0.0, 1.0), 2.2)
			want("Body", Vector3(0.35 * stagger - 0.12 * fall, 0.2 * sin(t * 5.0) * stagger, 0)); want("Head", Vector3(0.6 * stagger + 0.25 * fall, 0, 0.2 * fall))
			want("ArmL", Vector3(1.6 * stagger + 1.9 * fall, 0, -0.9 * stagger)); want("ArmR", Vector3(1.6 * stagger + 2.2 * fall, 0, 0.9 * stagger))
			want("LegL", Vector3(-0.35 * fall, 0, -0.06)); want("LegR", Vector3(0.25 * stagger, 0, 0.1))
			# Falls on its face, then sinks into the ground. The Colossus stays where it fell: it was an hour's work.
			want("Root", Vector3(-1.42 * fall, 0, 0.06 * fall), Vector3(0, radius * 0.35 * fall - (0.0 if final_boss else ramp(t, act_len - 1.1, act_len)) * radius * 1.6, 0))
