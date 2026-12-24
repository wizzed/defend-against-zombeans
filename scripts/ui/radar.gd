class_name Radar extends HudPart
## The one map: a round tin radar. The dial (rings, border, horde dots, sweep) is one shader on data refreshed at 10 Hz; markers
## are drawn on top, a few times a second while nobody moves. Turns with the player.
## The border is coloured by how it holds and the rim says who comes from where, both from HudFront, whose plate sits below.
const SHADER := "shader_type canvas_item;
uniform sampler2D horde : filter_nearest;
uniform vec4 yard;  // west, north, east, south
uniform vec3 marks = vec3(58.0, 88.0, 118.0); uniform float dread = 152.0; uniform float top = 200.0; uniform float land_half = 256.0; uniform float valley = 238.0; uniform sampler2D edge_tex : repeat_disable, filter_linear;  // See Land.
uniform vec4 bub[64]; uniform int bubs = 0; uniform bool ring_map = false;  // The round valley.

uniform vec2 me; uniform float yaw; uniform float range_m = 88.0; uniform float t; uniform float danger; uniform float pulse; uniform float edge = 0.0;  // 1 just after the player crossed the border, or the border moved.
uniform vec4 heat = vec4(0.0);  // Every side of the border: 0 holds, 0.5 is pushed, 1 is broken.
uniform vec3 grass : source_color; uniform vec3 deep : source_color; uniform vec3 gold : source_color; uniform vec3 zed : source_color; uniform vec3 hot : source_color;
float h21(vec2 p) { p = fract(p * vec2(234.34, 435.345)); p += dot(p, p + 34.23); return fract(p.x * p.y); }
// A side that is pushed is thick and orange, one that is broken thick, red and in pieces: told apart without colours as well.
vec3 rim(vec3 col, vec2 w, float d, float px) {
	int i = ring_map ? (abs(w.y) >= abs(w.x) ? (w.y < 0.0 ? 0 : 2) : (w.x > 0.0 ? 1 : 3)) : (w.x < -16.0 ? 0 : w.x < 16.0 ? 1 : 2);
	float h = ring_map || w.y < yard.y + 6.0 ? heat[i] : 0.0; float wide = 2.8 + edge * 5.0 + h * 3.0;
	vec3 c = h < 0.25 ? gold : h < 0.75 ? vec3(1.0, 0.55, 0.10) : vec3(1.0, 0.20, 0.14);
	float cut = h < 0.75 ? 1.0 : step(0.38, fract((w.x + w.y) / 11.0 - t * 0.8));
	return mix(col, c, smoothstep(px * wide, px * wide * 0.5, abs(d)) * cut);
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q);
	float c = cos(yaw), s = sin(yaw);
	vec2 w = me + vec2(c * q.x + s * q.y, -s * q.x + c * q.y) * range_m;
	float px = range_m * fwidth(q.x) ;
	vec3 col = deep;
	if (ring_map) {
		float d0 = length(w); d0 = d0 <= 60.0 ? d0 : 60.0 + (d0 - 60.0) * 178.0 / (valley - 60.0); float b = 1e5;
		for (int i = 0; i < bubs; i++) b = min(b, length(w - bub[i].xy) - bub[i].z);
		col = mix(col, grass, smoothstep(px, -px, b));
		float rings[5] = {28.0, 60.0, 105.0, 160.0, 230.0};
		for (int i = 0; i < 5; i++) { float k = abs(d0 - rings[i]); col = mix(col, col + 0.13, smoothstep(px * 1.6, px * 0.6, k)); }
		if (d0 > 235.0) col = deep * 0.45;
		if (bubs > 0) col = rim(col, w, b, px);
	} else {
		vec2 ends = texture(edge_tex, vec2(0.5, ((w.y + land_half) * 0.5 + 0.5) / (land_half + 1.0))).rg;
		float b = max(max(ends.x + 3.0 - w.x, w.x - ends.y + 3.0), max(yard.y - w.y, w.y - yard.w));
		col = mix(col, grass, smoothstep(px, -px, b));
		col = mix(col, col + 0.10, smoothstep(px * 1.6, px * 0.6, min(abs(w.y + marks.x), min(abs(w.y + marks.y), abs(w.y + marks.z)))));
		// The Evil Towers' ground, and the cliffs.
		col = mix(col, vec3(0.36, 0.08, 0.20), smoothstep(-px, px, -dread - w.y) * 0.8);
		col = mix(col, vec3(0.95, 0.2, 0.35), smoothstep(px * 2.4, px * 1.0, abs(w.y + dread)));
		if (max(max(w.x - ends.y, ends.x - w.x), max(-top - w.y, w.y - 42.0)) > 0.0) col = deep * 0.4;
		else col = rim(col, w, b, px);
	}
	// Horde: a jittered dot per 4 m patch, more of them where the 8 m cell is fuller.
	vec2 g = w / 4.0; vec2 cell = floor(g); vec2 hc = floor((w + land_half) / 8.0); float hn = land_half / 4.0;
	if (hc.x >= 0.0 && hc.y >= 0.0 && hc.x < hn && hc.y < hn) {
		float n = texelFetch(horde, ivec2(hc), 0).r * 255.0;
		float k = h21(cell + 7.0);
		vec2 o = vec2(h21(cell), h21(cell + 3.1)) * 0.72 - 0.36;
		float on = step(k, clamp(n * 0.28, 0.0, 1.0)) * step(0.5, n);
		float dd = length(fract(g) - 0.5 - o) * 4.0; float size = 1.15 + min(1.5, n * 0.09);
		col = mix(col, mix(zed, hot, clamp(n / 26.0, 0.0, 1.0)), on * smoothstep(size + px, size - px, dd));
	}
	// Siren rings roll outward from the tower.
	if (pulse > 0.0) { float k = fract(t * 0.32) * 240.0; float m = abs(length(w - vec2(11.0, -8.0)) - k); col = mix(col, vec3(0.95, 0.3, 0.26), smoothstep(3.0, 0.0, m) * (1.0 - k / 240.0) * pulse); }
	col = mix(col, vec3(0.95, 0.25, 0.22), danger * smoothstep(0.6, 1.0, r) * (0.5 + 0.5 * sin(t * 9.0)) * 0.7);
	COLOR = vec4(col, smoothstep(1.0, 0.985, r));
}"
const R := 128.0
var _dial: ColorRect; var _mat: ShaderMaterial; var _tex: ImageTexture
var _marks: Control
var _t := 0.0; var _mt := 0.0; var _danger := 0.0
## Metres from the middle to the rim. Grows with the base, so that its border stays on the dial.
var range_m := 88.0
var _seen := Vector3.INF
var _breach := {}
var _edge := 0.0
## In or out: the line on the dial swells for a moment, so the word and the line are learnt together.
func flash_edge() -> void: _edge = 1.0

func _ready() -> void:
	_mat = ShaderMaterial.new(); var s := Shader.new(); s.code = SHADER; _mat.shader = s
	_dial = ColorRect.new(); _dial.material = _mat; _dial.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_dial)
	_dial.position = _mid() - Vector2(R, R); _dial.size = Vector2(R, R) * 2.0
	_tex = ImageTexture.create_from_image(Image.create_empty(Land.hn, Land.hn, false, Image.FORMAT_RGBA8))
	_mat.set_shader_parameter("marks", Vector3(Terrain.RINGS[1], Terrain.RINGS[2], Terrain.RINGS[3])); _mat.set_shader_parameter("dread", -Terrain.DREAD); _mat.set_shader_parameter("top", -Terrain.TOP)
	_mat.set_shader_parameter("land_half", Land.half); _mat.set_shader_parameter("valley", Land.valley); _mat.set_shader_parameter("edge_tex", Terrain.edges())
	for kv in [["horde", _tex], ["grass", Color("4d6b38")], ["deep", Color("33262f")], ["gold", UI.GOLD], ["zed", Color("a8e060")], ["hot", Color("ff6a3c")]]: _mat.set_shader_parameter(kv[0], kv[1])
	_marks = Control.new(); _marks.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_marks); _marks.draw.connect(_draw_marks)
	if Game.build: Game.build.breached.connect(func(b: Building) -> void: _breach[b.uid] = 6.0; _danger = 1.0)

func _mid() -> Vector2: return Vector2(size.x - R - 16, size.y - R - 18)

func _process(dt: float) -> void:
	clock += dt; _t -= dt; _danger = maxf(0.0, _danger - dt * 0.4)
	for k in _breach.keys():
		_breach[k] -= dt
		if _breach[k] <= 0.0: _breach.erase(k)
	var p := Game.player
	if p == null: return
	_mat.set_shader_parameter("me", Vector2(p.global_position.x, p.global_position.z)); _mat.set_shader_parameter("yaw", p.rotation.y)
	_edge = maxf(0.0, _edge - dt * 0.8); _mat.set_shader_parameter("edge", _edge)
	_mat.set_shader_parameter("t", clock); _mat.set_shader_parameter("danger", _danger); _mat.set_shader_parameter("range_m", range_m)
	_mat.set_shader_parameter("pulse", 0.0 if Game.siren == null or Game.siren.relaxed or Game.siren.dead else 0.9)
	# The marks move with the player. Standing still, a few times a second will do.
	var now := Vector3(p.global_position.x, p.rotation.y * 40.0, p.global_position.z); _mt -= dt
	if _mt <= 0.0: _mt = maxf(0.033 if now.distance_to(_seen) > 0.15 else 0.16, lazy); _seen = now; _marks.queue_redraw()
	var f := Game.hud.front if Game.hud else null
	if f: range_m = lerpf(range_m, clampf(60.0 + 0.6 * f.far(), 88.0, 150.0), 1.0 - exp(-dt * 2.0))
	if _t > 0.0: return
	_t = 0.1
	if Game.horde and Game.horde._count.size() == Land.hn * Land.hn:
		# The count array is little-endian int32, so its bytes are an RGBA8 image with the count in red.
		_tex.update(Image.create_from_data(Land.hn, Land.hn, false, Image.FORMAT_RGBA8, Game.horde._count.to_byte_array()))
	_mat.set_shader_parameter("ring_map", not Terrain.canyon())
	if f:
		var h := Vector4.ZERO
		for i in f.sides.size(): h[i] = f.sides[i] * 0.5
		_mat.set_shader_parameter("heat", h)
	if Game.build and not Terrain.canyon():
		var b := PackedVector4Array()
		for d in Game.build.bubbles():
			if b.size() < 64: b.append(Vector4(d.center.x, d.center.y, d.radius, 0))
		var n := b.size(); b.resize(64)
		_mat.set_shader_parameter("bub", b); _mat.set_shader_parameter("bubs", n)
	elif Game.build:
		var y := Game.build.yard(); _mat.set_shader_parameter("yard", Vector4(y.position.x, y.position.y, y.end.x, y.end.y))
func _draw() -> void:
	var ci := get_canvas_item(); var c := _mid()
	UI.circle(ci, c + Vector2(0, 11), R + 21, Color(0.06, 0.03, 0.05, 0.35))
	UI.circle(ci, c + Vector2(0, 6), R + 19, UI.INK); UI.circle(ci, c, R + 19, UI.INK)
	UI.circle(ci, c + Vector2(0, 5), R + 14, UI.BRASS_2); UI.circle(ci, c, R + 14, UI.BRASS)
	UI.band(ci, c, R + 10.5, 3.0, -2.5, -1.1, UI.BRASS_3); UI.band(ci, c, R + 10.5, 3.0, -0.98, -0.88, UI.BRASS_3)
	UI.circle(ci, c, R + 5, UI.INK)
	for i in 4: UI.screw(ci, c + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * (R + 9.5), 5.0, i * 1.1)

## Who comes from where, along the rim: the thicker the more, with the number inside. A side under pressure has an arrow that
## pushes in, a broken one a bigger, red one that is already through.
var _rim: Array[float] = []
func _draw_sides(ci: RID) -> void:
	_rim.clear(); var f := Game.hud.front if Game.hud else null; var p := Game.player
	if f == null: return
	var out: Array[float] = []; var c := _mid()
	for s in f.sides.size():
		var e := f.edge(s) + (Vector3(0, 0, -24.0) if not f.ring else Vector3.ZERO); var d := Vector2(e.x - p.global_position.x, e.z - p.global_position.z).rotated(p.rotation.y); out.append(d.angle())
	# Three sides of one line lie close together from far away: keep them apart.
	if not f.ring: for s in [0, 2]:
		var d := angle_difference(out[1], out[s])
		if absf(d) < 0.62: out[s] = out[1] + (0.62 if s == 2 else -0.62)
	for s in f.sides.size():
		var st := f.sides[s]; var n := f.coming[s]; var a := out[s]; var half := 0.27 if not f.ring else 0.5; var dir := Vector2.from_angle(a)
		if n > 0 or st != HudFront.HOLD:
			_rim.append(a)
			var w := 5.0 + minf(9.0, 2.6 * log(1.0 + n) / log(10.0) * 1.4); var col := UI.tier_color(0) if st == HudFront.HOLD else UI.GOLD if st == HudFront.PUSHED else UI.RED.lightened(0.15 + 0.15 * sin(clock * 14.0))
			UI.band(ci, c, R - 2.0 - w * 0.5, w + 5.0, a - half - 0.02, a + half + 0.02, UI.INK); UI.band(ci, c, R - 2.0 - w * 0.5, w, a - half, a + half, col)
		if st != HudFront.HOLD:
			var bob := sin(clock * (13.0 if st == HudFront.BREAK else 7.0)) * 2.0
			Glyphs.draw(ci, "arrow", c + dir * (R - (12.0 if st == HudFront.PUSHED else 22.0) + bob), 26.0 if st == HudFront.PUSHED else 38.0, UI.GOLD if st == HudFront.PUSHED else UI.RED, 4.0, a - PI * 0.5)
		if n > 0: UI.text(ci, c + dir * (R - (26.0 if st == HudFront.HOLD else 44.0)), Economy.short(n) if n >= 10_000 else str(n), 20, UI.CREAM, 1, UI.black, 5)

func _to_dial(w: Vector3, clamp_edge := false) -> Vector2:
	var p := Game.player; var d := Vector2(w.x - p.global_position.x, w.z - p.global_position.z).rotated(p.rotation.y) / range_m
	if d.length() > 0.93: return _mid() + d.normalized() * 0.93 * R if clamp_edge else Vector2.INF
	return _mid() + d * R

static func _flag(ci: RID, at: Vector2, size: float) -> void: Glyphs.draw(ci, "flag", at, size, Objectives.LOOKS.banner.color, 3.5)

const KIND_COLOR := {"wall": Color("d8c8b4"), "gate": Color("d8c8b4"), "turret": Color("ffc93c"), "barracks": Color("7fb4ee"), "hazard": Color("ff8f4a"), "core": Color("fbf5ea")}
const SALVAGE := {"scr": Color("ffb45c"), "cor": Color("c77bff"), "hrt": Color("ff4f6d")}
func _draw_marks() -> void:
	var ci := _marks.get_canvas_item(); var p := Game.player
	if p == null: return
	if Game.build:
		for b: Building in Game.build.buildings.values():
			if b.data.kind in ["siren", "core", "relay", "armory", "lure"]: continue
			var q := _to_dial(b.global_position)
			if q == Vector2.INF: continue
			var s := maxf(3.0, b.data.size.x * R / range_m); var s2 := maxf(3.0, b.data.size.y * R / range_m)
			var m := Transform2D(p.rotation.y - b.rot * PI * 0.25, q)
			var c: Color = KIND_COLOR.get(b.data.kind, Color("c9b6d8"))
			if _breach.has(b.uid) and int(clock * 8.0) % 2 == 0: c = UI.RED
			UI.poly(ci, m * PackedVector2Array([Vector2(-s, -s2) * 0.5, Vector2(s, -s2) * 0.5, Vector2(s, s2) * 0.5, Vector2(-s, s2) * 0.5]), c)
		for b: Building in Game.build.buildings.values():
			var g: String = {"siren": "horn", "core": "house", "relay": "flag", "armory": "hammer", "lure": "horn"}.get(b.data.kind, "")
			if g == "": continue
			var q := _to_dial(b.global_position, b.data.kind == "core")
			if q != Vector2.INF: Glyphs.draw(ci, g, q, 24 if b.data.kind == "core" else 18, UI.RED if b.data.kind in ["siren", "core", "lure"] else (UI.GREEN if b.data.kind == "relay" else UI.BRASS), 3)
	if Game.terrain:
		# Salvage that is still there.
		for n in Game.terrain.nodes:
			if n.taken: continue
			var q := _to_dial(n.pos)
			if q != Vector2.INF: UI.circle(ci, q, 5.0, UI.INK); UI.circle(ci, q, 3.2, SALVAGE[n.res])
	# Side goals wait for the first steps, see ObjectivesView.lit(). Every enemy flag is a red flag; the nearest one sticks to the
	# rim while it is out of range, so there is always a way to go.
	if Game.objectives:
		var next := {}; var bd := INF
		for o: Dictionary in Game.objectives.items.values():
			if o.kind == "banner" and p.global_position.distance_squared_to(o.pos) < bd: bd = p.global_position.distance_squared_to(o.pos); next = o
		for o: Dictionary in Game.objectives.items.values():
			if o.kind == "banner":
				var at := _to_dial(o.pos, o == next)
				if at != Vector2.INF: _flag(ci, at, 24.0 if o == next else 20.0)
				continue
			if not Game.objectives.view.listed(o): continue
			var look: Dictionary = Objectives.LOOKS[o.kind]; var q := _to_dial(o.pos, o.zone < 0)
			if q != Vector2.INF: UI.circle(ci, q, 13.0 + 1.5 * sin(clock * 4.0), Color(look.color, 0.3)); Glyphs.draw(ci, look.glyph, q, 22, look.color, 3)
	_draw_sides(ci)
	# Which way is north. The enemy's gates in the canyon, a name for a side in the valley. The marks on the rim go first.
	for k in 4:
		var d := Vector2(sin(k * PI * 0.5), -cos(k * PI * 0.5)).rotated(p.rotation.y)
		if _rim.any(func(a: float) -> bool: return absf(angle_difference(a, d.angle())) < 0.36): continue
		UI.circle(ci, _mid() + d * (R - 13.0), 12.0, Color(UI.INK, 0.7)); UI.text(ci, _mid() + d * (R - 13.0), "NESW"[k], 20, UI.RED if k == 0 else UI.CREAM, 1, UI.black, 4)
	if Game.units:
		for v in Game.units.soldier_positions():
			var q := _to_dial(v)
			if q != Vector2.INF: UI.circle(ci, q, 3.2, UI.INK); UI.circle(ci, q, 2.2, Color("8fc4ff"))
		for v in Game.units.drone_positions():
			var q := _to_dial(v)
			if q != Vector2.INF: UI.poly(ci, PackedVector2Array([q + Vector2(0, -3), q + Vector2(3, 0), q + Vector2(0, 3), q + Vector2(-3, 0)]), Color("ffe27a"))
	for uid in _breach:
		var b: Building = Game.build.buildings.get(uid) if Game.build else null
		if b: Glyphs.draw(ci, "warn", _to_dial(b.global_position, true), 26 + sin(clock * 10) * 4, UI.GOLD, 3)
	if Game.horde:
		for b in Game.horde.bigs:
			if is_instance_valid(b) and not b.dead: Glyphs.draw(ci, "horns", _to_dial(b.global_position, true), 30 + sin(clock * 6) * 3, UI.RED, 3.5)
	for id in Game.players:
		var o: Node3D = Game.players[id]
		if o == p or not is_instance_valid(o): continue
		var q := _to_dial(o.global_position, true)
		UI.circle(ci, q, 8, UI.INK); UI.circle(ci, q, 5.5, o.get("color") if o.get("color") != null else UI.CREAM)
	Glyphs.draw(ci, "arrow", _mid(), 24, UI.CREAM, 3.5)
