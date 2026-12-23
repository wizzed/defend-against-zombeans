class_name HordeFx extends Node3D
## What the crowd does to the world around it: portals ripple as bodies fly out, earth breaks where they dig up,
## dust rolls under a stampede, and grass stays flat where thousands of feet have been.
## Cosmetic, local, and a fixed cost however large the horde is: it samples zombies, it never visits them all.
const N := 256
const DUST := 26          ## zombies looked at per frame for dust
const STAMPS := 26        ## and for footprints
const REACH := 115.0
const RUN2 := 30.0        ## squared speed that counts as running
## Per tier: fling height out of the portal, forward flips on the way.
const TOSS: Array[Vector2] = [Vector2(4.6, 1.0), Vector2(6.0, 2.0), Vector2(3.0, 1.0), Vector2(1.6, 0.0), Vector2(0.0, 0.0)]
## Per tier: share that tumbles downhill, share of the time it does, rolls each time.
const TUMBLE: Array[Vector3] = [Vector3(0.22, 0.30, 1.0), Vector3(0.10, 0.25, 1.0), Vector3(0.75, 0.62, 2.0), Vector3.ZERO, Vector3.ZERO]
const VAR_A: Array[Color] = [Color.WHITE, Color("#22d3ee"), Color("#ff4fb8"), Color("#ffc21f"), Color.WHITE]

var horde: HordeManager
var _pool: FXPool
var _now := 1.0
var _burrow := false
var _drops: Array[Vector4] = []   # x, y, z of a landing, w = when
var _tread := PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _row := 0
var _up_t := 0.0

func _ready() -> void:
	_pool = FXPool.new().setup(FXMeshes.balls(1, 9, 6), "fx_puff", 640, 40); add_child(_pool)
	_tread.resize(N * N)
	_img = Image.create_from_data(N, N, false, Image.FORMAT_R8, _tread); _tex = ImageTexture.create_from_image(_img)
	if Game.terrain:
		for m in Game.terrain._mats: m.set_shader_parameter("tread_tex", _tex)
	_burrow = horde.veil_z == -INF
	for t in horde._mats.size():
		var m := horde._mats[t]; var d := DB.tiers[t]
		m.set_shader_parameter("pace", d.speed / 30.0); m.set_shader_parameter("toss", TOSS[t]); m.set_shader_parameter("tumble", TUMBLE[t])
		m.set_shader_parameter("var_a", VAR_A[t]); m.set_shader_parameter("leaps", 1.0 if t == 1 else 0.0)
		m.set_shader_parameter("rise_step", HordeManager.DT / HordeManager.RISE); m.set_shader_parameter("burrow", _burrow)

func _process(dt: float) -> void:
	_now += dt; _pool.tick(_now)
	var cam := get_viewport().get_camera_3d(); var eye := cam.global_position if cam else Vector3.ZERO
	_births(eye); _land(eye)
	if not horde.relaxed: _dust(eye)
	_stamp(dt)

func _births(eye: Vector3) -> void:
	var n := 0; var out := [0, 0, 0]
	for i in horde.risers:
		var p := Vector3(horde.px[i], horde.py[i], horde.pz[i])
		if not _burrow:
			out[clampi(roundi(p.x / 28.0) + 1, 0, 2)] += 1
			if _drops.size() < 60: _drops.append(Vector4(p.x, p.y, p.z, _now + HordeManager.RISE * 0.78))
		elif n < 10 and eye.distance_squared_to(p) < REACH * REACH:
			# Clods first, then a slow cloud: something is coming up.
			n += 1
			for k in 3: _puff(p + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.5), randf_range(-1.5, 1.5)), randf_range(0.14, 0.32), 1.0)
			_drops.append(Vector4(p.x, p.y, p.z, _now + HordeManager.RISE * 0.6))
	horde.risers.clear()
	if Game.dread:
		for g in 3:
			if out[g] > 0: Game.dread.splash(g, 0.35 + out[g] * 0.08)

func _land(eye: Vector3) -> void:
	for k in range(_drops.size() - 1, -1, -1):
		var d := _drops[k]
		if d.w > _now: continue
		_drops[k] = _drops[-1]; _drops.pop_back()
		var p := Vector3(d.x, d.y + 0.15, d.z)
		if eye.distance_squared_to(p) > REACH * REACH: continue
		for s: float in [-1.0, 1.0]: _puff(p, Vector3(s * randf_range(1.5, 3.0), 0.7, randf_range(-1.0, 1.0)), randf_range(0.16, 0.32), 0.7)

func _dust(eye: Vector3) -> void:
	for t in 5:
		var l := horde.lists[t]; var n := l.size()
		if n == 0: continue
		for k in mini(DUST * n / maxi(horde.alive_count, 1) + 1, n):
			var i := l[randi() % n]; var vx := horde.vx[i]; var vz := horde.vz[i]
			if horde.live[i] == 0 or horde.rise[i] > 0.0 or vx * vx + vz * vz < RUN2: continue
			var p := Vector3(horde.px[i], horde.py[i] + 0.2, horde.pz[i])
			if eye.distance_squared_to(p) > REACH * REACH: continue
			_puff(p, Vector3(-vx * 0.12 + randf_range(-0.6, 0.6), randf_range(0.5, 1.3), -vz * 0.12), randf_range(0.13, 0.30) * (1.0 + t * 0.22), 0.9)

func _puff(p: Vector3, v: Vector3, size: float, life: float) -> void:
	var burnt := Terrain.ring_of(p.x, p.z) >= 4
	_pool.emit(_now, Transform3D(Vector3(size, 0, 0), v, Vector3(0, 0, 1.8), p), (Color(0.115, 0.085, 0.095) if burnt else Color(0.34, 0.235, 0.14)) * randf_range(0.85, 1.2), life, 0.0)

## Two metres a pixel. Every footprint presses down, one row a frame grows back: about two minutes to recover.
func _stamp(dt: float) -> void:
	if horde.alive_count > 0 and not horde.relaxed:
		for t in 5:
			var l := horde.lists[t]; var n := l.size()
			if n == 0: continue
			for k in mini(STAMPS * n / horde.alive_count + 1, n):
				var c := horde.cell[l[randi() % n]]
				_tread[c] = mini(255, _tread[c] + 34 + t * 14)
	for x in range(_row * N, _row * N + N):
		if _tread[x] > 0: _tread[x] = maxi(0, _tread[x] - 9)
	_row = (_row + 1) % N
	_up_t -= dt
	if _up_t <= 0.0: _up_t = 0.25; _img.set_data(N, N, false, Image.FORMAT_R8, _tread); _tex.update(_img)
