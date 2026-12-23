extends GunKit
## Numbers, not verdicts: what a Mk V gun costs per frame against the same gun at Mk I, back to back, with 3,000 zombies in front.
##   tools/gd.sh <box> res://scripts/tests/measure_guns.tscn --resolution 1280x720 --disable-vsync --fixed-fps 60 -- --test [--guns=minigun,rocketpod,railgun] [--n=3000]
## Without --headless it includes drawing. Trust the ratio, not the milliseconds, on a busy PC.
func play() -> void:
	seed(5); await fresh(); arm(); own_all(); lane = Vector3(0, 0, -26); stand(lane); var n := int(Game.arg("n", "3000"))
	# Nobody loses while we measure: health is topped up on every tick, not only between shots.
	get_tree().physics_frame.connect(func() -> void: if is_instance_valid(p): p.hp = p.max_hp; hall().hp = hall().max_hp())
	var list := Array(Game.arg("guns", "minigun,rocketpod,railgun").split(",")); await _fill(n); await secs(2.0)
	for id: String in list:
		var got := {0: [], 1: [], 5: []}
		for turn in 4:
			# Whoever fires first after the idle turn meets the thickest crowd, so they take turns.
			for mk: int in ([0, 1, 5] if turn % 2 == 0 else [0, 5, 1]):
				await _fill(n); var d := hold(id, maxi(mk, 1)); await steps(20)
				var at := -1; var k0 := GameState.kills; var last := Time.get_ticks_usec()
				for e in 240:
					if e % 6 == 0: await _fill(n, false)
					if not h.alive(at) or e % 40 == 0: at = h.find_target(p.global_position, 60.0, 8.0)
					if h.alive(at): face(h.pos_of(at))
					w.ammo[id] = maxi(int(w.ammo[id]), 4); w.reloading = 0.0
					p.bot_fire(mk > 0 and (d.mode == "auto" or e % 4 < 2)); await get_tree().process_frame
					var now := Time.get_ticks_usec(); got[mk].append((now - last) / 1000.0); last = now
				p.bot_fire(false)
				print("PERF   %s mk%d kills %d zones %d thrown %d zombies %d run on: %s" % [id, mk, GameState.kills - k0, g.zones.size(), g.live.size(), h.alive_count, GameState.active()])
		for mk: int in got: got[mk].sort()
		var m := func(mk: int, q: float) -> float: return got[mk][int(got[mk].size() * q)]
		print("PERF %-10s median ms: idle %.1f, Mk I %.1f, Mk V %.1f   worst 5%%: %.1f, %.1f, %.1f   slowest: %.0f, %.0f, %.0f" % [id, m.call(0, 0.5), m.call(1, 0.5), m.call(5, 0.5), m.call(0, 0.95), m.call(1, 0.95), m.call(5, 0.95), m.call(0, 0.999), m.call(1, 0.999), m.call(5, 0.999)])
func _fill(n: int, settle := true) -> void:
	while h.alive_count < n and h.spawn([0, 0, 0, 1, 1, 2, 3][randi() % 7], randf_range(-44, 44), randf_range(-140, -36)) >= 0: pass
	if settle: await steps(10)
