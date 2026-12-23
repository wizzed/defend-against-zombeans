class_name HudDawn extends HudPart
## The Dawn Engine in one plate: stages while it is going up, the lens filling once it burns. Hidden until the first stone.
var _s := Vector2.ZERO

func _process(dt: float) -> void:
	clock += dt
	var d := Game.dawn; var on := d != null and is_instance_valid(d.b) and GameState.active()
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 200, 20); visible = _s.x > 0.03
	position.y = 306.0 + Game.hud.guide.push()
	if visible: paint(dt, 30.0 if on and d.charge >= 1.0 else 12.0)

func _draw() -> void:
	var d := Game.dawn
	if d == null or not is_instance_valid(d.b): return
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * 460.0; var full := d.charge >= 1.0; var beat := 0.5 + 0.5 * sin(clock * 8.0)
	UI.plate(ci, Rect2(x, 0, size.x, 58), UI.PLUM, {"r": 18, "inset": UI.GOLD if d.running() else UI.PLUM_3, "inset_gap": 5.0, "wonk": 2.0, "seed": 77, "shine": false})
	Glyphs.draw(ci, "star", Vector2(x + 36, 26), 40 + (6.0 * beat if full else 0.0), UI.RED if d.dim else UI.GOLD if d.lit else UI.MUTE, 4, clock * 0.6 if d.running() else 0.0)
	if not d.lit:
		UI.text(ci, Vector2(x + 66, 26), "Dawn Engine", 24, UI.CREAM, 0, UI.black)
		for k in DawnEngine.LIT: UI.rr(ci, Rect2(x + size.x - 158 + k * 28, 15, 22, 24), 6, UI.GOLD if k < d.b.level else UI.PLUM_3)
		return
	var r := Rect2(x + 66, 13, size.x - 88, 28)
	UI.bar(ci, r, d.b.ratio() / 0.4 if d.dim else 1.0 if d.sweeping else d.charge, UI.RED if d.dim else UI.GOLD.lerp(Color.WHITE, 0.4 * beat) if full or d.sweeping else Color("ff9a2e"))
	UI.text(ci, r.get_center(), "RELIGHTING" if d.dim else "SUN'S UP" if d.sweeping else "SUN READY" if full else "SUN %d%%" % int(d.charge * 100.0), 21, UI.CREAM, 1, UI.black, 5)
