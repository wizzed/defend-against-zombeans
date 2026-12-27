extends PlayKit
## The ammo counter out in the field: full, low, empty.   ... view_ammo.tscn -- --test --out=C:/.../shots/ammo/f
func play() -> void:
	RunFlow.start(5, 1_000_000, &"canyon"); await steps(4); grab(); Game.hud.guide.off = true
	var ws := p.weapons; ws.give("rocketpod"); ws.give("carbine"); p.teleport(Vector3(0, Game.terrain.height_at(0, -60) + 0.3, -60)); await secs(1.5)
	for k in 4:
		if k == 1: ws.ammo.carbine = 41
		if k == 2: ws.ammo.carbine = 1; p.bot_fire(true)
		if k == 3: p.bot_fire(false); ws.equip(3, "rocketpod"); await secs(0.6); p.bot_press("fire"); await secs(0.1); p.bot_press("fire")
		await secs(0.7); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s%d.png" % [Game.arg("out", ""), k])
