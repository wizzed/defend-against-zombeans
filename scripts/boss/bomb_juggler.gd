class_name BombJuggler extends BigEnemy
## Keeps its distance and throws bombs: up over its head they go round first, then one after the other they fly, bounce once and lie
## there with a short fuse. Where each goes off is painted from the moment it leaves the hand. Every bomb can be shot, by any gun of a
## player, wherever it is, and goes off there and then. Beside the Juggler that costs it a good part of its health and it sees stars.
## So: shoot them while it still juggles. Whoever comes close is stamped at (a ring to jump), and it backs away.
##
## The bombs are hit spheres of its own ("Bomb0"...), so every machine aims at them like at any weak spot. Their way follows from where
## the volley was aimed. Only the host decides that one was shot.
const STAND := 24.0
const REACH := 40.0
const SHY := 15.0
const NEAREST := 11.0
const SMASH_NEAR := 10.0
const SMASH_R := 15.0
const SMASH_EVERY := 9.0
const EVERY := 5.2
const MOST := 5
## From this many kills on it throws one more, and from the second on another.
const MORE_AT: Array[int] = [60_000, 250_000]
const GAP := 0.22
const FLY := 1.15
const HOP := 0.65
const FUSE := 0.6
const BOOM_R := 4.2
## A bomb that goes off this near takes this share of its health, once for each volley.
const BESIDE := 8.0
const BACKFIRE := 0.1
const STUN := 3.6
const RED := Color("#ff4a5a")

var _volley_t := 2.5
var _smash_t := 3.0
var _turn := false
## One for each slot: {node, on, t (seconds since it left the hand, negative before), a, m, b, mark}
var _bombs: Array[Dictionary] = []
var _burnt := false
var _spark := 0.0

func _init() -> void:
	kind = "juggler"; display_name = "Bomb Juggler"
	max_hp = 12000.0; height = 8.6; radius = 1.9; base_speed = 2.8; grit = 52.0
	loot = {"pay": 1.15}

func _setup() -> void:
	weak_point("Eyes", 2.0, Color("#ff8ad0"), true, 0.0, 0.6)
	for k in MOST:
		var n := Node3D.new(); n.name = "Throw%d" % k; n.top_level = true; n.visible = false; add_child(n)
		n.add_child(ModelLib.make("boss/bomb", Vector3.ONE * 1.4))
		var p := _sphere("Bomb%d" % k, n, Vector3.ZERO, 1.0, 1.0, true, false); p.color = RED; p.skin = [] as Array[MeshInstance3D]; _shine(p, RED, false)
		_bombs.append({"node": n, "on": false, "t": 0.0, "a": Vector3.ZERO, "m": Vector3.ZERO, "b": Vector3.ZERO, "mark": null})

# ---------------------------------------------------------------- what it wants

func _think(dt: float) -> void:
	_volley_t -= dt; _smash_t -= dt
	var p := prey(REACH); var b := _aim(); var far := p.global_position.distance_to(global_position) if p else INF
	var gap := b.edge_distance(global_position) if b else hall_distance()
	if _smash_t <= 0.0 and (far < SMASH_NEAR or _crowded()): _smash_t = SMASH_EVERY; do_act(&"smash", p.global_position if far < SMASH_NEAR else global_position); return
	if _volley_t <= 0.0:
		if p and (_turn or b == null or gap > REACH):
			_turn = false; _volley_t = EVERY
			var v: Vector3 = p.get(&"velocity") if p.get(&"velocity") != null else Vector3.ZERO
			do_act(&"juggle", p.global_position + (v * Vector3(1, 0, 1)).limit_length(6.0)); return
		if b and gap < REACH: _turn = true; _volley_t = EVERY; do_act(&"juggle", b.global_position); return
	if p and far < SHY and _back(p.global_position, dt): return
	var to := b.global_position if b else Vector3.ZERO
	if gap > STAND:
		if not bump(dt, 200.0 * might, 200.0 * might): advance(to, speed(), dt)
		else: turn_to(to, dt)
	else: turn_to(p.global_position if p and (_turn or far < STAND) else to, dt)

## Nearest building it can throw at without hurting itself. The Town Hall when there is none.
func _aim() -> Building:
	if Game.build == null: return null
	var b: Building = Game.build.nearest(global_position, 60.0, func(x: Building) -> bool: return not x.dead and not x.data.walkable and x.data.kind != "siren" and not x.get_meta(&"dim", false) and x.edge_distance(global_position) > NEAREST and not (x.data.kind == "dawn" and Game.bosses and Game.bosses.sun_spared()))
	return b if b else Game.build.town_hall
## Something stands where it wants to stand.
func _crowded() -> bool:
	if Game.build == null: return false
	return Game.build.nearest(global_position, NEAREST, func(x: Building) -> bool: return not x.dead and not x.data.walkable and x.data.kind != "siren" and not x.get_meta(&"dim", false)) != null

## A few steps back, face to the guest. False with its back to the wall.
func _back(from: Vector3, dt: float) -> bool:
	if turn_to(from, dt, 1.6) > 0.8: return true
	var to := global_position - forward() * speed() * 0.8 * dt
	if not Terrain.inside(to.x, to.z, 6.0) or (Terrain.canyon() and to.z < ENTRY_Z): return false
	if Game.build and Game.build.nearest(to, radius + 2.0, func(x: Building) -> bool: return not x.dead and not x.data.walkable) != null: return false
	global_position = to
	return true

func _provoked() -> void: _volley_t = 0.0
func _open_guard() -> bool: return act == &"juggle" and not _landed

# ---------------------------------------------------------------- bombs

func count() -> int: return 3 + MORE_AT.filter(func(n: int) -> bool: return GameState.kills >= n).size()
## Where they go off: one on the spot, the others around it with room between them.
func _spots() -> Array[Vector3]:
	var on := _flat(act_to - global_position); var side := on.cross(Vector3.UP); var out: Array[Vector3] = []
	for o: Vector2 in [Vector2.ZERO, Vector2(9.0, 1.5), Vector2(-9.0, 1.5), Vector2(4.5, -8.0), Vector2(-4.5, 9.5)]:
		var q := Terrain.hold(act_to + side * o.x + on * o.y, 2.0); q.y = _floor(q); out.append(q)
	return out
static func _floor(q: Vector3) -> float: return Game.terrain.height_at(q.x, q.z) if Game.terrain else 0.0

func _begin(a: StringName) -> void:
	match a:
		&"smash": blow_ring(global_position, SMASH_R, 1.0, float(ACTS[a][1]), 240.0, 0.35)
		&"juggle":
			_burnt = false; var spots := _spots(); var n := count(); act_len = maxf(act_len, float(ACTS[a][1]) + GAP * n + 0.6)
			for k in n:
				var o := _bombs[k]; var wait := float(ACTS[a][1]) + GAP * k
				_put_out(k); o.on = true; o.t = -wait; o.b = spots[k]; o.m = (global_position.lerp(spots[k], 0.68)) + global_basis.x * (1.5 if k % 2 else -1.5); o.m.y = _floor(o.m); o.a = _hand(k)
				o.mark = GroundWarn.disc(get_parent(), o.b, BOOM_R, wait + FLY + HOP + FUSE).later(wait); (o.node as Node3D).global_position = o.a
			Audio.play_at(&"sapper_fuse", aim_point(), 0.0, 0.9)
		&"dazed", &"kneel", &"die":
			# What it still holds goes out as it falls, and with it everything else when it dies.
			for k in MOST:
				if _bombs[k].on and (_bombs[k].t < 0.0 or a == &"die"): _fizzle(k)

## Round and round over its head, one after the other.
func _hand(k: int) -> Vector3:
	var u := _t * 0.95 + float(k) / count(); var w := fposmod(u, 1.0) * TAU
	return global_position + Vector3.UP * (height * 0.86 + 1.5 + 1.7 * sin(w)) + global_basis.x * cos(w) * 2.3 + forward() * 1.4

func _tick_bombs(dt: float) -> void:
	for k in MOST:
		var o := _bombs[k]; var n: Node3D = o.node
		if n.visible != o.on: n.visible = o.on
		if part("Bomb%d" % k).on != o.on: set_weak("Bomb%d" % k, o.on)
		if not o.on: continue
		o.t += dt; n.rotate_object_local(Vector3.RIGHT, dt * 6.0) if o.t < FLY + HOP else n.set_rotation(Vector3.ZERO)
		var t: float = o.t
		if t < 0.0: o.a = _hand(k); n.global_position = o.a
		elif t < FLY: n.global_position = (o.a as Vector3).lerp(o.m + Vector3.UP * 0.7, t / FLY) + Vector3.UP * sin(t / FLY * PI) * 5.0
		elif t < FLY + HOP:
			var u := (t - FLY) / HOP
			if t - dt < FLY: Audio.play_at(&"grenade_bounce", o.m, 4.0, 0.7)
			n.global_position = (o.m as Vector3).lerp(o.b, u) + Vector3.UP * (0.7 + sin(u * PI) * 2.6)
		elif t < FLY + HOP + FUSE: n.global_position = (o.b as Vector3) + Vector3.UP * 0.7; n.scale = Vector3.ONE * (1.0 + 0.18 * absf(sin(t * 22.0)))
		else: _boom(k)
	_spark -= dt
	if _spark <= 0.0 and Game.fx:
		_spark = 0.08
		for o in _bombs: if o.on: Game.fx.puff((o.node as Node3D).global_position + Vector3.UP * 1.1, Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)), 0.16, Color("#ffd27a"), 0.35, 1.5)

func _put_out(k: int) -> void:
	var o := _bombs[k]; o.on = false; (o.node as Node3D).visible = false; (o.node as Node3D).scale = Vector3.ONE; set_weak("Bomb%d" % k, false)
	if is_instance_valid(o.mark): o.mark.queue_free()
	o.mark = null
func _fizzle(k: int) -> void:
	if Game.fx: Game.fx.puff((_bombs[k].node as Node3D).global_position, Vector3.UP * 2.0, 0.7, Color("#8a879c"), 1.0)
	_put_out(k)

## Its time is up, on every machine by its own clock. The host deals the damage.
func _boom(k: int) -> void:
	var at: Vector3 = _bombs[k].b; _put_out(k); strike(at, BOOM_R, 520.0, 0.4)
	if Net.is_host() and _beside(at): _backfire(0)
func _beside(at: Vector3) -> bool: return Vector2(at.x - global_position.x, at.z - global_position.z).length() < BESIDE

## Shot. Host only: every machine hears where, and whoever stands around it (zombeans, not players) gets it.
func _shot(k: int, peer: int) -> void:
	if not _bombs[k].on: return
	var at := (_bombs[k].node as Node3D).global_position; _pop(k, at)
	if _beside(at): _backfire(peer)
	if Game.horde and not dead: Game.horde.damage_area(at, BOOM_R, 150.0 * BossManager.mini_growth(), HordeManager.Src.BLAST, peer)
func _pop(k: int, at: Vector3) -> void:
	if Game.bosses and uid > 0: Game.bosses.host_event(&"ev_do", [uid, &"pop", [k, at]])
	else: told(&"pop", [k, at])
func told(what: StringName, args: Array) -> void:
	if what != &"pop" or args[0] < 0 or args[0] >= MOST: return
	_put_out(args[0]); Audio.play_at(&"explosion_medium", args[1], 3.0)
	if Game.fx: Game.fx.explosion(args[1], BOOM_R, &"fire"); Game.fx.shake(0.4, args[1])

## One went off next to it, and so does everything it still has about it.
func _backfire(peer: int) -> void:
	for k in MOST: if _bombs[k].on and _beside((_bombs[k].node as Node3D).global_position): _pop(k, (_bombs[k].node as Node3D).global_position)
	if _burnt or dead: return
	_burnt = true; struck = true
	var share := BACKFIRE / (OPEN if opened() else 1.0)
	if peer > 0: super.take_damage(max_hp * share / hide, "", 0, HordeManager.Src.PLAYER, peer)
	else: scorch(share)
	if dead: return
	if _steady_t <= 0.0: _steady_t = 10.0; _poise = 0.0; do_act(&"dazed", global_position, STUN)

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	if not part_name.begins_with("Bomb"): return super(amount, part_name, flags, src, peer)
	took = 0.0
	if not dead and not held() and amount > 0.0: _shot(clampi(part_name.trim_prefix("Bomb").to_int(), 0, MOST - 1), peer)
	return dead

func _land(a: StringName) -> void: if a == &"juggle": Audio.play_at(&"throw", aim_point(), 6.0, 0.6)

func _physics_process(dt: float) -> void:
	super(dt)
	if not standing(): _tick_bombs(dt)
func _exit_tree() -> void: for k in _bombs.size(): _put_out(k)

func _pose(a: StringName, u: float) -> void:
	if a != &"juggle": super(a, u); return
	var t := act_t; var at: float = ACTS[a][1]; var end := at + GAP * count(); var k := ramp(t, 0.0, 0.35) * (1.0 - ramp(t, end + 0.2, act_len)); var go := ramp(t, at - 0.1, at)
	# Up, down, up, down, and then each hand throws in turn.
	var beat := sin(t * (6.0 if t < at else TAU / GAP * 0.5))
	for s: float in [-1.0, 1.0]:
		var e := "L" if s < 0.0 else "R"; want("Arm" + e, Vector3((1.5 + 0.35 * s * beat + 0.7 * go) * k, 0, s * 0.25 * k)); want("Fore" + e, Vector3((0.9 - 0.45 * s * beat - 0.6 * go) * k, 0, 0))
	want("Body", Vector3((0.14 - 0.3 * go) * k, 0.12 * beat * k, 0)); want("Head", Vector3((0.4 - 0.45 * go) * k, 0, 0.1 * beat * k)); want("Root", Vector3.ZERO, Vector3(0, 0.12 * absf(beat) * k, 0))
