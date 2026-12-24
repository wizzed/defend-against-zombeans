class_name TalentPage extends Control
## The great tree, over the whole window: a trunk, four general boughs and seven elements in the crown. Wheel, pinch or right
## stick zoom, dragging moves, a click plants one rank, a right click takes one back. From far away a click flies closer.
## World units are pixels at full zoom, see tools/talents/make_tree.py. The art is drawn once and again when something grew.
const NEAR := 1.25
const PLANT_FROM := 0.42        ## seen from further away, pods are too small to aim at
const GROUND := 330.0
const POD := 94.0
const FLOWER := 128.0
const BIG := 156.0
var pods: Array[TalentPod] = []
var by: Dictionary[String, TalentPod] = {}
var on_b: TinButton; var dig_b: TinButton; var back_b: TinButton
var leave := Callable()
var world: Control; var art: Array[Node2D] = []; var minis: Array[Node2D] = []
## From afar the pods are drawn a branch at a time, and only keep listening themselves.
var simple := true; var front: Control; var chips: Array[Chip] = []
var box := Rect2()
var at := Vector2.ZERO; var zoom := 0.28; var to := Vector2.ZERO; var want := 0.28
var _t := 0.0; var _sure := 0.0; var _hot: TalentPod; var _card := 0.0; var _news := ""; var _news_t := 0.0
var _down := Vector2.INF; var _drag := false; var _ate := false; var _keyed := false
var _bough: Dictionary[String, PackedVector2Array] = {}; var _name_at: Dictionary[String, Vector2] = {}
var _motes: Array[Array] = []; var _sum: Dictionary[String, Array] = {}

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE; clip_contents = true
## The village behind it is out of sight, so it is not drawn.
func _enter_tree() -> void: get_viewport().disable_3d = true
func _exit_tree() -> void: get_viewport().disable_3d = false
func _ready() -> void:
	Talents.load_data(); Talents.garden()
	for k in 9: _cloud(k)
	world = Control.new(); world.mouse_filter = MOUSE_FILTER_IGNORE; add_child(world)
	# One canvas item for each piece: what is out of sight is skipped, and none grows too long.
	_piece(_draw_hill)
	for b in Talents.branches: if b.id != "trunk": _piece(_draw_leaves.bind(b))
	for b in Talents.branches: if b.id != "trunk": _piece(_draw_bough.bind(b))
	_piece(_draw_trunk)
	for b in Talents.branches: _piece(_draw_ways.bind(b))
	for b in Talents.branches: _piece(_draw_minis.bind(b)); minis.append(art[-1])
	for t in Talents.all:
		var p := TalentPod.new(); p.page = self; p.data = t; p.col = Color(Talents.branch[t.branch].color); var d := BIG if t.get("big", false) else FLOWER if t.get("flower", false) else POD
		p.set_meta("pad_round", true); p.position = Vector2(t.x, t.y) - Vector2(d, d) * 0.5; p.size = Vector2(d, d); p.pivot_offset = p.size * 0.5; world.add_child(p); pods.append(p); by[t.id] = p
		p.pressed.connect(_press.bind(p)); p.focus_entered.connect(func() -> void: if _keyed: follow(p))
		box = Rect2(p.position, p.size) if pods.size() == 1 else box.merge(Rect2(p.position, p.size))
	box = box.grow(190.0); box.end.y = GROUND + 130.0
	_shape(); front = Control.new(); front.mouse_filter = MOUSE_FILTER_IGNORE; front.draw.connect(_draw_front); add_child(front)
	back_b = TinButton.make("Back", UI.RED, func() -> void: if leave.is_valid(): leave.call(), "", 28); add_child(back_b)
	on_b = TinButton.make("", UI.GREEN, func() -> void: Talents.want(not Talents.wanted()), "", 22); add_child(on_b)
	dig_b = TinButton.make("Dig up", UI.CREAM, _dig, "", 20); add_child(dig_b)
	for b in [{"id": "", "name": "Whole tree", "glyph": "leaf", "color": "#9bd45a"}] + Talents.branches.filter(func(q: Dictionary) -> bool: return q.id != "trunk"):
		var c := Chip.new(); c.data = b; c.set_meta("pad_skip", true); c.focus_mode = FOCUS_NONE; add_child(c); chips.append(c); c.pressed.connect(func() -> void: Audio.ui(&"ui_click"); fly(b.id))
	_count(); _place(); fly("", true)
	if Talents.garden().get("moved", false):
		Talents.garden().erase("moved"); Platform.local.save(); _news = "The four stalks grew into one tree. You have %d seeds to plant." % Talents.left(); _news_t = 9.0

func _piece(how: Callable) -> void:
	# Not a Control: those are skipped as soon as their own box is out of sight, whatever they draw beyond it.
	var c := Node2D.new(); c.draw.connect(func() -> void: how.call(c.get_canvas_item())); world.add_child(c); art.append(c)

# ---------------------------------------------------------------- the camera

func far() -> bool: return zoom < maxf(PLANT_FROM, fit() * 1.1)
func fit() -> float: return minf(size.x / box.size.x, (size.y - 40.0) / box.size.y)
func to_screen(p: Vector2) -> Vector2: return size * 0.5 + (p - at) * zoom
func to_world(p: Vector2) -> Vector2: return at + (p - size * 0.5) / zoom
## A whole branch, or "" for the tree.
func fly(id: String, now := false) -> void:
	if id == "": to = box.get_center(); want = fit()
	else:
		var r := Rect2(); for p in pods: if p.data.branch == id: r = Rect2(p.position, p.size) if not r.has_area() else r.merge(Rect2(p.position, p.size))
		r = r.grow(70.0); want = clampf(minf((size.x - 260.0) / r.size.x, (size.y - 270.0) / r.size.y), maxf(PLANT_FROM, fit() * 1.1) + 0.05, NEAR); to = r.get_center()
	if now: at = to; zoom = want; _put()
func follow(p: Control) -> void:
	if not p is TalentPod: return
	to = p.position + p.size * 0.5; want = maxf(want, 0.8)
func next_branch(d: int) -> void:
	var ids: Array = chips.map(func(c: Chip) -> String: return c.data.id); var here: String = _hot.data.branch if _hot else ""; var id: String = ids[posmod(ids.find(here) + d, ids.size())]
	if id == "": id = ids[1 if d > 0 else -1]
	var first := pods[pods.find_custom(func(p: TalentPod) -> bool: return p.data.branch == id)]
	if Pad.active: Pad.nav.focus(first)
	fly(id)
func zoom_by(k: float, spot := size * 0.5) -> void:
	var w := to_world(spot); want = clampf(want * k, fit(), NEAR); to = w - (spot - size * 0.5) / want; _keep()
func _keep() -> void:
	# Never lose the tree: from afar it stays in the middle, up close its edge may come to the middle of the window.
	var half := Vector2(maxf(0.0, box.size.x * 0.5 - 0.3 * size.x / want), maxf(0.0, box.size.y * 0.5 - 0.3 * size.y / want)); if want <= fit() * 1.02: half = Vector2.ZERO
	to = to.clamp(box.get_center() - half, box.get_center() + half)
func _simplify() -> void:
	var now := zoom < (0.56 if simple else 0.52)
	if now == simple: return
	simple = now
	for m in minis: m.visible = simple
	for p in pods: p.queue_redraw()
func _put() -> void: _simplify(); world.scale = Vector2(zoom, zoom); world.position = size * 0.5 - at * zoom

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or Game.hud and Game.hud.screen: return
	var m := get_local_mouse_position()
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: zoom_by(pow(1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18, e.factor if e.factor > 0.0 else 1.0), m)
			get_viewport().set_input_as_handled()
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if e.pressed: _down = m; _drag = false; _ate = false
			else:
				_ate = _drag; _down = Vector2.INF; _drag = false
				if not _ate and e.button_index == MOUSE_BUTTON_RIGHT and _hot: take_back(_hot)
				elif not _ate and e.button_index == MOUSE_BUTTON_LEFT and far() and not get_viewport().gui_get_hovered_control() is BaseButton:
					for id in _name_at: if to_screen(_name_at[id]).distance_to(m) < 110.0: fly(id); Audio.ui(&"ui_click"); break
	elif e is InputEventMouseMotion:
		_keyed = false
		if _down != Vector2.INF and (_drag or m.distance_to(_down) > 9.0):
			if e.button_mask == 0: _down = Vector2.INF; _drag = false; return
			if not _drag: to = at; want = zoom
			_drag = true; to -= e.relative / zoom; _keep(); at = to; _put()
	elif e is InputEventMagnifyGesture: zoom_by(e.factor, m)
	elif e is InputEventPanGesture: to += e.delta * 22.0 / zoom; _keep()
	elif e is InputEventKey and e.pressed:
		_keyed = true
		if e.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]: zoom_by(1.25)
		elif e.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]: zoom_by(0.8)
func pad_button(b: int) -> bool:
	match b:
		JOY_BUTTON_X: if _hot: take_back(_hot); return true
		JOY_BUTTON_Y: fly("" if want > fit() * 1.2 else _hot.data.branch if _hot else "fire"); return true
	return false

# ---------------------------------------------------------------- planting

func _press(p: TalentPod) -> void:
	if _ate: _ate = false; return
	if far() and not Pad.active and not _keyed: fly(p.data.branch); Audio.ui(&"ui_click"); return
	if Talents.plant(p.data.id): p.grow = 1.0; Audio.ui(&"ui_buy"); _grew()
	else: Audio.ui(&"ui_deny"); p.no = 1.0
func take_back(p: TalentPod) -> void:
	if Talents.pull(p.data.id): p.grow = 0.5; Audio.ui(&"ui_click"); _grew()
	else: Audio.ui(&"ui_deny"); p.no = 1.0; if Talents.rank(p.data.id) > 0: _news = "Others grow from it. Take those back first."; _news_t = 3.0
func _dig() -> void:
	if Talents.planted() == 0: return
	if _sure <= 0.0: _sure = 3.0; return
	_sure = 0.0; Talents.dig_up(); _grew()
func _grew() -> void:
	_count()
	for p in pods: p.look()
	for a in art: a.queue_redraw()
func _count() -> void:
	for b in Talents.branches: _sum[b.id] = [0, 0]
	for t in Talents.all: _sum[t.branch][0] += Talents.rank(t.id) * int(t.price); _sum[t.branch][1] += int(t.ranks) * int(t.price)
	for c in chips: c.n = _sum[c.data.id][0] if c.data.id != "" else 0; c.queue_redraw()

func _place() -> void:
	var stage := get_parent_control().get_parent_control(); position = -stage.position; size = stage.get_parent_control().size
	front.size = size
	back_b.position = Vector2(36, 30); back_b.size = Vector2(170, 74)
	on_b.position = Vector2(size.x - 316, 132); on_b.size = Vector2(280, 62); dig_b.position = Vector2(size.x - 316, 206); dig_b.size = Vector2(280, 58)
	var w := chips.size() * 84.0; for i in chips.size(): chips[i].position = Vector2((size.x - w) * 0.5 + i * 84.0, size.y - 96.0); chips[i].size = Vector2(74, 74)
func _process(dt: float) -> void:
	_t += dt; _sure -= dt; _news_t -= dt; var was := size; _place()
	if was != size: fly("", true); queue_redraw()
	_drift()
	if Pad.active:
		var v := Pad.shape(Pad.raw(JOY_AXIS_RIGHT_X), 0.2)
		if absf(v.y) > 0.01: want = clampf(want * (1.0 - v.y * dt * 2.2), fit(), NEAR); _keep()
	var k := 1.0 - exp(-11.0 * dt)
	if not at.is_equal_approx(to) or not is_equal_approx(zoom, want): at = at.lerp(to, k); zoom = lerpf(zoom, want, k); _put()
	var hot: TalentPod = null
	if not _drag:
		var over: Control = Pad.nav.cur if Pad.active else get_viewport().gui_get_hovered_control()
		if not Pad.active and not over is BaseButton: over = get_viewport().gui_get_focus_owner()
		if over is TalentPod and Pad.hot(over): hot = over
	var still := far()
	for p in pods: p.step(dt, p == hot, still)
	if hot != _hot: _card = 0.0; _hot = hot
	_card = minf(1.0, _card + dt * 9.0)
	var on := Talents.wanted(); on_b.text = "Talents are on" if on else "Talents are off"; on_b.color = UI.GREEN if on else UI.PLUM_3
	dig_b.text = "Dig up all of it?" if _sure > 0.0 else "Dig up, get seeds back"; dig_b.color = UI.GOLD if _sure > 0.0 else UI.CREAM; dig_b.disabled = Talents.planted() == 0
	front.queue_redraw()

# ---------------------------------------------------------------- pictures

## Where every bough runs: through the middle of its rows, out of the trunk.
func _shape() -> void:
	for b in Talents.branches:
		if b.id == "trunk": continue
		var rows := {}
		for t in Talents.all: if t.branch == b.id: var d := Vector2(t.x, t.y).distance_to(Vector2(0, -1300)); var r := roundi(d / 95.0); rows.get_or_add(r, []).append(Vector2(t.x, t.y))
		var pts := PackedVector2Array(); var keys := rows.keys(); keys.sort()
		for r: int in keys:
			var m := Vector2.ZERO
			for q: Vector2 in rows[r]: m += q / rows[r].size()
			if pts.is_empty() or pts[-1].distance_to(m) > 130.0: pts.append(m)
		var a := deg_to_rad(float(b.angle)); var out := Vector2(sin(a), -cos(a)); var foot := Vector2(0, -1010) if not b.general else Vector2(signf(out.x) * 60.0, -930.0 if absf(b.angle) < 120 else -640.0)
		var c := Curve2D.new(); c.add_point(foot, Vector2.ZERO, Vector2(out.x * 130, -150)); var mid := pts[0].lerp(pts[-1], 0.5)
		c.add_point(mid, -out * 330.0, out * 330.0); c.add_point(pts[-1]); _bough[b.id] = c.tessellate(4, 3.0); _name_at[b.id] = pts[0].lerp(pts[-1], {"wind": 0.34, "storm": 0.68, "frost": 0.68}.get(b.id, 0.5))
	seed(7)
	for k in 44: var b: Dictionary = Talents.branches[1 + k % (Talents.branches.size() - 1)]; _motes.append([b.id, randf(), randf_range(-210, 210), randf(), randf_range(0.6, 1.3)])
	randomize()
## Many shapes in one draw call: on a weak graphics chip a thousand little circles cost more than the horde. Every shape gets a
## thin edge that fades out, so it needs no smoothing.
class Soup:
	var p := PackedVector2Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	static var _ring: Dictionary[int, PackedVector2Array] = {}
	func dot(at: Vector2, r: float, col: Color, n := 40, edge := 2.0) -> void:
		if not _ring.has(n):
			var u := PackedVector2Array(); for k in n: u.append(Vector2.from_angle(k * TAU / n))
			_ring[n] = u
		var ring := _ring[n]; var o := p.size(); var none := Color(col, 0.0); p.append(at); c.append(col)
		for k in n: p.append(at + ring[k] * (r - edge * 0.5)); c.append(col); p.append(at + ring[k] * (r + edge * 0.5)); c.append(none)
		for k in n:
			var a := o + 1 + k * 2; var b := o + 1 + ((k + 1) % n) * 2; idx.append_array([o, a, b, a, a + 1, b + 1, a, b + 1, b])
	func strip(line: PackedVector2Array, w0: float, w1: float, col: Color, edge := 2.0) -> void:
		var n := line.size(); var o := p.size(); var none := Color(col, 0.0)
		for i in n:
			var d := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized(); var side := Vector2(-d.y, d.x); var h := lerpf(w0, w1, float(i) / (n - 1)) * 0.5
			for q: float in [-h - edge * 0.5, -h + edge * 0.5, h - edge * 0.5, h + edge * 0.5]: p.append(line[i] + side * q)
			c.append(none); c.append(col); c.append(col); c.append(none)
		for i in n - 1: for k in 3: var a := o + i * 4 + k; idx.append_array([a, a + 1, a + 5, a, a + 5, a + 4])
		dot(line[-1], w1 * 0.5, col, 16, edge)
	func pour(ci: RID) -> void:
		if not idx.is_empty(): RenderingServer.canvas_item_add_triangle_array(ci, idx, p, c)
const BARK := Color("8a5a3a")
const BARK_2 := Color("6b4229")
## The hill it stands on.
func _draw_hill(ci: RID) -> void:
	for q: Array in [[5.0, 5210.0, UI.INK], [5.0, 5196.0, Color("6fb045")], [35.0, 5196.0, Color("5a9a3c")]]:
		var pts := PackedVector2Array(); var c := Vector2(0, GROUND + 5200.0 + q[0])
		for k in 49: pts.append(c + Vector2.from_angle(lerpf(-PI * 0.5 - 0.62, -PI * 0.5 + 0.62, k / 48.0)) * q[1])
		pts.append(Vector2(pts[-1].x, 3000.0)); pts.append(Vector2(pts[0].x, 3000.0)); RenderingServer.canvas_item_add_polygon(ci, pts, PackedColorArray([q[2]]))
## The leaves: an ink line, a dark coat, a light one. Without a seed in it a branch is still asleep.
func _draw_leaves(ci: RID, b: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(b.id); var awake: bool = _sum[b.id][0] > 0; var full := clampf(float(_sum[b.id][0]) / 200.0, 0.0, 1.0); var dark := Color(b.dark); var lit := Color(b.color)
	if awake: lit = dark.lerp(lit, 0.45 + 0.35 * full)
	else: dark = dark.lerp(Color("4a4a58"), 0.62).darkened(0.12); lit = dark.lightened(0.12)
	var spots: Array[Vector3] = []
	for t in Talents.all: if t.branch == b.id: spots.append(Vector3(t.x + rng.randf_range(-26, 26), t.y + rng.randf_range(-26, 26), rng.randf_range(112, 142) + (46.0 if t.get("big", false) else 30.0 if t.get("flower", false) else 0.0)))
	var o := Soup.new()
	for s in spots: o.dot(Vector2(s.x, s.y), s.z + 12.0, UI.INK)
	for s in spots: o.dot(Vector2(s.x, s.y), s.z, dark)
	for s in spots: o.dot(Vector2(s.x - 10, s.y - 16), s.z * 0.84, lit.lerp(dark, 0.45))
	for s in spots: o.dot(Vector2(s.x - 24, s.y - 34), s.z * 0.46, lit.lerp(dark, 0.2), 28)
	o.pour(ci)
	for k in range(0, spots.size(), 2): var a := rng.randf() * TAU; Glyphs.draw(ci, b.glyph, Vector2(spots[k].x, spots[k].y) + Vector2.from_angle(a) * spots[k].z * 0.86, rng.randf_range(44, 70), Color(1, 1, 1, 0.8) if awake else Color(0.42, 0.4, 0.48, 0.55), 0.0, rng.randf_range(-0.5, 0.5))
## Wood over the leaves, so that every way out can be seen.
func _draw_bough(ci: RID, b: Dictionary) -> void:
	var o := Soup.new(); o.strip(_bough[b.id], 92.0, 34.0, UI.INK); o.strip(_bough[b.id], 70.0, 16.0, BARK_2.lerp(Color(b.dark), 0.25)); o.pour(ci)
func _draw_trunk(ci: RID) -> void:
	var o := Soup.new()
	var up := PackedVector2Array(); for i in 13: var k := i / 12.0; up.append(Vector2(sin(k * 5.0) * 16.0, lerpf(GROUND + 70.0, -1090.0, k)))
	for r: Array in [[-1.0, 330.0, 90.0], [1.0, 350.0, 84.0], [-1.0, 190.0, 110.0], [1.0, 200.0, 112.0]]:
		var c := Curve2D.new(); c.add_point(Vector2(r[0] * 60.0, GROUND - 190.0), Vector2.ZERO, Vector2(r[0] * 20.0, 130)); c.add_point(Vector2(r[0] * r[1], GROUND + r[2] - 30.0), Vector2(-r[0] * 120.0, -20)); var q := c.tessellate(4, 3.0); o.strip(q, 150.0, 40.0, UI.INK); o.strip(q, 128.0, 20.0, BARK_2)
	var side := PackedVector2Array(); for p in up: side.append(p + Vector2(62, 0))
	o.strip(up, 330.0, 196.0, UI.INK); o.strip(up, 306.0, 172.0, BARK); o.strip(side, 150.0, 60.0, BARK_2)
	for k in 9: var y := GROUND - 60.0 - k * 146.0; var x := -80.0 + 47.0 * (k % 3); o.strip(PackedVector2Array([Vector2(x, y), Vector2(x + 7, y - 42), Vector2(x - 3, y - 96)]), 9.0, 7.0, BARK_2.lerp(BARK, 0.2))
	o.pour(ci)
func _draw_minis(ci: RID, b: Dictionary) -> void:
	var o := Soup.new(); var mine: Array[TalentPod] = []
	for p in pods: if p.data.branch == b.id: mine.append(p)
	for p in mine:
		var c := p.position + p.size * 0.5; var d := p.size.x * 0.5; var face := p.face()
		if p.data.has("big") or p.data.has("flower"):
			for ink in 2: for k in 8: o.dot(c + Vector2.from_angle(k * TAU / 8.0 + 0.39) * d * 0.9, d * 0.4 + (7.0 if ink == 0 else 0.0), UI.INK if ink == 0 else UI.GOLD if p._r > 0 and p.data.has("big") else face.darkened(0.12), 10, 4.0)
		o.dot(c + Vector2(0, 5), d + 9.0, UI.INK, 24, 4.0); o.dot(c, d, UI.GOLD if p._r >= int(p.data.ranks) else face.darkened(0.25), 24, 4.0); o.dot(c - Vector2(0, 3), d - 7.0, face, 24, 4.0)
	o.pour(ci)
	for p in mine: Glyphs.draw(ci, p.data.glyph, p.position + p.size * 0.5 - Vector2(0, 5), p.size.x * 0.62, p.ink(), 0.0)
## The ways from talent to talent.
func _draw_ways(ci: RID, b: Dictionary) -> void:
	var col := Color(b.color); var under := Soup.new(); var over := Soup.new()
	for t in Talents.all:
		if t.branch != b.id: continue
		var a := Vector2(t.x, t.y); var mine := Talents.rank(t.id) > 0
		for id: String in t.from + t.get("bridge", []):
			var f := Talents.by_id[id]; if f.branch != t.branch and id in t.from: continue
			var c := Vector2(f.x, f.y); var half := Talents.rank(id) > 0; var on := mine and half; half = half or mine; var line := PackedVector2Array(); var n := (a - c).orthogonal().normalized() * (10.0 if hash(t.id) % 2 else -10.0)
			for i in 9: var k := i / 8.0; line.append(c.lerp(a, k) + n * sin(k * PI))
			var w := 14.0 if on else 9.0; under.strip(line, 24.0, 24.0, UI.INK); over.strip(line, w, w, col if on else col.lerp(UI.PLUM_2, 0.6) if half else UI.PLUM_2)
	under.pour(ci); over.pour(ci)

func _draw() -> void:
	var ci := get_canvas_item(); var h := size.y; var low := Color("e7a87c"); var hi := Color("3d3566"); var mid := Color("8f6a9c")
	RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h * 0.55), Vector2(0, h * 0.55)]), PackedColorArray([hi, hi, mid, mid]))
	RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([Vector2(0, h * 0.55), Vector2(size.x, h * 0.55), Vector2(size.x, h), Vector2(0, h)]), PackedColorArray([mid, mid, low, low]))
var _clouds: Array[Node2D] = []
func _cloud(k: int) -> void:
	var n := Node2D.new(); add_child(n); _clouds.append(n)
	n.draw.connect(func() -> void:
		var o := Soup.new(); var w := 150.0 + 60.0 * (k % 4)
		for q in 4: o.dot(Vector2((q - 1.5) * w * 0.55, 12.0 if q % 2 else -8.0), w * (0.42 if q % 3 == 0 else 0.56), Color(1, 0.93, 0.95, 0.055), 40, 6.0)
		o.pour(n.get_canvas_item()))
## Slow clouds that move less than the tree.
func _drift() -> void:
	for k in _clouds.size(): _clouds[k].position = Vector2(fposmod(k * 463.0 + _t * (5.0 + k % 3) - at.x * 0.12 * (0.5 + 0.1 * k), size.x + 700.0) - 350.0, 70.0 + fposmod(k * 257.0, size.y * 0.8) - (at.y + 1500.0) * 0.05)

func _draw_front() -> void:
	var ci := front.get_canvas_item()
	# Little things in the air around every branch that is awake.
	var air := Soup.new()
	for m in _motes:
		if _sum[m[0]][0] == 0: continue
		var b := Talents.branch[m[0]]; var line := _bough[m[0]]; var fall := -1.0 if m[0] in ["frost", "acid", "earth"] else 1.0; var k := fposmod(m[3] + _t * 0.07 * m[4], 1.0)
		var w := line[int(m[1] * (line.size() - 1))] + Vector2(m[2] + sin(_t * m[4] + m[1] * 40.0) * 34.0, (0.5 - k) * 420.0 * fall); var q := to_screen(w)
		if q.x < -20 or q.y < -20 or q.x > size.x + 20 or q.y > size.y + 20: continue
		var r := maxf(1.6, 7.0 * m[4] * zoom); air.dot(q, r, Color(Color(b.color).lightened(0.35), sin(k * PI) * 0.9), 8, 1.5)
	air.pour(ci)
	# From afar every branch says who it is.
	var far := smoothstep(0.56, 0.4, zoom)
	if far > 0.01:
		for id in _name_at:
			var b := Talents.branch[id]; var q := to_screen(_name_at[id]); var n := (String(b.guns) + "  " if String(b.get("guns", "")) != "" else "") + "%d / %d" % _sum[id]; var w := maxf(UI.width(b.name, 27, UI.black), UI.width(n, 17)) + 78.0; front.modulate.a = 1.0
			UI.plate(ci, Rect2(q.x - w * 0.5, q.y - 32, w, 64), Color(UI.PLUM, far), {"r": 20, "lip": 6.0, "ink": 5.0, "wonk": 2.0, "seed": hash(id) % 50, "shine": false, "ink_color": Color(Color(b.color) if _sum[id][0] > 0 else UI.INK, far)})
			Glyphs.draw(ci, b.glyph, Vector2(q.x - w * 0.5 + 32, q.y - 3), 42, Color(1, 1, 1, far), 3); UI.text(ci, Vector2(q.x - w * 0.5 + 60, q.y - 13), b.name, 27, Color(UI.CREAM, far), 0, UI.black); UI.text(ci, Vector2(q.x - w * 0.5 + 60, q.y + 14), n, 17, Color(Color(b.color).lightened(0.2), far))
	# Title and seeds.
	UI.title(ci, Vector2(236, 66), "Talents", 58, UI.CREAM, 0)
	var left := "%d" % Talents.left(); UI.plate(ci, Rect2(size.x - 316, 28, 280, 90), UI.PLUM, {"r": 24, "lip": 9.0, "ink": 6.0, "wonk": 3.0, "seed": 12, "inset": UI.PLUM_3, "inset_gap": 7.0, "shine": false})
	Glyphs.draw(ci, "seed", Vector2(size.x - 268, 70), 54, UI.GOLD, 4); UI.text(ci, Vector2(size.x - 232, 56), left + (" seed" if left == "1" else " seeds"), 34, UI.GOLD, 0, UI.black); UI.text(ci, Vector2(size.x - 232, 90), "%d of %d planted" % [Talents.planted(), Talents.CAP], 19, UI.MUTE)
	if not Pad.active: UI.text(ci, Vector2(38, size.y - 34), "Scroll to zoom, drag to move" if far() else "Click plants, right-click takes back", 20, UI.CREAM, 0, null, 4)
	if _news_t > 0.0: var w := UI.width(_news, 24) + 70.0; UI.plate(ci, Rect2((size.x - w) * 0.5, 32, w, 62), UI.CREAM, {"r": 18, "lip": 8.0, "seed": 4, "shine": false}); UI.text(ci, Vector2(size.x * 0.5, 60), _news, 24, UI.INK, 1)
	for c in chips: if c.is_hovered(): var q: Vector2 = c.position + Vector2(c.size.x * 0.5, -22); var w: float = UI.width(c.data.name, 22) + 36.0; UI.plate(ci, Rect2(q.x - w * 0.5, q.y - 19, w, 38), UI.PLUM, {"r": 14, "lip": 5.0, "ink": 4.0, "seed": 5, "shine": false}); UI.text(ci, q - Vector2(0, 2), c.data.name, 22, UI.CREAM, 1)
	if Pad.hot(on_b): _tell(ci, Vector2(size.x - 36, 300), "Talents are %s" % ("on" if Talents.wanted() else "off"), "Every win counts for the high scores. A win with talents off also counts for the No talents board.")
	elif _hot and Rect2(Vector2.ZERO, size).has_point(to_screen(_hot.position + _hot.size * 0.5)): _draw_card(ci, _hot)
## A plain card, its top right corner here.
func _tell(ci: RID, p: Vector2, head: String, body: String) -> void:
	var h := 74.0 + UI.bold.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, 380, 20).y; UI.plate(ci, Rect2(p.x - 430, p.y, 430, h), UI.CREAM, {"r": 22, "lip": 9.0, "ink": 6.0, "wonk": 2.0, "seed": 9, "shine": false}); UI.text(ci, Vector2(p.x - 405, p.y + 32), head, 25, UI.INK, 0, UI.black); UI.para(ci, Vector2(p.x - 405, p.y + 50), body, 380, 20, UI.PLUM_3)
## The card beside a talent, only while it is lit.
const CARD := 430.0
func _draw_card(ci: RID, p: TalentPod) -> void:
	var t := p.data; var b := Talents.branch[t.branch]; var r := Talents.rank(t.id); var why := Talents.why_not(t.id); var words := Talents.text(t, maxi(1, r)); var many := int(t.ranks) > 1
	var next := "Next rank: %s" % Talents.text(t, r + 1) if r > 0 and r < int(t.ranks) else ""; var W := CARD - 50.0
	var h1 := UI.bold.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, W, 22).y; var h2 := UI.bold.get_multiline_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, W, 18).y + 6.0 if next != "" else 0.0; var say := why if why != "" else "Plant for %d seeds" % t.price; var h3 := UI.black.get_multiline_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, W, 20).y
	var H := 84.0 + h1 + h2 + h3 + 32.0; var c := to_screen(p.position + p.size * 0.5); var away := p.size.x * 0.5 * zoom + 26.0
	var q := Vector2(c.x + away if c.x + away + CARD < size.x - 20.0 else c.x - away - CARD, clampf(c.y - H * 0.5, 112.0 if c.x < size.x - 780.0 else 280.0, maxf(280.0, size.y - H - 116.0))); var a := _card
	q.y += (1.0 - a) * 10.0; UI.plate(ci, Rect2(q.x, q.y, CARD, H), Color(UI.CREAM, a), {"r": 24, "lip": 10.0, "ink": 6.0, "wonk": 2.0, "seed": 21, "shine": false, "ink_color": Color(UI.INK, a)})
	UI.text(ci, q + Vector2(25, 34), t.name, 29, Color(UI.INK, a), 0, UI.black)
	if many: UI.text(ci, q + Vector2(CARD - 25, 34), "%d of %d" % [r, t.ranks], 22, Color(UI.GREEN_2 if r > 0 else UI.PLUM_3, a), 2, UI.black)
	UI.text(ci, q + Vector2(25, 63), "%s. %s" % [b.name, Talents.WHOSE[t.who]], 17, Color(Color(b.dark).darkened(0.12), a)); var y := q.y + 80.0
	UI.para(ci, Vector2(q.x + 25, y), words, W, 22, Color(UI.INK, a)); y += h1
	if next != "": UI.para(ci, Vector2(q.x + 25, y + 6.0), next, W, 18, Color(UI.PLUM_3, a)); y += h2
	UI.para(ci, Vector2(q.x + 25, y + 10.0), say, W, 20, Color(UI.GREEN_2 if why in ["", "Fully grown"] else UI.RED_2, a), UI.black)

class TalentPod extends BaseButton:
	var page: TalentPage; var data := {}; var col := Color.WHITE; var grow := 0.0; var no := 0.0
	var _s := Vector2.ZERO; var _lit := false; var _r := 0; var _can := false; var _open := false; var _c := 0.0
	func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func() -> void: Audio.ui(&"ui_hover"))
	func _ready() -> void: look()
	func look() -> void: _r = Talents.rank(data.id); _can = Talents.why_not(data.id) == ""; _open = Talents.reached(data.id); queue_redraw()
	## Still pods cost nothing: only one that moves is touched.
	func step(dt: float, lit: bool, from_far := false) -> void:
		_c += dt
		if lit != _lit: _lit = lit; z_index = 1 if lit else 0; queue_redraw()
		var still := not lit and grow <= 0.0 and no <= 0.0 and absf(_s.x) < 0.002 and absf(_s.y) < 0.01
		if still and (not _can or from_far): return
		grow = maxf(0.0, grow - dt * 2.2); no = maxf(0.0, no - dt * 3.5); _s = UI.spring(_s, 1.0 if lit else 0.0, dt, 380, 16)
		scale = Vector2.ONE * (1.0 + _s.x * 0.16 + sin(grow * PI) * 0.35 + (sin(_c * 3.0 + position.x) * 0.025 if _can else 0.0)); rotation_degrees = sin(no * 22.0) * no * 9.0
	func face() -> Color: return col if _r > 0 else UI.CREAM if _can else col.lerp(UI.PLUM_2, 0.72) if _open else col.lerp(UI.PLUM, 0.86)
	func ink() -> Color: return Color.WHITE if _r > 0 or _can else Color(0.75, 0.72, 0.76) if _open else Color(0.4, 0.36, 0.42)
	func _draw() -> void:
		if page.simple and not _lit: return
		var ci := get_canvas_item(); var n := int(data.ranks); var full := _r >= n; var c := size * 0.5
		var face := face()
		if data.get("big", false):
			# A star: this one changes how a gun plays.
			var st := PackedVector2Array(); var st2 := PackedVector2Array()
			for k in 24: var v := Vector2.from_angle(k * TAU / 24.0); st.append(c + v * size.x * (0.74 if k % 2 == 0 else 0.56)); st2.append(c + v * size.x * (0.67 if k % 2 == 0 else 0.51))
			RenderingServer.canvas_item_add_polygon(ci, st, PackedColorArray([UI.INK])); RenderingServer.canvas_item_add_polygon(ci, st2, PackedColorArray([UI.GOLD if _r > 0 else face.darkened(0.12)]))
		elif data.get("flower", false):
			# Petals: a flower at the end of the way.
			var o := Soup.new()
			for ink in 2: for k in 8: o.dot(c + Vector2.from_angle(k * TAU / 8.0 + 0.39) * size.x * 0.44, size.x * 0.2 + (5.0 if ink == 0 else 0.0), UI.INK if ink == 0 else col.lightened(0.25) if _r > 0 else face.darkened(0.12), 20)
			o.pour(ci)
		UI.plate(ci, Rect2(Vector2.ZERO, size), face, {"r": size.x * 0.5, "lip": 8.0, "ink": 7.0, "wonk": 2.0, "seed": hash(data.id) % 90, "ink_color": UI.GOLD if full or Pad.focus_on(self) else UI.CREAM if _lit else UI.INK, "shine": _r > 0})
		Glyphs.draw(ci, data.glyph, c - Vector2(0, 6), size.x * 0.56, ink(), 3.0 if _r > 0 else 0.0)
		if n > 1:
			var o := Soup.new()
			for i in n: var q := Vector2(c.x + (i - (n - 1) * 0.5) * 17.0, size.y + 5.0); o.dot(q, 8.5, UI.INK, 14); o.dot(q, 5.5, UI.GOLD if i < _r else UI.PLUM_3, 12)
			o.pour(ci)

## One branch in the row at the bottom.
class Chip extends BaseButton:
	var data := {}; var n := 0; var _s := Vector2.ZERO
	func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func() -> void: Audio.ui(&"ui_hover"))
	func _process(dt: float) -> void:
		var h := is_hovered(); if not h and absf(_s.x) < 0.002 and absf(_s.y) < 0.01: return
		_s = UI.spring(_s, 1.0 if h else 0.0, dt, 380, 16); pivot_offset = size * 0.5; scale = Vector2.ONE * (1.0 + _s.x * 0.12)
	func _draw() -> void:
		var ci := get_canvas_item(); UI.plate(ci, Rect2(Vector2.ZERO, size), Color(data.color) if n > 0 or data.id == "" else Color(data.color).lerp(UI.PLUM_2, 0.7), {"r": 20, "lip": 7.0, "ink": 5.0, "wonk": 2.0, "seed": hash(data.id) % 60, "shine": n > 0})
		Glyphs.draw(ci, data.glyph, size * 0.5 - Vector2(0, 4), 48, Color.WHITE, 3)
