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
	&"walk": [0.0, -1.0, 9.0], &"roar": [3.4, 0.7, 6.0], &"swat": [2.6, 1.15, 13.0], &"slam": [2.8, 1.3, 13.0],
	&"shock": [3.0, 1.45, 13.0], &"kneel": [7.0, 0.55, 7.0], &"rip": [3.8, 1.7, 8.0], &"rage": [3.2, 0.9, 7.0],
	&"horn": [4.2, 1.7, 6.0], &"enter": [4.4, 3.0, 9.0], &"windup": [1.4, -1.0, 7.0], &"charge": [4.0, -1.0, 12.0], &"dazed": [2.8, 0.05, 7.0],
	&"bash": [1.7, 0.75, 14.0], &"spit": [1.9, 0.95, 9.0], &"gloat": [9999.0, 1.0, 4.0], &"die": [4.6, 2.7, 6.0]}
const PART_NAMES: Array[String] = ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "ShinL", "ShinR", "KneeL", "KneeR", "ForeL", "ForeR", "Chest", "Heart", "RibL", "RibR", "Eyes", "Crown", "Horn", "Sacs"]
## Who carries whom. Art may ship flat; this makes the limbs follow.
const PARENT := {"Head": "Body", "ArmL": "Body", "ArmR": "Body", "Chest": "Body", "Heart": "Chest", "RibL": "Chest", "RibR": "Chest", "Eyes": "Head", "Crown": "Head", "KneeL": "LegL", "KneeR": "LegR", "ShinL": "LegL", "ShinR": "LegR", "ForeL": "ArmL", "ForeR": "ArmR", "Horn": "Body", "Sacs": "Body"}
const STANCE := 0.6
## A mini-boss drops its attack when its weak spot takes this share of its health during the wind-up.
const STAGGER := 0.035

var horde_id := 0
var uid := 0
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
## Automation needs at least about this many seconds to bring it down; past that rate
## turret damage counts 12%. Players and their explosives are never throttled.
var grit := 12.0
## Damage scale for short runs with small bases.
var might := 1.0
var slow_take := 0.7
## Paid out on death.
var loot := {}
var final_boss := false

var act: StringName = &"walk"
var act_t := 0.0
var act_len := 0.0
var act_to := Vector3.ZERO
var asleep := false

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
var _gate := 0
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
		_gate = clampi(roundi(global_position.x / 28.0), -1, 1)
		global_position.x = _gate * 33.3; global_position.z = Terrain.GATE_Z - 11.0; rotation.y = PI
	elif hall_distance() < 80.0: return
	else: _digs = true; _pos.Root = Vector3(0, -height * 1.15, 0)
	begin_act(&"enter", global_position)

## Late joiners and loaded saves: it stands where it stood. entered: seconds into its entrance, -1 when that is behind it.
func put_back(pos: Vector3, yaw: float, entered := -1.0) -> void:
	global_position = pos; rotation.y = yaw; _last = pos
	if act != &"enter": return
	if entered >= 0.0: act_t = entered; _landed = entered >= float(ACTS[act][1]); return
	act = &"walk"; act_t = 0.0; _digs = false; _pos.Root = Vector3.ZERO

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
	if act_t < 3.2: global_position.z += dt * (Terrain.DREAD - 16.0 - (Terrain.GATE_Z - 11.0)) / 3.2
	if beat and act_t < 2.0 and Game.dread: Game.dread.splash(_gate + 1, 1.0)

## The moment it stands in the open. Every machine.
func _arrive() -> void:
	Audio.play_at(&"miniboss_roar", aim_point(), 5.0, clampf(1.25 - height * 0.03, 0.8, 1.1))
	if Game.fx:
		Game.fx.shake(0.9, global_position); Game.fx.build_puff(global_position, Vector2.ONE * radius * 1.6)
		for k in 2: Game.fx.shockwave(global_position + Vector3.UP * (0.5 + height * 0.4 * k), 16.0 + 10.0 * k, Color("#ff3b5c"), 0.9)

## Flat unit vector toward the village from here, right on both maps.
func inward() -> Vector3:
	return -Game.build.outward(global_position) if Game.build else -Vector3(global_position.x, 0, global_position.z).normalized()

func _build_rig() -> void:
	model = ModelLib.make("boss/" + kind) if ModelLib.has_model("boss/" + kind) else _box_rig()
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
	var skin := {"hulk": Color("#5b8fd6"), "broodmother": Color("#a94fe0"), "dreadnought": Color("#5a1220")}.get(kind, Color("#6b2b3a")) as Color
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
func take_damage(amount: float, part_name := "", _flags := 0, _src := 0, peer := 0) -> bool:
	if dead or amount <= 0.0: return false
	var p := part(part_name) if part_name != "" else {}
	var weak: bool = not p.is_empty() and p.weak and p.on
	if weak: amount *= p.mult
	else: amount *= hide
	if asleep: amount *= 0.1
	if peer <= 0 and not _sunlit:
		# A leaky bucket, one second deep.
		var room := maxf(0.0, max_hp / grit - _heat)
		amount = minf(amount, room) + maxf(0.0, amount - room) * 0.12
		_heat += amount
	hp -= amount
	_flash = maxf(_flash, 0.8 if weak else 0.35)
	if hp > 0.0:
		if weak and _open_guard():
			_poise += amount
			if _poise >= max_hp * STAGGER: _poise = 0.0; do_act(&"dazed", global_position)
		if weak and p.hp > 0.0: _wear(p, amount)
		elif not weak:
			# Bases can break knees too, just far more slowly than a good shot.
			for q in parts:
				if q.weak and q.on and q.hp > 0.0: _wear(q, amount * 0.12)
		_hurt_check()
		return false
	hp = 0.0
	if final_boss == false: GameState.add_kills(1, peer)
	if Game.bosses: Game.bosses.host_event(&"ev_die", [uid])
	else: die()
	return true

## Daylight takes this share of its full health, whatever its hide. Host only.
func scorch(share: float, peer := 0) -> void:
	_sunlit = true; take_damage(max_hp * share / maxf(hide, 0.1), "", 0, HordeManager.Src.BLAST, peer); _sunlit = false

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
	dead = true; hp = 0.0; _queue.clear(); _rings.clear()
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
	act = a; act_t = 0.0; act_to = to; _landed = false; _poise = 0.0
	act_len = seconds if seconds > 0.0 else float(ACTS[a][0])
	_begin(a)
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
		else: _land(act)
	if act_t >= act_len and act != &"die":
		act = &"walk"; act_t = 0.0
		if not _queue.is_empty():
			var q: Array = _queue.pop_front(); begin_act(q[0], q[1], q[2])

# ---------------------------------------------------------------- moving and thinking

func speed() -> float: return base_speed * (1.0 - (_slow_v if _slow_t > 0.0 else 0.0))
func forward() -> Vector3: return -global_basis.z

func _physics_process(dt: float) -> void:
	_t += dt
	_heat = maxf(0.0, _heat - max_hp / grit * dt)
	_slow_t = maxf(0.0, _slow_t - dt)
	asleep = not final_boss and Game.horde != null and Game.horde.relaxed
	_tick_act(dt)
	if act == &"enter" and not dead: _entering(dt)
	if not dead:
		if Net.is_host():
			_tick_rings(dt)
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
	var off := turn_to(to, dt, 0.9)
	if off > 1.2: return
	var surge := 1.0 + 0.45 * sin(_cycle * TAU * 2.0 + 0.6)
	var d := to - global_position; d.y = 0.0
	var dir := forward() if d.length() > radius * 2.0 else d.normalized()
	global_position += dir * minf(v * surge * dt, d.length())

func _plant(side: float) -> void:
	var at := global_position + global_basis.x * side * radius * 0.5 + forward() * _leg * 0.4
	if Game.fx:
		Game.fx.shake(clampf(height * 0.018, 0.08, 0.6), at)
		Game.fx.build_puff(at, Vector2.ONE * radius * 0.9)
	Audio.play_at(&"colossus_step", at, lerpf(-8.0, 2.0, clampf(height / 32.0, 0, 1)), clampf(1.3 - height * 0.015, 0.75, 1.2))
	if Net.is_host() and Game.horde: Game.horde.hurt_attractors(at, radius * 0.6, 18.0 * might)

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
			elif b.data.id == "titan_wall": amount = (900.0 if wall_dps == INF else wall_dps * 0.6) * EVERY * might
			else: amount = wall_dps * EVERY
		if wall and Game.fx: Game.fx.impact(b.center(), Color("#c88a4e"), 6)
		Game.build.damage(b.uid, amount, &"boss")
		if not b.dead: _stalled = true
	return _stalled

## Best nearby thing to swat: turrets first. Walls are crushed by walking.
func swat_target(reach: float) -> Building:
	if Game.build == null: return null
	var best: Building = null; var score := INF
	for b: Building in Game.build.in_radius(global_position, reach + 4.0):
		if b.dead or b.data.walkable or b.data.kind in ["siren", "core", "wall", "gate"]: continue
		var d := b.edge_distance(global_position)
		if d > reach: continue
		var side := (b.global_position - global_position).normalized().dot(forward())
		if side < -0.2: continue
		var s := d - (12.0 if b.data.kind == "turret" else 0.0) - side * 4.0
		if s < score: score = s; best = b
	return best

## A blow on the ground: buildings, players, soldiers. Host deals, everyone sees.
func strike(at: Vector3, r: float, amount: float, player_amount: float) -> void:
	if Game.fx:
		Game.fx.explosion(at, r, &"shell"); Game.fx.shockwave(at + Vector3.UP * 0.3, r * 2.2, Color("#ffcf8a"), 0.7)
		Game.fx.build_puff(at, Vector2.ONE * r); Game.fx.shake(clampf(height * 0.035, 0.2, 1.1), at)
	Audio.play_at(&"explosion_big", at)
	if not Net.is_host(): return
	if Game.build: Game.build.damage_area(at, r, amount * might, &"boss")
	if Game.horde: Game.horde.hurt_attractors(at + Vector3.UP, r, player_amount, &"hit")

## Expanding ring along the ground. Players can jump it.
func ring(at: Vector3, max_r: float, seconds: float, amount: float, player_amount: float, color := Color("#ff4a2a")) -> void:
	if Game.fx: Game.fx.shockwave(at + Vector3.UP * 0.5, max_r, color, seconds); Game.fx.shake(1.0, at)
	if Net.is_host(): _rings.append({"at": at, "r": 0.0, "max": max_r, "v": max_r / seconds, "dmg": amount * might, "pdmg": player_amount, "hit": {}})

func _tick_rings(dt: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		var g := _rings[i]; var from: float = g.r; g.r += g.v * dt
		if Game.build:
			for b: Building in Game.build.in_radius(g.at, g.r):
				if g.hit.has(b.uid) or b.data.walkable: continue
				g.hit[b.uid] = true
				Game.build.damage(b.uid, g.dmg * (1.0 - 0.6 * g.r / g.max), &"boss")
		for id in Game.players:
			var p: Node3D = Game.players[id]
			if not is_instance_valid(p) or g.hit.has(-id): continue
			var d := Vector2(p.global_position.x - g.at.x, p.global_position.z - g.at.z).length()
			if d < from or d > g.r + 0.6: continue
			g.hit[-id] = true
			var ground := Game.terrain.height_at(p.global_position.x, p.global_position.z) if Game.terrain else 0.0
			if p.global_position.y - ground < 0.7 and p.has_method(&"take_damage"): p.call(&"take_damage", g.pdmg)
		if g.r >= g.max: _rings.remove_at(i)

# ---------------------------------------------------------------- network state

func net_pack() -> Array: return [uid, global_position.x, global_position.z, rotation.y, hp]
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
	for p in parts:
		if not p.weak or not p.on: continue
		var beat := 0.5 + 0.5 * sin(_t * (3.0 + phase * 1.6))
		if p.halo == null:
			for m: MeshInstance3D in p.skin: m.set_instance_shader_parameter(&"flash", maxf(_flash * 0.6, 0.28 * beat))
			continue
		(p.halo as Node3D).scale = Vector3.ONE * (0.85 + 0.25 * beat)
		((p.halo as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", 0.3 + 0.45 * beat)
	if rig.has("Heart"): rig.Heart.transform = rig.Heart.transform.scaled_local(Vector3.ONE * (1.0 + 0.14 * _open_ribs * pow(maxf(0.0, sin(_t * 5.5)), 4.0)))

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
		&"roar", &"rage", &"gloat":
			var k := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, act_len - 0.6, act_len)); var wind := ramp(t, 0.0, 0.5) * (1.0 - ramp(t, 0.5, 0.8))
			want("Body", Vector3(0.26 * k - 0.5 * wind, 0, 0) + shake * 0.012 * k)
			want("Head", Vector3(0.5 * k - 0.4 * wind, 0.12 * sin(t * 2.2) * k, 0) + shake * 0.02 * k)
			var up := 1.9 if a == &"rage" else 2.5 if a == &"gloat" else 0.7
			want("ArmL", Vector3(up * k, 0, -0.75 * k)); want("ArmR", Vector3(up * k, 0, 0.75 * k))
			want("LegL", Vector3(0, 0, -0.12 * k)); want("LegR", Vector3(0, 0, 0.12 * k))
		&"swat":
			var arm := "ArmR" if to_local(act_to).x >= 0.0 else "ArmL"; var s := 1.0 if arm == "ArmR" else -1.0
			var up := ramp(t, 0.0, 0.95); var hit := ramp(t, 1.0, 1.18); var back := ramp(t, 1.7, act_len)
			want(arm, Vector3(2.7 * up - 1.7 * hit, 0, s * 0.5 * (up - hit)) * (1.0 - back))
			want("Fore" + arm.right(1), Vector3(0.9 * (up - hit) - 0.2 * hit, 0, 0) * (1.0 - back))
			want("Body", Vector3(0.16 * up - 0.72 * hit, s * (-0.35 * up + 0.6 * hit), 0) * (1.0 - back))
			want("Head", Vector3(-0.1, s * -0.2, 0) * up * (1.0 - back))
		&"slam", &"shock", &"bash":
			var hit_at: float = ACTS[a][1]
			var up := ramp(t, 0.0, hit_at - 0.2); var hit := ramp(t, hit_at - 0.14, hit_at + 0.03); var back := ramp(t, hit_at + 0.6, act_len)
			for s: float in [-1.0, 1.0]:
				want("ArmL" if s < 0.0 else "ArmR", Vector3(2.9 * up - 1.6 * hit, 0, s * -0.22 * up) * (1.0 - back))
				want("ForeL" if s < 0.0 else "ForeR", Vector3(0.7 * (up - hit) - 0.2 * hit, 0, 0) * (1.0 - back))
			want("Body", Vector3(0.24 * up - 0.95 * hit, 0, 0) * (1.0 - back)); want("Head", Vector3(0.2 * up + 0.3 * hit, 0, 0) * (1.0 - back))
			want("Root", Vector3.ZERO, Vector3(0, (0.02 if _thigh > 0.0 else 0.1) * _leg * up - _leg * 0.3 * hit, 0) * (1.0 - back))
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
			# Falls on its face, then sinks into the ground.
			want("Root", Vector3(-1.42 * fall, 0, 0.06 * fall), Vector3(0, radius * 0.35 * fall - ramp(t, act_len - 1.1, act_len) * radius * 1.6, 0))
