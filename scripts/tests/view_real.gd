extends Node
## Films a real late game, picked up from a snapshot of a full bot run (tools/bot_runs.sh --snap).
##   tools/gd.sh film res://scripts/tests/view_real.tscn --resolution 1280x720 --fixed-fps 30 --write-movie C:/.../dawn.avi -- --bot --skill=0.9 \
##      --start=C:/.../snap_canyon_a_before.snap [--map=ring] [--light=12] [--afk=40] [--boss=<s>] [--secs=78]
## --light: the bank is topped up and the Dawn Engine lit. --afk: hands off, the resting camera takes over. --boss: the count is set to its end.
var _t := 0.0; var _yaw := 0.0; var _pitch := 0.0; var _set := false; var _hands := true; var _lit := false; var _boss := false; var _bot: Node
var _post := Vector3.ZERO; var _target := -1; var _pick := 0.0; var _gun := -1; var _guns: Array = []; var _swept := 0; var _weak := false; var _fell := false; var _n := 0; var _slot := 0; var _f0 := 0; var _ms0 := 0

func _ready() -> void:
	process_physics_priority = 200; RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	add_child(load("res://scenes/main.tscn").instantiate())

func _find_bot() -> Node:
	for c in Game.world.get_children(): if c.get_script() and c.get_script().resource_path.ends_with("/bot.gd"): return c
	return null

func _place(id: String, level: int) -> void:
	var b := Game.build; var from := Vector3(0, 0, -20)
	for x: Building in b.of_kind(DB.building(id).kind): if x.level >= level: return
	for k in 400:
		var a := k * 2.4; var p := b.snap(from + Vector3(cos(a), 0, sin(a)) * (2.0 + k * 0.12), id, 0)
		if b.why_not(id, p, 0) == "": b.place_free(id, p, 0, level); return

func _physics_process(dt: float) -> void:
	var p := Game.player
	if p == null or Game.world == null or not GameState.active(): return
	_t += dt
	if not _set:
		_set = true; _bot = _find_bot(); _yaw = p.yaw; _pitch = p.pitch
		Economy.bank = {"usd": 14_000_000, "scr": 6000, "cor": 6000, "hrt": 400}
		_place("siren_keeper", 1); _place("repair_bay", 2); _place("auto_upgrader", 1); _place("scavenger_hub", 1)
		Game.hud.guide.skip(); Game.hud.idle.wait = 1e9; _bot.set("_idle", true)  # The bot shops and runs about; a film wants a steady hand.
		if Game.siren.level < 5: Game.siren.ev_level(5)
		var vol := int(Game.arg("vol", "500")); Game.siren.ev_volume(vol); Game.director.heard = float(vol); Game.director.known = float(vol)
		_guns = Game.arg("guns", "plasmasmgs,railgun").split(",")
		for id: String in _guns:
			p.weapons.give(id); Game.gadgets.ev_upgraded(Net.my_id(), id, 5)
		_stand()
	if _hands: _fight(p, dt)
	if not _lit and _t > float(Game.arg("light", "12")) and Game.dawn.b:
		if Game.dawn.lit: _lit = true; print("REAL lit at %.1f" % _t)
		elif Engine.get_physics_frames() % 30 == 0:
			if Game.siren.level < 5: Game.siren.ev_level(5)
			Net.send_cmd(&"build", &"cmd_upgrade", [Game.dawn.b.uid])
	if _hands and _t > float(Game.arg("afk", "1e9")):
		_hands = false; p.bot_fire(false); p.bot_move(Vector2.ZERO); p.bot_hold("sprint", false)
		Game.hud.idle.wait = 1.5; Game.hud.idle.still = 0.0; print("REAL hands off at %.1f, all jobs %s" % [_t, Game.auto.running()])
	if not _boss and _t > float(Game.arg("boss", "1e9")): _boss = true; GameState.kills = GameState.goal - 400
	if _t > float(Game.arg("weak", "1e9")) and not _weak:
		_weak = true
		for g: BigEnemy in Game.bosses.active: if g.final_boss: g.hp = g.max_hp * float(Game.arg("weakhp", "0.36"))
	_n += 1; var ms := Time.get_ticks_msec()
	if Game.flag("fps") and int(_t / 5.0) != _slot:
		_slot = int(_t / 5.0); var f := Engine.get_frames_drawn()
		print("FPS t=%.0f fps=%.0f gpu=%.1f cpu=%.1f live=%d draws=%d prims=%dk" % [_t, (f - _f0) * 1000.0 / maxf(1.0, ms - _ms0), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()), Game.horde.alive_count, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]); _f0 = f; _ms0 = ms
	if _weak and _t > float(Game.arg("fall", "1e9")) and not _fell:
		_fell = true
		for g: BigEnemy in Game.bosses.active: if g.final_boss: g.hp = g.max_hp * 0.03
	if _t > float(Game.arg("secs", "78")): print("REAL end kills=%d live=%d" % [GameState.kills, Game.horde.alive_count]); get_tree().quit()

## On top of the front wall, next to the engine, looking at the enemy.
func _stand() -> void:
	var best: Building = null; var near := Vector3(float(Game.arg("x", "10")), 0, Game.build.front()) if Terrain.canyon() else Game.dawn.b.position * 1.12
	for w: Building in Game.build.of_kind("wall"):
		if best == null or w.position.distance_to(near) < best.position.distance_to(near): best = w
	_post = best.position + Vector3.UP * (best.height() + 0.4) if best else Game.dawn.b.position + Game.build.outward(Game.dawn.b.position) * 9.0
	Game.player.teleport(_post); var out := Game.build.outward(_post); _yaw = atan2(-out.x, -out.z); _pitch = -0.05

func _fight(p: PlayerController, dt: float) -> void:
	var h := Game.horde; var eye := p.camera.global_position; _pick -= dt
	var n := int(_t / 13.0) % _guns.size()
	if n != _gun: _gun = n; p.weapons.equip(DB.weapon(_guns[n]).slot, _guns[n])
	if _pick <= 0.0 or not h.alive(_target):
		# The thickest spot within reach, a little to one side of the last one.
		_pick = 1.1; _target = -1; var most := 0
		for k in 14:
			var i := h.find_target(_post + Game.build.outward(_post).rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(12.0, 60.0), 14.0)
			if not h.alive(i): continue
			var c := h.in_radius(h.pos_of(i), 6.0).size()
			if c > most: most = c; _target = i
	var want := Vector2(_yaw, -0.05)
	if h.alive(_target):
		var to := h.pos_of(_target) + Vector3.UP * 0.6 - eye; want = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	var giant: BigEnemy = null
	for g: BigEnemy in Game.bosses.active: if g.final_boss and not g.dead: giant = g
	if giant: var to := giant.aim_point() - eye; want = Vector2(atan2(-to.x, -to.z), minf(atan2(to.y, Vector2(to.x, to.z).length()), 0.3))
	var k := 1.0 - exp(-4.5 * dt); _yaw = lerp_angle(_yaw, want.x, k); _pitch = lerpf(_pitch, clampf(want.y, -0.7, 0.3), k)
	p.bot_look(_yaw, _pitch); p.bot_fire((h.alive(_target) or giant != null) and absf(angle_difference(_yaw, want.x)) < 0.12)
	if p.global_position.distance_to(_post) > 3.0 and p.can_act(): p.teleport(_post)
	if Game.dawn.lit and Game.dawn.charge >= 1.0 and not Game.dawn.sweeping and _t > float(Game.arg("light", "12")) + 9.0: Net.send_cmd(&"dawn", &"cmd_fire", [])
