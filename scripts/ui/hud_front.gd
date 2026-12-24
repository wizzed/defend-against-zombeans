class_name HudFront extends HudPart
## How the border holds: HOLDING, UNDER PRESSURE or BREACHED, side by side. Counts who comes from where and who got in, and
## watches the Town Hall for HudStatus. There is one map, the Radar: it colours the border and its rim by what this knows, and
## hud_alarm.gd asks spot() for the place. Drawn here is only the plate under that map (state, and how many are out there) and,
## while it says something, a chip above it: how the danger climbs while somebody is outside, or what a kill pays on top.
## Canyon: the line in three parts (left, middle, right). Ring map: the border in four (north, east, south, west).
signal breach(sides: Array[int])
signal hall_hit
## Ground was won or lost. side is -1 on the canyon.
signal moved(won: bool, side: int)
enum { HOLD, PUSHED, BREAK }
const LINE_SIDES: Array[String] = ["LEFT", "MIDDLE", "RIGHT"]
const RING_SIDES: Array[String] = ["NORTH", "EAST", "SOUTH", "WEST"]
const ZONES: Array[String] = ["starting line", "meadow", "pines", "scrap yard", "hilltop"]
const PLATE := Vector2(290, 46)
## The top of the map above this plate.
const CHIP_Y := -330.0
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
## Awake zombies on their way to each side, not in the base yet, and the cells they are counted in.
var coming: Array[int] = []
var _outer: Array[PackedInt32Array] = []; var _come_t := 0.0
## How far out they are counted, in metres from the border's middle.
const COMING := 120.0
## Scale given by HUD: the plate arrives with the map.
var shown := 1.0
## How far out the boldest of the crew is, 0 at home to 1 at the portal: that sets how fast the danger climbs.
var bold := 0.0
## The word on the plate, as drawn last.
var word := ""
var _chip_s := Vector2.ZERO; var _chip_c := {}
var _t := 0.0; var _settle := -1.0; var _hall_t := 0.0; var _hall_cool := 0.0
var _moment := 0.0; var _won := true; var _grow := Vector2.ZERO
## Zombies inside the base right now.
var inside := 0
var _hall := 1.0; var _ghost := 1.0; var _hurt := 0.0

static func side_names() -> Array[String]: return LINE_SIDES if Terrain.canyon() else RING_SIDES
static func side_of(p: Vector3) -> int:
	if Terrain.canyon():
		var a := Land.at(Land.west, p.z); var b := Land.at(Land.east, p.z)
		return 0 if p.x < lerpf(a, b, 0.34) else (1 if p.x < lerpf(a, b, 0.66) else 2)
	return (0 if p.z < 0.0 else 2) if absf(p.z) >= absf(p.x) else (1 if p.x > 0.0 else 3)
## Name of the ground a front line at z has reached.
static func zone(z: float) -> String:
	for i in Terrain.RINGS.size():
		if -z <= Terrain.RINGS[i] + 1.0: return ZONES[i]
	return ZONES[-1]

func _ready() -> void:
	pivot_offset = PLATE * 0.5
	ring = not Terrain.canyon(); var n := 4 if ring else 3
	sides.resize(n); sides.fill(HOLD); _cells.resize(n); _outer.resize(n); coming.resize(n); coming.fill(0)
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
	if Game.horde and Game.horde._count.size() == Land.hn * Land.hn:
		for c in _cells[s]: var k: int = Game.horde._count[c]; n += k; sum += (Vector2(c % Land.hn, c / Land.hn) * 8.0 - Vector2.ONE * (Land.half - 4.0)) * k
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
			while r < Land.valley - 38.0 and b.border_distance(Vector3(d.x, 0, d.y) * r) <= 0.0: r += 3.0
			_reach[i] = r
	for s in sides.size(): _cells[s] = PackedInt32Array(); _outer[s] = PackedInt32Array()
	if Game.horde == null or Game.horde.nav == null: return
	var nav := Game.horde.nav
	for z in range(4, Land.hn - 4):
		for x in range(4, Land.hn - 4):
			var w := Vector2(x, z) * 8.0 - Vector2.ONE * Land.half; var ok := true
			for q: Vector2 in [Vector2(1, 1), Vector2(7, 1), Vector2(1, 7), Vector2(7, 7)]:
				var c := Vector2i((w + q + Vector2.ONE * FlowField.HALF) * 0.5)
				if nav.border[c.y * FlowField.N + c.x] == 0: ok = false; break
			var m := Vector3(w.x + 4.0, 0, w.y + 4.0)
			if ok: _cells[side_of(m)].append(z * Land.hn + x)
			elif (m.z < line and m.z > line - COMING and m.x > Land.at(Land.west, m.z) - 6.0 and m.x < Land.at(Land.east, m.z) + 6.0) if not ring else (b.border_distance(m) > 0.0 and b.border_distance(m) < COMING): _outer[side_of(m)].append(z * Land.hn + x)

func _process(dt: float) -> void:
	clock += dt; _t -= dt; _hall_t -= dt; _hall_cool -= dt; _moment = maxf(0.0, _moment - dt)
	for s in sides.size(): _keep[s] -= dt; _cool[s] -= dt; _hole[s] -= dt; _core[s] -= dt; _heat[s] = UI.spring(_heat[s], sides[s] * 0.5, dt, 180, 16)
	if Game.build and _t <= 0.0: _t = 0.2; _read()
	if _settle > 0.0:
		_settle -= dt
		if _settle <= 0.0: _judge()
	_come_t -= dt
	if Game.build and _come_t <= 0.0: _come_t = 0.5; _count()
	if is_nan(_known): _known = line; _was = _reach.duplicate()
	_grow = UI.spring(_grow, 1.0 if _moment > 0.0 else 0.0, dt, 150, 17); visible = shown > 0.02; scale = Vector2.ONE * maxf(0.02, shown) * (1.0 + 0.1 * _grow.x)
	var c := _chip_now()
	if not c.is_empty(): _chip_c = c
	_chip_s = UI.spring(_chip_s, 1.0 if not c.is_empty() else 0.0, dt, 260, 22)
	var h := _hall_b(); var f := h.ratio() if h else 1.0
	if f < _hall - 0.0001: _hurt = 0.5
	_hall = f; _hurt = maxf(0.0, _hurt - dt); _ghost = maxf(f, move_toward(_ghost, f, dt * 0.25))
	paint(dt, 30.0 if absf(_chip_s.y) > 0.05 else 15.0 if state != HOLD or _chip_s.x > 0.5 else 4.0)

func _hall_b() -> Building: return Game.build.town_hall if Game.build and is_instance_valid(Game.build.town_hall) else null

## Who is on the way, by side. Sleepers are not.
func _count() -> void:
	var on := Game.horde != null and Game.horde._count.size() == Land.hn * Land.hn and not Game.horde.relaxed
	for s in sides.size():
		var n := 0
		if on: for c in _outer[s]: n += Game.horde._count[c]
		coming[s] = n
## The middle of the border on this side, for the marks on the map.
func edge(s: int) -> Vector3:
	if not ring: return Vector3((s - 1) * 32.0, 0.0, line)
	var d := Vector2.from_angle(-PI / 2 + s * PI / 2) * _reach[s * 6 + 3]; return Vector3(d.x, 0.0, d.y)
## As far as the base goes from the Town Hall.
func far() -> float:
	if not ring: return -line
	var r := 0.0
	for x in _reach: r = maxf(r, x)
	return r

func _read() -> void:
	bold = 0.0
	for id: int in Game.players:
		var q: Node3D = Game.players[id] if is_instance_valid(Game.players[id]) else null
		if q and q.is_inside_tree() and not q.get(&"downed"): bold = maxf(bold, SirenController.danger_at(q.global_position))
	var b := Game.build; var hurt: Array[bool] = []; hurt.resize(sides.size())
	for x: Building in b.buildings.values():
		if b.clock - x.last_hurt < 1.5 and x.data.kind != "core" and b.border_distance(x.position) > -14.0: hurt[side_of(x.position)] = true
	# A handful of runners is a crisis early on and a rounding error at the end.
	var many := 8 + 6 * (Game.siren.level if Game.siren else 1); var fresh: Array[int] = []; var all_in := 0
	for s in sides.size():
		var n := 0
		if Game.horde and Game.horde._count.size() == Land.hn * Land.hn:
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
		var d := line - _known; _known = line
		if absf(d) >= 3.0 and not quiet: _tell(d < 0.0, -1)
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

# ---------------------------------------------------------------- the plate and the chip

func _draw() -> void:
	var ci := get_canvas_item(); var calm := Game.siren == null or (Game.siren.relaxed and Game.horde != null and Game.horde.alive_count == 0)
	word = "HOLDING"; var g := "shield"; var face := UI.PLUM; var fg := UI.CREAM; var gc := UI.BLUE
	if GameState.phase == GameState.Phase.VICTORY: word = "SAVED"; g = "crown"; face = UI.GOLD; fg = UI.INK; gc = UI.RED
	elif _moment > 0.0: word = "GAINED" if _won else "LOST"; g = "flag"; face = UI.GREEN if _won else UI.RED; fg = UI.INK if _won else UI.CREAM; gc = UI.CREAM
	elif state == BREAK: word = "BREACHED"; g = "skull"; face = UI.RED if int(clock * 5.0) % 2 == 0 else UI.RED_2; gc = UI.CREAM
	elif state == PUSHED or (Game.siren and Game.siren._hall_hurt < 2.0): word = "UNDER PRESSURE"; g = "warn"; face = UI.GOLD; fg = UI.INK; gc = UI.RED
	elif Game.siren and Game.siren.relaxed: word = "QUIET" if calm else "ASLEEP"; g = "check"; fg = UI.MUTE; gc = UI.GREEN
	UI.plate(ci, Rect2(Vector2.ZERO, PLATE), face, {"r": 20, "lip": 6.0, "ink": 5.0, "wonk": 1.5, "seed": 33, "shine": false})
	Glyphs.draw(ci, g, Vector2(28, 20), 34, gc, 3)
	# All of them, near or far.
	var n: int = Game.horde.alive_count if Game.horde else 0; var t := UI.commas(n) if n < 100_000 else Economy.short(n); var nw := UI.width(UI.steady(t), 24, UI.black)
	UI.text(ci, Vector2(PLATE.x - 18, 20), t, 24, fg, 2, UI.black); Glyphs.draw(ci, "zed", Vector2(PLATE.x - 38 - nw, 19), 34, UI.tier_color(0), 3)
	var fs := 24; var room := PLATE.x - 38.0 - nw - 22.0 - 52.0
	while fs > 16 and UI.width(word, fs, UI.black) > room: fs -= 1
	UI.text(ci, Vector2(50, 20), word, fs, fg, 0, UI.black)
	if _chip_s.x > 0.03 and not _chip_c.is_empty(): _draw_chip(ci)

## What standing where one stands is worth right now, {} for nothing to say. In the base the map says it all.
func _chip_now() -> Dictionary:
	var s := Game.siren; var h := Game.hud
	if s == null or h == null or not GameState.active() or h.quiet > 0.5: return {}
	var more := roundi(SirenController.DANGER * 100.0 * s.danger); var loud := not s.relaxed and not s.dead and s.volume > 0; var out := {}
	var hot := UI.GOLD.lerp(UI.RED.lightened(0.15), s.danger)
	# up: one to three arrows by how fast it climbs, -1 while it goes back.
	if h.status.outside: out = {"g": "warn", "c": hot, "t": "OUTSIDE  +%d%%" % more if loud else ("OUTSIDE: sleepers wake" if s.relaxed else "OUTSIDE"), "f": s.danger, "up": speed(bold)}
	elif s.cut and inside > 0: out = {"g": "warn", "c": UI.GOLD, "t": "%s left in the base" % UI.commas(inside)}
	# The Siren counts the boldest of the crew, and that need not be you.
	elif bold > 0.0 and loud: out = {"g": "warn", "c": hot, "t": "FRIEND OUT  +%d%%" % more, "f": s.danger, "up": speed(bold)}
	elif s.danger > 0.02: out = {"g": "house", "c": UI.GREEN, "t": "CALMING DOWN", "f": s.danger, "up": -1}
	# Paid for the danger: a dial in the red zone, and kills by hand out there. The tag shows both together.
	var pay := (1.0 + (SirenController.RED_PAY if s.in_red() else 0.0)) * (Objectives.danger_pay(Net.my_id()) if loud else 1.0) - 1.0
	if pay >= 0.05: out.pay = pay
	return out
## One arrow close to the base, three near the portal.
static func speed(b: float) -> int: return 1 + int(b > 0.3) + int(b > 0.65)
func _draw_chip(ci: RID) -> void:
	var t: String = _chip_c.get("t", ""); var pay: float = _chip_c.get("pay", 0.0); var z := clampf(_chip_s.x, 0.0, 1.15); var tag := 106.0 if pay > 0.0 else 0.0; var w := 0.0; var fs := MIN_TEXT; var up: int = _chip_c.get("up", 0); var arrows := absi(up) * 22.0 + (8.0 if up != 0 else 0.0); var low := 16.0 if up != 0 else 0.0
	if t != "":
		while fs > 18 and UI.width(UI.steady(t), fs, UI.black) > 400.0 - 66.0 - tag - arrows: fs -= 1
		w = UI.width(UI.steady(t), fs, UI.black) + 66.0 + arrows
	# Never past the edge of the screen: what is longer than the map grows to the left.
	var x := minf(-(w + tag) * 0.5, PLATE.x * 0.5 - w - tag + 4.0); UI.tilt(ci, Transform2D(0.0, Vector2(z, z), 0.0, Vector2(PLATE.x * 0.5, CHIP_Y + 21.0)))
	if t != "":
		UI.plate(ci, Rect2(x, -21.0 - low, w + (tag - 6.0 if tag > 0.0 else 0.0), 42.0 + low), UI.PLUM, {"r": 15, "lip": 5.0, "ink": 4.0, "wonk": 1.0, "seed": 12, "inset": _chip_c.c, "inset_gap": 4.0, "shine": false})
		Glyphs.draw(ci, _chip_c.g, Vector2(x + 28, -3.0 - low), 30, _chip_c.c, 3); var tw := UI.text(ci, Vector2(x + 50, -2.0 - low), t, fs, (_chip_c.c as Color).lightened(0.25), 0, UI.black)
		if up != 0:
			# They run up one after the other, quicker the faster it climbs.
			for i in absi(up): Glyphs.draw(ci, "arrow", Vector2(x + 70 + tw + i * 22, -2.0 - low), 22.0 + 8.0 * maxf(0.0, sin(clock * (3.0 + 2.5 * up) - i * 0.9)), _chip_c.c, 3, 0.0 if up > 0 else PI)
			UI.bar(ci, Rect2(x + 16, -3, w - 32, 9), _chip_c.f, _chip_c.c)
	if tag > 0.0:
		var r := Rect2(x + w - (14.0 if w > 0.0 else 0.0), -20, 106, 36)
		UI.plate(ci, r, UI.GOLD, {"r": 10, "lip": 4.0, "ink": 4.0, "wonk": 1.5, "seed": 23, "shine": false, "shadow": false})
		Glyphs.draw(ci, "usd", Vector2(r.position.x + 21, r.get_center().y - 2), 27, UI.GOLD_2, 3); UI.text(ci, r.get_center() + Vector2(13, -2), "+%d%%" % roundi(pay * 100.0), 22, UI.INK, 1, UI.black)
	UI.tilt(ci)
