extends Node
## First-person contact sheet.
##   tools/gd.sh fps res://scripts/tests/view_player.tscn --resolution 1280x720 -- --test --out=C:/.../shots/fp --list=pistol,pump:reload0.4,sniper:ads
## Poses: idle fire ads reload<0..1> sprint relax build<id> toss swing over. One sheet per 6 tiles, or --full for single frames.
var p: PlayerController
var tiles: Array[Image] = []
var page := 0

func _ready() -> void:
	GameState.reset(5)
	var w := GameWorld.new(); add_child(w)
	p = Game.player; p.virtual_input = true
	for k in 20: await get_tree().process_frame
	p.teleport(Vector3(4, Game.terrain.height_at(4, 24) + 0.1, 24)); p.bot_look(PI - 0.15, -0.05)
	if Game.flag("lights"):
		for l: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
			print("LIGHT ", l.get_path(), " e=", l.light_energy, " vis=", l.is_visible_in_tree(), " at=", l.global_position, " dir=", -l.global_basis.z, " ", l.light_color, " shadow=", l.shadow_enabled)
			if l is OmniLight3D: l.visible = false
	if Game.flag("dbg"): get_viewport().debug_draw = int(Game.arg("dbg")) as Viewport.DebugDraw
	if Game.flag("nohud"): Game.hud.visible = false
	if Game.flag("nossao"): get_viewport().find_world_3d().environment.ssao_enabled = false
	Economy.bank = {"usd": 999999, "scr": 9999, "cor": 9999, "hrt": 999}
	for id in DB.weapons: if not id in p.weapons.owned: p.weapons.give(id)
	for id in DB.gadgets: p.weapons.give_gadget(id)
	for item in Game.arg("list", "pistol").split(",", false):
		var bits := item.split(":"); await _pose(bits[0], bits[1] if bits.size() > 1 else "idle")
	_page()
	get_tree().quit()

func _hold(calm: bool) -> void:
	p.hp = p.max_hp; Game.horde.relaxed = calm; Game.siren.relaxed = calm

func _wait(t: float, calm := false) -> void:
	var e := 0.0
	while e < t:
		_hold(calm); await get_tree().process_frame; e += get_process_delta_time()

func _pose(id: String, pose: String) -> void:
	p.set_build_mode(false); p._set_overhead(false)
	for a in ["fire", "alt_fire", "sprint"]: p.bot_hold(a, false)
	p.bot_move(Vector2.ZERO)
	Game.horde.clear()
	for k in 60: Game.horde.spawn([0, 0, 0, 1, 2, 3][randi() % 6], randf_range(-14, 14), randf_range(36, 60))
	if DB.gadgets.has(id): p.weapons._cds.clear(); p.weapons.equip(4, id)
	else: p.weapons.refill_all(); p.weapons.equip(DB.weapon(id).slot, id)
	p.weapons.heat = 0.45 if id == "arccannon" else 0.0
	var calm := pose == "relax"
	await _wait(0.6, calm)
	if pose == "ads": p.bot_hold("alt_fire", true); await _wait(0.5)
	elif pose == "fire": p.bot_hold("fire", true); await _wait(0.45); while p.weapons._since > 0.03 and p.weapons.reloading <= 0.0: await _wait(0.001)
	elif pose.begins_with("reload"):
		p.weapons.ammo[id] = 0; p.bot_press("reload")
		await _wait(0.05 + p.weapons.reload_time(id) * float(pose.trim_prefix("reload")))
	elif pose == "sprint": p.bot_move(Vector2(0, -1)); p.bot_hold("sprint", true); await _wait(0.7)
	elif pose == "relax": await _wait(2.6, true)
	elif pose.begins_with("build"): p.select_building(pose.trim_prefix("build")); p.bot_look(PI - 0.15, -0.2); await _wait(0.8)
	elif pose == "over": p.select_building("wood_wall"); p.bot_press("build_cam"); await _wait(1.0)
	elif pose == "clap": p.select_building("watchtower"); await _wait(0.6); p.rig.slam(); await _wait(0.09)
	elif pose == "toss": p.bot_press("gadget"); await _wait(0.2)
	elif pose == "swing": p.bot_hold("fire", true); await _wait(0.12)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	if Game.flag("full"): img.save_png("%s_%s_%s.png" % [Game.arg("out"), id, pose]); return
	img.resize(640, 360, Image.INTERPOLATE_LANCZOS); tiles.append(img)
	if tiles.size() == int(Game.arg("per", "9")): _page()
	p.bot_look(PI - 0.15, -0.05)

func _page() -> void:
	if tiles.is_empty(): return
	var cols := 3; var rows := ceili(tiles.size() / 3.0)
	var sheet := Image.create(640 * cols, 360 * rows, false, Image.FORMAT_RGB8)
	for k in tiles.size(): sheet.blit_rect(tiles[k], Rect2i(0, 0, 640, 360), Vector2i(k % cols * 640, k / cols * 360))
	sheet.save_png("%s_%d.png" % [Game.arg("out"), page]); print("SHEET ", page); page += 1
	tiles.clear()
