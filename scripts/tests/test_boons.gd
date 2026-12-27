extends PlayKit
## Levels and the health they give, grades and what the cards say about them. Boons: the deal, picking by hand, by itself, by vote and with real keys, rerolls, saving, and every single boon doing
## what its card says.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_boons.tscn -- --test [--map=ring] [--only=deal,pick,...]
var o: Boons

func _init() -> void: Boons.always = true

## A lucky kill pays five times as much and would upset every count of coins. Only the card about luck gets it back.
var _luck: Array = []
func play() -> void:
	for k in 5: _luck.append(DB.tiers[k].lucky); DB.tiers[k].lucky = 0.0
	if want("deal"): _deal()
	if want("grades"): _grades()
	if want("levels"): await _levels()
	if want("xp"): await _xp()
	if want("pick"): await _pick()
	if want("afk"): await _afk()
	if want("keys"): await _keys()
	if want("vote"): await _vote()
	if want("each"): await _each()
	if Game.arg("only") == "thorns": await begin(5); o.next = Boons.CARDS_AT.size(); wake(); p.teleport(ground(10, 20)); await _thorns()
	if want("save"): await _save()

## The kit always starts in the canyon; this one goes where --map says.
func fresh(goal := 1_000_000, seed_value := 77) -> void:
	RunFlow.start(seed_value, goal, StringName(Game.arg("map", "canyon")))
	await steps(4); grab(); Game.hud.guide.off = true; await steps(6)
	if String(GameState.map) != Game.arg("map", "canyon"): check(false, "on the map asked for, not %s" % GameState.map)
func begin(seed_value := 77) -> void:
	RunSave.erase(); await fresh(1_000_000, seed_value); o = Game.boons; o._quiet = 0.0
func bar(n: int) -> void: GameState.xp = Boons.at(n); GameState.kills = maxi(GameState.kills, GameState.mile(Boons.LEVELS[Boons.CARDS_AT[n] - 1])); GameState._next_ms = 99
func near(a: float, b_: float, tol := 0.02) -> bool: return absf(a - b_) <= maxf(absf(b_) * tol, 0.0001)

# ---------------------------------------------------------------- the deal

## These look at the moment, and test_replay tries them in one.
const REPLAY: Array[String] = ["loud_and_proud", "night_club", "hop_shot", "rooted", "last_word", "opening_line", "blowback", "heavy_landing", "last_bang", "hot_hands", "seconds_please"]
func _deal() -> void:
	Boons.load_data()
	var ids := {}; var bad := []; var glyph := Glyphs._build("no such glyph").hash()
	for d in Boons.all:
		ids[d.id] = true
		if not d.rarity in ["common", "rare", "epic"] or not (d.has("mul") or d.has("add")) or not String(d.text).ends_with(".") or RegEx.create_from_string("[0-9]").search(Boons.text(d.id)) == null: bad.append(d.id)
		for g: String in [d.icon, d.get("mark", "star")]: if Glyphs._build(g).hash() == glyph and g != "star": bad.append(g)
	check(ids.size() == Boons.all.size() and ids.size() >= 45 and bad.is_empty(), "%d boons, each with a sentence, a number, an effect and a drawn icon %s" % [ids.size(), bad])
	var a := Boons.deal(77); var hands := {}; var dup := 0; var early := 0; var same_cat := 0
	check(a == Boons.deal(77), "seed 77 deals the same cards twice")
	for sd in 60:
		var r := Boons.deal(sd + 1); hands[str(r[0][0])] = true; var seen := {}
		for n in r[0].size():
			var cats := {}
			for id: String in r[0][n]:
				if seen.has(id): dup += 1
				seen[id] = true; cats[Boons.by_id[id].cat] = true
				if int(Boons.by_id[id].get("from", 0)) > n: early += 1
			if cats.size() < 3: same_cat += 1
	check(hands.size() > 50 and dup == 0 and early == 0 and same_cat == 0, "60 seeds: %d different first hands, %d repeats, %d too early, %d hands about one thing" % [hands.size(), dup, early, same_cat])
	check(Boons.majority({1: 2, 2: 0}) == 0 and Boons.majority({1: 2, 2: 2, 3: 0}) == 2 and Boons.majority({1: 1}) == 1, "majority wins, a tie goes to the first card dealt")
	var sup := 1.0
	for d in Boons.all: sup *= float(Boons.effect(d.id, 3).mul.get("supply", 1.0))
	check(sup <= 1.4, "all boons together call %d%% more zombies" % roundi((sup - 1.0) * 100.0))

# ---------------------------------------------------------------- grades

## Every card at every grade: stronger than before, inside its limits, and its sentence says the very numbers the game uses.
func _grades() -> void:
	Boons.load_data(); var hands := range(Boons.CARDS_AT.size()).map(func(n: int) -> int: return Boons.grade_of(n))
	check(hands == [1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3], "hands at levels %s are of grade %s" % [Boons.CARDS_AT, hands])
	var same := []; var weak := []; var wild := []; var lies := []; var silent := []; var num := RegEx.create_from_string("[0-9]+(\\.[0-9]+)?")
	for d in Boons.all:
		var last := {}; var bad: Array = d.get("bad", [])
		for g in [1, 2, 3]:
			var e := Boons.effect(d.id, g); var said := Boons.text(d.id, g); var told := num.search_all(said).map(func(m: RegExMatch) -> float: return m.get_string().to_float())
			if said.contains("{") or said.contains("}"): lies.append("%s: %s" % [d.id, said])
			for kind: String in ["mul", "add"]:
				if e[kind].size() != d.get(kind, {}).size(): lies.append(d.id)
				for k: String in e[kind]:
					var v: float = e[kind][k]; var raw := float(d[kind][k]); var far := absf(v - 1.0) if kind == "mul" else v
					if g == 1 and not is_equal_approx(v, raw): same.append(k)
					# The number a reader sees, as a plain number or in percent.
					var sees: Array[float] = [v, far * 100.0]
					if not sees.any(func(x: float) -> bool: return told.any(func(y: float) -> bool: return absf(x - y) < 0.001)): lies.append("%s %s %s: %s" % [d.id, k, v, said])
					if v <= 0.0 or not is_finite(v) or (kind == "mul" and ((raw < 1.0) != (v < 1.0) or v < Boons.LEAST.get(k, 0.1) - 0.0001)) or v > Boons.MOST.get(k, INF) + 0.0001: wild.append("%s %s" % [k, v])
					if kind == "add" and raw >= 1.0 and v != floorf(v): wild.append("%s %s is no whole number" % [k, v])
					# Better every time; only a floor may stop it. The bad side never outgrows the good one.
					if g > 1 and not k in bad:
						var better: bool = v < last[k] if k == "gun_pop" or raw < 1.0 and kind == "mul" else v > last[k]
						if not better and not (is_equal_approx(v, last[k]) and (is_equal_approx(v, Boons.LEAST.get(k, -1.0)) or is_equal_approx(v, Boons.MOST.get(k, -1.0)))): weak.append("%s %d" % [k, g])
					if g > 1 and k in bad and absf(v - 1.0) > absf(raw - 1.0) * Boons.BAD[g - 1] + 0.006: weak.append("%s is too mean" % k)
					last[k] = v
		if d.cat == "trade" and bad.is_empty(): silent.append(d.id)
	check(same.is_empty(), "grade I is what the data says %s" % [same]); check(weak.is_empty(), "every grade is stronger than the one before %s" % [weak]); check(wild.is_empty(), "nothing goes past its floor or cap %s" % [wild])
	check(lies.is_empty(), "every sentence says the true number at every grade %s" % [lies]); check(silent.is_empty(), "every trade names its bad side %s" % [silent])
	check(Boons.text("rubber_bullets", 1).contains("1 more zombean ") and Boons.text("rubber_bullets", 2).contains("2 more zombeans ") and Boons.text("party_poppers", 3).contains("3rd") and Boons.text("party_poppers", 1).contains("6th"), "one zombean, two zombeans; every 6th, every 3rd")
	for id: String in ["hair_trigger", "party_poppers", "thick_skin", "bulk_buyer", "glass_cannon"]: note("%s | %s | %s" % [Boons.text(id, 1), Boons.text(id, 2), Boons.text(id, 3)])
	# Cards on top of a full beanstalk still do what they say. Only a twisted seed on top of both meets the last floor.
	var low := []; var grown := {}
	for t: Dictionary in Talents.all: for k: String in t.get("mul", {}): grown[k] = grown.get(k, 1.0) * (1.0 + float(t.mul[k]) * int(t.ranks))
	for k: String in Boons.FLOOR:
		var x: float = minf(1.0, grown.get(k, 1.0))
		for d in Boons.all: if d.get("mul", {}).has(k): x *= minf(1.0, Boons.effect(d.id, 3).mul[k])
		if x < Boons.FLOOR[k] - 0.0001: low.append("%s %.3f" % [k, x])
	check(low.is_empty(), "cards and talents together stay above the last floor %s" % [low])

# ---------------------------------------------------------------- levels

func _levels() -> void:
	await fresh(); var L := range(1, 31).map(func(l: int) -> int: return Boons.need(l)); var gaps := range(1, L.size()).map(func(i: int) -> int: return L[i] - L[i - 1])
	check(L.size() == 30 and L[0] == 0 and range(2, gaps.size()).all(func(i: int) -> bool: return gaps[i] >= gaps[i - 1]), "30 levels, every step at least as long as the one before %s" % [gaps])
	check(Boons.CARDS_AT.map(func(l: int) -> int: return Boons.LEVELS[l - 1]) == [1_000, 2_500, 7_500, 15_000, 35_000, 60_000, 100_000, 150_000, 250_000, 400_000, 700_000], "old saves turn kills into levels as they always did")
	for goal: int in [10_000, 50_000, 300_000, 1_000_000, 5_000_000]:
		await fresh(goal, 5); o = Game.boons; o.next = Boons.CARDS_AT.size(); var ok := o.level == 1 and is_equal_approx(p.max_hp, 100.0); var at := []
		for l in range(2, 31):
			at.append(Boons.need(l)); ok = ok and at[-1] > Boons.need(l - 1) and true and Boons.level_of(at[-1] - 1) == l - 1 and Boons.level_of(at[-1]) == l and Boons.progress(at[-1]) < 0.001 or (ok and l == 30 and Boons.progress(at[-1]) == 1.0)
		ok = ok and Boons.level_of(at[-1] * 9) == 30
		check(ok, "a run to %s: level 30 at %s, and no further %s" % [UI.commas(goal), UI.commas(at[-1]), at])
	await begin(); o.next = Boons.CARDS_AT.size(); var told := []; o.leveled.connect(func(l: int, by: float) -> void: told.append([l, roundi(by)]))
	p.hp = 40.0; p._regen_wait = 1e6; GameState.xp = L[1] - 1; await steps(3); check(o.level == 1 and p.max_hp == 100.0 and told.is_empty(), "a little short of it nothing happens")
	GameState.xp = L[1]; await steps(3); check(near(p.weapons.damage_mult(), 1.025) and o.level == 2 and near(p.max_hp, 102.0) and near(p.hp, 42.0) and told == [[2, 2]], "level 2: %d of %d health, the new part filled %s" % [p.hp, p.max_hp, told])
	var table := []
	for l: int in [10, 20, 30]: GameState.xp = L[l - 1]; await steps(3); table.append(roundi(p.max_hp))
	check(table == [118, 138, 158] and near(p.hp, 98.0), "health at 10, 20 and 30: %s, and the wounds are still there (%d)" % [table, p.hp])
	p.set_gear("vest", 1); check(near(p.max_hp, 208.0), "a vest comes on top: %d" % p.max_hp); p.set_gear("vest", 0)
	GameState.xp = 0.0; await steps(3); p.hp = p.max_hp; p._regen_wait = 0.0; p._safe_t = 0.0; p.call("_go_down"); GameState.xp = L[4]; await steps(3); check(p.downed and p.hp == 0.0 and near(p.max_hp, 108.0), "a level does not get anybody up"); p.revive(); check(near(p.hp, 54.0), "but counts once they stand")
	# Somebody who joins late gets the state first and the kills after it, see NetworkManager.apply_snapshot.
	await begin(); o.next = Boons.CARDS_AT.size(); GameState.xp = L[11]; await steps(3); o.ev_taken("hair_trigger", 0, "hand"); o.ev_taken("thick_skin", 4, "hand"); var snap := bytes_to_var(var_to_bytes(Net.snapshot())) as Dictionary
	await fresh(); o = Game.boons; var news := []; o.leveled.connect(func(l: int, _by: float) -> void: news.append(l)); Net.apply_snapshot(snap); await steps(4)
	check(o.level == 12 and near(p.max_hp, 122.0) and near(p.hp, p.max_hp) and news.is_empty(), "joining late: level %d and %d health at once, without a fanfare" % [o.level, p.max_hp])
	check(o.taken == ["hair_trigger", "thick_skin"] and o.grades == [1, 2] and near(Boons.mult(&"hurt"), Boons.effect("thick_skin", 2).mul.hurt), "and the crew's cards with their grades: %s %s" % [o.taken, o.grades])
	GameState.xp = L[12]; await steps(3); check(news == [13], "the next level is news")
	# A run from before there were grades and levels.
	var old: Dictionary = snap.sys[&"boons"]; old.erase("grades"); await fresh(); o = Game.boons; Net.apply_snapshot(snap); await steps(4)
	check(o.taken.size() == 2 and o.grade(0) == 1 and o.grade(1) == 1 and near(Boons.mult(&"hurt"), 0.75) and o.level == 12, "an old save: its cards are grade I")
	o.ev_taken("light_feet", 9, "hand"); check(o.grades.size() == 3 and o.grade(1) == 1 and o.grade(2) == 3 and near(Boons.mult(&"walk"), Boons.effect("light_feet", 3).mul.walk), "a card taken after that keeps its own grade")
	var cards := BoonScreen.CARD * Vector2(3, 1); check(cards.x * cards.y < 330.0 * 3.0 * 214.0 * 0.45, "three cards take %d%% of the room they took" % roundi(cards.x * cards.y / (330.0 * 3.0 * 214.0) * 100.0))
	# Saved before there was experience: the level the kills had made, and nothing is missing from the list.
	await begin(); o.next = Boons.CARDS_AT.size(); GameState.kills = 60_000; Net.run_sync._apply_live(Net.run_sync._live().slice(0, 9), false)
	await steps(3); check(o.level == 16, "60,000 kills in an old save are level 16 (%d)" % o.level)

## Every kind gives its own experience, more once it is tougher, more by hand, and more the longer the bounty lasts.
func _xp() -> void:
	await begin(); o.next = Boons.CARDS_AT.size(); p.max_hp = 1e8; p.hp = 1e8; Game.siren.ev_volume(0)
	var one := func(t: int, src: int) -> float:
		h.clear(); await steps(2); var was := GameState.xp; h.damage(h.spawn(t, 30.0, -30.0), 1e9, 0, src, 1 if src == HordeManager.Src.PLAYER else 0); await steps(1); return GameState.xp - was
	var got := []
	for t in 5: o.streaks.clear(); got.append(await one.call(t, HordeManager.Src.PLAYER))
	check(range(5).all(func(t: int) -> bool: return near(got[t], o.xp_of(h, t) * HordeManager.KILLS[t])) and range(1, 5).all(func(t: int) -> bool: return got[t] > got[t - 1] * 1.4), "five kinds, five worths: %s" % [got.map(func(x: float) -> int: return roundi(x))])
	o.streaks.clear(); var village: float = await one.call(0, HordeManager.Src.TURRET); check(near(village, got[0] * Boons.XP_VILLAGE) and o.streaks.is_empty(), "a tower's kill gives %d%% and starts no bounty" % roundi(village / got[0] * 100.0))
	h._hp_mult = 4.0; o._tough_t = 0.0; o.streaks.clear(); var tough: float = await one.call(0, HordeManager.Src.PLAYER); check(near(tough / got[0], 2.0, 0.05), "four times the health, twice the experience (x%.2f)" % (tough / got[0])); h._hp_mult = 1.0; o._tough_t = 0.0
	# The bounty
	await begin(); o.next = Boons.CARDS_AT.size(); p.max_hp = 1e8; p.hp = 1e8; Game.siren.ev_volume(0); o.streaks.clear(); var broken := []; o.broke.connect(func(n: int) -> void: broken.append(n)); var xs := []
	for k in 12:
		xs.append(await one.call(0, HordeManager.Src.PLAYER)); await secs(1.2)
	check(int(o.bounty()[0]) == 12 and broken.is_empty() and near(xs[0], xs[8]) and near(xs[9] / xs[0], 1.25), "a kill every 1.2 s keeps it going: x%.2f from the tenth on" % (xs[9] / xs[0]))
	check(Game.hud.bounty.visible and Game.hud.bounty.words == "12 x1.25 EXP", "the bar says so (%s)" % Game.hud.bounty.words)
	await one.call(0, HordeManager.Src.PLAYER); await secs(1.42); var still := broken.is_empty(); await one.call(0, HordeManager.Src.TURRET); await secs(0.15); check(still and broken == [13] and int(o.bounty()[0]) == 0, "1.5 s without a kill of one's own breaks it, a tower does not save it %s" % [broken])
	check(Game.hud.bounty.words == "Bounty broke at 13", "and the bar says that too (%s)" % Game.hud.bounty.words); check(near(await one.call(0, HordeManager.Src.PLAYER), xs[0]), "after that it starts again")
	check([0, 9, 10, 25, 60, 150, 400, 99999].map(func(n: int) -> float: return Boons.bounty_mult(n)) == [1.0, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 3.0], "up to three times as much")
	# A boss
	var l := o.level; var half := (Boons.need(l + 1) - Boons.need(l)) * Boons.XP_BOSS; var was := GameState.xp; o.boss_down(); check(near(GameState.xp - was, half), "a boss is half a level")
	# Level and guns
	GameState.xp = Boons.need(30); await steps(3); check(near(p.weapons.damage_mult(), 1.0 + 29.0 * Boons.DAMAGE) and near(Game.gadgets._mult(1), 1.0 + 29.0 * Boons.DAMAGE), "level 30 hits x%.2f" % p.weapons.damage_mult())

# ---------------------------------------------------------------- picking

func _pick() -> void:
	await begin(); bar(0); GameState.xp -= 1; await secs(0.3)
	check(o.offer.is_empty(), "nothing at %d kills" % GameState.kills)
	bar(0); await secs(0.2); var first := o.offer.duplicate()
	check(first.size() == 3 and first == Array(Boons.deal(77)[0][0]), "three cards at 1,000 kills: %s" % [first])
	check(not get_tree().paused and not Game.hud.any_open() and p.can_act(), "and the fight goes on")
	cmd(&"boons", &"cmd_pick", [3, 1]); cmd(&"boons", &"cmd_pick", [0, 7]); cmd(&"boons", &"cmd_pick", [0, -1]); await steps(2)
	check(o.taken.is_empty() and o.offer == first, "a late click for another hand, or card 8, picks nothing")
	Economy.bank.usd = 10; cmd(&"boons", &"cmd_reroll", [0]); await steps(2)
	check(o.offer == first and Economy.bank.usd == 10, "no coins, no new cards")
	Economy.bank.usd = 1000; cmd(&"boons", &"cmd_reroll", [0]); await steps(2); var second := o.offer.duplicate()
	check(second.size() == 3 and not second.any(func(x: String) -> bool: return x in first) and Economy.bank.usd == 1000 - Boons.reroll_price(0), "new cards for $%d: %s" % [Boons.reroll_price(0), second])
	cmd(&"boons", &"cmd_reroll", [0]); await steps(2)
	check(o.offer == second and Economy.bank.usd == 1000 - Boons.reroll_price(0), "only once")
	cmd(&"boons", &"cmd_pick", [0, 1]); await steps(2)
	check(o.taken == [second[1]] and o.offer.is_empty(), "card 2 is taken: %s" % [o.taken])
	bar(1); o._hush(); await secs(3.0); check(o.offer.is_empty(), "a boss or a Siren level goes first")
	await secs(3.5); check(not o.offer.is_empty(), "then the next cards come")
	cmd(&"boons", &"cmd_pick", [1, 0]); await steps(2)
	o._quiet = 0.0; bar(2); s.ev_level(2); await secs(1.0); check(o.offer.is_empty(), "a real Siren level holds them back"); await secs(6.0); check(o.offer_n == 2 and not o.offer.is_empty(), "for a moment only")
	cmd(&"boons", &"cmd_pick", [2, 0]); await steps(2); o._quiet = 0.0; bar(3); Game.bosses.spawn_miniboss("hulk"); await secs(1.0); check(o.offer.is_empty(), "and so does a mini-boss")
	o._quiet = 0.0; await steps(3); o._quiet = 0.0; GameState.kills = 999_000; GameState.xp = Boons.need(30)
	for n in range(3, 11):
		await until(func() -> bool: return not o.offer.is_empty(), 8.0); cmd(&"boons", &"cmd_pick", [o.offer_n, 0]); await steps(2); o._quiet = 0.0
	await secs(1.0); var u := {}
	for id in o.taken: u[id] = true
	check(o.taken.size() == 11 and u.size() == 11 and o.offer.is_empty(), "11 hands, 11 different boons, then no more"); check(o.grades == [1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3], "each remembers its grade: %s" % [o.grades])
	await fresh(10_000, 5); o = Game.boons; o._quiet = 0.0; GameState.xp = Boons.at(0) - 1; await secs(0.2); var none := o.offer.is_empty(); GameState.xp = Boons.at(0); await secs(0.2)
	check(none and not o.offer.is_empty(), "a run to 10,000 offers the first at 10 kills"); check(Boons.mult(&"gun_rate") == 1.0 and o.taken.is_empty(), "a new run starts without boons")

func _afk() -> void:
	await begin(); bar(0); await secs(24.0); check(not o.offer.is_empty() and o.taken.is_empty(), "24 s without a touch: the cards still wait")
	await secs(1.6); check(o.taken.size() == 1 and o.offer.is_empty(), "after 25 s they pick by themselves: %s" % [o.taken])
	check(not o.taken.is_empty() and Boons.by_id[o.taken[0]].cat != "trade", "and never a risky one")
	bar(1); await secs(20.0); var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.pressed = true; o._input(e); await secs(20.0)
	check(not o.offer.is_empty() and o.taken.size() == 1, "somebody at the keys: 40 s and still waiting"); await secs(6.0); check(o.taken.size() == 2, "25 s after the last touch it picks")

func key(code: Key, on: bool, alt := false) -> void:
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = on; e.alt_pressed = alt; Input.parse_input_event(e)
func pad(bt: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = bt; e.pressed = on; e.pressure = 1.0 if on else 0.0; Input.parse_input_event(e)
func _keys() -> void:
	await begin(); p.virtual_input = false; p.weapons.give("pump"); await secs(0.6); bar(0); await secs(0.2); var had := p.weapons.current_id(); var cards := o.offer.duplicate()
	key(KEY_ALT, true); await steps(2); key(KEY_2, true, true); await steps(3); key(KEY_2, false, true); await steps(3); key(KEY_ALT, false); await secs(0.5)
	check(o.taken == [cards[1]], "Alt and 2 take card 2: %s" % [o.taken]); check(p.weapons.current_id() == had, "and the gun in hand stays (%s)" % had)
	o._quiet = 0.0; bar(1); await secs(0.2); var other := (KEY_0 + DB.weapon("pistol").slot) as Key
	key(other, true); await steps(3); key(other, false); await secs(0.7)
	check(o.taken.size() == 1 and not o.offer.is_empty(), "the number alone picks nothing"); check(p.weapons.current_id() != had, "it still changes the gun: %s to %s" % [had, p.weapons.current_id()])
	Economy.bank.usd = 5000; cards = o.offer.duplicate(); key(KEY_ALT, true); await steps(2); key(KEY_4, true, true); await steps(3); key(KEY_4, false, true); key(KEY_ALT, false); await steps(3)
	check(o.rerolled and o.offer != cards, "Alt and 4 deal new cards")
	Pad.use(true); cards = o.offer.duplicate(); var building := p.build_mode
	pad(JOY_BUTTON_BACK, true); await steps(3); pad(JOY_BUTTON_DPAD_UP, true); await steps(3); pad(JOY_BUTTON_DPAD_UP, false); await steps(2); pad(JOY_BUTTON_BACK, false); await steps(4)
	check(o.taken.size() == 2 and o.taken[1] == cards[1] and p.build_mode == building, "controller: Back and D-pad up take card 2, and build mode stays shut")
	Pad.use(false); p.virtual_input = true

# ---------------------------------------------------------------- the crew

func friend(on := true) -> void:
	Net.online = on
	if on: Net.roster[1] = Net._me(1); Net.roster[77] = {"name": "Friend", "color": 1, "ready": true, "slot": 2, "in_run": true}
	else: Net.roster.erase(77)
	Net.peers_changed.emit()
func says(peer: int, n: int, k: int) -> void: var was := Net.cmd_sender; Net.cmd_sender = peer; o.cmd_pick(n, k); Net.cmd_sender = was
func _vote() -> void:
	await begin(); friend(); bar(0); await secs(0.2); var c := o.offer.duplicate()
	says(1, 0, 2); await secs(1.0); check(o.taken.is_empty() and o.votes == {1: 2}, "two players: one vote waits for the other"); says(99, 0, 0); check(not o.votes.has(99), "a stranger has no vote")
	says(77, 0, 2); await steps(2); check(o.taken == [c[2]], "both want card 3: taken at once")
	o._quiet = 0.0; bar(1); await secs(0.2); c = o.offer.duplicate(); says(77, 1, 2); says(1, 1, 1); await steps(2)
	check(o.taken.size() == 2 and o.taken[1] == c[1], "one each for 2 and 3: a tie, the seed's order gives card 2")
	o._quiet = 0.0; bar(2); await secs(0.2); c = o.offer.duplicate(); says(77, 2, 1); await secs(14.0); check(o.taken.size() == 2, "14 s: still open")
	says(77, 2, 2); await secs(1.5); check(o.taken.size() == 3 and o.taken[2] == c[2], "after 15 s the votes that came count, also a changed mind")
	o._quiet = 0.0; bar(3); await secs(16.0); check(o.taken.size() == 3 and not o.offer.is_empty(), "nobody voted: the cards wait"); await secs(10.0); check(o.taken.size() == 4, "until everybody was idle for 25 s")
	o._quiet = 0.0; bar(4); await secs(0.2); c = o.offer.duplicate(); says(1, 4, 0); friend(false); await steps(3); check(o.taken.size() == 5 and o.taken[4] == c[0], "a friend who leaves does not hold up the vote")

# ---------------------------------------------------------------- saving

func _save() -> void:
	Game.args["save"] = "1"; RunSave.erase(); await begin(); bar(1); o.next = 1; o.ev_taken("glass_cannon", 0, "hand"); o.ev_taken("thick_planks", 5, "hand"); await steps(2); var w := lay_wall(); o._quiet = 0.0
	await until(func() -> bool: return not o.offer.is_empty(), 3.0); Economy.bank.usd = 9000; cmd(&"boons", &"cmd_reroll", [1]); await secs(2.0)
	var was := o.net_state(); var hp := p.max_hp; var wall := w.hp; var uid := w.uid
	Game.hud.open_pause(); await steps(3); RunSave._join(); var ok := RunSave.save_now(); RunSave._join(); note("saved: %s %s" % [ok, RunSave.blocked()])
	RunFlow.leave(); await secs(1.0); check(Boons.mult(&"gun_damage") == 1.0, "the menu knows no boons")
	RunFlow.resume(); await steps(8); grab(); o = Game.boons; Game.hud.close_all(); var now := o.net_state(); was.t = now.t
	check(now == was and o.grades == [1, 2] and near(Boons.mult(&"wall_hp"), 1.75), "loaded: same boons of the same grades, same cards, rerolled as before\n      %s\n      %s" % [was, now])
	check(Boons.mult(&"gun_damage") == 1.5 and near(p.max_hp, hp) and near(b.buildings[uid].hp, wall) and near(b.buildings[uid].ratio(), 1.0), "and they work: %d health, wall %d of %d" % [p.max_hp, b.buildings[uid].hp, b.buildings[uid].max_hp()])
	cmd(&"boons", &"cmd_pick", [1, 0]); await steps(2); check(o.taken.size() == 3, "the cards that waited can be picked"); var next_hand: Array = Boons.deal(77)[0][2]
	o._quiet = 0.0; bar(2); await secs(0.3); check(Array(o.offer) == next_hand, "and the next ones are still the seed's"); RunSave.erase(); Game.args.erase("save")

# ---------------------------------------------------------------- every boon

const Z := -26.0
func lay_wall() -> Building: return b.place_free("wood_wall", b.snap(Vector3(0, 0, -14), "wood_wall", 0))
## Takes these boons and no others, the way the game does it.
func have(ids: Array, g := 1) -> void:
	var walls := Boons.mult(&"wall_hp"); o.taken.assign(ids); o.grades.resize(ids.size()); o.grades.fill(g); o.times.resize(ids.size())
	o._sum(); o._spread(Boons.mult(&"wall_hp") / walls); o._pops.clear(); o._shot = 0; o._jack = 0; await steps(3)
## What fn says without and with a boon.
func both(id: String, fn: Callable) -> Array:
	await have([]); var x: Variant = await fn.call(); await have([id]); var y: Variant = await fn.call(); await have([]); return [x, y]
func ratio(id: String, fn: Callable, want_: float, tol := 0.02) -> bool:
	var r := await both(id, fn); var got := float(r[1]) / float(r[0]) if float(r[0]) != 0.0 else INF
	return check(near(got, want_, tol), "%s: %s to %s, x%.2f" % [_say(id), snappedf(r[0], 0.01), snappedf(r[1], 0.01), got])
func more(id: String, fn: Callable, want_: float, tol := 0.02) -> bool:
	var r := await both(id, fn); return check(near(float(r[1]) - float(r[0]), want_, tol), "%s: %s to %s" % [_say(id), snappedf(r[0], 0.01), snappedf(r[1], 0.01)])
func _say(id: String) -> String: _done[id] = true; return "%s (%s)" % [Boons.by_id[id].name, Boons.text(id)]
var _done := {}
func clean() -> void: h.clear(); await steps(3)
## Shoots once along a row of zombies. Health each of them lost.
func shot(gun: String, at: Array[Vector3], t := 0) -> Array[float]:
	h.clear(); await steps(2); p.teleport(ground(0, Z)); await steps(3); var ids: Array[int] = []; var out: Array[float] = []
	for q in at: ids.append(still(t, q.x, Z + q.z))
	await steps(4); var to := h.pos_of(ids[0]) + Vector3.UP * 0.4 - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); await steps(2)
	p.weapons.aim = 1.0; p.weapons._bloom = 0.0; seed(3); p.weapons._hitscan(DB.weapon(gun), p.eye_pos(), Color.WHITE)
	for i in ids: out.append(1e6 - h.hp[i])
	_ids = ids; return out
var _ids: Array[int] = []
func sum(a: Array) -> float: return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0)
## Lying around right now: coins, or rare parts.
func lying(gold: bool) -> float:
	var l := Game.loot; var x := 0.0
	for i in l.amount.size(): if l.state[i] != 0 and (l.res[i] == 0) == gold: x += l.amount[i]
	return x
func coins(what: Callable) -> float: var x := lying(true); what.call(); return lying(true) - x

## A runner locked in a pen of walls bites its way out, for four seconds.
func _thorns() -> void:
	var pen: Array[Building] = []
	for k in 6:
		for side: int in [-1, 1]:
			pen.append(b.place_free("wood_wall", b.snap(Vector3(-10.0 + k * 4.0, 0, -34.0 + side * 10.0), "wood_wall", 0)))
			pen.append(b.place_free("wood_wall", b.snap(Vector3(side * 10.0, 0, -44.0 + k * 4.0), "wood_wall", 2), 2))
	await secs(1.0)
	var r := await both("rose_garden", func() -> float:
		await clean(); var i := h.spawn(1, 0, -34); h.hp[i] = 9000.0
		for x in pen: x.hp = 1e6
		await until(func() -> bool: return not h.attacked.is_empty(), 15.0); h.hp[i] = 9000.0; var bites := 0
		for k in 240:
			await steps(1); bites += int(not h.attacked.is_empty())
		note("%d bites at %s" % [bites, h.pos_of(i)])
		return (9000.0 - h.hp[i]) / Boons.full(h, i) / 4.0 * 240.0 / maxf(bites, 1.0))
	check(near(r[0], 0.0) and near(r[1], 0.08, 0.15), "%s: %.3f a second" % [_say("rose_garden"), r[1]])
	for x in pen: cmd(&"build", &"cmd_sell", [x.uid])

func _each() -> void:
	await begin(5); o.next = Boons.CARDS_AT.size(); wake(); await clean(); p.max_hp = p._max_hp(); p.hp = p.max_hp; var row: Array[Vector3] = [Vector3(0, 0, -4), Vector3(0, 0, -5.2), Vector3(0, 0, -6.4), Vector3(0, 0, -7.6), Vector3(0, 0, -8.8)]
	# Guns
	await more("long_nails", func() -> float: return float((await shot("pistol", row)).filter(func(x: float) -> bool: return x > 0.5).size()), 2.0)
	await ratio("hair_trigger", func() -> float: return p.weapons.fire_rate(DB.weapon("pistol")), 1.12)
	await ratio("head_case", func() -> float: return p.weapons._dmg(DB.weapon("pistol"), 5, true), 1.5)
	var close: Array[Vector3] = [Vector3(0, 0, -2.2)]; var n := DB.weapon("pump").pellets
	await ratio("bird_shot", func() -> float: return sum(await shot("pump", close, 4)), (n + 3.0) / n, 0.08)
	var side: Array[Vector3] = [Vector3(0, 0, -5), Vector3(4, 0, -6)]
	var r := await both("rubber_bullets", func() -> Array: return await shot("pistol", side)); check(r[0][1] == 0.0 and r[1][1] > 0.0 and near(r[1][1], DB.weapon("pistol").dmg * 0.6, 0.05), "%s: the zombie beside loses %.1f, then %.1f" % [_say("rubber_bullets"), r[0][1], r[1][1]])
	r = await both("hot_lead", func() -> float: await shot("pistol", close); return h.burn_t[_ids[0]]); check(r[0] == 0.0 and near(r[1], 4.0, 0.05), "%s: burns %.1f s" % [_say("hot_lead"), r[1]])
	r = await both("cold_lead", func() -> Vector2: await shot("pistol", close); return Vector2(h.slow_v[_ids[0]] if h.slow_t[_ids[0]] > 0.0 else 0.0, h.slow_t[_ids[0]])); check(r[0].x == 0.0 and near(r[1].x, 0.3) and near(r[1].y, 2.0, 0.05), "%s: %.2f for %.1f s" % [_say("cold_lead"), r[1].x, r[1].y])
	r = await both("party_poppers", func() -> Array:
		var out := []
		for k in 12:
			await clean(); var i := still(0, 0, -40); var j := still(0, 1.5, -40); await steps(3)
			h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1); await steps(3); out.append(1e6 - h.hp[j] > 1.0)
		return out)
	check(r[0].count(true) == 0 and r[1].count(true) == 2 and r[1][5] and r[1][11], "%s: pops at %s" % [_say("party_poppers"), range(12).filter(func(k: int) -> bool: return r[1][k]).map(func(k: int) -> int: return k + 1)])
	# Turrets
	await clean(); var tw: Building = b.place_free("watchtower", b.snap(Vector3(10, 0, -8), "watchtower", 0)); var mo: Building = b.place_free("mortar", b.snap(Vector3(-10, 0, -8), "mortar", 0)); var te: Building = b.place_free("tesla", b.snap(Vector3(14, 0, 4), "tesla", 0)); await steps(3)
	var rate := func(x: Building) -> float: var q: TurretRig = Game.turrets._by_uid[x.uid]; Game.turrets._refresh(q); return q.rate * q.boost
	p.teleport(ground(10, 40)); await steps(3); await ratio("oiled_gears", rate.bind(tw), 1.1)
	await ratio("stand_by_me", rate.bind(tw), 1.0); p.teleport(ground(10, 2)); await steps(3); await ratio("stand_by_me", rate.bind(tw), 1.25)
	await ratio("tall_towers", func() -> float: return Game.turrets._by_uid[tw.uid].reach, 1.15)
	r = await both("tall_towers", func() -> Array: return [Game.turrets._by_uid[tw.uid].reach, BuildGhost.reach_of(tw.data)[0][0], BuildBar.stats(tw.data).filter(func(l: Array) -> bool: return l[0] == "Range")[0][1][0]])
	check(r.all(func(l: Array) -> bool: return near(l[0], l[1], 0.01) and l[2] == "%dm" % roundi(l[0])) and r[1][1] > r[0][1] * 1.14, "%s: gun, ring and card agree (%s, then %s)" % [_say("tall_towers"), r[0], r[1]])
	await ratio("fat_shells", func() -> float: return Game.turrets._by_uid[mo.uid].aoe, 1.25)
	await more("long_arcs", func() -> float: return float(Game.turrets._by_uid[te.uid].jumps), 4.0)
	await ratio("last_stand", rate.bind(tw), 1.0); hall().hp = hall().max_hp() * 0.4; await ratio("last_stand", rate.bind(tw), 1.4); hall().hp = hall().max_hp()
	await ratio("overclocked", rate.bind(tw), 1.25)
	# Traps
	for x: Building in [tw, mo, te]: cmd(&"build", &"cmd_sell", [x.uid])
	var sp: Building = b.place_free("spikes", b.snap(Vector3(0, 0, -30), "spikes", 0)); await steps(3)
	await ratio("sharp_spikes", func() -> float: await clean(); var i := still(4, sp.position.x, sp.position.z, 5000.0); await secs(1.0); return 5000.0 - h.hp[i], 1.5, 0.06)
	cmd(&"build", &"cmd_sell", [sp.uid]); await steps(2)
	var pays := func(src: int) -> float: return coins(func() -> void: Game.loot.on_kill(4, ground(30, -30), 0, src, 1))
	await ratio("finders_fee", pays.bind(HordeManager.Src.HAZARD), 1.6); await ratio("finders_fee", pays.bind(HordeManager.Src.PLAYER), 1.0)
	# Walls
	var w := lay_wall(); await steps(2); await ratio("thick_planks", func() -> float: return w.hp, 1.5); await ratio("overclocked", func() -> float: return w.max_hp(), 0.7)
	await _thorns()
	r = await both("living_wood", func() -> float: await clean(); w.hp = w.max_hp() * 0.5; w.last_hurt = b.clock - 10.0; o._wall_t = 0.0; var x := w.hp; await secs(5.05); return (w.hp - x) / w.max_hp() / 5.0); check(near(r[0], 0.0) and near(r[1], 0.02, 0.05), "%s: %.3f a second" % [_say("living_wood"), r[1]])
	# Soldiers
	b.place_free("barracks", b.snap(Vector3(16, 0, 8), "wood_wall", 0)); await secs(8.0); var q := Game.units._squads[0]
	var man := func() -> Soldier: return q.men.filter(func(x: Soldier) -> bool: return x != null)[0]
	await ratio("big_lunch", func() -> float: return man.call().max_hp, 1.8); await ratio("drill_sergeant", func() -> float: return man.call().shot, 1.4); await more("extra_bunk", func() -> float: return float(q.men.size()), 1.0)
	await have(["extra_bunk"]); check(await until(func() -> bool: return not q.men.has(null), 20.0), "and the extra bed fills: %d soldiers" % q.men.size())
	for x: Building in b.of_kind("barracks").duplicate(): cmd(&"build", &"cmd_sell", [x.uid])
	# Zombies
	await more("popcorn", func() -> float: await clean(); var i := still(0, 0, -40); var j := still(1, 1.5, -40); await steps(3); h.damage(i, 1e9); await steps(3); return 1e6 - h.hp[j], DB.tiers[0].hp * 0.4, 0.05)
	await more("bad_lunch", func() -> float: await clean(); var i := still(2, 0, -40); var j := still(3, 2.5, -40); await steps(3); h.damage(i, 1e9); await steps(3); return 1e6 - h.hp[j], 30.0, 0.05)
	var ar := DB.tiers[3].armor; await ratio("rusty_armor", func() -> float: await clean(); var i := still(3, 0, -40); h.damage(i, 100.0); return 1e6 - h.hp[i], (1.0 - ar * 0.5) / (1.0 - ar), 0.05)
	await ratio("wet_socks", func() -> float: await clean(); seed(9); h._own.seed = 9; return h.spd[h.spawn(1, 0, -40)], 0.8); await ratio("wet_socks", func() -> float: await clean(); seed(9); h._own.seed = 9; return h.spd[h.spawn(0, 0, -40)], 1.0)
	var around := func(set_up: Callable, count: Callable) -> int:
		await clean(); var i := still(0, 0, -40); var j: Array[int] = []
		for k in 8: j.append(still(1, cos(k * 0.785) * 1.8, -40 + sin(k * 0.785) * 1.8))
		await steps(3); set_up.call(i); h.damage(i, 1e9); await steps(3); return j.filter(count).size()
	r = await both("wildfire", around.bind(func(i: int) -> void: h.burn(i, 20.0, 5.0), func(i: int) -> bool: return h.burn_t[i] > 0.0)); check(r == [0, 5], "%s: %s" % [_say("wildfire"), r])
	# One spark must not eat the horde: who caught it from a neighbour does not pass it on, unless somebody lights them again.
	await have(["wildfire"]); await clean(); var lane: Array[int] = []
	for k in 12: lane.append(still(0, k * 2.4, -40.0))
	await steps(3); h.burn(lane[0], 20.0, 5.0); h.damage(lane[0], 1e9); await steps(4); check(h.burn_t[lane[1]] > 0.0 and h.caught[lane[1]] == 1, "the neighbour caught it")
	h.damage(lane[1], 1e9); await steps(4); check(h.burn_t[lane[2]] <= 0.0, "and it ends there")
	h.burn(lane[4], 20.0, 5.0, true); h.burn(lane[4], 20.0, 5.0); h.damage(lane[4], 1e9); await steps(4); check(h.burn_t[lane[5]] > 0.0, "lit by somebody it spreads again")
	r = await both("cold_shoulder", around.bind(func(i: int) -> void: h.slow(i, 0.3, 5.0), func(i: int) -> bool: return h.slow_t[i] > 0.0)); check(r == [0, 5], "%s: %s" % [_say("cold_shoulder"), r])
	var hurt := func(fire: bool, ice: bool) -> float:
		await clean(); var i := still(0, 0, -40)
		if fire: h.burn(i, 1.0, 9.0)
		if ice: h.slow(i, 0.3, 9.0)
		h.damage(i, 100.0); return 1e6 - h.hp[i]
	await ratio("thermal_shock", hurt.bind(true, true), 1.6); await ratio("thermal_shock", hurt.bind(true, false), 1.0); await ratio("thermal_shock", hurt.bind(false, true), 1.0)
	# Siren and money
	await ratio("louder_horn", func() -> float: return Game.director.supply(), 1.08); await ratio("group_rate", func() -> float: return float(s.upgrade_cost().usd), 0.85, 0.03)
	await ratio("encore", func() -> float: s.ev_overdrive(true); var x := s.overdrive_cd; s.ev_overdrive(false); return x, 0.6)
	await ratio("golden_touch", pays.bind(HordeManager.Src.PLAYER), 1.15); await ratio("bulk_buyer", func() -> float: return float(b.price("gatling").usd), 0.9, 0.03)
	var hundred := func() -> void:
		for k in 100: h.damage(h.spawn(0, 0, -40), 1e9, 0, HordeManager.Src.TURRET)
	await ratio("jackpot", func() -> float: return coins(hundred), 1.2, 0.04)
	var shop: Building = b.of_kind("armory")[0]; p.teleport(ground(shop.position.x, shop.position.z + 5.0)); await steps(3)
	await ratio("loyalty_card", func() -> float: Economy.bank.usd = 5000; Game.gadgets._pay(1, {"usd": 1000}); return 5000.0 - Economy.bank.usd, 0.75)
	var mats := func() -> float:
		seed(4); var x := lying(true)
		for k in 12000: Game.loot.on_kill(1, ground(30, -30), 0, 0, 1)
		return lying(true) - x - 12000.0 * DB.tiers[1].usd
	for k in 5: DB.tiers[k].lucky = _luck[k]
	await ratio("scrap_nose", mats, 1.6, 0.12)
	for k in 5: DB.tiers[k].lucky = 0.0
	# You
	await clean(); await ratio("spring_heels", func() -> float:
		p.teleport(ground(0, 14)); await secs(0.6); var y := p.global_position.y; var top := y; p.bot_press("jump")
		for k in 80:
			await steps(1); top = maxf(top, p.global_position.y)
		return top - y, 1.45, 0.06)
	await ratio("light_feet", func() -> float: return p.move_mult(), 1.12); await more("vacuum_pants", func() -> float: return p.magnet_radius(), 6.0)
	await ratio("thick_skin", func() -> float: p.hp = p.max_hp; p.take_damage(20.0, &"hit"); return p.max_hp - p.hp, 0.75); p.hp = p.max_hp
	r = await both("porcupine", func() -> float: await clean(); var i := still(0, p.global_position.x + 1.6, p.global_position.z); o._near_t = 0.0; await secs(2.02); p.hp = p.max_hp; return (1e6 - h.hp[i]) / Boons.full(h, i) / 2.0); check(near(r[0], 0.0) and near(r[1], 0.25, 0.15), "%s: %.3f a second" % [_say("porcupine"), r[1]])
	await clean(); await ratio("full_belt", func() -> float:
		Game.gadgets.loadout(1).cd.clear()
		if not "frag" in p.weapons.gadgets: p.weapons.gadgets.append("frag")
		p.weapons._cds.clear(); p.weapons.throw("frag"); return p.weapons.gadget_cd("frag"), 0.65, 0.03)
	# The Dawn Engine
	var sun: Building = b.place_free("dawn_engine", b.snap(Vector3(-24, 0, 14), "dawn_engine", 0), 0, DawnEngine.LIT); await until(func() -> bool: return Game.dawn.running() and Game.dawn._show < 0.0, 40.0); var d := Game.dawn
	await ratio("quick_lens", func() -> float: d.sweeping = false; d.charge = 0.0; d._kills = GameState.kills; await secs(2.0); return d.charge, 1.3, 0.04)
	await ratio("wide_dawn", func() -> float:
		await clean(); d.sweeping = false
		for k in 200: still(4, sun.position.x - 20.0 + k * 0.2, sun.position.z - 60.0)
		await steps(3); d._burnt = 0; d._bite(0.0, 0.0); return float(d._burnt), 1.4, 0.06)
	# Trades
	await clean(); await ratio("rush_hour", pays.bind(HordeManager.Src.PLAYER), 1.4); await ratio("rush_hour", func() -> float: return Game.bosses._haste(), 1.15)
	await ratio("glass_cannon", func() -> float: return p.weapons._dmg(DB.weapon("pistol"), 5, false), 1.5); await ratio("glass_cannon", func() -> float: return p.max_hp, 0.5)
	await ratio("tough_crowd", pays.bind(HordeManager.Src.PLAYER), 1.35); await ratio("tough_crowd", func() -> float: return h.hp[h.spawn(0, 0, -40)], 1.2)
	var boss := func() -> BigEnemy: Game.bosses.spawn_miniboss("hulk", Vector3(30, 0, -60)); await steps(2); return Game.bosses.active[-1]
	await ratio("big_game", func() -> float: var g: BigEnemy = await boss.call(); return g.max_hp, 1.5); await ratio("big_game", func() -> float: var g: BigEnemy = Game.bosses.active[-1]; return coins(func() -> void: Game.bosses._pay(g)), 3.0, 0.03)
	var missing := Boons.all.map(func(x: Dictionary) -> String: return x.id).filter(func(id: String) -> bool: return not _done.has(id) and not id in REPLAY); check(missing.is_empty(), "every boon was tried %s" % [missing])
	await have(Boons.by_id.keys(), 3); await clean()
	for k in 300: h.spawn(k % 5, randf_range(-20, 20), -60 + randf_range(-10, 10))
	await secs(3.0); var kills := GameState.kills; var alive := h.alive_count
	for i: int in h.lists[0].duplicate(): h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1)
	await secs(1.0); check(GameState.kills - kills <= alive and GameState.kills > kills, "all fifty at once, at grade III: %d dead of %d, one kill each" % [GameState.kills - kills, alive])
	await have([]); check(Boons.mult(&"coins") == 1.0 and Boons.plus(&"squad") == 0.0 and not Boons.thorny and not Boons.shocking, "without boons everything is neutral")
