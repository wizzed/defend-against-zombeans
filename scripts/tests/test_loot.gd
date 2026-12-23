extends Node
## Headless checks and benchmark for loot. Run: tools/gd.sh <sandbox> --headless res://scripts/tests/test_loot.tscn
var fails := 0
var l: LootManager
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func run(sec: float) -> void:
	for k in int(sec * 60): l._process(1 / 60.0)
## Everything on the ground or in the air, per resource.
func lying(r: int) -> float:
	var s := l._bank[r]
	for i in LootManager.MAX:
		if l.state[i] != LootManager.FREE and l.res[i] == r: s += l.amount[i]
	return s

func _ready() -> void:
	GameState.reset(7); add_child(Terrain.new())
	l = LootManager.new(); add_child(l); l.set_process(false)
	Economy.reset(); Economy.bank.usd = 0; GameState.phase = GameState.Phase.PLAYING
	l.on_kill(0, Vector3(50, 0, 0), 0, 0, 0)
	check(l.count() >= 1 and is_equal_approx(lying(0), 8.0), "a Shambler drops $8")
	l.on_kill(0, Vector3(50, 0, 0), 0, 0, 0)
	check(l._dense[0].size() == 1 and is_equal_approx(lying(0), 16.0), "nearby coins merge")
	for k in 25: l.on_kill(4, Vector3(80, 0, 0), 0, 0, 0)
	var hearts: float = 25.0 * float(DB.tiers[4].drops.hrt)
	check(is_equal_approx(lying(0), 16.0 + 700 * 25) and absf(lying(3) - hearts) <= 12.0, "25 Apexes pay 25 times (%d hearts)" % lying(3))
	check(l._dense[LootManager.STACK].size() == 1, "a fat pile shows as a coin stack")
	run(0.6)
	check(l.vacuum(Vector3(50, 0, 0), 5.0) >= 1, "vacuum takes what is in range")
	run(1.0)
	check(Economy.bank.usd == 16, "and it lands in the bank (%d)" % Economy.bank.usd)
	var c := l.claim(Vector3(80, 0, 0))
	check(c >= 0 and l.claimed(c), "drone claims the heart or coins")
	var left := l.count(); check(l.vacuum(Vector3(80, 0, 0), 5.0) == left - 1, "a claimed drop is not vacuumed")
	l.carry(c, Vector3(1, 5, 1)); check(l.pos_of(c) == Vector3(1, 5, 1), "carried")
	l.take(c); run(1.0)
	check(Economy.bank.usd == 16 + 17500 and absf(Economy.bank.hrt - hearts) <= 12.0 and l.count() == 0, "delivered (%s)" % str(Economy.bank))
	# Player magnet.
	var p := PlayerController.new(); add_child(p); p.global_position = Vector3(20, 0, 0); Game.players[1] = p
	Economy.bank.cor = 0; l.drop(Vector3(24, 0, 0), "cor", 3); l.drop(Vector3(32, 0, 0), "cor", 5)
	run(1.5)
	check(Economy.bank.cor == 3 and l.count() == 1, "magnet pulls 6 m, not 12 m")
	run(45)
	check(Economy.bank.cor == 5 and l.count() == 0, "old drops bank half (%d)" % Economy.bank.cor)
	p.global_position = Vector3(0, 0, 230)
	# Expected scrap: 4% of Shamblers.
	var before: int = Economy.total_earned.scr
	for k in range(1, 5): for r: String in ["scr", "cor", "hrt"]: check(float(DB.tiers[k].drops[r]) > float(DB.tiers[k - 1].drops[r]) and float(DB.tiers[k - 1].drops[r]) > 0.0, "tier %d drops more %s than tier %d" % [k + 1, r, k])
	var rare := [lying(2) + Economy.total_earned.cor, lying(3) + Economy.total_earned.hrt]
	for k in 20000: l.on_kill(0, Vector3(randf_range(-100, 100), 0, randf_range(-100, 100)), 0, 0, 0)
	var got: float = lying(1) + Economy.total_earned.scr - before
	check(got > 680 and got < 920, "scrap rate is 4%% (%d of 20000)" % int(got))
	var c2: float = lying(2) + Economy.total_earned.cor - rare[0]; var h2: float = lying(3) + Economy.total_earned.hrt - rare[1]
	check(c2 > 15 and c2 < 75 and h2 < 16, "cores and hearts are very rare on a Shambler (%d and %d of 20000)" % [int(c2), int(h2)])
	check(l.count() <= 400, "never more than 400 visible (%d)" % l.count())
	var usd: float = lying(0) + Economy.total_earned.usd - (16 + 17500)
	check(absf(usd - 160000) < 10, "not a coin is lost in the overflow (%d)" % int(usd))
	# 1,500 kills a second for ten seconds, with a player in the middle of it.
	p.global_position = Vector3(0, 0, 0)
	var kill_us := 0; var frame_us := 0; var worst := 0
	for f in 600:
		var t0 := Time.get_ticks_usec()
		for k in 25: l.on_kill(randi() % 5, Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)), 0, 0, 0)
		var t1 := Time.get_ticks_usec()
		l._process(1 / 60.0)
		var t2 := Time.get_ticks_usec()
		kill_us += t1 - t0; frame_us += t2 - t1; worst = maxi(worst, t2 - t0)
	var ms := (kill_us + frame_us) / 600000.0
	print("1500 kills/s: kills %.3f ms + frame %.3f ms per frame, worst %.2f ms, %d drops" % [kill_us / 600000.0, frame_us / 600000.0, worst / 1000.0, l.count()])
	check(ms < 1.0, "loot fits its budget (%.3f ms)" % ms)
	var s: Variant = l.net_state(); var n := l.count(); l.net_apply(s)
	check(l.count() <= n and l.count() > 0, "snapshot round trip")
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)
