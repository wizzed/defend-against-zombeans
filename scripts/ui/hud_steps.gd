class_name HudSteps extends HudPart
## The first steps as one big line at the top centre, with its key drawn as a key cap, and one soft arrow in the world on the
## thing meant. What it says comes from Guide.now(). Toasts and banners start below it (HudMessages.head), and a boss bar or a
## tip for an emergency takes its place. Over the Siren desk and the Armory it moves to the foot of the screen.
const H := 100.0
const TOP := 20.0
var _s := Vector2.ZERO
var _c := {}
var _pop := 0.0
var _mark := 0.0; var _at := Vector3.INF
var _low := false
## Where the line was drawn last, its dots and the way out below it included.
var box := Rect2()
## Down below the corner panels: with a very large HUD there is no room between them.
var _drop := 0.0
const DROP := 200.0
var _was := false

func _ready() -> void: name = "FirstSteps"; set_anchors_and_offsets_preset(PRESET_FULL_RECT); z_index = 15

## Height taken at the top of the screen, in units of a HUD at 100%.
func room() -> float: return (TOP + H + 22.0 + _drop) * clampf(_s.x, 0.0, 1.0) if not _low else 0.0
## Over a desk: its own line of keys at the foot makes room.
func over() -> bool: return _low and visible and _s.x > 0.05
## How wide the line may get: half of it, from the middle to whatever is nearest on either side.
func _half() -> float:
	var m := Game.hud.messages; var k := m.scale.x; var c := size.x * 0.5
	return minf(c - m.strip.x * k, m.strip.y * k - c) - 26.0

func _process(dt: float) -> void:
	clock += dt; _pop = maxf(0.0, _pop - dt * 2.5)
	var h := Game.hud; var c: Dictionary = h.guide.now() if h.guide else {}
	if h.quiet > 0.5 or not h.messages._bosses().is_empty(): c = {}
	# Refusals of the Siren are written in the same place.
	if h.screen is SirenConsole and (h.screen as SirenConsole)._why_t > 0.0: c = {}
	if not c.is_empty():
		if c.t != _c.get("t", ""): _pop = 1.0
		if (h.screen_name != "") != _low: _low = h.screen_name != ""; _s = Vector2.ZERO
		_c = c
	_s = UI.spring(_s, 1.0 if not c.is_empty() else 0.0, dt, 200, 21)
	var at: Vector3 = c.get("at", Vector3.INF)
	# The arrow glides from one zombean to the next instead of jumping.
	if at != Vector3.INF and h.screen_name == "":
		_at = at if _at == Vector3.INF or _at.distance_to(at) > 60.0 else _at.lerp(at, 1.0 - exp(-dt * 7.0))
		_mark = move_toward(_mark, 1.0, dt * 3.0)
	else:
		_mark = move_toward(_mark, 0.0, dt * 5.0)
		if _mark == 0.0: _at = Vector3.INF
	var busy := _s.x > 0.01 or _mark > 0.0
	visible = busy
	# The arrow follows the view, the line alone can take its time.
	if _mark > 0.0 or _c.has("dial"): queue_redraw()
	elif busy or _was: paint(dt, 60.0 if absf(_s.y) > 0.02 or _pop > 0.0 else 6.0)
	_was = busy

func _draw() -> void:
	if _mark > 0.0 and _at != Vector3.INF: _draw_mark()
	if _s.x > 0.01 and not _c.is_empty(): _draw_line()
	# On the Siren desk: the button that turns it up.
	if _c.has("dial") and _s.x > 0.5 and Game.hud.screen is SirenConsole:
		var b := (Game.hud.screen as SirenConsole).more; var at := b.global_position + Vector2(b.size.x * 0.5, -34.0 + sin(clock * 5.0) * 9.0)
		if not Pad.active: Glyphs.draw(get_canvas_item(), "arrow", at, 62, UI.GOLD, 6, PI)

func _draw_line() -> void:
	var ci := get_canvas_item(); var ok: bool = _c.get("ok", false); var key: String = _c.get("key", ""); var d: String = _c.get("d", "")
	if Settings.has_action(key): key = Settings.key_text(key)
	var fs := 42; var ds := 26; var count := _c.has("of"); var tail := 128.0 if count else 0.0; var kh := 58.0
	var kw := UI.keycap(RID(), Vector2.ZERO, "", kh)
	if key != "": kw = (PadGlyph.width(key, kh) if Pad.active and PadGlyph.known(key) else maxf(kh, UI.width(key, int(kh * 0.56), UI.black) + kh * 0.55)) + 18.0
	var tw := UI.width(_c.t, fs, UI.black); var words := maxf(tw, UI.width(d, ds)); var w := 104.0 + kw + words + tail + 34.0
	var k := HUD.zoom; var most := _half() * 2.0 if not _low else size.x - 60.0; _drop = 0.0
	if not _low and most < w * k * 0.72: _drop = DROP; most = size.x - 1040.0 * k
	var z := k * minf(1.0, most / (w * k)) * (1.0 + 0.06 * sin(_pop * PI)); var s := clampf(_s.x, 0.0, 1.1)
	var mid := Vector2(size.x * 0.5, (TOP + _drop + H * 0.5) * k - (1.0 - s) * (H + 60.0) * k)
	if _low: mid = Vector2(size.x * 0.5, size.y - (H * 0.5 + 16.0) * k + (1.0 - s) * (H + 60.0) * k)
	UI.tilt(ci, Transform2D(0.0, Vector2(z, z), 0.0, mid)); box = Rect2(mid - Vector2(w, H) * 0.5 * z, Vector2(w, H + 34.0) * z)
	var r := Rect2(-w * 0.5, -H * 0.5, w, H)
	UI.plate(ci, r, UI.CREAM if not ok else UI.GREEN, {"r": 28, "lip": 9.0, "ink": 6.0, "inset": UI.RED if not ok else UI.CREAM, "inset_gap": 7.0, "inset_w": 3.0, "wonk": 2.0, "seed": 40, "shine": false})
	Glyphs.draw(ci, _c.g, r.position + Vector2(60, 45), 66.0 + 16.0 * _pop, UI.CREAM if ok else UI.GOLD if _c.g in ["usd", "crown"] else UI.tier_color(0) if _c.g == "zed" else UI.RED, 5, -0.08)
	var x := r.position.x + 108.0
	if key != "": UI.keycap(ci, Vector2(x, -5.0), key, kh); x += kw
	UI.text(ci, Vector2(x, -20.0 if d != "" else -5.0), _c.t, fs, UI.INK, 0, UI.black)
	if d != "": UI.text(ci, Vector2(x, 20.0), d, ds, UI.PLUM_3)
	if count:
		var n := int(_c.n); var of := int(_c.of); var cx := r.end.x - 80.0
		UI.text(ci, Vector2(cx, -20.0), "%d / %d" % [n, of], 32 if of < 100 else 27, UI.INK, 1, UI.black)
		UI.bar(ci, Rect2(cx - 48, 12, 96, 14), float(n) / maxf(1.0, of), UI.GREEN)
	# How far along, and the way out.
	var g := Game.hud.guide
	if g.off or _low: UI.tilt(ci); return
	for i in Guide.STEPS.size(): UI.circle(ci, Vector2(-w * 0.5 + 34 + i * 20, H * 0.5 + 17), 8, UI.INK); UI.circle(ci, Vector2(-w * 0.5 + 34 + i * 20, H * 0.5 + 17), 5, UI.GREEN if i < g.step or (i == g.step and ok) else UI.GOLD if i == g.step else UI.PLUM_3)
	UI.rich(ci, Vector2(w * 0.5 - 22, H * 0.5 + 21), "Hold [%s] to skip" % ("scoreboard" if Pad.active else "H"), 20, UI.CREAM, 2, 5)
	UI.tilt(ci)

## Over the thing itself while it is in view, else on a circle around the crosshair on the side to turn to.
func _draw_mark() -> void:
	var p := Game.player
	if p == null or p.camera == null or Game.hud._board.modulate.a < 0.5: return
	var ci := get_canvas_item(); var a := clampf(_mark, 0.0, 1.0); var k := HUD.zoom; var bob := sin(clock * 4.0) * 7.0; var c := size * 0.5; var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if not cam.is_position_behind(_at):
		var q := cam.unproject_position(_at)
		if Rect2(Vector2(size.x * 0.05, 150.0 * k), size - Vector2(size.x * 0.1, 330.0 * k)).has_point(q):
			q.y -= (22.0 + bob) * k; Glyphs.draw(ci, "arrow", q, 44.0 * k, Color(UI.GOLD, 0.9 * a), 4.5 * k, PI)
			var m := p.global_position.distance_to(_at)
			if m > 12.0: UI.text(ci, q - Vector2(0, 40.0 * k), "%d m" % int(m), int(24 * k), Color(UI.CREAM, a), 1, UI.black, 5, Color(UI.INK, a))
			return
	if not _c.get("far", false): return
	var ang := HudAlarm.angle_to_place(p, _at)
	var e := c + Vector2.from_angle(ang) * ((Game.hud.alarm.radius() if Game.hud.alarm else 300.0) + 10.0 + bob)
	Glyphs.draw(ci, "arrow", e, 50.0 * k, Color(UI.GOLD, 0.9 * a), 4.5 * k, ang + PI * 0.5)
	Glyphs.draw(ci, _c.g, e - Vector2.from_angle(ang) * 46.0 * k, 34.0 * k, Color(UI.tier_color(0) if _c.g in ["zed", "usd"] else UI.CREAM, a), 3.5 * k)
