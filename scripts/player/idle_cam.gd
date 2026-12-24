class_name IdleCam extends Node
## Hands off for a while and the village runs itself: the camera leaves the player's head and flies slow rounds over the
## battle, one shot after another. Any key, mouse move or pad input brings it straight back, and is not also a shot.
## Local to each machine: in co-op everybody rests on their own.
## The Watch key starts it at once, as soon as the village runs itself. Then left and right change the picture, a bump of the
## mouse does nothing, and any other key brings the player back.
##
## A shot is a path and something to look at. Before it starts the whole path is checked: inside the cliffs, above every
## roof and treetop, no giant in the way, a clear view. A shot that does not fit is skipped. While it flies, the roof
## below is measured again every frame, because the village keeps building.
const WAIT := 45.0
const FADE := 0.55
## Metres kept from the cliffs, and above anything that stands.
const MARGIN := 7.0
const CLEAR := 3.0
const SAMPLES := 28
const FOV := 58.0
const NUDGE := 7.0
## Bridges, wagons, guardians and Evil Towers: metres kept from them all around, and how far ahead of the lens stays free.
const GAP := 5.0
const AHEAD := 18.0

var flying := false
## Started with the Watch key.
var watching := false
## The Watch key is no way out of a bite: nobody leaves their body this soon after being hurt.
const HURT := 3.0
## Seconds since this player last touched anything.
var still := 0.0
## Tests shorten this.
var wait := WAIT
## Name of the shot on screen, for tests and pictures.
var shot := ""
var cam: Camera3D
var _veil: ColorRect
var _path := Callable(); var _look := Callable()
var _t := 0.0; var _len := 1.0; var _y := PackedFloat32Array(); var _lift := 0.0
var _next := 0; var _round := 0
var _nudge := 0.0; var _seen := Vector2.ZERO
var _check_t := 0.0; var _swept := false; var _want := ""
var _tops := {}            ## 4 m cell -> top of the tallest prop there
var _big: Array[Dictionary] = []   ## {node, mesh, box}: big pieces to fly around, not over. No collider knows their shape.

func _ready() -> void:
	name = "IdleCam"
	cam = Camera3D.new(); cam.name = "View"; cam.fov = FOV; cam.near = 0.1; cam.far = 900.0; cam.current = false; add_child(cam)
	_veil = ColorRect.new(); _veil.color = Color(0.05, 0.03, 0.05, 0.0); _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; _veil.visible = false
	Game.hud.root.add_child(_veil); Game.hud.root.move_child(_veil, 0); _veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var strip := WatchStrip.new(); strip.name = "WatchStrip"; Game.hud.root.add_child(strip); Game.hud.root.move_child(strip, 1)
	GameState.phase_changed.connect(func(p: GameState.Phase) -> void: if p == GameState.Phase.BOSS: _want = "giant")

## The player is letting the village do it.
func resting() -> bool: return flying or still >= wait

# ---------------------------------------------------------------- the player's hands

func _input(e: InputEvent) -> void:
	var p := Game.player
	if p == null or p.virtual_input or (Game.hud.background and Game.hud.background.away): return
	if watching:
		if e is InputEventMouseMotion or e is InputEventJoypadMotion or not e.is_pressed() or e.is_echo():
			if not e is InputEventKey and not e is InputEventJoypadButton: get_viewport().set_input_as_handled()
			return
		p.eat(e); get_viewport().set_input_as_handled(); var d := _turn(e)
		if d != 0: change(d)
		else: stop()
		return
	if InputMap.has_action("watch") and e.is_action_pressed("watch") and _may():
		p.eat(e); get_viewport().set_input_as_handled()
		if flying: watching = true
		else: watch()
		return
	if not _means_it(e): return
	still = 0.0
	if not flying: return
	stop(); p.eat(e)
	get_viewport().set_input_as_handled()

func _means_it(e: InputEvent) -> bool:
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton: return e.is_pressed()
	# A worn stick is never quite in the middle.
	if e is InputEventJoypadMotion: return absf(e.axis_value) > maxf(0.3, float(Settings.get_v("pad_deadzone")) + 0.1)
	if e is InputEventMouseMotion: _nudge += e.relative.length(); return _nudge > NUDGE
	return false

static func _turn(e: InputEvent) -> int:
	if e is InputEventKey: return -1 if e.physical_keycode in [KEY_LEFT, KEY_A] else 1 if e.physical_keycode in [KEY_RIGHT, KEY_D] else 0
	if e is InputEventJoypadButton: return -1 if e.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER] else 1 if e.button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER] else 0
	return 0

## Sit back at once. Also a button on the Treasury card.
func watch() -> void:
	var p := Game.player; var no := ""
	if p == null or not _may(): return
	if not Game.hud.background.steady(): no = "You can watch as soon as the village runs itself"
	elif p._clock - p._last_hit < HURT: no = "Not while they bite you"
	if no == "": start()
	if flying: watching = true
	elif no == "": no = "Nothing to see right now"
	if no != "": Audio.ui(&"ui_deny"); Game.hud.toast(no, UI.GOLD)

## The next picture that fits, or the one before.
func change(d: int) -> void:
	var list: Array[String] = FINALE if GameState.phase == GameState.Phase.BOSS else ROUND
	_want = ""
	if d < 0: _next = posmod(_next - 2, list.size())
	if _pick_shot(d): _swept = Game.dawn != null and Game.dawn.sweeping; _aim(0.0); Audio.ui(&"ui_click")

## The bot has no keyboard: read what it would press.
func _bot_moves(p: PlayerController) -> bool:
	var look := Vector2(p.yaw, p.pitch); var moved := not look.is_equal_approx(_seen); _seen = look
	return moved or p._v_move != Vector2.ZERO or not p._v_queue.is_empty() or p._v_down.values().has(true)

# ---------------------------------------------------------------- start and stop

func _may() -> bool:
	var p := Game.player; var h := Game.hud
	return p != null and p.can_act() and not p.build_mode and not p.ui_open and not h.any_open() and GameState.active() and Game.build != null and Game.terrain != null and not get_tree().paused

func start() -> void:
	if flying: return
	if _tops.is_empty(): _survey()
	if not _pick_shot(): still = wait - 5.0; return
	flying = true; Game.player.away = true; _swept = Game.dawn != null and Game.dawn.sweeping
	_veil.visible = true; _veil.color.a = 1.0
	cam.make_current(); _aim(0.0)

func stop() -> void:
	if not flying: return
	flying = false; watching = false; still = 0.0; shot = ""; _veil.visible = false
	var p := Game.player
	if p and is_instance_valid(p) and p.camera: p.away = false; p.camera.make_current()
	cam.current = false

func _process(dt: float) -> void:
	_nudge = maxf(0.0, _nudge - dt * 12.0)
	var p := Game.player
	if p == null: return
	if p.virtual_input and _bot_moves(p): still = 0.0; stop()
	if not _may():
		still = 0.0; stop(); return
	still += dt
	if not flying:
		if still >= wait and Game.hud.background.steady(): start()
		return
	dt = minf(dt, 0.1); _t += dt
	_aim(dt)
	# A dip to dark hides every cut.
	_veil.color.a = clampf(maxf(1.0 - _t / FADE, (_t - _len) / FADE + 1.0), 0.0, 1.0)
	_check_t -= dt
	if _check_t <= 0.0: _check_t = 0.3; _watch()
	if _t >= _len and not _pick_shot():
		if watching: _t = 0.0
		else: stop(); still = wait - 5.0

## Things worth cutting to, and things worth getting out of the way of.
func _watch() -> void:
	var sweep := Game.dawn != null and Game.dawn.sweeping
	if sweep and not _swept and shot != "sun" and _t > 4.0: _want = "sweep"
	_swept = sweep
	var at := cam.global_position
	if _want != "" or _giant_near(at, 7.0) or _boxed(at, at - cam.global_basis.z * AHEAD): _len = minf(_len, _t + FADE)

## One look along the path. Reduced motion (screen shake turned off) holds every picture still.
func _aim(dt: float) -> void:
	var u := 0.5 if float(Settings.get_v("shake")) <= 0.0 else clampf(_t / _len, 0.0, 1.0)
	var at: Vector3 = _path.call(u); at = Terrain.hold(at, MARGIN)
	var f := u * SAMPLES; var i := mini(int(f), SAMPLES - 1)
	var y := maxf(at.y, lerpf(_y[i], _y[i + 1], f - i))
	# The village may have grown under us since.
	var need := maxf(0.0, _roof(at) + CLEAR - y); _lift = need if dt <= 0.0 else maxf(lerpf(_lift, need, 1.0 - exp(-dt * 2.0)), need - 1.5)
	at.y = y + _lift
	var to: Vector3 = _look.call(u)
	if at.distance_squared_to(to) > 1.0: cam.look_at_from_position(at, to)

# ---------------------------------------------------------------- what is in the way

## Tops of trees, wrecks and rocks. The colliders of the scenery only reach as high as people do.
func _survey() -> void:
	_tops[Vector2i(9999, 9999)] = 0.0
	var big: Array[Node] = []; var wall: Node = Game.terrain.scenery.get("wall") if Game.terrain.scenery else null
	if wall: for q: Dictionary in wall._spans + wall.guardians: big.append(q.node)
	if Game.dread: for q: Dictionary in Game.dread.towers: big.append(q.node)
	for n in big:
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if m.mesh and m.mesh.get_surface_count() > 0 and m.mesh.get_aabb().size.length() > 3.0: _big.append({"node": m, "mesh": m.mesh.generate_triangle_mesh(), "box": m.mesh.get_aabb()})
	if Game.terrain.scenery == null: return
	for p: Dictionary in Game.terrain.scenery._props:
		var t: Transform3D = p.t; var box := t * PropLib.mesh(p.id).get_aabb()
		for z in range(floori(box.position.z * 0.25), floori(box.end.z * 0.25) + 1):
			for x in range(floori(box.position.x * 0.25), floori(box.end.x * 0.25) + 1):
				var c := Vector2i(x, z); _tops[c] = maxf(float(_tops.get(c, -INF)), box.end.y)

## Highest thing within a few metres.
func _roof(p: Vector3) -> float:
	var y := Game.terrain.height_at(p.x, p.z)
	var cx := floori(p.x * 0.25); var cz := floori(p.z * 0.25)
	for j in 3: for i in 3: y = maxf(y, float(_tops.get(Vector2i(cx + i - 1, cz + j - 1), -INF)))
	for b in Game.build.in_radius(p, 11.0):
		if b.edge_distance(p) < 4.0: y = maxf(y, b.position.y + b.height() + 1.0)
	return y

## A big piece within GAP of the lens, or right in front of it. The feelers go out to all sides, so the inside of a wagon counts too.
func _boxed(at: Vector3, to: Vector3) -> bool:
	var fwd := at.direction_to(to); var right := fwd.cross(Vector3.UP).normalized(); var up := right.cross(fwd); var ends: Array[Vector3] = []
	for x in 3: for y in 3: for z in 3: if x != 1 or y != 1 or z != 1: ends.append(at + Vector3(x - 1, y - 1, z - 1).normalized() * GAP)
	for v: Vector2 in [Vector2.ZERO, Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.22), Vector2(0, -0.22)]: ends.append(at + (fwd + right * v.x + up * v.y) * AHEAD)
	var near: Array[Dictionary] = _big.filter(func(q: Dictionary) -> bool: return is_instance_valid(q.node) and (q.box as AABB).grow(AHEAD * 1.2).has_point((q.node as Node3D).to_local(at)))
	for e in ends: if _strikes(at, e, near): return true
	return false

func _strikes(a: Vector3, b: Vector3, among: Array[Dictionary]) -> bool:
	for q in among:
		if not is_instance_valid(q.node) or not (q.node as Node3D).is_visible_in_tree(): continue
		var inv := (q.node as Node3D).global_transform.affine_inverse(); var box: AABB = q.box; var la := inv * a; var lb := inv * b
		if box.has_point(la) or box.intersects_segment(la, lb) != null: if not (q.mesh as TriangleMesh).intersect_segment(la, lb).is_empty(): return true
	return false

func _giant_near(p: Vector3, gap: float) -> bool:
	for g: BigEnemy in Game.horde.bigs if Game.horde else []:
		if g == null or not is_instance_valid(g) or g.dead: continue
		if p.y < g.global_position.y + g.height + 3.0 and Vector2(p.x - g.global_position.x, p.z - g.global_position.z).length() < g.radius + gap: return true
	return false

## Heights for the whole path, or false when it does not fit.
func _plan() -> bool:
	var need := PackedFloat32Array()
	for i in SAMPLES + 1:
		var at: Vector3 = _path.call(i / float(SAMPLES)); at = Terrain.hold(at, MARGIN)
		var up := maxf(at.y, _roof(at) + CLEAR)
		if up > at.y + 16.0: return false
		at.y = up
		if _giant_near(at, 9.0): return false
		need.append(up)
	# Rise before the roof and sink after it, in one soft line.
	_y.resize(SAMPLES + 1)
	var wide := PackedFloat32Array()
	for i in SAMPLES + 1:
		var m := need[i]
		for k in range(maxi(0, i - 3), mini(SAMPLES, i + 3) + 1): m = maxf(m, need[k])
		wide.append(m)
	for i in SAMPLES + 1:
		var s := 0.0; var n := 0
		for k in range(maxi(0, i - 3), mini(SAMPLES, i + 3) + 1): s += wide[k]; n += 1
		_y[i] = maxf(need[i], s / n)
	# Nor through a bridge or a wagon, and the thing to look at has to be in sight most of the time.
	var hidden := 0
	for i in SAMPLES + 1:
		var from: Vector3 = _path.call(i / float(SAMPLES)); from = Terrain.hold(from, MARGIN); from.y = _y[i]
		var to: Vector3 = _look.call(i / float(SAMPLES))
		if _boxed(from, to): return false
		if _strikes(from, to, _big): hidden += 1
	if hidden > SAMPLES / 3: return false
	# Somebody's roof right in front of the lens is no view.
	var space := Game.player.get_world_3d().direct_space_state
	for u: float in [0.1, 0.5, 0.9]:
		var from: Vector3 = _path.call(u); from = Terrain.hold(from, MARGIN); from.y = _y[roundi(u * SAMPLES)]
		var to: Vector3 = _look.call(u); var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3))
		if not hit.is_empty() and from.distance_to(hit.position) < 14.0: return false
	return true

# ---------------------------------------------------------------- the shots

const ROUND: Array[String] = ["line", "sun", "charge", "village", "high"]
const FINALE: Array[String] = ["giant", "under", "line", "giant", "sun"]

func _pick_shot(way := 1) -> bool:
	var boss := GameState.phase == GameState.Phase.BOSS
	var list: Array[String] = FINALE if boss else ROUND
	var tries: Array[String] = []
	if _want != "": tries.append(_want); _want = ""
	for k in list.size(): tries.append(list[posmod(_next + k * way, list.size())])
	for k in tries.size():
		for side: float in ([1.0, -1.0] if (_round + k) % 2 == 0 else [-1.0, 1.0]):
			if not _fits(tries[k], side): continue
			shot = tries[k]; _t = 0.0; _lift = 0.0; _round += 1
			var at := list.find(shot)
			if at >= 0: _next = (at + 1) % list.size()
			return true
	return false

## As drawn, or else higher up, over the bridges.
func _fits(id: String, side: float) -> bool:
	for rise: float in [0.0, 9.0, 18.0]:
		if not _frame(id, side): return false
		var low := _path
		if rise > 0.0: _path = func(u: float) -> Vector3: return low.call(u) + Vector3.UP * rise
		if _plan(): return true
	return false

## Where the fighting is: [middle of the front line, outward]. On the ring map the most crowded side.
func _front() -> Array[Vector3]:
	if Terrain.canyon(): return [Vector3(0, 0, Game.build.front()), Vector3.FORWARD]
	var d := Vector3.FORWARD; var p := Game.horde.densest_point() if Game.horde else Vector3.INF
	if p != Vector3.INF and Vector2(p.x, p.z).length() > 5.0: d = Vector3(p.x, 0, p.z).normalized()
	elif Game.dawn and is_instance_valid(Game.dawn.b): d = Game.build.outward(Game.dawn.b.position)
	var r := 20.0
	while r < Land.valley - 48.0 and Game.build.border_distance(d * r) <= 0.0: r += 3.0
	return [d * r, d]

static func _ease(u: float) -> float: return lerpf(u, smoothstep(0.0, 1.0, u), 0.35)

## Sets path, look and length for a shot. False when there is nothing to film.
func _frame(id: String, side: float) -> bool:
	var f := _front(); var c := f[0]; var out := f[1]; var across := out.cross(Vector3.UP) * side
	var gy := Game.terrain.height_at(c.x, c.z)
	match id:
		"line":  # Along the wall, just behind it, looking up at what comes.
			_len = 17.0
			if Terrain.canyon():
				_path = func(u: float) -> Vector3: return c - out * 17.0 + across * lerpf(-33.0, 33.0, _ease(u)) + Vector3.UP * (gy + 11.0)
				_look = func(u: float) -> Vector3: return c + out * 24.0 + across * lerpf(-8.0, 18.0, _ease(u)) + Vector3.UP * (gy + 1.0)
			else:
				var r := c.length()
				_path = func(u: float) -> Vector3: return out.rotated(Vector3.UP, side * lerpf(-0.42, 0.42, _ease(u))) * (r - 17.0) + Vector3.UP * (gy + 12.0)
				_look = func(u: float) -> Vector3: return out.rotated(Vector3.UP, side * lerpf(-0.18, 0.3, _ease(u))) * (r + 24.0) + Vector3.UP * (gy + 1.0)
		"charge":  # Over their heads toward the village: every gun fires at us.
			_len = 16.0
			_path = func(u: float) -> Vector3: return c + out * lerpf(50.0, 24.0, _ease(u)) + across * lerpf(26.0, 6.0, _ease(u)) + Vector3.UP * (gy + lerpf(17.0, 12.0, _ease(u)))
			_look = func(u: float) -> Vector3: return c - out * 14.0 - across * lerpf(6.0, 0.0, u) + Vector3.UP * (gy + 3.0)
		"high":  # The whole field in one picture.
			_len = 18.0
			_path = func(u: float) -> Vector3: return c - out * lerpf(66.0, 42.0, _ease(u)) + across * lerpf(14.0, -10.0, _ease(u)) + Vector3.UP * (gy + lerpf(46.0, 36.0, _ease(u)))
			_look = func(_u: float) -> Vector3: return c + out * 26.0 + Vector3.UP * gy
		"village":
			_len = 18.0; var home := Game.build.town_hall
			if not is_instance_valid(home): return false
			var o := home.position; var a0 := atan2(out.x, out.z) + PI - side * 0.4
			_path = func(u: float) -> Vector3: var a := a0 + side * 1.75 * _ease(u); return o + Vector3(sin(a) * 31.0, lerpf(17.0, 23.0, u), cos(a) * 31.0)
			_look = func(_u: float) -> Vector3: return o + Vector3.UP * 5.0
		"sun":
			var s := _sun()
			if s == null: return false
			_len = 16.0; var o := s.position; var h := s.height(); var back := -Game.build.outward(o); var a0 := atan2(back.x, back.z)
			_path = func(u: float) -> Vector3: var a := a0 + side * lerpf(-1.15, 1.0, _ease(u)); return o + Vector3(sin(a) * 29.0, h * 0.75 + 5.0 * u, cos(a) * 29.0)
			_look = func(_u: float) -> Vector3: return o + Vector3.UP * h * 0.62
		"sweep":  # Over the shoulder of the engine, along the blade.
			var s := _sun(); var d := Game.dawn
			if s == null or not d.sweeping: return false
			_len = 7.0; var o := s.position; var h := s.height(); var away := Game.build.outward(o)
			_path = func(u: float) -> Vector3: return o - away * lerpf(21.0, 26.0, u) + away.cross(Vector3.UP) * side * lerpf(12.0, 8.0, u) + Vector3.UP * (h + 5.0)
			_look = func(_u: float) -> Vector3: return o + (away * 44.0 + Vector3(-sin(d._yaw), 0, -cos(d._yaw)) * 22.0) + Vector3.UP * 3.0
		"giant", "under":
			var g: BigEnemy = Game.bosses.colossus if Game.bosses else null
			if not is_instance_valid(g) or g.dead or not g.is_inside_tree(): return false
			var home := Vector3(-g.global_position.x, 0, -g.global_position.z); var a0 := atan2(home.x, home.z) if home.length() > 1.0 else 0.0
			# It walks: remember where it was last seen, so its fall does not cut the film.
			var last := [g.global_position]
			var spot := func() -> Vector3:
				if is_instance_valid(g): last[0] = g.global_position
				var q: Vector3 = last[0]
				return q
			if id == "giant":
				_len = 17.0
				_path = func(u: float) -> Vector3: var a := a0 + side * lerpf(-0.85, 0.75, _ease(u)); var q: Vector3 = spot.call(); return q + Vector3(sin(a) * 47.0, lerpf(12.0, 26.0, _ease(u)), cos(a) * 47.0)
				_look = func(_u: float) -> Vector3: var q: Vector3 = spot.call(); return q + Vector3.UP * 17.0
			else:
				_len = 13.0
				_path = func(u: float) -> Vector3: var a := a0 + side * 0.28; var q: Vector3 = spot.call(); return q + Vector3(sin(a), 0, cos(a)) * lerpf(62.0, 50.0, _ease(u)) + Vector3.UP * 7.0
				_look = func(u: float) -> Vector3: var q: Vector3 = spot.call(); return q + Vector3.UP * lerpf(14.0, 22.0, u)
		_: return false
	return true

func _sun() -> Building:
	return Game.dawn.b if Game.dawn and is_instance_valid(Game.dawn.b) and Game.dawn.b.level >= 2 else null
