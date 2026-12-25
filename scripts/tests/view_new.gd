extends PlayKit
## Pictures of the land's edge, the building view, the outside Siren, tower numbers, the pause pages, the card swap and boss time.
##   tools/gd.sh <box> res://scripts/tests/view_new.tscn --resolution 1920x1080 -- --test --map=canyon --out=C:/.../shots/new
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [Game.arg("out"), GameState.map, n]); print("SHOT ", n)
func play() -> void:
	await fresh(); rich(); s.level = 3; s.unlocked = 3; Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e6; p.hp = 1e6; var cn := Terrain.canyon()
	var edge := ground(4, -22) if cn else ground(0, -20)
	p.teleport(edge); p.bot_look(0.35, -0.08); await secs(1.2); await shot("fence")
	p.virtual_input = false; p.set_build_mode(true); await secs(1.2); await shot("menu"); p.select_building("watchtower"); Game.player.picked(); p.set_cursor(p.camera.unproject_position(ground(-6, edge.z - 20.0))); await secs(1.0); await shot("beyond"); p.set_build_mode(false); p.virtual_input = true
	p.teleport(ground(0, -60)); p.bot_look(0.0, -0.05); await secs(3.0); await shot("outside")
	p.teleport(ground(0, -8)); p.bot_look(0.0, -0.05); wake()
	for k in 5: b.place_free(["watchtower", "gatling", "tesla", "mortar", "gatling"][k], ground(-12 + k * 6, -14), 0, 3)
	for k in 40: var z := h.spawn(k % 4, -14.0 + (k % 14) * 2.0, -30.0 - k / 14 * 2.0); h.hp[z] = 4000.0
	await secs(1.6); await shot("towers"); h.clear(); wake(false)
	Game.boons.ev_offer(1, Boons.by_id.keys().slice(0, 3), false); await secs(1.2); p.bot_hold("boon_peek", true); await shot("offer")
	Game.boons.rerolled = true; Game.boons.ev_offer(1, Boons.by_id.keys().slice(3, 6), true)
	for k in 5: await secs(0.11); await shot("swap%d" % k)
	await secs(1.0); Game.boons.offer.clear(); Game.boons.taken.assign(Boons.by_id.keys().slice(0, 11)); Game.boons._sum()
	Game.hud.open_pause(); await secs(1.0); await shot("pause_list"); var m := Game.hud.screen as PauseMenu; m._turn("cards"); await secs(0.6); await shot("pause_cards"); m._turn("keys"); await secs(0.6); await shot("pause_keys"); Game.hud.close_all(); await secs(0.4)
	GameState.kills = GameState.cap(); await secs(1.4); await shot("bosstime"); await secs(5.0); await shot("bosswait"); Game.hud.open_siren(); await secs(1.0); await shot("bosssiren")
	get_tree().quit()
