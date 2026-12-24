extends PlayKit
## Damage numbers near and far, on the horde and on a boss: hide, then weak spot. Also a relay about to be placed.
## tools/gd.sh <box> --resolution 1920x1080 res://scripts/tests/view_numbers.tscn -- --test --out=C:/.../n [--map=ring]
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n])
func play() -> void:
	await fresh(1_000_000, 4); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; wake(); p.max_hp = 1e7; p.hp = 1e7
	p.teleport(ground(0, -34)); p.weapons.give("carbine")
	for far: float in [7.0, 28.0]:
		h.clear(); var at := ground(0, -34 - far); var i := still(0, at.x, at.z, 1e5); await secs(0.3); face(h.pos_of(i) + Vector3.UP * 0.9); await secs(0.4)
		p.weapons._begin(DB.weapon("carbine")); p.weapons._hit(i, 48.0, false, "", h.pos_of(i) + Vector3.UP * 0.9); p.weapons._flush(0.0, {}); await secs(0.25); await snap("near" if far < 10 else "far")
	h.clear(); Game.bosses.spawn_miniboss("hulk", ground(0, -58)); await secs(0.5); var y: BigEnemy = Game.bosses.active[0]; y.set_physics_process(false); y.struck = true; await secs(1.0); face(y.global_position + Vector3.UP * 4.0); await secs(0.5)
	for part: String in ["", "Eyes"]:
		p.weapons._begin(DB.weapon("carbine")); p.weapons._hit(y.horde_id, 48.0, false, part, y.global_position + Vector3(0 if part == "" else 1.5, 3 if part == "" else 6, 2)); p.weapons._flush(0.0, {}); await secs(0.25); await snap("boss_" + ("hide" if part == "" else "eyes"))
	if Game.flag("power"):
		# An outpost with its guns, before and after its relay falls.
		Game.bosses.active[0].queue_free(); h.clear(); var r := b.place_free("relay", ground(0, -58)); for q: Array in [["gatling", -8, -54], ["tesla", 8, -54], ["barracks", 9, -64], ["watchtower", -10, -64], ["scavenger_hub", 0, -48]]: b.place_free(q[0], ground(q[1], q[2]))
		p.teleport(ground(4, -30)); await secs(1.5); face(ground(0, -58) + Vector3.UP * 3.0); await secs(1.0); await snap("lit"); b.damage(r.uid, 1e7); await secs(2.2); face(ground(0, -58) + Vector3.UP * 3.0); await secs(0.2); await snap("dark"); b.clock += 5.0; await secs(6.0); await snap("reminder")
		p.set_build_mode(true); Game.hud.build_bar.select_id("gatling"); await secs(1.0); await snap("order"); Game.hud.build_bar.select_id("relay"); face(ground(3, -50)); await secs(1.0); await snap("card"); return
	# The relay about to be placed, just outside the line.
	Game.bosses.active[0].queue_free(); Game.hud.close_all(); p.teleport(ground(3, -22)); await secs(0.4); face(ground(5, -37)); p.set_build_mode(true); Game.hud.build_bar.select_id("relay"); await secs(1.2); await snap("relay")
