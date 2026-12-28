class_name Reticle extends HudPart
## Everything around the crosshair: aim marks per weapon class, hitmarkers, damage arcs,
## breach arrows, hold ring, prompt and the low health edge.
var prompt_text := ""
var _hits: Array[Dictionary] = []
var _many := 0; var _many_t := 9.0  ## Zombies felled by one shot, and since when.
var _arcs: Array[Dictionary] = []
var _breach: Array[Dictionary] = []
var _edge_at: Array[Vector2] = []
var _spread := 8.0
var _kick := 0.0
var _prompt_s := Vector2.ZERO
var _shown_prompt := ""
var _edge: ColorRect; var _edge_mat: ShaderMaterial
var _hurt := 0.0
var _near := false; var _near_t := 0.0
var _dash_was := 0.0; var _dash_pop := 0.0
const EDGE := "shader_type canvas_item;
uniform float amount = 0.0; uniform float t; uniform vec3 col : source_color = vec3(0.7, 0.08, 0.1); uniform vec3 dirs[6];
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float a = atan(q.y, q.x);
	float r = pow(pow(abs(q.x), 3.4) + pow(abs(q.y), 3.4), 1.0 / 3.4);
	// A scalloped, hand-cut edge instead of a soft blur.
	float w = 0.03 * sin(a * 9.0 + t) + 0.02 * sin(a * 17.0 - t * 1.3);
	float e = 1.16 - amount * 0.24 + w;
	// It bulges in from where the bites come from: the way to turn, seen from the corner of the eye.
	for (int i = 0; i < 6; i++) if (dirs[i].z > 0.0) e -= dirs[i].z * 0.20 * pow(max(0.0, dot(normalize(q), dirs[i].xy)), 6.0);
	COLOR = vec4(col, (smoothstep(e, e + 0.02, r) * 0.5 + smoothstep(e + 0.07, e + 0.09, r) * 0.4) * step(0.001, amount));
}"

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_edge = ColorRect.new(); _edge.mouse_filter = MOUSE_FILTER_IGNORE; _edge.show_behind_parent = true
	_edge_mat = ShaderMaterial.new(); var s := Shader.new(); s.code = EDGE; _edge_mat.shader = s; _edge.material = _edge_mat; add_child(_edge); _edge.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if Game.player:
		Game.player.hurt.connect(_on_hurt)
		if Game.player.weapons and Game.player.weapons.has_signal("fired"): Game.player.weapons.fired.connect(func(_id: String) -> void: _kick = minf(1.6, _kick + 0.6))
	if Game.build: Game.build.breached.connect(_on_breach); Game.build.struck.connect(_on_struck)

func _on_hurt(amount: float, from: Vector3) -> void:
	_hurt = minf(1.0, _hurt + clampf(amount / 40.0, 0.12, 0.6))
	if Game.player and from.distance_to(Game.player.global_position) < 0.1: return  # Nobody knows where that came from.
	for a in _arcs:
		if a.from.distance_to(from) < 3.0: a.t = 0.0; a.w = minf(1.0, a.w + amount / 60.0); return
	_arcs.append({"from": from, "t": 0.0, "w": clampf(amount / 40.0, 0.25, 1.0)})
	if _arcs.size() > 6: _arcs.remove_at(0)
func _on_breach(b: Building) -> void:
	if Game.hud and Game.hud.alarm: Game.hud.alarm.ping(&"hall" if b.data.kind == "core" else &"breach", b.global_position)
## A "!" on whatever is being hit: yellow, and red once it is nearly gone.
func _on_struck(b: Building, _dying: bool) -> void:
	for x in _breach:
		if x.b == b: x.t = minf(x.t, 0.35); return
	_breach.append({"b": b, "pos": b.global_position + Vector3.UP * 2.0, "t": 0.0})
	if _breach.size() > 5:
		# Those in real danger stay.
		var k := 0
		while k < _breach.size() - 1 and _red(_breach[k]): k += 1
		_breach.remove_at(k)
static func _red(x: Dictionary) -> bool: return is_instance_valid(x.b) and x.b.ratio() < BuildSystem.DYING
## Everything one shot does arrives within the same few frames (bullets, then their blasts and arcs) and is one mark.
func hit(kill: bool, head: bool, n := 1, cheap := false) -> void:
	if kill:
		_many = _many + n if _many_t < 0.04 else (n if n >= 5 or _many_t > 0.45 else _many)
		if _many >= 5 and (n >= 5 or _many_t < 0.04): _many_t = 0.0
		elif _many_t > 0.45: _many_t = 0.0
	if not _hits.is_empty() and _hits[-1].t < 0.04:
		var l := _hits[-1]; l.n = (l.n if l.k else 0) + (n if kill else 0); l.k = l.k or kill; l.h = l.h or head; l.c = l.c or cheap
		return
	_hits.append({"t": 0.0, "k": kill, "h": head, "n": n if kill else 0, "c": cheap})
	if _hits.size() > 6: _hits.remove_at(0)

func _process(dt: float) -> void:
	clock += dt; _many_t += dt; _kick = maxf(0.0, _kick - dt * 6.0); _hurt = maxf(0.0, _hurt - dt * 1.6); _dash_pop = maxf(0.0, _dash_pop - dt * 3.0)
	for l in [_hits, _arcs, _breach]:
		for x in l: x.t += dt
	_hits = _hits.filter(func(h: Dictionary) -> bool: return h.t < 0.28)
	_arcs = _arcs.filter(func(h: Dictionary) -> bool: return h.t < 1.3)
	_breach = _breach.filter(func(h: Dictionary) -> bool: return h.t < 7.0 and is_instance_valid(h.b) and not h.b.dead)
	var p := Game.player
	var low := 0.0
	if p: low = p.weakness() * (0.8 + 0.2 * sin(clock * 5.0)) if not p.downed else 0.75
	_edge_mat.set_shader_parameter("amount", maxf(low, _hurt * 0.75)); _edge_mat.set_shader_parameter("t", clock * 1.5); _edge.visible = low > 0.0 or _hurt > 0.0
	var dirs := PackedVector3Array(); dirs.resize(6)
	if p: for i in mini(6, _arcs.size()):
		var v := Vector2.from_angle(_bearing(p, _arcs[i].from)); dirs[i] = Vector3(v.x, v.y, _arcs[i].w * clampf(1.3 - _arcs[i].t, 0.0, 1.0))
	_edge_mat.set_shader_parameter("dirs", dirs)
	_edge_mat.set_shader_parameter("col", Color("5d2a4a") if p and p.downed else Color("b8181f"))
	# Nobody saws at a wreck with teeth in their leg.
	_near_t -= dt
	if _near_t <= 0.0: _near_t = 0.2; _near = p != null and Game.horde != null and not Game.horde.relaxed and not Game.horde.in_radius(p.global_position, 14.0, 1).is_empty()
	var ask := "" if _near and p.hold_progress <= 0.0 and prompt_text.contains("salvage") else prompt_text
	if ask != "": _shown_prompt = ask
	_prompt_s = UI.spring(_prompt_s, 1.0 if ask != "" else 0.0, dt, 420, 26)
	if p and p.weapons:
		var target := 8.0
		var w := p.weapons.current_data(); var cam := p.camera
		if w and cam: target = 5.0 + tan(deg_to_rad(p.weapons.spread_deg())) / tan(deg_to_rad(cam.fov * 0.5)) * size.y * 0.5
		_spread = lerpf(_spread, target, 1.0 - exp(-dt * 22.0))
	queue_redraw()

func _tick(ci: RID, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := (b - a).normalized() * 2.0
	RenderingServer.canvas_item_add_line(ci, a - d, b + d, Color(UI.INK, col.a), w + 5.0); RenderingServer.canvas_item_add_line(ci, a, b, col, w)

func _draw() -> void:
	var ci := get_canvas_item(); var c := size * 0.5; var p := Game.player
	if p == null: return
	var over := p.overhead
	if p.from_top() and not over: c = p.cursor()
	if not p.downed and not p.ui_open and not over: _cross(ci, c, p)
	for h in _hits:
		var f: float = h.t / 0.28; var a := 1.0 - f * f; var e := 1.0 - pow(1.0 - minf(1, f * 2.2), 3)
		var col := (UI.RED if h.k else UI.CREAM) if not h.h else UI.GOLD
		if h.c: col = Color("b9b2a6")
		# Wider and heavier with every doubling of the kills.
		var big := minf(6.0, log(maxf(1.0, h.n)) / log(2.0))
		var r0 := 9.0 + e * (10.0 if h.k else 5.0) + big * 3.0; var len := (17.0 if h.k else 11.0) + big * 3.0
		for i in 4:
			var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			_tick(ci, c + d * r0, c + d * (r0 + len), (4.5 if h.k else 3.0) + big * 0.6, Color(col, a))
		if h.k: UI.ring(ci, c, 12.0 + e * (24.0 + big * 10.0), Color(col, a * 0.45), (3.0 + big * 1.6) * (1.0 - f) + 1.0)
		# A sleeper shot from inside the base: this is all it pays.
		if h.c and h.k: UI.text(ci, c + Vector2(34, 30 - e * 10.0), "%d%%" % roundi(HordeManager.SLEEPER_PAY * 100.0), 24, Color(UI.GOLD, a), 0, UI.black, 6, Color(UI.INK, a))
		if h.h and h.k: Glyphs.draw(ci, "star", c + Vector2(0, -34 - e * 14.0), 26, Color(UI.GOLD, a), 0)
	if _many >= 5 and _many_t < 0.7:
		var pop := 1.0 + 0.5 * exp(-_many_t * 14.0); var a := clampf((0.7 - _many_t) * 5.0, 0.0, 1.0); var fs := int(minf(58.0, 26.0 + 7.0 * log(_many / 5.0) / log(2.0)) * pop)
		UI.text(ci, c + Vector2(0, -78 - _many_t * 16.0), "x%d" % _many, fs, Color(UI.GOLD, a), 1, UI.black, 7, Color(UI.INK, a))
	# The dash fills up again under the crosshair. Nothing to see once it is ready, but for a short blink.
	if p.boots().get("dash", false) and not p.build_mode and not p.downed and not over:
		var left := p.dash_cd / PlayerController.DASH_CD
		if left > 0.0: UI.band(ci, c, 58, 9, PI * 0.35, PI * 0.65, Color(UI.INK, 0.7)); UI.band(ci, c, 58, 5, PI * 0.65 - PI * 0.3 * (1.0 - left), PI * 0.65, UI.CREAM)
		elif _dash_was > 0.0: _dash_pop = 1.0
		if _dash_pop > 0.0: UI.band(ci, c, 58, 7, PI * 0.35, PI * 0.65, Color(UI.GREEN, _dash_pop))
		_dash_was = left
	if p.camera:
		for a in _arcs: _damage_arc(ci, c, a, p)
		_edge_at.clear()
		_breach.sort_custom(func(m: Dictionary, n: Dictionary) -> bool: return _red(m) and not _red(n))
		for b in _breach: _breach_mark(ci, b, p)
	if over and Pad.active:
		# The pad's own pointer: the system one is hidden.
		var q := p.cursor(); UI.ring(ci, q, 17, UI.INK, 10); UI.ring(ci, q, 17, UI.GOLD, 5); UI.circle(ci, q, 5, UI.INK); UI.circle(ci, q, 3, UI.CREAM)
	if p.hold_progress > 0.0:
		UI.ring(ci, c, 40, Color(UI.INK, 0.75), 13); UI.band(ci, c, 40, 8, -PI / 2, -PI / 2 + TAU * p.hold_progress, UI.GOLD)
	# Prompt
	if _prompt_s.x > 0.02 and _shown_prompt != "":
		var deny := p.build_mode and not p.note_ok; var s := clampf(_prompt_s.x, 0, 1.2); var fs := roundi(28.0 * minf(HUD.zoom, 1.3)); var y := c.y + (minf(62.0, Game.hud.build_bar.card_top() - c.y - fs - 14.0) if p.build_mode else minf(232.0, size.y * 0.5 - 330.0 * minf(HUD.zoom, 1.27))) + (1.0 - s) * 24.0  # The build card starts right below.
		if over: y = 250.0
		var w := UI.rich(ci, Vector2.ZERO, _shown_prompt, fs, Color.TRANSPARENT) + 48
		var a := clampf(s * 1.4 - 0.2, 0, 1)
		if a > 0.5:
			UI.soft(ci, Rect2(c.x - w * 0.5, y - fs - 3, w, fs * 2 + 8), UI.PLUM if not deny else UI.RED, {"r": 20, "wonk": 2.0, "seed": 77, "shine": false, "inset": UI.PLUM_3 if not deny else Color.TRANSPARENT, "inset_gap": 5.0})
			UI.rich(ci, Vector2(c.x, y - 3), _shown_prompt, fs, UI.CREAM, 1)

func _cross(ci: RID, c: Vector2, p: PlayerController) -> void:
	if p.weapons == null: return
	var col := UI.CREAM; var w := p.weapons.current_data()
	if p.picking: return
	if p.from_top():
		# From above one pointer for everything (owner's rule, December 2026): it says where, not what is in your hand.
		var r := 13.0 + minf(_kick, 1.0) * 3.0
		UI.ring(ci, c, r, UI.INK, 7.5); UI.ring(ci, c, r, col, 3.0); UI.circle(ci, c, 4.6, UI.INK); UI.circle(ci, c, 2.6, UI.GOLD)
		return
	if p.build_mode: _tick(ci, c - Vector2(12, 0), c + Vector2(12, 0), 3, UI.GOLD); _tick(ci, c - Vector2(0, 12), c + Vector2(0, 12), 3, UI.GOLD); return
	if w == null:
		UI.circle(ci, c, 6, UI.INK); UI.circle(ci, c, 4, col); UI.ring(ci, c, 17, UI.INK, 6); UI.ring(ci, c, 17, Color(col, 0.9), 2.5)
		return
	if p.weapons.scoped(): return
	var s := _spread + _kick * 7.0
	match w.cat:
		"sidearm", "rifle":
			var l := 11.0 if w.cat == "sidearm" else 15.0
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN] + ([Vector2.UP] if w.cat == "sidearm" else []): _tick(ci, c + d * s, c + d * (s + l), 3.0, col)
			UI.circle(ci, c, 5.0, UI.INK); UI.circle(ci, c, 2.4, col)
		"shotgun":
			for i in 4:
				var a := PI * 0.5 * i + PI * 0.25
				UI.line(ci, UI.arc_pts(c, s + 4, a - 0.45, a + 0.45), UI.INK, 8); UI.line(ci, UI.arc_pts(c, s + 4, a - 0.42, a + 0.42), col, 4)
			UI.circle(ci, c, 5.0, UI.INK); UI.circle(ci, c, 2.4, col)
		"smg":
			for a in [-PI / 2, PI / 6, PI * 5 / 6]:
				var d := Vector2.from_angle(a); _tick(ci, c + d * s, c + d * (s + 12), 3.5, col)
			UI.circle(ci, c, 5.0, UI.INK); UI.circle(ci, c, 2.4, col)
		"spray":
			var r := maxf(30.0, s)
			for i in 8: UI.line(ci, UI.arc_pts(c, r, i * TAU / 8 + clock * 0.4, i * TAU / 8 + 0.42 + clock * 0.4), UI.INK, 7); UI.line(ci, UI.arc_pts(c, r, i * TAU / 8 + clock * 0.4, i * TAU / 8 + 0.4 + clock * 0.4), Color("ff9a4a") if w.id == "flamethrower" else (Color("9fe0ff") if w.id == "cryo" else Color("c4f04a")), 3.5)
		"heavy":
			for d in [-1, 1]:
				for l in [[7.0, UI.INK], [3.5, col]]: UI.line(ci, PackedVector2Array([c + Vector2(d * (s + 16), -13), c + Vector2(d * (s + 6), -13), c + Vector2(d * (s + 6), 13), c + Vector2(d * (s + 16), 13)]), l[1], l[0])
			UI.circle(ci, c, 5, UI.INK); UI.circle(ci, c, 3, UI.RED)
			if w.mode == "lob": for i in 3: _tick(ci, c + Vector2(-7 + i * 2, 18 + i * 11), c + Vector2(7 - i * 2, 18 + i * 11), 2.5, col)
		"energy":
			var r := 15.0 + s * 0.6
			for i in 3:
				var a := -PI / 2 + i * TAU / 3 + p.weapons.heat * 3.0
				UI.line(ci, PackedVector2Array([c + Vector2.from_angle(a - 0.5) * r, c + Vector2.from_angle(a) * (r + 7), c + Vector2.from_angle(a + 0.5) * r]), UI.INK, 7)
				UI.line(ci, PackedVector2Array([c + Vector2.from_angle(a - 0.46) * r, c + Vector2.from_angle(a) * (r + 7), c + Vector2.from_angle(a + 0.46) * r]), Color("a8e4ff"), 3.5)
			UI.circle(ci, c, 5.0, UI.INK); UI.circle(ci, c, 2.4, col)

func _bearing(p: PlayerController, w: Vector3) -> float:
	var d := w - p.global_position
	return Vector2(d.x, d.z).rotated(p.facing()).angle()
func _damage_arc(ci: RID, c: Vector2, a: Dictionary, p: PlayerController) -> void:
	var al := clampf((1.3 - a.t) * 1.6, 0, 1); var ang := _bearing(p, a.from); var half: float = 0.16 + a.w * 0.26
	var r := 176.0 + sin(minf(a.t * 10.0, PI)) * 14.0
	# Tapered crescent, thick in the middle.
	for k in [[8.0, Color(UI.INK, 0.85 * al)], [0.0, Color(UI.RED, al)]]:
		var o := PackedVector2Array(); var inn := PackedVector2Array()
		for i in 15:
			var f: float = i / 14.0; var x: float = lerpf(-half - k[0] * 0.004, half + k[0] * 0.004, f); var th: float = (sin(f * PI) * (10.0 + a.w * 16.0) + k[0]) * 0.5
			o.append(c + Vector2.from_angle(ang + x) * (r + th)); inn.append(c + Vector2.from_angle(ang + x) * (r - th))
		inn.reverse()
		if k[0] == 0.0: o.remove_at(0); o.remove_at(o.size() - 1)
		UI.poly(ci, o + inn, k[1])
## The painted "warn" picture has one colour only, and this one has to turn from yellow to red.
static func _sign(ci: RID, at: Vector2, h: float, col: Color, al: float) -> void:
	for k in [[h * 0.62, Color(UI.INK, al)], [h * 0.47, col]]:
		var r: float = k[0]; UI.poly(ci, PackedVector2Array([at + Vector2(0, -r * 1.05), at + Vector2(r, r * 0.75), at + Vector2(-r, r * 0.75)]), k[1])
	var dark: bool = col.g > 0.5; var on := Color(UI.INK if dark else UI.CREAM, al)
	UI.rr(ci, Rect2(at + Vector2(-h * 0.045, -h * 0.17), Vector2(h * 0.09, h * 0.27)), int(h * 0.04), on); UI.circle(ci, at + Vector2(0, h * 0.21), h * 0.055, on)
## A sign over the lost building itself, once it is in view. The way there is HudAlarm.
func _breach_mark(ci: RID, b: Dictionary, p: PlayerController) -> void:
	var al := clampf((7.0 - b.t) * 1.5, 0, 1); var pos: Vector3 = b.pos; var dist := p.global_position.distance_to(pos); var cam := p.camera
	var col := Color(Color("ff3a2e") if _red(b) else UI.GOLD, al); var pop := 1.0 + maxf(0.0, 0.35 - b.t) * 1.6
	if not cam.is_position_behind(pos):
		var s := cam.unproject_position(pos)
		if Rect2(Vector2(120, 170), size - Vector2(240, 400)).has_point(s):
			_sign(ci, s, (46 * pop + sin(clock * 9) * 4) * (1.2 if _red(b) else 1.0), col, al)
			UI.text(ci, s + Vector2(0, 38), "%dm" % int(dist), 24, Color(UI.CREAM, al), 1, UI.black, 5, Color(UI.INK, al))
			return
	# Out of sight: the same mark waits at the edge of the screen, on the side to turn to. A thin tip says which way.
	var box := Rect2(Vector2(130, 180), size - Vector2(260, 420)); var c := box.get_center(); var d := Vector2.from_angle(HudAlarm.angle_to_place(p, pos))
	var far := minf(box.size.x * 0.5 / maxf(absf(d.x), 0.001), box.size.y * 0.5 / maxf(absf(d.y), 0.001)); var at := c + d * far
	for o in _edge_at: if o.distance_to(at) < 70.0: return
	_edge_at.append(at); var out := d.orthogonal() * 11.0; var tip := at + d * (40.0 + 5.0 * sin(clock * 9) + 24.0 * maxf(0.0, d.y))
	UI.poly(ci, PackedVector2Array([tip + d * 18.0, tip - out, tip + out]), col)
	_sign(ci, at, (46 * pop + sin(clock * 9) * 4) * (1.2 if _red(b) else 1.0), col, al)
	UI.text(ci, at + Vector2(0, 38), "%dm" % int(dist), 24, Color(UI.CREAM, al), 1, UI.black, 5, Color(UI.INK, al))
