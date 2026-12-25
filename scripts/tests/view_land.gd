extends PlayKit
## Pictures of the horde climbing out of its land, crowding a player, pounding the hall; the card of the downed; the gear shelf.
##   tools/gd.sh <box> --resolution 1600x900 res://scripts/tests/view_land.tscn -- --test --map=canyon --out=<dir>
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [Game.arg("out"), GameState.map, n]); print("SHOT ", n)
func play() -> void:
	await fresh(); rich(); s.level = 5; s.unlocked = 5
	p.max_hp = 1e9; p.hp = 1e9; p.teleport(ground(0, -24) if Terrain.canyon() else ground(0, -36)); p.bot_look(0.0, -0.02); await secs(1.0)
	for x: Array in [["siren_cap", 0]]: s.cmd_set_volume(400)
	Game.director.heard = 400.0; h.relaxed = false
	for k in 5: await secs(1.6); p.hp = 1e9; await shot("rise%d" % k)
	Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.teleport(ground(0, 30)); p.bot_look(PI, -0.25); await secs(0.5)
	for k in 60: var a := k * 2.4; h.spawn(0 if k % 6 else 3, sin(a) * 9.0, 30.0 + cos(a) * 9.0)
	await secs(4.0); p.hp = 1e9; await shot("crowd")
	h.clear(); p.away = true; p.teleport(ground(9, 15)); face(hall().center() + Vector3.UP); await secs(0.5); for k in 90: h.spawn(0 if k % 8 else 3, sin(k * 2.4) * 9.0, cos(k * 2.4) * 9.0)
	hall().hp = hall().max_hp() * 0.62
	await until(func() -> bool: return hall().ratio() < 0.56, 12.0)
	for k in 400: await steps(1); if hall().shake > 0.2: break
	await shot("hall"); await until(func() -> bool: return hall().ratio() < 0.24, 25.0)
	for k in 400: await steps(1); if hall().shake > 0.2: break
	await steps(3); await shot("hall_low"); h.clear(); p.away = false; hall().hp = hall().max_hp(); p.max_hp = 100; p.hp = 100; await secs(1.0); p._go_down(); await secs(1.0); p.bot_press("fire"); await steps(2); await shot("down")
