extends PlayKit
## The road of a run: a chapter for every boss, jobs that can be done, ticks that stay, one purse, and it survives a save.
## Both maps: --map=ring or canyon.
var j: Journey

func play() -> void:
	for part: Array in [["road", _road], ["jobs", _jobs], ["small", _small], ["beast", _beast], ["fits", _fits], ["next", _next], ["save", _save]]: if want(part[0]): await (part[1] as Callable).call()

func _new() -> void:
	await fresh(); rich(); j = Game.journey; wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7

func _road() -> void:
	await _new(); var was := GameState.goal
	for g in [50_000, 300_000, 1_000_000, 5_000_000]:
		GameState.goal = g; var bad := []; var r := Journey.road(); check(r.size() == GameState.boss_count() + 1, "%s: %d chapters, one for every boss" % [UI.commas(g), r.size()])
		check(r.back() == "last" and r[0] == "wake" and r.all(func(k: String) -> bool: return Journey.cfg().chapters.has(k)), "from the first to the last")
		for k in r.size():
			for q: Array in Journey.chapter(k).jobs:
				var w := Journey.words(q); if w.t == "" or w.g == "" or UI.width(w.t, 25) >= 420.0: bad.append(w.t)
		check(bad.is_empty(), "every job has words that fit %s" % str(bad))
	GameState.goal = was

func _towers(from: int, to: int) -> void:
	for k in range(from, to): var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
func _jobs() -> void:
	await _new(); await secs(1.0); check(j.at == 0 and j.got == 0, "a new run starts at the first job")
	# Up to eight in small steps, each with the price of the next turret.
	Economy.bank = {"usd": 7}; await secs(0.5); var g := HudGoal.pick(); check(g.t == "Have 2 turrets" and g.n == "0 of 2" and int(g.cost.usd) == int(b.price("watchtower").usd), "first two of them: %s, %s, %s" % [g.t, g.n, g.cost])
	var card := Game.hud.goal; await secs(1.0); _towers(0, 2); check(await until(func() -> bool: return card._tick > 0.0 and card.goal.t == "Have 2 turrets", 2.0), "two stand: it says well done"); await secs(3.5); g = card.goal
	check(g.t == "Have 4 turrets" and g.n == "2 of 4" and g.id == "job0_0" and not j.is_done(0), "then four: %s, %s" % [g.t, g.n]); _towers(2, 5); await secs(0.8); g = HudGoal.pick(); check(g.id == "job0_1", "four are enough: on to %s" % g.t); rich()
	for uid: int in b.of_kind("turret").map(func(q: Building) -> int: return q.uid): b.ev_removed(uid, false)
	for k in 8: var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
	await secs(1.0); check(j.is_done(0) and not j.is_done(1), "eight turrets: the first job is done"); check(HudGoal.pick().id == "job0_1", "on to the next: %s" % HudGoal.pick().t)
	for x: Building in b.of_kind("turret").duplicate().slice(0, 5): b.ev_removed(x.uid, false)
	await secs(1.0); check(j.is_done(0), "a job stays done when guns are lost")
	var bank: int = Economy.bank.usd; for i in 4: b.place_free("wood_wall", ground(-9.0 + i * 5.0, -18), 0, 1)
	var gun := Guide.first_gun(); bank -= int(gun.cost.usd); p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4)); await steps(3); cmd(&"gadgets", &"cmd_buy_weapon", [gun.id]); await secs(1.2); var got: int = Economy.bank.usd - bank
	check(j.ready_for_boss() and got > 0, "all three: a purse of $%d" % got); bank = Economy.bank.usd; await secs(2.0); check(Economy.bank.usd == bank, "paid once"); check(HudGoal.pick().id.begins_with("small"), "then something small: %s" % HudGoal.pick().t); GameState.kills = int(GameState.boss_at(0) * 0.9); check(HudGoal.pick().id == "fill0", "and near the boss: %s, %s" % [HudGoal.pick().t, HudGoal.pick().d])
	GameState.pass_gate(); Game.bosses._calls.clear(); await secs(1.0); check(j.at == 1 and j.got & 1 == 0 and HudGoal.pick().id == "job1_0", "the boss falls, chapter two: %s" % HudGoal.pick().t)
	check(Game.hud.goal.for_banners() == bool(HudGoal.pick().get("banner", false)) or await until(func() -> bool: return Game.hud.goal.for_banners() == bool(HudGoal.pick().get("banner", false)), 5.0), "banners shine when they are the job")

## The long way to a boss: one small thing after another, each of them real, each gone when it is done.
func _small() -> void:
	await _new(); var card := Game.hud.goal; var w := p.weapons; j.got = 7; Economy.bank = {"usd": 0}; await secs(0.6); var ids := HudGoal.smalls().map(func(q: Dictionary) -> String: return q.id)
	check(["small_gun", "small_mark", "small_wall", "small_heads"].all(func(q: String) -> bool: return q in ids), "there is a choice: %s" % [ids]); var x := HudGoal.pick(); check(x.cost.is_empty(), "without a coin it is something that costs nothing: %s, %s" % [x.t, x.d])
	hall().hp = hall().max_hp() * 0.4; x = HudGoal.pick("small_heads"); check(x.id == "small_hall" and x.d.begins_with("40%"), "a broken Town Hall comes first, in percent: %s, %s" % [x.t, x.d]); hall().hp = hall().max_hp()
	rich(); x = HudGoal.pick(); check(x.id == "small_gun" and HudGoal.pick("small_wall").id == "small_wall", "with money something to buy, and what stands on the card may stay: %s" % x.t); for q: Building in b.of_kind("ammo").duplicate(): b.ev_removed(q.uid, false)
	card.goal = {}; card._since = 99.0; card._tick = 0.0; await secs(0.6); var seen: Array[String] = []
	for k in 5:
		var id: String = card.goal.id
		if id in seen: break
		seen.append(id)
		match id:
			"small_crate": b.place_free("ammo_crate", ground(6, -14), 0, 1)
			"small_gun": w.give(Guide.first_gun().id); if HudGoal.have(id) < 3: w.give(Guide.first_gun().id)
			"small_mark": Game.gadgets.ev_upgraded(Net.my_id(), w.owned[-1], 2)
			"small_wall": for i in 4: b.place_free("wood_wall", ground(-9.0 + i * 5.0, -18), 0, 1)
			"small_find": GameState.stat(Net.my_id(), "objectives", 2.0)
			"small_heads": GameState.stat(Net.my_id(), "headshots", 25.0)
		check(await until(func() -> bool: return card._tick > 0.0, 2.0), "'%s' is praised" % id); await until(func() -> bool: return card._tick <= 0.0 and card.goal.id != id, 5.0)
	check(seen.size() == 5 and seen[0] == "small_crate", "five different ones in a row: %s" % [seen]); Game.objectives.items.clear(); GameState.stat(Net.my_id(), "headshots", 25.0); check(HudGoal.smalls().all(func(q: Dictionary) -> bool: return q.id == "small_find") and HudGoal.pick().id == "fill0", "all done: the boss is the goal %s" % [HudGoal.smalls()])

## While a boss is up the card says where to shoot it, by what is open.
func _beast() -> void:
	for kind: String in ["hulk", "broodmother", "dreadnought"]:
		await _new(); GameState.kills = GameState.boss_at(0); Game.bosses.called = true; var x := HudGoal.pick(); check(x.id == "beast" and not "0 more" in x.d, "called: %s, %s" % [x.t, x.d]); Game.bosses.called = false
		Game.bosses.spawn_miniboss(kind); await steps(3); var big := HudGoal.beast(); x = HudGoal.pick(); check(big != null and big.kind == kind and x.id == "beast" and x.d.begins_with("Shoot"), "%s, %s" % [x.t, x.d])
		var fs := 24
		while fs > 18 and UI.width(x.t, fs, UI.black) > 306.0: fs -= 1
		check(UI.width(x.t, fs, UI.black) <= 306.0, "the name fits: %.0f at %d" % [UI.width(x.t, fs, UI.black), fs])
		var open: String = {"hulk": "", "broodmother": "Throat", "dreadnought": "Horn"}[kind]
		if open != "": big.set_weak(open, true); check(HudGoal.aim(big).ends_with("now!"), "for a moment: %s" % HudGoal.aim(big)); big.set_weak(open, false)
		if kind == "dreadnought": big.set_weak("KneeL", false); big.set_weak("KneeR", false); check(HudGoal.aim(big) == "Shoot the horn when it glows", "both knees gone: %s" % HudGoal.aim(big))
	for q: Array in [["KneeL"], ["Heart"], ["Crown", "Eyes"]]:
		var c := Colossus.new(); Game.world.add_child(c); for n: String in ["KneeL", "KneeR", "Heart", "Crown", "Eyes"]: c.set_weak(n, n in q)
		check({"KneeL": "Shoot its glowing knees", "Heart": "Shoot the heart", "Crown": "Shoot the eyes and the crown"}[q[0]] == HudGoal.aim(c), "The Colossus: %s" % HudGoal.aim(c)); c.free()

## Everything the card can say beside a key has to fit, in every length of the game.
func _fits() -> void:
	await _new(); var was := GameState.goal; var bad := []; var wide := func(t: String, least: int, f: Font, key: bool) -> bool: return UI.width(UI.steady(t), least, f) > (244.0 if key else 306.0)
	for g in [50_000, 300_000, 1_000_000, 5_000_000]:
		GameState.goal = g
		for k in Journey.road().size(): for q: Array in Journey.chapter(k).jobs:
			if Journey.met(q) or (q[0] == "siren" and s.level >= DB.siren.levels.size()): continue
			var x := HudGoal._way(q, b, s); if wide.call(x.t, 18, UI.black, false): bad.append(x.t)
	GameState.goal = was; rich()
	for gun: String in DB.weapons: p.weapons.owned.assign(["pistol", gun]); for x in HudGoal.smalls(): if wide.call(x.t, 18, UI.black, false) or wide.call(x.d, 17, null, x.key != ""): bad.append(x.t)
	for w: WeaponData in DB.weapons.values(): if wide.call("Get the %s" % w.name, 18, UI.black, false): bad.append(w.name)
	p.weapons.owned.assign(["pistol"]); check(bad.is_empty(), "every line fits the card %s" % [bad])

## Whatever chapter it is, there is always something to do that makes sense.
func _next() -> void:
	await _new(); var was := GameState.goal
	for g in [50_000, 1_000_000, 5_000_000]:
		GameState.goal = g; var said := PackedStringArray()
		for k in Journey.road().size():
			for lv: int in [1, 3, 6]:
				s.level = lv
				for q: Array in Journey.chapter(k).jobs:
					if Journey.met(q) or (q[0] == "siren" and s.level >= DB.siren.levels.size()) or (q[0] == "tier" and s.unlocked >= DB.tiers.size()): continue
					var x := HudGoal._way(q, b, s); if x.t == "" or not x.cost is Dictionary or (x.cost.is_empty() and x.d == "") or x.g == "": said.append("%s at Siren %d: %s" % [q, lv, x])
		check(said.is_empty(), "%s: every job says what to do %s" % [UI.commas(g), str(said)])
	GameState.goal = was

func _save() -> void:
	await _new(); j.ev_road(2, 5, 3, 0); var d := j.net_state(); j.at = 0; j.got = 0; j.paid = 0; j.net_apply(d)
	check(j.at == 2 and j.got == 5 and j.paid == 3 and j._told == 2, "a loaded run and a late friend get the same road, without the news")
	check(Net.snapshot().sys.has(&"journey"), "it is in the snapshot")
