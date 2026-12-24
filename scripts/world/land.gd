class_name Land
## How big the land is and how it is cut: the size a player picks, and the shape a typed seed gives it. Everything that
## asks where the cliffs, the gates or the rocks are asks here (mostly through Terrain). lay_out() runs before anything
## else of the world is built and is the same on every machine.
##
## The village yard is the same rectangle on every map. North of it a bigger canyon opens up towards more gates, so the
## front line gets longer the further it is pushed. A bigger round valley has its cliffs further out and more burrows.
## Seed 0 is the plain layout; a typed seed bends the cliffs, moves and drops rocks, and shuffles the burrows.
const GATE_STEP := 28.0
## Half the hill per gate: three gates fill the small one from cliff to cliff.
const PER_GATE := 50.0 / 3.0
const GATE_COUNT: Array[int] = [3, 5, 7]
const VALLEY: Array[float] = [238.0, 300.0, 362.0]
const CELLS: Array[int] = [256, 320, 384]
## Bodies per second and bodies alive, against the small map.
const CROWD: Array[float] = [1.0, 1.35, 1.7]
const ALIVE: Array[float] = [1.0, 1.2, 1.35]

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
## [x, Vector4]: rock spurs, see Terrain.SPURS.
static var rocks: Array[Array] = []
static var valley := 238.0
static var _key := []

static func step() -> int: return maxi(0, GameState.SIZES.keys().find(GameState.size))
static func crowd() -> float: return CROWD[step()]
static func alive() -> float: return ALIVE[step()]
static func box(low: float, tall: float) -> AABB: return AABB(Vector3(-half - 4.0, low, -half - 4.0), Vector3(half * 2.0 + 8.0, tall, half * 2.0 + 8.0))

## The number that shapes the land: 0 is the plain layout. Tests count on that one unless they ask with --land.
static func shape() -> int: return 0 if GameState.plain or (Game.flag("test") and not Game.flag("land")) else maxi(0, GameState.run_seed)

static func lay_out() -> void:
	var canyon := GameState.map != &"ring"; var s := step(); var own := shape(); var key := [canyon, s, own]
	if key == _key: return
	_key = key
	n = 256 if canyon else CELLS[s]; half = float(n); hn = n / 4; valley = VALLEY[s]
	FlowField.N = n; FlowField.HALF = half; FlowField.RIM = valley + 8.0
	HordeManager.HN = hn; HordeManager.HALF = half
	var rng := RandomNumberGenerator.new(); rng.seed = hash([own, "land"])
	gates.clear(); rocks.clear()
	for k in GATE_COUNT[s]: gates.append((k - (GATE_COUNT[s] - 1) * 0.5) * GATE_STEP)
	var far := GATE_COUNT[s] * PER_GATE
	west = _cliff(rng, far, own > 0); east = _cliff(rng, far, own > 0)
	for i in west.size(): west[i] = -west[i]
	Terrain.HALF_W = far
	if canyon: _set_rocks(rng, s, own > 0)
	_find_edge(canyon)

## One side's distance from the middle.
static func _cliff(rng: RandomNumberGenerator, far: float, own: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(n + 1); var bends: Array[Vector3] = []
	if own:
		for k in 3: bends.append(Vector3(rng.randf_range(50.0, 135.0), rng.randf_range(24.0, 36.0), rng.randf_range(-8.0, 13.0)))
	for i in n + 1:
		var z := half - i * 2.0  # Metres north of the hall.
		var w := lerpf(50.0, far, smoothstep(34.0, 150.0, z)); var free := smoothstep(34.0, 58.0, z) * (1.0 - smoothstep(122.0, 150.0, z))
		for b in bends: w += b.z * free * exp(-pow((z - b.x) / b.y, 2.0) * 2.0)
		out[i] = maxf(w, 42.0)
	return out

static func _set_rocks(rng: RandomNumberGenerator, s: int, own: bool) -> void:
	for r in Terrain.SPURS:
		for k in s + 1:
			for side: float in [-1.0, 1.0]:
				var x := side * (Terrain.SPUR_X + k * GATE_STEP); var q := r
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
