extends "res://scripts/tests/view_top.gd"
## Films the game from above, played by a script that keeps moving and leaves the painted ground. --clip=crowd | hulk | colossus
##   tools/gd.sh <box> res://scripts/tests/film_top.tscn --resolution 1280x720 --fixed-fps 60 --write-movie C:/.../x.avi -- --test --map=canyon --clip=crowd
var cur := Vector2(640, 260); var way := 1.0; var tick := 0
func play() -> void:
	await fresh(100_000); rich(); Game.hud.guide.skip(); hall().hp = 1e9
	for s: String in ["vest", "boots"]: p.gear[s] = 3
	GameState.xp = float(Boons.need(12)); Game.boons.level = 12; p.max_hp = p._max_hp(); p.hp = p.max_hp
	for q: Array in [["gatling", -9, -26], ["frost", 9, -26], ["watchtower", -15, -24], ["tesla", 16, -23]]: b.place_free(q[0], ground(q[1], q[2]), 0, 2)
	p.teleport(ground(0, -36)); p.top.set_on(true); await secs(0.5)
	match Game.arg("clip"):
		"crowd": await _clip_crowd()
		"hulk": await secs(5.0); give("carbine", 2); wake(); Game.bosses.spawn_miniboss("hulk", ground(0, -72), 30.0); await secs(2.2); await _clip_boss(15.0)
		_: give("laserchain", 5); p.teleport(ground(0, -40)); Game.bosses.start_finale(); await until(func() -> bool: return Game.bosses.colossus != null, 20.0); Game.bosses.colossus.global_position = ground(0, -128); print("MARK %.2f" % (Engine.get_process_frames() / 60.0)); await _clip_boss(27.0)
	print("END %.2f" % (Engine.get_process_frames() / 60.0))
## One tick: the pointer glides to a place, the bean goes where it is safe.
func act(at: Vector3, goal: Vector3, fire: bool) -> void:
	tick += 1; p.hp = maxf(p.hp, p.max_hp * 0.35); p.weapons.refill()
	if p.from_top():
		if not p.camera.is_position_behind(at): cur = cur.lerp(p.camera.unproject_position(at), 0.13); p.set_cursor(cur)
	else:
		var to := at - p.eye_pos(); p.bot_look(lerp_angle(p.yaw, atan2(-to.x, -to.z), 0.12), lerpf(p.pitch, atan2(to.y, Vector2(to.x, to.z).length()), 0.12))
	var here := Vector2(p.global_position.x, p.global_position.z); var reds := get_tree().root.find_children("*", "GroundWarn", true, false).filter(func(g: GroundWarn) -> bool: return g.visible and g.to_leave() and g.left() < 1.8)
	if reds.any(func(g: GroundWarn) -> bool: return g.covers(here, 0.8)):
		for k in 96:
			var q := here + Vector2.from_angle(k * TAU / 16.0) * (1.2 + 1.4 * (k / 16))
			if not reds.any(func(g: GroundWarn) -> bool: return g.covers(q, 0.8)):
				goal = Vector3(q.x - here.x, 0, q.y - here.y).normalized()
				if q.distance_to(here) > 4.0: p.bot_press("dash")
				break
	p.bot_move(Vector2(goal.x, goal.z).limit_length(1.0).rotated(p.facing())); p.bot_fire(fire and (DB.weapon(p.weapons.current_id()).mode in ["auto", "spray"] or tick % 8 < 4)); await get_tree().physics_frame
func _clip_crowd() -> void:
	await secs(5.0); wake(); give("flamethrower", 1); give("sniper", 1); give("carbine", 2); for k in 60: h.spawn([0, 0, 1, 2][k % 4], randf_range(-18, 18), randf_range(-62, -52))
	var guns := ["carbine", "flamethrower", "sniper", "carbine"]; print("MARK %.2f" % (Engine.get_process_frames() / 60.0))
	for f in 60 * 20:
		if f % 24 == 0 and h.alive_count < 170: for k in 12: h.spawn([0, 0, 0, 1, 1, 2, 3][randi() % 7], randf_range(-20, 20), randf_range(-70, -62))
		if f % 300 == 0: var id: String = guns[f / 300]; p.weapons.equip(DB.weapon(id).slot, id)
		if f == 60 * 16: p.top.set_on(false); p.bot_look(0.0, -0.05)
		if f == 60 * 19: p.top.set_on(true)
		var i := h.find_target(p.global_position, 22.0, 0.0); var at := h.pos_of(i) if h.alive(i) else ground(sin(f / 60.0) * 8.0, -52)
		var near := h.in_radius(p.global_position, 7.0, 6).size(); var home := ground(sin(f / 80.0) * 9.0, -36.0) - p.global_position
		await act(at, home.limit_length(1.0) if near < 3 else Vector3(sin(f / 50.0), 0, 0.8), h.alive(i))
func _clip_boss(t: float) -> void:
	var x: BigEnemy = Game.bosses.colossus if Game.bosses.colossus else Game.bosses.active[-1]
	if x is not Colossus: print("MARK %.2f" % (Engine.get_process_frames() / 60.0))
	for f in int(t * 60.0):
		if not is_instance_valid(x) or x.dead: await steps(1); continue
		if f % 200 == 0: way = -way
		var w := x.weak_points(); var at: Vector3 = w[(f / 150) % w.size()].pos if not w.is_empty() else x.aim_point()
		if f % 240 > 180: var i := h.find_target(p.global_position, 16.0, 0.0); if h.alive(i): at = h.pos_of(i)
		var from := p.global_position - x.global_position; from.y = 0.0; var want := (28.0 if x is Colossus else 17.0) - from.length()
		var goal := from.normalized() * want * 0.2 + from.normalized().cross(Vector3.UP) * way * 0.8
		if x is not Colossus and p.global_position.z < -54.0: goal.z = 1.0
		if absf(p.global_position.x) > (24.0 if x is Colossus else 14.0): goal.x = -signf(p.global_position.x)
		if x is Colossus: for g in x._rings: var d := Vector2(p.global_position.x - g.at.x, p.global_position.z - g.at.z).length() - float(g.r); if d > 0.0 and d < float(g.v) * 0.28: p.bot_press("jump")
		await act(at, goal, true)
