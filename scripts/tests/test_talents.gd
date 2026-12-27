extends PlayKit
## Seeds and talents: what a run pays, what may be planted, what every talent does, saves, and the horde that toughens.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_talents.tscn -- --test --talents --grit [--map=ring] [--only=...]
func start(goal := 1_000_000, sd := 77) -> void:
	RunFlow.start(sd, goal, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; await steps(6)
func garden(n: int, planted := {}) -> void: Platform.local.garden = {"seeds": n, "planted": planted.duplicate(), "given": {}, "shape": Talents.SHAPE}

func play() -> void:
	RunSave.erase(); Talents.load_data()
	if want("tree"): _tree()
	if want("each"): await _each()
	if want("elements"): await _elements()
	if want("tips"): await _tips()
	if want("flowers"): await _flowers()
	if want("start"): await _start()
	if want("help"): await _help()
	if want("night"): await _night()
	if want("pay"): await _pay()
	if want("first"): await _first()
	if want("save"): await _save()
	if want("grit"): await _grit()
	if want("veteran"): await _veteran()
	if want("page"): await _page()
	garden(0)

func _tree() -> void:
	check(Talents.all.size() >= 220 and Talents.branches.size() == 12, "%d talents on %d branches and a trunk" % [Talents.all.size(), Talents.branches.size() - 1])
	var everything := {}; for t in Talents.all: everything[t.id] = int(t.ranks)
	check(Talents._rooted(everything).size() == Talents.all.size(), "a way leads to every one"); check(Talents.all.all(func(t: Dictionary) -> bool: return t.who in ["you", "base", "crew"] and Talents.text(t, 2).find("{") < 0 and Talents.text(t).find("[") < 0), "every one says what it does")
	# Every key is read somewhere in the game.
	var code := ""
	for dir: String in ["systems", "player", "world", "boss", "autoload", "ui", "net"]: for f in DirAccess.get_files_at("res://scripts/" + dir): if f.ends_with(".gd"): code += FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f])
	var dead := []
	for t in Talents.all:
		for kind: String in ["mul", "add"]: for k: String in t.get(kind, {}): if not code.contains("&\"%s\"" % k) and not (k.get_slice("_", 1) in ["dmg", "rate"] and StringName(k.get_slice("_", 0)) in Boons.CLASS.values()) and not k in dead: dead.append(k)
		if (t.get("flower", false) or t.get("big", false)) and not t.has("add") and not code.contains("\"%s\"" % t.id): dead.append(t.id)
	check(dead.is_empty(), "nothing is only a promise %s" % [dead])
	garden(0); check(not Talents.plant("drill"), "no seeds, no talents (%s)" % Talents.why_not("drill"))
	garden(12); check(Talents.plant("drill") and Talents.plant("drill") and Talents.left() == 4, "two ranks for 8 seeds"); check(not Talents.plant("night_shift"), "further out is shut: %s" % Talents.why_not("night_shift"))
	garden(100); check(Talents.plant("green_thumb") and Talents.plant("deep_roots") and Talents.plant("crown_bud") and Talents.plant("pilot_light"), "up the trunk into the fire"); check(not Talents.can_pull("crown_bud") and not Talents.pull("crown_bud"), "nothing is left hanging in the air"); check(Talents.pull("pilot_light") and Talents.pull("crown_bud") and Talents.rank("crown_bud") == 0, "from the tip back it comes off")
	Talents.dig_up(); check(Talents.left() == 100, "dug up, all seeds back")
	# Greedy: everything that can grow grows, until nothing can.
	garden(9000); var n := 0; var grew := true
	while grew:
		grew = false
		for t in Talents.all: if Talents.plant(t.id): grew = true; n += 1
	check(Talents.planted() <= Talents.CAP and Talents.planted() > Talents.CAP - 10, "never more than %d in the ground: %d" % [Talents.CAP, Talents.planted()]); note("%d ranks" % n)
	for br in Talents.branches:
		garden(Talents.CAP); grew = true; var cost := 0
		for t in Talents.all: if t.branch == br.id: cost += int(t.price) * int(t.ranks)
		while grew:
			grew = false
			for t in Talents.all: if t.branch == br.id or t.id in ["green_thumb", "deep_roots", "crown_bud"] and Talents.rank(t.id) == 0: if Talents.plant(t.id): grew = true
		check(Talents.planted(br.id) == cost, "%d seeds grow the whole %s" % [cost, br.name])
	garden(Talents.CAP); for id: String in ["steady_hands", "itchy_finger", "deep_pockets"]: Talents.plant(id)
	var over := []
	for t in Talents.all: for id: String in t.get("bridge", []): garden(Talents.CAP, {t.id: 1}); if Talents.reached(id): garden(Talents.CAP, {id: 1}); if Talents.reached(t.id): over.append(id)
	check(over.size() == 10, "%d bridges, open from both sides" % over.size())
	# A garden from before the tree: what still hangs together stays, the rest comes back.
	Platform.local.garden = {"seeds": 300, "planted": {"steady_hands": 5, "itchy_finger": 4, "tax_day": 5, "gone_by_now": 2}, "given": {}}
	check(Talents.rank("steady_hands") == 5 and Talents.rank("itchy_finger") == 0 and Talents.rank("tax_day") == 0 and Talents.left() == 300 - 20, "old gardens move over: %d left" % Talents.left()); check(Platform.local.garden.get("moved", false), "and the page says so")
	check(Talents.clean({"drill": 99, "steady_hands": 3, "nonsense": 1, "tax_day": "x", 5: 2}) == {"drill": 5}, "a set from elsewhere is cleaned")
	check(Talents.worth(50000, 3, true, 50000) == 29 and Talents.worth(1000000, 6, true, 1000000) in range(80, 90) and Talents.worth(3000, 0, false, 50000) == 2, "pay: %d, %d, %d" % [Talents.worth(50000, 3, true, 50000), Talents.worth(1000000, 6, true, 1000000), Talents.worth(3000, 0, false, 50000)])

## Plants without starting over: what begin() and the cards' sum make of it.
func wear(planted: Dictionary) -> void: garden(Talents.CAP, planted); Talents.own = true; Talents.team = Talents.shared(); Game.boons._sum()
func _each() -> void:
	garden(300); await start(); check(Boons._mul.is_empty() and not Talents.used(), "nothing planted, nothing changed"); var off := []; var n := 0
	for t in Talents.all:
		if not (t.has("mul") or t.has("add")): continue
		wear({t.id: int(t.ranks)}); n += 1
		for k: String in t.get("mul", {}): if not is_equal_approx(Boons.mult(k), 1.0 + float(t.mul[k]) * int(t.ranks)): off.append("%s: %s x%.2f" % [t.name, k, Boons.mult(k)])
		for k: String in t.get("add", {}): if not is_equal_approx(Boons.plus(k), float(t.add[k]) * int(t.ranks)): off.append("%s: %s +%.2f" % [t.name, k, Boons.plus(k)])
	check(off.is_empty(), "%d talents do what they say %s" % [n, off])
	garden(300, {"tax_day": 5, "steady_hands": 5}); await start(); check(is_equal_approx(Boons.mult(&"coins"), 1.075) and is_equal_approx(Boons.mult(&"gun_damage"), 1.1), "a real start applies them")
	Talents.want(false); await start(); check(Boons._mul.is_empty() and not Talents.used(), "switched off, nothing works"); Talents.want(true)

## The elements in the hands of a player and on the towers.
func _elements() -> void:
	garden(0); await start(); var w := p.weapons; var g := Game.gadgets
	wear({}); var plain := {"dmg": w.damage_mult(), "rel": w.reload_time("carbine"), "mag": w.mag_size("carbine"), "walk": p.move_mult()}
	wear({"quick_hands": 4, "easy_trigger": 4}); check(is_equal_approx(w.reload_time("carbine") / plain.rel, 0.88), "Quick Hands reload in %d%%" % roundi(w.reload_time("carbine") / plain.rel * 100.0))
	wear({"feather_bag": 4, "full_sails": 3}); check(w.mag_size("carbine") == ceili(plain.mag * 1.16 * 1.15), "magazines %d to %d" % [plain.mag, w.mag_size("carbine")])
	wear({"pilot_light": 3}); check(is_equal_approx(Boons.gun_mult("flamethrower"), 1.12) and Boons.gun_mult("railgun") == 1.0 and is_equal_approx(Boons.gun_of(1, "rocketpod"), 1.12), "Pilot Light: fire guns only, rockets too")
	wear({"dry_tinder": 4, "slow_roast": 3, "ice_cubes": 4, "sticky_stuff": 4}); var e := {"burn": [10.0, 2.0], "slow": [0.3, 1.0], "acid": [0.2, 2.0]}; Boons.linger(e)
	check(is_equal_approx(e.burn[0], 13.2) and is_equal_approx(e.burn[1], 3.5) and is_equal_approx(e.slow[1], 3.0) and is_equal_approx(e.acid[1], 4.0), "hotter and longer: %s" % e)
	wear({"stir_the_fire": 4, "ice_pick": 4, "soft_spots": 4, "lightning_rod": 4}); var i := h.spawn(0, 0, -60); check(Boons.prey(h, i) == 1.0, "nothing special about it yet")
	h.burn(i, 1.0, 5.0); check(is_equal_approx(Boons.prey(h, i), 1.12), "burning: x%.2f" % Boons.prey(h, i)); h.slow(i, 0.3, 5.0); h.acid(i, 0.2, 5.0); check(is_equal_approx(Boons.prey(h, i), pow(1.12, 3)), "and slowed and melting: x%.2f" % Boons.prey(h, i)); check(is_equal_approx(Boons.prey(h, -2), 1.08), "bosses: x%.2f" % Boons.prey(h, -2)); h.clear()
	for q: Array in [["watchtower", "light_barrels"], ["flamer", "hot_pipes"], ["frost", "cold_pipes"], ["tesla", "live_wires"], ["mortar", "fat_mortar"]]:
		if DB.building(q[0]) == null: check(false, "no building called %s" % q[0]); continue
		wear({}); var one := b.place_free(q[0], b.snap(ground(-8, -16), q[0], 0)); await steps(2); var shot: float = Game.turrets._by_uid[one.uid].shot; b.damage(one.uid, 1e9); await steps(3)
		wear({q[1]: 4}); var two := b.place_free(q[0], b.snap(ground(-8, -16), q[0], 0)); await steps(2); var k: float = Game.turrets._by_uid[two.uid].shot / shot; b.damage(two.uid, 1e9); await steps(3)
		check(k > 1.1 and k < 1.18, "%s: a %s hits x%.2f" % [Talents.by_id[q[1]].name, q[0], k])
	check(range(TurretRig.Fx.size()).all(func(fx: int) -> bool: return Boons.TOWER.has(fx)), "every kind of turret has its element")
	wear({"piggy_bank": 1}); Economy.reset(); var rich: float = Economy.bank.usd; wear({}); Economy.reset(); check(rich - Economy.bank.usd == 300.0, "Piggy Bank: %d more" % (rich - Economy.bank.usd))
	wear({"long_bounty": 1}); check(Boons.bounty_time() == 2.0, "Long Bounty: %.1f s" % Boons.bounty_time()); wear({}); check(Boons.bounty_time() == 1.5, "and 1.5 without")

func _ring(n: int, r: float) -> Array:
	h.clear(); await steps(2); var ids := []; var c := p.global_position
	for k in n: ids.append(h.spawn(1, c.x + sin(k * TAU / n) * r, c.z + cos(k * TAU / n) * r))
	await steps(4); return ids  # The horde looks up who is near in a grid it fills a few times a second.
## The talents at the tips, each for one class of guns.
func _tips() -> void:
	garden(0); await start(); await secs(0.5); var w := p.weapons; Game.siren.ev_volume(0); h.clear(); await steps(3)
	check(DB.weapons.keys().all(func(id: String) -> bool: return Boons.CLASS.has(id)), "every gun belongs to a class"); check(Boons.CLASS.keys().all(func(id: String) -> bool: return DB.weapon(id) != null), "and no class has a gun that is not there")
	var e := p.eye_pos(); var near := h.spawn(0, e.x, e.z - 4.0); var far := h.spawn(0, e.x, e.z - 20.0); await steps(2)
	var hit := func(gun: String, target: int) -> float: return w._dmg(DB.weapon(gun), target, false) / w.damage_mult()
	wear({}); w._rested = true; w._nth = 4; var plain := {}; for g: String in ["pistol", "pump", "carbine", "sniper"]: plain[g] = [hit.call(g, near), hit.call(g, far)]
	wear({"showdown": 1}); check(is_equal_approx(hit.call("pistol", near) / plain.pistol[0], 5.0) and is_equal_approx(hit.call("carbine", near), plain.carbine[0]), "Showdown: x5 for pistols only"); w._rested = false; check(is_equal_approx(hit.call("pistol", near), plain.pistol[0]), "not in the middle of a volley")
	wear({"point_blank": 1}); check(is_equal_approx(hit.call("pump", near) / plain.pump[0], 1.6) and is_equal_approx(hit.call("pump", far) / plain.pump[1], 0.7), "Point Blank: close x%.1f, far x%.1f" % [hit.call("pump", near) / plain.pump[0], hit.call("pump", far) / plain.pump[1]])
	wear({"full_power": 1}); check(is_equal_approx(hit.call("carbine", near) / plain.carbine[0], 2.0), "Full Power: the fourth shot"); w._nth = 5; check(is_equal_approx(hit.call("carbine", near), plain.carbine[0]), "not the fifth")
	wear({}); var rate := w.fire_rate(DB.weapon("sniper")); var smg := w.fire_rate(DB.weapon("vector")); var load_t := w.reload_time("vector"); wear({"cold_blood": 1}); check(is_equal_approx(Boons.gun_mult("sniper"), 1.8) and is_equal_approx(Boons.gun_mult("pistol"), 1.0) and is_equal_approx(w.fire_rate(DB.weapon("sniper")) / rate, 0.7), "Cold Blood: harder and slower")
	wear({"let_it_rain": 1}); w._held = 0.0; check(is_equal_approx(w.fire_rate(DB.weapon("vector")), smg), "Let It Rain starts slowly"); w._held = 2.0; check(is_equal_approx(w.fire_rate(DB.weapon("vector")) / smg, 1.5) and is_equal_approx(w.reload_time("vector") / load_t, 1.25), "and ends at x%.2f" % (w.fire_rate(DB.weapon("vector")) / smg)); w._held = 0.0
	wear({"flood_gates": 1}); check(is_equal_approx(w._reach(DB.weapon("flamethrower")) / DB.weapon("flamethrower").range, 1.4) and is_equal_approx(w._reach(DB.weapon("pump")), DB.weapon("pump").range), "Flood Gates reach further")
	wear({"walking_fortress": 1}); check(is_equal_approx(Boons.gun_of(1, "rocketpod"), 1.35) and is_equal_approx(Boons.gun_mult("minigun"), 1.35), "Walking Fortress: rockets too")
	wear({"packed_powder": 3, "greased_gears": 3}); check(is_equal_approx(Boons.gun_mult("minigun"), 1.12) and is_equal_approx(Boons.gun_rate("minigun"), 1.06) and Boons.gun_mult("sniper") == 1.0, "class talents: heavy weapons only"); wear({}); h.clear()

## The flowers at the ends of the boughs.
func _flowers() -> void:
	garden(300, {"welcome_party": 1}); await start(); check(b.of_kind("turret").size() == 1 and b.of_kind("turret")[0].data.id == "gatling", "Welcome Party: a Gatling stands"); check(b.sell_value(b.of_kind("turret")[0]).get("usd", 0) == 0, "worth nothing when sold")
	garden(0); await start(); await secs(1.0); var o := Game.boons; Game.siren.ev_volume(0); var w := p.weapons
	wear({}); p.hp = p.max_hp; var base := w.damage_mult(); wear({"high_noon": 1}); p.hp = p.max_hp; check(is_equal_approx(w.damage_mult() / base, 1.1), "High Noon at full health"); p.hp = p.max_hp * 0.5; check(is_equal_approx(w.damage_mult(), base), "not when hurt"); p.hp = p.max_hp
	wear({"slipstream": 1}); o.streaks[Net.my_id()] = [25, 1.5]; var fast := p.move_mult(); o.streaks[Net.my_id()] = [24, 1.5]; check(is_equal_approx(fast / p.move_mult(), 1.15), "Slipstream from 25 on"); o.streaks.clear()
	wear({"aftershock": 1}); var ids: Array = await _ring(12, 5.0); p._safe_t = 0.0; p.take_damage(p.max_hp * 0.3, &"hit"); await steps(3)
	check(ids.any(func(i: int) -> bool: return h.live[i] == 1 and Vector2(h.px[i] - p.global_position.x, h.pz[i] - p.global_position.z).length() > 5.3), "Aftershock throws them back"); check(o._saved.size() == 1, "once"); p._safe_t = 0.0; p.take_damage(p.max_hp * 0.2, &"hit"); check(o._saved.size() == 1, "and rests")
	wear({"cold_snap": 1}); p.hp = p.max_hp; ids = await _ring(12, 5.0); p._safe_t = 0.0; p.take_damage(p.max_hp * 0.8, &"hit"); await steps(3); note("saved %s, near %d, hp %.2f" % [o._saved, h.in_radius(p.global_position, 9.0).size(), p.hp / p.max_hp]); check(ids.filter(func(i: int) -> bool: return h.slow_t[i] > 0.0).size() >= 10, "Cold Snap freezes %d of 12" % ids.filter(func(i: int) -> bool: return h.slow_t[i] > 0.0).size())
	wear({"phoenix": 1}); p.hp = p.max_hp; ids = await _ring(12, 5.0); p._safe_t = 0.0; p.take_damage(9999.0, &"hit"); await steps(3); check(p.downed and ids.filter(func(i: int) -> bool: return h.burn_t[i] > 0.0).size() >= 10, "Phoenix goes out in fire"); p.revive(); await secs(0.5)
	# Thirty kills by hand call the lightning; what it kills does not count again.
	wear({"thunderclap": 1}); ids = await _ring(60, 4.0); var me := Net.my_id()
	for k in 30: h.last_hit[ids[k * 2]] = me; h.damage(ids[k * 2], 1e9, 0, HordeManager.Src.PLAYER, me)
	await steps(6); var hurt := range(30).filter(func(k: int) -> bool: return h.live[ids[k * 2 + 1]] == 0 or h.hp[ids[k * 2 + 1]] < Boons.full(h, ids[k * 2 + 1]) * 0.99).size(); check(hurt >= 5, "Thunderclap strikes %d" % hurt); check(o._toll.get(me, 0) == 30, "after thirty kills, its own do not count (%d)" % o._toll.get(me, 0))
	wear({"meltdown": 1}); ids = await _ring(20, 2.0); h.acid(ids[0], 0.3, 5.0); h.last_hit[ids[0]] = me; h.damage(ids[0], 1e9, 0, HordeManager.Src.PLAYER, me); await steps(6); var wet := ids.slice(1).filter(func(i: int) -> bool: return h.acid_t[i] > 0.0).size(); check(wet >= 1 and wet <= 4, "Meltdown splashes %d" % wet); await secs(0.5); check(ids.slice(1).filter(func(i: int) -> bool: return h.live[i] == 1 and h.acid_t[i] > 0.0).size() <= 4, "and does not run on")
	wear({}); h.clear()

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

## The first game anybody finishes pays for a talent, once in a profile, and nobody gets it by walking out.
func _first() -> void:
	var clean := func() -> void: garden(0); Records._data().runs = {}; Records._data().furthest = {}
	var lose := func(kills: int) -> int: await start(50_000); GameState.kills = kills; var had := Talents.seeds(); GameState.set_phase(GameState.Phase.DEFEAT); await steps(2); return Talents.seeds() - had
	clean.call(); check(await lose.call(569) == 1, "a scripted run that does not ask gets what it earned"); Talents.ask_first = true
	clean.call(); var got: int = await lose.call(569); check(got == Talents.least() and Talents.gained == got and Talents.ripe(), "a lost first game of 569 kills pays %d, enough to plant" % got); check(Talents.plant("steady_hands"), "and it grows"); Talents.dig_up()
	got = await lose.call(569); check(got == 1, "the second pays what it earned: %d for %d kills" % [got, GameState.kills]); clean.call(); await start(50_000); GameState.kills = 569; RunFlow.leave(); await secs(1.0); check(Talents.seeds() == 1, "walking out is not finishing: %d" % Talents.seeds())
	check(await lose.call(100) == Talents.least(), "the first finished one still counts"); clean.call(); Records._data().furthest = {"x": {"kills": 9}}; check(await lose.call(569) == 1, "nor is somebody new who has lost before")
	clean.call(); await start(50_000); GameState.kills = 50000; GameState._next_ms = 3; GameState.set_phase(GameState.Phase.VICTORY); check(Talents.seeds() == 29 and Talents.garden().get("first", false), "a first win pays what it always did"); Talents.ask_first = false; Records._data().furthest = {}
	# The defeat card: one line, one click to the tree and back.
	garden(4); await start(50_000); GameState.kills = 569; GameState.set_phase(GameState.Phase.DEFEAT); var hud := Game.hud; check(await until(func() -> bool: return hud.screen_name == "defeat", 6.0), "the card is up"); var card := hud.screen as DefeatScreen
	press(card, "Grow a talent"); await steps(4); check(card._tree != null and card._tree.pods.size() == Talents.all.size() and not card._first.visible, "one click: the tree"); check(card.pad_hints().contains("Plant") and card.pad_default() is TalentPage.TalentPod, "a pad finds its way")
	card._tree.fly("gunner" if Talents.branch.has("gunner") else "", true); await steps(2); check(Talents.plant("steady_hands") and Talents.rank("steady_hands") == 1, "planted from there"); card.pad_back(); await steps(2); check(card._tree == null and card._first.visible and hud.screen == card, "back on the card"); await start(50_000); check(Talents.has("steady_hands"), "and it works in the next game")
	garden(1); await start(50_000); GameState.set_phase(GameState.Phase.DEFEAT); await until(func() -> bool: return hud != Game.hud and Game.hud.screen_name == "defeat", 6.0); check(Game.hud.screen.find_children("*", "TinButton", true, false).all(func(q: TinButton) -> bool: return q.text != "Grow a talent"), "no such button with nothing to plant")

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
	garden(400, WHOLE); await start(); o = Game.boons; o.next = Boons.CARDS_AT.size(); check(Talents.planted("veteran") == 200 and Boons.top() == 100, "the inner bough: up to level %d" % Boons.top())
	check(Boons.need(100) == end and range(1, 100).all(func(l: int) -> bool: return Boons.need(l + 1) > Boons.need(l) and Boons.level_of(Boons.need(l)) == l and Boons.level_of(Boons.need(l + 1) - 1) == l), "level 100 takes what 30 did (%d), and every level more than the last" % end)
	var cards := range(Boons.CARDS_AT.size()).map(func(n: int) -> int: return Boons.card_level(n)); var late := range(cards.size()).map(func(n: int) -> float: return Boons.at(n) / maxf(1.0, plain_at[n]))
	check(cards[-1] == 100 and late.all(func(k: float) -> bool: return k > 0.99 and k < 1.3), "cards at levels %s, about when they always came" % [cards])
	Game.siren.ev_volume(0); o.streaks.clear(); check(is_equal_approx(await one.call(HordeManager.Src.PLAYER) / hand, 1.25), "25% more by hand"); check(is_equal_approx(await one.call(HordeManager.Src.TURRET) / tower, 1.25 * 1.3), "and more again from towers"); x0 = GameState.xp; o.boss_down(); check(is_equal_approx((GameState.xp - x0) / boss, 1.25 * 1.45), "a boss gives x%.2f" % ((GameState.xp - x0) / boss)); check(is_equal_approx(Boons.bounty_worth(400), 3.8), "the longest bounty x%.1f" % Boons.bounty_worth(400))
	GameState.xp = end; await steps(3); check(o.level == 100 and is_equal_approx(p.weapons.damage_mult(), 1.0 + 29.0 * Boons.DAMAGE + 70.0 * Boons.BEYOND) and is_equal_approx(Boons.vigor(), 1.0 + 29.0 * Boons.HEALTH + 70.0 * Boons.BEYOND), "level 100 hits x%.2f, %d health" % [p.weapons.damage_mult(), p.max_hp])
	# A friend who brings less changes nothing, one who brings more lifts everybody.
	garden(400, {"quick_learner": 2, "longer_road": 1}); await start(); o = Game.boons; check(Boons.top() == 35, "a small stalk: %d" % Boons.top()); check(not Talents.lend({"quick_learner": 1, "drill": 5}) and not Talents.has("drill"), "a friend's drill stays home")
	check(Talents.lend({"longer_road": 3, "quick_learner": 1}) and Boons.top() == 45 and is_equal_approx(Boons.mult(&"xp"), 1.10), "the best of each: level %d, x%.2f" % [Boons.top(), Boons.mult(&"xp")]); Boons.always = false
	# The boards: every win counts, one without talents on both.
	check(Records.current().talents == true, "the record knows of talents"); garden(0); await start(); check(Records.current().talents == false, "and of none")

func _page() -> void:
	RunFlow.leave(); await secs(1.0); garden(29); var m: MainMenu = get_tree().current_scene.menu; m.go("talents"); await secs(0.6)
	var page: TalentPage = m._page.get_children().filter(func(c: Node) -> bool: return c is TalentPage)[0]; check(page.pods.size() == Talents.all.size(), "%d pods" % page.pods.size()); check(is_equal_approx(page.zoom, page.fit()), "it opens on the whole tree")
	var all_in := page.pods.all(func(q: TalentPage.TalentPod) -> bool: return Rect2(Vector2.ZERO, page.size).has_point(page.to_screen(q.position + q.size * 0.5))); check(all_in, "all of it in the window")
	# From afar a click flies closer, up close it plants.
	var pod := page.by["steady_hands"]; pod.pressed.emit(); check(Talents.planted() == 0, "from afar nothing is planted by mistake %s" % Talents.garden()); await secs(1.0); check(not page.far() and Rect2(Vector2.ZERO, page.size).has_point(page.to_screen(pod.position)), "it flies there (%.2f)" % page.zoom)
	pod.pressed.emit(); check(Talents.rank("steady_hands") == 1 and Talents.left() == 25, "a click plants"); page.take_back(pod); check(Talents.planted() == 0, "a right click takes back"); pod.pressed.emit()
	page.dig_b.pressed.emit(); check(Talents.planted() == 4, "digging up asks first"); page.dig_b.pressed.emit(); check(Talents.planted() == 0, "then digs")
	var spot := Vector2(500, 400); var under := page.to_world(spot); page.zoom_by(1.2, spot); page.at = page.to; page.zoom = page.want; check(under.distance_to(page.to_world(spot)) < 60.0, "zooms where you point")
	for k in 30: page.zoom_by(1.3)
	check(is_equal_approx(page.want, TalentPage.NEAR), "in as far as %.2f" % page.want)
	for k in 40: page.zoom_by(0.7)
	check(is_equal_approx(page.want, page.fit()), "out to the whole tree")
	for br in Talents.branches: if br.id != "trunk": page.fly(br.id); var r := Rect2(Vector2.ZERO, page.size); page.at = page.to; page.zoom = page.want; var of_it := page.pods.filter(func(q: TalentPage.TalentPod) -> bool: return q.data.branch == br.id); var seen := of_it.filter(func(q: TalentPage.TalentPod) -> bool: return r.has_point(page.to_screen(q.position + q.size * 0.5))); check(of_it[0] in seen and seen.size() >= of_it.size() * 0.7, "%s: %d of %d in the window, its first one too" % [br.name, seen.size(), of_it.size()])
	var clash := 0
	for x in page.pods: for y in page.pods: if x != y and (x.position + x.size * 0.5).distance_to(y.position + y.size * 0.5) < (x.size.x + y.size.x) * 0.5 + 4.0: clash += 1; note("%s on %s" % [x.data.id, y.data.id])
	check(clash == 0, "no pod on top of another"); m.go(""); await secs(0.4); check(m._nav.all(func(q: Control) -> bool: return q.visible), "back in the menu")
