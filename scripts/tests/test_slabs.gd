extends PlayKit
## The Colossus falls apart under fire: how many slabs, which ones, where they end up, and that a loaded game shows the same.
func play() -> void:
	await fresh(1_000_000); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); BossIntro.mute = true; Slabs._table = []
	GameState.kills = 1_000_000; Game.bosses.start_finale(); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0)
	var g := Game.bosses.active[0] as BigEnemy; check(g is Colossus, "the Colossus is here"); await secs(1.0); var q := g.get_node_or_null(^"Slabs") as Slabs; check(q != null and q.left.size() > 200 and q.off == 0, "whole: %d slabs and none off" % (q.left.size() if q else -1)); if q == null: return
	var all := q.left.size(); var full := g.max_hp; p.max_hp = 1e9; p.hp = 1e9; g.hold(60.0)
	# Shot at the left knee side: what comes off is near it.
	var aim := q.place(q.left[0]); q._hit = Vector3.INF; var seen: Array[int] = q.left.duplicate(); p.weapons._big_at[h_id(g)] = aim; g.hp = full * 0.96
	await secs(0.9); var fell := seen.filter(func(i: int) -> bool: return not i in q.left); var far := 0.0; for i: int in fell: far = maxf(far, q.place(i).distance_to(aim))
	check(fell.size() == q.want() and fell.size() >= 6, "4%% of his health: %d slabs off (%d wanted)" % [fell.size(), q.want()]); check(far < 9.0, "all of them near the hit (%.1f m)" % far)
	g.hp = full * 0.5; await secs(12.0); check(q.off == q.want() and absi(q.off - int(all * 0.4)) <= 1, "half his health: %d of %d off" % [q.off, all]); check(q._live.size() <= q._most, "never more than %d lying about" % q._most)
	await secs(10.0); check(q._live.is_empty(), "and the ground is clear again")
	var pic := q._map.get_data().count(255); check(pic == q.off, "the picture the shader reads agrees (%d)" % pic)
	# Somebody who comes later sees him as he is, without a landslide.
	q.free(); q = Slabs.of(g); g.add_child(q); await steps(3); check(q.off == q.want() and q._live.is_empty(), "loaded: %d off at once, none falling" % q.off)
	g.hold(0.0); h.damage(h_id(g), 1e15, 0, HordeManager.Src.CHEAT); check(g.dead or g.hp <= 0.0, "felled"); await until(func() -> bool: return not is_instance_valid(q) or q.left.is_empty(), 40.0); check(not is_instance_valid(q) or q.left.is_empty(), "the rest comes down with him (%d left)" % (q.left.size() if is_instance_valid(q) else 0))
func h_id(g: BigEnemy) -> int:
	for i in range(-2, -60, -1): if h.big(i) == g: return i
	return 0
