extends "res://scripts/tests/test_crew_net.gd"
## A whole Colossus fight by two players in one run, the host through its own eyes, the friend from above. Both windows film
## themselves in real time (DuoRec); tools/film_duo.py puts them together. The players are scripted with the faults of people:
## they react late, swing past what they aim at, tremble, let go of the trigger, pick the wrong target and miss dodges.
##   NOSLOT pair as in tools/pair_test.sh, windowed, --out=C:/... (one folder, each role gets its own in it)
const REACT := 0.22                            ## seconds a hand is behind the eye
var x: Colossus; var me := 0.0; var rec: DuoRec
var _seen: Array = []                          ## [time, wanted angle or pixel], read REACT later
var _at := Vector2.ZERO; var _av := Vector2.ZERO ## aim and its speed: radians in first person, pixels from above
var _err := Vector2.ZERO; var _err_to := Vector2.ZERO; var _err_t := 0.0; var _shiver := Vector2.ZERO
var _pick := 0; var _pick_t := 0.0; var _mob := -1; var _burst := 0.0; var _rest := 0.0; var _keys := Vector2.ZERO; var _keys_t := 0.0; var _gun_t := 9.0; var _gun := 0
var _on := ""; var _next_on := ""; var _slot := 0.0; var _slot_t := 0.0; var _fear := 0.0; var _blind := false; var _downs := 0; var _was := false; var _t := 0.0; var _off := 0.0; var _n := 0; var _shots := 0
const GUNS := {true: ["laserchain", "sniper", "laserchain", "plasmasmgs"], false: ["plasmasmgs", "laserchain", "laserchain", "sniper"]}

func play() -> void:
	host = Game.arg("role", "host") == "host"; seed(11 if host else 29); await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(77, 100_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in"); _dress(); await meet("dressed")
	if host:
		for q: Array in [["gatling", -9, -26], ["frost", 9, -26], ["watchtower", -15, -24], ["tesla", 16, -23], ["gatling", 4, -27], ["ammo_crate", 0, -27]]: b.place_free(q[0], ground(q[1], q[2]), 0, 2)
	else: p.top.set_on(true)
	p.teleport(ground(-4 if host else 5, -36)); p.bot_look(0.0, 0.0); p.set_cursor(get_viewport().get_visible_rect().size * Vector2(0.5, 0.3)); await wait(1.5); await meet("set")
	rec = DuoRec.new(); add_child(rec); rec.begin(Game.arg("out") + ("/fps" if host else "/top"))
	if host: Game.bosses.start_finale()
	check(await soon(func() -> bool: return Game.bosses.colossus != null, 40.0), "the Colossus comes")
	x = Game.bosses.colossus; print("MARK rise %.3f, health %.0f" % [Time.get_unix_time_from_system(), x.max_hp]); _at = Vector2(p.yaw, p.pitch) if not p.from_top() else p._cursor
	var log_t := 0.0
	while is_instance_valid(x) and not x.dead and _t < float(Game.arg("most", "330")):
		await get_tree().physics_frame; var dt := get_physics_process_delta_time(); _t += dt; _play(dt); log_t -= dt
		if log_t <= 0.0: log_t = 5.0; print("AT %.0f boss %.1f%% hp %.0f/%.0f downs %d gap %.0f sees %s act %s fps %.0f aim off %.1f" % [_t, 100.0 * x.hp / x.max_hp, p.hp, p.max_hp, _downs, x.global_position.distance_to(p.global_position), x.notices(p.global_position), x.act, Engine.get_frames_per_second(), _off / maxf(_n, 1)]); _off = 0.0; _n = 0
	print("MARK end %.3f after %.1f s, dead %s, downs %d" % [Time.get_unix_time_from_system(), _t, not is_instance_valid(x) or x.dead, _downs])
	p.bot_fire(false); p.bot_move(Vector2.ZERO); await wait(9.0); await rec.end(); await meet("bye"); await wait(0.5)

func _dress() -> void:
	var o := Game.boons; GameState.goal = 100_000; Economy.bank = {"usd": 50_000}; GameState.xp = float(Boons.need(30)); o.level = 30
	var list: Array = []
	for k in 29 * Boons.PER_LEVEL: list.append(["dmg", "hp", "rate", "hp", "speed"][k % 5])
	for id: int in Game.players:
		var l: Dictionary = g.loadout(id); l["stats"] = list.duplicate()
		for w: String in ["laserchain", "sniper", "plasmasmgs"]:
			if not w in l.weapons: l.weapons.append(w)
	for s: String in ["vest", "boots"]: p.gear[s] = 3
	p.stats.assign(list); o._sum()
	for w: String in ["laserchain", "sniper", "plasmasmgs"]:
		p.weapons.give(w)
		if host: for id: int in Game.players: for k in range(2, 6): Net.broadcast(&"gadgets", &"ev_upgraded", [id, w, k])
	p.max_hp = p._max_hp(); p.hp = p.max_hp; _switch(0)
func _switch(k: int) -> void: _gun = k; var id: String = GUNS[host][k % 4]; p.weapons.equip(DB.weapon(id).slot, id)

func _play(dt: float) -> void:
	if p.downed:
		if not _was: _was = true; _downs += 1
		p.bot_move(Vector2.ZERO); p.bot_fire(int(_t * 60.0) % 9 < 4 and p.dead); return
	_was = false; _look(dt); _walk(dt)

# ---------------------------------------------------------------- hands

func _look(dt: float) -> void:
	_pick_t -= dt
	if _pick_t <= 0.0:
		_pick_t = randf_range(0.7, 2.2); _pick = randi(); _mob = -1
		var close: Array = h.in_radius(p.global_position, 13.0, 40)
		# Mostly what is in front of the eyes. What bites from behind gets noticed now and then.
		if not p.from_top() and randf() < 0.85: close = close.filter(func(i: int) -> bool: var d := h.pos_of(i) - p.global_position; return absf(angle_difference(p.yaw, atan2(-d.x, -d.z))) < 0.7)
		if close.size() > 5 and randf() < 0.65 or not close.is_empty() and randf() < 0.2: _mob = close[randi() % close.size()]; _pick_t = randf_range(0.35, 0.8)
	var at := x.aim_point(); var weak := x.weak_points()
	if h.alive(_mob): at = h.pos_of(_mob)
	elif not weak.is_empty() and _pick % 9 != 0:
		# Stays on the spot it is on while that glows; a better one, or a whim, moves it on.
		var best := 0.0
		for w in weak:
			var v := float(w.mult) + (0.8 if w.name == _on else 0.0) + float((hash(w.name) + _pick) % 7) * 0.12
			if v > best: best = v; at = w.pos; _next_on = w.name
		_on = _next_on
	var top := p.from_top(); var size := get_viewport().get_visible_rect().size; var unit := size.y / 1080.0; var want := _at
	if top:
		if not p.camera.is_position_behind(at): want = p.camera.unproject_position(at).clamp(Vector2(40, 40), size - Vector2(40, 40))
	else:
		var to := at - p.eye_pos(); want = Vector2(_at.x + angle_difference(_at.x, atan2(-to.x, -to.z)), atan2(to.y, Vector2(to.x, to.z).length()))
	# A person aims at where it was a moment ago, a little beside it, and corrects now and then.
	_seen.append([_t, want]); while _seen.size() > 1 and float(_seen[1][0]) <= _t - REACT: _seen.pop_front()
	_err_t -= dt; var moving := Vector2(p.velocity.x, p.velocity.z).length() / 8.0
	if _err_t <= 0.0: _err_t = randf_range(0.25, 0.9); _err_to = Vector2(randfn(0, 1), randfn(0, 0.8)) * (1.0 + moving * 0.8) * (26.0 * unit if top else deg_to_rad(1.25))
	_err = _err.lerp(_err_to, 1.0 - exp(-7.0 * dt)); _shiver = _shiver * exp(-14.0 * dt) + Vector2(randfn(0, 1), randfn(0, 1)) * sqrt(dt) * (26.0 * unit if top else deg_to_rad(1.1))
	var goal: Vector2 = _seen[0][1] + _err; var gap := goal - _at
	_av += (gap * 95.0 - _av * 12.5) * dt; _av = _av.limit_length(3800.0 * unit if top else deg_to_rad(420.0)); _at += _av * dt
	if top: _at = _at.clamp(Vector2(10, 10), size - Vector2(10, 10)); p.set_cursor(_at + _shiver)
	else: _at.y = clampf(_at.y, -1.2, 1.4); p.bot_look(_at.x + _shiver.x, _at.y + _shiver.y)
	var miss := (want - _at).length() / (unit if top else deg_to_rad(1.0)); _off += miss; _n += 1
	# The finger: long bursts with little rests, and it lets go while the hand is still swinging over.
	_gun_t -= dt
	if _gun_t <= 0.0: _gun_t = randf_range(8.0, 17.0); _switch(_gun + 1); _rest = randf_range(0.2, 0.5)
	if _rest > 0.0: _rest -= dt
	else: _burst -= dt; if _burst <= 0.0: _burst = randf_range(1.2, 3.8); _rest = randf_range(0.12, 0.6)
	var w := DB.weapon(p.weapons.current_id()); var click := w.mode in ["auto", "spray"] or int(_t * 60.0) % 16 < 6
	p.bot_fire(_rest <= 0.0 and click and miss < (150.0 if top else 11.0))
	if p.weapons.current_id() == "sniper" and not top: p.bot_hold("alt_fire", not h.alive(_mob) and p.global_position.distance_to(x.global_position) > 27.0 and fmod(_t, 7.0) < 4.5)
	else: p.bot_hold("alt_fire", false)

# ---------------------------------------------------------------- feet

func _walk(dt: float) -> void:
	var here := Vector2(p.global_position.x, p.global_position.z); var him := Vector2(x.global_position.x, x.global_position.z); var f := x.forward(); var front := Vector2(f.x, f.z).normalized()
	_slot_t -= dt
	if _slot_t <= 0.0: _slot_t = randf_range(1.6, 4.0); _slot = randf_range(0.08, 0.42) * (-1.0 if host else 1.0)
	var spot := him + front.rotated(_slot) * (34.0 if host else 30.0); var go := spot - here
	# A friend on the ground comes first, if it is not too far.
	var f2 := mate(); var help := false
	if f2 and f2.downed and not f2.dead: var d := Vector2(f2.global_position.x, f2.global_position.z) - here; if d.length() < 45.0: go = d; help = d.length() < 2.0
	p.bot_hold("interact", help)
	if help: go = Vector2.ZERO
	var reds := get_tree().root.find_children("*", "GroundWarn", true, false).filter(func(q: GroundWarn) -> bool: return q.visible and q.to_leave() and q.left() < 2.0)
	if reds.any(func(q: GroundWarn) -> bool: return q.covers(here, 0.5)):
		if _fear == 0.0: _blind = randf() < 0.14
		_fear += dt
		if _fear > 0.32 and not _blind:
			for k in 112:
				var q := here + Vector2.from_angle(k * TAU / 16.0) * (1.5 + 1.5 * (k / 16))
				if reds.any(func(z: GroundWarn) -> bool: return z.covers(q, 0.7)) or q.distance_to(him) < 9.0: continue
				go = (q - here).normalized() * 20.0; _keys_t = minf(_keys_t, 0.05)
				if q.distance_to(here) > 4.5 and _fear < 0.36 and randf() < 0.7: p.bot_press("dash")
				break
	else: _fear = 0.0
	for r in x._rings:
		var d := here.distance_to(Vector2(r.at.x, r.at.z)) - float(r.r)
		if d > 0.0 and d < float(r.v) * 0.2 and p.is_on_floor() and randf() < 0.3: p.bot_press("jump")
	_keys_t -= dt
	if _keys_t <= 0.0:
		_keys_t = randf_range(0.16, 0.5); var turn := go.rotated(p.facing())
		# Close enough: strafe about instead of standing still. Eight directions, as on a keyboard.
		if go.length() < 5.0 and not help and here.distance_to(him) > 24.0: turn = Vector2([-1.0, 1.0, -1.0, 1.0, 0.0][randi() % 5], [0.0, 0.0, -0.5, 0.5][randi() % 4]); _keys_t = randf_range(0.3, 0.9)
		_keys = Vector2.ZERO if turn.length() < 0.2 else Vector2.from_angle(snappedf(turn.angle(), PI / 4.0))
	p.bot_move(_keys); p.bot_hold("sprint", go.length() > 9.0 or here.distance_to(him) < 20.0)
