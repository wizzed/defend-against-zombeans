extends "res://scripts/tests/view_enemies.gd"
## The Tunnel Digger and the Bomb Jester at work.
##   tools/gd.sh <box> res://scripts/tests/view_new_bosses.tscn --resolution 1600x900 -- --test --out=C:/.../new [--map=ring] [--only=burrower]
func _until(what: Callable, t := 40.0) -> void:
	for k in int(t * 60.0):
		if what.call(): return
		await get_tree().physics_frame
func _look(id: String, x: BigEnemy, d := 17.0, up := 6.0) -> void: var at := x.global_position; await _snap(id, _side(x, d, up) if not x.buried else at + x.inward() * d + Vector3(d * 0.5, up, 0), at + Vector3.UP * (2.6 if x.buried else x.height * 0.5), 60.0)
func _ready() -> void:
	GameState.reset(int(Game.arg("seed", "4"))); add_child(GameWorld.new()); await get_tree().physics_frame
	_cam = Camera3D.new(); _cam.far = 1200; add_child(_cam); Game.hud.guide.skip(); Game.hud.hide(); Game.build.town_hall.hp = 1e8; var p := Game.player; p.max_hp = 1e8; p.hp = 1e8; p.virtual_input = true
	Game.siren.cmd_set_volume(30); await _wait(0.5); Game.director.process_mode = PROCESS_MODE_DISABLED; for k in 8: Game.build.place_free("steel_wall", Game.build.snap(Vector3(-28 + k * 8.0, 0, -36), "steel_wall", 0), 0, 3)
	for k in 3: Game.build.place_free("watchtower", Game.build.snap(Vector3(-12 + k * 12.0, 0, -26), "watchtower", 0), 0, 1)
	p.teleport(Vector3(0, Game.terrain.height_at(0, -32) + 0.2, -32))
	if _want("burrower"):
		Game.bosses.spawn_miniboss("burrower", Vector3(0, 0, -62)); var x := _boss(); x.max_hp = 1e9; x.hp = 1e9; await _until(func() -> bool: return x.act != &"enter"); await _look("burrower_stand", x)
		await _snap("burrower_front", x.global_position + x.forward() * 11.0 + Vector3.UP * 3.5, x.global_position + Vector3.UP * 3.0, 55.0)
		await _until(func() -> bool: return x.act == &"dive" and x.act_t > 0.75); await _look("burrower_dive0", x); await _until(func() -> bool: return x.act_t > 1.25); await _look("burrower_dive1", x)
		await _until(func() -> bool: return x.act == &"dig" and x.act_t > 1.0); await _look("burrower_mound", x, 13.0, 5.0)
		await _until(func() -> bool: return x.act == &"emerge" and x.act_t > 0.9); await _look("burrower_warn", x, 15.0, 9.0); await _until(func() -> bool: return x.act_t > 1.75); await _look("burrower_up", x, 15.0, 6.0)
		await _until(func() -> bool: return x.act == &"dazed" and x.act_t > 1.0); await _look("burrower_open", x, 13.0, 4.5); await _until(func() -> bool: return x.act == &"swat" and x.act_t > 1.2); await _look("burrower_swat", x, 15.0, 6.0)
		x.intro_roar(); await _wait(1.6); await _look("burrower_roar", x, 13.0, 3.0); Game.bosses.host_event(&"ev_die", [x.uid]); await _wait(7.0)
	if _want("poker"):
		Game.hud.show(); Game.bosses.spawn_miniboss("poker", Vector3(0, 0, -62)); var x := _boss() as PokerBean; x.max_hp = 1e6; x.hp = 7e5; await _until(func() -> bool: return x.act != &"enter"); x._trick_t = 0.0
		await _until(func() -> bool: return PokerBean.trick()); await _wait(1.2); var from := x.global_position + Vector3(4, 7, 30); await _snap("poker_which", from, x.global_position + Vector3.UP * 4.0, 65.0)
		for y: BigEnemy in Game.bosses.active.duplicate(): y.take_damage(1000.0, "Body", 0, HordeManager.Src.PLAYER, 1)
		await _wait(0.25); await _snap("poker_numbers", from, x.global_position + Vector3.UP * 4.0, 65.0); x._show(true); await _wait(0.8); await _snap("poker_called", from, x.global_position + Vector3.UP * 4.0, 65.0)
		x._crew(12); await _wait(1.5); await _snap("poker_crew", x.global_position + x.forward() * 16.0 + Vector3(3, 4, 0), x.global_position + Vector3.UP * 2.0, 60.0); Game.bosses.host_event(&"ev_die", [x.uid]); await _wait(4.0); Game.hud.hide()
	if _want("juggler"):
		Game.bosses.spawn_miniboss("juggler", Vector3(0, 0, -62)); var x := _boss() as BombJuggler; x.max_hp = 1e9; x.hp = 1e9; await _until(func() -> bool: return x.act != &"enter"); await _look("juggler_stand", x)
		await _snap("juggler_front", x.global_position + x.forward() * 13.0 + Vector3.UP * 4.5, x.global_position + Vector3.UP * 5.0, 55.0)
		await _until(func() -> bool: return x.act == &"juggle" and x.act_t > 1.0); await _look("juggler_juggle", x, 17.0, 5.0); await _until(func() -> bool: return x.act_t > 2.3); await _look("juggler_throw", x, 24.0, 10.0)
		var q: Vector3 = x._bombs[0].b; await _until(func() -> bool: return x._bombs[0].t > 2.0 or not x._bombs[0].on); await _snap("juggler_land", q + x.forward() * 13.0 + Vector3(5, 8, 0), q, 65.0); await _wait(0.45); await _snap("juggler_boom", q + x.forward() * 13.0 + Vector3(5, 8, 0), q, 65.0)
		await _until(func() -> bool: return x.act == &"juggle" and x.act_t > 1.0); x.take_damage(5.0, "Bomb1", 0, HordeManager.Src.PLAYER, 1); await _wait(0.15); await _look("juggler_backfire", x); await _wait(1.2); await _look("juggler_open", x)
		await _wait(3.0); x.intro_roar(); await _wait(1.6); await _look("juggler_roar", x, 15.0, 4.0); Game.bosses.host_event(&"ev_die", [x.uid]); await _wait(2.0); await _look("juggler_die", x)
	get_tree().quit()
