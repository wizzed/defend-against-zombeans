extends PlayKit
## What a gun, a beam tower or the Dawn Engine leaves of the view.
##   tools/gd.sh <box> res://scripts/tests/view_smoke.tscn --resolution 1280x720 -- --test --out=C:/.../shots/smoke/x [--guns=pump,autoflak]
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), name])
func crowd(n: int) -> void:
	h.clear(); var r := RandomNumberGenerator.new(); r.seed = 7
	for k in n:
		var i := h.spawn([0, 0, 1, 2, 3][k % 5], r.randf_range(-12, 12), -42.0 - 26.0 * r.randf())
		if i >= 0: h.rise[i] = 0.0
func play() -> void:
	await fresh(); rich(); Game.hud.guide.skip(); p.max_hp = 1e7; p.hp = 1e7; wake()
	if Game.flag("block"): await block(); return
	for id: String in Game.arg("guns", "pump,doublebarrel,autoflak,grenadelauncher,rocketpod,minigun").split(","):
		p.teleport(ground(0, -34)); p.bot_look(0.0, -0.08)
		if not id in Game.gadgets.loadout(1).weapons: Game.gadgets.loadout(1).weapons.append(id)
		p.weapons.give(id); for k in range(2, 6): Game.gadgets.ev_upgraded(1, id, k)
		p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill(); crowd(150); await secs(0.7); p.bot_fire(true); await secs(1.1); await snap(id); p.bot_fire(false); await secs(0.5)
	h.clear(); p.teleport(ground(0, -34)); p.weapons.equip(DB.weapon("pistol").slot, "pistol")
	p.teleport(ground(0, -8)); p.bot_look(0.0, 0.0)
	for k in 5: b.place_free("laser", ground(-12 + k * 6, -20), 0, 3)
	for k in 5: still(4, -10.0 + k * 5.0, -36.0, 1e9)
	wake(); await secs(3.0); await snap("lasers")
	h.clear(); b.place_free("dawn_engine", ground(6, -20), 0, 5); await secs(6.0); crowd(150); wake(); Game.siren.cmd_set_volume(100); await secs(0.3); Game.dawn.charge = 1.0; Net.send_cmd(&"dawn", &"cmd_fire"); await secs(2.4); await snap("dawn")
	print("SMOKE DONE sweeping ", Game.dawn.sweeping)

## Eight by three beam towers, all firing: from behind them, from among them and from in front, by level. --block
func block() -> void:
	for lv: int in [1, 5]:
		for q in b.of_kind("turret"): if lv > 1: up(q, lv)
		for r in 3 if lv == 1 else 0:
			for k in 8: b.place_free("laser", ground(-17.5 + k * 5, -14 - r * 5), 0, lv)
		h.clear(); crowd(200)
		for k in 8: still(4, -14.0 + k * 4.0, -46.0 - (k % 3) * 4.0, 1e9)
		wake(); print("BLOCK lv%d %d towers" % [lv, b.of_kind("turret").size()])
		for v: Array in [["behind", 0.0, -4.0, 0.0], ["among", 0.0, -21.5, 0.0], ["front", 4.0, -31.0, 0.0], ["back", 0.0, -42.0, PI]]:
			p.teleport(ground(v[1], v[2])); p.bot_look(v[3], 0.02); await secs(1.6); await snap("b%d_%s" % [lv, v[0]])
	print("SMOKE DONE block")
