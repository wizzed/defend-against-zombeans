extends Node3D
## Turret checks: tools/gd.sh turrets --headless res://scripts/tests/test_turrets.tscn
## Add -- --bench for only the benchmark, --worst to animate everything as if it stood at the camera.
## Pictures: view_auto.tscn.
const DT := 1.0 / 60.0
var fails := 0
var aborted := 0
var h: HordeManager; var ts: TurretSystem; var um: UnitManager; var bs: BuildSystem

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func _ready() -> void:
	GameState.reset(5); GameState.phase = GameState.Phase.PLAYING; Economy.reset()
	add_child(Terrain.new())
	h = HordeManager.new(); add_child(h)
	BuildSystem.mains = true; bs = BuildSystem.new(); add_child(bs); bs.setup()
	ts = TurretSystem.new(); add_child(ts)
	um = UnitManager.new(); add_child(um)
	for n in [h, ts, um]: n.set_physics_process(false)
	h.nav.poll(true)
	if not Game.flag("bench"):
		_dps(); _overclock(); _rules(); _strikes()
	_bench()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)

func _run(sec: float) -> void:
	for k in roundi(sec / DT):
		ts._physics_process(DT)
		# A script error aborts the tick and leaves the loop marked busy.
		if ts._busy: aborted += 1
		if k & 1: h.tick()

func _wipe() -> void:
	h.clear()
	for uid in bs.buildings.keys():
		if not bs.buildings[uid].data.preplaced: bs.ev_removed(uid, false)

## A zombie that stands still and soaks up everything.
func _dummy(x: float, z: float, t := 0) -> int:
	var i := h.spawn(t, x, z)
	h.hp[i] = 1e6; h.stun_t[i] = 1e6; h.spd[i] = 0.0
	return i

func _dps() -> void:
	print("--- damage per second against one target, level 1 to 3")
	h.relaxed = false
	for id: String in ["watchtower", "gatling", "flamer", "frost", "railsniper", "tesla", "mortar", "artillery", "laser", "citadel"]:
		for lvl in [1, 2, 3]:
			_wipe()
			bs.place_free(id, Vector3(0, 0, -60), 0, lvl)
			var d := DB.building(id); var t: Dictionary = d.raw.turret
			var gap: float = maxf(float(t.get("min_range", 0.0)) + 12.0, TurretRig.lv(t.range, lvl) * 0.5)
			if TestMap.canyon(): gap = minf(gap, 86.0) # The veil hides whoever stands further out.
			var b: Building = bs.of_kind(d.kind).filter(func(q: Building) -> bool: return q.data.id == id)[0]
			var i := _dummy(b.position.x, b.position.z - gap); h.tick()
			# Warm up: turn, first shells land, burns settle, laser reaches full heat.
			_run(6.0)
			var hp0 := h.hp[i]; var secs := ceilf(24.0 * float(t.rate)) / float(t.rate)
			_run(secs)
			var got := (hp0 - h.hp[i]) / secs
			var want := float(t.dps[lvl - 1]) * TurretRig.lv(t.get("ramp", 1.0), lvl) + TurretRig.lv(t.get("burn", 0.0), lvl)
			check(absf(got / want - 1.0) < 0.15, "%s L%d %.0f dps, data %.0f" % [id, lvl, got, want])
	# The laser starts cold.
	_wipe(); bs.place_free("laser", Vector3(0, 0, -60)); var i := _dummy(0, -80); h.tick()
	_run(0.3); var a := h.hp[i]; _run(0.4)
	var cold := (a - h.hp[i]) / 0.4
	check(cold > 350 * 0.85 and cold < 350 * 1.6, "laser starts near its base damage (%.0f)" % cold)

func _overclock() -> void:
	_wipe()
	bs.place_free("watchtower", Vector3(0, 0, -60)); bs.place_free("overclock", Vector3(6, 0, -60))
	var i := _dummy(0, -75); h.tick(); _run(2.0)
	var a := h.hp[i]; _run(20.0); var got := (a - h.hp[i]) / 20.0
	check(absf(got / (28.0 * 1.3) - 1.0) < 0.15, "overclocked watchtower %.1f dps" % got)

func _rules() -> void:
	print("--- rules")
	for id: String in ["mortar", "artillery"]:
		_wipe(); bs.place_free(id, Vector3(0, 0, -60))
		var near := float(DB.building(id).raw.turret.min_range) - 4.0
		var i := _dummy(0, -60 - near); h.tick(); _run(8.0)
		check(h.hp[i] == h.hp.duplicate()[i] and h.hp[i] > 1e6 - 1.0, "%s holds fire inside its minimum range" % id)
	_wipe()
	for k in 6: bs.place_free(["watchtower", "gatling", "tesla", "mortar", "laser", "flamer"][k], Vector3(-10 + k * 6, 0, -60))
	var ids := []
	for k in 6: ids.append(_dummy(-10 + k * 6, -80 if k != 5 else -70))
	h.relaxed = true; h.tick(); _run(6.0)
	var hurt := 0.0
	for i in ids: hurt += 1e6 - h.hp[i]
	check(hurt < 1.0, "every turret stands down in Relax Mode (%.1f damage)" % hurt)
	h.relaxed = false; _run(HordeManager.MORNING + 4.0); hurt = 0.0  # They wake from the tower outward, and guns leave sleepers alone.
	for i in ids: hurt += 1e6 - h.hp[i]
	check(hurt > 500.0, "and wakes up again after it")
	# Rail pierces along the line, and prefers the toughest target.
	_wipe(); bs.place_free("railsniper", Vector3(0, 0, -60))
	var weak := _dummy(15, -80); var tough := _dummy(0, -100, 3); h.tick(); _run(3.0)
	check(h.hp[tough] < 1e6 - 50.0 and h.hp[weak] > 1e6 - 1.0, "rail picks the toughest target")
	# Tesla chain length.
	_wipe(); bs.place_free("tesla", Vector3(0, 0, -60)); ids.clear()
	for k in 12: ids.append(_dummy(k * 2.5, -78))
	h.tick(); _run(1.2); var hit := 0
	for i in ids: hit += int(h.hp[i] < 1e6 - 1.0)
	check(hit >= 6 and hit <= 9, "tesla level 1 jumps through %d targets" % hit)
	# Every level goes through more of a row, and never more than the card says.
	for q: Array in [["watchtower", -78.0], ["gatling", -76.0], ["railsniper", -90.0], ["laser", -85.0]]:
		for lvl in [1, 3]:
			_wipe(); bs.place_free(q[0], Vector3(0, 0, -60), 0, lvl); ids.clear()
			var at: Building = bs.of_kind("turret")[0]; var n := int(TurretRig.lv(DB.building(q[0]).raw.turret.pierce, lvl))
			for k in 20: ids.append(_dummy(at.position.x, q[1] - k * 0.7))
			h.tick(); var most := 0; var was := {}
			for i in ids: was[i] = h.hp[i]
			for k in 200:
				# It aims at the best of four it looks at, and those may all stand at the row's end: it gets to look again.
				if k % 40 == 39: ts._rigs[0].target = TurretSystem.NONE; ts._rigs[0].acq = 0.0
				_run(DT); var now := 0
				for i in ids: now += int(h.hp[i] < was[i] - 0.5); was[i] = h.hp[i]
				most = maxi(most, now)
			check(most == n, "%s L%d hits %d in a row (%d)" % [q[0], lvl, n, most])
	# A laser that kills keeps its heat for the next one.
	_wipe(); bs.place_free("laser", Vector3(0, 0, -60)); var la := _dummy(0, -80); h.tick(); _run(5.0); h.hp[la] = 1.0; _run(0.2); la = _dummy(3, -82); h.tick(); _run(0.4)
	check(ts._rigs[0].heat > 0.8, "a laser stays hot from one to the next (%.2f)" % ts._rigs[0].heat)
	# Area guns have a ceiling for every bite.
	for id: String in ["flamer", "mortar", "artillery", "frost"]:
		_wipe(); bs.place_free(id, Vector3(0, 0, -60)); ids.clear(); var gap: float = {"flamer": 6.0, "mortar": 30.0, "artillery": 40.0, "frost": 14.0}[id]
		for k in 180: ids.append(_dummy(-2.0 + (k % 15) * 0.3, -60.0 - gap - (k / 15) * 0.3))
		h.tick(); var most := 0; var was := {}
		for i in ids: was[i] = h.hp[i]
		for k in 360:
			ts._physics_process(DT); var now := 0
			for i in ids: now += int(h.hp[i] < was[i] - 0.01); was[i] = h.hp[i]
			most = maxi(most, now)
		var top := int(TurretRig.lv(DB.building(id).raw.turret.cap, 1)); check(most > top / 2 and most <= top, "%s hurts at most %d of 180 at once (%d)" % [id, top, most])
	# Frost slows its area.
	_wipe(); bs.place_free("frost", Vector3(0, 0, -60)); var fa := _dummy(0, -76); var fb := _dummy(2, -76); h.tick(); _run(2.0)
	check(h.slow_v[fa] >= 0.5 and h.slow_v[fb] >= 0.5 and h.slow_t[fb] > 0.0, "frost chills the area")
	# Bigs can be targeted.
	_wipe(); bs.place_free("gatling", Vector3(0, 0, -60))
	var big := BigEnemy.new(); add_child(big); big.position = Vector3(0, 0, -78); big.hp = 5000; h.add_big(big)
	# Machines count for little against a giant, see BigEnemy.
	_run(3.0); check(big.hp < 4985, "turrets shoot big enemies (%.0f)" % big.hp)
	h.remove_big(big); big.free()
	# A Bloater popped at point blank takes turrets down in the middle of the loop.
	_wipe(); var kinds := ["gatling", "watchtower", "mortar", "flamer", "tesla", "artillery"]
	for k in 36: bs.place_free(kinds[k % 6], Vector3(-20 + (k % 6) * 6, 0, -80 + (k / 6) * 6))
	for uid in bs.buildings:
		if not bs.buildings[uid].data.preplaced: bs.buildings[uid].hp = 1.0 if uid & 1 else 1e6
	for k in 60: h.hp[h.spawn(2, randf_range(-24, 14), randf_range(-84, -46))] = 1.0
	var had := ts.count(); h.tick(); _run(3.0); var left := bs.of_kind("turret").size()
	check(aborted == 0 and left < had and ts.count() == left and ts._rigs.size() == left, "survives losing turrets mid-tick (%d of %d left)" % [left, had])
	# Sold turrets leave the loop.
	_wipe(); check(ts.count() == 0, "removed turrets are forgotten (%d left)" % ts.count())

func _strikes() -> void:
	print("--- called-in strikes")
	_wipe(); h.relaxed = false
	check(not ts.has_artillery() and not ts.has_orbital(), "nothing to call yet")
	for k in 3: bs.place_free("artillery", Vector3(k * 8, 0, 0))
	check(ts.has_artillery(), "has_artillery")
	var i := _dummy(-20, -100); h.tick()
	for q in 3: _run(0.1)
	var before := h.hp[i]; ts.artillery_strike(Vector3(-20, 0, -100), 1); _run(5.0)
	var dmg := before - h.hp[i]; var shot := 420.0 / 0.33
	check(dmg > shot * 3.0, "artillery flare lands %.1f shells' worth on the mark" % (dmg / shot))
	check(h.last_hit[i] == 1, "and credits the caller")
	_wipe(); _run(3.0); i = _dummy(-20, -100); var edge := _dummy(-20, -87); var far := _dummy(-20, -80); h.tick()
	ts.orbital_strike(Vector3(-20, 0, -100), 1); _run(5.0)
	# The column walks sideways, so somebody in the middle of it stands in the fire for as long as it takes to pass.
	var o := DB.building("orbital_beacon"); var rad := float(o.p("radius")); var pass_t := minf(float(o.p("time")), rad / maxf(float(o.p("walk", 0.0)), 0.01)); var want := float(o.lv("dps", 1)) * pass_t
	check(absf((1e6 - h.hp[i]) / want - 1.0) < 0.12 and h.hp[edge] < 1e6 - want * 0.3 and h.hp[far] > 1e6 - 1.0, "orbital: %.0f damage in the middle, %.0f expected, less at the edge, none outside" % [1e6 - h.hp[i], want])
	_wipe(); bs.place_free("orbital_beacon", Vector3(0, 0, -60), 0, 3)
	check(ts.has_orbital(), "has_orbital")
	var ids := []
	for k in 30: ids.append(_dummy(-20 + randf() * 4.0, -100 + randf() * 4.0))
	h.tick(); var every := float(o.lv("interval", 3)); var fired := 0; var had := 0; var total := 0.0
	for k in roundi(every * 2.5 / 0.1):
		_run(0.1); if ts._orbitals.size() > had: fired += 1
		had = ts._orbitals.size()
	for k in ids: total += 1e6 - h.hp[k]
	check(fired in [2, 3] and total > 0.0, "level 3 beacon fires by itself every %.0f s (%d times in %.0f s)" % [every, fired, every * 2.5])

func _bench() -> void:
	print("--- benchmark: 300 turrets, 48 soldiers, 32 drones, 3000 zombies")
	_wipe(); h.relaxed = false; ts.force_near = Game.flag("worst"); um.force_near = ts.force_near
	# The player stands in the middle of the base. --worst animates everything as if it were close.
	var cam := Camera3D.new(); add_child(cam); cam.position = Vector3(0, 6, -60); cam.current = true
	var loot := LootManager.new(); add_child(loot); loot.set_process(false)
	var kinds := ["watchtower", "watchtower", "gatling", "gatling", "flamer", "frost", "railsniper", "tesla", "mortar", "artillery", "laser", "watchtower"]
	# Rows across the yard, thickest at the front like a real late base.
	var placed := 0
	while placed < 300:
		var id: String = kinds[placed % kinds.size()]; @warning_ignore("integer_division")
		bs.place_free(id, Vector3(-45 + (placed % 19) * 5, 0, -116 + (placed / 19) * 5.6), 0, 1 + placed % 3); placed += 1
	for k in 4: bs.place_free("barracks", Vector3(-36 + k * 24, 0, 24), 0, 3)
	for k in 5: bs.place_free("breach_squad", Vector3(-40 + k * 20, 0, 31), 0, 3)
	for k in 4: bs.place_free("scavenger_hub", Vector3(46, 0, -20 + k * 10), 0, 3)
	for k in 3: bs.place_free("repair_bay", Vector3(-46, 0, -20 + k * 10), 0, 3)
	h.nav.poll(true); h.nav.poll(true)
	print("turrets %d" % ts.count())
	var spawn := func(n: int) -> void:
		for k in n:
			var x := randf_range(-46, 46); var z := randf_range(-150, -122)
			var i := h.spawn([0, 0, 0, 0, 0, 1, 1, 2, 3, 4][randi() % 10], x, z)
			if i >= 0: h.hp[i] *= 6.0
	# Nobody dies here: the benchmark wants the full crew working the whole time.
	for uid in bs.buildings: bs.buildings[uid].hp = 1e9
	spawn.call(3000); h.tick()
	for k in 40: loot.drop(Vector3(randf_range(-46, 46), 0, randf_range(-118, 34)), "usd", 2)
	for k in 600:
		ts._physics_process(DT); um._physics_process(DT)
		for s in um._men: s.hp = 1e6
		if k & 1: h.tick(); spawn.call(3000 - h.alive_count)
	var t_t := 0.0; var t_u := 0.0; var worst := 0.0; var kills := 0; var frames := 900; var times: Array[float] = []
	for k in frames:
		if k % 10 == 0:
			for s in um._men: s.hp = 1e6
		var t0 := Time.get_ticks_usec(); ts._physics_process(DT)
		var t1 := Time.get_ticks_usec(); um._physics_process(DT)
		var t2 := Time.get_ticks_usec()
		t_t += t1 - t0; t_u += t2 - t1; times.append((t2 - t0) / 1000.0); worst = maxf(worst, (t2 - t0) / 1000.0)
		if k & 1: h.tick(); loot._process(DT * 2.0)
		if k % 6 == 0:
			var short := 3000 - h.alive_count; kills += short; spawn.call(short)
		if k % 20 == 0: loot.drop(Vector3(randf_range(-46, 46), 0, randf_range(-118, 34)), "usd", 2)
	times.sort(); print("p50 %.2f, p95 %.2f, p99 %.2f ms" % [times[frames / 2], times[frames * 95 / 100], times[frames * 99 / 100]])
	var avg := (t_t + t_u) / frames / 1000.0
	print("turrets %.2f ms, units %.2f ms, worst frame %.2f ms, %d soldiers, %d drones, %.0f kills/s" % [t_t / frames / 1000.0, t_u / frames / 1000.0, worst, um.soldier_count(), um.fleet.drones.size(), kills / (frames * DT)])
	check(avg < 4.0, "automation costs %.2f ms per frame" % avg)
