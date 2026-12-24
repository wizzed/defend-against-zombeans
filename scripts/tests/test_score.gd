extends PlayKit
## The high score: whoever fights by hand with few towers stands above whoever lets a big village win.
func run_(hand: float, guns: int, boss: float, time: float, goal := 1_000_000) -> Dictionary:
	var k: Array = []; for q: float in [0.5, 0.25, 0.15, 0.08, 0.02]: k.append_array([roundi(goal * q * (1.0 - hand)), roundi(goal * q * hand)])
	var r := {"kinds": k, "guns": guns, "boss": boss, "time": time, "goal": goal, "continued": 0, "auto": 0.0, "idle": 0.0}
	r.score = int(RunScore.of(r).get("total", -1)); return r

func play() -> void:
	var manual := run_(0.7, 12, 0.9, 4200.0); var mixed := run_(0.25, 45, 0.5, 3100.0); var lazy := run_(0.02, 160, 0.0, 2600.0)
	print("NOTE  manual %s, mixed %s, overbuilt %s" % [UI.commas(manual.score), UI.commas(mixed.score), UI.commas(lazy.score)])
	check(manual.score > mixed.score * 2 and mixed.score > lazy.score * 2, "by hand > half and half > overbuilt, although the lazy one is much faster")
	check(run_(0.25, 20, 0.5, 3100.0).score > mixed.score, "fewer towers, more points"); check(run_(0.25, 45, 0.9, 3100.0).score > mixed.score, "bosses beaten by hand, more points"); check(run_(0.25, 45, 0.5, 2500.0).score > mixed.score, "faster, more points")
	check(run_(0.7, 12, 0.9, 9000.0).score > lazy.score * 3, "taking all day by hand still beats a village that wins alone")
	check(RunScore.of({"time": 100.0, "kinds": manual.kinds}).is_empty() and Records.score_text({"time": 100.0}, &"score") == "no score", "old records have none")
	# The list in the menu
	Records._data(); var kept: Variant = Records._d.get("tops"); Records._d.tops = {}
	for r in [lazy, manual, mixed]: Records._list("t", r)
	check(Records._sorted(Records._d.tops.t, &"score").map(func(r: Dictionary) -> int: return r.score) == [manual.score, mixed.score, lazy.score], "ranked by score"); check(Records._sorted(Records._d.tops.t, &"time")[0].time == 2600.0, "and still by time when asked"); Records._d.tops = kept if kept != null else {}
	# In a real game: what a player shoots, what a tower shoots, how many towers, who beat the boss.
	await fresh(50_000); rich(); p.max_hp = 1e8; p.hp = 1e8
	check(GameState.peak_guns == 0 and GameState.boss_n == 0, "a new run starts at nothing")
	for k in 3: b.place_free("watchtower", b.snap(ground(-12.0 + k * 8.0, 12.0), "watchtower", 0))
	await secs(1.0); check(GameState.peak_guns == 3, "three towers (%d)" % GameState.peak_guns)
	b.ev_removed(b.of_kind("turret")[0].uid, false); await secs(1.0); check(GameState.peak_guns == 3, "selling one afterwards does not help")
	h.clear(); var was := int(RunScore.of(Records.current()).get("total", 0)); GameState.run_time = 600.0
	for src: int in [HordeManager.Src.PLAYER, HordeManager.Src.TURRET]:
		var i := h.spawn(0, 30.0, -30.0); h.damage(i, 1e9, 0, src, 1 if src == HordeManager.Src.PLAYER else 0)
	await steps(3); var t := Records.toll(Records.current()); check(t.hand == 1 and t.auto == 1 and int(Records.current().score) > was, "one each: %s" % str(t))
	for by: int in [1, 0]:
		Game.bosses.spawn_miniboss("hulk"); await until(func() -> bool: return not Game.bosses.active.is_empty() and not Game.bosses.active[0].held(), 20.0)
		var q: BigEnemy = Game.bosses.active[0]; q.struck = true; q.max_hp = 10.0; q.hp = 10.0
		for k in 4000:
			if q.dead: break
			q.take_damage(1e4, "", 0, HordeManager.Src.PLAYER if by else HordeManager.Src.TURRET, by); await steps(1)
		await steps(4); check(q.dead and GameState.boss_n == 2 - by, "a Hulk down by %s" % ("hand" if by else "the village"))
	check(absf(float(Records.current().boss) - 0.5) < 0.05, "one of two bosses by hand is half (%.2f)" % float(Records.current().boss))
	h.clear(); Game.siren.ev_volume(0)
