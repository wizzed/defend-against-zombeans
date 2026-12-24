class_name TalentPage extends Control
## The beanstalks: four stalks out of one bed, a pod for every talent, the flower on top. Pressing a pod plants one rank.
const COLS: Array[float] = [174.0, 432.0, 690.0, 948.0]
const ROWS: Array[float] = [478.0, 372.0, 266.0, 168.0]
const SOIL := 536.0
var pods: Array[TalentPod] = []
var on_b: TinButton; var dig_b: TinButton
var _t := 0.0; var _sure := 0.0; var _shown := ""

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE
func _ready() -> void:
	Talents.load_data()
	for t in Talents.all:
		var p := TalentPod.new(); p.data = t; var r := 45.0 if int(t.row) == 3 else 36.0
		UI.place(p, self, Rect2(at(t) - Vector2(r, r), Vector2(r, r) * 2.0)); pods.append(p); p.pressed.connect(_press.bind(p))
	on_b = TinButton.make("", UI.GREEN, func() -> void: Talents.want(not Talents.wanted()), "", 24); UI.place(on_b, self, Rect2(792, 664, 270, 66))
	dig_b = TinButton.make("Dig up", UI.CREAM, _dig, "", 24); UI.place(dig_b, self, Rect2(792, 744, 270, 66))
static func stalk_no(t: Dictionary) -> int: return Talents.stalks.find_custom(func(s: Dictionary) -> bool: return s.id == t.stalk)
static func at(t: Dictionary) -> Vector2: return Vector2(COLS[stalk_no(t)] + float(t.x) * 82.0, ROWS[int(t.row)])
func _press(p: TalentPod) -> void:
	_shown = p.data.id
	if Talents.plant(p.data.id): p.grow = 1.0; Audio.ui(&"ui_buy")
	else: Audio.ui(&"ui_deny"); p.no = 1.0
func _dig() -> void:
	if Talents.planted() == 0: return
	if _sure <= 0.0: _sure = 3.0; return
	_sure = 0.0; Talents.dig_up()
func _process(dt: float) -> void:
	_t += dt; _sure -= dt; queue_redraw()
	for p in pods: if Pad.hot(p): _shown = p.data.id
	var on := Talents.wanted(); on_b.text = "Talents are on" if on else "Talents are off"; on_b.color = UI.GREEN if on else UI.PLUM_3
	dig_b.text = "Dig up all of it?" if _sure > 0.0 else "Dig up, get seeds back"; dig_b.color = UI.GOLD if _sure > 0.0 else UI.CREAM; dig_b.font_size = 21; dig_b.disabled = Talents.planted() == 0

func _stem(ci: RID, pts: PackedVector2Array, w: float, live: bool) -> void:
	var n := pts.size(); var ink := PackedColorArray(); var col := PackedColorArray(); ink.resize(n); ink.fill(UI.INK); col.resize(n); col.fill(UI.GREEN_2 if live else UI.PLUM_3)
	RenderingServer.canvas_item_add_polyline(ci, pts, ink, w + 9.0, true); RenderingServer.canvas_item_add_polyline(ci, pts, col, w, true)
static func _bend(a: Vector2, b: Vector2, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 15: var k := i / 14.0; out.append(a.lerp(b, k) + by * sin(k * PI))
	return out
func _draw() -> void:
	var ci := get_canvas_item()
	# How many there are, and how many are in the ground.
	var x := UI.text(ci, Vector2(1052, 82), "%d of %d planted" % [Talents.planted(), Talents.CAP], 22, UI.MUTE, 2)
	UI.text(ci, Vector2(1052 - x - 26, 82), "%d" % Talents.left(), 40, UI.GOLD, 2, UI.black)
	Glyphs.draw(ci, "seed", Vector2(1052 - x - 26 - UI.width("%d" % Talents.left(), 40, UI.black) - 32, 80), 46, UI.GOLD, 4)
	for c in COLS.size():
		var s: Dictionary = Talents.stalks[c]; var cx := COLS[c]; var here := Talents.planted(s.id)
		var top := Vector2(cx, ROWS[3]); var foot := Vector2(cx, SOIL + 6)
		_stem(ci, _bend(foot, top, Vector2(sin(_t * 0.9 + c) * 5.0, 0)), 11.0, here > 0)
		for t in Talents.all:
			if t.stalk != s.id or int(t.row) == 3: continue
			var p := at(t); var root := Vector2(cx, minf(p.y + 46.0, SOIL)); var live := Talents.rank(t.id) > 0
			if absf(float(t.x)) > 0.01: _stem(ci, _bend(root, p, Vector2(0, 12)), 7.0, live)
		UI.plate(ci, Rect2(cx - 122, SOIL, 244, 34), UI.BRASS_2, {"r": 17, "lip": 8.0, "ink": 6.0, "wonk": 3.0, "seed": 40 + c, "shine": false})
		var w := UI.width(s.name, 27, UI.black); Glyphs.draw(ci, s.glyph, Vector2(cx - w * 0.5 - 24, 592), 36, UI.CREAM, 3)
		UI.text(ci, Vector2(cx, 592), s.name, 27, UI.CREAM, 1, UI.black); UI.text(ci, Vector2(cx, 620), s.text, 17, UI.MUTE, 1)
	UI.plate(ci, Rect2(48, 650, 720, 176), UI.CREAM, {"r": 26, "lip": 10.0, "ink": 6.0, "wonk": 3.0, "seed": 46, "shine": false})
	if Pad.hot(on_b):
		UI.text(ci, Vector2(80, 692), "Talents are %s" % ("on" if Talents.wanted() else "off"), 26, UI.INK, 0, UI.black)
		UI.para(ci, Vector2(80, 712), "Every win counts for the high scores. A win with talents off also counts for the No talents board.", 660, 21, UI.PLUM_3); return
	if _shown == "":
		UI.text(ci, Vector2(80, 692), "Every game earns seeds, won or lost.", 26, UI.INK, 0, UI.black)
		UI.para(ci, Vector2(80, 712), "Plant them here to grow stronger, and dig them up again for free. With friends, Gunner always works, Builder and Commander only when you host. Of Veteran, the best in the crew counts for everybody.", 660, 21, UI.PLUM_3); return
	var t := Talents.by_id[_shown]; var r := Talents.rank(_shown); var why := Talents.why_not(_shown)
	UI.text(ci, Vector2(80, 690), t.name, 32, UI.INK, 0, UI.black); UI.text(ci, Vector2(738, 690), "%d of %d" % [r, t.ranks], 24, UI.GREEN_2 if r > 0 else UI.PLUM_3, 2, UI.black)
	UI.para(ci, Vector2(80, 714), t.desc + (" Each rank adds the same again." if int(t.ranks) > 1 else ""), 650, 22, UI.PLUM_3)
	UI.text(ci, Vector2(80, 794), why if why != "" else "Plant for %d seeds" % t.price, 23, UI.GREEN_2 if why in ["", "Fully grown"] else UI.RED_2, 0, UI.black)

class TalentPod extends BaseButton:
	var data := {}; var grow := 0.0; var no := 0.0
	var _s := Vector2.ZERO; var _c := 0.0
	func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func() -> void: Audio.ui(&"ui_hover"))
	func _process(dt: float) -> void:
		_c += dt; grow = maxf(0.0, grow - dt * 2.2); no = maxf(0.0, no - dt * 3.5)
		_s = UI.spring(_s, 1.0 if Pad.hot(self) else 0.0, dt, 380, 16); pivot_offset = size * 0.5
		scale = Vector2.ONE * (1.0 + _s.x * 0.13 + sin(grow * PI) * 0.35); rotation_degrees = sin(no * 22.0) * no * 9.0; queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item(); var r := Talents.rank(data.id); var full := r >= int(data.ranks); var can := Talents.why_not(data.id) == ""; var c := size * 0.5
		var col := UI.GOLD if full else UI.GREEN if r > 0 else UI.CREAM if can else UI.PLUM_2
		UI.plate(ci, Rect2(Vector2.ZERO, size), col, {"r": size.x * 0.5, "lip": 7.0, "ink": 6.0, "wonk": 2.0, "seed": hash(data.id) % 90, "ink_color": UI.GOLD if Pad.focus_on(self) else UI.INK, "shine": r > 0})
		Glyphs.draw(ci, data.glyph, c - Vector2(0, 5), size.x * 0.54, UI.CREAM if r > 0 else UI.PLUM_3 if can else UI.MUTE.darkened(0.35), 3.0 if r > 0 else 0.0)
		# A dot for every rank.
		var n := int(data.ranks)
		if n > 1: for i in n: var q := Vector2(c.x + (i - (n - 1) * 0.5) * 13.0, size.y + 3.0); RenderingServer.canvas_item_add_circle(ci, q, 6.5, UI.INK); RenderingServer.canvas_item_add_circle(ci, q, 4.0, UI.GOLD if i < r else UI.PLUM_3)
