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
	var luck: Array = DB.tiers.map(func(z: ZombieTierData) -> float: var v := z.lucky; z.lucky = 0.0; return v)
	Economy.reset(); Economy.bank.usd = 0; GameState.phase = GameState.Phase.PLAYING
	var one := float(DB.tiers[0].usd); var apex := float(DB.tiers[4].usd)
	l.on_kill(0, Vector3(50, 0, 0), 0, 0, 0)
	check(l.count() >= 1 and is_equal_approx(lying(0), one), "a Shambler drops $%d" % int(one))
	l.on_kill(0, Vector3(50, 0, 0), 0, 0, 0)
	check(l._dense[0].size() == 1 and is_equal_approx(lying(0), one * 2.0), "nearby coins merge")
	for k in 25: l.on_kill(4, Vector3(80, 0, 0), 0, 0, 0)
	check(is_equal_approx(lying(0), one * 2.0 + apex * 25), "25 Apexes pay 25 times")
	check(l._dense[LootManager.STACK].size() == 1, "a fat pile shows as a coin stack")
	run(0.6)
	check(l.vacuum(Vector3(50, 0, 0), 5.0) >= 1, "vacuum takes what is in range")
	run(1.0)
	check(Economy.bank.usd == int(one * 2.0), "and it lands in the bank (%d)" % Economy.bank.usd)
	var c := l.claim(Vector3(80, 0, 0))
	check(c >= 0 and l.claimed(c), "drone claims the heart or coins")
	var left := l.count(); check(l.vacuum(Vector3(80, 0, 0), 5.0) == left - 1, "a claimed drop is not vacuumed")
	l.carry(c, Vector3(1, 5, 1)); check(l.pos_of(c) == Vector3(1, 5, 1), "carried")
	l.take(c); run(1.0)
	check(Economy.bank.usd == int(one * 2.0 + apex * 25) and l.count() == 0, "delivered (%s)" % str(Economy.bank))
	# Player magnet.
	var p := PlayerController.new(); add_child(p); p.global_position = Vector3(20, 0, 0); Game.players[1] = p
	Economy.bank.usd = 0; l.drop(Vector3(24, 0, 0), "usd", 3); l.drop(Vector3(32, 0, 0), "usd", 5)
	run(1.5)
	check(Economy.bank.usd == 3 and l.count() == 1, "magnet pulls 6 m, not 12 m")
	run(45)
	check(Economy.bank.usd == 5 and l.count() == 0, "old drops bank half (%d)" % Economy.bank.usd)
	p.global_position = Vector3(0, 0, 230)
	# Lucky ones: rarer on a Shambler than on anybody above it, five times the gold.
	var before: float = lying(0) + Economy.total_earned.usd
	for k in range(1, 5): check(luck[k] > luck[k - 1] and luck[k - 1] > 0.0, "tier %d is lucky more often than tier %d" % [k + 1, k])
	for k in 20000: l.on_kill(0, Vector3(randf_range(-100, 100), 0, randf_range(-100, 100)), 0, 0, 0)
	check(l.count() <= 400, "never more than 400 visible (%d)" % l.count())
	var usd: float = lying(0) + Economy.total_earned.usd - before
	check(absf(usd - one * 20000) < 10, "not a coin is lost in the overflow (%d)" % int(usd))
	for k in 5: DB.tiers[k].lucky = luck[k]
	before = lying(0) + Economy.total_earned.usd
	for k in 20000: l.on_kill(0, Vector3(randf_range(-100, 100), 0, randf_range(-100, 100)), 0, 0, 0)
	var more: float = (lying(0) + Economy.total_earned.usd - before) / (one * 20000.0); check(more > 1.09 and more < 1.15, "3%% of Shamblers pay five times: %.3f of the plain gold" % more)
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
