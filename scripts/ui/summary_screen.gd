class_name SummaryScreen extends UiScreen
## Victory card: official time, splits against the best, the numbers worth bragging about, and who did what.
var run := {}; var best := {}
## The best score there was before this one, -1 for none.
var _high := -1
var _t := 0.0
var _first: TinButton
func pad_default() -> Control: return _first
var _confetti: Array[Dictionary] = []
func _ready() -> void:
	closable = false; dim = 0.78; stage.draw.connect(_draw_card)
	run = Records.current(); var tops := Records.top(Records.players(), GameState.goal, &"", &"score"); _high = RunScore.total(tops[0]) if not tops.is_empty() else -1
	best = Records.submit(run); _rank()
	var x := 560.0
	if Net.is_host():
		var b := TinButton.make("Go again", UI.RED, func(): RunFlow.retry(false), "play", 38); UI.place(b, stage, Rect2(x, 950, 330, 96)); focus(b); _first = b; x += 350
		UI.place(TinButton.make("Same world", UI.CREAM, func(): RunFlow.retry(true), "bag", 30), stage, Rect2(x, 950, 260, 96)); x += 280
	UI.place(TinButton.make("Lobby" if Net.player_count() > 1 else "Title", UI.CREAM, func(): RunFlow.leave(), "left", 30), stage, Rect2(x, 950, 200, 96))
	DefeatScreen.seed_copy(stage, Vector2(662, 834), 16)
	for i in 90: _confetti.append({"p": Vector2(randf() * 1920, randf_range(-900, 0)), "v": randf_range(120, 300), "c": [UI.RED, UI.GOLD, UI.GREEN, UI.BLUE, UI.CREAM][i % 5], "a": randf() * TAU, "s": randf_range(8, 17)})
	UI.slide(stage, Vector2(0, 260), 0.6)
## Where this run stands in each of the three rankings: &"time" -> "2nd". Nothing while it is the only one.
var _place := {}
func _rank() -> void:
	for by: StringName in Records.ORDERS:
		var all := Records.top(Records.players(), GameState.goal, &"", by)
		if all.size() < 2: continue
		for i in all.size():
			if is_same(all[i], run) or (all[i].get("time") == run.time and all[i].get("seed") == run.seed): _place[by] = ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th"][mini(i, 9)]; break
func _process(dt: float) -> void: super(dt); _t += dt; stage.queue_redraw()
## What this run brought for the talents. Shared with the defeat card; at is the right end of the tag.
static func seeds(ci: RID, at: Vector2, t: float) -> void:
	var k := clampf((t - 0.9) * 4.0, 0.0, 1.0)
	if k <= 0.0: return
	var n := "+%d seed%s" % [Talents.gained, "" if Talents.gained == 1 else "s"]; var w := UI.width(n, 34, UI.black) + 96.0; var pop := 1.0 + sin(k * PI) * 0.25
	UI.tilt(ci, Transform2D(0.03, Vector2(pop, pop), 0.0, at - Vector2(w * 0.5, 0)))
	UI.plate(ci, Rect2(-w * 0.5, -34, w, 68), UI.GREEN, {"r": 28, "lip": 9.0, "ink": 7.0, "wonk": 2.0, "seed": 15}); Glyphs.draw(ci, "seed", Vector2(-w * 0.5 + 42, -4), 46, UI.GOLD, 4); UI.text(ci, Vector2(-w * 0.5 + 74, -4), n, 34, UI.INK, 0, UI.black)
	UI.tilt(ci)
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
	UI.text(ci, Vector2(960, 258), "%s zombeans, %s" % [UI.commas(GameState.goal), "solo" if solo else "%d players" % maxi(2, GameState.stats.size())], 30, UI.PLUM_3, 1)
	# The score is what counts, the time stands beside it. A run without one (a goal typed by a test) shows the time alone.
	var points := RunScore.total(run)
	if points < 0: UI.title(ci, Vector2(960, 336), GameState.clock(run.time), 124, UI.GOLD, 1, 9.0, 12)
	else:
		var k := 1.0 - pow(1.0 - clampf((_t - 0.3) / 1.4, 0.0, 1.0), 3.0); UI.title(ci, Vector2(900, 318), UI.commas(roundi(points * k)), 82, UI.GOLD, 1, 8.0, 11); UI.text(ci, Vector2(1390, 328), GameState.clock(run.time), 54, UI.INK, 1, UI.black)
		UI.text(ci, Vector2(900, 387), "New high score" if _high >= 0 and points > _high else "Score" if _high < 0 else "Score. Your best is %s" % UI.commas(_high), 23, UI.GREEN_2 if points > _high and _high >= 0 else UI.PLUM_3, 1, UI.black); UI.text(ci, Vector2(1390, 387), "Time", 23, UI.PLUM_3, 1, UI.black)
	# A continued or hands-off run never takes the place of a clean one, however fast.
	var gap := 0.0 if best.is_empty() else float(best.time) - float(run.time); var said := ""; var good := true
	if best.is_empty(): said = "First win. That is the time to beat."
	elif Records.clean(run) and gap > 0.0: said = "New best, %s faster" % GameState.clock(gap)
	elif Records.clean(run) and not Records.clean(best): said = "New best: the first one won by hand"
	else:
		good = false; said = "%s behind your best" % GameState.clock(-gap) if gap <= 0.0 else "Faster than your best, but %s" % Records.mark(run)
		if _place.has(&"time"): said = "%s fastest. %s" % [_place[&"time"], said]
	_tag(ci, Vector2(960, 430), said, UI.GREEN if good else UI.CREAM_2)
	if GameState.continued > 0: UI.text(ci, Vector2(1620, 258), "Continued %s" % ("once" if GameState.continued == 1 else "%d times" % GameState.continued), 24, UI.PLUM_3, 2)
	# What a run is ranked by: the time above, which kinds fell, and who did it.
	var toll := Records.toll(run); var top := 640.0
	if toll.is_empty(): top = 560.0
	else:
		tolls(ci, Rect2(330, 474, 1260, 130), toll, true)
		var ranks := PackedStringArray()
		if points >= 0: ranks.append("     ".join(RunScore.parts(run).slice(1)))
		if points < 0 and _place.has(&"kinds"): ranks.append("%s toughest horde" % _place[&"kinds"])
		if points < 0 and _place.has(&"hand"): ranks.append("%s by hand" % _place[&"hand"])
		if GameState.giants(): ranks.append("%s giants and %s titans among them" % [UI.commas(int(toll.grades[1])), UI.commas(int(toll.grades[2]))])
		if not ranks.is_empty(): UI.text(ci, Vector2(936, 584), ", ".join(ranks), 23, UI.RED_2, 1, UI.black)
	if Talents.gained > 0: seeds(ci, Vector2(1690, 190), _t)
	# Numbers
	var rows := [["bean", "Relax time", GameState.clock(run.relax, false)], ["skull", "Peak kills/s", UI.commas(roundi(run.kps))], ["horn", "Loudest", "%d%%" % roundi(run.volume)], ["hammer", "Buildings", UI.commas(run.built)], ["usd", "Coins earned", Economy.short(run.usd)], ["flag", "World", GameState.seed_text(int(run.seed))]]
	for i in rows.size():
		var y := top + i * 38; var a := clampf((_t - 0.5 - i * 0.12) * 5.0, 0, 1)
		if a <= 0.0: continue
		var x := 330.0 - (1.0 - a) * 60.0
		Glyphs.draw(ci, rows[i][0], Vector2(x + 16, y), 37, UI.RED if rows[i][0] != "usd" else UI.GOLD, 4); UI.text(ci, Vector2(x + 54, y), rows[i][1], 25, UI.PLUM_3); UI.text(ci, Vector2(x + (432 if rows[i][1] != "World" else 320), y), rows[i][2], 28 if rows[i][1] != "World" else 25, UI.INK, 2, UI.black)
	# How it was won
	_draw_how(ci)
	# The boons that made this run
	BoonScreen.shelf(ci, run.get("boons", []), run.get("grades", []), Vector2(466, 262), 350, _t, UI.PLUM_3, stage.get_local_mouse_position(), 48)
	# Splits
	UI.text(ci, Vector2(822, top), "Splits", 28, UI.INK, 0, UI.black)
	var bs: Array = best.get("splits", []); var sp: Array = run.splits
	# The long game has more of them than there is room for: the last ones count.
	var skip := maxi(0, sp.size() - 6)
	for i in range(skip, sp.size() + 1):
		var last := i == sp.size(); var y := top + 33.0 + (i - skip) * 30
		var t: float = run.time if last else sp[i].time; var k: int = GameState.goal if last else int(sp[i].kills)
		UI.text(ci, Vector2(822, y), "Colossus" if last else UI.commas(k), 23, UI.PLUM_3); UI.text(ci, Vector2(1064, y), GameState.clock(t, false), 24, UI.INK, 2, UI.black)
		var o := float(best.time) if last and not best.is_empty() else (float(bs[i].time) if i < bs.size() else -1.0)
		if o >= 0.0: UI.text(ci, Vector2(1180, y), "%s%s" % ["-" if t <= o else "+", GameState.clock(absf(t - o), false)], 22, UI.GREEN_2 if t <= o else UI.RED_2, 2, UI.black)
	# Players
	var bd := badges(); var peers := GameState.stats.keys().filter(func(p: int) -> bool: return p != 0); peers.sort_custom(func(a: int, b: int) -> bool: return GameState.stats[a].get("kills", 0) > GameState.stats[b].get("kills", 0))
	var ph := minf(130.0, 262.0 / maxf(1.0, peers.size()))
	for i in mini(4, peers.size()):
		var p: int = peers[i]; var y := top - 18.0 + i * ph; var nm: String = GameState.stats[p].get("name", Net.name_of(p)) if GameState.stats[p].get("name") is String else Net.name_of(p)
		var ci_col := int(Net.roster[p].color) if Net.roster.has(p) else int(Settings.get_v("hand_color"))
		Glyphs.draw(ci, "bean", Vector2(1262, y + 28), 62, PlayerController.HAND_COLORS[posmod(ci_col, 8)], 5, -0.06 + sin(_t * 3.0 + i) * 0.05)
		UI.text(ci, Vector2(1304, y + 12), nm, _squeeze(nm, 26, 288.0 - UI.width("%s by hand" % UI.commas(int(GameState.stats[p].get("kills", 0))), 21)), UI.INK, 0, UI.black); UI.text(ci, Vector2(1606, y + 12), "%s by hand" % UI.commas(int(GameState.stats[p].get("kills", 0))), 21, UI.PLUM_3, 2)
		var bx := 0
		if solo:
			# Titles need rivals. Alone, count what the hands did, and under it what the village did for you.
			var jobs: Array = Game.auto.report().slice(0, 3) if Game.auto else []; var step := 40 if jobs.is_empty() else 30
			for f in [["headshots", "headshots", "star", "headshot"], ["built", "buildings placed", "hammer", "building placed"], ["siren", "turns of the dial", "horn", "turn of the dial"], ["looted", "drops scooped up", "bag", "drop scooped up"]]:
				var v := int(GameState.stats[p].get(f[0], 0))
				if v <= 0: continue
				Glyphs.draw(ci, f[2], Vector2(1318, y + 52 + bx * step), 32 if step == 40 else 27, UI.GOLD, 4); UI.text(ci, Vector2(1346, y + 52 + bx * step), "%s %s" % [UI.commas(v), f[1] if v != 1 else f[3]], 24 if step == 40 else 22, UI.PLUM_3); bx += 1
			for j: Dictionary in jobs:
				Glyphs.draw(ci, "scr", Vector2(1318, y + 52 + bx * step), 27, UI.BLUE, 4); UI.text(ci, Vector2(1346, y + 52 + bx * step), j.text, HudAuto._fit(j.text, 22, 262.0), UI.PLUM_3); bx += 1
			break
		for b in bd.get(p, []):
			# The first title in words. In a big crew the others stand behind it as badges.
			var at := Vector2(1304, y + 42 + bx * 27) if peers.size() < 3 or bx == 0 else Vector2(1520 + (bx - 1) * 34, y + 42)
			Glyphs.draw(ci, b[1], at + Vector2(12, 0), 28, UI.GOLD, 3.0)
			if peers.size() < 3 or bx == 0: UI.text(ci, at + Vector2(32, 0), b[0], 21, UI.RED_2, 0, UI.black)
			bx += 1
## The five kinds with how many of each fell, and below them one bar: the players against the village. Shared with the defeat card.
static func tolls(ci: RID, r: Rect2, toll: Dictionary, big: bool) -> void:
	var w := r.size.x / 5.0; var fs := 32 if big else 24; var ink := UI.INK if big else UI.CREAM; var soft := UI.PLUM_3 if big else UI.CREAM_2
	for t in 5:
		var at := r.position + Vector2(w * t, fs * 0.75); var n := UI.commas(toll.tiers[t]) if big or toll.tiers[t] < 100000 else Economy.short(toll.tiers[t])
		UI.tier(ci, t, at + Vector2(fs * 0.8, 0), fs * 1.6, 3.5)
		UI.text(ci, at + Vector2(fs * 1.85, 0 if not big else -7), n, fs if not big else 29, ink, 0, UI.black)
		if big: UI.text(ci, at + Vector2(fs * 1.85, 20), HudTale.MANY[t].get_slice(" ", HudTale.MANY[t].get_slice_count(" ") - 1), 20, soft)
	var bar := Rect2(r.position + Vector2(0, fs * 1.95 if big else fs * 1.6), Vector2(r.size.x, 24 if big else 14)); var hand := clampf(float(toll.share), 0.0, 1.0)
	UI.rr(ci, bar.grow(4), bar.size.y * 0.5 + 4, UI.INK); UI.rr(ci, bar, bar.size.y * 0.5, UI.BLUE)
	if hand > 0.0: UI.rr(ci, Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * hand), bar.size.y)), bar.size.y * 0.5, UI.GOLD)
	var ly := bar.end.y + (24.0 if big else 19.0); var ls := 26 if big else 21; var pct := roundi(hand * 100.0)
	for side in 2:
		var x := bar.position.x if side == 0 else bar.end.x; var col := UI.GOLD if side == 0 else UI.BLUE; var d := 1.0 if side == 0 else -1.0
		UI.circle(ci, Vector2(x + d * 11, ly), 9, UI.INK); UI.circle(ci, Vector2(x + d * 11, ly), 6, col)
		UI.text(ci, Vector2(x + d * 28, ly), "Players %d%%   %s" % [pct, UI.commas(toll.hand)] if side == 0 else "%s   Automation %d%%" % [UI.commas(toll.auto), 100 - pct], ls, ink, side * 2, UI.black)

func _draw_how(ci: RID) -> void:
	var a := clampf((_t - 1.4) * 4.0, 0, 1); var how := Records.how(run)
	if a <= 0.0 or how == "": return
	var t := "You were there for all of it."
	if float(run.auto) > 60.0:
		t = "The village ran itself for %s" % HudAuto.span(run.auto)
		t += ", and you rested for %s." % HudAuto.span(run.idle) if float(run.idle) > 30.0 else "."
		t += " Hype %d%%." % roundi(float(run.hype) * 100.0)
	Glyphs.draw(ci, "crown", Vector2(346, 876), 34, UI.GOLD, 4)
	var x := 384.0 + UI.text(ci, Vector2(384, 877), "Won " + how, 25, UI.INK, 0, UI.black) + 18.0
	# The players' column starts at 1230.
	var fs := 22
	while fs > 16 and x + UI.width(t, fs) > 1216.0: fs -= 1
	UI.text(ci, Vector2(x, 878), t, fs, UI.PLUM_3)
static func _squeeze(t: String, fs: int, w: float) -> int:
	while fs > 15 and UI.width(t, fs, UI.black) > w: fs -= 1
	return fs
func _tag(ci: RID, c: Vector2, t: String, col: Color) -> void:
	var w := UI.width(t, 28, UI.black) + 60
	UI.plate(ci, Rect2(c.x - w * 0.5, c.y - 26, w, 56), col, {"r": 24, "lip": 7.0, "ink": 5.0, "seed": 4, "shine": false}); UI.text(ci, c - Vector2(0, 2), t, 28, UI.INK, 1, UI.black)
