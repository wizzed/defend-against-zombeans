class_name BuildBar extends HudPart
## Build hotbar: category tabs on number keys, wheel through the cards, big card with stats per level.
const CARD := Vector2(101, 114)
const HOT := {"range": "Range", "dps": "Damage/s", "rate": "Shots/s"}
var cat := 5
var _lists := {}
var _pick := {}
var _s := Vector2.ZERO
## The small plate that stays while something is being placed.
var _slim := Vector2.ZERO
var _lift := {}
var _moved := Vector2.ZERO

func _ready() -> void:
	for id: String in DB.buildings:
		var b := DB.buildings[id]
		if b.preplaced: continue
		if not _lists.has(b.cat): _lists[b.cat] = []
		_lists[b.cat].append(id)
	for c in _lists: _pick[c] = 0

## Starter buildings are given, not sold. One that was destroyed is on offer until it stands again.
func _offer_lost() -> void:
	if Game.build == null: return
	for id: String in ["armory"]:
		var list: Array = _lists[DB.building(id).cat]; var gone := Game.build.lost_starter(DB.building(id))
		if gone and not id in list: list.append(id)
		elif not gone and id in list:
			list.erase(id); _pick[DB.building(id).cat] = mini(_pick[DB.building(id).cat], list.size() - 1)
			if Game.player.build_id == id: Game.player.select_building(current())

## Where the tray begins on screen. The purse beside it keeps clear of this.
func tray_left() -> float: return global_position.x + (size.x * 0.5 + 52.0 - 498.0) * get_global_transform().get_scale().x

func current() -> String: return _lists[cat][_pick[cat]]
func select_cat(c: int) -> void:
	if not _lists.has(c): return
	# The same number again walks along the row.
	if c == cat and Game.player and Game.player.build_id == current(): _pick[c] = (_pick[c] + 1) % _lists[c].size()
	cat = c; _looked = true; _apply()
func step_cat(d: int) -> void:
	cat = posmod(cat - 1 + d, 8) + 1
	while not _lists.has(cat): cat = posmod(cat - 1 + d, 8) + 1
	_apply()
func step(d: int) -> void: _pick[cat] = posmod(_pick[cat] + d, _lists[cat].size()); _moved.y += d * 90.0; _looked = true; _apply()
func select_id(id: String) -> void:
	for c in _lists:
		var i: int = _lists[c].find(id)
		if i >= 0: cat = c; _pick[c] = i; _apply(); return
func _follow(id: String) -> void:
	for c in _lists:
		var i: int = _lists[c].find(id)
		if i >= 0: cat = c; _pick[c] = i; return
func _apply() -> void:
	Audio.ui(&"ui_slider")
	if Game.player: Game.player.select_building(current())
func opened() -> void:
	if Game.player and Game.player.build_id != "": select_id(Game.player.build_id)
	else: _apply()
	_looked = false

# The overhead view has a free pointer: tabs and cards are buttons there.
## [Rect2, tab or 0, card or -1] as drawn last.
var _hits: Array[Array] = []
var _hover := -1
## With the mouse the menu opens with nothing marked. Pointing at a building tells what it is, a click takes it.
var _looked := false
func _free() -> bool: return Game.player != null and Game.player.picking and not Pad.active
func shown() -> bool: return _looked or not _free()
func _point(i: int) -> void:
	var k: int = _hits[i][2] if i >= 0 and i < _hits.size() else -1
	# On a tab, or away from the shelf, nobody asks about a building. The gaps between two of them (0 is the tray) do not count.
	if k < 0 and i != 0: _looked = false
	if k < 0 or k >= _lists[cat].size() or (_looked and k == _pick[cat]): return
	_looked = true; _pick[cat] = k; Audio.ui(&"ui_slider"); Game.player.select_building(current())
func _hit(at: Vector2) -> int:
	if not visible or _s.x < 0.6: return -1
	var q := get_global_transform_with_canvas().affine_inverse() * at
	for i in range(_hits.size() - 1, -1, -1): if (_hits[i][0] as Rect2).has_point(q): return i
	return -1
## Is the pointer over the bar? Nothing is built behind it.
func covers(at: Vector2) -> bool: return _hit(at) >= 0
func click(at: Vector2) -> bool:
	var i := _hit(at)
	if i < 0: return false
	var c: int = _hits[i][1]; var k: int = _hits[i][2]
	if c > 0 and c != cat and _lists.has(c): cat = c; _apply(); _looked = false
	elif k >= 0 and k < _lists[cat].size(): _pick[cat] = k; _moved.y += 60.0; _apply(); Game.player.picked()
	return true

## Number row and wheel while in build mode. Returns true when the event was ours.
func handle(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and Game.player.picking and not Pad.active:
		if not click(e.position): return false
		# Held and dragged off the menu, the same press must not build anything.
		Game.player.eat(e); return true
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if e.is_action_pressed("build_next"): step(1)
		elif e.is_action_pressed("build_prev"): step(-1)
		elif e.is_action_pressed("tab_next"): step_cat(1)
		elif e.is_action_pressed("tab_prev"): step_cat(-1)
		else: return false
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		var n: int = e.physical_keycode - KEY_0
		if n >= 1 and n <= 8:
			# With the menu away a number brings that shelf back.
			if not Game.player.menu_open(): Game.player.open_menu(); if n == cat: return true
			select_cat(n); return true
		if e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and Game.player.picking and _looked: Game.player.picked(); return true
	for a in [["next_item", 1], ["prev_item", -1]]:
		if e.is_action_pressed(a[0]): step(a[1]); return true
	return false

func _process(dt: float) -> void:
	clock += dt
	var on := Game.player != null and Game.player.menu_open(); var slim := Game.player != null and Game.player.build_mode and not on
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 220, 21); _slim = UI.spring(_slim, 1.0 if slim else 0.0, dt, 220, 21); _moved = UI.spring(_moved, 0.0, dt, 300, 22)
	visible = _s.x > 0.02 or _slim.x > 0.02
	if not visible: return
	if on: _offer_lost()
	var hover := _hit(Game.player.cursor()) if on and Game.player.picking and not Pad.active else -1
	if hover != _hover: _hover = hover; _point(hover); queue_redraw()
	# Something else may pick a building too: the card follows the ghost.
	if on and Game.player.build_id != "" and Game.player.build_id != current(): _follow(Game.player.build_id)
	for id in _lists[cat]: _lift[id] = UI.spring(_lift.get(id, Vector2.ZERO), 1.0 if id == current() and shown() else 0.0, dt, 380, 20)
	paint(dt, 60.0 if absf(_s.y) + absf(_slim.y) + absf(_moved.y) > 0.05 or _lift.values().any(func(l: Vector2) -> bool: return absf(l.y) > 0.05) else 8.0)

func _draw() -> void:
	var ci := get_canvas_item(); var y := size.y + (1.0 - _s.x) * 420.0; var cx := size.x * 0.5 + 52.0
	if _slim.x > 0.02: _draw_slim(ci, Vector2(cx, size.y + (1.0 - _slim.x) * 200.0))
	if _s.x <= 0.02: _hits.clear(); return
	var list: Array = _lists[cat]; var gap := 7.0; _hits = [[Rect2(cx - 498, y - 154, 996, 154), 0, -1]]
	var free := _free()
	# Tabs
	var tw := 122.0; var tx := cx - tw * 4.0
	for c in range(1, 9):
		var on := c == cat; var r := Rect2(tx + (c - 1) * tw + 3, y - 224 - (8 if on else 0), tw - 6, 66); var lit := free and _hover == _hits.size(); _hits.append([r, c, -1])
		UI.soft(ci, r, UI.RED if on else UI.PLUM_3 if lit else UI.PLUM_2, {"a": 0.74, "r": 16, "lip": 6.0, "ink": 4.0, "wonk": 2.0, "seed": 50 + c, "shine": false, "shadow": false})
		if not Pad.active: UI.keycap(ci, r.position + Vector2(17, 9), str(c), 26, 1)
		Glyphs.draw(ci, "cat%d" % c, r.position + Vector2(r.size.x * 0.5, 23), 34, UI.GOLD if on else UI.MUTE, 3)
		UI.text(ci, r.position + Vector2(r.size.x * 0.5, 47), DB.CATEGORIES[c], 18, UI.CREAM if on else UI.MUTE, 1, UI.black)
	if Pad.active: UI.keycap(ci, Vector2(tx - 6, y - 238), Settings.key_text("tab_prev"), 40, 2); UI.keycap(ci, Vector2(tx + tw * 8.0 + 6, y - 238), Settings.key_text("tab_next"), 40)
	# Tray
	UI.soft(ci, Rect2(cx - 498, y - 154, 996, 144), UI.PLUM, {"a": 0.74, "r": 26, "inset": UI.PLUM_3, "wonk": 2.5, "seed": 44, "shine": false})
	var x0 := cx - (list.size() * (CARD.x + gap) - gap) * 0.5
	for i in list.size():
		var id: String = list[i]; var c := price(id); var l: float = _lift.get(id, Vector2.ZERO).x; var ok := Economy.can_afford(c)
		var r := Rect2(x0 + i * (CARD.x + gap), y - 144 - l * 14.0, CARD.x, CARD.y).grow(l * 5.0); var lit := free and _hover == _hits.size(); _hits.append([r, 0, i])
		UI.soft(ci, r, UI.CREAM if l > 0.5 else UI.PLUM_3 if lit else UI.PLUM_2, {"r": 14, "lip": 6.0, "ink": 4.0, "wonk": 2.0, "seed": 90 + i, "inset": UI.GOLD if l > 0.5 else Color.TRANSPARENT, "inset_gap": 5.0, "inset_w": 3.5, "shine": false, "shadow": false})
		UI.icon(ci, id, Rect2(r.position + Vector2(10, 6), Vector2(r.size.x - 20, r.size.y - 44)), Color.WHITE if ok else Color(0.62, 0.52, 0.58, 0.85))
		var usd := int(c.get("usd", 0)); var short := int(Economy.bank.usd) < usd
		var fg := UI.INK if l > 0.5 else UI.CREAM
		UI.cost(ci, Vector2(r.get_center().x, r.end.y - 23), {"usd": usd}, 21, fg, 1)
		if not ok and not short: Glyphs.draw(ci, "lock", r.position + Vector2(r.size.x - 18, 18), 26, UI.GOLD, 3)
	# What walks along the shelf stands left and right of the card. The wheel does without in a very large HUD, where the orders need the room.
	var ch := 46.0 if Pad.active else 32.0
	if Pad.active or HUD.zoom < 1.1: UI.keycap(ci, Vector2(cx - 428, y - 336), Settings.key_text("build_prev" if Pad.active else "prev_item"), ch, 2); UI.keycap(ci, Vector2(cx + 428, y - 336), Settings.key_text("build_next" if Pad.active else "next_item"), ch)
	if shown(): _card(ci, Vector2(cx, y - 246), current())
	else: _top = y - 330.0; _strip(ci, Vector2(cx, y - 273), "Point at a building to see what it does    [fire] Choose it    " + ("" if Pad.active or not Game.player.overhead else "Hold [alt_fire] Turn the view    ") + "[build_mode] Close")

## What one more of these costs now. Coin prices climb with every copy owned.
static func price(id: String) -> Dictionary: return Game.build.price(id) if Game.build else DB.building(id).cost

## Upper edge of the card on screen: the prompt under the crosshair stays above it.
var _top := 28.0
func card_top() -> float: return (get_global_transform() * Vector2(0, _top)).y
## The big card above the tray.
func _card(ci: RID, at: Vector2, id: String) -> void:
	var d := DB.building(id); var rows := brief(d); var w := 760.0; var h := maxf(150.0, 106.0 + rows.size() * 21.0); var r := Rect2(at.x - w * 0.5 + _moved.x, at.y - h, w, h); _top = at.y - h - 50.0; _hits.append([r, 0, -1])
	UI.plate(ci, r, UI.CREAM, {"r": 24, "inset": UI.RED, "wonk": 3.0, "seed": 61, "screws": false, "shine": false})
	UI.rr(ci, Rect2(r.position + Vector2(18, 18), Vector2(116, 112)), 16, UI.CREAM_2)
	UI.icon(ci, id, Rect2(r.position + Vector2(22, 20), Vector2(108, 104)))
	var x := r.position.x + 150; var y := r.position.y
	# A long name makes way for a long price.
	var paid := UI.cost(ci, Vector2(r.end.x - 26, y + 36), price(id), 24, UI.INK, 2); var ns := 32
	while ns > 20 and UI.width(d.name, ns, UI.black) > r.end.x - 26 - paid - 14 - x: ns -= 1
	UI.text(ci, Vector2(x, y + 36), d.name, ns, UI.INK, 0, UI.black)
	# What it does gets a line of its own, across the card: beside the numbers it ran into them.
	var told: String = d.p("desc", ""); var room := r.end.x - 26 - x; var fs := 20
	while fs > 16 and UI.width(told, fs, UI.bold) > room: fs -= 1
	UI.text(ci, Vector2(x, y + 65), told, fs, UI.PLUM_3, 0, UI.bold)
	# Level table: only what this building actually has.
	var tx := r.end.x - 214
	for k in rows.size():
		var ry := y + 94 + k * 21
		UI.text(ci, Vector2(tx - 6, ry), rows[k][0], 18, UI.PLUM_3, 2)
		# Words need the room of all three levels.
		if rows[k][1].size() == 1 and String(rows[k][1][0]).length() > 6: UI.text(ci, Vector2(tx + 12, ry), rows[k][1][0], 18, UI.INK, 0, UI.black); continue
		for l in rows[k][1].size(): UI.text(ci, Vector2(tx + 34 + l * 62, ry), rows[k][1][l], 19 if l > 0 else 21, UI.INK if l == 0 else Color(UI.INK, 0.55), 1, UI.black)
	# The keys stand on a strip of their own above the card: the card is only about the building.
	var keys := _keys(d) if not (Game.player and Game.player.picking) else "[fire] Choose it    " + ("" if Pad.active or not Game.player.overhead else "Hold [alt_fire] Turn the view    ") + "[build_mode] Close"
	_strip(ci, Vector2(at.x + _moved.x, r.position.y - 27.0), keys)

static func _keys(d: BuildingData) -> String:
	var p := Game.player; var shelf := p != null and p.menu_open()
	return ("[fire] Drag a row" if BuildPlan.can_run(d) and d.kind != "gate" else "[fire] Place" + ("" if Pad.active else "    Hold [sprint] Place more")) + "    [rotate_build] Turn    Hold [sell] Sell    " + ("[dash] Done" if Pad.active else ("[alt_fire] Cancel, hold it to turn the view    " if p != null and p.overhead else "") + ("[build_mode] Done" if shelf else "[build_mode] Menu"))
static func _strip(ci: RID, at: Vector2, keys: String) -> void:
	var kw := UI.rich(ci, Vector2.ZERO, keys, 19, Color.TRANSPARENT)
	UI.soft(ci, Rect2(at.x - kw * 0.5 - 20, at.y - 20, kw + 40, 40), UI.PLUM, {"a": 0.74, "r": 18, "lip": 4.0, "ink": 4.0, "wonk": 2.0, "seed": 62, "shine": false, "shadow": false})
	UI.rich(ci, Vector2(at.x, at.y - 1), keys, 19, UI.CREAM, 1)

## While something is placed only its name, its price and the keys stay.
func _draw_slim(ci: RID, at: Vector2) -> void:
	# Nothing in hand: only what one can do.
	if Game.player and Game.player.build_id == "":
		_top = at.y - 116.0; var c0 := Game.player.chosen()
		_strip(ci, Vector2(at.x, at.y - 44.0), ("%s    " % c0.data.name + ("Hold and drag to move    " if BuildSystem.can_carry(c0) else "") + "[build_upgrade] Upgrade    Hold [sell] Sell    " if c0 else "Click a building to select it    ") + "Hold [alt_fire] Turn the view    [build_mode] Menu"); return
	var id := Game.player.build_id if Game.player and Game.player.build_id != "" else current(); var d := DB.building(id); var c := price(id); var fs := 28
	while fs > 18 and UI.width(d.name, fs, UI.black) > 260.0: fs -= 1
	var w := 84.0 + UI.width(d.name, fs, UI.black) + 30.0 + UI.cost(ci, Vector2(-900, -900), c, 26, Color.TRANSPARENT) + 24.0
	var r := Rect2(at.x - w * 0.5, at.y - 86, w, 66); _top = r.position.y - 56.0
	UI.plate(ci, r, UI.CREAM, {"r": 20, "inset": UI.GOLD, "wonk": 2.0, "seed": 63, "shine": false})
	UI.icon(ci, id, Rect2(r.position + Vector2(16, 5), Vector2(54, 54)))
	UI.text(ci, r.position + Vector2(82, 33), d.name, fs, UI.INK, 0, UI.black)
	UI.cost(ci, Vector2(r.end.x - 22, r.position.y + 33), c, 26, UI.INK if Economy.can_afford(c) else UI.RED_2, 2)
	_strip(ci, Vector2(at.x, r.position.y - 27.0), _keys(d))

## The numbers for the card: five rows at most, and nothing wider than its column. The inspect card tells the rest.
const LAST := ["Health per kill", "Ignores armor", "Circle", "Shoots over", "Slow"]
static func brief(d: BuildingData) -> Array:
	var rows := stats(d)
	for name: String in LAST:
		if rows.size() > 5: rows = rows.filter(func(r: Array) -> bool: return r[0] != name)
	for r: Array in rows:
		r[1] = r[1].map(func(v: String) -> String: return v.trim_suffix(",000") + "K" if v.length() > 5 and v.ends_with(",000") else v)
		if r[1].size() > 3: r[1] = ["%s to %s" % [r[1][0], r[1][-1]]]
	return rows.slice(0, 5)

## [[label, [value per level]]...]. Shared with the inspect card.
static func stats(d: BuildingData) -> Array:
	var out: Array = []; var t: Dictionary = d.p("turret", {})
	var put := func(label: String, v: Variant, f := "%s") -> void:
		var a: Array = v if v is Array else [v]
		out.append([label, a.map(func(x: Variant) -> String: return x if x is String else f % (UI.commas(int(x)) if float(x) == floorf(float(x)) else str(x)))])
	var pct := func(v: Variant) -> Variant: return v.map(func(x: float) -> int: return roundi(x * 100)) if v is Array else roundi(float(v) * 100)
	# As hard as it hits now, with the crew's level.
	var grown := func(v: Variant) -> Variant: return v.map(func(x: float) -> float: return roundf(x * Boons.towers())) if v is Array else roundf(float(v) * Boons.towers())
	if not t.is_empty():
		# What a gun is for: how many it hits, how hard each of them, and whom it picks.
		var wide: bool = t.has("aoe") or t.has("cone")
		put.call("Damage/s each" if wide or t.has("pierce") or t.has("chain") else "Damage/s", grown.call(t.dps))
		if t.has("cap"): put.call("Hits up to", t.cap)
		elif t.has("chain"): put.call("Jumps to", t.chain)
		else: put.call("Hits in a row", t.get("pierce", 1))
		if t.has("aoe"): put.call("Blast" if t.fx == "shell" else "Circle", t.aoe, "%sm")
		var far: Array = range(1, t.range.size() + 1 if t.range is Array else 2).map(func(l: int) -> int: return roundi(TurretRig.reach_at(t, l)))
		if t.has("min_range"): put.call("Range", "%d to %dm" % [int(t.min_range), far[0]])
		else: put.call("Range", far, "%sm")
		if t.has("slow"): put.call("Slow", pct.call(t.slow), "%s%%")
		if t.has("ramp"): put.call("When hot", [t.ramp], "x%s")
		if t.has("armor_ignore"): put.call("Ignores armor", pct.call(t.armor_ignore), "%s%%")
		if t.fx != "shell" and d.h < 4.5: put.call("Shoots over", "walls up to %sm" % snappedf(d.h, 0.1))
	if BuildSystem.is_wall(d) or d.kind == "platform": put.call("Height", d.raw.get("heights", d.h), "%sm")
	if d.p("dps", null) is Array and float(d.raw.dps[0]) > 0:
		put.call("Damage/s each", d.raw.dps); put.call("Bites at once", int(d.size.x * d.size.y / 4.0 * HordeManager.BITE))
	if d.raw.has("slows"): put.call("Slow", d.raw.slows.map(func(v: float) -> int: return roundi(v * 100)), "%s%%")
	if d.raw.has("squad"): put.call("Soldiers", d.raw.squad)
	if d.raw.has("drones"): put.call("Drones", d.raw.drones)
	if d.raw.has("heal"): put.call("Repair/s", d.raw.heal)
	if d.raw.has("boost"): put.call("Fire rate", d.raw.boost.map(func(v: float) -> int: return roundi(v * 100)), "+%s%%")
	if d.raw.has("shield"): put.call("Shield", d.raw.shield)
	if d.raw.has("gold"): put.call("Gold/s", d.raw.gold)
	if d.raw.has("pay_bonus"): put.call("Kill pay", d.raw.pay_bonus.map(func(v: float) -> int: return roundi(v * 100)), "+%s%%")
	if d.raw.has("density"): put.call("Lure", d.raw.density.map(func(v: float) -> int: return roundi(v * 100)), "%s%%")
	if d.raw.has("radii"): put.call("Radius", d.raw.radii, "%sm")
	elif d.raw.has("radius") and t.is_empty(): put.call("Radius", d.raw.radius, "%sm")
	if d.raw.has("border"): put.call("Power", roundi(BuildSystem.power_radius(d)), "%sm")
	put.call("Health", d.hp)
	if d.raw.has("wear"): put.call("Health per kill", d.raw.wear)
	return out
