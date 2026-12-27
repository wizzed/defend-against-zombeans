class_name TurretRig extends RefCounted
## Everything TurretSystem remembers about one turret building.
enum Fx { BULLET, FLAME, FROST, RAIL, ARC, SHELL, LASER }
const FX := {"bullet": Fx.BULLET, "flame": Fx.FLAME, "frost": Fx.FROST, "rail": Fx.RAIL, "arc": Fx.ARC, "shell": Fx.SHELL, "laser": Fx.LASER}
const MODE := {"nearest": 0, "strongest": 1, "densest": 2}
## Turn speed in rad/s and recoil in meters, by firing mode.
const SLEW: Array[float] = [9.0, 8.0, 6.0, 5.0, 99.0, 2.6, 8.0]
const KICK: Array[float] = [0.10, 0.0, 0.12, 0.5, 0.0, 0.4, 0.0]
## Recoil by level: a bigger gun of the same kind bucks harder.
const BUCK: Array[float] = [1.0, 1.3, 1.65]
const TOL: Array[float] = [0.14, 0.35, 0.2, 0.05, 99.0, 0.12, 0.12]

var b: Building
## Walls taller than the gun, as seen from it: squared distance to the nearest one by bearing. Empty when it sees over
## all of them. A gun shoots over every wall no taller than itself, whatever the ground does.
var mask := PackedFloat32Array(); var walls_v := -1
const BINS := 96
func hides(dx: float, dz: float, d2: float) -> bool:
	return d2 > mask[int(fposmod(atan2(dx, dz), TAU) * (BINS / TAU)) % BINS]

## The building fell or was sold while the loop was running.
var gone := false
var id := ""; var level := 0
var fx := Fx.BULLET; var mode := 0
var reach := 30.0; var min_reach := 0.0
var rate := 1.0; var shot := 10.0
var armor_ignore := 0.0
var aoe := 0.0; var slow := 0.0; var slow_time := 0.0
var cone := 0.0; var burn := 0.0
var pierce := 1; var jumps := 1; var jump_reach := 6.0
var flight := 1.0; var ramp := 1.0; var ramp_time := 1.0
## Most bodies one bite or one shell of an area gun can hurt.
var cap := 1000
var slew := 9.0; var kick_len := 0.0; var tol := 0.15
## Seconds a recoil takes, and how far the barrel climbs with it.
var kick_time := 0.4; var climb := 0.0
## Size of the weapon for effects: about 0.55 for a gatling round, 1.3 for a rail slug, 1.9 for artillery.
var heft := 1.0
## Damage this gun is about to put into its target before it thinks again. See TurretSystem._due.
var claim := 0.0; var due_id := -1; var due_v := 0.0
## Lobbing guns: where the shell should land, how the crowd there walks, and what is left of it afterwards (0..1).
var spot := Vector3.ZERO; var drift := Vector3.ZERO; var keep := 1.0
## 1 + Overclock.
var boost := 1.0

var model: Node3D
var yaw_n: Node3D; var pitch_n: Node3D; var pitch_rest := Vector3.ZERO; var yaw_rest := Vector3.ZERO
var muzzles: Array[Node3D] = []; var rolls: Array[Node3D] = []
var base_yaw := 0.0
## Yaw that faces the enemy's side, where the barrel rests.
var home := 0.0
var eye := Vector3.ZERO

var yaw := 0.0; var pitch := 0.0
## Elevation when there is nothing to do. Lobbing guns rest with the barrel up.
var rest_pitch := 0.0
var shown_yaw := 99.0; var shown_pitch := 99.0
var target := -1
var acq := 0.0; var cd := 0.0; var kick := 0.0; var spin := 0.0; var heat := 0.0
## Seconds of flame left to draw.
var jet_t := 0.0; var puffs := 0
## Laser beam of the last step, repeated on the ticks in between. Width 0 is off.
var beam_far := 0.0  # How far it goes on behind its target.
var beam_w := 0.0; var beam_a := Vector3.ZERO; var beam_b := Vector3.ZERO; var beam_c := Color.WHITE
var barrel := 0; var shots := 0
## This shot is spent: pick a fresh target for the next one.
var done := false
## What the crew's level had made of the damage when it was worked out last.
var grown := 1.0
var phase := 0.0; var parity := 0; var last_tick := 0
var near := false; var cam_d := 1e9
## Seconds left aiming at a called-in strike.
var strike_t := 0.0; var strike_pos := Vector3.ZERO

static func lv(v, level_: int) -> float:
	return float(v[clampi(level_ - 1, 0, v.size() - 1)]) if v is Array else float(v)
## How far a gun sees with the boons of this run: for rings and cards. The rig itself gets it from Boons.tune().
static func reach_at(t: Dictionary, level_: int) -> float: return lv(t.range, level_) * Boons.mult(&"turret_reach")

func load_stats() -> void:
	level = b.level; id = b.data.id
	var t: Dictionary = b.data.raw.turret
	fx = FX.get(t.fx, Fx.BULLET); mode = MODE.get(t.mode, 0)
	reach = lv(t.range, level); min_reach = lv(t.get("min_range", 0.0), level)
	rate = lv(t.rate, level); shot = lv(t.dps, level) / rate
	armor_ignore = lv(t.get("armor_ignore", 0.0), level)
	aoe = lv(t.get("aoe", 0.0), level); slow = lv(t.get("slow", 0.0), level); slow_time = lv(t.get("slow_time", 0.0), level)
	cone = lv(t.get("cone", 0.0), level); burn = lv(t.get("burn", 0.0), level)
	pierce = int(lv(t.get("pierce", 1), level)); cap = int(lv(t.get("cap", 1000), level))
	jumps = int(lv(t.get("chain", 1), level)); jump_reach = lv(t.get("chain_range", 6.0), level)
	flight = lv(t.get("flight", 1.0), level)
	ramp = lv(t.get("ramp", 1.0), level); ramp_time = lv(t.get("ramp_time", 1.0), level)
	rest_pitch = 0.0 if fx != Fx.SHELL else (0.45 if id == "artillery" else 1.05)
	slew = SLEW[fx]; tol = TOL[fx]
	var buck := BUCK[clampi(level - 1, 0, 2)]
	kick_len = KICK[fx] * (0.8 if rate > 8.0 else 1.0) * buck
	kick_time = clampf(0.85 / rate, 0.09, 0.55); climb = 0.0 if fx == Fx.FLAME or fx == Fx.LASER else (0.035 if rate > 2.0 else 0.10) * buck
	heft = clampf(0.5 + 0.5 * log(maxf(shot, 5.0) / 5.0) / log(10.0), 0.5, 2.0)
	# With the crew's level. How heavy the gun looks when it fires stays.
	grown = Boons.towers(); shot *= grown; burn *= grown
	claim = maxf(shot, shot * rate * (0.5 if fx == Fx.LASER else 0.25))
	Boons.tune(self)

## Look up the moving pieces. Runs again whenever the building swaps its model.
func bind_model() -> void:
	if b.model == model and is_instance_valid(model):
		# Bound again in the middle of a recoil: the rest pose is the one we already know.
		if pitch_n: pitch_n.position = pitch_rest
		if yaw_n: yaw_n.position = yaw_rest
	model = b.model
	yaw_n = null; pitch_n = null; muzzles.clear(); rolls.clear()
	base_yaw = b.global_rotation.y
	eye = b.global_position + Vector3.UP * b.data.h * 0.75
	shown_yaw = 99.0; shown_pitch = 99.0
	if model == null: return
	yaw_n = model.find_child("Yaw", true, false); pitch_n = model.find_child("Pitch", true, false)
	for n in model.find_children("Muzzle*", "Node3D", true, false): muzzles.append(n)
	if pitch_n:
		for n in pitch_n.find_children("Roll*", "Node3D", true, false): rolls.append(n)
	# Barrels spin up with the trigger, so take them over from the generic building animation.
	if not rolls.is_empty() and "custom_anim" in b: b.set("custom_anim", true)
	if pitch_n:
		pitch_rest = pitch_n.position; eye = pitch_n.global_position
	if yaw_n: yaw_rest = yaw_n.position
	if pitch_n == null and yaw_n: eye.y = maxf(eye.y, yaw_n.global_position.y)
	var top := model.find_child("Top", true, false) as Node3D
	if top and muzzles.is_empty():
		muzzles.append(top)
		if yaw_n == null: eye = top.global_position

## Barrel k places after the one that fires next.
func muzzle_at(k: int) -> Vector3:
	return muzzle_pos() if muzzles.is_empty() else muzzles[(barrel + k) % muzzles.size()].global_position

## Notes every wall in reach that stands taller than this gun.
func look_over(walls: Array[Building]) -> void:
	mask.clear()
	var tall := b.height() + 0.05
	for w in walls:
		if w.height() <= tall: continue
		if mask.is_empty(): mask.resize(BINS); mask.fill(INF)
		# From one end of the wall to the other, as an angle.
		var arm := BuildSystem.wall_arm(w.rot); var x := w.position.x - eye.x; var z := w.position.z - eye.z
		var a := atan2(x - arm.x, z - arm.z); var turn := wrapf(atan2(x + arm.x, z + arm.z) - a, -PI, PI); var near_d := maxf(0.5, sqrt(x * x + z * z) - 0.5)
		var n := int(absf(turn) / (TAU / BINS)) + 1
		for k in n + 1:
			var i := int(fposmod(a + turn * k / n, TAU) * (BINS / TAU)) % BINS
			mask[i] = minf(mask[i], near_d * near_d)

func aim_dir() -> Vector3:
	var a := base_yaw + yaw; var c := cos(pitch)
	return Vector3(-sin(a) * c, sin(pitch), -cos(a) * c)

func muzzle_pos() -> Vector3:
	if muzzles.is_empty(): return eye + aim_dir() * minf(1.2, b.data.size.x * 0.5)
	return muzzles[barrel % muzzles.size()].global_position
