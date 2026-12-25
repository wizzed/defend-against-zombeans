class_name HordeFx extends Node3D
## What the crowd does to the world around it: portals ripple as bodies fly out, earth breaks where they dig up,
## dust rolls under a stampede, and grass stays flat where thousands of feet have been.
## Cosmetic, local, and a fixed cost however large the horde is: it samples zombies, it never visits them all.
var N := FlowField.N
const DUST := 26          ## zombies looked at per frame for dust
const STAMPS := 26        ## and for footprints
const REACH := 115.0
const RUN2 := 24.0        ## squared speed that counts as running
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
var _signs: FXPool
var _awake := PackedByteArray()   # by zombie id: already seen awake
var _woken := false               # anybody in _awake
var _scan := 0
var _z_t := 0.0
var _row := 0
var _up_t := 0.0

func _ready() -> void:
	_pool = FXPool.new().setup(FXMeshes.balls(1, 9, 6), "fx_puff", 640, 40); add_child(_pool)
	_signs = FXPool.new().setup(FXMeshes.quad(), "fx_sign", 48, 8); add_child(_signs); _awake.resize(HordeManager.MAX)
	_tread.resize(N * N)
	_img = Image.create_from_data(N, N, false, Image.FORMAT_R8, _tread); _tex = ImageTexture.create_from_image(_img)
	if Game.terrain:
		for m in Game.terrain._mats: m.set_shader_parameter("tread_tex", _tex)
	_burrow = horde.veil_z == -INF
	var gates := PackedVector3Array(); var foot := Terrain.GATE_Z - 5.0
	for q: Vector3 in Land.portals(): gates.append(Vector3(q.x, q.y, foot - (4.0 if q.y > 0.0 else 0.0)))
	var side := (gates.size() - 1) * 0.5; gates.resize(7)
	for t in 5:
		var d := DB.tiers[t]
		for l in HordeView.LEVELS:
			# From LOW on a step in the picture is two ticks long.
			var m: ShaderMaterial = horde.view.mats[t][l]; var two := 2.0 if l >= HordeView.LOW else 1.0
			m.set_shader_parameter("pace", d.speed / 30.0); m.set_shader_parameter("ticks", two); m.set_shader_parameter("toss", TOSS[t]); m.set_shader_parameter("tumble", TUMBLE[t])
			m.set_shader_parameter("var_a", VAR_A[t]); m.set_shader_parameter("leaps", 1.0 if t == 1 else 0.0)
			m.set_shader_parameter("gate_at", gates); m.set_shader_parameter("gate_side", side); m.set_shader_parameter("gate_step", Land.gate_step)
			m.set_shader_parameter("rise_step", HordeManager.DT / HordeManager.RISE * two); m.set_shader_parameter("dig_from", -1e6 if _burrow else Terrain.DREAD)
	_dye(""); Settings.changed.connect(_dye)

## The horde wears the colours the HUD uses for it, colourblind sets included, and blinks as strongly as the player likes.
func _dye(key: String) -> void:
	if not key in ["", "colorblind", "flash"]: return
	var other := bool(Settings.get_v("colorblind"))
	for t in 5: for m: ShaderMaterial in horde.view.mats[t]: m.set_shader_parameter("tier_color", UI.tier_color(t))
	horde.view.tell(&"repaint", 1.0 if other else 0.0); horde.view.tell(&"blink", FXManager.soft())

func _process(dt: float) -> void:
	_now += dt; _pool.tick(_now); _signs.tick(_now)
	var cam := get_viewport().get_camera_3d(); var eye := cam.global_position if cam else Vector3.ZERO
	var gloom := (Game.env.mood.z * 0.8 + Game.env.mood.w) * (1.0 - 0.7 * Game.env._day) if Game.env else 0.0
	horde.view.tell(&"gloom", snappedf(gloom, 0.01))
	_wakings(eye); _snores(eye, dt)
	_births(eye); _land(eye)
	if not horde.relaxed: _dust(eye)
	_stamp(dt)

## The Siren is off and somebody walks about outside: whoever just noticed gets a flash around the edges and a "!".
## One tier per frame, and only while anybody is up at all.
func _wakings(eye: Vector3) -> void:
	if not horde.dozing():
		if _woken: _woken = false; _awake.fill(0)
		return
	_woken = true; _scan = (_scan + 1) % 5
	var l := horde.lists[_scan]; var from := randi() % maxi(1, l.size())
	for k in l.size():
		var i := l[(k + from) % l.size()]; var up := 1 if horde.bits[i] & HordeManager.S_AWAKE else 0
		if up == _awake[i]: continue
		_awake[i] = up
		if up == 0 or horde.live[i] == 0: continue
		horde.flash[i] = 0.99
		var p := Vector3(horde.px[i], horde.py[i] + DB.tiers[_scan].height * horde.scl[i] + 0.35, horde.pz[i])
		if eye.distance_squared_to(p) < REACH * REACH: _signs.emit(_now, Transform3D(Vector3(0.42, 0, 0), Vector3(horde.vx[i], 0.2, horde.vz[i]), Vector3.BACK, p), Color("ffd23f").srgb_to_linear(), 1.0, 0.0)

## A few "z" over sleepers nearby. A handful speaks for the whole field.
func _snores(eye: Vector3, dt: float) -> void:
	_z_t -= dt
	if not horde.dozing() or _z_t > 0.0 or horde.alive_count == 0: return
	_z_t = 0.12
	var t := randi() % 5; var l := horde.lists[t]
	if l.is_empty(): return
	for k in 6:
		var i := l[randi() % l.size()]; var p := Vector3(horde.px[i], horde.py[i] + DB.tiers[t].height * horde.scl[i] * 0.95, horde.pz[i])
		if horde.live[i] == 0 or horde.bits[i] & HordeManager.S_AWAKE or eye.distance_squared_to(p) > 55.0 * 55.0: continue
		_signs.emit(_now, Transform3D(Vector3(0.2, 0, 0), Vector3(0.1, 0.55, 0), Vector3.BACK, p), Color("bfd3ee").srgb_to_linear(), 2.2, 1.0); return

func _births(eye: Vector3) -> void:
	var n := 0; var out := []; out.resize(Terrain.GATES.size()); out.fill(0)
	for i in horde.risers:
		var p := Vector3(horde.px[i], horde.py[i], horde.pz[i])
		if not _burrow and p.z < Terrain.DREAD:
			out[gate_of(p.x)] += 1
			if _drops.size() < 60: _drops.append(Vector4(p.x, p.y, p.z, _now + HordeManager.RISE * 0.78))
		elif n < 10 and eye.distance_squared_to(p) < REACH * REACH:
			# Clods first, then a slow cloud: something is coming up.
			n += 1
			for k in 3: _puff(p + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.5), randf_range(-1.5, 1.5)), randf_range(0.14, 0.32), 1.0)
			_drops.append(Vector4(p.x, p.y, p.z, _now + HordeManager.RISE * 0.6))
	horde.risers.clear()
	if Game.dread:
		for g in out.size():
			if out[g] > 0: Game.dread.splash(g, 0.35 + out[g] * 0.08)

## The gate somebody at x came through.
static func gate_of(x: float) -> int: return clampi(roundi(x / Land.gate_step + (Terrain.GATES.size() - 1) * 0.5), 0, Terrain.GATES.size() - 1)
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
