extends PlayKit
## Pictures of the road: the chapter being announced, the card with a job, with a price, and ready for the boss. --out=<path>
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); print("SHOT ", n)
func play() -> void:
	await fresh(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7; Game.hud.guide.off = true
	var j := Game.journey; Economy.bank.usd = 640; j._told = -1; await secs(4.5); await shot("start"); await secs(4.0); await shot("guns")
	s.unlocked = 2; s.level = 2; GameState.kills = 3120
	for k in 8: var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
	await secs(1.2); await shot("done"); await secs(5.0); await shot("ready"); GameState.pass_gate(); await secs(2.0); await shot("next"); await secs(5.0); await shot("land")
