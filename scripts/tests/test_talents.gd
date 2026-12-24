extends PlayKit
## Seeds and talents: what a run pays, what may be planted, what every talent does, saves, and the horde that toughens.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_talents.tscn -- --test --talents --grit [--map=ring] [--only=...]
func start(goal := 1_000_000, sd := 77) -> void:
	RunFlow.start(sd, goal, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; await steps(6)
func garden(n: int, planted := {}) -> void: Platform.local.garden = {"seeds": n, "planted": planted, "given": {}}

func play() -> void:
	RunSave.erase(); Talents.load_data()
	if want("tree"): _tree()
	if want("each"): await _each()
	if want("start"): await _start()
	if want("help"): await _help()
	if want("night"): await _night()
	if want("pay"): await _pay()
	if want("save"): await _save()
	if want("grit"): await _grit()
	if want("veteran"): await _veteran()
	if want("page"): await _page()
	garden(0)

func _tree() -> void:
	check(Talents.all.size() == 32, "32 talents"); var known := {"xp": true, "xp_village": true, "xp_bounty": true, "xp_boss": true, "levels": true}; Boons.load_data()
	for d in Boons.all: for kind: String in ["mul", "add"]: for k: String in d.get(kind, {}): known[k] = true
	for s: Dictionary in Talents.stalks:
		var cost := 0
		for t in Talents.all: if t.stalk == s.id: cost += int(t.price) * int(t.ranks)
		check(cost == 200, "%s costs %d seeds" % [s.name, cost])
	for t in Talents.all: for kind: String in ["mul", "add"]: for k: String in t.get(kind, {}): check(known.has(k), "%s: %s is real" % [t.id, k])
	garden(0); check(not Talents.plant("drill"), "no seeds, no talents (%s)" % Talents.why_not("drill"))
	garden(12); check(Talents.plant("drill") and Talents.plant("drill") and Talents.left() == 4, "two ranks for 8 seeds"); check(not Talents.plant("tax_day"), "the second row is shut: %s" % Talents.why_not("tax_day"))
	Talents.dig_up(); check(Talents.left() == 12 and Talents.rank("drill") == 0, "dug up, all seeds back")
	# Greedy: everything that can grow grows, until nothing can.
	garden(5000); var n := 0; var grew := true
	while grew:
		grew = false
		for t in Talents.all: if Talents.plant(t.id): grew = true; n += 1
	check(Talents.planted() <= Talents.CAP and Talents.planted() > Talents.CAP - 10, "never more than %d in the ground: %d" % [Talents.CAP, Talents.planted()]); note("%d ranks" % n)
	for s: String in ["gunner", "builder", "commander", "veteran"]:
		garden(200); grew = true
		while grew:
			grew = false
			for t in Talents.all: if t.stalk == s and Talents.plant(t.id): grew = true
		check(Talents.planted(s) == 200, "200 seeds grow the whole %s" % s)
	check(Talents.clean({"drill": 99, "steady_hands": 3, "nonsense": 1, "tax_day": "x", 5: 2}) == {"drill": 5}, "a set from elsewhere is cleaned")
	check(Talents.worth(50000, 3, true, 50000) == 29 and Talents.worth(1000000, 6, true, 1000000) in range(80, 90) and Talents.worth(3000, 0, false, 50000) == 2, "pay: %d, %d, %d" % [Talents.worth(50000, 3, true, 50000), Talents.worth(1000000, 6, true, 1000000), Talents.worth(3000, 0, false, 50000)])

func _each() -> void:
	garden(300); await start(); check(Boons._mul.is_empty() and not Talents.used(), "nothing planted, nothing changed")
	for t in Talents.all:
		if not (t.has("mul") or t.has("add")): continue
		garden(300, {t.id: int(t.ranks)}); await start()
		for k: String in t.get("mul", {}): check(is_equal_approx(Boons.mult(k), 1.0 + float(t.mul[k]) * int(t.ranks)), "%s: %s x%.2f" % [t.name, k, Boons.mult(k)])
		for k: String in t.get("add", {}): check(is_equal_approx(Boons.plus(k), float(t.add[k]) * int(t.ranks)), "%s: %s +%.1f" % [t.name, k, Boons.plus(k)])
	garden(300, {"tax_day": 5, "steady_hands": 5}); Talents.want(false); await start(); check(Boons._mul.is_empty() and not Talents.used(), "switched off, nothing works"); Talents.want(true)

func _start() -> void:
	garden(300, {"head_start": 1}); await start(); var t := b.of_kind("turret"); check(t.size() == 1 and t[0].data.id == "watchtower" and t[0].level == 1, "Head Start: a Watchtower stands")
	check(b.inside(t[0].position) if b.has_method("inside") else b.border_distance(t[0].position) < 0.0, "in the base"); check(b.sell_value(t[0]).get("usd", 0) == 0, "worth nothing when sold")
	var near := INF
	for x: Building in b.buildings.values(): if x != t[0]: near = minf(near, x.edge_distance(t[0].position))
	check(near > 1.0, "in nobody's way (%.1f m)" % near)
	garden(300, {"head_start": 1, "old_friend": 1}); await start(); check(b.of_kind("turret")[0].level == 3, "Old Friend: at level 3")

func _help() -> void:
	garden(300, {"second_helping": 1}); await start(); await secs(1.0)
	p.take_damage(9999.0, &"hit"); check(p.downed, "no boss, no help"); p.revive(); await secs(0.5)
	GameState._gated = true; GameState.kills = GameState.boss_at(0); Game.bosses.spawn_miniboss("hulk"); await until(func() -> bool: return not get_tree().paused and BossIntro.now == null, 12.0); await secs(3.0)
	p._safe_t = 0.0; p.hp = p.max_hp; p.take_damage(9999.0, &"hit"); check(not p.downed and absf(p.hp / p.max_hp - 0.5) < 0.1, "a boss is here: back on your feet with %d" % p.hp)
	p._safe_t = 0.0; p.take_damage(9999.0, &"hit"); check(p.downed, "but only once in a fight")

func _night() -> void:
	garden(300, {"night_shift": 1}); await start(); var w := b.place_free("wood_wall", b.snap(ground(0, -14), "wood_wall", 0)); w.hp = w.max_hp() * 0.5; w.last_hurt = -99.0; var was := w.hp; await secs(10.0)
	check(w.hp > was + w.max_hp() * 0.03, "Night Shift mends: %d to %d of %d" % [was, w.hp, w.max_hp()]); Game.bosses.spawn_miniboss("hulk"); await steps(4); was = w.hp; await until(func() -> bool: return BossIntro.now == null, 12.0); await secs(3.0); check(w.hp <= was + 0.1, "not while a boss is here")

func _pay() -> void:
	garden(0); await start(50_000); GameState.kills = 20000; GameState._next_ms = 1; await steps(2); GameState.set_phase(GameState.Phase.DEFEAT); var due := Talents.worth(20000, 1, false, 50000)
	check(Talents.seeds() == due and Talents.gained == due, "a lost run pays %d" % Talents.seeds())
	await start(50_000); check(Talents.seeds() == due, "starting over pays nothing twice"); GameState.kills = 8000; RunFlow.leave(); await secs(1.0); check(Talents.seeds() == due + Talents.worth(8000, 0, false, 50000), "leaving pays what there was")
	await start(50_000); GameState.kills = 50000; GameState._next_ms = 3; var had := Talents.seeds(); GameState.set_phase(GameState.Phase.VICTORY); check(Talents.seeds() - had == 29, "a win pays %d" % (Talents.seeds() - had))

func _save() -> void:
	Game.args["save"] = "1"; garden(300, {"tax_day": 2, "head_start": 1}); await start(); GameState.kills = 4000; var id := Talents.rid; RunSave.save_now(); RunSave._join(); RunFlow.leave(); await secs(1.0); var had := Talents.seeds()
	garden(had, {}); Platform.local.garden.given = {id: Talents.worth(4000, 0, false, 1_000_000)}
	RunFlow.resume(); await steps(8); grab(); Game.hud.close_all(); check(Talents.rid == id and Talents.has("tax_day") and is_equal_approx(Boons.mult(&"coins"), 1.03), "a loaded run keeps the talents it began with"); check(b.of_kind("turret").size() == 1, "and one Watchtower, not two (%d)" % b.of_kind("turret").size())
	GameState.set_phase(GameState.Phase.DEFEAT); check(Talents.seeds() == had, "and is not paid for the same kills again")
	RunSave.erase(); Game.args.erase("save")

func _grit() -> void:
	garden(0); await start(300_000); check(GameState.grit() == 1.0, "nobody has fallen yet"); var i := h.spawn(0, 0, -60); var hp := h.hp[i]
	GameState._next_ms = 3; var j := h.spawn(0, 2, -60); check(is_equal_approx(h.hp[j] / hp, 1.18) and is_equal_approx(Boons.full(h, j), h.hp[j]), "three mini-bosses later: %d%% health" % roundi(h.hp[j] / hp * 100.0)); check(is_equal_approx(h.loud_fists(), 1.36 * HordeManager.loud_at(Game.siren.level, HordeManager.LOUD_FIST)) or not Terrain.canyon(), "and harder fists")
	# Every kind gets used to you by itself.
	h.met[0] = 30_000; var tired := h.learned(0); check(tired > 1.8 and h.learned(1) == 1.0, "30,000 Shamblers later the next is x%.1f, a Runner is not" % tired)
	j = h.spawn(0, 2, -60); check(is_equal_approx(h.hp[j] / hp, 1.18 * tired) and is_equal_approx(Boons.full(h, j), h.hp[j]), "and is born with it")
	h.met[0] = 300_000; check(h.learned(0) > 10.0, "nobody wins on Shamblers alone: x%.1f" % h.learned(0)); h.met[0] = 90_000; h.met[1] = 80_000; h.met[2] = 60_000; h.met[3] = 40_000; h.met[4] = 30_000
	check(range(5).all(func(t: int) -> bool: return h.learned(t) < 6.0), "a bit of everything stays fair: %s" % [range(5).map(func(t: int) -> float: return snappedf(h.learned(t), 0.1))])
	var m0 := h.met[1]; h.damage(h.spawn(1, 4, -60), 1e9, 0, HordeManager.Src.CHEAT); check(h.met[1] == m0 + 1, "every death teaches them")
	await start(50_000); GameState._next_ms = 3; h.met[0] = 40_000; Game.siren.level = 6; check(GameState.grit() == 1.0 and h.learned(0) == 1.0 and h.loud_hp() == 1.0, "nothing makes them tougher in the easy game")

const WHOLE := {"quick_learner": 5, "longer_road": 3, "tower_tales": 3, "hot_streak": 4, "higher_road": 3, "boss_stories": 3, "highest_road": 3, "full_hundred": 1}
## Up to level 100: more steps on the same road, the cards spread over all of them, and more experience for everything.
func _veteran() -> void:
	Boons.always = true; garden(0); await start(); var o := Game.boons; o.next = Boons.CARDS_AT.size(); var end := Boons.need(30); var plain_at := range(Boons.CARDS_AT.size()).map(func(n: int) -> int: return Boons.at(n))
	check(Boons.top() == 30, "30 without talents"); var one := func(src: int) -> float: h.clear(); await steps(2); var was := GameState.xp; h.damage(h.spawn(0, 30.0, -30.0), 1e9, 0, src, 1 if src == HordeManager.Src.PLAYER else 0); await steps(1); return GameState.xp - was
	Game.siren.ev_volume(0); o.streaks.clear(); var hand: float = await one.call(HordeManager.Src.PLAYER); var tower: float = await one.call(HordeManager.Src.TURRET); var x0 := GameState.xp; o.boss_down(); var boss := GameState.xp - x0
	garden(400, WHOLE); await start(); o = Game.boons; o.next = Boons.CARDS_AT.size(); check(Talents.planted("veteran") == 200 and Boons.top() == 100, "the whole stalk: up to level %d" % Boons.top())
	check(Boons.need(100) == end and range(1, 100).all(func(l: int) -> bool: return Boons.need(l + 1) > Boons.need(l) and Boons.level_of(Boons.need(l)) == l and Boons.level_of(Boons.need(l + 1) - 1) == l), "level 100 takes what 30 did (%d), and every level more than the last" % end)
	var cards := range(Boons.CARDS_AT.size()).map(func(n: int) -> int: return Boons.card_level(n)); var late := range(cards.size()).map(func(n: int) -> float: return Boons.at(n) / maxf(1.0, plain_at[n]))
	check(cards[-1] == 100 and late.all(func(k: float) -> bool: return k > 0.99 and k < 1.3), "cards at levels %s, about when they always came" % [cards])
	Game.siren.ev_volume(0); o.streaks.clear(); check(is_equal_approx(await one.call(HordeManager.Src.PLAYER) / hand, 1.25), "25% more by hand"); check(is_equal_approx(await one.call(HordeManager.Src.TURRET) / tower, 1.25 * 1.3), "and more again from towers"); x0 = GameState.xp; o.boss_down(); check(is_equal_approx((GameState.xp - x0) / boss, 1.25 * 1.45), "a boss gives x%.2f" % ((GameState.xp - x0) / boss)); check(is_equal_approx(Boons.bounty_worth(400), 3.8), "the longest bounty x%.1f" % Boons.bounty_worth(400))
	GameState.xp = end; await steps(3); check(o.level == 100 and is_equal_approx(p.weapons.damage_mult(), 3.56) and is_equal_approx(Boons.vigor(), 3.56), "level 100 hits x%.2f, %d health" % [p.weapons.damage_mult(), p.max_hp])
	# A friend who brings less changes nothing, one who brings more lifts everybody.
	garden(400, {"quick_learner": 2, "longer_road": 1}); await start(); o = Game.boons; check(Boons.top() == 35, "a small stalk: %d" % Boons.top()); check(not Talents.lend({"quick_learner": 1, "drill": 5}) and not Talents.has("drill"), "a friend's drill stays home")
	check(Talents.lend({"longer_road": 3, "quick_learner": 1}) and Boons.top() == 45 and is_equal_approx(Boons.mult(&"xp"), 1.10), "the best of each: level %d, x%.2f" % [Boons.top(), Boons.mult(&"xp")]); Boons.always = false
	# The boards: every win counts, one without talents on both.
	check(Records.current().talents == true, "the record knows of talents"); garden(0); await start(); check(Records.current().talents == false, "and of none")

func _page() -> void:
	RunFlow.leave(); await secs(1.0); garden(29); var m: MainMenu = get_tree().current_scene.menu; m.go("talents"); await secs(0.6)
	var page: TalentPage = m._page.get_children().filter(func(c: Node) -> bool: return c is TalentPage)[0]; check(page.pods.size() == 32, "32 pods")
	page.pods[0].pressed.emit(); check(Talents.rank("steady_hands") == 1 and Talents.left() == 25, "a click plants"); page.dig_b.pressed.emit(); check(Talents.planted() == 4, "digging up asks first"); page.dig_b.pressed.emit(); check(Talents.planted() == 0, "then digs")
	var clash := 0
	for x in page.pods: for y in page.pods: if x != y and Rect2(x.position, x.size).grow(2).intersects(Rect2(y.position, y.size)): clash += 1
	check(clash == 0, "no pod on top of another")
