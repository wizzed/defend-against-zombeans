extends PlayKit
## Pictures of build mode, driven through the real keys.
##   tools/gd.sh shots res://scripts/tests/view_build_feel.tscn --resolution 1280x720 -- --test --out=C:/.../shots/feel [--map=ring]
var n := 0
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	n += 1; get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [Game.arg("out"), n, name])
	print("[view] %s: walls %d, $%d, lost %d" % [name, b.of_kind("wall").size() + b.of_kind("gate").size(), Economy.bank.usd, b.plan.lost.size()])

func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	var z := -29.0 if Terrain.canyon() else -19.0
	await fresh(); Economy.bank = {"usd": 1500, "scr": 90, "cor": 40, "hrt": 0}
	p.teleport(ground(0, z + 9)); p.select_building("wood_wall"); p.bot_look(0.9, -0.12); await secs(0.6); await snap("ghost")
	# Over the top: the whole front in one pull.
	p.bot_press("build_cam"); await secs(0.8); p._over_pos = ground(0, z + 5); await secs(0.2)
	p.set_cursor(p.camera.unproject_position(ground(-14, z))); await steps(2); p.bot_hold("fire", true); await steps(3)
	p.set_cursor(p.camera.unproject_position(ground(15, z))); await secs(0.4); await snap("drag"); p.bot_hold("fire", false); await secs(0.25); await snap("rolling"); await secs(1.0); await snap("built")
	p.bot_press("build_undo"); await secs(0.6); await snap("undone")
	p.set_cursor(p.camera.unproject_position(ground(-14, z))); await steps(2); p.bot_hold("fire", true); await steps(3); p.set_cursor(p.camera.unproject_position(ground(15, z))); await steps(4); p.bot_hold("fire", false); await secs(0.6)
	p.select_building("gate"); p.set_cursor(p.camera.unproject_position(ground(0.5, z + 0.5))); await secs(0.3); await snap("gate_ghost"); p.bot_press("fire"); await secs(1.0); p._set_overhead(false)
	var hit := b.of_kind("wall").duplicate()
	for k in 3: b.damage(hit[k + 2].uid, 1e5)
	b.damage(hit[6].uid, 100.0); p.teleport(ground(-6, -14)); p.bot_look(0.1, -0.1); await secs(5.0); p.select_building("watchtower"); p.bot_look(0.0, -0.35); await secs(0.6); await snap("breach")
	p.bot_press("build_fix"); await secs(0.35); await snap("fixing"); await secs(1.2)
	Economy.bank.usd = 3000; p.bot_look(0.0, -0.06); await secs(0.4); p.bot_hold("build_upgrade", true); await secs(0.8); p.bot_hold("build_upgrade", false); await snap("upgraded"); await secs(1.0)
	b.place_free("relay", ground(12, -36)); await secs(0.6); p.teleport(ground(-6, -20)); await secs(0.4); await snap("new_front"); p.bot_press("build_move"); await secs(0.7); await snap("moved"); await secs(1.0); print("[view] line now at ", b.of_kind("wall")[0].position.z, " front ", b.front())
	p.bot_look(0.0, -0.1); p.select_building("gatling"); await secs(0.6); await snap("cover"); p.bot_press("build_cam"); await secs(0.9); await snap("cover_top"); print("[view] orders ", p.orders.keys(), " move ", p.orders.move)
