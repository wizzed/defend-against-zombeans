class_name Radar extends HudPart
## Round tin radar. The dial (rings, border, horde dots, sweep) is one shader on data refreshed at
## 10 Hz; markers are drawn on top. Turns with the player.
const SHADER := "shader_type canvas_item;
uniform sampler2D horde : filter_nearest;
uniform vec4 yard;  // west, north, east, south
uniform vec4 bub[64]; uniform int bubs = 0; uniform bool ring_map = false;  // The round valley.

uniform vec2 me; uniform float yaw; uniform float range_m = 88.0; uniform float t; uniform float danger; uniform float pulse; uniform float edge = 0.0;  // 1 just after the player crossed the border.
uniform vec3 grass : source_color; uniform vec3 deep : source_color; uniform vec3 gold : source_color; uniform vec3 zed : source_color; uniform vec3 hot : source_color;
float h21(vec2 p) { p = fract(p * vec2(234.34, 435.345)); p += dot(p, p + 34.23); return fract(p.x * p.y); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q);
	float c = cos(yaw), s = sin(yaw);
	vec2 w = me + vec2(c * q.x + s * q.y, -s * q.x + c * q.y) * range_m;
	float px = range_m * fwidth(q.x) ;
	vec3 col = deep;
	if (ring_map) {
		float d0 = length(w); float b = 1e5;
		for (int i = 0; i < bubs; i++) b = min(b, length(w - bub[i].xy) - bub[i].z);
		col = mix(col, grass, smoothstep(px, -px, b));
		float rings[5] = {28.0, 60.0, 105.0, 160.0, 230.0};
		for (int i = 0; i < 5; i++) { float k = abs(d0 - rings[i]); col = mix(col, col + 0.13, smoothstep(px * 1.6, px * 0.6, k)); }
		if (d0 > 235.0) col = deep * 0.45;
		if (bubs > 0) col = mix(col, gold, smoothstep(px * (2.8 + edge * 5.0), px * (1.4 + edge * 3.0), abs(b)));
	} else {
		float b = max(max(yard.x - w.x, w.x - yard.z), max(yard.y - w.y, w.y - yard.w));
		col = mix(col, grass, smoothstep(px, -px, b));
		col = mix(col, col + 0.10, smoothstep(px * 1.6, px * 0.6, min(abs(w.y + 58.0), min(abs(w.y + 88.0), abs(w.y + 118.0)))));
		// The Evil Towers' ground, and the cliffs.
		col = mix(col, vec3(0.36, 0.08, 0.20), smoothstep(-px, px, -152.0 - w.y) * 0.8);
		col = mix(col, vec3(0.95, 0.2, 0.35), smoothstep(px * 2.4, px * 1.0, abs(w.y + 152.0)));
		if (max(abs(w.x) - 50.0, max(-200.0 - w.y, w.y - 42.0)) > 0.0) col = deep * 0.4;
		else col = mix(col, gold, smoothstep(px * (2.8 + edge * 5.0), px * (1.4 + edge * 3.0), abs(b)));
	}
	// Horde: a jittered dot per 4 m patch, more of them where the 8 m cell is fuller.
	vec2 g = w / 4.0; vec2 cell = floor(g); vec2 hc = floor((w + 256.0) / 8.0);
	if (hc.x >= 0.0 && hc.y >= 0.0 && hc.x < 64.0 && hc.y < 64.0) {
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
var range_m := 88.0
var _breach := {}
var _edge := 0.0
## In or out: the line on the dial swells for a moment, so the word and the line are learnt together.
func flash_edge() -> void: _edge = 1.0

func _ready() -> void:
	_mat = ShaderMaterial.new(); var s := Shader.new(); s.code = SHADER; _mat.shader = s
	_dial = ColorRect.new(); _dial.material = _mat; _dial.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_dial)
	_dial.position = _mid() - Vector2(R, R); _dial.size = Vector2(R, R) * 2.0
	_tex = ImageTexture.create_from_image(Image.create_empty(64, 64, false, Image.FORMAT_RGBA8))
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
	_mt -= dt
	if _mt <= 0.0: _mt = maxf(0.033, lazy); _marks.queue_redraw()
	if _t > 0.0: return
	_t = 0.1
	if Game.horde and Game.horde._count.size() == 4096:
		# The count array is little-endian int32, so its bytes are an RGBA8 image with the count in red.
		_tex.update(Image.create_from_data(64, 64, false, Image.FORMAT_RGBA8, Game.horde._count.to_byte_array()))
	_mat.set_shader_parameter("ring_map", not Terrain.canyon())
	if Game.build and not Terrain.canyon():
		var b := PackedVector4Array()
		for d in Game.build.bubbles():
			if b.size() < 64: b.append(Vector4(d.center.x, d.center.y, d.radius, 0))
		var n := b.size(); b.resize(64)
		_mat.set_shader_parameter("bub", b); _mat.set_shader_parameter("bubs", n)
	elif Game.build:
		var y := Game.build.yard(); _mat.set_shader_parameter("yard", Vector4(y.position.x, y.position.y, y.end.x, y.end.y))
	sig([Game.horde.alive_count if Game.horde else 0])

func _draw() -> void:
	var ci := get_canvas_item(); var c := _mid()
	UI.circle(ci, c + Vector2(0, 11), R + 21, Color(0.06, 0.03, 0.05, 0.35))
	UI.circle(ci, c + Vector2(0, 6), R + 19, UI.INK); UI.circle(ci, c, R + 19, UI.INK)
	UI.circle(ci, c + Vector2(0, 5), R + 14, UI.BRASS_2); UI.circle(ci, c, R + 14, UI.BRASS)
	UI.band(ci, c, R + 10.5, 3.0, -2.5, -1.1, UI.BRASS_3); UI.band(ci, c, R + 10.5, 3.0, -0.98, -0.88, UI.BRASS_3)
	UI.circle(ci, c, R + 5, UI.INK)
	for i in 4: UI.screw(ci, c + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * (R + 9.5), 5.0, i * 1.1)
	var n: int = Game.horde.alive_count if Game.horde else 0
	var t := UI.commas(n); var w := UI.width(t, 24, UI.black) + 58
	var r := Rect2(c.x - R - 30, c.y + R - 24, w, 42)
	UI.plate(ci, r, UI.PLUM, {"r": 18, "lip": 5.0, "ink": 4.0, "shine": false, "wonk": 1.5, "shadow": false})
	Glyphs.draw(ci, "zed", r.position + Vector2(24, 18), 32, UI.tier_color(0), 3)
	UI.text(ci, r.position + Vector2(44, 19), t, 24, UI.CREAM, 0, UI.black)

func _to_dial(w: Vector3, clamp_edge := false) -> Vector2:
	var p := Game.player; var d := Vector2(w.x - p.global_position.x, w.z - p.global_position.z).rotated(p.rotation.y) / range_m
	if d.length() > 0.93: return _mid() + d.normalized() * 0.93 * R if clamp_edge else Vector2.INF
	return _mid() + d * R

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
	if Game.objectives:
		for o: Dictionary in Game.objectives.items.values():
			if o.zone > Game.objectives.taken: continue
			var look: Dictionary = Objectives.LOOKS[o.kind]; var q := _to_dial(o.pos, o.zone < 0)
			if q != Vector2.INF: UI.circle(ci, q, 13.0 + 1.5 * sin(clock * 4.0), Color(look.color, 0.3)); Glyphs.draw(ci, look.glyph, q, 22, look.color, 3)
	# Which way is north. The enemy's gates in the canyon, a name for a side in the valley.
	for k in 4:
		var d := Vector2(sin(k * PI * 0.5), -cos(k * PI * 0.5)).rotated(p.rotation.y)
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
