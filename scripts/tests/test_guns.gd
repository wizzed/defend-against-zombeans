class_name GunKit extends PlayKit
## Gun levels, all 23 guns: paying for them, what every perk does in numbers, damage per level, and shots over walls.
## Each part is its own scene so they can run side by side: test_guns (counter), test_guns_perks, test_guns_dps_a/b/c, test_guns_walls.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_guns.tscn -- --test [--part=buy|perks|dps_a|dps_b|dps_c|walls] [--guns=pump,sniper]
## Host and client: tools/pair_test.sh test_guns_net 27755
var w: WeaponController
var g: GadgetSystem
var lane := Vector3(28, 0, 30)   ## The shooter stands here and looks north, along the level yard.
var ids: Array[int] = []

func part() -> String: return Game.arg("part", "buy")
func play() -> void:
	# --part=buy+perks does both in one process: one place in the queue on a busy machine.
	for q in part().split("+"):
		seed(5); await fresh(); arm()
		match q:
			"buy": await _buy()
			"perks": await _perks()
			"walls": await _walls()
			"dps_a": await _dps(0)
			"dps_b": await _dps(1)
			"dps_c": await _dps(2)

func arm() -> void:
	w = p.weapons; g = Game.gadgets
	wake(); Game.director.process_mode = PROCESS_MODE_DISABLED
func guns() -> Array[String]:
	var out: Array[String] = []; var only := Game.arg("guns").split(",", false)
	for id: String in DB.weapons: if only.is_empty() or id in only: out.append(id)
	return out

# ---------------------------------------------------------------- helpers

func own_all() -> void:
	for id: String in DB.weapons:
		if not id in g.loadout(1).weapons: g.loadout(1).weapons.append(id)
		if not id in w.owned: w.give(id)
## Puts a gun in hand at a level, loaded, cold and ready, without going through the counter.
func hold(id: String, mk: int) -> WeaponData:
	g.marks.get_or_add(1, {})[id] = mk; g.zones.clear()
	for o in g.live: g._free_node(o)
	g.live.clear()
	w.equip(DB.weapon(id).slot, id); w.cancel(); w.refill_all()
	w._clouds.clear()  # What the last gun sprayed is still on its way.
	w.swap_t = 0.0; w._cool = 0.0; w._nth = 0; w.heat = 0.0; w.overheated = false; w._bloom = 0.0; w._ramp = 0.0; w._frenzy = -1.0; w._pop_t = 0.0; w._pool_t = 0.0; w._salvo = 0; w.aim = 0.0
	return w.current_data()
func stand(at: Vector3, yaw := 0.0) -> void: idle(); p.teleport(ground(at.x, at.z)); p.velocity = Vector3.ZERO; p.bot_look(yaw, 0.0)
## One zombie dx to the right and dist ahead. It stays there.
func put(dx: float, dist: float, hp := 1e6, t := 0) -> int:
	var i := h.spawn(t, lane.x + dx, lane.z - dist); h.hp[i] = hp; h.spd[i] = 0.0; h.stun_t[i] = 0.0; ids.append(i); return i
## A target and others around it, none of them in the line of fire.
func cluster(dist := 8.0, hp := 1e6, others := 1e6, t := 0) -> void:
	put(0, dist, hp, t)
	for r: float in [2.0, 3.0, 4.2]:
		for k in 8:
			var a := TAU * k / 8.0 + r
			if absf(cos(a) * r) >= 1.3: put(cos(a) * r, dist + sin(a) * r, others, t)
func line(n := 8, dist := 5.0, gap := 1.5, t := 0) -> void:
	for k in n: put(0, dist + k * gap, 1e6, t)

## Fires one trigger pull per entry, each at a fresh crowd: [zombies hurt, damage] per pull.
func pulls(id: String, mk: int, n: int, place: Callable, high := 0.0, wait := 4) -> Array:
	var out := []; hold(id, mk)
	for k in n:
		h.clear(); ids.clear(); place.call(); await steps(4)
		var before := PackedFloat32Array(); for i in ids: before.append(h.hp[i])
		face(h.pos_of(ids[0]) + Vector3.UP * high)
		w._cool = 0.0; w._bloom = 0.0; w.spin = 1.0; w._pop_t = 0.0; w.reloading = 0.0; w.ammo[id] = maxi(int(w.ammo[id]), 3)
		if w.current_data().p("spinup") > 0.0: p.bot_fire(true); await steps(1); p.bot_fire(false); await steps(wait - 1)
		else: p.bot_press("fire"); await steps(wait)
		var hurt := 0; var sum := 0.0
		for q in ids.size():
			var left: float = h.hp[ids[q]] if h.live[ids[q]] == 1 else 0.0
			if left < before[q]: hurt += 1; sum += before[q] - left
		out.append([hurt, sum])
	return out
func one(id: String, mk: int, place: Callable, high := 0.0, wait := 4) -> Array: return (await pulls(id, mk, 1, place, high, wait))[0]
## A gun that sprays can miss with one shot: the best of three.
func best(id: String, mk: int, place: Callable) -> Array: var all := await pulls(id, mk, 3, place); all.sort_custom(func(q: Array, r: Array) -> bool: return q[0] > r[0]); return all[0]
func stunned(over: float, from := 0) -> int:
	var n := 0
	for q in range(from, ids.size()): if h.live[ids[q]] == 1 and h.stun_t[ids[q]] > over: n += 1
	return n
func money() -> Dictionary: return Economy.bank.duplicate()
func bill(cost: Dictionary) -> Dictionary:
	var out := {}; for k: String in Economy.KEYS: out[k] = int(cost.get(k, 0))
	return out
func perk_ok(id: String, mk: int, ok: bool, facts: String) -> void: check(ok, "%s Mk %d %s: %s" % [id, mk, DB.weapon(id).perk(mk).get("name", ""), facts])

# ---------------------------------------------------------------- 1. the counter

func _buy() -> void:
	var shop := b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5); var heard := {"n": 0}
	w.upgraded.connect(func(_id: String, _mk: int) -> void: heard.n += 1)
	p.teleport(shop); await steps(3)
	for id in guns():
		var d := DB.weapon(id); var bad := []
		if id != "pistol":
			rich(); Economy.bank.usd = 90_000_000; var m := money(); w.upgrade(id); await steps(1)
			if money() != m or w.level(id) != 1 or not w.next_cost(id).is_empty(): bad.append("upgraded without owning it")
			Economy.bank = bill(d.cost); w.buy(id); await steps(2)
			if not id in w.owned: bad.append("not bought")
		for mk in range(2, 8):
			var cost := w.next_cost(id); var was := w.data(id); var volley := was.volley() * was.rate * maxf(1.0, float(was.p("chain", 1)))
			if cost.is_empty(): bad.append("no price at %d" % mk); break
			# One short of every currency in turn.
			for k: String in cost:
				Economy.bank = bill(cost); Economy.bank[k] -= 1; var m := money(); w.upgrade(id); await steps(1)
				if money() != m or w.level(id) != mk - 1: bad.append("Mk %d sold one %s short" % [mk, k])
			Economy.bank = bill(cost); p.teleport(ground(30, 30)); await steps(2); var far := money(); w.upgrade(id); await steps(1)
			if money() != far or w.level(id) != mk - 1: bad.append("Mk %d sold from 40 m away" % mk)
			p.teleport(shop); await steps(2); var n0: int = heard.n
			# Two clicks in one frame with money for one.
			w.upgrade(id); w.upgrade(id); await steps(2)
			if Economy.bank.values().any(func(v: int) -> bool: return v != 0): bad.append("Mk %d left %s" % [mk, str(Economy.bank)])
			if w.level(id) != mk or heard.n != n0 + 1: bad.append("Mk %d: level %d, %d signals" % [mk, w.level(id), heard.n - n0])
			var now := w.data(id); var v2 := now.volley() * now.rate * maxf(1.0, float(now.p("chain", 1)))
			if v2 <= volley or now.dmg <= was.dmg or now.mag < was.mag or now.reload > was.reload: bad.append("Mk %d is not better" % mk)
			if now.mag > 0 and int(w.ammo[id]) != w.mag_size(id): bad.append("Mk %d not loaded" % mk)
		if w.data(id).mk != 5 or w.data(id).plus != 2 or w.data(id).fx.size() < d.at(5).fx.size(): bad.append("an endless level lost its perks")
		var end := WeaponData.top_level(); g.marks[1][id] = end; rich(); Economy.bank.usd = 90_000_000; var top := money(); w.upgrade(id); await steps(1)
		if money() != top or w.level(id) != end or not w.next_cost(id).is_empty(): bad.append("sold past the last level")
		if d.upgrade_cost(5).keys() != ["usd"]: bad.append("gold is the only money")
		check(bad.is_empty(), "%s: six levels, each charged once, %.0f to %.0f damage a second%s" % [id, d.sustained(), d.at(7).sustained(), "" if bad.is_empty() else "  " + str(bad)])
	_ladder()
	# Kept through swapping and dying, gone in the next run.
	var top_lv := WeaponData.top_level()
	w.equip(2, "magnum"); await steps(20); w.equip(1, "pump"); await steps(20); w.equip(2, "pistol"); await steps(20)
	check(w.level("magnum") == top_lv and w.level("pump") == top_lv and w.data("pump").mk == 5, "swapping keeps the levels")
	p.take_damage(9999, &"hit"); check(await until(func() -> bool: return p.downed, 2.0), "the player goes down"); check(await until(func() -> bool: return not p.downed and not p.dead, 30.0), "and gets up")
	check(w.level("magnum") == top_lv and w.level("pump") == top_lv and "pump" in w.owned, "dying keeps them")
	await fresh(); arm()
	var kept := []; for id: String in DB.weapons: if w.level(id) != 1: kept.append(id)
	check(kept.is_empty() and w.owned.size() == 1, "a new run starts at Mk I with a pistol %s" % str(kept))

## Zombies one pull is worth in a dense crowd, roughly: enough to rank guns, not to balance them.
func _bodies(x: WeaponData) -> float:
	var room := func(r: float) -> float: return PI * r * r * 0.35 * 0.8
	match x.mode:
		"spray": return x.soaks() * 0.75
		"rail": return 20.0 * (1.0 + 2.0 * float(x.p("bore", 0.5)))
		"arc": return float(x.p("chain", 1))
		"lob", "rocket": return maxf(1.0, room.call(float(x.p("aoe", 4.0))))
	var n := 1.0 + minf(8.0, x.p("pierce", 0)) * 0.85 + float(x.p("chain", 0)) * 0.5
	if x.p("pellet_aoe") > 0.0: n += 0.5 * float(room.call(float(x.p("pellet_aoe"))))
	if x.p("nth_aoe") > 0.0: n += 0.6 * float(room.call(float(x.p("aoe")))) / float(x.p("nth_aoe"))
	if x.fx.has("ricochet"): n += float(x.fx.ricochet.n) * float(x.fx.ricochet.frac)
	if x.fx.has("wake"): n += 8.0 * float(x.fx.wake.frac)
	if x.fx.has("headboom"): n += 0.35 * float(x.fx.headboom.frac) * float(room.call(float(x.fx.headboom.r)))
	return n
## A step up the ladder is a step up: Mk I beats Mk III of the tier below, in the same slot, on one body or on a crowd,
## and nothing as cheap and as old is better at both.
func _ladder() -> void:
	var bad := []
	for id: String in DB.weapons:
		var x := DB.weapon(id); var one_ := x.sustained(); var many := one_ * _bodies(x)
		for other: String in DB.weapons:
			var o := DB.weapon(other)
			if o.slot != x.slot or o == x: continue
			var paid := float(o.cost.get("usd", 0))
			for mk in range(1, 6):
				if mk > 1: paid += float(o.upgrade_cost(mk).usd)
				var y := o.at(mk); var better := y.sustained() >= one_ and y.sustained() * _bodies(y) >= many
				if not better: continue
				if mk <= 3 and o.tier == x.tier - 1: bad.append("%s I under %s %s" % [id, other, WeaponData.roman(mk)])
				elif paid <= float(x.cost.get("usd", 0)) and o.range >= x.range * 0.7: bad.append("%s I beaten by %s %s for less" % [id, other, WeaponData.roman(mk)])
				break
	check(bad.is_empty(), "every gun is worth its price on the day it is bought %s" % str(bad))
	var side := []
	for id: String in ["revolvers", "magnum", "autopistol"]:
		var best := 0.0
		for other: String in DB.weapons: if DB.weapon(other).slot == 1 and DB.weapon(other).tier == DB.weapon(id).tier: best = maxf(best, DB.weapon(other).sustained())
		side.append("%s %.0f%%" % [id, 100.0 * DB.weapon(id).sustained() / best])
	note("sidearms against the best primary of their tier: %s" % ", ".join(side))

# ---------------------------------------------------------------- 2b. perks

func _perks() -> void:
	own_all(); stand(lane); await steps(10); _lane_clear()
	for id in guns(): await call("_perk_" + id)
	await _bad_points()

## A client can send any numbers. Points that are not numbers must do nothing at all, and not cost it its budget either.
func _bad_points() -> void:
	var bad: Array[Vector3] = [Vector3(NAN, 0, 0), Vector3(0, INF, 0), Vector3(0, 0, -INF)]
	h.clear(); ids.clear(); cluster(); hold("sniper", 5); await steps(4)
	var good := h.pos_of(ids[0]); var health := func() -> float:
		var sum := 0.0
		for i in ids: sum += h.hp[i]
		return sum
	var full: float = health.call(); g._burst_bank[1] = [50.0, g._time]
	for q in bad:
		GadgetSystem.cmd(&"cmd_burst", ["sniper", "boom", PackedVector3Array([q])])
		GadgetSystem.cmd(&"cmd_burst", ["sniper", "boom", PackedVector3Array([good, q])])
	await steps(2); var after: float = health.call(); var spent: float = 50.0 - g._burst_bank[1][0]
	GadgetSystem.cmd(&"cmd_burst", ["sniper", "boom", PackedVector3Array([good])]); await steps(2); var real: float = health.call()
	check(after == full and spent == 0.0 and real < full, "cmd_burst ignores points that are not numbers (%.0f damage, %.0f budget), a good one does %.0f" % [full - after, spent, full - real])
	h.clear(); ids.clear(); cluster(5.0); hold("doublebarrel", 3); await steps(4)
	var at := p.global_position; var ahead := Vector3.FORWARD; g._burst_bank[1] = [50.0, g._time]
	for q in bad: GadgetSystem.cmd(&"cmd_clap", ["doublebarrel", q, ahead]); GadgetSystem.cmd(&"cmd_clap", ["doublebarrel", at, q])
	await steps(2); var dazed := stunned(0.2); spent = 50.0 - g._burst_bank[1][0]; var sane := ids.all(func(i: int) -> bool: return h.pos_of(i).is_finite())
	GadgetSystem.cmd(&"cmd_clap", ["doublebarrel", at, ahead]); await steps(2)
	check(dazed == 0 and spent == 0.0 and sane and stunned(0.2) > 0, "cmd_clap ignores them too (%d stunned, %.0f budget), a good one stuns %d" % [dazed, spent, stunned(0.2)])

func _lane_clear() -> void:
	for x: float in [28.0, -28.0, 24.0, -24.0, 32.0, -32.0, 20.0, -20.0]:
		var ok := true
		for dx: float in [-3.0, 0.0, 3.0]:
			if not p.ray(ground(x + dx, lane.z) + Vector3.UP * 1.3, ground(x + dx, lane.z - 34.0) + Vector3.UP * 1.3).is_empty(): ok = false
		if ok: lane.x = x; stand(lane); note("lane at x=%d" % int(x)); return
	check(false, "a clear lane in the yard")

func _perk_pistol() -> void:
	var a: Array = await one("pistol", 2, cluster); var c: Array = await one("pistol", 3, cluster)
	perk_ok("pistol", 3, a[0] == 1 and c[0] == 3, "%d zombies hurt, %d at Mk II" % [c[0], a[0]])
	var s7 := await pulls("pistol", 5, 7, cluster)
	perk_ok("pistol", 5, s7[6][0] >= 8 and s7.slice(0, 6).all(func(x: Array) -> bool: return x[0] <= 3), "hurt per shot %s" % str(s7.map(func(x: Array) -> int: return x[0])))
func _perk_revolvers() -> void:
	hold("revolvers", 3); var r0 := w.fire_rate(w.current_data())
	h.clear(); ids.clear(); cluster(); await steps(4); face(h.pos_of(ids[0]) + Vector3.UP * 0.5); h.hp[ids[0]] = 1.0; p.bot_press("fire"); await steps(3); var fast := w.fire_rate(w.current_data()) / r0
	var head: Array = await one("revolvers", 3, cluster, 0.5); var body: Array = await one("revolvers", 3, cluster)
	perk_ok("revolvers", 3, fast > 1.2 and head[0] == 2 and body[0] == 2, "a kill makes it fire %.2f times as fast; hurts %d, a body shot %d" % [fast, head[0], body[0]])
	var s := await pulls("revolvers", 5, 6, cluster); perk_ok("revolvers", 5, s[5][0] >= 8 and s[4][0] == 2, "hurt per shot %s" % str(s.map(func(x: Array) -> int: return x[0])))
func _perk_magnum() -> void:
	# The best of three: the line sways, and one step aside is a miss.
	var a := [0]; var c := [0]
	for k in 3: a[0] = maxi(a[0], (await one("magnum", 2, line.bind(8, 4.0, 1.0)))[0]); c[0] = maxi(c[0], (await one("magnum", 3, line.bind(8, 4.0, 1.0)))[0])
	perk_ok("magnum", 3, a[0] == 2 and c[0] >= 5, "%d in a line, %d at Mk II" % [c[0], a[0]])
	var x: Array = await one("magnum", 4, cluster); var y := await pulls("magnum", 5, 2, cluster); perk_ok("magnum", 5, x[0] == 1 and y[0][0] >= 8 and y[1][0] >= 8, "%d and %d hurt, %d at Mk IV" % [y[0][0], y[1][0], x[0]])
func _perk_autopistol() -> void:
	var n := {"n": 0, "t0": 0.0, "t1": 0.0}; var clock := func() -> float: return Engine.get_physics_frames() / 60.0
	var on := func(_id: String) -> void:
		if n.n == 0: n.t0 = clock.call()
		n.n += 1; n.t1 = clock.call()
	w.fired.connect(on); var got := []
	for mk in [2, 3]: hold("autopistol", mk); h.clear(); ids.clear(); put(0, 8); await steps(3); n.n = 0; p.bot_press("fire"); await steps(40); got.append(n.n)
	w.fired.disconnect(on); perk_ok("autopistol", 3, got == [3, 5] and n.t1 - n.t0 < 0.36, "%s rounds per pull, five in %.2f s" % [str(got), n.t1 - n.t0])
	var a: Array = await one("autopistol", 4, cluster.bind(8.0, 5.0)); var c: Array = await one("autopistol", 5, cluster.bind(8.0, 5.0)); perk_ok("autopistol", 5, a[0] == 1 and c[0] >= 6, "a kill hurts %d, %d at Mk IV" % [c[0], a[0]])
func _perk_pump() -> void:
	# Pellets fly where the dice say, so five shells of each are weighed, not one.
	var a: Array; var c: Array; var dmg := [0.0, 0.0]
	for q in 5: a = await one("pump", 2, line.bind(8, 4.0)); dmg[0] += a[1] / 5.0; c = await one("pump", 3, line.bind(8, 4.0)); dmg[1] += c[1] / 5.0
	a[1] = dmg[0]; c[1] = dmg[1]; var down := stunned(0.45); await one("pump", 2, line.bind(8, 4.0)); perk_ok("pump", 3, c[1] > a[1] * 1.5 and c[0] >= 2 and down >= 2 and stunned(0.45) == 0, "%.0f damage down a line and %d on the floor, %.0f and %d at Mk II" % [c[1], down, a[1], stunned(0.45)])
	var s := await pulls("pump", 5, 3, cluster.bind(5.0)); perk_ok("pump", 5, h.burn_t[ids[0]] > 2.0 and s[2][0] >= s[0][0] + 4, "burns %.1f s at %.0f/s; hurt per shell %s" % [h.burn_t[ids[0]], h.burn_v[ids[0]], str(s.map(func(x: Array) -> int: return x[0]))])
func _cone() -> void:
	put(0, 6.0)
	for r: float in [3.5, 5.5, 8.0]: for deg: float in [-32.0, -16.0, 16.0, 32.0]: put(sin(deg_to_rad(deg)) * r, cos(deg_to_rad(deg)) * r)
func _perk_doublebarrel() -> void:
	var got_ := []
	for mk in [2, 3]:
		for how: String in ["fire", "alt_fire"]:
			hold("doublebarrel", mk); h.clear(); ids.clear(); _cone(); await steps(4); face(h.pos_of(ids[0])); p.bot_press(how); await steps(4); got_.append(stunned(0.4))
	var la: Array = await one("doublebarrel", 2, line.bind(8, 4.0)); var lc: Array = await one("doublebarrel", 3, line.bind(8, 4.0))
	perk_ok("doublebarrel", 3, got_[0] == 0 and got_[1] == 0 and got_[2] == 0 and got_[3] >= 12 and lc[0] >= 3 and lc[1] > la[1] * 1.4, "stunned by one barrel and by both: %s at Mk II, %s now; %.0f damage down a line, %.0f at Mk II" % [str(got_.slice(0, 2)), str(got_.slice(2)), lc[1], la[1]])
	var got := []
	for mk in [4, 5]:
		hold("doublebarrel", mk); h.clear(); ids.clear(); put(0, 4.0, 5.0); await steps(3); face(h.pos_of(ids[0])); w.ammo.doublebarrel = 1; p.bot_press("fire"); await steps(3); got.append(int(w.ammo.doublebarrel))
	perk_ok("doublebarrel", 5, got[0] == 0 and got[1] == 1, "after a kill with the last shell: %d loaded, %d at Mk IV" % [got[1], got[0]])
func _perk_autoflak() -> void:
	# Pellets scatter, so four shells say little: sixteen.
	var a := 0; var c := 0
	for x: Array in await pulls("autoflak", 2, 16, cluster.bind(9.0)): a += x[0]
	for x: Array in await pulls("autoflak", 3, 16, cluster.bind(9.0)): c += x[0]
	perk_ok("autoflak", 3, c > a * 1.1, "%.1f hurt per shell, %.1f at Mk II" % [c / 16.0, a / 16.0])
	var s := await pulls("autoflak", 5, 4, cluster.bind(9.0)); perk_ok("autoflak", 5, s[3][1] > s[0][1] * 1.5, "damage per shell %s" % str(s.map(func(x: Array) -> int: return int(x[1]))))
func _perk_scrapsmg() -> void:
	var a: Array = await one("scrapsmg", 2, cluster); var c: Array = await one("scrapsmg", 3, cluster); perk_ok("scrapsmg", 3, a[0] == 1 and c[0] == 2, "%d hurt, %d at Mk II" % [c[0], a[0]])
	hold("scrapsmg", 5); var r0 := w.fire_rate(w.current_data()); h.clear(); ids.clear(); put(0, 7, 5.0); await steps(3); face(h.pos_of(ids[0])); w.ammo.scrapsmg = 10; p.bot_press("fire"); await steps(3)
	perk_ok("scrapsmg", 5, int(w.ammo.scrapsmg) == 13 and w.fire_rate(w.current_data()) > r0 * 1.45, "10 rounds, one kill, %d rounds; %.0f to %.0f shots a second" % [w.ammo.scrapsmg, r0, w.fire_rate(w.current_data())])
func _perk_vector() -> void:
	var a: Array = await one("vector", 2, line); var c: Array = await one("vector", 3, line); hold("vector", 3); h.clear(); ids.clear(); line(); await steps(3); face(h.pos_of(ids[0])); w._ramp = 1.0; p.bot_press("fire"); await steps(3); var deep := ids.filter(func(i: int) -> bool: return h.hp[i] < 1e6).size()
	w._ramp = 0.0; var wide := w.spread_deg(); w._ramp = 1.0; var tight := w.spread_deg()
	perk_ok("vector", 3, a[0] == 2 and c[0] == 2 and deep >= 4 and tight < wide * 0.4, "%d in a line at first, %d once it is warm; spread %.2f to %.2f" % [c[0], deep, wide, tight])
	var x: Array = await best("vector", 4, cluster.bind(8.0, 5.0)); var y: Array = await best("vector", 5, cluster.bind(8.0, 5.0)); perk_ok("vector", 5, x[0] == 1 and y[0] >= 6, "a kill hurts %d, %d at Mk IV" % [y[0], x[0]])
func _perk_plasmasmgs() -> void:
	var a: Array = await one("plasmasmgs", 2, cluster); var c: Array = await one("plasmasmgs", 3, cluster); perk_ok("plasmasmgs", 3, a[0] == 7 and c[0] == 13, "%d hurt, %d at Mk II" % [c[0], a[0]])
	var s := await pulls("plasmasmgs", 5, 8, cluster); perk_ok("plasmasmgs", 5, s[7][0] >= 14 and s[6][0] <= 13 and s[7][1] > s[6][1] * 6.0, "hurt per shot %s, ball %.0f damage against %.0f" % [str(s.map(func(x: Array) -> int: return x[0])), s[7][1], s[6][1]])
func _perk_carbine() -> void:
	var a: Array = await one("carbine", 2, line); var c: Array = await one("carbine", 3, line)
	var a2: Array = await one("carbine", 2, line.bind(1, 8.0, 1.0, 3)); var c2: Array = await one("carbine", 3, line.bind(1, 8.0, 1.0, 3)); var d := DB.weapon("carbine")
	var n := {"n": 0}; var on := func(_id: String) -> void: n.n += 1
	w.fired.connect(on); var fast := []
	for mk in [2, 3]: hold("carbine", mk); h.clear(); ids.clear(); put(0, 12); await steps(2); face(h.pos_of(ids[0])); p.bot_hold("alt_fire", true); await steps(30); n.n = 0; p.bot_fire(true); await secs(1.5); p.bot_fire(false); p.bot_hold("alt_fire", false); fast.append(n.n); await steps(20)
	w.fired.disconnect(on)
	perk_ok("carbine", 3, a[0] == 2 and c[0] == 2 and fast[1] > fast[0] * 1.3, "aimed, %d shots in 1.5 s, %d at Mk II; a Heavy takes %.0f%%, was %.0f%%" % [fast[1], fast[0], 100.0 * c2[1] / d.at(3).dmg, 100.0 * a2[1] / d.at(2).dmg])
	var s := await pulls("carbine", 5, 6, cluster); perk_ok("carbine", 5, s[5][0] >= 10 and s[4][0] == 1, "hurt per shot %s" % str(s.map(func(x: Array) -> int: return x[0])))
func _perk_marksman() -> void:
	var a: Array = await one("marksman", 2, cluster, 0.5); var c: Array = await one("marksman", 3, cluster, 0.5); var y: Array = await one("marksman", 3, cluster)
	perk_ok("marksman", 3, a[0] == 1 and c[0] >= 8 and y[0] == 1, "a headshot hurts %d, %d at Mk II, a body shot %d" % [c[0], a[0], y[0]])
	var x: Array = await one("marksman", 4, cluster); var z: Array = await one("marksman", 5, cluster); perk_ok("marksman", 5, x[0] == 1 and z[0] == 5, "%d hurt, %d at Mk IV" % [z[0], x[0]])
func _flanks(beside := 1.7) -> void:
	put(0, 14.0)
	for k in 6: put(beside if k % 2 else -beside, 6.0 + k * 2.0)
func _perk_sniper() -> void:
	var a: Array = await one("sniper", 2, _flanks); var sa := stunned(0.4, 1); var c: Array = await one("sniper", 3, _flanks); var sc := stunned(0.4, 1)
	perk_ok("sniper", 3, a[0] == 1 and sa == 0 and c[0] == 7 and sc >= 6, "%d of 6 beside the path hurt and %d stunned, %d and %d at Mk II" % [c[0] - 1, sc, a[0] - 1, sa])
	var far := func() -> void: cluster(12.0); for k in 6: put(6.0 if k % 2 else -6.0, 9.5 + k)
	var x: Array = await one("sniper", 4, far); var z: Array = await one("sniper", 5, far); perk_ok("sniper", 5, z[0] >= 15 and z[0] >= x[0] + 5, "%d of %d hurt, %d at Mk IV" % [z[0], ids.size(), x[0]])
func _perk_pulsedmr() -> void:
	var got := []
	for mk in [2, 3]:
		var n := 0; hold("pulsedmr", mk)
		for k in 4: h.clear(); ids.clear(); put(0, 9); put(2.4, 9); await steps(3); face(h.pos_of(ids[0])); w._cool = 0.0; p.bot_press("fire"); await steps(4); n += int(h.stun_t[ids[1]] > 0.5)
		got.append(n)
	perk_ok("pulsedmr", 3, got == [1, 2], "%d EMP bursts in 4 shots, %d at Mk II" % [got[1], got[0]])
	var ring := func() -> void: put(0, 12); for k in 12: put(sin(k * TAU / 12.0) * 6.2 + 0.01, 12 + cos(k * TAU / 12.0) * 6.2)
	var x := await pulls("pulsedmr", 4, 2, ring); var z := await pulls("pulsedmr", 5, 2, ring); perk_ok("pulsedmr", 5, z[1][0] >= 9 and z[1][0] > x[1][0] + 4, "every second shot reaches %d, %d at Mk IV" % [z[1][0], x[1][0]])

## Holds the trigger on what stands there for t seconds.
func spray(id: String, mk: int, place: Callable, t: float, pools := true) -> void:
	hold(id, mk); w._pool_t = 0.0 if pools else 99.0; h.clear(); ids.clear(); place.call(); await steps(3); p.bot_look(0.0, -0.05); p.bot_fire(true); await secs(t); p.bot_fire(false); await steps(2)
## What the ground alone does to somebody who walks in after the trigger is let go.
func _ground_bites(kind: String) -> Array:
	h.clear(); ids.clear(); await steps(2)
	var n := g.zones.filter(func(z: Dictionary) -> bool: return z.kind == kind).size()
	if n == 0: return [0, 0.0]
	for z in g.zones: put(z.p.x - lane.x, lane.z - z.p.z)
	await secs(1.0); var sum := 0.0
	for i in ids: sum += 1e6 - h.hp[i]
	return [n, sum / ids.size()]
func _perk_flamethrower() -> void: await _spray_perks("flamethrower", "fire")
func _perk_acidhose() -> void: await _spray_perks("acidhose", "acid")
func _spray_perks(id: String, kind: String) -> void:
	await spray(id, 2, put.bind(0, 5), 1.0); var a := await _ground_bites(kind); await spray(id, 3, put.bind(0, 5), 1.0); var c := await _ground_bites(kind)
	perk_ok(id, 3, a[0] == 0 and c[0] >= 1 and c[1] > 20.0, "%d patches, %.0f damage a second each, %d patches at Mk II" % [c[0], c[1], a[0]])
	# Dies in the cone; the others stand outside it, the acid jet being the narrower one. No pools here: they land at a
	# random distance and would now and then bite the bystanders themselves, at either level.
	var got := []; var out := 3.4 if kind == "fire" else 2.6
	for mk in [4, 5]:
		await spray(id, mk, func() -> void: put(0, 7, 5.0); for k in 4: put(out if k % 2 else -out, 6.5 + k * 0.5), 0.7, false); var n := 0
		for i in ids.slice(1): if h.live[i] == 1 and h.hp[i] < 1e6 and (h.burn_t[i] > 0.0 if kind == "fire" else h.acid_t[i] > 0.0): n += 1
		got.append(n)
	perk_ok(id, 5, got[0] == 0 and got[1] == 4, "a kill reaches %d of 4 outside the jet, %d at Mk IV" % [got[1], got[0]])
func _perk_cryo() -> void:
	var got := []
	for mk in [2, 3]:
		hold("cryo", mk); h.clear(); ids.clear(); var i := put(0, 13); h.spd[i] = 5.0; await steps(3); p.bot_look(0, -0.05); p.bot_fire(true); await secs(1.0); var at := h.pos_of(i); await secs(1.0); got.append(h.pos_of(i).distance_to(at)); p.bot_fire(false)
	perk_ok("cryo", 3, got[1] < got[0] * 0.4 and got[0] > 1.0, "walks %.1f m in a second under the spray, %.1f at Mk II" % [got[1], got[0]])
	var n := []
	for mk in [4, 5]:
		await spray("cryo", mk, func() -> void: put(0, 7, 5.0); for k in 4: put(3.6 if k % 2 else -3.6, 6.5 + k * 0.5), 0.7)
		n.append(ids.slice(1).filter(func(i: int) -> bool: return h.hp[i] < 1e6 and h.slow_t[i] > 0.0).size())
	perk_ok("cryo", 5, n == [0, 4], "a frozen kill reaches %d of 4 outside the jet, %d at Mk IV" % [n[1], n[0]])
func _bomblets(id: String, mk: int) -> Array:
	hold(id, mk); h.clear(); ids.clear(); cluster(16.0); await steps(3); face(h.pos_of(ids[0]) + Vector3.UP * (1.2 if id == "grenadelauncher" else 0.0)); p.bot_press("fire"); var most := 0
	for k in 50: await steps(1); most = maxi(most, g.live.filter(func(o: Dictionary) -> bool: return o.get("mini", 1.0) < 1.0).size())
	var z := g.zones.filter(func(q: Dictionary) -> bool: return q.kind == "fire"); return [most, z.size(), z[0].r if not z.is_empty() else 0.0, z[0].dps if not z.is_empty() else 0.0]
func _perk_grenadelauncher() -> void:
	var a := await _bomblets("grenadelauncher", 2); var c := await _bomblets("grenadelauncher", 3); var e := await _bomblets("grenadelauncher", 4); var f := await _bomblets("grenadelauncher", 5)
	perk_ok("grenadelauncher", 3, a[0] == 0 and c[0] == 4, "%d bomblets, %d at Mk II" % [c[0], a[0]]); perk_ok("grenadelauncher", 5, e[1] == 0 and f[1] == 1, "a field %.1f m wide, %.0f damage a second, %d at Mk IV" % [f[2], f[3], e[1]])
func _perk_rocketpod() -> void:
	var a := await _bomblets("rocketpod", 2); var c := await _bomblets("rocketpod", 3); var e := await _bomblets("rocketpod", 4); var f := await _bomblets("rocketpod", 5)
	perk_ok("rocketpod", 3, a[1] == 0 and c[1] == 1, "a field %.1f m wide, %.0f damage a second, %d at Mk II" % [c[2], c[3], a[1]]); perk_ok("rocketpod", 5, e[0] == 0 and f[0] == 4, "%d small rockets, %d at Mk IV" % [f[0], e[0]])
func _perk_minigun() -> void:
	var n := {"n": 0}; var on := func(_id: String) -> void: n.n += 1
	w.fired.connect(on); var got := []
	for mk in [2, 3]: hold("minigun", mk); w.ammo.minigun = 900; h.clear(); ids.clear(); put(0, 12); await steps(2); p.bot_fire(true); await secs(3.2); n.n = 0; await secs(1.0); got.append(n.n); p.bot_fire(false)
	w.fired.disconnect(on); perk_ok("minigun", 3, got[1] >= got[0] * 1.35, "%d shots in the fourth second, %d at Mk II" % [got[1], got[0]])
	var s := await pulls("minigun", 5, 4, cluster); perk_ok("minigun", 5, s[3][0] >= 6 and s[2][0] == 1, "hurt per round %s" % str(s.map(func(x: Array) -> int: return x[0])))
func _perk_laserchain() -> void:
	var row := line.bind(45, 12.0, 0.4); var n := {"n": 0}; var on := func(_id: String) -> void: n.n += 1
	var a := [0]; var c := [0]
	for k in 3: a[0] = maxi(a[0], (await one("laserchain", 2, row, 0.35))[0]); c[0] = maxi(c[0], (await one("laserchain", 3, row, 0.35))[0])
	w.fired.connect(on); var got := []
	for mk in [2, 3]: hold("laserchain", mk); w.ammo.laserchain = 900; h.clear(); ids.clear(); put(0, 12); await steps(2); p.bot_fire(true); await secs(3.2); n.n = 0; await secs(1.0); got.append(n.n); p.bot_fire(false)
	w.fired.disconnect(on); perk_ok("laserchain", 3, a[0] == 25 and c[0] == 37 and got[1] >= got[0] * 1.3, "one beam hurts %d in a row of 45, %d at Mk II; %d shots in the fourth second, was %d" % [c[0], a[0], got[1], got[0]])
	var x: Array = await one("laserchain", 4, cluster); var y: Array = await one("laserchain", 5, cluster); perk_ok("laserchain", 5, x[0] == 1 and y[0] == 4, "%d hurt, %d at Mk IV" % [y[0], x[0]])
func _perk_arccannon() -> void:
	await one("arccannon", 2, cluster); var ha := w.heat; var sa := stunned(0.2); await one("arccannon", 3, cluster); var hc := w.heat; var sc := stunned(0.2)
	perk_ok("arccannon", 3, hc < ha * 0.6 and sa == 0 and sc >= 8, "heat %.3f a shot, was %.3f; %d stunned, %d at Mk II" % [hc, ha, sc, sa])
	var s := await pulls("arccannon", 5, 3, cluster); var bolts := s.map(func(x: Array) -> float: return x[1]); bolts.sort(); perk_ok("arccannon", 5, bolts[2] > bolts[1] * 2.0 and bolts[1] < bolts[0] * 1.2, "damage per bolt %s" % str(s.map(func(x: Array) -> int: return int(x[1]))))
func _perk_railgun() -> void:
	var a: Array = await one("railgun", 2, _flanks.bind(2.6)); var c: Array = await one("railgun", 3, _flanks.bind(2.6)); perk_ok("railgun", 3, a[0] == 1 and c[0] == 7, "%d of 6 beside the path hurt, %d at Mk II" % [c[0] - 1, a[0] - 1])
	var ring := func() -> void: put(0, 14); for k in 12: put(sin(k * TAU / 12.0) * 5.0 + 0.01, 14 + cos(k * TAU / 12.0) * 5.0)
	var far := func() -> float:
		var sum := 0.0
		for i in ids.slice(1): sum += Vector2(h.px[i] - lane.x, h.pz[i] - lane.z + 14.0).length()
		return sum / 12.0
	var got := []
	for mk in [4, 5]:
		await pulls("railgun", mk, 3, ring); var d0: float = far.call(); await secs(1.4); var hurt := 0
		for i in ids.slice(1): hurt += int(h.hp[i] < 1e6)
		got.append([d0 - float(far.call()), hurt])
	perk_ok("railgun", 5, got[1][0] > 2.0 and got[1][1] >= 11 and got[0][0] < 1.0, "pulls 12 zombies %.1f m closer and hurts %d; %.1f m and %d at Mk IV" % [got[1][0], got[1][1], got[0][0], got[0][1]])

# ---------------------------------------------------------------- 2a. damage per level

## A mixed crowd as deep as a late wave. tough: nobody dies, so only the gun counts.
func _crowd(n: int, tough: bool) -> void:
	while ids.size() < n:
		var k := ids.size(); var i := h.spawn([0, 0, 0, 1, 1, 2, 3][k % 7], lane.x - 7.0 + (k * 5 % 15), lane.z - 6.0 - (k * 7 % 40) * 0.8)
		if i < 0: return
		if tough: h.hp[i] = 1e7; h.spd[i] = 0.0
		ids.append(i)

const GOES := 3
func _dps(third: int) -> void:
	own_all(); lane = Vector3(0, 0, -24); stand(lane); await steps(5)
	var list := guns()
	for q in list.size():
		if q % 3 != third: continue
		var id := list[q]; var tank := []; var real := []; var kills := []
		# One go of six seconds varies by a third or more with the way the crowd walks in: the mean of three does not.
		for mk in range(1, 6):
			var sum := 0.0
			for go in GOES:
				stand(lane); h.clear(); ids.clear(); _crowd(70, true); var d := hold(id, mk); w.ammo[id] = w.mag_size(id); await steps(3)
				await _shoot(d, 6.0, false)
				for i in ids: sum += 1e7 - h.hp[i]
			tank.append(sum / 6.0 / GOES)
		for mk in [1, 3, 5]:
			var hp := 0.0; var k0 := GameState.kills
			for go in GOES:
				stand(lane); h.clear(); ids.clear(); var d := hold(id, mk); _made = PackedInt32Array([0, 0, 0, 0, 0]); await _shoot(d, 6.0, true)
				# All the health that came in, less what is still walking: overkill does not count, half-dead zombies do.
				for t in 5: hp += _made[t] * DB.tiers[t].hp * (h._map_hp if t > 0 else 1.0)
				for i in h.live.size(): if h.live[i] == 1: hp -= h.hp[i]
			real.append(hp / 6.0 / GOES); kills.append((GameState.kills - k0) / 6.0 / GOES)
		var rises := range(1, 5).all(func(k: int) -> bool: return tank[k] > tank[k - 1])
		check(rises, "%s: damage a second into a crowd %s" % [id, str(tank.map(func(x: float) -> int: return int(x)))])
		check(real[1] >= real[0] and real[2] >= real[1] and real[2] > 0.0, "%s: health taken a second at I, III, V %s, kills a second %s" % [id, str(real.map(func(x: float) -> int: return int(x))), str(kills.map(func(x: float) -> String: return "%.1f" % x))])
var _made := PackedInt32Array([0, 0, 0, 0, 0])
## A steady hand on the nearest zombie for t seconds. feed: the crowd keeps coming, 160 at a time.
func _shoot(d: WeaponData, t: float, feed: bool) -> void:
	var at := -1; var e := 0
	while e < int(t * 60.0):
		if feed and e % 6 == 0:
			var n := 160 - h.alive_count
			for k in n: var tier: int = [0, 0, 0, 1, 1, 2, 3][randi() % 7]; if h.spawn(tier, lane.x + randf_range(-9, 9), lane.z - randf_range(9, 42)) >= 0: _made[tier] += 1
		p.hp = p.max_hp; hall().hp = hall().max_hp()
		if not h.alive(at) or e % 40 == 0: at = h.find_target(p.global_position, minf(d.range, 60.0), 7.0 if d.p("aoe", 0.0) > 4.0 else 0.0)
		if h.alive(at): face(h.pos_of(at) + Vector3.UP * (0.6 if d.mode == "lob" else 0.1))
		p.bot_fire(h.alive(at) and (d.mode in ["auto", "spray", "arc", "burst"] or e % 4 < 2)); await get_tree().physics_frame; e += 1
	p.bot_fire(false); await steps(10)

# ---------------------------------------------------------------- 4. walls

func _walls() -> void:
	own_all(); rich(); lane = Vector3(0, 0, -20); stand(lane); await steps(5); _lane_clear_at_front()
	for pair: Array in [["wood_wall", 2], ["steel_wall", 3]]:
		var row: Array[Building] = []
		for k in 5: row.append(b.place_free(pair[0], b.snap(Vector3(lane.x - 8 + k * 4, 0, lane.z - 4), pair[0], 0), 0, pair[1]))
		await steps(4); check(not p.ray(p.eye_pos(), row[2].global_position + Vector3.UP * 0.8).is_empty(), "the player stands behind a level %d %s" % [pair[1], pair[0]])
		for id in guns():
			var got := []
			for mk in [1, 5]:
				hold(id, mk); h.clear(); ids.clear(); for k in 4: put(-0.6 + k * 0.4, 8.5 + k * 0.8)
				await steps(3); face(h.pos_of(ids[0]) + Vector3.UP * 0.1); w.spin = 1.0; p.bot_fire(true); await secs(0.5); p.bot_fire(false); await secs(0.6)
				var sum := 0.0; for i in ids: sum += 1e6 - h.hp[i]
				got.append(sum)
			check(got[0] > 0.0 and got[1] > got[0], "%s over a level %d %s: %.0f and %.0f damage" % [id, pair[1], pair[0], got[0], got[1]])
		for id: String in ["frag", "decoy", "cryomine"]:
			h.clear(); w._cds.clear(); g.loadout(1).cd = {}
			if not id in g.loadout(1).gadgets: g.loadout(1).gadgets.append(id)
			w.give_gadget(id); p.bot_look(0.0, -0.12); await steps(3); w.throw(id); var north := 1e9
			for k in 60: await steps(1); for o in g.live: north = minf(north, o.p.z)
			check(north > lane.z - 4.6, "%s stops at the wall (%.1f m ahead)" % [id, lane.z - north])
			for o in g.live: g._free_node(o)
			g.live.clear()
		for x in row: b.ev_removed(x.uid, false)
		await steps(3)
	# Anything else still stops a shot. A quiet building: a Rocket Bay would shoot back.
	var house := b.place_free("refinery", b.snap(Vector3(lane.x, 0, lane.z - 6), "refinery", 0), 0, 1); await steps(4)
	var through := []
	for id in guns():
		if DB.weapon(id).mode in ["lob", "rail"]: continue
		hold(id, 1); h.clear(); ids.clear(); for k in 3: put(0.0, 12.0 + k)
		await steps(3); face(ground(lane.x, lane.z - 13.5) + Vector3.UP * 0.9); w.spin = 1.0; p.bot_fire(true); await secs(0.5); p.bot_fire(false); await secs(0.5)
		if ids.any(func(i: int) -> bool: return h.hp[i] < 1e6): through.append(id)
	check(through.is_empty(), "a building stops every gun but the lobbed shell and the rail %s" % str(through)); b.ev_removed(house.uid, false); await steps(3)
	var below := ground(lane.x, lane.z - 6.0) - Vector3.UP * 0.6; check(not GadgetSystem.shot_ray(p.get_world_3d().direct_space_state, p.eye_pos(), below, [p.get_rid()]).is_empty(), "the ground stops a shot")
	var hill := _ridge()
	if hill.is_empty(): note("no hill high enough to hide behind on this map")
	else:
		lane = hill[0]; stand(lane); await steps(5); through.clear()
		for id in guns():
			if DB.weapon(id).mode in ["lob", "spray", "rail"]: continue
			hold(id, 5); h.clear(); ids.clear(); var i := h.spawn(0, hill[1].x, hill[1].z); h.hp[i] = 1e6; h.spd[i] = 0.0
			await steps(20); face(h.pos_of(i)); w.spin = 1.0; p.bot_fire(true); await secs(0.4); p.bot_fire(false); await secs(0.4)
			if h.hp[i] < 1e6: through.append(id)
		check(through.is_empty(), "nothing shoots through a hill %s" % str(through))

func _lane_clear_at_front() -> void:
	for x: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0, 32.0, -32.0]:
		var ok := absf(x) > 15.0 or lane.z < -14.0
		for dx: float in [-2.0, 0.0, 2.0]: if not p.ray(ground(x + dx, lane.z) + Vector3.UP * 1.2, ground(x + dx, lane.z - 17.0) + Vector3.UP * 1.2).is_empty(): ok = false
		if ok: lane.x = x; stand(lane); note("%s, wall at x=%d" % [GameState.map, int(x)]); return
	check(false, "a clear stretch at the front")
## [where to stand, where the zombie is] with ground well above the line between them.
func _ridge() -> Array:
	for k in 60000:
		var a := Vector3(randf_range(-44, 44), 0, randf_range(-140, 30)) if Terrain.canyon() else Vector3(randf_range(-200, 200), 0, randf_range(-200, 200)); var dir := Vector2.from_angle(randf() * TAU) * randf_range(16, 34); var c := a + Vector3(dir.x, 0, dir.y)
		if not Terrain.inside(c.x, c.z, 5.0) or not Terrain.inside(a.x, a.z, 5.0) or (Terrain.canyon() and c.z < -146.0) or not b.building_at(a, 2.0) == null: continue
		var from := ground(a.x, a.z) + Vector3.UP * 1.6; var to := ground(c.x, c.z) + Vector3.UP * 0.8; var over := 0.0
		for q in range(2, 15): var m := from.lerp(to, q / 16.0); over = maxf(over, Game.terrain.height_at(m.x, m.z) - m.y)
		if over > 0.9: return [a, c]
	return []
