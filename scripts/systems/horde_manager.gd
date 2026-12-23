class_name HordeManager extends Node3D
## Data-driven horde: up to MAX zombies as flat arrays, simulated on worker threads at 30 Hz
## and drawn with one MultiMesh per tier. No nodes, no physics bodies.
const MAX := 8000
const DT := 1.0 / 30.0
const HN := 64
const HCELL := 8.0
const HALF := 256.0
const CHUNK := 400
const DIE_TIME := 0.42
## Seconds from appearing in a portal (or under the ground) to standing on its own feet. Shader work, see HordeFx.
const RISE := 1.3
## Swings per second against buildings.
const ATTACK_RATE := 0.55
enum Mode { NEAREST, STRONGEST, DENSEST }
enum Src { TURRET, PLAYER, UNIT, HAZARD, BLAST, CHEAT }
## Damage flags.
const HEAD := 1
const NO_FX := 2
## Status bits, shared with zombie.gdshader.
const S_BURN := 1; const S_SLOW := 2; const S_ACID := 4; const S_ATTACK := 8
const S_PACK := 16; const S_VAR_A := 32; const S_VAR_B := 64; const S_DYING := 128
const NONE := -1

var nav := FlowField.new()
var px := PackedFloat32Array(); var py := PackedFloat32Array(); var pz := PackedFloat32Array()
var vx := PackedFloat32Array(); var vz := PackedFloat32Array()
var hp := PackedFloat32Array(); var spd := PackedFloat32Array(); var phase := PackedFloat32Array()
var flash := PackedFloat32Array(); var scl := PackedFloat32Array(); var hop := PackedFloat32Array()
var slow_t := PackedFloat32Array(); var slow_v := PackedFloat32Array(); var stun_t := PackedFloat32Array()
var burn_t := PackedFloat32Array(); var burn_v := PackedFloat32Array()
var acid_t := PackedFloat32Array(); var acid_v := PackedFloat32Array()
var die_t := PackedFloat32Array(); var fsin := PackedFloat32Array(); var fcos := PackedFloat32Array()
var tier := PackedInt32Array(); var variant := PackedInt32Array(); var pack := PackedInt32Array()
var bits := PackedInt32Array(); var live := PackedByteArray()
var cell := PackedInt32Array(); var hcell := PackedInt32Array()
var last_hit := PackedInt32Array()
## Seconds of arrival left, and who arrived since HordeFx last looked.
var rise := PackedFloat32Array()
var risers := PackedInt32Array()

## Dense id list per tier. Index in the list is the MultiMesh instance.
var lists: Array[PackedInt32Array] = []
var slot := PackedInt32Array()
var free_ids := PackedInt32Array()
## Living, not dying.
var alive_count := 0
var tier_counts := PackedInt32Array([0, 0, 0, 0, 0])
var relaxed := true
var bigs: Array[BigEnemy] = []
var sim_ms := 0.0
## Buildings under attack this tick: id -> damage dealt.
var attacked := {}
## Global speed multiplier for enraged states.
var haste := 1.0
## Damage multiplier against zombies while the Dawn Engine burns. Bosses do not feel it.
var fury := 1.0

var _head := PackedInt32Array(); var _next := PackedInt32Array(); var _count := PackedInt32Array()
var _dens := PackedFloat32Array(); var _haste := PackedFloat32Array()
var _stamp := PackedInt32Array(); var _stamp_id := 0
var _mm: Array[MultiMesh] = []; var _mats: Array[ShaderMaterial] = []; var _bufs: Array[PackedFloat32Array] = []
var _jobs := PackedInt32Array(); var _out_dead: Array = []; var _out_atk: Array = []
var _att: Array[Dictionary] = []; var _att_cell := PackedInt32Array()
var _ax := PackedFloat32Array(); var _az := PackedFloat32Array(); var _ar := PackedFloat32Array(); var _am := PackedFloat32Array()
## Height above the ground. Out of reach means out of mind: they go for the wall under you instead.
var _al := PackedFloat32Array()
var _next_att: Array[Dictionary] = []
## Zombies north of veil_z cannot be seen, aimed at or hurt: no farming the gate. North of rush_z they stampede.
## The round valley has neither.
var veil_z := Terrain.DREAD if Terrain.canyon() else -INF
var rush_z := Terrain.FRONT - 34.0 if Terrain.canyon() else -INF
const RUSH := 2.6
var _frame := 0
var _t := 0.0
var _hp_mult := 1.0
var _map_hp := 1.0 if Terrain.canyon() else RingDirector.TOUGH
## Kills by who dealt the last blow (Src). Host only, for tests and balance.
var kills_by := PackedInt64Array([0, 0, 0, 0, 0, 0])

func _enter_tree() -> void: Game.horde = self

func _ready() -> void:
	for a in [px, py, pz, vx, vz, hp, spd, phase, flash, scl, hop, slow_t, slow_v, stun_t, burn_t, burn_v, acid_t, acid_v, die_t, fsin, fcos, rise]: a.resize(MAX)
	for a in [tier, variant, pack, bits, cell, hcell, slot, last_hit, _next]: a.resize(MAX)
	live.resize(MAX)
	for a in [_head, _count, _stamp, _att_cell]: a.resize(HN * HN)
	_haste.resize(HN * HN); _dens.resize(FlowField.N * FlowField.N); _head.fill(-1)
	for i in range(MAX - 1, -1, -1): free_ids.append(i)
	if Game.terrain:
		for c in FlowField.N * FlowField.N:
			var p := FlowField.cell_pos(c); nav.height[c] = Game.terrain.height_at(p.x, p.y)
	var shader := load("res://assets/shaders/zombie.gdshader")
	for t in 5:
		lists.append(PackedInt32Array())
		var d := DB.tiers[t]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = _tier_mesh(t); mm.instance_count = MAX; mm.visible_instance_count = 0
		var mat := ShaderMaterial.new(); mat.shader = shader
		mat.set_shader_parameter("tier_color", d.color); mat.set_shader_parameter("height", d.height)
		mat.set_shader_parameter("shoulder", Vector2(d.p("shoulder", [d.radius * 0.95, d.height * 0.55])[0], d.p("shoulder", [0, d.height * 0.55])[1]))
		mat.set_shader_parameter("hip", Vector2(d.radius * 0.42, 0.1))
		mat.set_shader_parameter("stride", 6.0 + d.speed * 1.1)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-260, -20, -260), Vector3(520, 80, 520))
		add_child(mi)
		_mm.append(mm); _mats.append(mat)
		var b := PackedFloat32Array(); b.resize(MAX * 16); _bufs.append(b)
	var fx := HordeFx.new(); fx.name = "HordeFx"; fx.horde = self; add_child(fx)

func _tier_mesh(t: int) -> Mesh:
	var d := DB.tiers[t]
	if ModelLib.has_model("zombies/" + d.id): return ModelLib.mesh("zombies/" + d.id)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := CapsuleMesh.new(); cap.radius = d.radius; cap.height = d.height; cap.radial_segments = 10; cap.rings = 3
	var arr := cap.get_mesh_arrays(); var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(d.color); st.set_uv(Vector2(0.03, 0.0)); st.set_normal(arr[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(arr[Mesh.ARRAY_VERTEX][i] + Vector3.UP * d.height * 0.5)
	return st.commit()

func _exit_tree() -> void:
	nav.finish()
	if Game.horde == self: Game.horde = null

# ---------------------------------------------------------------- spawning

func set_player_count(n: int) -> void: _hp_mult = DB.coop_hp[clampi(n - 1, 0, 3)]

func capacity_left() -> int: return free_ids.size()

## Returns the new id, or NONE when the pool is full. pack_value is 1, 5, 10 or 25.
func spawn(t: int, x: float, z: float, var_kind := 0, pack_value := 1) -> int:
	if free_ids.is_empty() or (net_client and not _net_apply): return NONE
	var i := free_ids[-1]; free_ids.resize(free_ids.size() - 1)
	var d := DB.tiers[t]
	px[i] = x; pz[i] = z; vx[i] = 0.0; vz[i] = 0.0
	var c := FlowField.cell_of(x, z)
	cell[i] = c; hcell[i] = _hc(x, z); py[i] = nav.height[c]
	tier[i] = t; variant[i] = var_kind; pack[i] = pack_value
	# Packs are cheaper per head than separate bodies: that is the reward for greed.
	hp[i] = d.hp * _hp_mult * (_map_hp if t > 0 else 1.0) * pow(pack_value, 0.8)
	var v: Dictionary = DB.variants[var_kind]
	spd[i] = float(v.get("speed", d.speed)) * randf_range(0.86, 1.14)
	phase[i] = randf(); flash[i] = 0.0; hop[i] = 0.0; last_hit[i] = 0
	scl[i] = d.scale * randf_range(0.92, 1.08) * [1.0, 1.18, 1.32, 1.5][[1, 5, 10, 25].find(pack_value)]
	slow_t[i] = 0; slow_v[i] = 0; stun_t[i] = 0; burn_t[i] = 0; burn_v[i] = 0; acid_t[i] = 0; acid_v[i] = 0; die_t[i] = 0
	bits[i] = (S_PACK if pack_value > 1 else 0) | (S_VAR_A if var_kind in [1, 2, 4] else 0) | (S_VAR_B if var_kind == 3 else 0)
	var fl := sqrt(x * x + z * z) + 0.01
	fsin[i] = x / fl; fcos[i] = z / fl
	# Only at the enemy's end: hatchlings and escorts near the village are simply there.
	rise[i] = RISE if z < veil_z or (veil_z == -INF and x * x + z * z > 8100.0) else 0.0
	if rise[i] > 0.0:
		stun_t[i] = RISE
		if risers.size() < 256: risers.append(i)
	live[i] = 1
	slot[i] = lists[t].size(); lists[t].append(i)
	alive_count += 1; tier_counts[t] += 1
	if net_host: net_births.append(i)
	return i

func clear() -> void:
	for t in 5:
		for i in lists[t]: live[i] = 0; free_ids.append(i)
		lists[t].clear(); tier_counts[t] = 0; _mm[t].visible_instance_count = 0
	alive_count = 0; _head.fill(-1)
	if net_host: net_births.clear(); net_deaths.clear(); net_cleared = true

func _release(i: int) -> void:
	var t := tier[i]; var l := lists[t]; var s := slot[i]; var last := l[-1]
	l[s] = last; slot[last] = s; l.resize(l.size() - 1)
	lists[t] = l
	free_ids.append(i)

# ---------------------------------------------------------------- queries

static func _hc(x: float, z: float) -> int:
	return clampi(int((z + HALF) * 0.125), 0, HN - 1) * HN + clampi(int((x + HALF) * 0.125), 0, HN - 1)

func alive(id: int) -> bool:
	if id <= -2:
		var b := big(id)
		return b != null and not b.dead
	return id >= 0 and live[id] == 1
func big(id: int) -> BigEnemy:
	var k := -id - 2
	return bigs[k] if k >= 0 and k < bigs.size() else null
## Center mass. Check alive() first.
func pos_of(id: int) -> Vector3:
	if id <= -2: return big(id).aim_point()
	return Vector3(px[id], py[id] + DB.tiers[tier[id]].height * 0.5 * scl[id], pz[id])
func vel_of(id: int) -> Vector3:
	return Vector3(vx[id], 0, vz[id]) if id >= 0 else Vector3.ZERO

func add_big(b: BigEnemy) -> int:
	for k in bigs.size():
		if bigs[k] == null: bigs[k] = b; b.horde_id = -k - 2; return b.horde_id
	bigs.append(b); b.horde_id = -bigs.size() - 1
	return b.horde_id
func remove_big(b: BigEnemy) -> void:
	var k := bigs.find(b)
	if k >= 0: bigs[k] = null

## Best target for a turret or soldier, or NONE.
func find_target(from: Vector3, max_r: float, min_r := 0.0, mode := Mode.NEAREST) -> int:
	if relaxed: return NONE
	var best := NONE; var bd := max_r * max_r; var min2 := min_r * min_r
	for b in bigs:
		if b and not b.dead and b.global_position.z > veil_z:
			var d2 := Vector2(b.global_position.x - from.x, b.global_position.z - from.z).length() - b.radius
			if d2 <= max_r and d2 >= min_r:
				if mode == Mode.STRONGEST: return b.horde_id
				best = b.horde_id; bd = d2 * d2 + 1.0
	match mode:
		Mode.STRONGEST:
			for t in range(4, -1, -1):
				var l := lists[t]; var n := l.size()
				if n == 0: continue
				var start := randi() % n
				for k in mini(n, 48):
					var i := l[(start + k) % n]
					if live[i] == 0 or pz[i] < veil_z: continue
					var dx := px[i] - from.x; var dz := pz[i] - from.z; var d2 := dx * dx + dz * dz
					if d2 < max_r * max_r and d2 >= min2: return i
			return find_target(from, max_r, min_r, Mode.NEAREST)
		Mode.DENSEST:
			var r := int(ceilf(max_r / HCELL)); var hx := int((from.x + HALF) * 0.125); var hz := int((from.z + HALF) * 0.125)
			var bc := 0; var bcell := -1
			for z in range(maxi(0, hz - r), mini(HN - 1, hz + r) + 1):
				for x in range(maxi(0, hx - r), mini(HN - 1, hx + r) + 1):
					var n := _count[z * HN + x]
					if n <= bc: continue
					var dx := x * HCELL - HALF + 4.0 - from.x; var dz := z * HCELL - HALF + 4.0 - from.z; var d2 := dx * dx + dz * dz
					if d2 <= max_r * max_r and d2 >= min2: bc = n; bcell = z * HN + x
			if bcell >= 0:
				var i := _head[bcell]
				while i >= 0:
					if live[i] == 1: return i
					i = _next[i]
			return best
	# Nearest: grow square rings and stop once a ring cannot beat the best.
	var cx := clampi(int((from.x + HALF) * 0.125), 0, HN - 1); var cz := clampi(int((from.z + HALF) * 0.125), 0, HN - 1)
	var rings := int(ceilf(max_r / HCELL)) + 1
	for r in rings + 1:
		if best != NONE and (r - 1) * HCELL > sqrt(bd): break
		for z in range(cz - r, cz + r + 1):
			if z < 0 or z >= HN: continue
			var edge := z == cz - r or z == cz + r
			var x := cx - r
			while x <= cx + r:
				if x >= 0 and x < HN:
					var i := _head[z * HN + x]
					while i >= 0:
						if live[i] == 1:
							var dx := px[i] - from.x; var dz := pz[i] - from.z; var d2 := dx * dx + dz * dz
							if d2 < bd and d2 >= min2: bd = d2; best = i
						i = _next[i]
				x += 1 if edge or r == 0 else 2 * r
	return best

## Zombie ids within a circle (bigs excluded).
func in_radius(p: Vector3, r: float, limit := 100000) -> PackedInt32Array:
	var out := PackedInt32Array(); var r2 := r * r
	for z in range(maxi(0, int((p.z - r + HALF) * 0.125)), mini(HN - 1, int((p.z + r + HALF) * 0.125)) + 1):
		for x in range(maxi(0, int((p.x - r + HALF) * 0.125)), mini(HN - 1, int((p.x + r + HALF) * 0.125)) + 1):
			var i := _head[z * HN + x]
			while i >= 0:
				if live[i] == 1:
					var dx := px[i] - p.x; var dz := pz[i] - p.z
					if dx * dx + dz * dz <= r2:
						out.append(i)
						if out.size() >= limit: return out
				i = _next[i]
	return out

func count_in_radius(p: Vector3, r: float) -> int: return in_radius(p, r).size()

## Center of the most crowded 8m cell on the map, or Vector3.INF when empty.
func densest_point() -> Vector3:
	var b := 0; var bc := -1
	for c in HN * HN:
		if _count[c] > b: b = _count[c]; bc = c
	if bc < 0: return Vector3.INF
	return Vector3((bc % HN) * HCELL - HALF + 4.0, 0, (bc / HN) * HCELL - HALF + 4.0)

## Everything a ray passes through, nearest first: [{id, pos, dist, head, part}].
func raycast(from: Vector3, dir: Vector3, max_dist: float, max_hits := 1, thickness := 0.12) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for b in bigs:
		if b == null or b.dead or b.global_position.z <= veil_z: continue
		var bh := {}
		for p in b.parts:
			if not p.get("on", true): continue
			var c: Vector3 = (p.node as Node3D).global_position; var tt := (c - from).dot(dir)
			if tt < 0.0 or tt > max_dist: continue
			var q := from + dir * tt
			if q.distance_to(c) <= p.radius + thickness:
				var better: bool = bh.is_empty() or p.mult > bh.mult or (p.mult == bh.mult and tt < bh.dist)
				if better: bh = {"id": b.horde_id, "pos": q - dir * p.radius * 0.8, "dist": maxf(0.0, tt - p.radius), "head": p.mult > 1.5, "part": p.name, "mult": p.mult}
		if not bh.is_empty(): hits.append(bh)
	var flat := Vector2(dir.x, dir.z); var fl := flat.length()
	_stamp_id += 1
	var side := Vector2(-flat.y, flat.x).normalized() * 1.6 if fl > 0.001 else Vector2(1.6, 0)
	var steps := int(ceilf(max_dist * fl / 4.0)) + 1
	for s in steps + 1:
		var t0 := minf(s * 4.0 / maxf(fl, 0.001), max_dist)
		if max_hits == 1 and hits.size() > 0 and t0 - 10.0 > hits[0].dist: break
		var bx := from.x + dir.x * t0; var bz := from.z + dir.z * t0
		for k in 3:
			var ox := bx + side.x * (k - 1); var oz := bz + side.y * (k - 1)
			if absf(ox) >= HALF or absf(oz) >= HALF: continue
			var hc := int((oz + HALF) * 0.125) * HN + int((ox + HALF) * 0.125)
			if _stamp[hc] == _stamp_id: continue
			_stamp[hc] = _stamp_id
			var i := _head[hc]
			while i >= 0:
				if live[i] == 1:
					var d := DB.tiers[tier[i]]; var sc := scl[i]
					var rx := px[i] - from.x; var rz := pz[i] - from.z
					var ry := py[i] + hop[i] + d.height * sc * 0.5 - from.y
					# Closest approach to the vertical axis, measured in the ground plane.
					var tt := (rx * dir.x + rz * dir.z) / maxf(fl * fl, 0.0001) if fl > 0.05 else ry * dir.y
					if tt > 0.0 and tt <= max_dist:
						var ex := dir.x * tt - rx; var ez := dir.z * tt - rz; var rad := d.radius * sc + thickness
						if ex * ex + ez * ez <= rad * rad:
							var hy := from.y + dir.y * tt - py[i] - hop[i]
							if hy >= -0.1 and hy <= d.height * sc + thickness:
								var hd := maxf(0.0, tt - d.radius * sc * 0.7)
								if max_hits == 1 and hits.size() == 1:
									if hd < hits[0].dist: hits[0] = {"id": i, "pos": from + dir * hd, "dist": hd, "head": hy >= d.head_y * sc, "part": "", "mult": 1.0}
								else: hits.append({"id": i, "pos": from + dir * hd, "dist": hd, "head": hy >= d.head_y * sc, "part": "", "mult": 1.0})
				i = _next[i]
	if hits.size() > 1:
		hits.sort_custom(func(a, b): return a.dist < b.dist)
		if hits.size() > max_hits: hits.resize(max_hits)
	return hits

# ---------------------------------------------------------------- damage (host only)

## Returns true when this killed the target. armor_ignore is 0..1.
func damage(id: int, amount: float, flags := 0, src := Src.TURRET, peer := 0, armor_ignore := 0.0, part := "") -> bool:
	if not Net.is_host(): return false
	if id <= -2:
		var b := big(id)
		if b == null or (b.global_position.z <= veil_z and src != Src.CHEAT): return false
		var weak := src == Src.PLAYER and b.exposed(part); var fell := b.take_damage(amount, part, flags, src, peer)
		if peer > 0 and (src == Src.PLAYER or src == Src.BLAST) and Game.hype: Game.hype.hit(peer, amount, fell, false, weak)
		return fell
	if id < 0 or live[id] == 0 or (pz[id] < veil_z and src != Src.CHEAT): return false
	var ar := DB.tiers[tier[id]].armor
	if ar > 0.0: amount *= 1.0 - ar * (1.0 - armor_ignore) * (1.0 - (acid_v[id] if acid_t[id] > 0.0 else 0.0))
	if slow_v[id] >= 0.5 and slow_t[id] > 0.0: amount *= 1.35
	amount *= fury
	hp[id] -= amount
	# A blink, sized by how much the hit hurt. Never refreshed mid-blink, or steady fire turns a crowd solid white.
	var blink := clampf(amount / DB.tiers[tier[id]].hp * 2.5, 0.25, 0.9)
	if flash[id] <= 0.0 or blink > flash[id] + 0.3: flash[id] = blink
	if peer > 0: last_hit[id] = peer
	# With a peer, a blast is a strike this player called or a sweep they aim.
	if peer > 0 and (src == Src.PLAYER or src == Src.BLAST) and Game.hype: Game.hype.hit(peer, amount, hp[id] <= 0.0, flags & HEAD != 0)
	if hp[id] <= 0.0:
		_kill(id, src)
		return true
	return false

func damage_area(p: Vector3, r: float, amount: float, src := Src.BLAST, peer := 0, falloff := 0.5, armor_ignore := 0.0, knock := 5.0) -> int:
	var kills := 0
	for i in in_radius(p, r):
		var dx := px[i] - p.x; var dz := pz[i] - p.z; var d := sqrt(dx * dx + dz * dz) + 0.01
		if knock > 0.0: push(i, dx / d * knock, dz / d * knock)
		if damage(i, amount * (1.0 - falloff * d / r), 0, src, peer, armor_ignore): kills += 1
	for b in bigs:
		if b and not b.dead and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < r + b.radius:
			if damage(b.horde_id, amount, 0, src, peer): kills += 1
	return kills

## Flamethrowers and other sprays. half_deg is half the cone angle. Returns ids hit.
func in_cone(from: Vector3, dir: Vector3, r: float, half_deg: float) -> PackedInt32Array:
	var out := PackedInt32Array(); var f := Vector2(dir.x, dir.z).normalized(); var ca := cos(deg_to_rad(half_deg))
	for i in in_radius(from, r):
		var dx := px[i] - from.x; var dz := pz[i] - from.z; var d := sqrt(dx * dx + dz * dz)
		if d < 1.6 or (dx * f.x + dz * f.y) / d >= ca: out.append(i)
	for b in bigs:
		if b and not b.dead and b.global_position.z > veil_z:
			var to := Vector2(b.global_position.x - from.x, b.global_position.z - from.z)
			if to.length() < r + b.radius and to.normalized().dot(f) > ca * 0.8: out.append(b.horde_id)
	return out

## Lightning. Returns the points to draw, starting at the first target.
func chain(first: int, jumps: int, reach: float, amount: float, src := Src.TURRET, peer := 0) -> PackedVector3Array:
	var pts := PackedVector3Array(); var used := {}; var cur := first
	for k in jumps:
		if not alive(cur): break
		var p := pos_of(cur); pts.append(p); used[cur] = true
		damage(cur, amount, 0, src, peer, 0.5)
		var nxt := NONE; var bd := reach * reach
		for i in in_radius(p, reach, 40):
			if used.has(i): continue
			var dx := px[i] - p.x; var dz := pz[i] - p.z; var d2 := dx * dx + dz * dz
			if d2 < bd: bd = d2; nxt = i
		if nxt == NONE: break
		cur = nxt
	return pts

func push(i: int, x: float, z: float) -> void:
	if i < 0: return
	var w: float = [1.0, 0.9, 0.35, 0.25, 0.08][tier[i]]
	vx[i] = clampf(vx[i] + x * w, -14, 14); vz[i] = clampf(vz[i] + z * w, -14, 14)
func slow(id: int, factor: float, time: float) -> void:
	if id >= 0: slow_v[id] = maxf(factor, slow_v[id] if slow_t[id] > 0.0 else 0.0); slow_t[id] = maxf(slow_t[id], time)
	elif big(id): big(id).apply_slow(factor, time)
func slow_area(p: Vector3, r: float, factor: float, time: float) -> void:
	for i in in_radius(p, r): slow(i, factor, time)
	for b in bigs:
		if b and not b.dead and b.global_position.distance_to(p) < r + b.radius: b.apply_slow(factor, time)
## A bullet's weight: shoves (light ones fly, heavies rock), pops small ones off the ground and stops them for a beat.
## Call it before damage(), so the body that dies of the hit flies the same way. lift and stun are 0 for small guns.
func jolt(id: int, x: float, z: float, lift := 0.0, stun := 0.0) -> void:
	if id < 0 or live[id] == 0 or not is_finite(x + z + lift + stun): return
	push(id, x, z)
	if lift > 0.0: hop[id] = minf(maxf(hop[id], lift * float([1.0, 0.9, 0.3, 0.12, 0.0][tier[id]])), 1.5)
	if stun > 0.0: stun_t[id] = maxf(stun_t[id], stun)
func burn(id: int, dps: float, time: float) -> void:
	if id >= 0: burn_v[id] = maxf(dps, burn_v[id] if burn_t[id] > 0.0 else 0.0); burn_t[id] = maxf(burn_t[id], time)
func acid(id: int, strip: float, time: float) -> void:
	if id >= 0: acid_v[id] = strip; acid_t[id] = time
func stun_area(p: Vector3, r: float, time: float) -> void:
	for i in in_radius(p, r): stun_t[i] = maxf(stun_t[i], time)

func _kill(i: int, src: int) -> void:
	if live[i] == 0: return
	live[i] = 0; die_t[i] = DIE_TIME; bits[i] |= S_DYING
	var t := tier[i]; var p := Vector3(px[i], py[i], pz[i])
	alive_count -= 1; tier_counts[t] -= 1
	if net_host: net_deaths.append(i)
	if Net.is_host():
		GameState.add_kills(pack[i], last_hit[i]); kills_by[src] += pack[i]
		if Game.loot: Game.loot.on_kill(t, p, pack[i], variant[i], src, last_hit[i])
	if Game.fx: Game.fx.zombie_death(t, p, Vector3(vx[i], 0, vz[i]), pack[i])
	if t == 2 and Net.is_host():
		var z := DB.tiers[2]; var v := variant[i]
		if Game.build: Game.build.damage_area(p, z.p("burst_radius"), z.p("burst_damage") * sqrt(pack[i]), &"acid")
		hurt_attractors(p, z.p("burst_radius"), z.damage)
		if v == 3 and src != Src.CHEAT and Game.fx: Game.fx.explosion(p, 4.0, &"fire")

## A Sap-Bomb Carrier reached a building.
func _detonate(i: int) -> void:
	var v: Dictionary = DB.variants[3]; var p := Vector3(px[i], py[i], pz[i])
	if Game.build: Game.build.damage_area(p, v.blast_radius, v.blast_damage, &"blast")
	if Game.fx: Game.fx.explosion(p, v.blast_radius, &"fire")
	_kill(i, Src.CHEAT)

# ---------------------------------------------------------------- attractors

## Register something zombies chase and hit. Call every physics tick while it exists.
## node needs take_damage(amount: float) unless it is a pure lure (null).
func add_attractor(p: Vector3, lure_radius: float, node: Object = null, body_radius := 0.6) -> void:
	_next_att.append({"p": p, "r": lure_radius, "n": node, "b": body_radius})
## source &"hit": an aimed attack (tower bolt, boss blow) that lands on players in full. Default: metered like a crowd.
func hurt_attractors(p: Vector3, r: float, amount: float, source: StringName = &"contact") -> void:
	# Owners register every physics tick and the list turns over every second one, so most are in it twice.
	var done := {}
	for a in _att:
		if a.n and is_instance_valid(a.n) and not done.has(a.n) and a.p.distance_to(p) < r + a.b:
			done[a.n] = true
			if a.n is PlayerController or a.n is RemotePlayer: a.n.take_damage(amount, source)
			else: a.n.take_damage(amount)

func _build_attractors() -> void:
	_att = _next_att; _next_att = []
	_att_cell.fill(0)
	var n := _att.size()
	for arr in [_ax, _az, _ar, _am, _al]: arr.resize(n)
	for k in n:
		var a := _att[k]; var p: Vector3 = a.p; var r: float = a.r
		_ax[k] = p.x; _az[k] = p.z; _ar[k] = r * r; _am[k] = a.b
		_al[k] = p.y - (Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0) if a.n else 0.0
		for z in range(maxi(0, int((p.z - r + HALF) * 0.125)), mini(HN - 1, int((p.z + r + HALF) * 0.125)) + 1):
			for x in range(maxi(0, int((p.x - r + HALF) * 0.125)), mini(HN - 1, int((p.x + r + HALF) * 0.125)) + 1):
				var c := z * HN + x; var o := _att_cell[c] - 1
				if o >= 0:
					var ccx := x * HCELL - HALF + 4.0; var ccz := z * HCELL - HALF + 4.0
					if Vector2(_ax[o] - ccx, _az[o] - ccz).length_squared() <= Vector2(p.x - ccx, p.z - ccz).length_squared(): continue
				_att_cell[c] = k + 1

# ---------------------------------------------------------------- simulation

func _physics_process(_dt: float) -> void:
	_frame += 1
	if _frame & 1: tick()

func _process(_dt: float) -> void:
	var a := clampf(((_frame + 1) & 1) * 0.5 + Engine.get_physics_interpolation_fraction() * 0.5, 0.0, 1.0)
	for m in _mats: m.set_shader_parameter("alpha", a); m.set_shader_parameter("calm", 1.0 if relaxed else 0.0)

func tick() -> void:
	var t0 := Time.get_ticks_usec()
	_t += DT
	nav.poll()
	_build_attractors()
	_haste.fill(1.0)
	for i in lists[3]:
		if variant[i] == 4 and live[i] == 1:
			var h := hcell[i]
			for o: int in [0, 1, -1, HN, -HN]:
				if h + o >= 0 and h + o < HN * HN: _haste[h + o] = 1.25
	_jobs.clear()
	for t in 5:
		_bufs[t][0] = _bufs[t][0]  # Detach from the renderer's copy before threads write.
		var n := lists[t].size(); var a := 0
		while a < n: _jobs.append(t); _jobs.append(a); _jobs.append(mini(a + CHUNK, n)); a += CHUNK
	var jobs := _jobs.size() / 3
	_out_dead.resize(jobs); _out_atk.resize(jobs)
	if jobs > 0:
		var g := WorkerThreadPool.add_group_task(_sim, jobs, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g)
	for t in 5:
		_mm[t].visible_instance_count = lists[t].size()
		if lists[t].size() > 0: _mm[t].buffer = _bufs[t]
	_rebuild_grid()
	_apply_results(jobs)
	sim_ms = lerpf(sim_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)

func _rebuild_grid() -> void:
	_head.fill(-1); _count.fill(0); _dens.fill(0.0)
	for t in 5:
		var w: float = [1.0, 0.9, 2.2, 2.0, 4.0][t]
		for i in lists[t]:
			if live[i] == 0 or pz[i] < veil_z: continue
			var c := hcell[i]
			_next[i] = _head[c]; _head[c] = i; _count[c] += pack[i]; _dens[cell[i]] += w

func _apply_results(jobs: int) -> void:
	attacked.clear()
	var hits := {}
	var crowd := {}
	for j in jobs:
		var atk: PackedInt32Array = _out_atk[j]
		for k in range(0, atk.size(), 2):
			var who := atk[k + 1]; var i := atk[k]
			if live[i] == 0: continue
			if variant[i] == 3 and who > 0:
				if Net.is_host(): _detonate(i)
				continue
			var dm := DB.tiers[tier[i]].damage * sqrt(pack[i]) * DT
			if who > 0: attacked[who] = attacked.get(who, 0.0) + dm; crowd[who] = crowd.get(who, 0) + 1
			else: hits[who] = hits.get(who, 0.0) + dm
	if Net.is_host():
		if Game.build:
			for id in attacked: Game.build.damage(id, attacked[id] * _front_rank(id, crowd[id]), &"zombie")
		for k in hits:
			var n = _att[-k - 1].n
			if n and is_instance_valid(n): n.take_damage(hits[k])
	for j in jobs:
		var dead: PackedInt32Array = _out_dead[j]
		for i in dead:
			if live[i] == 1:
				if Net.is_host(): _kill(i, Src.HAZARD)
			elif die_t[i] <= 0.0: _release(i)

## Only the zombies that can reach a building hit it at full strength; those queued behind barely count.
func _front_rank(uid: int, n: int) -> float:
	var b: Building = Game.build.buildings.get(uid)
	if b == null: return 1.0
	var room := 2.0 + (b.data.size.x + b.data.size.y) * 0.6
	return ATTACK_RATE * (1.0 if n <= room else (room + (n - room) * 0.08) / n)

func _sim(j: int) -> void:
	var t := _jobs[j * 3]; var from := _jobs[j * 3 + 1]; var to := _jobs[j * 3 + 2]
	const N := FlowField.N
	var l := lists[t]; var buf := _bufs[t]
	var block := nav.block; var dirx := nav.dirx; var dirz := nav.dirz; var hz_d := nav.haz_dps; var hz_s := nav.haz_slow
	var hmap := nav.height; var border := nav.border; var leap := nav.leap; var dens := _dens
	var dead := PackedInt32Array(); var atk := PackedInt32Array()
	var agile: float = [0.20, 0.26, 0.12, 0.12, 0.10][t]
	var nohaz := relaxed; var fixing := net_client
	var n_att := _att.size(); var rush := rush_z; var canyon := Terrain.canyon()
	var wide := Terrain.HALF_W - 1.5 if canyon else 250.0; var north := Terrain.TOP + 2.0 if canyon else -250.0; var south := Terrain.BACK - 1.5 if canyon else 250.0
	var tall: float = DB.tiers[t].height + 0.6
	for k in range(from, to):
		var i := l[k]
		var o := k * 16
		if live[i] == 0:
			die_t[i] -= DT
			if die_t[i] <= 0.0: dead.append(i)
			var pr := clampf(1.0 - die_t[i] / DIE_TIME, 0.01, 0.98)
			px[i] += vx[i] * DT * 0.6; pz[i] += vz[i] * DT * 0.6
			var dsc := scl[i]; var dsn := fsin[i] * dsc; var dcs := fcos[i] * dsc
			buf[o] = dcs; buf[o + 2] = dsn; buf[o + 5] = dsc; buf[o + 8] = -dsn; buf[o + 10] = dcs
			buf[o + 3] = px[i]; buf[o + 7] = py[i] + hop[i]; buf[o + 11] = pz[i]
			buf[o + 12] = 0.0; buf[o + 13] = 0.0; buf[o + 14] = phase[i]
			buf[o + 15] = float(S_DYING | (bits[i] & 0x70)) + pr
			continue
		var x := px[i]; var z := pz[i]; var c := cell[i]
		var b := bits[i] & 0x70
		var s := spd[i] * _haste[hcell[i]] * haste
		if slow_t[i] > 0.0: slow_t[i] -= DT; s *= 1.0 - slow_v[i]; b |= S_SLOW
		if acid_t[i] > 0.0: acid_t[i] -= DT; b |= S_ACID
		var hurt := 0.0
		if burn_t[i] > 0.0: burn_t[i] -= DT; hurt = burn_v[i] * DT; b |= S_BURN
		if not nohaz:
			hurt += hz_d[c] * DT
			s *= 1.0 - hz_s[c]
		if hurt > 0.0:
			hp[i] -= hurt
			if hp[i] <= 0.0: dead.append(i)
		if z < rush and not nohaz: s *= minf(RUSH, 1.0 + (rush - z) * 0.08)
		if stun_t[i] > 0.0: stun_t[i] -= DT; s = 0.0
		var coming := rise[i]; var stage := 0.0
		if coming > 0.0: coming = maxf(0.0, coming - DT); rise[i] = coming; stage = ceilf(coming / RISE * 1000.0)
		var fx := dirx[c]; var fz := dirz[c]
		var target := 0
		if nohaz:
			# Relax Mode: shuffle back outside the border, then potter about.
			if border[c] == 1: fx = -fx; fz = -fz; s *= 0.7
			else:
				var an := phase[i] * 6.283 + sin(_t * 0.23 + phase[i] * 40.0) * 2.5
				fx = cos(an); fz = sin(an); s *= 0.18 if sin(_t * 0.4 + phase[i] * 71.0) > 0.0 else 0.0
				if canyon:
					if z < Terrain.DREAD: fx = 0.0; fz = 1.0; s = spd[i] * 0.6
				elif x * x + z * z > 50000.0: fx = -x; fz = -z; var ml := sqrt(fx * fx + fz * fz); fx /= ml; fz /= ml
		elif n_att > 0:
			var a := _att_cell[hcell[i]] - 1
			if a >= 0:
				var dx := _ax[a] - x; var dz := _az[a] - z; var d2 := dx * dx + dz * dz
				if d2 < _ar[a] and _al[a] < tall:
					var d := sqrt(d2) + 0.001
					fx = dx / d; fz = dz / d
					if d < _am[a] + 1.1: target = -(a + 1); s = 0.0
		# Crowd pressure: flow down the density gradient, and queue instead of merging.
		var gx := dens[c - 1] - dens[c + 1]; var gz := dens[c - N] - dens[c + N]
		var wob := sin(_t * 0.9 + phase[i] * 50.0) * 0.22
		var tx := (fx - fz * wob) * s + clampf(gx * 0.32, -1.8, 1.8)
		var tz := (fz + fx * wob) * s + clampf(gz * 0.32, -1.8, 1.8)
		var ux := vx[i]; var uz := vz[i]
		ux += (tx - ux) * agile; uz += (tz - uz) * agile
		var mx := ux * DT; var mz := uz * DT
		if fixing: mx += _net_ex[i] * 0.14; mz += _net_ez[i] * 0.14; _net_ex[i] *= 0.86; _net_ez[i] *= 0.86
		var nx := clampf(x + mx, -wide, wide); var nz := clampf(z + mz, north, south)
		var nc := int((nz + HALF) * 0.5) * N + int((nx + HALF) * 0.5)
		var bl := block[nc]
		if bl > 0:
			if nohaz:
				if block[c] == 0: nx = x; nz = z; nc = c; ux = -ux * 0.5; uz = -uz * 0.5
			elif variant[i] == 1 and leap[nc] == 1: hop[i] = minf(hop[i] + 0.35, 2.0)
			else:
				if block[c] == 0 or block[c] == bl: nx = x; nz = z; nc = c; ux *= 0.3; uz *= 0.3
				if target == 0: target = bl
		elif hop[i] > 0.0: hop[i] = maxf(0.0, hop[i] - 0.22)
		if target != 0: atk.append(i); atk.append(target); b |= S_ATTACK
		px[i] = nx; pz[i] = nz; vx[i] = ux; vz[i] = uz; cell[i] = nc
		hcell[i] = int((nz + HALF) * 0.125) * HN + int((nx + HALF) * 0.125)
		var y := py[i] + (hmap[nc] - py[i]) * 0.35
		py[i] = y; bits[i] = b
		var fl := flash[i]
		if fl > 0.0: fl = maxf(0.0, fl - 0.16); flash[i] = fl
		# Face travel direction, or the thing being hit.
		var hx := ux; var hz := uz
		if target != 0: hx = fx; hz = fz
		var m := sqrt(hx * hx + hz * hz)
		var sc := scl[i]; var sn := fsin[i]; var cs := fcos[i]
		if m > 0.15:
			sn += (-hx / m - sn) * 0.3; cs += (-hz / m - cs) * 0.3
			var q := 1.0 / maxf(sqrt(cs * cs + sn * sn), 0.01); cs *= q; sn *= q
			fsin[i] = sn; fcos[i] = cs
		buf[o] = cs * sc; buf[o + 2] = sn * sc; buf[o + 8] = -sn * sc; buf[o + 10] = cs * sc
		buf[o + 5] = sc
		buf[o + 3] = nx; buf[o + 7] = y + hop[i]; buf[o + 11] = nz
		buf[o + 12] = nx - x; buf[o + 13] = nz - z; buf[o + 14] = minf(phase[i], 0.999) + stage; buf[o + 15] = float(b) + minf(fl, 0.98)
	_out_dead[j] = dead; _out_atk[j] = atk

# ---------------------------------------------------------------- saving (see run_save.gd)

const SAVED: Array[String] = ["px", "py", "pz", "vx", "vz", "hp", "spd", "phase", "scl", "hop", "slow_t", "slow_v", "stun_t", "burn_t", "burn_v", "acid_t", "acid_v", "fsin", "fcos", "tier", "variant", "pack", "bits", "live", "last_hit"]

## Whole arrays: other systems remember zombies by slot, and copying them costs nothing.
func save_state() -> Dictionary: return {"max": MAX, "live": live, "by": kills_by, "f": RunSave.pick(self, SAVED)}
func save_apply(s: Dictionary) -> void:
	clear()
	RunSave.put(self, s.f); kills_by = s.by
	flash.fill(0.0); die_t.fill(0.0)
	free_ids.clear()
	for i in range(MAX - 1, -1, -1):
		if live[i] == 0: free_ids.append(i); continue
		var t := tier[i]
		cell[i] = FlowField.cell_of(px[i], pz[i]); hcell[i] = _hc(px[i], pz[i])
		slot[i] = lists[t].size(); lists[t].append(i)
		alive_count += 1; tier_counts[t] += 1
	_rebuild_grid()

# ---------------------------------------------------------------- networking
# Slots are the shared ids. The host records births and deaths here and scripts/net/horde_sync.gd
# ships them; a client replays them into the same slots and runs the same simulation, so between
# corrections both machines agree. A client never spawns or kills by itself.

## Set by HordeSync: someone is listening / this machine follows a host.
var net_host := false
var net_client := false
var net_births := PackedInt32Array()
var net_deaths := PackedInt32Array()
var net_cleared := false
## Positions travel as 12 bits per axis.
const Q := 4095.0 / 500.0
## How far a correction may be wrong before we give up blending and jump.
const SNAP := 7.0
const HIT_SLACK := 8.0
var _net_apply := false
var _net_ex := PackedFloat32Array(); var _net_ez := PackedFloat32Array()
var _hit_budget := {}

func net_begin(client: bool) -> void:
	net_client = client; net_host = not client
	net_births.clear(); net_deaths.clear(); net_cleared = false
	if client: _net_ex.resize(MAX); _net_ez.resize(MAX); _net_ex.fill(0.0); _net_ez.fill(0.0)

static func net_q(v: float) -> int: return clampi(roundi((v + 250.0) * Q), 0, 4095)
static func net_uq(v: int) -> float: return v / Q - 250.0

## 8 bytes: slot 13b, tier 3b | x 12b, z 12b | variant 3b, pack 2b | speed | phase.
func net_encode_birth(b: PackedByteArray, o: int, i: int) -> void:
	b.encode_u16(o, i | tier[i] << 13)
	b.encode_u32(o + 2, net_q(px[i]) | net_q(pz[i]) << 12 | (variant[i] | maxi(0, [1, 5, 10, 25].find(pack[i])) << 3) << 24)
	b[o + 6] = clampi(roundi((spd[i] / _base_speed(i) - 0.8) * 637.5), 0, 255)
	b[o + 7] = clampi(int(phase[i] * 256.0), 0, 255)

func _base_speed(i: int) -> float:
	return float(DB.variants[variant[i]].get("speed", DB.tiers[tier[i]].speed))

func net_apply_birth(b: PackedByteArray, o: int) -> int:
	var h := b.decode_u16(o); var i := h & 8191; var t := h >> 13; var p := b.decode_u32(o + 2); var k := p >> 24
	if i >= MAX or t > 4 or free_ids.is_empty(): return NONE
	net_drop(i)
	# The pool hands out its last entry; on a client only its length matters.
	free_ids[-1] = i
	_net_apply = true
	spawn(t, net_uq(p & 4095), net_uq(p >> 12 & 4095), mini(k & 7, DB.variants.size() - 1), [1, 5, 10, 25][k >> 3 & 3])
	_net_apply = false
	spd[i] = _base_speed(i) * (0.8 + b[o + 6] / 637.5); phase[i] = b[o + 7] / 256.0
	_net_ex[i] = 0.0; _net_ez[i] = 0.0
	return i

func _listed(i: int) -> bool:
	var l := lists[tier[i]]; var s := slot[i]
	return s < l.size() and l[s] == i

## Frees a slot at once, without a death animation. Also ends one that is still playing.
func net_drop(i: int) -> void:
	if not _listed(i): return
	if live[i] == 1: live[i] = 0; alive_count -= 1; tier_counts[tier[i]] -= 1
	_release(i)

func net_kill(i: int, peer: int) -> void:
	if i >= MAX or live[i] == 0: return
	last_hit[i] = peer
	_kill(i, Src.CHEAT)
	if variant[i] == 3 and Game.fx: Game.fx.explosion(Vector3(px[i], py[i], pz[i]), 4.0, &"fire")

## Host position for a slot: blend when close, jump when hopeless.
func net_correct(i: int, x: float, z: float, status: int) -> void:
	if i >= MAX or live[i] == 0: return
	var dx := x - px[i]; var dz := z - pz[i]; var d2 := dx * dx + dz * dz
	if d2 > SNAP * SNAP:
		px[i] = x; pz[i] = z; cell[i] = FlowField.cell_of(x, z); hcell[i] = _hc(x, z)
		_net_ex[i] = 0.0; _net_ez[i] = 0.0
	# Below the quantization step there is nothing to fix.
	elif d2 > 0.02: _net_ex[i] = dx; _net_ez[i] = dz
	else: _net_ex[i] = 0.0; _net_ez[i] = 0.0
	# Effects started by other machines: keep the tint going until the next update, which takes half a second far away.
	if status == 0: return
	if status & S_BURN:
		if burn_t[i] <= 0.0: burn_v[i] = 0.0
		burn_t[i] = maxf(burn_t[i], 0.6)
	if status & S_SLOW:
		if slow_t[i] <= 0.0: slow_v[i] = 0.4
		slow_t[i] = maxf(slow_t[i], 0.6)
	if status & S_ACID: acid_t[i] = maxf(acid_t[i], 0.6)

## Order-dependent digest of who lives in slots [from, to). Equal on both sides or something is wrong.
func net_digest(from: int, to: int) -> int:
	var h := 17
	for i in range(from, to):
		if live[i] == 1: h = (h * 31 + i * 8 + tier[i] + variant[i] * 65537 + pack[i] * 524309) & 0x7FFFFFFF
	return h

## A player's shot, asked for through Net.send_cmd. One entry in amounts per id (or a single one for all).
## flags: int, or one per id. parts: boss part per id, "" for none; may be empty.
## effect: {burn:[dps,time], slow:[factor,time], acid:[strip,time], stun:time, push:[x,z]}, all optional.
func cmd_hits(ids: PackedInt32Array, amounts: PackedFloat32Array, flags: Variant = 0, armor_ignore := 0.0, parts: Variant = [], effect: Dictionary = {}) -> void:
	var peer := Net.cmd_sender; var n := mini(ids.size(), 256)
	if n == 0 or amounts.is_empty(): return
	var lim := _hit_limits(peer)
	if lim.is_empty(): return
	var bank: Dictionary = _hit_budget.get_or_add(peer, {"dmg": lim.dps * 1.5, "t": _t})
	bank.dmg = minf(lim.dps * 1.5, bank.dmg + (_t - bank.t) * lim.dps); bank.t = _t
	armor_ignore = clampf(armor_ignore, 0.0, 1.0)
	for k in n:
		var id := ids[k]
		if not alive(id): continue
		var p := pos_of(id); var r: float = lim.range + HIT_SLACK + (big(id).radius if id <= -2 else 0.0)
		if Vector2(p.x - lim.pos.x, p.z - lim.pos.z).length_squared() > r * r: continue
		var a := amounts[k] if k < amounts.size() else amounts[-1]
		if is_nan(a) or a <= 0.0: continue
		a = minf(minf(a, lim.max_hit), bank.dmg)
		if a <= 0.0: break
		bank.dmg -= a
		if id >= 0:
			_hit_effect(id, effect, lim.dps)
			# One [x, z, lift, stun] per id, see jolt().
			var j = effect.get("jolts")
			if j is PackedFloat32Array and j.size() >= k * 4 + 4: jolt(id, clampf(j[k * 4], -16.0, 16.0), clampf(j[k * 4 + 1], -16.0, 16.0), clampf(j[k * 4 + 2], 0.0, 1.5), clampf(j[k * 4 + 3], 0.0, 1.5))
		var f: int = flags[k] if not flags is int and k < flags.size() else (flags if flags is int else 0)
		var part := String(parts[k]) if (parts is Array or parts is PackedStringArray) and k < parts.size() else ""
		GameState.stat(peer, "damage", a)
		if f & HEAD: GameState.stat(peer, "headshots")
		damage(id, a, f, Src.PLAYER, peer, armor_ignore, part)

func _hit_effect(id: int, e: Dictionary, dps: float) -> void:
	if e.is_empty(): return
	if e.has("burn"): burn(id, clampf(e.burn[0], 0.0, dps), clampf(e.burn[1], 0.0, 8.0)); last_hit[id] = Net.cmd_sender
	if e.has("slow"): slow(id, clampf(e.slow[0], 0.0, 0.8), clampf(e.slow[1], 0.0, 8.0))
	if e.has("acid"): acid(id, clampf(e.acid[0], 0.0, 0.8), clampf(e.acid[1], 0.0, 8.0))
	if e.has("stun"): stun_t[id] = maxf(stun_t[id], clampf(e.stun, 0.0, 4.0))
	if e.has("push"): push(id, clampf(e.push[0], -16.0, 16.0), clampf(e.push[1], -16.0, 16.0))

## What this player could possibly do with the guns they were just holding. Empty when they may not shoot.
func _hit_limits(peer: int) -> Dictionary:
	var who: Node3D = Game.players.get(peer)
	if who == null or who.get("downed"): return {}
	var guns: Array = who.recent_weapons() if who.has_method("recent_weapons") else [Game.player.weapons.current_id() if Game.player and Game.player.weapons else "pistol"]
	# What the host sold them, not what they say they hold.
	if peer != 1 and Game.gadgets and Game.gadgets.has_method("loadout"):
		var owned: Array = Game.gadgets.call("loadout", peer).weapons
		guns = guns.filter(func(g: String) -> bool: return g in owned)
	# Everybody can bonk with a wrench.
	var out := {"pos": who.global_position, "range": 3.0, "max_hit": 10.0, "dps": 120.0}
	for g: String in guns:
		var w: WeaponData = Game.gadgets.call("gun_of", peer, g) if Game.gadgets and Game.gadgets.has_method("gun_of") else DB.weapon(g)
		if w == null: continue
		# 1.25 damage and 1.25 rate from Cyber Hands, then room for salvos, frozen targets and lag.
		var hit := w.dmg * 1.3 * maxf(1.0, w.head) * maxf(1.0, w.p("boss_mult", 1.0))
		var targets := maxf(w.pellets * mini(int(w.p("pierce", 0)) + 1, 40), int(w.p("chain", 0)) + 1.0)
		if w.mode == "spray": targets = 40.0
		# Perks that hit more than the bullet does, or speed the gun up.
		if w.fx.has("ricochet"): targets += float(w.fx.ricochet.n)
		if w.fx.has("wake"): targets += 40.0
		if w.fx.has("ramp") or w.fx.has("frenzy"): targets *= 1.7
		if w.p("aoe", 0.0) > 0.0 or w.p("pellet_aoe", 0.0) > 0.0: targets = maxf(targets, 1.0) * 12.0
		out.max_hit = maxf(out.max_hit, hit * (w.pellets if w.pellets > 1 else 1))
		out.dps = maxf(out.dps, hit * targets * w.rate * 1.4 * (4.0 if w.p("alt", "") == "salvo" else 1.0))
		out.range = maxf(out.range, w.range)
	return out
