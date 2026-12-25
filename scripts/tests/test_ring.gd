extends PlayKit
## The last kill does not call The Colossus. Somebody has to ring the Siren for it, and may go on killing first: that pays, costs time and counts for nothing.
func play() -> void:
	BossManager.patient = true
	if want("gate"): await _gate()
	if want("early"): await _early()
	if want("wait"): await _wait()
	if want("ring"): await _ring()
	if want("alone"): await _alone()

func _full() -> void:
	await fresh(10_000); rich(); p.max_hp = 1e8; p.hp = 1e8; cmd(&"siren", &"cmd_set_volume", [100]); await secs(12.0)
	GameState.kills = GameState.goal - 1; GameState._next_ms = 99; GameState.add_kills(5, 1); await steps(3)

func _wait() -> void:
	await _full(); var m := Game.bosses; var t0 := GameState.run_time; var kinds := 0; for n in h.kills_kind: kinds += n
	check(GameState.waiting() and GameState.kills == GameState.goal and m.finale == BossManager.Finale.NONE and not s.dead and s.volume == 100, "the last kill: the count is full and the Siren sings on")
	var coins: int = Economy.total_earned.usd; await secs(45.0); for i in h.in_radius(Vector3.ZERO, 400.0): h.last_hit[i] = 1; h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1)
	await secs(5.0); check(GameState.waiting() and m.colossus == null and GameState.phase == GameState.Phase.PLAYING, "nearly a minute later nobody has come")
	check(GameState.after > 20 and GameState.kills == GameState.goal, "they still come and fall, uncounted: %d after" % GameState.after); check(Economy.total_earned.usd > coins, "and still pay")
	var now := 0; for n in h.kills_kind: now += n
	check(now == kinds, "none of them is in the score by kind or by hand (%d, %d)" % [kinds, now]); check(GameState.run_time - t0 > 49.0 and absf(float(Records.current().time) - GameState.run_time) < 0.1, "but the clock runs on, and the record with it")
	cmd(&"siren", &"cmd_set_volume", [60]); await steps(2); check(s.volume == 60, "the dial still turns"); check(HudGoal.pick().id == "ring", "the goal says what to do: %s" % HudGoal.pick().t); check(RunSave.unfit() == "", "it can be saved: '%s'" % RunSave.unfit())
	Game.hud.open_siren(); await steps(4); var con: SirenConsole = Game.hud.screen; check(con._ring.visible and con._quiet.visible, "one more button on the desk"); for code: Key in [KEY_ENTER, KEY_KP_ENTER]: var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = true; Input.parse_input_event(e); await steps(3)
	check(not s.dead and Game.bosses.finale == BossManager.Finale.NONE and Game.hud.any_open(), "Enter never rings it"); Game.hud.close_all(); await steps(2)

func _ring() -> void:
	await fresh(); cmd(&"siren", &"cmd_ring"); await steps(3); check(not s.dead and Game.bosses.finale == BossManager.Finale.NONE, "no ringing before the count is full")
	await _full(); await secs(8.0); Game.hud.open_siren(); await steps(4); var con: SirenConsole = Game.hud.screen; con._ring.pressed.emit(); await steps(3)
	check(s.dead and Game.bosses.finale == BossManager.Finale.OVERLOAD and not Game.hud.any_open(), "it rings: the Siren bursts and the console closes"); check(not GameState.waiting(), "nobody waits any more")
	check(await until(func() -> bool: return Game.bosses.colossus != null and GameState.phase == GameState.Phase.BOSS, 25.0), "and The Colossus comes"); check(GameState.goal_time >= 0.0 and GameState.goal_time < GameState.run_time - 8.0, "the split is the last kill's")
	var c := Game.bosses.colossus; Game.horde.damage(c.horde_id, 1e9, 0, HordeManager.Src.CHEAT); await secs(1.0)
	for k in 40:
		if c.dead: break
		Game.horde.damage(c.horde_id, 1e9, 0, HordeManager.Src.CHEAT); await secs(0.5)
	check(await until(func() -> bool: return GameState.phase == GameState.Phase.VICTORY, 40.0), "victory"); check(absf(float(Records.current().time) - GameState.run_time) < 0.1, "the wait is part of the time")

## Nobody rings: it comes by itself when its patience ends, the first boss and The Colossus alike.
func _alone() -> void:
	await fresh(); rich(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e8; var m := Game.bosses; GameState.add_kills(5_000, 1); await secs(3.0)
	check(absf(m.wait_t - (BossManager.PATIENCE - 3.0)) < 0.5 and BossManager.PATIENCE == 180.0, "the clock runs: %s left" % HudCounter.left()); check(HudGoal.pick().d == "Arriving in 3 minutes", "the goal shows it: %s" % HudGoal.pick().d); m.wait_t = 59.5; check(HudCounter.soon() == "Arriving in 1 minute", HudCounter.soon()); m.wait_t = 1.0; check(HudCounter.soon() == "Arriving in 1 second", HudCounter.soon())
	Game.hud.open_siren(); await steps(4); check((Game.hud.screen as SirenConsole)._ring.visible, "the bell is there"); Game.hud.close_all(); await steps(2)
	m.wait_t = 5.0; await secs(4.0); check(m.active.is_empty() and not m.called, "not a second early"); check(await until(func() -> bool: return m.active.size() == 1, 5.0) and m.called, "then it comes by itself")
	await secs(1.0); check(m.wait_t == BossManager.PATIENCE, "and the clock is full again"); await _fell(); await secs(1.0); check(GameState.cap() == 25_000, "it falls and the count goes on")
	await _full(); await secs(2.0); check(Game.bosses.wait_t < BossManager.PATIENCE - 1.0 and Game.bosses.finale == BossManager.Finale.NONE, "The Colossus waits as long"); Game.bosses.wait_t = 1.0
	check(await until(func() -> bool: return Game.bosses.colossus != null and GameState.phase == GameState.Phase.BOSS, 30.0), "and comes by itself as well")

func _fell() -> void:
	for k in 60:
		if Game.bosses.active.is_empty() and Game.bosses._calls.is_empty(): break
		for x in Game.bosses.active.duplicate(): h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT)
		await secs(0.5)

## A milestone stops the count until its boss has been called and beaten.
func _gate() -> void:
	await fresh(); rich(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e8; var m := Game.bosses
	GameState.add_kills(4_990, 1); check(GameState.cap() == 5_000 and not GameState.waiting(), "the first gate is at 5,000"); GameState.add_kills(500, 1); await steps(3)
	check(GameState.kills == 5_000 and GameState.after == 490 and GameState.waiting(), "the count stops there: %d, %d more" % [GameState.kills, GameState.after]); await secs(20.0); check(m.active.is_empty() and GameState.splits.is_empty(), "and no boss comes by itself")
	check(HudGoal.pick().id == "ring" and "Siege Hulk" in HudGoal.pick().d, "the goal names it: %s" % HudGoal.pick().d); check(RunSave.unfit() == "", "it can be saved"); var usd: int = Economy.total_earned.usd
	Game.hud.open_siren(); await steps(4); (Game.hud.screen as SirenConsole)._ring.pressed.emit(); check(await until(func() -> bool: return m.active.size() == 1, 5.0), "rung for, it comes"); check(s.volume > 0 and m.called and not GameState.waiting(), "with the Siren on")
	GameState.add_kills(100, 1); check(GameState.kills == 5_000, "still nothing counts"); cmd(&"siren", &"cmd_ring"); await secs(3.0); check(m.active.size() == 1, "ringing twice changes nothing")
	await _fell(); await secs(1.0); check(not m.called and GameState.splits.size() == 1 and GameState.cap() == 25_000, "it falls and the count goes on to 25,000"); check(Economy.total_earned.usd >= usd, "it pays"); GameState.add_kills(100, 1); check(GameState.kills >= 5_100, "counting again")
	GameState.add_kills(50_000, 1); await steps(2); check(GameState.kills == 25_000 and BossManager.next_names() == "Two Siege Hulks", "one gate at a time: %s" % BossManager.next_names()); cmd(&"siren", &"cmd_ring"); await secs(6.0); check(m.active.size() == 2, "both of them"); await _fell(); await secs(1.0); check(GameState.splits.size() == 2, "and on")

## Every gate of the long game, in order, with the words for each.
func _early() -> void:
	await fresh(5_000_000); rich(); hall().hp = 1e9; p.max_hp = 1e8; p.hp = 1e8; var said := PackedStringArray(); var last := 0
	for k in GameState.boss_count():
		var at := GameState.boss_at(k); if at <= last: check(false, "gate %d comes later" % k)
		last = at; GameState.add_kills(5_000_000, 1); if GameState.kills != at: check(false, "gate %d stops at %d, not %d" % [k, at, GameState.kills])
		said.append("%s %s" % [UI.commas(at), BossManager.next_names()]); cmd(&"siren", &"cmd_ring"); await secs(7.0); if Game.bosses.active.size() != BossManager.who_at(k).size(): check(false, "gate %d: %d came" % [k, Game.bosses.active.size()])
		await _fell(); await secs(1.0)
	check(GameState.splits.size() == 9 and GameState.cap() == 5_000_000, "nine gates in five million: %s" % ", ".join(said)); var g := [0, 0, 0]
	for i in h.MAX: if h.live[i] == 1: g[h.grade(i)] += 1
	s.level = 6; h.clear(); for k in 600: h.spawn(k % 5, randf_range(-40, 40), -90.0)
	g = [0, 0, 0]; for i in h.MAX: if h.live[i] == 1: g[h.grade(i)] += 1
	check(g[0] > 60 and g[1] > 150 and g[2] > 150, "giants and titans walk (%s)" % str(g)); var i := h.spawn(0, 0, -80, 0, 2); check(absf(h.scl[i] - 1.85) < 0.2 and h.hp[i] > 8.0 * 20.0, "a titan is big and tough (%.2f, %.0f)" % [h.scl[i], h.hp[i]])
	var was: int = h.kills_kind[20] + h.kills_kind[21]; h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1); await steps(3); check(h.kills_kind[20] + h.kills_kind[21] == was + 1, "and counted as its own kind"); check(Records.toll(Records.current()).grades[2] >= 1, "in the record too")
	await fresh(1_000_000); s.level = 6; for k in 200: h.spawn(k % 5, randf_range(-40, 40), -90.0)
	check(h.bits.size() > 0 and range(h.MAX).all(func(n: int) -> bool: return h.live[n] == 0 or h.grade(n) == 0), "none of them in the million")
