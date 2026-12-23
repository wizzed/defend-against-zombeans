extends PlayKit
## Cinematic shots: no HUD, the hero in the picture, really shooting. --take=still | crowd | drone | hero | colossus   [--map=ring] [--secs=n]
var cam: Camera3D; var hero: FilmHero; var _yaw := 0.0; var _pitch := 0.0; var _tgt := -1; var _pick := 0.0; var clear := 0.0

func play() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	await fresh(1_000_000); rich(); Game.hud.visible = false; p.max_hp = 1e8; p.hp = 1e8; hall().hp = 1e9; BossIntro._last = 1 << 60
	Game.director.process_mode = PROCESS_MODE_DISABLED; GameState._gated = false; GameState._next_ms = 99
	cam = Camera3D.new(); add_child(cam); cam.far = 900.0; cam.make_current(); hero = FilmHero.new(); Game.world.add_child(hero)
	Settings.values["damage_numbers"] = false
	for n: Node in Game.world.find_children("*", "ObjectivesView", true, false): n.set("visible", false)
	await call("_" + Game.arg("take"), float(Game.arg("secs", "10")), not Terrain.canyon()); print("CINEMA end alive=%d" % h.alive_count)

func _mood(m: String) -> void: var e: Node = Game.world.find_children("*", "EnvironmentController", true, false)[0]; e.pinned = m; e.snap()
func _gun(id: String) -> void: p.weapons.give(id); Game.gadgets.ev_upgraded(Net.my_id(), id, 5); p.weapons.equip(DB.weapon(id).slot, id)
func _town(ring: bool) -> void:
	if ring:
		for k in 40: var a := TAU * k / 40.0; b.place_free("wood_wall", b.snap(Vector3(sin(a), 0, cos(a)) * 24.0, "wood_wall", 0), posmod(roundi(a / (TAU / 8.0)), 8), 2)
	else:
		for k in 11: b.place_free("wood_wall", b.snap(Vector3(-40.0 + k * 8.0, 0, -24.0), "wood_wall", 0), 0, 2)
	for q: Array in [["watchtower", -16, -16], ["watchtower", 16, -16], ["gatling", -7, -17], ["gatling", 7, -17], ["watchtower", -16, 14], ["watchtower", 16, 14], ["barracks", 0, 17]]: b.place_free(q[0], b.snap(Vector3(q[1], 0, q[2]), q[0], 0), 0, 1)
const MIX := [0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 4]
func _over(x: float, y: float, z: float) -> Vector3: return ground(x, z) + Vector3.UP * y
func _soft(a: float, c: float, u: float) -> float: var t := clampf((u - a) / (c - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t)

## Mow down whoever is nearest, sweeping steadily round when they are everywhere.
func _shoot(dt: float, sweep := 0.0) -> void:
	p.hp = 1e8; var eye := p.camera.global_position; var want := Vector2(_yaw + sweep * dt, -0.12)
	if sweep == 0.0:
		_pick -= dt
		if _pick <= 0.0 or not h.alive(_tgt): _pick = 0.5; _tgt = h.find_target(p.global_position, 60.0)
		if h.alive(_tgt): var to := h.pos_of(_tgt) + Vector3.UP * 0.8 - eye; want = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		var k := 1.0 - exp(-7.0 * dt); _yaw = lerp_angle(_yaw, want.x, k); _pitch = lerpf(_pitch, clampf(want.y, -0.5, 0.3), k)
	else: _yaw = want.x; _pitch = want.y
	p.bot_look(_yaw, _pitch); p.bot_fire(true)
	# Nothing that gets close stays: the picture needs its figure.
	if clear > 0.0 and Engine.get_physics_frames() % 6 == 0:
		for i: int in h.in_radius(p.global_position, clear): h.damage(i, 1e7, 0, HordeManager.Src.PLAYER, 0, 1.0)

## Before it all: one figure, one village, a lot of sky.
func _still(secs_n: float, _ring: bool) -> void:
	_mood("relax"); _town(false); p.teleport(ground(0, -44)); _gun("pistol"); p.bot_look(PI, 0.05)
	for k in int(secs_n * 60): var u := k / (secs_n * 60.0); cam.fov = 42.0; cam.look_at_from_position(_over(lerpf(3.0, 1.2, u), lerpf(1.7, 1.9, u), lerpf(-51.0, -49.0, u)), _over(0.6, 1.9, -40)); await steps(1)

## A long lens on ten thousand feet.
func _crowd(secs_n: float, _ring: bool) -> void:
	_mood("high"); wake(); p.teleport(ground(0, 20)); hero.visible = false; var r := RandomNumberGenerator.new(); r.seed = 3
	for k in 4200: h.spawn(MIX[k % 13], r.randf_range(-38, 38), r.randf_range(-190, -66), 0, 0)
	for k in int(secs_n * 60): var u := k / (secs_n * 60.0); cam.fov = 26.0; cam.look_at_from_position(_over(lerpf(-3, 3, u), lerpf(1.0, 6.0, _soft(0, 1, u)), -34), _over(0, 2.5, -80)); await steps(1)

## The drone: from the hero's shoulders straight up, until the hero is a spark in a sea.
func _drone(secs_n: float, ring: bool) -> void:
	_mood(Game.arg("mood", "low")); _town(ring); wake(); hero.loud = 0.34; clear = 6.5; var at := ground(0, -12 if ring else -80); p.teleport(at); _gun(Game.arg("gun", "minigun")); var r := RandomNumberGenerator.new(); r.seed = 5
	for k in 6800:
		if ring: var a := r.randf() * TAU; var d := sqrt(r.randf_range(34.0 * 34.0, 150.0 * 150.0)); h.spawn(MIX[k % 13], sin(a) * d, cos(a) * d, 0, 0)
		else:
			# Most of them up the hill, the first ones already all round.
			var a := r.randf() * TAU; var d := r.randf_range(17.0, 34.0); var near := k % 6 == 0
			h.spawn(MIX[k % 13], sin(a) * d if near else r.randf_range(-44, 44), -80 + cos(a) * d if near else r.randf_range(-190, -100), 0, 0)
	var lamp := OmniLight3D.new(); lamp.light_color = Color("ffcf6b"); lamp.light_energy = 5.0; lamp.omni_range = 15.0; lamp.position.y = 5.0; hero.add_child(lamp)
	var n := int(secs_n * 60); var top := 110.0 if ring else 84.0
	for k in n:
		var u := k / float(n); var e := _soft(0.0, 0.92, u); var y := 9.0 * pow(top / 9.0, e); var c := at.lerp(ground(0, 0) if ring else ground(0, -66), e); cam.fov = 50.0
		cam.look_at_from_position(c + Vector3(0, y, 0.02), c, Vector3.FORWARD.rotated(Vector3.UP, u * 0.6 if ring else lerpf(0.6, 0.0, e))); _shoot(1 / 60.0, 2.4)
		if p.global_position.distance_to(at) > 2.0: p.teleport(at)
		await steps(1)

## Slow motion, close, all round.
func _hero(secs_n: float, _ring: bool) -> void:
	_mood("high"); wake(); hero.loud = 0.05; var at := ground(0, -70); p.teleport(at); _gun(Game.arg("gun", "plasmasmgs")); var r := RandomNumberGenerator.new(); r.seed = 8
	# All of them in front: the camera swings round his back into profile and never meets one.
	for k in 2400: h.spawn(MIX[k % 13], r.randf_range(-34, 34), r.randf_range(-150, -88), 0, 0)
	await _run(1.6); Engine.time_scale = 0.35
	var n := int(secs_n * 60)
	for k in n:
		var u := k / float(n); var a := lerpf(0.35, 1.35, _soft(0, 1, u)); cam.fov = 46.0; var c := p.global_position; _shoot(0.35 / 60.0)
		cam.look_at_from_position(c + Vector3(sin(a) * 4.0, lerpf(0.7, 1.3, u), cos(a) * 4.0), c + Vector3(0, 1.25, -1.6))
		for i: int in h.in_radius(cam.global_position, 4.4): h.damage(i, 1e7, HordeManager.NO_FX, HordeManager.Src.HAZARD, 0, 1.0)
		if p.global_position.distance_to(at) > 2.0: p.teleport(at)
		await get_tree().process_frame
	Engine.time_scale = 1.0
func _run(t: float) -> void:
	for k in int(t * 60): _shoot(1 / 60.0); cam.look_at_from_position(p.global_position + Vector3(4, 2, 4), p.global_position); await steps(1)

## Small hero, large problem.
func _colossus(secs_n: float, _ring: bool) -> void:
	_mood("boss"); wake(); hero.loud = 0.05; var at := ground(7, -54); p.teleport(at); _gun("plasmasmgs"); p.bot_look(0, 0.25); _yaw = 0.0
	var r := RandomNumberGenerator.new(); r.seed = 8
	for k in 1500: h.spawn(MIX[k % 13], r.randf_range(-40, 40), r.randf_range(-180, -112), 0, 0)
	Game.bosses.start_finale(); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0); _mood("boss"); if AudioServer.is_bus_mute(0): AudioServer.set_bus_mute(0, false)
	var g: BigEnemy = null
	for x: BigEnemy in Game.bosses.active: g = x
	if g == null: print("CINEMA no boss"); return
	g.global_position = ground(-3, -86); var n := int(secs_n * 60); print("CINEMA boss h=%.0f" % g.height)
	for k in n:
		var u := k / float(n); p.hp = 1e8; cam.fov = lerpf(62, 54, u); cam.look_at_from_position(_over(lerpf(11.5, 10.0, u), 0.9, lerpf(-47.0, -49.0, u)), g.global_position + Vector3.UP * g.height * lerpf(0.34, 0.52, u))
		if k == int(n * 0.35): g.do_act(&"shock", g.global_position)
		var to := g.aim_point() - p.camera.global_position; p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); p.bot_fire(k > n * 0.55)
		if p.global_position.distance_to(at) > 2.0: p.teleport(at)
		await steps(1)
