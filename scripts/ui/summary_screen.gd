class_name SummaryScreen extends UiScreen
## Victory card: official time, splits against the best, the numbers worth bragging about, and who did what.
var run := {}; var best := {}
var _t := 0.0
var _confetti: Array[Dictionary] = []
func _ready() -> void:
	closable = false; dim = 0.78; stage.draw.connect(_draw_card)
	run = Records.current(); best = Records.submit(run)
	var x := 560.0
	if Net.is_host():
		var b := TinButton.make("Go again", UI.RED, func(): RunFlow.retry(false), "play", 38); UI.place(b, stage, Rect2(x, 950, 330, 96)); focus(b); x += 350
		UI.place(TinButton.make("Same seed", UI.CREAM, func(): RunFlow.retry(true), "bag", 30), stage, Rect2(x, 950, 260, 96)); x += 280
	UI.place(TinButton.make("Lobby" if Net.player_count() > 1 else "Title", UI.CREAM, func(): RunFlow.leave(), "left", 30), stage, Rect2(x, 950, 200, 96))
	for i in 90: _confetti.append({"p": Vector2(randf() * 1920, randf_range(-900, 0)), "v": randf_range(120, 300), "c": [UI.RED, UI.GOLD, UI.GREEN, UI.BLUE, UI.CREAM][i % 5], "a": randf() * TAU, "s": randf_range(8, 17)})
	UI.slide(stage, Vector2(0, 260), 0.6)
func _process(dt: float) -> void: super(dt); _t += dt; stage.queue_redraw()
## Fun titles. Each goes to whoever has most of something; nobody gets a title for zero.
static func badges() -> Dictionary:
	var out := {}
	for b in [["kills", "Top Slayer", "skull"], ["built", "Master Architect", "hammer"], ["looted", "Loot Goblin", "bag"], ["siren", "Siren Gremlin", "horn"]]:
		var who := 0; var top := 0.0
		for p in GameState.stats:
			var v := float(GameState.stats[p].get(b[0], 0.0))
			if v > top and p != 0: top = v; who = p
		if who != 0: if not out.has(who): out[who] = []
		if who != 0: out[who].append([b[1], b[2], top])
	return out
func _draw_card() -> void:
	var ci := stage.get_canvas_item(); var solo := Net.player_count() <= 1 and GameState.stats.size() <= 1
	for c in _confetti:
		var y: float = fposmod(c.p.y + _t * c.v, 1300.0) - 120.0 if _t < 60 else -200.0; var q := Vector2(c.p.x + sin(_t * 2.0 + c.a) * 40.0, y)
		UI.poly(ci, Transform2D(c.a + _t * 3.0, q) * PackedVector2Array([Vector2(-c.s, -c.s * 0.5), Vector2(c.s, -c.s * 0.5), Vector2(c.s, c.s * 0.5), Vector2(-c.s, c.s * 0.5)]), c.c)
	UI.plate(ci, Rect2(250, 150, 1420, 780), UI.CREAM, {"r": 48, "lip": 18.0, "ink": 9.0, "inset": UI.RED, "inset_gap": 15.0, "inset_w": 5.0, "wonk": 6.0, "seed": 33, "screws": true, "shine": false})
	UI.plate(ci, Rect2(520, 70, 880, 140), UI.RED, {"r": 34, "lip": 13.0, "ink": 9.0, "inset": UI.CREAM, "inset_w": 4.0, "wonk": 5.0, "seed": 34})
	UI.title(ci, Vector2(960, 134), "VILLAGE SAVED", 84, UI.CREAM, 1)
	# Time
	UI.text(ci, Vector2(960, 258), "%s zombies, %s" % [UI.commas(GameState.goal), "solo" if solo else "%d players" % maxi(2, GameState.stats.size())], 30, UI.PLUM_3, 1)
	UI.title(ci, Vector2(960, 336), GameState.clock(run.time), 124, UI.GOLD, 1, 9.0, 12)
	if best.is_empty(): _tag(ci, Vector2(960, 430), "First clear. That is the time to beat.", UI.GREEN)
	elif float(run.time) < float(best.time): _tag(ci, Vector2(960, 430), "New best, %s faster" % GameState.clock(best.time - run.time), UI.GREEN)
	else: _tag(ci, Vector2(960, 430), "%s behind your best" % GameState.clock(run.time - best.time), UI.CREAM_2)
	if GameState.continued > 0: UI.text(ci, Vector2(1620, 258), "Continued %s" % ("once" if GameState.continued == 1 else "%d times" % GameState.continued), 24, UI.PLUM_3, 2)
	# Numbers
	var rows := [["bean", "Relax time", GameState.clock(run.relax, false)], ["skull", "Peak kills/s", UI.commas(roundi(run.kps))], ["horn", "Peak volume", "%d%%" % roundi(run.volume)], ["hammer", "Buildings", UI.commas(run.built)], ["usd", "Coins earned", "$" + Economy.short(run.usd)], ["flag", "Seed", "#%d" % run.seed]]
	for i in rows.size():
		var y := 508.0 + i * 58; var a := clampf((_t - 0.5 - i * 0.12) * 5.0, 0, 1)
		if a <= 0.0: continue
		var x := 330.0 - (1.0 - a) * 60.0
		Glyphs.draw(ci, rows[i][0], Vector2(x + 16, y), 46, UI.RED if rows[i][0] != "usd" else UI.GOLD, 4); UI.text(ci, Vector2(x + 54, y), rows[i][1], 27, UI.PLUM_3); UI.text(ci, Vector2(x + 432, y), rows[i][2], 32, UI.INK, 2, UI.black)
	# How it was won
	_draw_how(ci)
	# Splits
	UI.text(ci, Vector2(822, 500), "Splits", 32, UI.INK, 0, UI.black)
	var bs: Array = best.get("splits", []); var sp: Array = run.splits
	for i in mini(7, sp.size() + 1):
		var last := i == sp.size(); var y := 548.0 + i * 46
		var t: float = run.time if last else sp[i].time; var k: int = GameState.goal if last else int(sp[i].kills * (GameState.goal / float(GameState.GOAL)))
		UI.text(ci, Vector2(822, y), "Colossus" if last else UI.commas(k), 25, UI.PLUM_3); UI.text(ci, Vector2(1064, y), GameState.clock(t, false), 27, UI.INK, 2, UI.black)
		var o := float(best.time) if last and not best.is_empty() else (float(bs[i].time) if i < bs.size() else -1.0)
		if o >= 0.0: UI.text(ci, Vector2(1180, y), "%s%s" % ["-" if t <= o else "+", GameState.clock(absf(t - o), false)], 24, UI.GREEN_2 if t <= o else UI.RED_2, 2, UI.black)
	# Players
	var bd := badges(); var peers := GameState.stats.keys().filter(func(p: int) -> bool: return p != 0); peers.sort_custom(func(a: int, b: int) -> bool: return GameState.stats[a].get("kills", 0) > GameState.stats[b].get("kills", 0))
	var ph := (420.0 if peers.size() <= 3 else 452.0) / maxf(1.0, peers.size())
	for i in mini(4, peers.size()):
		var p: int = peers[i]; var y := (490.0 if peers.size() <= 3 else 474.0) + i * minf(ph, 210.0); var nm: String = GameState.stats[p].get("name", Net.name_of(p)) if GameState.stats[p].get("name") is String else Net.name_of(p)
		var ci_col := int(Net.roster[p].color) if Net.roster.has(p) else int(Settings.get_v("hand_color"))
		Glyphs.draw(ci, "bean", Vector2(1268, y + 32), 78, PlayerController.HAND_COLORS[posmod(ci_col, 8)], 5, -0.06 + sin(_t * 3.0 + i) * 0.05)
		UI.text(ci, Vector2(1312, y + 12), nm, 28, UI.INK, 0, UI.black); UI.text(ci, Vector2(1312, y + 42), "%s by hand" % UI.commas(int(GameState.stats[p].get("kills", 0))), 22, UI.PLUM_3)
		var bx := 0
		if solo:
			# Titles need rivals. Alone, count what the hands did.
			for f in [["headshots", "headshots", "star", "headshot"], ["built", "buildings placed", "hammer", "building placed"], ["siren", "turns of the dial", "horn", "turn of the dial"], ["looted", "drops scooped up", "bag", "drop scooped up"]]:
				var v := int(GameState.stats[p].get(f[0], 0))
				if v <= 0: continue
				Glyphs.draw(ci, f[2], Vector2(1268, y + 104 + bx * 50), 38, UI.GOLD, 4); UI.text(ci, Vector2(1306, y + 104 + bx * 50), "%s %s" % [UI.commas(v), f[1] if v != 1 else f[3]], 24, UI.PLUM_3); bx += 1
			break
		for b in bd.get(p, []):
			var at := Vector2(1312, y + 76) + (Vector2(0, bx * 36) if peers.size() <= 2 else Vector2(0, bx * 30))
			Glyphs.draw(ci, b[1], at + Vector2(12, 0), 32 if peers.size() <= 2 else 27, UI.GOLD, 3.5)
			UI.text(ci, at + Vector2(34, 0), b[0], 23 if peers.size() <= 2 else 20, UI.RED_2, 0, UI.black); bx += 1
			# Four players leave room for two titles each.
			if peers.size() > 3 and bx == 2: break
func _draw_how(ci: RID) -> void:
	var a := clampf((_t - 1.4) * 4.0, 0, 1); var how := Records.how(run)
	if a <= 0.0 or how == "": return
	var t := "The village never ran itself: this was all you."
	if float(run.auto) > 60.0:
		t = "The village ran itself for %s" % HudAuto.span(run.auto)
		t += ", and you rested for %s." % HudAuto.span(run.idle) if float(run.idle) > 30.0 else "."
		t += " Hype %d%%." % roundi(float(run.hype) * 100.0)
	Glyphs.draw(ci, "crown", Vector2(346, 860), 42, UI.GOLD, 4)
	var x := 384.0 + UI.text(ci, Vector2(384, 862), "Won " + how, 27, UI.INK, 0, UI.black) + 18.0
	# The players' column starts at 1230.
	var fs := 22
	while fs > 16 and x + UI.width(t, fs) > 1216.0: fs -= 1
	UI.text(ci, Vector2(x, 863), t, fs, UI.PLUM_3)
func _tag(ci: RID, c: Vector2, t: String, col: Color) -> void:
	var w := UI.width(t, 28, UI.black) + 60
	UI.plate(ci, Rect2(c.x - w * 0.5, c.y - 26, w, 56), col, {"r": 24, "lip": 7.0, "ink": 5.0, "seed": 4, "shine": false}); UI.text(ci, c - Vector2(0, 2), t, 28, UI.INK, 1, UI.black)
