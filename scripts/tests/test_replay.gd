extends PlayKit
## What makes one run differ from the next: beans, the cards that change how you play, the Siren's pace, the challenge of the week.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_replay.tscn -- --test --twist [--map=ring] [--only=pace,beans,cards,weekly]
func start(id := "plain", sd := 0, goal := 1_000_000) -> void:
	Game.args["bean"] = id; RunFlow.start(sd, goal, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; await steps(6); rich()
func wear(cards: Array) -> void: var t: Array[String] = []; t.assign(cards); Game.boons.taken = t; Game.boons.grades.clear(); Game.boons._plain(); Game.boons._sum()
func near(n: int, r: float, tier := 0) -> Array:
	h.clear(); var ids := []; var c := p.global_position
	for k in n: ids.append(h.spawn(tier, c.x + sin(k * TAU / n) * r, c.z + cos(k * TAU / n) * r))
	await steps(4); return ids
func alive(ids: Array) -> int: return ids.filter(func(i: int) -> bool: return h.live[i] == 1).size()

func play() -> void:
	RunSave.erase()
	if want("pace"): await _pace()
	if want("beans"): await _beans()
	if want("cards"): await _cards()
	if want("weekly"): await _weekly()
	Game.args.erase("bean")

func _pace() -> void:
	await start(); var s := Game.siren; var told := []
	for v: int in [0, 30, 100, 300, 900]:
		s.level = 6; s.ev_volume(v); h.clear(); var i := h.spawn(0, 0, -60); told.append(snappedf(h.drive[i], 0.01))
	check(told[0] == 1.0 and told[1] == 1.0 and told[2] == 1.0 and told[3] > told[2] + 0.5 and told[4] > told[3] + 0.3 and told[4] == 2.0 and told[4] <= BossManager.MOST_HASTE, "0, 30, 100, 300 and 900 on the dial: they run x%s" % [told])
	# Whoever was called loud stays fast, whatever the dial says later. The next ones follow the dial.
	Game.director.process_mode = PROCESS_MODE_DISABLED
	var way := {}
	for loud: bool in [true, false]:
		h.clear(); p.teleport(ground(0, -40)); s.ev_volume(300 if loud else 30); await steps(2); var ids := []
		for k in 8: ids.append(h.spawn(0, -14.0 + k * 4.0, -78.0)); h.rise[ids[k]] = 0.0; h.stun_t[ids[k]] = 0.0; h.spd[ids[k]] = 3.0
		var was: float = h.drive[ids[0]]; s.ev_volume(30); await secs(1.0); check(ids.all(func(i: int) -> bool: return h.drive[i] == was), "turned down: the ones from %d%% keep x%.2f" % [300 if loud else 30, was])
		var from := ids.map(func(i: int) -> Vector3: return h.pos_of(i)); await secs(2.0); var d := 0.0; var n := 0
		for k in 8: if h.live[ids[k]] == 1: d += h.pos_of(ids[k]).distance_to(from[k]); n += 1
		way[loud] = d / maxi(n, 1)
		if loud: s.ev_volume(0); await secs(6.0); check(ids.all(func(i: int) -> bool: return h.live[i] == 0 or h.drive[i] == was), "and with the Siren off"); s.ev_volume(30)
	check(way[true] > way[false] * 1.5, "side by side at 30%%: the loud ones made %.1f m, the quiet ones %.1f m" % [way[true], way[false]])
	Game.director.process_mode = PROCESS_MODE_INHERIT

func _beans() -> void:
	Beans.load_data(); check(Beans.all.size() == 6 and Beans.all.all(func(b_: Dictionary) -> bool: return b_.good != "" and b_.bad != "" and b_.mul.keys().all(func(k: String) -> bool: return k in ["gun_damage", "gun_rate", "player_hp", "walk"])), "six beans, each says what it can and cannot do")
	await start(); var hit := p.weapons.damage_mult(); var hp := p.max_hp; var rate := p.weapons.fire_rate(DB.weapon("pistol")); var walk := p.move_mult(); var price := int(b.price("barracks").usd)
	check(Beans.now == "plain" and Beans.why_not(1, DB.building("watchtower")) == "", "the plain one may do everything")
	await start("lone"); check(is_equal_approx(p.weapons.damage_mult() / hit, 1.8) and is_equal_approx(p.max_hp / hp, 1.3), "Lone Gun: x%.2f damage, %d health" % [p.weapons.damage_mult() / hit, p.max_hp])
	var n := b.of_kind("turret").size(); cmd(&"build", &"cmd_place", ["watchtower", b.town_hall.position + Vector3(14, 0, 6), 0]); await steps(3); check(b.of_kind("turret").size() == n and Beans.why_not(1, DB.building("wood_wall")) == "", "builds no turret (%s), but walls" % b.why_not("watchtower", b.town_hall.position + Vector3(14, 0, 6), 0))
	check(Journey.met(["guns", 4]) and Journey.met(["mark", 3]) == false, "the checklist asks it for no turrets")
	await start("foreman"); p.bot_fire(true); var ammo := int(p.weapons.ammo.pistol); await secs(1.0); p.bot_fire(false); check(int(p.weapons.ammo.pistol) == ammo and p.weapons._since > 0.9, "Foreman: the gun stays silent")
	check(is_equal_approx(Boons.turret_rate(p.global_position) / Boons.turret_rate(p.global_position + Vector3(40, 0, 0)), 2.0), "turrets beside it fire twice as fast"); check(Journey.met(["gun", 1]), "nobody asks it to buy a gun")
	await start("boomer"); Game.siren.ev_volume(0); var ids: Array = await near(30, 6.0); var me := Net.my_id()
	for k in 3: h.last_hit[ids[k * 10]] = me; h.damage(ids[k * 10], 1e9, 0, HordeManager.Src.PLAYER, me)
	await steps(6); check(alive(ids) < 27, "Boom Bean: three kills took %d" % (30 - alive(ids)))
	await start("sergeant"); check(int(b.price("barracks").usd) < price * 0.65, "Sergeant: barracks for %d instead of %d" % [b.price("barracks").usd, price]); var so := Soldier.new(); so.shot = 10.0; so.pos = p.global_position; var by := so.punch(); so.pos += Vector3(60, 0, 0); check(by == 20.0 and so.punch() == 10.0, "soldiers beside it hit twice as hard"); so.free()
	await start("coffee"); check(is_equal_approx(p.weapons.fire_rate(DB.weapon("pistol")) / rate, 1.3) and p.move_mult() / walk > 1.2, "Coffee Bean: faster hands and feet"); p.hp = 40.0; p._regen_wait = 0.0; await secs(3.0); check(p.hp == 40.0, "nothing heals by itself"); p.weapons._feedback(3, false, false); check(p.hp == 46.0, "kills do: %.0f" % p.hp)
	check(Beans.of(1) == "coffee" and Records.current().bean == "coffee" and RunSave.summary().talents.bean == "coffee", "records and saves know the bean")

func _cards() -> void:
	await start(); var w := p.weapons; var s := Game.siren; s.ev_volume(0); await secs(1.0); wear([]); var hit := w.damage_mult(); var rate := w.fire_rate(DB.weapon("pistol"))
	s._hurry = SirenController.HURRY[-1].y; wear(["loud_and_proud", "night_club"]); check(is_equal_approx(w.damage_mult() / hit, 1.6), "Loud and Proud at full blast x%.2f" % (w.damage_mult() / hit)); check(is_equal_approx(Boons.turret_rate(p.global_position), 1.45), "Night Club x%.2f" % Boons.turret_rate(p.global_position))
	s._hurry = 1.0; check(is_equal_approx(w.damage_mult(), hit), "nothing while it is quiet")
	wear(["rooted"]); w._stand = 2.0; check(is_equal_approx(w.fire_rate(DB.weapon("pistol")) / rate, 1.4), "Rooted"); w._stand = 0.0; check(is_equal_approx(w.fire_rate(DB.weapon("pistol")), rate), "not on the move")
	var foe := h.spawn(4, p.global_position.x, p.global_position.z - 6.0); await steps(2); var g := DB.weapon("carbine"); w._fresh = false; w._last = false; wear([]); var plain := w._dmg(g, foe, false)
	wear(["opening_line", "last_word"]); check(is_equal_approx(w._dmg(g, foe, false), plain), "neither in the middle of a magazine"); w._fresh = true; check(is_equal_approx(w._dmg(g, foe, false) / plain, 4.0), "Opening Line"); w._fresh = false; w._last = true; check(is_equal_approx(w._dmg(g, foe, false) / plain, 1.8), "The Last Word"); w._last = false
	wear(["heavy_landing", "blowback"]); var ids: Array = await near(12, 3.0); cmd(&"boons", &"cmd_thump", ["stomp"]); await steps(1); check(ids.filter(func(i: int) -> bool: return h.stun_t[i] > 0.5).size() >= 10, "Heavy Landing stuns")
	ids = await near(12, 4.0); cmd(&"boons", &"cmd_thump", ["reload_blast"]); await steps(20); var c := p.global_position; check(ids.filter(func(i: int) -> bool: return Vector2(h.px[i] - c.x, h.pz[i] - c.z).length() > 5.0).size() >= 8, "Blowback clears a ring")
	p.teleport(c); await steps(10); p.velocity.y = 9.0; Game.boons._thumped.clear(); await secs(2.0); check(not Game.boons._thumped.is_empty(), "landing asks for it by itself")
	wear(["last_bang"]); cmd(&"build", &"cmd_place", ["wood_wall", b.town_hall.position + Vector3(12, 0, 8), 0]); await steps(3); var wall: Building = b.of_kind("wall")[-1]; h.clear(); ids = []
	for k in 8: ids.append(h.spawn(1, wall.position.x + sin(k * TAU / 8) * 4.0, wall.position.z + cos(k * TAU / 8) * 4.0))
	await steps(3); var was := ids.map(func(i: int) -> float: return h.hp[i]); b.damage(wall.uid, 1e9); await steps(8); check(range(8).filter(func(k: int) -> bool: return h.live[ids[k]] == 0 or h.hp[ids[k]] < was[k] * 0.7).size() >= 6, "Going Out With a Bang")
	wear(["hot_hands"]); Game.boons.streaks[1] = [60, 1.5]; check(is_equal_approx(Game.boons.streak_pay(HordeManager.Src.PLAYER, 1), 1.5) and Game.boons.streak_pay(HordeManager.Src.HAZARD, 1) == 1.0, "Hot Hands"); Game.boons.streaks.clear()
	wear(["seconds_please"]); p.hp = 50.0; w._feedback(2, false, false); check(p.hp >= 54.0 and p.hp < 55.0, "Seconds, Please: %.1f" % p.hp); wear([])
	check(Boons.all.filter(func(d: Dictionary) -> bool: return d.get("old", false)).size() >= 10 and range(200).all(func(k: int) -> bool: return Boons.deal(k + 1)[0].all(func(hand: Array) -> bool: return hand.all(func(id: String) -> bool: return not Boons.by_id[id].get("old", false)))), "the plain cards are not dealt any more")

func _weekly() -> void:
	var sd := Weekly.seed_of(); check(Weekly.week_of(sd) == Weekly.week() and Weekly.week_of(12345) == -1 and Weekly.days_left() in range(1, 8), "week %d, %d days left" % [Weekly.week(), Weekly.days_left()])
	var seen := {}; var ok := true
	for k in 60: var t := SeedTwist.of(Weekly.seed_of(k)); seen[Weekly.bean(Weekly.seed_of(k))] = true; ok = ok and t.good.size() == 2 and t.bad.size() == 2 and t.good[0] != t.good[1] and Weekly.bean(Weekly.seed_of(k)) != "plain"
	check(ok and seen.size() == Beans.all.size() - 1, "sixty weeks: two good and two bad rules each, %d beans" % seen.size())
	var r := SeedTwist.rules(7); check(r.good.size() == 1 and r.bad.size() == 1 and SeedTwist.rules(0).is_empty(), "a typed world says: %s / %s / %s" % [r.good, r.bad, r.more])
	Weekly.start(); await steps(8); grab(); check(Weekly.on() and Beans.now == Weekly.bean(sd) and GameState.goal == Weekly.GOAL and GameState.map == Weekly.map(), "the challenge starts as the %s on %s" % [Beans.now, GameState.map])
	var old: Dictionary = Records.weeks().duplicate(); var run := Records.current(); run.score = 1234; Records.submit(run); check(Weekly.best() >= 1234 and Records.mark(run).contains("weekly"), "and has a record of its own (%s)" % Records.mark(run)); Records._d.weeks = old
