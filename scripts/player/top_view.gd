class_name TopView extends Node
## Trial (branch test/top-down): the same game seen from above. V switches. Only this machine's camera, controls and aiming change;
## friends and the host see a bean that stands, looks and shoots like any other, so both views play together.
## The mouse is a pointer on the ground, the bean turns to it, and shots go where it points. No headshots from up here.
const HIGH := 23.0; const BACK := 9.5; const TILT := -0.92; const FOV := 52.0
## A mini-boss close by lifts the view this much of the way to the one below.
const MINI := 0.45; const MINI_NEAR := 75.0
## With the Colossus near: higher than he is, behind the bean as seen from him, tipped up so all of him is in the picture.
const BIG_HIGH := 32.0; const BIG_BACK := 26.0; const BIG_TILT := -0.50; const BIG_FOV := 66.0; const BIG_NEAR := 125.0
## The pointer catches a glowing weak spot from this far off, in pixels at 720 lines.
const CATCH := 46.0

var on := false
var player: PlayerController
var heading := 0.0                ## where the top of the screen points
var target := Vector3.ZERO        ## what the pointer is on
var caught := ""                  ## the weak spot it caught, if any
var _lead := Vector3.ZERO; var _big := 0.0; var _home := 0.0
var body: TopBody

func _ready() -> void:
	player = get_parent(); _home = 0.0 if Terrain.canyon() else player.yaw
	player.weapons.fired.connect(func(_id: String) -> void: if on and body: body.kick())
	if Game.flag("top"): set_on.call_deferred(true)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V and not player.input_blocked() and not player.build_mode: set_on(not on); get_viewport().set_input_as_handled()

func set_on(k: bool) -> void:
	if k == on: return
	on = k; player._mouse_dirty = true; player._cursor = get_viewport().get_visible_rect().size * Vector2(0.5, 0.35)
	if on:
		heading = _home; _lead = Vector3.ZERO
		if body == null: body = TopBody.new(); body.player = player; body.peer = player.peer; body.top_level = true; player.add_child(body); body.dress_as("", int(Settings.get_v("hand_color")))
	else: player.pitch = 0.0
	if body: body.visible = on
	if Game.hud: Game.hud.toast("Seen from above. V goes back" if on else "Through your own eyes. V goes up", Color("ffc93c"))

func giant() -> BigEnemy:
	var c: Colossus = Game.bosses.colossus if Game.bosses else null
	return c if c and is_instance_valid(c) and not c.dead and c.is_inside_tree() and c.global_position.distance_to(player.global_position) < BIG_NEAR + 25.0 * _big else null

## The nearest mini-boss close enough to matter.
func _mini() -> BigEnemy:
	if Game.bosses == null: return null
	var best: BigEnemy = null; var near := MINI_NEAR + 15.0 * _big
	for b: BigEnemy in Game.bosses.active:
		if not is_instance_valid(b) or b.dead: continue
		var d := b.global_position.distance_to(player.global_position)
		if d < near: near = d; best = b
	return best

## Every rendered frame: where the camera hangs.
func frame(at: Vector3, dt: float) -> Transform3D:
	var c := giant(); var m: BigEnemy = null if c else _mini(); _big = move_toward(_big, 1.0 if c else MINI if m else 0.0, dt / 1.6)
	var want := _home
	if c:
		var d := c.global_position - at; want = atan2(-d.x, -d.z)
		if Vector2(d.x, d.z).length() < 14.0: want = heading  # Right under him it would spin.
	# The screen turns slowly, or walking around him would feel like a carousel.
	heading += clampf(angle_difference(heading, want), -1.1 * dt, 1.1 * dt)
	var e := smoothstep(0.0, 1.0, _big); var size := get_viewport().get_visible_rect().size
	var off := ((player._cursor - size * 0.5) / (size.y * 0.5)).limit_length(1.4) * lerpf(3.5, 9.0, player.weapons.aim)
	var lead := Vector3(off.x, 0, off.y) * (1.0 - e * 0.7)
	# A boss that has run past you, or off to a side, stays in the picture: the view slides his way. Ahead there is room already.
	if m: var q := Basis(Vector3.UP, -heading) * (m.global_position - at); lead += Vector3(signf(q.x) * clampf(absf(q.x) - 18.0, 0.0, 12.0), 0, clampf(q.z + 1.0, 0.0, 14.0))
	_lead = _lead.lerp(Basis(Vector3.UP, heading) * lead, 1.0 - exp(-6.0 * dt))
	var pos := at + _lead + Basis(Vector3.UP, heading) * Vector3(0, lerpf(HIGH, BIG_HIGH, e), lerpf(BACK, BIG_BACK, e))
	if Game.terrain: pos.y = maxf(pos.y, Game.terrain.height_at(pos.x, pos.z) + 5.0)
	# Drawn larger than it is, more so from far away. What it bumps into and what hits it stay the same.
	if body: body.scale = Vector3.ONE * lerpf(1.3, 2.0, e)
	return Transform3D(Basis.from_euler(Vector3(lerpf(TILT, BIG_TILT, e), heading, 0)), pos)
func fov() -> float: return lerpf(FOV, BIG_FOV, smoothstep(0.0, 1.0, _big))

## Every tick: turn the bean to what the pointer is on.
func aim() -> void:
	if not on or player.overhead or player.build_mode or player.input_blocked() or not player.can_act() or Game.horde == null: return
	var cam := player.camera; var c := player._cursor; var from := cam.project_ray_origin(c); var dir := cam.project_ray_normal(c); var hd := Game.horde
	caught = ""; var best := CATCH * get_viewport().get_visible_rect().size.y / 720.0; var hit := false
	for b in hd.bigs:
		if b == null or b.dead or b.buried or b.global_position.z <= hd.veil_z: continue
		for w in b.weak_points():
			if cam.is_position_behind(w.pos): continue
			var d := cam.unproject_position(w.pos).distance_to(c)
			if d < best: best = d; target = w.pos; caught = w.name; hit = true
	if not hit:
		for q in hd.raycast(from, dir, 220.0, 3, 0.45):
			target = q.pos if q.id < 0 else hd.pos_of(q.id); hit = true; break
	if not hit:
		var g := player.ray(from, from + dir * 260.0, 1); var at: Vector3 = g.position if not g.is_empty() else from + dir * 60.0
		target = at + Vector3.UP * 1.1; var near := 1.8
		for i in hd.in_radius(at, near, 10):
			var d := hd.pos_of(i).distance_to(target)
			if d < near: near = d; target = hd.pos_of(i)
	var to := target - player.eye_pos(); var flat := Vector2(to.x, to.z).length()
	if flat < 0.6: return
	player.yaw = atan2(-to.x, -to.z); player.pitch = clampf(atan2(to.y, flat), -1.2, 1.4); player.rotation.y = player.yaw

## What is thrown or lobbed comes down on the pointer.
func arc(from: Vector3, speed: float, most := 60.0) -> Vector3:
	var to := target - from; var flat := Vector2(to.x, to.z).length(); var t := clampf(flat / maxf(speed * 0.8, 1.0), 0.35, 1.6)
	return (Vector3(to.x, to.y, to.z) / t + Vector3.UP * GadgetSystem.GRAV * t * 0.5).limit_length(most)
func muzzle(left: bool) -> Vector3: return body.muzzle(left) if body else player.eye_pos()

## Your own bean, the one your friends always saw.
class TopBody extends RemotePlayer:
	var player: PlayerController
	func _ready() -> void:
		super(); visible = true; _plate.visible = false
		for c in get_children(): if c is AnimatableBody3D: c.queue_free()
	func _physics_process(_dt: float) -> void: pass
	func _process(dt: float) -> void:
		if not visible: return
		global_position = player._prev.lerp(player._cur, Engine.get_physics_interpolation_fraction()); rotation.y = player.yaw; pitch = player.pitch
		velocity = player.velocity; weapon_id = player.weapons.current_id(); hp = player.hp; max_hp = player.max_hp; downed = player.downed; dead = player.dead
		_flags = (0 if player.is_on_floor() else RunSync.F_AIR) | (RunSync.F_BUILD if player.build_mode else 0)
		_animate(minf(dt, 0.1)); _model.visible = not dead; _plate.visible = false
	func kick() -> void:
		var w := player.weapons.current_data(); _fire_t = 0.35; _recoil = minf(1.0, _recoil + (0.9 if w and w.rate < 3.0 else 0.35))
	func muzzle(left: bool) -> Vector3:
		var g := _gun2 if left and _gun2 else _gun; var m := (g.find_child("Muzzle", true, false) as Node3D) if g else null
		return m.global_position if m else global_position + Vector3.UP * 1.1 - global_basis.z * 0.8
