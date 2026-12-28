extends PlayKit
## Small, medium and large land, plain and shaped by typed seeds: the same seed is the same land, every gate and burrow has a
## way to the hall, nobody gets stuck, bigger land brings more of them, and old saves keep the land they had.
## Needs --land, or tests get the plain layout. Both maps: --map=ring or canyon, --only=<part>.
const SEEDS: Array[int] = [0, 7, 4242, 909090]

func play() -> void:
	for part: Array in [["flood", _flood], ["shape", _shape], ["ways", _ways], ["march", _march], ["more", _more], ["old", _old]]:
		if want(part[0]): await (part[1] as Callable).call()

func on(size: StringName, seed_value: int) -> void:
	RunFlow.start(seed_value, 1_000_000, &"", size); await steps(5); grab(); Game.hud.guide.off = true; rich(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7
func print_of() -> int: return hash([Land.west, Land.east, Land.rocks, Land.gates, Land.valley, Land.edge])

func _shape() -> void:
	var seen := {}
	for size: StringName in GameState.SIZES:
		for s: int in SEEDS: await on(size, s); var a := print_of(); check(GameState.size == size and Land.n == FlowField.N and h.nav.block.size() == Land.n * Land.n, "%s, seed %d: grid of %d" % [size, s, Land.n]); seen["%s%d" % [size, s]] = a
		if Terrain.canyon():
			check(Terrain.GATES.size() == [3, 5, 7][Land.step()], "%s has %d gates" % [size, Terrain.GATES.size()])
			await on(size, 0); var even := true
			for i in Land.west.size(): even = even and is_equal_approx(-Land.west[i], Land.east[i])
			check(even, "seed 0 is the plain one, the same on both sides")
		await on(size, 4242); check(print_of() == seen["%s4242" % size], "%s: the same seed is the same land" % size)
	if Terrain.canyon(): check(seen.values().size() == 12 and seen.values().all(func(v: int) -> bool: return seen.values().count(v) == 1), "twelve different lands")
	else: check(seen.small0 != seen.medium0 and seen.medium0 != seen.large0, "three different valleys")

## Every place they climb out of leads to the hall.
func _ways() -> void:
	for size: StringName in GameState.SIZES:
		for s: int in SEEDS:
			await on(size, s); await until(func() -> bool: return h.nav.version > 0 and h.nav._task < 0 and not h.nav.dirty, 10.0); var bad := 0; var n := 0; var worst := 0.0
			for k in 600:
				var at := Vector2.ZERO
				if Terrain.canyon():
					var z := lerpf(Terrain.TOP + 8.0, -40.0, k / 600.0); at = Vector2(lerpf(Land.at(Land.west, z) + 4.0, Land.at(Land.east, z) - 4.0, fmod(k * 0.618, 1.0)), z)
				else: at = Vector2.from_angle(k * 2.4) * lerpf(40.0, Land.valley - 14.0, sqrt(k / 600.0))
				var c := FlowField.cell_of(at.x, at.y)
				if h.nav.block[c] != 0 or Land.edge[c] == 1: continue
				n += 1; var d := h.nav.dist[c]
				if d > 1e5 or not is_finite(d): bad += 1
				else: worst = maxf(worst, d)
			check(n > 250 and bad == 0, "%s, seed %d: %d places, all with a way home (%d without, longest %.0f)" % [size, s, n, bad, worst])

## They really walk it.
func _march() -> void:
	for q: Array in [[&"medium", 7], [&"large", 4242], [&"large", 0]]:
		await on(q[0], q[1]); wake(true); p.teleport(ground(3, 20)); var ids: Array[int] = []
		for k in 120:
			var x := 0.0; var z := 0.0
			if Terrain.canyon(): x = Terrain.GATES[k % Terrain.GATES.size()] + (k / 7 % 9 - 4) * 1.6; z = Terrain.TOP + 16.0 + k % 5
			else: var a := TAU * k / 120.0; x = cos(a) * Land.far(170.0); z = sin(a) * Land.far(170.0)
			if h.nav.block[FlowField.cell_of(x, z)] == 0: ids.append(h.spawn(1, x, z))
		for i in ids: h.hp[i] = 1e7
		var was := {}; for i in ids: was[i] = Vector2(h.px[i], h.pz[i]).length()
		await secs(24.0); var slow := ids.filter(func(i: int) -> bool: return h.live[i] == 1 and was[i] - Vector2(h.px[i], h.pz[i]).length() < 25.0 and Vector2(h.px[i], h.pz[i]).length() > 45.0)
		check(ids.size() > 80 and slow.is_empty(), "%s, seed %d: %d walk, %d stuck %s" % [q[0], q[1], ids.size(), slow.size(), str(slow.slice(0, 4).map(func(i: int) -> Vector2: return Vector2(h.px[i], h.pz[i]).round()))]); h.clear()

func _more() -> void:
	var seen: Array[int] = []; var fronts: Array[int] = []
	for size: StringName in GameState.SIZES:
		await on(size, 0); wake(true); Game.director.process_mode = PROCESS_MODE_INHERIT; s.level = 5; s.unlocked = 5; s.cmd_set_volume(200); await secs(16.0); seen.append(h.alive_count)
		var where := {}; for i in h.live.size(): if h.live[i] == 1: where[HordeFx.gate_of(h.px[i]) if Terrain.canyon() else roundi(atan2(h.px[i], h.pz[i]) * 4.0)] = true
		fronts.append(where.size())
	check(seen[1] > seen[0] * 1.1 and seen[2] > seen[1], "more of them on bigger land: %s" % str(seen)); check(fronts[2] >= fronts[0] * 0.75, "from as many places, give or take chance: %s" % str(fronts))

func _old() -> void:
	await on(&"small", 4242); var bent := print_of(); GameState.plain = true; Land.lay_out(); var plain := print_of(); GameState.plain = false; Land.lay_out(); check(print_of() == bent, "back again")
	await on(&"small", 0); check(print_of() == plain, "a run from before seeds shaped the land stands on the plain one"); if Terrain.canyon(): check(bent != plain, "which is another land than its seed gives today")
	check(Records.key(1, 1_000_000, &"canyon", &"small") == Records.key(1, 1_000_000, &"canyon") and Records.key(1, 1_000_000, &"canyon", &"large") != Records.key(1, 1_000_000, &"canyon", &"small"), "records: small keeps its old names, large has its own")

## The dial at its end: every portal pours without a pause, a lot more of them than a notch lower. A boss takes the middle.
func _flood() -> void:
	for size: StringName in GameState.SIZES:
		await on(size, 0); wake(true); Game.director.process_mode = PROCESS_MODE_INHERIT; s.level = 4; s.unlocked = 4; var d := Game.director
		s.cmd_set_volume(s.cap() - 10); d.heard = float(s.volume); await secs(1.0); var calm := d.spawn_rate(); check(not d.full, "%s: one notch below is no flood" % size); h.clear()
		s.cmd_set_volume(s.cap()); d.heard = float(s.volume); await secs(1.0); check(d.full and d.spawn_rate() > calm * 1.3, "%s: at the end of the dial %.0f a second come instead of %.0f" % [size, d.spawn_rate(), calm])
		if not Terrain.canyon(): await _burrows(size); continue
		for uid: int in Game.objectives.items.keys(): if Game.objectives.items[uid].zone >= 0: Game.objectives.items.erase(uid)  # The portals open with the last flag.
		await steps(3); h.clear(); check(not d.on_land(), "%s: no land left" % size)
		var born := PackedInt32Array(); born.resize(24); var gaps := PackedInt32Array(); gaps.resize(24); var longest := 0
		for k in 12:
			# Somebody is shooting: a full field lets nobody new in.
			if h.alive_count > 4000: h.clear()
			var now := PackedInt32Array(); now.resize(24); var was := d.spawned_bodies
			for t in 10: await steps(6); for i in h.live.size(): if h.live[i] == 1 and h.pz[i] < Terrain.DREAD - 5.0: now[HordeFx.gate_of(h.px[i])] += 1
			for g in 24: born[g] += now[g]; gaps[g] = 0 if now[g] > 0 else gaps[g] + 1; if g < Terrain.GATES.size(): longest = maxi(longest, gaps[g])
			if d.spawned_bodies == was: longest = maxi(longest, 9)
		check(longest <= 1, "%s: every portal keeps pouring (longest pause %d s) %s" % [size, longest, str(born.slice(0, Terrain.GATES.size()))])
		var at := d.pick_site(90.0); check(absf(at.x) < 0.1, "%s: a boss comes from the middle (%.0f, %.0f)" % [size, at.x, at.z])
		s.cmd_set_volume(s.cap() / 2); await secs(1.0); check(not d.full and d.fronts.all(func(f: Dictionary) -> bool: return not f.get("pin", false) and f.life < 60.0 + f.t), "%s: turned down, the portals take turns again" % size); h.clear()

func _burrows(size: StringName) -> void:
	var d := Game.director as RingDirector; var all := Game.terrain.sources().filter(d._open_source); var busy := {}
	for k in 60:
		await steps(6)
		for i in h.live.size():
			if h.live[i] == 1 and h.rise[i] > 0.0: for j in all.size(): if not busy.has(j) and Vector2(h.px[i] - all[j].x, h.pz[i] - all[j].y).length() < 16.0: busy[j] = true
	check(all.size() > 15 and busy.size() == all.size(), "%s: %d of %d burrows pour" % [size, busy.size(), all.size()])
	var at := d.pick_site(90.0); check(absf(at.x) < absf(at.z) * 0.6 and at.z < 0.0, "%s: a boss comes down the north road (%.0f, %.0f)" % [size, at.x, at.z]); h.clear()
