class_name PadGlyph
## Controller buttons in the same painted tin as the key caps. Names are what Settings.key_text() returns.
const FACE := {"A": UI.GREEN, "B": UI.RED, "X": UI.BLUE, "Y": UI.GOLD}
const TURN := {"D-pad up": 0.0, "D-pad right": 1.0, "D-pad down": 2.0, "D-pad left": 3.0}
const TIN := Color("7a6173")
static func known(n: String) -> bool: return FACE.has(n) or TURN.has(n) or n in ["LB", "RB", "LT", "RT", "L3", "R3", "LS", "RS", "Start", "Back", "D-pad"]
static func width(n: String, h: float) -> float: return h * (1.5 if n in ["LB", "RB"] else (1.22 if n in ["LT", "RT"] else 1.08))
## x is the left edge, middle or right edge for align 0, 1, 2; y is the middle. Returns the width.
static func draw(ci: RID, pos: Vector2, n: String, h: float, align := 0) -> float:
	var w := width(n, h); var c := Vector2(pos.x + w * (0.5 - align * 0.5), pos.y); var ink := maxf(2.5, h * 0.08)
	if FACE.has(n):
		var col: Color = FACE[n]
		UI.circle(ci, c + Vector2(0, h * 0.04), h * 0.5 + ink * 0.6, UI.INK); UI.circle(ci, c + Vector2(0, h * 0.06), h * 0.46, UI.dark(col)); UI.circle(ci, c - Vector2(0, h * 0.03), h * 0.44, col)
		UI.text(ci, c - Vector2(0, h * 0.03), n, int(h * 0.62), UI.on(col), 1, UI.black)
	elif n in ["LB", "RB"]:
		UI.plate(ci, Rect2(c.x - w * 0.5, c.y - h * 0.38, w, h * 0.78), TIN, {"lip": h * 0.12, "ink": ink, "r": h * 0.3, "wonk": 0.0, "shine": false, "shadow": false})
		UI.text(ci, c - Vector2(0, h * 0.05), n, int(h * 0.56), UI.CREAM, 1, UI.black)
	elif n in ["LT", "RT"]:
		Glyphs.draw(ci, "pad_trigger", c, h * 1.1, TIN, ink); UI.text(ci, c + Vector2(0, h * 0.06), n, int(h * 0.48), UI.CREAM, 1, UI.black)
	elif n in ["L3", "R3", "LS", "RS"]:
		Glyphs.draw(ci, "pad_stick" if n.ends_with("S") else "pad_click", c, h * 1.06, TIN, ink)
		UI.text(ci, c + Vector2(0, h * (0.0 if n.ends_with("S") else 0.1)), n[0] if n.ends_with("S") else n, int(h * (0.5 if n.ends_with("S") else 0.42)), UI.CREAM, 1, UI.black)
	elif n == "D-pad" or TURN.has(n):
		Glyphs.draw(ci, "pad_cross", c, h * 1.04, TIN, ink)
		for k in 4: if n == "D-pad" or TURN[n] == float(k): Glyphs.draw(ci, "pad_arm", c, h * 1.04, UI.GOLD, 0.0, k * PI * 0.5)
	else: Glyphs.draw(ci, "pad_start" if n == "Start" else "pad_back", c, h * 0.98, TIN, ink)
	return w
