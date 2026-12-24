class_name SceneryRing extends Scenery
## Scenery for the round valley: rings of village, meadow, forest, scrap yard and craters around the hall.
## Placement only; drawing, collision and clearing are Scenery's.

func build(seed_value: int) -> void:
	rng.seed = seed_value * 31 + 5
	# Town Hall, siren, armory, spawn.
	_keep = [Vector4(0, 0, 8, 0), Vector4(11, -8, 5, 0), Vector4(-11, -6, 5.5, 0), Vector4(0, 12, 4, 0)]
	for s in terrain.sources(): _keep.append(Vector4(s.x, s.y, 4.6 if s.w > 0.0 else 3.0, 0))
	_landmarks(); _salvage(); LoadingScreen.beat("salvage"); _village(); _meadow(); _pines(); LoadingScreen.beat("props"); _yard(); _crater(); LoadingScreen.beat("props"); _rim(); LoadingScreen.beat("rim"); _mountains()
	var holes := Burrows.new(); holes.name = "Burrows"; add_child(holes); holes.build(terrain); LoadingScreen.beat("burrows")
	_commit()
	_grid.clear(); _pend.clear()

func _try(id: String, x: float, z: float, yaw := INF, s := 1.0, road := 4.0) -> bool:
	if terrain.path_dist(x, z) < road or not _free(x, z, rules(id).r * s): return false
	_put(id, x, z, yaw, s)
	return true

## One giant thing on every side, tall enough to be seen from the hall over the pines, so everybody knows which way they look:
## a crane in the north, a tower of containers in the east, bones in the south, a stone guardian in the west.
func _landmarks() -> void:
	var AT := Land.far(118.0)
	var n := terrain.road_point(3, AT, 14.0); _put("crane_wreck", n.x, n.z, 0.35, 1.7); _keep.append(Vector4(n.x, n.z, 12.0, 0))
	var e := terrain.road_point(0, AT, 14.0); _keep.append(Vector4(e.x, e.z, 10.0, 0))
	for k in 4: _put(["container_a", "container_b"][k % 2], e.x + [0.0, 0.7, -0.5, 0.4][k], e.z, [0.3, 1.2, 0.1, 0.9][k], 2.0, k * 5.6)
	_put("bus_wreck", e.x, e.z, 0.7, 1.7, 22.6)
	var s := terrain.road_point(2, AT, 14.0); _put("bone_giant", s.x, s.z, PI * 0.5, 3.4); _keep.append(Vector4(s.x, s.z, 15.0, 0))
	var w := terrain.road_point(1, AT, 14.0); _put("guardian", w.x, w.z, -PI * 0.5, 1.7); _keep.append(Vector4(w.x, w.z, 13.0, 0))
	# No tree of the village right in front of one: a clear line from the hall, as wide as the thing looks.
	for q: Vector3 in [n, e, s, w]:
		for k in 9: var d := 15.0 + k * 5.0; var at := Vector2(q.x, q.z).normalized() * d; _keep.append(Vector4(at.x, at.y, 1.0 + d * 0.05, 0))

func _polar(r0: float, r1: float) -> Vector2:
	var a := rng.randf() * TAU
	r0 = Land.far(r0); r1 = Land.far(r1)
	return Vector2(cos(a), sin(a)) * sqrt(rng.randf_range(r0 * r0, r1 * r1))

func _strew(ids: Array, n: int, r0: float, r1: float, s0 := 0.85, s1 := 1.2, road := 4.0) -> void:
	for k in roundi(n * (pow(Land.far(r1), 2.0) - pow(Land.far(r0), 2.0)) / (r1 * r1 - r0 * r0)):
		for attempt in 6:
			var p := _polar(r0, r1)
			if _try(_pick(ids), p.x, p.y, INF, rng.randf_range(s0, s1), road): break

func _salvage() -> void:
	# Even spread with jitter, so every compass direction has something worth walking to.
	for spec: Array in [["scrap", "scrap_pile", "scr", 15, 7, 33.0, 56.0, 1.0], ["crate", "scrap_crate", "scr", 15, 7, 66.0, 100.0, 1.15],
			["fissure", "core_fissure", "cor", 4, 8, 112.0, 152.0, 1.0], ["altar", "titan_altar", "hrt", 1, 4, 178.0, 212.0, 1.0]]:
		var a0 := rng.randf() * TAU
		var count_ := roundi(spec[4] * (1.0 + 0.3 * Land.step()))
		for k in count_:
			for attempt in 30:
				var a: float = a0 + (k + rng.randf_range(-0.25, 0.25)) * TAU / count_; var r := Land.far(rng.randf_range(spec[5], spec[6]))
				if attempt < 29 and (terrain.path_dist(cos(a) * r, sin(a) * r) < 7.0 or terrain.normal_at(cos(a) * r, sin(a) * r).y < 0.985): continue
				_node(spec[0], spec[1], spec[2], spec[3], cos(a) * r, sin(a) * r, spec[7])
				break

func _village() -> void:
	for way in 4:
		for along: float in [15.5, 24.5]:
			var side := 3.6 if (int(along) + way) % 2 == 0 else -3.6
			var p := terrain.road_point(way, along, side)
			_try("lantern_post", p.x, p.z, atan2(-side, 0.0) if way > 1 else (0.0 if side > 0 else PI), 1.0, 2.0)
	_try("well", 12.5, 9.5, 0.4, 1.0, 3.0)
	_try("cart", -14.5, 9.0, 0.9, 1.0, 3.0)
	for p: Vector2 in [Vector2(-17.5, 7.5), Vector2(-16.8, 11.5), Vector2(-18.8, 10.3)]: _try("hay_bale", p.x, p.y, INF, 1.0, 3.0)
	_try("signpost", 4.4, 19.5, 0.3, 1.0, 2.0)
	# Picket fence around the green, with gaps where it rotted away.
	for k in 72:
		var a := k * TAU / 72.0; var x := cos(a) * 27.5; var z := sin(a) * 27.5
		if terrain.path_dist(x, z) < 4.5 or sin(a * 5.0 + 1.0) > 0.35: continue
		_put("fence_broken" if rng.randf() < 0.22 else "fence", x, z, -a + PI * 0.5)
	# A ring of shrubs softens the edge of the cobbles.
	for k in 15:
		var a := rng.randf() * TAU; var r := rng.randf_range(16.5, 19.0)
		_try(_pick(["bush_a", "bush_b", "rock_a"]), cos(a) * r, sin(a) * r, INF, rng.randf_range(0.55, 0.85), 4.5)
	for k in 26:
		var p := _polar(19.0, 26.0)
		_try(_pick(["tree_round_a", "tree_round_a", "tree_round_b", "bush_a", "bush_b", "bush_a"]), p.x, p.y, INF, rng.randf_range(0.8, 1.05), 4.5)

func _meadow() -> void:
	# Fence ruins: broken arcs that hint at old fields.
	for k in 7:
		var a := k * TAU / 7.0 + rng.randf() * 0.4; var r := rng.randf_range(38.0, 54.0); var n := rng.randi_range(4, 9)
		for i in n:
			var b := a + i * 2.45 / r
			_try("fence_broken" if rng.randf() < 0.45 else "fence", cos(b) * r, sin(b) * r, -b + PI * 0.5 + rng.randf_range(-0.08, 0.08))
	_strew(["stone_ruin_a", "stone_ruin_b"], 3, 42, 58, 0.9, 1.1, 6)
	_strew(["tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_a", "tree_round_b"], 30, 32, 60, 0.9, 1.35, 5)
	_strew(["hay_bale"], 4, 32, 54, 0.95, 1.15)
	_strew(["bush_a", "bush_b"], 16, 30, 62, 0.8, 1.3)
	_strew(["rock_a", "rock_b", "rock_c"], 7, 34, 62, 0.6, 1.0)

func _pines() -> void:
	# Landmarks first; the woods fill in around them.
	for way in 4:
		for along: float in [Land.far(70.0), Land.far(96.0)]:
			var p := terrain.road_point(way, along, rng.randf_range(3.6, 4.6) * (1 if rng.randf() < 0.5 else -1))
			_put("road_sign", p.x, p.z, _road_yaw(way, along) + PI)
		var w := terrain.road_point(way, Land.far(rng.randf_range(76.0, 92.0)), rng.randf_range(5.0, 7.0) * (1 if rng.randf() < 0.5 else -1))
		_put(_pick(["car_wreck_a", "car_wreck_b"]), w.x, w.z)
	_strew(["rock_a", "rock_b", "rock_c", "rock_d"], 20, 62, 106, 1.0, 1.9, 6)
	# Groves come from noise: thick clumps with clear lanes between, never a wall.
	var n := FastNoiseLite.new(); n.seed = terrain.seed_value + 9; n.frequency = 0.028; n.fractal_octaves = 2
	for k in roundi(5200 * Land.stretch()):
		var p := _polar(58, 112); var r := Land.old(p.length()); var v := n.get_noise_2d(p.x, p.y)
		var edge := smoothstep(58.0, 70.0, r) * (1.0 - smoothstep(98.0, 112.0, r))
		# Wider lanes where the walls end up standing: guns up there have to see what comes.
		if v * 1.6 + 0.12 - 0.26 * (1.0 - smoothstep(82.0, 100.0, r)) < 1.0 - edge * 0.98 or terrain.path_dist(p.x, p.y) < 6.5: continue
		_try(_pick(["pine_a", "pine_b", "pine_c", "pine_a", "pine_b", "tree_round_a"] if v < 0.12 else ["pine_a", "pine_b", "pine_c"]), p.x, p.y, INF, rng.randf_range(0.8, 1.45), 6.5)
	_strew(["bush_a", "bush_b"], 26, 62, 108, 0.8, 1.3)
	_strew(["mushroom_a"], 34, 60, 106, 0.6, 1.3)

func _yard() -> void:
	_strew(["crane_wreck"], 2, 122, 146, 1, 1.1, 12)
	# Broken overpasses are the high ground of Ring 3: a plank ramp leads up onto the deck.
	for k in 3:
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
	_strew(["stone_ruin_a", "stone_ruin_b"], 20, 108, 158, 0.9, 1.5, 6)
	_strew(["tree_dead_a", "tree_dead_b"], 46, 106, 162, 0.8, 1.3, 5)
	_strew(["rock_b", "rock_d"], 22, 106, 160, 0.8, 1.5, 5)
	_strew(["road_sign"], 8, 108, 156, 1, 1, 4)

func _crater() -> void:
	# A strip along the cliffs stays clear: rocks against the wall make pockets one has to feel a way out of.
	_strew(["bone_giant"], 5, 170, 216, 1.0, 1.5, 9)
	_strew(["crater_spike"], 70, 164, 221, 0.8, 2.2, 6)
	_strew(["tree_dead_a", "tree_dead_b"], 44, 162, 221, 0.8, 1.4, 5)
	_strew(["rock_c", "rock_d"], 40, 164, 221, 0.8, 2.2, 6)
	for k in 5:
		var c := _polar(168, 215)
		for i in rng.randi_range(4, 9): _try("tombstone", c.x + rng.randf_range(-6, 6), c.y + rng.randf_range(-6, 6), rng.randf_range(-0.4, 0.4), rng.randf_range(0.9, 1.3))

func _rim() -> void:
	var a := 0.0
	while a < TAU:
		var id := _pick(["cliff_a", "cliff_b", "cliff_c"]); var box := PropLib.mesh(id).get_aabb()
		var s := rng.randf_range(27.0, 40.0) / maxf(box.size.y, 1.0); var r := Land.valley + rng.randf_range(-1.5, 2.5)
		var x := cos(a) * r; var z := sin(a) * r
		_put(id, x, z, -a - PI * 0.5 + PI + rng.randf_range(-0.25, 0.25), s, terrain.height_at(cos(a) * (Land.valley - 5.0), sin(a) * (Land.valley - 5.0)) - terrain.height_at(x, z) - 4.5)
		a += clampf(box.size.x * s * 0.72, 8.0, 40.0) / r

func _mountains() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Array in [[318.0, 22, 62.0, 100.0], [430.0, 20, 105.0, 175.0]]:
		for k: int in row[1]:
			var a: float = (k + rng.randf_range(-0.3, 0.3)) * TAU / row[1]; var c: Vector3 = Vector3(cos(a), 0, sin(a)) * (row[0] + (Land.valley - 238.0) + rng.randf_range(-14, 14))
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
