class_name TunnelDigger extends BigEnemy
## A mole. Walls are for others: it dives, a mound of dirt runs along the ground above it, and it comes up under a player or
## behind the walls. The ground there is painted WARN seconds before. Then it sits blinking in the daylight, wide open, with its lamp
## on. Nothing hurts it below, and it is never below for long: whatever happens, it comes up where it is.
## Hit the lamp hard enough while it winds up for the dive and it stays up here, seeing stars.
## Slower than anybody runs, but faster than on its feet: the mound does no harm, the way up does.
const DIG_SPEED := 5.0
const DIG_TIME := 8.0
const REACH := 36.0
const UP_R := 5.0
const OPEN_TIME := 5.5
const DIVE_EVERY := 10.0
const LAMP := Color("#ffe48a")
const DIRT := Color("#6a4836")

var _dive_t := 1.0
var _swat_t := 1.0
var _slam_t := 0.0
## Every other time it comes up under a player, if one is about.
var _turn := true
## Where to, and after whom. Host only.
var _goal := Vector3.ZERO
var _who: Node3D
var _mound: Node3D
var _up := 0.0
var _crumb := 0.0
var _rumble := 0.0
var _shine_on := false
## How long this machine and the host have not agreed on where it is.
var _odd := 0.0

func _init() -> void:
	kind = "burrower"; display_name = "Tunnel Digger"
	max_hp = 9000.0; height = 5.6; radius = 2.6; base_speed = 2.7; grit = 46.0
	loot = {"pay": 1.15}

func _setup() -> void:
	weak_point("Eyes", 2.0, LAMP, true, 0.0, 0.5, false)
	weak_point("Lamp", 2.5, LAMP, false, 0.0, 0.75)
	_turn = uid % 2 == 1
	_mound = ModelLib.make("boss/mound", Vector3(4, 1, 4)); _mound.name = "Mound"; _mound.visible = false; add_child(_mound)

# ---------------------------------------------------------------- what it wants

func _think(dt: float) -> void:
	if buried: _surface(); return
	_dive_t -= dt; _swat_t -= dt; _slam_t -= dt
	var near := prey(radius + 5.5)
	if _swat_t <= 0.0:
		var b := swat_target(radius + 4.0)
		if near or b: _swat_t = 2.0; do_act(&"swat", near.global_position if near else b.global_position); return
	if _dive_t <= 0.0 and _choose(): do_act(&"dive", _goal); return
	var light := sun(); var to := light.global_position if light else Vector3.ZERO
	if light == null and hall_distance() < radius + 6.5:
		if turn_to(Vector3.ZERO, dt, 1.5) < 0.3 and _slam_t <= 0.0: _slam_t = 1.5; do_act(&"bash", Vector3.ZERO)
		return
	# What it cannot walk through it goes under.
	if bump(dt, 220.0 * might, 220.0 * might): _dive_t = minf(_dive_t, 1.5); turn_to(to, dt); return
	advance(to, speed(), dt)

## A player, or the best thing behind the walls. False when there is nothing within its reach yet.
func _choose() -> bool:
	var p := prey(REACH); _who = null
	var b := _soft_target()
	if p and (_turn or b == null): _who = p; _goal = p.global_position; _turn = false; return true
	_turn = true
	if b == null: return false
	# Next to it, on its own side: the blow reaches it, and there is room to stand.
	var out := global_position - b.global_position; out.y = 0.0
	out = out.normalized() if out.length() > 0.5 else -inward()
	_goal = Terrain.hold(b.global_position + out * (maxf(b.data.size.x, b.data.size.y) * 0.5 + 1.5), 3.0)
	return true

## Nearest building that is no wall, guns before the rest.
func _soft_target() -> Building:
	if Game.build == null: return null
	var best: Building = null; var score := INF
	for b: Building in Game.build.in_radius(global_position, REACH):
		if b.dead or b.data.walkable or b.data.kind in ["wall", "gate", "siren"] or b.get_meta(&"dim", false): continue
		if b.data.kind == "dawn" and Game.bosses and Game.bosses.sun_spared(): continue
		var s := b.edge_distance(global_position) - (10.0 if b.data.kind == "turret" else 0.0)
		# What it can reach from here with its claws needs no tunnel.
		if s < 0.0 and b.data.kind != "turret": continue
		if s < score: score = s; best = b
	return best

# ---------------------------------------------------------------- below

func _open_guard() -> bool: return act == &"dive" and not buried
func _provoked() -> void: _dive_t = 0.0
func _staggered() -> void: _dive_t = 4.0

func _surface() -> void: do_act(&"emerge", global_position)

func _tick_act(dt: float) -> void:
	var was := act
	super(dt)
	if act != &"walk" or was == act or dead or not Net.is_host(): return
	match was:
		&"dive": do_act(&"dig", _goal, DIG_TIME)
		&"dig": _surface()
		&"emerge": _dive_t = DIVE_EVERY; _swat_t = 0.4; do_act(&"dazed", global_position, OPEN_TIME)

func _begin(a: StringName) -> void:
	match a:
		&"swat": blow_disc(act_to, 4.5, float(ACTS[a][1]), 600.0, 0.4)
		&"bash": blow_disc(global_position + forward() * (radius + 1.0), 4.0, float(ACTS[a][1]), 900.0, 0.4)
		&"dive": Audio.play_at(voice(), aim_point(), -4.0, 1.15)
		&"emerge":
			# Where the host says, or the paint and the mole would be a step apart.
			global_position.x = act_to.x; global_position.z = act_to.z; _net_pos = Vector3.INF; buried = true
			if not asleep: blow_disc(act_to, UP_R, float(ACTS[a][1]), 600.0, 0.5)
		&"die": buried = false

func _land(a: StringName) -> void:
	match a:
		&"dive": buried = true; _burst(0.7)
		&"emerge": buried = false; _burst(1.0); Audio.play_at(voice(), aim_point(), 2.0)

func _burst(k: float) -> void:
	Audio.play_at(&"wall_break", global_position, 2.0, 0.6)
	if Game.fx == null: return
	Game.fx.build_puff(global_position, Vector2.ONE * radius * 2.0 * k); Game.fx.shake(0.6 * k, global_position)
	for i in 14:
		var a := i * TAU / 14.0; Game.fx.puff(global_position + Vector3(cos(a), 0.3, sin(a)) * radius * 0.7, Vector3(cos(a) * 4.0, randf_range(4.0, 8.0), sin(a) * 4.0) * k, randf_range(0.35, 0.8), DIRT if i % 3 else Color("#8a6244"), 1.1, 0.0, 1.2)

## Host. Follows whoever it is after, until they are overhead.
func _tunnel(dt: float) -> void:
	if _who and is_instance_valid(_who) and _who.is_inside_tree() and not bool(_who.get(&"downed")): _goal = _who.global_position
	var to := Terrain.hold(_goal, 3.0) - global_position; to.y = 0.0
	if to.length() < 0.8: _surface(); return
	turn_to(_goal, dt, 4.0); global_position += to.normalized() * minf(to.length(), DIG_SPEED * (1.0 - 0.5 * (_slow_v if _slow_t > 0.0 else 0.0)) * dt)

func _physics_process(dt: float) -> void:
	super(dt)
	if standing(): return
	var shine := not dead and not buried and (act == &"dive" or opened())
	if shine != _shine_on: _shine_on = shine; set_weak("Lamp", shine)
	if dead or not Net.is_host() or not buried or act == &"emerge" or act == &"dive": return
	# Asleep, out of its act or loaded from a save: straight up. Nobody hides down there.
	if act == &"dig" and not asleep: _tunnel(dt)
	else: _surface()

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	if buried and src != HordeManager.Src.CHEAT: took = 0.0; return false
	return super(amount, part_name, flags, src, peer)
## Its feet are not on the ground.
func _plant(side: float) -> void: if not buried: super(side)

func net_pack() -> Array: return super() + [buried]
func net_unpack(a: Array) -> void:
	super(a)
	# Acts turn this over on every machine. Whoever came too late for the last one goes by what the host says.
	_odd = _odd + BossManager.SYNC if a.size() > 5 and bool(a[5]) != buried and act != &"emerge" else 0.0
	if _odd > 0.55: buried = a[5]; _odd = 0.0

# ---------------------------------------------------------------- how it looks

func _process(dt: float) -> void:
	super(dt)
	model.visible = not buried
	var warm := act == &"dive" and act_t > 0.9
	_up = move_toward(_up, 1.0 if buried or warm else 0.0, dt * (4.0 if buried or warm else 1.6)); _mound.visible = _up > 0.01
	if not _mound.visible: return
	var swell := 1.0 + (0.12 * ramp(act_t, 0.0, 1.5) if act == &"emerge" and buried else 0.0); var shiver := 0.05 * sin(_t * 43.0) if buried else 0.0
	_mound.scale = Vector3(swell + shiver, swell * _up * (1.0 + 0.12 * sin(_t * 17.0)), swell - shiver); _mound.position.y = -0.25 - 0.9 * (1.0 - _up)
	if not buried or Game.fx == null: return
	_crumb -= dt; _rumble -= dt
	if _crumb <= 0.0:
		_crumb = 0.07; var a := randf() * TAU
		Game.fx.puff(global_position + Vector3(cos(a), 0.4, sin(a)) * randf_range(0.5, 2.2), Vector3(cos(a), randf_range(2.0, 4.0), sin(a)), randf_range(0.2, 0.45), DIRT, 0.9)
	if _rumble <= 0.0: _rumble = 0.45; Audio.play_at(&"colossus_step", global_position, -7.0, 1.35); Game.fx.shake(0.22, global_position)

func _pose(a: StringName, u: float) -> void:
	var t := act_t; var down := -height * 1.25
	if buried: want("Root", Vector3.ZERO, Vector3(0, down, 0)); want("ArmL", Vector3(2.7, 0, -0.2)); want("ArmR", Vector3(2.7, 0, 0.2)); return
	match a:
		&"dive":
			# Spits in its hands, up on its toes, and in head first.
			var up := ramp(t, 0.0, 0.8); var go := ramp(t, 0.95, 1.35)
			want("ArmL", Vector3(2.8 * up, 0, -0.15 - 0.35 * sin(t * 11.0) * up)); want("ArmR", Vector3(2.8 * up, 0, 0.15 - 0.35 * sin(t * 11.0) * up))
			want("Body", Vector3(0.3 * up - 0.5 * go, 0, 0)); want("Head", Vector3(0.35 * up - 0.5 * go, 0, 0))
			want("Root", Vector3(-1.1 * go, 0, 0), Vector3(0, 0.5 * up * (1.0 - go) + down * go, 0))
		&"emerge":
			# Out like a cork.
			var k := 1.0 - ramp(t, 2.0, act_len); var s := t - float(ACTS[a][1])
			want("Root", Vector3.ZERO, Vector3(0, 1.8 * sin(clampf(s / 0.55, 0.0, 1.0) * PI), 0)); want("ArmL", Vector3(2.4 * k, 0, -0.9 * k)); want("ArmR", Vector3(2.4 * k, 0, 0.9 * k)); want("Head", Vector3(0.5 * k, 0, 0))
		_: super(a, u)
