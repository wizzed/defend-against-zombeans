extends PlayKit
## The row under the kill counter: the pace and the estimate never touch, however big the numbers. With --out= it takes pictures too.
func play() -> void:
	await fresh(5_000_000); Game.hud.guide.skip();
	var c: HudCounter = Game.hud.root.find_children("*", "HudCounter", true, false)[0]; Game.hud.auto.set_process(false); c.set_process(false); Game.hud.show_.settle(true)
	for goal: int in [5_000_000, 1_000_000, 100_000]:
		GameState.goal = goal; c._skip = 0; c._layout(); var word: String = GameState.goal_words()
		for pace: float in [0.0, 7.5, 88.0, 640.0, 5972.0, 28888.0]:
			for eta: String in ["", "%s in 58 min, 52 min if you shoot" % word, "%s in about 48 min" % word]:
				Game.hud.auto.eta = eta; c._kps = pace; c.shown = goal * 0.18; c.queue_redraw(); await get_tree().process_frame; await get_tree().process_frame
				check(c.gap >= 10.0 and c.gap < 1000.0, "%d at %s a second, '%s': %.0f apart" % [goal, pace, eta, c.gap])
				if Game.arg("out") != "" and eta.contains("shoot"):
					await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().get_region(Rect2i(0, 0, 640, 200)).save_png("%s_%d_%d.png" % [Game.arg("out"), goal, int(pace)])
