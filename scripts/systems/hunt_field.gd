class_name HuntField extends RefCounted
## The way to the nearest player, for everybody who hunts one: around walls and through gaps, and through a wall only
## when there is no reasonable way around. Same solver as FlowField, but only a patch around each player,
## so it can be done again twice a second.
const N := FlowField.N
## Meters around a player that get an answer, and the longest way worth walking (cells).
const REACH := 92.0
const LONGEST := 170.0
## At most this often.
const EVERY := 0.5
## A wall costs hunters this much more than marchers: they would rather walk than chew.
const CHEW := 3.0
const FAR := FlowField.FAR

var dirx := PackedFloat32Array(); var dirz := PackedFloat32Array(); var dist := PackedFloat32Array()
var solve_ms := 0.0
var solves := 0
var _task := -1
var _res: Array = []
var _wait := 0.0
var _was := PackedInt32Array()
var _was_nav := -1
static var _land := PackedByteArray()
static var _land_map := ""

func _init() -> void:
	dirx.resize(N * N); dirz.resize(N * N); dist.resize(N * N); dist.fill(FAR)

## Call every horde tick with the cells the hunted stand on.
func poll(nav: FlowField, at: PackedInt32Array, dt: float, blocking := false) -> void:
	_wait -= dt
	if _task >= 0 and (blocking or WorkerThreadPool.is_task_completed(_task)): _take()
	if _task >= 0 or at.is_empty() or (_wait > 0.0 and not blocking): return
	if at == _was and nav.version == _was_nav and not blocking: return
	_was = at.duplicate(); _was_nav = nav.version; _wait = EVERY
	_task = WorkerThreadPool.add_task(_solve.bind(nav.extra.duplicate(), nav.block.duplicate(), _was))
	if blocking: _take()

func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	dist = _res[0]; dirx = _res[1]; dirz = _res[2]; solve_ms = _res[3]; solves += 1

func finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

## 1 where the map ends.
static func _edge() -> PackedByteArray:
	var map := "canyon" if Terrain.canyon() else "ring"
	if _land_map == map: return _land
	var out := PackedByteArray(); out.resize(N * N)
	for z in N:
		for x in N:
			var wx := x * 2.0 - 255.0; var wz := z * 2.0 - 255.0
			if x < 1 or z < 1 or x > N - 2 or z > N - 2 or (absf(wx) > Terrain.HALF_W or wz < Terrain.TOP or wz > Terrain.BACK if map == "canyon" else wx * wx + wz * wz > FlowField.RIM * FlowField.RIM): out[z * N + x] = 1
	_land = out; _land_map = map
	return out

func _solve(cost: PackedFloat32Array, block: PackedInt32Array, src: PackedInt32Array) -> void:
	var t0 := Time.get_ticks_usec()
	var edge := _edge()
	var d := PackedFloat32Array(); d.resize(N * N); d.fill(FAR)
	var done := PackedByteArray(); done.resize(N * N); done.fill(2)
	const R := int(REACH * 0.5)
	for s in src:
		var sx := s % N; @warning_ignore("integer_division")
		var sz := s / N
		for z in range(maxi(1, sz - R), mini(N - 2, sz + R) + 1):
			var w := int(sqrt(float(R * R - (z - sz) * (z - sz))))
			for c in range(z * N + maxi(1, sx - w), z * N + mini(N - 2, sx + w) + 1):
				if edge[c] == 0: done[c] = 0
	const BUCKETS := 256
	var q: Array[PackedInt32Array] = []; q.resize(BUCKETS)
	var pending := 0; var cur := 0; var order := PackedInt32Array()
	for s in src:
		if done[s] == 0: d[s] = 0.0; q[0].append(s); pending += 1
	var nb := [1, -1, N, -N]
	while pending > 0 and cur < LONGEST * 2.0:
		var bucket := q[cur % BUCKETS]
		if bucket.is_empty(): cur += 1; continue
		q[cur % BUCKETS] = PackedInt32Array()
		for c in bucket:
			pending -= 1
			if done[c] != 0: continue
			if d[c] * 2.0 >= cur + 1.0:
				q[int(d[c] * 2.0) % BUCKETS].append(c); pending += 1
				continue
			done[c] = 1; order.append(c)
			for o: int in nb:
				var v := c + o
				if done[v] != 0: continue
				var a := minf(d[v - 1], d[v + 1]); var b := minf(d[v - N], d[v + N])
				var f := 1.0 + minf(cost[v] * (CHEW if block[v] > 0 else 1.0), 100.0)
				var nd: float; var df := absf(a - b)
				if df >= f: nd = minf(a, b) + f
				else: nd = (a + b + sqrt(2.0 * f * f - df * df)) * 0.5
				if nd < d[v] - 0.001:
					d[v] = nd
					q[int(nd * 2.0) % BUCKETS].append(v); pending += 1
	var gx := PackedFloat32Array(); gx.resize(N * N)
	var gz := PackedFloat32Array(); gz.resize(N * N)
	for c in order:
		var dc := d[c]; var l := d[c - 1]; var r := d[c + 1]; var u := d[c - N]; var w := d[c + N]
		var ax := 0.0; var az := 0.0
		if l < dc or r < dc: ax = (l - dc) if l < r else (dc - r)
		if u < dc or w < dc: az = (u - dc) if u < w else (dc - w)
		var m := sqrt(ax * ax + az * az)
		if m > 0.0: gx[c] = ax / m; gz[c] = az / m
	_res = [d, gx, gz, (Time.get_ticks_usec() - t0) / 1000.0]
