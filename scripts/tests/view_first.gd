extends PlayKit
## Pictures of a new player's first minutes, from the title through every first step, in the real game.
##   tools/gd.sh fm res://scripts/tests/view_first.tscn --resolution 1920x1080 -- --test --steps --out=C:/.../shots/first/a [--map=ring] [--only=start,steps] [--pad] [--home=C:/.../second.png]
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [Game.arg("out"), name, "_pad" if Game.flag("pad") else ""]); print("SHOT ", name)

func play() -> void:
	if Game.arg("map") != "": GameState.map = StringName(Game.arg("map"))
	if want("start"):
		Records._data().runs = {}; Records.set_flag(Guide.FLAG, false)
		await secs(1.5); main.menu.go("solo"); await secs(0.5); press(main.menu, "Crank the Siren"); await secs(1.0); grab(); await snap("0_first_second")
		await secs(1.5); await snap("0_third_second")
		if Game.flag("pad"): Pad.use(true)
		await steps_()
	if want("outside"): await _outside()

## Every step as it looks while it is being done, by the inputs a player has.
func steps_() -> void:
	var g := Game.hud.guide; await secs(1.0); await snap("1_siren")
	p.bot_press("siren_console"); await secs(1.2); await snap("1_siren_desk")
	Game.hud.screen._dial_to(10); await secs(0.6); await snap("1_siren_done"); await secs(1.2); await snap("2_close_desk"); Game.hud.close_all(); await secs(2.0); await snap("2_shoot_wait")
	await until(func() -> bool: return h.nearest_dist() < 22.0 if h.has_method("nearest_dist") else GameState.run_time > 40.0, 60.0); await hunt(60.0, 4); await secs(0.2); await snap("2_shoot")
	await hunt(90.0, 11); await secs(1.6); note("gold %d, step %s" % [Economy.bank.usd, g.id()]); if not Terrain.canyon(): p.teleport(ground(0, -13.5))
	p.bot_look(0.0, -0.15); await secs(0.6); await snap("3_turret")
	p.bot_press("build_mode"); await secs(1.0); face(g._spot); await secs(0.8); await snap("3_turret_place"); p.bot_press("fire"); await secs(0.6); await snap("3_turret_done"); await secs(1.2); await snap("4_stop_building"); p.set_build_mode(false)
	await secs(1.0); note("gold %d" % Economy.bank.usd); await snap("4_gun_or_gold")
	for k in 40: if Economy.bank.usd < 180: await hunt(3.0)
	note("gold for the gun after %.0f s" % GameState.run_time); await secs(0.6); await snap("4_gun")
	var arm: Building = b.of_kind("armory")[0]; await walk(arm.global_position, 5.0); face(arm.center()); await secs(0.8); await snap("4_gun_door"); p.bot_press("interact"); await secs(1.2); await snap("4_gun_desk")
	p.weapons.buy("revolvers"); await secs(1.8); Game.hud.close_all(); await secs(0.8); await snap("5_louder"); p.bot_press("siren_console"); await secs(1.0); await snap("5_louder_desk"); Game.hud.screen._dial_to(30); await secs(1.8); Game.hud.close_all(); await secs(1.0); await snap("6_bye")
	await secs(7.0); await snap("7_after"); note("done after %.0f s, off %s" % [GameState.run_time, g.off])

## The danger climbs outside, by how far, and calms down at home.
func _outside() -> void:
	await fresh(); Game.hud.show_.settle(true); cmd(&"siren", &"cmd_set_volume", [30]); p.max_hp = 1e7; p.hp = 1e7; await secs(3.0)
	for q: Array in [["edge", 8.0, 8.0], ["far", 0.8, 5.0]]:
		var at := ground(4, b.front() - q[1]) if Terrain.canyon() and q[1] > 1.0 else ground(4, -130) if Terrain.canyon() else ground(0, -(30.0 + (q[1] if q[1] > 1.0 else 85.0)))
		p.teleport(at + Vector3.UP * 0.5); p.bot_look(0, 0); await secs(q[2]); await snap("out_" + q[0])
	p.teleport(ground(0, -10)); await secs(3.0); await snap("out_calm")
