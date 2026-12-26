extends "res://scripts/tests/film_trailer.gd"
## Nothing but gunfights, for the trailer of tools/film/gunfight.py. The screen keeps its crosshair, hit marks and kill counter, the rest is hidden.
##   --take=one [--end] | guns --guns=pump,minigun [--early] [--spot=x,z] | swap | leap | orbit | low | mini --kind=hulk | scope | duel      --face=90 turns the fight that many degrees to the left. Needs --test.
const NEAR := {"pump": 7.0, "doublebarrel": 7.0, "flamethrower": 7.0, "cryo": 7.5, "acidhose": 8.0, "autoflak": 8.5}
var bare := false; var turned := 0.0

func _process(dt: float) -> void:
	super(dt)
	if Game.hud == null or not is_instance_valid(Game.hud) or not is_instance_valid(p): return
	for c: CanvasItem in Game.hud._parts():
		if c != Game.hud.reticle and (bare or c != Game.hud.counter): c.modulate.a = 0.0
	# Nobody watches a trailer for the reloading.
	var w := p.weapons.current_data()
	if w and w.mag > 0 and p.weapons.ammo.get(w.id, 0) < 2: p.weapons.ammo[w.id] = p.weapons.mag_size(w.id)
	p.weapons.heat = minf(p.weapons.heat, 0.7); Game.hud.reticle.prompt_text = ""
	for d: Dictionary in Game.fx._labels: if is_instance_valid(d.l) and d.l.text == "Staggered!": d.l.visible = false
## Whoever comes close is gone before he fills the lens, the big ones sooner.
func _fence(me: Vector3) -> void:
	for i: int in h.in_radius(me, near_ok + 9.0):
		var to := h.pos_of(i) - me; var d := Vector2(to.x, to.z).length(); var big := 2.2 if h.tier[i] >= 2 else 0.0
		if d < near_ok - 3.0 + big: h.damage(i, 1e7, 0, HordeManager.Src.PLAYER, 0, 1.0)
		else: h.spd[i] = minf(h.spd[i], lerpf(0.5, 5.5, clampf((d - near_ok - big - (i * 7 % 10) * 0.6) / 5.0, 0.0, 1.0)))
## n of them in front, from near to far metres away, already on their feet.
func _front(n: int, near: float, far: float, half := 24.0, tiers := MIX) -> void:
	for k in n:
		var q := Vector3(rng.randf_range(-half, half), 0, -rng.randf_range(near, far)).rotated(Vector3.UP, turned) + home
		if Terrain.canyon() and absf(q.x) > 47.0: continue
		var i := h.spawn(tiers[k % tiers.size()], q.x, q.z, 0, 0); if i >= 0: h.rise[i] = 0.0; h.stun_t[i] = 0.0

## The next gun is up at once, mid-swing.
func _snap(id: String) -> void:
	p.weapons.equip(DB.weapon(id).slot, id); p.weapons.swap_t = 0.0; p.rig._mount(); p.rig._swap = 0.17; p.weapons.spin = 1.0; _tap = 0.0; near_ok = NEAR.get(id, 10.0)
func _fresh_eyes() -> void: _look = Vector2(turned, -0.04); _want = _look; _turn = Vector2.ZERO; _tgt = -1; _keys_t = 0.0; _jump_t = 1.4
func _spot_at() -> Vector3: turned = deg_to_rad(float(Game.arg("face", "0"))); var a := Game.arg("spot", "0,-50").split(","); return ground(float(a[0]), float(a[1]))

## One zombean, one gun. First with the pistol, two shots. In the end with the biggest gun there is.
func _one() -> void:
	bare = true; var end := Game.flag("end"); _ready_up(not end); _mood(Game.arg("mood", "relax")); h.clear(); Settings.values["damage_numbers"] = false
	home = _spot_at(); var id := "railgun" if end else "pistol"; _arm(id, 5 if end else 1); p.teleport(home); begin(); _fresh_eyes(); _snap(id); await pause(0.2)
	var at := home + Vector3(0.2, 0, -6.6); var i := h.spawn(0, at.x, at.z, 0, 0); h.rise[i] = 0.0; h.stun_t[i] = 0.0; say("one", {"i": i, "hp": h.hp[i]})
	var t0 := film_t; var shots := 0; var fired := -9.0; var last := at
	while film_t < t0 + 6.0:
		var t := film_t - t0
		if h.alive(i): h.spd[i] = 0.7; last = h.pos_of(i); gaze(last + Vector3.UP * 0.8, 1.7 if t < 1.0 else 0.8)
		p.bot_move(Vector2(0.3 if t < 1.2 else -0.1, 0.0)); p.bot_fire(false)
		if shots == 0 and t > 2.0 or shots == 1 and not end and t > 2.67: shots += 1; p.bot_fire(true); say("shot"); fired = t
		if fired > 0.0 and t > 3.3: gaze(last + Vector3(0, 1.6, 0), 2.4)
		await get_tree().physics_frame

## Through the glass: three heads, far away.
func _scope() -> void:
	_ready_up(false); Settings.values["damage_numbers"] = false; home = _spot_at(); _arm("sniper", 5); p.teleport(home); begin(); _fresh_eyes(); _snap("sniper"); _front(700, 34.0, 95.0, 26.0, [0, 0, 1, 2, 0, 3]); await pause(0.3); p.bot_hold("alt_fire", true); say("go")
	var id := -1; var t0 := film_t; var gap := 1.0; var n := 0
	while film_t < t0 + 6.0:
		for q: int in h.in_radius(home, 120.0): h.spd[q] = minf(h.spd[q], 1.0)
		gap -= 1.0 / 60.0; p.bot_fire(false); p.bot_move(Vector2(sin(film_t * 1.3) * 0.25, 0))
		if not h.alive(id):
			var top := -INF
			for q: int in h.in_radius(home + Vector3(0, 0, -48.0).rotated(Vector3.UP, turned), 14.0, 400):
				var v := float(h.tier[q]) - absf(angle_difference(_look.x, atan2(-(h.pos_of(q) - home).x, -(h.pos_of(q) - home).z)) - 0.10 * (1 if n % 2 else -1)) * 14.0
				if v > top: top = v; id = q
		if h.alive(id): h.spd[id] = 0.8; gaze(h.pos_of(id) + Vector3.UP * [0.8, 0.9, 1.3, 1.5, 1.6][h.tier[id]], 0.7)
		if gap <= 0.0 and off_target() < 0.012: gap = 1.33; n += 1; p.bot_fire(true); say("shot")
		await get_tree().physics_frame

func _horde(early: bool, near: bool) -> void:
	if early: _front(170, 8.0 if near else 10.0, 46.0, 17.0, [0, 0, 0, 0, 1])
	else: _front(1300, 11.0 if near else 15.0, 85.0, 30.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4])

## Gun after gun, 4.4 seconds each.
func _guns() -> void:
	var early := Game.flag("early"); _ready_up(early); _village(); home = _spot_at(); var side := 1.0
	for id: String in Game.arg("guns").split(","):
		h.clear(); _arm(id, 2 if early else 5); _snap(id); var w := DB.weapon(id)
		p.teleport(home + Vector3(rng.randf_range(-6, 6), 0, 0)); _fresh_eyes(); _horde(early, w.range < 27.0); side = -side
		var t0 := film_t; var dashed := 0; await get_tree().physics_frame; say("gun", {"id": id})
		while film_t < t0 + 4.4:
			var t := film_t - t0
			if dashed == 0 and t > 1.5: dashed = 1; _dash(Vector2(side, 0)); say("dash")
			if dashed == 1 and t > 3.0: dashed = 2; p.bot_press("jump")
			if dashed == 2 and t > 3.22: dashed = 3; _dash(Vector2(-side, 0.2)); say("dash")
			_play_step(); await get_tree().physics_frame
		p.bot_fire(false)

## Every gun there is in one fight, a new one on every beat, then twice a beat.
func _swap() -> void:
	_ready_up(false); _village(); home = _spot_at(); var ids: PackedStringArray = Game.arg("guns").split(","); for id in ids: _arm(id, 5)
	p.teleport(home); begin(); _fresh_eyes(); _front(2600, 11.0, 100.0, 32.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4]); _snap(ids[0]); var slow := int(Game.arg("slow", "8")); var k := 0
	for f in 90: _play_step(); await get_tree().physics_frame
	say("go")
	for id in ids:
		_snap(id); say("gun", {"id": id}); _pick = 0.0; _tap = 0.0
		if k % 3 == 1: _dash(Vector2(1 if k % 2 else -1, 0))
		for f in (40 if k < slow else 20): _play_step(); await get_tree().physics_frame
		k += 1
	for f in 60: _play_step(); await get_tree().physics_frame

## Off the pad, over the horde, and time stands nearly still.
func _leap() -> void:
	_ready_up(false); _village(); near_ok = 8.0; wide = 0.9; _arm(Game.arg("guns", "rocketpod"), 5); p.teleport(ground(-3, -31)); begin(); home = ground(0, -66); _fresh_eyes(); _snap(Game.arg("guns", "rocketpod"))
	b.place_free("jump_pad", b.snap(Vector3(0, 0, -46.0), "jump_pad", 0), 0, 2); _front(2200, 2.0, 84.0, 30.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4]); await pause(0.35)
	var pad: Building = b.of_kind("jump_pad")[0]; say("sprint"); var t0 := film_t
	while film_t < t0 + 3.0 and Vector2(pad.position.x - p.global_position.x, pad.position.z - p.global_position.z).length() > 1.4:
		var d := pad.position - p.global_position; _play_step(Vector2(d.x, d.z)); await get_tree().physics_frame
	say("launch"); p.launch(Vector3(0, 21.0, -4.0)); p.bot_hold("sprint", false); reach = 70.0; near_ok = 16.0; var n := 0; var slow := false
	while n < 60 * 7:
		n += 1
		if n == 46: slow = true; Engine.time_scale = 0.3; AudioServer.playback_speed_scale = 0.55; say("slow")
		if n == 46 + 140: Engine.time_scale = 1.0; AudioServer.playback_speed_scale = 1.0; say("fast"); near_ok = 9.0; reach = 34.0
		if n > 60 and p.is_on_floor(): break
		_jump_t = 1.0; _play_step(); p.bot_move(Vector2(sin(n * 0.03), -0.3)); await get_tree().physics_frame
	Engine.time_scale = 1.0; AudioServer.playback_speed_scale = 1.0; say("landed"); home = p.global_position; Game.fx.shockwave(home, 9.0, Color("ffcf6b"), 0.5); _dash(Vector2(1, 0)); _jump_t = 1.5
	for f in 60 * 3: _play_step(); await get_tree().physics_frame

## The gun alone, nobody to shoot at: for measuring how it sounds.
func _solo() -> void:
	for q: StringName in [&"SFX", &"Siren", &"Horn", &"Ambience", &"UI", &"Alerts"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(q), true)
	_ready_up(false); h.clear(); s.volume = 0; home = _spot_at(); p.teleport(home); begin(); var id := Game.arg("guns", "minigun"); _arm(id, 5); _snap(id); _fresh_eyes(); await pause(1.0); say("go"); p.bot_fire(true); await pause(4.0); p.bot_fire(false); await pause(1.5)

func _hero(loud: float) -> FilmHero:
	Game.hud.visible = false; Settings.values["damage_numbers"] = false; var o := FilmHero.new(); o.loud = loud; Game.world.add_child(o); cam.make_current(); return o
func _ring_of(n: int, at: Vector3, near: float, far: float) -> void:
	for k in n: var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(near * near, far * far)); h.spawn(MIX[k % 13], clampf(at.x + sin(a) * d, -48, 48) if Terrain.canyon() else at.x + sin(a) * d, at.z + cos(a) * d, 0, 0)

## Round and round the one who shoots, with the horde behind on every side.
func _orbit() -> void:
	_ready_up(false); var at := _spot_at(); near_ok = 9.0; wide = 2.4; reach = 26.0; home = at; p.teleport(at); begin(); _arm(Game.arg("guns", "minigun"), 5); _snap(Game.arg("guns", "minigun")); _hero(0.06)
	near_ok = 10.0; _ring_of(2600, at, 14.0, 62.0); var c := at; cam.fov = 58.0; await pause(0.3); say("go")
	for k in 60 * 8:
		if k % 95 == 60: _dash(KEYS[rng.randi() % KEYS.size()])
		_play_step(); p.bot_move(_keys * 0.55); c = c.lerp(p.global_position, 0.12); var a := k / 60.0 * 0.95 + 0.6; var q := c + Vector3(sin(a) * 5.4, 0, cos(a) * 5.4)
		cam.look_at_from_position(Vector3(q.x, maxf(c.y, ground(q.x, q.z).y) + 1.7 + sin(k * 0.013) * 0.5, q.z), c + Vector3.UP * 1.15); await get_tree().physics_frame

## Face to turned with the shooter: the camera backs away in front of the gun.
func _low() -> void:
	_ready_up(false); _village(); home = _spot_at(); p.teleport(home); begin(); _arm(Game.arg("guns", "plasmasmgs"), 5); _snap(Game.arg("guns", "plasmasmgs")); _hero(0.06); _fresh_eyes(); wide = 0.6
	near_ok = 12.0; _front(1600, 14.0, 90.0, 30.0); var c := home; cam.fov = 46.0; await pause(0.3); say("go")
	for k in 60 * 7:
		if k % 110 == 70: _dash(Vector2(1 if k % 220 == 70 else -1, 0))
		_play_step(); c = c.lerp(p.global_position, 0.09); var u := k / 420.0
		cam.look_at_from_position(ground(c.x + lerpf(2.6, -2.6, u), c.z - 4.6) + Vector3.UP * 0.9, c + Vector3(0, 1.2, 0)); await get_tree().physics_frame

## A mini boss, on foot. The last shots of the take bring it down.
func _mini() -> void:
	_ready_up(false); _village(); home = _spot_at(); p.teleport(home); begin(); var id := Game.arg("guns", "rocketpod"); _arm(id, 5); _snap(id); near_ok = 12.0; _front(500, 60.0, 110.0, 34.0); _fresh_eyes()
	Game.bosses.spawn_miniboss(Game.arg("kind", "hulk"), ground(home.x - 1.0, home.z - 26.0)); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0); var g: BigEnemy = Game.bosses.active[0]; g.max_hp *= 40.0; g.hp = g.max_hp * 0.4; say("boss", {"h": g.height})
	var t0 := film_t; var n := 0; var last := float(Game.arg("last", "6.0"))
	while film_t < t0 + last + 3.0:
		var t := film_t - t0
		if n == 0 and t > 1.4: n = 1; _dash(Vector2(1, 0))
		if n == 1 and t > 3.2: n = 2; p.bot_press("jump")
		if n == 2 and t > 3.4: n = 3; _dash(Vector2(-1, 0)); say("dash")
		if n == 3 and t > last: n = 4; say("dies"); g.take_damage(1e12, "", 0, HordeManager.Src.PLAYER, Net.my_id())
		if n == 4 or not is_instance_valid(g) or g.dead:
			_play_step(Vector2.ZERO, null, t > last + 1.5)
			if t < last + 1.5 and is_instance_valid(g): gaze(g.aim_point(), 1.6)
		else:
			_play_step(Vector2.ZERO, g)
			if _pick > 0.4: _spot = Vector3(rng.randf_range(-0.22, 0.22), [-0.2, 0.1, 0.3][rng.randi() % 3], 0) * g.height; _pick = 0.39
		await get_tree().physics_frame
