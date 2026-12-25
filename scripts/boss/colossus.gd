class_name Colossus extends BigEnemy
## The last thing between the village and one million. 32 m tall, slower than any zombie at every moment, and it takes a punch.
## First half: glowing knees, and once both are gone its ribs break open over the Heart. Second half: enraged, Eyes and Crown.
##
## What it does to people is painted on the ground before it falls. Red: get out. Gold: jump over what comes. One attack at a
## time, but enraged most of them come twice, the second where the first sent you, and always with time to get there.
##
## How it is beaten: the hide is thick, so guns and base alone take their time. A knee broken, a heart stopped or a blow
## interrupted (every windup bares the Crown) brings it down for some seconds, and then everything hurts it OPEN times as
## much. What it wants: the Dawn Engine, then the village, and on the way whoever stands up to it.
const REACH := 14.5
## From half of its health on it is enraged.
const RAGE_AT := 0.5
## Seconds to breathe between two attacks on somebody, by phase.
const GAP: Array[float] = [0.0, 3.0, 1.7]
## How near and how far away from it you meet which of them. One already seen in the last two comes only if nothing else fits.
const MOVES := {&"swat": Vector2(0, 17), &"sweep": Vector2(0, 18), &"slam": Vector2(5, 20), &"shock": Vector2(0, 42), &"crack": Vector2(8, 52), &"barrage": Vector2(18, 120), &"hurl": Vector2(45, 120)}
const SWAT_R := 5.0
const SLAM_R := 7.0
const SWEEP_R := 19.0
const SWEEP_HALF := 0.65
## Cracks run out from its foot this far apart, this wide to either side.
const CRACK_STEP := 0.52
const CRACK_HALF := 1.6
const CRACK_FAR := 54.0
## Boulders on a honeycomb. In the middle between three of them stands whoever has seen it, and enraged that is where the next go.
const RAIN_STEP := 11.0
const RAIN_R := 4.0
const RAIN_AIR := 1.6
## Seconds from the first blow of an attack to the second, enraged.
const AGAIN := 1.3
## The enraged ones that need longer for it.
const LONG := {&"sweep": 5.0}
## Nobody there to dodge: seconds between ground shocks once it is enraged.
const SHOCK_EVERY := 11.0
const SHOCK_REACH := 42.0
## Seconds between boulders at the village by phase, how far they fly and for how long.
const HURL_EVERY: Array[float] = [0.0, 11.0, 7.5]
const HURL_REACH := 120.0
const HURL_AIR := 1.5
const HURL_R := 5.5
## Every so often three boulders in a row go for the Dawn Engine, if it burns this near. They put it out, unless somebody
## stops one of them with a shot at the Crown.
const VOLLEY_EVERY := 60.0
const VOLLEY_REACH := 80.0
## Between the roars that call the next wave.
const ROAR_EVERY := 28.0
## From this near to the first building on it wades.
const WADE := 25.0
const WADING := 0.65
## The windups that bare its Crown.
const TELLS: Array[StringName] = [&"swat", &"slam", &"shock", &"hurl", &"sweep", &"crack", &"barrage"]
## A knee is worth this share of its health, on top of the seconds on the ground. So is a heart that stops.
const LUMP := 0.04
const KNEE := 0.06
const HEART := 0.12
const HP := 600000.0
## Players who shoot its hide need about this many seconds together, however good their guns; on what glows it is a quarter
## or less. The base needs BASE_GRIT. Both add up. Short runs have smaller villages and a shorter fight.
const PLAYER_GRIT := 2400.0
const BASE_GRIT := 560.0
## A burning Dawn Engine scorches it all the time: what the base cannot deliver itself, up to this share of its full rate. So an
## idle village always wins, and always in about the same time. With the sun out it gets a rest until the crew has relit it.
const DAYLIGHT := 0.95
## It leans into the guns: this much slower while the base has it under full fire.
const LEAN := 0.4
## Its fists on the houses of a village that is ready for it, and of one that is not.
const SMASH := Vector2(1.4, 0.55)
## It does not even bother to walk up to a village that is not ready: from this far away boulders go for the Town Hall, this many
## seconds apart for the worst and for the nearly ready. A shot at the Crown stops one.
const SIEGE_REACH := 155.0
const SIEGE_EVERY := Vector2(15.0, 30.0)
## Share of the Town Hall one of them takes, through domes and daylight.
const SIEGE := Vector2(0.2, 0.1)
## Share of its health per bite of a sweep, fifty bites to a whole one, unattended and by hand.
const SUN := 0.0006
const SUN_BY_HAND := 0.001
## A sweep that holds it this many bites blinds it, not more often than this.
const SUN_HOLD := 12
const SUN_GAP := 25.0
const SMASH_EVERY := 11.0

## How ready the village was when it stood up (BossManager.readiness). The guns of one that is not hardly scratch it, daylight
## does no more than they do, and the hall has no shelter from it.
var ready_for := 1.0
var _siege_t := 50.0
var _siege_told := false
var _swat_t := 4.0
var _slam_t := 0.0
var _shock_t := 9.0
var _hurl_t := 7.0
var _roar_t := ROAR_EVERY
var _move_t := 3.0
var _lately: Array[StringName] = []
var _volley := 0
var _volley_t := 25.0
var _volley_told := -99.0
## Boulders in the air: {a, b, t, air, r, dmg, share, n}. t below 0: still in its fist. Every machine draws them, the host counts the bruises.
var _rocks: Array[Dictionary] = []
var _lump := 0.0
var _near := INF; var _near_t := 0.0
var _rings_told := 0
var _light: OmniLight3D
var _smash_t := 6.0
## Base damage let through this tick, and how close that is to all it can do, 0..1 over a few seconds.
var _took := 0.0; var _press := 0.0; var _due := 0.0; var _due_t := 0.0
var _sun_n := 0; var _sun_t := 0.0; var _push_t := 0.0
var _party_t := 0.0; var _party_n := 0

func _init() -> void:
	kind = "colossus"; display_name = "The Colossus"; final_boss = true
	max_hp = HP; height = 32.0; radius = 8.0; base_speed = 2.0; tread = 0.0
	hide = 0.5; slow_take = 0.5; player_deep = 2.5; leak = 0.004
	var pace := lerpf(0.36, 1.0, BossManager.goal_scale())
	grit = BASE_GRIT * pace; player_grit = PLAYER_GRIT * pace

func meet(ready: float) -> void: ready_for = ready; smash = lerpf(SMASH.x, SMASH.y, (ready - 0.3) / 0.7); grit /= ready

func _setup() -> void:
	for k: String in ["KneeL", "KneeR"]: weak_point(k, 2.0, Color("#ffb62e"), true, max_hp * KNEE, 2.0)
	weak_point("Heart", 2.5, Color("#ff2f4d"), false, max_hp * HEART, 2.4)
	weak_point("Eyes", 3.0, Color("#ffd23f"), false, 0.0, 1.6)
	weak_point("Crown", 3.0, Color("#ff7a2a"), false, 0.0, 2.0, false, 4.2)
	_light = OmniLight3D.new(); _light.omni_range = 34.0; _light.light_color = Color(1.0, 0.25, 0.2); _light.light_energy = 0.0
	(rig.get("Chest", self) as Node3D).add_child(_light); _light.position = Vector3(0, 0, -4)

## -20% per broken knee, a fifth more when enraged. See PACE: never as fast as a zombie.
func speed() -> float: return super() * pow(0.8, broken) * (1.2 if phase == 2 else 1.0) * (WADING * (1.0 - LEAN * _press) if _near < WADE else 1.0)

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	took = 0.0
	if held() and src != HordeManager.Src.CHEAT: return false
	if peer <= 0 and not _sunlit and amount > 0.0 and not dead: _took += minf(amount * hide, maxf(0.0, max_hp / grit - _heat))
	return super(amount, part_name, flags, src, peer)

## One good burst on the Crown. The bigger the crew, the less each of them has to bring.
func stagger_at() -> float: return 0.0027 / (0.5 + 0.5 * maxi(1, Net.player_count()))
func stagger_time() -> float: return 3.5
func kneel_time() -> float: return 5.5
func _staggered() -> void:
	_steady_t = 20.0; _volley = 0; _hurl_t = maxf(_hurl_t, 3.0); _swat_t = maxf(_swat_t, 3.0)
func sun_blow() -> float: return 0.4
## The introduction is over: now they come.
func _released() -> void: if Game.bosses: Game.bosses.surge_up()

## Its heart stops, starts again, and can be stopped once more.
func _wear(p: Dictionary, amount: float) -> void:
	if p.name != "Heart":
		super(p, amount)
		if p.hp <= 0.0: _lump += LUMP
		return
	p.hp -= amount
	if p.hp > 0.0 or opened(): return
	p.hp = max_hp * HEART; _lump += LUMP; do_act(&"kneel", global_position, 4.5)

## One bite of the Dawn Engine's blade.
func sunstruck(by_hand: bool) -> void:
	scorch(SUN_BY_HAND if by_hand else SUN)
	if dead: return
	if _t - _sun_t > 3.0: _sun_n = 0
	_sun_t = _t; _sun_n += 1
	if _sun_n >= SUN_HOLD and _t > _push_t and not busy(): _push_t = _t + SUN_GAP; do_act(&"dazed", global_position)

func _daylight(dt: float) -> void:
	var full := max_hp / grit; var up := Game.dawn != null and Game.dawn.running()
	var own := minf(1.0, _took / (full * dt)); _took = 0.0
	_press = lerpf(_press, maxf(own, DAYLIGHT if up else 0.0), 1.0 - exp(-dt / 4.0))
	if not up or GameState.phase != GameState.Phase.BOSS: return
	# Paid once a second, or it would glow white from the constant hurt.
	_due += (DAYLIGHT - own) * full * dt * (OPEN if opened() else 1.0); _due_t += dt
	if _due_t < 1.0: return
	if _due > 0.0: scorch(_due / max_hp)
	_due = 0.0; _due_t = 0.0

func _hurt_check() -> void:
	if phase > 1 or hp > max_hp * RAGE_AT: return
	if Game.bosses: Game.bosses.host_event(&"ev_phase", [uid, 2])
	else: enter_phase(2)

## Every machine.
func enter_phase(p: int) -> void:
	phase = p
	for k: String in ["KneeL", "KneeR", "Heart"]: set_weak(k, false)
	set_weak("Eyes", true); set_weak("Crown", true)
	_shock_t = 5.0; _roar_t = ROAR_EVERY; _lately.clear()
	begin_act(&"rage", global_position)
	phase_changed.emit(p)

## Both knees gone: the ribs give way over the Heart. Every machine.
func break_part(n: String) -> void:
	super(n)
	if phase == 1 and kneeless(): begin_act(&"rip", global_position)
func kneeless() -> bool: return part("KneeL").get("hp", 0.0) <= 0.0 and part("KneeR").get("hp", 0.0) <= 0.0
func bare_heart() -> void: if phase == 1 and not dead: set_weak("Heart", true)

func _think(dt: float) -> void:
	_swat_t -= dt; _slam_t -= dt; _shock_t -= dt; _smash_t -= dt; _hurl_t -= dt; _roar_t -= dt; _volley_t -= dt; _move_t -= dt
	if _roar_t <= 0.0: _roar_t = ROAR_EVERY; do_act(&"roar", global_position); return
	if ready_for < 0.99:
		if _t > _siege_t and hall_distance() < SIEGE_REACH and hall_distance() > REACH + 4.0:
			_siege_t = _t + lerpf(SIEGE_EVERY.x, SIEGE_EVERY.y, (ready_for - 0.3) / 0.7); do_act(&"hurl", _hall); return
	var who := prey(HURL_REACH)
	if who and _move_t <= 0.0:
		# It looks at you first.
		if turn_to(who.global_position, dt, 1.0) > 0.4: return
		_go_for(who); return
	if who == null and phase == 2 and _shock_t <= 0.0: _shock_t = SHOCK_EVERY; do_act(&"shock", global_position); return
	var light := sun(); var to := light.global_position if light else Vector3.ZERO
	if _smash_t <= 0.0 and hall_distance() > REACH + 8.0 and _wall_ahead(): _smash_t = SMASH_EVERY; do_act(&"slam", global_position + forward() * 12.0); return
	if light == null and hall_distance() < REACH:
		if turn_to(Vector3.ZERO, dt, 1.0) < 0.3 and _slam_t <= 0.0: _slam_t = 3.6; do_act(&"slam", Vector3.ZERO)
		return
	if _swat_t <= 0.0:
		var b := swat_target(radius + 7.0)
		if b: _swat_t = 5.5; do_act(&"swat", b.global_position); return
	if light == null: _volley = 0
	elif _volley_t <= 0.0 and to.distance_to(global_position) < VOLLEY_REACH: _volley = 3; _volley_t = VOLLEY_EVERY; _hurl_t = 0.0
	if _volley > 0 and _hurl_t <= 0.0: _volley -= 1; _hurl_t = 1.0 if _volley > 0 else HURL_EVERY[phase]; do_act(&"hurl", to); return
	if _hurl_t <= 0.0:
		var at := _throw_at()
		if at != Vector3.INF: _hurl_t = HURL_EVERY[phase]; do_act(&"hurl", at); return
		_hurl_t = 1.0
	if bump(dt, INF, 1500.0 * might): turn_to(to, dt, 0.4); return
	advance(to, speed(), dt)

## One of its attacks for whoever stands there. Host only.
func _go_for(p: Node3D) -> void:
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length(); var can: Array[StringName] = []; var fresh: Array[StringName] = []
	for m: StringName in MOVES:
		if d < MOVES[m].x or d > MOVES[m].y: continue
		can.append(m)
		if not m in _lately: fresh.append(m)
	if can.is_empty(): return
	var a: StringName = (fresh if not fresh.is_empty() else can).pick_random()
	_lately.append(a)
	if _lately.size() > 2: _lately.pop_front()
	_move_t = GAP[phase]; do_act(a, p.global_position, LONG.get(a, 0.0) if phase == 2 else 0.0)

## The spots of a barrage around this one, and of its second wave. Every machine works them out the same.
static func rain(at: Vector3, second: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []; var turn := fposmod(at.x * 0.37 + at.z * 0.53, 1.0) * PI / 3.0
	if not second: out.append(at)
	for k in 6: out.append(at + Vector3.RIGHT.rotated(Vector3.UP, turn + (k + (0.5 if second else 0.0)) * PI / 3.0) * (RAIN_STEP / sqrt(3.0) if second else RAIN_STEP))
	return out
func _barrage() -> void:
	var at: float = ACTS[&"barrage"][1]
	for w in phase:
		var spots := rain(act_to, w == 1)
		var marks := spots.map(func(q: Vector3) -> GroundWarn: return GroundWarn.disc(get_parent(), q, RAIN_R, at + RAIN_AIR + AGAIN * w).later((at + RAIN_AIR) * w))
		blow(at, marks, func() -> void: for q in spots: _throw(q, RAIN_AIR, RAIN_R, 600.0, 0.5, AGAIN * w))

## Lanes in a fan toward somebody. The second fan runs between the first.
func _cracks() -> void:
	var dir := _flat(act_to - global_position); var from := global_position
	for w in phase:
		var lanes: Array[Vector3] = []; var marks := []; var after: float = ACTS[&"crack"][1] + AGAIN * w
		for k in 5 - w: lanes.append(dir.rotated(Vector3.UP, (k - (4 - w) * 0.5) * CRACK_STEP))
		for l in lanes: marks.append(GroundWarn.lane(get_parent(), from + l * 5.0, from + l * CRACK_FAR, CRACK_HALF, after).later((after - AGAIN) * w))
		blow(after, marks, func() -> void:
			var a := Vector2(from.x, from.z)
			var inside := func(q: Vector2) -> bool: return lanes.any(func(l: Vector3) -> bool: var d := Vector2(l.x, l.z); return GroundWarn.in_lane(q, a + d * 5.0, a + d * CRACK_FAR, CRACK_HALF))
			maul_if(inside, 0.5); wreck_if(inside, CRACK_FAR, 700.0); Audio.play_at(&"boss_slam", from, 6.0)
			if Game.fx == null: return
			Game.fx.shake(1.0, from)
			for l in lanes: for s in 5: Game.fx.explosion(from + l * (9.0 + 10.0 * s), 2.6, &"shell"))

## Where the next boulder goes when nobody is there to dodge: at a gun.
func _throw_at() -> Vector3:
	if Game.build == null: return Vector3.INF
	# Not into a dome while there is something bare in reach.
	var b: Building = Game.build.nearest(global_position, 80.0, func(x: Building) -> bool: return x.data.kind == "turret" and not x.shields.any(func(s: Building) -> bool: return not s.dead and not s.shield_down))
	if b == null: b = Game.build.nearest(global_position, 80.0, func(x: Building) -> bool: return x.data.kind == "turret")
	return b.global_position if b else Vector3.INF

## Metres to the first thing of ours in its way.
func _look_ahead(dt: float) -> void:
	_near_t -= dt
	if _near_t > 0.0 or Game.build == null: return
	_near_t = 0.5; var b: Building = Game.build.nearest(global_position, WADE + 30.0, func(x: Building) -> bool: return not x.data.walkable and x.data.kind != "siren")
	_near = b.edge_distance(global_position) if b else INF

func _open_guard() -> bool: return act in TELLS and not _landed

func _fly_rocks(dt: float) -> void:
	for i in range(_rocks.size() - 1, -1, -1):
		var o := _rocks[i]; o.t += dt; var u: float = o.t / o.air; var n: Node3D = o.n
		n.visible = u >= 0.0
		if u < 1.0:
			n.global_position = (o.a as Vector3).lerp(o.b, u) + Vector3.UP * sin(u * PI) * 12.0; n.rotation = Vector3(o.t * 4.0, o.t * 2.0, 0)
			continue
		n.queue_free(); _rocks.remove_at(i)
		if not dead: strike(o.b, o.r, o.dmg, o.share)
		if o.has("siege") and not dead and Net.is_host() and Game.build and Game.build.town_hall: Game.build.striker = -1 - uid; Game.build.damage(Game.build.town_hall.uid, Game.build.town_hall.max_hp() * lerpf(SIEGE.x, SIEGE.y, (ready_for - 0.3) / 0.7), &"siege")
## Out of its hand and through the air. late: seconds until this one leaves.
func _throw(to: Vector3, air: float, r: float, dmg: float, share: float, late := 0.0) -> void:
	var rock: Node3D = ModelLib.make("props/rock_c", Vector3.ONE * 3.0); rock.top_level = true; get_parent().add_child(rock); rock.scale = Vector3.ONE * 1.8 * r / HURL_R
	var from: Vector3 = (rig["ForeR" if to_local(to).x >= 0.0 else "ForeL"] as Node3D).global_position if rig.has("ForeR") and rig.has("ForeL") else aim_point() + forward() * radius
	rock.global_position = from; rock.visible = late <= 0.0; _rocks.append({"a": from, "b": to, "t": -late, "air": air, "r": r, "dmg": dmg, "share": share, "n": rock})
func _exit_tree() -> void:
	for o in _rocks: if is_instance_valid(o.n): o.n.queue_free()
	_rocks.clear()

## Something of ours stands within its arms: both fists come down on the line.
func _wall_ahead() -> bool:
	if Game.build == null: return false
	for b: Building in Game.build.in_radius(global_position + forward() * (radius + 5.0), 7.0):
		if not b.dead and not b.data.walkable: return true
	return false

func _physics_process(dt: float) -> void:
	super(dt)
	if standing(): return
	_fly_rocks(dt); _look_ahead(dt)
	# Every windup bares the Crown, on every machine. Enraged it never covers it again.
	var bare := not dead and (phase == 2 or _open_guard())
	if bool(part("Crown").get("on", bare)) != bare: set_weak("Crown", bare)
	if not dead and not held() and Net.is_host():
		_daylight(dt)
		if _lump > 0.0: var share := _lump; _lump = 0.0; scorch(share)
	if dead: _party(dt)
	_open_ribs = move_toward(_open_ribs, 1.0 if phase == 2 or bool(part("Heart").get("on", false)) or (act == &"rip" and act_t > 1.45) else 0.0, dt * 4.0)
	_light.light_energy = _open_ribs * (2.0 + 1.5 * maxf(0.0, sin(_t * 5.5)))

## It is down. The Evil Towers go with it, light bursts out of the body, and the whole field celebrates.
func _party(dt: float) -> void:
	if act_t < 2.7: return
	if _party_n == 0:
		if Game.dread and Game.dread.has_method(&"_fall") and not Game.dread.get("fallen"): Game.dread.call(&"_fall")
		if Game.env: Game.env.flash(1.0, Color(1.0, 0.86, 0.5))
		if Game.units: Game.units.cheer(8.0)
		if Game.fx: Game.fx.orbital(global_position + forward() * height * 0.4, 13.0, 4.0); Game.fx.shake(1.8)
		# Its last breath, and what one small bean has to say about it, come first.
		get_tree().create_timer(3.9, false).timeout.connect(func() -> void: Audio.play(&"dawn_horn", 2.0))
	_party_t -= dt
	if _party_t > 0.0 or _party_n > 70 or Game.fx == null: return
	# Fireworks, but slower than an eye can be hurt by: 71 of them over a dozen seconds.
	_party_t = 0.17; _party_n += 1
	var home := global_position.lerp(Vector3.ZERO, randf() * 0.85) + Vector3(randf_range(-40, 40), 0, randf_range(-22, 22))
	var sky := home + Vector3.UP * randf_range(14.0, 34.0)
	Game.fx.explosion(sky, randf_range(4.0, 8.0), [&"holy", &"holy", &"fire", &"emp", &"frost"][randi() % 5])
	for k in 4: Game.fx.glint(home + Vector3(randf_range(-8, 8), randf_range(1, 10), randf_range(-8, 8)), "usd")
	if _party_n % 7 == 0: Audio.play_at(&"explosion_holy", sky, 4.0, Audio.dice.randf_range(0.8, 1.2))
	if _party_n % 3 == 0: Game.fx.explosion(global_position + forward() * randf_range(0.0, height) + Vector3(randf_range(-5, 5), 3, randf_range(-5, 5)), 8.0, &"holy")

func _begin(a: StringName) -> void:
	match a:
		&"roar", &"rage", &"rip":
			if a == &"rage" and phase == 2: blow_ring(global_position, 34.0, 1.3, float(ACTS[a][1]), 160.0, 0.35)
			Audio.play_at(&"colossus_roar", aim_point(), 8.0, 1.0 if a != &"rage" else 1.2)
			if a == &"roar" and _t < 1.0: Moment.play.call_deferred("giant")  # The first one: it has just stood up.
		&"kneel": Audio.play_at(&"colossus_hurt", aim_point(), 6.0)
		&"die": Audio.play_at(&"boss_die", aim_point(), 8.0)
		&"swat":
			blow_disc(act_to, SWAT_R, float(ACTS[a][1]), 1500.0, 0.55)
		&"slam":
			var at := global_position + _flat(act_to - global_position) * (radius + 4.0)
			blow_disc(at, SLAM_R, float(ACTS[a][1]), 1500.0, 0.6)
			# Enraged the ground passes it on.
			if phase == 2: blow_ring(global_position, SHOCK_REACH * 0.8, 1.5, float(ACTS[a][1]) + AGAIN, 200.0, 0.4, float(ACTS[a][1]))
		&"sweep":
			for w in phase: blow_cone(act_to, SWEEP_R + 5.0 * w, SWEEP_HALF, float(ACTS[a][1]) + AGAIN * w, 900.0, 0.55, GroundWarn.RED, float(ACTS[a][1]) * w)
		&"crack": _cracks()
		&"barrage": _barrage()
		&"hurl":
			var to := act_to
			blow(float(ACTS[a][1]), [GroundWarn.disc(get_parent(), to, HURL_R, float(ACTS[a][1]) + HURL_AIR)], func() -> void:
				_throw(to, HURL_AIR, HURL_R, 1500.0, 0.55)
				if ready_for < 0.99 and to.distance_to(_hall) < 3.0: _rocks[-1]["siege"] = true)
			if ready_for < 0.99 and not _siege_told and to.distance_to(_hall) < 3.0:
				_siege_told = true
				if Game.hud: Game.hud.toast("It throws at the Town Hall! Shoot its Crown", Color("#e8423a"))
			var d := Game.dawn
			if d and d.running() and is_instance_valid(d.b) and act_to.distance_to(d.b.position) < 3.0 and _t - _volley_told > 20.0:
				_volley_told = _t
				if Game.hud: Game.hud.toast("It wants the Dawn Engine! Shoot its Crown", Color("#e8423a"))
		&"shock":
			for w in phase: blow_ring(global_position, SHOCK_REACH, 1.8, float(ACTS[a][1]) + AGAIN * w, 160.0 if phase == 1 else 260.0, 0.45)
			# Said twice, then they know.
			var me := Game.player
			if _rings_told < 2 and me and Game.hud and me.can_act() and me.global_position.distance_to(global_position) < SHOCK_REACH + 12.0:
				_rings_told += 1; Game.hud.toast("Jump over the shock ring", Color("#ffc93c"))

func _land(a: StringName) -> void:
	var front := global_position + forward() * (radius + 4.0)
	match a:
		&"roar":
			if Game.fx:
				Game.fx.shake(1.3)
				for k in 3: Game.fx.shockwave(global_position + Vector3.UP * (2.0 + 9.0 * k), 60.0 + 25.0 * k, Color("#e8423a"), 1.6 + 0.3 * k)
			if Game.bosses and not _on_mark: Game.bosses.surge_up()
		&"rage":
			if Game.bosses: Game.bosses.surge_up()
		&"rip":
			if Game.bosses: Game.bosses.surge_up()
			if Game.fx: Game.fx.explosion(aim_point() + forward() * radius, 9.0, &"fire"); Game.fx.shake(1.1)
			Audio.play_at(&"rib_open", aim_point(), 8.0); bare_heart()
			if Game.hud: Game.hud.banner("RIBS OPEN", "Shoot the heart", Color("#ffb62e"), "heart")
		&"shock": strike(front, 7.0, 500.0, 0.0)
		&"kneel": strike(act_to, radius, 0.0, 0.0)
		&"gloat":
			if Game.fx: Game.fx.shake(1.0)
		&"die":
			strike(global_position + forward() * height * 0.5, 16.0, 0.0, 0.0)
			if Game.fx:
				Game.fx.shockwave(global_position + Vector3.UP, 170.0, Color("#ffc93c"), 2.4)
				for k in 5: Game.fx.explosion(global_position + forward() * (4.0 + 6.0 * k) + Vector3(randf_range(-4, 4), 3, randf_range(-4, 4)), 9.0, &"fire" if k % 2 else &"holy")

func _plant(side: float) -> void:
	super(side)
	var at := global_position + global_basis.x * side * radius * 0.5 + forward() * _leg * 0.4
	if Game.fx:
		Game.fx.shockwave(at + Vector3.UP * 0.3, 15.0, Color("#d9b48a"), 0.8); Game.fx.shake(0.9, at)
		for k in 6: Game.fx.build_puff(at + Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 6.0) * 5.0, Vector2.ONE * 4.0)
	Audio.play_at(&"boss_slam", at, -2.0, 0.6)
	if not Net.is_host(): return
	# A foot this size does not go around things.
	if Game.build: Game.build.damage_area(at, 4.0, 160.0 * might * smash, &"boss")
	if Game.horde:
		for i in Game.horde.in_radius(at, 5.5): Game.horde.push(i, (Game.horde.px[i] - at.x) * 2.5, (Game.horde.pz[i] - at.z) * 2.5)
