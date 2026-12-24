extends PlayKit
## Pictures of a mini-boss driving the horde on: what the screen says, on the bell's first and last gate.
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out", "user://rage"), n])
func play() -> void:
	await fresh(1_000_000, 4); rich(); Game.hud.guide.off = true; p.max_hp = 1e7; p.hp = 1e7; s.level = 4; s.unlocked = 4; cmd(&"siren", &"cmd_set_volume", [200]); await secs(14.0)
	p.teleport(ground(2, b.front() + 6.0) if Terrain.canyon() else ground(0, 34)); face(Vector3(0, 4, -120) if Terrain.canyon() else Vector3(0, 4, 120)); GameState._next_ms = 3
	Game.hud.messages._queue.clear(); Game.hud.messages._banner = {}; Game.bosses.spawn_miniboss("dreadnought"); await until(func() -> bool: return String(Game.hud.messages._banner.get("head", "")).begins_with("THE HORDE"), 14.0); await secs(0.9); await snap("cry"); await secs(5.0); await snap("later")
