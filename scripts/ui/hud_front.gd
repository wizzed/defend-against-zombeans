class_name HudFront extends HudPart
## The battlefield as one small picture: home, the edge of the base, and trouble along it. HOLDING, UNDER PRESSURE or BREACHED.
## Also watches the Town Hall and counts who got in, for HudStatus.
## Canyon: home at the bottom, fortress at the top, the line in three parts (left, middle, right).
## Ring map: home in the middle, the border around it in four parts (north, east, south, west).
## Every state has its own shape as well as a colour: a straight line holds, a bent one is pushed, a gap is broken.
signal breach(sides: Array[int])
signal hall_hit
## Ground was won or lost. side is -1 on the canyon.
signal moved(won: bool, side: int)
enum { HOLD, PUSHED, BREAK }
const LINE_SIDES: Array[String] = ["LEFT", "MIDDLE", "RIGHT"]
const RING_SIDES: Array[String] = ["NORTH", "EAST", "SOUTH", "WEST"]
const ZONES: Array[String] = ["starting line", "meadow", "pines", "scrap yard", "hilltop"]
const MAP := Rect2(15, 66, 160, 164)
const DIRS := 24
## Seconds a worse state stays up, so the picture never flickers.
const KEEP := 2.5
## Seconds before the same side may raise the alarm again.
const QUIET_FOR := 15.0

var state := HOLD
var sides: Array[int] = []
## North edge now, and the furthest north it has been this run (canyon).
var line := Terrain.FRONT
var best := Terrain.FRONT
var ring := false
var _known := NAN
var _spot := {}
var _reach := PackedFloat32Array(); var _was := PackedFloat32Array()
var _cells: Array[PackedInt32Array] = []
var _heat: Array[Vector2] = []; var _keep: Array[float] = []; var _cool: Array[float] = []; var _hole: Array[float] = []; var _core: Array[float] = []
var _y := Vector2.ZERO
var _t := 0.0; var _settle := -1.0; var _hall_t := 0.0; var _hall_cool := 0.0
var _moment := 0.0; var _won := true; var _from := 0.0; var _grow := Vector2.ZERO
## Zombies inside the base right now.
var inside := 0
var _hall := 1.0; var _ghost := 1.0; var _hurt := 0.0

static func side_names() -> Array[String]: return LINE_SIDES if Terrain.canyon() else RING_SIDES
static func side_of(p: Vector3) -> int:
	if Terrain.canyon(): return 0 if p.x < -16.0 else (1 if p.x < 16.0 else 2)
	return (0 if p.z < 0.0 else 2) if absf(p.z) >= absf(p.x) else (1 if p.x > 0.0 else 3)
## Name of the ground a front line at z has reached.
static func zone(z: float) -> String:
	for i in Terrain.RINGS.size():
		if -z <= Terrain.RINGS[i] + 1.0: return ZONES[i]
	return ZONES[-1]

func _ready() -> void:
	pivot_offset = Vector2(size.x, 0); rotation_degrees = 0.8
	ring = not Terrain.canyon(); var n := 4 if ring else 3
	sides.resize(n); sides.fill(HOLD); _cells.resize(n)
	for a: Array in [_keep, _cool, _hole, _core]: a.resize(n); a.fill(0.0)
	_heat.resize(n); _heat.fill(Vector2.ZERO)
	_reach.resize(DIRS); _reach.fill(28.0); _was = _reach.duplicate()
	if Game.build == null: return
	Game.build.border_changed.connect(func() -> void: _settle = 0.5; _measure())
	Game.build.removed.connect(_on_removed); Game.build.breached.connect(_on_breached)
	_measure()

func _on_removed(b: Building, destroyed: bool) -> void:
	if destroyed and b.data.kind in ["wall", "gate"]: _hole[side_of(b.position)] = 6.0; _spot[side_of(b.position)] = b.position
## Where the trouble on a side is: the middle of whoever got in, else the last hole there, else the middle of that side.
func spot(s: int) -> Vector3:
	var sum := Vector2.ZERO; var n := 0
	if Game.horde and Game.horde._count.size() == 4096:
		for c in _cells[s]: var k: int = Game.horde._count[c]; n += k; sum += (Vector2(c % 64, c / 64) * 8.0 - Vector2(252, 252)) * k
	if n > 0: return Vector3(sum.x / n, 1.0, sum.y / n)
	if _spot.has(s): return _spot[s]
	if not ring: return Vector3((s - 1) * 34.0, 1.0, line)
	var d := Vector2.from_angle(-PI / 2 + s * PI / 2) * _reach[s * 6 + 3]; return Vector3(d.x, 1.0, d.y)
func _on_breached(b: Building) -> void:
	if b.data.kind == "core": _hall_t = 5.0
	else: _core[side_of(b.position)] = 5.0; _spot[side_of(b.position)] = b.position

static func _dir(i: int) -> Vector2: return Vector2.from_angle(-PI / 2 + (i - 2.5) * TAU / DIRS)
## Where the border is, and which 8 m horde cells lie wholly inside it.
func _measure() -> void:
	var b := Game.build
	if not ring: line = b.front(); best = minf(best, line)
	else:
		for i in DIRS:
			var d := _dir(i); var r := 12.0
			while r < 200.0 and b.border_distance(Vector3(d.x, 0, d.y) * r) <= 0.0: r += 3.0
			_reach[i] = r
	for s in sides.size(): _cells[s] = PackedInt32Array()
	if Game.horde == null or Game.horde.nav == null: return
	var nav := Game.horde.nav
	for z in range(4, 60):
		for x in range(4, 60):
			var w := Vector2(x, z) * 8.0 - Vector2(256, 256); var ok := true
			for q: Vector2 in [Vector2(1, 1), Vector2(7, 1), Vector2(1, 7), Vector2(7, 7)]:
				var c := Vector2i((w + q + Vector2.ONE * FlowField.HALF) * 0.5)
				if nav.border[c.y * FlowField.N + c.x] == 0: ok = false; break
			if ok: _cells[side_of(Vector3(w.x + 4.0, 0, w.y + 4.0))].append(z * 64 + x)

func _process(dt: float) -> void:
	clock += dt; _t -= dt; _hall_t -= dt; _hall_cool -= dt; _moment = maxf(0.0, _moment - dt)
	for s in sides.size(): _keep[s] -= dt; _cool[s] -= dt; _hole[s] -= dt; _core[s] -= dt; _heat[s] = UI.spring(_heat[s], sides[s] * 0.5, dt, 180, 16)
	if Game.build and _t <= 0.0: _t = 0.2; _read()
	if _settle > 0.0:
		_settle -= dt
		if _settle <= 0.0: _judge()
	if is_nan(_known): _known = line; _y.x = line; _was = _reach.duplicate()
	_y = UI.spring(_y, line, dt, 60, 11)
	_grow = UI.spring(_grow, 1.0 if _moment > 0.0 else 0.0, dt, 150, 17); scale = Vector2.ONE * (1.0 + 0.3 * _grow.x)
	var h := _hall_b(); var f := h.ratio() if h else 1.0
	if f < _hall - 0.0001: _hurt = 0.5
	_hall = f; _hurt = maxf(0.0, _hurt - dt); _ghost = maxf(f, move_toward(_ghost, f, dt * 0.25))
	paint(dt, 60.0 if _moment > 0.0 or _hurt > 0.0 else (24.0 if state != HOLD else 12.0))

func _hall_b() -> Building: return Game.build.town_hall if Game.build and is_instance_valid(Game.build.town_hall) else null

func _read() -> void:
	var b := Game.build; var hurt: Array[bool] = []; hurt.resize(sides.size())
	for x: Building in b.buildings.values():
		if b.clock - x.last_hurt < 1.5 and x.data.kind != "core" and b.border_distance(x.position) > -14.0: hurt[side_of(x.position)] = true
	# A handful of runners is a crisis early on and a rounding error at the end.
	var many := 8 + 6 * (Game.siren.level if Game.siren else 1); var fresh: Array[int] = []; var all_in := 0
	for s in sides.size():
		var n := 0
		if Game.horde and Game.horde._count.size() == 4096:
			for c in _cells[s]: n += Game.horde._count[c]
		all_in += n
		var now := HOLD
		if _core[s] > 0.0 or n >= many or (_hole[s] > 0.0 and n >= 4): now = BREAK
		elif hurt[s] or _hole[s] > 0.0 or n >= 3: now = PUSHED
		if now >= sides[s]: _keep[s] = KEEP
		if now > sides[s] or _keep[s] <= 0.0:
			if now == BREAK and sides[s] != BREAK and _cool[s] <= 0.0: fresh.append(s)
			sides[s] = now
	state = sides.max(); inside = all_in
	if not GameState.active(): return
	if _hall_t > 0.0 and _hall_cool <= 0.0: _hall_cool = QUIET_FOR; hall_hit.emit()
	elif not fresh.is_empty():
		# Sides that were named a moment ago are not repeated when another one joins them.
		var all: Array[int] = []
		for s in sides.size():
			if sides[s] == BREAK and _cool[s] <= 0.0: all.append(s); _cool[s] = QUIET_FOR
		breach.emit(all)

## Take the border as it is without calling it news (late join, loaded run).
func settle() -> void: _measure(); _known = line; _was = _reach.duplicate(); _settle = -1.0
## Half a second after the border stopped changing: was ground won or lost?
func _judge() -> void:
	var quiet := clock < 2.0 or not GameState.active()
	if not ring:
		var d := line - _known; var was := _known; _known = line
		if absf(d) >= 3.0 and not quiet: _from = was; _tell(d < 0.0, -1)
		return
	var bs := -1; var bd := 0.0
	for s in 4:
		var d := 0.0
		for k in 6: d += (_reach[s * 6 + k] - _was[s * 6 + k]) / 6.0
		if absf(d) >= 3.0 and absf(d) > absf(bd): bd = d; bs = s
	_was = _reach.duplicate()
	if bs >= 0 and not quiet: _tell(bd > 0.0, bs)
func _tell(won: bool, side: int) -> void:
	_won = won; _moment = 3.4
	if not won:
		for s in sides.size(): _cool[s] = maxf(_cool[s], 5.0)
	moved.emit(won, side)

# ---------------------------------------------------------------- picture

func _my(z: float) -> float: return remap(clampf(z, -186.0, 12.0), -186.0, 12.0, MAP.position.y, MAP.end.y)
## Metres from the hall to pixels on the round picture. Squeezed far out, so the first small base is still a shape you can read.
static func _far(m: float) -> float: return 76.0 * pow(clampf(m / 150.0, 0.0, 1.0), 0.42)
func _at(p: Vector3) -> Vector2:
	if not ring: return Vector2(remap(clampf(p.x, -47.0, 47.0), -47.0, 47.0, MAP.position.x + 6, MAP.end.x - 6), _my(p.z))
	var f := Vector2(p.x, p.z); return MAP.get_center() + f.normalized() * _far(f.length())

func _draw() -> void:
	var ci := get_canvas_item(); var calm := Game.siren == null or (Game.siren.relaxed and Game.horde != null and Game.horde.alive_count == 0)
	var word := "HOLDING"; var g := "shield"; var face := UI.PLUM_3; var fg := UI.CREAM; var gc := UI.BLUE
	if GameState.phase == GameState.Phase.VICTORY: word = "SAVED"; g = "crown"; face = UI.GOLD; fg = UI.INK; gc = UI.RED
	elif _moment > 0.0: word = "GAINED" if _won else "LOST"; g = "flag"; face = UI.GREEN if _won else UI.RED; fg = UI.INK if _won else UI.CREAM; gc = UI.CREAM
	elif state == BREAK: word = "BREACHED"; g = "skull"; face = UI.RED if int(clock * 5.0) % 2 == 0 else UI.RED_2; gc = UI.CREAM
	elif state == PUSHED or (Game.siren and Game.siren._hall_hurt < 2.0): word = "UNDER PRESSURE"; g = "warn"; face = UI.GOLD; fg = UI.INK; gc = UI.RED
	elif calm: word = "QUIET"; g = "check"; face = UI.PLUM_2; fg = UI.MUTE; gc = UI.GREEN
	UI.plate(ci, Rect2(Vector2.ZERO, size), UI.PLUM, {"r": 22, "wonk": 3.0, "seed": 33, "shine": false})
	UI.rr(ci, Rect2(9, 8, size.x - 18, 50), 14, face)
	Glyphs.draw(ci, g, Vector2(33, 33), 32, gc, 3)
	if word.contains(" "):
		UI.text(ci, Vector2(112, 22), word.get_slice(" ", 0), 22, fg, 1, UI.black); UI.text(ci, Vector2(112, 45), word.get_slice(" ", 1), 22, fg, 1, UI.black)
	else: UI.text(ci, Vector2(112, 33), word, 24, fg, 1, UI.black)
	UI.rr(ci, MAP.grow(3), 13, UI.INK); UI.rr(ci, MAP, 10, Color("4a2a3c"))
	if ring: _draw_ring(ci)
	else: _draw_canyon(ci)
	_draw_marks(ci)

func _draw_canyon(ci: RID) -> void:
	var x0 := MAP.position.x; var w := MAP.size.x; var y := _my(_y.x)
	UI.rr(ci, Rect2(x0, y, w, MAP.end.y - y), 6, Color("587a3e"))
	UI.rr(ci, Rect2(x0, MAP.position.y, w, _my(Terrain.DREAD) - MAP.position.y), 8, Color("7a1c44"))
	for k in 3: Glyphs.draw(ci, "skull", Vector2(x0 + w * (0.22 + k * 0.28), MAP.position.y + 15), 25 if k == 1 else 20, Color("ff8fa6"), 3)
	# The ground that just changed hands.
	if _moment > 0.0:
		var a := _my(_from); var b := _my(line)
		UI.rr(ci, Rect2(x0, minf(a, b), w, absf(a - b)), 4, Color(UI.GOLD if _won else UI.RED, 0.35 + 0.35 * sin(clock * 11.0)))
	# As far as the line can ever go.
	if line > Terrain.FRONT_MAX + 1.0:
		for k in 9: UI.rr(ci, Rect2(x0 + 6 + k * 17.0, _my(Terrain.FRONT_MAX) - 1.5, 10, 3), 1.5, Color(UI.CREAM, 0.45))
	for s in 3:
		var pts := PackedVector2Array(); var nrm := PackedVector2Array()
		for i in 7: pts.append(Vector2(x0 + 3 + (w - 6) * (s + 0.03 + i * 0.94 / 6.0) / 3.0, y)); nrm.append(Vector2.DOWN)
		_edge(ci, pts, nrm, s)

func _draw_ring(ci: RID) -> void:
	var c := MAP.get_center(); var all := PackedVector2Array()
	for r: float in [60.0, 105.0, 145.0]: UI.ring(ci, c, _far(r), Color(UI.CREAM, 0.13), 2.0)
	for i in DIRS: all.append(c + _dir(i) * _far(_reach[i]))
	UI.poly(ci, all, Color("587a3e") if _moment <= 0.0 else Color("587a3e").lerp(UI.GOLD if _won else UI.RED, 0.35 + 0.35 * sin(clock * 11.0)))
	for s in 4:
		var pts := PackedVector2Array(); var nrm := PackedVector2Array()
		for i in 7:
			var j := (s * 6 + i) % DIRS; var p := all[j]
			# Stop short of the next side, so four parts read as four.
			if i == 6: p = all[(j + DIRS - 1) % DIRS].lerp(p, 0.4)
			pts.append(p); nrm.append(-_dir(j))
		_edge(ci, pts, nrm, s)
	UI.text(ci, Vector2(c.x, MAP.position.y + 11), "N", 17, UI.CREAM, 1, UI.black, 4)

## One part of the border. It bends as it is pushed and opens where it broke.
func _edge(ci: RID, pts: PackedVector2Array, nrm: PackedVector2Array, s: int) -> void:
	var st := sides[s]; var h := _heat[s].x; var q := PackedVector2Array()
	for i in pts.size(): q.append(pts[i] + nrm[i] * sin(PI * i / (pts.size() - 1.0)) * h * 13.0)
	var col := UI.CREAM if st == HOLD else (UI.GOLD if st == PUSHED else UI.RED.lightened(0.15 + 0.15 * sin(clock * 14.0)))
	for part: PackedVector2Array in ([q] if st != BREAK else [q.slice(0, 3), q.slice(4, 7)]):
		for l: Array in [[13.0, UI.INK], [8.0, col]]:
			UI.line(ci, part, l[1], l[0]); UI.circle(ci, part[0], l[0] * 0.5, l[1]); UI.circle(ci, part[-1], l[0] * 0.5, l[1])
	if st == HOLD: return
	var n := nrm[3]; var bob := sin(clock * (13.0 if st == BREAK else 7.0)) * 3.0
	if st == PUSHED: Glyphs.draw(ci, "arrow", pts[3] - n * (13.0 - bob), 22, UI.GOLD, 3.5, n.angle() + PI / 2)
	else: Glyphs.draw(ci, "arrow", pts[3] + n * (5.0 + bob), 36, UI.RED, 4.5, n.angle() + PI / 2)

func _draw_marks(ci: RID) -> void:
	Glyphs.draw(ci, "house", _at(Vector3.ZERO), 22, UI.RED, 3)
	if Game.build:
		for r in Game.build.of_kind("relay"):
			if r.connected and not r.dead: Glyphs.draw(ci, "flag", _at(r.position), 17 if not ring else 14, UI.GREEN if Game.build.clock - r.last_hurt > 2.0 or int(clock * 6.0) % 2 == 0 else UI.RED, 3)
	if Game.horde:
		for b in Game.horde.bigs:
			if is_instance_valid(b) and not b.dead: Glyphs.draw(ci, "horns", _at(b.global_position), 38 if b.final_boss else 25, UI.RED, 3.5)
	var p := Game.player
	if p and p.is_inside_tree():
		var q := _at(p.global_position); UI.circle(ci, q, 7, UI.INK); UI.circle(ci, q, 4.5, UI.CREAM)
