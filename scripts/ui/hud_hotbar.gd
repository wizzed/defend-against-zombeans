class_name HudHotbar extends HudPart
## Four weapon slots with ammo, heat and gadget cooldowns, and on their left the way into building. Folds away in build mode.
## Until there is a second gun only the slots with something in them show, see HudShow.
const SLOT := Vector2(88, 58)
const NAMES := ["Primary", "Secondary", "Heavy", "Gadget"]
var _lift: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _fold := Vector2.ZERO
var _last_ammo := 0; var _kick := 0.0; var _name_t := 0.0; var _cur := ""

func _process(dt: float) -> void:
	clock += dt
	var p := Game.player
	if p == null or p.weapons == null: return
	_fold = UI.spring(_fold, 1.0 if p.build_mode else 0.0, dt, 220, 22)
	visible = _fold.x < 0.97
	for i in 4: _lift[i] = UI.spring(_lift[i], 1.0 if p.weapons.current == i + 1 else 0.0, dt, 380, 20)
	var id := p.weapons.current_id(); var a := int(p.weapons.ammo.get(id, 0))
	if id != _cur: _cur = id; _name_t = 2.6; _last_ammo = a
	if a < _last_ammo: _kick = 1.0
	_last_ammo = a; _kick = maxf(0, _kick - dt * 9.0); _name_t = maxf(0, _name_t - dt)
	paint(dt, 60.0 if _kick > 0.0 or absf(_fold.y) > 0.02 or p.weapons.reloading > 0.0 or _lift.any(func(l: Vector2) -> bool: return absf(l.y) > 0.05) else 10.0)

## The endless sign, r being half its width.
static func endless(ci: RID, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0; var k := 1.0 + sin(a) * sin(a)
		pts.append(c + Vector2(cos(a), sin(a) * cos(a) * 1.25) * r / k)
	UI.line(ci, pts, UI.INK, r * 0.34 + 9.0 * minf(1.0, r / 24.0)); UI.line(ci, pts, col, r * 0.34)

## The hammer: what the build key is for.
func _draw_build(ci: RID, x0: float, y0: float) -> void:
	var w := 52.0 if Pad.active else 66.0; var r := Rect2(x0 - 12.0 - w - (36.0 if Pad.active else 6.0), y0, w, SLOT.y); var hot := Game.hud.guide.id() == "turret" and not Game.hud.guide.off
	UI.soft(ci, r, UI.PLUM if not hot else UI.GOLD, {"r": 14, "wonk": 1.6, "seed": 38, "inset": UI.PLUM_3 if not hot else UI.CREAM, "inset_gap": 4.5, "inset_w": 1.5, "shine": false, "lip": 6.0, "ink": 5.0})
	Glyphs.draw(ci, "hammer", r.get_center() + Vector2(3, -8), 30, UI.GOLD if not hot else UI.RED, 3.5)
	UI.text(ci, Vector2(r.get_center().x, r.end.y - 12), "Build", 17, UI.CREAM if not hot else UI.INK, 1, UI.black)
	UI.keycap(ci, r.position + Vector2(9, 9), Settings.key_text("build_mode"), 24 if not Pad.active else 30, 1)

func _draw() -> void:
	var p := Game.player
	if p == null or p.weapons == null or Game.hud == null: return
	var ci := get_canvas_item(); var w := p.weapons; var gap := 9.0; var x0 := (size.x - SLOT.x * 4 - gap * 3) * 0.5; var y0 := size.y - SLOT.y - 6 + _fold.x * 260.0
	# Side by side while there are few, in their places once there is a choice.
	var full := clampf(Game.hud.show_.k("slots"), 0.0, 1.0); var here := range(4).filter(func(i: int) -> bool: return w.slots[i + 1] != ""); var fx := x0 + (4 - here.size()) * (SLOT.x + gap) * 0.5
	var left := lerpf(fx, x0, full); _draw_build(ci, left, y0)
	for i in 4:
		var id: String = w.slots[i + 1]; var l := _lift[i].x; var on := w.current == i + 1
		if id == "" and full < 0.6: continue
		var r := Rect2(lerpf(fx + here.find(i) * (SLOT.x + gap), x0 + i * (SLOT.x + gap), full if id != "" else 1.0), y0 - l * 5.0, SLOT.x, SLOT.y).grow(l * 2.0)
		var face := UI.CREAM if on else UI.PLUM_2
		if id == "": face = Color(UI.PLUM, 1)
		UI.soft(ci, r, face, {"r": 14, "wonk": 1.6, "seed": 30 + i, "inset": UI.GOLD if on else UI.PLUM_3, "inset_gap": 4.5, "inset_w": 2.5 if on else 1.5, "shine": false, "lip": 6.0, "ink": 5.0})
		var mid := r.get_center() - Vector2(0, 3)
		if id == "":
			UI.text(ci, mid + Vector2(6, 2), "Empty", 16, UI.PLUM_3.lightened(0.2), 1)
		else:
			UI.icon(ci, id, Rect2(r.position + Vector2(9, 6), r.size - Vector2(18, 14)))
		UI.keycap(ci, r.position + Vector2(13, 11), Settings.key_text("slot_%d" % (i + 1)), 21 if not Pad.active else 30, 1)
		if id == "": continue
		if DB.gadgets.has(id): UI.keycap(ci, Vector2(r.end.x - 12, r.position.y + 11), Settings.key_text("gadget"), 21 if not Pad.active else 30, 1)
		if i < 3 and w.level(id) > 1:
			# Upgrade tag, inside the top right corner where the ammo rail cannot cover it: a gold plate, in the gun's own color once it is maxed.
			var lv := w.level(id); var t := Rect2(r.end.x - 38, r.position.y + 5, 34, 20)
			UI.plate(ci, t, DB.weapon(id).glow if lv >= WeaponData.MAX_MK else UI.GOLD, {"r": 7, "lip": 3.0, "ink": 3.0, "wonk": 1.0, "seed": 60 + i, "shine": false, "shadow": false})
			UI.text(ci, t.get_center() - Vector2(0, 2), WeaponData.roman(lv), 15 if lv <= 5 else 12, UI.INK, 1, UI.black)
		var cd := w.gadget_cd(id) if i == 3 else 0.0
		if cd > 0.0:
			var f := clampf(cd / maxf(0.1, float(DB.gadgets[id].cd) * Boons.mult(&"gadget_wait")), 0, 1)
			UI.rr(ci, Rect2(r.position + Vector2(5, 5), Vector2(r.size.x - 10, (r.size.y - 15) * f)), 9, Color(UI.INK, 0.72))
			UI.text(ci, mid, str(ceili(cd)), 30, UI.CREAM, 1, UI.black, 6)
		elif i < 3 and not on:
			var d := DB.weapon(id)
			if d and d.endless: endless(ci, Vector2(r.end.x - 19, r.end.y - 17), 10.0, UI.GOLD)
			if d and d.mag > 0:
				var f: float = w.ammo.get(id, 0) / float(maxi(1, w.mag_size(id)))
				UI.bar(ci, Rect2(r.position + Vector2(14, r.size.y - 18), Vector2(r.size.x - 28, 5)), f, UI.GOLD if f > 0.25 else UI.RED)
	if Pad.active: UI.keycap(ci, Vector2(left - 10, y0 + 28), Settings.key_text("next_item"), 32, 2)
	# Ammo line for the gun in hand
	var d := w.current_data(); var y := y0 - 40; var x1 := lerpf(fx + here.size() * (SLOT.x + gap) - gap, x0 + SLOT.x * 4 + gap * 3, full); x0 = left
	var nm: String = (d.name if d.mk == 1 else "%s  %s" % [d.name, WeaponData.mark(d.mk)]) if d else DB.gadgets.get(w.current_id(), {}).get("name", "")
	UI.text(ci, Vector2(x0 + 2, y), nm, 23, Color(UI.CREAM, clampf(_name_t * 2.0, 0.0, 1.0)), 0, UI.black, 5, Color(UI.INK, clampf(_name_t * 2.0, 0.0, 1.0)))
	if d == null: return
	var rail := Rect2(x0 + 4, y0 - 20, x1 - x0 - 8, 5)
	if d.endless:
		# Pistols never run dry: say so where the others count.
		UI.thin(ci, rail, 1.0, UI.GOLD); endless(ci, Vector2(x1 - 24, y - 1), 20.0, UI.CREAM)
		return
	if d.mag == 0:
		var hc := UI.RED if w.overheated and int(clock * 8) % 2 == 0 else (Color("ff7a1f") if w.heat > 0.6 else UI.GOLD)
		UI.thin(ci, rail, w.heat, hc)
		UI.text(ci, Vector2(x1, y - 2), "OVERHEATED" if w.overheated else "HEAT %d%%" % int(w.heat * 100), 25, hc, 2, UI.black, 6)
		return
	var mag := w.mag_size(d.id); var a := int(w.ammo.get(d.id, 0)); var low := a <= mag * 0.25
	var res := w.reserve_of(d.id); var rt := "\u221e" if res < 0 else UI.commas(res)
	var rw := UI.text(ci, Vector2(x1, y + 3), "/ " + rt, 22, UI.CREAM, 2, UI.black, 5)
	if w.reloading > 0.0:
		var f := 1.0 - w.reloading / maxf(0.01, w.reload_total)
		UI.thin(ci, rail, f, UI.CREAM)
		UI.text(ci, Vector2(x1 - rw - 10, y - 2), "RELOADING", 25, UI.CREAM, 2, UI.black, 6)
		return
	UI.text(ci, Vector2(x1 - rw - 10, y - 4), str(a), int(34 + _kick * 6), UI.RED.lightened(0.15) if low else UI.CREAM, 2, UI.black, 7)
	# Time for a new magazine, and there is one.
	if low and w.can_reload(): UI.keycap(ci, Vector2(x1 - rw - 74, y - 3), Settings.key_text("reload"), 32, 2)
	if mag <= 40:
		# One pip per round: you can count them.
		var pw := rail.size.x / mag
		UI.rr(ci, rail.grow(2.5), 6, Color(UI.INK, 0.6))
		for k in mag:
			UI.rr(ci, Rect2(rail.position.x + k * pw + 1.5, rail.position.y, pw - 3.0, rail.size.y), 3, (UI.RED if low else UI.GOLD) if k < a else UI.PLUM_3)
	else: UI.thin(ci, rail, a / float(mag), UI.RED if low else UI.GOLD)
