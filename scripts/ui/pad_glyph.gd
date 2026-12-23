class_name PadGlyph
## Controller buttons in the same painted tin as the key caps. Names are what Settings.key_text() returns.
const FACE := {"A": UI.GREEN, "B": UI.RED, "X": UI.BLUE, "Y": UI.GOLD}
const TURN := {"D-pad up": 0.0, "D-pad right": 1.0, "D-pad down": 2.0, "D-pad left": 3.0}
const TIN := Color("7a6173")
## The same buttons by position, as other makers write them. Everywhere else in the game a button goes by its Xbox name.
const LABELS: Array[Dictionary] = [{},
	{"LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "Start": "Options", "Back": "Create"},
	{"LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR", "A": "B", "B": "A", "X": "Y", "Y": "X", "Start": "+", "Back": "-"}]
const PS_FACE := {"A": Color("8fb4ff"), "B": Color("ff8a8a"), "X": Color("f0a6dc"), "Y": Color("7fe0b0")}
const SWITCH_FACE := {"A": UI.CREAM, "B": UI.CREAM, "X": UI.CREAM, "Y": UI.CREAM}
## What is printed on the button for whoever holds the pad.
static func label(n: String) -> String: return LABELS[Pad.family()].get(n, n)
static func known(n: String) -> bool: return FACE.has(n) or TURN.has(n) or n in ["LB", "RB", "LT", "RT", "L3", "R3", "LS", "RS", "Start", "Back", "D-pad"]
static func width(n: String, h: float) -> float: return h * (1.5 if n in ["LB", "RB"] else (1.22 if n in ["LT", "RT"] else 1.08))
## x is the left edge, middle or right edge for align 0, 1, 2; y is the middle. Returns the width.
static func draw(ci: RID, pos: Vector2, n: String, h: float, align := 0) -> float:
	var w := width(n, h); var c := Vector2(pos.x + w * (0.5 - align * 0.5), pos.y); var ink := maxf(2.5, h * 0.08)
	var kind := Pad.family(); var t := label(n)
	if FACE.has(n):
		var col: Color = FACE[n] if kind == 0 else PLUM_BUTTON if kind == 1 else SWITCH_FACE[n]
		UI.circle(ci, c + Vector2(0, h * 0.04), h * 0.5 + ink * 0.6, UI.INK); UI.circle(ci, c + Vector2(0, h * 0.06), h * 0.46, UI.dark(col)); UI.circle(ci, c - Vector2(0, h * 0.03), h * 0.44, col)
		if kind == 1: _shape(ci, n, c - Vector2(0, h * 0.03), h * 0.22, PS_FACE[n], maxf(2.0, h * 0.085))
		else: UI.text(ci, c - Vector2(0, h * 0.03), t, int(h * 0.62), UI.on(col), 1, UI.black)
	elif n in ["LB", "RB"]:
		UI.plate(ci, Rect2(c.x - w * 0.5, c.y - h * 0.38, w, h * 0.78), TIN, {"lip": h * 0.12, "ink": ink, "r": h * 0.3, "wonk": 0.0, "shine": false, "shadow": false})
		UI.text(ci, c - Vector2(0, h * 0.05), t, int(h * 0.56), UI.CREAM, 1, UI.black)
	elif n in ["LT", "RT"]:
		Glyphs.draw(ci, "pad_trigger", c, h * 1.1, TIN, ink); UI.text(ci, c + Vector2(0, h * 0.06), t, int(h * 0.48), UI.CREAM, 1, UI.black)
	elif n in ["L3", "R3", "LS", "RS"]:
		Glyphs.draw(ci, "pad_stick" if n.ends_with("S") else "pad_click", c, h * 1.06, TIN, ink)
		UI.text(ci, c + Vector2(0, h * (0.0 if n.ends_with("S") else 0.1)), n[0] if n.ends_with("S") else n, int(h * (0.5 if n.ends_with("S") else 0.42)), UI.CREAM, 1, UI.black)
	elif n == "D-pad" or TURN.has(n):
		Glyphs.draw(ci, "pad_cross", c, h * 1.04, TIN, ink)
		for k in 4: if n == "D-pad" or TURN[n] == float(k): Glyphs.draw(ci, "pad_arm", c, h * 1.04, UI.GOLD, 0.0, k * PI * 0.5)
	else: Glyphs.draw(ci, "pad_start" if n == "Start" else "pad_back", c, h * 0.98, TIN, ink)
	return w

const PLUM_BUTTON := Color("3a2f3a")
## PlayStation's four signs, drawn as lines so they stay sharp at any size.
static func _shape(ci: RID, n: String, c: Vector2, r: float, col: Color, w: float) -> void:
	var p: PackedVector2Array
	match n:
		"A":
			RenderingServer.canvas_item_add_line(ci, c + Vector2(-r, -r), c + Vector2(r, r), col, w, true)
			RenderingServer.canvas_item_add_line(ci, c + Vector2(r, -r), c + Vector2(-r, r), col, w, true); return
		"X": p = [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r), c + Vector2(-r, -r)]
		"Y": p = [c + Vector2(0, -r * 1.15), c + Vector2(r * 1.1, r * 0.8), c + Vector2(-r * 1.1, r * 0.8), c + Vector2(0, -r * 1.15)]
		_: for k in 25: p.append(c + Vector2.from_angle(TAU * k / 24.0) * r * 1.1)
	var cols := PackedColorArray(); cols.resize(p.size()); cols.fill(col)
	RenderingServer.canvas_item_add_polyline(ci, p, cols, w, true)
