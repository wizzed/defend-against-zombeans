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
	if want("map"): await _map()
	if want("keys"): await _keys()

## Every step as it looks while it is being done, by the inputs a player has.
func steps_() -> void:
	var g := Game.hud.guide; var gold := false; await secs(1.0); await snap("1_siren")
	p.bot_press("siren_console"); await secs(1.2); await snap("1_siren_desk")
	Game.hud.screen._dial_to(10); await secs(0.6); await snap("1_siren_set"); Game.hud.screen._set_it(); await secs(0.6); await snap("1_siren_done"); await secs(1.2); await snap("2_close_desk"); Game.hud.close_all(); await secs(2.0); await snap("2_shoot_wait")
	await until(func() -> bool: return h.nearest_dist() < 22.0 if h.has_method("nearest_dist") else GameState.run_time > 40.0, 60.0); await hunt(60.0, 4); await secs(0.2); await snap("2_shoot")
	await hunt(90.0, 11); await secs(1.6); note("gold %d, step %s" % [Economy.bank.usd, g.id()]); if not Terrain.canyon(): p.teleport(ground(0, -13.5))
	p.bot_look(0.0, -0.15); await secs(0.6); await snap("3_turret")
	p.bot_press("build_mode"); await secs(1.0); face(g._spot); await secs(0.8); await snap("3_turret_place"); p.bot_press("fire"); await secs(0.6); await snap("3_turret_done"); await secs(1.2); await snap("4_stop_building"); p.set_build_mode(false)
	await secs(1.0); note("gold %d" % Economy.bank.usd); await snap("4_gun_or_gold")
	for k in 60:
		if Economy.bank.usd >= 180: break
		if g.now().get("t", "") == "Pick up the gold": if not gold: gold = true; face(g.now().at); await secs(0.5); await snap("4_gold")
		if g.now().get("t", "") == "Pick up the gold": await walk(g.now().at, 1.5, 4.0); await secs(0.4)
		else: await hunt(2.0)
	note("gold for the gun after %.0f s" % GameState.run_time); await secs(0.6); await snap("4_gun")
	var arm: Building = b.of_kind("armory")[0]; await walk(arm.global_position, 5.0); face(arm.center()); await secs(0.8); await snap("4_gun_door"); p.bot_press("interact"); await secs(1.2); await snap("4_gun_desk")
	p.weapons.buy("revolvers"); await secs(1.8); Game.hud.close_all(); await secs(0.8); await snap("5_louder"); p.bot_press("siren_console"); await secs(1.0); await snap("5_louder_desk"); Game.hud.screen._dial_to(30); Game.hud.screen._set_it(); await secs(1.8); Game.hud.close_all(); await secs(1.0); await snap("6_bye")
	await secs(7.0); await snap("7_after"); note("done after %.0f s, off %s" % [GameState.run_time, g.off])

## The danger climbs outside, by how far, and calms down at home.
func _outside() -> void:
	await fresh(); Game.hud.show_.settle(true); cmd(&"siren", &"cmd_set_volume", [30]); p.max_hp = 1e7; p.hp = 1e7; await secs(3.0)
	for q: Array in [["edge", 8.0, 8.0], ["far", 0.8, 5.0]]:
		var at := ground(4, b.front() - q[1]) if Terrain.canyon() and q[1] > 1.0 else ground(4, -130) if Terrain.canyon() else ground(0, -(30.0 + (q[1] if q[1] > 1.0 else 85.0)))
		p.teleport(at + Vector3.UP * 0.5); p.bot_look(0, 0); await secs(q[2]); await snap("out_" + q[0])
	p.teleport(ground(0, -10)); await secs(3.0); await snap("out_calm")

## The one map with trouble on it, small and large, and for the colour-blind.
func _map() -> void:
	for q: Array in [[0.7, false], [1.0, true], [1.3, false]]:
		await fresh(); rich(); wake(); Game.hud.show_.settle(true); Settings.values["hud_scale"] = q[0]; Settings.values["colorblind"] = q[1]; p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(2, -8)); p.bot_look(0.3, 0.0)
		for x: Array in ([[-34, 40, 90], [0, 34, 25], [34, 45, 8]] if Terrain.canyon() else [[0, -60, 90], [58, 0, 25], [-62, 0, 8]]):
			for k in int(x[2]): still(k % 3, x[0] + k % 10 * 1.3 - 6.0, (b.front() - x[1] if Terrain.canyon() else float(x[1])) + k / 10 * 1.3)
		await secs(1.0); var f := Game.hud.front; f.sides[0] = HudFront.BREAK; f._keep[0] = 99.0; f._core[0] = 99.0; f.sides[1] = HudFront.PUSHED; f._keep[1] = 99.0; await secs(0.8); await snap("map_%d%s" % [q[0] * 100, "_cb" if q[1] else ""])
	Settings.values["hud_scale"] = 1.0; Settings.values["colorblind"] = false

## Where the keys stand: building, a gun that runs dry, and the list on the pause screen.
func _keys() -> void:
	for pad: bool in [false, true]:
		await fresh(); rich(); Game.hud.show_.settle(true); Pad.use(pad); var t := "_p" if pad else ""; p.teleport(ground(0, -8)); p.bot_look(0, -0.1)
		p.select_building("gatling"); await secs(1.0); await snap("k_build" + t); p.select_building("wood_wall"); await secs(0.8); await snap("k_wall" + t); p.set_build_mode(false)
		p.weapons.give("smg_scrap" if DB.weapons.has("smg_scrap") else "pump"); p.weapons.ammo[p.weapons.current_data().id] = 1; await secs(1.2); await snap("k_low" + t)
		Game.hud.guide.off = false; Game.hud.open_pause(); await get_tree().create_timer(1.0, true).timeout; await snap("k_pause" + t); Game.hud.close_all(); Game.hud.guide.off = true; await secs(0.3)
	Pad.use(false)
