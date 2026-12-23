class_name HudVitals extends HudPart
## Bottom left: bank with gain pops, health, armor and stamina.
var _shown := {"usd": 0.0, "scr": 0.0, "cor": 0.0, "hrt": 0.0}
var _gain := {}; var _gain_t := {}; var _bump := {"usd": 0.0, "scr": 0.0, "cor": 0.0, "hrt": 0.0}
var _pops: Array[Dictionary] = []
var _hp := 1.0; var _ghost := 1.0; var _flash := 0.0
## Fresh legs need no bar: it goes a moment after it is full.
var _fresh := 9.0

## Room each number takes at full size. It grows at once and gives way only after HOLD quiet seconds,
## so 999.9K and 1.00M taking turns do not make the whole purse breathe.
const HOLD := 4.0
var _wide := {"usd": 0.0, "scr": 0.0, "cor": 0.0, "hrt": 0.0}; var _wide_t := {"usd": 0.0, "scr": 0.0, "cor": 0.0, "hrt": 0.0}
static func _full(k: String) -> int: return 32 if k == "usd" else 26
func _measure(dt: float) -> void:
	for k in Economy.KEYS:
		var w := UI.width(UI.steady(_short(k, int(_shown[k]))), _full(k), UI.black); _wide_t[k] -= dt
		if w >= _wide[k] - 0.5: _wide[k] = maxf(w, _wide[k]); _wide_t[k] = HOLD
		elif _wide_t[k] <= 0.0: _wide[k] = w; _wide_t[k] = HOLD

func _ready() -> void:
	for k in Economy.KEYS: _shown[k] = float(Economy.bank[k])
	_measure(0.0)
	Economy.earned.connect(_on_earned)

const WIDE := {"usd": 36.0, "scr": 214.0, "cor": 328.0, "hrt": 442.0}
static func _short(k: String, v: int) -> String: return (Economy.short(v) if k == "usd" else "%.1fK" % (v / 1000.0) if v < 10000 else "%dK" % (v / 1000)) if v >= 100000 or (k != "usd" and v >= 1000) else UI.commas(v)
## The purse moves together while the build tray, or a big hotbar, needs its right end: {w, x: per resource, small: how much smaller, end}
func purse() -> Dictionary:
	var bar := Game.hud.build_bar if Game.hud else null; var out := {"w": 560.0, "x": WIDE, "small": 0, "end": 0.0}
	var z := maxf(0.01, get_global_transform().get_scale().x); var hot := Game.hud.hotbar if Game.hud else null; var b := clampf(bar._s.x, 0.0, 1.0) if bar else 0.0
	var beside := (hot.global_position.x + 32.0 * hot.get_global_transform().get_scale().x - global_position.x) / z - 10.0 if hot else 560.0
	var room := lerpf(beside, (bar.tray_left() - global_position.x) / z - 10.0, b) if bar else 560.0
	var n := 0.0 if room >= 560.0 else 1.0 if beside < 560.0 else b; var at := {}
	while true:
		var x := 30.0
		for k in Economy.KEYS: at[k] = lerpf(WIDE[k], x, n); out.end = at[k] + 24.0 + _wide[k] * float(_full(k) - out.small) / _full(k); x += out.end - at[k] + 28.0
		if n == 0.0 or out.end <= room - 14.0 or out.small >= 12: break
		out.small += 1
	out.x = at; out.w = lerpf(560.0, room, n)
	# Early on the purse is only as long as what is in it.
	var u := Game.hud.show_ if Game.hud else null
	if u and u.k("hrt") < 1.0:
		var end := 0.0
		for k in Economy.KEYS:
			var s := 1.0 if k == "usd" else clampf(u.k(k), 0.0, 1.0)
			if s > 0.0: end = lerpf(end, at[k] + 24.0 + _wide[k] * float(_full(k) - out.small) / _full(k) + 26.0, s)
		out.w = minf(out.w, end)
	return out

func _on_earned(res: String, n: int) -> void: _gain[res] = _gain.get(res, 0) + n

func _process(dt: float) -> void:
	clock += dt
	for k in Economy.KEYS:
		_shown[k] = Economy.bank[k] if absf(Economy.bank[k] - _shown[k]) < 0.6 else lerpf(_shown[k], Economy.bank[k], 1.0 - exp(-dt * 10.0))
		_bump[k] = maxf(0.0, _bump[k] - dt * 4.0); _gain_t[k] = _gain_t.get(k, 0.0) - dt
		# Coins rain in by the hundred: gather them, then pop one number.
		if _gain.get(k, 0) > 0 and _gain_t[k] <= 0.0:
			_pops.append({"k": k, "n": _gain[k], "t": 0.0}); _gain[k] = 0; _gain_t[k] = 0.45; _bump[k] = 1.0
			if _pops.size() > 12: _pops.remove_at(0)
	_measure(dt)
	for p in _pops: p.t += dt
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p.t < 0.9)
	var pl := Game.player
	if pl:
		var f := pl.hp / maxf(1.0, pl.max_hp)
		if f < _hp - 0.002: _flash = 1.0
		_hp = f; _ghost = maxf(f, move_toward(_ghost, f, dt * 0.35))
	_flash = maxf(0, _flash - dt * 4.0); _fresh = _fresh + dt if pl == null or pl.stamina > 0.995 else 0.0
	paint(dt, 20.0 if _pops.is_empty() else 40.0)

func _draw() -> void:
	var ci := get_canvas_item(); var h := size.y
	# Bank
	var fit := purse(); var bank := Rect2(0, h - 172, fit.w, 62)
	UI.plate(ci, bank, UI.PLUM, {"r": 22, "inset": UI.PLUM_3, "inset_gap": 6.0, "wonk": 2.5, "seed": 21, "shine": false})
	var xs: Dictionary = fit.x
	for k in Economy.KEYS:
		var p: Vector2 = bank.position + Vector2(xs[k], 27); var b: float = _bump[k]; var s := 1.0 if k == "usd" else Game.hud.show_.k(k)
		if s < 0.5: continue
		Glyphs.draw(ci, k, p - Vector2(0, b * 5.0), (40 + b * 9.0) * s, UI.RES_COLOR[k], 4, sin(b * 6.0) * 0.12)
		var v := int(_shown[k])
		UI.text(ci, p + Vector2(26 if fit.x == WIDE else 24, 0), _short(k, v), (32 if k == "usd" else 26) - fit.small, UI.CREAM.lerp(UI.GOLD, b), 0, UI.black)
	for p in _pops:
		var e: float = 1.0 - pow(1.0 - minf(1.0, p.t / 0.45), 3.0); var a := clampf((0.9 - p.t) * 4.0, 0, 1)
		UI.text(ci, bank.position + Vector2(xs[p.k] + 10, -6 - e * 30.0), "+" + (UI.commas(p.n) if p.n < 10000 else Economy.short(p.n)), 28, Color(UI.RES_COLOR[p.k].lightened(0.2), a), 1, UI.black, 5, Color(UI.INK, a))
	# Health
	var pl := Game.player
	if pl == null: return
	var base: float = DB.gear.base_hp; var low := _hp < 0.35 and not pl.downed
	var bar := Rect2(44, h - 84, 390, 34)
	UI.bar(ci, bar, _hp, UI.RED, _ghost, UI.CREAM)
	if pl.max_hp > base + 1.0 and pl.hp > base:
		# Everything above bean health is armor: steel plate on the end of the bar.
		var a := bar.size.x * base / pl.max_hp; var r := Rect2(bar.position.x + a, bar.position.y, bar.size.x * _hp - a, bar.size.y)
		if r.size.x > 6: UI.rr(ci, r, 8, UI.BLUE_2); UI.rr(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.76)), 7, UI.BLUE)
	if _flash > 0.0: UI.rr(ci, bar, 17, Color(1, 1, 1, _flash * 0.6))
	UI.text(ci, bar.get_center() + Vector2(10, 0), "%d / %d" % [ceili(pl.hp), int(pl.max_hp)], 25, UI.CREAM, 1, UI.black, 5)
	var beat := absf(sin(clock * 6.0)) * 14.0 if low else 0.0
	Glyphs.draw(ci, "heart", Vector2(34, h - 64), 74 + beat, UI.RED, 5, -0.08)
	if int(pl.gear.vest) > 0:
		Glyphs.draw(ci, "shield", Vector2(bar.end.x - 6, h - 66), 54, UI.BLUE, 5)
		UI.text(ci, Vector2(bar.end.x - 6, h - 67), str(pl.gear.vest), 24, UI.CREAM, 1, UI.black, 4)
	# Stamina
	var st := Rect2(60, h - 34, 300, 13)
	if _fresh < 1.5: UI.bar(ci, st, pl.stamina, UI.CREAM if pl.stamina > 0.25 else UI.GOLD)
	if int(pl.gear.boots) >= 2:
		var ready: bool = pl.dash_cd <= 0.0
		Glyphs.draw(ci, "boots", Vector2(388, h - 28), 36, UI.GOLD if ready else UI.PLUM_3, 4)
		if ready and not pl.build_mode: UI.keycap(ci, Vector2(410, h - 28), Settings.key_text("dash"), 30)
