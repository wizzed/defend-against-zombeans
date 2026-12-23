extends Node
## Headless checks for the horde core. Run: tools/gd.sh <sandbox> --headless res://scripts/tests/test_horde.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func _ready() -> void:
	GameState.reset(7)
	var t := Terrain.new(); add_child(t)
	var h := HordeManager.new(); add_child(h); h.set_physics_process(false)
	GameState.phase = GameState.Phase.PLAYING
	var th := FlowField.rect_cells(Vector3.ZERO, Vector2(8, 8), 0)
	h.nav.set_block(th, 1, 5.0); h.nav.set_source("th", th, 0.0)
	h.nav.poll(true)
	print("solve ms ", h.nav.solve_ms)
	var c := FlowField.cell_of(30, -40)
	check(absf(h.nav.dist[c] - (50 - 4.5) / 2.0) < 4.0, "distance field is Euclidean (%.1f)" % h.nav.dist[c])
	var dv := Vector2(h.nav.dirx[c], h.nav.dirz[c])
	check(dv.dot(Vector2(-0.6, 0.8)) > 0.98, "flow points home %s" % dv)
	h.relaxed = false
	var id := h.spawn(0, 0, 40)
	h.tick()
	check(h.alive_count == 1, "spawned")
	var hit := h.raycast(Vector3(0, 1.0, 20), Vector3(0, 0, 1), 60, 1)
	check(hit.size() == 1 and hit[0].id == id and not hit[0].head, "body raycast %s" % str(hit))
	hit = h.raycast(Vector3(0, 1.5, 20), Vector3(0, 0, 1), 60, 1)
	check(hit.size() == 1 and hit[0].head, "head raycast")
	check(h.raycast(Vector3(3, 1.0, 20), Vector3(0, 0, 1), 60, 1).is_empty(), "miss")
	check(h.find_target(Vector3(0, 0, 10), 34) == id, "nearest target")
	check(not h.damage(id, 10) and h.damage(id, 10), "two pistol hits kill a Shambler")
	check(GameState.kills == 1, "kill counted")
	for k in 20: h.tick()
	check(h.capacity_left() == HordeManager.MAX, "slot released")
	for k in 200: h.spawn(0, randf_range(-60, 60), 45 + randf() * 20)
	for k in 900: h.tick()
	check(h.attacked.size() == 1 and h.attacked.has(1), "horde reached and attacks the Town Hall %s" % str(h.attacked))
	h.damage_area(Vector3.ZERO, 40, 1e6)
	check(h.alive_count == 0, "area damage clears")
	for k in 30: h.tick()
	# A wall with a gap: the crowd should use the gap.
	for x in range(-40, 41, 4):
		if absi(x) > 2: h.nav.set_block(FlowField.rect_cells(Vector3(x, 0, 30), Vector2(4, 2), 0), 2, 12.0)
	h.nav.poll(true); h.nav.poll(true)
	for k in 300: h.spawn(0, randf_range(-20, 20), 50 + randf() * 10)
	var wall := 0; var hall := 0
	for k in 700:
		h.tick()
		if h.attacked.has(2): wall += 1
		if h.attacked.has(1): hall += 1
	check(hall > 100, "crowd found the gap (hall %d ticks, wall %d ticks)" % [hall, wall])
	h.clear()
	for k in 6000: h.spawn(randi() % 5, randf_range(-200, 200), randf_range(-200, 200))
	var t0 := Time.get_ticks_usec()
	for k in 90: h.tick()
	print("6000 live: %.2f ms/tick" % ((Time.get_ticks_usec() - t0) / 90000.0))
	t0 = Time.get_ticks_usec()
	for k in 1000: h.raycast(Vector3(0, 1, 0), Vector3.FORWARD.rotated(Vector3.UP, k * 0.01), 70, 1)
	print("raycast us ", (Time.get_ticks_usec() - t0) / 1000.0)
	t0 = Time.get_ticks_usec()
	for k in 1000: h.find_target(Vector3(randf_range(-100, 100), 0, randf_range(-100, 100)), 34)
	print("nearest us ", (Time.get_ticks_usec() - t0) / 1000.0)
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)
