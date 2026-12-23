extends PlayKit
## What a typed seed does, and that 0 does nothing.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_twist.tscn -- --test --twist [--map=ring] [--only=deal,run,save]

func start(seed_value: int, goal := 1_000_000) -> void:
	RunFlow.start(seed_value, goal, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; await steps(6)

func play() -> void:
	RunSave.erase()
	if want("deal"): _deal()
	if want("run"): await _run()
	if want("save"): await _save()

func _deal() -> void:
	Boons.load_data()
	var seen := {}; var whole := {}; var same := true; var fair := true; var clash := 0
	for n in range(1, 2001):
		var t := SeedTwist.of(n); same = same and t == SeedTwist.of(n); whole[str(t)] = true
		for k: String in ["kind", "mean", "build", "favour", "look"]: seen.get_or_add(k, {})[t[k]] = int(seen.get(k, {}).get(t[k], 0)) + 1
		for g: String in t.guns: seen.get_or_add("guns", {})[g] = int(seen.get("guns", {}).get(g, 0)) + 1
		var who: Array = t.who.values(); who.sort(); fair = fair and who == ["broodmother", "dreadnought", "hulk"] and t.guns[0] != t.guns[1]
		var good: Dictionary = SeedTwist._data.kind.filter(func(d: Dictionary) -> bool: return d.id == t.kind)[0].mul
		var bad: Dictionary = SeedTwist._data.mean.filter(func(d: Dictionary) -> bool: return d.id == t.mean)[0].mul
		if good.keys().any(func(k: String) -> bool: return bad.has(k)): clash += 1
	check(same, "the same seed twists the same way"); check(whole.size() > 1950, "2000 seeds, %d different runs" % whole.size())
	check(fair, "every boss still has one place, two different guns on sale"); check(clash == 0, "the mean thing never undoes the kind one")
	check(seen.kind.size() == SeedTwist._data.kind.size() and seen.mean.size() == SeedTwist._data.mean.size() and seen.look.size() == SeedTwist.LOOKS.size() and seen.favour.size() == 3, "everything turns up")
	for k: String in seen: note("%s: %s" % [k, seen[k]])
	# Every factor has to be one that something reads.
	var known := {}
	for d in Boons.all: for k: String in d.get("mul", {}): known[k] = true
	for l: String in ["kind", "mean"]: for d: Dictionary in SeedTwist._data[l]: for k: String in d.mul: check(known.has(k), "%s: %s is a real factor" % [d.id, k])
	for n in range(1, 13): var t := SeedTwist.of(n); note("seed %d: %s + %s, %s, favours %d, %s / %s, hulk is %s" % [n, t.kind, t.mean, t.look if t.look != "" else "clear", t.favour, t.guns, t.build, t.who.hulk])

func _names() -> Array: return range(GameState.boss_count()).map(func(k: int) -> String: return BossManager.names_at(k))
func _run() -> void:
	await start(0); check(GameState.run_seed < 0 and not SeedTwist.on() and GameState.seed_text() == "0", "nothing typed: the normal game, shown as seed 0")
	check(SeedTwist.factors().is_empty() and SeedTwist.look().is_empty() and Boons._mul.is_empty(), "nothing is twisted"); var plain := _names()
	check(int(b.price("mortar").usd) == int(DB.building("mortar").cost.usd) and plain[0] == "Siege Hulk", "prices and bosses as in the books (%d of %d, %s)" % [b.price("mortar").usd, DB.building("mortar").cost.usd, plain[0]])
	var was := GameState.run_seed; RunFlow.retry(true); await steps(6); grab(); check(GameState.run_seed == was and not SeedTwist.on(), "the same land again is still the normal game")
	# Look for a seed that touches what can be measured here.
	var n := 1
	while true:
		var t := SeedTwist.of(n)
		if t.who.hulk != "hulk" and t.mul.has(&"coins") and t.look != "": break
		n += 1
	var t := SeedTwist.of(n); await start(n); note("seed %d: %s" % [n, t])
	check(SeedTwist.on() and GameState.seed_text() == str(n), "seed %d is on" % n)
	for k: StringName in t.mul: check(is_equal_approx(Boons.mult(k), t.mul[k]), "%s x%.2f" % [k, Boons.mult(k)])
	check(_names() != plain, "other bosses: %s" % [_names()])
	var id: String = t.guns[0]; var full := int(DB.weapon(id).cost.usd); var now := int(SeedTwist.gun_cost(DB.weapon(id)).usd)
	rich(); p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4)); await steps(3); Game.gadgets.loadout(p.peer).weapons.erase(id); p.weapons.owned.erase(id); var bank := int(Economy.bank.usd); cmd(&"gadgets", &"cmd_buy_weapon", [id]); await steps(3)
	check(id in p.weapons.owned and bank - int(Economy.bank.usd) == now and now < full, "%s on sale: paid %d instead of %d" % [id, bank - int(Economy.bank.usd), full])
	check(int(b.price(t.build).usd) < int(DB.building(t.build).cost.usd), "%s on sale: %d instead of %d" % [t.build, b.price(t.build).usd, DB.building(t.build).cost.usd])
	var mix := PackedInt32Array([40, 20, 20, 20, 0]); var more := SeedTwist.crowd(mix); var sum := 0
	for v in more: sum += v
	check(more[t.favour] == mix[t.favour] + 15 and sum == 100, "more of its favourite: %s" % more); check(SeedTwist.crowd(PackedInt32Array([100, 0, 0, 0, 0]))[0] == 100, "but never one the crew has not called")
	GameState._gated = true; GameState.kills = GameState.boss_at(0); Game.bosses.milestone(0); await secs(3.0)
	check(Game.bosses.active.size() == 1, "the boss of gate one comes"); var boss: BigEnemy = Game.bosses.get_children().filter(func(c: Node) -> bool: return c is BigEnemy)[0]
	note("%s with %d health" % [boss.name, boss.max_hp]); check(String(boss.name).begins_with(t.who.hulk), "and it is the %s" % t.who.hulk)

func _save() -> void:
	Game.args["save"] = "1"; await start(77); var t := SeedTwist.now().duplicate(true); note("saved: %s" % RunSave.save_now()); RunSave._join()
	RunFlow.leave(); await secs(1.0); RunFlow.resume(); await steps(8); grab(); Game.hud.close_all()
	check(GameState.run_seed == 77 and SeedTwist.on() and SeedTwist.now() == t, "a loaded run keeps its twists"); check(Boons._mul.size() >= t.mul.size(), "and they work")
	var d := RunSave.gather().duplicate(true); d.head.erase("twists"); RunSave.restore(d); await steps(6); grab()
	check(GameState.run_seed == -77 and not SeedTwist.on() and GameState.dice() == 77, "a save from before goes on as it was, on the same land (%d)" % GameState.run_seed)
	RunSave.erase(); Game.args.erase("save")
