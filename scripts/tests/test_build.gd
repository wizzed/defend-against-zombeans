extends Node
## Headless checks for base building. Run: tools/gd.sh <sandbox> --headless res://scripts/tests/test_build.tscn
var fails := 0
var b: BuildSystem
var h: HordeManager
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func rich() -> void:
	for k in Economy.KEYS: Economy.bank[k] = 1_000_000
func put(id: String, at: Vector3, rot := 0) -> Building:
	var before := b.buildings.size()
	b.cmd_place(id, at, rot)
	return b.buildings.values()[-1] if b.buildings.size() > before else null
func step(n: int) -> void:
	b.town_hall.hp = b.town_hall.max_hp()
	for k in n: h.tick(); b._physics_process(HordeManager.DT); b.passives._physics_process(HordeManager.DT)

func _ready() -> void:
	BuildSystem.homes = false; GameState.reset(7)
	add_child(Terrain.new())
	h = HordeManager.new(); add_child(h); h.set_physics_process(false)
	b = BuildSystem.new(); b.grace = 0.0; add_child(b); b.set_physics_process(false); b.passives.set_physics_process(false)
	if TestMap.canyon(): add_child(Objectives.new())
	add_child(LootManager.new()); add_child(SirenController.new())
	Economy.reset(); b.setup()
	GameState.phase = GameState.Phase.PLAYING
	_placement(); _walls(); _border(); _money(); _nav(); _shield(); _passive(); _snapshot(); _scale()
	_defeat()
	await get_tree().process_frame
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)

func _placement() -> void:
	check(b.town_hall and b.town_hall.uid == 1 and b.count("siren") == 1 and b.count("armory") == 1, "starters placed")
	check(b.buildings[2].position.is_equal_approx(Vector3(11, 0, -8)), "siren at its spot")
	Economy.bank.usd = 10
	check(b.why_not("watchtower", b.snap(Vector3(0, 0, 15), "watchtower", 0), 0).begins_with("Need $%d" % (int(DB.building("watchtower").cost.usd) - 10)), "cost reason: " + b.why_not("watchtower", Vector3(1, 0, 15), 0))
	check(put("watchtower", Vector3(0, 0, 15)) == null and Economy.bank.usd == 10, "poor bank builds nothing and pays nothing")
	rich()
	check(b.why_not("watchtower", Vector3(1, 0, 1), 0) == "Blocked by Town Hall", "overlap reason")
	var cn := TestMap.canyon(); check(b.why_not("watchtower", Vector3(1, 0, -35), 0) == (BuildSystem.NOT_OURS if cn else "No power here. Build a relay close by") and b.why_not("wood_wall", Vector3(1, 0, -35), 0) == (BuildSystem.NOT_OURS if cn else "Too far out. Build a relay first"), "border reason")
	check(b.why_not("town_hall", Vector3(15, 0, 15), 0) != "", "no second Town Hall")
	if TestMap.canyon():
		check(b.why_not("relay", Vector3(0, 0, b.front() - 20.0), 0) == BuildSystem.NOT_OURS and b.why_not("relay", Vector3(0, 0, Terrain.FRONT_MAX - 13.0), 0) != "", "no relay on their land, nor under the Evil Towers")
		check(b.why_not("wood_wall", Vector3(49.5, 0, 0), 0) == "Too close to the cliffs" and b.why_not("wood_wall", Vector3(0, 0, Terrain.BACK + 3.0), 0) == "Too close to the cliffs", "nothing in the cliffs")
	else:
		check(b.why_not("relay", Vector3(50, 0, 0), 0) == "", "relay may sit outside")
		check(b.why_not("relay", Vector3(120, 0, 0), 0) == "" and b.why_not("relay", Vector3(0, 0, 145), 0) == "Too close to their burrows", "far out too, only not where they climb out")
	check(b.why_not("amplifier", Vector3(-20, 0, 10), 0).begins_with("Needs a Siren"), "amplifier needs a siren")
	check(b.why_not("amplifier", Vector3(16, 0, -14), 0) == "", "amplifier beside the siren")
	var p := PlayerController.new(); add_child(p); p.global_position = Vector3(1, 0.2, 15); Game.players[1] = p
	check(b.why_not("watchtower", Vector3(1, 0, 15), 0) == "Someone is standing there", "not on a player")
	check(b.why_not("spikes", Vector3(2, 0, 16), 0) == "", "floor traps may go under a player")
	p.global_position = Vector3(0, 0, -140)
	b.cmd_place("watchtower", Vector3(NAN, 0, 0), 0); b.cmd_place("nope", Vector3.ZERO, 0)
	var w := put("watchtower", Vector3(0.3, 0, 15.2))
	check(w and w.position.is_equal_approx(Vector3(1, 0, 15)), "watchtower snapped to a cell center")
	check(w.cells.size() == 1 and h.nav.block[w.cells[0]] == w.uid, "one blocked cell")
	check(w.body.collision_layer == 2, "body on the building layer")
	var g := put("gate", Vector3(-8, 0, 15))
	check(g.body.collision_layer == 8, "gate on the gate layer")
	var s := put("spikes", Vector3(8, 0, 16))
	check(s.body == null and h.nav.block[s.cells[0]] == 0 and is_equal_approx(h.nav.haz_dps[s.cells[0]], float(s.data.lv("dps", 1))), "spikes: hazard, no body, no block")
	check(b.building_at(Vector3(8, 0, 16)) == s and b.pick(Vector3(8, 3, 20), Vector3(0, -0.6, -0.8).normalized(), 8) == s, "pick finds floor traps")
	check(b.pick(Vector3(1, 1.5, 20), Vector3.FORWARD, 10) == w, "pick finds the tower")
	check(b.nearest(Vector3(2, 0, 15), 10) == w and b.nearest(Vector3(2, 0, 15), 10, func(x: Building) -> bool: return x != w) == s, "nearest with filter")
	var mg := b.place_free("mega_grinder", Vector3(-18, 0, 0))
	check(mg.body.get_child_count() == 2 and is_equal_approx(absf(mg.body.get_child(0).position.x), mg.data.size.x * 0.375) and mg.data.size.x == 6.0, "mega grinder: open tunnel, solid sides")
	b.cmd_sell(mg.uid)
	b.cmd_sell(s.uid)
	check(is_zero_approx(h.nav.haz_dps[FlowField.cell_of(7, 15)]), "hazard gone after selling")
	p.global_position = g.position + Vector3(0, 0.2, 2.5)
	for k in 40: b.visuals._process(1 / 30.0)
	var lift := g.doors[0].position.y - g.door_y[0] if g.doors.size() > 0 else 0.0
	check(g.open == 1.0 and (g.doors.is_empty() or absf(lift - 2.25) < 0.01), "gate opens for a player (%.2f m)" % lift)
	p.global_position = Vector3(0, 0, -140)
	for k in 40: b.visuals._process(1 / 30.0)
	check(g.open == 0.0, "and closes behind them")
	b.cmd_sell(w.uid); b.cmd_sell(g.uid)

func _walls() -> void:
	# A straight run, clicked sloppily.
	var row: Array[Building] = []
	for k in 4: row.append(put("wood_wall", Vector3(-8 + k * 4 + 0.6, 0, 20.4)))
	check(not row.has(null), "straight walls chain")
	var gap := 0.0
	for k in 3: gap = maxf(gap, absf(row[k + 1].position.x - row[k].position.x - 4.0))
	check(gap < 0.001 and h.nav.leap[row[0].cells[0]] == 1, "no gaps, level 1 leapable")
	var corner := put("wood_wall", Vector3(6.7, 0, 22.2), 2)
	check(corner != null and (corner.position - BuildSystem.wall_arm(2)).distance_to(row[3].position + BuildSystem.wall_arm(0)) < 0.01, "a 90 degree corner shares its end point %s" % (corner.position if corner else Vector3.ZERO))
	check(put("wood_wall", row[1].position) == null, "no wall inside a wall")
	# Diagonal: hook onto the left end and run outwards, then come back to straight.
	var d1 := put("wood_wall", row[0].position + Vector3(-3.4, 0, -1.6), 3)
	var end0 := row[0].position - BuildSystem.wall_arm(0)
	check(d1 != null and minf((d1.position + BuildSystem.wall_arm(3)).distance_to(end0), (d1.position - BuildSystem.wall_arm(3)).distance_to(end0)) < 0.01, "diagonal hooks onto the wall end")
	var d2 := put("wood_wall", d1.position + Vector3(-3.3, 0, -2.8), 3)
	check(d2 != null and absf(d2.position.distance_to(d1.position) - 4.243) < 0.01, "diagonals chain")
	var s2 := put("wood_wall", d2.position + Vector3(-1.4, 0, -3.6), 2)
	check(s2 != null, "straight wall continues from a diagonal")
	if s2:
		var e := d2.position - BuildSystem.wall_arm(3)
		check(minf((s2.position + BuildSystem.wall_arm(2)).distance_to(e), (s2.position - BuildSystem.wall_arm(2)).distance_to(e)) < 0.01, "and shares its end point")
	# No holes: flood fill from outside must not get in through the joints.
	var ok := true
	for w: Building in [d1, d2]:
		for t in range(1, 20):
			var q := w.position + BuildSystem.wall_arm(3) * (t / 10.0 - 1.0)
			if h.nav.block[FlowField.cell_of(q.x, q.z)] == 0: ok = false
	check(ok, "diagonal center line is fully blocked")
	# Shared cells: selling one wall must not open its neighbour.
	b.cmd_sell(d1.uid)
	ok = true
	for c in d2.cells + row[0].cells: ok = ok and h.nav.block[c] != 0
	check(ok, "neighbours keep their cells")
	for x in b.of_kind("wall").duplicate(): b.cmd_sell(x.uid)
	var left := 0; var cost := 0.0
	for c in FlowField.N * FlowField.N:
		if h.nav.block[c] > 4: left += 1
		if h.nav.block[c] == 0: cost += h.nav.extra[c]
	check(left == 0 and is_zero_approx(cost), "all wall cells freed, no leftover cost (%d, %.2f)" % [left, cost])

func _border() -> void:
	if not TestMap.canyon(): _border_ring(); return
	var n := [0]; b.border_changed.connect(func() -> void: n[0] += 1)
	var reach: float = DB.building("relay").p("border"); var first := b.front()
	check(is_equal_approx(first, Terrain.FRONT) and b.inside_border(Vector3(40, 0, -29)) and not b.inside_border(Vector3(0, 0, -31)) and b.border_distance(Vector3(0, 0, -40)) == 10.0, "the first line stands at %.0f, cliff to cliff" % first)
	check(b.why_not("relay", b.snap(Vector3(11, 0, -37), "relay", 0), 0) == BuildSystem.NOT_OURS, "nothing beyond it, not even a relay")
	var r1 := b.place_free("relay", Vector3(11, 0, -37)); b._update_border()
	check(n[0] >= 1 and b.front() < first - reach * 0.5, "land that is won carries it to %.0f" % b.front())
	check(b.inside_border(Vector3(40, 0, -45)) and h.nav.border[FlowField.cell_of(40, -45)] == 1, "over the whole width, and the border bytes follow")
	check(h.nav.sources.has(r1.uid) and h.nav.sources[r1.uid].offset > 5.0, "relay is a flow source")
	h.tick(); check(absf(h.pace_at(0, b.front() + 4.0) - 1.0) < 0.03 and h.pace_at(0, Terrain.DREAD) > 1.45, "zombies run by the portal and walk at the line")
	var alarm := [0]; b.breached.connect(func(_x: Building) -> void: alarm[0] += 1)
	for k in 10: b.damage(r1.uid, 5.0)
	check(alarm[0] == 1, "breach alarm is rate limited"); var rang := Audio._alarm_ms; var news := []
	var on := func(x: Building, d: bool) -> void: news.append([x.uid, d])
	b.struck.connect(on); b._struck_at.clear(); b.damage(r1.uid, 5.0); check(news == [[r1.uid, false]] and Audio._alarm_ms == rang, "a hit is a yellow mark, no sound"); b.damage(r1.uid, r1.hp - r1.max_hp() * 0.2); b.damage(r1.uid, 1.0); check(news.size() == 2 and news[1][1] and Audio._alarm_ms > rang and Reticle._red({"b": r1}), "nearly gone: red, and the alarm once"); b.struck.disconnect(on); var line := b.front(); b.damage(r1.uid, 1e6)
	check(not b.buildings.has(r1.uid) and b.front() == line and not h.nav.sources.has(r1.uid), "losing the relay costs no land")
	Game.objectives.claim_to(-900.0); b._update_border(); check(is_equal_approx(b.front(), Terrain.FRONT_MAX), "all of it won: %.0f" % b.front())
	check(b.why_not("artillery", Vector3(0, 0, Terrain.FRONT_MAX - 13.0), 0) != "" and b.why_not("citadel", Vector3(0, 0, Terrain.FRONT_MAX - 13.0), 0).begins_with("The Dread Towers"), "nothing goes up under the Evil Towers")

func _border_ring() -> void:
	var n := [0]; b.border_changed.connect(func() -> void: n[0] += 1)
	check(b.bubbles().size() == 1 and b.inside_border(Vector3(27, 0, 0)) and not b.inside_border(Vector3(29, 0, 0)), "Town Hall bubble is 28 m")
	var r1 := put("relay", Vector3(50, 0, 0)); var r2 := put("relay", Vector3(98, 0, 0))
	check(r1 and r2 and n[0] == 2 and b.bubbles().size() == 3, "two relays chained")
	check(b.inside_border(Vector3(120, 0, 0)) and h.nav.border[FlowField.cell_of(120, 0)] == 1, "border bytes follow")
	check(h.nav.sources.has(r1.uid) and h.nav.sources[r1.uid].offset > 5.0, "relay is a flow source")
	var alarm := [0]; b.breached.connect(func(_x: Building) -> void: alarm[0] += 1)
	for k in 10: b.damage(r1.uid, 5.0)
	check(alarm[0] == 1, "breach alarm is rate limited")
	b.damage(r1.uid, 1e6)
	check(not b.buildings.has(r1.uid) and b.bubbles().size() == 2 and not b.inside_border(Vector3(45, 0, 0)), "dead relay drops its bubble")
	check(b.inside_border(Vector3(98, 0, 0)) and r2.connected, "the outer one holds its own")
	check(not h.nav.sources.has(r1.uid) and h.nav.border[FlowField.cell_of(45, 0)] == 0, "source and bytes cleared")
	var r3 := put("relay", Vector3(50, 0, 0))
	check(b.bubbles().size() == 3 and r2.connected, "rebuilding reconnects the chain")
	b.cmd_sell(r2.uid); b.cmd_sell(r3.uid)
	b.ev_upgraded(1, 2, 1)
	check(b.inside_border(Vector3(32, 0, 0)) and b.town_hall.max_hp() == 4000.0, "Town Hall upgrade adds 5 m")

func _money() -> void:
	Game.siren.relaxed = true; GameState.run_time = 100.0
	rich()
	var steel := DB.building("steel_wall"); var usd := int(steel.cost.usd)
	var w := put("steel_wall", Vector3(0, 0, 21))
	check(Economy.bank.usd == 1_000_000 - usd, "price paid")
	check(b.sell_value(w) == {"usd": usd}, "full refund while relaxed and fresh")
	GameState.run_time = 116.0
	check(b.sell_value(w).usd == int(usd * 0.8), "80% later")
	GameState.run_time = 101.0; Game.siren.relaxed = false
	check(b.sell_value(w).usd == int(usd * 0.8), "80% while the siren runs")
	b.damage(w.uid, w.max_hp() * 0.5)
	check(is_equal_approx(w.ratio(), 0.5), "half damaged")
	b.cmd_upgrade(w.uid)
	check(w.level == 2 and is_equal_approx(w.ratio(), 0.5) and w.max_hp() == float(steel.hp[1]), "upgrade keeps the hp ratio")
	check(b.sell_value(w).usd == int((usd + int(steel.upgrade_cost(1).usd)) * 0.8 * w.ratio()), "upgrades are refunded too, less the damage")
	var before: int = Economy.bank.usd
	for k in 100: b.cmd_repair(w.uid, 20.0)
	var paid: int = before - Economy.bank.usd
	check(is_equal_approx(w.hp, w.max_hp()) and absi(paid - roundi((usd + int(steel.upgrade_cost(1).usd)) * 0.05)) <= 1, "half a bar costs 5%% of the price (%d)" % paid)
	b.damage(1, 500.0); before = Economy.bank.usd; b.clock += 4.0  # Under attack the wrench is slower on the hall.
	b.cmd_repair(1, 500.0)
	check(Economy.bank.usd == before and b.town_hall.ratio() > 0.99, "Town Hall repairs are free")
	b.damage(w.uid, 500.0); Economy.bank.usd = 0; b._debt = 0.0
	var hp := w.hp; b.cmd_repair(w.uid, 400.0)
	check(is_equal_approx(w.hp, hp), "no money, no repair")
	b.damage(w.uid, 100.0, &"acid")
	check(is_equal_approx(w.hp, hp - 30.0), "steel shrugs off acid")
	b.damage(2, 1e9); b.cmd_sell(1)
	check(b.buildings.has(1) and b.buildings.has(2), "siren cannot die, Town Hall cannot be sold")
	rich(); b.cmd_sell(w.uid)

func _nav() -> void:
	h.relaxed = false
	# A closed steel ring with one gap facing the enemy: everyone should use the gap.
	var ring: Array[Building] = []
	for x in range(-20, 21, 4):
		for z: float in [-19.0, 19.0]:
			if z < 0 and x == 0: continue
			var w := b.place_free("steel_wall", Vector3(x, 0, z)); ring.append(w)
	for z in range(-16, 17, 4):
		for x: float in [-23.0, 23.0]: ring.append(b.place_free("steel_wall", Vector3(x, 0, z), 2))
	h.nav.poll(true); h.nav.poll(true)
	check(h.nav.dist[FlowField.cell_of(0, -40)] < h.nav.dist[FlowField.cell_of(40, 0)] - 5.0, "the gap is the cheap way in")
	for k in 200: h.spawn(0, randf_range(-15, 15), randf_range(-44, -34))
	var hall := 0
	for k in 700:
		step(1)
		if h.attacked.has(1): hall += 1
	check(hall > 100, "crowd walks through the gap (%d ticks on the hall)" % hall)
	h.clear(); step(20)
	b.town_hall.hp = b.town_hall.max_hp()
	# Close the gap: they must chew, and breaking a wall must free cells and reroute.
	var plug := b.place_free("wood_wall", Vector3(0, 0, -19)); var spots := plug.cells
	check(h.nav.block[spots[0]] == plug.uid, "gap closed")
	h.nav.poll(true); h.nav.poll(true)
	for k in 200: h.spawn(0, randf_range(-15, 15), randf_range(-44, -34))
	var broke := -1
	for k in 1500:
		step(1); h.nav.poll()
		if not b.buildings.has(plug.uid): broke = k; break
	check(broke > 0, "the weakest wall is the one they chew (%.1f s)" % (broke / 30.0))
	check(h.nav.block[spots[0]] == 0, "destroyed wall frees its cells")
	h.nav.poll(true); h.nav.poll(true)
	hall = 0
	for k in 500:
		step(1)
		if h.attacked.has(1): hall += 1
	check(hall > 50, "and the crowd pours in (%d)" % hall)
	h.clear(); step(20)
	for w in ring:
		if b.buildings.has(w.uid): b.cmd_sell(w.uid)
	b.town_hall.hp = b.town_hall.max_hp()
	var hush := b.place_free("hush_wall", Vector3(0, 0, 21))
	check(h.nav.extra[FlowField.cell_of(1, 25)] > 1.5, "hush wall makes its surroundings costly")
	b.cmd_sell(hush.uid)
	check(is_zero_approx(h.nav.extra[FlowField.cell_of(1, 25)]), "and the hush leaves with it")

func _shield() -> void:
	var s := b.place_free("aegis", Vector3(0, 0, 16)); var w := b.place_free("wood_wall", Vector3(8, 0, 21))
	var far := b.place_free("wood_wall", Vector3(-44, 0, -11)); var dome := BuildPassives.shield_max(s)
	check(w.shields.has(s) and not far.shields.has(s), "dome covers what is inside")
	b.damage(w.uid, 5000.0, &"boss"); b.damage(far.uid, 100.0)
	check(w.hp == w.max_hp() and is_equal_approx(s.shield_hp, dome - 5000.0) and far.hp < far.max_hp(), "dome soaks the damage")
	b.damage(w.uid, dome - 4900.0)
	check(s.shield_down and is_equal_approx(w.hp, w.max_hp() - 100.0), "overflow leaks through and the dome drops")
	b.damage(w.uid, 10.0)
	check(is_equal_approx(w.hp, w.max_hp() - 110.0), "no protection while down")
	step(30 * 6)
	check(s.shield_down and s.shield_hp > 0.0, "recharging, still down")
	step(30 * 10)
	check(not s.shield_down, "back online at 30%")
	for x: Building in [s, w, far]: b.cmd_sell(x.uid)

func _passive() -> void:
	var o := b.place_free("overclock", Vector3(1, 0, 21)); var t := b.place_free("watchtower", Vector3(5, 0, 21))
	check(is_equal_approx(t.rate_bonus, 0.3) and is_equal_approx(b.rate_bonus(Vector3(5, 0, 21)), 0.3) and b.rate_bonus(Vector3(60, 0, 0)) == 0.0, "overclock")
	b.ev_upgraded(o.uid, 3, 1)
	check(is_equal_approx(t.rate_bonus, 0.5), "overclock level 3")
	var rs: Array[Building] = []
	for k in 4: rs.append(b.place_free("refinery", Vector3(-20 + k * 6, 0, 20)))
	check(is_equal_approx(b.pay_bonus(Vector3.ZERO), 0.30), "refineries stack to three (%.2f)" % b.pay_bonus(Vector3.ZERO))
	var a := b.place_free("amplifier", Vector3(16, 0, -14))
	check(is_equal_approx(b.amp_bonus().vol, 0.2) and is_equal_approx(b.amp_bonus().usd, 0.15), "amplifier")
	b.place_free("relay", Vector3(50, 0, 6)); var l := b.place_free("satellite_siren", Vector3(44, 0, 0))
	check(b.lures().size() == 1 and is_equal_approx(b.lures()[0].density, 0.25), "lure")
	var u := b.place_free("auto_upgrader", Vector3(10, 0, 16))
	Economy.bank.usd = 1600; var lv := t.level
	b.passives._upgraders()
	check(t.level == lv, "upgrader respects the reserve")
	Economy.bank.usd = 5000
	b.passives._upgraders()
	check(t.level == lv + 1, "upgrader picks the cheapest level 1")
	b.town_hall.hp = 100; b.ev_upgraded(1, 3, 1); Economy.bank.usd = 10000
	b.passives._kills = GameState.kills - 1000  # Interest follows the kills since the last payment.
	b.passives._interest()
	check(Economy.bank.usd == 10000 + int(10000 * float(b.town_hall.data.lv("interest", 3))), "interest %d" % Economy.bank.usd)
	for x: Building in rs + ([o, t, a, l, u] as Array[Building]) + b.of_kind("relay"): b.cmd_sell(x.uid)
	# The crowd of an earlier part may have smashed some of those: nothing is safe from them.
	check(b.buildings.size() <= 4 and b.buildings.values().all(func(x: Building) -> bool: return x.data.id in ["town_hall", "siren", "armory", "ammo_crate", "crate", "ammo"]), "all sold but what every village starts with (%s)" % [b.buildings.values().map(func(x: Building) -> String: return x.data.id)])

func _snapshot() -> void:
	var w := b.place_free("steel_wall", Vector3(0, 0, 21), 0, 2); b.damage(w.uid, 300.0)
	var snap: Variant = b.net_state()
	var extra := b.place_free("watchtower", Vector3(9, 0, 21)); b.cmd_sell(w.uid)
	b.net_apply(snap)
	check(b.buildings.has(w.uid) and not b.buildings.has(extra.uid), "snapshot replaces the layout")
	var w2 := b.buildings[w.uid]
	check(w2.level == 2 and is_equal_approx(w2.hp, w2.max_hp() - 300.0) and h.nav.block[w2.cells[0]] == w2.uid, "with level, hp and nav")
	b.cmd_sell(w2.uid)

func _scale() -> void:
	rich(); Economy.bank.usd = 1_000_000_000_000_000; var t0 := Time.get_ticks_usec(); var n := 0
	if TestMap.canyon():
		Game.objectives.claim_to(-900.0); BuildSystem.mains = true; b._update_border()
		for r: Vector3 in [Vector3(4, 0, -42), Vector3(-4, 0, -72), Vector3(4, 0, -102)]: b.place_free("citadel", r)
		for z in range(-116, 36, 5):
			for x in range(-43, 44, 5):
				if n >= 420: break
				if put(["steel_wall", "watchtower", "gatling", "gate"][n % 4], Vector3(x, 0, z), 0): n += 1
	else:
		for r: Vector3 in [Vector3(48, 0, 0), Vector3(-48, 0, 0), Vector3(0, 0, 48), Vector3(0, 0, -48)]: b.place_free("citadel", r)
		BuildSystem.mains = true
		for ring in range(16, 90, 4):
			for k in int(TAU * ring / 6.0):
				if n >= 420: break
				var a := TAU * k / int(TAU * ring / 6.0)
				if put(["steel_wall", "watchtower", "gatling", "gate"][k % 4], Vector3(cos(a), 0, sin(a)) * ring, [0, 2][k % 2]): n += 1
	print("placed %d in %.0f ms" % [n, (Time.get_ticks_usec() - t0) / 1000.0])
	check(n >= (300 if TestMap.canyon() else 400), "a 300+ building base (%d)" % b.buildings.size())
	t0 = Time.get_ticks_usec()
	for k in 1000: b.nearest(Vector3(randf_range(-45, 45), 0, randf_range(-115, 35)), 40)
	var near_us := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for k in 1000: b.damage_area(Vector3(randf_range(-45, 45), 0, randf_range(-115, 35)), 4.5, 0.01, &"acid")
	var area_us := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for k in 2000: b.damage(b.buildings.keys()[k % n], 0.01)
	var dmg_us := (Time.get_ticks_usec() - t0) / 2000.0
	t0 = Time.get_ticks_usec()
	for k in 1000: b.why_not("gatling", Vector3(randf_range(-45, 45), 0, randf_range(-115, 35)), 0)
	var why_us := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for k in 60: b._physics_process(1 / 60.0); b.passives._physics_process(1 / 60.0); b.visuals._process(1 / 60.0)
	print("nearest %.1f us, damage_area %.1f us, damage %.1f us, why_not %.1f us, idle frame %.0f us" % [near_us, area_us, dmg_us, why_us, (Time.get_ticks_usec() - t0) / 60.0])
	check(near_us < 60 and area_us < 120 and why_us < 150, "queries stay fast")
	t0 = Time.get_ticks_usec(); b.passives.refresh(); b._yard_done = false; b._update_border()
	print("layout refresh %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))

func _defeat() -> void:
	b.damage(1, 1e9)
	check(GameState.phase == GameState.Phase.DEFEAT and b.town_hall.dead, "Town Hall at zero ends the run")
	check(b.why_not("wood_wall", Vector3(21, 0, 21), 0) == "The run is over", "no building afterwards")
