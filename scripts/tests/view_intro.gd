extends PlayKit
## Pictures of the arrival scene: --kind=hulk --out=<path without number>
func play() -> void:
	await fresh(); rich(); p.max_hp = 1e8; p.hp = 1e8; Game.hud.guide.off = true; cmd(&"siren", &"cmd_set_volume", [100]); await secs(12.0); var kind := Game.arg("kind", "hulk"); BossIntro._last = -BossIntro.GROUP_MS
	if kind == "colossus": GameState.kills = GameState.goal - 1; GameState._next_ms = 99; GameState.add_kills(1); await until(func() -> bool: return Game.bosses.colossus != null, 30.0)
	else: Game.bosses.spawn_miniboss(kind)
	for k in 6:
		await until(func() -> bool: return BossIntro.now == null or BossIntro.now._t > [0.5, 1.3, 2.0, 2.8, 4.2, 9.0][k], 14.0); await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [Game.arg("out"), k])
