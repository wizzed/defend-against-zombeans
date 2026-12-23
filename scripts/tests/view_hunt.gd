extends PlayKit
## Pictures of the starter crate with its ring, a wider one, and a player far out with the horde on them.
##   tools/gd.sh <box> res://scripts/tests/view_hunt.tscn --resolution 1600x900 -- --test --map=canyon --out=C:/.../shots/hunt
func shot(n: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n])
func play() -> void:
	await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_INHERIT
	var c := b.of_kind("ammo")[0]; p.teleport(ground(c.position.x - 5.0, c.position.z + 13.0)); await secs(1.2); p.bot_look(-0.35, -0.22); await secs(0.4); await shot("crate1")
	b.ev_upgraded(c.uid, 3, 1); p.teleport(ground(c.position.x - 14.0, c.position.z + 8.0)); await secs(1.5); p.bot_look(-0.75, -0.2); await secs(0.4); await shot("crate3")
	h.clear(); wake(); Game.director.process_mode = PROCESS_MODE_INHERIT; p.max_hp = 1e6; p.hp = 1e6; Game.siren.ev_level(3); cmd(&"siren", &"cmd_set_volume", [240]); Game.director.heard = 240.0; Game.director.known = 240.0
	p.teleport(ground(4, -112) if Terrain.canyon() else ground(4, -100)); for k in 12: await secs(1.0); p.hp = 1e6; print("HUNT alive ", h.alive_count, " fronts ", Game.director.fronts.size(), " now ", Game.director._now, " phase ", GameState.phase, " relaxed ", h.relaxed)
	p.bot_look(0.0, -0.1); await secs(0.3); await shot("out")
