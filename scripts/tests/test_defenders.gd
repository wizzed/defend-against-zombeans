extends PlayKit
## Turrets, soldiers and drones hold a line. How much they waste and earn: measure_defenders.tscn.
var u: UnitManager

func play() -> void:
	await fresh(); rich(); u = Game.units; Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 20)); await steps(3)
	if want("rest"): await _rest()
	if want("squads"):
		if Terrain.canyon(): await _line()
		else: await _sides()
	if want("flag"): await _flag()
	if want("veil") and Terrain.canyon(): await _veil()

func men(home: Building = null) -> Array: return u._men.filter(func(m: Soldier) -> bool: return m.st != Soldier.St.DEAD and (home == null or m.uid == home.uid))
func safe() -> void:
	for x: Building in b.buildings.values(): x.hp = 1e9
	for m: Soldier in u._men: m.hp = m.max_hp

## Idle barrels look at the enemy's side, wherever they stand and however they were turned.
func _rest() -> void:
	await sweep(); wake(false); var off: Array[String] = []; var set_of: Array[Building] = []
	for k in 8:
		var a := k * TAU / 8.0 + 0.2; var x := lay("gatling", Vector3(sin(a), 0, cos(a)) * 21.0, k % 4, 8.0)
		if x: set_of.append(x)
	await secs(12.0)
	for r: TurretRig in Game.turrets._rigs:
		if not r.b in set_of: continue
		var yaw := r.base_yaw + r.yaw; var d := Vector3(-sin(yaw), 0, -cos(yaw)); var want_d := b.outward(r.b.global_position)
		var apart := rad_to_deg(d.angle_to(want_d)); if apart > 50.0: off.append("%s %.0f deg" % [r.b.position.round(), apart])
	check(set_of.size() >= 6 and off.is_empty(), "%d idle turrets look %s %s" % [set_of.size(), "up the canyon" if Terrain.canyon() else "away from the hall", str(off)])
	await sweep()

## The canyon: soldiers stand along the front and move with it.
func _line() -> void:
	# In Relax Mode they sit at home, so the siren has to be on.
	await sweep(); wake()
	var homes: Array[Building] = []; for q in [["barracks", -24], ["breach_squad", 0], ["rocket_bay", 24]]: if DB.buildings.has(q[0]): homes.append(b.place_free(q[0], Vector3(q[1], 0, 6), 0, 3))
	await secs(14.0); var first := b.front(); var n := men().size()
	var zs := men().map(func(m: Soldier) -> float: return m.pos.z)
	check(n >= 6 and zs.min() > first - 4.0 and zs.max() < first + 18.0, "%d soldiers stand along the line at %.0f (%.0f to %.0f)" % [n, first, zs.min(), zs.max()])
	var r := b.place_free("relay", Vector3(0, 0, first - 8.0)); await secs(14.0); var line := b.front()
	check(line < first - 8.0 and men().all(func(m: Soldier) -> bool: return m.pos.z < line + 18.0 and m.pos.z > line - 4.0), "a relay takes them forward to %.0f (furthest back %.0f)" % [line, men().map(func(m: Soldier) -> float: return m.pos.z).max()])
	b.ev_removed(r.uid, false); await secs(6.5)
	check(is_equal_approx(b.front(), line) and men().all(func(m: Soldier) -> bool: return m.pos.z > line - 4.0), "without it the front stays, and so do they (furthest out %.0f, line %.0f)" % [men().map(func(m: Soldier) -> float: return m.pos.z).min(), line])
	# As far as it goes. Nobody walks into the reach of a tower on their own.
	for k in 12: if b.front() > Terrain.FRONT_MAX: b.place_free("citadel", Vector3([-14.0, 14.0][k % 2], 0, b.front() - 6.0))
	await secs(16.0); var close := 1e9
	for k in 40:
		await secs(0.25); safe()
		for m: Soldier in men(): for t in DreadGate.spots(): close = minf(close, t.distance_to(Vector2(m.pos.x, m.pos.z)))
	check(b.front() == Terrain.FRONT_MAX and close > DreadGate.RANGE, "at %.0f the closest anyone gets to a tower is %.1f m" % [b.front(), close])
	# With a crowd to chase, too.
	wake(); for k in 40: still(0, -40 + k * 2, -138 - k % 5, 1e5)
	close = 1e9
	for k in 80:
		await secs(0.25); safe()
		for m: Soldier in men(): for t in DreadGate.spots(): close = minf(close, t.distance_to(Vector2(m.pos.x, m.pos.z)))
	check(close > DreadGate.RANGE, "nor when they have somebody to chase (%.1f m)" % close)
	# Pushed or carried in there, they are fair game.
	h.clear(); var m0: Soldier = men()[0]; var hit := false; var far := m0.max_hp
	for k in 240: m0.pos = ground(0, -136); await get_tree().physics_frame; hit = hit or m0.hp < far or m0.st == Soldier.St.DEAD
	check(hit, "a soldier in the open up there is shot at"); await sweep()

## The round map: a squad guards its own side, and is sent where somebody comes in with nobody home.
func _sides() -> void:
	await sweep(); wake(); var q := b.place_free("barracks", Vector3(0, 0, -20), 0, 3); var q2 := b.place_free("barracks", Vector3(8, 0, -20), 0, 3); await secs(14.0)
	check(men().size() >= 4 and men().all(func(m: Soldier) -> bool: return m.pos.z < -14.0), "%d soldiers guard their own side" % men().size())
	wake(); for k in 30: still(0, -15 + k, 44 + k % 4, 1e5)
	var there := 0; for k in 60: await secs(0.5); safe(); there = maxi(there, men().filter(func(m: Soldier) -> bool: return m.pos.z > 10.0).size())
	check(there >= 2, "an attack on the far side brings %d of them over" % there); var stay := men().filter(func(m: Soldier) -> bool: return m.pos.z < 0.0).size()
	h.clear(); await secs(20.0); check(men().filter(func(m: Soldier) -> bool: return m.pos.z < -10.0).size() >= men().size() - 1, "and they go home when it is over (%d stayed)" % stay)
	await sweep()

func _flag() -> void:
	await sweep(); wake(); var q := b.place_free("barracks", Vector3(0, 0, 16), 0, 3); var f := b.place_free("rally_flag", Vector3(22, 0, -14)); await secs(20.0)
	var worst := 0.0; for m: Soldier in men(q): worst = maxf(worst, Vector2(m.pos.x - f.position.x, m.pos.z - f.position.z).length())
	check(men(q).size() >= 2 and worst < 9.6, "a rally flag gathers the squad (furthest %.1f m)" % worst); await sweep()

## Strikes called past the veil land south of it.
func _veil() -> void:
	await sweep(); wake(); var ids: Array[int] = []; for k in 12: ids.append(still(0, -11 + k * 2, Terrain.DREAD - 6.0 - k % 3))
	var south := still(0, 0, Terrain.DREAD + 5.0)
	b.place_free("artillery", Vector3(0, 0, -100), 0, 3); b.place_free("orbital_beacon", Vector3(10, 0, 10), 0, 3); safe(); await secs(0.5)
	var spots: Array[float] = []; var seen := func(from: Vector3) -> void: spots.append(from.z)
	Game.turrets.artillery_strike(ground(0, Terrain.DREAD - 20.0), 1); await steps(2)
	for r: TurretRig in Game.turrets._rigs: if r.id == "artillery": seen.call(r.strike_pos)
	Game.turrets.orbital_strike(ground(0, Terrain.DREAD - 20.0), 1)
	for k in 40: await secs(0.25); safe()
	var hurt := ids.filter(func(i: int) -> bool: return h.live[i] == 0 or h.hp[i] < 1e6).size()
	check(not spots.is_empty() and spots.min() > Terrain.DREAD and hurt == 0, "a strike called into the veil lands at %.0f and hurts nobody north (%d)" % [spots.min() if not spots.is_empty() else 0.0, hurt])
	check(h.live[south] == 0 or h.hp[south] < 1e6, "but those in front of it feel it"); await sweep()
