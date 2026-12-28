class_name Building extends Node3D
## One placed structure. A passive record: BuildSystem owns the rules and BuildVisuals animates
## it from one central loop, so a base of hundreds costs no per-node processing.
## Holding a reference across frames? Check is_instance_valid(b) and not b.dead.
var uid := 0
var data: BuildingData
var level := 1
var hp := 100.0
var rot := 0
var owner_peer := 1
## Coins paid at placement; -1 means the list price.
var paid_usd := -1
## GameState.run_time when placed.
var placed_at := 0.0
var cells := PackedInt32Array()
## A wall on the line between two squares: the cells in front of it. Empty for everything else.
var lip := PackedInt32Array()
var model: Node3D

var dead := false
## Relays only: false when the chain of bubbles back to the Town Hall is broken.
var connected := true
## Machines only: false while no relay reaches it, see BuildSystem.powered_at(). A dark building stands there and does nothing.
var powered := true
var last_hurt := -100.0
## Fire rate bonus from Overclock Beacons, 0 when none. Kept fresh by BuildSystem.
var rate_bonus := 0.0
## Aegis generators covering this building.
var shields: Array[Building] = []
## Aegis only.
var shield_hp := 0.0
var shield_down := false
var dome: MeshInstance3D
## Set this to take over a model's Spin/Roll/Glow nodes yourself.
var custom_anim := false

var body: StaticBody3D
var meshes: Array[MeshInstance3D] = []
var spins: Array[Node3D] = []
var rolls: Array[Node3D] = []
var glows: Array[MeshInstance3D] = []
## Cloth that sways about Y (rally flag).
var flags: Array[Node3D] = []
var doors: Array[Node3D] = []
var door_y := PackedFloat32Array()
var open := 0.0
var open_want := 0.0
var flash := 0.0
var shake := 0.0
var spin_rate := 0.0
var tween: Tween

func max_hp() -> float: return data.max_hp(level) * Boons.wall_hp(data)
func ratio() -> float: return clampf(hp / max_hp(), 0.0, 1.0)
func yaw() -> float: return rot * PI * 0.25
func height() -> float:
	# The Siren tower grows from 9 to 27 m over its six levels.
	if data.kind == "siren": return 9.0 + 3.6 * (level - 1)
	return float(data.lv("heights", level, data.h))
## Middle of the structure: aim, heal beams and floating text go here.
func center() -> Vector3: return global_position + Vector3.UP * height() * 0.5
## Named node in the current model (Yaw, Muzzle, Top...), or null. Do not cache across upgrades.
func part(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D if model else null
func top() -> Vector3:
	var t := part("Top")
	return t.global_position if t and t.is_inside_tree() else global_position + Vector3.UP * height()
## Time to chew through, as seen by the flow field.
func chew() -> float: return minf(6.0 + max_hp() / 150.0, 60.0)
func leapable() -> bool: return level <= int(data.p("leapable", 0))
func blocks() -> bool: return not data.walkable
## Everything paid so far, upgrades included.
func invested() -> Dictionary:
	var out := {}
	for k in data.cost: out[k] = int(data.cost[k])
	if paid_usd >= 0: out["usd"] = paid_usd
	for l in range(1, level):
		var up := data.upgrade_cost(l)
		for k in up: out[k] = int(out.get(k, 0)) + int(up[k])
	return out
## Ground distance from a point to the footprint, 0 inside.
func edge_distance(p: Vector3) -> float:
	var dx := p.x - position.x; var dz := p.z - position.z
	var cs := cos(rot * PI * 0.25); var sn := sin(rot * PI * 0.25)
	var x := maxf(0.0, absf(dx * cs - dz * sn) - data.size.x * 0.5)
	var z := maxf(0.0, absf(dx * sn + dz * cs) - data.size.y * 0.5)
	return sqrt(x * x + z * z)
