extends PlayKit
## They climb out of the nearest land they hold, they are solid, they hurt the hall, one blow of the wrench is a fixed share,
## and clicking gets you back on your feet sooner. Parts: land, bump, hall, wrench, hurry.

func play() -> void:
	await fresh(); rich()
	if want("land"): await _land()
	if want("bump"): await _bump()
	if want("hall"): await _hall()
	if want("wrench"): await _wrench()
	if want("hurry"): await _hurry()

## Everybody born in t seconds: x and z where they came up.
func births(t: float) -> Array[Vector2]:
	var d := Game.director; var out: Array[Vector2] = []; h.clear(); d.process_mode = PROCESS_MODE_INHERIT
	for k in int(t * 10.0):
		await steps(6)
		for l in h.lists: for i in l: if h.live[i] == 1: out.append(Vector2(h.px[i], h.pz[i]))
		h.clear()
	d.process_mode = PROCESS_MODE_DISABLED
	return out
func _land() -> void:
	p.teleport(ground(0, 20)); s.level = 5; s.unlocked = 5; s.cmd_set_volume(300); Game.director.heard = 300.0; h.relaxed = false
	if not Terrain.canyon():
		var r := await births(12.0); var near := INF; var far := 0.0; var sides := {}
		for q in r: near = minf(near, q.length()); far = maxf(far, q.length()); sides[posmod(roundi(q.angle() / TAU * 8.0), 8)] = true
		check(r.size() > 60 and sides.size() >= 3 and near > 40.0, "round the base: %d come up on %d of 8 sides, %.0f to %.0f m out" % [r.size(), sides.size(), near, far]); return
	var was := -INF; var spots := [0, 1, 4]
	for taken: int in spots:
		var line := await _take(taken); Game.director.heard = 300.0; var all := await births(14.0); var land := all.filter(func(q: Vector2) -> bool: return q.y > WaveDirector.SPAWN_NEAR + 1.0)
		var lanes := {}; var top := -INF; var wall := 0
		for q: Vector2 in land: lanes[clampi(int((q.x + 50.0) / 10.0), 0, 9)] = true; top = maxf(top, q.y); wall += int(not Terrain.inside(q.x, q.y, 1.0) or h.nav.block[FlowField.cell_of(q.x, q.y)] != 0)
		if taken == 4:
			var doors := {}; for q: Vector2 in all: doors[HordeFx.gate_of(q.x)] = true
			check(all.size() > 30 and land.is_empty() and doors.size() >= 2, "every flag is ours: all %d leave the portals (%d of them)" % [all.size(), doors.size()])
			check(line < was, "%.0f to %.0f" % [was, line]); await secs(2.0); check(Game.dread.gates.all(func(g: Dictionary) -> bool: return g.wide > 0.9), "which stand open"); break
		check(all.size() > 60 and land.size() == all.size(), "%d zones taken: %d of %d climb out of their nearest land" % [taken, land.size(), all.size()])
		check(Game.dread.gates.all(func(g: Dictionary) -> bool: return g.wide < 0.1), "the portals are sealed")
		check(lanes.size() >= 9 and wall == 0, "from cliff to cliff: %d of 10 lanes, %d in a wall" % [lanes.size(), wall])
		check(top <= line + 1.0 and top > line - 12.0, "the first of them %.0f m behind the line at %.0f" % [line - top, line])
		if was > -INF: check(line < was - 3.0, "taken land pushes them back: %.0f to %.0f" % [was, line])
		was = line
	# Elites and what the last boss calls keep to the same ground. A boss itself starts at the back.
	await fresh(); rich(); p.teleport(ground(0, 20)); await steps(3); var d := Game.director; var away := 0
	for q: Vector3 in Game.elites._doors(9, 1): away += int(absf(q.y - (d.land_z - 8.0)) > 0.1)
	check(away == 0 and d.on_land(), "elites come off the same land"); var z1 := d.pick_site().z; check(z1 < Objectives.ZONES[1] - 5.0 and z1 > Objectives.ZONES[2], "a boss from the middle of the next area (%.0f, they come up at %.0f)" % [z1, d.land_z])
	s.level = 5; s.unlocked = 5; s.cmd_set_volume(s.cap()); d.heard = float(s.volume); var loud := await births(8.0)
	check(loud.size() > 200 and loud.all(func(q: Vector2) -> bool: return q.y > WaveDirector.SPAWN_NEAR + 1.0), "the dial at its end, land left: all %d off it" % loud.size())
	await _take(4); s.cmd_set_volume(s.cap()); d.heard = float(s.volume); var full := await births(8.0); var gates := {}
	for q in full: if q.y < WaveDirector.SPAWN_NEAR: gates[HordeFx.gate_of(q.x)] = true
	check(gates.size() == Terrain.GATES.size(), "no land left: %d of %d portals pour" % [gates.size(), Terrain.GATES.size()]); s.cmd_set_volume(0)
## n zones are ours. Returns the edge of the nearest land that is not.
func _take(n: int) -> float:
	var o := Game.objectives; for uid: int in o.items.keys(): if o.items[uid].zone >= 0 and o.items[uid].zone < n: o.items.erase(uid)
	await steps(3); return Game.director._land_line()

## How many pairs stand in one another, and who is nearest to a point.
func overlaps() -> Array:
	var n := 0; var bad := 0; var ids: Array[int] = []
	for l in h.lists: for i in l: if h.live[i] == 1: ids.append(i)
	for a in ids.size():
		for c in range(a + 1, ids.size()):
			var i := ids[a]; var j := ids[c]; var g := Vector2(h.px[i] - h.px[j], h.pz[i] - h.pz[j]).length()
			if g < 0.55 * (DB.tiers[h.tier[i]].radius * h.scl[i] + DB.tiers[h.tier[j]].radius * h.scl[j]): bad += 1
	n = ids.size(); return [n, bad]
func _bump() -> void:
	wake(); h.clear(); p.max_hp = 1e9; p.hp = 1e9; p.teleport(ground(0, 30)); await secs(0.5)
	for k in 70: var a := k * 2.4; h.spawn(0 if k % 6 else 3, sin(a) * (6.0 + k * 0.08), 30.0 + cos(a) * (6.0 + k * 0.08))
	var close := INF; var inside := 0; var seen := 0; await secs(4.0)
	for k in 90:
		await steps(2); p.max_hp = 1e9; p.hp = 1e9
		for l in h.lists: for i in l:
			if h.live[i] == 0: continue
			var g := Vector2(h.px[i] - p.global_position.x, h.pz[i] - p.global_position.z).length(); seen += 1; close = minf(close, g); inside += int(g < DB.tiers[h.tier[i]].radius * h.scl[i] + 0.25)
	var o := overlaps(); check(inside * 200 < seen, "nobody stands inside a player: nearest %.2f m, %d of %d" % [close, inside, seen]); check(o[1] < o[0] / 5, "nor in each other: %d pairs among %d" % [o[1], o[0]])
	# The pile at the Town Hall.
	h.clear(); p.away = true; p.teleport(ground(0, 60) if Terrain.canyon() else ground(45, 45)); hall().hp = 1e9
	for x: Building in b.buildings.values(): if x != hall() and not x.data.preplaced: b.cmd_sell(x.uid)
	for k in 160: var a := k * 2.4; h.spawn(0, sin(a) * 14.0, cos(a) * 14.0)
	await secs(14.0); var q := overlaps(); var reach := 0; var spread := 0.0
	for i in h.lists[0]: var e := hall().edge_distance(h.pos_of(i)); spread += e; reach += int(e < 1.6)
	check(q[1] < q[0] * 0.75, "at the hall: %d pairs in each other among %d, %d at the wall, %.1f m off on average" % [q[1], q[0], reach, spread / maxi(1, h.lists[0].size())]); h.clear()

func _hall() -> void:
	await fresh(); wake(); p.max_hp = 1e9; p.hp = 1e9; p.away = true; p.teleport(ground(0, 60) if Terrain.canyon() else ground(45, 45)); await secs(0.5)
	for k in 60: h.spawn(0, sin(k * 2.4) * 8.0, cos(k * 2.4) * 8.0)
	await until(func() -> bool: return hall().ratio() < 0.995, 10.0); var from := hall().ratio(); await secs(10.0); var gone := from - hall().ratio()
	check(gone > 0.1 and gone < 0.25, "sixty shamblers take %.0f%% of the hall in ten seconds" % (gone * 100.0)); h.clear()

func _wrench() -> void:
	await fresh(); wake(); rich(); p.teleport(hall().global_position + Vector3(0, 0.2, 6.0)); p.weapons.equip(4, "wrench"); p.weapons.select(4); await secs(1.0); face(hall().center()); await steps(4)
	check(p.aimed_building(5.5) == hall(), "aims at the hall")
	for lv in 4:
		var want_ := [0.05, 0.08, 0.12, 0.2][lv] as float; hall().hp = hall().max_hp() * 0.2; hall().last_hurt = -99.0; await secs(0.6); var was := hall().ratio()
		p.bot_fire(true); await steps(3); p.bot_fire(false); await secs(0.3); check(absf(hall().ratio() - was - want_) < 0.002, "wrench %d: one blow mends %.1f%%" % [lv, (hall().ratio() - was) * 100.0])
		if lv < 3: var usd: int = Economy.bank.usd; p.teleport(ground(-11, -2)); await steps(3); p.buy_gear("wrench"); await steps(4); check(int(p.gear.wrench) == lv + 1 and usd - int(Economy.bank.usd) == int(DB.gear_item("wrench", lv + 1).cost.usd), "%s bought" % DB.gear_item("wrench", lv + 1).name); p.teleport(hall().global_position + Vector3(0, 0.2, 6.0)); await steps(20); face(hall().center()); await steps(3)
	hall().hp = hall().max_hp() * 0.2; hall().last_hurt = -99.0; p.bot_fire(true); await secs(2.0); p.bot_fire(false); check(hall().ratio() > 0.99, "held down it goes on (%.0f%%)" % (hall().ratio() * 100.0))
	# With a crowd at the wall nobody outmends it.
	hall().hp = hall().max_hp() * 0.3; p.bot_fire(true); var top := 0.0
	for k in 300: hall().last_hurt = b.clock; await steps(1); top = maxf(top, hall().ratio())
	p.bot_fire(false); check(top > 0.33 and top < 0.55, "under attack five seconds of it mend %.0f%%" % ((top - 0.3) * 100.0))

func _hurry() -> void:
	await fresh(); await secs(3.0); p._go_down(); await steps(2); var t0 := p.down_t; check(t0 > 4.8 and t0 <= 5.0, "alone it takes five seconds (%.2f)" % t0); await secs(1.0); var plain := t0 - p.down_t; t0 = p.down_t
	for k in 10: p.bot_press("fire" if k & 1 else "alt_fire"); await steps(6)
	check(absf(plain - 1.0) < 0.05 and absf(t0 - p.down_t - 2.0) < 0.05, "ten clicks in a second take two seconds off (%.2f, without %.2f)" % [t0 - p.down_t, plain])
	t0 = p.down_t; p.bot_fire(true); await secs(1.0); p.bot_fire(false); check(absf(t0 - p.down_t - 1.1) < 0.05, "holding it counts once (%.2f)" % (t0 - p.down_t))
	for k in 80: if p.downed: p.bot_press("fire"); await steps(3)
	check(not p.downed and p.hp > 0.0, "back up (%.1f left, %s)" % [p.down_t, p.dead])
