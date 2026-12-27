extends "res://scripts/tests/film_blind.gd"
## Gameplay footage for the trailer: the real screens and the player's own eyes, with the HUD on. No music in the sound, the edit lays it under.
##   --take=crank | bell | build | grow | guns [--guns=pump,minigun] [--early] | move | around (--map=ring) | above | duel | stroll | team | dance [--tier=0] | tree      Needs --test; dance also --moments. See tools/film/trailer.py.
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
	_signs(); await call("_" + Game.arg("take")); say("end"); await pause(0.4)

func _mood(m: String) -> void: var e: Node = Game.world.find_children("*", "EnvironmentController", true, false)[0]; e.pinned = m; e.snap()
func _over(x: float, y: float, z: float) -> Vector3: return ground(x, z) + Vector3.UP * y
func _put(id: String, x: float, z: float, lvl := 1, turn := 0) -> void: b.place_free(id, b.snap(Vector3(x, 0, z), id, turn), turn, lvl)
func _pack(n: int, z0: float, z1: float, wide := 36.0, tiers := MIX) -> void:
	for k in n: h.spawn(tiers[k % tiers.size()], rng.randf_range(-wide, wide), rng.randf_range(z1, z0), 0, 0)
## The road signs stand in the way of everything.
func _signs() -> void:
	var sign := [PropLib.mesh("road_sign"), PropLib.mesh("signpost")]; var n := 0
	for m: MultiMeshInstance3D in Game.world.find_children("*", "MultiMeshInstance3D", true, false):
		if m.multimesh and m.multimesh.mesh in sign: m.visible = false; n += 1
	say("signs", {"n": n})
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
		var x := find_button("MAX", c); await point(mid(x), 0.45); say("hover"); await pause(0.55); await tap(); say("max"); await pause(0.5); x = find_button("Set it!", c); await point(mid(x), 0.45); await tap(); await pause(1.2))

## The gold button.
func _bell() -> void:
	Economy.bank = {"usd": 94_000}; for l in [2, 3, 4, 5]: s.ev_level(l)
	wake(); _village(); p.teleport(ground(0, -8)); begin(); s.ev_volume(200); GameState._next_ms = 0; GameState._gated = true; GameState.kills = GameState.boss_at(0); await pause(0.8); say("waiting", {"w": GameState._gated})
	await console(func() -> void:
		await pause(0.5); await point(stage_at(SirenConsole.RING_AT.get_center()), 0.7); say("hover"); await pause(0.9); await tap(); say("ring"); await pause(1.0))

func _build() -> void:
	Economy.bank = {"usd": 5200}; _mood("low"); wake(); for k in 9: if k != 4: _put("wood_wall", -32.0 + k * 8.0, -26.0, 1)
	p.teleport(ground(2, -10)); begin(); _pack(60, -60.0, -95.0, 18.0, [0, 0, 1]); gaze_to(0.0, -0.05, 1.0); await pause(0.6)
	await build("watchtower", Vector3(-6, 0, -17)); await pause(0.3); await build("gatling", Vector3(6, 0, -17)); await pause(0.3); await build("tesla", Vector3(0, 0, -15)); await pause(0.5); done_building(); await pause(1.5)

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

# ---------------------------------------------------------------- somebody who plays

const KEYS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0.75, 0.65), Vector2(-0.75, 0.65), Vector2(0.8, -0.5), Vector2(-0.8, -0.5)]
var _tgt := -1; var _pick := 0.0; var _keys := Vector2.ZERO; var _keys_t := 0.0; var _jump_t := 1.0; var _err := Vector2.ZERO; var _tap := 0.0; var _spot := Vector3.ZERO; var home := Vector3.ZERO; var wide := 0.75; var reach := 34.0; var near_ok := 9.0

## Legs that never rest, eyes that jump from one zombean to the next. One call is one physics step.
##   run: sprint that way instead (a direction on the ground), gun down.  boss: look at that.
func _play_step(run := Vector2.ZERO, boss: BigEnemy = null, fire := true) -> void:
	var dt := 1.0 / 60.0; var me := p.global_position; _keys_t -= dt; _jump_t -= dt; _pick -= dt
	_fence(me)
	if run != Vector2.ZERO:
		p.bot_fire(false); gaze_to(atan2(-run.x, -run.y), -0.03, 0.8); p.bot_move(Vector2(0, -1)); p.bot_hold("sprint", true); return
	p.bot_hold("sprint", false)
	if _keys_t <= 0.0:
		var was := _keys; _keys_t = rng.randf_range(0.45, 0.95)
		# Mostly the other way round: left, right, a step back.
		for q in 5: _keys = KEYS[rng.randi() % KEYS.size()]; if signf(_keys.x) != signf(was.x): break
		var off := Vector2(home.x - me.x, home.z - me.z)
		if off.length() > 11.0: _keys = off.normalized().rotated(p.yaw)
	p.bot_move(_keys)
	if _jump_t <= 0.0: _jump_t = rng.randf_range(1.1, 2.4); p.bot_press("jump")
	var w := p.weapons.current_data(); var at := Vector3.INF
	if boss:
		# Knees, chest, head, a fist: whatever is open.
		if _pick <= 0.0: _pick = rng.randf_range(0.45, 0.8); _spot = Vector3(rng.randf_range(-4.5, 4.5), [-7.0, -1.0, 3.5][rng.randi() % 3], 0)
		at = boss.aim_point() + _spot
	else:
		if _pick <= 0.0 or not h.alive(_tgt): _tgt = _next_one(me, minf(reach, w.range * 0.95)); _pick = rng.randf_range(0.26, 0.5); _err = Vector2(rng.randfn(0, 1), rng.randfn(0, 1)) * 0.022
		if h.alive(_tgt): at = h.pos_of(_tgt) + h.vel_of(_tgt) * 0.06 + Vector3.UP * 0.75
	_err *= 0.93
	if at == Vector3.INF: p.bot_fire(false); return
	gaze(at, 0.42 if boss == null else 0.6); _want += _err
	# Full auto stays down while the view sweeps from one to the next. The others are tapped as fast as they fire.
	var on := fire and off_target() < (0.30 if w.rate > 4.0 else 0.12); _tap -= dt
	if w.rate > 4.0: p.bot_fire(on)
	elif on and _tap <= 0.0: _tap = 1.0 / w.rate + 0.03; p.bot_fire(true)
	elif _tap < 1.0 / w.rate - 0.03: p.bot_fire(false)
## Whoever stands a flick of the wrist away, not whoever is closest: that is how people clear a field.
func _next_one(me: Vector3, far: float) -> int:
	var best := -1; var top := -INF
	for i: int in h.in_radius(me, far, 500):
		var to := h.pos_of(i) - me; var d := Vector2(to.x, to.z).length(); var a := absf(angle_difference(_look.x, atan2(-to.x, -to.z)))
		if a > wide + 0.5 or i == _tgt: continue
		var v := -absf(d - near_ok - 3.0) * 0.10 - absf(a - 0.42) * 2.5 + rng.randf() * 0.8 + (1.5 if d < near_ok + 2.0 else 0.0)
		if v > top: top = v; best = i
	return best
## They come at a pace that leaves room to shoot, and nobody ever fills the lens.
func _fence(me: Vector3) -> void:
	for i: int in h.in_radius(me, near_ok + 9.0):
		var to := h.pos_of(i) - me; var d := Vector2(to.x, to.z).length()
		if d < near_ok - 4.0: h.damage(i, 1e7, 0, HordeManager.Src.PLAYER, 0, 1.0)
		else: h.spd[i] = minf(h.spd[i], lerpf(0.6, 5.0, clampf((d - near_ok - (i * 7 % 10) * 0.8) / 6.0, 0.0, 1.0)))
func _dash(dir: Vector2) -> void: p.dash_cd = 0.0; _keys = dir; _keys_t = 0.5; p.bot_move(dir); p.bot_press("dash")
func _arm(id: String, mk: int) -> void:
	p.weapons.give(id)
	for q in range(1, mk): Game.gadgets.ev_upgraded(Net.my_id(), id, q + 1)
	p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill_all()
func _ready_up(early: bool) -> void:
	_mood(Game.arg("mood", "low" if early else "high")); wake(); p.set_gear("boots", 2 if early else 3); Economy.bank = {"usd": 640 if early else 412_000}; GameState.kills = 212 if early else 388_000; s.level = 1 if early else 5; s.volume = 40 if early else 420
	for n: Node in Game.world.find_children("*", "ObjectivesView", true, false): n.set("visible", false)

## One gun after the other, five seconds each, never standing still.
func _guns() -> void:
	var early := Game.flag("early"); _ready_up(early); _village(); home = ground(0, -50)
	for id: String in Game.arg("guns").split(","):
		h.clear(); _arm(id, 2 if early else 5); var w := DB.weapon(id); var near := w.range < 26.0; near_ok = 6.5 if near else 9.0 if early else 11.0
		p.teleport(ground(rng.randf_range(-8, 8), -50)); _look = Vector2(0.0, -0.04); _want = _look; _turn = Vector2.ZERO; _tgt = -1; _keys_t = 0.0; _jump_t = 1.5
		if early: _pack(110, -62.0 if near else -66.0, -104.0, 20.0, [0, 0, 0, 0, 1])
		else: _pack(1500, -66.0 if near else -76.0, -150.0, 32.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4])
		var end := film_t + 5.6; var t0 := film_t; var dashed := 0; await get_tree().physics_frame; say("gun", {"id": id})
		while film_t < end:
			var t := film_t - t0
			if dashed == 0 and t > 1.9: dashed = 1; _dash(Vector2([1, -1][rng.randi() % 2], 0)); say("dash")
			if dashed == 1 and t > 4.1: dashed = 2; p.bot_press("jump"); say("jump")
			if dashed == 2 and t > 4.35: dashed = 3; _dash(Vector2(-signf(_keys.x) if _keys.x != 0.0 else 1.0, 0.3))
			_play_step(); await get_tree().physics_frame
		p.bot_fire(false)

## Legs first: a sprint, a jump pad, the whole horde from above, a landing, a dash, and round again.
func _move() -> void:
	_ready_up(false); _village(); near_ok = 8.0; wide = 0.9; _arm(Game.arg("guns", "plasmasmgs"), 5); p.teleport(ground(-3, -31)); begin(); home = ground(0, -66); _look = Vector2(0, -0.03); _want = _look
	b.place_free("jump_pad", b.snap(Vector3(0, 0, -48.0), "jump_pad", 0), 0, 2); _pack(1700, -72.0, -150.0, 30.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4]); await pause(0.35)
	var pad: Building = b.of_kind("jump_pad")[0]; say("sprint"); var t0 := film_t
	while film_t < t0 + 3.0 and Vector2(pad.position.x - p.global_position.x, pad.position.z - p.global_position.z).length() > 1.4:
		var d := pad.position - p.global_position; _play_step(Vector2(d.x, d.z)); await get_tree().physics_frame
	say("launch"); p.launch(Vector3(0, 15.5, -3.0)); p.bot_hold("sprint", false); t0 = film_t; p.hover = 1.8; reach = 60.0; var down := false
	while film_t < t0 + 3.4:
		if film_t > t0 + 0.55: p.bot_hold("jump", true)
		if p.is_on_floor() and film_t > t0 + 0.5: down = true; break
		_jump_t = 1.0; _play_step(); p.bot_move(Vector2(sin(film_t * 2.2), 0.15)); await get_tree().physics_frame
	p.bot_hold("jump", false); say("falling"); reach = 34.0; t0 = film_t
	while not down and film_t < t0 + 2.0 and not p.is_on_floor(): _play_step(); await get_tree().physics_frame
	say("landed"); home = p.global_position; Game.fx.shockwave(home, 9.0, Color("ffcf6b"), 0.5); _dash(Vector2(1, 0)); t0 = film_t; var second := false
	while film_t < t0 + 5.0:
		if not second and film_t > t0 + 1.5: second = true; _dash(Vector2(-1, -0.2)); say("dash")
		_play_step(); await get_tree().physics_frame

## They come from everywhere.
func _around() -> void:
	_ready_up(false); near_ok = 9.0; wide = 1.7; reach = 30.0; home = ground(0, -34); p.teleport(home); begin(); _arm(Game.arg("guns", "minigun"), 5)
	for k in 2200: var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(17.0 * 17.0, 66.0 * 66.0)); h.spawn([0, 0, 0, 1, 0, 2, 2, 0, 3, 4][k % 10], sin(a) * d, -34.0 + cos(a) * d, 0, 0)
	await pause(0.6); say("go"); var t0 := film_t; var n := 0
	while film_t < t0 + 7.0:
		if film_t > t0 + 1.2 + n * 1.7: n += 1; _dash(Vector2(1 if n % 2 else -1, 0)); say("dash")
		_play_step(); await get_tree().physics_frame

## The Colossus, on foot.
func _duel() -> void:
	_ready_up(false); _village(); home = ground(0, -56); p.teleport(home); begin(); near_ok = 12.0; _arm(Game.arg("guns", "plasmasmgs"), 5); _pack(700, -112.0, -170.0, 36.0)
	GameState.kills = 1_000_000; Game.bosses.start_finale(); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0); var g: BigEnemy = Game.bosses.active[0]; g.global_position = ground(-2, -88); _mood(Game.arg("mood", "high")); s.volume = 120; say("boss")
	var t0 := film_t; var n := 0
	while film_t < t0 + 10.0:
		var t := film_t - t0
		if n == 0 and t > 1.0: n = 1; g.do_act(&"shock", g.global_position); say("shock")
		if n == 1 and t > 3.4: n = 2; g.do_act(&"slam", p.global_position); say("slam")
		if n == 2 and t > 4.3: n = 3; _dash(Vector2(1, 0.2)); say("dash")
		if n == 3 and t > 6.0: n = 4; g.do_act(&"barrage", p.global_position); say("barrage")
		if n == 4 and t > 7.0: n = 5; _dash(Vector2(-1, 0))
		_play_step(Vector2.ZERO, g); await get_tree().physics_frame

## The camera walks once round the Colossus and the bean who fights him.  --turn=degrees  --secs=
func _orbit() -> void:
	Settings.values["detail"] = int(Game.arg("detail", "3")); _ready_up(false); Game.hud.visible = false; Settings.values["damage_numbers"] = false; var spot := float(Game.arg("at", "-86")); home = ground(0, spot + 22.0); p.teleport(home); begin(); near_ok = 9.0; reach = 26.0; _arm(Game.arg("guns", "minigun"), 5); _clear_set(ground(0, spot), 7.0, 44.0)
	GameState.kills = 1_000_000; Game.bosses.start_finale(); await until(func() -> bool: return not Game.bosses.active.is_empty(), 25.0); var g: BigEnemy = Game.bosses.active[0]; g.global_position = ground(0, spot); h.clear(); _mood(Game.arg("mood", "high")); s.volume = 0
	var hero := FilmHero.new(); hero.loud = 0.2; Game.world.add_child(hero); cam.make_current(); cam.fov = 69.0; var c := g.global_position; var secs := float(Game.arg("secs", "16")); var from := deg_to_rad(float(Game.arg("from", "20"))); var turn := deg_to_rad(float(Game.arg("turn", "360"))); var n := 0; var next := 1.2; var kinds: Array[StringName] = [&"slam", &"shock", &"barrage", &"slam"]
	var lava := Game.flag("lava"); var spill := 0.4; var acts := int(Game.arg("first", "0"))
	await pause(1.0); say("go"); var t0 := film_t; c = g.global_position; var eye := Vector3.ZERO
	while film_t < t0 + secs:
		var t := film_t - t0; var u := t / secs
		var col := g as Colossus
		if Game.flag("angry"): col.phase = 2
		if Game.flag("rocks"): col._spat = 99; col._rage_t = 1e9; col._roar_t = 99.0; col._move_t = 99.0; col._swat_t = 99.0; col._smash_t = 99.0; col._hurl_t = 99.0; next = INF
		if not lava: h.clear()
		elif t < 2.0: for i in HordeManager.MAX: if h.live[i] == 1 and h.variant[i] != HordeManager.LAVA: h.net_drop(i)
		g.hp = g.max_hp * lerpf(0.97, float(Game.arg("left", "0.55")), u); g.global_position.x = 0.0; g.global_position.z = spot
		if lava and t > spill: var deed: StringName = [&"erupt", &"pelt", &"crush"][acts % 3] if Game.flag("rocks") else &"erupt"; acts += 1; spill += 7.0; g._queue.clear(); g.act = &"walk"; g.do_act(deed, p.global_position, col._long(deed) if deed != &"erupt" else 0.0); say(String(deed)); next = t + 6.4
		if t > next: g.do_act(kinds[n % 4], p.global_position); say(kinds[n % 4]); n += 1; next += 3.4; _dash_at = t + 1.3
		if t > _dash_at: _dash_at = INF; _dash(Vector2(1 if n % 2 else -1, 0.2)); say("dash")
		# He keeps his place on the far side of the boss from nobody: the bean runs round him with the camera.
		var a := from + turn * u; home = c + Vector3(sin(a - 0.07), 0, cos(a - 0.07)) * 29.0; _play_step(Vector2.ZERO, null if lava and h.var_counts[5] > 60 else g); c = c.lerp(g.global_position, 0.08)
		var r := 35.0; var at := Terrain.hold(c + Vector3(sin(a), 0, cos(a)) * r, 1.5); at.y = maxf(Game.terrain.height_at(at.x, at.z) + 2.2, c.y + lerpf(3.2, 6.5, 0.5 - 0.5 * cos(u * TAU)))
		# From above and behind the bean: the red on the ground is what this is about.
		if Game.flag("rocks"): at = Terrain.hold(c + Vector3(sin(a), 0, cos(a)) * 47.0, 1.5); at.y = c.y + 15.0
		eye = at if eye == Vector3.ZERO else eye.lerp(at, 0.12); cam.look_at_from_position(eye, c.lerp(p.global_position, 0.15) + Vector3.UP * (11.0 if Game.flag("rocks") else 14.0)); await get_tree().physics_frame
var _dash_at := INF
## Trees and rocks a camera would run into are taken off the set.
func _clear_set(c: Vector3, near: float, far: float) -> void:
	var n := 0
	for q: MultiMeshInstance3D in Game.world.find_children("*", "MultiMeshInstance3D", true, false):
		if q.multimesh == null or q.multimesh.transform_format != MultiMesh.TRANSFORM_3D or q.multimesh.mesh == null or q.multimesh.mesh.get_aabb().size.y < 0.9 or q.multimesh.instance_count > 3000: continue
		for i in q.multimesh.instance_count:
			var t := q.multimesh.get_instance_transform(i); var at := q.global_transform * t.origin; var d := Vector2(at.x - c.x, at.z - c.z).length()
			if d > near and d < far: q.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), t.origin - Vector3.UP * 50.0)); n += 1
	for r: Node3D in Game.world.find_children("Rim", "MeshInstance3D", true, false):
		var at := r.global_position; if Vector2(at.x - c.x, at.z - c.z).length() < far + 6.0: (r.get_parent() as Node3D).visible = false
	say("cleared", {"n": n})

## The same dance seen by the drone.
func _above() -> void:
	_ready_up(false); Game.hud.visible = false; var ring := not Terrain.canyon(); Settings.values["damage_numbers"] = false; var at := ground(0, -40 if ring else -72); near_ok = 9.0; wide = 2.2; reach = 26.0; home = at; p.teleport(at); begin(); _arm(Game.arg("guns", "minigun"), 5)
	var hero := FilmHero.new(); hero.loud = 0.26; Game.world.add_child(hero); cam.make_current(); cam.fov = 50.0
	for k in 4200: var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(15.0 * 15.0, 78.0 * 78.0)); h.spawn(MIX[k % 13], clampf(sin(a) * d, -46, 46), at.z + cos(a) * d, 0, 0)
	var lamp := OmniLight3D.new(); lamp.light_color = Color("ffcf6b"); lamp.light_energy = 4.0; lamp.omni_range = 14.0; lamp.position.y = 5.0; hero.add_child(lamp)
	var c := at; var dash := 1.0; await pause(0.3); say("go"); var n := 60 * 9
	for k in n:
		var u := k / float(n); if k / 60.0 > dash: dash += rng.randf_range(1.2, 2.0); _dash(KEYS[rng.randi() % KEYS.size()])
		_play_step(); c = c.lerp(p.global_position, 0.05); var y := 17.0 * pow(3.4, smoothstep(0.1, 1.0, u)); cam.look_at_from_position(Vector3(c.x, c.y + y, c.z + y * 0.34), c + Vector3(0, 0, -1.5), Vector3.FORWARD); await get_tree().physics_frame

## Home from a walk, before it all starts.
func _stroll() -> void:
	Game.hud.visible = false; _mood("relax"); _village(); for q: Array in [["watchtower", -28, -14], ["watchtower", 28, -14]]: _put(q[0], q[1], q[2])
	for n: Node in Game.world.find_children("*", "ObjectivesView", true, false): n.set("visible", false)
	var hero := FilmHero.new(); Game.world.add_child(hero); cam.make_current(); cam.fov = 40.0; p.teleport(ground(4, -66)); begin(); _free = true; await steps(10); say("go"); var hop := 1.7
	for k in 60 * 6:
		var u := k / 360.0; var yaw := PI + 0.12 + sin(k * 0.02) * 0.10; p.bot_look(yaw, 0.03); p.bot_move(Vector2(0, -0.62)); if k / 60.0 > hop: hop += 2.1; p.bot_press("jump")
		var q := p.global_position; cam.look_at_from_position(ground(q.x + lerpf(-1.6, 1.4, u), q.z - 7.5) + Vector3.UP * lerpf(1.5, 2.1, u), q + Vector3(0, 1.5, 6.0)); await get_tree().physics_frame

## Four friends on the move: a charge, then everybody for himself.
func _team() -> void:
	Game.hud.visible = false; _ready_up(false); cam.make_current(); p.teleport(ground(0, 30)); var who: Array[RemotePlayer] = []; var arms := ["minigun", "plasmasmgs", "rocketpod", "pulsedmr"]; var z := -46.0
	var pos: Array[Vector3] = []; var vel: Array[Vector3] = []; var keys: Array[Vector2] = []; var kt := [0.0, 0.0, 0.0, 0.0]; var jt := [1.5, 0.9, 2.2, 1.2]; var yaw := [0.0, 0.0, 0.0, 0.0]; var tgt := [-1, -1, -1, -1]; var tt := [0.0, 0.0, 0.0, 0.0]; var shots := [0, 0, 0, 0]; var gap := [0.0, 0.1, 0.2, 0.3]
	for k in 4: var r := RemotePlayer.new(); r.peer = k + 20; Game.world.add_child(r); r.dress_as(["Ada", "Bo", "Cy", "Dot"][k], k + 1); r._plate.visible = false; who.append(r); pos.append(ground(-4.5 + k * 3.0, z + [0.0, 1.6, 0.6, 2.2][k])); vel.append(Vector3.ZERO); keys.append(Vector2(0, -1))
	_pack(2600, -84.0, -150.0, 34.0, [0, 0, 0, 0, 1, 0, 0, 2, 2, 0, 3, 4]); var focus := Vector3(0, 1.4, z); var n := 60 * 9; near_ok = 9.0
	for k in n:
		var t := k / 60.0; var dt := 1.0 / 60.0; var charge := t < 2.4; var mid := Vector3.ZERO
		for q in 4:
			kt[q] -= dt; jt[q] -= dt; tt[q] -= dt; gap[q] -= dt; var at := pos[q]
			if not charge and kt[q] <= 0.0:
				kt[q] = rng.randf_range(0.5, 1.1); keys[q] = Vector2(-signf(keys[q].x) if keys[q].x != 0.0 else [-1.0, 1.0][q % 2], rng.randf_range(-0.5, 0.7))
				var off := Vector2(-4.5 + q * 3.0 - at.x, z - 20.0 - at.z); if off.length() > 3.2: keys[q] = off.normalized()
			if tt[q] <= 0.0 or not h.alive(tgt[q]): tt[q] = rng.randf_range(0.4, 0.9); tgt[q] = h.find_target(at + Vector3(rng.randf_range(-10, 10), 0, -rng.randf_range(10.0, 20.0)), 12.0)
			var want: float = 0.0
			if h.alive(tgt[q]): var to := h.pos_of(tgt[q]) - at; want = atan2(-to.x, -to.z)
			yaw[q] = lerp_angle(yaw[q], want if not charge else sin(t * 2.0 + q) * 0.12, 1.0 - exp(-14.0 * dt))
			var go := Vector3(keys[q].x, 0, keys[q].y).limit_length(1.0) * (8.6 if charge else 5.8); var air := at.y > Game.terrain.height_at(at.x, at.z) + 0.04
			vel[q] = Vector3(move_toward(vel[q].x, go.x, 60.0 * dt), vel[q].y, move_toward(vel[q].z, go.z, 60.0 * dt))
			if jt[q] <= 0.0 and not air: jt[q] = rng.randf_range(1.1, 2.3); vel[q].y = 7.35
			elif air: vel[q].y -= 23.0 * dt
			at += vel[q] * dt; var floor_y: float = Game.terrain.height_at(at.x, at.z); if at.y <= floor_y or (not air and vel[q].y <= 0.0): at.y = floor_y; vel[q].y = maxf(vel[q].y, 0.0)
			pos[q] = at; mid += at * 0.25; _fence(at)
			if t > 1.2 and h.alive(tgt[q]) and absf(angle_difference(yaw[q], want)) < 0.2 and gap[q] <= 0.0:
				gap[q] = [0.066, 0.09, 0.55, 0.22][q]; shots[q] += 1; var hit := h.pos_of(tgt[q])
				if q == 2: Game.fx.explosion(hit, 4.5)
				for i: int in h.in_radius(hit, [1.5, 1.6, 4.5, 2.0][q]): h.damage(i, 1e6, 0, HordeManager.Src.PLAYER)
			if k % 3 == 0: who[q].push_state(k / 3 + 1, at, yaw[q], -0.04, arms[q], (RunSync.F_AIR if air else 0) | (RunSync.F_SPRINT if charge else 0), 1.0, 100, shots[q] & 255)
		# The camera runs with them, a little late and never quite level.
		focus = focus.lerp(mid + Vector3(0, 1.5, 0), 0.07); cam.fov = 52.0; var eye := focus + Vector3(sin(t * 0.55) * 3.6, 1.5 + sin(t * 1.3) * 0.25, 7.6); eye.y = maxf(eye.y, Game.terrain.height_at(eye.x, eye.z) + 1.0)
		cam.look_at_from_position(eye, focus + Vector3(0, 0.6, -7.0)); await steps(1)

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

func _tree() -> void:
	Talents.load_data(); var g := {}
	for t in Talents.all: if t.branch in ["trunk", "fire", "storm", "gunner"] or (t.branch in ["frost", "earth", "wind"] and hash(t.id) % 3 > 0): g[t.id] = int(t.ranks) if hash(t.id) % 4 else 1
	Platform.local.garden = {"seeds": 214, "planted": Talents._rooted(g), "given": {}, "shape": Talents.SHAPE}
	main.menu.go("talents"); await pause(0.8); var page: TalentPage = main.menu._page.get_child(0); page.fly("fire"); page.want = 1.0; await pause(1.4)
	say("near"); await pause(0.7); say("storm"); page.fly("storm"); await pause(1.3); say("all"); page.fly(""); await pause(3.0)
