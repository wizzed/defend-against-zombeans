class_name TurretFx extends Node3D
## Shots of the automation: tracers, muzzle stars, sparks and the glow of the firing line.
## Its own small pools, so three hundred turrets can never use up the effects of the players' guns.
## Levels read at a glance: 1 thin and pale, 2 wider and orange, 3 white-gold and twice the size.
const HOT: Array[Color] = [Color(1.0, 0.86, 0.52), Color(1.0, 0.64, 0.22), Color(1.0, 0.90, 0.62)]
const FLARE: Array[Color] = [Color(1.0, 0.80, 0.42), Color(1.0, 0.58, 0.20), Color(1.0, 0.68, 0.26)]
## Line width and flash size by level.
const WIDE: Array[float] = [1.0, 1.45, 2.0]
const BRIGHT: Array[float] = [0.85, 1.15, 1.55]
## Lights that ride along the firing line, one per bearing or stretch of the front.
const GLOWS := 3
const GLOW_MAX := 2.6

var now := 1.0
var _trace: FXPool; var _flash: FXPool; var _spark: FXPool
var _eye := Vector3(0, 1e6, 0); var _look := Vector3.FORWARD
var _glow: Array[OmniLight3D] = []
var _heat := PackedFloat32Array()

func _enter_tree() -> void:
	if _trace: return
	_trace = _pool(FXMeshes.ribbon([1]), "fx_line", 512, 44, {"style": 0})
	_flash = _pool(FXMeshes.quad(), "fx_flash", 420, 44)
	_spark = _pool(FXMeshes.burst(6, 0), "fx_burst", 220, 18, {"bit_speed": 4.6, "bit_size": 0.8, "by_count": true, "bit_glow": 0.9, "gravity": 13.0})
	_heat.resize(GLOWS)
	for k in GLOWS:
		var l := OmniLight3D.new(); l.visible = false; l.shadow_enabled = false; l.omni_range = 24.0; l.omni_attenuation = 1.3
		l.light_color = Color(1.0, 0.66, 0.32); l.light_specular = 0.2; add_child(l); _glow.append(l)

func _pool(mesh: Mesh, shader: String, cap: int, budget: int, params := {}) -> FXPool:
	var p := FXPool.new(); p.setup(mesh, shader, cap, budget, params); add_child(p)
	return p

func _ready() -> void:
	if Game.terrain == null: return
	var tex: Texture2D = Game.terrain.height_texture()
	for p: FXPool in [_trace, _flash, _spark]: p.mat.set_shader_parameter("height_tex", tex)

func _process(dt: float) -> void:
	now += dt
	_trace.tick(now); _flash.tick(now); _spark.tick(now)
	var cam := get_viewport().get_camera_3d()
	if cam: _eye = cam.global_position; _look = -cam.global_basis.z
	for k in GLOWS:
		if _heat[k] <= 0.02: _heat[k] = 0.0; _glow[k].visible = false; continue
		# Flicker with the guns, but never strobe.
		_glow[k].visible = FXManager.lamps > 2
		_glow[k].light_energy = minf(_heat[k] * 0.22, GLOW_MAX) * (0.92 + 0.08 * sin(now * 9.0 + k * 2.1))  # 1.4 Hz: slower than anything that flickers.
		_heat[k] *= exp(-dt * 5.0)

## Smaller right in front of the eyes and around the crosshair: the target must stay readable.
func _calm(p: Vector3) -> float:
	var to := p - _eye; var d := to.length()
	var k := clampf((d - 1.0) / 5.0, 0.12, 1.0)
	if d < 45.0 and to.dot(_look) > d * 0.965: k *= 0.5
	return k
func _hidden(p: Vector3) -> bool: return (p - _eye).dot(_look) < -6.0

func tracer(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	var span := to - from; var d := span.length()
	if d < 0.5: return
	_trace.emit(now, Transform3D(Vector3(width * maxf(_calm(from), 0.5), 0, 0), Vector3.UP, span, from), FXManager._lin(color, 1.5), clampf(d / 260.0, 0.05, 0.16))

## A star at the barrel tip and a smaller one ahead of it.
func muzzle(p: Vector3, dir: Vector3, size: float, color: Color) -> void:
	if _hidden(p): return
	var c := FXManager._lin(color, 1.4); var s := size * _calm(p)
	_flash.emit(now, Transform3D(Vector3(0.55 * s, 0, 0), Vector3.ZERO, Vector3.BACK, p + dir * 0.12 * s), c, 0.085)
	if size > 0.9: _flash.emit(now, Transform3D(Vector3(0.34 * s, 0, 0), Vector3.ZERO, Vector3.BACK, p + dir * 0.55 * s), c, 0.07)

## Sparks that jump back at the gun. power 0..1. Kept small on purpose: zombies matter more than sparks.
func hit(p: Vector3, dir: Vector3, color: Color, power: float) -> void:
	if _hidden(p): return
	var c := FXManager._lin(color); var s := _calm(p)
	_flash.emit(now, Transform3D(Vector3((0.30 + 0.65 * power) * s, 0, 0), Vector3.ZERO, Vector3.BACK, p - dir * 0.2), c, 0.09)
	_spark.emit(now, Transform3D(Vector3((0.7 + 0.9 * power) * s, 0, 0), Vector3.UP * (1.0 + 2.0 * power) - dir * (1.0 + 2.5 * power), Vector3.BACK, p), c, 0.3 + 0.15 * power, 2.0 + 4.0 * power)

## Spent cases tumbling out of a gun next to the player.
func brass(p: Vector3, side: Vector3) -> void:
	_spark.emit(now, Transform3D(Vector3(0.55, 0, 0), side * 2.6 + Vector3.UP * 1.4, Vector3.BACK, p), Color(0.75, 0.42, 0.09), 0.6, 1.0)

## Every shot warms the light of its stretch of the line. One gun barely shows, thirty light up the yard.
func roar(p: Vector3, amount: float) -> void:
	if FXManager.lamps <= 2: return
	var out := TurretSystem.outward(p); var side := p.x * -out.z + p.z * out.x
	var k := 1
	# On a straight front this is left, middle, right; around a village it follows the bearing.
	if absf(out.z) > 0.999: k = clampi(int((side + 47.0) / 32.0), 0, GLOWS - 1)
	else: k = posmod(int(floorf((atan2(out.x, out.z) + PI) / TAU * GLOWS)), GLOWS)
	var w := amount / (_heat[k] + amount + 0.01)
	_glow[k].position = _glow[k].position.lerp(p + out * 1.5 + Vector3.UP * 1.5, w)
	_heat[k] = minf(_heat[k] + amount, 14.0)

func stats() -> Dictionary: return {"emitted": _trace.emitted + _flash.emitted + _spark.emitted, "dropped": _trace.dropped + _flash.dropped + _spark.dropped}
