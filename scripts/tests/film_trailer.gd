extends "res://scripts/tests/film_blind.gd"
## Gameplay footage for the trailer: the real screens and the player's own eyes, with the HUD on. No music in the sound, the edit lays it under.
##   --take=crank | bell | build | grow | guns [--guns=pump,minigun] [--mood=high] | team | dance [--tier=0] | around (--map=ring) | tree      Needs --test; dance also --moments. See tools/film/trailer.py.
const MIX := [0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 4]
var cam: Camera3D; var rng := RandomNumberGenerator.new()

func _watch(_dt: float) -> void: pass
## Nobody gets hurt on a film set, and the bar shows a health a player could really have.
func _physics_process(dt: float) -> void:
	super(dt)
	if is_instance_valid(p): p.max_hp = 240.0; p.hp = 240.0; p._safe_t = 1.0
func play() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true); BossManager.patient = true; rng.seed = 5; read = 0.5
	process_priority = 50; layer = CanvasLayer.new(); layer.layer = OVERLAY; add_child(layer)
	tip = Control.new(); tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; tip.set_anchors_preset(Control.PRESET_FULL_RECT); tip.draw.connect(_draw_tip); layer.add_child(tip); pointer = false
	if Game.arg("take") == "tree": await _tree(); return
	await fresh(1_000_000); begin(); hall().hp = 1e9; BossIntro._last = 1 << 60; GameState._gated = false; GameState._next_ms = 99
	Game.hud.messages.visible = false; Game.hud.guide.skip(); Game.hud.idle.wait = 1e9; Game.director.process_mode = PROCESS_MODE_DISABLED
	cam = Camera3D.new(); add_child(cam); cam.far = 900.0
	await call("_" + Game.arg("take")); say("end"); await pause(0.4)

func _mood(m: String) -> void: var e: Node = Game.world.find_children("*", "EnvironmentController", true, false)[0]; e.pinned = m; e.snap()
func _over(x: float, y: float, z: float) -> Vector3: return ground(x, z) + Vector3.UP * y
func _put(id: String, x: float, z: float, lvl := 1, turn := 0) -> void: b.place_free(id, b.snap(Vector3(x, 0, z), id, turn), turn, lvl)
func _pack(n: int, z0: float, z1: float, wide := 36.0, tiers := MIX) -> void:
	for k in n: h.spawn(tiers[k % tiers.size()], rng.randf_range(-wide, wide), rng.randf_range(z1, z0), 0, 0)
func _village() -> void:
	for k in 11: _put("wood_wall", -40.0 + k * 8.0, -24.0, 2)
	for q: Array in [["watchtower", -16, -16], ["watchtower", 16, -16], ["gatling", -7, -17], ["gatling", 7, -17], ["barracks", 0, 17]]: _put(q[0], q[1], q[2])

## The dial, all the way round, by hand.
func _crank() -> void:
	Economy.bank = {"usd": 1240}; for l in [2, 3]: s.ev_level(l)
	s.ev_volume(10); wake(); _village(); p.teleport(ground(0, -8)); begin(); await pause(0.6)
	await console(func() -> void:
		var c: SirenConsole = Game.hud.screen; say("open")
		for v in [60, 120, 180, 240]: await point(stage_at(SirenConsole.DIAL + Vector2.from_angle(c._angle(v)) * 235.0), 0.28); await tap(); say("mark", {"to": v})
		var x := find_button("MAX", c); await point(mid(x), 0.45); say("hover"); await pause(0.55); await tap(); say("max"); await pause(1.6))

## The gold button.
func _bell() -> void:
	Economy.bank = {"usd": 94_000}; for l in [2, 3, 4, 5]: s.ev_level(l)
	wake(); _village(); p.teleport(ground(0, -8)); begin(); s.ev_volume(200); GameState._next_ms = 0; GameState._gated = true; GameState.kills = GameState.boss_at(0); await pause(0.8); say("waiting", {"w": GameState._gated})
	await console(func() -> void:
		await pause(0.5); await point(stage_at(SirenConsole.RING_AT.get_center()), 0.7); say("hover"); await pause(0.9); await tap(); say("ring"); await pause(1.0))

func _build() -> void:
	Economy.bank = {"usd": 5200}; _mood("low"); wake(); for k in 9: if k != 4: _put("wood_wall", -32.0 + k * 8.0, -26.0, 1)
	p.teleport(ground(2, -10)); begin(); _pack(60, -60.0, -95.0, 18.0, [0, 0, 1]); gaze_to(0.0, -0.05, 1.0); await pause(0.6)
	await build("watchtower", Vector3(-5, 0, -19)); await pause(0.7); await build("gatling", Vector3(5, 0, -19)); await pause(0.7); await build("tesla", Vector3(0, 0, -17)); done_building(); await pause(1.5)

## A village becomes a fortress while the camera drifts past.
func _grow() -> void:
	Game.hud.visible = false; _mood("relax"); cam.fov = 44.0; cam.make_current(); p.teleport(ground(0, 60)); var plan: Array = []
	for k in 7: plan.append(["wood_wall", -24.0 + k * 8.0, -22.0, 1])
	for k in 8: plan.append([["watchtower", "gatling"][k % 2], -21.0 + k * 6.0, -17.0, 1])
	for k in 7: plan.append(["steel_wall", -24.0 + k * 8.0, -27.0, 2])
	for k in 9: plan.append([["tesla", "flamer", "frost", "gatling"][k % 4], -24.0 + k * 6.0, -12.0, 2])
	for k in 7: plan.append(["titan_wall", -24.0 + k * 8.0, -32.0, 3])
	for k in 9: plan.append([["laser", "railsniper", "mortar"][k % 3], -24.0 + k * 6.0, -7.0, 3])
	for k in 8: plan.append([["artillery", "railsniper", "tesla", "laser"][k % 4], [-27.0, -21.0, -15.0, -10.0, 12.0, 17.0, 22.0, 28.0][k], 0.0, 3])
	for k in 2: plan.append(["aegis", -18.0 + k * 36.0, 8.0, 3])
	var n := 60 * 8; var i := 0
	for k in n:
		var u := k / float(n); cam.look_at_from_position(_over(lerpf(20, 27, u), lerpf(9.0, 13.0, u), lerpf(-48, -53, u)), _over(-3, 2.0, -14))
		while i < plan.size() and i < int(plan.size() * clampf((k - 40) / float(n - 100), 0.0, 1.0)): _put(plan[i][0], plan[i][1], plan[i][2], plan[i][3]); i += 1
		await steps(1)

## One gun after the other against a full road, five seconds each.
func _guns() -> void:
	var early := Game.flag("early"); _mood(Game.arg("mood", "high")); wake(); _village(); Economy.bank = {"usd": 640 if early else 412_000}; GameState.kills = 212 if early else 388_000; s.level = 1 if early else 5; s.volume = 40 if early else 420; var at := ground(0, -52); p.teleport(at); begin()
	for id: String in Game.arg("guns").split(","):
		h.clear(); p.weapons.give(id)
		for k in range(1, 1 if early else 5): Game.gadgets.ev_upgraded(Net.my_id(), id, k + 1)
		p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill_all(); p.teleport(at); var w := DB.weapon(id); var near := w.range < 24.0
		if early: _pack(46, -62.0, -92.0, 11.0, [0, 0, 0, 1])
		else: _pack(1500, -62.0 if near else -74.0, -150.0, 34.0)
		_look = Vector2(0.0, -0.05); _want = _look; _turn = Vector2.ZERO; await pause(0.5); say("gun", {"id": id}); var tgt := -1; var pick := 0.0; var end := film_t + 5.0
		while film_t < end:
			pick -= 1 / 60.0; pass
			if pick <= 0.0 or not h.alive(tgt):
				pick = 0.7; tgt = -1; var most := -1.0
				for q in 12:
					var i := h.find_target(p.global_position + Vector3(rng.randf_range(-13, 13), 0, -rng.randf_range(8.0, 16.0 if near or early else 32.0)), 9.0)
					if h.alive(i) and h.pos_of(i).z < p.global_position.z - 3.0: var c := h.in_radius(h.pos_of(i), 5.0).size() + rng.randf(); if c > most: most = c; tgt = i
			if h.alive(tgt): gaze(h.pos_of(tgt) + Vector3.UP * 0.8, 0.8)
			p.bot_fire(off_target() < 0.1 and (w.rate > 4.0 or fmod(film_t, 1.0 / w.rate + 0.06) < 0.07)); p.bot_move(Vector2(sin(film_t * 1.5) * 0.45, 0))
			if absf(p.global_position.z - at.z) > 5.0: p.teleport(Vector3(p.global_position.x, at.y, at.z))
			await get_tree().physics_frame
		p.bot_fire(false)

## Four friends in a row, and what is coming.
func _team() -> void:
	Game.hud.visible = false; _mood("high"); wake(); cam.make_current(); p.teleport(ground(0, 30)); var who: Array[RemotePlayer] = []; var arms := ["minigun", "plasmasmgs", "rocketpod", "railgun"]; var z := -56.0
	for k in 4: var r := RemotePlayer.new(); r.peer = k + 20; Game.world.add_child(r); r.dress_as(["Ada", "Bo", "Cy", "Dot"][k], k + 1); r._plate.visible = false; r._bar.visible = false; who.append(r)
	_pack(3000, -68.0, -150.0, 34.0); var n := 60 * 8; var shots := [0, 0, 0, 0]
	for k in n:
		var u := k / float(n); cam.fov = 48.0; cam.look_at_from_position(_over(lerpf(-2.6, 2.6, u), 2.7, z + 7.6), _over(0, 1.9, z - 9.0))
		for q in 4:
			var at := ground(-4.2 + q * 2.8, z + absf(q - 1.5) * 0.5); var tgt := h.find_target(at + Vector3(sin(k * 0.03 + q) * 9.0, 0, -13), 16.0); var yaw := sin(k * 0.03 + q) * 0.4; var every: int = [4, 5, 26, 44][q]
			if h.alive(tgt): var to := h.pos_of(tgt) - at; yaw = atan2(-to.x, -to.z)
			if k > 20 and k % every == 0 and h.alive(tgt):
				shots[q] += 1; var hit := h.pos_of(tgt); var from := at + Vector3(-sin(yaw), 1.25, -cos(yaw)) * Vector3(1.4, 1.0, 1.4); var w := DB.weapon(arms[q]); var tone := WeaponController.shot_color(w)
				if q == 2: Game.fx.explosion(hit, 4.5); for i: int in h.in_radius(hit, 4.5): h.damage(i, 1e6, 0, HordeManager.Src.PLAYER)
				elif q == 3: Game.fx.beam(from, hit + (hit - from).normalized() * 30.0, tone, 0.3, 0.35); for i: int in h.in_radius(hit, 3.0): h.damage(i, 1e6, 0, HordeManager.Src.PLAYER)
				else: Game.fx.tracer(from, hit + Vector3.UP * 0.7, tone, 0.07); for i: int in h.in_radius(hit, 1.6): h.damage(i, 1e6, 0, HordeManager.Src.PLAYER)
				Audio.play_at(StringName("fire_" + arms[q]), at)
			if k % 3 == 0: who[q].push_state(k / 3 + 1, at, yaw, -0.03, arms[q], 0, 1.0, 100, shots[q] & 255)
		# Nobody stands in the lens.
		for i: int in h.in_radius(Vector3(0, 0, z), 7.0): h.damage(i, 1e7, 0, HordeManager.Src.PLAYER)
		await steps(1)

## He won. He knows it.
func _dance() -> void:
	_village(); wake(); _pack(500, -34.0, -60.0, 20.0, [0, 0, 0, 1, 2]); p.teleport(ground(0, 24))
	for k in 60: h.spawn(int(Game.arg("tier", "0")), rng.randf_range(-9, 9), rng.randf_range(5.0, 12.0), 0, 0)
	await pause(1.5); Net.broadcast(&"build", &"ev_defeat", [b.last_blow(h.find_target(ground(0, 6), 12.0))]); say("fell"); await pause(5.5)
	var f := HallFall.now
	if f and f._mm:
		var m: Mesh = f._mm.mesh; var a := m.surface_get_arrays(0); print("DANCER surfaces=%d colors=%d uv=%d star=%s custom=%s aabb=%s" % [m.get_surface_count(), (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() if a[Mesh.ARRAY_COLOR] else -1, (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() if a[Mesh.ARRAY_TEX_UV] else -1, f._star, f._mm.get_instance_custom_data(0), m.get_aabb()])
		for k in ["tier_color", "var_a", "repaint", "blink", "height", "gloom", "chill", "alpha", "ticks"]: print("DANCER ", k, " ", f._mat.get_shader_parameter(k))
	await pause(6.5)

## They come from everywhere: one slow turn with the trigger held.
func _around() -> void:
	_mood("high"); wake(); Economy.bank = {"usd": 412_000}; GameState.kills = 388_000; s.level = 5; s.volume = 600; var at := ground(0, -34); p.teleport(at); begin(); _free = true; var id := Game.arg("guns", "minigun")
	p.weapons.give(id); for k in range(1, 5): Game.gadgets.ev_upgraded(Net.my_id(), id, k + 1)
	p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill_all()
	for k in 2600: var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(13.0 * 13.0, 62.0 * 62.0)); h.spawn(MIX[k % 13], sin(a) * d, -34.0 + cos(a) * d, 0, 0)
	await pause(0.6); say("turn")
	for k in 60 * 7:
		p.bot_look(k / 60.0 * 1.5, -0.07); p.bot_fire(true)
		if p.global_position.distance_to(at) > 2.0: p.teleport(at)
		if k % 6 == 0: for i: int in h.in_radius(p.global_position, 4.0): h.damage(i, 1e7, 0, HordeManager.Src.PLAYER, 0, 1.0)
		await get_tree().physics_frame
	p.bot_fire(false)

func _tree() -> void:
	Talents.load_data(); var g := {}
	for t in Talents.all: if t.branch in ["trunk", "fire", "storm", "gunner"] or (t.branch in ["frost", "earth", "wind"] and hash(t.id) % 3 > 0): g[t.id] = int(t.ranks) if hash(t.id) % 4 else 1
	Platform.local.garden = {"seeds": 214, "planted": Talents._rooted(g), "given": {}, "shape": Talents.SHAPE}
	main.menu.go("talents"); await pause(0.8); var page: TalentPage = main.menu._page.get_child(0); page.fly("fire"); page.want = 1.0; await pause(1.4)
	say("near"); await pause(0.7); say("storm"); page.fly("storm"); await pause(1.3); say("all"); page.fly(""); await pause(3.0)
