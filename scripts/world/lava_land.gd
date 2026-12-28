class_name LavaLand extends Node
## The Colossus is angry (owner's wish, December 2026): when the Siren bursts, the land breaks up from the enemy's end to the village.
## Rock spurs, craters and the hill before the gates sink until the ground is flat, trees and wrecks go down with them, and everything
## turns to dark crust with fire running through it. Only a picture: the lava hurts nobody. A spur with a building on it stays.
## Runs on every machine by itself. The gates and the Dread Towers keep a ledge of the old hill (LEDGE).
const TIME := 3.6
const SINK := 0.9          ## Seconds one spot takes once the line has reached it.
const LEDGE := Vector2(2.0, -9.0)   ## Metres south of the dread line where the ledge ends and where it is as high as ever.
const EVERY := 0.08
var land: Terrain
var t := 0.0
var done := false
var _cells := PackedInt32Array(); var _from := PackedFloat32Array(); var _drop := PackedFloat32Array(); var _at := PackedFloat32Array()
var _props: Array[Dictionary] = []; var _rocks: Array[Dictionary] = []; var _piles: Array[Dictionary] = []
var _step := 0.0

## quiet: it happened before this machine got here.
static func start(quiet := false) -> void:
	var g := Game.terrain
	if g == null: return
	if g.lava == null: g.lava = LavaLand.new(); g.lava.name = "Lava"; g.lava.land = g; g.add_child(g.lava)
	if quiet: g.lava.finish()

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_survey(); land.life._refresh(false)
	if Game.fx: Game.fx.shake(0.8)
	PropLib.falls(false).set_shader_parameter("lava", true)  # The water too. Everybody shares this material, so it is put back:
func _exit_tree() -> void: PropLib.falls(false).set_shader_parameter("lava", false)

## Seconds until the line gets there: from the far end in the north down to the back of the village.
func _when(z: float) -> float:
	var top := Terrain.TOP if Terrain.canyon() else -Terrain.VALLEY_R; var low := Terrain.BACK if Terrain.canyon() else Terrain.VALLEY_R
	return clampf((z - top) / (low - top), 0.0, 1.0) * (TIME - SINK)

func _survey() -> void:
	var keep := {}
	for k in Land.rocks.size(): if _built_on(k): keep[k] = true
	for j in land.G:
		for i in land.G:
			var x := i * Terrain.STEP - land.HALF; var z := j * Terrain.STEP - land.HALF; var y := land._h[j * land.G + i]; var to := _flat(x, z, y, keep)
			if absf(to - y) > 0.02: _cells.append(j * land.G + i); _from.append(y); _drop.append(to - y); _at.append(_when(z))
	for p in land.scenery._props:
		var o: Vector3 = (p.t as Transform3D).origin
		if p.off or p.u == null or String(p.id).begins_with("cliff") or not Terrain.inside(o.x, o.z, 0.5) or Vector2(o.x, o.z).length() < 30.0 or (Terrain.canyon() and o.z > Terrain.FRONT) or (Terrain.canyon() and o.z < Terrain.DREAD): continue
		_props.append({"p": p, "at": _when(o.z), "gone": false})
	var spurs := land.scenery.get_node_or_null("Spurs")
	if spurs:
		for n in spurs.get_children():
			var k := int(n.get_meta(&"rock", -1))
			if not keep.has(k) and k >= 0: _rocks.append({"n": n, "y": (n as Node3D).position.y, "at": _when(-(Land.rocks[k][1] as Vector4).y)})
	for n in land.nodes: _piles.append({"n": n, "off": (n.node3d as Node3D).position.y - land.height_at(n.pos.x, n.pos.z)})

func _built_on(k: int) -> bool:
	if Game.build == null: return false
	var x: float = Land.rocks[k][0]; var s: Vector4 = Land.rocks[k][1]
	for b: Building in Game.build.buildings.values():
		var q := b.position
		if absf(q.x - x) < 7.0 and -q.z > s.x - 2.0 and -q.z < s.z + 5.0: return true
	return false

func _flat(x: float, z: float, y: float, keep: Dictionary) -> float:
	var edge := Terrain.rim(x, z)
	if edge > 0.0: return y
	if not Terrain.canyon():
		# The bowl stays, its craters fill up. Burrows in the meadows are holes in the picture, not in the ground.
		var r := Land.old(sqrt(x * x + z * z)); if r < 158.0: return y
		var o := r - 60.0; return lerpf(y, o * 0.018, smoothstep(158.0, 166.0, r) * smoothstep(0.0, 6.0, -edge))
	var to := y - Terrain.spur(x, z)
	for k: int in keep:
		var s: Vector4 = Land.rocks[k][1]
		if absf(x - float(Land.rocks[k][0])) <= 5.0 and -z > s.x and -z < s.z + 2.0: to = y
	# What the hill puts on top of the gentle climb. Banked up along the cliffs, or their feet would hang in the air.
	var hill := 10.5 * smoothstep(120.0, 168.0, Land.drawn(-z))
	return to - hill * smoothstep(0.0, 9.0, -edge) * smoothstep(Terrain.DREAD + LEDGE.y, Terrain.DREAD + LEDGE.x, z)

func _process(dt: float) -> void:
	if done: return
	t += dt / maxf(Engine.time_scale, 0.01); _step -= dt
	if t >= TIME: finish(); return
	if _step > 0.0: return
	_step = EVERY; _apply()

func finish() -> void:
	if done: return
	t = TIME + SINK; _apply(); done = true
	land._reshape()
	for r in _rocks: (r.n as Node3D).hide()
	if Game.horde:
		var nav: FlowField = Game.horde.nav
		for i in _cells.size():
			var c := _cells[i]; var x := c % land.G * Terrain.STEP - land.HALF; var z := c / land.G * Terrain.STEP - land.HALF
			if Terrain.canyon() and Terrain.spur(x, z) > 0.4:
				var q := FlowField.cell_of(x, z)
				if nav.block[q] == 0: nav.extra[q] = 0.0
		if Terrain.canyon() and not _rocks.is_empty(): nav.add_hazard(CanyonSpurs.steep, 0.0, -CanyonSpurs.CLIMB)
		for c in FlowField.N * FlowField.N: var p := FlowField.cell_pos(c); nav.height[c] = land.height_at(p.x, p.y)
		nav.dirty = true
	if Game.loot: Game.loot.settle()

func _apply() -> void:
	land.paint("lava", clampf(t / (TIME - SINK), 0.0, 1.0))
	for i in _cells.size():
		var u := clampf((t - _at[i]) / SINK, 0.0, 1.0); land._h[_cells[i]] = _from[i] + _drop[i] * u * u * (3.0 - 2.0 * u)
	if not _cells.is_empty(): land._show_heights()
	for q in _props:
		if q.gone or t < q.at: continue
		var p: Dictionary = q.p; var u := clampf((t - float(q.at)) / SINK, 0.0, 1.0)
		if u >= 1.0: q.gone = true; land.scenery.drop(p); continue
		(p.mm as MultiMesh).set_instance_transform(p.i, (p.t as Transform3D).translated(Vector3.DOWN * u * u * 7.0))
	for r in _rocks:
		var u := clampf((t - float(r.at)) / SINK, 0.0, 1.0); (r.n as Node3D).position.y = float(r.y) - 5.0 * u * u
	for q in _piles:
		var n: Dictionary = q.n; n.pos.y = land.height_at(n.pos.x, n.pos.z); (n.node3d as Node3D).position.y = n.pos.y + float(q.off)
