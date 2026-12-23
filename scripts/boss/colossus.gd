class_name Colossus extends BigEnemy
## The last thing between the village and one million. 32 m tall, never in a hurry.
## 100-66%: glowing knees. 66-33%: ribs torn open over the Heart. 33-0%: Eyes and Crown, and rage.
const REACH := 14.5
const SHOCK_EVERY := 10.0
const HP := 600000.0
## Players together need at least about this many seconds, however good their guns, and so does the base (grit). The two add
## up: a village alone takes five to six minutes, with a player on the weak points it is two and a half to four.
## Whatever comes on top counts next to nothing.
const PLAYER_GRIT := 280.0
const LEAK := 0.015
const BASE_LEAK := 0.004
## A lit Dawn Engine burns it all the time: what the base cannot deliver itself, up to this share of its full rate. So an idle
## village always wins, and always in about the same time. Dim or not: the sun is up.
const DAYLIGHT := 0.95
## It leans into the guns: this much slower while the base has it under full fire.
const LEAN := 0.4
## Share of its health per bite of a sweep, fifty bites to a whole one, unattended and by hand.
const SUN := 0.0006
const SUN_BY_HAND := 0.001
## A sweep that holds it this many bites drives it back, not more often than this.
const SUN_HOLD := 12
const SUN_GAP := 25.0
const SUN_REEL := 2.5
## Every torn-off phase sends it reeling this fast, back the way it came.
const REEL := 5.0
const SMASH_EVERY := 11.0

var _swat_t := 4.0
var _slam_t := 0.0
var _shock_t := 5.0
var _escort_t := 9.0
var _light: OmniLight3D
var _pain := 0.0
var _smash_t := 6.0
## Base damage let through this tick, and how close that is to all it can do, 0..1 over a few seconds.
var _took := 0.0; var _press := 0.0; var _due := 0.0; var _due_t := 0.0
var _sun_n := 0; var _sun_t := 0.0; var _push_t := 0.0
var _party_t := 0.0; var _party_n := 0

func _init() -> void:
	kind = "colossus"; display_name = "The Colossus"; final_boss = true
	max_hp = HP; height = 32.0; radius = 8.0; base_speed = 1.05
	hide = 0.5; grit = 370.0; slow_take = 0.5

func _setup() -> void:
	for k: String in ["KneeL", "KneeR"]: weak_point(k, 2.0, Color("#ffb62e"), true, max_hp * 0.10, 2.0)
	weak_point("Heart", 2.5, Color("#ff2f4d"), false, 0.0, 2.4)
	weak_point("Eyes", 3.0, Color("#ffd23f"), false, 0.0, 1.6)
	weak_point("Crown", 3.0, Color("#ff7a2a"), false, 0.0, 2.0, false, 4.2)
	_light = OmniLight3D.new(); _light.omni_range = 34.0; _light.light_color = Color(1.0, 0.25, 0.2); _light.light_energy = 0.0
	(rig.get("Chest", self) as Node3D).add_child(_light); _light.position = Vector3(0, 0, -4)

## -20% per broken knee, +35% in the last phase.
func speed() -> float: return super() * pow(0.8, broken) * (1.35 if phase == 3 else 1.0) * (1.0 - LEAN * _press)

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	if _sunlit: pass
	elif peer > 0 and amount > 0.0 and not dead:
		var p := part(part_name) if part_name != "" else {}
		var real: float = amount * (float(p.mult) if not p.is_empty() and p.weak and p.on else hide)
		# One second deep, like the bucket for turrets: opening bursts land in full, melting does not.
		var room := maxf(0.0, max_hp / PLAYER_GRIT - _pain); var got := minf(real, room) + maxf(0.0, real - room) * LEAK
		_pain += minf(real, room); amount *= got / real
	elif amount > 0.0 and not dead:
		# BigEnemy lets 12% through once its bucket is full, which is a lot from a finished base.
		var real := amount * hide; var room := maxf(0.0, max_hp / grit - _heat)
		_took += minf(real, room)
		if real > room: amount = (room + (real - room) * BASE_LEAK / 0.12) / hide
	return super(amount, part_name, flags, src, peer)

## One bite of the Dawn Engine's blade.
func sunstruck(by_hand: bool) -> void:
	scorch(SUN_BY_HAND if by_hand else SUN)
	if dead: return
	if _t - _sun_t > 3.0: _sun_n = 0
	_sun_t = _t; _sun_n += 1
	if _sun_n >= SUN_HOLD and _t > _push_t and not busy(): _push_t = _t + SUN_GAP; do_act(&"dazed", global_position)

func _daylight(dt: float) -> void:
	var full := max_hp / grit; var up := Game.dawn != null and Game.dawn.lit
	var own := minf(1.0, _took / (full * dt)); _took = 0.0
	_press = lerpf(_press, maxf(own, DAYLIGHT if up else 0.0), 1.0 - exp(-dt / 4.0))
	if not up or GameState.phase != GameState.Phase.BOSS: return
	# Paid once a second, or it would glow white from the constant hurt.
	_due += (DAYLIGHT - own) * full * dt; _due_t += dt
	if _due_t < 1.0: return
	if _due > 0.0: scorch(_due / max_hp)
	_due = 0.0; _due_t = 0.0

func _hurt_check() -> void:
	var r := hp / max_hp; var want_phase := 3 if r <= 0.33 else 2 if r <= 0.66 else 1
	while phase < want_phase:
		if Game.bosses: Game.bosses.host_event(&"ev_phase", [uid, phase + 1])
		else: enter_phase(phase + 1)

## Every machine.
func enter_phase(p: int) -> void:
	phase = p
	for k: String in ["KneeL", "KneeR"]: set_weak(k, p == 1 and part(k).get("hp", 0.0) > 0.0)
	set_weak("Heart", p == 2)
	set_weak("Eyes", p == 3); set_weak("Crown", p == 3)
	_escort_t = 2.5; _shock_t = 4.0
	begin_act(&"rip" if p == 2 else &"rage", global_position)
	phase_changed.emit(p)

func _think(dt: float) -> void:
	_swat_t -= dt; _slam_t -= dt
	if phase == 3:
		_shock_t -= dt
		if _shock_t <= 0.0: _shock_t = SHOCK_EVERY; do_act(&"shock", global_position); return
	_smash_t -= dt
	if _smash_t <= 0.0 and hall_distance() > REACH + 8.0 and _wall_ahead(): _smash_t = SMASH_EVERY; do_act(&"slam", global_position + forward() * 12.0); return
	if hall_distance() < REACH:
		if turn_to(Vector3.ZERO, dt, 1.0) < 0.3 and _slam_t <= 0.0: _slam_t = 3.6; do_act(&"slam", Vector3.ZERO)
		return
	if _swat_t <= 0.0:
		var b := swat_target(radius + 7.0)
		if b: _swat_t = 5.5; do_act(&"swat", b.global_position); return
	if bump(dt, INF, 1500.0 * might): turn_to(Vector3.ZERO, dt, 0.4); return
	advance(Vector3.ZERO, speed(), dt)

## Something of ours stands within its arms: both fists come down on the line.
func _wall_ahead() -> bool:
	if Game.build == null: return false
	for b: Building in Game.build.in_radius(global_position + forward() * (radius + 5.0), 7.0):
		if not b.dead and not b.data.walkable: return true
	return false

func _physics_process(dt: float) -> void:
	super(dt)
	_pain = maxf(0.0, _pain - max_hp / PLAYER_GRIT * dt)
	if not dead and Net.is_host(): _daylight(dt)
	if dead: _party(dt)
	elif Net.is_host() and act in [&"rip", &"rage", &"dazed"] and act_t > 0.4:
		# Driven back: ground the village gets to win twice.
		global_position = Terrain.hold(global_position - forward() * (SUN_REEL if act == &"dazed" else REEL) * dt, radius + 4.0)
		# Never back behind the veil, where nothing can hurt it.
		if Terrain.canyon(): global_position.z = maxf(global_position.z, Terrain.DREAD + 4.0)
	_open_ribs = move_toward(_open_ribs, 1.0 if phase >= 2 and (phase > 2 or act != &"rip" or act_t > 1.45) else 0.0, dt * 4.0)
	_light.light_energy = _open_ribs * (3.0 + 3.0 * maxf(0.0, sin(_t * 5.5)))
	if not Net.is_host() or dead or GameState.phase != GameState.Phase.BOSS: return
	_escort_t -= dt
	if _escort_t <= 0.0 and phase >= 2 and Game.horde and Game.horde.alive_count < 1400:
		_escort_t = 13.0 if phase == 2 else 17.0
		_escort()

## It is down. The Evil Towers go with it, light bursts out of the body, and the whole field celebrates.
func _party(dt: float) -> void:
	if act_t < 2.7: return
	if _party_n == 0:
		if Game.dread and Game.dread.has_method(&"_fall") and not Game.dread.get("fallen"): Game.dread.call(&"_fall")
		if Game.env: Game.env.flash(3.0, Color(1.0, 0.86, 0.5))
		if Game.units: Game.units.cheer(8.0)
		if Game.fx: Game.fx.orbital(global_position + forward() * height * 0.4, 13.0, 4.0); Game.fx.shake(1.8)
		Audio.play(&"dawn_horn", 2.0)
	_party_t -= dt
	if _party_t > 0.0 or _party_n > 70 or Game.fx == null: return
	_party_t = 0.09; _party_n += 1
	var home := global_position.lerp(Vector3.ZERO, randf() * 0.85) + Vector3(randf_range(-40, 40), 0, randf_range(-22, 22))
	var sky := home + Vector3.UP * randf_range(14.0, 34.0)
	Game.fx.explosion(sky, randf_range(4.0, 8.0), [&"holy", &"holy", &"fire", &"emp", &"frost"][randi() % 5])
	for k in 4: Game.fx.glint(home + Vector3(randf_range(-8, 8), randf_range(1, 10), randf_range(-8, 8)), "usd")
	if _party_n % 7 == 0: Audio.play_at(&"explosion_holy", sky, 4.0, randf_range(0.8, 1.2))
	if _party_n % 3 == 0: Game.fx.explosion(global_position + forward() * randf_range(0.0, height) + Vector3(randf_range(-5, 5), 3, randf_range(-5, 5)), 8.0, &"holy")

## T2 and T3 pour out from behind its ankles.
func _escort() -> void:
	if Game.director == null: return
	var n := roundi(44.0 * might); var back := global_position - forward() * radius * 1.6
	Game.director.spawn_group(back, 13.0, n, 1); Game.director.spawn_group(back, 11.0, ceili(n * 0.45), 2)
	Audio.play_at(&"horde_roar", back)

func _begin(a: StringName) -> void:
	match a:
		&"roar", &"rage", &"rip": Audio.play_at(&"colossus_roar", aim_point(), 8.0, 1.0 if a != &"rage" else 1.2)
		&"kneel": Audio.play_at(&"colossus_hurt", aim_point(), 6.0)
		&"die": Audio.play_at(&"boss_die", aim_point(), 8.0)

func _land(a: StringName) -> void:
	var front := global_position + forward() * (radius + 4.0)
	match a:
		&"roar":
			if Game.fx:
				Game.fx.shake(1.3)
				for k in 3: Game.fx.shockwave(global_position + Vector3.UP * (2.0 + 9.0 * k), 60.0 + 25.0 * k, Color("#e8423a"), 1.6 + 0.3 * k)
		&"rage":
			ring(global_position, 34.0, 1.3, 160.0, 18.0)
		&"rip":
			if Game.fx: Game.fx.explosion(aim_point() + forward() * radius, 9.0, &"fire"); Game.fx.shake(1.1)
			Audio.play_at(&"rib_open", aim_point(), 8.0)
		&"swat": strike(act_to, 6.0, 1500.0, 45.0)
		&"slam": strike(front, 8.0, 1500.0, 55.0)
		&"shock":
			strike(front, 7.0, 500.0, 40.0)
			ring(global_position, 42.0, 1.8, 420.0, 28.0)
		&"kneel": strike(act_to, radius, 0.0, 30.0)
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
	if Game.fx: Game.fx.shockwave(at + Vector3.UP * 0.3, 13.0, Color("#d9b48a"), 0.6)
	if not Net.is_host(): return
	# A foot this size does not go around things.
	if Game.build: Game.build.damage_area(at, 4.0, 160.0 * might, &"boss")
	if Game.horde:
		for i in Game.horde.in_radius(at, 5.5): Game.horde.push(i, (Game.horde.px[i] - at.x) * 2.5, (Game.horde.pz[i] - at.z) * 2.5)
