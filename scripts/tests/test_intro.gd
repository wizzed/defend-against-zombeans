extends PlayKit
## A big one arrives: the world stops for the scene, and until it is dead only its own helpers move. Needs --intro.
func play() -> void:
	if want("scene"): await _scene()
	if want("field"): await _field()
	if want("two"): await _two()
	if want("giant"): await _giant()

func _begin() -> void:
	BossIntro._last = -BossIntro.GROUP_MS; await fresh(); rich(); p.max_hp = 1e8; p.hp = 1e8; cmd(&"siren", &"cmd_set_volume", [100]); await secs(14.0)
func at(i: int) -> Vector2: return Vector2(h.px[i], h.pz[i])
func over(t := 12.0) -> bool: return await until(func() -> bool: return BossIntro.now == null, t)
func big_one() -> BigEnemy: return Game.bosses.active[-1]

func _scene() -> void:
	await _begin(); var i: int = h.lists[0][0]; var cam := get_viewport().get_camera_3d(); var life := p.hp; var usd: int = Economy.bank.usd
	Game.bosses.spawn_miniboss("hulk"); var big := big_one(); await steps(2); var t0 := GameState.run_time; var x := at(i)
	check(BossIntro.now != null and get_tree().paused and get_viewport().get_camera_3d() != cam, "the world stops and the camera leaves"); var from := big.global_position
	await until(func() -> bool: return BossIntro.now == null or BossIntro.now._t > 2.2, 6.0); check(big.act == &"intro", "it roars at the camera (%s)" % big.act)
	var eye := get_viewport().get_camera_3d(); check(eye.is_position_in_frustum(big.aim_point()) and eye.global_position.distance_to(big.aim_point()) < big.height * 2.0 + 12.0, "and fills the picture from %.0f m" % eye.global_position.distance_to(big.aim_point()))
	check(await over(), "the camera comes back"); check(not get_tree().paused and get_viewport().get_camera_3d() == cam and Game.hud.visible, "to where it was")
	check(GameState.run_time - t0 < 0.3 and p.hp == life and at(i).distance_to(x) < 0.6 and Economy.bank.usd == usd, "nothing happened meanwhile (%.2f s, %.2f m)" % [GameState.run_time - t0, at(i).distance_to(x)])
	check(big.global_position.distance_to(from) < 0.5, "it stood still too"); check(float(p.get("_safe_t")) > 0.5, "a breath of safety")

func _field() -> void:
	await _begin(); var i: int = h.lists[0][0]; var x := at(i); await secs(2.0); check(at(i).distance_to(x) > 1.5, "they march (%.1f m)" % at(i).distance_to(x))
	Game.bosses.spawn_miniboss("hulk"); await over(); await secs(1.0); var big := big_one(); x = at(i); var n: int = Game.director.spawned_bodies
	var own := Game.director.spawn_group(Vector3(0, 0, -70), 3.0, 6, 0); var y := at(own[0]); check(not h.halted(own[0]) and h.halted(i), "its helpers are told apart"); await secs(12.0)
	check(h.live[i] == 0 or at(i).distance_to(x) < 1.0, "who was there stands still (%.2f m)" % at(i).distance_to(x)); check(h.live[own[0]] == 0 or at(own[0]).distance_to(y) > 5.0, "what a boss brings does not"); check(Game.director.spawned_bodies == n, "nobody new comes")
	check(big.dead or big.speed() < DB.tiers[0].speed, "it is slower than a Shambler (%.1f of %.1f m/s)" % [big.speed(), DB.tiers[0].speed])
	for k in 30:
		if big.dead: break
		big._pain = -1e12; h.damage(big.horde_id, 1e9, 0, HordeManager.Src.CHEAT); await secs(0.5)
	check(big.dead and not Game.bosses.fighting(), "it falls"); await steps(3); x = at(i); await secs(8.0)
	check(h.halt < 0.0 and (h.live[i] == 0 or at(i).distance_to(x) > 3.0) and Game.director.spawned_bodies > n, "and the march goes on")

func _two() -> void:
	await _begin(); Game.bosses.spawn_miniboss("broodmother"); await steps(2); check(BossIntro.now != null, "the first has a scene"); await over()
	Game.bosses.spawn_miniboss("dreadnought"); await steps(2); check(BossIntro.now == null and Game.bosses.active.size() == 2, "the second of the pair has none")

func _giant() -> void:
	await _begin(); GameState.kills = GameState.goal - 1; GameState._next_ms = 99; GameState.add_kills(1); check(await until(func() -> bool: return Game.bosses.colossus != null, 30.0), "The Colossus comes"); await steps(2)
	check(BossIntro.now != null and get_tree().paused, "with a scene"); await until(func() -> bool: return BossIntro.now == null or BossIntro.now._t > 2.2, 6.0); var c := Game.bosses.colossus; var eye := get_viewport().get_camera_3d()
	check(c.act == &"intro" and eye.is_position_in_frustum(c.aim_point()), "it roars in the picture (%s)" % c.act); check(await over(), "and it ends"); check(not get_tree().paused and GameState.phase == GameState.Phase.BOSS, "the fight begins")
	var n: int = Game.director.spawned_bodies; await secs(20.0); check(Game.director.spawned_bodies == n, "the gates stay shut"); check(c.speed() < DB.tiers[0].speed, "a slow truck (%.1f m/s)" % c.speed())
