extends "res://scripts/tests/test_build.gd"
## Fences on the line between two squares: right in front of a tower, and the zombeans have to go through them.
##   tools/gd.sh <sandbox> --headless res://scripts/tests/test_fence.tscn -- --test --map=canyon
func _ready() -> void:
	BuildSystem.homes = false; GameState.reset(7)
	add_child(Terrain.new())
	h = HordeManager.new(); add_child(h); h.set_physics_process(false)
	b = BuildSystem.new(); b.grace = 0.0; add_child(b); b.set_physics_process(false); b.passives.set_physics_process(false)
	if TestMap.canyon(): add_child(Objectives.new())
	add_child(LootManager.new()); add_child(SirenController.new())
	Economy.reset(); b.setup(); GameState.phase = GameState.Phase.PLAYING; rich()
	_front(); _sealed(); _fight(); _leaper(); _over(); _old()
	await get_tree().process_frame
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); get_tree().quit(fails)
func sweep() -> void:
	h.clear(); step(5)
	for x: Building in b.buildings.values(): if not x.data.preplaced: b.ev_removed(x.uid, false)
	rich()

func _front() -> void:
	var z := b.plan.line_z() if TestMap.canyon() else -20.0
	var t := put("watchtower", Vector3(1, 0, z + 1)); check(t != null, "a tower on the very first row (%.0f, land from %.1f)" % [z + 1, b.front()])
	var w := put("wood_wall", Vector3(0, 0, z)); check(w != null and is_equal_approx(w.position.z, z), "a fence fits right in front of it (%s)" % b.why_not("wood_wall", Vector3(0, 0, z), 0))
	check(t.position.z - w.position.z < 1.01, "no empty square between them")
	var behind := put("wood_wall", Vector3(0, 0, z + 2)); var side := put("wood_wall", Vector3(2, 0, z), 2); check(behind != null and (side != null or TestMap.canyon()), "and behind it, and beside it")
	if side == null: check(put("wood_wall", Vector3(2, 0, z + 4), 2) != null, "and beside it where the land is ours")
	check(put("wood_wall", Vector3(1, 0, z)) == null, "never two in one place")
	for c in t.cells: check(h.nav.block[c] == w.uid or b.buildings[h.nav.block[c]].data.kind == "wall", "the fence goes first")
	var n := b.buildings.size(); b.cmd_sell(t.uid); check(b.buildings.size() == n - 1 and put("watchtower", Vector3(1, 0, z + 1)) != null, "a tower fits behind a fence that stands already")
	sweep(); check(Array(h.nav.lip).all(func(v: int) -> bool: return v == 0) and b._lips.is_empty() and Array(h.nav.block).all(func(v: int) -> bool: return v < 4), "nothing is left on the ground afterwards")

## Rings of fences, square and with cut corners: no way in from outside.
func _sealed() -> void:
	for cut: bool in [false, true]:
		var n := 0
		sweep()
		# x -12..12, z -12..12 around (0, 0) lies on the hall's yard; both kinds of corner.
		var c := Vector3(0, 0, 0)
		if not cut:
			for k in range(-18, 19, 4): for s: float in [-1.0, 1.0]: n += int(b.place_free("steel_wall", c + Vector3(k, 0, s * 20)) != null); n += int(b.place_free("steel_wall", c + Vector3(s * 20, 0, k), 2) != null)
		else:
			for k in range(-12, 13, 4): for s: float in [-1.0, 1.0]: b.place_free("steel_wall", c + Vector3(k, 0, s * 20)); b.place_free("steel_wall", c + Vector3(s * 20, 0, k), 2)
			for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]: for k in 2: b.place_free("steel_wall", c + Vector3(sx * (15.5 + 3.0 * k), 0, sz * (18.5 - 3.0 * k)), 1 if sx == sz else 3)
		var seen := {}; var todo := [FlowField.cell_of(0, 14)]; seen[todo[0]] = true; var out := false; var ends := 0
		while not todo.is_empty():
			var at: int = todo.pop_back(); var q := FlowField.cell_pos(at)
			if maxf(absf(q.x), absf(q.y)) > 26.0: out = true; break
			for o: int in [1, -1, FlowField.N, -FlowField.N]:
				var v: int = at + o; var u := h.nav.block[v]
				if seen.has(v) or (u > 0 and BuildSystem.is_wall(b.buildings[u].data)): continue
				seen[v] = true; todo.append(v)
		if out and cut:  # Two diagonals of 3 m leave a 2 m hole here and there: then this ring is not closed to begin with.
			for x: Building in b.of_kind("wall"): for s: float in [-1.0, 1.0]:
				var e := x.position + BuildSystem.wall_arm(x.rot) * s
				if b.of_kind("wall").all(func(y: Building) -> bool: return y == x or minf((y.position + BuildSystem.wall_arm(y.rot)).distance_to(e), (y.position - BuildSystem.wall_arm(y.rot)).distance_to(e)) > 0.1): ends += 1
		check(not out, "a closed ring lets nobody in (%s, %d walls, %d loose ends)" % ["cut corners" if cut else "square", b.of_kind("wall").size(), ends])

func _fight() -> void:
	sweep(); h.relaxed = false; var z := -24.0; var line: Array[Building] = []
	var t := b.place_free("watchtower", Vector3(1, 0, z + 1)); for k in range(-3, 4): line.append(b.place_free("wood_wall", Vector3(k * 4, 0, z), 0, 2))
	h.nav.poll(true); h.nav.poll(true); for k in 60: h.spawn(0, randf_range(-3, 3), z - randf_range(8, 14))
	var close := INF; var early := false; var was := {}; var through := 0; var fell := -1
	for k in 1800:
		step(1); h.nav.poll()
		if line[3].dead or line.any(func(w: Building) -> bool: return w.dead): fell = k; break
		early = early or t.hp < t.max_hp() - 0.5
		for i in h.in_radius(Vector3(0, 0, z), 8.0):
			if absf(h.px[i]) > 10.0: continue
			if h.pz[i] < z: close = minf(close, z - h.pz[i])
			elif was.has(i): through += 1
			was.erase(i)
			if h.pz[i] < z: was[i] = true
	check(fell > 0 and not early, "they break the fence first, the tower behind it is whole (%.1f s)" % (fell / 30.0))
	check(through == 0, "nobody slips through it (%d)" % through); check(close > 0.35 and close < 1.3, "they stand right at the fence, not in it (%.2f m)" % close)
	for w in line: if not w.dead: b.damage(w.uid, 1e9)
	h.nav.poll(true); h.nav.poll(true); var hurt := false
	for k in 900:
		step(1); h.nav.poll()
		if t.dead or t.hp < t.max_hp(): hurt = true; break
	check(hurt, "with the fence gone they reach it")
	# An open way round a fence is taken instead of chewing it.
	sweep(); t = b.place_free("watchtower", Vector3(1, 0, z + 1)); var w := b.place_free("steel_wall", Vector3(0, 0, z)); h.nav.poll(true); h.nav.poll(true)
	var c := FlowField.cell_of(1, z - 1); check(h.nav.extra[c] >= w.chew() - 0.01, "going through costs the time to break it (%.0f)" % h.nav.extra[c]); b.ev_removed(w.uid, false); check(h.nav.extra[c] < 1.0, "and nothing once it is gone")

func _leaper() -> void:
	sweep(); h.relaxed = false; var z := -24.0; for k in range(-6, 7): b.place_free("wood_wall", Vector3(k * 4, 0, z))
	h.nav.poll(true); h.nav.poll(true); var over := false
	for k in 6: var i := h.spawn(0, k - 3.0, z - 6.0); if i >= 0: h.variant[i] = 1
	for k in 600:
		step(1); h.nav.poll()
		for i in h.in_radius(Vector3(0, 0, z + 5), 4.0): if h.variant[i] == 1 and h.pz[i] > z + 2.2: over = true
		if over: break
	check(over, "a Wall-Leaper still jumps a low fence")

## Turrets shoot past every wall, even the tallest right in front of them.
func _over() -> void:
	var g := TurretSystem.new(); add_child(g); g.set_physics_process(false); var z := -24.0; var blind := PackedStringArray(); var tried := 0
	for d: BuildingData in DB.buildings.values() if DB.buildings is Dictionary else DB.buildings:
		if d.kind != "turret" or float(d.raw.turret.get("min_range", 0.0) if d.raw.turret.get("min_range", 0.0) is float else 0.0) > 0.0: continue
		sweep(); h.relaxed = false; for k in range(-3, 4): b.place_free("titan_wall", Vector3(k * 4, 0, z), 0, 3)
		if b.place_free(d.id, Vector3(1, 0, z + d.size.y * 0.5)) == null: continue
		var w := h.spawn(0, 1.0, z - 9.0); if w < 0: continue
		h.hp[w] = 1e6; h.rise[w] = 0.0; tried += 1; var hit := false
		for k in 200:
			step(1); h.px[w] = 1.0; h.pz[w] = z - 9.0; h.rise[w] = 0.0; for q in 2: g._physics_process(1.0 / 60.0)
			if h.hp[w] < 1e6 - 1.0: hit = true; break
		if not hit: blind.append(d.id)
	check(tried >= 6 and blind.is_empty(), "every turret shoots past the tallest wall (%d kinds) %s" % [tried, blind]); g.queue_free()

## A village saved before: its walls stand in the middle of a square, and stay good walls.
func _old() -> void:
	sweep(); Net.broadcast(&"build", &"ev_placed", [b._next_uid, "wood_wall", b._ground(Vector3(0, 0, 21)), 0, 1]); var w: Building = b.of_kind("wall")[0]
	check(w.lip.is_empty() and w.cells.size() == 2 and w.cells.has(FlowField.cell_of(1, 21)) and h.nav.block[w.cells[0]] == w.uid, "an old wall closes its own square")
	var n := put("wood_wall", Vector3(4.2, 0, 21.3)); check(n != null and is_equal_approx(n.position.z, 21.0) and is_equal_approx(n.position.x, 4.0), "and the next one goes on from it")
