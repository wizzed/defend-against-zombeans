class_name InspectCard extends HudPart
## Shown while aiming at a building with the wrench out or in build mode.
var _b: Building; var _s := Vector2.ZERO; var _t := 0.0
func _process(dt: float) -> void:
	clock += dt; _t -= dt
	var p := Game.player
	if _t <= 0.0:
		_t = 0.1
		var b: Building = null
		if p and p.can_act() and not p.ui_open and (p.build_mode or (p.weapons and p.weapons.current_id() == "wrench")): b = p.chosen() if p.build_mode and p.chosen() else p.aimed_building(p.BUILD_REACH if p.build_mode else 8.0)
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
	# What it does now, and what the next level gives. Guns and traps tell all of it, the others only what gets better.
	var facts := facts_of(d, _b.level, not up.is_empty())
	var low := h; h += facts.size() * 23.0 + (8.0 if not facts.is_empty() else 0.0)
	UI.plate(ci, Rect2(x, 0, w, h), UI.PLUM, {"r": 24, "inset": UI.GOLD, "wonk": 3.0, "seed": 71, "shine": false})
	UI.rr(ci, Rect2(x + 18, 18, 96, 92), 14, UI.PLUM_2); UI.icon(ci, d.id, Rect2(x + 20, 18, 92, 90))
	UI.text(ci, Vector2(x + 128, 38), d.name, 26 if d.name.length() < 19 else 22, UI.CREAM, 0, UI.black)
	if _b.level > d.max_level(): UI.text(ci, Vector2(x + 140 + d.max_level() * 27, 68), "+%d" % (_b.level - d.max_level()), 24, UI.GOLD, 0, UI.black)
	for i in d.max_level():
		Glyphs.draw(ci, "star", Vector2(x + 140 + i * 27, 68), 25, UI.GOLD if i < _b.level else UI.PLUM_3, 3)
	for k in facts.size():
		var fy := low + 2.0 + k * 23.0; var now: String = facts[k][1]; var then: String = facts[k][2]
		var lw := UI.text(ci, Vector2(x + 24, fy), facts[k][0], 19, UI.MUTE); var right := x + w - 24.0; var fs := 20; var full := now if then == "" else now + " > " + then
		while fs > 13 and UI.width(full, fs, UI.black) > w - 60.0 - lw: fs -= 1
		if then != "": right -= UI.text(ci, Vector2(right, fy), " > " + then, fs, UI.GREEN, 2, UI.black)
		UI.text(ci, Vector2(right, fy), now, fs, UI.CREAM, 2, UI.black)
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

## What changes with the level, whatever has it: [key, words, format, times].
const GAINS := [["squad", "Soldiers", "%s", 1.0], ["volley", "Rockets at once", "%s", 1.0], ["volley_dmg", "Rocket damage", "%s", 1.0], ["volley_every", "Barrage every", "%ss", 1.0], ["slam", "Slam damage", "%s", 1.0],
	["drones", "Drones", "%s", 1.0], ["heal", "Repairs per second", "%s", 1.0], ["boost", "Turrets fire faster", "+%s%%", 100.0], ["gold", "Gold per second", "%s", 1.0], ["pay_bonus", "Kills nearby pay", "+%s%%", 100.0],
	["density", "Lures", "%s%%", 100.0], ["bounty", "Kills nearby pay", "+%s%%", 100.0], ["bounty_radii", "Reach", "%sm", 1.0], ["radii", "Reach", "%sm", 1.0], ["shield", "Shield", "%s", 1.0], ["zap", "Burns them, per second", "%s", 1.0], ["nova", "Burst damage", "%s", 1.0],
	["dps", "Damage per second", "%s", 1.0], ["slows", "Slows them by", "%s%%", 100.0], ["saw", "Saw damage", "%s", 1.0], ["saw_every", "Throws a saw every", "%ss", 1.0], ["interval", "Fires every", "%ss", 1.0]]
static func _num(v: float) -> String: return UI.commas(roundi(v)) if v >= 100.0 or is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.1))
## [[words, now, next level or ""]]. more: there is a next level.
static func facts_of(d: BuildingData, l: int, more: bool) -> Array:
	var out := []; var gun: bool = d.raw.has("turret")
	var put := func(words: String, now: String, then: String) -> void: if gun or d.kind == "hazard" or (more and now != then): out.append([words, now, then if more and then != now else ""])
	if gun:
		for r: Array in BuildBar.stats(d): if r[0] != "Health": put.call(r[0], r[1][clampi(l - 1, 0, r[1].size() - 1)], r[1][clampi(l, 0, r[1].size() - 1)])
	else:
		for g: Array in GAINS:
			if not d.raw.has(g[0]) or not d.raw[g[0]] is Array or float(d.lv(g[0], l)) <= 0.0: continue
			put.call(g[1], g[2] % _num(float(d.lv(g[0], l)) * g[3]), g[2] % _num(float(d.lv(g[0], l + 1)) * g[3]))
	match d.kind:
		"core":
			put.call("Village reaches", "%dm" % (28 + int(d.lv("aura", l))), "%dm" % (28 + int(d.lv("aura", l + 1))))
			put.call("Machines repair", "+%d%%" % ((l - 1) * 20), "+%d%%" % (l * 20))
			put.call("Gold earns", "%s%%" % _num(float(d.lv("interest", l)) * 100.0), "%s%% every %ds" % [str(snappedf(float(d.lv("interest", l + 1)) * 100.0, 0.1)), int(BuildPassives.INTEREST_EVERY)])
		"barracks": put.call("Each soldier's strength", "%d%%" % (40 + 60 * l), "%d%%" % (100 + 60 * l))
		"repair": put.call("Rebuilds what fell", "No" if l < 2 else "x%d" % (l - 1), "Yes" if l < 2 else "x%d" % l)
		"dawn": if l < d.max_level(): put.call("Your sun", "Stage %d" % l, "Stage %d of %d" % [l + 1, d.max_level()])
	if d.raw.has("hush"): put.call("They keep away", "%d%%" % [100, 150, 200][clampi(l - 1, 0, 2)], "%d%%" % [100, 150, 200][clampi(l, 0, 2)])
	if more:
		if d.kind == "core": out.append(["Health", "100%", "%d%%" % roundi(d.max_hp(l + 1) / d.max_hp(l) * 100.0)])
		else: out.append(["Health", UI.commas(roundi(d.max_hp(l))), UI.commas(roundi(d.max_hp(l + 1)))])
	return out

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
