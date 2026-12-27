class_name TravelScreen extends UiScreen
## Fast travel: the valley as an enamel map with a flag on every stop.
const C := Vector2(960, 560)
const R := 400.0
var from: Building
var _stops: Array[Dictionary] = []
var _hot := -1
## Meters from the middle of the dial to its edge. In the round valley it zooms to fit the flags.
var _reach := 134.0 + Land.longer * 0.5
var _mid := Vector2(0, (Terrain.TOP + Terrain.BACK) * 0.5) if Terrain.canyon() else Vector2.ZERO
func _init() -> void: super(); shrink = air()
func _ready() -> void:
	stage.mouse_filter = MOUSE_FILTER_PASS; stage.draw.connect(_draw_map); stage.gui_input.connect(_click)
	var b := Game.build
	if b:
		if b.town_hall: _stops.append({"b": b.town_hall, "name": "Town Hall", "pos": Vector3(0, 0, 7.5)})
		# Named by the ground they stand on, nearest first, so key 2 is always the next stop from home.
		var names := Objectives.relay_names(b.of_kind("relay")); var relays := b.of_kind("relay").duplicate()
		relays.sort_custom(func(x: Building, y: Building) -> bool: return x.position.length_squared() < y.position.length_squared())
		for r: Building in relays:
			var p := r.global_position; var inward := -Vector3(p.x, 0, p.z).normalized() * (r.data.size.x * 0.5 + 1.6)
			_stops.append({"b": r, "name": names[r.uid], "pos": p + inward})
	if b and not Terrain.canyon():
		_reach = 90.0
		for q in b.bubbles(): _reach = clampf(q.center.length() + q.radius + 8.0, _reach, Land.valley - 3.0)
	# A pad has no spare button for the quick portal hop at the hall, so its door is on the map.
	if b and Pad.active and from == b.town_hall:
		for q in b.working("portal"): _stops.append({"b": q, "name": "Portal", "pos": Vector3.ZERO, "portal": true}); break
	_spots()
	# With a portal the quick press at the hall is taken, so the Treasury has a door here.
	if b and b.town_hall and from == b.town_hall and TreasuryScreen.useful():
		UI.place(TinButton.make("Treasury", UI.GOLD, func() -> void: close(); TreasuryScreen.open.call_deferred(), "usd", 26), stage, Rect2(440, 920, 230, 72))
	add_close(Vector2(1430, 84)); UI.slide(stage, Vector2(0, 120), 0.4)
func _spots() -> void:
	for c in stage.get_children(): if c is PadSpot: c.free()
	for i in _stops.size():
		var s := PadSpot.make(go.bind(i), Callable(), true); s.set_meta("stop", i); UI.place(s, stage, Rect2(_at(_stops[i].b.global_position) - Vector2(46, 58), Vector2(92, 92)))
## The world goes on behind the map: a relay may fall while it is open.
static func _stands(s: Dictionary) -> bool: return is_instance_valid(s.b) and not s.b.dead
func _process(dt: float) -> void:
	super(dt)
	if not is_instance_valid(from) or from.dead: from = null
	if not _stops.all(_stands): _stops = _stops.filter(_stands); _hot = -1; _spots()
	stage.queue_redraw()
func _at(w: Vector3) -> Vector2: return C + (Vector2(w.x, w.z) - _mid) / _reach * R
func _pick(p: Vector2) -> int:
	for i in _stops.size():
		if _stands(_stops[i]) and _at(_stops[i].b.global_position).distance_to(p) < 42.0: return i
	return -1
func _click(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := _pick(e.position)
		if h != _hot: _hot = h; if h >= 0: Audio.ui(&"ui_hover")
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: go(_pick(e.position))
func _input(e: InputEvent) -> void:
	super(e)
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9: go(e.physical_keycode - KEY_1)
func pad_default() -> Control:
	for c in stage.get_children(): if c is PadSpot and _stops[c.get_meta("stop")].b != from: return c
	return null
func pad_focused(c: Control) -> void: _hot = c.get_meta("stop", -1)
func pad_hints() -> String: return "[A] Zip there     [B] Back"
func go(i: int) -> void:
	if i < 0 or i >= _stops.size(): return
	var s := _stops[i]
	if not _stands(s) or s.b == from: Audio.ui(&"ui_deny"); return
	if s.has("portal"):
		close()
		if Game.player: Game.player._use({"kind": "portal"})
		return
	var pos: Vector3 = s.pos; pos.y = (Game.terrain.height_at(pos.x, pos.z) if Game.terrain else 0.0) + 0.3
	var p := Game.player
	close()
	if p == null: return
	# travel_to is the 0.8 s zip; teleport is the bare jump.
	if p.has_method("travel_to"): p.call("travel_to", pos)
	else: p.teleport(pos)
func _draw_map() -> void:
	var ci := stage.get_canvas_item()
	UI.plate(ci, Rect2(420, 110, 1080, 906), UI.PLUM, {"r": 48, "lip": 16.0, "ink": 8.0, "wonk": 5.0, "seed": 5, "screws": true, "shine": false})
	UI.circle(ci, C, R + 16, UI.INK); UI.circle(ci, C, R + 8, UI.BRASS); UI.circle(ci, C, R, UI.INK)
	var cols := [Color("5e4a44"), Color("6d6a4a"), Color("5f7a4a"), Color("7a9a55"), Color("9cc068")]
	if Terrain.canyon():
		# In slices, because the cliffs are not straight. gap: metres short of them.
		var bar := func(z0: float, z1: float, gap: float, c: Color) -> void:
			var at := z0
			while at < z1 - 0.01:
				var to := minf(at + 6.0, z1); var m := (at + to) * 0.5; var a := _at(Vector3(Land.at(Land.west, m) + gap, 0, at))
				RenderingServer.canvas_item_add_rect(ci, Rect2(a, _at(Vector3(Land.at(Land.east, m) - gap, 0, to)) - a + Vector2(0, 0.6)), c); at = to
		UI.circle(ci, C, R - 4, Color("3a2f35"))
		var z := Terrain.BACK
		for i in 5: bar.call(-Terrain.RINGS[i], z, 0.0, cols[4 - i]); z = -Terrain.RINGS[i]
		bar.call(Terrain.TOP, Terrain.DREAD, 0.0, Color("7a2440"))
		if Game.build:
			var y := Game.build.yard()
			bar.call(y.position.y - 1.5, y.end.y + 1.5, Terrain.YARD_GAP - 1.5, UI.GOLD); bar.call(y.position.y, y.end.y, Terrain.YARD_GAP, Color("b9d987"))
	else:
		for i in 5: UI.circle(ci, C, minf(R - 4, R * Land.far(Terrain.VALLEY_RINGS[4 - i]) / _reach), cols[i] if i % 2 == 0 else cols[i].lightened(0.04))
		if Game.build:
			for b in Game.build.bubbles(): UI.circle(ci, C + b.center / _reach * R, b.radius / _reach * R + 5, UI.GOLD)
			for b in Game.build.bubbles(): UI.circle(ci, C + b.center / _reach * R, b.radius / _reach * R, Color("b9d987"))
	if Game.build:
		for b: Building in Game.build.buildings.values():
			if not b.data.kind in ["relay", "core"]: UI.circle(ci, _at(b.global_position), 6.0, UI.INK); UI.circle(ci, _at(b.global_position), 3.5, UI.CREAM_2)
	if Game.horde and Game.horde._count.size() == Land.hn * Land.hn:
		for i in Land.hn * Land.hn:
			var n: int = Game.horde._count[i]
			if n <= 0: continue
			var q := _at(Vector3((i % Land.hn) * 8 - Land.half + 4.0 + sin(i * 12.9) * 3.0, 0, (i / Land.hn) * 8 - Land.half + 4.0 + cos(i * 7.7) * 3.0))
			if q.distance_to(C) < R - 14: UI.circle(ci, q, minf(11.0, 3.0 + n * 0.5), Color(UI.RED, 0.8))
	if Game.terrain:
		for n in Game.terrain.nodes:
			var q := _at(n.pos)
			if not n.taken and q.distance_to(C) < R - 12: UI.circle(ci, q, 6.5, UI.INK); UI.circle(ci, q, 4.0, Radar.SALVAGE[n.res])
	if Game.objectives:
		var named := false
		var said: Array[Vector2] = []  # Names that would lie on each other are left out, the sign says it too.
		for o: Dictionary in Game.objectives.items.values():
			if o.kind == "banner":
				# All of them, the next area's a bit bigger and with a name.
				var next: bool = o.zone == Game.objectives.next_zone(); var f := _at(o.pos)
				Glyphs.draw(ci, "flag", f, 38.0 if next else 30.0, Objectives.LOOKS.banner.color, 4.5)
				if next and not named: named = true; UI.text(ci, Vector2(_at(Vector3(Terrain.HALF_W, 0, 0)).x + 74.0, f.y), "Enemy flags", 24, Objectives.LOOKS.banner.color)
				continue
			var look: Dictionary = Objectives.LOOKS[o.kind]; var q := _at(o.pos)
			if q.distance_to(C) > R - 26: q = C + (q - C).normalized() * (R - 26)
			UI.circle(ci, q, 19, UI.INK); UI.circle(ci, q, 16, UI.PLUM_3); Glyphs.draw(ci, look.glyph, q, 24, look.color, 3)
			if o.zone < 0 and not said.any(func(v: Vector2) -> bool: return absf(v.x - q.x) < 130.0 and absf(v.y - q.y) < 26.0): said.append(q); UI.text(ci, Vector2(clampf(q.x, C.x - R + 70, C.x + R - 70), q.y + 30), look.name, 20, look.color, 1, UI.black, 5)
	# Border bubbles may reach past the rim: cover them, then lay the rim on top.
	UI.band(ci, C, R + 18, 36, 0, PI, UI.PLUM); UI.band(ci, C, R + 18, 36, PI, TAU, UI.PLUM); UI.ring(ci, C, R + 6, UI.INK, 20); UI.ring(ci, C, R + 6, UI.BRASS, 9)
	if from:
		for i in _stops.size():
			if _stops[i].b != from: 
				var a := _at(from.global_position); var b := _at(_stops[i].b.global_position); var n := int(a.distance_to(b) / 22.0)
				for k in range(1, n): UI.circle(ci, a.lerp(b, (k + fposmod(clock * 1.5, 1.0)) / n), 3.5 if i != _hot else 6.0, UI.CREAM)
	var names: Array[Rect2] = []
	for i in _stops.size():
		var p := _at(_stops[i].b.global_position); var here: bool = _stops[i].b == from; var s := 62.0 if i != _hot else 78.0
		Glyphs.draw(ci, "house" if i == 0 else "flag", p + Vector2(0, -12), s, UI.RED if i == 0 else (UI.GOLD if not here else UI.GREEN), 6)
		if not Pad.active: UI.keycap(ci, p + Vector2(0, 32), str(i + 1), 30, 1)
		if i == _hot or here or _stops.size() < 7:
			var words: String = "You are here" if here else _stops[i].name; var at := p + Vector2(0, 60); var w := UI.width(words, 24, UI.black) * 0.5
			# Two relays side by side: the second name goes a line lower.
			while names.any(func(r: Rect2) -> bool: return r.intersects(Rect2(at.x - w, at.y - 12, w * 2.0, 24))): at.y += 26.0
			names.append(Rect2(at.x - w, at.y - 12, w * 2.0, 24)); UI.text(ci, at, words, 24, UI.CREAM, 1, UI.black, 6)
	UI.line(ci, UI.tin(Rect2(434, 124, 1052, 864), 38, 5.0, 5), UI.BRASS, 4.0, true)
	UI.plate(ci, Rect2(700, 72, 520, 88), UI.RED, {"r": 24, "lip": 10.0, "ink": 7.0, "inset": UI.CREAM, "seed": 3}); UI.title(ci, Vector2(960, 111), "ZIP TO", 52, UI.CREAM, 1)
