class_name PlayerController extends CharacterBody3D
## Local first-person player: movement, camera, health, interactions and build-mode input.
## The body turns with yaw; the camera is top level and interpolated so any refresh rate is smooth.
signal hurt(amount: float, from: Vector3)
signal downed_changed(downed: bool)
signal loadout_changed
signal build_mode_changed(on: bool)

const EYE := 1.6
const EYE_DOWN := 0.55
const WALK := 5.6
const SPRINT := 8.6
const ACCEL := 78.0
const FRICTION := 62.0
const AIR_ACCEL := 26.0
const GRAV_UP := 20.0
const GRAV_DOWN := 27.0
## 1.35 m apex: a level 1 wood wall is 1.1 m.
const JUMP_V := 7.35
const COYOTE := 0.11
const JUMP_BUFFER := 0.13
const STEP := 0.45
const DASH_CD := 4.0
const DASH_TIME := 0.17
const DASH_SPEED := 27.0
## Nobody gets a grip on a dashing player for this long, and whoever stands this close is shoved aside.
const DASH_SLIP := 0.35
const DASH_SHOVE := 1.9
## Below this share of health the heart is heard; the blow that crosses CRITICAL buys BRACE seconds in which blows do little.
const WEAK := 0.5
const CRITICAL := 0.25
const BRACE := 0.6
const BRACE_CUT := 0.7
const BRACE_CD := 10.0
## After getting up at the hall: no damage for this long.
const FRESH := 3.0
const HOVER_MAX := 1.8
const REGEN_DELAY := 5.0
const REGEN := 14.0
## Health per second a crowd of any size takes, by Siren level. The big ones strike on top of it (HordeBrawl).
const CROWD_CAP: Array[float] = [45.0, 60.0, 75.0, 90.0, 105.0, 120.0]
const OVERHEAD := 28.0
const BUILD_REACH := 16.0
const HAND_COLORS: Array[Color] = [Color("ffd9b0"), Color("8fd14f"), Color("ff9a5c"), Color("6fc3ff"), Color("c58bff"), Color("ffc93c"), Color("ff7d9c"), Color("f4f1ea")]

var peer := 1
var hp := 100.0
var max_hp := 100.0
var stamina := 1.0
var downed := false
## Seconds until bleed-out (co-op) or getting up (solo) while downed, then until respawn while dead.
var down_t := 0.0
var dead := false
## 0..1 while a teammate is reviving someone from here.
var hold_progress := 0.0
var camera: Camera3D
var rig: RoundHandsRig
var weapons: WeaponController
var build_mode := false
var build_id := ""
var build_rot := 0
var overhead := false
## The whole game from above, see TopView.
var top: TopView
## Where the top of the screen points: not the bean, seen from above.
func facing() -> float: return top.heading if top and top.on else rotation.y
func from_top() -> bool: return top != null and top.on
## The building menu is up and the mouse belongs to it. Choosing something puts it away; the build key brings it back.
## A controller walks along the shelf with its own buttons, so there it stays up all the time.
var picking := false
## True while a menu has the mouse.
var ui_open := false
## slot name -> level 0..3 for vest, boots, magnet, gloves
## Runs saved before a slot existed come without it.
## What this bean chose at its levels, in order, see Boons.STATS.
var stats := []
var gear := {"vest": 0, "boots": 0, "magnet": 0, "gloves": 0, "wrench": 0}:
	set(v): gear = v.merged({"wrench": 0})

var yaw := 0.0
var pitch := 0.0
var sprinting := false
var dash_cd := 0.0
var hover := HOVER_MAX
var hovering := false
## Automation switch: ignore the real mouse and keyboard and read bot_* instead.
var virtual_input := false

var _v_move := Vector2.ZERO
var _v_down := {}
var _v_just := {}
var _v_queue := {}
var _coyote := 0.0; var _jump_buf := 0.0; var _air := false; var _launch_t := 0.0; var _pad_cd := 0.0
var _dash_t := 0.0; var _dash_dir := Vector3.ZERO; var _stam_wait := 0.0
var _regen_wait := 0.0; var _contact := 6.0; var _last_hit := -9.0; var _last_big := -9.0; var _clock := 0.0
var _prev := Vector3.ZERO; var _cur := Vector3.ZERO; var _step_off := 0.0
var _trauma := 0.0; var _shake_seed := 0.0
var _punch := Vector2.ZERO; var _punch_v := Vector2.ZERO  ## Knocks on the view alone: guns, blows, crowds felled. See add_punch.
var _recoil := Vector2.ZERO; var _recoil_v := Vector2.ZERO
var _land := 0.0; var _land_v := 0.0
var _bob := 0.0; var _bob_amt := 0.0; var _tilt := 0.0; var _eye := EYE; var _fov := 74.0; var _kick_fov := 0.0
var _over := 0.0; var _over_pos := Vector3.ZERO; var _over_yaw := 0.0; var _over_off := Vector3.ZERO; var _over_turn := 0.0; var _cursor := Vector2.ZERO
var _place_cd := 0.0; var _last_place := Vector3.INF
var _hold_what := ""; var _hold_t := 0.0; var _prompt := "\u0001"; var _scan := 0.0
var _target := {}
var _zipping := false
var _last_portal := 0
## Controller only: latched sprint, aim assist.
## One hold time for every button that means two things.
const HOLD := 0.4
const TURN := Vector2(3.5, 2.3)
const ASSIST_REACH := 70.0
var _run_on := false; 
var _as_id := -1; var _as_side := 0.0; var _as_t := 0.0; var _rim := 0.0
## Damage bookkeeping: seconds nothing hurts, seconds bites slip off, seconds and wait of the brace, next heartbeat.
var _safe_t := 0.0; var _slip_t := 0.0; var _brace_t := 0.0; var _brace_cd := 0.0; var _beat_t := 0.0; var _ache := 0.0; var _ache_t := 0.0; var _plow_t := 0.0
var _swallow := -1
## Actions whose press already meant something else (see eat). They count again after letting go.
var _eaten := {}
## The idle camera is out flying: nobody sees this body, nothing hurts it and it lures nobody.
var away := false
var _mouse_dirty := true; var _mouse_state := -1

func _enter_tree() -> void: Game.player = self

func _ready() -> void:
	virtual_input = Game.flag("bot")
	collision_layer = 4; collision_mask = 3
	floor_snap_length = 0.35; floor_max_angle = deg_to_rad(50); safe_margin = 0.02
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.38; cap.height = 1.75; cs.shape = cap; cs.position.y = 0.875; add_child(cs)
	camera = Camera3D.new(); camera.name = "Camera"; camera.top_level = true
	camera.near = 0.04; camera.far = 900.0; camera.fov = base_fov(); add_child(camera)
	camera.make_current()
	_fov = camera.fov
	rig = RoundHandsRig.new(); rig.name = "Rig"; camera.add_child(rig)
	weapons = WeaponController.new(); weapons.name = "Weapons"; weapons.player = self; add_child(weapons)
	rig.setup(self)
	weapons.fired.connect(_rumble_shot)
	top = TopView.new(); top.name = "Top"; add_child(top)
	(func() -> void: if Game.siren: Game.siren.pulsed.connect(_rumble_siren)).call_deferred()
	if Game.world and not is_instance_valid(Game.gadgets):
		var g := GadgetSystem.new(); g.name = "Gadgets"; Game.world.add_child.call_deferred(g)
		Game.gadgets = g
	Settings.changed.connect(_on_setting)
	max_hp = _max_hp(); hp = max_hp
	_prev = global_position; _cur = global_position
	# Look out over the plaza toward the hall.
	yaw = 0.0 if Terrain.canyon() else PI  # Up the canyon at the gates, or back at the Town Hall front.
	_place_camera(0.0)

func _exit_tree() -> void:
	if Game.player == self: Game.player = null
	if not Game.automated(): Input.mouse_mode = Pad.free_cursor()

const SAVED: Array[String] = ["yaw", "pitch", "hp", "stamina", "downed", "down_t", "dead", "dash_cd", "hover", "gear", "stats", "build_id", "build_rot", "_regen_wait", "_contact", "_last_portal"]
## For saves (see run_save.gd). The guns come along.
func save_state() -> Dictionary: return {"at": global_position, "me": RunSave.pick(self, SAVED), "guns": weapons.save_state()}
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s.me)
	if Game.boons: Game.boons._sum()
	max_hp = _max_hp(); hp = minf(hp, max_hp)
	teleport(s.at); rotation.y = yaw; _place_camera(0.0)
	weapons.save_apply(s.guns)
	if downed: downed_changed.emit(true)

func _on_setting(key: String) -> void:
	if key == "hand_color" and rig: rig.refresh_colors()

# ---------------------------------------------------------------- input layer

func bot_look(y: float, p: float) -> void: yaw = y; pitch = clampf(p, -1.52, 1.52); rotation.y = yaw
## Same axes as Input.get_vector: x right, y backward.
func bot_move(v: Vector2) -> void: _v_move = v.limit_length(1.0)
func bot_fire(on: bool) -> void: bot_hold("fire", on)
func bot_hold(action: String, on: bool) -> void:
	if on and not _v_down.get(action, false): _v_queue[action] = true
	_v_down[action] = on
func bot_press(action: String) -> void: _v_queue[action] = true

## Menus swallow gameplay input; movement keeps its momentum.
func input_blocked() -> bool: return ui_open or _zipping or (Game.hud != null and (Game.hud.any_open() or Game.hud.background.away or Game.hud.idle.watching))
func pressed(a: String) -> bool:
	if virtual_input: return _v_down.get(a, false)
	if _eaten.has(a) or EmoteWheel.holds(a): return false
	return not input_blocked() and Input.is_action_pressed(a)
func just(a: String) -> bool:
	if virtual_input: return _v_just.has(a)
	if Engine.get_physics_frames() <= _swallow or _eaten.has(a) or EmoteWheel.holds(a): return false
	return not input_blocked() and Input.is_action_just_pressed(a)
func _move_input() -> Vector2:
	if virtual_input: return _v_move
	if input_blocked(): return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

## The press that closed a menu is not also a jump, or the button that opened it.
## An event is "just pressed" on the physics tick after it arrived, hence the one more.
func swallow() -> void: _swallow = Engine.get_physics_frames() + 1
## This press woke the player up or brought the window back: it does nothing else, however long it is held. Walking may start at once.
func eat(e: InputEvent) -> void:
	swallow()
	for a: String in Settings.BINDS.keys() + Settings.PAD_BINDS.keys():
		if not a.begins_with("move_") and InputMap.has_action(a) and e.is_action(a): _eaten[a] = true
func _digest() -> void:
	if _eaten.is_empty() or Engine.get_physics_frames() <= _swallow: return
	for a: String in _eaten.keys(): if not Input.is_action_pressed(a): _eaten.erase(a)

# ---------------------------------------------------------------- controller

func _pad_on() -> bool: return Pad.active and not virtual_input
func cursor() -> Vector2: return _cursor

## Right stick, every rendered frame: a turn at physics rate would stutter.
func _pad_look(dt: float) -> void:
	if not _pad_on() or input_blocked() or EmoteWheel.up(): return
	var v := Pad.look()
	if overhead:
		_cursor = (_cursor + v * 1250.0 * dt).clamp(Vector2(40, 40), get_viewport().get_visible_rect().size - Vector2(40, 40))
		return
	if from_top():
		if v.length() > 0.2: _cursor = camera.unproject_position(global_position) + v.limit_length(1.0) * get_viewport().get_visible_rect().size.y * 0.36
		return
	# Held hard over, the turn winds up, so looking behind you does not take all day.
	_rim = move_toward(_rim, 1.0 if absf(v.x) > 0.92 else 0.0, dt * (2.5 if absf(v.x) > 0.92 else 8.0))
	var zoom := camera.fov / base_fov(); var slow := 1.0; var pull := Vector2.ZERO
	if _as_id != -1 and Game.horde and Game.horde.alive(_as_id):
		# A stick pushed all the way means business: nothing slows that down.
		var strong := int(Settings.get_v("aim_assist")) >= 2; var push := Pad.raw(JOY_AXIS_RIGHT_X).length()
		slow = lerpf(1.0, 0.35 if strong else 0.5, _as_side * (1.0 - smoothstep(0.65, 0.95, push)))
		var to := Game.horde.pos_of(_as_id) + Vector3.UP * 0.3 * weapons.aim - eye_pos(); var busy := maxf(v.length(), _move_input().length())
		if busy > 0.05 and _as_id >= 0:
			# Leans after the target only while the player is steering: never aims by itself.
			var err := Vector2(angle_difference(yaw, atan2(-to.x, -to.z)), angle_difference(pitch, atan2(to.y, Vector2(to.x, to.z).length())))
			var top := (0.35 + 0.35 * weapons.aim) * minf(1.0, busy) * (1.7 if strong else 1.0)
			pull = (err * Vector2(5.0, 2.0)).clamp(Vector2(-top, -top * 0.4), Vector2(top, top * 0.4))
	var turn := v * TURN * Vector2(float(Settings.get_v("pad_sens_x")) * (1.0 + 0.7 * _rim), float(Settings.get_v("pad_sens_y")) * (-1.0 if Settings.get_v("pad_invert_y") else 1.0)) * zoom * slow * dt
	if turn == Vector2.ZERO and pull == Vector2.ZERO: return
	yaw = wrapf(yaw - turn.x + pull.x * dt, -PI, PI); pitch = clampf(pitch - turn.y + pull.y * dt, -1.52, 1.52)
	rotation.y = yaw
	rig.add_sway(turn / 0.0021)

## Who the crosshair is resting on or close to, for the slowdown and the lean above.
func _find_assist(dt: float) -> void:
	var was := _as_id; _as_id = -1; _as_side = 0.0; _as_t -= dt
	var w := weapons.current_data()
	if not _pad_on() or int(Settings.get_v("aim_assist")) <= 0 or w == null or build_mode or not can_act() or Game.horde == null or input_blocked(): return
	var from := eye_pos(); var dir := aim_dir()
	# In a crowd something is always near the crosshair. The big ones come first, and whoever was picked is kept for a moment,
	# or the lean would hop from body to body.
	var best := -1; var top := -INF; var at := Vector3.ZERO; var side := 0.0
	for h in Game.horde.raycast(from, dir, minf(w.range, ASSIST_REACH), 10, 0.9):
		var id: int = h.id; var q := Game.horde.pos_of(id); var off := (q - from - dir * (q - from).dot(dir)).length()
		var close := 1.0 - smoothstep(0.5, 1.6, off) if id >= 0 else 0.6
		var worth := close + (1.0 if id < 0 or Game.horde.tier[id] >= 2 or Game.horde.variant[id] > 0 else 0.0) - float(h.dist) * 0.01 + (0.8 if id == was and _as_t > 0.0 else 0.0)
		if worth > top: top = worth; best = id; at = q; side = close
	if top == -INF or not ray(from, at).is_empty(): return  # Behind a wall: helping would give it away.
	if best != was: _as_t = 0.3
	_as_id = best; _as_side = side

func _rumble_shot(id: String) -> void:
	var f: Array = WeaponController.FEEL.get(id, WeaponController.FEEL.pistol)
	var heft: float = 0.24 if id == "sniper" else f[4]  # Its view is calm, the hand still feels it.
	Pad.rumble(0.16 + heft * 2.0, heft * 3.6, 0.07 + heft * 0.7)
func _rumble_siren(k: float) -> void:
	var s: Building = Game.build.of_kind("siren")[0] if Game.build and not Game.build.of_kind("siren").is_empty() else null
	var near := clampf(1.2 - global_position.distance_to(s.global_position) / 50.0, 0.0, 1.0) if s else 0.0
	if near > 0.0: Pad.rumble(0.08 * near, (0.12 + 0.35 * k) * near, 0.16 + 0.1 * k)

## The pointer is read before the screen's own boxes get to it, or it would stand still over the map, the chat or the build bar.
func _input(e: InputEvent) -> void:
	# While the card key is down the numbers belong to the cards, also with nothing (left) to pick: the gun stays (owner's rule, December 2026).
	if e is InputEventKey and e.pressed and Input.is_action_pressed("boons"):
		for n in range(1, 5): if e.is_action("slot_%d" % n): _eaten["slot_%d" % n] = true
	if e is InputEventMouseMotion and not virtual_input and (overhead or picking or from_top()) and not turning: _cursor = e.position
func _unhandled_input(e: InputEvent) -> void:
	if virtual_input: return
	if e is InputEventMouseMotion:
		if overhead or picking:
			if overhead and _right_at != Vector2.INF and _run_from == Vector3.INF: _turn_view(e.relative)
		elif not from_top() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not input_blocked(): look(e.relative)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not overhead and not picking: _mouse_dirty = true

## Seen from above, the right button held turns the view around the spot in the middle, and tips it (owner's rule, December 2026).
## The pointer waits where it was. A quick click with it empties the hand instead, or leaves with an empty one, see _right_button().
var _warp := Vector2.INF; var turning := false; var _tip_over := 0.0; var _right_at := Vector2.INF; var _right_t := 0.0; var _right_way := 0.0
func _turn_view(rel: Vector2) -> void:
	_right_way += rel.length()
	if _right_way <= PULL: return
	if not turning: turning = true; _mouse_dirty = true
	var k := 0.0032 * float(Settings.get_v("sensitivity"))
	yaw = wrapf(yaw - rel.x * k, -PI, PI); _tip_over = clampf(_tip_over - rel.y * k * (-1.0 if Settings.get_v("invert_y") else 1.0), -0.25, 0.55)
## True while the button belongs to the view, or when a click has just emptied the hand or left.
func _right_button(dt: float) -> bool:
	if _pad_on() or not overhead: turning = false; _right_at = Vector2.INF; return false
	if just("alt_fire") and _right_at == Vector2.INF: _right_at = _cursor; _right_t = 0.0; _right_way = 0.0
	if _right_at == Vector2.INF: return false
	_right_t += dt
	if pressed("alt_fire"): return turning
	var click := not turning and _right_t < 0.35
	if turning: _cursor = _right_at; _warp = _right_at; _mouse_dirty = true
	turning = false; _right_at = Vector2.INF
	if not click: return false
	# Nothing in hand (what the open menu shows is not in hand yet): the click leaves the building view.
	if _carried == null and (build_id == "" or picking): set_build_mode(false); return true
	build_id = ""; _carried = null; _run_wait = true; _grip = Vector2.INF; _hide_ghost(); _say(""); Audio.play(&"build_rotate", -6.0, 0.7); return true

## Mouse look in pixels. Slower when zoomed so tracking feels the same.
func look(rel: Vector2) -> void:
	var s: float = 0.0021 * float(Settings.get_v("sensitivity")) * (camera.fov / base_fov())
	yaw = wrapf(yaw - rel.x * s, -PI, PI)
	pitch = clampf(pitch - rel.y * s * (-1.0 if Settings.get_v("invert_y") else 1.0), -1.52, 1.52)
	rotation.y = yaw
	rig.add_sway(rel)

func update_mouse() -> void:
	if virtual_input: return
	var want := 0 if input_blocked() or ((overhead or picking) and not turning) or not GameState.active() or get_tree().paused else 2 if from_top() and not overhead else 1
	# Compared with how the mouse really is, not with what was last asked for: others change it too.
	var now := Pad.mouse(); var loose := now in [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_HIDDEN]
	if want == _mouse_state and not _mouse_dirty and (loose if want == 0 else now == (Input.MOUSE_MODE_CAPTURED if want == 1 else Input.MOUSE_MODE_CONFINED_HIDDEN)): return
	_mouse_state = want; _mouse_dirty = false
	if want == 1: Pad.set_mouse(Input.MOUSE_MODE_CAPTURED)
	elif want == 2:
		Pad.set_mouse(Input.MOUSE_MODE_CONFINED_HIDDEN)
		if not Game.automated() and not _pad_on(): _cursor = get_viewport().get_mouse_position()
	elif overhead or picking or input_blocked(): Pad.set_mouse(Pad.free_cursor())
	if want == 0 and _warp != Vector2.INF and not Game.automated(): Input.warp_mouse(get_viewport().get_screen_transform() * _warp)
	_warp = Vector2.INF

# ---------------------------------------------------------------- movement

func base_fov() -> float:
	# The option is horizontal at 4:3 like most shooters; Godot wants vertical.
	return rad_to_deg(2.0 * atan(0.75 * tan(deg_to_rad(float(Settings.get_v("fov"))) * 0.5)))
func can_act() -> bool: return not downed and not dead and not _zipping
func boots() -> Dictionary: return DB.gear_item("boots", gear.boots)
func move_mult() -> float: return Boons.mult(&"walk") * (1.15 if Game.boons and Game.boons.bounty()[0] >= 25 and Talents.has("slipstream") else 1.0) * (1.0 + float(boots().get("speed", 0.0))) * weapons.move_mult()

func _physics_process(dt: float) -> void:
	_clock += dt
	# Something else moved us (spawn, teleport by the host): do not glide there.
	if global_position.distance_squared_to(_cur) > 2.0: _cur = global_position
	_prev = _cur
	_v_just = _v_queue; _v_queue = {}
	_digest()
	_health(dt)
	update_mouse()
	if top: top.aim()
	_find_assist(dt)
	var mv := _move_input() if can_act() and not (overhead and build_mode) else Vector2.ZERO
	var wish := Basis(Vector3.UP, facing()) * Vector3(mv.x, 0, mv.y); var ahead := mv.length() if from_top() else -mv.y
	if downed and not dead and _solo() == false: wish = Basis(Vector3.UP, facing()) * Vector3(_move_input().x, 0, _move_input().y) * 0.15
	var on_floor := is_on_floor()
	_coyote = COYOTE if on_floor else _coyote - dt
	_jump_buf = JUMP_BUFFER if can_act() and just("jump") and not (build_mode and (overhead or _pad_on() and _one_button("jump", "build_upgrade"))) else _jump_buf - dt
	# Sprint: forward only, and shooting wins over running.
	if _pad_on():
		# Holding a stick click while steering with it hurts: one click runs until you stop, shoot or aim.
		if just("sprint") and not build_mode: _run_on = true
		if ahead < 0.3 or stamina <= 0.02 or weapons.busy_firing() or weapons.aim > 0.3: _run_on = false
	else: _run_on = false
	var run := (pressed("sprint") or _run_on) and ahead > 0.3 and stamina > 0.02 and not weapons.busy_firing() and weapons.aim < 0.3 and _packed < 1.0
	if sprinting and not run: _stam_wait = 0.45
	sprinting = run and (on_floor or sprinting)
	if sprinting: stamina = maxf(0.0, stamina - dt * 0.13 * Boons.mult(&"stamina"))
	else:
		_stam_wait -= dt
		if _stam_wait <= 0.0: stamina = minf(1.0, stamina + dt * 0.34)
	dash_cd = maxf(0.0, dash_cd - dt)
	var speed := (SPRINT if sprinting else WALK) * move_mult() * lerpf(1.0, 0.62, weapons.aim)
	# Wading through bodies slows you and squeezes you out of them.
	var shove := _crowd_push()
	speed *= 1.0 - shove.y * shove.y * 0.7
	var h := Vector3(velocity.x, 0, velocity.z)
	if _dash_t > 0.0:
		_dash_t -= dt; _plow_t -= dt
		if _plow_t <= 0.0: _plow_t = 0.05; _plow(DASH_SHOVE, 11.0)
		h = _dash_dir * DASH_SPEED
		if _dash_t <= 0.0: h = _dash_dir * speed * 1.15
	elif _launch_t > 0.0:
		_launch_t -= dt
		h = h.move_toward(h + wish * 4.0, 8.0 * dt)
		if on_floor and _launch_t < 0.9: _launch_t = 0.0
	elif wish.length_squared() > 0.001:
		h = h.move_toward(wish * speed, (ACCEL if on_floor else AIR_ACCEL) * dt)
	else: h = h.move_toward(Vector3.ZERO, (FRICTION if on_floor else 5.0) * dt)
	velocity.x = h.x + shove.x * 60.0 * dt; velocity.z = h.z + shove.z * 60.0 * dt
	# Vertical.
	var b := boots()
	hovering = false
	if just("dash") and b.get("dash", false) and dash_cd <= 0.0 and _dash_t <= 0.0 and can_act() and not build_mode: _dash(wish)
	elif _jump_buf > 0.0 and _coyote > 0.0:
		_jump_buf = 0.0; _coyote = 0.0
		velocity.y = JUMP_V * sqrt(Boons.mult(&"jump")); rig.jump()
		Audio.play(&"jump", -6.0)
	elif _on_ladder(wish):
		if not _climb: _climb = true; _rung = 0.0; Audio.play(&"jump", -12.0)
		velocity.y = LADDER; _launch_t = 0.0; _rung -= dt
		if _rung <= 0.0: _rung = 0.2; Audio.play(&"step", -9.0, Audio.dice.randf_range(1.05, 1.15))
	elif not on_floor:
		if b.get("hover", false) and pressed("jump") and velocity.y < 2.5 and hover > 0.0 and can_act():
			hovering = true; hover -= dt
			var over := global_position.y - _ground(global_position)
			velocity.y = move_toward(velocity.y, 4.2 if over < 7.5 else 0.0, 46.0 * dt)
		elif _dash_t <= 0.0:
			var g := GRAV_UP if velocity.y > 0.0 else GRAV_DOWN
			# Letting go early makes a shorter hop.
			if velocity.y > 2.5 and _launch_t <= 0.0 and not pressed("jump") and not virtual_input: g *= 1.7
			velocity.y = maxf(velocity.y - g * dt, -38.0)
	if _climb and not _on_ladder(wish): _climb = false; velocity.y = minf(velocity.y, 3.0)   # over the edge, not into the sky
	if on_floor: hover = minf(HOVER_MAX, hover + dt * 1.4)
	var fall := velocity.y
	_step_up(dt, on_floor)
	move_and_slide()
	if is_on_floor():
		if _air:
			_air = false
			var hit := clampf(-fall / 14.0, 0.0, 1.6)
			_land_v -= hit * 1.5; rig.land(hit)
			if hit > 0.35: Audio.play(&"land", -8.0 + hit * 5.0)
			if hit > 0.3 and Boons.plus(&"stomp") > 0.0: Net.send_cmd(&"boons", &"cmd_thump", ["stomp"])
	else: _air = true
	_keep_inside()
	_cur = global_position
	_bob_amt = lerpf(_bob_amt, clampf(Vector2(velocity.x, velocity.z).length() / SPRINT, 0.0, 1.2) if is_on_floor() else 0.0, 1.0 - exp(-9.0 * dt))
	var before := _bob
	_bob += Vector2(velocity.x, velocity.z).length() * dt * 1.55
	if is_on_floor() and _bob_amt > 0.15 and int(before / PI) != int(_bob / PI): Audio.play(&"step", -14.0 + (3.0 if sprinting else 0.0), Audio.dice.randf_range(0.97, 1.03))
	if can_act():
		# The horde needs this every tick or it forgets we exist.
		if Game.horde and not left_alone(): Game.horde.add_attractor(global_position, HordeManager.sense(global_position), self, 0.6, true)
		_walk_on(dt)
	_interact(dt); _wrench_sell(dt); _stop_key(dt)
	_build_input(dt)
	weapons.tick(dt)

## Lookout Platforms have a ladder in the middle of every side: walk into one and up you go. Let go or turn away and you drop off.
const LADDER := 5.2
var _climb := false; var _rung := 0.0
func _on_ladder(wish: Vector3) -> bool:
	if Game.build == null or wish.length_squared() < 0.04 or not can_act() or build_mode: return false
	for b: Building in Game.build.of_kind("platform"):
		if absf(b.position.x - global_position.x) > 4.0 or absf(b.position.z - global_position.z) > 4.0: continue
		var at := b.global_transform.affine_inverse() * global_position; var to := b.global_basis.inverse() * wish.normalized(); var half := b.data.size * 0.5
		if at.y > b.height() + 0.02 or at.y < -1.5: continue
		for q: Array in [[absf(at.x) - half.x, at.z, -signf(at.x) * to.x], [absf(at.z) - half.y, at.x, -signf(at.z) * to.z]]:
			if q[0] > 0.0 and q[0] < 0.62 and absf(q[1]) < 0.8 and q[2] > 0.45: return true
	return false

func _dash(wish: Vector3) -> void:
	dash_cd = DASH_CD; _dash_t = DASH_TIME; _slip_t = DASH_SLIP; _plow_t = 0.0
	_dash_dir = wish.normalized() if wish.length_squared() > 0.01 else Basis(Vector3.UP, yaw) * Vector3.FORWARD
	velocity.y = 3.4; _zoom_kick(12.0)
	add_shake(0.12); rig.dash()
	Audio.play(&"dash")

## 0..1, from nobody to eight bodies or more around you: surrounded. That stops you from running and nearly from walking.
var _packed := 0.0
var _blow := Vector2.ZERO; var _blow_t := 0.0
## A bash or a slam throws you this way (m/s), for a fifth of a second.
func shoved(v: Vector2) -> void:
	if not can_act() or left_alone(): return
	velocity.x += v.x; velocity.z += v.y; _blow = v.normalized() * 1.3; _blow_t = 0.2

## Shoves everybody within r away from here. Heavies and up hardly notice.
func _plow(r: float, power: float) -> void:
	var hd := Game.horde
	if hd == null or hd.relaxed: return
	var ids := PackedInt32Array(); var jolts := PackedFloat32Array()
	for i in hd.in_radius(global_position, r, 60):
		var d := Vector2(hd.px[i] - global_position.x, hd.pz[i] - global_position.z).normalized() * power
		if Net.is_host(): hd.jolt(i, d.x, d.y, 0.25, 0.2)
		else: ids.append(i); jolts.append_array([d.x, d.y, 0.25, 0.2])
	# The host takes a shove only along with a hit, however small.
	if not ids.is_empty(): Net.send_cmd(&"horde", &"cmd_hits", [ids, PackedFloat32Array([0.01]), 0, 0.0, PackedStringArray(), {"jolts": jolts}])

## xz: escape velocity, y: 0..1 how packed it is.
func _crowd_push() -> Vector3:
	var hd := Game.horde; _packed = 0.0; _blow_t -= get_physics_process_delta_time()
	if hd == null or (hd.relaxed and hd.stirred == 0) or not can_act(): return Vector3.ZERO
	# Friction would eat a shove in two frames.
	var out := Vector2.ZERO; var n := 0.0; var fly := _blow if _blow_t > 0.0 else Vector2.ZERO
	var p := global_position
	for i in hd.in_radius(p, 2.2, 24):
		if not hd.awake(i): continue
		if p.y > hd.py[i] + DB.tiers[hd.tier[i]].height * hd.scl[i] * 0.8: continue
		var d := Vector2(p.x - hd.px[i], p.z - hd.pz[i]); var l := maxf(d.length(), 0.05)
		var gap := DB.tiers[hd.tier[i]].radius * hd.scl[i] + 0.4 - l
		if gap > 0.0: out += d / l * gap
		n += 1.0 if hd.tier[i] < 3 else 2.0
	out = out.limit_length(0.8) * 0.9 + fly; _packed = clampf(n / 8.0, 0.0, 1.0)
	return Vector3(out.x, _packed, out.y)

func _step_up(dt: float, on_floor: bool) -> void:
	var h := Vector3(velocity.x, 0, velocity.z)
	if h.length_squared() < 0.04 or (not on_floor and velocity.y > 2.0) or velocity.y < -4.0: return
	var rise := STEP if on_floor else 0.3
	var fwd := h.normalized() * maxf(h.length() * dt, 0.14)
	if not test_move(global_transform, h * dt): return
	if test_move(global_transform, Vector3.UP * rise): return
	var up := global_transform.translated(Vector3.UP * rise)
	if test_move(up, fwd): return
	var col := KinematicCollision3D.new()
	if not test_move(up.translated(fwd), Vector3.DOWN * rise, col): return
	if col.get_normal().y < 0.7: return
	var gain := rise + col.get_travel().y
	if gain < 0.02: return
	global_position.y += gain + 0.01
	_step_off -= gain
	if velocity.y < 0.0: velocity.y = 0.0

func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0

func _keep_inside() -> void:
	var held := Terrain.hold(global_position, 0.6)
	global_position.x = held.x; global_position.z = held.z
	var g := _ground(global_position)
	# Never fall out of the world, whatever the collider does.
	if global_position.y < g - 1.0: global_position.y = g + 0.1; velocity.y = 0.0

func launch(v: Vector3) -> void:
	velocity = v; _launch_t = 1.6; _air = true; rig.jump(); _zoom_kick(9.0)

func teleport(p: Vector3) -> void:
	global_position = p; velocity = Vector3.ZERO; _prev = p; _cur = p; _step_off = 0.0

## Fast travel: a 0.8 s zip up and over.
func travel_to(p: Vector3) -> void:
	if not can_act(): return
	_zipping = true; _zoom_kick(26.0)
	Audio.play(&"zip"); add_shake(0.25)
	await get_tree().create_timer(0.8, false).timeout
	if not is_inside_tree(): return
	_zipping = false
	p = _open(p); teleport(p + Vector3.UP * 0.2)
	if Game.fx: Game.fx.shockwave(p, 4.0, Color(0.5, 0.9, 1.0), 0.6)

func _walk_on(dt: float) -> void:
	_pad_cd -= dt
	if _pad_cd > 0.0 or Game.build == null or not is_on_floor(): return
	for b in Game.build.working("jump_pad"):
		if _on_top(b):
			_pad_cd = 0.5
			var dir := Vector3(velocity.x, 0, velocity.z)
			dir = dir.normalized() if dir.length() > 1.0 else Basis(Vector3.UP, yaw) * Vector3.FORWARD
			var vy := 13.0
			var air := vy / GRAV_UP + sqrt(vy * vy / GRAV_UP / GRAV_DOWN)
			launch(dir * float(b.data.p("launch", 22.0)) / air + Vector3.UP * vy)
			Audio.play(&"jump_pad"); add_shake(0.2)
			if Game.fx: Game.fx.shockwave(b.global_position, 2.5, Color(1.0, 0.8, 0.3), 0.4)
			return
	for b in Game.build.working("portal"):
		if _on_top(b):
			_pad_cd = 2.0; _last_portal = b.uid
			_portal_jump(_hall_front())
			return

func _on_top(b: Building) -> bool:
	var d := global_position - b.global_position
	return absf(d.x) < b.data.size.x * 0.5 and absf(d.z) < b.data.size.y * 0.5 and d.y < 1.6

func _portal_jump(p: Vector3) -> void:
	var g := _open(p); g.y = _ground(g) + 0.1
	if Game.fx: Game.fx.shockwave(global_position, 3.0, Color(0.7, 0.4, 1.0), 0.5)
	teleport(g); _zoom_kick(18.0)
	Audio.play(&"portal")
	if Game.fx: Game.fx.shockwave(g, 3.0, Color(0.7, 0.4, 1.0), 0.5)

func _hall_front() -> Vector3: return Vector3(0, 0, 7.5)
func _open(p: Vector3) -> Vector3: return Game.build.open_spot(p) if Game.build else p

# ---------------------------------------------------------------- camera

# Three options share this out (Settings, Comfort). "shake": explosions, blows and recoil. "camera_bob": walking, strafing,
# landing, falling over. "speed_fov": running, dashing, flying. With all three off nothing but the player turns the view.

## For single events. Many small ones pile up slowly, so a barrage next door cannot pin the view at full shake.
func add_shake(amount: float) -> void: _trauma = minf(1.0, maxf(_trauma, amount) + amount * 0.25)
## A knock on the view in degrees, right and up. Felt at any size, gone in a tenth of a second, and bullets ignore it.
func add_punch(deg: Vector2) -> void:
	_punch_v = (_punch_v + Vector2(-deg.x, deg.y) * (PI / 180.0) * 61.0).limit_length(4.0)
## Degrees. Up is positive pitch; most of it settles back by itself.
## Less shake is less recoil, for the bullets too: they must go where the still view points.
func add_recoil(up: float, side: float) -> void:
	_recoil_v += Vector2(side, up) * 0.34 * minf(1.0, Settings.amount("shake"))
## A burst of speed opens the view for a moment.
func _zoom_kick(degrees: float) -> void: _kick_fov = degrees * Settings.amount("speed_fov")
## Where bullets go: look direction plus recoil, never the shake.
func aim_basis() -> Basis: return Basis.from_euler(Vector3(pitch, yaw, 0)) if from_top() else Basis.from_euler(Vector3(clampf(pitch + _recoil.y, -1.55, 1.55), yaw + _recoil.x, 0))
func aim_dir() -> Vector3: return -aim_basis().z
func eye_pos() -> Vector3: return global_position + Vector3.UP * _eye

func _process(dt: float) -> void: _pad_look(minf(dt, 0.05)); _place_camera(minf(dt, 0.05))

func _place_camera(dt: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	var body := _prev.lerp(_cur, f)
	_eye = lerpf(_eye, EYE_DOWN if downed else EYE, 1.0 - exp(-8.0 * dt))
	_step_off = lerpf(_step_off, 0.0, 1.0 - exp(-14.0 * dt))
	# Recoil and landing are springs, so they overshoot a little and feel physical.
	for k in 2:
		var h := dt * 0.5
		_recoil_v += (-_recoil * 260.0 - _recoil_v * 26.0) * h; _recoil += _recoil_v * h
		_land_v += (-_land * 210.0 - _land_v * 20.0) * h; _land += _land_v * h
		_punch_v += (-_punch * 784.0 - _punch_v * 39.0) * h; _punch += _punch_v * h
	_trauma = maxf(0.0, _trauma - dt * 1.7)
	_kick_fov = lerpf(_kick_fov, 0.0, 1.0 - exp(-7.0 * dt))
	_shake_seed += dt * 34.0
	var sh := _trauma * _trauma * float(Settings.get_v("shake")); var knock := _punch * Settings.amount("shake")
	var j := Vector3(sin(_shake_seed * 1.31) + sin(_shake_seed * 2.17), sin(_shake_seed * 1.77 + 2.0) + sin(_shake_seed * 2.61), sin(_shake_seed * 1.13 + 4.0) + sin(_shake_seed * 1.93)) * 0.5 * sh
	var local := global_basis.inverse() * velocity; var sway := Settings.amount("camera_bob"); var rush := Settings.amount("speed_fov")
	_tilt = lerpf(_tilt, -local.x * 0.0016, 1.0 - exp(-9.0 * dt))
	var bob := Vector3(cos(_bob) * 0.022, -absf(sin(_bob)) * 0.045, 0) * _bob_amt * (1.0 - weapons.aim * 0.8) * sway
	var rot := Vector3(pitch + _recoil.y + knock.y + j.x * 0.05 + _land * 0.10 * sway, yaw + _recoil.x + knock.x + j.y * 0.05, j.z * 0.06 + (_tilt + cos(_bob) * 0.0025 * _bob_amt + (0.32 if downed else 0.0) * (EYE - _eye)) * sway)
	var bs := Basis.from_euler(rot)
	var pos := body + Vector3.UP * (_eye + _step_off + _land * 0.55 * sway) + bs * (bob + j * 0.05)
	var t := Transform3D(bs, pos)
	# From your eyes to the view from above and back the camera glides, it never jumps (owner's rule, December 2026).
	var up := top.glide(dt) if top else 0.0
	if up > 0.0:
		var seen := top.frame(body, dt); seen.origin += j * 0.35
		t = Transform3D(Basis(t.basis.get_rotation_quaternion().slerp(seen.basis.get_rotation_quaternion(), up)), t.origin.lerp(seen.origin, up))
	# Overhead build camera: rises 28 m and tips over, still facing the way you looked.
	_over = move_toward(_over, 1.0 if overhead else 0.0, dt / 0.45)
	if _over > 0.0:
		var e := smoothstep(0.0, 1.0, _over)
		# On the way down it keeps the heading it had: the bean already turns to the pointer. What a second press moved, it catches up with softly.
		if overhead: _over_yaw = yaw
		_over_off *= exp(-9.0 * dt); _over_turn *= exp(-9.0 * dt); var way := _over_yaw + _over_turn
		var high := Transform3D(Basis.from_euler(Vector3(-1.22 + _tip_over, way, 0)), _over_pos + _over_off + Basis.from_euler(Vector3(_tip_over, way, 0)) * Vector3(0, OVERHEAD, 10))
		t = Transform3D(Basis(t.basis.get_rotation_quaternion().slerp(high.basis.get_rotation_quaternion(), e)), t.origin.lerp(high.origin, e))
	if up > 0.0: RenderingServer.global_shader_parameter_set("peek_eye", t.origin)
	camera.global_transform = t; _show_me(1.0 if from_top() else _over, body)
	if _me and _me.visible: (_me.get_child(0) as Node3D).visible = not from_top(); _me_top.visible = overhead or not from_top()
	if _me and _me.visible:
		# Wide enough to find yourself while building, as wide as you are drawn while playing.
		var r := 1.35 if overhead else 0.8 * (top.body.scale.x / 1.3 if top and top.body else 1.0); var up_ := Vector3.UP
		if Game.terrain and absf(Game.terrain.height_at(body.x, body.z) - body.y) < 0.6:
			var t_ := Game.terrain; up_ = Vector3(t_.height_at(body.x - 1.0, body.z) - t_.height_at(body.x + 1.0, body.z), 2.0, t_.height_at(body.x, body.z - 1.0) - t_.height_at(body.x, body.z + 1.0)).normalized()
		_me_glow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up_)).scaled_local(Vector3.ONE * r), body + up_ * 0.1)
	var want := base_fov()
	var zoom := weapons.zoom_amount()
	want = rad_to_deg(2.0 * atan(tan(deg_to_rad(want) * 0.5) / zoom))
	if sprinting: want += 5.0 * rush
	if _launch_t > 0.0: want += 6.0 * rush
	_fov = lerpf(_fov, want, 1.0 - exp(-14.0 * dt)) if dt > 0.0 else want
	# The zoom goes hand in hand with the camera's way, or it would lurch before the camera has left.
	var lens := lerpf(lerpf(_fov, top.fov() if top else _fov, up), 55.0, smoothstep(0.0, 1.0, _over))
	camera.fov = clampf(lens + (0.0 if from_top() else _kick_fov), 5.0, 140.0)  # From high up a push on the zoom throws the whole picture about.
	rig.visible = _over < 0.15 and not dead and not away and up < 0.1
	rig.update(dt)

## Seen from above there is a bean where the hands were, in a pale light on the ground: this is you.
## The light has no outline and lies under the bean (owner's rule, December 2026: circles have no borders).
const GLOW := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.86, 0.42);
	ALPHA = (0.16 + 0.42 * smoothstep(0.45, 0.8, r)) * (1.0 - smoothstep(0.78, 1.0, r));
}"
var _me: Node3D; var _me_top: Node3D; var _me_glow: MeshInstance3D; var _me_t := 0.0
func _show_me(k: float, at: Vector3) -> void:
	if k < 0.3 or dead:
		if _me: _me.visible = false
		return
	if _me == null:
		_me = Node3D.new(); _me.top_level = true; add_child(_me)
		var col := HAND_COLORS[posmod(int(Settings.get_v("hand_color")), HAND_COLORS.size())]
		var m := ModelLib.make("characters/player", Vector3(0.9, 1.7, 0.9)); m.scale *= 1.25; _me.add_child(m)
		for f: Node3D in m.find_children("Face_*", "", true, false): f.visible = f.name == &"Face_happy"
		var scarf := m.find_child("Scarf", true, false) as MeshInstance3D
		if scarf: var s := StandardMaterial3D.new(); s.albedo_color = col; s.roughness = 0.85; scarf.material_override = s
		_me_top = Node3D.new(); _me.add_child(_me_top)
		_me_glow = MeshInstance3D.new(); var flat := PlaneMesh.new(); flat.size = Vector2(2, 2); _me_glow.mesh = flat; _me_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _me_glow.top_level = true
		var gm := ShaderMaterial.new(); gm.shader = Shader.new(); gm.shader.code = GLOW; gm.render_priority = 1; _me_glow.material_override = gm; _me.add_child(_me_glow)
		var l := Label3D.new(); l.text = "You"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; l.pixel_size = 0.00072; l.font_size = 60; l.outline_size = 18; l.outline_modulate = Color("241b22")
		l.modulate = Color("ffc93c"); l.render_priority = 12; l.outline_render_priority = 11; l.offset = Vector2(0, 165)
		if ResourceLoader.exists("res://assets/ui/fonts/tinbean_black.ttf"): l.font = load("res://assets/ui/fonts/tinbean_black.ttf")
		_me_top.add_child(l)
	_me_t += get_process_delta_time(); _me.visible = true; _me.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	(_me_top.get_child(0) as Label3D).offset.y = 160.0 + absf(sin(_me_t * 3.2)) * 22.0  # From above, so it hops up the screen.

func bob_phase() -> float: return _bob
## For the hands, which sway with the view.
func bob_amount() -> float: return _bob_amt * Settings.amount("camera_bob")

# ---------------------------------------------------------------- health

func _solo() -> bool: return Net.player_count() <= 1
func _max_hp() -> float: return (float(DB.gear.base_hp) * Boons.vigor() + float(DB.gear_item("vest", gear.vest).get("hp", 0.0))) * Boons.mult(&"player_hp")
func magnet_radius() -> float:
	return float(DB.gear_item("magnet", gear.magnet).get("radius", DB.gear.base_magnet)) + Boons.plus(&"magnet")
func has_remote() -> bool: return DB.gear_item("magnet", gear.magnet).get("remote", false)

## Nobody at the controls while the village runs itself, also with a menu left open. See Automation.resting.
func left_alone() -> bool: return away or (Game.auto != null and Game.auto.resting())

## A dense crowd ticks this 30 times a second, so contact is metered through a small bucket.
## A single big hit (boss slam, bloater burst) lands in full; pass source &"hit" to force that.
## from is where it came from, when the caller knows: the arrow around the crosshair points there.
var _munch := -9.0
func take_damage(amount: float, source: StringName = &"contact", from := Vector3.INF) -> void:
	if not can_act() or left_alone() or amount <= 0.0 or not GameState.active(): return
	var big := source == &"hit" or (source != &"crowd" and amount >= 18.0 and _clock - _last_hit > 0.12 and _clock - _last_big > 0.6)
	if _safe_t > 0.0 or (_slip_t > 0.0 and not big): return
	_last_hit = _clock
	if big: _last_big = _clock
	else:
		amount = minf(amount, _contact)
		_contact -= amount
	amount *= (1.0 - float(DB.gear_item("vest", gear.vest).get("resist", 0.0))) * Boons.mult(&"hurt") * (0.8 if weapons and Boons.tip("walking_fortress", weapons.current_id()) else 1.0)
	if _brace_t > 0.0: amount *= 1.0 - BRACE_CUT
	if amount <= 0.0: return
	var was := hp / max_hp
	hp -= amount; _regen_wait = REGEN_DELAY
	if big and amount >= max_hp * 0.12: _flower("aftershock")
	# A bite comes from whoever stands closest. A blow of unknown origin points nowhere rather than at a bystander.
	if from == Vector3.INF: from = global_position if source == &"hit" else _nearest_threat()
	hurt.emit(amount, from)
	if not big and _clock - _munch > 0.45: _munch = _clock; Audio.play_at(&"zombie_attack", from, -2.0)
	if hp > 0.0 and was >= CRITICAL and hp / max_hp < CRITICAL and _brace_cd <= 0.0: _brace()
	_ache += amount
	if _ache_t <= 0.0:
		# Away from the blow, once every so often: thirty bites a second are one shove, not a blur.
		var at := global_basis.inverse() * (from - global_position); at.y = 0.0; at = at.normalized()
		add_punch(Vector2(-at.x + randf_range(-0.3, 0.3), 0.5 - at.z * 0.5) * clampf(0.25 + _ache * 0.07, 0.3, 2.4))
		_ache = 0.0; _ache_t = 0.11
	Pad.rumble(clampf(amount / 30.0, 0.25, 0.8), clampf(amount / 45.0, 0.0, 0.9), 0.12 if amount < 12.0 else 0.28)
	if amount >= 12.0: add_shake(clampf(amount * 0.012, 0.15, 0.6))
	_hurt_snd -= amount
	if _hurt_snd <= 0.0: _hurt_snd = 9.0; Audio.play(&"hurt", -3.0, Audio.dice.randf_range(0.94, 1.06)); rig.flinch()
	if hp <= 0.0: _go_down()

var _hurt_snd := 0.0

## The blow that makes it critical: a sting nobody misses and a moment to act on it.
func _brace() -> void:
	_brace_t = BRACE; _brace_cd = BRACE_CD; _beat_t = 0.0
	_flower("cold_snap"); Audio.play(&"critical"); add_punch(Vector2(0, 1.6)); Pad.rumble(0.9, 0.9, 0.3)
## 0 healthy .. 1 about to drop, for whoever draws or plays the warning.
func weakness() -> float: return 0.0 if downed else clampf(1.0 - hp / maxf(1.0, max_hp) / WEAK, 0.0, 1.0)
func _heart(dt: float) -> void:
	_safe_t -= dt; _slip_t -= dt; _brace_t -= dt; _brace_cd -= dt; _ache_t -= dt; _beat_t -= dt
	var f := weakness()
	if f <= 0.0 or _beat_t > 0.0 or not can_act() or left_alone() or not GameState.active(): return
	_beat_t = lerpf(1.15, 0.5, f); Audio.play(&"heartbeat", lerpf(-6.0, 0.0, f), lerpf(0.95, 1.1, f))

func _nearest_threat() -> Vector3:
	if Game.horde:
		var id := Game.horde.find_target(global_position, 14.0)
		if Game.horde.alive(id): return Game.horde.pos_of(id)
	return global_position

## The crew's level changed, see Boons._rise(). New health comes filled. Whoever is down gets it when they stand up.
func grow(by: float) -> void:
	max_hp = maxf(1.0, max_hp + by)
	if not downed and not dead: hp = clampf(hp + by, minf(hp, 1.0), max_hp)
func heal(amount: float) -> void:
	if can_act(): hp = minf(max_hp, hp + amount)

func _health(dt: float) -> void:
	var cap := CROWD_CAP[clampi((Game.siren.level if Game.siren else 1) - 1, 0, CROWD_CAP.size() - 1)]
	# Room for an eighth of a second: damage to a client comes in packets of a tenth.
	_contact = minf(cap * 0.125, _contact + cap * dt)
	_heart(dt)
	if downed:
		down_t -= dt
		for a: String in ["fire", "alt_fire"]: if just(a): _hurry()
		if down_t <= 0.0:
			if dead or _solo(): _respawn()
			else: pass_out()
		return
	_regen_wait -= dt
	var r := float(DB.gear_item("vest", gear.vest).get("regen", 0.0))
	if _regen_wait <= 0.0: r += REGEN + max_hp * Boons.plus(&"regen")
	if Beans.now == "coffee": r = 0.0
	if r > 0.0 and hp < max_hp: hp = minf(max_hp, hp + r * dt)

## A flower of the talent tree that saves its owner, see Boons.cmd_save().
func _flower(id: String) -> void: if Talents.has(id): Net.send_cmd(&"boons", &"cmd_save", [id])
## The talent Second Helping: once per boss fight.
var _helped := -1
## Down and impatient: every press of either mouse button (or trigger) takes this much off the wait.
const HURRY := 0.1
var hurried := 0.0
## Seconds on the ground: alone, while friends can still help, and in co-op from there to the Town Hall.
const ALONE := 5.0
const HELP := 25.0
const RESPAWN := 5.0
## Nobody came, or this player gave up on them: past helping, and the same wait either way.
func pass_out() -> void: dead = true; down_t = RESPAWN
func _hurry() -> void:
	down_t -= HURRY; hurried = 1.0; Audio.ui(&"ui_click"); Pad.rumble(0.2, 0.0, 0.05)
func _go_down() -> void:
	var fight := GameState.gates() if Game.bosses and (not Game.bosses.active.is_empty() or Game.bosses.colossus) else -1
	if fight >= 0 and _helped != fight and Talents.has("second_helping"):
		_helped = fight; hp = max_hp * 0.5; _safe_t = maxf(_safe_t, 2.0); _regen_wait = 1.0; Audio.play(&"respawn"); Pad.rumble(0.9, 0.9, 0.3)
		if Game.hud: Game.hud.toast("Second Helping: back on your feet", UI.GREEN)
		return
	_flower("phoenix"); hp = 0.0; downed = true; dead = false
	down_t = ALONE if _solo() else HELP
	set_build_mode(false); weapons.cancel()
	Audio.play(&"downed"); add_shake(0.6)
	downed_changed.emit(true)
	if Game.hud:
		# A shop or the console would sit on top of the revive card. The pause menu may stay.
		if Game.hud.screen_name in ["siren", "armory", "travel", "treasury"]: Game.hud.close_all()
		Game.hud.toast("Knocked down", Color("e8423a"))

## Called by the net layer when a teammate finishes the hold.
func revive(fraction := 0.5) -> void:
	if not downed or dead: return
	downed = false; hp = max_hp * fraction; _regen_wait = 1.0; _contact = 0.0
	Audio.play(&"revive"); downed_changed.emit(false)

func _respawn() -> void:
	downed = false; dead = false; hp = max_hp * 0.5; stamina = 1.0; _regen_wait = 0.0; _contact = 0.0
	var at := _spawn_at(); teleport((Game.build.quiet_spot(at) if Game.build else at) + Vector3.UP * 0.2)
	# No free refill: the crate is around the corner, and the pistol never runs dry.
	_safe_t = FRESH; _plow(7.0, 14.0)
	if Game.fx: Game.fx.shockwave(global_position, 7.0, Color("ffe49b"), 0.5)
	Audio.play(&"respawn"); downed_changed.emit(false)

## The Town Hall, or a Citadel when one stands closer to where you fell.
func _spawn_at() -> Vector3:
	var at := Game.world.spawn_point() if Game.world else Vector3(0, 0.2, -13.5)
	if Game.build == null: return at
	var best := _flat(at)
	for b in Game.build.of_kind("relay"):
		if b.data.id != "citadel" or b.dead or _flat(b.global_position) >= best: continue
		best = _flat(b.global_position)
		at = b.global_position - Vector3(b.global_position.x, 0, b.global_position.z).normalized() * (b.data.size.x * 0.5 + 1.6)
	return at

# ---------------------------------------------------------------- gear

func buy_gear(slot: String) -> void: GadgetSystem.cmd(&"cmd_buy_gear", [slot])
func buy_weapon(id: String) -> void: weapons.buy(id)
func equip(slot: int, id: String) -> void: weapons.equip(slot, id)

## Applied on this machine once the host agreed.
func set_gear(slot: String, level: int) -> void:
	var frac := hp / max_hp
	gear[slot] = level; max_hp = _max_hp()
	if can_act(): hp = maxf(hp, max_hp * frac)
	loadout_changed.emit()

# ---------------------------------------------------------------- interactions

func _say(t: String) -> void:
	# Nothing can go up here because something stands here: say what can be done with that instead.
	if build_mode and _sale != "" and not note_ok and _run_from == Vector3.INF: t = _sale
	if t == _prompt: return
	_prompt = t
	if Game.hud: Game.hud.prompt(t)

var _stop_t := 0.0
## The emergency stop answers in every state: fighting, building, down on the ground or with a screen open.
## Keyboard: its own key. Controller: hold the Siren button (a tap opens the console).
func _stop_key(dt: float) -> void:
	var go := false
	if virtual_input: go = _v_just.has("siren_cut")
	elif not get_viewport().gui_get_focus_owner() is LineEdit:
		go = Input.is_action_just_pressed("siren_cut")
		if Pad.active and Input.is_action_pressed("siren_console"):
			var was := _stop_t; _stop_t += dt
			if was < STOP_HOLD and _stop_t >= STOP_HOLD: go = true; Pad.rumble(0.5, 0.3, 0.15)
		else: _stop_t = 0.0
	if go and Game.siren and Game.siren.volume > 0: Net.send_cmd(&"siren", &"cmd_cut")
const STOP_HOLD := 0.7

func _interact(dt: float) -> void:
	if not can_act() or build_mode or input_blocked():
		_target = {}; hold_progress = 0.0
		if not build_mode: _say("" if not downed else ("Getting up" if _solo() or dead else "Down. A teammate can revive you"))
		if can_act() and build_mode and not _pad_on() and just("siren_console"): _open_console()
		return
	if just("siren_console"): _open_console(); return
	_scan -= dt
	if _scan <= 0.0: _scan = 0.12; _target = _find_target()
	var kind: String = _target.get("kind", "")
	if kind == "": _hold_t = 0.0; hold_progress = 0.0; _say(""); return
	_say(_target.text)
	var need: float = _target.get("hold", 0.0)
	if need <= 0.0:
		if just("interact"): _use(_target)
		return
	if pressed("interact"):
		if _hold_what != kind: _hold_what = kind; _hold_t = 0.0
		_hold_t += dt
		hold_progress = clampf(_hold_t / need, 0.0, 1.0)
		if _hold_t >= need:
			_hold_t = 0.0; _use(_target); _scan = 0.0
	else:
		if _hold_t > 0.0 and _hold_t < 0.22 and _target.has("tap"): _use(_target.tap)
		_hold_t = 0.0; hold_progress = 0.0; _hold_what = ""

func _find_target() -> Dictionary:
	_sale_b = null
	var p := global_position; var e := Settings.key_text("interact")
	for id: int in Game.players:
		var o: Node3D = Game.players[id]
		if o == self or not is_instance_valid(o): continue
		if o.get("downed") and o.global_position.distance_to(p) < 2.8: return {"kind": "revive", "text": "Hold %s to revive" % e, "hold": 2.5, "peer": o.get("peer") if o.get("peer") != null else id}
	var b := Game.build
	if b:
		if weapons.current == 4 and weapons.current_id() == "wrench":
			var a := aimed_building(6.0)
			if can_sell(a) and not _pad_on(): _sale_b = a
			if a and a.level < a.data.top_level(): return {"kind": "upgrade", "text": ("%s  Upgrade" % e) + ("     Hold %s to sell" % Settings.key_text("sell") if _sale_b else ""), "uid": a.uid}
			if _sale_b: return {"kind": "sell", "text": sale_text(a)}
		for s in b.of_kind("siren"):
			if _flat(s.global_position) < 5.0 + s.data.size.x * 0.5: return {"kind": "siren", "text": ("%s  Siren: ring for the boss" if GameState.waiting() else "%s  Siren console") % e}
		for s in b.working("armory"):
			if _flat(s.global_position) < 3.0 + s.data.size.x * 0.5: return {"kind": "armory", "text": "%s  Armory" % e}
		var sun: Dictionary = Game.dawn.use_target(p, e) if Game.dawn else {}
		if not sun.is_empty(): return sun
		var goal := Game.objectives.use_target(p, e) if Game.objectives else {}
		if not goal.is_empty(): return goal
		for s in b.of_kind("relay"):
			if _flat(s.global_position) < 3.0 + s.data.size.x * 0.5: return {"kind": "travel", "text": "Hold %s to travel" % e, "hold": HOLD, "uid": s.uid}
		var portals := b.working("portal")
		if b.town_hall and _flat(b.town_hall.global_position) < 8.5 and (not portals.is_empty() or not b.of_kind("relay").is_empty()):
			var d := {"kind": "travel", "text": "Hold %s to travel" % e, "hold": HOLD, "uid": b.town_hall.uid}
			if not portals.is_empty() and not _pad_on(): d.tap = {"kind": "portal"}; d.text = "%s  Portal     Hold %s to travel" % [e, e]
			elif TreasuryScreen.useful(): d.tap = {"kind": "treasury"}; d.text = "%s  Treasury     Hold %s to travel" % [e, e]
			return d
		if (b.town_hall and _flat(b.town_hall.global_position) < 8.5 and TreasuryScreen.useful()) or b.working("keeper").any(func(k: Building) -> bool: return _flat(k.global_position) < 4.5):
			return {"kind": "treasury", "text": "%s  Treasury" % e}
	elif p.distance_to(Vector3(11, 0, -8)) < 7.0: return {"kind": "siren", "text": "%s  Siren console" % e}
	if Game.terrain and Game.terrain.has_method("nearest_node"):
		var n: int = Game.terrain.call("nearest_node", p, 3.2)
		if n >= 0: return {"kind": "harvest", "text": "Hold %s to salvage. It's loud!" % e, "hold": Ambush.HOLD, "node": n}
	return {}

# ---------------------------------------------------------------- selling: one held key, in build mode and with the wrench out

## What the wrench points at and can be sold. A pad has no free button for it there: it sells in build mode.
var _sale_b: Building
## Build mode: what the sell key would do to the building in view, "" for nothing.
var _sale := ""
var _sale_t := 0.0
## Holding on sells the next building in view, but never asks for the same one twice.
var _sold_uid := -1
var _sold := {}

static func can_sell(b: Building) -> bool:
	return b != null and is_instance_valid(b) and not b.dead and not b.data.preplaced and not (b.data.kind == "dawn" and b.level >= DawnEngine.LIT)
static func sale_text(b: Building) -> String:
	return "Hold %s to sell %s for %s" % [Settings.key_text("sell"), b.data.name, Economy.cost_text(Game.build.sell_value(b))]
func aims_sale() -> bool: return _sale_b != null and is_instance_valid(_sale_b) and can_act() and not build_mode

func _wrench_sell(dt: float) -> void:
	if not can_act() or build_mode or input_blocked() or weapons.current_id() != "wrench": _sale_b = null; return
	if _pad_on(): return
	if not pressed("sell"): _sold_uid = -1
	var was := hold_progress; var x := _tap_hold("sell", HOLD, dt)
	if not aims_sale(): hold_progress = was
	if x == 2 and _sell(_sale_b): _held["sell"] = 0.0001; _scan = 0.0

func _sell(b: Building) -> bool:
	if b == null or not is_instance_valid(b) or b.uid == _sold_uid: return false
	if not Game.build.removed.is_connected(_on_sold): Game.build.removed.connect(_on_sold)
	_sold_uid = b.uid; _sold = {"uid": b.uid, "name": b.data.name, "for": Economy.cost_text(Game.build.sell_value(b))}
	Net.send_cmd(&"build", &"cmd_sell", [b.uid]); rig.grab()
	return true

func _on_sold(b: Building, destroyed: bool) -> void:
	if _sold.get("uid", -1) != b.uid: return
	if not destroyed and Game.hud: Game.hud.toast("Sold %s for %s" % [_sold.name, _sold["for"]], UI.GOLD)
	_sold = {}

func _flat(q: Vector3) -> float: return Vector2(q.x - global_position.x, q.z - global_position.z).length()

func _use(t: Dictionary) -> void:
	match t.kind:
		"siren": if Game.hud: Game.hud.open_siren()
		"dawn": Net.send_cmd(&"dawn", &"cmd_fire")
		"treasury": TreasuryScreen.open()
		"armory": if Game.hud: Game.hud.open_armory()
		"travel":
			var b: Building = Game.build.buildings.get(t.uid)
			if b and Game.hud: Game.hud.open_travel(b)
		"portal":
			var b: Building = Game.build.buildings.get(_last_portal)
			if b == null or b.data.kind != "portal":
				var all := Game.build.working("portal")
				if all.is_empty(): return
				b = all[-1]
			_pad_cd = 2.5; _last_portal = b.uid
			_portal_jump(b.global_position + (b.global_position - Vector3.ZERO).normalized() * (b.data.size.x * 0.5 + 0.8))
		"goal": Net.send_cmd(&"objectives", &"cmd_take", [t.uid]); rig.grab()
		"revive": Net.send_cmd(&"net", &"cmd_revive", [t.peer])
		"upgrade": Net.send_cmd(&"build", &"cmd_upgrade", [t.uid]); rig.wrench_swing(); Audio.play(&"wrench")
		"harvest":
			if Game.sys(&"terrain"): Net.send_cmd(&"terrain", &"cmd_harvest", [t.node])
			else: Game.terrain.cmd_harvest(t.node)
			rig.grab(); Audio.play(&"salvage")

func _open_console() -> void:
	if Game.hud == null: return
	if has_remote() or Game.build == null or Game.build.inside_border(global_position): Game.hud.open_siren()
	else: Game.hud.toast("Too far out. The Siren listens inside the base.", Color("ffc93c"))

## The building under the crosshair, or null.
func aimed_building(reach: float) -> Building:
	if Game.build == null: return null
	var from := eye_pos(); var dir := aim_dir()
	if overhead: from = camera.project_ray_origin(_cursor); dir = camera.project_ray_normal(_cursor); reach = 90.0
	# Terrain in the way hides what is behind it.
	var hit := ray(from, from + dir * reach, 1)
	if not hit.is_empty(): reach = from.distance_to(hit.position) + 0.6
	if Game.build.has_method("pick"): return Game.build.pick(from, dir, reach)
	return Game.build.nearest(from + dir * minf(reach, 3.0), 2.5)

func ray(from: Vector3, to: Vector3, mask := 3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

# ---------------------------------------------------------------- build mode

func set_build_mode(on: bool) -> void:
	if on == build_mode: return
	build_mode = on; picking = false; _mouse_dirty = true; _carried = null; _choose(null)
	# Building is done from above, always.
	if on: _set_overhead(true)
	if on and (not virtual_input or Game.flag("film")) and not Pad.active: open_menu()
	_run_from = Vector3.INF; _held.clear(); orders = {}; note_ok = false; _sale = ""; _sale_b = null; _sold_uid = -1; hold_progress = 0.0
	if not on: _set_overhead(false); _hide_ghost()
	_say("")
	weapons.cancel(); rig.build_changed()
	build_mode_changed.emit(on)
	if Game.hud:
		if on: Game.hud.open_build()
		elif Game.hud.has_method("close_build"): Game.hud.call("close_build")

func open_menu() -> void:
	_carried = null; _choose(null); picking = true; _mouse_dirty = true; _run_from = Vector3.INF; _hide_ghost(); _say("")
	if not overhead: _cursor = get_viewport().get_visible_rect().size * 0.5
## The building in hand. With a mouse a click only selects (_chosen), pulling it carries it and letting go puts it down. On a gamepad
## one press picks it up and the next puts it down.
var _carried: Building = null
var _chosen: Building = null
## Where the button went down on a building that may be pulled along. INF: it did not.
var _grip := Vector2.INF; var _grip_at := Vector3.ZERO
const PULL := 9.0
func chosen() -> Building:
	if _chosen != null and (not is_instance_valid(_chosen) or _chosen.dead or not _chosen.is_inside_tree()): _choose(null)
	return _chosen
func _choose(b: Building) -> void:
	_chosen = b; _grip = Vector2.INF
	if Game.build and Game.build.ghost: Game.build.ghost.mark(b)
	if b == null: return
	# Whoever selects something has nothing else in hand.
	build_id = ""; picking = false; _mouse_dirty = true; _hide_ghost(); _say("")
## True when it used this frame's click.
func _carry_input() -> bool:
	var b := Game.build
	if _carried == null and _grip != Vector2.INF:
		if not pressed("fire") or chosen() == null: _grip = Vector2.INF
		elif _cursor.distance_to(_grip) > PULL or build_point().distance_to(_grip_at) > 2.0: _carried = _chosen; build_rot = _carried.rot; Audio.play(&"build_rotate", -4.0, 0.8); rig.grab()
		if _carried == null: return true
	if _carried == null:
		if not just("fire") or _run_from != Vector3.INF: return false
		# With a building in hand a click only ever builds (owner's rule), and the click after one was placed does not grab it.
		# A gamepad always has one in hand, so there a press on a building still lifts it.
		if not _pad_on() and (build_id != "" and not picking or _t_placed > 0.0): return false
		var t := aimed_building(BUILD_REACH)
		if t == null or not BuildSystem.can_carry(t) and _pad_on():
			if _chosen and not picking: _choose(null)
			return false
		if not _pad_on(): _choose(t); _grip = _cursor if BuildSystem.can_carry(t) else Vector2.INF; _grip_at = build_point(); _run_wait = true; Audio.ui(&"ui_slider"); return true
		_carried = t; build_rot = t.rot; picking = false; _mouse_dirty = true; _run_wait = true; _last_place = Vector3.INF; Audio.play(&"build_rotate", -4.0, 0.8); rig.grab()
	if not BuildSystem.can_carry(_carried): _carried = null; _hide_ghost(); _say(""); return true
	var d := _carried.data; var at := b.snap(build_point(), d.id, build_rot); var why := b.why_not(d.id, at, build_rot, _carried)
	b.ghost.reach(null); b.ghost.show_at(d.id, at, posmod(build_rot, 8), why == "", _carried.level); note_ok = why == ""; _say(why if why != "" else "Let go to put the %s down" % d.name if not _pad_on() else "Put the %s down" % d.name)
	if not _pad_on():
		if pressed("fire"): return true
		if why == "": Net.send_cmd(&"build", &"cmd_carry", [_carried.uid, at, build_rot]); _place_cd = 0.25; _thump(1)
		else: Audio.play(&"build_deny", -4.0)
		_carried = null; _grip = Vector2.INF; _hide_ghost(); _say(""); return true
	if _run_wait:
		if not pressed("fire"): _run_wait = false
		return true
	if just("fire"):
		if why == "": Net.send_cmd(&"build", &"cmd_carry", [_carried.uid, at, build_rot]); _carried = null; _run_wait = true; _last_place = at; _place_cd = 0.25; _thump(1); _hide_ghost()
		else: Audio.play(&"build_deny", -4.0)
	return true
## With a mouse one order is one building: then the hand is empty again. Shift keeps it for more.
const AFTER := 0.45
var _t_placed := 0.0
func _placed() -> void:
	if _pad_on() or virtual_input or pressed("sprint"): return
	_t_placed = AFTER; build_id = ""; _run_wait = true; _hide_ghost(); _say("")
## Something was chosen: the menu goes, the hologram comes.
func picked() -> void: picking = false; _mouse_dirty = true
func menu_open() -> bool: return build_mode and (picking or Pad.active or (virtual_input and not Game.flag("film")))

## The build bar calls this for the card in front.
func select_building(id: String) -> void:
	_choose(null); build_id = id; _carried = null
	if not build_mode: set_build_mode(true); build_id = id; picking = false
	rig.build_changed()

func _set_overhead(on: bool) -> void:
	if on == overhead: return
	overhead = on; _mouse_dirty = true
	if on and from_top(): yaw = top.heading; rotation.y = yaw
	if on:
		var was := _over_pos + _over_off; var turned := _over_yaw + _over_turn
		_over_pos = global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0, -6); _over_pos.y = _ground(_over_pos)
		_over_yaw = yaw; _over_off = was - _over_pos if _over > 0.0 else Vector3.ZERO; _over_turn = angle_difference(yaw, turned) if _over > 0.0 else 0.0
		if not from_top() or _pad_on(): _cursor = get_viewport().get_visible_rect().size * 0.5
		if _over == 0.0: _tip_over = 0.0
	turning = false; _right_at = Vector2.INF

func set_cursor(p: Vector2) -> void: _cursor = p

var _shown_id := ""
func _build_input(dt: float) -> void:
	_place_cd -= dt; _t_placed -= dt
	if not can_act(): return
	if just("build_mode"):
		if _carried: _carried = null; _run_wait = true; _hide_ghost(); _say(""); return
		if build_mode and not menu_open(): open_menu(); Audio.ui(&"ui_slider")
		else: set_build_mode(not build_mode)
	if not build_mode or Game.build == null: return
	if build_id != _shown_id: _shown_id = build_id; rig.build_changed()
	if overhead:
		var mv := _move_input()
		_over_pos += Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y) * dt * (46.0 if pressed("sprint") else 26.0)
		_over_pos = Terrain.hold(_over_pos); _over_pos.y = _ground(_over_pos)
	if just("dash") and _pad_on():
		if _run_from != Vector3.INF: _run_from = Vector3.INF; _run_wait = true; return
		set_build_mode(false); return
	if _run_from != Vector3.INF and just("alt_fire"): _run_from = Vector3.INF; _run_wait = true; _right_at = Vector2.INF; Audio.play(&"build_rotate", -6.0, 0.7); return
	if _right_button(dt): return
	_orders(dt)
	# The mouse's right button was handled above, see _right_button().
	if just("alt_fire") and _pad_on():
		set_build_mode(false); return
	# The pointer is on the menu, not on the ground behind it.
	if overhead and _run_from == Vector3.INF and not _pad_on() and Game.hud and Game.hud.build_bar.covers(_cursor): _hide_ghost(); _say(""); return
	if _carry_input(): return
	if build_id == "" or picking and not _pad_on():
		_hide_ghost(); note_ok = false
		if not picking: _say("")
		return
	if BuildPlan.can_run(DB.building(build_id)): _run_input(); return
	_run_from = Vector3.INF
	var at := build_point()
	var pos := Game.build.snap(at, build_id, build_rot)
	var why: String = Game.build.update_ghost(build_id, at, build_rot, true) if Game.build.has_method("update_ghost") else Game.build.why_not(build_id, pos, build_rot)
	note_ok = why == ""
	_say(why if why != "" else Game.build.ghost.cover_text)
	# The click that put a carried building down does not build another one.
	if _run_wait:
		if pressed("fire"): return
		_run_wait = false
	# A quick click can come and go within one slow frame: it still counts.
	if not pressed("fire") and not just("fire"): _last_place = Vector3.INF; return
	if _place_cd > 0.0 or pos.is_equal_approx(_last_place): return
	if why == "":
		Net.send_cmd(&"build", &"cmd_place", [build_id, pos, build_rot])
		_last_place = pos; _place_cd = 0.07
		_thump(1); _placed()
	elif just("fire"): Audio.play(&"build_deny", -4.0); _place_cd = 0.2

## Where the crosshair (or the overhead cursor) meets the ground.
func build_point() -> Vector3:
	var from := eye_pos(); var dir := aim_dir(); var reach := BUILD_REACH if _run_from == Vector3.INF else RUN_REACH
	if overhead: from = camera.project_ray_origin(_cursor); dir = camera.project_ray_normal(_cursor); reach = 120.0
	var hit := ray(from, from + dir * reach, 1)
	if not hit.is_empty(): return hit.position
	# A ray that runs exactly along an edge of the height map slips through it. The heights still know where it lands.
	if dir.y < -0.02:
		var far := (from.y - _ground(from)) / -dir.y
		for k in 3: far = (from.y - _ground(from + dir * far)) / -dir.y
		if far <= reach: return from + dir * far
	var p := from + Vector3(dir.x, 0, dir.z).normalized() * minf(reach, RUN_REACH)
	p = Terrain.hold(p); p.y = _ground(p)
	return p

## Walls and floor traps: press where the row starts, pull, let go. A click is a row of one.
func _run_input() -> void:
	var b := Game.build; var at := build_point(); var d := DB.building(build_id)
	if _run_wait:
		if pressed("fire"): _hide_ghost(); _say(""); return
		_run_wait = false
	if _run_from == Vector3.INF and just("fire"): _run_from = at
	var going := _run_from != Vector3.INF
	var o := b.plan.drag(build_id, _run_from if going else at, at, build_rot)
	var run := b.plan.run(o.id, o.from, o.rot, o.dir, o.n)
	b.ghost.show_run(run)
	if run.count != _run_n:
		if going and run.count > _run_n: Audio.play(&"build_rotate", -10.0, minf(1.6, 0.9 + run.count * 0.03))
		_run_n = run.count
	note_ok = run.count > 0
	if run.count == 0: _say(run.why)
	elif not going and run.rows[0].swap: _say("Replaces the %s   %s" % [run.rows[0].swap.data.name, Economy.cost_text(run.cost)])
	elif not going: _say("")
	else:
		var words := "%d x %s   %s" % [run.count, d.name, Economy.cost_text(run.cost)]
		if run.unpaid > 0: words += "   %s for %d more" % [run.why if run.blocked == 0 else "No coins", run.unpaid]
		elif run.blocked > 0: words += "   %d blocked" % run.blocked
		_say(words)
	if not going or pressed("fire"): return
	_run_from = Vector3.INF
	if run.count == 0: Audio.play(&"build_deny", -4.0); return
	Net.send_cmd(&"build", &"cmd_place_run", [o.id, o.from, o.rot, o.dir, o.n])
	_thump(run.count); _placed()

## Every order lands with a dip of the head, deeper the more goes up.
func _thump(n: int) -> void:
	var k := minf(1.0, 0.25 + n * 0.04)
	rig.slam(); add_shake(0.07 + 0.12 * k); _land_v -= 0.55 * k + 0.15; Pad.rumble(0.25 + 0.2 * k, 0.3 + 0.4 * k, 0.09 + 0.1 * k)

# Orders for more than one building. On a pad three buttons each carry two of them: tap for one, hold for the other.
# On a keyboard selling is held too: it cannot be taken back.
#   sell (hold) / take back (tap)     move the line (hold) / turn (tap)     upgrade the group (hold) / this one (tap)
# None of them sits on the aiming stick: fixing is a click of the walking one.
const RUN_REACH := 75.0
const VIEW := 45.0
## What the order keys would do right now, for the HUD: {up, fix, move, name, one}. Empty outside build mode.
var orders := {}
## The prompt is news, not a refusal.
var note_ok := false
var _run_from := Vector3.INF
var _run_n := 0
## A cancelled drag: nothing starts until the button is let go.
var _run_wait := false
var _held := {}
var _orders_t := 0.0

## 0 nothing yet, 1 it was a tap, 2 it has been held long enough (once).
func _tap_hold(a: String, need: float, dt: float) -> int:
	var t: float = _held.get(a, 0.0)
	if pressed(a):
		if t < 0.0 or (t == 0.0 and not just(a)): return 0
		t += dt
		if t >= need: _held[a] = -1.0; return 2
		_held[a] = t
		if t > 0.1: hold_progress = t / need
		return 0
	_held[a] = 0.0
	return 1 if t > 0.0 or (t == 0.0 and just(a)) else 0

func _one_button(a: String, b: String) -> bool: return not Settings.pad_codes(a).is_empty() and Settings.pad_codes(a) == Settings.pad_codes(b)

func _orders(dt: float) -> void:
	var sold := false; var undo := false; var turn := false; var move := false; var fix := false; var up := 0; hold_progress = 0.0
	if _pad_on():
		var x := _tap_hold("sell", HOLD, dt); sold = x == 2; undo = x == 1 if _one_button("sell", "build_undo") else just("build_undo")
		if Terrain.canyon() and _one_button("rotate_build", "build_move"): var y := _tap_hold("rotate_build", HOLD, dt); turn = y == 1; move = y == 2
		else: turn = just("rotate_build"); move = just("build_move") and not _one_button("rotate_build", "build_move")
		up = _tap_hold("build_upgrade", HOLD, dt)
		if _one_button("build_fix", "build_upgrade"): fix = up == 1; up = 2 if up == 2 else 0
		else: fix = _tap_hold("build_fix", HOLD, dt) == 1  # Held, the same click hurries the overhead view along.
	else:
		sold = _tap_hold("sell", HOLD, dt) == 2; undo = just("build_undo"); turn = just("rotate_build"); move = just("build_move"); fix = just("build_fix")
		up = _tap_hold("build_upgrade", HOLD, dt)
	var b := Game.build; _orders_t -= dt
	_sale_t -= dt
	if _sale_t <= 0.0:
		_sale_t = 0.1; var seen := chosen() if chosen() else aimed_building(BUILD_REACH); _sale = sale_text(seen) if can_sell(seen) else ""
		if b.ghost: b.ghost.reach(seen if build_id == "" and not picking and _carried == null else null)
	if not pressed("sell"): _sold_uid = -1
	if turn: build_rot = (build_rot + 1) % 8; Audio.play(&"build_rotate", -6.0)
	if not (sold or undo or move or fix or up > 0) and _orders_t > 0.0: return
	_orders_t = 0.25
	var aim := chosen() if chosen() else aimed_building(BUILD_REACH); var near := build_point() if overhead else global_position
	if sold and _sell(aim): _sale = ""; _sale_t = 0.0
	if sold and not _pad_on(): _held["sell"] = 0.0001
	if undo: Net.send_cmd(&"build", &"cmd_undo"); rig.grab()
	if move and Terrain.canyon():
		var m := b.plan.plan_move(aim); Net.send_cmd(&"build", &"cmd_move_line", [aim.uid if aim else 0])
		if m.why == "": _thump(m.list.size())
	if fix:
		var f := b.plan.plan_fix(near, BuildPlan.HERE); Net.send_cmd(&"build", &"cmd_fix", [near, BuildPlan.HERE]); rig.wrench_swing()
		if f.count > 0: _thump(f.rows.size())
	var group := b.plan.pick_group(aim, near, VIEW, camera)
	if up == 1:
		if aim: Net.send_cmd(&"build", &"cmd_upgrade", [aim.uid]); rig.wrench_swing()
	elif up == 2:
		var list: Array[Building] = group.list
		if list.is_empty(): Audio.play(&"build_deny", -4.0)
		else: Net.send_cmd(&"build", &"cmd_upgrade_many", [BuildPlan.uids(list)]); rig.wrench_swing(); _thump(b.plan.plan_upgrade(list).count)
	orders = {"up": b.plan.plan_upgrade(group.list), "name": group.name, "one": aim, "fix": b.plan.plan_fix(near, BuildPlan.HERE), "move": b.plan.plan_move(aim) if Terrain.canyon() else {}}
	b.ghost.show_lost(orders.fix.rows)

func _hide_ghost() -> void:
	if Game.build and Game.build.has_method("update_ghost"): Game.build.update_ghost("", Vector3.ZERO, 0, false)
