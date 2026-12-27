class_name BoonScreen extends HudPart
## Three small boon cards in a row over the hotbar. The fight goes on, so they stay under the crosshair and say one thing
## each: the cards come up by themselves, then fold into a small badge and wait. Holding one key brings them back, and with
## it held 1, 2 and 3 pick a card instead of a weapon.
## On a controller that key is the scoreboard button and the cards are left, up and right on the D-pad.
const CARD := Vector2(300, 90)
const GAP := 10.0
const ROW := CARD.x * 3.0 + GAP * 2.0
## Seconds the cards stay up on their own.
const PEEK := 9.0
const SLOTS: Array[String] = ["slot_1", "slot_2", "slot_3"]
const PAD: Array[int] = [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT]
const PAD_KEYS: Array[String] = ["D-pad left", "D-pad up", "D-pad right"]
const RARITY := {"common": ["Common", Color("#4fae4a")], "rare": ["Rare", Color("#3f8fd6")], "epic": ["Epic", Color("#e8423a")]}
const TINT := {"guns": Color("#ffc93c"), "turrets": Color("#6cc3ff"), "traps": Color("#ff7a5c"), "walls": Color("#e0a35c"), "soldiers": Color("#8fd46a"), "zombies": Color("#a9d65a"),
	"siren": Color("#ff6a5a"), "money": Color("#ffc93c"), "you": Color("#fff1d0"), "dawn": Color("#ffd75a"), "trade": Color("#ff8f4a")}

## What is drawn: the offer, or the one just decided while it says goodbye.
var _cards: Array[String] = []
var _up := Vector2.ZERO
var _badge := Vector2.ZERO
var _hot: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _peek := 0.0
var _won := -1
var _won_t := 0.0
var _grade := 1
## Room for the line about going home, which stands in the same place. See HudOutside.
var _lift := 0.0

func _ready() -> void: _link.call_deferred()
func _link() -> void:
	if Game.boons == null: return
	Game.boons.offered.connect(_on_offer); Game.boons.taken_changed.connect(_on_taken)
	if not Game.boons.offer.is_empty(): _on_offer()
## New cards for old: the old ones drop away one after another, then the new ones fly in.
const SWAP_OUT := 0.32
const SWAP_IN := 0.42
const SWAP_GAP := 0.08
var _old: Array[String] = []
var _swap := 9.0
var _offer_n := -1
func _swap_len() -> float: return SWAP_OUT + SWAP_IN + SWAP_GAP * 4.0
## Where card i is during that, in the row's own units. old: the one that leaves.
func _fly(i: int, old: bool) -> Transform2D:
	var mid := Vector2(i * (CARD.x + GAP), 0.0) + CARD * 0.5; var t := _swap - i * SWAP_GAP; var side := float(i - 1); var off := Vector2.ZERO; var turn := 0.0; var z := 1.0
	if old: var a := clampf(t / SWAP_OUT, 0.0, 1.0); var e := a * a; off = Vector2(side * 90.0 * e, 330.0 * e - 46.0 * sin(a * PI)); turn = (side * 0.5 + 0.12) * e; z = 1.0 - 0.25 * e
	else: var a := clampf((t - SWAP_OUT) / SWAP_IN, 0.0, 1.0); var e := 1.0 + 2.2 * pow(a - 1.0, 3.0) + 1.2 * pow(a - 1.0, 2.0); off = Vector2(side * 60.0 * (1.0 - e), 330.0 * (1.0 - e)); turn = -side * 0.4 * (1.0 - e); z = 0.75 + 0.25 * e
	return Transform2D(turn, Vector2(z, z), 0.0, mid + off) * Transform2D(0.0, -mid)
func _on_offer() -> void:
	if Game.boons.rerolled and Game.boons.offer_n == _offer_n and not _cards.is_empty(): _old = _cards.duplicate(); _swap = 0.0; Audio.ui(&"ui_slider")
	else: _old.clear(); _swap = 9.0
	_offer_n = Game.boons.offer_n; _cards.assign(Game.boons.offer); _grade = Boons.grade_of(Game.boons.offer_n); _peek = PEEK; _won = -1
func _on_taken(id: String) -> void: _won = _cards.find(id); _won_t = 0.9

## Is there something to pick, and nothing in the way?
static func waiting() -> bool: return Game.boons != null and not Game.boons.offer.is_empty() and GameState.active() and Game.hud != null and not Game.hud.any_open() and Game.player != null
## The scoreboard button belongs to the cards while they wait.
static func on_pad() -> bool: return Pad.active and (waiting() or StatScreen.waiting())
static func held() -> bool: return Input.is_action_pressed("scoreboard" if Pad.active else "boons")

func _input(e: InputEvent) -> void:
	if not waiting() or not held() or not e.is_pressed() or e.is_echo(): return
	var k := -1; var again := false
	if e is InputEventJoypadButton: k = PAD.find(e.button_index); again = e.button_index == JOY_BUTTON_DPAD_DOWN
	elif e is InputEventKey or e is InputEventMouseButton:
		for i in SLOTS.size(): if e.is_action(SLOTS[i]): k = i
		again = k < 0 and e.is_action("slot_4")
	if k < 0 and not again: return
	get_viewport().set_input_as_handled(); Game.player.eat(e)
	var b := Game.boons
	if again: Net.send_cmd(&"boons", &"cmd_reroll", [b.offer_n])
	else:
		_hot[k].y += 7.0; Audio.ui(&"ui_click"); Pad.rumble(0.4, 0.2, 0.08)
		Net.send_cmd(&"boons", &"cmd_pick", [b.offer_n, k])

func _process(dt: float) -> void:
	clock += dt; _peek -= dt; _won_t -= dt; _swap = minf(9.0, _swap + dt)
	var b := Game.boons
	if b == null: visible = false; return
	var open := waiting(); var crew := open and b.voters().size() > 1
	# Whoever is building looks at the middle of the screen: there the badge has to do until they ask.
	var up := (open and (held() or ((_peek > 0.0 or crew) and not Game.player.build_mode))) or (_won_t > 0.0 and _won >= 0 and _up.x > 0.1)
	_up = UI.spring(_up, 1.0 if up else 0.0, dt, 240, 21)
	_badge = UI.spring(_badge, 1.0 if open and not up else 0.0, dt, 260, 18)
	for i in 3: _hot[i] = UI.spring(_hot[i], 1.0 if (b.votes.get(Net.my_id(), -1) == i and open) or (_won == i and _won_t > 0.0) else 0.0, dt, 300, 17)
	_lift = move_toward(_lift, 1.0 if Game.hud.outside.says() else 0.0, dt * 5.0)
	visible = _up.x > 0.02 or _badge.x > 0.02
	if visible: paint(dt, 60.0 if absf(_up.y) > 0.05 or absf(_badge.y) > 0.05 or _won_t > 0.0 or _swap < _swap_len() else 20.0)

func _draw() -> void:
	var ci := get_canvas_item(); var b := Game.boons
	if b == null or _cards.is_empty(): return
	if _up.x > 0.02: _draw_row(ci, b)
	if _badge.x > 0.02: _draw_badge(ci, b)

## Where the row stands: its top left corner and how large it is drawn. It grows with the HUD as far as the map lets it,
## and never shrinks: small cards are read from the first glance or not at all.
func spot() -> Transform2D:
	var hud := Game.hud; var building := Game.player != null and Game.player.build_mode
	var z := clampf(minf(HUD.zoom / HUD.NORMAL, (size.x - 2.0 * (330.0 * hud._br.scale.x + 16.0)) / ROW), 1.0, 1.3)
	var foot := size.y - lerpf(166.0 * hud._bc.scale.x, 302.0 * HUD.zoom, _lift)
	# As wide as this it would stand on the purse.
	if (size.x - ROW * z) * 0.5 < 596.0 * hud._bl.scale.x: foot = minf(foot, size.y - 204.0 * hud._bl.scale.x)
	if building:
		# Over the tray. With a large HUD the tray reaches the middle: then over the crosshair.
		foot = hud.build_bar.card_top() - 14.0
		if foot - (CARD.y + 40.0) * z < size.y * 0.5 + 30.0: foot = size.y * 0.5 - 48.0; z = 1.0
	return Transform2D(0.0, Vector2(z, z), 0.0, Vector2((size.x - ROW * z) * 0.5, foot - CARD.y * z))

func _draw_row(ci: RID, b: Boons) -> void:
	var at := spot(); at.origin.y += (1.0 - _up.x) * (size.y - at.origin.y + 60.0); UI.tilt(ci, at)
	var crew := b.voters().size() > 1; var over := b.offer.is_empty()
	if not over:
		# What to press, in one line.
		var w := UI.rich(ci, Vector2(4, -21), ("Vote: hold [%s] and press" if crew else "Pick one: hold [%s] and press") % ("scoreboard" if Pad.active else "boons"), 22, UI.CREAM, 0, 5)
		if crew: UI.text(ci, Vector2(w + 26, -21), "%d s" % ceili(maxf(0.0, Boons.VOTE - b.offer_t)) if b.offer_t < Boons.VOTE else "Waiting for a vote", 22, UI.GOLD, 0, UI.black, 5)
		if not b.rerolled:
			var rx := ROW - 4.0; rx -= UI.cost(ci, Vector2(rx, -21), {"usd": Boons.reroll_price(b.offer_n)}, 21, UI.CREAM, 2) + 10.0
			rx -= UI.text(ci, Vector2(rx, -21), "New cards", 22, UI.CREAM, 2, null, 5) + 10.0
			UI.keycap(ci, Vector2(rx, -21), "D-pad down" if Pad.active else Settings.key_text("slot_4"), 30.0, 2)
	if _swap < _swap_len():
		for i in _old.size(): if _swap - i * SWAP_GAP < SWAP_OUT: UI.tilt(ci, at * _fly(i, true)); _draw_card(ci, Rect2(Vector2(i * (CARD.x + GAP), 0.0), CARD), _old[i], 0.0, i, true)
	for i in _cards.size():
		if _swap < _swap_len():
			if _swap - i * SWAP_GAP < SWAP_OUT: continue
			UI.tilt(ci, at * _fly(i, false))
		var lift := _hot[i].x; var r := Rect2(Vector2(i * (CARD.x + GAP), -lift * 9.0), CARD)
		if over and i != _won: r.position.y += (0.9 - _won_t) * 500.0
		_draw_card(ci, r, _cards[i], lift, i, over)
		var n := 0
		for p: int in b.votes:
			if not crew or b.votes[p] != i or not Net.roster.has(p): continue
			Glyphs.draw(ci, "bean", Vector2(r.end.x - 20 - n * 30, r.end.y), 34, PlayerController.HAND_COLORS[posmod(int(Net.roster[p].color), PlayerController.HAND_COLORS.size())], 3.5); n += 1
	UI.tilt(ci)

func _draw_card(ci: RID, r: Rect2, id: String, lift: float, i: int, over: bool) -> void:
	var d := Boons.by_id[id]; var col: Color = RARITY[d.rarity][1]
	UI.plate(ci, r, UI.CREAM, {"r": 18, "lip": 6.0, "ink": 5.0, "inset": col, "inset_gap": 5.0, "inset_w": 3.5, "wonk": 1.5, "seed": 60 + i, "shine": false, "lip_color": UI.GOLD if lift > 0.4 else UI.dark(UI.CREAM)})
	pin_at(ci, id, r.position + Vector2(39, 40), 56.0, 0.06 * sin(clock * 2.0 + i), _grade)
	var x := 75.0; var key := PAD_KEYS[i] if Pad.active else Settings.key_text(SLOTS[i]); var kw := 0.0
	if not over: kw = UI.keycap(ci, r.position + Vector2(CARD.x - 11, 23), key, 28.0, 2) + 6.0
	var fs := 23
	while fs > 13 and UI.width(d.name, fs, UI.black) > CARD.x - x - 12.0 - kw: fs -= 1
	UI.text(ci, r.position + Vector2(x, 22), d.name, fs, UI.INK, 0, UI.black)
	var f := fit(id, _grade)
	for k in f.lines.size(): UI.text(ci, r.position + Vector2(x, MID + (k - (f.lines.size() - 1) * 0.5) * f.gap), f.lines[k], f.size, UI.PLUM_3)

## The words of a card, never wider or taller than their place on it: letters shrink until they are in. {lines, size, gap}
const MID := 58.0
const TEXT := Vector2(CARD.x - 75.0 - 16.0, 50.0)
static func fit(id: String, grade: int) -> Dictionary:
	var t := Boons.text(id, grade); var ts := 20; var lines := UI.rich_lines(t, ts, TEXT.x)
	while ts > 11 and (lines.size() * (ts + 1.0) > TEXT.y or Array(lines).any(func(q: String) -> bool: return UI.width(q, ts) > TEXT.x)): ts -= 1; lines = UI.rich_lines(t, ts, TEXT.x)
	return {"lines": lines, "size": ts, "gap": ts + 1.0}

func _draw_badge(ci: RID, b: Boons) -> void:
	var building := Game.player != null and Game.player.build_mode
	var w := 178.0 if not Pad.active and Boons.AFK - minf(b.offer_t, b._still) >= 10.0 else 224.0; var z := Game.hud.zoom; var at := Vector2.ZERO
	# Right beside the weapon cards, at their size. While building it moves above the tray.
	UI.tilt(ci, Transform2D(0.0, Vector2(z, z), 0.0, Vector2(Game.hud._bc.position.x + 226.0 * z, size.y - (570.0 if building else 74.0) * z + (1.0 - _badge.x) * 200.0)))
	var nod := 1.0 + 0.04 * maxf(0.0, sin(clock * 2.4))
	UI.plate(ci, Rect2(at, Vector2(w, 56)), UI.GOLD, {"r": 16, "lip": 6.0, "ink": 5.0, "inset": UI.CREAM, "inset_w": 2.0, "seed": 66})
	Glyphs.draw(ci, "star", at + Vector2(30, 25), 34.0 * nod, UI.RED, 4.0, 0.12 * sin(clock * 2.4))
	var left := Boons.AFK - minf(b.offer_t, b._still)
	if left < 10.0: UI.text(ci, at + Vector2(56, 26), "Picks in %d s" % maxi(1, ceili(left)), 20, UI.INK, 0, UI.black)
	else: UI.rich(ci, at + Vector2(56, 26), "[%s] Pick a boon" % ("scoreboard" if Pad.active else "boons") if Pad.active else "[boons]  Boon", 20, UI.INK)
	UI.tilt(ci)

# ---------------------------------------------------------------- icons, also for the pause menu and the end cards

## One boon as an enamel pin: its rarity around, its symbol inside, a small mark that says what about it, and its grade.
static func pin_at(ci: RID, id: String, c: Vector2, d: float, rot := 0.0, grade := 0) -> void:
	var b: Dictionary = Boons.by_id.get(id, {})
	if b.is_empty(): return
	var col: Color = RARITY[b.rarity][1]; var tint: Color = TINT.get(b.cat, UI.CREAM)
	UI.rr(ci, Rect2(c.x - d * 0.5, c.y - d * 0.44, d, d), d * 0.5, UI.INK)
	UI.rr(ci, Rect2(c.x - d * 0.5, c.y - d * 0.5, d, d), d * 0.5, UI.INK)
	UI.rr(ci, Rect2(c.x - d * 0.46, c.y - d * 0.46, d * 0.92, d * 0.92), d * 0.46, col)
	UI.rr(ci, Rect2(c.x - d * 0.38, c.y - d * 0.38, d * 0.76, d * 0.76), d * 0.38, UI.PLUM_2)
	Glyphs.draw(ci, b.icon, c, d * 0.54, tint, maxf(1.5, d * 0.035), rot)
	if b.has("mark"): Glyphs.draw(ci, b.mark, c + Vector2(d, d) * 0.33, d * 0.36, UI.CREAM if b.mark != "usd" else UI.GOLD, maxf(1.5, d * 0.05))
	if grade < 1: return
	var h := maxf(17.0, d * 0.36); var w := h * (0.95 + 0.25 * grade)
	var r := Rect2(c + Vector2(-d * 0.56, -d * 0.56), Vector2(w, h))
	UI.plate(ci, r, [Color("a9b7c4"), UI.GOLD, UI.RED][clampi(grade, 1, 3) - 1], {"r": h * 0.32, "lip": h * 0.14, "ink": maxf(2.5, h * 0.15), "wonk": 0.6, "seed": 90 + grade, "shine": false, "shadow": false})
	UI.text(ci, r.get_center() - Vector2(0, h * 0.07), WeaponData.roman(grade), roundi(h * 0.72), UI.INK if grade < 3 else UI.CREAM, 1, UI.black)

## All of them, wrapped into rows no wider than w, the first row at c. One at a time says what it does; the mouse chooses, or time does.
## grades: one for each of them. Records from before there were any have none.
static func shelf(ci: RID, list: Array, grades: Array, c: Vector2, w: float, t: float, col := UI.INK, mouse := Vector2.INF, d := 54.0) -> void:
	if list.is_empty(): return
	var step := d + 10.0; var per := clampi(int(w / step), 1, list.size()); var on := int(t / 3.0) % list.size()
	var spot := func(i: int) -> Vector2:
		var n := mini(per, list.size() - i / per * per)
		return c + Vector2((i % per - (n - 1) * 0.5) * step, i / per * step)
	for i in list.size(): if (spot.call(i) as Vector2).distance_to(mouse) < step * 0.5: on = i
	var g := func(i: int) -> int: return int(grades[i]) if i < grades.size() else 1
	# Grade I is what a card is: only the better ones wear a tag.
	for i in list.size(): pin_at(ci, list[i], spot.call(i), d * (1.16 if i == on else 1.0), 0.0, g.call(i) if g.call(i) > 1 else 0)
	var b: Dictionary = Boons.by_id.get(list[on], {})
	if not b.is_empty(): UI.para(ci, c + Vector2(-w * 0.5, ((list.size() - 1) / per + 0.5) * step + 6.0), "%s: %s" % [Boons.title(list[on], g.call(on)), Boons.text(list[on], g.call(on))], w, 22, col, null, HORIZONTAL_ALIGNMENT_CENTER)
