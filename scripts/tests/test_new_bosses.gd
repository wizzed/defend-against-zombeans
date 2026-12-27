extends PlayKit
## The Tunnel Digger and the Bomb Jester in the real game: they come, fight a player, are beaten and pay; a save from the middle of the
## fight goes on; every run has its order, also after loading.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_new_bosses.tscn -- --test --save --order [--map=ring] [--only=fight,load,gates]
func play() -> void:
	RunSave.erase()
	if want("fight"): for k: String in ["burrower", "juggler", "poker"]: await _fight(k)
	if want("load"): await _load()
	if want("gates"): await _gates()
	RunSave.erase()

func _begin(n := 77) -> void:
	await fresh(1_000_000, n); rich(); p.max_hp = 1e6; p.hp = 1e6; hall().hp = 1e9; GameState.kills = 4000
	cmd(&"siren", &"cmd_set_volume", [10]); await steps(2); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear()
func _call(kind: String, at: Vector3) -> BigEnemy:
	Game.bosses.spawn_miniboss(kind, at); await steps(2); return Game.bosses.active[-1]

func _fight(kind: String) -> void:
	await _begin(); p.teleport(ground(0, -34 if Terrain.canyon() else -40)); var x := await _call(kind, ground(0, -75)); check(x.kind == kind and x.display_name == BossManager.NAMES[kind], "%s is here" % x.display_name)
	var acts := {}; var hp := p.hp; var marks := 0
	for i in 60 * 45:
		await get_tree().physics_frame; acts[x.act] = true; h.clear(); marks = maxi(marks, get_tree().root.find_children("*", "GroundWarn", true, false).size() if i % 30 == 0 else 0)
		if x.act == &"rage": break
	check(acts.has(&"emerge") and acts.has(&"dazed") if kind == "burrower" else acts.has(&"deal") and acts.has(&"shuffle") and acts.has(&"pocket") if kind == "poker" else acts.has(&"juggle"), "it does its tricks: %s" % [acts.keys()]); check(marks > 0, "with paint on the ground"); check(p.hp < hp, "and hurts who stands still (%.0f%%)" % ((hp - p.hp) / p.max_hp * 100.0))
	await until(func() -> bool: return not x.buried and x.act == &"walk", 20.0); var usd := int(Economy.total_earned.usd); var lay: int = Game.loot._dense.reduce(func(a: int, l: Variant) -> int: return a + l.size(), 0)
	x.struck = true; h.damage(x.horde_id, 1e12, 0, HordeManager.Src.PLAYER, 1); await steps(2); check(x.dead and Game.bosses.active.is_empty(), "it falls"); await secs(1.0)
	var now: int = Game.loot._dense.reduce(func(a: int, l: Variant) -> int: return a + l.size(), 0); check(now > lay or int(Economy.total_earned.usd) > usd, "and pays (%d things on the ground, %d earned)" % [now - lay, int(Economy.total_earned.usd) - usd]); await secs(6.0); check(not is_instance_valid(x), "and is buried")

func _load() -> void:
	for kind: String in ["burrower", "juggler", "poker"]:
		await _begin(); p.teleport(ground(0, -34 if Terrain.canyon() else -40)); var x := await _call(kind, ground(0, -72)); x.max_hp *= 100.0; x.hp = x.max_hp
		check(await until(func() -> bool: return x.act == &"dig" if kind == "burrower" else x.act == &"juggle" and x.act_t > 1.0 if kind == "juggler" else PokerBean.trick(), 60.0), "%s: saved in the middle of %s" % [kind, x.act]); await steps(20); x.hp = x.max_hp * 0.6; x.struck = true
		var at := x.global_position; var top := x.max_hp; var order := range(6).map(func(k: int) -> Array: return BossManager.who_at(k)); check(RunSave.save_now(true), "saved"); BossManager._order_of = 0
		RunFlow.resume(); await steps(8); grab(); Game.hud.close_all(); get_tree().paused = false; await steps(2); p.max_hp = 1e6; p.hp = 1e6; check(Game.bosses.active.size() == (3 if kind == "poker" else 1), "loaded, and it is there"); if Game.bosses.active.is_empty(): continue
		x = Game.bosses.active[0]; check(x.kind == kind and is_equal_approx(x.max_hp, top) and absf(x.hp / x.max_hp - 0.6) < 0.05 and x.global_position.distance_to(at) < 3.0 and x.struck, "as it was: %s, %.0f%%, %.1f m off" % [x.kind, x.hp / x.max_hp * 100.0, x.global_position.distance_to(at)]); check(x.buried == (kind == "burrower"), "below or above ground as before")
		check(x.rig.Eyes.visible and (not x.rig.has("Lamp") or x.rig.Lamp.visible) and x.exposed("Eyes"), "nothing of it is missing"); check(order == range(6).map(func(k: int) -> Array: return BossManager.who_at(k)), "the same bosses wait")
		check(await until(func() -> bool: return not x.buried and x.act != &"emerge", 6.0), "it stands above ground"); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); var acts := {}
		for i in 60 * 25: await get_tree().physics_frame; acts[x.act] = true
		check(acts.has(&"dig") if kind == "burrower" else acts.has(&"juggle") if kind == "juggler" else acts.has(&"deal") and not x.fake and not PokerBean.trick(), "and it goes on: %s" % [acts.keys()])

## Every gate rings for whom the order says, and the count goes on after each.
func _gates() -> void:
	BossManager.patient = true; await _begin(12); Game.director.process_mode = PROCESS_MODE_DISABLED
	for g in 6:
		GameState.kills = GameState.cap(); await steps(3); var should := BossManager.who_at(g); var name := BossManager.next_names(); cmd(&"siren", &"cmd_ring"); await until(func() -> bool: return Game.bosses.active.size() == should.size(), 12.0)
		var got := Game.bosses.active.map(func(y: BigEnemy) -> String: return y.kind); got.sort(); should.sort(); check(got == should, "gate %d: %s" % [g + 1, name]); await secs(0.5)
		for y in Game.bosses.active.duplicate(): Game.bosses.host_event(&"ev_die", [y.uid])
		check(await until(func() -> bool: return not GameState.full(), 10.0), "and the count goes on"); h.clear()
	BossManager.patient = false
