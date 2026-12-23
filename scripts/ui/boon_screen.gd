class_name BoonScreen extends HudPart
## Three boon cards over the hotbar. The fight goes on: the cards come up by themselves, then fold into a small badge and
## wait. Holding one key brings them back, and with it held 1, 2 and 3 pick a card instead of a weapon.
## On a controller that key is the scoreboard button and the cards are left, up and right on the D-pad.
const CARD := Vector2(330, 214)
const GAP := 16.0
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

func _ready() -> void: _link.call_deferred()
func _link() -> void:
	if Game.boons == null: return
	Game.boons.offered.connect(_on_offer); Game.boons.taken_changed.connect(_on_taken)
	if not Game.boons.offer.is_empty(): _on_offer()
func _on_offer() -> void: _cards.assign(Game.boons.offer); _peek = PEEK; _won = -1
func _on_taken(id: String) -> void: _won = _cards.find(id); _won_t = 0.9

## Is there something to pick, and nothing in the way?
static func waiting() -> bool: return Game.boons != null and not Game.boons.offer.is_empty() and GameState.active() and Game.hud != null and not Game.hud.any_open() and Game.player != null
## The scoreboard button belongs to the cards while they wait.
static func on_pad() -> bool: return Pad.active and waiting()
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
		_hot[k].y += 9.0; Audio.ui(&"ui_click"); Pad.rumble(0.4, 0.2, 0.08)
		Net.send_cmd(&"boons", &"cmd_pick", [b.offer_n, k])

func _process(dt: float) -> void:
	clock += dt; _peek -= dt; _won_t -= dt
	var b := Game.boons
	if b == null: visible = false; return
	var open := waiting(); var crew := open and b.voters().size() > 1
	# Whoever is building looks at the middle of the screen: there the badge has to do until they ask.
	var up := (open and (held() or ((_peek > 0.0 or crew) and not Game.player.build_mode))) or (_won_t > 0.0 and _won >= 0 and _up.x > 0.1)
	_up = UI.spring(_up, 1.0 if up else 0.0, dt, 240, 21)
	_badge = UI.spring(_badge, 1.0 if open and not up else 0.0, dt, 260, 18)
	for i in 3: _hot[i] = UI.spring(_hot[i], 1.0 if (b.votes.get(Net.my_id(), -1) == i and open) or (_won == i and _won_t > 0.0) else 0.0, dt, 300, 17)
	visible = _up.x > 0.02 or _badge.x > 0.02
	if visible: paint(dt, 60.0 if absf(_up.y) > 0.05 or absf(_badge.y) > 0.05 or _won_t > 0.0 else 20.0)

func _draw() -> void:
	var ci := get_canvas_item(); var b := Game.boons
	if b == null or _cards.is_empty(): return
	if _up.x > 0.02: _draw_row(ci, b)
	if _badge.x > 0.02: _draw_badge(ci, b)

func _draw_row(ci: RID, b: Boons) -> void:
	var building := Game.player != null and Game.player.build_mode
	var x := (size.x - ROW) * 0.5; var y := size.y - (680.0 if building else 446.0) + (1.0 - _up.x) * (740.0 if building else 500.0)
	var crew := b.voters().size() > 1; var over := b.offer.is_empty()
	if not over:
		# What to press, in one line.
		var head := ("Vote: hold [%s] and press" if crew else "Pick one: hold [%s] and press") % ("scoreboard" if Pad.active else "boons")
		UI.rich(ci, Vector2(x + 6, y - 26), head, 25, UI.CREAM, 0, 6)
		if crew: UI.text(ci, Vector2(size.x * 0.5 + 40, y - 26), "%d s" % ceili(maxf(0.0, Boons.VOTE - b.offer_t)) if b.offer_t < Boons.VOTE else "Waiting for a vote", 25, UI.GOLD, 0, UI.black, 6)
		var price := {"usd": Boons.reroll_price(b.offer_n)}; var rx := x + ROW - 6.0
		if not b.rerolled:
			rx -= UI.cost(ci, Vector2(rx, y - 26), price, 24, UI.CREAM, 2) + 12.0
			rx -= UI.text(ci, Vector2(rx, y - 26), "New cards", 25, UI.CREAM, 2, null, 6) + 12.0
			UI.keycap(ci, Vector2(rx, y - 26), "D-pad down" if Pad.active else Settings.key_text("slot_4"), 34.0, 2)
	for i in _cards.size():
		var lift := _hot[i].x; var r := Rect2(Vector2(x + i * (CARD.x + GAP), y - lift * 14.0), CARD)
		if over and i != _won: r.position.y += (0.9 - _won_t) * 700.0
		_draw_card(ci, r, _cards[i], lift, i, over)
		var n := 0
		for p: int in b.votes:
			if not crew or b.votes[p] != i or not Net.roster.has(p): continue
			Glyphs.draw(ci, "bean", Vector2(r.position.x + 30 + n * 40, r.end.y + 12), 44, PlayerController.HAND_COLORS[posmod(int(Net.roster[p].color), PlayerController.HAND_COLORS.size())], 4.0); n += 1

func _draw_card(ci: RID, r: Rect2, id: String, lift: float, i: int, over: bool) -> void:
	var d := Boons.by_id[id]; var col: Color = RARITY[d.rarity][1]
	UI.plate(ci, r, UI.CREAM, {"r": 26, "lip": 10.0, "ink": 6.0, "inset": col, "inset_gap": 8.0, "inset_w": 4.0, "wonk": 3.0, "seed": 60 + i, "shine": false, "lip_color": UI.GOLD if lift > 0.4 else UI.dark(UI.CREAM)})
	pin_at(ci, id, r.position + Vector2(58, 58), 82.0, 0.06 * sin(clock * 2.0 + i))
	var fs := 30
	while fs > 22 and UI.width(d.name, fs, UI.black) > CARD.x - 178.0: fs -= 1
	UI.text(ci, r.position + Vector2(108, 44), d.name, fs, UI.INK, 0, UI.black)
	UI.text(ci, r.position + Vector2(108, 76), "Risky" if d.cat == Boons.TRADE else RARITY[d.rarity][0], 22, UI.RED_2 if d.cat == Boons.TRADE else UI.dark(col), 0, UI.black)
	# One to three lines, in the middle of what the head leaves.
	var tall := UI.bold.get_multiline_string_size(d.text, HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 44.0, 24).y
	UI.para(ci, r.position + Vector2(24, 148.0 - tall * 0.5), d.text, CARD.x - 44.0, 24, UI.PLUM_3)
	if not over: UI.keycap(ci, r.position + Vector2(CARD.x - 16, 36), PAD_KEYS[i] if Pad.active else Settings.key_text(SLOTS[i]), 42.0, 2)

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

## One boon as an enamel pin: its rarity around, its symbol inside, a small mark that says what about it.
static func pin_at(ci: RID, id: String, c: Vector2, d: float, rot := 0.0) -> void:
	var b: Dictionary = Boons.by_id.get(id, {})
	if b.is_empty(): return
	var col: Color = RARITY[b.rarity][1]; var tint: Color = TINT.get(b.cat, UI.CREAM)
	UI.rr(ci, Rect2(c.x - d * 0.5, c.y - d * 0.44, d, d), d * 0.5, UI.INK)
	UI.rr(ci, Rect2(c.x - d * 0.5, c.y - d * 0.5, d, d), d * 0.5, UI.INK)
	UI.rr(ci, Rect2(c.x - d * 0.46, c.y - d * 0.46, d * 0.92, d * 0.92), d * 0.46, col)
	UI.rr(ci, Rect2(c.x - d * 0.38, c.y - d * 0.38, d * 0.76, d * 0.76), d * 0.38, UI.PLUM_2)
	Glyphs.draw(ci, b.icon, c, d * 0.54, tint, maxf(1.5, d * 0.035), rot)
	if b.has("mark"): Glyphs.draw(ci, b.mark, c + Vector2(d, d) * 0.33, d * 0.36, UI.CREAM if b.mark != "usd" else UI.GOLD, maxf(1.5, d * 0.05))

## All of them, wrapped into rows no wider than w, the first row at c. One at a time says what it does; the mouse chooses, or time does.
static func shelf(ci: RID, list: Array, c: Vector2, w: float, t: float, col := UI.INK, mouse := Vector2.INF, d := 54.0) -> void:
	if list.is_empty(): return
	var step := d + 10.0; var per := clampi(int(w / step), 1, list.size()); var on := int(t / 3.0) % list.size()
	var spot := func(i: int) -> Vector2:
		var n := mini(per, list.size() - i / per * per)
		return c + Vector2((i % per - (n - 1) * 0.5) * step, i / per * step)
	for i in list.size(): if (spot.call(i) as Vector2).distance_to(mouse) < step * 0.5: on = i
	for i in list.size(): pin_at(ci, list[i], spot.call(i), d * (1.16 if i == on else 1.0))
	var b: Dictionary = Boons.by_id.get(list[on], {})
	if not b.is_empty(): UI.para(ci, c + Vector2(-w * 0.5, ((list.size() - 1) / per + 0.5) * step + 6.0), "%s: %s" % [b.name, b.text], w, 22, col, null, HORIZONTAL_ALIGNMENT_CENTER)
