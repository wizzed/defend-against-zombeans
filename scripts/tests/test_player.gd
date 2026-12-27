extends Node
## Drives the real world headless: tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_player.tscn -- --test
var fails := 0
var p: PlayerController
var h: HordeManager
var SPOT := Vector3(0, 0, 40)

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func steps(n: int) -> void:
	for k in n: await get_tree().physics_frame

func keep_calm(on: bool) -> void:
	h.relaxed = on
	if Game.siren: Game.siren.relaxed = on

func home() -> void:
	p.bot_fire(false); p.bot_hold("alt_fire", false); p.bot_hold("sprint", false); p.bot_hold("jump", false); p.bot_move(Vector2.ZERO)
	p.teleport(Vector3(SPOT.x, Game.terrain.height_at(SPOT.x, SPOT.z) + 0.05, SPOT.z)); p.bot_look(PI, 0.0)

## A frozen target dead ahead with lots of health.
func dummy(t := 0, dist := 7.0, x := 0.0, hp := 1e6) -> int:
	var i := h.spawn(t, SPOT.x + x, SPOT.z + dist)
	h.hp[i] = hp; h.spd[i] = 0.0; h.stun_t[i] = 999.0
	return i

func aim_at(i: int, high := 0.0) -> void:
	var to := h.pos_of(i) + Vector3.UP * high - p.eye_pos()
	p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func _ready() -> void:
	BuildSystem.homes = false; GameState.reset(11)
	var w := GameWorld.new(); add_child(w)
	p = Game.player; h = Game.horde; p.virtual_input = true
	check(p.weapons != null and p.camera != null, "player is ready right after the world")
	if Game.director: Game.director.process_mode = Node.PROCESS_MODE_DISABLED
	if Game.hud: Game.hud.visible = false; Game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	await steps(10)
	_find_clearing()
	await _movement(); await _economy(); await _guns(); await _gadgets(); await _world(); await _health()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)

## Scenery moves around between builds: look for an open lane 26 m long and 6 m wide.
func _find_clearing() -> void:
	for k in 400:
		# The canyon lane runs south through the level yard, clear of the hall.
		var c := Vector3(randf_range(-40, 40), 0, randf_range(8, 11.5) if TestMap.canyon() else randf_range(32, 60)); var ok := true
		for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			for y: float in [0.5, 1.6]:
				var a := c + Vector3(x, Game.terrain.height_at(c.x + x, c.z - 4) + y, -4); var b := a + Vector3(0, 0, 30); b.y = Game.terrain.height_at(b.x, b.z) + y
				if not p.ray(a, b).is_empty(): ok = false
		if ok: SPOT = c; print("clearing at ", c); return

func _movement() -> void:
	home(); await steps(20)
	check(p.is_on_floor(), "stands on the ground")
	var a := p.global_position; p.bot_move(Vector2(0, -1)); await steps(60)
	var walked := p.global_position.distance_to(a)
	check(walked > 4.8 and walked < 6.2, "walks %.1f m in a second" % walked)
	p.bot_hold("sprint", true); await steps(20); a = p.global_position; await steps(60)
	check(p.global_position.distance_to(a) > 7.8 and p.stamina < 1.0, "sprints %.1f m, stamina %.2f" % [p.global_position.distance_to(a), p.stamina])
	home(); await steps(20)
	var top := 0.0; var base := p.global_position.y; p.bot_press("jump")
	for k in 60: await steps(1); top = maxf(top, p.global_position.y - base)
	check(top > 1.2 and top < 1.45, "jump apex %.2f m" % top)
	# A level 1 wood wall in the way.
	var wall := StaticBody3D.new(); wall.collision_layer = 2; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4, 1.7, 1.2); cs.shape = bx; wall.add_child(cs); add_child(wall)
	home(); wall.global_position = p.global_position + Vector3(0, 0.25, 4.0)
	await steps(5); p.bot_move(Vector2(0, -1)); await steps(60)
	check(p.global_position.z < SPOT.z + 4.0, "wall blocks walking"); home(); await steps(5)
	p.bot_move(Vector2(0, -1)); await steps(18); p.bot_press("jump"); await steps(70)
	check(p.global_position.z > SPOT.z + 4.6, "hops a 1.1 m wall (z +%.1f)" % (p.global_position.z - SPOT.z))
	wall.global_position.y -= 0.8; home(); await steps(5); p.bot_move(Vector2(0, -1)); await steps(80)
	check(p.global_position.z > SPOT.z + 5.0, "steps over a 0.3 m ledge"); wall.free()
	var rim := Vector3(Terrain.HALF_W - 3.0 if TestMap.canyon() else 236.0, 0, 0); p.teleport(TestMap.ground(rim.x, 0) + Vector3.UP); p.bot_look(-PI / 2, 0); p.bot_move(Vector2(0, -1)); await steps(60)
	check(Terrain.inside(p.global_position.x, p.global_position.z, -0.6), "stays inside the valley (x %.1f)" % p.global_position.x)
	p.set_gear("boots", 2); home(); await steps(10)
	p.bot_move(Vector2(0, -1)); p.bot_hold("sprint", true); await steps(2); p.bot_press("jump"); await steps(12)
	check(p.dash_cd <= 0.0 and p.global_position.y > base + 0.8, "sprint and jump is a jump, with the boots on too (%.1f m up)" % (p.global_position.y - base)); await steps(40)
	p.hp = p.max_hp; a = p.global_position; p.bot_press("dash"); await steps(4); p.take_damage(10.0); var kept := p.hp == p.max_hp; p.take_damage(10.0, &"hit"); var felt := p.hp < p.max_hp; await steps(11)
	check(kept and felt, "bites slip off a dash, a blow does not"); p.hp = p.max_hp
	check(p.global_position.distance_to(a) > 4.5 and p.dash_cd > 3.0, "dash covers %.1f m in 0.25 s" % p.global_position.distance_to(a))
	p.set_gear("boots", 3); home(); await steps(30); base = p.global_position.y; p.dash_cd = 0.0
	p.bot_hold("jump", true); top = 0.0
	for k in 110: await steps(1); top = maxf(top, p.global_position.y - base)
	check(top > 3.0, "hover reaches %.1f m" % top)
	p.set_gear("boots", 0); home(); await steps(60)

func _economy() -> void:
	Economy.bank = {"usd": 100}
	p.teleport(Vector3(-11, 0.2, -1)); await steps(3)
	p.weapons.buy("pump"); check(not "pump" in p.weapons.owned and Economy.bank.usd == 100, "cannot buy without money")
	Economy.bank.usd = 1000; var pump := int(DB.weapon("pump").cost.usd)
	p.weapons.buy("pump"); check("pump" in p.weapons.owned and p.weapons.current_id() == "pump" and Economy.bank.usd == 1000 - pump, "bought and equipped the pump")
	p.weapons.buy("pump"); check(Economy.bank.usd == 1000 - pump, "no double charge")
	if not Game.build.of_kind("armory").is_empty():
		home(); await steps(2); p.weapons.buy("revolvers"); check(not "revolvers" in p.weapons.owned, "no shopping far from the Armory"); p.teleport(Vector3(-11, 0.2, -1)); await steps(3)
	p.buy_gear("vest"); check(p.gear.vest == 1 and is_equal_approx(p.max_hp, 150.0) and is_equal_approx(p.hp, 150.0), "vest adds 50 HP")
	p.weapons.buy_gadget("frag"); check("frag" in p.weapons.gadgets, "bought frags")
	Economy.bank = {"usd": 999999}
	for id in DB.weapons: p.weapons.buy(id)
	for id in DB.gadgets: p.weapons.buy_gadget(id)
	check(p.weapons.owned.size() == 23, "owns %d guns" % p.weapons.owned.size())

func _guns() -> void:
	keep_calm(false)
	for id in DB.weapons:
		var w := DB.weapon(id); h.clear(); home(); keep_calm(false)
		p.weapons.equip(w.slot, id); p.weapons.refill(); p.weapons.heat = 0.0
		await steps(30)
		var d := 7.0 if w.range < 30 else 14.0
		var i := dummy(3 if w.p("armor_ignore") > 0.0 or w.p("acid") > 0.0 else 0, d); var j := dummy(0, d + 2.0)
		await steps(4); aim_at(i)
		var ammo0: int = p.weapons.ammo[id]
		p.bot_fire(true); await steps(90); p.bot_fire(false)
		await steps(30)
		var dealt := 1e6 - h.hp[i]; var spent: int = ammo0 - int(p.weapons.ammo[id])
		var shots := 1.5 * w.rate; var full := shots * w.dmg * w.pellets
		var ok := h.live[i] == 1 and dealt >= w.dmg * 0.55
		check(ok, "%-16s dealt %7.0f in 1.5 s (book %6.0f), used %d" % [id, dealt, full, spent])
		if w.mag > 0: check(spent == 0 if p.weapons.refilling else spent > 0, "%s: %d shots gone, %s" % [id, spent, "beside the crate" if p.weapons.refilling else "out in the field"])
		elif w.endless: check(p.weapons.heat <= 0.0 and p.weapons.shots_left(id) == -1, "%s has no ammo to spend" % id)
		else: check(p.weapons.heat > 0.0, "arc cannon heats up")
		if w.p("pierce", 0) > 0: check(h.hp[j] < 1e6, "%s goes through" % id)
		if w.p("slow") > 0.0: check(h.slow_t[i] > 0.0, "cryo slows")
		if w.p("burn") > 0.0: check(h.burn_t[i] > 0.0, "flames burn")
		if w.p("acid") > 0.0: check(h.acid_t[i] > 0.0, "acid strips")
	# Headshot, ammo, alt fire, chain, EMP.
	h.clear(); home(); p.weapons.equip(2, "pistol"); p.weapons.refill(); p.weapons.cancel(); await steps(25)
	var i := dummy(0, 6.0, 0.0, 20.0); await steps(4); aim_at(i, 0.55); p.bot_press("fire"); await steps(4)
	check(h.live[i] == 1, "one pistol headshot is not enough"); await steps(20); aim_at(i, 0.55); p.bot_press("fire"); await steps(4)
	check(h.live[i] == 0, "two drop a Shambler")
	var n0 := int(GameState.stats[p.peer].get("shots", 0)); p.bot_fire(true); await steps(600); p.bot_fire(false)
	check(int(GameState.stats[p.peer].shots) - n0 > 35, "and never runs dry: %d shots in ten seconds" % (int(GameState.stats[p.peer].shots) - n0))
	var ws := p.weapons; var mag := ws.mag_size("carbine"); ws.give("carbine"); p.teleport(Vector3(0.0, Game.terrain.height_at(0.0, -45.0) + 0.3, -45.0)); await steps(40); check(not ws.refilling and ws.ammo.carbine == mag and ws.shots_left("carbine") == mag, "out in the field with all %d shots" % mag)
	n0 = int(GameState.stats[p.peer].shots); p.bot_fire(true); await steps(600); var shot := int(GameState.stats[p.peer].shots) - n0; check(shot > DB.weapon("carbine").rate * 9.0 and ws.ammo.carbine == mag - shot, "ten seconds without a pause: %d shots, %d left" % [shot, ws.ammo.carbine])
	ws.ammo.carbine = 5; n0 = int(GameState.stats[p.peer].shots); await steps(120); check(int(GameState.stats[p.peer].shots) - n0 == 5 and ws.ammo.carbine == 0, "empty is empty"); p.bot_fire(false)
	ws.refilling = false; p.teleport(Vector3(-12.0, Game.terrain.height_at(-12.0, -20.0) + 0.3, -20.0)); await steps(40); check(not ws.refilling and ws.ammo.carbine == 0, "in the village, away from hall and crate, it stays empty"); var box := Game.build.place_free("ammo_crate", Game.build.snap(p.global_position + Vector3(4, 0, 0), "ammo_crate", 0)); await steps(40); check(ws.refilling and ws.ammo.carbine == mag and ws.shots_left("carbine") == -1, "beside an ammo crate: full, and nothing counts")
	p.bot_fire(true); await steps(200); p.bot_fire(false); check(ws.ammo.carbine == mag, "and it stays full while firing"); ws.give("arccannon"); await steps(30); var burn := func() -> float:
		ws.heat = 0.0; ws.overheated = false; ws._cool = 0.0; await steps(2); var n1 := int(GameState.stats[p.peer].shots); p.bot_fire(true); await steps(60); p.bot_fire(false); return ws.heat / maxf(1.0, int(GameState.stats[p.peer].shots) - n1)
	var near_heat: float = await burn.call(); ws.heat = 0.0; ws.overheated = false; p.bot_fire(true); var hot := false; for k in 700: await steps(1); hot = hot or ws.overheated
	p.bot_fire(false); check(hot, "the arc cannon still overheats beside the crate"); var here := p.global_position; p.teleport(Vector3(0.0, Game.terrain.height_at(0.0, -45.0) + 0.3, -45.0)); await steps(40); var far_heat: float = await burn.call(); p.teleport(here); await steps(40)
	check(is_equal_approx(near_heat * 2.0, far_heat) and far_heat > 0.0, "but half as fast as out in the field: %.3f a shot, %.3f" % [near_heat, far_heat]); ws.equip(1, "carbine"); await steps(30); Game.build.damage(box.uid, 1e9); await steps(40); check(not ws.refilling and ws.shots_left("carbine") == mag, "with the crate gone it counts again"); home(); await steps(20)
	p.weapons.equip(1, "doublebarrel"); p.weapons.refill(); await steps(25); h.clear(); i = dummy(0, 4.0); await steps(4); aim_at(i)
	p.bot_press("alt_fire"); await steps(3); check(1e6 - h.hp[i] > 120.0, "both barrels: %.0f" % (1e6 - h.hp[i])); await steps(20)
	p.weapons.equip(3, "arccannon"); h.clear(); await steps(25)
	var ids: Array[int] = []; for k in 6: ids.append(dummy(0, 10.0 + k * 2.0, 0.6 * (k % 2)))
	await steps(4); aim_at(ids[0]); p.bot_press("fire"); await steps(3)
	check(ids.filter(func(q: int) -> bool: return h.hp[q] < 1e6).size() >= 5, "arc cannon chains"); p.weapons.heat = 0.0
	p.weapons.equip(1, "pulsedmr"); p.weapons.refill(); h.clear(); await steps(25); i = dummy(0, 10.0); var n := dummy(0, 11.0, 1.8); h.stun_t[n] = 0.0
	await steps(4); aim_at(i)
	for k in 4: p.bot_press("fire"); await steps(14)
	check(h.stun_t[n] > 0.0 or h.hp[n] < 1e6, "every fourth pulse shot is an EMP")
	p.weapons.equip(3, "rocketpod"); p.weapons.refill(); h.clear(); await steps(25); i = dummy(0, 18.0); await steps(4); aim_at(i); p.bot_press("alt_fire"); await steps(60)
	check(p.weapons.ammo.rocketpod == p.weapons.mag_size("rocketpod") - 4 and 1e6 - h.hp[i] > 500.0, "salvo of four: %.0f" % (1e6 - h.hp[i]))
	p.weapons.equip(1, "sniper"); await steps(25); p.bot_hold("alt_fire", true); await steps(20); check(p.weapons.scoped() and p.weapons.zoom_amount() > 3.9, "sniper scope"); p.bot_hold("alt_fire", false); await steps(15)
	h.clear()

func _gadgets() -> void:
	home(); keep_calm(false); await steps(5)
	p.weapons._cds.clear()
	var i := dummy(0, 9.0, 0.0, 1e5); await steps(3); p.bot_look(PI, -0.1)
	p.weapons.equip(4, "frag"); await steps(20); p.bot_press("fire"); await steps(3)
	check(Game.gadgets.live.size() == 1 and p.weapons.gadget_cd("frag") > 7.0, "frag is flying"); await steps(110)
	check(h.hp[i] < 1e5, "frag hurts: %.0f" % (1e5 - h.hp[i]))
	p.weapons.equip(4, "decoy"); await steps(20); p.bot_press("gadget"); await steps(60); h.clear()
	var c := h.spawn(0, SPOT.x + 9, SPOT.z + 9); var at: Vector3 = Game.gadgets.live[0].p if Game.gadgets.live.size() else Vector3.INF
	p.teleport(Vector3(0, 3, -60)); await steps(200)
	check(h.live[c] == 1 and Vector2(h.px[c] - at.x, h.pz[c] - at.z).length() < 6.0, "decoy lures"); await steps(420)
	check(Game.gadgets.live.is_empty(), "decoy went off")
	home(); h.clear(); p.weapons.equip(4, "cryomine"); await steps(20); p.bot_look(PI, -0.5); p.bot_press("fire"); await steps(90)
	i = dummy(0, 4.0); await steps(20); check(h.slow_t[i] > 0.0 or Game.gadgets.live.size() == 0, "cryo mine triggers")
	h.clear()

func _world() -> void:
	keep_calm(true); h.clear(); p.weapons.equip(2, "pistol")
	var s := Game.build.of_kind("siren")
	if not s.is_empty():
		p.teleport(s[0].global_position + Vector3(0, 0.2, 4.5)); await steps(12); check(p._target.get("kind", "") == "siren", "siren prompt")
		p.teleport(Game.build.of_kind("armory")[0].global_position + Vector3(0, 0.2, 4.5)); await steps(12); check(p._target.get("kind", "") == "armory", "armory prompt")
	var n := 0
	while n < Game.terrain.nodes.size() and Game.terrain.nodes[n].taken: n += 1
	var np: Vector3 = Game.terrain.nodes[n].pos; var was: int = Economy.bank.usd; var res := "usd"
	p.teleport(np + Vector3(-np.x, 0, -np.z).normalized() * 2.0 + Vector3.UP * 0.6); await steps(15)
	p.bot_hold("interact", true); await steps(140); p.bot_hold("interact", false)
	# What is found outside is carried, and counts once it is home.
	check(Game.objectives.load_of(p.peer).get(res, 0) > 0 and Economy.bank[res] == was, "salvage is carried: %s" % Game.objectives.load_of(p.peer))
	p.teleport(Vector3(0, 0.3, 14)); await steps(40); check(Economy.bank[res] > was and Game.objectives.load_of(p.peer).is_empty(), "salvage: +%d %s once home" % [Economy.bank[res] - was, res])
	Game.horde.clear()  # Whoever the noise has woken.
	Economy.bank = {"usd": 999999}
	var pad := Game.build.place_free("jump_pad", Vector3(-9, 0, 17)); await steps(3)
	p.bot_look(PI, 0); p.teleport(pad.global_position + Vector3(0, 0.6, 0)); var a := p.global_position; var out := 0.0
	for k in 110: await steps(1); out = maxf(out, Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length())
	check(out > 18.0 and out < 27.0, "jump pad throws %.1f m" % out)
	var gate := Game.build.place_free("portal", Vector3(16, 0, 18)); await steps(3)
	p.teleport(gate.global_position + Vector3(0, 0.6, 0)); await steps(20); check(p.global_position.distance_to(Vector3(0, 0, 7.5)) < 2.5, "portal leads to the Town Hall")
	await steps(130); p.bot_hold("interact", true); await steps(4); p.bot_hold("interact", false); await steps(6); check(p.global_position.distance_to(gate.global_position) < 5.0, "and back")
	# Build mode places what the ghost shows; the wrench repairs it.
	home(); p.teleport(Vector3(6, 0.2, 14)); p.bot_look(PI, -0.35); p.select_building("wood_wall"); await steps(5); var c := Game.build.count("wood_wall")
	p.bot_press("fire"); p.bot_hold("fire", true); await steps(6)
	for k in 40: p.bot_look(PI + k * 0.045, -0.35); await steps(1)
	p.bot_fire(false); await steps(8); check(Game.build.count("wood_wall") >= c + 2, "drag lays a wall run (%d) %s at %s" % [Game.build.count("wood_wall") - c, Game.build.why_not("wood_wall", Game.build.snap(p.build_point(), "wood_wall", 0), 0), p.build_point()])
	p.set_build_mode(false); p.weapons.equip(4, "wrench"); await steps(20)
	var last: Array = Game.build.of_kind("wall"); if not last.is_empty(): var to: Vector3 = last[-1].center() - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); await steps(4)
	var b := p.aimed_building(8.0)
	if b:
		p.teleport(b.global_position + Vector3(0, 0.2, -2.4)); p.bot_look(PI, -0.5); await steps(3); b.hp = 100.0; p.bot_fire(true); await steps(60); p.bot_fire(false); check(b.hp > 125.0, "wrench repairs (%.0f)" % b.hp)
		p.bot_press("interact"); await steps(14); p.bot_press("interact"); await steps(3); check(b.level >= 2, "E upgrades with the wrench out")
	else: check(false, "aims at the wall")

func _health() -> void:
	home(); keep_calm(false); p.set_gear("vest", 0); p.hp = p.max_hp; await steps(5)
	var t := 0
	while not p.downed and t < 900: p.take_damage(8.0); p.take_damage(8.0); await steps(2); t += 2
	check(t > 95 and t < 200, "a big crowd takes %.1f s to drop you" % (t / 60.0))
	check(p.downed, "downed"); await steps(int(p.down_t * 60.0) + 20)
	check(not p.downed and p.hp >= p.max_hp * 0.5 and p.hp < p.max_hp * 0.7 and p.global_position.distance_to(Game.world.spawn_point()) < 5.0, "back at the Town Hall with half health")
	p.hp = p.max_hp; p.take_damage(40.0); check(p.hp == p.max_hp, "nothing hurts in the first moments"); await steps(200); p.hp = p.max_hp; p.take_damage(40.0); check(is_equal_approx(p.hp, 60.0), "one big hit lands in full"); await steps(480)
	check(p.hp > 90.0, "regenerates after five quiet seconds (%.0f)" % p.hp)
	h.clear(); home(); await steps(3); print("calm? ", h.relaxed, " vol ", Game.siren.volume if Game.siren else -1); keep_calm(false)
	for k in 14: h.spawn(0, SPOT.x + randf_range(-3, 3), SPOT.z + 5 + randf() * 3)
	p.hp = 100.0; await steps(150); check(p.hp < 100.0 or p.downed, "zombies find and hurt the player (%.0f HP)" % p.hp)
	h.clear(); home(); if p.downed: p.revive(1.0)
	p.hp = 100.0; await steps(3)
	p.set_build_mode(true); p.select_building("wood_wall"); p.bot_press("rotate_build"); await steps(3); check(p.build_mode and p.build_rot == 1, "build mode rotates")
	await steps(40); check(p.overhead, "overhead camera"); p.set_build_mode(false); check(not p.overhead, "leaves overhead")
