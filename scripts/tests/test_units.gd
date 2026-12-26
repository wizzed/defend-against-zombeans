extends Node3D
## Soldiers and drones: tools/gd.sh units --headless res://scripts/tests/test_units.tscn
const DT := 1.0 / 60.0
var fails := 0
## Dummies that knockback must not move: id -> spot.
var pins := {}
var h: HordeManager; var um: UnitManager; var bs: BuildSystem; var loot: LootManager

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func _ready() -> void:
	GameState.reset(5); GameState.phase = GameState.Phase.PLAYING; Economy.reset()
	add_child(Terrain.new())
	h = HordeManager.new(); add_child(h)
	BuildSystem.mains = true; bs = BuildSystem.new(); add_child(bs); bs.setup()
	loot = LootManager.new(); add_child(loot)
	um = UnitManager.new(); add_child(um)
	for n in [h, um, loot]: n.set_physics_process(false)
	loot.set_process(false)
	h.nav.poll(true)
	_squads(); _fight()
	# Flags only hold on ground we own, and ground is won by taking it.
	if Terrain.canyon(): var o := Objectives.new(); add_child(o); o.set_physics_process(false); o.claim_to(-900.0); bs._update_border()
	_posts(); _heal(); _scavenge(); _repair()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)

func _run(sec: float) -> void:
	for k in roundi(sec / DT):
		um._physics_process(DT); loot._process(DT)
		if k & 1:
			h.tick()
			for i in pins: h.px[i] = pins[i].x; h.pz[i] = pins[i].y

func _wipe() -> void:
	h.clear(); pins.clear()
	for uid in bs.buildings.keys():
		if not bs.buildings[uid].data.preplaced: bs.ev_removed(uid, false)
	h.nav.poll(true); h.nav.poll(true)

func _dummy(x: float, z: float, t := 0) -> int:
	var i := h.spawn(t, x, z)
	h.hp[i] = 1e7; h.stun_t[i] = 1e6; h.spd[i] = 0.0; pins[i] = Vector2(x, z)
	return i

func _men() -> Array[Soldier]: return um._men

func _squads() -> void:
	print("--- squads")
	h.relaxed = false
	var b := bs.place_free("barracks", Vector3(0, 0, -40)); _run(8.0)
	check(um.soldier_count() == 3, "level 1 barracks fields 3 (%d)" % um.soldier_count())
	var c := Vector3.ZERO
	for p in um.soldier_positions(): c += p / 3.0
	# On the canyon that is the line across it, on the ring the ground in front of their own door.
	var where := um._squads[0].post
	check(c.distance_to(where) < 7.0 and (where.z > bs.front() and where.z < bs.front() + 12.0 if TestMap.canyon() else where.distance_to(Vector3(0, 0, -48)) < 4.0), "they hold in front, facing outward %s" % c)
	var gap := 99.0; var ps := um.soldier_positions()
	for i in 3:
		for j in i: gap = minf(gap, ps[i].distance_to(ps[j]))
	check(gap > 0.8, "nobody stands inside a friend (%.1f m)" % gap)
	_men()[0].take_damage(9999); _run(0.2)
	check(um.soldier_count() == 2, "a soldier can fall")
	_run(9.0); check(um.soldier_count() == 2, "and stays down for a while")
	_run(1.6); check(um.soldier_count() == 3, "then marches out again after 10 s")
	bs.ev_upgraded(b.uid, 2, 1); _run(3.0)
	check(um.soldier_count() == 5 and absf(_men()[0].max_hp - 144.0) < 0.1, "level 2: 5 soldiers with %.0f hp" % _men()[0].max_hp)
	bs.ev_removed(b.uid, false); _run(0.1)
	check(um.soldier_count() == 0, "selling the barracks sends them home")
	for k in 8: bs.place_free("barracks", Vector3(-42 + k * 12, 0, -60), 0, 3)
	_run(8.0); check(um.soldier_count() == 48, "never more than 48 (%d)" % um.soldier_count())
	_wipe()

func _fight() -> void:
	print("--- damage per soldier")
	for row: Array in [["barracks", 24.0, 3], ["rocket_bay", 70.0, 2], ["breach_squad", 60.0, 2]]:
		_wipe(); h.relaxed = false
		bs.place_free(row[0], Vector3(0, 0, -40)); _run(4.0)
		var at := um._squads[0].post; var i := _dummy(at.x, at.z - 12.0); h.tick(); _run(10.0)
		var a := h.hp[i]; _run(20.0); var got: float = (a - h.hp[i]) / 20.0 / float(row[2])
		check(absf(got / row[1] - 1.0) < 0.15, "%s: %.1f dps each, design %.0f" % [row[0], got, row[1]])
	_wipe(); bs.place_free("barracks", Vector3(0, 0, -40)); _run(4.0)
	for k in 30: h.spawn(0, randf_range(-10, 10), -75)
	_run(20.0); check(h.alive_count < 12, "three riflemen thin out a small wave (%d of 30 left)" % h.alive_count)
	h.clear(); pins.clear(); h.relaxed = true; _run(16.0); var naps := 0
	for s in _men(): naps += int(s.nap > 0.9)
	check(naps >= 2, "they nap in Relax Mode (%d)" % naps)
	var i := _dummy(0, -56); h.tick(); _run(3.0)
	check(h.hp[i] > 1e7 - 1.0, "and do not shoot")
	# Riflemen back away from one that comes close, so four tough ones close in from every side.
	_wipe(); h.relaxed = false; bs.place_free("barracks", Vector3(0, 0, -40)); _run(4.0); var hp0 := 0.0
	for q in 4: h.hp[h.spawn(0, _men()[0].pos.x + cos(q * PI / 2), _men()[0].pos.z + sin(q * PI / 2))] = 4000.0
	for k in 20:
		_run(0.5)
		for s in _men(): hp0 = maxf(hp0, s.max_hp - s.hp)
	check(hp0 > 0.0, "zombies do fight back (worst wound %.0f)" % hp0)

func _posts() -> void:
	print("--- posts and walls")
	_wipe(); h.relaxed = false
	# Flags only hold on ground we own, so own it.
	bs.place_free("citadel", Vector3(-14, 0, -38)); bs.place_free("citadel", Vector3(14, 0, -50))
	bs.place_free("barracks", Vector3(0, 0, -30))
	bs.place_free("rally_flag", Vector3(30, 0, -50)); _run(22.0)
	var worst := 0.0
	for p in um.soldier_positions(): worst = maxf(worst, Vector2(p.x - 30, p.z + 50).length())
	check(worst < 9.0, "rally flag moves the squad (furthest %.1f m)" % worst)
	var i := _dummy(30, -80, 3); h.tick(); _run(10.0); worst = 0.0
	for p in um.soldier_positions(): worst = maxf(worst, Vector2(p.x - 30, p.z + 50).length())
	check(worst > 6.0 and worst < 24.0, "nobody chases beyond the leash (%.1f m)" % worst)
	_wipe()
	# A long wall between the door and the flag.
	bs.place_free("citadel", Vector3(-14, 0, -38)); bs.place_free("citadel", Vector3(-14, 0, -54))
	bs.place_free("barracks", Vector3(0, 0, -30))
	for x in range(-24, 25, 4): bs.place_free("steel_wall", Vector3(x, 0, -44))
	bs.place_free("rally_flag", Vector3(0, 0, -56)); _run(30.0); worst = 0.0; var past := 0
	for p in um.soldier_positions(): worst = maxf(worst, Vector2(p.x, p.z + 56).length()); past += int(p.z < -45.5)
	check(past == um.soldier_count() and past > 0 and worst < 12.0, "they get past a wall (%d of %d, furthest %.1f m)" % [past, um.soldier_count(), worst])
	_wipe()

func _heal() -> void:
	print("--- healing")
	h.relaxed = false
	bs.place_free("barracks", Vector3(0, 0, -40)); _run(4.0)
	var s := _men()[0]; s.hp = 40.0; um.heal_area(s.pos, 5.0, 25.0)
	check(absf(s.hp - 65.0) < 0.1, "heal_area")
	bs.place_free("medic_tent", Vector3(20, 0, -40)); _run(1.0)
	s.hp = 20.0; s.hurt_t = 0.0; var near := 99.0
	for k in 40:
		_run(0.25); near = minf(near, Vector2(s.pos.x - 20, s.pos.z + 40).length())
	check(near < 6.0, "the wounded walk to the medic tent (%.1f m)" % near)
	_wipe()

func _scavenge() -> void:
	print("--- drones")
	h.relaxed = false
	bs.place_free("scavenger_hub", Vector3(30, 0, -30), 0, 1)
	var low := 99.0
	var usd: int = Economy.bank.usd
	for k in 12: loot.drop(TestMap.ground(-15 + k * 5, -60), "usd", 10)
	for k in 160:
		_run(0.25)
		for p in um.drone_positions(): low = minf(low, p.y)
	check(um.drone_positions().size() == 2, "level 1 hub flies 2 drones")
	if Economy.bank.usd != usd + 120: var was := int(Economy.bank.usd); _run(20.0); print("NOTE  20 s later: $%d more, border %.0f" % [Economy.bank.usd - was, bs.front()])
	check(Economy.bank.usd == usd + 120, "all 12 drops delivered in 40 s ($%d of 120)" % (Economy.bank.usd - usd))
	check(low > 0.5, "drones never touch the ground (lowest %.2f m)" % low)
	# A big one paid out on the steepest part of the hill: its coins scatter at its own height.
	usd = Economy.bank.usd; var top := TestMap.ground(0, -134)
	for k in 6: loot.drop(top + Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * 5.5, "usd", 10)
	_run(38.0); check(Economy.bank.usd == usd + 60, "drones also reach coins scattered on the hill ($%d of 60)" % (Economy.bank.usd - usd))
	_wipe(); _run(0.1); check(um.drone_positions().is_empty(), "drones leave with their hub")

func _repair() -> void:
	bs.place_free("repair_bay", Vector3(30, 0, -30))
	var w := bs.place_free("steel_wall", Vector3(40, 0, -50)); var far := bs.place_free("steel_wall", Vector3(-44, 0, 30))
	w.hp = 100.0; far.hp = 100.0
	var usd: int = Economy.bank.usd; _run(5.0); var a := w.hp; _run(5.0); var rate := (w.hp - a) / 5.0
	check(absf(rate / 60.0 - 1.0) < 0.15, "level 1 bay mends %.0f hp/s, data 60" % rate)
	_run(20.0)
	check(w.hp > w.max_hp() - 2.0 and far.hp < 101.0, "wall in range is whole, the far one is not")
	check(Economy.bank.usd < usd and Economy.bank.usd > usd - 40, "for a small fee ($%d)" % (usd - Economy.bank.usd))
