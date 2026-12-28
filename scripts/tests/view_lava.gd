extends PlayKit
## The land when the Siren bursts for The Colossus: before, on the way, after, with him and his circles on it.
##   tools/gd.sh <box> res://scripts/tests/view_lava.tscn --resolution 1280x720 -- --test --map=canyon --out=C:/.../x
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), name])
func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	if Game.arg("detail", "") != "": Settings.values["detail"] = int(Game.arg("detail"))
	await fresh(); rich(); Game.hud.guide.skip(); p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e9
	var cam := Camera3D.new(); add_child(cam); cam.fov = 62.0; cam.far = 900.0; cam.position = Vector3(-26, 46, 14); cam.look_at(Vector3(4, 0, -88))
	b.place_free("watchtower", ground(8, -24)); p.teleport(ground(0, -40)); p.bot_look(0.0, 0.06); await secs(1.0)
	cam.make_current(); await snap("0before"); Game.bosses.start_finale(); var t0 := Time.get_ticks_usec()
	await secs(2.2); await snap("1sink"); await secs(3.0); await snap("2lava")
	p.camera.make_current(); await secs(1.2); await snap("3start")
	var x := Game.bosses.colossus
	if x == null: print("NO COLOSSUS"); return
	x.global_position = ground(0, -78); x.hold(0.0); await secs(0.6); x.do_act(&"slam", p.global_position); await secs(0.9); await snap("4slam")
	x.do_act(&"crush", p.global_position, 5.0); await secs(3.4); await snap("5rain")
	x.act = &"walk"; x.hold(0.0); p.teleport(ground(30, -90)); x.global_position = ground(0, -78); x.rotation.y = PI; h.clear(); x._saw.clear(); await secs(2.4)
	p.weapons.big_number(x.horde_id, 1.0, false); await secs(0.4); await snap("6outside")
	var top := 0.0; for z in range(35, 150): top = maxf(top, Game.terrain.height_at(21.0, -z))
	print("LAVA %d cells, %d props, %d rocks, highest at x 21: %.1f, he came at %.0f" % [Game.terrain.lava._cells.size(), Game.terrain.lava._props.size(), Game.terrain.lava._rocks.size(), top, x.hall_distance()])
