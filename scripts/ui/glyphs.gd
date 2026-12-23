class_name Glyphs
## Small symbols: resources, categories, badges. Most are pictures of little toys (assets/ui/glyphs, made by tools/blender/ui_icons.py).
## The code shapes below are what those were made from, and what is drawn very small or without a picture. Units are -1..1, y down.
## Roles: a = tint, b = darker tint, c = light, k = ink, w = cream.
static var _cache := {}
static var _outline := {}

## Under this many units a picture is mush and a flat shape reads better. The four currencies always look the same.
const SMALL := 25.0
const PLAIN := {"bean": Color("f3cf9e"), "bean_down": Color("f3cf9e"), "star": UI.GOLD}
static var _pics := {}
## [picture, top layer]: with a top layer the first one is white and takes the color it is drawn in (players, tiers, flags, stars).
static func _pic(name: String) -> Array:
	if not _pics.has(name):
		var n: String = {"cat1": "house", "cat2": "horn"}.get(name, name); var p := "res://assets/ui/glyphs/%s.png" % n; var t := "res://assets/ui/glyphs/%s_t.png" % n
		_pics[name] = [] if not ResourceLoader.exists(p) else [UI.mip(load(t)), UI.mip(load(p))] if ResourceLoader.exists(t) else [UI.mip(load(p)), null]
	return _pics[name]
## Pictures keep their own colors. A dull color still means what it always did: not now, or not yet.
static func _shade(name: String, col: Color) -> Color:
	if name in UI.RES_COLOR or col.s > 0.35 or col.v > 0.8: return Color(1, 1, 1, col.a)
	return Color(0.78, 0.74, 0.78, col.a) if col.v > 0.7 else Color(0.40, 0.35, 0.42, col.a)

## Whether it is drawn as a picture at this size, in its own colors.
static func pictured(name: String, size: float) -> bool: return (size >= SMALL or name in UI.RES_COLOR) and not _pic(name).is_empty()

static func draw(ci: RID, name: String, at: Vector2, size: float, col := UI.CREAM, ink := 3.0, rot := 0.0) -> void:
	if size < 0.5 or not at.is_finite(): return
	var pic := _pic(name) if size >= SMALL or name in UI.RES_COLOR else []
	if not pic.is_empty():
		# The picture has air around it for the ink line: 2.5 units wide where the shapes are 2.
		var box := Rect2(-Vector2.ONE * size * 0.655, Vector2.ONE * size * 1.31)
		RenderingServer.canvas_item_add_set_transform(ci, UI.base * Transform2D(rot, at))
		if pic[1]:
			# Cream was the plain look of a flat shape. As a toy a cream bean is a ghost.
			if col.is_equal_approx(Color(UI.CREAM, col.a)) and PLAIN.has(name): col = Color(PLAIN[name], col.a)
			pic[0].draw_rect(ci, box, false, Color(col.r * 1.18, col.g * 1.18, col.b * 1.18, col.a)); pic[1].draw_rect(ci, box, false, Color(1, 1, 1, col.a))
		else: pic[0].draw_rect(ci, box, false, _shade(name, col))
		RenderingServer.canvas_item_add_set_transform(ci, UI.base); return
	if not _cache.has(name): _cache[name] = _build(name).map(func(p: Array) -> Array: return UI._tri(p[0]) + [p[1]])
	var s := size * 0.5
	RenderingServer.canvas_item_add_set_transform(ci, UI.base * Transform2D(rot, Vector2(s, s), 0.0, at))
	if ink > 0.0:
		var q := clampi(roundi(ink / s * 25.0), 1, 60); var key := name + String.chr(q + 40)
		if not _outline.has(key):
			# One triangle list for the whole ink line around the symbol.
			var pts := PackedVector2Array(); var idx := PackedInt32Array()
			for p in _cache[name]:
				if p[2] == "k": continue
				for o in Geometry2D.offset_polygon(p[0], q / 25.0, Geometry2D.JOIN_ROUND):
					if Geometry2D.is_polygon_clockwise(o): continue
					var n := pts.size(); pts.append_array(o)
					for i in Geometry2D.triangulate_polygon(o): idx.append(i + n)
			_outline[key] = [pts, idx]
		UI.tri(ci, _outline[key], Color(UI.INK, col.a))
	for p in _cache[name]:
		var c := col
		match p[2]:
			"b": c = UI.dark(col)
			"c": c = col.lightened(0.45)
			"k": c = UI.INK
			"w": c = UI.CREAM
		c.a = col.a
		UI.tri(ci, p, c)
	RenderingServer.canvas_item_add_set_transform(ci, UI.base)

static func _pts(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, a.size(), 2): p.append(Vector2(a[i], a[i + 1]))
	return p
static func _soft(p: PackedVector2Array, r: float) -> PackedVector2Array:
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	var a := Geometry2D.offset_polygon(p, -r, Geometry2D.JOIN_MITER)
	if a.is_empty(): return p
	var b := Geometry2D.offset_polygon(a[0], r, Geometry2D.JOIN_ROUND)
	return b[0] if b.size() else p
static func P(a: Array, role := "a", r := 0.09) -> Array: return [_soft(_pts(a), r), role]
static func C(x: float, y: float, r: float, role := "a", ry := -1.0) -> Array:
	var p := PackedVector2Array()
	for i in 28: p.append(Vector2(x + cos(TAU * i / 28.0) * r, y + sin(TAU * i / 28.0) * (r if ry < 0 else ry)))
	return [p, role]
static func R(x: float, y: float, w: float, h: float, role := "a", r := 0.1) -> Array: return [UI.tin(Rect2(x, y, w, h), r), role]
static func S(a: Array, w: float, role := "a") -> Array:
	var o := Geometry2D.offset_polyline(_pts(a), w * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	return [o[0], role]
static func A(cx: float, cy: float, r: float, a0: float, a1: float, w: float, role := "a") -> Array:
	var o := Geometry2D.offset_polyline(UI.arc_pts(Vector2(cx, cy), r, deg_to_rad(a0), deg_to_rad(a1)), w * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	return [o[0], role]
static func star(n: int, r0: float, r1: float, role := "a", soft := 0.06, turn := -90.0) -> Array:
	var p := PackedVector2Array()
	for i in n * 2: p.append(Vector2.from_angle(deg_to_rad(turn) + PI * i / n) * (r0 if i % 2 == 0 else r1))
	return [_soft(p, soft), role]
static func gear(n: int, r0: float, r1: float, role := "a") -> Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n; var h := TAU / n
		for q in [[-0.27, r1], [-0.17, r0], [0.17, r0], [0.27, r1]]: p.append(Vector2.from_angle(a + q[0] * h) * q[1])
	return [_soft(p, 0.05), role]
static func heart(s: float, role := "a", dy := 0.0) -> Array:
	var p := PackedVector2Array()
	for i in 36:
		var t := TAU * i / 36.0
		p.append(Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) / 17.0 * s + Vector2(0, dy))
	return [p, role]
static func bean(role := "a") -> Array:
	return [_soft(_pts([-0.5, -0.45, -0.3, -0.85, 0, -0.96, 0.3, -0.85, 0.5, -0.45, 0.62, 0.1, 0.62, 0.55, 0.42, 0.86, 0, 0.94, -0.42, 0.86, -0.62, 0.55, -0.62, 0.1]), 0.16), role]

static func _build(n: String) -> Array:
	match n:
		"usd": return [C(0, 0, 0.94, "b"), C(0, -0.07, 0.86), C(0, -0.07, 0.62, "b"), C(0, -0.03, 0.58), P([-0.1, -0.42, 0.1, -0.42, 0.1, 0.36, -0.1, 0.36], "c", 0.08)]
		"scr": return [gear(6, 0.98, 0.7, "b"), gear(6, 0.9, 0.62), C(0, 0, 0.36, "k"), P([-0.5, -0.5, -0.2, -0.62, -0.28, -0.44, -0.46, -0.34], "c", 0.05)]
		"cor": return [P([0, -0.98, 0.84, -0.48, 0.84, 0.48, 0, 0.98, -0.84, 0.48, -0.84, -0.48], "b", 0.12), P([0, -0.86, 0.68, -0.44, 0.68, 0.32, 0, 0.74, -0.68, 0.32, -0.68, -0.44], "a", 0.12), C(0, -0.04, 0.36, "c"), C(-0.08, -0.12, 0.14, "w")]
		"hrt": return [heart(1.02, "b", 0.08), heart(0.88, "a", 0.0), P([-0.62, -0.42, -0.3, -0.66, -0.2, -0.5, -0.5, -0.22], "c", 0.07), S([0.02, -0.4, 0.18, -0.12, -0.08, 0.08, 0.1, 0.36], 0.13, "k")]
		"heart": return [heart(1.0, "b", 0.08), heart(0.88, "a", 0.0), P([-0.62, -0.42, -0.3, -0.66, -0.2, -0.5, -0.5, -0.22], "c", 0.07)]
		"shield": return [P([-0.78, -0.7, 0, -0.95, 0.78, -0.7, 0.72, 0.2, 0, 0.96, -0.72, 0.2], "b", 0.14), P([-0.6, -0.55, 0, -0.75, 0.6, -0.55, 0.55, 0.12, 0, 0.7, -0.55, 0.12], "a", 0.12), P([-0.42, -0.42, 0, -0.56, 0, 0.42, -0.4, 0.05], "c", 0.08)]
		"bolt": return [P([0.2, -0.98, -0.62, 0.14, -0.08, 0.14, -0.24, 0.98, 0.62, -0.22, 0.08, -0.22], "a", 0.08)]
		"house": return [R(-0.62, -0.1, 1.24, 0.98, "w", 0.1), P([0, -0.95, 0.98, -0.02, 0.8, 0.12, -0.8, 0.12, -0.98, -0.02], "a", 0.1), P([-0.2, 0.32, 0, 0.2, 0.2, 0.32, 0.2, 0.88, -0.2, 0.88], "b", 0.05)]
		"horn": return [P([-0.9, -0.24, -0.3, -0.3, 0.62, -0.86, 0.62, 0.62, -0.3, 0.12, -0.9, 0.08], "a", 0.09), P([-0.9, -0.06, -0.3, -0.02, 0.62, 0.3, 0.62, 0.62, -0.3, 0.12, -0.9, 0.08], "b", 0.03), C(0.66, -0.12, 0.2, "c", 0.78), R(-0.62, 0.1, 0.26, 0.72, "b", 0.08)]
		"horn_off": return [P([-0.9, -0.24, -0.3, -0.3, 0.62, -0.86, 0.62, 0.62, -0.3, 0.12, -0.9, 0.08], "a", 0.09), C(0.66, -0.12, 0.2, "c", 0.78), S([-0.75, 0.75, 0.75, -0.8], 0.2, "w")]
		"zed": return [bean(), C(-0.2, -0.36, 0.17, "w"), C(0.26, -0.36, 0.15, "w"), C(-0.18, -0.33, 0.08, "k"), C(0.26, -0.33, 0.08, "k"), P([-0.2, 0.0, 0.24, -0.04, 0.2, 0.26, -0.14, 0.26], "k", 0.06), R(-0.1, -0.04, 0.1, 0.12, "w", 0.02), R(0.06, 0.14, 0.1, 0.12, "w", 0.02)]
		"bean": return [bean(), C(-0.2, -0.36, 0.12, "k"), C(0.24, -0.4, 0.12, "k"), A(0.03, -0.18, 0.17, 15, 165, 0.09, "k")]
		"bean_down": return [bean(), S([-0.32, -0.48, -0.12, -0.28], 0.09, "k"), S([-0.12, -0.48, -0.32, -0.28], 0.09, "k"), S([0.12, -0.48, 0.32, -0.28], 0.09, "k"), S([0.32, -0.48, 0.12, -0.28], 0.09, "k"), A(0, 0.16, 0.16, 200, 340, 0.09, "k")]
		"skull": return [C(0, -0.2, 0.78), R(-0.42, 0.2, 0.84, 0.62, "a", 0.16), C(-0.32, -0.16, 0.23, "k"), C(0.32, -0.16, 0.23, "k"), P([0, 0.08, 0.12, 0.28, -0.12, 0.28], "k", 0.02), R(-0.18, 0.52, 0.08, 0.3, "k", 0.03), R(0.1, 0.52, 0.08, 0.3, "k", 0.03)]
		"horns": return [C(0, 0.2, 0.62), P([-0.55, 0.0, -0.95, -0.4, -0.86, -0.92, -0.6, -0.5, -0.22, -0.3], "w", 0.05), P([0.55, 0.0, 0.95, -0.4, 0.86, -0.92, 0.6, -0.5, 0.22, -0.3], "w", 0.05), S([-0.38, 0.08, -0.12, 0.2], 0.12, "k"), S([0.38, 0.08, 0.12, 0.2], 0.12, "k")]
		"lock": return [A(0, -0.3, 0.42, 180, 360, 0.24, "b"), R(-0.54, -0.32, 0.24, 0.4, "b", 0.02), R(0.3, -0.32, 0.24, 0.4, "b", 0.02), R(-0.72, -0.1, 1.44, 1.0, "a", 0.2), C(0, 0.28, 0.17, "k"), R(-0.07, 0.3, 0.14, 0.36, "k", 0.05)]
		"clock": return [C(0, 0, 0.94, "b"), C(0, -0.04, 0.76, "w"), S([0, -0.52, 0, 0, 0.34, 0.2], 0.15, "k")]
		"flag": return [R(-0.62, -0.95, 0.2, 1.9, "w", 0.09), P([-0.42, -0.86, 0.85, -0.58, 0.5, -0.2, 0.85, 0.18, -0.42, 0.14], "a", 0.06), P([-0.42, -0.1, 0.62, -0.02, 0.85, 0.18, -0.42, 0.14], "b", 0.03)]
		"star": return [star(5, 1.0, 0.5, "a", 0.1)]
		"crown": return [P([-0.9, -0.5, -0.42, -0.05, 0, -0.8, 0.42, -0.05, 0.9, -0.5, 0.72, 0.66, -0.72, 0.66], "a", 0.08), R(-0.72, 0.42, 1.44, 0.3, "b", 0.08), C(0, 0.1, 0.13, "w")]
		"check": return [S([-0.62, 0.05, -0.2, 0.5, 0.66, -0.5], 0.36)]
		"cross": return [S([-0.55, -0.55, 0.55, 0.55], 0.36), S([-0.55, 0.55, 0.55, -0.55], 0.36)]
		"plus": return [S([-0.62, 0, 0.62, 0], 0.4), S([0, -0.62, 0, 0.62], 0.4)]
		"left": return [P([0.5, -0.8, 0.5, 0.8, -0.72, 0], "a", 0.14)]
		"right": return [P([-0.5, -0.8, -0.5, 0.8, 0.72, 0], "a", 0.14)]
		"up": return [P([-0.8, 0.5, 0.8, 0.5, 0, -0.72], "a", 0.14)]
		"arrow": return [P([0, -0.95, 0.78, 0.72, 0, 0.36, -0.78, 0.72], "a", 0.1)]
		"warn": return [P([0, -0.92, 0.98, 0.8, -0.98, 0.8], "a", 0.16), S([0, -0.3, 0, 0.16], 0.22, "k"), C(0, 0.5, 0.14, "k")]
		"steam": return [C(0, 0, 0.9, "b"), C(0.25, -0.25, 0.4, "w"), C(0.25, -0.25, 0.22, "b"), S([-0.7, 0.3, -0.2, 0.5, 0.1, 0.0], 0.2, "w")]
		# Tiers: circle, triangle, hexagon-drop, square plate, spiked star.
		"tier1": return [C(0, 0, 0.88, "b"), C(0, -0.08, 0.78), P([-0.09, -0.42, 0.09, -0.42, 0.09, 0.28, -0.09, 0.28], "k", 0.05)]
		"tier2": return [P([0, -1.0, 1.0, 0.82, -1.0, 0.82], "b", 0.14), P([0, -0.86, 0.84, 0.66, -0.84, 0.66], "a", 0.13), S([-0.17, -0.12, -0.17, 0.42], 0.17, "k"), S([0.17, -0.12, 0.17, 0.42], 0.17, "k")]
		"tier3": return [P([0.5, -0.88, 1.0, 0, 0.5, 0.88, -0.5, 0.88, -1.0, 0, -0.5, -0.88], "b", 0.1), P([0.43, -0.8, 0.86, -0.06, 0.43, 0.68, -0.43, 0.68, -0.86, -0.06, -0.43, -0.8], "a", 0.1), S([-0.34, -0.34, -0.34, 0.24], 0.16, "k"), S([0, -0.34, 0, 0.24], 0.16, "k"), S([0.34, -0.34, 0.34, 0.24], 0.16, "k")]
		"tier4": return [R(-0.86, -0.86, 1.72, 1.72, "b", 0.14), R(-0.76, -0.84, 1.52, 1.52, "a", 0.12), S([-0.42, -0.4, -0.42, 0.22], 0.16, "k"), S([-0.08, -0.4, 0.2, 0.22, 0.48, -0.4], 0.16, "k")]
		"tier5": return [star(8, 1.06, 0.74, "b", 0.05, -90), star(8, 0.96, 0.68, "a", 0.05, -90), S([-0.3, -0.32, 0, 0.32, 0.3, -0.32], 0.18, "k")]
		# Building categories 1..8.
		"cat1": return _build("house")
		"cat2": return _build("horn")
		"cat3": return [R(-0.12, -0.6, 0.24, 1.5, "w", 0.06), P([-0.55, 0.9, 0.55, 0.9, 0.3, 0.55, -0.3, 0.55], "b", 0.06), A(0, -0.5, 0.36, 200, 340, 0.16), A(0, -0.5, 0.7, 205, 335, 0.16), C(0, -0.5, 0.2)]
		"cat4": return [R(-0.95, -0.62, 1.9, 1.3, "b", 0.08), R(-0.88, -0.56, 0.82, 0.36, "a", 0.06), R(0.02, -0.56, 0.86, 0.36, "a", 0.06), R(-0.88, -0.12, 0.42, 0.36, "a", 0.06), R(-0.38, -0.12, 0.8, 0.36, "a", 0.06), R(0.5, -0.12, 0.38, 0.36, "a", 0.06), R(-0.88, 0.3, 0.82, 0.32, "a", 0.06), R(0.02, 0.3, 0.86, 0.32, "a", 0.06)]
		"cat5": return [P([-0.5, 0.92, -0.32, -0.05, 0.32, -0.05, 0.5, 0.92], "b", 0.06), R(-0.6, -0.5, 1.0, 0.56, "a", 0.16), R(0.2, -0.42, 0.78, 0.24, "w", 0.08), C(-0.18, -0.22, 0.15, "k")]
		"cat6": return [P([-0.8, 0.3, -0.76, -0.3, -0.4, -0.78, 0.1, -0.86, 0.6, -0.6, 0.78, -0.1, 0.8, 0.3], "a", 0.12), P([-0.98, 0.18, 0.98, 0.18, 0.9, 0.5, -0.9, 0.5], "b", 0.1), star(5, 0.32, 0.15, "w", 0.02)]
		"cat7": return [S([-0.62, -0.52, 0.62, 0.32], 0.14, "b"), S([0.62, -0.52, -0.62, 0.32], 0.14, "b"), C(-0.66, -0.56, 0.34, "w", 0.13), C(0.66, -0.56, 0.34, "w", 0.13), C(-0.66, 0.36, 0.34, "w", 0.13), C(0.66, 0.36, 0.34, "w", 0.13), C(0, -0.1, 0.4), C(0, -0.1, 0.17, "k")]
		"cat8": return [star(5, 1.0, 0.52, "b", 0.1), star(5, 0.82, 0.42, "a", 0.08), C(0, 0.02, 0.2, "w")]
		# Weapon categories: fat side-on toys.
		"sidearm": return [R(-0.7, -0.5, 1.5, 0.42, "a", 0.1), P([-0.62, -0.2, -0.1, -0.2, -0.26, 0.72, -0.74, 0.66], "b", 0.09), A(0.02, -0.02, 0.2, 0, 150, 0.1, "b"), R(0.62, -0.62, 0.12, 0.16, "b", 0.03)]
		"shotgun": return [S([-0.35, -0.18, 0.92, -0.18], 0.24), S([-0.1, 0.06, 0.62, 0.06], 0.24, "b"), P([-0.98, -0.12, -0.3, -0.34, -0.26, 0.06, -0.86, 0.44], "b", 0.09)]
		"smg": return [R(-0.62, -0.44, 1.16, 0.46, "a", 0.1), R(0.5, -0.32, 0.44, 0.2, "b", 0.06), R(-0.06, -0.02, 0.26, 0.86, "b", 0.07), P([-0.56, -0.02, -0.22, -0.02, -0.32, 0.5, -0.64, 0.46], "b", 0.07), S([-0.6, -0.26, -0.96, -0.26, -0.96, 0.14], 0.13, "b")]
		"rifle": return [S([0.1, -0.16, 0.94, -0.16], 0.16, "b"), R(-0.42, -0.32, 0.86, 0.34, "a", 0.08), P([-0.98, -0.2, -0.4, -0.26, -0.4, 0.06, -0.98, 0.32], "b", 0.08), P([-0.02, 0, 0.24, 0, 0.3, 0.6, 0.06, 0.62], "b", 0.06), R(-0.28, -0.6, 0.5, 0.2, "a", 0.08)]
		"spray": return [R(-0.95, -0.3, 0.72, 1.0, "b", 0.22), S([-0.2, -0.2, 0.5, -0.2], 0.28), P([0.98, -0.2, 0.62, -0.62, 0.66, -0.28, 0.48, -0.2, 0.66, -0.1, 0.62, 0.22], "c", 0.05), R(-0.8, -0.14, 0.42, 0.3, "a", 0.08)]
		"heavy": return [R(-0.7, -0.56, 1.5, 0.66, "a", 0.16), C(0.72, -0.23, 0.24, "k"), P([-0.36, 0.06, 0, 0.06, -0.1, 0.66, -0.44, 0.64], "b", 0.07), R(-0.98, -0.42, 0.34, 0.4, "b", 0.08), R(-0.3, -0.76, 0.5, 0.18, "b", 0.05)]
		"energy": return [R(-0.86, -0.36, 0.86, 0.6, "a", 0.18), S([0, -0.36, 0.86, -0.36], 0.14, "b"), S([0, 0.22, 0.86, 0.22], 0.14, "b"), S([0.1, -0.06, 0.32, -0.2, 0.52, 0.08, 0.84, -0.08], 0.12, "c"), P([-0.62, 0.2, -0.28, 0.2, -0.38, 0.74, -0.7, 0.7], "b", 0.07)]
		"wrench": return [S([-0.62, 0.66, 0.22, -0.2], 0.34, "b"), A(0.42, -0.42, 0.36, -10, 280, 0.28)]
		"frag": return [C(0, 0.18, 0.66), C(-0.2, -0.02, 0.16, "c"), R(-0.2, -0.66, 0.4, 0.3, "b", 0.06), A(0.34, -0.62, 0.22, 0, 359, 0.1, "w"), S([-0.5, 0.2, 0.5, 0.2], 0.08, "b"), S([0, -0.3, 0, 0.72], 0.08, "b")]
		"decoy": return [R(-0.92, -0.44, 1.84, 1.1, "a", 0.18), C(-0.42, 0.12, 0.34, "k"), C(0.42, 0.12, 0.34, "k"), C(-0.42, 0.12, 0.15, "w"), C(0.42, 0.12, 0.15, "w"), S([-0.5, -0.5, -0.5, -0.78, 0.5, -0.78, 0.5, -0.5], 0.13, "b")]
		"flare": return [S([-0.5, 0.75, 0.12, 0.0], 0.36), S([0.12, 0, 0.24, -0.14], 0.38, "b"), star(6, 0.46, 0.2, "c", 0.03) if false else [_shift(star(7, 0.5, 0.24, "c", 0.03)[0], Vector2(0.44, -0.44)), "c"]]
		"cryomine": return [C(0, 0.34, 0.94, "b", 0.42), C(0, 0.2, 0.8, "a", 0.36), S([0, -0.86, 0, -0.1], 0.12, "w"), S([-0.33, -0.67, 0.33, -0.29], 0.12, "w"), S([0.33, -0.67, -0.33, -0.29], 0.12, "w")]
		"orbital": return [P([-0.2, -0.95, 0.2, -0.95, 0.44, 0.6, -0.44, 0.6], "c", 0.05), C(0, 0.62, 0.9, "b", 0.28), C(0, 0.6, 0.6, "a", 0.18), C(0, 0.58, 0.28, "w", 0.08)]
		"vest": return [P([-0.72, -0.7, -0.34, -0.86, -0.24, -0.5, 0.24, -0.5, 0.34, -0.86, 0.72, -0.7, 0.78, 0.8, -0.78, 0.8], "a", 0.12), R(-0.56, 0.06, 0.42, 0.42, "b", 0.08), R(0.14, 0.06, 0.42, 0.42, "b", 0.08), R(-0.05, -0.45, 0.1, 1.2, "b", 0.02)]
		"boots": return [P([-0.42, -0.86, 0.24, -0.86, 0.24, 0.1, 0.86, 0.3, 0.9, 0.66, -0.46, 0.66], "a", 0.12), R(-0.52, 0.56, 1.46, 0.28, "b", 0.1), R(-0.42, -0.72, 0.66, 0.2, "w", 0.06)]
		"magnet": return [A(0, -0.06, 0.56, 180, 360, 0.42), R(-0.77, -0.08, 0.42, 0.6, "a", 0.02), R(0.35, -0.08, 0.42, 0.6, "a", 0.02), R(-0.77, 0.44, 0.42, 0.38, "w", 0.06), R(0.35, 0.44, 0.42, 0.38, "w", 0.06)]
		"gloves": return [C(-0.02, 0.0, 0.68), C(0.6, -0.3, 0.27), R(-0.52, 0.5, 1.0, 0.42, "b", 0.12), A(-0.05, 0.0, 0.34, 190, 260, 0.12, "c")]
		"gear": return [gear(8, 1.0, 0.72, "b"), gear(8, 0.9, 0.64), C(0, 0, 0.3, "k")]
		"hammer": return [S([-0.55, 0.78, 0.16, -0.2], 0.24, "b"), P([-0.42, -0.62, 0.1, -0.96, 0.78, -0.16, 0.42, 0.18, 0.2, -0.12, 0.0, -0.16], "a", 0.1)]
		"bag": return [P([-0.3, -0.6, 0.3, -0.6, 0.76, 0.2, 0.62, 0.84, -0.62, 0.84, -0.76, 0.2], "a", 0.18), P([-0.36, -0.92, 0.36, -0.92, 0.22, -0.58, -0.22, -0.58], "b", 0.07), C(0, 0.2, 0.28, "c")]
		"play": return [P([-0.5, -0.8, -0.5, 0.8, 0.8, 0], "a", 0.16)]
		# Controller parts, lettered by PadGlyph.
		"pad_trigger": return [P([-0.94, 0.74, -0.94, -0.1, -0.56, -0.82, 0.56, -0.82, 0.94, -0.1, 0.94, 0.74], "b", 0.2), P([-0.9, 0.56, -0.9, -0.12, -0.54, -0.8, 0.54, -0.8, 0.9, -0.12, 0.9, 0.56], "a", 0.2)]
		"pad_stick": return [C(0, 0.04, 0.94, "k"), C(0, 0, 0.88, "b"), C(0, -0.05, 0.66, "a")]
		"pad_click": return [C(0, 0.14, 0.82, "b"), C(0, 0.06, 0.78, "a"), P([-0.34, -0.98, 0.34, -0.98, 0, -0.6], "w", 0.05)]
		"pad_cross": return [P([-0.34, -0.94, 0.34, -0.94, 0.34, -0.34, 0.94, -0.34, 0.94, 0.34, 0.34, 0.34, 0.34, 0.94, -0.34, 0.94, -0.34, 0.34, -0.94, 0.34, -0.94, -0.34, -0.34, -0.34], "a", 0.1), C(0, 0, 0.2, "b")]
		"pad_arm": return [P([-0.3, -0.9, 0.3, -0.9, 0.3, -0.3, 0, 0, -0.3, -0.3], "a", 0.08)]
		"pad_start": return [C(0, 0.06, 0.9, "b"), C(0, 0, 0.86, "a"), S([-0.38, -0.3, 0.38, -0.3], 0.14, "w"), S([-0.38, 0, 0.38, 0], 0.14, "w"), S([-0.38, 0.3, 0.38, 0.3], 0.14, "w")]
		"pad_back": return [C(0, 0.06, 0.9, "b"), C(0, 0, 0.86, "a"), R(-0.5, -0.4, 0.62, 0.5, "w", 0.06), R(-0.4, -0.3, 0.42, 0.3, "b", 0.03), R(-0.12, -0.1, 0.62, 0.5, "w", 0.06), R(-0.02, 0.0, 0.42, 0.3, "b", 0.03)]
		"portal": return [C(0, 0, 0.92, "b", 0.92), C(0, 0, 0.68, "a"), A(0, 0, 0.38, 20, 300, 0.16, "w")]
		# Boons, see data/boons.json.
		"nails": return [P([-0.98, -0.5, -0.8, -0.72, -0.72, -0.5, 0.5, -0.5, 0.96, -0.36, 0.5, -0.22, -0.72, -0.22, -0.8, 0.0, -0.98, -0.22], "a", 0.04), P([-0.98, 0.3, -0.8, 0.08, -0.72, 0.3, 0.5, 0.3, 0.96, 0.44, 0.5, 0.58, -0.72, 0.58, -0.8, 0.8, -0.98, 0.58], "b", 0.04)]
		"target": return [C(0, 0, 0.94, "b"), C(0, 0, 0.7, "w"), C(0, 0, 0.46, "a"), C(0, 0, 0.2, "w")]
		"bounce": return [S([-0.88, -0.6, -0.1, 0.5, 0.62, -0.36], 0.2, "a"), P([0.92, -0.86, 0.86, -0.12, 0.3, -0.52], "a", 0.06), R(-0.7, 0.66, 1.3, 0.24, "b", 0.08)]
		"flame": return [P([0.06, -0.98, 0.5, -0.4, 0.74, 0.2, 0.56, 0.72, 0, 0.96, -0.56, 0.72, -0.74, 0.2, -0.5, -0.22, -0.24, -0.02], "a", 0.12), P([0.04, -0.16, 0.36, 0.34, 0.24, 0.72, 0, 0.82, -0.26, 0.7, -0.34, 0.34], "c", 0.1)]
		"flake": return [S([0, -0.92, 0, 0.92], 0.2), S([-0.8, -0.46, 0.8, 0.46], 0.2), S([-0.8, 0.46, 0.8, -0.46], 0.2), S([-0.28, -0.84, 0, -0.56, 0.28, -0.84], 0.14, "c"), S([-0.28, 0.84, 0, 0.56, 0.28, 0.84], 0.14, "c"), C(0, 0, 0.24, "c")]
		"pop": return [star(9, 1.02, 0.6, "b", 0.04), star(9, 0.84, 0.48, "a", 0.04, -70), star(6, 0.46, 0.24, "w", 0.03)]
		"shell": return [P([-0.42, 0.3, -0.42, -0.36, 0, -0.98, 0.42, -0.36, 0.42, 0.3], "a", 0.1), R(-0.42, 0.18, 0.84, 0.26, "w", 0.04), P([-0.42, 0.44, 0.42, 0.44, 0.7, 0.92, -0.7, 0.92], "b", 0.06)]
		"spikes": return [P([-0.94, 0.5, -0.62, -0.8, -0.3, 0.5], "a", 0.05), P([-0.32, 0.5, 0, -0.96, 0.32, 0.5], "a", 0.05), P([0.3, 0.5, 0.62, -0.8, 0.94, 0.5], "a", 0.05), R(-0.98, 0.42, 1.96, 0.36, "b", 0.1)]
		"thorns": return [C(0, -0.4, 0.5), C(0, -0.42, 0.3, "b"), C(0.04, -0.44, 0.13, "c"), S([0, 0.05, 0, 0.92], 0.18, "w"), P([0.06, 0.24, 0.52, 0.12, 0.06, 0.48], "w", 0.03), P([-0.06, 0.46, -0.52, 0.34, -0.06, 0.7], "w", 0.03)]
		"seed": return [P([-0.5, -0.1, 0.1, -0.44, 0.66, -0.1, 0.72, 0.46, 0.3, 0.9, -0.34, 0.84, -0.72, 0.36], "a", 0.24), S([-0.34, 0.3, -0.1, 0.02], 0.13, "c"), S([0.1, -0.4, 0.06, -0.74], 0.13, "b"), P([0.02, -0.66, 0.3, -0.98, 0.84, -0.94, 0.5, -0.56], "b", 0.1), P([0.06, -0.66, -0.24, -0.96, -0.72, -0.86, -0.4, -0.54], "b", 0.1)]
		"leaf": return [P([0.86, -0.86, 0.8, 0.0, 0.3, 0.56, -0.36, 0.56, -0.6, 0.0, -0.3, -0.5, 0.2, -0.76], "a", 0.16), S([-0.84, 0.88, 0.42, -0.42], 0.15, "b"), S([-0.1, 0.12, -0.12, -0.28], 0.11, "b"), S([0.06, -0.04, 0.44, -0.02], 0.11, "b")]
		"blob": return [P([-0.7, -0.1, -0.44, -0.72, 0.1, -0.9, 0.6, -0.6, 0.84, 0.0, 0.72, 0.6, 0.2, 0.9, -0.44, 0.84, -0.82, 0.42], "a", 0.22), C(-0.26, -0.28, 0.17, "k"), C(0.3, -0.32, 0.17, "k"), C(0.04, 0.3, 0.26, "k", 0.18), C(-0.42, 0.46, 0.11, "c"), C(0.5, 0.36, 0.14, "c")]
		"sock": return [P([-0.36, -0.9, 0.3, -0.9, 0.3, 0.0, 0.8, 0.36, 0.72, 0.8, 0.2, 0.9, -0.36, 0.4], "a", 0.14), R(-0.44, -0.96, 0.82, 0.3, "w", 0.08), S([-0.78, 0.0, -0.78, 0.2], 0.2, "c"), S([-0.64, 0.6, -0.64, 0.8], 0.2, "c")]
		"shock": return [P([0, -0.9, 0, 0.9, -0.6, 0.66, -0.78, 0.16, -0.5, -0.26, -0.26, -0.1], "a", 0.1), S([0.16, 0.0, 0.92, 0.0], 0.17, "w"), S([0.16, 0.0, 0.54, -0.72], 0.17, "w"), S([0.16, 0.0, 0.54, 0.72], 0.17, "w")]
		"sale": return [P([-0.92, 0.0, -0.4, -0.62, 0.9, -0.62, 0.9, 0.62, -0.4, 0.62], "a", 0.12), C(-0.46, 0.0, 0.14, "k"), S([0.0, 0.32, 0.5, -0.32], 0.13, "k"), C(0.0, -0.24, 0.13, "k"), C(0.5, 0.24, 0.13, "k")]
		"spring": return [R(-0.62, -0.96, 1.24, 0.28, "w", 0.08), S([-0.44, -0.54, 0.46, -0.3, -0.46, -0.02, 0.46, 0.26, -0.44, 0.52], 0.2), R(-0.62, 0.66, 1.24, 0.28, "b", 0.08)]
		"cactus": return [S([0, -0.66, 0, 0.62], 0.52), S([-0.3, 0.16, -0.7, 0.16, -0.7, -0.26], 0.27), S([0.3, 0.0, 0.7, 0.0, 0.7, -0.42], 0.27), R(-0.52, 0.56, 1.04, 0.38, "b", 0.08), S([-0.08, -0.6, -0.08, -0.5], 0.09, "w"), S([0.1, -0.22, 0.1, -0.12], 0.09, "w"), S([-0.08, 0.16, -0.08, 0.26], 0.09, "w")]
		"sun": return [star(10, 1.02, 0.66, "b", 0.04), C(0, 0, 0.6), C(-0.14, -0.14, 0.2, "c")]
	return [star(4, 1.0, 0.36, "a", 0.05)]
static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p: o.append(v + d)
	return o
