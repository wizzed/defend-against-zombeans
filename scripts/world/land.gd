class_name Land
## How big the land is and how it is cut: the size a player picks, and the shape a typed seed gives it. Everything that
## asks where the cliffs, the gates or the rocks are asks here (mostly through Terrain). lay_out() runs before anything
## else of the world is built and is the same on every machine.
##
## The village yard is the same rectangle on every map, and a canyon is always as wide as the yard. A bigger one is longer:
## the hill with the portals stands further north and everything between it and the village is drawn out to match. It has
## more portals too, stacked on the fortress. A bigger round valley has its cliffs further out and more burrows.
## Seed 0 is the plain layout; a typed seed bends the cliffs, moves and drops rocks, and shuffles the burrows.
## Metres a canyon of this size is longer than the small one. All of them lie between STRETCH_FROM and STRETCH_TO.
const LONGER: Array[float] = [0.0, 64.0, 128.0]
const STRETCH_FROM := 30.0
const STRETCH_TO := 118.0
## The portals from west to east, for each size: x on the fortress, metres above its foot, scale. Three on the ground fill the
## hill from cliff to cliff; the others look out over their battlements. The middle one is always on the ground: bosses use it.
const PORTALS: Array[Array] = [
	[Vector3(-33.3, 0, 1), Vector3(0, 0, 1), Vector3(33.3, 0, 1)],
	[Vector3(-33.3, 0, 1), Vector3(-16.7, 17, 1), Vector3(0, 0, 1), Vector3(16.7, 17, 1), Vector3(33.3, 0, 1)],
	[Vector3(-37.5, 17, 0.75), Vector3(-33.3, 0, 1), Vector3(-12.5, 17, 0.75), Vector3(0, 0, 1), Vector3(12.5, 17, 0.75), Vector3(33.3, 0, 1), Vector3(37.5, 17, 0.75)]]
## Metres between the lanes that start below the portals.
const LANES: Array[float] = [28.0, 14.0, 12.0]
const VALLEY: Array[float] = [238.0, 300.0, 362.0]
const CELLS: Array[int] = [256, 320, 384]
## Bodies per second and bodies alive, against the small map.
const CROWD: Array[float] = [1.0, 1.35, 1.7]
const ALIVE: Array[float] = [1.0, 1.2, 1.35]
## In the canyon they also have further to walk, so more of them are under way.
const ALIVE_LONG: Array[float] = [1.0, 1.5, 2.0]

## Grid of two metre cells on a side, half of it in metres, and the same in eight metre cells.
static var n := 256
static var half := 256.0
static var hn := 64
## The canyon's cliffs, metres east of the middle, one entry every two metres from the north edge of the grid.
static var west := PackedFloat32Array()
static var east := PackedFloat32Array()
## 1 where the map ends, for the path solvers.
static var edge := PackedByteArray()
static var gates: Array[float] = [-28.0, 0.0, 28.0]
static var gate_step := 28.0
static var longer := 0.0
## [x, Vector4]: rock spurs, see Terrain.SPURS.
static var rocks: Array[Array] = []
static var valley := 238.0
static var _key := []

static func step() -> int: return maxi(0, GameState.SIZES.keys().find(GameState.size))
static func crowd() -> float: return CROWD[step()]
static func alive() -> float: return (ALIVE if GameState.map == &"ring" else ALIVE_LONG)[step()]
static func portals() -> Array: return PORTALS[step()]
## Everything between the village and the hill was drawn for the small canyon. north() says where a distance from there lies
## here, drawn() is the way back; both count metres north of the hall and leave the yard and the hill in one piece.
static func north(o: float) -> float:
	if o <= STRETCH_FROM: return o
	return o + longer if o >= STRETCH_TO else STRETCH_FROM + (o - STRETCH_FROM) * (1.0 + longer / (STRETCH_TO - STRETCH_FROM))
static func drawn(d: float) -> float:
	if d <= STRETCH_FROM: return d
	return d - longer if d >= STRETCH_TO + longer else STRETCH_FROM + (d - STRETCH_FROM) / (1.0 + longer / (STRETCH_TO - STRETCH_FROM))
## Relays carry the front line further where there is more to win: half of the difference, the rest is more relays.
static func push() -> float: return 1.0 + 0.5 * longer / (STRETCH_TO - STRETCH_FROM)
static func box(low: float, tall: float) -> AABB: return AABB(Vector3(-half - 4.0, low, -half - 4.0), Vector3(half * 2.0 + 8.0, tall, half * 2.0 + 8.0))

## The number that shapes the land: 0 is the plain layout. Tests count on that one unless they ask with --land.
static func shape() -> int: return 0 if GameState.plain or (Game.flag("test") and not Game.flag("land")) else maxi(0, GameState.run_seed)

static func lay_out() -> void:
	var canyon := GameState.map != &"ring"; var s := step(); var own := shape(); var key := [canyon, s, own]
	if key == _key: return
	_key = key
	n = CELLS[s]; half = float(n); hn = n / 4; valley = VALLEY[s]
	FlowField.N = n; FlowField.HALF = half; FlowField.RIM = valley + 8.0
	HordeManager.HN = hn; HordeManager.HALF = half
	var rng := RandomNumberGenerator.new(); rng.seed = hash([own, "land"])
	gates.clear(); rocks.clear()
	longer = LONGER[s] if canyon else 0.0; gate_step = LANES[s]; var many: int = PORTALS[s].size()
	for k in many: gates.append((k - (many - 1) * 0.5) * gate_step)
	Terrain.measure()
	west = _cliff(rng, s, own > 0); east = _cliff(rng, s, own > 0)
	for i in west.size(): west[i] = -west[i]
	if canyon: _set_rocks(rng, s, own > 0)
	_find_edge(canyon)

## One side's distance from the middle.
static func _cliff(rng: RandomNumberGenerator, s: int, own: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(n + 1); var bends: Array[Vector3] = []
	if own:
		for k in 3 + s * 2: bends.append(Vector3(rng.randf_range(50.0, 135.0 + longer), rng.randf_range(24.0, 36.0), rng.randf_range(-8.0, 13.0)))
	for i in n + 1:
		var z := half - i * 2.0  # Metres north of the hall.
		var w := 50.0; var free := smoothstep(34.0, 58.0, z) * (1.0 - smoothstep(122.0 + longer, 150.0 + longer, z))
		for b in bends: w += b.z * free * exp(-pow((z - b.x) / b.y, 2.0) * 2.0)
		out[i] = maxf(w, 42.0)
	return out

static func _set_rocks(rng: RandomNumberGenerator, s: int, own: bool) -> void:
	# Every 64 metres more bring the same three rows again.
	for r in Terrain.SPURS:
		for k in s + 1:
			for side: float in [-1.0, 1.0]:
				var x := side * Terrain.SPUR_X; var q := r + Vector4(k, k, k, 0) * 64.0
				if own:
					if rng.randf() < 0.28: continue
					x += rng.randf_range(-5.0, 5.0)
					var cut := rng.randf_range(0.0, 3.0); q.x += cut; q.y += cut; q.z -= rng.randf_range(0.0, 1.5); q.w *= rng.randf_range(0.8, 1.3)
				if absf(x) + 12.0 < minf(at(east, -q.x), -at(west, -q.x)): rocks.append([x, q])

static func at(side: PackedFloat32Array, z: float) -> float:
	if side.is_empty(): return 50.0
	var u := clampf((z + half) * 0.5, 0.0, n - 0.001); var i := int(u)
	return lerpf(side[i], side[i + 1], u - i)
## Metres the cliff on this side moves out for each metre north.
static func lean(side: PackedFloat32Array, z: float) -> float: return (absf(at(side, z - 2.0)) - absf(at(side, z + 2.0))) * 0.25

static func _find_edge(canyon: bool) -> void:
	edge = PackedByteArray(); edge.resize(n * n)
	for z in n:
		var wz := z * 2.0 - half + 1.0; var a := at(west, wz) if canyon else 0.0; var b := at(east, wz) if canyon else 0.0; var shut := canyon and (wz < Terrain.TOP or wz > Terrain.BACK)
		for x in n:
			var wx := x * 2.0 - half + 1.0
			if x < 1 or z < 1 or x > n - 2 or z > n - 2 or shut or (wx < a or wx > b if canyon else wx * wx + wz * wz > FlowField.RIM * FlowField.RIM): edge[z * n + x] = 1

## The round valley was drawn for a rim at 238 m. These turn a distance here into one there and back; nothing within 60 m moves.
static func stretch() -> float: return (valley - 60.0) / 178.0
static func old(r: float) -> float: return r if r <= 60.0 else 60.0 + (r - 60.0) / stretch()
static func far(r: float) -> float: return r if r <= 60.0 else 60.0 + (r - 60.0) * stretch()
