class_name InspectCard extends HudPart
## Shown while aiming at a building with the wrench out or in build mode.
var _b: Building; var _s := Vector2.ZERO; var _t := 0.0
func _process(dt: float) -> void:
	clock += dt; _t -= dt
	var p := Game.player
	if _t <= 0.0:
		_t = 0.1
		var b: Building = null
		if p and p.can_act() and not p.ui_open and (p.build_mode or (p.weapons and p.weapons.current_id() == "wrench")): b = p.aimed_building(p.BUILD_REACH if p.build_mode else 8.0)
		if b != null: _b = b; set_meta("on", true)
		else: set_meta("on", false)
	if not is_instance_valid(_b): _b = null
	_s = UI.spring(_s, 1.0 if _b and get_meta("on", false) else 0.0, dt, 300, 24)
	visible = _s.x > 0.03 and _b != null
	if visible: queue_redraw()

func _draw() -> void:
	if _b == null or _b.data == null: return
	var ci := get_canvas_item(); var d := _b.data; var x := (1.0 - _s.x) * 460.0; var w := size.x; var up := d.upgrade_cost(_b.level); var sell: Dictionary = Game.build.sell_value(_b) if Game.build else {}
	var h := 236.0 if not d.preplaced or not up.is_empty() else 170.0
	# Guns and traps say what they do now, and what the next level changes.
	var facts: Array = BuildBar.stats(d).filter(func(r: Array) -> bool: return r[0] != "Health") if d.raw.has("turret") or d.kind == "hazard" else []
	var low := h; h += facts.size() * 23.0 + (8.0 if not facts.is_empty() else 0.0)
	UI.plate(ci, Rect2(x, 0, w, h), UI.PLUM, {"r": 24, "inset": UI.GOLD, "wonk": 3.0, "seed": 71, "shine": false})
	UI.rr(ci, Rect2(x + 18, 18, 96, 92), 14, UI.PLUM_2); UI.icon(ci, d.id, Rect2(x + 20, 18, 92, 90))
	UI.text(ci, Vector2(x + 128, 38), d.name, 26 if d.name.length() < 19 else 22, UI.CREAM, 0, UI.black)
	if _b.level > d.max_level(): UI.text(ci, Vector2(x + 140 + d.max_level() * 27, 68), "+%d" % (_b.level - d.max_level()), 24, UI.GOLD, 0, UI.black)
	for i in d.max_level():
		Glyphs.draw(ci, "star", Vector2(x + 140 + i * 27, 68), 25, UI.GOLD if i < _b.level else UI.PLUM_3, 3)
	for k in facts.size():
		var v: Array = facts[k][1]; var fy := low + 2.0 + k * 23.0; var now: String = v[clampi(_b.level - 1, 0, v.size() - 1)]; var then: String = v[clampi(_b.level, 0, v.size() - 1)]
		UI.text(ci, Vector2(x + 24, fy), facts[k][0], 19, UI.MUTE)
		var nw := UI.text(ci, Vector2(x + 172, fy), now, 20, UI.CREAM, 0, UI.black)
		if then != now: UI.text(ci, Vector2(x + 184 + nw, fy), "then " + then, 19, UI.GREEN, 0, UI.black)
	var f := _b.hp / _b.max_hp()
	UI.bar(ci, Rect2(x + 134, 90, w - 162, 18), f, UI.GREEN if f > 0.6 else (UI.GOLD if f > 0.3 else UI.RED))
	UI.text(ci, Vector2(x + 134 + (w - 162) * 0.5, 99), ("%s / %s" % [UI.commas(ceili(_b.hp)), UI.commas(int(_b.max_hp()))] if _b.data.id != "town_hall" else "%d%%" % ceili(f * 100.0)), 18, UI.CREAM, 1, UI.black, 4)
	var wrench := Game.player != null and not Game.player.build_mode; var hold := "Hold " if Pad.active else ""; var quiet := wrench and Pad.active
	var a := "" if up.is_empty() else hold + "[interact] Upgrade" if wrench else "[build_upgrade] Upgrade"
	var c := "" if d.preplaced else "Sell value" if quiet else "Hold [sell] Sell"
	if not prices.is_empty(): up = prices; sell = prices
	# Late prices need a line of their own, below the words.
	var room := w - 48.0; var wide := (a != "" and _words(a, 23) + 16.0 + price_width(up, 20) > room) or (c != "" and _words(c, 23) + 16.0 + price_width(sell, 20) > room)
	lines.clear()
	for k in 2:
		var t: String = [a, c][k]; var sum: Dictionary = [up, sell][k]; var col := UI.MUTE if k == 1 and quiet else UI.CREAM
		if t == "":
			if k == 0: UI.text(ci, Vector2(x + 24, 144), "Top level" if d.max_level() > 1 else "No upgrades", 23, UI.MUTE)
			elif low > 200: UI.rich(ci, Vector2(x + 24, 192), "Hold [fire] to repair", 23, UI.MUTE)
			continue
		var ts := 18 if wide else 23; var y := (130.0 if wide else 144.0) + k * (52.0 if wide else 48.0); var py := y + (25.0 if wide else 0.0)
		var tw := UI.rich(ci, Vector2(x + 24, y), t, ts, col); var ps := 22
		while ps > 13 and price_width(sum, ps) > (room if wide else room - tw - 16.0): ps -= 1
		UI.cost(ci, Vector2(x + w - 24, py), sum, ps, UI.CREAM, 2, k == 0)
		var pw := price_width(sum, ps)
		lines.append({"words": Rect2(x + 24, y - ts * 0.6, tw, ts * 1.2), "price": Rect2(x + w - 24 - pw, py - ps * 0.6, pw, ps * 1.2), "size": ps})

## Stands in for the real prices, for tests and pictures.
var prices := {}
## Where the words and prices were drawn last: {words: Rect2, price: Rect2, size: int} per order.
var lines: Array[Dictionary] = []
static func _words(t: String, size: int) -> float: return UI.rich(RID(), Vector2.ZERO, t, size, Color.TRANSPARENT)
## As wide as UI.cost draws it.
static func price_width(c: Dictionary, size: int) -> float:
	var out := 0.0
	for k in Economy.KEYS: if int(c.get(k, 0)) > 0: out += size * 1.6 + 3.0 + UI.width(UI._amt(c[k]), size, UI.black)
	return out - size * 0.45 if out > 0.0 else UI.width("Free", size, UI.black)
