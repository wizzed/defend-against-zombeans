extends PlayKit
## Pictures of the elites, one kind after the other, among ordinary ones, and of their clock.
##   tools/gd.sh <box> --resolution 1600x900 res://scripts/tests/view_elites.tscn -- --test --elites --map=canyon --out=C:/.../u
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); print("SHOT ", n)
func play() -> void:
	await fresh(); var e := Game.elites; e.off = false; Game.director.process_mode = PROCESS_MODE_DISABLED; cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); h.clear()
	var from := ground(0, -44) if Terrain.canyon() else ground(0, -62); p.teleport(from); p.bot_look(0.0, 0.0); await secs(2.0)
	for k in range(1, 6):
		h.clear(); await secs(0.5); e.n = k + 1; var q := Elites.squad(k)
		for i in 5: var id := h.spawn(int(q.tier), from.x + (i - 2) * 3.4, from.z - 11.0 - absf(i - 2) * 1.5, 0, HordeManager.ELITE); h.rise[id] = 0.0; h.stun_t[id] = 99.0; h.fsin[id] = 0.0; h.fcos[id] = 1.0; h.hp[id] *= 1.0 - i * 0.2
		for i in 9: var id := h.spawn(int(q.tier), from.x + (i - 4) * 2.2, from.z - 20.0, 0, 0); h.rise[id] = 0.0; h.stun_t[id] = 99.0
		e.t = [150.0, 90.0, 40.0, 12.0, 100.0][k - 1]; e._said = true; p.hp = p.max_hp
		await secs(0.8); p.bot_look(0.0, 0.04); await secs(0.4); await shot(str(q.id))
	h.clear(); e.t = 15.0; e._said = false; await secs(1.2); await shot("warn")
	Game.bosses.spawn_miniboss("hulk"); await secs(6.0); await shot("held")
