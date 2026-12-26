class_name ArmoryScreen extends UiScreen
## The Armory: a pegboard of toys on the left, the one you are looking at on a turntable on the right.
const ROWS := [["sidearm", "Sidearms"], ["shotgun", "Shotguns"], ["smg", "SMGs"], ["rifle", "Rifles"], ["spray", "Sprayers"], ["heavy", "Heavies"], ["energy", "Energy"]]
const GEAR := [["vest", "Vests"], ["boots", "Boots"], ["magnet", "Magnets"], ["gloves", "Gloves"], ["wrench", "Wrenches"]]
var tab := 0
var _tabs: Array[TinButton] = []
var _cards: Array[ArmoryCard] = []
var _sel: ArmoryCard
var _preview: ModelPreview
var _buy: TinButton
var _up: TinButton
## Drawn over everything: the stamp that lands when a level is bought.
var _over: Control
var _stamp := 9.0; var _stamp_mk := 1
var _bars := {}
var _grid: Control; var _pegs: Control
## On a pad A buys whatever is lit up. The first press after opening only asks, so a leftover tap never spends the bank.

func _ready() -> void:
	stage.draw.connect(_draw_board)
	_pegs = Control.new(); _pegs.mouse_filter = MOUSE_FILTER_IGNORE; _pegs.show_behind_parent = true; stage.add_child(_pegs); _pegs.draw.connect(_draw_pegs)
	_grid = Control.new(); _grid.mouse_filter = MOUSE_FILTER_IGNORE; stage.add_child(_grid)
	for i in 3:
		var b := TinButton.make(["Guns", "Gadgets", "Gear"][i], UI.CREAM, func(): _show(i), ["rifle", "frag", "vest"][i], 30); b.focus_mode = FOCUS_NONE
		UI.place(b, stage, Rect2(470 + i * 226, 62, 214, 76)); _tabs.append(b)
	_preview = ModelPreview.new(); UI.place(_preview, stage, Rect2(1224, 168, 590, 246))
	_buy = TinButton.make("Buy", UI.GOLD, _on_buy, "", 36); UI.place(_buy, stage, Rect2(1248, 890, 540, 108))
	_buy.set_meta("pad_skip", true)  # A on the card buys, and walking over to this button would change the pick.
	_up = TinButton.make("Upgrade", UI.GOLD, _on_upgrade, "up", 32); UI.place(_up, stage, Rect2(1450, 890, 342, 108)); _up.visible = false
	add_close(Vector2(1796, 56))
	_over = Control.new(); _over.mouse_filter = MOUSE_FILTER_IGNORE; stage.add_child(_over); _over.draw.connect(_draw_over)
	if Game.player:
		Game.player.loadout_changed.connect(_refresh)
		if Game.player.weapons: Game.player.weapons.upgraded.connect(_on_upgraded)
	_show(0); UI.slide(stage, Vector2(0, 140), 0.42)

func _show(t: int) -> void:
	tab = t; _sel = null; _pegs.queue_redraw()
	for i in 3: _tabs[i].color = UI.RED if i == t else UI.CREAM; _tabs[i].tilt = -1.5 if i == t else 0.0
	for c in _cards: c.queue_free()
	_cards.clear()
	if t == 0:
		for r in ROWS.size():
			var k := 0
			for id: String in DB.weapons:
				if DB.weapons[id].cat != ROWS[r][0]: continue
				_add(id, "weapon", 1, Rect2(222 + k * 238, 186 + r * 118, 228, 106)); k += 1
	elif t == 1:
		var k := 0
		for id: String in DB.gadgets: _add(id, "gadget", 1, Rect2(130 + (k % 3) * 352, 206 + int(k / 3) * 390, 326, 360)); k += 1
	else:
		for r in GEAR.size():
			for l in 3: _add(GEAR[r][0], "gear", l + 1, Rect2(230 + l * 314, 186 + r * 164, 300, 152))
	var want: String = Game.player.weapons.current_id() if Game.player and Game.player.weapons else ""
	var pick := _cards[0]
	for c in _cards:
		if c.id == want: pick = c
	# Open on something new to want: the best thing the bank can pay for right now.
	var top := -1
	for c in _cards:
		if not c.owned() and c.locked() == "" and Economy.can_afford(c.cost()) and int(c.cost().get("usd", 0)) > top: top = int(c.cost().get("usd", 0)); pick = c
	_select(pick)
	for i in _cards.size(): UI.pop(_cards[i], 0.8, 0.3, i * 0.012)
	Pad.nav.refocus()
func pad_default() -> Control: return _sel
func pad_tab(d: int) -> void: Audio.ui(&"ui_click"); _show(posmod(tab + d, 3))
func pad_focused(c: Control) -> void: if c is ArmoryCard and c != _sel: _select(c)
## X upgrades the picked gun from anywhere on the board. The button itself can be walked to as well.
func pad_button(b: int) -> bool:
	if b != JOY_BUTTON_X or not _up.visible: return false
	_on_upgrade(); return true
func _input(e: InputEvent) -> void:
	super(e)
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_U and _up.visible and is_visible_in_tree(): get_viewport().set_input_as_handled(); _on_upgrade()
func pad_hints() -> String: return ("[X] Upgrade     " if _up and _up.visible and not _up.disabled else "") + "[A] %s     [LB] [RB] Shelf     [B] Back" % ("Pick" if not Pad.focus_on(_buy) else "Equip" if _sel and _sel.owned() else "Buy")
func _add(id: String, kind: String, level: int, r: Rect2) -> void:
	var c := ArmoryCard.new(); c.id = id; c.kind = kind; c.level = level; UI.place(c, _grid, r); _cards.append(c)
	c.pressed.connect(func() -> void:
		# A click on a card only looks at it. Paying is what the button is for; on a pad the first press walks over to it.
		if _sel != c: _select(c)
		Audio.ui(&"ui_slider")
		if Pad.active and not _buy.disabled: Pad.nav.focus(_buy, true))
func _select(c: ArmoryCard) -> void:
	if _sel and is_instance_valid(_sel): _sel.selected = false
	_sel = c; c.selected = true; _preview.show_model("" if c.kind == "gear" else "weapons/" + c.id, maxi(1, c.mk())); _stamp = 9.0; _refresh()
func _refresh() -> void:
	if _sel == null: return
	# A gun you own gives half the counter to the upgrade.
	var lv := _sel.mk(); _up.visible = lv > 0; _buy.font_size = 24 if lv > 0 else 36
	_buy.position = Vector2(1244 if lv > 0 else 1248, 890); _buy.size = Vector2(192 if lv > 0 else 540, 108)
	if lv > 0:
		var next := Game.player.weapons.next_cost(_sel.id); var rich := Economy.can_afford(next)
		_up.disabled = next.is_empty(); _up.cost = next; _up.show_cost = not next.is_empty(); _up.color = UI.GOLD if rich else UI.PLUM_3
		_up.text = "Upgrade to %s" % WeaponData.roman(lv + 1) if not next.is_empty() else "Maxed out"; _up.glyph = "up" if not next.is_empty() else "star"
		_up.font_size = 30 if not next.is_empty() else 34
		if next.size() > 2: _up.font_size = 28
	var c := _sel; _buy.cost = c.cost(); _buy.show_cost = not c.owned() and c.locked() == ""; _buy.disabled = false
	if c.equipped() and (c.kind != "weapon" or true): _buy.text = {"weapon": "In your hands", "gadget": "In slot 4", "gear": "Worn"}[c.kind]; _buy.disabled = true
	elif c.owned(): _buy.text = "Equip" if c.kind != "gear" else "Replaced"; _buy.color = UI.GREEN; _buy.disabled = c.kind == "gear"
	elif c.locked() != "": _buy.text = c.locked(); _buy.disabled = true
	else: _buy.text = "Buy and equip" if c.kind == "weapon" else "Buy"; _buy.color = UI.GOLD if Economy.can_afford(c.cost()) else UI.PLUM_3
func _on_upgrade() -> void:
	if _sel == null or not _up.visible or _up.disabled or Game.player == null: return
	if not Economy.can_afford(Game.player.weapons.next_cost(_sel.id)): Audio.ui(&"ui_deny")
	Game.player.weapons.upgrade(_sel.id)
func _on_upgraded(id: String, mk: int) -> void:
	if _sel == null or _sel.id != id: return
	_preview.show_model("weapons/" + id, mk); _stamp = 0.0; _stamp_mk = mk; UI.pop(_up, 0.82, 0.35); _refresh()
func _on_buy() -> void:
	var p := Game.player; var c := _sel
	if p == null or c == null or _buy.disabled: return
	if c.owned():
		if p.weapons.has_method("equip"): p.weapons.equip(4 if c.kind == "gadget" else DB.weapon(c.id).slot, c.id)
		return
	if not Economy.can_afford(c.cost()): Audio.ui(&"ui_deny")
	match c.kind:
		"weapon": if p.weapons.has_method("buy"): p.weapons.buy(c.id)
		"gadget": if p.weapons.has_method("buy_gadget"): p.weapons.buy_gadget(c.id)
		"gear": if p.has_method("buy_gear"): p.buy_gear(c.id)

func _process(dt: float) -> void:
	super(dt)
	if _sel: _refresh()
	for k in _bars: _bars[k] = lerpf(_bars[k], _want(k), 1.0 - exp(-dt * 10.0))
	_stamp += dt; stage.queue_redraw(); _over.queue_redraw()
func _want(_k: String) -> float:
	var r := _stats().filter(func(x: Array) -> bool: return x[0] == _k)
	return r[0][1] if r.size() else 0.0

## [[label, 0..1 fill, text, 0..1 of the equipped gun, difference sign]]
func _stats() -> Array:
	if _sel == null or _sel.kind != "weapon": return []
	var w := DB.weapon(_sel.id); var e: WeaponData = null; var ws := Game.player.weapons if Game.player else null; var lv := _sel.mk()
	# Yours: today against the next level. Somebody else's: against what sits in that slot now.
	if lv > 0: w = ws.data(_sel.id); e = w if lv >= WeaponData.top_level() else DB.weapon(_sel.id).at(lv + 1)
	elif ws: e = ws.data(ws.slots[w.slot]) if ws.slots[w.slot] != "" else ws.current_data()
	var out := []
	var f := func(label: String, fn: Callable, top: float, fmt: Callable) -> void:
		var a: float = fn.call(w); var b: float = fn.call(e) if e else 0.0
		out.append([label, log(1.0 + a / top * 30.0) / log(31.0), fmt.call(a), log(1.0 + b / top * 30.0) / log(31.0) if e else -1.0, signf(roundf(a * 10) - roundf(b * 10)) if e and e != w else 0.0, fmt.call(b) if e and e != w else ""])
	var num := func(v: float) -> String: return UI.commas(roundi(v)) if v >= 10 else "%.1f" % v
	f.call("Damage", func(x: WeaponData) -> float: return x.volley(), 700.0, num)
	f.call("Fire rate", func(x: WeaponData) -> float: return x.rate, 20.0, func(v: float) -> String: return ("%d/s" % roundi(v)) if v >= 10.0 or is_equal_approx(v, roundf(v)) else "%.1f/s" % v)
	f.call("Damage/s", func(x: WeaponData) -> float: return x.sustained(), 4000.0, num)
	f.call("Range", func(x: WeaponData) -> float: return x.range, 220.0, func(v: float) -> String: return "%dm" % roundi(v))
	f.call("Ammo", func(x: WeaponData) -> float: return float(x.mag) if x.mag > 0 else 200.0, 200.0, func(v: float) -> String: return UI.commas(roundi(v)) if v < 200.0 or w.mag > 0 else "Heat" if w.heats() else "∞")
	if w.reload > 0.0 and w.mag > 0 and not w.endless: f.call("Reload", func(x: WeaponData) -> float: return x.reload, 4.0, func(v: float) -> String: return "%.1fs" % v)
	else: out.append(["Reload", -1.0, "Cools down by itself" if w.heats() else "Never", -1.0, 0.0, ""])
	# Words, not a bar: a fill below 0 says so to whoever draws it.
	var told := func(label: String, now: String, then: String) -> void: out.append([label, -1.0, now, -1.0, 0.0, then if e and e != w and lv > 0 and then != now else ""])
	told.call("Type", w.type(), e.type() if e else ""); told.call("Hits", w.hits(), e.hits() if e else "")
	return out

## The parts that never move, on their own node so they are painted once per tab.
func _draw_pegs() -> void:
	var ci := _pegs.get_canvas_item()
	UI.plate(ci, Rect2(80, 148, 1106, 884), Color("7a4f34"), {"r": 34, "lip": 16.0, "ink": 8.0, "wonk": 4.0, "seed": 2, "lip_color": Color("4e2f1f"), "screws": true, "shine": false})
	for y in 21:
		for x in 26: UI.circle(ci, Vector2(116 + x * 41.5, 184 + y * 40.5), 3.4, Color("5c3a25"))
	if tab != 1:
		var rows: Array = ROWS if tab == 0 else GEAR; var rh := 118.0 if tab == 0 else 164.0; var y0 := 186.0
		for r in rows.size():
			var y := y0 + r * rh; var h := 106.0 if tab == 0 else 152.0
			UI.plate(ci, Rect2(106, y + 4, 106, h - 8), UI.CREAM_2, {"r": 14, "lip": 6.0, "ink": 4.0, "wonk": 3.0, "seed": 20 + r, "shine": false})
			Glyphs.draw(ci, rows[r][0], Vector2(159, y + h * 0.40), 58 if tab == 0 else 74, UI.RED, 4)
			UI.text(ci, Vector2(159, y + h - 27), rows[r][1], 18, UI.INK, 1, UI.black)

func _draw_board() -> void:
	var ci := stage.get_canvas_item()
	UI.plate(ci, Rect2(96, 50, 340, 96), UI.RED, {"r": 24, "lip": 10.0, "ink": 7.0, "inset": UI.CREAM, "seed": 31}); UI.title(ci, Vector2(266, 92), "ARMORY", 56, UI.CREAM, 1)
	# Bank
	var bank := Rect2(1232, 56, 548, 74)
	UI.plate(ci, bank, UI.PLUM, {"r": 20, "inset": UI.PLUM_3, "seed": 8, "shine": false}); var bx := bank.position.x + 40
	for k in Economy.KEYS:
		Glyphs.draw(ci, k, Vector2(bx, 90), 42, UI.RES_COLOR[k], 4); UI.text(ci, Vector2(bx + 28, 91), UI.commas(Economy.bank[k]), 29, UI.CREAM, 0, UI.black); bx += 176 if k == "usd" else 122
	# Right: the counter
	UI.plate(ci, Rect2(1216, 148, 610, 884), UI.CREAM, {"r": 34, "lip": 16.0, "ink": 8.0, "wonk": 4.0, "seed": 9, "inset": UI.RED, "inset_gap": 13.0, "inset_w": 4.0, "shine": false})
	if _sel == null: return
	var c := Vector2(1521, 292); var tier := DB.weapon(_sel.id).tier if _sel.kind == "weapon" else 1
	for i in 16:
		var a := i * TAU / 16.0 + clock * 0.12
		UI.poly(ci, PackedVector2Array([c, c + Vector2.from_angle(a) * 128, c + Vector2.from_angle(a + TAU / 32.0) * 128]), Color("ffd977"))
	UI.circle(ci, c, 96, Color("ffe49b"))
	if _sel.kind == "gear": Glyphs.draw(ci, _sel.id, c + Vector2(0, -6 + sin(clock * 2.0) * 6.0), 180, [UI.GREEN, UI.GOLD, UI.RED][_sel.level - 1], 9, sin(clock * 1.4) * 0.05)
	elif not _preview.has_model(): UI.icon(ci, _sel.id, Rect2(c - Vector2(100, 100), Vector2(200, 200)))
	var y := 440.0; var nm := _sel.title() + (" " + WeaponData.mark(_sel.mk()) if _sel.mk() > 0 else ""); var fs := 42
	while UI.width(nm, fs, UI.black) > 520: fs -= 2
	UI.text(ci, Vector2(1521, y), nm, fs, UI.INK, 1, UI.black)
	if _sel.mk() > 0: _draw_marks(ci); return
	if _sel.kind == "weapon":
		for i in 5: Glyphs.draw(ci, "star", Vector2(1521 + (i - 2) * 32, y + 40), 28, UI.GOLD if i < tier else UI.CREAM_2, 3)
	var desc: String = DB.weapon(_sel.id).desc if _sel.kind == "weapon" else (DB.gadgets[_sel.id].desc if _sel.kind == "gadget" else DB.gear_item(_sel.id, _sel.level).desc)
	# Long ones take two lines, split near the middle.
	var dy := y + (78.0 if _sel.kind == "weapon" else 56.0); var ds := 23 if desc.length() < 46 else 20
	if UI.width(desc, ds) > 540.0:
		var cut := desc.rfind(" ", desc.length() / 2 + 4); ds = 20
		while maxf(UI.width(desc.left(cut), ds), UI.width(desc.substr(cut + 1), ds)) > 540.0 and ds > 14: ds -= 1
		UI.text(ci, Vector2(1521, dy - 12), desc.left(cut), ds, UI.PLUM_3, 1); UI.text(ci, Vector2(1521, dy + 13), desc.substr(cut + 1), ds, UI.PLUM_3, 1)
	else: UI.text(ci, Vector2(1521, dy), desc, ds, UI.PLUM_3, 1)
	var st := _stats(); var sy := y + 118
	for i in st.size():
		var r: Array = st[i]; var ry := sy - 2.0 + i * 31.0
		if not _bars.has(r[0]): _bars[r[0]] = 0.0
		UI.text(ci, Vector2(1388, ry), r[0], 21, UI.INK, 2)
		if r[1] < 0.0: UI.text(ci, Vector2(1406, ry), r[2], 22, UI.INK, 0, UI.black); continue
		var bar := Rect2(1406, ry - 8, 264, 16); UI.bar(ci, bar, _bars[r[0]], UI.RED)
		if r[3] >= 0.0:
			var mx := bar.position.x + bar.size.x * float(r[3])
			UI.rr(ci, Rect2(mx - 5, ry - 11, 10, 22), 4, UI.INK); UI.rr(ci, Rect2(mx - 2, ry - 8, 4, 16), 3, UI.CREAM)
		UI.text(ci, Vector2(1744, ry), r[2], 22, UI.INK, 2, UI.black)
		# A long reload is the one number that is better small.
		if r[4] != 0.0: Glyphs.draw(ci, "up", Vector2(1768, ry), 17, UI.GREEN if (r[4] > 0) != (r[0] == "Reload") else UI.RED, 3, 0.0 if r[4] > 0 else PI)
	if st.size() > 0:
		var g := DB.weapon(_sel.id); UI.text(ci, Vector2(1521, sy + st.size() * 31.0 + 4), "White mark: the gun in slot %d" % g.slot, 17, UI.CREAM_3.darkened(0.25), 1)
		UI.text(ci, Vector2(1521, sy + st.size() * 31.0 + 30), "Upgrades:  III %s   V %s" % [g.perk(3).get("name", ""), g.perk(5).get("name", "")], 19, UI.PLUM_3, 1)
	elif _sel.kind == "gadget":
		var g: Dictionary = DB.gadgets[_sel.id]; var facts := []
		if float(g.get("cd", 0)) > 0: facts.append(["clock", "Ready again in %ds" % int(g.cd)])
		if g.has("radius"): facts.append(["portal", "Reaches %dm" % int(g.radius)])
		if g.has("dmg"): facts.append(["bolt", "%d damage" % int(g.dmg)])
		if g.has("dps"): facts.append(["bolt", "%s damage a second" % UI.commas(int(g.dps))])
		if g.has("fix"): facts.append(["hammer", "%d%% of its health per hit" % roundi(BuildSystem.wrench_share(int(Game.player.gear.wrench) if Game.player else 0) * 100.0)])
		if not (g.cost as Dictionary).is_empty(): facts.append(["bag", "Pay once, use all run"])
		for i in facts.size(): Glyphs.draw(ci, facts[i][0], Vector2(1330, y + 118 + i * 52), 40, UI.RED, 4); UI.text(ci, Vector2(1364, y + 118 + i * 52), facts[i][1], 26, UI.INK)
	else:
		for l in 3:
			var it := DB.gear_item(_sel.id, l + 1); var on: bool = Game.player != null and int(Game.player.gear[_sel.id]) > l; var ry := y + 126 + l * 58
			Glyphs.draw(ci, "check" if on else "star", Vector2(1312, ry), 34, UI.GREEN if on else (UI.GOLD if l + 1 == _sel.level else UI.CREAM_2), 3.5)
			UI.text(ci, Vector2(1344, ry - 10), it.name, 23, UI.INK, 0, UI.black); UI.text(ci, Vector2(1344, ry + 14), it.desc, 19, UI.PLUM_3)

## The counter for a gun you own: both signature perks, and today's numbers beside the next level's.
func _draw_marks(ci: RID) -> void:
	var g := DB.weapon(_sel.id); var lv := _sel.mk(); var beat := 0.5 + 0.5 * sin(clock * 5.0)
	for k in 2:
		var at: int = [3, 5][k]; var p := g.perk(at); var on := lv >= at; var y := 496.0 + k * 58.0
		UI.rr(ci, Rect2(1246, y - 17, 550, 49), 12, Color(UI.GREEN, 0.28) if on else Color(UI.CREAM_2, 0.75))
		Glyphs.draw(ci, "check" if on else "lock", Vector2(1272, y + 7), 30, UI.GREEN if on else UI.CREAM_3, 3.5)
		UI.text(ci, Vector2(1298, y - 3), p.get("name", ""), 23, UI.INK, 0, UI.black); UI.text(ci, Vector2(1784, y - 3), WeaponData.mark(at), 19, UI.PLUM_3, 2, UI.black)
		var t: String = p.get("text", ""); var fs := 19
		while UI.width(t, fs) > 486: fs -= 1
		UI.text(ci, Vector2(1298, y + 19), t, fs, UI.PLUM_3)
	var st := _stats()
	for i in st.size():
		var r: Array = st[i]; var y := 630.0 + i * 30.0; var better: bool = r[4] < 0.0 if r[0] != "Reload" else r[4] > 0.0
		if not _bars.has(r[0]): _bars[r[0]] = 0.0
		UI.text(ci, Vector2(1372, y), r[0], 21, UI.INK, 2)
		if r[1] < 0.0:
			UI.text(ci, Vector2(1390, y), r[2], 21, UI.INK, 0, UI.black)
			if r[5] != "": Glyphs.draw(ci, "up", Vector2(1410 + UI.width(r[2], 21, UI.black), y), 17, UI.GREEN, 3, PI * 0.5); UI.text(ci, Vector2(1426 + UI.width(r[2], 21, UI.black), y), r[5], 21, UI.GREEN_2, 0, UI.black)
			continue
		var bar := Rect2(1390, y - 8, 200, 16)
		UI.bar(ci, bar, _bars[r[0]], UI.RED, r[3] if better and r[0] != "Reload" else 0.0, UI.GREEN)
		UI.text(ci, Vector2(1676, y), r[2], 21, UI.INK if r[5] != "" else UI.PLUM_3, 2, UI.black)
		if r[5] != "" and better: Glyphs.draw(ci, "up", Vector2(1698, y), 17, UI.GREEN, 3, PI * 0.5); UI.text(ci, Vector2(1786, y), r[5], 22, UI.GREEN_2, 2, UI.black)
	# The button breathes while the bank can pay for it.
	if _up.visible and not _up.disabled and Economy.can_afford(_up.cost): UI.rr(ci, Rect2(_up.position, _up.size - Vector2(0, 4)).grow(9.0 + beat * 5.0), 30, Color(UI.GOLD, 0.30 + 0.25 * beat))

func _draw_over() -> void:
	var ci := _over.get_canvas_item()
	if _up.visible and not _up.disabled: UI.keycap(ci, Vector2(_up.position.x + _up.size.x - 14, _up.position.y + 4), "X" if Pad.active else "U", 34, 1)
	if _stamp > 1.5: return
	# Slams in too big, settles, fades. Sparks fly from under it.
	var a := 1.0 - smoothstep(1.05, 1.5, _stamp); var s := 1.0 + 1.6 * exp(-_stamp * 16.0) - 0.12 * exp(-_stamp * 5.0) * sin(_stamp * 26.0); var c := Vector2(1521, 296)
	var col := DB.weapon(_sel.id).glow if _sel and _stamp_mk >= 3 else UI.GOLD
	for i in 14:
		var d := Vector2.from_angle(i * TAU / 14.0 + 0.2); var far := (1.0 - exp(-_stamp * 5.0)) * (190.0 + 50.0 * (i % 3))
		Glyphs.draw(ci, "star", c + d * far * Vector2(1.25, 0.8), 34.0 * (1.0 - _stamp / 1.5), Color(col if i % 2 else UI.CREAM, a), 3.0, _stamp * 4.0 + i)
	UI.tilt(ci, Transform2D(-0.10, Vector2(s, s), 0.0, c))
	UI.title(ci, Vector2.ZERO, WeaponData.mark(_stamp_mk).to_upper(), 104, Color(col, a), 1)
	if _sel and _stamp_mk in [3, 5]: UI.text(ci, Vector2(0, 74), DB.weapon(_sel.id).perk(_stamp_mk).get("name", ""), 36, Color(UI.CREAM, a), 1, UI.black, 7, Color(UI.INK, a))
	UI.tilt(ci)
