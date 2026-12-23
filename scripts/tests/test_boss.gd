extends Node
## Mini-bosses and the finale. tools/gd.sh <sandbox> --headless res://scripts/tests/test_boss.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

const DT := 1.0 / 30.0
var m: BossManager; var b: BuildSystem; var h: HordeManager
var log_ev: Array[String] = []

func world() -> void:
	for c in get_children(): c.free()
	GameState.reset(5); GameState.goal = GameState.GOAL; Economy.reset(); log_ev.clear()
	for n: Node in [Terrain.new(), HordeManager.new(), BuildSystem.new(), SirenController.new(), BossManager.new(), WaveDirector.new() if TestMap.canyon() else RingDirector.new()]: add_child(n)
	m = Game.bosses; b = Game.build; h = Game.horde
	b.setup(); h.nav.poll(true); h.nav.poll(true)
	GameState.phase = GameState.Phase.PLAYING
	for n in [h, Game.siren, Game.director, m]: n.set_physics_process(false)
	Game.siren.ev_volume(10)
	m.boss_started.connect(func(_x): log_ev.append("start")); m.boss_phase.connect(func(p): log_ev.append("phase%d" % p))
	m.part_broken.connect(func(n): log_ev.append("break" + n)); m.boss_defeated.connect(func(): log_ev.append("defeated"))

func step(sec: float, until := Callable()) -> float:
	var t := 0.0
	while t < sec:
		t += DT
		GameState.run_time += DT
		Game.siren._physics_process(DT); Game.siren._process(DT); m._physics_process(DT); b._physics_process(DT)
		for x in m.get_children():
			if x is BigEnemy: x.set_physics_process(false); x._physics_process(DT); x._process(DT)
		h.tick()
		if until.is_valid() and until.call(): break
	return t

## The Colossus lets players hurt it only so fast. Each of these hits comes to it rested, unless tired.
func hit(x: BigEnemy, dmg: float, part := "", peer := 1, tired := false) -> bool:
	if x is Colossus and not tired: x.set("_pain", -1e12)
	return h.damage(x.horde_id, dmg, 0, HordeManager.Src.PLAYER, peer, 0.0, part)

func _ready() -> void:
	_minis(); _hulk(); _brood(); _dread(); _finale(); _defeat(); _short()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	Engine.time_scale = 1.0
	get_tree().quit(fails)

func _minis() -> void:
	world()
	var want := [["hulk", 2], ["hulk", 2], ["broodmother", 1], ["broodmother", 1], ["dreadnought", 1], ["dreadnought", 1]]; var ok := true; var got := []
	for k in 6:
		GameState.kills = GameState.MINIBOSS_AT[k] - 1; GameState.add_kills(1); step(4.0)
		got.append("%dx%s" % [m.active.size(), m.active[0].kind if m.active.size() else "-"])
		if m.active.size() != want[k][1] or m.active[0].kind != want[k][0]: ok = false
		for x in m.active.duplicate(): m.ev_die(x.uid)
		step(7.0)
	check(ok, "milestones call %s" % str(got))
	check(m.get_children().all(func(x): return x.is_queued_for_deletion() or not x is BigEnemy) and h.bigs.all(func(x): return x == null), "corpses are buried %s" % str(m.get_children().filter(func(x): return not x.is_queued_for_deletion())))

func _hulk() -> void:
	world()
	var w := b.place_free("wood_wall", Vector3(0, 0, -24)); var usd: int = Economy.bank.usd; var cor: int = Economy.bank.cor
	m.spawn_miniboss("hulk", Vector3(0, 0, -75)); var x := m.active[0]
	check(x.max_hp == 9000.0 and h.alive(x.horde_id) and x.horde_id <= -2, "Hulk 9,000 HP, id %d" % x.horde_id)
	var t := step(40.0, func(): return x.act == &"windup"); var from := x.global_position.z
	check(x.act == &"windup" and absf(from + 24.0) < 37.0, "winds up %.0f m from the wall after %.0f s" % [absf(from + 24.0), t])
	step(8.0, func(): return w.dead)
	check(w.dead and x.global_position.z > from + 15.0, "charged %.0f m through the wall" % (x.global_position.z - from))
	step(5.0); check(h.raycast(x.global_position + Vector3(0, 3, 30), Vector3(0, 0, -1), 60, 1).size() == 1, "bullets hit it")
	var hp := x.hp; hit(x, 100.0, "Eyes"); check(absf(hp - x.hp - 200.0) < 0.1, "eyes take double")
	hp = x.hp; x._heat = 0.0
	for k in 10: h.damage(x.horde_id, 1e3)
	check(absf(hp - x.hp - 1860.0) < 5.0, "turret storm is throttled: 10,000 raw took %.0f" % (hp - x.hp))
	Game.siren.ev_relaxed(true); step(0.1); hp = x.hp; var p := x.global_position; hit(x, 100.0); step(2.0)
	check(absf(hp - x.hp - 10.0) < 0.1 and x.global_position.distance_to(p) < 0.1, "asleep in Relax Mode")
	Game.siren.ev_volume(10); var kills := GameState.kills
	hit(x, 1e6); check(x.dead and GameState.kills == kills + 1, "dies, counts as one kill")
	step(1.0); check(Economy.bank.cor == cor + 12 and Economy.bank.hrt == 1, "pays 12 COR and 1 HRT ($%d so far)" % (Economy.bank.usd - usd))

func _brood() -> void:
	world(); m.spawn_miniboss("broodmother", Vector3(0, 0, -60)); var x := m.active[0]; b.town_hall.hp = 1e6; var hp := 0.0
	step(35.0)
	check(x.max_hp == 16000.0 and h.alive_count > 20 and h.tier_counts[0] == h.alive_count, "hatched %d crawlers" % h.alive_count)
	check(h.alive_count <= AcidBroodmother.BROOD_MAX + 5, "brood is capped")
	h.clear(); x._hatch_t = 99; var all := func() -> float: return b.buildings.values().reduce(func(a: float, y: Building) -> float: return a + y.hp, 0.0)
	# The hall, or whatever stands first on her side of the canyon.
	hp = all.call(); step(15.0); check(all.call() < hp, "acid reaches the base: -%.0f" % (hp - all.call()))
	hit(x, 1e6); var kills := GameState.kills; step(3.0); check(x.dead and GameState.kills == kills, "dead and quiet")

func _dread() -> void:
	world(); m.spawn_miniboss("dreadnought", Vector3(0, 0, -120)); var x := m.active[0]
	check(x.max_hp == 35000.0 and x.weak_points().size() == 2, "Dreadnought 35,000 HP, two glowing knees")
	step(12.0, func(): return h.haste > 1.0); check(h.haste > 1.3, "war horn hastes the horde x%.2f" % h.haste)
	step(8.0); check(h.haste == 1.0, "and wears off")
	var v := x.speed(); hit(x, 3000.0, "KneeL"); check(x.act == &"kneel" and x.broken == 1 and x.speed() < v, "knee breaks, kneels, slower")
	var p := x.global_position; step(4.0); check(x.global_position.distance_to(p) < 0.05, "stunned while kneeling")
	step(90.0, func(): return b.town_hall.hp < 1500.0); check(b.town_hall.hp < 2000.0, "it gets to the hall and hurts it (%.0f left)" % b.town_hall.hp)

func _finale() -> void:
	world(); h.clear(); b.town_hall.hp = 1e6
	for k in 40: h.spawn(0, randf_range(-40, 40), -80)
	b.place_free("wood_wall", Vector3(0, 0, -100))
	GameState.kills = GameState.GOAL - 1; GameState._next_ms = 99; GameState.add_kills(1)
	check(Game.siren.dead and m.finale == BossManager.Finale.OVERLOAD and GameState.phase == GameState.Phase.PLAYING, "one million: the Siren overloads")
	GameState.goal_reached.emit(); Game.siren.cmd_set_volume(50)
	var t := step(6.0, func(): return m.finale == BossManager.Finale.SILENCE); check(AudioServer.is_bus_mute(0), "silence falls at %.1f s" % t)
	t = step(6.0, func(): return m.colossus != null)
	check(absf(t - 2.0) < 0.15 and not AudioServer.is_bus_mute(0), "for two seconds (%.2f)" % t)
	var x := m.colossus as Colossus
	check(GameState.phase == GameState.Phase.BOSS and x.act == &"roar" and absf(x.hall_distance() - TestMap.colossus_at()) < 1.0 and x.max_hp == Colossus.HP, "The Colossus roars at %.0f m, %.0f HP" % [x.hall_distance(), x.max_hp])
	check(m.active.size() == 1 and h.alive_count > 60 and Game.siren.jam_reason() != "", "one boss, %d escorts, Relax locked" % h.alive_count)
	step(4.0); var d := x.hall_distance(); step(20.0); var v := (d - x.hall_distance()) / 20.0
	check(v > x.base_speed * 0.8 and v < x.base_speed * 1.15, "marches at %.2f m/s" % v)
	var names := x.weak_points().map(func(w): return w.name); check(names == ["KneeL", "KneeR"], "phase 1 weak points %s" % str(names))
	var s0 := x.speed(); hit(x, x.part("KneeR").hp / 2.0 + 1.0, "KneeR"); check(x.broken == 1 and x.act == &"kneel" and absf(x.speed() / s0 - 0.8) < 0.001, "knee breaks: -20%")
	t = step(9.0, func(): return x.act == &"walk"); check(absf(t - 7.0) < 0.1, "down for %.1f s" % t)
	hit(x, x.part("KneeL").hp / 2.0 + 1.0, "KneeL"); step(7.2); check(x.broken == 2 and x.weak_points().is_empty() and x.phase == 1, "both knees")
	var hp := x.hp; hit(x, 1000.0, "Heart"); check(absf(hp - x.hp - 500.0) < 0.1, "closed heart is just hide")
	x._pain = 0.0; hp = x.hp; for k in 50: hit(x, 20000.0, "", 1, true)
	var room := x.max_hp / Colossus.PLAYER_GRIT; check(hp - x.hp < room + 1e6 * x.hide * Colossus.LEAK + 1.0, "a million damage in one moment takes %.0f" % (hp - x.hp))
	hit(x, (x.hp - 0.655 * x.max_hp) / 0.5); step(0.1)
	check(x.phase == 2 and x.act == &"rip" and x.weak_points().size() == 1, "66%%: ribs torn open")
	hp = x.hp; hit(x, 1000.0, "Heart"); check(absf(hp - x.hp - 2500.0) < 0.1, "Heart takes x2.5")
	h.clear(); step(6.0); check(h.tier_counts[1] > 20 and h.tier_counts[2] > 8, "calls Runners and Bloaters %s" % h.tier_counts)
	s0 = x.speed(); hit(x, (x.hp - 0.325 * x.max_hp) / 0.5); step(0.1)
	check(x.phase == 3 and absf(x.speed() / s0 - 1.35) < 0.001 and x.weak_points().size() == 2, "33%%: rage, +35%%, Eyes and Crown")
	hp = x.hp; hit(x, 1000.0, "Crown"); check(absf(hp - x.hp - 3000.0) < 0.1, "Crown takes x3")
	x.global_position = Vector3(0, 0, -34); step(4.0); hp = b.town_hall.hp; var shocks := 0; var was := &""
	for k in 24:
		step(1.0); if x.act == &"shock" and was != &"shock": shocks += 1
		was = x.act
	check(shocks >= 2, "ground shockwave about every ten s (%d in 24 s)" % shocks)
	# Walls: wood dies at a touch, titan stalls it.
	for y: Building in b.buildings.values(): if not y.data.preplaced: b.ev_removed(y.uid, false)
	x.global_position = Vector3(0, 0, -60); x.rotation.y = PI; x._swat_t = 999; x._shock_t = 999; x.broken = 0
	var wood := b.place_free("wood_wall", Vector3(0, 0, -46), 0, 3); step(8.0, func(): return wood.dead); check(wood.dead, "wood wall crushed on contact")
	var titan := b.place_free("titan_wall", Vector3(0, 0, x.global_position.z + 12.0)); x._shock_t = 999
	step(12.0, func(): return titan.hp < titan.max_hp()); var z := x.global_position.z; x._shock_t = 999
	t = step(12.0, func(): return titan.dead); check(t > 2.0 and x.global_position.z - z < 2.5, "Titan wall holds it %.1f s" % t)
	var tower := b.place_free("watchtower", x.global_position + Vector3(6, 0, 11)); x._swat_t = 0; x._shock_t = 999; step(3.0); check(tower.dead, "swats a turret")
	h.spawn(0, 40, 40); hit(x, 1e7)
	check(x.dead and log_ev.has("defeated") and GameState.phase == GameState.Phase.BOSS and Engine.time_scale < 0.5, "falls in slow motion")
	t = step(8.0, func(): return GameState.phase == GameState.Phase.VICTORY); check(GameState.phase == GameState.Phase.VICTORY, "Victory %.1f s later" % t)
	check(h.alive_count == 0, "its army falls with it")
	check(log_ev == ["start", "breakKneeR", "breakKneeL", "phase2", "phase3", "defeated"], str(log_ev))
	check(var_to_bytes(m.net_state()).size() > 0, "state serializes")

func _defeat() -> void:
	world(); h.clear(); GameState.kills = GameState.GOAL - 1; GameState._next_ms = 99; GameState.add_kills(1)
	var t := step(400.0, func(): h.clear(); return GameState.phase == GameState.Phase.DEFEAT)
	check(GameState.phase == GameState.Phase.DEFEAT and t > 0.55 * TestMap.colossus_at() and t < 1.35 * TestMap.colossus_at(), "undefended hall falls after %.0f s" % t)
	step(1.0); check(m.colossus.act == &"gloat", "and it gloats")

func _short() -> void:
	world(); GameState.goal = 10000; GameState.kills = 1499; GameState.add_kills(1); step(4.0)
	check(m.active.size() == 2 and m.active[0].max_hp < 2000.0, "10k run: twin Hulks at 1,500 kills with %.0f HP" % m.active[0].max_hp)
	GameState.add_kills(10000); step(8.0); check(is_equal_approx(m.colossus.max_hp, Colossus.HP * m.goal_scale()) and m.colossus.max_hp < Colossus.HP * 0.2 and m.colossus.might < 0.6, "10k run: Colossus has %.0f HP, x%.2f damage" % [m.colossus.max_hp, m.colossus.might])
	# Late joiner gets the same picture.
	m.ev_phase(m.colossus.uid, 2); var st = bytes_to_var(var_to_bytes(m.net_state())); m.net_apply(st)
	check(m.colossus.phase == 2 and m.colossus.weak_points().size() == 1 and h.big(m.colossus.horde_id) == m.colossus, "snapshot rebuilds the fight")
