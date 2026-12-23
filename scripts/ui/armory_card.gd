class_name ArmoryCard extends BaseButton
## One item on the armory pegboard. kind: weapon | gadget | gear
var id := ""; var kind := "weapon"; var level := 1
var selected := false
var _sig: Array = []
var _s := Vector2.ZERO; var _sd := randi() % 500
func _init() -> void: mouse_default_cursor_shape = CURSOR_POINTING_HAND; mouse_entered.connect(func(): Audio.ui(&"ui_hover")); focus_mode = FOCUS_ALL
func cost() -> Dictionary: return SeedTwist.gun_cost(DB.weapon(id)) if kind == "weapon" else (DB.gadgets[id].cost if kind == "gadget" else DB.gear_item(id, level).cost)
func title() -> String: return DB.weapon(id).name if kind == "weapon" else (DB.gadgets[id].name if kind == "gadget" else DB.gear_item(id, level).name)
func owned() -> bool:
	var p := Game.player
	if p == null: return false
	match kind:
		"weapon": return p.weapons != null and id in p.weapons.owned
		"gadget": return p.weapons != null and id in p.weapons.gadgets
	return int(p.gear[id]) >= level
func equipped() -> bool:
	var p := Game.player
	if p == null or p.weapons == null: return false
	if kind == "gear": return int(p.gear[id]) == level
	return id in p.weapons.slots.values()
## Upgrade level of a gun you own, 0 for everything else.
func mk() -> int: return Game.player.weapons.level(id) if kind == "weapon" and owned() else 0
func locked() -> String:
	if kind == "gear" and Game.player and int(Game.player.gear[id]) < level - 1: return "Needs %s first" % DB.gear_item(id, level - 1).name
	if kind == "gadget":
		var n: String = DB.gadgets[id].get("needs", "")
		if n == "artillery" and not (Game.turrets and Game.turrets.has_artillery()): return "Build Artillery first"
		if n == "orbital_beacon" and not (Game.turrets and Game.turrets.has_orbital()): return "Build the Orbital Beacon first"
	return ""
func _process(dt: float) -> void:
	_s = UI.spring(_s, 1.0 if selected else (0.45 if Pad.hot(self) else 0.0), dt, 340, 20)
	pivot_offset = size * 0.5; scale = Vector2.ONE * (1.0 + _s.x * 0.045); z_index = 1 if selected or Pad.hot(self) else 0
	# A wall of cards is expensive to repaint: only do it when something on this one changed.
	var now := [selected, Pad.focus_on(self), owned(), equipped(), locked(), Economy.can_afford(cost()), Economy.KEYS.map(func(k: String) -> bool: return int(Economy.bank.get(k, 0)) >= int(cost().get(k, 0))), mk()]
	if now != _sig: _sig = now; queue_redraw()
func _draw() -> void:
	var ci := get_canvas_item(); var own := owned(); var lock := locked(); var c := cost(); var ok := Economy.can_afford(c) and lock == ""
	var face := UI.CREAM if own else (UI.PLUM_3 if ok else UI.PLUM_2)
	UI.plate(ci, Rect2(Vector2.ZERO, size), face, {"r": 16, "lip": 7.0, "ink": 4.5, "wonk": 2.0, "seed": _sd, "ink_color": UI.GOLD if selected or Pad.focus_on(self) else UI.INK, "shine": false, "inset": UI.GREEN if equipped() else Color.TRANSPARENT, "inset_gap": 5.0, "inset_w": 4.0})
	var fg := UI.INK if own else UI.CREAM; var iw := 90.0 if size.x > size.y * 1.8 else size.x - 20
	var tall := size.x <= size.y * 1.8
	var ir := Rect2(8, 6, iw, size.y - 20) if not tall else Rect2(10, 8, iw, size.y - 84)
	# The whole price, in every currency: beside the picture if it fits, else along the bottom with the picture moved up.
	var ps := 21; var room_ := size.x - 20.0 if tall else size.x - iw - 24.0; var wide := false
	if not own and lock == "":
		var off := Vector2(-9999, 0)
		while ps > 18 and UI.cost(ci, off, c, ps, fg) > room_: ps -= 1
		if not tall and UI.cost(ci, off, c, ps, fg) > room_:
			wide = true; ps = 21; ir.size.y -= 20.0
			while ps > 14 and UI.cost(ci, off, c, ps, fg) > size.x - 22.0: ps -= 1
	if kind == "gear": Glyphs.draw(ci, id, ir.get_center(), minf(ir.size.x, ir.size.y) * 0.92, [UI.GREEN, UI.GOLD, UI.RED][level - 1] if lock == "" else UI.PLUM_3, 5)
	else: UI.icon(ci, id, ir, Color.WHITE if own or ok else Color(0.6, 0.52, 0.58, 0.9))
	var nm := title(); var x := iw + 14 if not tall else size.x * 0.5; var fs := 21
	if tall:
		while UI.width(nm, fs, UI.black) > size.x - 18: fs -= 1
		UI.text(ci, Vector2(x, size.y - 62), nm, fs, fg, 1, UI.black)
	else:
		# Break the name where both lines come out shortest.
		var words := nm.split(" "); var l1 := nm; var l2 := ""; var room := size.x - x - (9 if mk() == 0 else 27)
		if UI.width(nm, fs, UI.black) > room and words.size() > 1:
			var low := INF
			for k in range(1, words.size()):
				var p := " ".join(words.slice(0, k)); var q := " ".join(words.slice(k)); var w := maxf(UI.width(p, fs, UI.black), UI.width(q, fs, UI.black))
				if w < low: low = w; l1 = p; l2 = q
		while fs > 12 and maxf(UI.width(l1, fs, UI.black), UI.width(l2, fs, UI.black)) > room: fs -= 1
		UI.text(ci, Vector2(x, 24 if l2 != "" else 36), l1, fs, fg, 0, UI.black)
		if l2 != "": UI.text(ci, Vector2(x, 24 + fs * 1.05), l2, fs, fg, 0, UI.black)
	var y := size.y - 26.0; var al := 1 if tall else 0
	if equipped(): UI.text(ci, Vector2(x, y), "In hand" if kind == "weapon" else ("In slot 4" if kind == "gadget" else "Worn"), 19, UI.GREEN_2, al, UI.black)
	elif own: UI.text(ci, Vector2(x, y), "Owned", 19, UI.PLUM_3, al, UI.black)
	elif lock != "":
		var ls := 20
		while ls > 14 and UI.width(lock, ls) > (size.x - x - 12.0 if al == 0 else size.x - 20.0): ls -= 1
		UI.text(ci, Vector2(x, y), lock, ls, UI.GOLD, al)
	else: UI.cost(ci, Vector2(x if not wide else 12.0, y), c, ps, fg, al)
	if mk() > 0:
		# Five pips up the right edge: filled for every level bought.
		for k in WeaponData.MAX_MK:
			var q := Rect2(size.x - 21, size.y - 28 - k * 15, 11, 11); UI.rr(ci, q.grow(2.0), 5, UI.INK); UI.rr(ci, q, 4, (DB.weapon(id).glow if mk() >= WeaponData.MAX_MK else UI.GOLD) if k < mk() else UI.CREAM_2)
	if lock != "": Glyphs.draw(ci, "lock", Vector2(size.x - 24, 24), 30, UI.GOLD, 3)
	elif own: Glyphs.draw(ci, "check", Vector2(18, 18), 26, UI.GREEN, 3.5)
