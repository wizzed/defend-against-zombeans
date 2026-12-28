extends Node
## Mini-bosses and the finale. tools/gd.sh <sandbox> --headless res://scripts/tests/test_boss.tscn -- --test [--only=moves]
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
	BuildSystem.mains = true; for n: Node in [Terrain.new(), HordeManager.new(), BuildSystem.new(), SirenController.new(), BossManager.new(), WaveDirector.new() if TestMap.canyon() else RingDirector.new()]: add_child(n)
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

## Players hurt the big ones only so fast, and mini-bosses brace until they have struck. Each of these hits comes to them
## rested and off guard, unless tired.
func hit(x: BigEnemy, dmg: float, part := "", peer := 1, tired := false) -> bool:
	if not tired: x.struck = true
	var fell := h.damage(x.horde_id, dmg, 0, HordeManager.Src.PLAYER, peer, 0.0, part)
	return fell
## Kills so far decide how strong a mini-boss is.
func call_in(kind: String, at: Vector3, kills := 5000) -> BigEnemy:
	GameState.kills = kills; m.spawn_miniboss(kind, at); return m.active[-1]

func _ready() -> void:
	var all: Array[String] = ["intro", "minis", "hulk", "brood", "dread", "digger", "juggler", "poker", "own", "order", "limits", "moves", "fury", "pace", "hunt", "finale", "sun", "crew", "defeat", "short"]
	for n in all: if Game.arg("only", n) == n: call("_" + n)
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	Engine.time_scale = 1.0
	get_tree().quit(fails)

## The scene: the game stands still, the big one gets up and roars, and that is all it does.
func _intro() -> void:
	for kind: String in BossManager.KINDS + ["colossus"]:
		world(); h.clear(); GameState.kills = 80000; var x: BigEnemy
		if kind == "colossus": GameState.phase = GameState.Phase.BOSS; m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -110), Colossus.HP, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH; x = m.colossus
		else: m.spawn_miniboss(kind, Vector3(0, 0, -160) if TestMap.canyon() else Vector3(0, 0, -100)); x = m.active[-1]
		b.place_free("watchtower", Vector3(0, 0, x.global_position.z + 14.0)); step(0.2); x.hold(4.0); x.intro_roar(); var at := x.global_position; var n := h.alive_count; var hp := x.hp
		if kind != "colossus" and TestMap.canyon(): check(at.z > Terrain.DREAD, "%s stands in front of the dark (z %.0f)" % [kind, at.z])
		get_tree().paused = true; var still := x.act == &"intro"; var lift: float = 0.0
		for k in 118: x._physics_process(DT); x._process(DT); still = still and x.act in [&"intro", &"walk"]; lift = maxf(lift, absf(x._rot.ArmL.x) if x._rot.has("ArmL") else 1.0)
		hit(x, 5000.0); check(still and lift > 0.3 and x.global_position.distance_to(at) < 0.05 and h.alive_count == n and x.hp == hp, "%s only roars in its scene (arm %.1f, moved %.2f m, %d new)" % [kind, lift, x.global_position.distance_to(at), h.alive_count - n])
		x._physics_process(1.0); check(not x.held() and h.alive_count == n, "nobody comes while the game stands"); get_tree().paused = false
		var did := [false]; step(6.0, func() -> bool: did[0] = did[0] or not x.act in [&"walk", &"intro"]; return false); check(x.global_position.distance_to(at) > 1.0 or did[0], "then it goes about its business (%d around it)" % h.alive_count); hit(x, 500.0); check(x.hp < hp, "and can be hurt")
		if kind == "colossus": check(h.alive_count > 40, "its roar is answered after the scene (%d)" % h.alive_count)

func _minis() -> void:
	world()
	var ok := true; var got := []; var hp := 0.0; var fist := 0.0; var grows := true
	for k in 6:
		GameState._next_ms = k; GameState.kills = GameState.boss_at(k) - 1; GameState.add_kills(1); step(8.0)
		var who := m.active.map(func(x: BigEnemy) -> String: return x.kind); got.append(who)
		if who != BossManager.who_at(k): ok = false
		if not m.active.is_empty():
			var sum := 0.0
			for x in m.active: sum += x.max_hp
			if sum <= hp or m.active[0].might <= fist: grows = false
			hp = sum; fist = m.active[0].might
		for x in m.active.duplicate(): m.ev_die(x.uid)
		step(7.0)
	check(ok, "milestones call %s" % str(got)); check(grows, "each stronger than the last (%.0f HP, x%.2f at the end)" % [hp, fist])
	check(m.get_children().all(func(x): return x.is_queued_for_deletion() or not x is BigEnemy) and h.bigs.all(func(x): return x == null), "corpses are buried %s" % str(m.get_children().filter(func(x): return not x.is_queued_for_deletion())))

func _hulk() -> void:
	world()
	var w := b.place_free("wood_wall", Vector3(0, 0, -24)); var usd: int = Economy.bank.usd
	var x := call_in("hulk", Vector3(0, 0, -75))
	check(is_equal_approx(x.max_hp, 8000.0 * BossManager.mini_growth()) and h.alive(x.horde_id) and x.horde_id <= -2, "Hulk %.0f HP at 5,000 kills, id %d" % [x.max_hp, x.horde_id])
	# Before its first blow nothing kills it, however big the gun.
	for k in 40: hit(x, 1e5, "", 1, true)
	check(not x.dead and x.hp > 0.0 and not x.struck, "it braces until it has struck (%.0f HP left)" % x.hp); x.hp = x.max_hp; x._angry_t = 0.0; 
	var t := step(40.0, func(): return x.act == &"windup"); var from := x.global_position.z
	check(x.act == &"windup" and absf(from + 24.0) < 37.0, "winds up %.0f m from the wall after %.0f s" % [absf(from + 24.0), t])
	step(8.0, func(): return w.dead)
	check(w.dead and x.global_position.z > from + 15.0 and x.struck, "charged %.0f m through the wall" % (x.global_position.z - from))
	step(5.0, func(): return x.act == &"walk"); check(h.raycast(x.global_position + Vector3(0, 3, 30), Vector3(0, 0, -1), 60, 1).size() == 1, "bullets hit it")
	x._heat = 0.0
	x.act = &"walk"; var hp := x.hp; hit(x, 100.0, "Eyes"); check(absf(hp - x.hp - 200.0) < 0.1, "eyes take double")
	x.hp = 1e6; hp = x.hp; for k in 10: hit(x, 1e3, "", 1, true)
	check(absf(hp - x.hp - 1e4) < 5.0, "10,000 in one moment from one gun lands in full (%.0f)" % (hp - x.hp))
	hp = x.hp; for k in 10: hit(x, 1e3, "Eyes", 1, true)
	check(absf(hp - x.hp - 2e4) < 5.0, "and twice that in the eyes")
	x.hp = x.max_hp; hp = x.hp; x._heat = 0.0
	for k in 10: h.damage(x.horde_id, 1e3)
	var lets := x.max_hp / x.grit; check(absf(hp - x.hp - lets - (1e4 - lets) * x.leak) < 5.0, "turret storm is throttled: 10,000 raw took %.0f" % (hp - x.hp)); x.hp = x.max_hp
	hp = x.hp; x._steady_t = 0.0; x.begin_act(&"windup", Vector3.ZERO); hit(x, x.max_hp * 0.05, "Eyes"); check(x.act == &"dazed" and x.opened(), "a good shot in the eyes stops the charge")
	hp = x.hp; hit(x, 10.0); check(absf(hp - x.hp - 10.0 * BigEnemy.OPEN) < 0.1, "and while it sees stars everything hurts x%.1f" % BigEnemy.OPEN); step(4.0)
	x.act = &"walk"; Game.siren.ev_relaxed(true); step(0.1); hp = x.hp; var p := x.global_position; hit(x, 100.0); step(2.0)
	check(absf(hp - x.hp - 10.0) < 0.1 and x.global_position.distance_to(p) < 0.1, "asleep in Relax Mode")
	Game.siren.ev_volume(10); var kills := GameState.kills; m._income = [0.0, 40000.0] as Array[float]
	hit(x, 1e6); check(x.dead and GameState.kills == kills + 1, "dies, counts as one kill")
	step(1.0); check(Game.loot != null or Economy.bank.usd - usd >= 40000, "pays 20 s of income ($%d)" % (Economy.bank.usd - usd))

func _brood() -> void:
	world(); var x := call_in("broodmother", Vector3(0, 0, -60)); b.town_hall.hp = 1e6; var hp := 0.0
	step(35.0)
	check(is_equal_approx(x.max_hp, 14000.0 * BossManager.mini_growth()) and h.alive_count > 20 and h.tier_counts[0] == h.alive_count, "hatched %d crawlers" % h.alive_count)
	check(h.alive_count <= AcidBroodmother.BROOD_MAX + 5, "brood is capped")
	h.clear(); x._hatch_t = 99; var all := func() -> float: return b.buildings.values().reduce(func(a: float, y: Building) -> float: return a + y.hp, 0.0)
	# The hall, or whatever stands first on her side of the canyon.
	hp = all.call(); step(15.0); check(all.call() < hp, "acid reaches the base: -%.0f" % (hp - all.call()))
	hit(x, 1e6); var kills := GameState.kills; step(3.0); check(x.dead and GameState.kills == kills, "dead and quiet")

func _dread() -> void:
	world(); var x := call_in("dreadnought", Vector3(0, 0, -120))
	check(is_equal_approx(x.max_hp, 24000.0 * BossManager.mini_growth()) and x.weak_points().size() == 2, "Dreadnought %.0f HP, two glowing knees" % x.max_hp)
	step(12.0, func(): return m._horn_t > 0.0); step(0.1); check(h.haste > (1.0 + h.rage) * 1.2, "war horn hastes the horde x%.2f" % h.haste)
	step(8.0); check(is_equal_approx(h.haste, minf(BossManager.MOST_HASTE, 1.0 + h.rage)), "and wears off (x%.2f, horn %.1f s, siren x%.2f, pace %.2f)" % [h.haste, m._horn_t, Game.siren.speed(), Game.director.pace()])
	var v := x.speed(); hit(x, x.part("KneeL").hp / 2.0 + 1.0, "KneeL"); check(x.act == &"kneel" and x.broken == 1 and x.speed() < v, "knee breaks, kneels, slower")
	var p := x.global_position; step(4.0); check(x.global_position.distance_to(p) < 0.05, "stunned while kneeling")
	step(90.0, func(): return b.town_hall.hp < 1500.0); check(b.town_hall.hp < 2000.0, "it gets to the hall and hurts it (%.0f left)" % b.town_hall.hp)

## Under the walls, up behind them, open, and never down there for good.
func _digger() -> void:
	world(); h.clear(); var wall := b.place_free("titan_wall", Vector3(0, 0, -40)); var gun := b.place_free("watchtower", Vector3(0, 0, -24)); check(wall != null and gun != null, "a gun behind a wall")
	var x := call_in("burrower", Vector3(0, 0, -90)) as TunnelDigger; x.act = &"walk"; x._pos.Root = Vector3.ZERO; x._digs = false; b.town_hall.hp = 1e6
	var t := step(60.0, func() -> bool: return x.act == &"dive"); check(x.act == &"dive" and x.exposed("Lamp"), "it dives after %.0f s, lamp on" % t)
	step(4.0, func() -> bool: return x.buried); step(0.3); var hp := x.hp; hit(x, 1e4); hit(x, 1e4, "Eyes"); h.damage(x.horde_id, 1e4); x.scorch(0.5); check(x.buried and x.hp == hp and not x.model.visible and x._mound.visible, "below nothing hurts it, and a mound shows where it is")
	check(h.raycast(x.global_position + Vector3(0, 3, 30), Vector3(0, 0, -1), 60, 1).is_empty() and h.find_target(x.global_position + Vector3(0, 3, 10), 40.0) == HordeManager.NONE, "and nothing aims at it")
	var top := 0.0
	for k in 400:
		var at := x.global_position; step(DT); if x.act != &"dig": break
		top = maxf(top, Vector2(x.global_position.x - at.x, x.global_position.z - at.z).length() / DT)
	check(top > 3.0 and top <= TunnelDigger.DIG_SPEED + 0.1, "it digs at %.1f m/s" % top); check(x.act == &"emerge" and x._later.size() == 1 and x._later[0].marks[0].fuse >= 1.3, "the ground is painted %.1f s ahead" % x._later[0].marks[0].fuse)
	var had := gun.hp; step(1.75); check(not x.buried and x.model.visible and x.global_position.z > -40.0 and not wall.dead, "up behind the wall (z %.0f), which still stands" % x.global_position.z); check(gun.dead or gun.hp < had, "and into the gun")
	step(2.0, func() -> bool: return x.opened()); hp = x.hp; hit(x, 100.0, "Lamp"); check(x.opened() and absf(hp - x.hp - 100.0 * 2.5 * BigEnemy.OPEN) < 0.5, "then it is open: 100 on the lamp take %.0f" % (hp - x.hp))
	step(TunnelDigger.OPEN_TIME + 1.0); check(not x.opened() and not x.exposed("Lamp"), "and the lamp goes out")
	# A shot in the lamp keeps it up here.
	world(); h.clear(); x = call_in("burrower", Vector3(0, 0, -90)); x.act = &"walk"; x._steady_t = 0.0; x.do_act(&"dive", Vector3(0, 0, -60)); step(0.2); hit(x, x.max_hp * 0.03, "Lamp"); check(x.act == &"dazed" and not x.buried, "a good shot stops the dive"); step(1.5); check(not x.buried, "for good")
	# After a player who walks away, and then runs into the end of its breath.
	var p := dummy(x.global_position + Vector3(4, 0, 26)); step(4.0); x._who = p; x.buried = true; x.do_act(&"dig", p.global_position, 8.0); t = 0.0
	while x.act == &"dig" and t < 12.0: p.global_position.z += 6.0 * DT; step(DT); t += DT
	check(x.act == &"emerge" and t < 8.4, "whoever runs is not caught: up after %.1f s" % t); step(4.5); Game.players.erase(77)
	# Alone, asleep, or put back in the middle of it.
	x.act = &"walk"; x.buried = true; step(0.1); check(x.act == &"emerge", "lost its way: it comes up"); step(1.8); check(not x.buried, "and is there")
	x.act = &"walk"; x.do_act(&"dive", Vector3(0, 0, -40)); step(2.2); Game.siren.ev_relaxed(true); step(3.0); check(not x.buried, "the Siren falls silent: it sleeps above ground"); Game.siren.ev_volume(10)
	x.do_act(&"dive", Vector3(0, 0, -40)); step(2.4); h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT); step(0.1); check(x.dead and x.model.visible, "and dies where all can see it")
	for kind: String in ["burrower", "juggler", "poker"]: _lonely(kind)

## Nobody plays: it comes all the way, breaks things and gets to the hall.
func _lonely(kind: String) -> void:
	world(); h.clear(); b.place_free("watchtower", Vector3(8, 0, -26)); for k in 4: b.place_free("steel_wall", Vector3(-12 + k * 8, 0, -34))
	var x := call_in(kind, Vector3(0, 0, -120)); var low := [0.0, 0.0]; var all := b.buildings.size(); var top := b.town_hall.max_hp()
	var t := step(200.0, func() -> bool:
		low[0] = low[0] + DT if x.buried else 0.0; low[1] = maxf(low[1], low[0]); return b.town_hall.dead or b.town_hall.hp < top * 0.6)
	check(b.town_hall.dead or b.town_hall.hp < top * 0.6, "%s: nobody there, and the hall is under attack after %.0f s (%.0f%% left, %d of %d buildings)" % [kind, t, b.town_hall.ratio() * 100.0, b.buildings.size(), all]); check(low[1] < 11.5 and (low[1] > 1.0) == (kind == "burrower"), "never below for more than %.1f s" % low[1])

func _juggler() -> void:
	for kills: int in [5000, 80000, 300000]:
		world(); h.clear(); var x := call_in("juggler", Vector3(0, 0, -100), kills) as BombJuggler; x.act = &"walk"; x._pos.Root = Vector3.ZERO; x._digs = false; x.rotation.y = PI; var p := dummy(Vector3(0, 0, -78)); x._volley_t = 99.0; x._smash_t = 99.0; x.set_physics_process(false)
		x.do_act(&"juggle", p.global_position); var live := x._bombs.filter(func(o: Dictionary) -> bool: return o.on); var soonest := 99.0; var held: Array = x._later.duplicate()
		for o in live: soonest = minf(soonest, o.mark.fuse - o.mark.wait); x._later.append({"t": 99.0, "marks": [o.mark], "f": func() -> void: pass})
		var out := ways_out(x, p.global_position); x._later.assign(held); step(6.5); check(live.size() == x.count() and soonest >= 1.3 and out > 0 and p.hurt > 25.0, "%d bombs at %d kills, painted %.1f s ahead, %d ways out, %.0f of 100 for whoever stays" % [live.size(), kills, soonest, out, p.hurt]); check(x._bombs.all(func(o: Dictionary) -> bool: return not o.on), "and then they are gone"); Game.players.erase(77)
	# One shot while it still juggles: all of them go, it is hurt once and sees stars.
	world(); h.clear(); var x := call_in("juggler", Vector3(0, 0, -100)) as BombJuggler; x.act = &"walk"; x._pos.Root = Vector3.ZERO; x._digs = false; x.rotation.y = PI; x._volley_t = 99.0; x.do_act(&"juggle", Vector3(0, 0, -70)); step(1.0)
	var at: Vector3 = x._bombs[1].node.global_position; var ray := h.raycast(at + Vector3(0, 0, 20), Vector3(0, 0, -1), 60, 1); check(ray.size() == 1 and String(ray[0].part).begins_with("Bomb"), "a bullet finds a bomb (%s)" % [ray]); var hp := x.hp; hit(x, 1.0, "Bomb1", 1, true)
	check(x._bombs.all(func(o: Dictionary) -> bool: return not o.on) and x.act == &"dazed" and x.opened(), "all of them go off in its hands, and it reels"); var lost := (hp - x.hp) / x.max_hp; check(lost > 0.08 and lost < 0.2, "that costs %.0f%% of its health" % (lost * 100.0))
	# One shot far away goes off there and does nothing to it.
	step(5.0); x.act = &"walk"; x._smash_t = 99.0; x._volley_t = 99.0; x.do_act(&"juggle", x.global_position + x.forward() * 30.0); step(3.2); hp = x.hp; hit(x, 1.0, "Bomb0", 1, true); check(not x._bombs[0].on and x._bombs[1].on and x.hp > hp - x.max_hp * 0.03 and not x.opened(), "one shot over there goes off over there")
	# Close by at the end of its fuse: its own fault.
	step(6.0); x.act = &"walk"; x._smash_t = 99.0; x._steady_t = 0.0; x._volley_t = 99.0; hp = x.hp; x.do_act(&"juggle", x.global_position + x.forward() * 5.0); step(4.4); check(x.hp < hp - x.max_hp * 0.08 and x.act == &"dazed", "one at its own feet hurts it as well (%.0f%%)" % ((hp - x.hp) / x.max_hp * 100.0))
	# It backs away, and never leaves the land doing so.
	step(5.0); var p := dummy(x.global_position + x.forward() * 11.0); x._smash_t = 99.0; x._volley_t = 99.0; var from := x.global_position; step(4.0); check(x.global_position.distance_to(p.global_position) > 14.0, "it backs away from people (%.0f m)" % from.distance_to(x.global_position)); Game.players.erase(77)
	x.do_act(&"juggle", x.global_position + x.forward() * 30.0); step(2.5); h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT); step(0.2); check(x.dead and x._bombs.all(func(o: Dictionary) -> bool: return not o.on), "its bombs go out with it")

func lone_poker(kills := 5000) -> PokerBean:
	world(); h.clear(); var x := call_in("poker", Vector3(0, 0, -90), kills) as PokerBean; x.act = &"walk"; x._pos.Root = Vector3.ZERO; x._digs = false; x.rotation.y = PI; x.set_physics_process(false)
	x._deal_t = 99.0; x._smash_t = 99.0; x._crew_t = 99.0; x._trick_t = 99.0; return x
func shuffle(x: PokerBean) -> Array:
	x.do_act(&"shuffle", x.global_position); step(2.0); var f := x.fakes(); for y: PokerBean in f + [x]: y._deal_t = 99.0; y._smash_t = 99.0
	step(1.7); return f
## Several of him, and only the numbers tell.
func _poker() -> void:
	for kills: int in [5000, 80000, 300000]:
		var x := lone_poker(kills); var usd: int = Economy.bank.usd; var had := GameState.kills; var fell := [0]; m.miniboss_defeated.connect(func(_y: BigEnemy) -> void: fell[0] += 1)
		check(not PokerBean.trick(), "one of him at first"); var f := shuffle(x); var want := 2
		check(f.size() == want and PokerBean.trick() and x.hiding(), "%d kills: %d wrong ones stand around (%d wanted)" % [kills, f.size(), want])
		var all: Array = f + [x]; var least := INF; for i in all.size(): for j in i: least = minf(least, all[i].global_position.distance_to(all[j].global_position))
		check(least > 6.0 and all.all(func(y: BigEnemy) -> bool: return Terrain.inside(y.global_position.x, y.global_position.z, 2.0)), "each in a place of their own, %.0f m apart" % least)
		check(all.all(func(y: BigEnemy) -> bool: return y.display_name == x.display_name and y.height == x.height and y.weak_points().size() == x.weak_points().size() and y.parts.size() == x.parts.size() and y.act == x.act and y.furious == x.furious), "nothing about them is different")
		x.struck = true; hit(x, 1000.0); var low := x.took; var high: Array = f.map(func(y: BigEnemy) -> float: hit(y, 1000.0); return y.took)
		check(is_equal_approx(low, 1000.0 * PokerBean.HIDDEN) and high.all(func(v: float) -> bool: return v > low * 2.0), "the same shot: %.0f on him, %.0f on the wrong ones" % [low, high[0]]); check(x.hp == x.max_hp - low, "and that is what he lost")
		# A wrong one falls: little ones, no gold, no kill, no banner.
		var n := h.alive_count; hit(f[0], 1e9); step(0.2); check(f[0].dead and not f[0] in m.active and h.alive_count >= n + 3 and GameState.kills == had and Economy.bank.usd == usd and fell[0] == 0 and not x.dead, "a wrong one bursts into %d little ones, and counts for nothing" % (h.alive_count - n))
		# Whoever keeps at him finds him.
		var shots := 0
		while x.hiding() and shots < 400: hit(x, x.max_hp * 0.01); shots += 1
		check(not x.hiding() and x.act == &"dazed" and x.opened() and x.fakes().is_empty() and not PokerBean.trick(), "called after %.0f%% of his health fired at him: he sees stars, the others are gone" % shots); step(1.5); check(m.active.size() == 1, "only he is left")
		var hp := x.hp; hit(x, 100.0); check(is_equal_approx(hp - x.hp, 100.0 * BigEnemy.OPEN), "and now it hurts x%.1f" % BigEnemy.OPEN)
	# Nobody finds him: all of them send theirs. Then he does it again.
	var x := lone_poker(); shuffle(x); var n := h.alive_count; for k in 60: step(0.5); if not x.hiding(): break
	check(not x.hiding() and x._t > PokerBean.HIDES and h.alive_count > n + 6, "nobody finds him for %.0f s: %d little ones" % [PokerBean.HIDES, h.alive_count - n]); x._trick_t = 0.0; x.act = &"walk"; step(4.0, func(): h.clear(); return false); check(x.hiding(), "and he shuffles again")
	# Fury waits until there is one of him.
	x._alive = BigEnemy.FURY_AT + 5.0; step(3.0, func(): h.clear(); return false); check(not x.furious, "he does not lose his temper while he hides")
	# Towers alone never call him.
	for k in 30: h.damage(x.horde_id, x.max_hp * 0.05); 
	check(x.hiding(), "towers do not find him"); hit(x, 1e9); check(x.dead and m.active.is_empty() and GameState.kills == 5001, "the end of him is the end of them all, one kill"); step(7.5); check(m._corpses.is_empty() and m.get_children().all(func(y): return not y is PokerBean or y.is_queued_for_deletion()), "and all of them are buried %s" % str(m.get_children().filter(func(y): return y is PokerBean and not y.is_queued_for_deletion()).map(func(y): return [y.role(), y.uid, y.dead, y.act, y.act_t, y.act_len, y in m._corpses])))
	# The shot in the eyes that stops it.
	x = lone_poker(); x._steady_t = 0.0; x.do_act(&"shuffle", x.global_position); step(0.5); hit(x, x.max_hp * 0.05, "Eyes"); step(2.5); check(x.act == &"dazed" and not PokerBean.trick(), "a shot in the eyes stops the shuffle"); step(4.0); x._steady_t = 0.0; shuffle(x); hit(x, x.max_hp * 0.05, "Eyes"); check(x.act != &"dazed" or not x.hiding(), "but never gives him away while he hides")
	# The little ones: his, small, on their way to somebody.
	x = lone_poker(); var p := dummy(Vector3(0, 0, -62)); x.do_act(&"pocket", p.global_position); step(1.6); var ids: Array = []
	for i in HordeManager.MAX: if h.live[i] == 1: ids.append(i)
	check(ids.size() >= 5 and ids.all(func(i: int) -> bool: return h.bossed[i] == 1 and h.scl[i] < 0.85) and PokerCrew.count() == ids.size(), "%d little ones, dressed" % ids.size()); var far := 0.0; for i: int in ids: far += Vector2(h.px[i] - p.global_position.x, h.pz[i] - p.global_position.z).length() / ids.size()
	step(2.5); var near := 0.0; var left := 0; for i: int in ids: if h.live[i] == 1: near += Vector2(h.px[i] - p.global_position.x, h.pz[i] - p.global_position.z).length(); left += 1
	check(left > 0 and near / left < far - 6.0, "they run at the player: %.0f m to %.0f m" % [far, near / maxi(1, left)]); Game.players.erase(77)

## The Siren hurries only whom it called. What comes with a boss, and elites, have a speed of their own.
func _own() -> void:
	var way := {}
	for loud: bool in [false, true]:
		world(); h.clear(); b.town_hall.hp = 1e9; h.haste = 1.0; seed(3)
		var mine: Array = Array(Game.director.spawn_group(Vector3(-14, 0, -95), 4.0, 12, 0)); var called: Array = []; for k in 12: called.append(h.spawn(0, 8.0 + k % 4 * 2.0, -95.0 + k / 4 * 2.0))
		var elite: int = Game.director.spawn_group(Vector3(0, 0, -95), 0.1, 1, 0)[0]; check(h.bossed[elite] == 1 and mine.all(func(i: int) -> bool: return h.bossed[i] == 1) and called.all(func(i: int) -> bool: return h.bossed[i] == 0), "who belongs to whom")
		for i in HordeManager.MAX: if h.live[i] == 1: h.rise[i] = 0.0; h.stun_t[i] = 0.0; h.spd[i] = 3.0
		var from := {}; for i: int in mine + called + [elite]: from[i] = Vector2(h.px[i], h.pz[i])
		for i: int in called: h.drive[i] = 3.0 if loud else 1.0
		for k in 45: h.haste = 1.0; h.tick()
		for q: Array in [["mine", mine], ["called", called], ["elite", [elite]]]:
			var d := 0.0; for i: int in q[1]: d += from[i].distance_to(Vector2(h.px[i], h.pz[i])) / q[1].size()
			way[q[0] + str(loud)] = d
	check(way.calledtrue > way.calledfalse * 1.8, "a loud Siren hurries its own (%.1f m to %.1f m)" % [way.calledfalse, way.calledtrue])
	for k: String in ["mine", "elite"]: check(absf(way[k + "true"] / way[k + "false"] - 1.0) < 0.12, "but not %s (%.1f m and %.1f m)" % ["those of a boss" if k == "mine" else "an elite", way[k + "false"], way[k + "true"]])
	# A friend's game has to know as well.
	h._net_ex.resize(HordeManager.MAX); h._net_ez.resize(HordeManager.MAX)
	var pack := PackedByteArray(); pack.resize(8); var i0 := h.spawn(1, 5, -90); h.bossed[i0] = 1; h.drive[i0] = 2.6; h.net_encode_birth(pack, 0, i0); h.net_apply_birth(pack, 0); check(h.bossed[i0] == 1 and h.live[i0] == 1 and absf(h.drive[i0] - 2.6) < 0.06, "friends are told")
	var s: Dictionary = bytes_to_var(var_to_bytes(h.save_state())); h.clear(); h.save_apply(s); check(h.bossed[i0] == 1, "and so is a saved game")

## Who comes when: another order for every run, the same one on every machine.
func _order() -> void:
	check(range(1, 400).all(func(n: int) -> bool: var o := BossManager.order(n); return not "dreadnought" in o[1] and not "dreadnought" in o[2] and o[0] != o[2]), "second in no game is a Dreadnought, nor whoever came first")
	check(BossManager.CALLS[0] == ["hulk"] and not BossManager.drawn(), "suites meet the fixed order"); Game.args["order"] = "1"; var seen := {}; var first := {}; var bad := []; var short := 0; var worst := Vector2(9, 0)
	for goal: int in [50_000, 300_000, 1_000_000, 5_000_000]:
		for n in range(1, 401):
			GameState.goal = goal; GameState.run_seed = n if n % 2 else -n; var before := []; var came := {}; var text := ""
			for g in GameState.boss_count():
				var who := BossManager.who_at(g); text += "%s " % [who]
				if who.size() != BossManager.CALLS[BossManager._call_no(g)].size(): bad.append("size")
				if who.any(func(k: String) -> bool: return k in before): bad.append("twice in a row %d %d" % [goal, n])
				if g == 0 and not who[0] in BossManager.EASY: bad.append("first gate")
				for i in who.size(): came[who[i]] = true; var f := BossManager.fit(g, i) * BossManager.base_hp(who[i]) / BossManager.base_hp(BossManager.CALLS[BossManager._call_no(g)][i]); worst = Vector2(minf(worst.x, f), maxf(worst.y, f))
				before = who
			if goal > 50_000 and came.size() < BossManager.KINDS.size(): short += 1
			if goal == 50_000 and came.size() < 3: short += 1
			if goal == 1_000_000: seen[text] = true; first[BossManager.who_at(0)[0]] = first.get(BossManager.who_at(0)[0], 0) + 1
			var again := BossManager.who_at(1); BossManager._order_of = 0; if again != BossManager.who_at(1): bad.append("not the same")
	check(bad.is_empty(), "counts as before, easy ones first, nobody twice in a row %s" % [bad.slice(0, 4)]); check(short == 0, "everybody comes in every run that has room"); check(seen.size() > 60 and first.size() == 2, "400 runs, %d different orders, first gate %s" % [seen.size(), first]); check(worst.x > 0.7 and worst.y < 1.35, "health at a gate is %.2f to %.2f of what it was" % [worst.x, worst.y])
	GameState.run_seed = 5; var one := BossManager.who_at(3); GameState.run_seed = -5; check(one == BossManager.who_at(3), "typed or not, the number decides"); for k in 4: print("NOTE  run %d: %s" % [k + 1, BossManager.order(k + 1)])
	world(); GameState.goal = GameState.GOAL; GameState._next_ms = 4; m.milestone(4); step(9.0); var got := m.active.map(func(y: BigEnemy) -> String: return y.kind); var want := BossManager.who_at(4); got.sort(); want.sort(); check(got == want, "and they come: %s, %s" % [got, BossManager.names_at(4)]); Game.args.erase("order")

## An early boss dents a level 1 hall, no more.
func _limits() -> void:
	for kills: int in [2000, 5000, 750000]:
		world(); var hall := b.town_hall; step(0.2); var x := call_in("hulk", Vector3(0, 0, -30), kills); x.set_physics_process(false); step(0.1)
		var hp := hall.hp; x.wreck(hall, 1100.0 * x.might, true); var one := (hp - hall.hp) / hall.max_hp()
		check(one > 0.05 and one <= BossManager.HALL_BLOW + 0.001, "%d kills: a charge takes %.0f%% of a level 1 hall" % [kills, one * 100.0])
		hall.hp = hall.max_hp(); var t := step(120.0, func(): return hall.dead or GameState.phase == GameState.Phase.DEFEAT)
		check(t > 28.0, "%d kills: alone with the hall it needs %.0f s" % [kills, t])
	# The number shown is what it really lost: less on its hide, more on a weak spot.
	for kind: String in BossManager.KINDS:
		world(); step(0.2); var y := call_in(kind, Vector3(0, 0, -30)); y.set_physics_process(false); var spot: String = y.parts.filter(func(q: Dictionary) -> bool: return q.weak and q.on)[0].name
		var had := y.hp; hit(y, 100.0); var body := y.took; check(is_equal_approx(had - y.hp, body) and is_equal_approx(body, 100.0 * y.hide), "%s: 100 on its hide says %.0f" % [kind, body])
		had = y.hp; hit(y, 100.0, spot); check(is_equal_approx(had - y.hp, y.took) and y.took > body * 1.5, "%s: 100 on the %s says %.0f" % [kind, spot, y.took])
		y.struck = true; had = y.hp; hit(y, y.max_hp * 0.2, "", 1, true); var flat := y.took; hit(y, y.max_hp * 0.2, spot, 1, true); check(is_equal_approx(flat, y.max_hp * 0.2 * y.hide) and y.took > flat * 1.5, "%s: a huge hit is not cut down, and both numbers say what it lost (%.0f, %.0f of %.0f fired)" % [kind, flat, y.took, y.max_hp * 0.2])
	world(); GameState.kills = 2000; Game.siren.level = 2; m.spawn_miniboss("hulk", Vector3(0, 0, -60), 0.6); var r := m.active[0]
	check(is_equal_approx(r.might, BossManager.mini_might() * 0.6) and is_equal_approx(r.max_hp, 8000.0 * BossManager.mini_growth() * 0.6), "a runt of a Hulk hits as softly as it is small (%.0f HP, x%.2f)" % [r.max_hp, r.might])

func _finale() -> void:
	world(); h.clear(); b.town_hall.hp = 1e6
	for k in 40: h.spawn(0, randf_range(-40, 40), -80)
	b.place_free("wood_wall", Vector3(0 if TestMap.canyon() else 40, 0, -100)); var purse: int = Economy.bank.usd
	var late := call_in("hulk", Vector3(0, 0, -120)); var said := [0]; m.miniboss_defeated.connect(func(_x: BigEnemy) -> void: said[0] += 1)
	GameState.kills = GameState.GOAL - 1; GameState._next_ms = 99; GameState.add_kills(1)
	check(Game.siren.dead and m.finale == BossManager.Finale.OVERLOAD and GameState.phase == GameState.Phase.PLAYING and GameState.goal_time >= 0.0, "one million: the Siren overloads")
	check(late.dead and said[0] == 0 and Economy.bank.usd == purse, "the last mini-boss goes without a banner or a purse")
	GameState.goal_reached.emit(); Game.siren.cmd_set_volume(50)
	var t := step(6.0, func(): return m.finale == BossManager.Finale.SILENCE); check(AudioServer.is_bus_mute(0), "silence falls at %.1f s" % t)
	t = step(6.0, func(): return m.colossus != null)
	check(absf(t - 2.0) < 0.15 and not AudioServer.is_bus_mute(0), "for two seconds (%.2f)" % t)
	var x := m.colossus as Colossus
	check(GameState.phase == GameState.Phase.BOSS and x.act == &"roar" and absf(x.hall_distance() - TestMap.colossus_at()) < 1.0 and x.max_hp == Colossus.HP, "The Colossus roars at %.0f m, %.0f HP" % [x.hall_distance(), x.max_hp])
	h.clear(); step(1.0); check(m.active.size() == 1 and h.alive_count > 80 and Game.siren.jam_reason() != "", "one boss, %d answer the roar, Relax locked" % h.alive_count)
	step(3.0); var far := x.hall_distance(); step(8.0); var v := (far - x.hall_distance()) / 8.0
	check(v > 1.5 and v < x.pace(), "walks in at %.2f m/s, breaths and blows included" % v)
	x.set_physics_process(false)
	var after := GameState.after; for k in 10: h.damage(h.spawn(0, 40, 40), 1e6)
	check(GameState.after == after + 10 and GameState.kills == GameState.GOAL, "%d more after the million" % GameState.after)
	var names := x.weak_points().map(func(w): return w.name); check("KneeL" in names and "KneeR" in names, "phase 1 weak points %s" % str(names))
	calm(x); x.act = &"walk"; step(0.1); var hp := x.hp; hit(x, 100.0); check(absf(hp - x.hp - 50.0) < 0.1, "the hide halves everything")
	hp = x.hp; for k in 50: hit(x, 200.0, "", 1, true)
	var body := hp - x.hp; check(absf(body - 5000.0) < 1.0, "10,000 in one moment take %.0f: no gun is too big for it" % body)
	x.part("KneeL").hp = 1e9; hp = x.hp; for k in 50: hit(x, 200.0, "KneeL", 1, true)
	check(absf((hp - x.hp) / body - 4.0) < 0.1, "on a knee x%.1f as much" % ((hp - x.hp) / body)); x.part("KneeL").hp = x.max_hp * Colossus.KNEE
	hp = x.hp; for k in 10: h.damage(x.horde_id, 100.0)
	check(absf(hp - x.hp - 1000.0 * x.hide * Colossus.TOWERS) < 1.0, "towers only scratch it: 1,000 take %.0f" % (hp - x.hp)); x.part("KneeL").hp = x.max_hp * Colossus.KNEE; x.part("KneeR").hp = x.max_hp * Colossus.KNEE
	# Every windup bares the Crown, and a good shot there stops the blow.
	calm(x); x.act = &"walk"; step(0.05); check(not x.exposed("Crown"), "the Crown is covered (phase %d, %s)" % [x.phase, x.act]); x.do_act(&"slam", Vector3.ZERO); step(0.1); check(x.exposed("Crown"), "a windup bares it")
	hit(x, x.max_hp * x.stagger_at() / 3.0 + 1.0, "Crown"); check(x.act == &"dazed" and x.opened(), "hit there it reels")
	hp = x.hp; hit(x, 100.0); check(absf(hp - x.hp - 50.0 * x.open_mult()) < 0.1, "and everything hurts it x%.1f" % x.open_mult()); step(5.0); calm(x); x.act = &"walk"; x._steady_t = 9.0
	x.do_act(&"slam", Vector3.ZERO); step(0.1); hit(x, x.max_hp * x.stagger_at() / 3.0 + 1.0, "Crown"); check(x.act == &"slam", "not twice in a row"); step(3.0)
	calm(x); x.act = &"walk"; hp = x.hp; var s0 := x.speed(); hit(x, x.part("KneeR").hp / 2.0 + 1.0, "KneeR"); check(x.broken == 1 and x.act == &"kneel" and absf(x.speed() / s0 - 0.9) < 0.05, "knee breaks: -10%")
	step(0.1); check(hp - x.hp > x.max_hp * (Colossus.KNEE + Colossus.LUMP) * 0.95, "and costs it %.0f%% of its health" % ((hp - x.hp) / x.max_hp * 100.0))
	t = step(9.0, func(): return x.act != &"kneel"); check(absf(t - x.kneel_time() + 0.1) < 0.15, "down for %.1f s" % t)
	calm(x); x.act = &"walk"; hp = x.hp; hit(x, 1000.0, "Heart"); check(absf(hp - x.hp - 500.0) < 0.1, "closed heart is just hide")
	check(not x.exposed("Heart"), "the ribs hold while one knee does"); hit(x, x.part("KneeL").hp / 2.0 + 1.0, "KneeL"); step(0.1); check(x.act == &"kneel" and x.broken == 2, "the other knee"); step(9.6)
	check(x.phase == 1 and x.exposed("Heart") and not x.exposed("KneeL"), "both knees gone: the ribs break open"); calm(x); x.act = &"walk"; hp = x.hp; hit(x, 1000.0, "Heart"); check(absf(hp - x.hp - 2500.0) < 0.1, "Heart takes x2.5")
	hit(x, x.part("Heart").hp / 2.5 + 1.0, "Heart"); check(x.act == &"kneel" and x.exposed("Heart") and x.phase == 1, "a stopped heart brings it to its knees, and beats again"); step(5.5)
	calm(x); x.act = &"walk"; h.clear(); var stood := x.global_position; x.part("Heart").hp = 1e9; hit(x, (x.hp - 0.495 * x.max_hp) / 0.5); step(1.5); check(x.phase == 1, "half its health changes nothing"); h.clear(); x._rage_t = 0.0; step(8.0, func() -> bool: return x.phase == 2); stood = x.global_position; step(1.8)
	check(x.phase == 2 and x.act == &"rage" and x.exposed("Eyes") and x.exposed("Crown") and not x.exposed("Heart"), "its clock has run out: enraged, Eyes and Crown"); check(h.tier_counts[1] > 40 and h.tier_counts[2] > 15, "its roar brings the bigger ones %s" % h.tier_counts)
	calm(x); check(x.global_position.distance_to(stood) < 0.1, "and nothing pushes it back"); x.act = &"walk"; hp = x.hp; hit(x, 1000.0, "Crown"); check(absf(hp - x.hp - 3000.0) < 0.1, "Crown takes x3")
	# Walls: wood dies at a touch, titan stalls it.
	for y: Building in b.buildings.values(): if not y.data.preplaced: b.ev_removed(y.uid, false)
	h.clear(); x.global_position = Vector3(0, 0, -60); x.rotation.y = PI; calm(x); x.act = &"walk"; x.broken = 0
	var wood := b.place_free("wood_wall", Vector3(0, 0, -46), 0, 3); step(8.0, func(): return wood.dead); check(wood.dead, "wood wall crushed on contact")
	calm(x); var titan := b.place_free("titan_wall", Vector3(0, 0, x.global_position.z + 12.0))
	step(12.0, func(): return titan.hp < titan.max_hp()); var z := x.global_position.z; calm(x)
	t = step(12.0, func(): return titan.dead); check(t > 1.5 and x.global_position.z - z < 2.5, "Titan wall holds it %.1f s" % t)
	calm(x); var tower := b.place_free("watchtower", x.global_position + Vector3(6, 0, 11)); x._swat_t = 0; step(3.0); check(tower.dead, "swats a turret")
	h.spawn(0, 40, 40); hit(x, 1e8)
	check(x.dead and log_ev.has("defeated") and GameState.phase == GameState.Phase.BOSS and Engine.time_scale < 0.5 and GameState.boss_time > 10.0, "falls in slow motion after %.0f s" % GameState.boss_time)
	t = step(8.0, func(): return GameState.phase == GameState.Phase.VICTORY); check(GameState.phase == GameState.Phase.VICTORY, "Victory %.1f s later" % t)
	check(h.alive_count == 0, "its army falls with it"); step(4.0); check(is_instance_valid(x) and x.is_inside_tree() and x._want_pos.get("Root", Vector3.ZERO).y > -0.5, "and it lies where it fell")
	check(log_ev == ["start", "breakKneeR", "breakKneeL", "phase2", "defeated"], str(log_ev))
	check(var_to_bytes(m.net_state()).size() > 0, "state serializes")

## Nothing planned for a while.
func calm(x: Colossus) -> void: x._spat = 99; x._rage_t = 1e9; x._swat_t = 999; x._slam_t = 999; x._shock_t = 999; x._smash_t = 999; x._hurl_t = 999; x._roar_t = 999; x._move_t = 999; x._heat = 0.0

class Dummy extends Node3D:
	var max_hp := 100.0; var hurt := 0.0; var peer := 77; var downed := false; var dead := false
	func take_damage(n: float, _k := &"", _from := Vector3.ZERO) -> void: hurt += n
func dummy(at: Vector3) -> Dummy: var p := Dummy.new(); add_child(p); p.global_position = TestMap.ground(at.x, at.z); Game.players[77] = p; return p

## Can somebody who walks, and needs 0.4 s to see it, get out of every blow of what has just begun? Spreads over a grid from blow
## to blow and says how much of it is left at the end.
func ways_out(x: BigEnemy, from: Vector3) -> int:
	var spots: Array[Vector2] = [Vector2(from.x, from.z)]; var t0 := 0.4; var blows := x._later.filter(func(o: Dictionary) -> bool: return o.marks.any(func(g: GroundWarn) -> bool: return g.to_leave()))
	blows.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return a.marks[0].fuse < c.marks[0].fuse)
	for o in blows:
		var t: float = o.marks[0].fuse; var far := 5.6 * (t - maxf(t0, o.marks[0].wait + 0.4)); var next: Array[Vector2] = []; t0 = t
		for i in range(-16, 17): for j in range(-16, 17):
			var q := Vector2(from.x + i, from.z + j)
			if q.distance_to(Vector2(x.global_position.x, x.global_position.z)) < x.radius or o.marks.any(func(g: GroundWarn) -> bool: return g.covers(q, 0.2)): continue
			if spots.any(func(s: Vector2) -> bool: return s.distance_to(q) <= far): next.append(q)
		spots = next
	return spots.size()

## Every attack is painted, hits whoever stands still, and leaves a way out on foot.
func _moves() -> void:
	var seen := {}
	for ph: int in [1, 2]:
		for a: StringName in Colossus.MOVES:
			if a in [&"pelt", &"crush"]: continue  # Painted one by one as they come: test_lava.
			world(); GameState.phase = GameState.Phase.BOSS; m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -100), Colossus.HP, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH; var x := m.colossus as Colossus; x.set_physics_process(false); calm(x); x._leap_t = 999.0
			if ph == 2: x.enter_phase(2); x._drop()
			x.act = &"walk"; x._queue.clear(); x._rings.clear(); var d := clampf(Colossus.MOVES[a].x + 9.0, 13.0, 60.0); var p := dummy(Vector3(1.5, 0, -100 + d)); h.clear()
			x.do_act(a, p.global_position, Colossus.LONG.get(a, 0.0) if ph == 2 else 0.0); var marks := 0; var gold := 0; var soonest := 99.0; var last := -9.0; var apart := 99.0
			for o in x._later:
				for g: GroundWarn in o.marks:
					marks += 1; soonest = minf(soonest, g.fuse)
					if not g.to_leave(): gold += 1; apart = minf(apart, absf(g.fuse - last)); last = g.fuse
			var out := ways_out(x, p.global_position); step(x.act_len + 2.2); seen[a] = true
			check(marks > 0 and soonest >= 1.5, "phase %d %s: %d marks, the first falls after %.1f s" % [ph, a, marks, soonest]); check(p.hurt > 30.0, "it hits whoever stands there (%.0f of 100)" % p.hurt)
			check(out > 0 and (gold < 2 or apart > 1.1), "there is a way out on foot (%d spots%s)" % [out, ", rings %.1f s apart" % apart if gold > 1 else ""]); Game.players.erase(77)
	check(seen.size() >= 5, "%d different attacks" % seen.size())
	# And those of the small ones.
	for q: Array in [["hulk", &"smash", 8.0, 0], ["hulk", &"bash", 4.0, 0], ["broodmother", &"spit", 24.0, 80000], ["broodmother", &"spray", 12.0, 0], ["dreadnought", &"swat", 7.0, 0], ["dreadnought", &"slam", 6.5, 0], ["dreadnought", &"smash", 12.0, 0], ["burrower", &"swat", 6.0, 0], ["burrower", &"bash", 4.0, 0], ["burrower", &"emerge", 1.0, 0], ["juggler", &"smash", 8.0, 0], ["poker", &"smash", 8.0, 0], ["poker", &"deal", 20.0, 80000]]:
		world(); var x := call_in(q[0], Vector3(0, 0, -100), maxi(5000, q[3])); x.set_physics_process(false); x.act = &"walk"; var p := dummy(Vector3(0, 0, -100 + q[2])); x.rotation.y = PI; x.do_act(q[1], p.global_position); var n: int = x._later.size(); var out := ways_out(x, p.global_position)
		var soonest: float = x._later[0].marks[0].fuse; step(4.0); check(n > 0 and p.hurt > 15.0 and out > 0 and soonest >= 1.0, "%s %s: painted %.1f s ahead, takes %.0f of 100, %d ways out" % [q[0], q[1], soonest, p.hurt, out]); Game.players.erase(77)

## Whoever is not ready meets it furious.
func _fury() -> void:
	world(); var x := call_in("hulk", Vector3(0, 0, -100)); x._alive = BigEnemy.FURY_AT - 1.0; var was := x.might; check(not x.furious, "calm at first"); step(8.0); check(x.furious and is_equal_approx(x.might, was * BigEnemy.FURY), "furious after %.0f s: hits x%.1f as hard" % [BigEnemy.FURY_AT, x.might / was])

## It wants the players. The Town Hall is only for when nobody stands.
func _hunt() -> void:
	world(); h.clear(); var hall := b.town_hall; GameState.phase = GameState.Phase.BOSS
	m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -100), Colossus.HP, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH; var x := m.colossus as Colossus; x._roar_t = 1e9; h.clear()
	# Its cone: narrow far out, wider on the way, all around in the Town Hall's own area. A relay changes nothing.
	var wide := func(z: float) -> float: x.global_position = Vector3(0, 0, z); return rad_to_deg(x.sight_half() * 2.0)
	var out: float = wide.call(-125.0); var mid: float = wide.call(-75.0); var home: float = wide.call(-20.0)
	check(out < 80.0 and mid > 150.0 and mid < 280.0 and is_equal_approx(home, 360.0), "its cone opens on the way: %.0f, %.0f, %.0f degrees" % [out, mid, home])
	b.place_free("relay", Vector3(12, 0, -62)); check(b.of_kind("relay").size() == 1, "a relay stands on the way")
	step(0.2); check(is_equal_approx(wide.call(-75.0), mid), "a relay does not open it")
	x.global_position = Vector3(0, 0, -100); x.rotation.y = PI
	var p := dummy(Vector3(40, 0, -108)); var hp := hall.hp
	check(not x.notices(Vector3(40, 0, -100)) and not x.notices(Vector3(0, 0, -130)) and not x.notices(Vector3(0, 0, -45)) and x.notices(Vector3(4, 0, -60)), "beside it, behind it and too far off are not noticed, in front is")
	x._smash_t = 99.0; x._hurl_t = 99.0; var d := x.hall_distance()
	step(8.0, func(): h.clear(); return false); check(x.seen() == null and x.hall_distance() < d - 4.0 and p.hurt <= 0.0, "unnoticed: it walks on, %.0f m to %.0f m, and lets them be" % [d, x.hall_distance()]); check(hall.hp >= hp, "and does nothing to the hall")
	p.global_position = x.global_position + x.forward() * 38.0; d = x._far(p.global_position); check(x.seen() == p, "stepping before it: noticed"); Game.players[1] = p; step(0.1); var full := x.hp; hit(x, 1000.0); check(x.hp < full, "from in there shots hurt it (%.0f)" % (full - x.hp)); p.global_position = x.global_position - x.forward() * 30.0; full = x.hp; step(0.5); hit(x, 1000.0); check(x.hp < full, "just stepped out: still"); step(2.5); p.global_position = x.global_position - x.forward() * 30.0; full = x.hp; hit(x, 1000.0); check(is_equal_approx(full - x.hp, 1.0) and x.took == 1.0, "from behind they do 1 damage"); h.damage(x.horde_id, 1000.0); check(x.hp < full, "towers scratch it from anywhere"); Game.players.erase(1); p.global_position = x.global_position + x.forward() * 38.0; d = x._far(p.global_position)
	x._spat = 99; step(22.0, func(): h.clear(); return false); check(x._far(p.global_position) < d - 10.0, "it walks at the player, %.0f m to %.0f m" % [d, x._far(p.global_position)]); check(p.hurt > 30.0, "and hits them (%.0f)" % p.hurt); check(hall.hp >= hp, "not the hall")
	# At the hall with everybody out of its sight: it leaves the hall alone and goes looking for them.
	x.global_position = Vector3(0, 0, -14); x._queue.clear(); x.act = &"walk"; p.global_position = TestMap.ground(0, -75); d = x._far(p.global_position)
	step(20.0, func(): h.clear(); return false); check(x._far(p.global_position) < d - 6.0 and hall.hp >= hp, "nobody near the hall: it comes looking, %.0f m to %.0f m" % [d, x._far(p.global_position)])
	# Behind the Town Hall: it goes around, and nothing it does there costs the hall anything.
	x._rage_t = 1e9; x.global_position = Vector3(0, 0, -30); p.global_position = TestMap.ground(0, 26); var near := 99.0; var seen := 99.0
	for k in 1300:
		step(DT); h.clear(); near = minf(near, x.hall_distance()); seen = minf(seen, x._far(p.global_position))
		if x.act == &"walk": x._move_t = 9.0; x._smash_t = 9.0; x._swat_t = 9.0
	check(near > 9.0 and seen < 40.0, "around the Town Hall, never through it (%.0f m from it, %.0f m from the player)" % [near, seen]); check(hall.hp >= hp, "which stays whole while somebody stands, but for what his beans bite (%.0f of %.0f)" % [hall.hp, hp])
	# Down: now it is the hall's turn.
	x.global_position = Vector3(0, 0, -90); p.downed = true; x._queue.clear(); x.act = &"walk"; d = x.hall_distance(); var threw := false
	for k in 1500: step(DT); threw = threw or (x.act == &"hurl" and x.act_to.length() < 3.0)
	check(threw and hall.hp < hp, "nobody stands: it throws at the hall (%.0f%% left)" % (hall.ratio() * 100.0)); check(x.hall_distance() < d - 5.0, "and walks there, %.0f m to %.0f m" % [d, x.hall_distance()])
	p.downed = false; step(4.0, func(): h.clear(); return false); hp = hall.hp; step(12.0, func(): h.clear(); return false); check(hall.hp >= hp, "back on their feet, they are what it wants again"); Game.players.erase(77)

## None of them but The Colossus ever walks as fast as a Shambler, shot at or not. It is faster than you walk and slower than you run.
func _pace() -> void:
	for kind: String in BossManager.KINDS + ["colossus"]:
		world(); b.town_hall.hp = 1e9; h.clear(); GameState.kills = 5000; var x: BigEnemy
		if kind == "colossus": GameState.phase = GameState.Phase.BOSS; m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -120), Colossus.HP, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH; x = m.colossus; x.enter_phase(2)
		else: x = call_in(kind, Vector3(0, 0, -120)); x._angry_t = 0.01
		var top := 0.0; var way := 0.0
		for k in 600:
			h.haste = BossManager.MOST_HASTE; Game.siren._hurry = 3.8; var at := x.global_position; step(DT); var v := Vector2(x.global_position.x - at.x, x.global_position.z - at.z).length() / DT
			if x.act == &"walk": top = maxf(top, v); way += v * DT
		check(top > (4.5 if kind == "colossus" else 0.5) and top <= (6.7 if kind == "colossus" else 3.6) and way > 10.0, "%s: %.2f m/s at most, %.0f m in 20 s" % [kind, top, way])

## It puts out the Dawn Engine, and leaves it alone once it burns again.
func _sun() -> void:
	world(); var d := DawnEngine.new(); add_child(d); d.set_physics_process(false); GameState.kills = GameState.GOAL; h.clear()
	var e := b.place_free("dawn_engine", Vector3(0, 0, -60), 0, 5); step(0.2); check(d.running() and e.level == 5, "a burning engine")
	GameState.phase = GameState.Phase.BOSS; m.ev_spawn("colossus", 9, 0, Vector3(0, 0, -100), Colossus.HP, 1.0, 0.0, PI); m.finale = BossManager.Finale.MARCH; var x := m.colossus as Colossus; x.act = &"walk"; step(0.1)
	for k in 8: if not d.dim: x.wreck(e, 1.0, true)
	step(0.2); check(d.dim, "its fists put it out")
	step(0.1); check(x.sun() == null and m.sun_spared(), "then it is left alone"); d._mend = 1.0; d._repair(1.0); check(not d.dim and m.sun_spared() and x.sun() == null, "relit, the sun has %.0f s of peace" % m._spared)
	var hp := e.hp; x.wreck(e, 1e4, true); check(e.hp == hp, "not even a stray fist"); step(BossManager.SUN_REST + 1.0); check(not m.sun_spared(), "after that it is fair game")

## Its health follows the roster.
func _crew() -> void:
	world(); GameState.kills = 200000; m.spawn_miniboss("dreadnought", Vector3(0, 0, -90)); var x := m.active[0]; var top := x.max_hp; x.hp = top * 0.5
	m.set_player_count(3); check(is_equal_approx(x.max_hp, top * DB.coop_boss_hp[2]) and is_equal_approx(x.hp / x.max_hp, 0.5), "two friends join: %.0f to %.0f HP, still half" % [top, x.max_hp])
	m.set_player_count(1); check(is_equal_approx(x.max_hp, top) and is_equal_approx(x.part("KneeL").hp, top * 0.13), "and leave again")

func _defeat() -> void:
	world(); h.clear(); GameState.kills = GameState.GOAL - 1; GameState._next_ms = 99; GameState.add_kills(1)
	var t := step(500.0, func(): h.clear(); return GameState.phase == GameState.Phase.DEFEAT)
	check(GameState.phase == GameState.Phase.DEFEAT and t > 100.0 and t < 420.0, "undefended hall falls after %.0f s" % t)
	step(1.0); check(m.colossus.act == &"gloat", "and it gloats")

func _short() -> void:
	world(); GameState.goal = 50000; GameState._next_ms = 0; GameState.kills = GameState.boss_at(0) - 1; GameState.add_kills(1); step(4.0)
	check(m.active.size() == 1 and m.active[0].max_hp < 75000.0 and m.active[0].might < 1.5, "50K run: one Hulk at %d kills with %.0f HP, x%.2f" % [GameState.kills, m.active[0].max_hp, m.active[0].might])
	GameState.add_kills(50000); step(8.0); check(is_equal_approx(m.colossus.max_hp, Colossus.health()) and m.colossus.max_hp < Colossus.HP * 0.3 and m.colossus.might < 0.75, "50K run: Colossus has %.0f HP, x%.2f damage" % [m.colossus.max_hp, m.colossus.might])
	# Late joiner gets the same picture.
	for k: String in ["KneeL", "KneeR"]: m.colossus.break_part(k)
	m.colossus.bare_heart(); var half = bytes_to_var(var_to_bytes(m.net_state())); m.net_apply(half); check(m.colossus.exposed("Heart") and not m.colossus.exposed("KneeL") and m.colossus.phase == 1, "a late joiner sees the heart")
	m.ev_phase(m.colossus.uid, 2); GameState.after = 77; var st = bytes_to_var(var_to_bytes(m.net_state())); GameState.after = 0; m.net_apply(st)
	check(m.colossus.phase == 2 and m.colossus.exposed("Crown") and not m.colossus.exposed("Heart") and h.big(m.colossus.horde_id) == m.colossus and GameState.after == 77, "snapshot rebuilds the fight")
