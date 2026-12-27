extends PlayKit
## The same world twice is the same run: cards, new cards, bosses, elites, jobs, luck, giants. Another world is another run, and seed 0
## never comes twice.   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_seed.tscn -- --test --twist [--map=ring]
func start(n: int) -> void:
	RunFlow.start(n, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; await steps(6)
## Everything a world has decided, thrown the way the game throws it. noise: other dice roll in between, as sparks and sounds do.
func tale(n: int, noise: int) -> Dictionary:
	await start(n); for k in noise: randf()
	var o := Game.boons; o.taken.clear(); var t := {}
	t.land = [Land.west.duplicate(), Land.east.duplicate(), Game.terrain.nodes.map(func(q: Dictionary) -> Vector3: return q.pos)]
	t.cards = range(Boons.CARDS_AT.size()).map(func(k: int) -> Array: return o._cards(k).duplicate()); t.again = range(Boons.CARDS_AT.size()).map(func(k: int) -> Array: return o._others(k))
	t.bosses = range(GameState.boss_count()).map(func(k: int) -> Array: return BossManager.who_at(k)); t.elites = range(1, 26).map(func(k: int) -> String: return Elites.title(k))
	t.doors = range(1, 9).map(func(k: int) -> Array: return Game.elites._doors(2, k)); t.sale = SeedTwist.of(n)
	var ob := Game.objectives; ob.clock = 0.0; ob._next_at = 0.0; ob.done = 3; t.jobs = []
	for k in 6:
		for id: int in ob.items.keys(): if ob.items[id].zone < 0: ob.items.erase(id)
		ob._open_one(); t.jobs.append(ob.items.values().filter(func(q: Dictionary) -> bool: return q.zone < 0).map(func(q: Dictionary) -> Array: return [q.kind, q.pos])); for q in noise: randf()
	t.next = ob._next_at; h.clear(); h._own = GameState.rolls(["horde", 0]); t.crowd = []
	for k in 60: var i := h.spawn(k % 5, -20.0 + k % 40, -70.0); t.crowd.append([h.grade(i), h.spd[i], h.scl[i]]); randf()
	var c := Game.bosses; c.spawn_miniboss("poker"); await steps(3); t.fight = [c.active[0].roll.seed, c.active[0].roll.state]
	return t
func play() -> void:
	RunSave.erase(); var a := await tale(4711, 0); var b2 := await tale(4711, 37); var other := await tale(4712, 0)
	for k: String in a: check(str(a[k]) == str(b2[k]), "seed 4711 twice: the same %s" % k); check(str(a[k]) != str(other[k]) or k == "doors", "seed 4712: another %s" % k)
	note("4711 elites: %s" % ", ".join(a.elites.slice(0, 10))); note("4712 elites: %s" % ", ".join(other.elites.slice(0, 10))); note("4711 jobs: %s" % str(a.jobs.map(func(q: Array) -> String: return q[0][0] if not q.is_empty() else "-")))
	var fine := true; var kinds := {}; var firsts := {}; var odd := ""
	for n in range(1, 400):
		GameState.run_seed = n; var row := range(1, 26).map(func(k: int) -> String: return Elites.squad(k).id); kinds[str(row)] = true; firsts[str(row.slice(0, 5))] = true; var was := fine
		for r in 5: fine = fine and range(5).all(func(q: int) -> bool: return row.slice(r * 5, r * 5 + 5).count(row[r * 5 + q]) == 1)
		for k in 24: fine = fine and row[k] != row[k + 1]
		fine = fine and row[0] in ["bruisers", "blitzers", "gluttons"]
		if was and not fine: odd = "seed %d: %s" % [n, row]
	check(fine and kinds.size() > 380, "399 worlds, %d orders of elites: all five per round, none twice running, no armour first %s" % [kinds.size(), odd]); check(firsts.size() > 60, "%d of 72 first rounds" % firsts.size())
	await start(0); var one := GameState.run_seed; await start(0); check(one < 0 and GameState.run_seed < 0 and one != GameState.run_seed, "seed 0 is new every time (%d, %d)" % [one, GameState.run_seed])
