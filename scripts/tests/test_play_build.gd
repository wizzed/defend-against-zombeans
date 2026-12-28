extends PlayKit
var OUT: Vector3: get = _out
## A spot for a relay, just ahead of the first border.
func _out() -> Vector3: return Vector3(0, 0, Terrain.FRONT - 6.0) if Terrain.canyon() else Vector3(0, 0, 45)
## Every building does what its card says, in the real world with a real player walking about.

func play() -> void:
	BuildSystem.mains = true
	await fresh(); rich(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED
	# No crater opens by chance in the middle of a measurement: what climbs out of it would be counted.
	Game.objectives._next_at = INF
	if want("life"): await _life()
	if want("economy"): await _economy()
	if want("siren"): await _siren()
	if want("travel"): await _travel()
	if want("walls"): await _walls()
	if want("traps"): await _traps()
	if want("guns"): await _guns()
	if want("camp"): await _camp()
	if want("late"): await _late()
	if want("shelf"): await _shelf()
	if want("fire"): await _under_fire()
	if want("move") and Terrain.canyon(): await _move()

## The front moves up and the whole defense goes with the wall, not only the fence.
func _move() -> void:
	await sweep(); rich(); wake(false); p.teleport(ground(0, 26)); await steps(2); var z := Terrain.FRONT
	for k in 9: b.place_free("wood_wall", Vector3(-16 + k * 4, 0, z + 1.0))
	var set_of := {}; for q: Array in [["gatling", -8.0, 6.0], ["mortar", 0.0, 10.0], ["barracks", 9.0, 7.0], ["ammo_crate", 15.0, 5.0], ["overclock", -14.0, 6.0], ["spikes", 0.0, -2.0], ["tar_pit", 0.0, -6.0], ["watchtower", 3.0, 22.0]]:
		set_of[q[0]] = b.place_free(q[0], Vector3(q[1], 0, z + q[2]))
	up(set_of.gatling, 2); b.damage(set_of.gatling.uid, 200.0); var hp: float = set_of.gatling.hp; await secs(14.0); var men := Game.units.soldier_count(); var was := {}
	for id: String in set_of: was[id] = set_of[id].position
	b.place_free("relay", Vector3(24, 0, z - 8.0)); await steps(4)
	var plan := b.plan.plan_move(null); check(plan.why == "" and plan.walls == 9 and plan.list.size() == 16, "the order takes %s (%s)" % [plan.what, plan.why])
	var usd: int = Economy.bank.usd; cmd(&"build", &"cmd_move_line", [0]); await steps(3); check(usd - int(Economy.bank.usd) == int(plan.cost.get("usd", 0)), "for the price shown ($%d)" % int(plan.cost.get("usd", 0)))
	var off: Array[String] = []
	for id: String in set_of:
		var d: float = set_of[id].position.z - was[id].z
		if absf(d - (0.0 if id == "watchtower" else plan.dz)) > 0.1: off.append("%s %.1f" % [id, d])
	check(off.is_empty(), "guns, squad, crate, beacon and traps went %.0f m with the wall, the tower 22 m back stayed %s" % [plan.dz, off])
	check(set_of.gatling.level == 2 and is_equal_approx(set_of.gatling.hp, hp) and Game.turrets._by_uid.has(set_of.gatling.uid), "the gun keeps level, dents and aim"); check(Game.units.soldier_count() == men and men >= 3, "nobody in the squad was lost (%d)" % men)
	cmd(&"build", &"cmd_undo"); await steps(3); check(set_of.gatling.position.is_equal_approx(was.gatling), "and all of it can be taken back")
	# No money: the walls go, the guns that cannot be paid stay.
	await secs(8.0); wake(); Economy.bank = {"usd": 60}; plan = b.plan.plan_move(null); check(plan.walls == 9 and plan.stay > 0 and int(plan.cost.usd) <= 60, "with $60: %s, %d stay" % [plan.what, plan.stay])
	await sweep(); wake(false)

## The buildings no bot ever bought: each shows here that it does something worth its price. Armory Link, Jump Pad, Portal,
## Citadel, Breach Squad, Medic Tent and Rally Flag are shown at work in economy, travel, guns and camp.
func _shelf() -> void:
	_posts(false); await sweep(); rich(); wake(); p.teleport(ground(0, 26)); await steps(2)
	var cn := Terrain.canyon(); var edge := b.front() + 8.0 if cn else -20.0; var wall: Array[Building] = []
	while not cn and b.border_distance(ground(0, edge)) < 0.0: edge -= 1.0  # Wherever the parts before left it.
	for k in 5: wall.append(b.place_free("wood_wall", Vector3(-8 + k * 4, 0, edge + 1.0)))
	# An apron in front of the wall: teeth at its foot, tar further out. The grid may add a metre, and 6 m is the most.
	var why: Array[String] = []
	for q: Array in [["spikes", 2.0], ["grinder", 1.0], ["tar_pit", 5.0], ["mega_grinder", 3.0]]: why.append(b.why_not(q[0], b.snap(Vector3(0, 0, edge - q[1]), q[0], 0), 0))
	check(why.all(func(t: String) -> bool: return t == ""), "traps and the Mega Grinder fit in front of the wall at %.1f %s" % [edge, str(why)])
	check(b.why_not("spikes", b.snap(Vector3(0, 0, edge - 10.0), "spikes", 0), 0) != "", "but not 10 m out")
	var sp := b.place_free("spikes", Vector3(0, 0, edge - 2.0)); await steps(3)
	var by := h.kills_by[HordeManager.Src.HAZARD]; var mine := int(GameState.stats.get(1, {}).get("kills", 0)); var ids: Array[int] = []
	for k in 10: ids.append(still(0, sp.position.x - 1.0 + (k % 3), sp.position.z - 1.0 + (k / 3) * 0.7, 6.0))
	await secs(3.0); var fed := h.kills_by[HordeManager.Src.HAZARD] - by
	# One for each of them, and what they knocked off it themselves: they smash whatever they stand on.
	check(fed == 10 and sp.max_hp() - sp.hp > 9.9 and sp.max_hp() - sp.hp < 80.0, "spikes: %d kills cost it %.0f health" % [fed, sp.max_hp() - sp.hp]); check(int(GameState.stats.get(1, {}).get("kills", 0)) - mine == 10, "and count for whoever laid them")
	var i := still(3, sp.position.x, sp.position.z); await steps(4); var hp := h.hp[i]; await secs(2.0); var plain := hp - h.hp[i]
	h.fury = 2.0; Game.dawn.process_mode = PROCESS_MODE_DISABLED; hp = h.hp[i]; await secs(2.0); check(absf((hp - h.hp[i]) / plain - 2.0) < 0.15, "x%.2f under a sun that doubles everything" % ((hp - h.hp[i]) / plain)); h.fury = 1.0; Game.dawn.process_mode = PROCESS_MODE_INHERIT
	h.slow(i, 0.5, 9.0); await steps(2); hp = h.hp[i]; await secs(2.0); check(absf((hp - h.hp[i]) / plain - 1.35) < 0.1, "x%.2f on somebody who is chilled" % ((hp - h.hp[i]) / plain)); h.clear()
	# Forty on one strip share what sixteen would get.
	for k in 40: ids.append(still(0, sp.position.x - 0.9 + (k % 4) * 0.6, sp.position.z - 0.9 + (k / 4) * 0.18))
	await steps(6); var sum := 0.0; for l in h.lists: for z in l: sum += h.hp[z]
	await secs(1.0); var left := 0.0; for l in h.lists: for z in l: left += h.hp[z]
	check(sum - left < 18.0 * 16.0 * 1.15 and sum - left > 18.0 * 8.0, "a pile of forty takes %.0f a second in all" % (sum - left)); h.clear()
	var tar := b.place_free("tar_pit", Vector3(12, 0, edge - 2.0)); i = still(0, tar.position.x, tar.position.z); await steps(4); check(h.slow_v[i] >= 0.5 and h.slow_t[i] > 1.0, "tar is a real chill (%.2f for %.1f s)" % [h.slow_v[i], h.slow_t[i]])
	h.clear(); hp = tar.hp; i = still(0, tar.position.x, tar.position.z); await steps(4); h.damage(i, 1e9); await steps(3); check(tar.hp < hp, "and wears with whoever dies in it (%.1f)" % (hp - tar.hp))
	var gone := sp.uid; b._wear(gone, 1e6); await steps(2); check(not b.buildings.has(gone) and b.plan.lost.any(func(l: Dictionary) -> bool: return l.id == "spikes"), "worn out, it breaks, and can be rebuilt"); h.clear()
	var g := b.place_free("gate", Vector3(-16, 0, edge + 1.0)); p.teleport(g.position + Vector3(0, 0.3, 2.2)); await secs(1.0); check(g.open == 1.0, "a gate opens for a friend"); p.teleport(ground(0, 26)); await secs(1.5); check(g.open == 0.0, "and shuts")
	var sat := b.place_free("satellite_siren", Vector3(20, 0, 10)); check(is_equal_approx(b.usd_bonus(sat.position + Vector3(19, 0, 0)), 0.25) and b.usd_bonus(sat.position + Vector3(26, 0, 0)) == 0.0, "satellite: a kill within 20 m pays 25% more"); up(sat); check(is_equal_approx(b.usd_bonus(sat.position + Vector3(29, 0, 0)), 0.6), "and within 30 m 60% more at level 3")
	var t := b.place_free("titan_wall", Vector3(-20, 0, 10)); var st := b.place_free("steel_wall", Vector3(-28, 0, 10)); for x: Building in [t, st]: b.damage_area(x.position, 5.0, 420.0, &"blast")
	check(t.hp == t.max_hp() and st.hp < st.max_hp(), "a Sap-Bomb does nothing to a Titan Wall")
	await sweep(); wake(false)

## Building with zombies about.
func _under_fire() -> void:
	await sweep(); rich(); wake(); p.teleport(ground(0, 26)); await steps(2)
	var w := lay("steel_wall", Vector3(0, 0, -20)); check(is_equal_approx(w.ratio(), 1.0), "a wall in peace stands at once"); await sweep(); rich(); wake()
	var i := still(0, 0, -26); await steps(4); w = lay("steel_wall", Vector3(0, 0, -20)); check(w != null and absf(w.ratio() - 0.35) < 0.03, "with a zombie 6 m away it starts at %.0f%%" % (w.ratio() * 100.0))
	await secs(2.0); check(absf(w.ratio() - 0.675) < 0.04, "%.0f%% after two seconds" % (w.ratio() * 100.0)); await secs(2.2); check(w.ratio() > 0.999, "whole after four")
	for id: String in ["steel_wall", "watchtower", "spikes"]: check(b.why_not(id, b.snap(Vector3(0, 0, -26), id, 0), 0) == "Zombeans are standing there", "no %s on top of it" % DB.building(id).name)
	wake(false); check(b.why_not("watchtower", b.snap(Vector3(0, 0, -26), "watchtower", 0), 0) == "", "a sleeper is pushed aside"); wake()
	# The hall can be lost to a crowd however many hands mend it.
	h.clear(); b._mend_room = 0.0; hall().hp = hall().max_hp() * 0.5; var hp := hall().hp
	for k in 600:
		b.damage(1, 20.0); for n in 4: b.heal(1, 11.25 * (1 if k % 15 == 0 else 0))
		await get_tree().physics_frame
	check(hall().hp < hp - 50.0, "four wrenches do not outmend a crowd (%.0f, was %.0f)" % [hall().hp, hp]); hall().hp = hall().max_hp(); await sweep(); wake(false)

## Place, upgrade, hurt, repair, sell, destroy: all 38 of them.
func _life() -> void:
	# The rock spurs are slow ground too.
	var rough := 0; for c in h.nav.block.size(): if h.nav.haz_dps[c] > 0.001 or h.nav.haz_slow[c] > 0.001: rough += 1
	var nodes := b.get_child_count(); var bad: Array[String] = []
	for id: String in DB.buildings:
		var d := DB.buildings[id]
		# The Dawn Engine has rules of its own: test_endgame.
		if d.preplaced or d.kind == "dawn": continue
		var at := Vector3(15, 0, -14) if id == "amplifier" else Vector3(0, 0, 18)
		rich(); var bank: int = Economy.bank.usd; var x := lay(id, at)
		if x == null: bad.append(id + ": no place"); continue
		if Economy.bank.usd != bank - int(d.cost.usd): bad.append("%s: paid %d" % [id, bank - Economy.bank.usd])
		up(x); if x.level != d.max_level() or not is_equal_approx(x.hp, x.max_hp()): bad.append("%s: level %d hp %.0f" % [id, x.level, x.hp])
		b.damage(x.uid, x.max_hp() * 0.6, &"zombie")
		if id != "aegis" and absf(x.ratio() - 0.4) > 0.02: bad.append("%s: %.2f after damage" % [id, x.ratio()])
		cmd(&"build", &"cmd_repair", [x.uid, 1e5]); for k in 20: cmd(&"build", &"cmd_repair", [x.uid, 2000.0])
		if x.ratio() < 0.999: bad.append("%s: repaired to %.2f" % [id, x.ratio()])
		await steps(2)
		var worth := b.sell_value(x); bank = Economy.bank.usd; cmd(&"build", &"cmd_sell", [x.uid])
		if Economy.bank.usd != bank + int(worth.usd): bad.append(id + ": refund")
		if d.kind != "hazard" and h.nav.block[x.cells[0]] != 0: bad.append(id + ": nav left behind")
		x = lay(id, at); await steps(1)
		if x == null: bad.append(id + ": no place twice"); continue
		b.damage(x.uid, 1e6, &"boss")
		if b.buildings.has(x.uid): bad.append(id + ": will not die")
		await steps(2)
	await steps(10)
	check(bad.is_empty(), "every building lives a full life %s" % ", ".join(bad))
	check(b.get_child_count() == nodes and b.count("relay") == 0, "and leaves nothing behind (%d nodes, was %d)" % [b.get_child_count(), nodes])
	var free := 0
	for c in h.nav.block.size(): if h.nav.haz_dps[c] > 0.001 or h.nav.haz_slow[c] > 0.001: free += 1
	check(free == rough, "no hazard left on the ground (%d cells, %d before)" % [free, rough])
	await sweep()

func _economy() -> void:
	var r := lay("refinery", Vector3(14, 0, 14)); Economy.bank = {"usd": 5000}
	wake(false); await secs(4.2); check(Economy.bank.usd == 5000, "a refinery rests with the Siren"); wake(); Game.siren.volume = 50; await secs(10.2); var got: int = Economy.bank.usd - 5000; var rate := int(r.data.lv("gold", 1)); check(got >= rate * 8 and got <= rate * 12, "and pours %d gold in 10 s while it calls" % got)
	rich(); up(r, 2); wake(false)
	check(is_equal_approx(b.pay_bonus(r.position + Vector3(30, 0, 0)), 0.15) and b.pay_bonus(r.position + Vector3(45, 0, 0)) == 0.0, "drop bonus within 40 m")
	await sweep(); rich()
	p.teleport(ground(0, -24)); await steps(2)
	var m := lay("magnet_pylon", Vector3(0, 0, 18)); var usd: int = Economy.bank.usd
	for q in [[15.0, 0.0], [0.0, 18.0], [-13.0, 13.0]]: Game.loot.drop(m.position + Vector3(q[0], 0.3, q[1]), "usd", 100)
	Game.loot.drop(m.position + Vector3(0, 0.3, 28), "usd", 100)
	await secs(2.5); check(Economy.bank.usd == usd + 300, "pylon banks what lies within 20 m, not 28 m (+%d)" % (Economy.bank.usd - usd))
	await sweep()
	var c := lay("ammo_crate", Vector3(0, 0, -22)); p.weapons.give("carbine"); p.teleport(c.position + Vector3(0, 0.3, -3)); p.weapons.ammo.carbine = 3; await secs(0.6)
	check(p.weapons.refilling and p.weapons.ammo.carbine == p.weapons.mag_size("carbine"), "ammo crate fills the pockets")
	var l := lay("armory_link", Vector3(20, 0, 14)); p.teleport(l.position + Vector3(0, 0.3, 3.2)); await secs(0.4)
	check(p._target.get("kind", "") == "armory", "armory link has a counter"); p.weapons.buy("pump"); check("pump" in p.weapons.owned, "and sells guns")
	await sweep()
	# Interest is for a village at work.
	up(hall(), 2); Economy.bank.usd = 10000; await secs(21.0); var calm: int = Economy.bank.usd - 10000
	b.passives._kills = GameState.kills; wake(); await secs(11.0); check(Economy.bank.usd == 10000 + calm, "nor from a Siren that kills nothing")
	# It follows the kills since the last payment.
	for k in 2: b.passives._kills = GameState.kills - 1000; await secs(10.5)
	check(Economy.bank.usd - 10000 - calm > 50, "Town Hall interest while the Siren is on (+%d)" % (Economy.bank.usd - 10000 - calm))
	check(calm == 0, "no interest in Relax Mode (+%d)" % calm); wake(false)
	await sweep()

func _siren() -> void:
	rich(); s.volume = 100; s._set_relaxed(false)
	await secs(0.6); var pays := s.usd_mult(); var a := lay("amplifier", Vector3(16, 0, -14)); await secs(0.6)
	check(absf(s.effective() - 120.0) < 0.1 and absf(s.usd_mult() - pays - 0.15 * s.pay()) < 0.02, "amplifier: 100%% sounds like %.0f%%, coins x%.2f, were x%.2f" % [s.effective(), s.usd_mult(), pays])
	b.damage(a.uid, 1e6); await secs(0.6); check(absf(s.effective() - 100.0) < 0.1, "its bonus dies with it")
	# Satellite: count where they come from.
	var cn := Terrain.canyon(); var r := lay("relay", OUT); check(r != null and b.border_distance(r.position - OUT.normalized() * 8.0) < 0.0, "relay goes outside the border and moves it")
	var sat := lay("satellite_siren", Vector3(-34, 0, -16) if cn else Vector3(0, 0, 70)); check(sat != null, "satellite stands"); up(sat)
	Game.director.process_mode = PROCESS_MODE_INHERIT; s.level = 4; s.ev_volume(150); Game.director.known = 1000.0
	var near := 0; var n := 0; var seen := {}; var mine := 0
	for k in 100 if cn else 45:
		await secs(1.0); hall().hp = hall().max_hp(); p.hp = p.max_hp; sat.hp = sat.max_hp(); r.hp = r.max_hp()
		for t in h.lists: for i in t: if not seen.has(i): seen[i] = true; n += 1; near += int(h.px[i] < -20.0 if cn else absf(angle_difference(atan2(h.px[i], h.pz[i]), 0.0)) < 0.6)
		var here := 0; for t in h.lists: for i in t: here += int(Vector2(h.px[i] - sat.position.x, h.pz[i] - sat.position.z).length() < 12.0)
		mine = maxi(mine, here)
	check(near > n * 0.35, "satellite pulls its share: %d of %d from its side" % [near, n])
	check(mine > 10, "and they walk to it (%d there)" % mine)
	s.ev_volume(0); s.ev_relaxed(true); Game.director.process_mode = PROCESS_MODE_DISABLED
	await sweep()
	h.nav.poll(true); var spot := FlowField.cell_of(0, -26); var was := h.nav.dist[spot]
	var w := lay("hush_wall", Vector3(0, 0, -20)); h.nav.poll(true); h.nav.poll(true); check(h.nav.dist[spot] > was + 4.0, "hush wall makes its lane feel longer (%.0f, was %.0f)" % [h.nav.dist[spot], was])
	b.cmd_sell(w.uid); h.nav.poll(true); h.nav.poll(true); check(absf(h.nav.dist[spot] - was) < 1.5, "until it is gone (%.0f)" % h.nav.dist[spot])
	await sweep()

func _travel() -> void:
	rich(); var j := lay("jump_pad", Vector3(0, 0, -20)); p.teleport(j.position + Vector3(0, 0.6, 3.5)); p.bot_look(0, 0); await steps(10)
	p.bot_move(Vector2(0, -1)); await secs(0.6); p.bot_move(Vector2.ZERO); await secs(2.0)
	check(p.global_position.z < j.position.z - 12.0 and p.is_on_floor(), "jump pad throws a walker %.0f m" % (j.position.z - p.global_position.z))
	var q := lay("portal", Vector3(18, 0, 16)); p.teleport(q.position + Vector3(4, 0.4, 0)); await steps(5); face(q.position + Vector3.UP * 1.5); p.bot_move(Vector2(0, -1)); await until(func() -> bool: return p.global_position.distance_to(q.position) > 9.0, 4.0); idle(); await steps(3)
	check(p.global_position.distance_to(hall().position) < 9.0, "walking into the portal leads to the Town Hall (%s)" % p.global_position)
	await secs(2.2); p.bot_press("interact"); p.bot_hold("interact", true); await steps(4); p.bot_hold("interact", false); await steps(8)
	check(p.global_position.distance_to(q.position) < 5.0, "and E at the hall leads back (%.1f m)" % p.global_position.distance_to(q.position))
	# Fast travel, with the landing spots built over.
	var r := lay("relay", OUT); p.teleport(r.position + Vector3(0, 0.4, 3.6)); await secs(0.3)
	p.bot_hold("interact", true); await secs(0.6); p.bot_hold("interact", false); check(Game.hud.screen_name == "travel", "holding E at a relay opens the map")
	lay("steel_wall", Vector3(0, 0, 7.5), 0, 6.0); lay("watchtower", Vector3(1, 0, 7), 0, 3.0); lay("watchtower", Vector3(-1, 0, 7), 0, 3.0)
	(Game.hud.screen as TravelScreen).go(0); await secs(1.2); check(not inside(p) and p.global_position.length() < 14.0, "zip to a crowded Town Hall lands beside things, not in them (%s)" % p.global_position)
	p.teleport(r.position + Vector3(0, 0.4, 3.6)); await secs(0.3); Game.hud.open_travel(r); await secs(0.1); b.damage(r.uid, 1e6); await secs(1.5)
	check(is_instance_valid(Game.hud.screen) == false or Game.hud.screen_name == "travel", "the relay falls while its map is open"); Game.hud.close_all()
	# Dying with the spawn built over.
	lay("tesla", Vector3(0, 0, -13.5), 0, 4.0); lay("gatling", Vector3(3, 0, -13.5), 0, 4.0); wake(); p._safe_t = 0.0; p.take_damage(500, &"hit"); await secs(1.0); await until(func() -> bool: return not p.downed, 12.0)
	check(not p.downed and not inside(p), "respawn finds open ground (%s)" % p.global_position)
	var c := lay("citadel", OUT); p.teleport(ground(c.position.x + 6, c.position.z + (-10 if Terrain.canyon() else 10))); await steps(3); p._safe_t = 0.0; p.take_damage(500, &"hit"); await secs(1.0); await until(func() -> bool: return not p.downed, 12.0)
	check(not p.downed and not inside(p) and p.global_position.distance_to(c.position) < 16.0, "a citadel close to where you fell is where you get up (%s, it stands at %s)" % [p.global_position, c.position])
	p.teleport(ground(0, -20)); await steps(3); p._safe_t = 0.0; p.take_damage(500, &"hit"); await secs(1.0); await until(func() -> bool: return not p.downed, 12.0); check(p.global_position.length() < 24.0, "else the Town Hall"); wake(false)
	await sweep()

## Is somebody standing in a building?
func inside(who: Node3D) -> bool:
	for x: Building in b.buildings.values():
		# On the sill of a gun port is a fine place to stand.
		if BuildSystem.is_wall(x.data) and x.level >= int(x.data.p("port", [0, 0, 99])[2]) and absf(absf(x.to_local(who.global_position).x) - 0.96) < 0.6 and who.global_position.y > x.position.y + 0.7: continue
		if BuildSystem._solid(x.data) and x.edge_distance(who.global_position) <= 0.05 and who.global_position.y < x.position.y + x.height() - 0.1: return true
	return false

func _walls() -> void:
	rich(); var g := lay("gate", Vector3(0, 0, -20), 0, 3.0); p.teleport(g.position + Vector3(0, 0.3, 4)); await secs(0.5)
	check(await walk(g.position + Vector3(0, 0, -5), 1.0, 4.0, false), "a player walks through a gate")
	await secs(1.0); check(g.open == 0.0, "it shuts again")
	var w := lay("wood_wall", Vector3(-12, 0, -20), 0, 3.0); p.teleport(w.position + Vector3(0, 0.3, 3)); await steps(5); p.bot_look(0, 0); p.bot_move(Vector2(0, -1)); await secs(1.0)
	check(p.global_position.z > w.position.z, "a wall stops a player"); p.teleport(w.position + Vector3(0, 0.3, 3)); await steps(5); p.bot_move(Vector2(0, -1)); await steps(20); p.bot_press("jump"); await secs(1.0)
	check(p.global_position.z < w.position.z - 1.0, "who can hop a level 1"); idle()
	# Gun ports: a shot goes through where the opening is, and hits the wall beside it. Nobody fits through.
	var shut := PackedStringArray(); var space := p.get_world_3d().direct_space_state
	for id: String in ["steel_wall", "titan_wall", "hush_wall", "gate"]:
		for l: int in [1, 3]:
			await sweep(); var g2 := b.place_free(id, ground(0, -20), 0, l); await steps(4); var at := g2.position
			var hits := func(x: float, y: float) -> bool: return not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(x, y, 4), at + Vector3(x, y, -4), 2 | 8)).is_empty()
			if hits.call(1.0, 1.3) or hits.call(-1.0, 1.3): shut.append("%s %d is shut" % [id, l])
			if not (hits.call(0.0, 1.3) and hits.call(1.0, 0.5) and hits.call(1.0, 1.95) and hits.call(1.9, 1.3)): shut.append("%s %d is open beside it" % [id, l])
			if id == "gate": continue
			p.teleport(at + Vector3(1.0, 0.3, 2.5)); await steps(5); p.bot_look(0, 0); p.bot_move(Vector2(0, -1)); p.bot_press("jump"); await secs(1.2); idle()
			if p.global_position.z < at.z: shut.append("through %s %d on foot" % [id, l])
	check(shut.is_empty(), "every gun port lets shots through and nobody else %s" % shut); await sweep(); w = lay("wood_wall", Vector3(-12, 0, -20), 0, 3.0)
	# Standing on it while it grows.
	p.teleport(w.position + Vector3(0, w.height() + 0.1, 0)); await secs(0.3); up(w); await secs(1.0); check(not inside(p), "growing walls lift or push whoever stands on them (%s)" % (p.global_position - w.position)); 
	# Standing on a tall one: they cannot reach you, so they chew the wall and do not bite your feet.
	await sweep(); w = lay("steel_wall", Vector3(0, 0, -20), 0, 3.0); up(w); p.teleport(w.position + Vector3(0, w.height() + 0.1, 0)); await secs(0.3); wake(); p.hp = p.max_hp
	for k in 8: h.spawn(0, w.position.x - 3 + k, w.position.z - 7)
	await secs(5.0); check(p.hp == p.max_hp and h.in_radius(p.global_position, 6.0, 1).size() < 8, "out of reach on a wall: %.0f HP, %d still under it" % [p.hp, h.in_radius(p.global_position, 6.0, 1).size()]); wake(false)
	await sweep(); await ring("wood_wall", 0); await ring("gate", 1)
	if Terrain.canyon(): await _lines()

## A closed ring with 45 degree corners: nothing gets in without breaking something.
func ring(id: String, lap: int) -> void:
	rich(); p.teleport(ground(0, -6)); await steps(3)
	var made := 0; var tried := 0
	# Octagon: four straight runs of three and four diagonal runs of four.
	for side in 4:
		var q := Basis(Vector3.UP, -side * PI * 0.5)
		for k in 3:
			tried += 1; if put(id, q * Vector3(-4 + k * 4, 0, -18), side * 2) : made += 1
		for k in 4:
			tried += 1; if put(id, q * Vector3(7.5 + k * 3, 0, -16.5 + k * 3), side * 2 + 7): made += 1
	h.nav.poll(true); h.nav.poll(true)
	var leak := flood()
	check(leak == "", "%s octagon (%d of %d pieces) is tight %s" % [id, made, tried, leak])
	await sweep()
## Straight walls from cliff to cliff, in the yard and up on the slope. No way past the ends.
func _lines() -> void:
	for z: float in [-25.0, -75.0, -111.0]:
		await sweep(); rich(); p.teleport(ground(0, 20)); await steps(2)
		for k in 6: if b.front() > z + 1.0: b.place_free("citadel", Vector3(0, 0, b.front() - 6.0))
		for x: Building in b.of_kind("relay").duplicate(): if absf(x.position.z - z) < 4.0: b.ev_removed(x.uid, false); b.place_free("citadel", Vector3(0, 0, z + 6.0))
		var made := 0; var why := {}
		for x in range(-46, 47, 4):
			var id := "gate" if absf(x) < 3.0 else "steel_wall"; var spot := b.snap(Vector3(x, 0, z), id, 0); var no := b.why_not(id, spot, 0)
			if no == "": cmd(&"build", &"cmd_place", [id, spot, 0]); made += 1
			else: why[no] = why.get(no, 0) + 1
		h.nav.poll(true); h.nav.poll(true); var gaps: Array[Vector2] = []
		var row := int((z + FlowField.HALF) * 0.5) * FlowField.N; row = FlowField.cell_of(0, z) - FlowField.cell_of(0, z) % FlowField.N
		for c in FlowField.N:
			var at := FlowField.cell_pos(row + c)
			if absf(at.x) < Terrain.HALF_W - 1.0 and h.nav.block[row + c] == 0: gaps.append(at)
		check(gaps.is_empty(), "a wall at z=%.0f closes the canyon (%d pieces, refused %s, gaps %s)" % [z, made, why, gaps])
		var worst := 0.0
		for x in b.of_kind("wall"):
			if Terrain.on_spur(x.position.x, x.position.z, 3.0): continue  # Let into the stone there.
			var arm := BuildSystem.wall_arm(x.rot)
			for e: float in [-1.0, -0.5, 0.5, 1.0]: worst = maxf(worst, absf(x.position.y - Game.terrain.height_at(x.position.x + arm.x * e, x.position.z + arm.z * e)))
		check(worst < 0.35, "its feet follow the ground (%.2f m off at most)" % worst)
	await sweep()
func put(id: String, at: Vector3, rot: int) -> Building:
	var spot := b.snap(at, id, rot); var n := b._next_uid
	var why := b.why_not(id, spot, rot)
	if why != "": note("%s at %s rot %d: %s" % [id, spot, rot, why]); return null
	cmd(&"build", &"cmd_place", [id, spot, rot]); return b.buildings.get(n)
## Walks the grid the way zombies step (diagonals included) from outside to the hall. "" when there is no way in.
func flood() -> String:
	var nav := h.nav; var start := FlowField.cell_of(0, -40); var seen := {start: true}; var todo := [start]
	while not todo.is_empty():
		var c: int = todo.pop_back(); var at := FlowField.cell_pos(c)
		if at.length() < 8.0: return "leaks at %s" % at
		if at.length() > 46.0: continue
		for o: int in [1, -1, FlowField.N, -FlowField.N, FlowField.N + 1, FlowField.N - 1, -FlowField.N + 1, -FlowField.N - 1]:
			if not seen.has(c + o) and nav.block[c + o] == 0: seen[c + o] = true; todo.append(c + o)
	return ""

## The riflemen of a camp we took shoot at anything in reach, which spoils a measurement.
func _posts(on: bool) -> void:
	for v in get_tree().root.find_children("*", "ObjectivesView", true, false): v.set_physics_process(on)

func _traps() -> void:
	_posts(false); rich(); wake(); p.teleport(ground(0, 26)); await steps(2)
	for q in ["spikes", "grinder", "mega_grinder"].map(func(id: String) -> Array: return [id, float(DB.building(id).lv("dps", 1))]):
		var x := lay(q[0], Vector3(0, 0, -20)); var i := still(0, x.position.x, x.position.z); var hp := h.hp[i]; await secs(2.0)
		var dps := (hp - h.hp[i]) / 2.0; check(absf(dps - q[1]) < q[1] * 0.12, "%s bites for %.0f a second" % [q[0], dps])
		if q[0] == "mega_grinder": h.hp[i] = 1.0; var before := Game.loot.count(); await secs(0.4); check(h.live[i] == 0 and Game.loot.count() > before and is_equal_approx(b.usd_bonus(x.position), float(x.data.p("usd_bonus"))), "and pays for the meal")
		h.clear(); b.cmd_sell(x.uid)
	var free := h.spawn(0, 30, -20); h.spd[free] = 3.6; await secs(2.0); var plain := Vector2(h.px[free] - 30, h.pz[free] + 20).length(); h.clear()
	var tar: Array[Building] = []; for k in 3: tar.append(lay("tar_pit", Vector3(22 - k * 4, 0, -14 + k * 2), 0, 4.0))
	h.nav.poll(true); h.nav.poll(true)
	var i := h.spawn(0, tar[0].position.x, tar[0].position.z); h.spd[i] = 3.6; await secs(1.0); var tarred := Vector2(h.px[i] - tar[0].position.x, h.pz[i] - tar[0].position.z).length()
	check(tarred < plain * 0.5 * 0.75, "tar slows (%.1f m, free %.1f m)" % [tarred, plain * 0.5])
	await sweep(); wake(false)

func _guns() -> void:
	_posts(false)
	rich(); wake(); p.teleport(ground(0, 26)); await steps(2)
	for id: String in ["watchtower", "gatling", "flamer", "frost", "railsniper", "tesla", "mortar", "artillery", "laser", "citadel"]:
		for lv in [1, 3]:
			var x := lay(id, Vector3(0, 0, -20)); up(x, lv); await secs(1.0)
			var far: float = {"flamer": 9.0, "artillery": 60.0, "mortar": 32.0}.get(id, 20.0); var i := still(0, x.position.x, x.position.z - far)
			var hp := h.hp[i]; var span := 48.0 if id == "artillery" else 12.0; await secs(span); var dps := (hp - h.hp[i]) / span; var book: float = x.data.raw.turret.dps[lv - 1]
			check(dps > book * 0.55, "%s level %d: %.0f a second on one target (book %.0f)" % [id, lv, dps, book])
			h.clear(); b.cmd_sell(x.uid)
	# Overclock
	var g := lay("gatling", Vector3(0, 0, -20)); var i := still(0, g.position.x, g.position.z - 18); await secs(1.5); var hp := h.hp[i]; await secs(5.0); var slow := hp - h.hp[i]
	var o := lay("overclock", Vector3(6, 0, -20)); up(o); await secs(1.0); hp = h.hp[i]; await secs(5.0); check((hp - h.hp[i]) / slow > 1.4 and (hp - h.hp[i]) / slow < 1.6, "level 3 overclock: x%.2f fire rate" % ((hp - h.hp[i]) / slow))
	b.cmd_sell(o.uid); await secs(1.0); hp = h.hp[i]; await secs(5.0); check(absf((hp - h.hp[i]) / slow - 1.0) < 0.1, "and back to normal without it")
	await sweep(); wake(false)

func _camp() -> void:
	rich(); wake(); p.teleport(ground(0, 26)); await steps(2)
	for id: String in ["barracks", "breach_squad", "rocket_bay"]:
		var x := lay(id, Vector3(0, 0, -20)); up(x); await secs(5.0); var n := Game.units.soldier_count(); check(n == int(x.data.raw.squad[2]), "%s fields %d" % [id, n])
		var ids: Array[int] = []; for k in 12: ids.append(h.spawn(0, x.position.x - 6 + k, x.position.z - 26))
		await secs(14.0); check(h.alive_count <= 2, "%s cleans up a dozen (%d left)" % [id, h.alive_count])
		h.clear(); b.cmd_sell(x.uid); await secs(0.2)
	check(Game.units.soldier_count() == 0, "no soldiers without a barracks")
	var q := lay("barracks", Vector3(0, 0, -20)); var f := lay("rally_flag", Vector3(20, 0, 10)); await secs(14.0)
	var there := 0; for at in Game.units.soldier_positions(): there += int(at.distance_to(f.position) < 9.0)
	check(there == 3, "rally flag gathers them (%d)" % there)
	b.cmd_sell(f.uid); b.cmd_sell(q.uid); wake(false)
	var m := lay("medic_tent", Vector3(0, 0, -20)); p.teleport(m.position + Vector3(0, 0.3, 6)); await steps(5); wake(); p.take_damage(60, &"hit"); var hp := p.hp; await secs(3.0)
	check(p.hp - hp > 30.0 and p.hp - hp < 42.0, "medic tent heals 12 a second (+%.0f in 3 s)" % (p.hp - hp))
	await sweep(); wake(false)
	# Drones.
	var hub := lay("scavenger_hub", Vector3(0, 0, -20)); up(hub); await secs(1.0); check(Game.units.fleet.drones.size() == 6, "a full hub flies six"); p.teleport(ground(0, 26)); var usd: int = Economy.bank.usd
	for k in 8: Game.loot.drop(ground(-24 + k * 6, -40), "usd", 50)
	await secs(16.0); check(Economy.bank.usd - usd == 400, "drones bring it all home (+%d)" % (Economy.bank.usd - usd))
	var bay := lay("repair_bay", Vector3(14, 0, 14)); up(bay); var w := lay("steel_wall", Vector3(-14, 0, 14)); b.damage(w.uid, 700); await secs(12.0); check(w.ratio() > 0.95, "repair drones mend a wall (%.2f)" % w.ratio())
	await sweep()

func _late() -> void:
	rich(); p.teleport(ground(0, -26)); await steps(2)
	var u := lay("auto_upgrader", Vector3(0, 0, -20)); var t := lay("watchtower", Vector3(8, 0, -18)); await secs(6.0); check(t.level == 3, "auto-upgrader takes a tower to level %d" % t.level)
	Economy.bank.usd = 1500; var t2 := lay("watchtower", Vector3(-8, 0, -18)); await secs(5.0); check(t2.level == 1, "but not below its reserve"); await sweep(); rich()
	var a := lay("aegis", Vector3(0, 0, -16)); var w := lay("wood_wall", Vector3(8, 0, -22)); await secs(0.5); b.damage(w.uid, 5000, &"boss")
	check(w.hp == w.max_hp() and a.shield_hp < 7100.0, "aegis soaks a blow (%.0f left)" % a.shield_hp); b.damage(w.uid, 7300, &"boss"); check(a.shield_down and w.hp < w.max_hp(), "breaks at 12,000")
	await secs(16.0); check(not a.shield_down and a.shield_hp > 3500.0, "and grows back (%.0f)" % a.shield_hp); await sweep(); rich(); wake()
	var o := lay("orbital_beacon", Vector3(0, 0, 18)); check(o != null, "orbital beacon fits"); await secs(0.5); check("orbital" in p.weapons.gadgets, "the beacon hands out its marker")
	var ids: Array[int] = []; for k in 30: ids.append(still(1, 20 + k % 6, -60 - k / 6, 2000.0))
	await secs(38.0); check(h.alive_count < 12, "it fires by itself within its interval (%d of 30 left)" % h.alive_count)
	h.clear(); for k in 30: still(1, -4 + k % 6, -38 - k / 6, 2000.0)
	p.weapons.equip(4, "orbital"); await secs(0.4); p.bot_look(0, 0.12); p.bot_press("fire"); await secs(9.0); check(h.alive_count < 12, "and answers the marker (%d of 30 left)" % h.alive_count)
	await sweep()
	var art := lay("artillery", Vector3(0, 0, 18)); await secs(0.5); check("flare" in p.weapons.gadgets, "artillery hands out flares"); for k in 30: still(1, -4 + k % 6, -38 - k / 6, 400.0)
	art.data = art.data; p.weapons._cds.clear(); p.weapons.equip(4, "flare"); await secs(0.4); p.bot_look(0, 0.12); p.bot_press("fire"); await secs(6.0); check(h.alive_count < 20, "and answers one (%d of 30 left)" % h.alive_count)
	await sweep(); wake(false)
