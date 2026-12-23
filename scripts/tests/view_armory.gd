extends Node
## Three pictures of the Armory: a gun at Mk II, the moment it reaches Mk III, and a maxed gun; then the gun in hand at Mk V.
##   tools/gd.sh <box> res://scripts/tests/view_armory.tscn --resolution 1920x1080 -- --test --out=C:/.../shots/armory [--gun=pump]
func _ready() -> void:
	GameState.reset(7); add_child(GameWorld.new()); var p := Game.player; p.virtual_input = true
	for k in 10: await get_tree().physics_frame
	var id := Game.arg("gun", "pump"); Economy.bank = {"usd": 999_999, "scr": 999, "cor": 999, "hrt": 99}
	p.teleport(Game.build.of_kind("armory")[0].global_position + Vector3(0, 0.3, 4.5))
	if Game.hud.guide: Game.hud.guide.skip()
	await get_tree().physics_frame
	if not id in p.weapons.owned: p.weapons.buy(id)
	p.weapons.upgrade(id); Economy.bank = {"usd": 4210, "scr": 61, "cor": 12, "hrt": 1}
	Game.hud.open_armory(); await get_tree().create_timer(0.7).timeout
	var s: ArmoryScreen = Game.hud.screen
	for c in s._cards: if c.id == id: s._select(c)
	await _shot("1")
	p.weapons.upgrade(id); await get_tree().create_timer(0.25).timeout; await _shot("2", 0.0)
	Economy.bank = {"usd": 999_999, "scr": 999, "cor": 999, "hrt": 99}; p.weapons.upgrade(id); p.weapons.upgrade(id); await get_tree().create_timer(1.8).timeout; await _shot("3")
	print("LEVEL ", p.weapons.level(id), " next ", p.weapons.next_cost(id), " mag ", p.weapons.mag_size(id))
	Game.hud.close_all(); await get_tree().create_timer(0.6).timeout
	p.bot_look(0.0, 0.0); p.bot_press("fire"); for k in 2: await get_tree().physics_frame
	await _shot("4", 0.0); await get_tree().create_timer(1.0).timeout; await _shot("5"); get_tree().quit()
func _shot(n: String, wait := 0.6) -> void:
	if wait > 0.0: await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n])
