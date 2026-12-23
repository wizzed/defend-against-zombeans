class_name SiegeHulk extends BigEnemy
## Armored battering ram. Picks the outpost or wall at the end of its lane, paws the ground, then charges 35 m
## in a straight line. The lane is painted on the ground: everybody has a second and a half to be somewhere else.
## Hit the eyes hard enough while it paws or runs and it trips over its own ram. One charge is for you, the next for the village.
## Whoever stands next to it gets both fists on the ground: jump over the ring.
const CHARGE_RANGE := 35.0
const CHARGE_SPEED := 15.0
## A player this near is charged. The hunters among them want one, the others only who stands outside the base.
const HUNT := 48.0
## A ring like this for whoever comes this near, not more often than this. And it runs after nobody for longer than CHASE.
const SMASH_NEAR := 12.0
const SMASH_R := 17.0
const SMASH_EVERY := 9.0
const CHASE := 12.0

var _target: Building
var _look_t := 0.0
var _rest_t := 2.0
var _run := 0.0
var _from := Vector3.ZERO
var _tick := 0.0
var _lane: GroundWarn
var _slide := 0.0
## Likes players better than walls.
var _hunt := false
var _smash_t := 3.0
var _chase_t := 0.0
## Players this charge has already hit.
var _mown := {}

func _init() -> void:
	kind = "hulk"; display_name = "Siege Hulk"
	max_hp = 8000.0; height = 6.5; radius = 2.3; base_speed = 2.9; grit = 40.0; player_grit = 90.0
	loot = {"pay": 1.0, "cor": 12, "hrt": 1}

func _setup() -> void:
	weak_point("Eyes", 2.0, Color("#ffd23f"), true, 0.0, 0.5)
	_hunt = uid % 2 == 0

## Nearest relay or wall; the Town Hall when there is nothing else.
func pick_target() -> Building:
	if Game.build == null: return null
	var best: Building = null; var bd := INF
	for k: String in ["relay", "wall", "gate"]:
		for b in Game.build.of_kind(k):
			# An outpost is worth a longer walk than a fence.
			var d := b.edge_distance(global_position) * (0.6 if k == "relay" else 1.0)
			# Down its own lane first. On the round map every way in is straight ahead.
			if Terrain.canyon(): d += _sideways(b).length() * 1.2
			if d < bd: bd = d; best = b
	return best if best else Game.build.town_hall

## From straight ahead of us to the building, across the lane.
func _sideways(b: Building) -> Vector3:
	var d := b.global_position - global_position; d.y = 0.0
	return d - inward() * d.dot(inward())
## Where to run: dead ahead, bent only as far as it takes to hit the thing at all.
func _aim_at(b: Building) -> Vector3:
	var off := _sideways(b); var half := maxf(b.data.size.x, b.data.size.y) * 0.5
	return b.global_position - off * minf(1.0, half / maxf(off.length(), 0.01))

func _think(dt: float) -> void:
	_look_t -= dt; _rest_t -= dt; _smash_t -= dt
	if _target == null or not is_instance_valid(_target) or _target.dead or _look_t <= 0.0: _look_t = 1.5; _target = pick_target()
	if act == &"charge": _charging(dt); return
	# Somebody in the open is worth more than any wall.
	var p := prey(HUNT)
	if p and _smash_t <= 0.0 and p.global_position.distance_to(global_position) < SMASH_NEAR: _smash_t = SMASH_EVERY; do_act(&"smash", p.global_position); return
	if p and _rest_t <= 0.0 and _chase_t < CHASE and (_hunt or HordeManager.exposed(p)):
		_chase_t += dt
		var at := p.global_position
		if at.distance_to(global_position) < CHARGE_RANGE and turn_to(at, dt, 1.6) < 0.12: _from = global_position; do_act(&"windup", at); return
		if at.distance_to(global_position) > 9.0 and not bump(dt, 260.0 * might, 260.0 * might): advance(at, speed(), dt); return
	var to := _aim_at(_target) if _target else Vector3.ZERO
	var gap := _target.edge_distance(global_position) if _target else hall_distance()
	if gap < CHARGE_RANGE and gap > 7.0 and _rest_t <= 0.0 and turn_to(to, 0.0) < 0.12:
		_from = global_position; do_act(&"windup", to); return
	if gap < radius + 1.2:
		if turn_to(to, dt, 1.5) < 0.4 and _rest_t <= 0.0: _rest_t = 1.0; do_act(&"bash", to)
		return
	if bump(dt, 260.0 * might, 260.0 * might): turn_to(to, dt); return
	advance(to, speed(), dt)

func _begin(a: StringName) -> void:
	match a:
		&"windup": Audio.play_at(&"miniboss_roar", aim_point())
		&"smash": blow_ring(global_position, SMASH_R, 1.0, float(ACTS[a][1]), 260.0, 0.35)
		&"charge": _hunt = not _hunt; _chase_t = 0.0; _run = 0.0; _from = global_position; _mown.clear(); struck = true
		&"bash": blow_disc(global_position + forward() * (radius + 1.0), 3.6, float(ACTS[a][1]), 1000.0, 0.4); _chase_t = 0.0
		&"die": Audio.play_at(&"miniboss_roar", aim_point(), 4.0, 0.7)
	if a == &"windup":
		_unlane(); _lane = GroundWarn.lane(get_parent(), global_position + forward() * radius, global_position + forward() * (CHARGE_RANGE + radius), radius + 0.4)
	elif a != &"charge": _unlane()
	if a == &"windup" and Game.fx: Game.fx.build_puff(global_position - forward() * 2.0, Vector2(4, 4))

func _unlane() -> void:
	if _lane and is_instance_valid(_lane): _lane.queue_free()
	_lane = null
func _exit_tree() -> void: _unlane()
func _open_guard() -> bool: return act == &"windup" or act == &"charge"

func _process(dt: float) -> void:
	super(dt)
	if _lane and is_instance_valid(_lane):
		_lane.set_fill(1.0 if act == &"charge" else clampf(act_t / float(ACTS[&"windup"][0]), 0.0, 1.0)); _lane.set_power(1.0 if act == &"windup" else maxf(0.0, 0.7 - act_t * 0.3))
		if act == &"walk": _unlane()

## The last charge: it goes down on its face at a run and ploughs a furrow through its own friends.
func _physics_process(dt: float) -> void:
	super(dt)
	if not dead or act_t < 1.3 or act_t > 3.4: return
	_slide = 11.0 * pow(1.0 - (act_t - 1.3) / 2.1, 1.5)
	var to := Terrain.hold(global_position + forward() * _slide * dt, 4.0)
	if Game.terrain: to.y = Game.terrain.height_at(to.x, to.z)
	global_position = to; _tick -= dt
	if _tick > 0.0: return
	_tick = 0.09
	if Game.fx: Game.fx.puff(to + Vector3(randf_range(-2, 2), 0.5, randf_range(-1, 1)), Vector3(randf_range(-2, 2), 2.0, 0) - forward() * 2.0, randf_range(0.5, 1.0), Color("#8a6a48"), 1.1)
	if Game.horde:
		for i in Game.horde.in_radius(to + forward() * radius, 3.4, 40):
			var s := signf((Vector3(Game.horde.px[i], 0, Game.horde.pz[i]) - to).dot(global_basis.x))
			Game.horde.jolt(i, global_basis.x.x * s * 9.0 + forward().x * 4.0, global_basis.x.z * s * 9.0 + forward().z * 4.0, 1.1, 0.8)

func _tick_act(dt: float) -> void:
	var was := act
	super(dt)
	if was == &"windup" and act == &"walk" and Net.is_host() and not dead: do_act(&"charge", act_to)

func _charging(dt: float) -> void:
	var step := CHARGE_SPEED * (1.0 - 0.6 * (_slow_v if _slow_t > 0.0 else 0.0)) * dt
	global_position += forward() * step; _run += step; _tick -= dt
	if Game.horde and _tick <= 0.0:
		_tick = 0.12
		maul(global_position + forward() * 1.5 + Vector3.UP, radius + 0.4, 0.5, _mown)
		if Game.fx: Game.fx.build_puff(global_position, Vector2(3, 3))
	if Game.build:
		var nose := global_position + forward() * radius * 0.7
		for b: Building in Game.build.in_radius(nose, radius + 6.0):
			if b.dead or b.data.walkable or b.data.kind == "siren" or b.edge_distance(nose) > radius * 0.6: continue
			wreck(b, 1800.0 * might, true)
			# Smashes straight through weak walls; anything that holds stops it cold.
			if not b.dead: _stop(); return
	if _run > CHARGE_RANGE or not Terrain.inside(global_position.x, global_position.z, 4.0): _stop()

func _staggered() -> void: _rest_t = 3.0
func _provoked() -> void: _rest_t = 0.0

func _stop() -> void:
	_rest_t = 2.0
	do_act(&"dazed", global_position + forward() * radius)

func _land(a: StringName) -> void:
	var front := global_position + forward() * (radius + 1.0)
	match a:
		&"dazed": strike(front, 4.5, 700.0, 0.0)
		&"die":
			strike(front, 5.0, 0.0, 0.0)
			# The boiler was never going to survive that.
			var boiler := global_position - forward() * 1.5 + Vector3.UP * 3.0
			if Game.fx:
				Game.fx.explosion(boiler, 6.0, &"fire"); Game.fx.shake(0.9, global_position); Game.fx.text(boiler + Vector3.UP * 3.0, "DERAILED", Color("#ffc93c"))
				for k in 7: Game.fx.puff(boiler, Vector3(randf_range(-2, 2), 4.0 + k, randf_range(-2, 2)), 0.9, Color("#d8d0c8"), 1.8)
