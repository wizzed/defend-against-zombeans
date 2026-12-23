class_name HordeBrawl extends RefCounted
## What single zombies do to single players: the big ones wind up and strike, Sappers fizz, Leapers pounce, and the
## round ones burst in chains. HordeManager's child in all but name: it ticks right after the simulation.
## The host decides, ev_act tells everyone, and each machine plays the same clockwork for the same slot.
enum { NONE, WIND, OPEN, CROUCH, LUNGE, DAZED, FUSE }
## A Heavy's shield hangs down this long after a bash, an Apex catches its breath.
const AFTER := 1.1
const CROUCH_TIME := 0.35
const DAZE_REST := 5.0
## Bursts a tick, the rest wait their turn.
const BURSTS := 6
const GAP := 0.45
const ORANGE := Color("#ff9a3c")

var h: HordeManager
## slot -> {k, t, len, at: Vector2, v: Vector2, warn: GroundWarn}
var acts := {}
var _near := {}
var _poise := {}
var _bursts: Array[Dictionary] = []
var _leap_t := 0.0
var _last := {}

func _init(horde: HordeManager) -> void: h = horde

func clear() -> void:
	for id: int in acts.keys(): _drop(id)
	_near.clear(); _last.clear(); _poise.clear(); _bursts.clear()

func _drop(id: int) -> void:
	var a: Dictionary = acts[id]
	if a.warn and is_instance_valid(a.warn): a.warn.queue_free()
	acts.erase(id); h.act[id] = NONE; h.pose[id] = 1.0

func _blow(id: int) -> Dictionary: return DB.tiers[h.tier[id]].p("blow", {})
static func _flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

# ---------------------------------------------------------------- asked by the simulation

## Host: this big one (or Sapper) is close enough to touch that player.
func contact(id: int, who: Node3D) -> void:
	var l: Array = _near.get_or_add(who, [])
	var d := Vector2(h.px[id], h.pz[id]).distance_squared_to(_flat(who.global_position))
	# Hundreds may be touching: only the two nearest are ever kept.
	if l.size() < 2: l.append([d, id])
	else:
		var far := 0 if l[0][0] > l[1][0] else 1
		if d < l[far][0]: l[far] = [d, id]

## Host: a round one died here. A Sapper's keg goes off among its friends; a Bloater splashes them when a player popped it.
func burst(id: int, src: int, peer: int) -> void:
	# Set off by another burst, not by the shot itself: the small one. Otherwise one bullet eats the whole horde after First Light.
	var by_hand := not _popping and peer > 0 and (src == HordeManager.Src.PLAYER or src == HordeManager.Src.BLAST); var keg := h.variant[id] == 3
	# The towers pop hundreds a second. If those cleared the ranks too, the base would hold itself.
	if not by_hand and not keg: return
	var z := DB.tiers[2]; var v: Dictionary = DB.variants[3]
	var dmg: float = v.blast_damage if keg else z.p("burst_horde", 60.0)
	# A moment later, so a rank of them goes off like a string of crackers.
	_bursts.append({"p": Vector3(h.px[id], h.py[id], h.pz[id]), "r": float(v.blast_radius) if keg else float(z.p("burst_radius", 4.5)), "d": dmg, "src": src, "peer": peer, "t": 0.09})

## Host: a player hurt an Apex this much. Enough inside one second and it loses its balance.
func poise(id: int, amount: float) -> void:
	var z := DB.tiers[4]; var o: Array = _poise.get_or_add(id, [h._t, 0.0, -99.0])
	if h._t < o[2] or h._t < o[0] - 1.0: return
	if h._t - o[0] > 1.0: o[0] = h._t; o[1] = 0.0
	o[1] += amount
	if o[1] < float(z.p("stagger", 400.0)) * h._hp_mult: return
	o[1] = 0.0; o[2] = h._t + float(z.p("stagger_time", 1.2)) + DAZE_REST
	_say(id, DAZED, Vector2.ZERO)

## Host: something stunned it in the middle of a windup.
func interrupt(id: int) -> void:
	if h.act[id] == WIND or h.act[id] == CROUCH: _say(id, NONE, Vector2.ZERO)

func _say(id: int, k: int, at: Vector2) -> void: Net.broadcast(&"horde", &"ev_act", [id, k, at.x, at.y])

# ---------------------------------------------------------------- everywhere

func begin(id: int, k: int, at: Vector2) -> void:
	if id < 0 or id >= HordeManager.MAX or h.live[id] == 0: return
	if acts.has(id): _drop(id)
	if k == NONE: return
	var here := Vector2(h.px[id], h.pz[id]); var p := Vector3(h.px[id], h.py[id], h.pz[id]); var t := h.tier[id]
	var a := {"k": k, "t": 0.0, "len": 0.0, "at": at, "v": Vector2.ZERO, "warn": null}
	match k:
		WIND:
			var b := _blow(id); a.t = float(b.get("wind", 0.6)); h.ready_t[id] = h._t + float(b.get("every", 2.0))
			if b.has("radius"): a.warn = GroundWarn.disc(h, Vector3(at.x, p.y, at.y), b.radius, a.t)
			Audio.play_at([&"", &"", &"groan_bloater", &"groan_heavy", &"groan_apex"][t], p, 3.0, 1.15)
			_turn(id, at - here)
		CROUCH:
			var far := minf(here.distance_to(at), 14.0); a.t = CROUCH_TIME; a.v = (at - here).normalized() * float(DB.variants[1].get("lunge", 14.0)); a.far = far / a.v.length()
			h.ready_t[id] = h._t + float(DB.variants[1].get("cooldown", 4.0)); _turn(id, at - here); Audio.play_at(&"leaper", p, 4.0)
		FUSE:
			a.t = float(DB.variants[3].get("fuse", 0.8)); a.warn = GroundWarn.disc(h, p, DB.variants[3].blast_radius, a.t, ORANGE)
			Audio.play_at(&"mine_arm", p, 4.0, 1.3)
		DAZED:
			a.t = float(DB.tiers[4].p("stagger_time", 1.2)); h.stun_t[id] = maxf(h.stun_t[id], a.t); h.ready_t[id] = maxf(h.ready_t[id], h._t + a.t + 0.6)
			Audio.play_at(&"hit_armor", p, 5.0, 0.6)
			if Game.fx: Game.fx.shockwave(p, 4.0, Color("#ffc93c"), 0.5); Game.fx.text(p + Vector3.UP * 4.2, "Staggered!", Color("#ffc93c"))
	a.len = a.t; acts[id] = a; h.act[id] = k

func _turn(id: int, to: Vector2) -> void:
	if to.length_squared() > 0.01: to = to.normalized(); h.fsin[id] = -to.x; h.fcos[id] = -to.y

func step(dt: float) -> void:
	for id: int in acts.keys():
		var a: Dictionary = acts[id]
		if h.live[id] == 0 or h.act[id] != a.k: _drop(id); continue
		a.t -= dt; var u := clampf(1.0 - a.t / maxf(a.len, 0.01), 0.0, 1.0)
		match a.k:
			WIND: h.pose[id] = 1.0 + 0.2 * smoothstep(0.0, 0.7, u)
			CROUCH: h.pose[id] = 1.0 - 0.35 * u
			LUNGE: h.pose[id] = 1.12; h.hop[id] = sin(u * PI) * 1.5
			FUSE: h.pose[id] = 1.0 + 0.12 * u + 0.07 * sin(a.t * 40.0)
			DAZED: h.pose[id] = 0.88 + 0.05 * sin(a.t * 16.0)
			OPEN: h.pose[id] = 0.93
		if a.t > 0.0: continue
		match a.k:
			WIND: _land(id, a)
			CROUCH: a.k = LUNGE; a.t = a.far; a.len = a.far; h.act[id] = LUNGE; h.stun_t[id] = 0.0; h.vx[id] = a.v.x; h.vz[id] = a.v.y; h.pose[id] = 1.0
			LUNGE: _pounced(id); _drop(id)
			FUSE:
				_drop(id)
				if Net.is_host(): h._detonate(id, true)
			_: _drop(id)
	if not Net.is_host(): _near.clear(); return
	_attack(); _near.clear(); _go_off(dt)
	_leap_t -= dt
	if _leap_t <= 0.0: _leap_t = 0.2; _leapers()

# ---------------------------------------------------------------- host

## The two nearest per player, and nobody else, however many stand around.
func _attack() -> void:
	for who: Node3D in _near:
		if not is_instance_valid(who): continue
		var l: Array = _near[who]; l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var busy := 0; var here := _flat(who.global_position)
		for id: int in acts:
			if (h.act[id] == WIND or h.act[id] == FUSE) and Vector2(h.px[id], h.pz[id]).distance_squared_to(here) < 25.0: busy += 1
		for k in l.size():
			var id: int = l[k][1]
			# Never both in the same breath: two slams at once would be one blow nobody can read.
			if busy >= 2 or h._t - float(_last.get(who, -9.0)) < GAP: break
			if h.act[id] != NONE or h._t < h.ready_t[id] or h.stun_t[id] > 0.0 or h.rise[id] > 0.0 or h.halted(id): continue
			busy += 1; _last[who] = h._t
			if h.variant[id] == 3: _say(id, FUSE, here); continue
			# A slam comes down between it and you, so one good step to the side or back is enough.
			var from := Vector2(h.px[id], h.pz[id]); var b := _blow(id)
			_say(id, WIND, from + (here - from).limit_length(1.8) if b.has("radius") else here)

func _land(id: int, a: Dictionary) -> void:
	var b := _blow(id); var from := Vector2(h.px[id], h.pz[id]); var disc := b.has("radius"); var at: Vector2 = a.at if disc else from
	var p := Vector3(at.x, h.py[id], at.y); var t := h.tier[id]
	if disc:
		if Game.fx: Game.fx.shockwave(p + Vector3.UP * 0.2, float(b.radius) * 1.3, ORANGE, 0.5); Game.fx.build_puff(p, Vector2.ONE * float(b.radius)); Game.fx.shake(0.45, p)
		Audio.play_at(&"explosion_medium", p, 2.0, 0.7)
	else: Audio.play_at(&"hit_armor" if t == 3 else &"kill_pop_big", p, 3.0, 0.75)
	if Net.is_host():
		for who in h.hunted:
			if not is_instance_valid(who): continue
			var to := _flat(who.global_position) - at; var up := who.global_position.y - h.py[id]
			var r: float = float(b.radius) if disc else float(b.reach)
			if to.length() > r or up > HordeManager.CLIMB: continue
			# Leapt clear of the slam, or stepped round behind the shield.
			if disc and up > 1.0 and up < 2.4 and (not who.is_on_floor() if who is PlayerController else who.call(&"_airborne")): continue
			if not disc and to.normalized().dot(-Vector2(h.fsin[id], h.fcos[id])) < -0.2: continue
			who.take_damage(GameState.fists() * float(b.damage) * HordeManager.GRADE_FIST[h.grade(id)] * (0.5 if up > DB.tiers[t].height + 0.6 else 1.0), &"hit", p)
			var away := (_flat(who.global_position) - from).normalized() * float(b.shove)
			if who is PlayerController: who.shoved(away)
			else: Net.send_to(who.get("peer"), &"horde", &"ev_shove", [away.x, away.y])
	h.act[id] = OPEN; a.k = OPEN; a.t = AFTER; a.len = AFTER; a.warn = null

func _pounced(id: int) -> void:
	h.vx[id] *= 0.2; h.vz[id] *= 0.2; h.hop[id] = 0.0
	var p := Vector3(h.px[id], h.py[id], h.pz[id])
	if Game.fx: Game.fx.build_puff(p, Vector2.ONE)
	if not Net.is_host(): return
	for who in h.hunted:
		if is_instance_valid(who) and _flat(who.global_position).distance_to(_flat(p)) < 1.5 and who.global_position.y - p.y < 2.4: who.take_damage(float(DB.variants[1].get("damage", 20.0)), &"hit", p)

var _popping := false
func _go_off(dt: float) -> void:
	var n := 0; var k := 0
	while k < _bursts.size():
		var o := _bursts[k]; o.t -= dt
		if o.t > 0.0 or n >= BURSTS: k += 1; continue
		n += 1; _bursts.remove_at(k)
		# Their own insides, not the gun: the double daylight bonus of hand guns stays out of it.
		_popping = true; h.damage_area(o.p, o.r, o.d * (h.fury / h.hand_fury() if o.src == HordeManager.Src.PLAYER else 1.0), o.src, o.peer, 0.5, 0.3, 4.0); _popping = false
	if _bursts.size() > 60: _bursts.resize(60)

## The answer to walking backwards for ever: from 6 to 12 m away they jump to where you are going to be.
func _leapers() -> void:
	if h.var_counts[1] == 0 or h.hunted.is_empty(): return
	var v: Dictionary = DB.variants[1]; var near := float(v.get("near", 6.0)); var far := float(v.get("far", 12.0)); var up := {}
	for id: int in h.special:
		if h.variant[id] != 1 or h.live[id] == 0 or h.act[id] != NONE or h._t < h.ready_t[id] or h.stun_t[id] > 0.0 or h.rise[id] > 0.0 or h.halted(id) or not h.awake(id): continue
		var here := Vector2(h.px[id], h.pz[id])
		for who in h.hunted:
			if not is_instance_valid(who): continue
			var at := _flat(who.global_position); var d := here.distance_to(at)
			if d < near or d > far or int(up.get(who, 0)) >= 2 or who.global_position.y - h.py[id] > 2.4: continue
			var vel: Vector3 = who.get("velocity"); var aim := at + Vector2(vel.x, vel.z) * (CROUCH_TIME + d / 14.0) * 0.8
			if not _clear(here, aim): continue
			up[who] = int(up.get(who, 0)) + 1; _say(id, CROUCH, aim); break

func _clear(a: Vector2, b: Vector2) -> bool:
	for k in range(1, 8):
		var q := a.lerp(b, k / 7.0)
		if h.nav.block[FlowField.cell_of(q.x, q.y)] > 0: return false
	return true
