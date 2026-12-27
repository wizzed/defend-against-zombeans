class_name PokerBean extends BigEnemy
## The one with the cards. He keeps a few steps away and deals: cards fly along painted lanes. Every so often he sends little ones,
## cards themselves, at the players. And he shuffles: a cloud, and there are several of him, all alike, in places drawn by lot. The
## health bar is covered, and nothing on the screen or the radar tells them apart. Only a hit does: the real one takes far less
## than the others, and the numbers are true. Whoever keeps shooting him calls his bluff: the others fold, he sees stars. A wrong one
## that falls bursts into little ones. Wait too long and all the wrong ones do.
## The others are PokerBeans too (fake), so they move, deal and stamp the same way. Only the host knows who is who by heart.
const STAND := 18.0
const NEAR := 13.0
const REACH := 42.0
const SMASH_NEAR := 9.0
const SMASH_R := 15.0
const SMASH_EVERY := 9.0
const DEAL_EVERY := 5.0
## Several of him deal more slowly, each.
const DEAL_MANY := 1.8
const LANE_FAR := 40.0
const LANE_HALF := 1.25
const LANE_STEP := 0.3
const FLY := 0.32
## Kills from which on he deals five cards, and brings three and six more little ones.
const FIVE_AT := 60_000
const MORE_AT: Array[int] = [60_000, 250_000]
## Two wrong ones, always: more were too many (user).
const FAKES := 2
## Health of a wrong one, as a share of his. How hard they hit buildings.
const FAKE_HP := 0.075
const FAKE_FISTS := 0.5
## What gets through to him while he hides, and how much of his health it takes to call him.
const HIDDEN := 0.35
const CALLED := 0.035
## Towers may shoot whom they like, but it is the players who find him.
const TOWERS := 0.25
const FIRST := 5.0
const TRICK_EVERY := 15.0
const HIDES := 17.0
const STARS := 4.5
const APART := 7.5
const CREW_EVERY := 13.0
const GOLD := Color("#ffd65a")
const FELT := Color("#2fe08a")

var fake := false
## A wrong one: uid of the real one. Host only.
var of := 0
var _deal_t := 2.5
var _smash_t := 3.0
var _crew_t := 9.0
## Until he shuffles, counted only while there is one of him. How long he has been hiding.
var _trick_t := FIRST
var _up_t := 0.0
## Damage by players' hands since he hides.
var _caught := 0.0
var _turn := false
var _cards: Array[Dictionary] = []

func _init() -> void:
	kind = "poker"; display_name = "Poker Bean"
	max_hp = 13000.0; height = 8.2; radius = 1.95; base_speed = 2.7; grit = 50.0
	loot = {"pay": 1.2}

func decoy() -> bool: return fake
func role() -> String: return "poker_fake" if fake else kind
## Is there more than one to choose from right now? The same on every machine.
static func trick() -> bool:
	return Game.bosses != null and Game.bosses.active.any(func(x: BigEnemy) -> bool: return x is PokerBean and x.fake and not x.dead)
func fakes() -> Array: return Game.bosses.active.filter(func(x: BigEnemy) -> bool: return x is PokerBean and x.fake and x.of == uid and not x.dead) if Game.bosses else []
func hiding() -> bool: return not fake and _up_t > 0.0

func _setup() -> void:
	weak_point("Eyes", 2.0, GOLD, true, 0.0, 0.6, true, 0.8)
	if not fake: return
	loot = {}; struck = true; grit = 0.0
	# As angry as he is, or the calm ones would be the wrong ones.
	if Game.bosses: for x: BigEnemy in Game.bosses.active: if x is PokerBean and not x.fake and x.furious: furious = true

## The wrong ones step out of the cloud, not out of a gate.
func _enter() -> void: if not fake: super()

# ---------------------------------------------------------------- what he wants

func _think(dt: float) -> void:
	_deal_t -= dt; _smash_t -= dt
	var p := prey(REACH); var far := p.global_position.distance_to(global_position) if p else INF
	var b := _aim(); var gap := b.edge_distance(global_position) if b else hall_distance()
	if _smash_t <= 0.0 and (far < SMASH_NEAR or _crowded()): _smash_t = SMASH_EVERY; do_act(&"smash", global_position); return
	if not fake and not hiding():
		_trick_t -= dt; _crew_t -= dt
		if _trick_t <= 0.0: _trick_t = TRICK_EVERY; do_act(&"shuffle", global_position); return
		if _crew_t <= 0.0 and p: _crew_t = CREW_EVERY; do_act(&"pocket", p.global_position); return
	if _deal_t <= 0.0:
		var every := DEAL_EVERY * (DEAL_MANY if fake or hiding() else 1.0) * roll.randf_range(0.85, 1.15)
		if p and (_turn or b == null or gap > REACH * 0.8):
			_turn = false; _deal_t = every; var v: Vector3 = p.get(&"velocity") if p.get(&"velocity") != null else Vector3.ZERO
			do_act(&"deal", p.global_position + (v * Vector3(1, 0, 1)).limit_length(5.0)); return
		if b and gap < REACH * 0.8: _turn = true; _deal_t = every; do_act(&"deal", b.global_position); return
	if p and far > NEAR: _go(p.global_position, dt); return
	if p: turn_to(p.global_position, dt, 1.6); return
	if gap > STAND: _go(b.global_position if b else Vector3.ZERO, dt)
	else: turn_to(b.global_position if b else Vector3.ZERO, dt)
func _go(to: Vector3, dt: float) -> void:
	if bump(dt, 200.0 * might, 200.0 * might): turn_to(to, dt)
	else: advance(to, speed(), dt)

func _aim() -> Building:
	if Game.build == null: return null
	var b: Building = Game.build.nearest(global_position, 60.0, func(x: Building) -> bool: return _solid(x) and not (x.data.kind == "dawn" and Game.bosses and Game.bosses.sun_spared()))
	return b if b else Game.build.town_hall
func _crowded() -> bool: return Game.build != null and Game.build.nearest(global_position, radius + 6.0, _solid) != null
static func _solid(x: Building) -> bool: return not x.dead and not x.data.walkable and x.data.kind != "siren" and not x.get_meta(&"dim", false)

## A hit in the eyes stops the shuffle, the call and the deal, as long as there is only one of him.
func _open_guard() -> bool: return not fake and not hiding() and act in [&"shuffle", &"pocket", &"deal"] and not _landed
func _staggered() -> void: _trick_t = maxf(_trick_t, 8.0)
func _provoked() -> void: _trick_t = 0.0

func _physics_process(dt: float) -> void:
	# Furious in the middle of it would be a tell.
	if hiding(): _alive = minf(_alive, FURY_AT - 0.5)
	super(dt)
	if standing(): return
	if not dead: _tick_cards(dt)
	if fake or not Net.is_host() or dead or not hiding(): return
	if asleep: return
	_up_t += dt
	if fakes().is_empty(): _show(false)
	elif _up_t > HIDES: _show(false, true)

# ---------------------------------------------------------------- the trick

## Everyone in a place of their own, him included. Host only.
func _split() -> void:
	if Game.bosses == null: return
	var at := _places(FAKES + 1)
	if at.size() < 2: return
	GameState.mix(at, roll); _up_t = 0.01; _caught = 0.0
	Game.bosses.host_event(&"ev_do", [uid, &"place", [at[0], rotation.y]])
	for k in range(1, at.size()):
		var x := Game.bosses.spawn_decoy(self, at[k], FAKE_HP, FAKE_FISTS) as PokerBean
		x.of = uid; x._deal_t = roll.randf_range(1.5, 6.0); x._smash_t = roll.randf_range(2.0, 5.0); x._turn = roll.randf() < 0.5; x._slow_v = _slow_v; x._slow_t = _slow_t; x.do_act(&"flourish", at[k])
	_deal_t = roll.randf_range(1.5, 6.0); _smash_t = maxf(_smash_t, roll.randf_range(2.0, 5.0)); do_act(&"flourish", at[0])

func _places(n: int) -> Array[Vector3]:
	var all: Array[Vector3] = []; var turn := roll.randf() * TAU; var out: Array[Vector3] = []
	for r: float in [0.0, 9.0, 16.0, 23.0]:
		var many := maxi(1, int(r * 0.9))
		for k in many:
			var q := global_position + Vector3(cos(turn + TAU * k / many), 0, sin(turn + TAU * k / many)) * r
			if r > 0.0 and not _free(q): continue
			q.y = Game.terrain.height_at(q.x, q.z) if Game.terrain else 0.0; all.append(q)
	for q in all:
		if out.size() < n and out.all(func(o: Vector3) -> bool: return Vector2(o.x - q.x, o.z - q.z).length() > APART): out.append(q)
	return out
func _free(q: Vector3) -> bool:
	if not Terrain.inside(q.x, q.z, 4.0) or (Terrain.canyon() and q.z < ENTRY_Z): return false
	if Game.horde and Game.horde.nav.block[FlowField.cell_of(q.x, q.z)] != 0: return false
	if Game.build and Game.build.nearest(q, radius + 1.5, _solid) != null: return false
	for id: int in Game.players: if is_instance_valid(Game.players[id]) and Game.players[id].global_position.distance_to(q) < 6.0: return false
	return true

## The cards are on the table. called: somebody found him. late: nobody did, and every wrong one sends its little ones. Host only.
func _show(called: bool, late := false) -> void:
	_up_t = 0.0; _caught = 0.0; _trick_t = TRICK_EVERY; _crew_t = maxf(_crew_t, 5.0)
	for x: PokerBean in fakes(): x._fold(late)
	if Game.bosses: Game.bosses.host_event(&"ev_do", [uid, &"shown", [called, late]])
	if called: struck = true; _steady_t = 8.0; _poise = 0.0; do_act(&"dazed", global_position, STARS)

func _fold(burst: bool) -> void:
	if dead: return
	if burst: _crew(4)
	if Game.bosses: Game.bosses.host_event(&"ev_leave", [uid])
	else: die()

func told(what: StringName, args: Array) -> void:
	match what:
		&"place":
			_cloud(); global_position = args[0]; rotation.y = args[1]; _net_pos = args[0]; _net_yaw = args[1]; _last = args[0]; _cloud()
		&"shown":
			if Game.hud and args[0]: Game.hud.toast("You called his bluff! Shoot him now", GOLD)
			elif Game.hud and args[1]: Game.hud.toast("Nobody found him. Here come the little ones", UI.RED)
			if args[0]: Audio.play_at(&"critical", aim_point(), 6.0, 0.8)
		&"crew": PokerCrew.join(args[0])

func die() -> void:
	if dead: return
	for o in _cards: if is_instance_valid(o.n): o.n.queue_free()
	_cards.clear()
	# With him go the others, and nobody comes out of them.
	if not fake and Net.is_host(): _up_t = 0.0; for x: PokerBean in fakes(): x._fold(false)
	super()
	if fake: act_len = 0.4; model.visible = false; _cloud(); Audio.play_at(&"throw", aim_point(), 4.0, 0.8)

func _felled(peer: int) -> void:
	if fake: _fold(true)
	else: super(peer)

func take_damage(amount: float, part_name := "", flags := 0, src := 0, peer := 0) -> bool:
	var sure := src == HordeManager.Src.CHEAT
	if not sure and peer <= 0 and not _sunlit and fake: amount *= TOWERS
	if not sure and hiding(): amount *= HIDDEN
	var fell := super(amount, part_name, flags, src, peer)
	if not fell and not fake and hiding() and peer > 0 and not sure:
		_caught += took
		if _caught >= max_hp * CALLED: _show(true)
	return fell and not fake

# ---------------------------------------------------------------- what he does

func _begin(a: StringName) -> void:
	match a:
		&"smash": blow_ring(global_position, SMASH_R, 1.0, float(ACTS[a][1]), 230.0, 0.35)
		&"shuffle": Audio.play_at(voice(), aim_point(), 0.0, 1.25)
		&"deal": _lay()

## The lanes. The cards are in the air when the paint is full.
func _lay() -> void:
	var dir := _flat(act_to - global_position); var from := global_position; var after: float = ACTS[&"deal"][1]; var lanes: Array[Vector3] = []; var n := 5 if GameState.kills >= FIVE_AT else 3
	for k in n: lanes.append(dir.rotated(Vector3.UP, (k - (n - 1) * 0.5) * LANE_STEP))
	var marks := lanes.map(func(l: Vector3) -> GroundWarn: return GroundWarn.lane(get_parent(), from + l * 2.5, from + l * LANE_FAR, LANE_HALF, after + FLY * 0.5))
	blow(after + FLY * 0.5, marks, func() -> void:
		var a := Vector2(from.x, from.z)
		var inside := func(q: Vector2) -> bool: return lanes.any(func(l: Vector3) -> bool: var d := Vector2(l.x, l.z); return GroundWarn.in_lane(q, a + d * 2.0, a + d * LANE_FAR, LANE_HALF))
		maul_if(inside, 0.32); wreck_if(inside, LANE_FAR, 430.0))
	for l in lanes:
		var c := ModelLib.make("boss/pokercard"); c.top_level = true; c.visible = false; add_child(c)
		_cards.append({"n": c, "a": from + l * 2.0, "l": l, "t": -after})

func _tick_cards(dt: float) -> void:
	for k in range(_cards.size() - 1, -1, -1):
		var o := _cards[k]; var n: Node3D = o.n; o.t += dt
		if o.t < 0.0: continue
		if o.t > FLY: n.queue_free(); _cards.remove_at(k); continue
		var q: Vector3 = o.a + o.l * (o.t / FLY) * LANE_FAR; q.y = (Game.terrain.height_at(q.x, q.z) if Game.terrain else 0.0) + 1.5
		n.visible = true; n.global_position = q; n.global_rotation = Vector3(PI * 0.5, o.t * 40.0, 0)
		if Game.fx: Game.fx.puff(q, Vector3.UP * 0.5, 0.2, Color("#fbf3e2"), 0.3)

func _drop() -> void:
	super()
	for o in _cards: if is_instance_valid(o.n): o.n.queue_free()
	_cards.clear()

func _land(a: StringName) -> void:
	match a:
		&"deal": Audio.play_at(&"throw", aim_point(), 6.0, 1.2)
		&"shuffle":
			_cloud(); Audio.play_at(&"portal", aim_point(), 4.0, 1.1)
			if Net.is_host(): _split()
		&"pocket":
			Audio.play_at(&"coin_shimmer", aim_point(), 5.0, 0.8)
			if Net.is_host(): _crew(6 + 3 * MORE_AT.filter(func(k: int) -> bool: return GameState.kills >= k).size())

## Little ones around his feet. They go for the nearest player, like everybody does. Host only.
func _crew(n: int) -> void:
	if Game.director == null or Game.horde == null or not Net.is_host(): return
	var ids := Game.director.spawn_group(global_position + forward() * 2.0, 3.5, mini(n, PokerCrew.MOST - PokerCrew.count()), 1)
	for id in ids: Game.horde.scl[id] *= PokerCrew.SMALL; Game.horde.hp[id] *= PokerCrew.FRAIL; Game.horde.rise[id] = 0.0; Game.horde.stun_t[id] = 0.35
	if ids.is_empty(): return
	if Game.bosses: Game.bosses.host_event(&"ev_do", [uid, &"crew", [ids]])
	else: PokerCrew.join(ids)

## Smoke, and cards flying out of it.
func _cloud() -> void:
	if Game.fx == null: return
	var at := global_position + Vector3.UP * height * 0.45
	for k in 14: var a := k * TAU / 14.0; Game.fx.puff(at + Vector3(cos(a) * radius, sin(k * 2.4) * height * 0.35, sin(a) * radius), Vector3(cos(a) * 3.0, 1.5, sin(a) * 3.0), radius * 0.62, Color("#f6efe2") if k % 3 else FELT, 0.9)
	Game.fx.shockwave(global_position + Vector3.UP, 7.0, GOLD, 0.5); Game.fx.build_puff(global_position, Vector2.ONE * radius * 1.8)

func _pose(a: StringName, u: float) -> void:
	var t := act_t
	match a:
		&"shuffle":
			# From hand to hand, faster and faster, then he spins into it.
			var at: float = ACTS[a][1]; var k := ramp(t, 0.0, 0.3); var spin := ramp(t, at - 0.6, at); var beat := sin(t * (9.0 + t * 7.0))
			for s: float in [-1.0, 1.0]: var e := "L" if s < 0.0 else "R"; want("Arm" + e, Vector3((1.1 + 0.25 * s * beat) * k, 0, s * -0.12 * k)); want("Fore" + e, Vector3((0.9 + 0.3 * s * beat) * k, 0, 0))
			want("Body", Vector3(-0.1 * k, 0, 0)); want("Head", Vector3(-0.15 * k, 0.1 * beat * k, 0)); want("Root", Vector3(0, spin * TAU, 0), Vector3(0, -0.25 * _leg * spin, 0))
		&"flourish":
			# Arms wide: pick one.
			var k := ramp(t, 0.05, 0.4) * (1.0 - ramp(t, act_len - 0.4, act_len))
			want("ArmL", Vector3(0.9 * k, 0, -1.0 * k)); want("ArmR", Vector3(0.9 * k, 0, 1.0 * k)); want("Body", Vector3(0.14 * k, 0, 0)); want("Head", Vector3(0.1 * k, 0, 0.14 * sin(t * 5.0) * k))
		&"deal":
			var at: float = ACTS[a][1]; var up := ramp(t, 0.0, at - 0.25); var hit := ramp(t, at - 0.15, at + 0.03); var back := ramp(t, at + 0.4, act_len)
			want("ArmL", Vector3(1.1 * up, 0, 0.1 * up) * (1.0 - back)); want("ForeL", Vector3(0.7 * up, 0, 0) * (1.0 - back))
			want("ArmR", Vector3(1.35 * up, 0, -0.75 * up + 1.7 * hit) * (1.0 - back)); want("ForeR", Vector3(1.1 * (up - hit), 0, 0) * (1.0 - back)); want("Body", Vector3(-0.06 * up, 0.45 * up - 0.95 * hit, 0) * (1.0 - back))
		&"pocket":
			var at: float = ACTS[a][1]; var dig := ramp(t, 0.0, 0.5); var hit := ramp(t, at - 0.2, at); var back := ramp(t, at + 0.6, act_len)
			for s: float in [-1.0, 1.0]: want("Arm" + ("L" if s < 0.0 else "R"), Vector3((-0.35 * dig + 2.2 * hit), 0, s * (0.15 * dig + 0.5 * hit)) * (1.0 - back))
			want("Body", Vector3(-0.3 * dig + 0.5 * hit, 0, 0) * (1.0 - back)); want("Head", Vector3(-0.25 * dig + 0.5 * hit, 0, 0) * (1.0 - back))
		_: super(a, u)
