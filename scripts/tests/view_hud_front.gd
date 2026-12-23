extends Node
## Screenshots of the front-line display in its telling moments, at two sizes.
##   tools/gd.sh <box> res://scripts/tests/view_hud_front.tscn --resolution 1920x1080 -- --test --out=C:/.../shots/hud/front [--map=ring] [--only=quiet,busy,orders] [--sizes=1920x1080,1280x800] [--pad] [--cb]
var w: GameWorld
var b: BuildSystem
var hud: HUD
func _ready() -> void:
	if Game.flag("cb"): Settings.values.colorblind = true
	if Game.flag("pad"): Pad.use(true)
	var only := Game.arg("only").split(",", false)
	for m: Array in [["quiet", _quiet], ["busy", _busy], ["breaking", _breaking], ["lost", _lost], ["winning", _winning], ["orders", _orders]]:
		if only.size() > 0 and not m[0] in only: continue
		await _start(); await m[1].call()
		for sz in Game.arg("sizes", "1920x1080,1280x800").split(","):
			get_window().size = Vector2i(int(sz.get_slice("x", 0)), int(sz.get_slice("x", 1)))
			for k in 6: await get_tree().process_frame
			if not b.plan.mine.is_empty(): b.plan.mine.until = b.clock + 4.0
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [Game.arg("out"), m[0], sz]); print("SHOT ", m[0], " ", sz, " state=", hud.front.state, " sides=", hud.front.sides, " goal=", hud.goal.goal.get("t", ""))
		w.free(); await get_tree().process_frame
	get_tree().quit()
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func lay(id: String, x: float, z: float, lv := 1) -> void: b.place_free(id, b.snap(Vector3(x, 0, z), id, 0), 0, lv)

func _start() -> void:
	if Game.arg("map") != "" and "map" in GameState: GameState.set("map", StringName(Game.arg("map")))
	GameState.reset(4); w = GameWorld.new(); add_child(w); b = Game.build; hud = Game.hud; await get_tree().physics_frame
	hud.guide.off = true; await secs(0.4); hud.messages._queue.clear(); hud.messages._banner = {}
	Game.player.teleport(Vector3(2, 0.5, -20)); Game.player.bot_look(0.0, 0.0); Economy.bank = {"usd": 180, "scr": 5, "cor": 0, "hrt": 0}
func _wall(z: float, id: String) -> void:
	for k in 22: lay(id if k % 7 != 3 else "gate", -42.0 + k * 4.0, z)
func _late(kills: int, lv: int, vol: int) -> void:
	GameState.kills = kills; hud.counter.shown = kills; hud.counter._last_kills = kills; hud.messages._next = 99; GameState._next_ms = 99
	var s := Game.siren; s.level = lv; s.unlocked = mini(5, lv); s.mix = [PackedInt32Array([60, 40, 0, 0, 0]), PackedInt32Array([30, 30, 20, 10, 10])][int(lv > 3)]; s.cmd_set_volume(vol); Game.director.heard = vol; GameState._hist.clear(); hud.goal.goal = {}
## Relax Mode, first minute.
func _quiet() -> void: _wall(-28, "wood_wall"); await secs(1.5)
## Mid run: one side is being chewed on.
func _busy() -> void:
	GameState.run_time = 1130; lay("relay", 6, -38); lay("relay", -10, -60); await secs(4.0); hud.messages._banner = {}
	var f := b.front() if Terrain.canyon() else -40.0; _wall(f + 3, "steel_wall"); for k in 8: lay(["gatling", "watchtower", "flamer", "mortar"][k % 4], -32.0 + k * 9.0, f + 10)
	_late(38_400, 3, 200); Economy.bank = {"usd": 12_480, "scr": 212, "cor": 18, "hrt": 1}; Game.player.teleport(Vector3(4, 0.5, f + 16)); await secs(1.0)
	for k in 160: Game.horde.spawn(k % 2, randf_range(-44, 44), f - randf_range(14, 60))
	for x: Building in b.buildings.values(): if x.position.x < -20 and x.data.kind == "wall": b.damage(x.uid, 40.0)
	await secs(0.6)
func _breaking() -> void:
	await _busy(); var f := b.front() if Terrain.canyon() else -40.0
	for x: Building in b.buildings.values().duplicate(): if x.position.x > 20 and x.data.kind == "wall": b.damage(x.uid, 1e6)
	for k in 60: Game.horde.spawn(k % 3, randf_range(20, 44), f + randf_range(3, 16))
	b.damage(b.town_hall.uid, b.town_hall.max_hp() * 0.55, &"boss"); hud.front._hall_t = 0.0; await secs(1.0); hud.messages._call.t = 1.5
func _lost() -> void:
	await _busy(); var r: Array = b.of_kind("relay").duplicate(); b.grace = 0.0; b.damage(r[-1].uid, 1e6); await secs(1.5)
## Build mode with every order on offer, aimed at a wall, a Dawn Engine going up and three friends in the list.
func _orders() -> void:
	b.place_free("dawn_engine", b.snap(Vector3(-22, 0, 14), "dawn_engine", 0)); var p := Game.player; p.virtual_input = true; var z := -29.0 if Terrain.canyon() else -19.0
	for k in 10: lay("wood_wall", -18.0 + k * 4.0, z)
	await secs(3.2); Economy.bank = {"usd": 190, "scr": 40, "cor": 0, "hrt": 0}; var w: Array = b.of_kind("wall").duplicate(); b.damage(w[1].uid, 1e6); b.damage(w[2].uid, 1e6); b.damage(w[5].uid, 120.0)
	if Terrain.canyon(): lay("relay", 14, -36)
	await secs(4.3); p.teleport(Vector3(4, 0.2, z + 9)); await secs(0.2); var at: Vector3 = w[6].center(); var to := at - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); p.select_building("steel_wall"); hud.build_bar.select_id("steel_wall")
	Economy.bank.usd = 2600; Net.send_cmd(&"build", &"cmd_place_run", ["wood_wall", b.snap(Vector3(-12, 0, z + 18), "wood_wall", 0), 0, 0, 4]); hud.goal.goal = {}
	var o: BuildOrders = hud._board.find_children("*", "BuildOrders", true, false)[0] if not hud._board.find_children("*", "BuildOrders", true, false).is_empty() else null
	if Game.flag("rich"): Economy.bank = {"usd": 9_990_000, "scr": 99_900, "cor": 99_900, "hrt": 9_900}
	await secs(0.9)
	if o: print("ORDERS rows ", o._rows.size(), " ", o._rows.map(func(r: Dictionary) -> String: return r.t), " rect ", o.get_global_rect(), " inspect ", hud.inspect.get_global_rect(), " on ", hud.inspect.visible, " radar ", hud.radar.get_global_rect())
## Everything bought, the whole canyon held, seven-figure bank.
func _winning() -> void:
	GameState.run_time = 3127; for k in 4: lay("relay", -12.0 + 8.0 * (k % 2), -38.0 - k * 23.0)
	await secs(1.2); var f := b.front() if Terrain.canyon() else -60.0; _wall(f + 3, "titan_wall")
	for k in 20: lay(["gatling", "tesla", "laser", "mortar", "artillery"][k % 5], -40.0 + (k % 10) * 8.8, f + 12 + 10 * (k / 10), 3)
	_late(741_200, 6, 640); Economy.bank = {"usd": 48_213_000, "scr": 10_412, "cor": 11_950, "hrt": 1678}; Game.siren.overdrive_cd = 0.0; Game.player.teleport(Vector3(4, 0.5, f + 26)); await secs(1.0); hud.counter._kps = 1840; GameState.kps = 1840
	for k in 900: Game.horde.spawn(k % 5, randf_range(-44, 44), f - randf_range(20, 34))
	Economy.earned.emit("usd", 1_240_000); Economy.earned.emit("scr", 1412); hud.vitals._process(0.0); await secs(0.35)
