class_name Terrain extends Node3D
## The canyon: a rectangle with your village at the bottom (south) and the Dread Gate on a hill at the top (north, -Z).
## Ground mesh, collision, camera-following grass, scenery and salvage.
## Everything comes from GameState.run_seed, so machines sharing a seed build the same valley.
signal harvested(index: int, res: String, amount: int, pos: Vector3)

## The playable canyon: between the cliffs (Land.west, Land.east), TOP < z < BACK. HALF_W is half of it at the yard and on the hill.
const HALF_W := 50.0
## TOP, FRONT_MAX, DREAD, GATE_Z and RINGS lie further north in a longer canyon, see measure().
static var TOP := -200.0
const BACK := 42.0
## The village yard reaches from cliff to cliff, YARD_GAP short of either. Relays move its front edge north, never past FRONT_MAX.
const YARD_GAP := 3.0
const YARD_BACK := 38.0
const FRONT := -30.0
static var FRONT_MAX := -118.0
## North of this line the horde is veiled (cannot be hurt) and the Evil Towers hit whatever they see.
static var DREAD := -152.0
static var GATE_Z := -186.0
static var GATES: Array[float]:
	get: return Land.gates
## Rock spurs left and right of the middle split the approach into three lanes, one below each gate. Each: metres north where
## its ramp starts, where the top starts, where it ends, height. The gaps lie where the front line and its wall come to stand.
const SPUR_X := 21.0
const SPURS: Array[Vector4] = [Vector4(56, 62, 68, 2.9), Vector4(76, 82, 90, 3.2), Vector4(98, 104, 112, 3.0)]
## Land zones by distance north of the Town Hall: yard, meadow, pines, scrap yard, scorched hill.
static var RINGS: Array[float] = [30.0, 58.0, 88.0, 118.0, 200.0]
## Land.lay_out() calls this as soon as it knows how long the canyon is.
static func measure() -> void:
	TOP = -Land.north(200.0); FRONT_MAX = -Land.north(118.0); DREAD = -Land.north(152.0); GATE_Z = -Land.north(186.0)
	RINGS.assign([30.0, 58.0, 88.0, 118.0, 200.0].map(Land.north)); Objectives.ZONES.assign([30.0, 52.0, 74.0, 96.0].map(func(o: float) -> float: return -Land.north(o)))
## The other map: a round valley with the village in the middle. Everything above is canyon only.
static var VALLEY_R: float:
	get: return Land.valley
const VALLEY_RINGS: Array[float] = [28.0, 60.0, 105.0, 160.0, 230.0]
var G := Land.n + 1
const STEP := 2.0
var HALF := Land.half
const CHUNK := 32
const HARVEST_RANGE := 7.0

var seed_value := 1
## {pos: Vector3, kind: String, res: String, amount: int, taken: bool, node3d: Node3D}
var nodes: Array[Dictionary] = []
var scenery: Scenery
var life: VillageLife
## The land once the Siren has burst, null before. See LavaLand.
var lava: LavaLand
var _himg: ImageTexture
var _ground: HeightMapShape3D
var phases := Vector4.ZERO
var _craters: Array[Vector4] = []
## Where the horde of the round valley climbs out: x, z, radius, 1 for a burrow in the meadows, 0 for a crater out by the cliffs.
var _sources: Array[Vector4] = []
var _h := PackedFloat32Array()
var _mats: Array[ShaderMaterial] = []
var _grass: Array[ShaderMaterial] = []
var _grass_nodes: Array[MultiMeshInstance3D] = []
var _mask: Image
var _mask_tex: ImageTexture
var _mask_dirty := false
var _glint_t := 0.0

func _enter_tree() -> void:
	Land.lay_out(); G = Land.n + 1; HALF = Land.half
	Game.terrain = self
	seed_value = GameState.dice()
	_build_heights(); LoadingScreen.beat("heights")
	_build_ground(); LoadingScreen.beat("ground")
	_build_collision()
	_build_grass(); LoadingScreen.beat("grass")
	set_detail(int(Settings.get_v("detail")))
	scenery = Scenery.new() if canyon() else SceneryRing.new(); scenery.name = "Scenery"; scenery.terrain = self; add_child(scenery)
	scenery.build(seed_value); LoadingScreen.beat("scenery")
	life = VillageLife.new(); life.name = "Life"; add_child(life); life.build(self, seed_value); LoadingScreen.beat("village life")
	_link.call_deferred()

## Runs after GameWorld has created the other systems.
func _link() -> void:
	if Game.horde: scenery.register_nav(Game.horde.nav)
	if Game.build:
		for b: Building in Game.build.buildings.values(): _on_built(b)
		if not Game.build.built.is_connected(_on_built): Game.build.built.connect(_on_built)
		if not Game.build.removed.is_connected(_on_removed): Game.build.removed.connect(_on_removed)
func _on_built(b: Building) -> void: clear_props(b.cells)
func _on_removed(b: Building, _destroyed: bool) -> void: release_cells(b.cells)

# ---------------------------------------------------------------- queries

func height_at(x: float, z: float) -> float:
	var u := clampf((x + HALF) * 0.5, 0.0, G - 1.001); var v := clampf((z + HALF) * 0.5, 0.0, G - 1.001)
	var i := int(u); var j := int(v); var fu := u - i; var fv := v - j; var o := j * G + i
	var a := _h[o]; var c := _h[o + G]
	a += (_h[o + 1] - a) * fu; c += (_h[o + G + 1] - c) * fu
	return a + (c - a) * fv
func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height_at(x - 1.0, z) - height_at(x + 1.0, z), 2.0, height_at(x, z - 1.0) - height_at(x, z + 1.0)).normalized()
## The heights as a texture, for shaders that hug the ground (see ground_common.gdshaderinc).
func height_texture() -> Texture2D: return _mats[0].get_shader_parameter("height_tex")
## The only map test anybody should need, see docs/MAPS.md.
static func canyon() -> bool: return GameState.map != &"ring"
static func ring_of(x: float, z: float) -> int:
	if not canyon():
		var r := Land.old(sqrt(x * x + z * z))
		for i in VALLEY_RINGS.size():
			if r < VALLEY_RINGS[i]: return i
		return 5
	for i in RINGS.size():
		if -z < RINGS[i]: return i
	return 5
## Signed meters to the foot of the cliffs, negative on playable ground.
static func rim(x: float, z: float) -> float:
	if not canyon(): return sqrt(x * x + z * z) - VALLEY_R
	var side := Land.east if x > 0.0 else Land.west; var lean := Land.lean(side, z)
	var dx := (absf(x) - absf(Land.at(side, z))) / sqrt(1.0 + lean * lean); var dz := maxf(TOP - z, z - BACK)
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length() + minf(maxf(dx, dz), 0.0)
static func inside(x: float, z: float, margin := 0.0) -> bool: return rim(x, z) < -margin
## Height of the rock spurs over the canyon floor here, 0 beside them. Six metres wide on top, one steep cell on each side.
## Part of the height map: players walk up the ramp, zombies clamber over, so nobody up there is out of their reach.
static func spur(x: float, z: float) -> float:
	if not canyon(): return 0.0
	var n := -z
	if n < 54.0 or n > 116.0 + Land.longer: return 0.0
	for q in Land.rocks:
		var side := clampf((5.0 - absf(x - float(q[0]))) * 0.5, 0.0, 1.0); var s: Vector4 = q[1]
		if side > 0.0 and n > s.x and n < s.z + 2.0: return s.w * side * minf(clampf((n - s.x) / (s.y - s.x), 0.0, 1.0), clampf((s.z + 2.0 - n) * 0.5, 0.0, 1.0))
	return 0.0
## Anything of radius r here would stand in the rocks.
static func on_spur(x: float, z: float, r := 0.0) -> bool:
	if not canyon(): return false
	for q in Land.rocks: if absf(x - float(q[0])) <= 5.0 + r and -z > q[1].x - r and -z < q[1].z + 2.0 + r: return true
	return false
static func hold(p: Vector3, margin := 1.0) -> Vector3:
	if not canyon():
		var f := Vector2(p.x, p.z).limit_length(VALLEY_R - margin)
		return Vector3(f.x, p.y, f.y)
	var at := clampf(p.z, TOP + margin, BACK - margin)
	return Vector3(clampf(p.x, Land.at(Land.west, at) + margin, Land.at(Land.east, at) - margin), p.y, at)
## Where the village yard ends on both sides at this distance: west and east.
static func yard_at(z: float) -> Vector2: return Vector2(Land.at(Land.west, z) + YARD_GAP, Land.at(Land.east, z) - YARD_GAP)

## Meters to the middle of the road north. There is only the one. Mirrors path_lat() in ground_common.
func path_dist(x: float, z: float) -> float:
	if not canyon():
		return minf(absf(z - _path_offset(absf(x), phases.x if x > 0.0 else phases.y)), absf(x - _path_offset(absf(z), phases.z if z > 0.0 else phases.w)))
	return absf(x - _path_offset(absf(z), phases.w)) if z < 0.0 else 99.0

## Point on a road. way: 0 east, 1 west, 2 south, 3 north. side shifts it sideways.
func road_point(way: int, along: float, side := 0.0) -> Vector3:
	var o := _path_offset(along, phases[way]) + side
	var p: Vector3 = [Vector3(along, 0, o), Vector3(-along, 0, o), Vector3(o, 0, along), Vector3(o, 0, -along)][way]
	p.y = height_at(p.x, p.z)
	return p
static func _path_offset(a: float, ph: float) -> float:
	return (sin(a * 0.047 + ph) * 4.0 + sin(a * 0.021 + ph * 2.3) * 9.0) * smoothstep(14.0, 70.0, a)

# ---------------------------------------------------------------- building on the land

## Remove scenery and grass where something gets built. Safe to call twice.
func clear_props(cells: PackedInt32Array) -> void:
	scenery.clear_cells(cells); life.claim(cells)
	for c in cells: _mask.set_pixel(c % Land.n, c / Land.n, Color.WHITE)
	_mask_dirty = true
## Let the grass grow back once a building is gone.
func release_cells(cells: PackedInt32Array) -> void:
	# Walls that meet at an angle share cells: what the neighbour still stands on stays bare.
	if Game.build: cells = PackedInt32Array(Array(cells).filter(func(c: int) -> bool: return not Game.build._occ.has(c)))
	life.release(cells)
	for c in cells: _mask.set_pixel(c % Land.n, c / Land.n, Color.BLACK)
	_mask_dirty = true

# ---------------------------------------------------------------- salvage

## Closest untouched salvage node within r, or -1.
func nearest_node(pos: Vector3, r: float) -> int:
	var best := -1; var bd := r * r
	for i in nodes.size():
		if nodes[i].taken: continue
		var p: Vector3 = nodes[i].pos; var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d < bd: bd = d; best = i
	return best

## Salvage nodes, harvested by holding E: called by players. Host only effect.
func cmd_harvest(index: int) -> void:
	if index < 0 or index >= nodes.size() or nodes[index].taken or not Net.is_host(): return
	var who: Node3D = Game.players.get(Net.cmd_sender)
	if who and who.global_position.distance_to(nodes[index].pos) > HARVEST_RANGE: return
	# Out there it goes on their back and counts once it is home.
	if Game.objectives == null or not Game.objectives.carry(Net.cmd_sender, {"usd": worth(index)}): Economy.earn("usd", worth(index))
	if Game.sys(&"terrain") == self: Net.broadcast(&"terrain", &"ev_harvested", [index])
	else: ev_harvested(index)
	Ambush.spring(nodes[index].res, nodes[index].pos)
## Gold in a pile: by what it is (n.res is only the look: scrap, crystals, an altar), and by how far the Siren has come.
const WORTH := {"scr": 20, "cor": 120, "hrt": 2000}
const WORTH_UP: Array[int] = [1, 3, 10, 40, 140, 450]
func worth(index: int) -> int:
	var n := nodes[index]; return int(n.amount) * int(WORTH[n.res]) * WORTH_UP[clampi((Game.siren.level if Game.siren else 1) - 1, 0, 5)]
func ev_harvested(index: int) -> void:
	if index < 0 or index >= nodes.size() or nodes[index].taken: return
	var n := nodes[index]; n.taken = true
	var col := Color("ffc93c")
	if Game.fx:
		Game.fx.shockwave(n.pos, 3.0, col, 0.5)
		Game.fx.impact(n.pos + Vector3.UP, col, 12)
		Game.fx.text(n.pos + Vector3.UP * 1.8, "+$%s" % Economy.short(worth(index)), col)
	Audio.play_at(&"harvest", n.pos); Ambush.heard(n.pos)
	var node: Node3D = n.node3d; HarvestRim.show(node, false)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(1.2, 0.65, 1.2), 0.08)
	# Fissures and altars stay behind, dark and empty. Scrap is carried off.
	if node.find_child("Glow", true, false): tw.tween_property(node, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else: tw.tween_property(node, "scale", Vector3.ONE * 0.001, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(_retire.bind(n))
	harvested.emit(index, n.res, n.amount, n.pos)
func _retire(n: Dictionary) -> void:
	var node: Node3D = n.node3d; var glow := node.find_child("Glow", true, false) as Node3D
	HarvestRim.show(node, false)
	if glow: glow.hide(); return
	node.hide()
	for c: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false): c.disabled = true
## Fissures and altars that lie outside fill up again, see Objectives.
func ev_refilled(list: PackedInt32Array) -> void:
	for i in list:
		if i < 0 or i >= nodes.size() or not nodes[i].taken: continue
		nodes[i].taken = false; var node: Node3D = nodes[i].node3d; var glow := node.find_child("Glow", true, false) as Node3D
		if glow: glow.show()
		node.show(); node.scale = Vector3.ONE; HarvestRim.show(node, true)
## One byte per node, 1 when taken. Send this to late joiners.
func nodes_state() -> PackedByteArray:
	var b := PackedByteArray()
	for n in nodes: b.append(1 if n.taken else 0)
	return b
func ev_nodes_state(state: PackedByteArray) -> void:
	for i in mini(state.size(), nodes.size()):
		if state[i] == 1 and not nodes[i].taken: nodes[i].taken = true; _retire(nodes[i])

# ---------------------------------------------------------------- mood

## Sets one look of the ground and the grass together.
func paint(key: String, v: Variant) -> void:
	for m in _mats: m.set_shader_parameter(key, v)

## Called by EnvironmentController while the mood blends.
func set_mood(tint: Vector3, grass: Vector3, sat: float, ember: float) -> void:
	for m in _mats:
		m.set_shader_parameter("mood_tint", tint); m.set_shader_parameter("mood_grass", grass)
		m.set_shader_parameter("mood_sat", sat); m.set_shader_parameter("ember", ember)
	PropLib.set_mood(tint, sat)

func _process(dt: float) -> void:
	if lava == null and GameState.phase == GameState.Phase.BOSS: LavaLand.start(true)  # Came in the middle of the fight.
	var cam := get_viewport().get_camera_3d()
	if cam:
		for m in _grass: m.set_shader_parameter("eye", cam.global_position)
		# From a high build camera single blades are below a pixel: skip them.
		for g in _grass_nodes: g.visible = cam.global_position.y < 60.0
	if _mask_dirty: _mask_dirty = false; _mask_tex.update(_mask)
	_glint_t += dt
	if _glint_t > 0.45 and cam and Game.fx:
		_glint_t = 0.0
		for n in nodes:
			if not n.taken and randf() < 0.4 and cam.global_position.distance_squared_to(n.pos) < 8100.0: Game.fx.glint(n.pos + Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.7), randf_range(-0.8, 0.8)), n.res)

func _exit_tree() -> void:
	if Game.terrain == self: Game.terrain = null

# ---------------------------------------------------------------- generation

func _build_heights() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value
	phases = Vector4(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	if not canyon(): _dig_craters(rng)
	var swell := FastNoiseLite.new(); swell.seed = seed_value; swell.frequency = 0.0075; swell.fractal_octaves = 1
	var peaks := FastNoiseLite.new(); peaks.seed = seed_value + 1; peaks.frequency = 0.022; peaks.fractal_octaves = 3
	_h.resize(G * G); var _round := not canyon()
	for j in G:
		for i in G:
			var x := i * STEP - HALF; var z := j * STEP - HALF; var n := -z
			if _round: _h[j * G + i] = _valley_height(x, z, swell, peaks); continue
			# Level yard, a gentle climb you can build on, then the steep hill the horde pours down.
			var o := Land.drawn(n); var y := 0.034 * clampf(o - 36.0, 0.0, 84.0) * smoothstep(36.0, 60.0, o) + 10.5 * smoothstep(120.0, 168.0, o)
			y += swell.get_noise_2d(x, z) * 0.7 * smoothstep(50.0, 100.0, o) + spur(x, z)
			# The slope starts behind the foot of the stone wall (CanyonWall), so it never pokes through.
			var e := rim(x, z) - 2.0 - absf(swell.get_noise_2d(x * 3.0, z * 3.0)) * 2.0
			if e > 0.0: y += smoothstep(0.0, 11.0, e) * (20.0 + peaks.get_noise_2d(x, z) * 10.0) + maxf(0.0, e - 11.0) * 0.22
			_h[j * G + i] = y

func _dig_craters(rng: RandomNumberGenerator) -> void:
	for k in roundi(34 * Land.stretch()):
		var a := rng.randf() * TAU; var r := Land.far(rng.randf_range(172.0, 224.0)); var s := rng.randf_range(6.5, 13.0)
		var p := Vector2(cos(a), sin(a)) * r
		if path_dist(p.x, p.y) > s * 0.8 + 3.0: _craters.append(Vector4(p.x, p.y, s, s * rng.randf_range(0.10, 0.15)))
	for c in _craters: _sources.append(Vector4(c.x, c.y, c.z * 0.55, 0.0))
	# Three rings of burrows, a few on every side, so there is always one a fair walk outside the base.
	# A bigger valley has more rings of them, and a typed seed moves the rings and changes how many stand in each.
	var rings := [[79.0, 10], [112.0, 12], [146.0, 12]]
	for k in Land.step() * 2: rings.append([178.0 + k * 31.0, 13 + k])
	if Land.shape() > 0:
		for q: Array in rings: q[0] += rng.randf_range(-9.0, 9.0); q[1] = int(q[1]) + rng.randi_range(-3, 3)
	for q: Array in rings:
		for k: int in q[1]:
			for attempt in 12:
				var a: float = (k + rng.randf_range(-0.3, 0.3)) * TAU / float(q[1]); var r: float = q[0] + rng.randf_range(-5.0, 6.0); var p := Vector2(sin(a), cos(a)) * r
				if path_dist(p.x, p.y) < 8.0 or Vector2(absf(p.x), absf(p.y)).distance_to(Vector2(118, 14)) < 16.0 or Vector2(absf(p.y), absf(p.x)).distance_to(Vector2(118, 14)) < 16.0: continue
				_sources.append(Vector4(p.x, p.y, 3.4, 1.0)); break
## See _sources. Empty in the canyon, where everybody comes through the gates.
func sources() -> Array[Vector4]: return _sources

func _valley_height(x: float, z: float, swell: FastNoiseLite, peaks: FastNoiseLite) -> float:
	var far := sqrt(x * x + z * z); var r := Land.old(far); var out := far - VALLEY_R + 238.0
	var y := 0.0
	if r > 60.0:
		# A shallow bowl: the far horde stands on rising ground, so it can be read from the wall.
		var o := r - 60.0
		y = o * 0.018 * smoothstep(0.0, 50.0, o) + (swell.get_noise_2d(x, z) * 1.25) * smoothstep(60.0, 110.0, r)
		if r > 160.0:
			for c in _craters:
				var dx := x - c.x; var dz := z - c.y; var d := sqrt(dx * dx + dz * dz) / c.z
				if d < 1.6: y += c.w * (-1.0 + 2.0 * d * d - 0.65 * d * d * d) if d < 1.0 else c.w * 0.35 * (1.0 - smoothstep(1.0, 1.6, d))
		if out > 240.0:
			y += smoothstep(240.0, 252.0, out) * (24.0 + peaks.get_noise_2d(x, z) * 12.0) + maxf(0.0, out - 251.0) * 0.28
	return y

func _build_ground() -> void:
	var himg := Image.create_from_data(G, G, false, Image.FORMAT_RF, _h.to_byte_array())
	_mask = Image.create(Land.n, Land.n, false, Image.FORMAT_R8)
	_mask_tex = ImageTexture.create_from_image(_mask)
	_himg = ImageTexture.create_from_image(himg)
	_mats.append(_material("res://assets/shaders/ground.gdshader", _himg))
	var nrm := PackedVector3Array(); nrm.resize(G * G)
	for j in G:
		for i in G:
			nrm[j * G + i] = Vector3(_h[j * G + maxi(i - 1, 0)] - _h[j * G + mini(i + 1, G - 1)], 2.0 * STEP, _h[maxi(j - 1, 0) * G + i] - _h[mini(j + 1, G - 1) * G + i]).normalized()
	var idx := PackedInt32Array(); var w := CHUNK + 1
	for j in CHUNK:
		for i in CHUNK:
			var o := j * w + i
			idx.append_array([o, o + 1, o + w, o + 1, o + w + 1, o + w])
	var chunks := Land.n / CHUNK; var mid := (chunks - 1) * 0.5
	for cj in chunks:
		for ci in chunks:
			var v := PackedVector3Array(); var n := PackedVector3Array()
			for j in w:
				for i in w:
					var gi := ci * CHUNK + i; var gj := cj * CHUNK + j; var o := gj * G + gi
					v.append(Vector3(gi * STEP - HALF, _h[o], gj * STEP - HALF)); n.append(nrm[o])
			var arr := []; arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = _mats[0]
			var rim := absf(ci - mid) > 0.6 if canyon() else Vector2(ci - mid, cj - mid).length() > mid - 0.9
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rim else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

func _material(shader: String, height: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(shader)
	m.set_shader_parameter("paint_tex", _mipped("ground_paint")); m.set_shader_parameter("cobble_tex", _mipped("ground_cobble"))
	m.set_shader_parameter("height_tex", height); m.set_shader_parameter("mask_tex", _mask_tex)
	m.set_shader_parameter("path_phase", phases); m.set_shader_parameter("ring_map", not canyon())
	m.set_shader_parameter("longer", Land.longer); m.set_shader_parameter("land_half", HALF); m.set_shader_parameter("valley", VALLEY_R); m.set_shader_parameter("edge_tex", edges())
	return m

## The cliffs as a strip of pixels, two metres each from north to south: r west, g east. For the shaders.
static func edges() -> Texture2D:
	var raw := PackedFloat32Array()
	for i in Land.west.size(): raw.append(Land.west[i]); raw.append(Land.east[i])
	return ImageTexture.create_from_image(Image.create_from_data(1, Land.west.size(), false, Image.FORMAT_RGF, raw.to_byte_array()))
static var _tex := {}
## PNG imports have no mipmaps by default, and the ground would shimmer without them.
static func _mipped(id: String) -> Texture2D:
	if not _tex.has(id):
		var img: Image = (load("res://assets/textures/%s.png" % id) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		_tex[id] = ImageTexture.create_from_image(img)
	return _tex[id]

## The heights have moved, see LavaLand. Everything drawn on the ground reads this one texture, the ground itself too.
func _show_heights() -> void: _himg.update(Image.create_from_data(G, G, false, Image.FORMAT_RF, _h.to_byte_array()))
## And what people stand on. Slow, so only once at the end.
func _reshape() -> void:
	var d := _h.duplicate()
	for i in d.size(): d[i] *= 0.5
	_ground.map_data = d

func _build_collision() -> void:
	var body := StaticBody3D.new(); body.name = "Ground"; body.collision_layer = 1; body.collision_mask = 0
	var hs := HeightMapShape3D.new(); _ground = hs; hs.map_width = G; hs.map_depth = G
	# The shape has 1 m cells. Scale uniformly and halve the data instead of stretching it.
	var d := _h.duplicate()
	for i in d.size(): d[i] *= 0.5
	hs.map_data = d
	var cs := CollisionShape3D.new(); cs.shape = hs; cs.scale = Vector3.ONE * STEP
	body.add_child(cs); add_child(body)

## Settings, Video, Detail. Fewer blades on a smaller lawn: just as thick around your feet, gone a bit earlier.
const LAWN := [[5200, 34.0, 0.45], [12000, 52.0, 0.6], [24000, 72.0, 0.8], [30000, 80.0, 1.0]]
func set_detail(d: int) -> void:
	d = clampi(d, 0, 3); _mats[0].shader = load("res://assets/shaders/ground.gdshader" if d >= 2 else "res://assets/shaders/ground_lite.gdshader")
	for i in _grass_nodes.size():
		_grass_nodes[i].multimesh.visible_instance_count = LAWN[d][0] if i == 0 else int(_grass_nodes[i].multimesh.instance_count * LAWN[d][2] * 0.6)
		_grass[i].set_shader_parameter("span", LAWN[d][1] if i == 0 else lerpf(60.0, 90.0, LAWN[d][2]))

func _build_grass() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for kind in [["", 30000, 80.0], ["flower_a", 420, 90.0], ["flower_b", 340, 90.0]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = _tuft() if kind[0] == "" else PropLib.mesh(kind[0]); mm.instance_count = kind[1]
		for i: int in kind[1]:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var m := _material("res://assets/shaders/grass.gdshader", _mats[0].get_shader_parameter("height_tex"))
		m.set_shader_parameter("span", kind[2]); m.set_shader_parameter("flower", kind[0] != "")
		_mats.append(m); _grass.append(m)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = Land.box(-10, 60)
		add_child(mi); _grass_nodes.append(mi)

## Five fat, curved blades. Wide and few reads as toy turf, thin and many reads as noise.
func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := b * TAU / 5.0 + 0.4 * sin(b * 7.0); var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-out.z, 0, out.x)
		var h := 0.26 + 0.13 * absf(sin(b * 2.7)); var w := 0.045
		var p0 := out * 0.05; var p1 := out * 0.10 + Vector3.UP * h * 0.6; var p2 := out * 0.21 + Vector3.UP * h
		for tri: Array in [[p0 - side * w, p0 + side * w, p1 + side * w * 0.8], [p0 - side * w, p1 + side * w * 0.8, p1 - side * w * 0.8], [p1 - side * w * 0.8, p1 + side * w * 0.8, p2]]:
			for v: Vector3 in tri: st.set_normal(Vector3.UP); st.add_vertex(v)
	return st.commit()
