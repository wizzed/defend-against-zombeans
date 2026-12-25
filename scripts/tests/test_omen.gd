extends PlayKit
## Boss time: the night, the shape and the held count come at every gate with the right boss, go when somebody rings before the
## real one stands, survive saving and loading, and leave nothing behind. Needs nothing on screen.
##   tools/gd.sh omen_test --headless --fixed-fps 60 res://scripts/tests/test_omen.tscn -- --test --save [--map=ring] [--only=moment,who,ring,load,last]
var o: BossOmen
var messages: HudMessages
func play() -> void:
	BossManager.patient = true
	if want("moment"): await _moment()
	if want("who"): await _who()
	if want("ring"): await _ring()
	if want("load"): await _load()
	if want("last"): await _last()

func _begin(goal := 1_000_000) -> void:
	await fresh(goal); rich(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e9; o = Game.world.get_node("Omen"); messages = Game.hud.messages; messages._queue.clear(); messages._banner = {}
func signs(head: String) -> int: return int(messages._banner.get("head", "") == head) + messages._queue.filter(func(q: Dictionary) -> bool: return q.head == head).size()
func ground_omen() -> float: var v: Variant = Game.terrain._mats[0].get_shader_parameter("omen"); return 0.0 if v == null else float(v)
func clean() -> bool: return o.get_child_count() == 0 and o._shapes.is_empty() and Game.env.omen == 0.0 and Game.env._omen_applied == 0.0 and ground_omen() == 0.0

func _moment() -> void:
	await _begin(); await secs(1.0); check(clean() and Game.hud.counter.hold() == 0.0, "nothing of it before the gate")
	GameState.add_kills(GameState.boss_at(0) - 1, 1); await secs(0.5); check(clean(), "nor one kill short of it"); messages._queue.clear(); messages._banner = {}
	var cam := get_viewport().get_camera_3d(); var bigs := h.bigs.size(); GameState.add_kills(400, 1); await steps(3)
	check(GameState.waiting() and o.who == ["hulk"] and o._shapes.size() == 1, "the Hulk stands there (%s)" % [o.who]); check(signs("BOSS TIME") == 1 and signs("RING THE SIREN") == 0, "one sign")
	check(not get_tree().paused and p.can_act() and get_viewport().get_camera_3d() == cam and Engine.time_scale == 1.0, "nobody loses the controls")
	var from := p.global_position; p.bot_move(Vector2(0, -1)); await secs(1.0); idle(); check(p.global_position.distance_to(from) > 1.5, "one walks on (%.1f m)" % p.global_position.distance_to(from))
	await secs(2.5); check(is_equal_approx(Game.env.omen, 1.0) and is_equal_approx(ground_omen(), 1.0) and o.rise == 1.0, "all of it within 3.5 seconds"); check(Game.env.omen_col == BossOmen.LOOK.hulk.col, "in its colour")
	var solid := o.find_children("*", "CollisionObject3D", true, false).size() + o.find_children("*", "Light3D", true, false).size() + o.find_children("*", "GPUParticles3D", true, false).size(); check(solid == 0 and h.bigs.size() == bigs, "a picture only: no body, no light, not in the horde")
	var root: Node3D = o._shapes[0].root; var foot := root.position; var top := foot.y + o._tall
	check(foot.z < (Terrain.GATE_Z if Terrain.canyon() else -Terrain.VALLEY_R), "behind the enemy's end (z %.0f)" % foot.z); check(rad_to_deg(atan2(top, -foot.z)) > 15.0, "over every wall: %.0f degrees up from the hall" % rad_to_deg(atan2(top, -foot.z)))
	var k: HudCounter = Game.hud.counter; check(k.hold() > 0.99 and k._held_col == BossOmen.LOOK.hulk.col, "the count is held in its colour"); check(k.ask() == "Arriving in 3 minutes", "and says only how long: %s" % k.ask())
	var shown := k.shown; var kick := k._last_kills; GameState.add_kills(500, 1); await secs(0.6); check(k.shown == shown and k._last_kills == kick and GameState.kills == GameState.boss_at(0), "500 more do not move it")
	o._next = 0.1; o._flare = 0.0; var before := signs("BOSS TIME"); await steps(12); check(o._flare > 0.5 and signs("BOSS TIME") <= before and o._wait > BossOmen.REMIND, "a reminder without words, the next one later (%.0f s)" % o._next)
	Settings.values.detail = 0; Settings.changed.emit("detail"); await steps(3); check(o._halos.all(func(q: Node3D) -> bool: return not q.visible) and o._shapes[0].root.visible and Game.env.omen == 1.0, "on the lowest quality: the night and the bare shape"); Settings.values.detail = 2; Settings.changed.emit("detail")
	GameState.set_phase(GameState.Phase.DEFEAT); await secs(4.0); check(clean(), "it goes with the run")

## Every gate of every length.
func _who() -> void:
	for goal: int in [50_000, 300_000, 1_000_000, 5_000_000]:
		await _begin(goal); var ok := true
		for g in GameState.boss_count() + 1:
			GameState._next_ms = g; GameState.kills = 0; await secs(3.2); ok = ok and clean(); GameState.kills = GameState.cap(); await steps(3)
			var is_: Array = o.who.duplicate(); var should: Array = ["colossus"] if g == GameState.boss_count() else BossManager.who_at(g); is_.sort(); should = should.duplicate(); should.sort()
			if is_ != should or o._shapes.size() != should.size() or Game.env.omen_col != BossOmen.LOOK[o.who[0]].col: ok = false; note("gate %d of %d: %s, should be %s" % [g, goal, is_, should])
		check(ok, "%s: who stands there is who comes, at all %d gates" % [UI.commas(goal), GameState.boss_count() + 1])

func _ring() -> void:
	await _begin(); GameState._next_ms = 1; GameState.kills = GameState.cap(); await secs(4.0); check(o._shapes.size() == 2, "two Hulks wait"); cmd(&"siren", &"cmd_ring"); var both := false; var came := false; var sank := false
	for i in 600:
		await get_tree().physics_frame
		if o._shapes.size() > 0 and o.rise < 0.5: sank = true
		if Game.bosses.active.size() > 0: came = true; both = both or o.get_children().any(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	check(came and sank and not both, "they sink, and are gone before the first one stands"); check(clean(), "the night is over"); check(GameState.full() and Game.hud.counter.hold() > 0.99 and Game.hud.counter.ask() == "Beat the boss", "the count stays held until they are down")
	for i in 60:
		if not Game.bosses.fighting() and not Game.bosses.called: break
		for big in Game.bosses.active.duplicate(): Game.bosses.host_event(&"ev_die", [big.uid])
		await secs(0.3)
	await secs(1.0); check(not GameState.full() and Game.hud.counter.hold() == 0.0 and clean(), "then it runs again")

func _load() -> void:
	Game.args["save"] = "1"; await _begin(); GameState._next_ms = 0; for i in 2: GameState.kills = GameState.cap(); GameState.pass_gate()
	GameState.kills = GameState.cap(); await secs(4.0); check(o.who == ["broodmother"], "the Broodmother waits"); RunSave.save_now(); var old := o.get_instance_id()
	RunFlow.resume(); await steps(8); grab(); Game.hud.close_all(); get_tree().paused = false; await steps(4); o = Game.world.get_node("Omen"); messages = Game.hud.messages
	check(o.get_instance_id() != old and GameState.waiting() and o.who == ["broodmother"], "after loading she still does (%s)" % [o.who]); check(o.rise == 1.0 and Game.env.omen == 1.0 and is_equal_approx(ground_omen(), 1.0), "at once, with her night"); check(signs("BOSS TIME") == 0, "without a second sign"); check(Game.hud.counter.hold() > 0.0, "and the count is held")
	cmd(&"siren", &"cmd_ring"); await secs(6.0); check(clean() and Game.bosses.fighting(), "and she comes when called")

func _last() -> void:
	await _begin(); GameState._next_ms = GameState.boss_count(); GameState.add_kills(GameState.goal, 1); await secs(4.0); check(GameState.waiting() and o.who == ["colossus"] and o.rise == 1.0, "The Colossus waits behind the last kill")
	s.volume = 100; cmd(&"siren", &"cmd_ring"); var both := false
	for i in 1500:
		await get_tree().physics_frame
		if Game.bosses.colossus: both = both or not o._shapes.is_empty(); break
	check(Game.bosses.colossus != null and not both, "it is one, not two"); await secs(3.0); check(clean() and GameState.phase == GameState.Phase.BOSS, "and the crimson has the sky")
