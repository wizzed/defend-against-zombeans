class_name Slabs extends Node
## Shoot the Colossus long enough and he falls apart: slab after slab breaks off, near where you hit him, and the embers show.
## How many are off follows from his health alone, so every machine of a crew takes off the same number at the same time.
## Which ones is each machine's own affair: yours go where you shoot. Only for the eye, nothing here changes the fight.
## The numbers and places come from data/colossus_slabs.json, written with the model.
const LOOSE := 0.8          # of all slabs, by the time he falls. The rest comes down with him
const EVERY := 0.07
const LIFE := 5.0
const GRAVITY := 24.0
static var _table: Array = []
static var _meshes := {}    # stone surface of a part, alone
var b: BigEnemy
var left: Array[int] = []
var off := 0
var _map: Image; var _tex: ImageTexture; var _next := 0.0; var _fresh := true; var _live: Array[Dictionary] = []; var _hit := Vector3.INF; var _hit_t := 9.0; var _sound_t := 0.0; var _most := 24

static func of(boss: BigEnemy) -> Slabs:
	var s := Slabs.new(); s.b = boss; s.name = "Slabs"; return s

func _ready() -> void:
	if _table.is_empty(): _table = JSON.parse_string(FileAccess.get_file_as_string("res://data/colossus_slabs.json"))
	_map = Image.create_empty(512, 1, false, Image.FORMAT_R8); _tex = ImageTexture.create_from_image(_map); var fine := int(Settings.get_v("detail")) >= 2; _most = 24 if fine else 8
	for i in _table.size(): if b.rig.has(_table[i][0]): left.append(i)
	var made := {}
	for n: String in b.rig:
		var m := b.rig[n] as MeshInstance3D
		if m == null or m.mesh == null or not _table.any(func(q: Array) -> bool: return q[0] == n): continue
		for s in m.mesh.get_surface_count():
			var was: Material = m.get_active_material(s); var lit := was is ShaderMaterial and float(was.get_shader_parameter("emission_strength") if was.get_shader_parameter("emission_strength") != null else 0.0) > 0.0
			if not made.has(was):
				var own: ShaderMaterial
				if was is ShaderMaterial and ModelLib.whole(was.shader).resource_path.ends_with("boss_fine.gdshader"): own = was.duplicate()
				else:
					own = ShaderMaterial.new(); own.shader = preload("res://assets/shaders/slab_plain.gdshader")
					if lit: own.set_shader_parameter("emission_strength", 2.2)
					elif was is BaseMaterial3D: own.set_shader_parameter("deep", 1.0 if was.vertex_color_is_srgb else 0.0); own.set_shader_parameter("roughness", was.roughness); own.set_shader_parameter("metallic", was.metallic)
				own.set_shader_parameter("gone_map", _tex); own.set_shader_parameter("counted", 1.0); made[was] = own
			m.set_surface_override_material(s, made[was]); ModelLib.also(made[was])

func want() -> int: return left.size() + off if b.dead else int((1.0 - clampf(b.hp / maxf(b.max_hp, 1.0), 0.0, 1.0)) * LOOSE * (left.size() + off))

func _process(dt: float) -> void:
	_fall(dt); _next -= dt; _hit_t += dt; _sound_t -= dt; _aimed()
	if _fresh:
		# A loaded game, or somebody who joins in the middle: what is off has been off for a while.
		_fresh = false
		while off < want(): _off(left[randi() % left.size()])
		_tex.update(_map); return
	if _next > 0.0 or off >= want() or left.is_empty(): return
	_next = EVERY
	for k in 3 if b.dead else 1:
		if not left.is_empty(): var i := _pick(); _off(i); _drop(i)
	_tex.update(_map)

func _off(i: int) -> void: left.erase(i); off += 1; _map.set_pixel(i, 0, Color.WHITE)
func place(i: int) -> Vector3: var q: Array = _table[i]; return (b.rig[q[0]] as Node3D).global_transform * Vector3(q[1], q[2], q[3])

func _aimed() -> void:
	if Game.player == null or Game.player.weapons == null or Game.horde == null: return
	for id: int in Game.player.weapons._big_at:
		if id <= -2 and Game.horde.big(id) == b and Game.player.weapons._big_at[id] != _hit: _hit = Game.player.weapons._big_at[id]; _hit_t = 0.0
## Close to the last hit, but not like a ruler. Nobody shooting: anywhere.
func _pick() -> int:
	if _hit_t > 1.5 or _hit == Vector3.INF: return left[randi() % left.size()]
	var best := left[0]; var least := INF
	for i in left:
		var d := place(i).distance_to(_hit) * randf_range(0.7, 1.5)
		if d < least: least = d; best = i
	return best

func _drop(i: int) -> void:
	var q: Array = _table[i]; var from := b.rig[q[0]] as MeshInstance3D; var mesh := _stone(from)
	if mesh == null: return
	if _live.size() >= _most: (_live.pop_front().n as Node3D).queue_free()
	var c := Vector3(q[1], q[2], q[3]); var r: float = q[4]; var n := Node3D.new(); n.top_level = true; b.get_parent().add_child(n); n.global_transform = from.global_transform * Transform3D(Basis.IDENTITY, c)
	var m := MeshInstance3D.new(); m.mesh = mesh; m.position = -c; m.custom_aabb = AABB(c - Vector3.ONE * r, Vector3.ONE * r * 2.0); m.material_override = _stone_of(from); m.set_instance_shader_parameter(&"only", float(i)); n.add_child(m)
	var out := from.global_basis * Vector3(c.x, 0.0, c.z); out.y = 0.0; out = out.normalized() if out.length() > 0.1 else b.forward()
	_live.append({"n": n, "v": out * randf_range(3.0, 7.0) + Vector3.UP * randf_range(1.0, 5.0), "w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "s": randf_range(1.5, 4.5), "r": r, "t": 0.0, "down": 0})
	if Game.fx: Game.fx.impact(n.global_position, Color(1.0, 0.45, 0.15), 6)

func _fall(dt: float) -> void:
	for k in range(_live.size() - 1, -1, -1):
		var o := _live[k]; var n: Node3D = o.n; o.t += dt
		if not is_instance_valid(n): _live.remove_at(k); continue
		if o.down < 2:
			o.v.y -= GRAVITY * dt; n.global_position += o.v * dt; n.global_basis = Basis(o.w, o.s * dt) * n.global_basis
			var floor_y: float = (Game.terrain.height_at(n.global_position.x, n.global_position.z) if Game.terrain else 0.0) + o.r * 0.3
			if n.global_position.y < floor_y and o.v.y < 0.0:
				n.global_position.y = floor_y; o.down += 1; o.t = 0.0
				if o.down == 1 and Game.fx:
					Game.fx.build_puff(n.global_position, Vector2(o.r, o.r)); Game.fx.shake(0.12, n.global_position)
					if _sound_t <= 0.0: _sound_t = 0.35; Audio.play_at(&"wall_break", n.global_position, -4.0, randf_range(0.65, 0.85))
				o.v = Vector3(o.v.x * 0.35, -o.v.y * 0.22, o.v.z * 0.35); o.s *= 0.5
		elif o.t > LIFE:
			# It sinks away, so nobody trips over yesterday's Colossus.
			n.global_position.y -= dt * o.r * 0.8
			if o.t > LIFE + 2.5: n.queue_free(); _live.remove_at(k)

static func _which(m: MeshInstance3D) -> int:
	for s in m.mesh.get_surface_count():
		var o := m.get_surface_override_material(s) as ShaderMaterial; var e: Variant = o.get_shader_parameter("emission_strength") if o else null; var metal: Variant = o.get_shader_parameter("metallic") if o else null
		if o and (e == null or e == 0.0) and (metal == null or metal < 0.5): return s
	return -1
static func _stone_of(m: MeshInstance3D) -> Material: return m.get_surface_override_material(_which(m))
static func _stone(m: MeshInstance3D) -> Mesh:
	if _meshes.has(m.mesh): return _meshes[m.mesh]
	var s := _which(m); var a: Array = m.mesh.surface_get_arrays(s) if s >= 0 else []; var out: ArrayMesh = null
	if a.size() > 0 and a[Mesh.ARRAY_VERTEX] != null and a[Mesh.ARRAY_VERTEX].size() > 0: a[Mesh.ARRAY_TANGENT] = null; out = ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[m.mesh] = out; return out

func _exit_tree() -> void:
	for o in _live: if is_instance_valid(o.n): o.n.queue_free()
	_live.clear()
