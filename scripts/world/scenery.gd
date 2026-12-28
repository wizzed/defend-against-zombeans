class_name Scenery extends Node3D
## Scatters props over the canyon, zone by zone, from one seed. Tall things keep to the sides: the middle is the killing field. Drawn as MultiMeshes in
## 85 m sectors (so frustum and shadow culling work), collided as shared shapes per sector.
const SECTOR := 86.0
var SECTORS := ceili(Land.half * 2.0 / SECTOR)
## r: footprint radius for spacing and clearing. hit: collider radius, 0 none, -1 box from the mesh.
## nav: extra path cost. far: draw distance, 0 unlimited. shadow: cast shadows.
const KINDS := {
	"pine": {"r": 1.4, "hit": 0.42, "nav": 2.5, "far": 0.0, "shadow": true},
	"tree_round": {"r": 1.5, "hit": 0.45, "nav": 2.5, "far": 0.0, "shadow": true},
	"tree_dead": {"r": 1.0, "hit": 0.35, "nav": 2.0, "far": 0.0, "shadow": true},
	"rock": {"r": 1.4, "hit": -1.0, "nav": 5.0, "far": 0.0, "shadow": true},
	"bush": {"r": 0.8, "hit": 0.0, "nav": 0.0, "far": 130.0, "shadow": true},
	"mushroom": {"r": 0.3, "hit": 0.0, "nav": 0.0, "far": 60.0, "shadow": false},
	"grass_tuft": {"r": 0.3, "hit": 0.0, "nav": 0.0, "far": 80.0, "shadow": false},
	"fence": {"r": 1.2, "hit": -1.0, "nav": 0.0, "far": 150.0, "shadow": true},
	"small": {"r": 0.8, "hit": -1.0, "nav": 1.0, "far": 160.0, "shadow": true},
	"big": {"r": 3.0, "hit": -1.0, "nav": 14.0, "far": 0.0, "shadow": true},
	"bridge": {"r": 11.0, "hit": -1.0, "nav": 0.0, "far": 0.0, "shadow": true},
	"huge": {"r": 5.5, "hit": -1.0, "nav": 14.0, "far": 0.0, "shadow": true},
	"bones": {"r": 6.0, "hit": -1.0, "nav": 0.0, "far": 0.0, "shadow": true},
	"cliff": {"r": 6.0, "hit": -1.0, "nav": 0.0, "far": 0.0, "shadow": true},
}
const CLASS := {
	"lantern_post": "small", "signpost": "small", "road_sign": "small", "hay_bale": "small", "tombstone": "small",
	"scrap_crate": "small", "crater_spike": "small", "well": "big", "cart": "big", "stone_ruin": "big", "car_wreck": "big",
	"bus_wreck": "huge", "pipe_big": "big", "crane_wreck": "huge", "container": "big", "bridge_broken": "bridge", "bridge_ramp": "bridge",
	"scrap_pile": "big", "bone_giant": "bones", "guardian": "huge",
}

var terrain: Terrain
var rng := RandomNumberGenerator.new()
var count := 0
var _pend := {}           # Vector3i(sector x, sector z, 0) -> kind -> Array of prop dictionaries
var _props: Array[Dictionary] = []
var _cells := {}          # nav cell -> Array of prop indices
var _grid := {}           # spacing hash, 4 m cells
var _nav: FlowField
## The canyon's cliffs and all that hangs on them. Null in the round valley.
var wall: CanyonWall
var _keep: Array[Vector4] = []  # x, z, radius: spots scatter must leave open

func build(seed_value: int) -> void:
	rng.seed = seed_value * 31 + 5
	# Town Hall, siren, armory, spawn.
	_keep = [Vector4(0, 0, 8, 0), Vector4(11, -8, 5, 0), Vector4(-11, -6, 5.5, 0), Vector4(0, 12, 4, 0)]
	_salvage(); LoadingScreen.beat("salvage"); _village(); _meadow(); _pines(); LoadingScreen.beat("props"); _yard(); _crater(); LoadingScreen.beat("props"); _rim(); LoadingScreen.beat("rim"); _mountains()
	_commit()
	_grid.clear(); _pend.clear()

static func rules(id: String) -> Dictionary:
	var base := id.trim_suffix("_a").trim_suffix("_b").trim_suffix("_c").trim_suffix("_d").trim_suffix("_broken")
	return KINDS[CLASS.get(id, CLASS.get(base, base if KINDS.has(base) else "small"))]

# ---------------------------------------------------------------- placement helpers

func _free(x: float, z: float, r: float) -> bool:
	for k in _keep:
		if Vector2(x - k.x, z - k.y).length_squared() < (k.z + r) * (k.z + r): return false
	var cx := int(floorf(x * 0.25)); var cz := int(floorf(z * 0.25)); var n := int(ceilf((r + 3.0) * 0.25))
	for j in range(cz - n, cz + n + 1):
		for i in range(cx - n, cx + n + 1):
			for o: Vector3 in _grid.get(Vector2i(i, j), []):
				var d := r + o.z
				if (o.x - x) * (o.x - x) + (o.y - z) * (o.y - z) < d * d: return false
	return true

func _put(id: String, x: float, z: float, yaw := INF, s := 1.0, lift := 0.0) -> void:
	var u := rules(id)
	var y := terrain.height_at(x, z) + lift
	var p := {"id": id, "t": Transform3D(Basis(Vector3.UP, rng.randf() * TAU if yaw == INF else yaw).scaled(Vector3.ONE * s), Vector3(x, y, z)), "r": u.r * s, "u": u, "s": s, "off": false}
	var key := Vector2i(clampi(int((x + Land.half + 2.0) / SECTOR), 0, SECTORS - 1), clampi(int((z + Land.half + 2.0) / SECTOR), 0, SECTORS - 1))
	if not _pend.has(key): _pend[key] = {}
	if not _pend[key].has(id): _pend[key][id] = []
	_pend[key][id].append(p)
	var g := Vector2i(int(floorf(x * 0.25)), int(floorf(z * 0.25)))
	if not _grid.has(g): _grid[g] = []
	_grid[g].append(Vector3(x, z, p.r))
	count += 1

func _try(id: String, x: float, z: float, yaw := INF, s := 1.0, road := 4.0) -> bool:
	var r: float = rules(id).r * s
	if not Terrain.inside(x, z, r + 0.5) or (z < Terrain.DREAD and rules(id).hit != 0.0): return false
	if z < Terrain.FRONT - 2.0 and (rules(id).hit != 0.0 or r > 1.2) and absf(x) < 21.0 + 5.0 * sin(z * 0.11) + r: return false
	if terrain.path_dist(x, z) < road or not _free(x, z, r) or Terrain.on_spur(x, z, r * 0.7): return false
	_put(id, x, z, yaw, s)
	return true

func _pick(a: Array) -> String: return a[rng.randi() % a.size()]
## Old ring radius to distance north of the hall.
static func _north(r: float) -> float:
	const A := [0.0, 28.0, 60.0, 105.0, 160.0, 232.0]; const B := [0.0, 30.0, 58.0, 88.0, 118.0, 150.0]
	for i in range(1, 6):
		if r <= A[i]: return Land.north(lerpf(B[i - 1], B[i], (r - A[i - 1]) / (A[i] - A[i - 1])))
	return Land.north(B[5])
func _polar(r0: float, r1: float) -> Vector2:
	var z := -rng.randf_range(_north(r0), _north(r1)); return Vector2(rng.randf_range(Land.at(Land.west, z), Land.at(Land.east, z)), z)

## Scatter n props between two radii.
func _strew(ids: Array, n: int, r0: float, r1: float, s0 := 0.85, s1 := 1.2, road := 4.0) -> void:
	# Counts were tuned for full rings; keep the density, not the number.
	var mid := -(_north(r1) + _north(r0)) * 0.5; var share := (Land.at(Land.east, mid) - Land.at(Land.west, mid)) * (_north(r1) - _north(r0)) / (PI * (r1 * r1 - r0 * r0))
	for k in ceili(n * share * 0.9):
		for attempt in 10:
			var p := _polar(r0, r1)
			if _try(_pick(ids), p.x, p.y, INF, rng.randf_range(s0, s1), road): break
## Yaw that lies along the road at this distance.
func _road_yaw(way: int, along: float) -> float:
	var d := terrain.road_point(way, along + 2.0) - terrain.road_point(way, along - 2.0)
	return atan2(-d.x, -d.z)

# ---------------------------------------------------------------- salvage

func _node(kind: String, model: String, res: String, amount: int, x: float, z: float, s := 1.0) -> void:
	var n := ModelLib.make("props/" + model, Vector3(1.6, 1.2, 1.6), {"scr": Color("a8793f"), "cor": Color("a94fe0"), "hrt": Color("ff3557")}[res])
	n.position = Vector3(x, terrain.height_at(x, z), z); n.rotation.y = rng.randf() * TAU; n.scale = Vector3.ONE * s
	HarvestRim.wrap(n, model, HarvestRim.COLORS[res])
	var holder := Node3D.new(); holder.name = "Salvage%d" % terrain.nodes.size()
	holder.position = n.position; n.position = Vector3.ZERO
	holder.add_child(n); add_child(holder)
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new()
	cyl.radius = {"scr": 0.9, "cor": 0.8, "hrt": 1.6}[res] * s; cyl.height = 2.4; cs.shape = cyl; cs.position.y = 1.0
	body.add_child(cs); holder.add_child(body)
	terrain.nodes.append({"pos": holder.position, "kind": kind, "res": res, "amount": amount, "taken": false, "node3d": holder})
	_keep.append(Vector4(x, z, 2.6 * s, 0))

func _salvage() -> void:
	# Richer the further up you dare to go. The altars lie under the Evil Towers' guns.
	for spec: Array in [["scrap", "scrap_pile", "scr", 15, 7, 33.0, 55.0, 1.0], ["crate", "scrap_crate", "scr", 15, 7, 60.0, 86.0, 1.15],
			["fissure", "core_fissure", "cor", 4, 8, 90.0, 118.0, 1.0], ["altar", "titan_altar", "hrt", 1, 4, 126.0, 148.0, 1.0]]:
		for k in roundi(spec[4] * (1.0 + 0.3 * Land.step())):
			for attempt in 30:
				# Left and right in turn, clear of the road.
				var z := -Land.north(rng.randf_range(spec[5], spec[6])); var x := rng.randf_range(12.0, absf(Land.at(Land.east if k % 2 == 0 else Land.west, z)) - 7.0) * (1 if k % 2 == 0 else -1)
				if attempt < 29 and (terrain.path_dist(x, z) < 6.0 or not _free(x, z, 3.0) or Terrain.on_spur(x, z, 2.5)): continue
				_node(spec[0], spec[1], spec[2], spec[3], x, z, spec[7])
				break

# ---------------------------------------------------------------- rings

func _village() -> void:
	for along: float in [15.5, 24.5]:
		for side: float in [3.6, -3.6]:
			var p := terrain.road_point(3, along, side)
			_try("lantern_post", p.x, p.z, atan2(-side, 0.0), 1.0, 2.0)
	for q: Vector2 in [Vector2(-20, 4), Vector2(21, 12), Vector2(-6, 22), Vector2(30, -14), Vector2(-31, -14)]: _try("lantern_post", q.x, q.y, 0.0, 1.0, 2.0)
	_try("well", 12.5, 9.5, 0.4, 1.0, 3.0)
	_try("cart", -14.5, 9.0, 0.9, 1.0, 3.0)
	for p: Vector2 in [Vector2(-17.5, 7.5), Vector2(-16.8, 11.5), Vector2(-18.8, 10.3)]: _try("hay_bale", p.x, p.y, INF, 1.0, 3.0)
	_try("signpost", 4.4, -19.5, 0.3, 1.0, 2.0)
	# Picket fence: the back and both sides of the yard. The one along the front moves with it, see BuildBorder.
	for k in 36:
		var x := -44.0 + k * 2.45
		_put("fence", x, 35.5, 0.0)
	for k in 24:
		var z := 33.0 - k * 2.45
		for x: float in [-45.5, 45.5]:
			if rng.randf() < 0.85: _put("fence_broken" if rng.randf() < 0.15 else "fence", x, z, PI * 0.5)
	# Shrubs soften the edge of the cobbles; an orchard fills the back corners.
	for k in 15:
		var a := rng.randf() * TAU; var r := rng.randf_range(16.5, 19.0)
		_try(_pick(["bush_a", "bush_b", "rock_a"]), cos(a) * r, sin(a) * r, INF, rng.randf_range(0.55, 0.85), 4.5)
	for k in 40:
		var x := rng.randf_range(24.0, 44.0) * (1 if k % 2 == 0 else -1); var z := rng.randf_range(2.0, 34.0)
		_try(_pick(["tree_round_a", "tree_round_a", "tree_round_b", "bush_a", "bush_b", "bush_a"]), x, z, INF, rng.randf_range(0.8, 1.05), 4.5)

func _meadow() -> void:
	# Fence ruins: broken lines that hint at old fields.
	for k in 6:
		var side := 1 if k % 2 == 0 else -1; var z := -Land.north(rng.randf_range(36.0, 55.0)); var x0 := rng.randf_range(27.0, 33.0)
		for i in rng.randi_range(4, 7): _try("fence_broken" if rng.randf() < 0.45 else "fence", (x0 + i * 2.45) * side, z, rng.randf_range(-0.08, 0.08))
	_strew(["stone_ruin_a", "stone_ruin_b"], 3, 42, 58, 0.9, 1.1, 6)
	_strew(["tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_b"], 34, 32, 60, 0.9, 1.35, 5)
	_strew(["hay_bale"], 4, 32, 54, 0.95, 1.15)
	_strew(["bush_a", "bush_b"], 16, 30, 62, 0.8, 1.3)
	_strew(["rock_a", "rock_b", "rock_c"], 7, 34, 62, 0.6, 1.0)

func _pines() -> void:
	# Landmarks first; the woods fill in around them.
	for at: float in [62.0, 82.0]:
		var along := Land.north(at)
		var p := terrain.road_point(3, along, rng.randf_range(3.6, 4.6) * (1 if rng.randf() < 0.5 else -1))
		_put("road_sign", p.x, p.z, _road_yaw(3, along) + PI)
	for side: int in [-1, 1]: _try(_pick(["car_wreck_a", "car_wreck_b"]), side * rng.randf_range(26.0, 34.0), -Land.north(rng.randf_range(66.0, 84.0)))
	_strew(["rock_a", "rock_b", "rock_c", "rock_d"], 20, 62, 106, 1.0, 1.9, 6)
	# Thick along the cliffs, thinning toward the open middle.
	for k in 420 + 260 * Land.step():
		var z := -Land.north(rng.randf_range(56.0, 94.0)); var wide := absf(Land.at(Land.east if k % 2 == 0 else Land.west, z)); var x := rng.randf_range(24.0, wide - 1.0) * (1 if k % 2 == 0 else -1)
		if rng.randf() > smoothstep(22.0, wide - 6.0, absf(x)) * 0.9: continue
		_try(_pick(["pine_a", "pine_b", "pine_c"]), x, z, INF, rng.randf_range(0.8, 1.45), 6.5)
	_strew(["bush_a", "bush_b"], 26, 62, 108, 0.8, 1.3)
	_strew(["mushroom_a"], 34, 60, 106, 0.6, 1.3)

func _yard() -> void:
	_strew(["crane_wreck"], 2, 122, 146, 1, 1.1, 12)
	# Broken overpasses are the high ground of Ring 3: a plank ramp leads up onto the deck.
	for k in 2:
		for attempt in 40:
			var p := _polar(122, 146); var yaw := rng.randf() * TAU
			var ramp := p + Vector2(sin(yaw), cos(yaw)) * 14.0
			if terrain.path_dist(ramp.x, ramp.y) < 6.0 or not _free(ramp.x, ramp.y, 4.0) or not _try("bridge_broken", p.x, p.y, yaw, 1.0, 12.0): continue
			_put("bridge_ramp", p.x, p.y, yaw)
			_keep.append(Vector4(ramp.x, ramp.y, 5.0, 0))
			break
	_strew(["bus_wreck"], 3, 112, 154, 1, 1, 6)
	_strew(["container_a", "container_b"], 22, 110, 156, 1, 1, 6)
	_strew(["car_wreck_a", "car_wreck_b"], 20, 108, 158, 1, 1, 5)
	_strew(["pipe_big"], 14, 110, 156, 1, 1.2, 6)
	# No loose scrap piles here: what looks like salvage is salvage.
	_strew(["stone_ruin_a", "stone_ruin_b"], 20, 108, 158, 0.9, 1.5, 6)
	_strew(["tree_dead_a", "tree_dead_b"], 46, 106, 162, 0.8, 1.3, 5)
	_strew(["rock_b", "rock_d"], 22, 106, 160, 0.8, 1.5, 5)
	_strew(["road_sign"], 8, 108, 156, 1, 1, 4)

func _crater() -> void:
	_strew(["bone_giant"], 5, 170, 222, 1.0, 1.5, 9)
	_strew(["crater_spike"], 70, 164, 232, 0.8, 2.2, 6)
	_strew(["tree_dead_a", "tree_dead_b"], 44, 162, 226, 0.8, 1.4, 5)
	_strew(["rock_c", "rock_d"], 40, 164, 232, 0.8, 2.2, 6)
	for k in 5:
		var c := _polar(168, 215)
		for i in rng.randi_range(4, 9): _try("tombstone", c.x + rng.randf_range(-6, 6), c.y + rng.randf_range(-6, 6), rng.randf_range(-0.4, 0.4), rng.randf_range(0.9, 1.3))

func _rim() -> void:
	wall = CanyonWall.new(); wall.name = "Wall"; add_child(wall); wall.build(terrain, terrain.seed_value)
	var rocks := CanyonSpurs.new(); rocks.name = "Spurs"; add_child(rocks); rocks.build(terrain, terrain.seed_value)

## Two rows of storybook peaks behind the cliffs, so the horizon always has a shape.
func _mountains() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Array in [[318.0, 22, 62.0, 100.0], [430.0, 20, 105.0, 175.0]]:
		for k: int in row[1]:
			var a: float = (k + rng.randf_range(-0.3, 0.3)) * TAU / row[1]; var c: Vector3 = Vector3(cos(a), 0, sin(a)) * (row[0] + rng.randf_range(-14, 14))
			if c.z < 0.0: c.z *= 1.0 + Land.longer / 318.0
			var h := rng.randf_range(row[2], row[3]); var w := h * rng.randf_range(0.75, 1.0); const SIDES := 9
			var rings: Array[PackedVector3Array] = []
			for lv: Vector2 in [Vector2(1.0, -0.1), Vector2(0.62, 0.36), Vector2(0.34, 0.68), Vector2(0.14, 0.92)]:
				var ring := PackedVector3Array(); var tw := rng.randf() * 0.5
				for i in SIDES:
					var b := i * TAU / SIDES + tw; var j := rng.randf_range(0.84, 1.14)
					ring.append(c + Vector3(cos(b) * w * lv.x * j, h * lv.y * rng.randf_range(0.95, 1.05), sin(b) * w * lv.x * j))
				rings.append(ring)
			var top: Vector3 = c + Vector3(rng.randf_range(-3, 3), h, rng.randf_range(-3, 3))
			var cols: Array[Color] = [Color("4d7a4c"), Color("6b7f78"), Color("f4efe6"), Color("fffaf0")]
			for lv in 4:
				for i in SIDES:
					var j := (i + 1) % SIDES
					var quad := [rings[lv][i], rings[lv][j], rings[lv + 1][i], rings[lv][j], rings[lv + 1][j], rings[lv + 1][i]] if lv < 3 else [rings[3][i], rings[3][j], top]
					var nn: Vector3 = ((quad[2] as Vector3) - quad[0]).cross(quad[1] - quad[0]).normalized()
					var col := cols[lv].srgb_to_linear() * (0.92 + 0.16 * rng.randf()); col.a = 1.0
					for v: Vector3 in quad: st.set_normal(nn); st.set_color(col); st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.name = "Mountains"; mi.mesh = st.commit(); mi.material_override = PropLib.material("M_vcol")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------------------------------------------------------- commit and clearing

func _commit() -> void:
	var shapes := {}
	for key: Vector2i in _pend:
		var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; add_child(body)
		for id: String in _pend[key]:
			LoadingScreen.beat("scenery")
			var list: Array = _pend[key][id]; var u := rules(id)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = PropLib.mesh(id); mm.instance_count = list.size()
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if u.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if u.far > 0.0:
				mi.visibility_range_end = u.far + SECTOR * 0.5; mi.visibility_range_end_margin = 6.0
			add_child(mi)
			for i in list.size():
				var p: Dictionary = list[i]; p.mm = mm; p.i = i; p.body = body; p.owners = []
				mm.set_instance_transform(i, p.t)
				if u.hit != 0.0:
					var sk := "%s%.1f" % [id, p.s]
					if not shapes.has(sk): shapes[sk] = _hits(id, u.hit, mm.mesh, p.s)
					var at := Transform3D((p.t as Transform3D).basis.orthonormalized(), (p.t as Transform3D).origin)
					p.owners = []
					for h: Array in shapes[sk]:
						var o := body.create_shape_owner(body); (p.owners as Array).append(o)
						body.shape_owner_add_shape(o, h[0]); body.shape_owner_set_transform(o, at * (h[1] as Transform3D))
					if u.nav > 3.0:
						var b := _low_box(id, mm.mesh); p.foot = [at * (b.get_center() * Vector3(p.s, 0, p.s)), Vector2(b.size.x, b.size.z) * p.s]
				var n := _props.size(); _props.append(p)
				for c in FlowField.disc((p.t as Transform3D).origin, clampf(p.r, 1.45, 7.0)):
					if not _cells.has(c): _cells[c] = []
					_cells[c].append(n)

## Bounds of what stands at walking height: a crane blocks with its base, not with its jib.
static var _low := {}
static func _low_box(id: String, mesh: Mesh) -> AABB:
	if not _low.has(id):
		var box := AABB(); var first := true
		for v in mesh.get_faces():
			if v.y < 0.2 or v.y > 2.3: continue
			if first: box = AABB(v, Vector3.ZERO); first = false
			else: box = box.expand(v)
		var full := mesh.get_aabb()
		if first or id.begins_with("cliff"): box = full
		_low[id] = AABB(Vector3(box.position.x, 0, box.position.z), Vector3(box.size.x, full.end.y, box.size.z))
	return _low[id]

## Collision pieces of a prop: [[Shape3D, local Transform3D], ...].
func _hits(id: String, hit: float, mesh: Mesh, s: float) -> Array:
	if hit > 0.0:
		var c := CylinderShape3D.new(); c.radius = hit * s; c.height = 6.0
		return [[c, Transform3D(Basis(), Vector3(0, 3, 0))]]
	match id:
		"bridge_broken": return [_slab(Vector3(5.0, 0.5, 15.2), Vector3(0, 3.1, 1.4)), _slab(Vector3(0.3, 1.4, 14.0), Vector3(-2.5, 3.9, 2.0)), _slab(Vector3(0.3, 1.4, 14.0), Vector3(2.5, 3.9, 2.0))]
		"bridge_ramp":
			var tilt := Basis(Vector3.RIGHT, atan2(PropLib.RAMP.y, PropLib.RAMP.z))
			return [_slab(Vector3(PropLib.RAMP.x, 0.4, PropLib.RAMP.length() - 1.0), Vector3(0, PropLib.RAMP.y * 0.5 - 0.2, 9.0 + PropLib.RAMP.z * 0.5), tilt)]
		"bone_giant": return [_slab(Vector3(0.8, 5, 8) * s, Vector3(-3.6, 2.5, 0) * s), _slab(Vector3(0.8, 5, 8) * s, Vector3(3.9, 2.5, 0) * s)]
	var b := _low_box(id, mesh)
	return [_slab((b.size * Vector3(0.92, 0.97, 0.92) * s).max(Vector3.ONE * 0.12), b.get_center() * s)]
static func _slab(size: Vector3, at: Vector3, turn := Basis()) -> Array:
	var b := BoxShape3D.new(); b.size = size
	return [b, Transform3D(turn, at)]

func _nav_cells(p: Dictionary) -> PackedInt32Array:
	if p.has("foot"): return FlowField.rect_cells(p.foot[0], p.foot[1], (p.t as Transform3D).basis.get_euler().y)
	return FlowField.disc((p.t as Transform3D).origin, maxf(1.0, p.r * 0.8))

## Zombies prefer to walk around trunks, rocks and wrecks. Block id stays 0, so nothing gets stuck.
func register_nav(nav: FlowField) -> void:
	_nav = nav
	for p in _props:
		if p.off or p.u.nav <= 0.0: continue
		for c in _nav_cells(p):
			if nav.block[c] == 0: nav.extra[c] = maxf(nav.extra[c], p.u.nav)
	if Terrain.canyon(): CanyonSpurs.register_nav(nav)
	nav.dirty = true

## True when no solid prop or salvage stands within r. Works after the build, unlike _free().
func clear_spot(x: float, z: float, r: float, keeps := true) -> bool:
	for k in _keep if keeps else ([] as Array[Vector4]):
		if Vector2(x - k.x, z - k.y).length() < k.z + r: return false
	for c in FlowField.disc(Vector3(x, 0, z), maxf(1.45, r)):
		if _cells.has(c): return false
	return true

## One prop goes for good, with its body and what it cost to walk there. See LavaLand.
func drop(p: Dictionary) -> void:
	if p.off: return
	p.off = true; (p.mm as MultiMesh).set_instance_transform(p.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -40, 0)))
	for o: int in p.owners: (p.body as StaticBody3D).shape_owner_set_disabled(o, true)
	if _nav and p.u.nav > 0.0:
		for q in _nav_cells(p):
			if _nav.block[q] == 0: _nav.extra[q] = 0.0

func clear_cells(cells: PackedInt32Array) -> void:
	var touched := false
	for c in cells:
		if not _cells.has(c): continue
		for n: int in _cells[c]:
			var p := _props[n]
			if p.off: continue
			p.off = true
			(p.mm as MultiMesh).set_instance_transform(p.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -40, 0)))
			for o: int in p.owners: (p.body as StaticBody3D).shape_owner_set_disabled(o, true)
			if _nav and p.u.nav > 0.0:
				touched = true
				for q in _nav_cells(p):
					if _nav.block[q] == 0: _nav.extra[q] = 0.0
		_cells.erase(c)
	if touched: _nav.dirty = true
