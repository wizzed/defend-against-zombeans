extends Node
## The Siren calls at its full rate for as long as it stands there: no trickle once a crowd is on the field, no lulls.
##   --at=300 [--secs=40]
var bad := 0
func check(ok: bool, what: String) -> void: print(("PASS  " if ok else "FAIL  ") + what); bad += int(not ok)
func _ready() -> void:
	seed(5); GameState.map = StringName(Game.arg("map", "canyon")); GameState.reset(5); GameState.goal = 1_000_000; var w := GameWorld.new(); add_child(w); await get_tree().physics_frame
	if Game.hud: Game.hud.guide.off = true
	Game.player.virtual_input = true; Game.player.away = true; Game.boons.set_physics_process(false); var s := Game.siren; var at := int(Game.arg("at", "300"))
	for l in DB.siren.levels.size(): if DB.siren.levels[l].cap >= at: s.level = l + 1; break
	Economy.bank = {"usd": 9_000_000}; s.ev_volume(at); await get_tree().create_timer(1.0).timeout
	var d := Game.director; var want := d.spawn_rate(); var secs := int(Game.arg("secs", "40")); var rates: Array[float] = []; var bits: Array[int] = []; var seen := d.spawned_bodies; var tick := 0
	for k in secs / 5:
		var n := d.spawned_bodies; var t := GameState.run_time
		while GameState.run_time - t < 5.0:
			await get_tree().physics_frame; tick += 1
			if tick % 6 == 0: bits.append(d.spawned_bodies - seen); seen = d.spawned_bodies
			Game.player.hp = Game.player.max_hp; Game.build.town_hall.hp = Game.build.town_hall.max_hp()
		rates.append((d.spawned_bodies - n) / (GameState.run_time - t)); print("  %3d s: %6.1f a second, %d alive" % [(k + 1) * 5, rates[-1], Game.horde.alive_count])
	var late := rates.slice(rates.size() / 2); var low: float = late.min()
	check(low > want * 0.8, "%d%% promises %.1f a second; the slowest 5 s of the second half brought %.1f" % [at, want, low])
	var mean := want * 0.1; check(want < 50.0 or bits.count(0) <= bits.size() * 0.02 and bits.max() < mean * 2.8, "every tenth of a second brings some: %d to %d, %.1f on average" % [bits.min(), bits.max(), mean])
	print("  bits ", bits.slice(0, 120))
	# Above 200% they are fewer and tougher, and each is worth as many kills, coins and as much health as it stands for.
	var h := Game.horde; var worth := WaveDirector.bundled(at); var sum := 0; var many := 0
	for i in HordeManager.MAX: if h.live[i] == 1 and h.bossed[i] == 0 and h.variant[i] != 3: sum += h.many[i]; many += 1
	check(absf(sum / maxf(1.0, many) - worth) < 0.15 * worth if at > 200 else sum == many, "each is worth %.2f kills, meant were %.2f; %d on the field" % [sum / maxf(1.0, many), worth, h.alive_count])
	s.ev_volume(0); h.clear(); GameState.phase = GameState.Phase.PLAYING; d.process_mode = Node.PROCESS_MODE_DISABLED
	var got := []
	for n: int in [1, 4]:
		var k0 := GameState.kills; var x0 := GameState.xp; var i := h.spawn(0, 0.0, -40.0, 0, 0); h.many[i] = 1; h.bundle(i, n); var hp := h.hp[i]; var saved: Dictionary = bytes_to_var(var_to_bytes(h.save_state())); h.save_apply(saved); check(h.many[i] == n and is_equal_approx(h.hp[i], hp), "saved with its %d" % n)
		h.damage(i, hp * 0.9, 0, HordeManager.Src.TURRET); check(h.live[i] == 1, "still up after most of it"); h.damage(i, hp * 20.0, 0, HordeManager.Src.TURRET); got.append([GameState.kills - k0, GameState.xp - x0, hp])
	check(got[0][0] == 1 and got[1][0] == 4 and absf(got[1][2] / got[0][2] - 4.0) < 0.05 and absf(got[1][1] - got[0][1] * 4.0) < 0.05 * maxf(1.0, got[1][1]), "one for four: %s" % [got])
	print("RESULT %s" % ("OK" if bad == 0 else "BAD (%d failures)" % bad)); get_tree().quit(int(bad > 0))
