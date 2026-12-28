class_name Colossus extends BigEnemy
## The last thing between the village and one million. 32 m tall, faster than you walk, slower than you run, and it takes a punch.
## The rule of this fight (owner's): nobody ever stands still. Hardly a breath between two attacks, all of them painted, none of them deadly alone.
## First: glowing knees, and once both are gone its ribs break open over the Heart. Then, at a moment nobody knows: enraged, Eyes and Crown.
## Nothing it does goes by its health, only by clocks with luck in them. The one exception are the Lava Beans (owner's rule).
##
## What it does to people is painted on the ground before it falls. Red: get out. Gold: jump over what comes. One attack at a
## time, but enraged most of them come twice, the second where the first sent you, and always with time to get there.
##
## How it is beaten: by hand. Every shot lands in full, however big the gun: whoever farmed until they can melt it may melt it.
## Towers hardly get through the hide. A knee broken, a heart stopped or a blow interrupted (every windup bares the Crown)
## brings it down for some seconds, and then everything hurts it OPEN times as much.
## What it wants: the players it notices, those in a cone in front of it (BossSight draws it). Far from the village the cone is
## narrow, on the way there it opens, and in the Town Hall's own area it notices everybody around it. With nobody in there it walks
## on to the Town Hall, but only while no player is on their feet does it hit it or throw at it.
const REACH := 14.5
## How far it notices people, and the whole angle of the cone this far outside the Town Hall's own area and further.
const SIGHT := 50.0
const CONE := deg_to_rad(70.0)
const CONE_FROM := 80.0
## Seconds into the fight until it is enraged: somewhere in here, whatever its health.
const RAGE := Vector2(25.0, 50.0)
## Seconds to breathe between two attacks on somebody, by phase, give or take LUCK. The same goes for its roars.
const LUCK := Vector2(0.6, 1.5)
const GAP: Array[float] = [0.0, 1.0, 0.5]
## How near and how far away from it you meet which of them. One already seen in the last two comes only if nothing else fits.
const MOVES := {&"swat": Vector2(0, 17), &"sweep": Vector2(0, 18), &"slam": Vector2(5, 20), &"shock": Vector2(0, 42), &"crack": Vector2(8, 52), &"barrage": Vector2(18, 120), &"hurl": Vector2(45, 120), &"pelt": Vector2(12, 120), &"crush": Vector2(6, 120), &"leap": Vector2(24, 60)}
## It keeps walking at you while its hands do these, this share of its speed.
const ON_THE_GO: Array[StringName] = [&"pelt", &"crush", &"barrage", &"hurl"]
const STRIDE := 0.75
## Damage a second to whatever it walks into.
const TRAMPLE := 6000.0
## Keeping away from it does not help: it jumps. It crouches this long, then comes down where somebody stood, not more often than this.
const CROUCH := 1.0
const LEAP_R := 8.5
const LEAP_EVERY := 11.0
## What its blows take, by phase.
const BITE: Array[float] = [1.0, 1.0, 1.25]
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
const LONG := {&"sweep": 4.6}
const SHOCK_REACH := 42.0
## Seconds between boulders at the village by phase, how far they fly and for how long.
const HURL_EVERY: Array[float] = [0.0, 11.0, 7.5]
const HURL_REACH := 120.0
const HURL_AIR := 1.5
const HURL_R := 5.5
## A volley at the players, one boulder after another, each at where one of them stands as it leaves the hand. Any shot of a player
## breaks one in the air. They are hit spheres of their own ("Rock0"...), like the bombs of the Jester.
const PELT: Array[int] = [0, 8, 14]
const PELT_GAP := 0.35
const PELT_AIR := 1.6
## A boulder crushed over its head rains down as lava, without a break: drops by phase, seconds between two of them, how many streaks
## for each player with every drop, how far around them. Every third drop is aimed, see _tick_crush(). The others keep so far from
## all discs still on the ground that somebody fits between them.
const DROPS: Array[int] = [0, 28, 60]
const DROP_GAP: Array[float] = [1.0, 0.15, 0.1]
const STREAKS := 2
const RAIN_FAR := 14.0
const STREAKS_MOST := 10
## Faster than a sprint it does not lead them: a dash is meant to get them out.
const LEAD := 9.5
const PELT_R := 3.6
## Between the roars that call the next wave.
const ROAR_EVERY := 28.0
## Lava Beans out of its belly: a burst each time its health falls below one of these, how many come, by phase, and the most
## that are about at once. Whoever shoots through several of them in one go gets one
## ordinary burst: what was skipped does not pile up.
const BEANS_AT: Array[float] = [0.9, 0.75, 0.6, 0.45, 0.3, 0.15]
const BEANS: Array[int] = [0, 220, 350]
const BEANS_MOST := 900
## From this near to the first building on it wades.
const WADE := 25.0
const WADING := 0.8
## The windups that bare its Crown.
const TELLS: Array[StringName] = [&"leap", &"swat", &"slam", &"shock", &"hurl", &"sweep", &"crack", &"barrage", &"erupt", &"pelt", &"crush"]
## A knee is worth this share of its health, on top of the seconds on the ground. So is a heart that stops.
const LUMP := 0.04
const KNEE := 0.06
const HEART := 0.12
## By how many zombeans the run asks for, because that decides what guns people carry by then. A gun somebody has farmed for
## needs a minute or two, one bought in passing five times that.
const HP := 75e6
## Veterans get to level 100. For each level above 30 it has this much more: about what that level adds to a gun.
const PER_LEVEL := 0.02
const HEALTH: Array[Vector2] = [Vector2(10_000, 0.01), Vector2(50_000, 0.045), Vector2(300_000, 0.55), Vector2(1_000_000, 1.0), Vector2(5_000_000, 3.0)]
static func health() -> float: return HP * WaveDirector.curve(HEALTH, GameState.goal) * (1.0 + PER_LEVEL * maxi(0, (Game.boons.level if Game.boons else 1) - Boons.LEVELS.size()))
## What gets through of everything no player fires. Towers help, they do not win this.
const TOWERS := 0.2
## It stops this far from whoever it is after, instead of standing on them, and goes around the Town Hall with this much room.
const STAND := 11.0
const ROUND := 16.0
## With nobody on their feet: boulders at the Town Hall from this far away, this many seconds apart.
const SIEGE_REACH := 155.0
const SIEGE_EVERY := 5.0
## Seconds after the last of them has fallen until it reaches for a boulder.
const SIEGE_AFTER := 0.4
## Share of its health per bite of a sweep, fifty bites to a whole one, unattended and by hand.
const SUN := 0.0006
const SUN_BY_HAND := 0.001
## A sweep that holds it this many bites blinds it, not more often than this.
const SUN_HOLD := 12
const SUN_GAP := 25.0
const SMASH_EVERY := 11.0

var _siege_t := SIEGE_AFTER
## A boulder that left while nobody stood counts, even if somebody is up again when it lands.
var _siege_until := -1.0
func sieging() -> bool: return _t < _siege_until
var _leap_t := 6.0; var _leap_from := Vector3.ZERO
## Which way it is going around the Town Hall, 0 when it is not.
var _side := 0.0
## It reached the Town Hall and noticed nobody on the way: it goes looking for whoever keeps their distance.
var _seeks := false
var _siege_told := -99.0
var _swat_t := 4.0
var _slam_t := 0.0
var _shock_t := 9.0
var _hurl_t := 7.0
var _roar_t := ROAR_EVERY
var _spat := -1
var _rage_t := INF
var _move_t := 3.0
var _lately: Array[StringName] = []
## Boulders in the air: {a, b, t, air, r, dmg, share, n}. t below 0: still in its fist. Every machine draws them, the host counts the bruises.
var _rocks: Array[Dictionary] = []
## The volley: {node, on, t, a, b, mark} for every boulder of it.
var _pelts: Array[Dictionary] = []; var _pelted := 0
var _dropped := 0; var _wet: Array[Vector3] = []; var _held: Node3D; var _rain_told := false
var _lump := 0.0
var _near := INF; var _near_t := 0.0
var _rings_told := 0
var _light: OmniLight3D
var _smash_t := 6.0
var _sun_n := 0; var _sun_t := 0.0; var _push_t := 0.0
var _party_t := 0.0; var _party_n := 0

func _init() -> void:
	kind = "colossus"; display_name = "The Colossus"; final_boss = true
	max_hp = HP; height = 32.0; radius = 8.0; base_speed = 4.4; tread = 0.0
	hide = 0.5; slow_take = 0.5; base_take = TOWERS; grit = 0.0; smash = 0.8

func _setup() -> void:
	for k: String in ["KneeL", "KneeR"]: weak_point(k, 2.0, Color("#ffb62e"), true, max_hp * KNEE, 2.0)
	weak_point("Heart", 2.5, Color("#ff2f4d"), false, max_hp * HEART, 2.4)
	weak_point("Eyes", 3.0, Color("#ffd23f"), false, 0.0, 1.6)
	weak_point("Crown", 3.0, Color("#ff7a2a"), false, 0.0, 2.0, false, 4.2)
	_light = OmniLight3D.new(); _light.omni_range = 34.0; _light.light_color = Color(1.0, 0.25, 0.2); _light.light_energy = 0.0
	(rig.get("Chest", self) as Node3D).add_child(_light); _light.position = Vector3(0, 0, -4)
	for k in PELT[2]:
		var n := Node3D.new(); n.name = "Pelt%d" % k; n.top_level = true; n.visible = false; add_child(n); n.add_child(ModelLib.make("props/rock_b", Vector3.ONE * 3.0)); n.get_child(0).scale *= 1.1
		var q := _sphere("Rock%d" % k, n, Vector3.ZERO, 2.1, 1.0, true, false); q.color = Color("#ff8a2e"); q.skin = [] as Array[MeshInstance3D]; _shine(q, q.color, false); _pelts.append({"node": n, "on": false, "t": 0.0, "a": Vector3.ZERO, "b": Vector3.ZERO, "mark": null})
	add_child(Slabs.of(self))
	if DisplayServer.get_name() != "headless": add_child(BossSight.of(self))

## Metres outside the area the Town Hall itself opens. Whatever relays add does not count. 0 inside.
func home_distance() -> float:
	if Game.build == null: return maxf(0.0, hall_distance() - 28.0)
	return maxf(0.0, Game.build.home_line() - global_position.z if Terrain.canyon() else hall_distance() - Game.build.hall_radius())
## Half the angle of its cone, PI for all the way around.
func sight_half() -> float: return lerpf(PI, CONE * 0.5, clampf(home_distance() / CONE_FROM, 0.0, 1.0))
func notices(q: Vector3) -> bool:
	var f := forward()
	return GroundWarn.in_cone(Vector2(q.x, q.z), Vector2(global_position.x, global_position.z), atan2(f.z, f.x), SIGHT, sight_half())
## Seconds somebody still counts after leaving the cone: getting out of the way of a blow must not cost the next shots.
const GRACE := 2.0
const BLIND := 1.0
var _saw := {}
## Host: do this player's shots hurt it?
func feels(peer: int) -> bool:
	var p: Node3D = Game.players.get(peer) if is_instance_valid(Game.players.get(peer)) else null
	if p == null or notices(p.global_position): return true
	return _t - float(_saw.get(peer, -99.0)) < GRACE
func _look_about() -> void:
	for id: int in Game.players: if is_instance_valid(Game.players[id]) and notices(Game.players[id].global_position): _saw[id] = _t
## The nearest player it notices.
func seen() -> Node3D:
	var best: Node3D = null; var bd := INF
	for id: int in Game.players:
		var p := DreadGate._target(id)
		if p == null or not notices(p.global_position): continue
		var d := _far(p.global_position)
		if d < bd: bd = d; best = p
	return best
## Is any player on their feet, wherever they are?
func anyone() -> bool: return prey(INF) != null

## -10% per broken knee, a quarter more when enraged: about as fast as somebody walks, never as fast as they run.
func pace() -> float: return 6.6
func nimble() -> float: return 1.8
func bite() -> float: return super() * BITE[phase]
func speed() -> float: return super() * pow(0.9, broken) * (1.25 if phase == 2 else 1.0) * (WADING if _near < WADE else 1.0)

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	took = 0.0
	if held() and src != HordeManager.Src.CHEAT: return false
	if part_name.begins_with("Rock"):
		var k := part_name.trim_prefix("Rock").to_int()
		if not dead and k < _pelts.size() and _pelts[k].on: _tell(&"smash", [k, (_pelts[k].node as Node3D).global_position])
		return false
	# A hit from where he cannot see you does 1 damage (owner's rule): whoever wants to hurt him has to stand in his light. See HudSight.
	if peer > 0 and src != HordeManager.Src.CHEAT and not _sunlit and not feels(peer):
		if not dead and amount > 0.0: took = BLIND; hp = maxf(1.0, hp - BLIND); dealt.hands += BLIND
		return false
	return super(amount, part_name, flags, src, peer)

## One good burst on the Crown. The bigger the crew, the less each of them has to bring.
func stagger_at() -> float: return 0.008 / (0.5 + 0.5 * maxi(1, Net.player_count()))
func stagger_time() -> float: return 2.6
## Down is a chance, not the end of him: at OPEN a strong gun took two thirds of his health while he lay there.
func open_mult() -> float: return 1.7
func kneel_time() -> float: return 4.2
func _staggered() -> void:
	_steady_t = 26.0; _hurl_t = maxf(_hurl_t, 3.0); _swat_t = maxf(_swat_t, 3.0)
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
	p.hp = max_hp * HEART; _lump += LUMP; do_act(&"kneel", global_position, 3.6)

## One bite of the Dawn Engine's blade.
func sunstruck(by_hand: bool) -> void:
	scorch(SUN_BY_HAND if by_hand else SUN)
	if dead: return
	if _t - _sun_t > 3.0: _sun_n = 0
	_sun_t = _t; _sun_n += 1
	if _sun_n >= SUN_HOLD and _t > _push_t and not busy(): _push_t = _t + SUN_GAP; do_act(&"dazed", global_position)

func luck() -> float: return roll.randf_range(LUCK.x, LUCK.y)
func _enrage() -> void:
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
	_swat_t -= dt; _slam_t -= dt; _shock_t -= dt; _smash_t -= dt; _hurl_t -= dt; _roar_t -= dt; _move_t -= dt; _leap_t -= dt
	if _rage_t == INF: _rage_t = _t + roll.randf_range(RAGE.x, RAGE.y)
	if phase == 1 and _t >= _rage_t: _enrage(); return
	if _roar_t <= 0.0: _roar_t = ROAR_EVERY * luck(); do_act(&"roar", global_position, 2.4); return
	var who := seen(); var stands := prey(INF); var to := Vector3.ZERO
	if who or stands == null: _seeks = false
	elif hall_distance() < REACH + 2.0: _seeks = true
	var low := BEANS_AT.filter(func(m: float) -> bool: return hp < max_hp * m).size()
	if _spat < 0: _spat = low  # Just up, or out of a saved game.
	if low > _spat and stands: _spat = low; do_act(&"erupt", (who if who else stands).global_position); return
	if who:
		_siege_t = SIEGE_AFTER; to = who.global_position; var d := _far(to)
		if _move_t <= 0.0 and d < HURL_REACH:
			# It looks at you first.
			if turn_to(to, dt, 2.2) > 0.4: return
			_go_for(who); return
	elif stands:
		_siege_t = SIEGE_AFTER
		if _seeks: to = stands.global_position
	else:
		_siege_t -= dt
		if hall_distance() < REACH:
			if turn_to(Vector3.ZERO, dt, 1.0) < 0.3 and _slam_t <= 0.0: _slam_t = 3.6; do_act(&"slam", Vector3.ZERO)
			return
		if _siege_t <= 0.0 and hall_distance() < SIEGE_REACH and hall_distance() > REACH + 4.0: _siege_t = SIEGE_EVERY; do_act(&"hurl", _hall); return
	if _smash_t <= 0.0 and hall_distance() > REACH + 8.0 and _wall_ahead(): _smash_t = SMASH_EVERY; do_act(&"slam", global_position + forward() * 12.0); return
	if _swat_t <= 0.0:
		var b := swat_target(radius + 7.0)
		if b: _swat_t = 5.5 if who == null else 12.0; do_act(&"swat", b.global_position); return
	# With nobody before it, it clears the guns that sting it.
	if stands and who == null and _hurl_t <= 0.0:
		var at := _throw_at(); _hurl_t = HURL_EVERY[phase]
		if at != Vector3.INF: do_act(&"hurl", at); return
	if bump(dt, INF, TRAMPLE * might): turn_to(to, dt, 0.4); return
	if who and _far(to) < STAND: turn_to(to, dt, 1.6); return
	advance(_around(to) if who or _seeks else to, speed(), dt)

func _far(q: Vector3) -> float: return Vector2(q.x - global_position.x, q.z - global_position.z).length()

## The way to somebody behind the Town Hall leads around it, on the side it is on already.
func _around(to: Vector3) -> Vector3:
	var me := Vector2(global_position.x, global_position.z); var at := Vector2(to.x, to.z); var way := at - me
	if way.length_squared() < 1.0: return to
	var near := me + way * clampf(-me.dot(way) / way.length_squared(), 0.0, 1.0)
	if near.length() >= ROUND - 2.0 or (at.length() < ROUND and me.length() > ROUND): _side = 0.0; return to
	# It makes up its mind once, or it sways in front of the hall for as long as somebody hides right behind it.
	if _side == 0.0: _side = 1.0 if me.cross(way) <= 0.0 else -1.0
	var out := me.normalized().rotated(_side * 0.6) * ROUND if me.length() > 0.5 else Vector2(0, -ROUND)
	return Vector3(out.x, to.y, out.y)

## One of its attacks for whoever stands there. Host only.
func _go_for(p: Node3D) -> void:
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length(); var can: Array[StringName] = []; var fresh: Array[StringName] = []
	for m: StringName in MOVES:
		if d < MOVES[m].x or d > MOVES[m].y or (m == &"leap" and _leap_t > 0.0): continue
		can.append(m)
		if not m in _lately: fresh.append(m)
	if can.is_empty(): return
	var from := fresh if not fresh.is_empty() else can; var a: StringName = from[roll.randi() % from.size()]
	if &"leap" in can and roll.randf() < 0.6: a = &"leap"
	if a == &"leap": _leap_t = LEAP_EVERY * luck()
	_lately.append(a)
	if _lately.size() > 2: _lately.pop_front()
	_move_t = GAP[phase] * luck(); do_act(a, _landing(p.global_position) if a == &"leap" else p.global_position, _takes(a))

## Seconds until it can go on: its blow, and a short breath after it.
func _takes(a: StringName) -> float:
	if a in [&"pelt", &"crush"]: return _long(a)
	return LONG[a] if phase == 2 and LONG.has(a) else maxf(float(ACTS[a][1]) + 0.9, float(ACTS[a][0]) - 0.6)
## Where a jump comes down: on the spot, but never on the Town Hall.
func _landing(q: Vector3) -> Vector3:
	q = Terrain.hold(q, 4.0); var me := Vector2(q.x, q.z)
	if me.length() < ROUND: me = (me.normalized() if me.length() > 0.5 else Vector2(global_position.x, global_position.z).normalized()) * ROUND
	return Vector3(me.x, Game.terrain.height_at(me.x, me.y) if Game.terrain else 0.0, me.y)
## Every machine flies it there.
func _tick_leap() -> void:
	if act != &"leap" or dead: return
	var u := smoothstep(0.0, 1.0, clampf((act_t - CROUCH) / (float(ACTS[&"leap"][1]) - CROUCH), 0.0, 1.0)); if u <= 0.0: return
	global_position.x = lerpf(_leap_from.x, act_to.x, u); global_position.z = lerpf(_leap_from.z, act_to.z, u); _last = global_position
## Its legs do not wait for its hands.
func _stride_on(dt: float) -> void:
	if not act in ON_THE_GO or not busy() or dead or not Net.is_host(): return
	var who := seen()
	if who == null or _far(who.global_position) < STAND + 3.0 or bump(dt, INF, TRAMPLE * might): return
	advance(_around(who.global_position), speed() * STRIDE, dt)
func _long(a: StringName) -> float: return float(ACTS[a][1]) + (PELT_GAP * PELT[phase] + 0.7 if a == &"pelt" else DROP_GAP[phase] * DROPS[phase] + 1.0)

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

func belly() -> Vector3: return global_position + forward() * radius * 0.95 + Vector3.UP * height * 0.36
var _bean_told := false
## Host: where they come down. All around it, on open ground and never on somebody's head.
func _spill() -> void:
	var h := Game.horde; var n := roundi(BEANS[phase] * clampf(Game.bosses.might_scale() if Game.bosses else 1.0, 0.5, 1.5) * (1.0 + 0.35 * (maxi(1, Net.player_count()) - 1)))
	n = mini(n, mini(BEANS_MOST - LavaSpout.count(), h.capacity_left() - 64)); var out := PackedVector2Array()
	for k in n:
		for tries in 8:
			var a := roll.randf() * TAU; var r := sqrt(roll.randf_range(13.0 * 13.0, 60.0 * 60.0)); var x := global_position.x + cos(a) * r; var z := global_position.z + sin(a) * r; var c := FlowField.cell_of(x, z)
			if not Terrain.inside(x, z, 3.0) or h.nav.block[c] != 0 or (tries < 6 and h.nav.border[c] == 1): continue
			if Game.players.values().any(func(q: Node3D) -> bool: return is_instance_valid(q) and Vector2(q.global_position.x - x, q.global_position.z - z).length() < 7.0): continue
			out.append(Vector2(x, z)); break
	if out.is_empty(): return
	_tell(&"beans", [belly(), out])
func told(what: StringName, args: Array) -> void:
	match what:
		&"beans": LavaSpout.spray(args[0], args[1])
		&"pelt":
			var o := _pelts[args[0]]; _put_down(args[0]); o.on = true; o.t = 0.0; o.b = args[1]; o.a = _fist(args[0] % 2 == 1); (o.node as Node3D).global_position = o.a
			o.mark = GroundWarn.disc(get_parent(), o.b, PELT_R, PELT_AIR); Audio.play_at(&"throw", o.a, 7.0, 0.55)
		&"rain":
			LavaRain.pour(self, args[0], args[1])
		&"smash":
			_put_down(args[0]); Audio.play_at(&"wall_break", args[1], 6.0, 0.9)
			if Game.fx: Game.fx.build_puff(args[1], Vector2.ONE * 3.0); Game.fx.explosion(args[1], 2.6, &"shell")
func _tell(what: StringName, args: Array) -> void:
	if Game.bosses and uid > 0: Game.bosses.host_event(&"ev_do", [uid, what, args])
	else: told(what, args)
func _fist(right: bool) -> Vector3:
	var n: String = "ForeR" if right else "ForeL"
	if not rig.has(n): return aim_point() + forward() * radius
	# The joint is the elbow; the hand is the far end of what hangs from it.
	if not _hands.has(n): var b := _own_box(rig[n]); _hands[n] = Vector3(b.get_center().x, b.position.y + b.size.y * 0.15, b.get_center().z)
	return (rig[n] as Node3D).global_transform * (_hands[n] as Vector3)
var _hands := {}
func _over_head() -> Vector3: return (_fist(false) + _fist(true)) * 0.5
## The boulder in its hands, until they close. Then the host lets it rain where the players are at that moment, again and again.
func _tick_crush() -> void:
	var at: float = ACTS[&"crush"][1]; var on := act == &"crush" and not dead
	var shows := on and act_t > 0.35 and act_t < at
	if shows and _held == null: _held = Node3D.new(); add_child(_held); _held.top_level = true; _held.name = "Held"; _held.add_child(ModelLib.make("props/rock_b", Vector3.ONE * 5.0))
	if _held: _held.visible = shows
	if shows: _held.global_position = _over_head() + Vector3.UP * 1.5 + forward() * 2.0; _held.scale = Vector3.ONE * 2.7 * smoothstep(0.35, 0.8, act_t)
	if not on: _dropped = 0; return
	if act_t < at or _dropped >= DROPS[phase] or act_t < at + DROP_GAP[phase] * _dropped: return
	if _dropped == 0:
		Audio.play_at(&"wall_break", _over_head(), 9.0, 0.6)
		if Game.fx: Game.fx.explosion(_over_head(), 7.0, &"fire"); Game.fx.shake(0.8, global_position)
		if not _rain_told and Game.hud: _rain_told = true; Game.hud.toast("Lava rain! Look down and stay out of the red", Color("#ff7a2e"))
	_dropped += 1
	if not Net.is_host(): return
	# Discs still lying there: x, z and when they are gone.
	_wet = _wet.filter(func(o: Vector3) -> bool: return o.z > _t); var out := PackedVector2Array()
	for id: int in Game.players:
		var q := DreadGate._target(id)
		if q == null: continue
		# It reads their way: the aimed ones come down where they will be if they simply go on. Whoever stands gets them on the head.
		var v: Vector3 = q.get(&"velocity") if q.get(&"velocity") != null else Vector3.ZERO; var go := Vector2(v.x, v.z).limit_length(LEAD) * LavaRain.AIR
		var spot := Terrain.hold(q.global_position + Vector3(go.x, 0, go.y), 1.0); var c := Vector2(spot.x, spot.z)
		if _dropped % 3 == 1 and out.size() < STREAKS_MOST: out.append(c); _wet.append(Vector3(c.x, c.y, _t + LavaRain.AIR))
		for k in STREAKS:
			for tries in 12:
				var p := c.lerp(Vector2(q.global_position.x, q.global_position.z), 0.4) + Vector2.from_angle(roll.randf() * TAU) * sqrt(roll.randf()) * RAIN_FAR
				if out.size() >= STREAKS_MOST or not Terrain.inside(p.x, p.y, 1.0) or _wet.any(func(o: Vector3) -> bool: return Vector2(o.x, o.y).distance_to(p) < LavaRain.R * 2.0 + 1.05): continue
				out.append(p); _wet.append(Vector3(p.x, p.y, _t + LavaRain.AIR)); break
	if not out.is_empty(): _tell(&"rain", [_over_head(), out])
func _put_down(k: int) -> void:
	var o := _pelts[k]; o.on = false; (o.node as Node3D).visible = false; set_weak("Rock%d" % k, false)
	if is_instance_valid(o.mark): o.mark.queue_free()
	o.mark = null
## Every machine flies them; the host picks for each, as it leaves the hand, one of those it notices, or whoever is nearest.
func _tick_pelts(dt: float) -> void:
	if act != &"pelt" or dead: _pelted = 0
	elif Net.is_host() and _pelted < PELT[phase] and act_t >= float(ACTS[&"pelt"][1]) + PELT_GAP * _pelted:
		var all: Array[Node3D] = []
		for id: int in Game.players: var q := DreadGate._target(id); if q and notices(q.global_position): all.append(q)
		var one: Node3D = all[_pelted % all.size()] if not all.is_empty() else prey(INF)
		if one:
			# Every other one a little ahead of somebody who runs.
			var v: Vector3 = one.get(&"velocity") if one.get(&"velocity") != null else Vector3.ZERO; var to := Terrain.hold(one.global_position + (v * Vector3(1, 0, 1)).limit_length(7.0) * (0.7 if _pelted % 2 else 0.0), 1.0)
			to.y = Game.terrain.height_at(to.x, to.z) if Game.terrain else 0.0; _tell(&"pelt", [_pelted, to])
		_pelted += 1
	for k in _pelts.size():
		var o := _pelts[k]; var n: Node3D = o.node
		if n.visible != o.on: n.visible = o.on
		if bool(part("Rock%d" % k).on) != bool(o.on): set_weak("Rock%d" % k, o.on)
		if not o.on: continue
		if dead: _put_down(k); continue
		o.t += dt; var u: float = o.t / PELT_AIR
		if u < 1.0: n.global_position = (o.a as Vector3).lerp(o.b, u) + Vector3.UP * sin(u * PI) * 7.0; n.rotation = Vector3(o.t * 5.0, o.t * 2.0, 0); continue
		_put_down(k)
		# A small bang: ten of them right before somebody's nose must not blind them.
		if Game.fx: Game.fx.explosion(o.b, 1.6, &"shell"); Game.fx.build_puff(o.b, Vector2.ONE * 2.5); Game.fx.shake(0.45, o.b)
		Audio.play_at(&"wall_break", o.b, 7.0, 0.8); wreck_area(o.b, PELT_R, 700.0 * might); maul((o.b as Vector3) + Vector3.UP, PELT_R, 0.35)

## A gun in reach, for a boulder on the way.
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
## Out of its hand and through the air. late: seconds until this one leaves.
func _throw(to: Vector3, air: float, r: float, dmg: float, share: float, late := 0.0) -> void:
	var rock: Node3D = ModelLib.make("props/rock_c", Vector3.ONE * 3.0); rock.top_level = true; get_parent().add_child(rock); rock.scale = Vector3.ONE * 1.8 * r / HURL_R
	var from: Vector3 = (rig["ForeR" if to_local(to).x >= 0.0 else "ForeL"] as Node3D).global_position if rig.has("ForeR") and rig.has("ForeL") else aim_point() + forward() * radius
	rock.global_position = from; rock.visible = late <= 0.0; _rocks.append({"a": from, "b": to, "t": -late, "air": air, "r": r, "dmg": dmg, "share": share, "n": rock})
func _exit_tree() -> void:
	for o in _rocks: if is_instance_valid(o.n): o.n.queue_free()
	_rocks.clear(); for k in _pelts.size(): _put_down(k)

## Something of ours stands within its arms: both fists come down on the line.
func _wall_ahead() -> bool:
	if Game.build == null: return false
	for b: Building in Game.build.in_radius(global_position + forward() * (radius + 5.0), 7.0):
		if not b.dead and not b.data.walkable: return true
	return false

func _physics_process(dt: float) -> void:
	super(dt)
	if standing(): return
	_tick_leap(); _stride_on(dt); _fly_rocks(dt); _tick_pelts(dt); _tick_crush(); _look_ahead(dt)
	# Every windup bares the Crown, on every machine. Enraged it never covers it again.
	var bare := not dead and (phase == 2 or _open_guard())
	if bool(part("Crown").get("on", bare)) != bare: set_weak("Crown", bare)
	if not dead and not held() and Net.is_host():
		_look_about()
		if _lump > 0.0: var share := _lump; _lump = 0.0; scorch(share)
	if dead: _party(dt)
	_open_ribs = move_toward(_open_ribs, 1.0 if phase == 2 or bool(part("Heart").get("on", false)) or (act == &"rip" and act_t > 1.45) else 0.0, dt * 4.0)
	_light.light_energy = maxf(_open_ribs * (2.0 + 1.5 * maxf(0.0, sin(_t * 5.5))), 7.0 * (smoothstep(0.0, 1.5, act_t) - smoothstep(1.8, 3.2, act_t)) if act == &"erupt" else 0.0)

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
			if a == &"roar" and _t < 1.0: Audio.play(&"boss_appear")
			else: Audio.play_at(&"colossus_roar", aim_point(), 8.0, 1.0 if a != &"rage" else 1.2)
			if a == &"roar" and _t < 1.0: Moment.play.call_deferred("giant")  # The first one: it has just stood up.
		&"kneel": Audio.play_at(&"colossus_hurt", aim_point(), 6.0)
		&"die": Audio.play(&"boss_die")
		&"erupt": Audio.play_at(&"colossus_hurt", aim_point(), 7.0, 0.7)
		&"swat":
			blow_disc(act_to, SWAT_R, float(ACTS[a][1]), 1500.0, 0.55)
		&"slam":
			var at := global_position + _flat(act_to - global_position) * (radius + 4.0)
			blow_disc(at, SLAM_R, float(ACTS[a][1]), 1500.0, 0.6)
			# Enraged the ground passes it on.
			if phase == 2: blow_ring(global_position, SHOCK_REACH * 0.8, 1.5, float(ACTS[a][1]) + AGAIN, 200.0, 0.4, float(ACTS[a][1]))
		&"sweep":
			for w in phase: blow_cone(act_to, SWEEP_R + 5.0 * w, SWEEP_HALF, float(ACTS[a][1]) + AGAIN * w, 900.0, 0.55, GroundWarn.RED, float(ACTS[a][1]) * w)
		&"leap":
			_leap_from = global_position; blow_disc(act_to, LEAP_R, float(ACTS[a][1]), 1500.0, 0.6)
			# Enraged the ground passes it on. Jump.
			if phase == 2: blow_ring(act_to, SHOCK_REACH * 0.7, 1.3, float(ACTS[a][1]) + AGAIN, 200.0, 0.4, float(ACTS[a][1]))
		&"crack": _cracks()
		&"barrage": _barrage()
		&"hurl":
			var to := act_to
			blow(float(ACTS[a][1]), [GroundWarn.disc(get_parent(), to, HURL_R, float(ACTS[a][1]) + HURL_AIR)], func() -> void:
				_throw(to, HURL_AIR, HURL_R, 1500.0, 0.55))
			if to.distance_to(_hall) < 3.0: _siege_until = _t + float(ACTS[a][1]) + HURL_AIR + 0.3
			if to.distance_to(_hall) < 3.0 and _t - _siege_told > 40.0:
				_siege_told = _t
				if Game.hud: Game.hud.toast("Nobody is standing: it goes for the Town Hall", Color("#e8423a"))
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
		&"erupt":
			var at := belly(); Audio.play_at(&"rib_open", at, 7.0, 0.8); Audio.play_at(&"explosion_big", at, 5.0, 0.75)
			if Game.fx: Game.fx.explosion(at, 8.0, &"fire"); Game.fx.shake(1.0, at)
			if not _bean_told and Game.hud: _bean_told = true; Game.hud.toast("Lava beans! All of them run at you", Color("#ff7a2e"))
			if Net.is_host(): _spill()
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
	# A foot this size does not go around things. But the hall is not what it wants while somebody stands.
	if Game.build: Game.build.damage_area(at, 4.0, 160.0 * might * smash, &"boss", Game.build.town_hall if anyone() else null)
	if Game.horde:
		for i in Game.horde.in_radius(at, 5.5): Game.horde.push(i, (Game.horde.px[i] - at.x) * 2.5, (Game.horde.pz[i] - at.z) * 2.5)
