class_name DroneFleet extends Node3D
## Scavenger drones haul loot home; repair drones patch what is broken. Runs under UnitManager.
enum St { IDLE, FETCH, HOME, DROP, MEND }
const CAP := 32

class Drone:
	var node: Node3D; var spins: Array[Node3D] = []; var tip: Node3D
	var hub: Building; var repair := false; var slot := 0
	var st := St.IDLE
	var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0; var bank := 0.0
	## Seconds without work.
	var bored := 0.0
	var goal := Vector3.ZERO
	var claims: Array[int] = []; var held: Array[int] = []
	var home: Building
	var think := 0.0; var wait := 0.0; var fix := 0; var phase := randf() * TAU

var drones: Array[Drone] = []
var delivered := 0
var healed := 0.0
var _t := 0.0; var _tick := 0
## Damaged buildings, refreshed four times a second.
var _hurt: Array[Building] = []; var _hurt_t := 0.0
## Grid cells too full of zombies to fly down into, 1 each. Same grid as HordeManager.
var _danger := PackedByteArray()
var _alarm := false

## Match the number of drones to what each hub should fly.
func sync(hubs: Array[Building]) -> void:
	for d in drones.duplicate():
		if not is_instance_valid(d.hub) or not hubs.has(d.hub): _retire(d)
	for b in hubs:
		var want := int(b.data.lv("drones", b.level, 1)); var have := 0
		for d in drones:
			if d.hub == b: have += 1
		while have < want and drones.size() < CAP: _launch(b, have); have += 1

func _retire(d: Drone) -> void:
	# Its load falls where it is, for someone else to pick up.
	if Game.loot:
		for i in d.held: Game.loot.unclaim(i)
		for i in d.claims: Game.loot.unclaim(i)
	if is_instance_valid(d.node): d.node.queue_free()
	drones.erase(d)

func _launch(b: Building, slot: int) -> void:
	var d := Drone.new(); d.hub = b; d.slot = slot; d.repair = b.data.kind == "repair"
	d.node = ModelLib.make("characters/drone_repair" if d.repair else "characters/drone_scavenger", Vector3(0.8, 0.35, 0.8), Color("8fd14f") if d.repair else Color("ffd23f"))
	for n in d.node.find_children("Spin*", "Node3D", true, false): d.spins.append(n)
	d.tip = d.node.find_child("Tip" if d.repair else "Carry", true, false)
	var pad := _pad(d)
	d.pos = pad.global_position + Vector3.UP * 0.4 if pad else b.global_position + Vector3.UP * (b.data.h + 0.6); d.vel = Vector3.UP * 5.0
	add_child(d.node); d.node.position = d.pos
	drones.append(d)

## cam is the camera, or INF to draw everything as if it were close.
func step(dt: float, cam := Vector3.INF) -> void:
	_t += dt; _tick += 1; _hurt_t -= dt
	if _hurt_t <= 0.0: _hurt_t = 0.25; _find_hurt(); _scout()
	var tick_dt := dt
	for i in drones.size():
		var d := drones[i]
		if not is_instance_valid(d.hub): continue
		# Distant drones move at half rate.
		dt = tick_dt
		if cam != Vector3.INF and d.pos.distance_squared_to(cam) > 1600.0:
			if (_tick + i) & 1: continue
			dt = tick_dt * 2.0
		d.think -= dt
		if d.repair: _repair(d, dt)
		else: _scavenge(d, dt)
		if d.st != St.IDLE: d.bored = 0.0
		_fly(d, dt)
		# The load swings in a little bunch under the claw.
		for k in d.held.size():
			var a := k * 2.4; var r := 0.0 if k == 0 else 0.26
			Game.loot.carry(d.held[k], d.pos + Vector3(cos(a) * r, -0.72 - 0.10 * k, sin(a) * r) - d.vel * 0.02)

func _scout() -> void:
	var HN := HordeManager.HN
	_danger.resize(HN * HN); _danger.fill(0)
	var h := Game.horde; _alarm = h != null and not h.relaxed and h.alive_count > 0
	if h == null: return
	# Nothing of ours belongs behind the veil, whatever is lying there.
	if h.veil_z > -INF:
		for c in clampi(int((h.veil_z + HordeManager.HALF + 8.0) * 0.125), 0, HN) * HN: _danger[c] = 1
	if not _alarm: return
	for c in range(HN, HN * HN - HN):
		var n := h._count[c]
		if n < 6: continue
		_danger[c] = 1
		if n >= 18:
			for o: int in [1, -1, HN, -HN]: _danger[c + o] = 1
func _risky(p: Vector3) -> bool: return not _danger.is_empty() and _danger[HordeManager._hc(p.x, p.z)] == 1

## Where a drone waits during an attack: just behind the front, as near its hub's lane as its range allows.
func _station(d: Drone) -> Vector3:
	var c := d.hub.global_position
	if Game.units == null or Game.build == null: return c
	var to := Game.units.edge(c, 8.0) - c; to.y = 0.0
	var far: float = float(d.hub.data.p("radius", 42.0)) * 0.7 if d.repair else 70.0
	var out := Game.build.outward(c)
	return c + to.limit_length(far) + Vector3(-out.z, 0, out.x) * (d.slot - 1.5) * 5.0

func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0

## Eases toward goal, gliding down only when close so it clears walls and roofs.
func _fly(d: Drone, dt: float) -> void:
	var to := d.goal - d.pos; var flat := Vector2(to.x, to.z).length()
	var ground := _ground(d.pos)
	var want_y := maxf(d.goal.y, ground + 1.0) + clampf((flat - 2.0) * 0.7, 0.0, 9.0)
	# Pass over a crowd, not through it.
	if flat > 2.0 and (_risky(d.pos) or _risky(d.pos + d.vel * 0.5)): want_y = maxf(want_y, ground + 7.0)
	var top := 13.0 if d.repair else 14.0 + 2.0 * d.hub.level
	var sp := minf(top, flat * 2.6 + 0.4)
	var want := Vector3(to.x / maxf(flat, 0.01) * sp, clampf((want_y - d.pos.y) * 3.2, -9.0, 9.0), to.z / maxf(flat, 0.01) * sp)
	want.y += sin(_t * 2.6 + d.phase) * 0.35
	var old := d.vel
	d.vel += (want - d.vel) * (1.0 - exp(-4.2 * dt))
	d.pos += d.vel * dt
	if d.pos.y < ground + 0.75: d.pos.y = ground + 0.75; d.vel.y = maxf(d.vel.y, 0.0)
	var hs := Vector2(d.vel.x, d.vel.z).length()
	if hs > 1.0: d.yaw += wrapf(atan2(-d.vel.x, -d.vel.z) - d.yaw, -PI, PI) * minf(1.0, dt * 7.0)
	# Lean into turns and tip forward with speed.
	var acc := (d.vel - old) / maxf(dt, 0.001); var right := Vector3(cos(d.yaw), 0, -sin(d.yaw))
	d.bank = lerpf(d.bank, clampf(-acc.dot(right) * 0.035, -0.6, 0.6), minf(1.0, dt * 6.0))
	d.node.transform = Transform3D(Basis.from_euler(Vector3(-hs * 0.024, d.yaw, d.bank)), d.pos)
	for s in d.spins: s.rotate_object_local(Vector3.UP, 34.0 * dt)

## Landing spot on the hub, or null when a neighbour has it. One pad per level.
func _pad(d: Drone) -> Node3D:
	if d.hub.model == null or d.slot > 2: return null
	return d.hub.model.find_child("Pad" if d.slot == 0 else "Pad%d" % (d.slot + 1), true, false) as Node3D

func _hover(d: Drone) -> void:
	if _alarm:
		var at := _station(d); d.bored = 0.0
		d.goal = at + Vector3(sin(_t * 0.6 + d.phase) * 2.0, 5.0 + 0.5 * sin(_t + d.phase), cos(_t * 0.6 + d.phase) * 1.2); d.goal.y += _ground(at)
		return
	d.bored += get_physics_process_delta_time()
	# Out of work for a while: settle on a pad.
	if d.bored > 4.0:
		var pad := _pad(d)
		if pad: d.goal = pad.global_position + Vector3.UP * 0.55; return
	var a := _t * 0.7 + d.slot * TAU / 6.0 + d.phase * 0.2; var r := 2.6 + 0.4 * d.slot
	d.goal = d.hub.global_position + Vector3(cos(a) * r, d.hub.data.h + 1.2 + 0.4 * sin(_t + d.phase), sin(a) * r)

# ---------------------------------------------------------------- scavengers

func _home_for(p: Vector3) -> Building:
	var best: Building = null; var bd := INF
	if Game.build == null: return null
	if is_instance_valid(Game.build.town_hall): best = Game.build.town_hall; bd = best.global_position.distance_to(p)
	for b in Game.build.of_kind("relay"):
		var k := b.global_position.distance_to(p)
		if k < bd: bd = k; best = b
	return best

func _scavenge(d: Drone, dt: float) -> void:
	var loot := Game.loot
	if loot == null: _hover(d); return
	match d.st:
		St.IDLE:
			_hover(d)
			if d.think <= 0.0:
				d.think = 0.45
				if _claim(d, _station(d) if _alarm else d.pos if d.pos.distance_to(d.hub.global_position) > 20.0 else d.hub.global_position): d.st = St.FETCH
		St.FETCH:
			if d.claims.is_empty():
				# Fill the net before turning back.
				if d.held.size() >= 2 + 2 * d.hub.level or not _claim(d, d.pos):
					d.st = St.HOME if not d.held.is_empty() else St.IDLE
					d.home = _home_for(d.pos); return
			if not loot.claimed(d.claims[0]): d.claims.pop_front(); return
			var p: Vector3 = loot.pos_of(d.claims[0])
			# The horde walked over it. Leave it for later.
			if _risky(p): loot.unclaim(d.claims.pop_front()); return
			d.goal = p + Vector3.UP * 0.7
			if Vector2(p.x - d.pos.x, p.z - d.pos.z).length_squared() < 0.8 and d.pos.y - p.y < 1.35:
				d.held.append(d.claims.pop_front()); d.vel.y = 6.5
				Audio.play_at(&"drone_grab", d.pos, -6.0, 1.0 + 0.06 * d.held.size())
		St.HOME:
			if not is_instance_valid(d.home): d.home = _home_for(d.pos)
			if d.home == null: _unload(d); return
			d.goal = d.home.global_position + Vector3.UP * (d.home.data.h + 1.1)
			if Vector2(d.goal.x - d.pos.x, d.goal.z - d.pos.z).length_squared() < 1.5 and absf(d.goal.y - d.pos.y) < 1.4:
				d.st = St.DROP; d.wait = 0.32; d.vel.y = -4.5
		St.DROP:
			d.wait -= dt
			if d.wait <= 0.0: _unload(d); d.vel.y = 7.0

func _claim(d: Drone, p: Vector3) -> bool:
	var i := Game.loot.claim(p, _danger)
	if i < 0: return false
	d.claims.append(i)
	return true

func _unload(d: Drone) -> void:
	for i in d.held: Game.loot.take(i); delivered += 1
	d.held.clear(); d.st = St.IDLE; d.think = 0.1
	if Game.fx: Game.fx.impact(d.pos - Vector3.UP * 0.5, Color("ffc93c"), 6)
	Audio.play_at(&"drone_deliver", d.pos, -4.0)

# ---------------------------------------------------------------- repair

func _find_hurt() -> void:
	_hurt.clear()
	if Game.build == null: return
	for uid in Game.build.buildings:
		var b: Building = Game.build.buildings[uid]
		if b.hp > 0.0 and b.hp < b.max_hp() - 1.0: _hurt.append(b)

func _repair(d: Drone, dt: float) -> void:
	var b: Building = Game.build.buildings.get(d.fix) if Game.build and d.fix != 0 else null
	if d.think <= 0.0:
		d.think = 0.5; b = _worst(d); d.fix = b.uid if b else 0
	if b == null: d.st = St.IDLE; _hover(d); return
	d.st = St.MEND
	var c := b.global_position; var a := _t * 0.9 + d.slot * 2.1; var r: float = maxf(b.data.size.x, b.data.size.y) * 0.5 + 1.0
	# Work from the hall's side of the wall, not from among the zombies.
	var out := Game.build.outward(c); var side := Vector3(-out.z, 0, out.x)
	d.goal = c + (side * sin(a) - out * absf(cos(a))) * r + Vector3.UP * (b.data.h * 0.6 + 1.2)
	if d.pos.distance_to(d.goal) > 3.5: return
	d.wait -= dt
	if d.wait > 0.0: return
	d.wait = maxf(d.wait + 0.2, 0.0)
	var at := c + Vector3(randf_range(-0.4, 0.4) * b.data.size.x, randf_range(0.2, 0.9) * b.data.h, randf_range(-0.4, 0.4) * b.data.size.y)
	if Game.fx:
		Game.fx.beam(d.tip.global_position if d.tip else d.pos - Vector3.UP * 0.2, at, Color(0.56, 0.95, 0.4), 0.06, 0.16); Game.fx.impact(at, Color(1, 0.9, 0.5), 2)
	if not Net.is_host(): return
	# `heal` is what a whole bay mends per second, shared by its drones.
	var amt: float = minf(float(d.hub.data.lv("heal", d.hub.level, 60.0)) / maxf(1.0, float(d.hub.data.lv("drones", d.hub.level, 1))) * 0.2, b.max_hp() - b.hp)
	# BuildSystem.heal() charges the repair trickle itself, and refuses when the bank is dry.
	# The hall is mended for nothing, so nobody has to allow that.
	if b.data.kind != "core" and (not Treasury.may(&"repair") or int(Economy.bank.usd) < Treasury.least(&"repair")): return
	var was := b.hp; var usd := int(Economy.bank.usd)
	Game.build.heal(b.uid, amt); healed += b.hp - was; Treasury.note(&"repair", usd - int(Economy.bank.usd))

func _worst(d: Drone) -> Building:
	var best: Building = null; var bs := 1.0
	var c := d.hub.global_position; var r: float = d.hub.data.p("radius", 42.0)
	for b in _hurt:
		# The Siren Keeper calls for help when the hall is hurt, however far away the bay is.
		if not is_instance_valid(b): continue
		var called := b.data.kind == "core" and Game.auto != null and Game.auto.on(&"siren")
		if b.hp <= 0.0 or (b.global_position.distance_to(c) > r and not called): continue
		# What holds the front goes first.
		var s := b.hp / b.max_hp() + 0.2 * clampf(-Game.build.border_distance(b.global_position) / 20.0, 0.0, 1.0)
		# Spread out: a building someone else is on looks less urgent.
		for o in drones:
			if o != d and o.repair and o.fix == b.uid: s += 0.25
		if s < bs or best == null: bs = s; best = b
	return best
