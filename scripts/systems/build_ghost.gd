class_name BuildGhost extends Node3D
## Placement preview: hologram of the real model plus range and border rings, a whole row of them while a run is
## drawn, pale ones where something was lost, and the ground a turret would cover outside the base.
const SHADER := preload("res://assets/shaders/ghost.gdshader")
const RING := preload("res://assets/shaders/border.gdshader")
const RANGE_COLOR := Color("#ffb04a")
const AURA_COLOR := Color("#7fd8ff")
const BORDER_COLOR := Color("#9be86a")
var sys: BuildSystem
var _mat := ShaderMaterial.new()
var _models: Dictionary[String, Node3D] = {}
var _model: Node3D
var _id := ""
var _at := Vector3.INF
var _rings: Array[MeshInstance3D] = []
var _pop := 0.0
## How far this one would reach past the base, in words. "" when it does not shoot.
var cover_text := ""
var _cover := MeshInstance3D.new()
## Row and memorial holograms: id -> spare models, and those in use.
var _spare: Dictionary[String, Array] = {}
var _row: Array[Node3D] = []
var _memo: Array[Node3D] = []
var _memo_key := ""
var _tints: Array[ShaderMaterial] = []
var _pale: ShaderMaterial
var _root := Node3D.new()

func _ready() -> void:
	_mat.shader = SHADER
	for i in 2:
		var m := MeshInstance3D.new(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = RING
		sm.set_shader_parameter("custom_tint", true); sm.set_shader_parameter("dash", 0.6); sm.set_shader_parameter("energy", 1.0); sm.set_shader_parameter("cover", 0.85)
		m.material_override = sm; m.top_level = true; add_child(m); _rings.append(m)
	visible = false
	_root.top_level = true; add_child(_root)
	# Good, blocked, no money left: the last one is amber, because more coins would fix it.
	for k in 3: _tints.append(_tint(1.0 if k == 0 else 0.0, 1.0, Color("#ff4033") if k < 2 else Color("#ffa53a")))
	_pale = _tint(1.0, 0.34, Color.WHITE); _pale.set_shader_parameter("good", Color("#9fd8ff"))
	var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_color = Color(RANGE_COLOR, 0.3); cm.cull_mode = BaseMaterial3D.CULL_DISABLED; cm.vertex_color_use_as_albedo = true
	_cover.material_override = cm; _cover.top_level = true; _cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_cover)

func _tint(ok: float, fade: float, bad: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = SHADER
	m.set_shader_parameter("ok", ok); m.set_shader_parameter("fade", fade); m.set_shader_parameter("bad", bad)
	return m

func clear() -> void:
	if not visible: return
	visible = false; _id = ""; _at = Vector3.INF
	for r in _rings: r.visible = false
	_cover.visible = false; cover_text = ""
	_recall(_row); _recall(_memo); _memo_key = ""

# ---------------------------------------------------------------- rows

func _take(id: String, mat: Material, list: Array[Node3D]) -> Node3D:
	if not _spare.has(id): _spare[id] = []
	var n: Node3D = _spare[id].pop_back()
	if n == null:
		var d := DB.building(id)
		n = ModelLib.building(id, 1, Vector3(d.size.x, d.h, d.size.y)); n.set_meta(&"id", id); _root.add_child(n)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint(n, mat)
	n.visible = true; list.append(n)
	return n

func _paint(n: Node3D, mat: Material) -> void:
	if n.has_meta(&"mat") and n.get_meta(&"mat") == mat: return
	n.set_meta(&"mat", mat)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): m.material_override = mat

func _recall(list: Array[Node3D]) -> void:
	for n in list: n.visible = false; _spare[n.get_meta(&"id")].append(n)
	list.clear()

static func _stand(n: Node3D, id: String, at: Vector3, rot: int, lift: float) -> void:
	# A hair larger than the real thing, so the hologram wins where it replaces a wall.
	n.transform = Transform3D(Basis(Vector3.UP, rot * PI * 0.25).scaled_local(Vector3(BuildVisuals.stretch(DB.building(id), rot), 1, 1) * 1.02), at + Vector3.UP * lift)

## Hologram of a planned row, see BuildPlan.run().
func show_run(run: Dictionary) -> void:
	if _model: _model.visible = false
	_id = ""; _at = Vector3.INF; _cover.visible = false; cover_text = ""
	for r in _rings: r.visible = false
	visible = true
	if not _row.is_empty() and _row[0].get_meta(&"id") != run.id: _recall(_row)
	while _row.size() > run.rows.size(): var n: Node3D = _row.pop_back(); n.visible = false; _spare[run.id].append(n)
	for i in run.rows.size():
		var r: Dictionary = run.rows[i]
		var n := _row[i] if i < _row.size() else _take(run.id, _tints[r.state], _row)
		_paint(n, _tints[r.state]); _stand(n, run.id, r.at, r.rot, 0.04)

## Pale shapes where buildings fell: what "fix" would bring back.
func show_lost(rows: Array) -> void:
	var key := str(rows.map(func(r: Array) -> Vector3: return r[2]))
	if key == _memo_key: return
	_memo_key = key; _recall(_memo)
	for r: Array in rows: _stand(_take(r[1], _pale, _memo), r[1], r[2], r[3], 0.02)

# ---------------------------------------------------------------- one building

## A gold frame on the ground around the building that was clicked.
var _frame: Node3D; var _framed: Building
## How far a building that stands there reaches, at the level it has: [who, its level, the rings].
var _reaches: Array = [null, 0, null]
func reach(b: Building) -> void:
	if b != null and (not is_instance_valid(b) or b.dead): b = null
	if is_same(_reaches[0], b) and (b == null or _reaches[1] == b.level and _reaches[3].is_equal_approx(b.position)): return
	if _reaches[2]: _reaches[2].queue_free()
	_reaches = [b, b.level if b else 0, null, b.position if b else Vector3.ZERO]
	if b == null: return
	var root := Node3D.new(); sys.add_child(root); _reaches[2] = root
	for q: Array in reach_of(b.data, b.level):
		var m := MeshInstance3D.new(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.top_level = true; m.material_override = _rings[0].material_override.duplicate()
		var s := BuildBorder.Strip.new(); s.arc(Vector2(b.position.x, b.position.z), q[0], 0.0, TAU, 0.7, 1.1); m.mesh = s.commit(); root.add_child(m); m.global_transform = Transform3D.IDENTITY
		(m.material_override as ShaderMaterial).set_shader_parameter("tint", q[1])

func mark(b: Building) -> void:
	reach(b)
	_framed = b
	if _frame: _frame.queue_free(); _frame = null
	if b == null: return
	_frame = Node3D.new(); sys.add_child(_frame); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color("ffc93c")
	var s := b.data.size + Vector2(0.5, 0.5)
	for q: Array in [[Vector3(s.x + 0.18, 0.1, 0.18), Vector3(0, 0, s.y * 0.5)], [Vector3(s.x + 0.18, 0.1, 0.18), Vector3(0, 0, -s.y * 0.5)], [Vector3(0.18, 0.1, s.y), Vector3(s.x * 0.5, 0, 0)], [Vector3(0.18, 0.1, s.y), Vector3(-s.x * 0.5, 0, 0)]]:
		var x := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = q[0]; box.material = m; x.mesh = box; x.position = q[1]; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _frame.add_child(x)
	_follow_frame()
func _follow_frame() -> void:
	if _frame == null: return
	if not is_instance_valid(_framed) or _framed.dead: mark(null); return
	_frame.global_transform = Transform3D(_framed.global_basis.orthonormalized(), _framed.global_position + Vector3.UP * 0.12)
## level: of the one that is being moved. A new one has the first.
func show_at(id: String, pos: Vector3, rot: int, ok: bool, level := 1) -> void:
	var key := "%s %d" % [id, level]; var fresh := key != _id
	if fresh:
		if _model: _model.visible = false
		if not _models.has(key): _models[key] = _build(DB.building(id), level)
		_model = _models[key]; _model.visible = true; _id = key
	_recall(_row)
	_mat.set_shader_parameter("ok", 1.0 if ok else 0.0)
	visible = true
	_model.scale.x = BuildVisuals.stretch(DB.building(id), rot)
	rotation.y = rot * PI * 0.25
	if fresh or not pos.is_equal_approx(_at):
		if not fresh and _at != Vector3.INF: _pop = 1.0
		_at = pos; position = pos
		_draw_rings(DB.building(id), pos, level); _draw_cover(DB.building(id), pos, level)

## The part of the range that lies outside the base and on open ground: the killing field this turret adds.
func _draw_cover(d: BuildingData, pos: Vector3, level: int) -> void:
	_cover.visible = false; cover_text = ""
	if d.raw.has("border"):
		cover_text = "Powers everything within %d m" % roundi(BuildSystem.power_radius(d))
	if not d.raw.has("turret"): return
	var far := TurretRig.reach_at(d.raw.turret, level); var near := TurretRig.lv(d.raw.turret.get("min_range", 0.0), level)
	var past := sys.border_distance(pos + sys.outward(pos) * far)
	if cover_text == "": cover_text = "Reaches %d m past %s" % [roundi(past), "the front line" if Terrain.canyon() else "the base"] if past >= 1.0 else "Does not reach past %s" % ("the front line" if Terrain.canyon() else "the base")
	# A low gun behind a tall wall: say so before it is bought.
	if d.raw.turret.fx != "shell":
		for k in 9:
			var w := sys.building_at(pos + sys.outward(pos) * (d.size.y * 0.5 + k * 1.5))
			if w and BuildSystem.is_wall(w.data) and w.height() > d.h + 0.05: cover_text = "The %s in front is too tall for it" % w.data.name; break
	const RAYS := 72; const RINGS_N := 7
	var v := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array(); var was := false
	var step := maxf(1.5, far / 40.0)
	for a in RAYS + 1:
		var dir := Vector3(cos(TAU * a / RAYS), 0, sin(TAU * a / RAYS)); var r0 := -1.0; var r1 := -1.0; var r := near
		while r <= far:
			var q := pos + dir * r
			if not Terrain.inside(q.x, q.z): break
			if sys.border_distance(q) > 0.0:
				if r0 < 0.0: r0 = r
				r1 = r
			r += step
		var on := r0 >= 0.0 and r1 > r0
		if on:
			if r1 + step > far: r1 = far
			for k in RINGS_N + 1:
				var q := pos + dir * lerpf(r0, r1, float(k) / RINGS_N)
				q.y = (Game.terrain.height_at(q.x, q.z) if Game.terrain else 0.0) + 0.4
				v.append(q); c.append(Color(1, 1, 1, lerpf(0.55, 1.0, float(k) / RINGS_N)))
			if was:
				var o := v.size() - (RINGS_N + 1) * 2
				for k in RINGS_N: idx.append_array([o + k, o + k + 1, o + RINGS_N + 1 + k, o + k + 1, o + RINGS_N + 2 + k, o + RINGS_N + 1 + k])
		was = on
	if idx.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cover.mesh = m; _cover.global_transform = Transform3D.IDENTITY; _cover.visible = true

func _build(d: BuildingData, level := 1) -> Node3D:
	var n := ModelLib.building(d.id, level, Vector3(d.size.x, d.h, d.size.y))
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

## [radius, color] for everything about this building that reaches beyond its walls.
static func reach_of(d: BuildingData, level := 1) -> Array:
	var out := []
	if d.raw.has("border"): out.append([BuildSystem.power_radius(d), BORDER_COLOR])
	if d.raw.has("turret"):
		out.append([TurretRig.reach_at(d.raw.turret, level), RANGE_COLOR])
		if d.raw.turret.has("min_range"): out.append([TurretRig.lv(d.raw.turret.min_range, level), Color("#ff5a4a")])
	elif d.raw.has("bounty_radii") or d.raw.has("radii") or d.raw.has("radius"): out.append([float(d.lv("bounty_radii" if d.raw.has("bounty_radii") else "radii", level, d.p("radius"))), AURA_COLOR])
	elif d.raw.has("launch"): out.append([float(d.p("launch")), AURA_COLOR])
	return out

func _draw_rings(d: BuildingData, pos: Vector3, level: int) -> void:
	var list := reach_of(d, level)
	for i in _rings.size():
		_rings[i].visible = i < list.size()
		if i >= list.size(): continue
		var s := BuildBorder.Strip.new()
		s.arc(Vector2(pos.x, pos.z), list[i][0], 0.0, TAU, 0.7, 1.1)
		_rings[i].mesh = s.commit()
		_rings[i].global_transform = Transform3D.IDENTITY
		(_rings[i].material_override as ShaderMaterial).set_shader_parameter("tint", list[i][1])

func _process(dt: float) -> void:
	_follow_frame()
	if not visible or _model == null: return
	_pop = maxf(0.0, _pop - dt * 7.0)
	_model.scale.y = 1.0 + _pop * 0.06
	_model.position.y = 0.04 + _pop * 0.10
