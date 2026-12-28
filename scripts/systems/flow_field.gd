class_name FlowField extends RefCounted
## Shared navigation for the whole horde: one grid of 2m cells, 256x256 or more (Land).
## Distances come from an eikonal (fast marching) solve on a worker thread, so
## directions are smooth and walls simply cost "time to chew through".
static var N := 256
static var RIM := 246.0  # The round valley.
const CELL := 2.0
static var HALF := 256.0
const FAR := 1e6

## Building id occupying each cell, 0 when free. Zombies stop and attack these.
var block := PackedInt32Array()
## 1 where a Wall-Leaper may vault the blocker.
var leap := PackedByteArray()
## Right in front of a wall on the line: where it is, 1 +z, 2 -z, 4 +x, 8 -x. 0 anywhere else.
var lip := PackedByteArray()
var extra := PackedFloat32Array()
## Hazards, summed per cell: damage per second, and slow 0..0.9.
var haz_dps := PackedFloat32Array()
var haz_slow := PackedFloat32Array()
## 1 on a Tar Pit: slow ground that also sticks and burns. Steep rock is only slow.
var tar := PackedByteArray()
## What lies flat on the ground here, 0 for nothing: traps, pads, flags. Zombeans walk over it and tear at it on the way.
var floors := PackedInt32Array()
## Beside a building, walls and the Siren not counted: its uid. Whoever runs past on the way to somebody farther off stops and breaks it.
var beside := PackedInt32Array()
## 1 inside the player's Build Border.
var border := PackedByteArray()
var height := PackedFloat32Array()
var dirx := PackedFloat32Array()
var dirz := PackedFloat32Array()
var dist := PackedFloat32Array()
## key -> {cells: PackedInt32Array, offset: float}. Lower offset attracts from further away.
var sources := {}
var dirty := true
var version := 0
var solve_ms := 0.0
var _task := -1
var _res: Array = []

func _init() -> void:
	Land.lay_out()
	for a in [extra, haz_dps, haz_slow, height, dirx, dirz, dist]:
		a.resize(N * N); a.fill(0.0)
	block.resize(N * N); lip.resize(N * N); leap.resize(N * N); border.resize(N * N); tar.resize(N * N); floors.resize(N * N); beside.resize(N * N)

static func cell_of(x: float, z: float) -> int:
	return clampi(int((z + HALF) * 0.5), 1, N - 2) * N + clampi(int((x + HALF) * 0.5), 1, N - 2)
static func cell_pos(c: int) -> Vector2:
	return Vector2((c % N) * CELL - HALF + 1.0, (c / N) * CELL - HALF + 1.0)

## Cells covered by a rotated rectangle.
static func rect_cells(center: Vector3, size: Vector2, yaw: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r := size.length() * 0.5 + CELL
	var cs := cos(yaw); var sn := sin(yaw)
	var hx := size.x * 0.5 + 0.45; var hz := size.y * 0.5 + 0.45
	for cz in range(int((center.z - r + HALF) * 0.5), int((center.z + r + HALF) * 0.5) + 1):
		for cx in range(int((center.x - r + HALF) * 0.5), int((center.x + r + HALF) * 0.5) + 1):
			if cx < 1 or cz < 1 or cx > N - 2 or cz > N - 2: continue
			var dx := cx * CELL - HALF + 1.0 - center.x; var dz := cz * CELL - HALF + 1.0 - center.z
			if absf(dx * cs - dz * sn) <= hx and absf(dx * sn + dz * cs) <= hz: out.append(cz * N + cx)
	if out.is_empty(): out.append(cell_of(center.x, center.z))
	return out

func set_block(cells: PackedInt32Array, id: int, chew_cost: float, leapable := false) -> void:
	for c in cells: block[c] = id; extra[c] = chew_cost; leap[c] = 1 if leapable else 0
	dirty = true
func clear_block(cells: PackedInt32Array, id: int) -> void:
	for c in cells:
		if block[c] == id: block[c] = 0; extra[c] = 0.0; leap[c] = 0
	dirty = true
## Discourage a zone without blocking it (Hush Walls). Negative amount undoes it.
func add_cost(center: Vector3, radius: float, amount: float) -> void:
	for c in disc(center, radius): extra[c] = maxf(0.0, extra[c] + amount)
	dirty = true
func add_hazard(cells: PackedInt32Array, dps: float, slow: float) -> void:
	for c in cells: haz_dps[c] = maxf(0.0, haz_dps[c] + dps); haz_slow[c] = clampf(haz_slow[c] + slow, 0.0, 0.9)
static func disc(center: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array(); var r2 := radius * radius
	for cz in range(maxi(1, int((center.z - radius + HALF) * 0.5)), mini(N - 2, int((center.z + radius + HALF) * 0.5)) + 1):
		for cx in range(maxi(1, int((center.x - radius + HALF) * 0.5)), mini(N - 2, int((center.x + radius + HALF) * 0.5)) + 1):
			var dx := cx * CELL - HALF + 1.0 - center.x; var dz := cz * CELL - HALF + 1.0 - center.z
			if dx * dx + dz * dz <= r2: out.append(cz * N + cx)
	return out
func set_source(key: Variant, cells: PackedInt32Array, offset := 0.0) -> void:
	sources[key] = {"cells": cells, "offset": offset}; dirty = true
func remove_source(key: Variant) -> void:
	sources.erase(key); dirty = true

## Call every tick. Swaps in finished solves and starts new ones.
func poll(blocking := false) -> void:
	if _task >= 0 and (blocking or WorkerThreadPool.is_task_completed(_task)):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		dist = _res[0]; dirx = _res[1]; dirz = _res[2]; solve_ms = _res[3]
		version += 1
	if dirty and _task < 0:
		dirty = false
		var src := []
		for k in sources: src.append(sources[k])
		_task = WorkerThreadPool.add_task(_solve.bind(extra.duplicate(), src))
		if blocking: poll(true)

func finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _solve(cost: PackedFloat32Array, src: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var N := FlowField.N; var HALF := FlowField.HALF; var d := PackedFloat32Array(); d.resize(N * N); d.fill(FAR)
	var done := PackedByteArray(); done.resize(N * N); var edge := Land.edge
	for c in N * N: if edge[c] == 1: done[c] = 2
	const BUCKETS := 256
	var q: Array[PackedInt32Array] = []; q.resize(BUCKETS)
	var pending := 0; var maxb := 0
	for s in src:
		for c: int in s.cells:
			if done[c] != 2 and s.offset < d[c]:
				d[c] = s.offset
				var b := int(d[c] * 2.0); q[b % BUCKETS].append(c); pending += 1
	var cur := 0
	var nb := [1, -1, N, -N]
	while pending > 0:
		var bucket := q[cur % BUCKETS]
		if bucket.is_empty(): cur += 1; continue
		q[cur % BUCKETS] = PackedInt32Array()
		for c in bucket:
			pending -= 1
			if done[c] != 0: continue
			if d[c] * 2.0 >= cur + 1.0:
				q[int(d[c] * 2.0) % BUCKETS].append(c); pending += 1
				continue
			done[c] = 1
			for o: int in nb:
				var v := c + o
				if done[v] != 0: continue
				var a := minf(d[v - 1], d[v + 1]); var b := minf(d[v - N], d[v + N])
				var f := 1.0 + minf(cost[v], 100.0)
				var nd: float
				var df := absf(a - b)
				if df >= f: nd = minf(a, b) + f
				else: nd = (a + b + sqrt(2.0 * f * f - df * df)) * 0.5
				if nd < d[v] - 0.001:
					d[v] = nd
					q[int(nd * 2.0) % BUCKETS].append(v); pending += 1
	var gx := PackedFloat32Array(); gx.resize(N * N)
	var gz := PackedFloat32Array(); gz.resize(N * N)
	for z in range(1, N - 1):
		for x in range(1, N - 1):
			var c := z * N + x
			var dc := d[c]
			var l := d[c - 1]; var r := d[c + 1]; var u := d[c - N]; var w := d[c + N]
			var ax := 0.0; var az := 0.0
			if l < dc or r < dc: ax = (l - dc) if l < r else (dc - r)
			if u < dc or w < dc: az = (u - dc) if u < w else (dc - w)
			if dc >= FAR: ax = -(x * CELL - HALF); az = -(z * CELL - HALF)
			var m := sqrt(ax * ax + az * az)
			if m > 0.0: gx[c] = ax / m; gz[c] = az / m
	_res = [d, gx, gz, (Time.get_ticks_usec() - t0) / 1000.0]
