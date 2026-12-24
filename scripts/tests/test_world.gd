extends Node
## Headless checks for terrain, scenery, salvage, mood and effects.
## Run: tools/gd.sh <sandbox> --headless res://scripts/tests/test_world.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func _ready() -> void:
	GameState.reset(7); GameState.phase = GameState.Phase.PLAYING; Economy.reset()
	var t := Terrain.new(); add_child(t)
	var flat := true; var steep := 0.0; var walk := 0.0
	if TestMap.canyon(): _canyon_ground(t)
	else: for k in 20000:
		var a := randf() * TAU; var r := sqrt(randf()) * 230.0; var p := Vector2(cos(a), sin(a)) * r
		var h := t.height_at(p.x, p.y)
		var s := absf(t.height_at(p.x + 2.0, p.y) - h) / 2.0
		if r < 60.0 and absf(h) > 0.001: flat = false
		if r < 158.0: steep = maxf(steep, s)
		else: walk = maxf(walk, s)
	if not TestMap.canyon():
		check(flat, "flat inside r = 60"); check(steep < 0.062, "gentle swells (max slope %.3f)" % steep); check(walk < 0.7, "craters passable (max slope %.2f)" % walk)
		check(t.height_at(253, 0) - t.height_at(230, 0) > 12.0, "cliffs rise")
	var t0 := Time.get_ticks_usec()
	for k in 100000: t.height_at(k * 0.002, 30.0)
	print("height_at %.2f us" % ((Time.get_ticks_usec() - t0) / 100000.0))
	var t2 := Terrain.new(); add_child(t2)
	check(t2.height_at(30, -97) == t.height_at(30, -97) and t2.nodes[9].pos == t.nodes[9].pos and t2.scenery.count == t.scenery.count, "same seed, same valley")
	t2.free(); Game.terrain = t

	var kinds := {}
	for n in t.nodes: kinds[n.res] = kinds.get(n.res, 0) + 1
	check(kinds.scr == 14 and kinds.cor == 8 and kinds.hrt == 4, "salvage counts %s" % kinds)
	check(Terrain.ring_of(t.nodes[-1].pos.x, t.nodes[-1].pos.z) == 4, "altars in Ring 4")
	var i := t.nearest_node(t.nodes[0].pos + Vector3(1, 0, 0), 3.0)
	check(i == 0, "nearest node"); var gold: int = Economy.bank.usd
	t.cmd_harvest(0); t.cmd_harvest(0); t.cmd_harvest(999)
	check(Economy.bank.usd == gold + t.worth(0) and t.worth(0) == 300 and t.nodes[0].taken, "harvest pays once"); check(t.nearest_node(t.nodes[0].pos, 3.0) == -1, "taken node is gone")
	t.cmd_harvest(14); t._retire(t.nodes[14])
	check(not (t.nodes[14].node3d.find_child("Glow", true, false) as Node3D).visible and t.nodes[14].node3d.visible, "a spent fissure stays, dark")
	check(t.nodes_state()[0] == 1 and t.nodes_state()[1] == 0, "late join state")

	var nav := FlowField.new(); t.scenery.register_nav(nav)
	var cost := 0; for c in nav.extra: if c > 0.0: cost += 1
	check(cost > (150 if TestMap.canyon() else 400), "obstacles cost the horde a detour (%d cells)" % cost)
	var pine: Dictionary
	for p in t.scenery._props: if String(p.id).begins_with("pine"): pine = p; break
	var at: Vector3 = (pine.t as Transform3D).origin
	var before := space_hits(at); await get_tree().physics_frame; await get_tree().physics_frame
	before = space_hits(at)
	t.clear_props(FlowField.rect_cells(at, Vector2(4, 4), 0.0)); await get_tree().physics_frame; await get_tree().physics_frame
	check(pine.off and nav.extra[FlowField.cell_of(at.x, at.z)] == 0.0, "building clears scenery and its path cost")
	check(before > space_hits(at), "and its collider")
	nav.set_block(FlowField.rect_cells(Vector3.ZERO, Vector2(8, 8), 0), 1, 5.0); nav.set_source("th", FlowField.rect_cells(Vector3.ZERO, Vector2(8, 8), 0)); nav.poll(true)
	var worst := 0.0
	if TestMap.canyon():
		for k in 64: var c := FlowField.cell_of(-42.0 + 84.0 * k / 63.0, Terrain.DREAD - 8.0 - k % 4 * 6.0); worst = maxf(worst, nav.dist[c])
		check(worst < 170.0, "every gate reaches home (worst path %.0f cells, straight 85)" % worst)
	else: for k in 64: var c := FlowField.cell_of(cos(k * TAU / 64) * 210.0, sin(k * TAU / 64) * 210.0); worst = maxf(worst, nav.dist[c])
	if not TestMap.canyon(): check(worst < 260.0, "every direction reaches home (worst path %.0f cells, straight 105)" % worst)

	var env := EnvironmentController.new(); add_child(env)
	for m: String in EnvironmentController.ORDER: env.pinned = m; env.snap()
	check(env.mood.w == 1.0 and env.sun.light_energy > 0.5, "moods apply")

	var fx := FXManager.new(); add_child(fx)
	t0 = Time.get_ticks_usec(); var frames := 120
	for f in frames:
		for k in 25: fx.zombie_death(k % 5, Vector3(k, 0, -20), Vector3.ZERO)
		for k in 33: fx.tracer(Vector3(0, 2, 0), Vector3(k, 1, -40))
		for k in 4: fx.explosion(Vector3(k * 3, 0, -30), 3.0)
		for k in 15: fx.impact(Vector3(k, 1, -10)); fx.damage_number(Vector3(k, 1, -10), 10)
		fx._process(1.0 / 60.0)
	var per := (Time.get_ticks_usec() - t0) / 1000.0 / frames; var nodes := fx.get_child_count()
	check(per < 1.5, "1,500 deaths + 2,000 tracers + 240 explosions a second cost %.2f ms a frame" % per)
	for k in 5000: fx.explosion(Vector3(k % 50, 0, -30), 3.0); fx.zombie_death(0, Vector3(0, 0, -20), Vector3.ZERO)
	check(fx.get_child_count() == nodes and fx.stats().dropped > 5000, "overload drops instead of growing %s" % fx.stats())
	fx.arc(PackedVector3Array()); fx.arc(PackedVector3Array([Vector3.ZERO])); fx.beam(Vector3.ZERO, Vector3.ZERO); fx.spray(Vector3.ZERO, Vector3.DOWN, 5, &"cryo"); fx.explosion(Vector3.ZERO, 2, &"nonsense")
	fx.orbital(Vector3(0, 0, -30), 8, 1.0); fx.orbital(Vector3(9, 0, -30), 8, 1.0); fx.smoke_flare(Vector3.ZERO, 1.0); fx.text(Vector3.ZERO, "Hi")
	for f in 240: fx._process(1.0 / 60.0)
	check(not fx._strikes[0].on and fx._flares.is_empty(), "long effects end")
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)

## A level yard, a climb you can build on, a steep hill, and cliffs on every side.
func _canyon_ground(t: Terrain) -> void:
	var yard := 0.0; var climb := 0.0; var hill := 0.0; var wall := 1e9
	for k in 20000:
		var x := randf_range(-45, 45); var z := randf_range(Terrain.TOP + 4.0, Terrain.YARD_BACK - 1.0); var h := t.height_at(x, z)
		var s := maxf(absf(t.height_at(x + 2.0, z) - h), absf(t.height_at(x, z - 2.0) - h)) / 2.0
		if Terrain.on_spur(x, z, 2.0): continue  # The rocks, see test_objectives.
		if z > -34.0: yard = maxf(yard, absf(h))
		elif z > Terrain.FRONT_MAX: climb = maxf(climb, s)
		else: hill = maxf(hill, s)
	for k in 60: var z := lerpf(Terrain.TOP, Terrain.BACK, k / 59.0); for sx: float in [-1.0, 1.0]: wall = minf(wall, t.height_at(sx * 64.0, z) - t.height_at(sx * 46.0, z))
	for x in range(-45, 46, 5): wall = minf(wall, minf(t.height_at(x, Terrain.BACK + 14.0), t.height_at(x, Terrain.TOP - 14.0) - t.height_at(x, Terrain.TOP + 4.0)))
	check(yard < 0.02, "the yard is level (%.3f m)" % yard); check(climb < 0.13, "the ground up to the last front is easy to build on (max slope %.3f)" % climb); check(hill < 0.6, "the hill is steep but walkable (max slope %.2f)" % hill)
	check(wall > 10.0, "cliffs close all four sides (lowest %.0f m)" % wall)

func space_hits(p: Vector3) -> int:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p + Vector3.UP * 2.0; q.collision_mask = 1
	return get_viewport().world_3d.direct_space_state.intersect_point(q).size()
