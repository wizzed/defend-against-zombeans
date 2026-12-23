extends PlayKit
## What the HUD says about the front line: breaches, ground won and lost, banners, the next goal.
var hud: HUD
var heads: Array[String] = []

func play() -> void:
	await _new()
	if want("breach"): await _breach()
	if want("ground"): await _ground()
	if want("banner"): await _banner()
	if want("goal"): await _goal()
	if want("card"): await _card()
	if want("purse"): await _purse()
	if want("nag"): await _nag()
	if want("done"): await _done()

func _new() -> void:
	await fresh(); rich(); wake(false); hud = Game.hud; p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 12)); await secs(2.5); hush()
func hush() -> void: hud.messages._queue.clear(); hud.messages._banner = {}; hud.messages._call = {}
## Runs t seconds and writes down every headline and alarm that came up.
func listen(t: float) -> Array[String]:
	var out: Array[String] = []; var last := ""; var call_was := false
	for k in ceili(t * 60.0):
		await get_tree().physics_frame
		var m := hud.messages; var head: String = m._banner.get("head", ""); if head != "" and head != last: out.append(head)
		last = head; var on: bool = not m._call.is_empty() and m._call.t < 0.5
		if on and not call_was: out.append(m._call.text)
		call_was = on
	return out

## A wall falls with zombies inside: the alarm names that side, and does not nag.
func _breach() -> void:
	var spots := {"LEFT": Vector3(-34, 0, -24), "MIDDLE": Vector3(0, 0, -24), "RIGHT": Vector3(34, 0, -24)} if Terrain.canyon() else {"NORTH": Vector3(0, 0, -22), "EAST": Vector3(22, 0, 0), "SOUTH": Vector3(0, 0, 22), "WEST": Vector3(-22, 0, 0)}
	for side: String in spots:
		await _new(); wake(); var at: Vector3 = spots[side]; var walls: Array[Building] = []
		for k in 3: var w := lay("wood_wall", at + (Vector3((k - 1) * 4, 0, 0) if absf(at.z) >= absf(at.x) or Terrain.canyon() else Vector3(0, 0, (k - 1) * 4)), 0 if absf(at.z) >= absf(at.x) or Terrain.canyon() else 2, 3.0); if w: walls.append(w)
		await secs(1.0); hush()
		var into := at * 0.72 if not Terrain.canyon() else at + Vector3(0, 0, 6)
		for k in 9: still(0, into.x + k % 3 * 1.2, into.z + k / 3 * 1.2)
		for w in walls: b.damage(w.uid, 1e6)
		var said := (await listen(12.0)).filter(func(t: String) -> bool: return t.begins_with("BREACH"))
		check(said == (["BREACH " + side] as Array[String]), "a hole on that side: %s" % str(said))
		hud.alarm.clear(); hud.messages._call = {}; hud.front.breach.emit([spots.keys().find(side)] as Array[int]); await secs(0.6); var ps := hud.alarm.pings.filter(func(x: Dictionary) -> bool: return x.kind == &"breach")
		check(ps.size() == 1 and ps[0].at.distance_to(at) < 16.0, "the ring points there (%s, hole at %s)" % [ps[0].at if ps else "nowhere", at])
		if ps:
			face(ps[0].at); await secs(0.1); var up := HudAlarm.angle_to_place(p, ps[0].at); check(absf(angle_difference(up, -PI / 2)) < 0.12, "and up once you look at it (%.2f)" % up)
			p.bot_look(p.rotation.y + PI / 2, 0.0); await secs(0.1); check(absf(angle_difference(HudAlarm.angle_to_place(p, ps[0].at), 0.0)) < 0.15, "to the right once you turn left (%.2f)" % HudAlarm.angle_to_place(p, ps[0].at))
	# The same side again right away stays quiet, and later it speaks up.
	h.clear(); await secs(4.0)
	var side: String = spots.keys()[-1]; var at: Vector3 = spots[side]; var into := at * 0.72 if not Terrain.canyon() else at + Vector3(0, 0, 6)
	var w := lay("wood_wall", at, 0 if Terrain.canyon() else 2, 3.0); await steps(4); for k in 9: still(0, into.x + k % 3 * 1.2, into.z + k / 3 * 1.2)
	b.damage(w.uid, 1e6); var said := (await listen(8.0)).filter(func(t: String) -> bool: return t.begins_with("BREACH")); check(said.size() <= 1, "no second alarm for it within 15 s of the last (%s)" % str(said)); h.clear()

func _ground() -> void:
	await _new(); var r := lay("relay", Vector3(4, 0, Terrain.FRONT - 6.0) if Terrain.canyon() else Vector3(0, 0, -44)); var said := await listen(5.0)
	check(("PUSHED FORWARD" if Terrain.canyon() else "BASE GREW") in said, "a relay at the front is news: %s" % str(said))
	hud.guide.off = true; b.grace = 0.0; b.damage(r.uid, 1e6); said = await listen(5.0); check("BASE SHRANK" in said, "so is losing it: %s" % str(said))
	if Terrain.canyon():
		s.level = 1; s.unlocked = 2; Economy.bank.usd = 0; await secs(1.0); check(str(HudGoal.pick().get("t", "")).begins_with("Win back"), "and the goal is to win it back (%s)" % HudGoal.pick().get("t", ""))

func _banner() -> void:
	await _new(); hud.banner("SMALL NEWS"); await secs(0.6); check(hud.messages._banner.get("head", "") == "SMALL NEWS", "news shows"); hud.banner("THE COLOSSUS")
	var t := 0; while t < 180 and hud.messages._banner.get("head", "") != "THE COLOSSUS": await get_tree().physics_frame; t += 1
	check(t <= 24, "The Colossus cuts in after %.2f s" % (t / 60.0))
	hush(); for k in 3: hud.banner("NEWS %d" % k)
	hud.banner("BASE SHRANK"); await secs(0.1); check(hud.messages._banner.get("head", "") == "BASE SHRANK", "the more important one goes first")
	# Milestones that were passed elsewhere are not news here.
	hush(); GameState.kills = 60_000; hud.catch_up(); var said := await listen(4.0); check(said.is_empty(), "a late joiner sees no old milestones %s" % str(said))
	GameState.kills = 99_990; await secs(0.2); hush(); GameState.kills = 100_010; said = await listen(2.0); check("100,000" in said, "but does see the next one %s" % str(said))

func _goal() -> void:
	await _new(); var g := hud.goal
	hud.guide.off = false; await secs(1.0); check(not g.visible, "hidden while the guide runs"); hud.guide.off = true; Economy.bank = {"usd": 0, "scr": 0, "cor": 0, "hrt": 0}
	await secs(1.5); check(g.visible and not g.goal.is_empty(), "shown when it ends: %s" % g.goal.get("t", ""))
	var seen: Array[String] = []; var bad: Array[String] = []
	for k in 40:
		var x := HudGoal.pick(); seen.append(x.t); var id: String = x.id
		if id == "count": break
		var c: Dictionary = x.cost; for q: String in c: if int(c[q]) < 0: bad.append(id)
		if id.begins_with("tier"): if s.unlocked + 1 != int(id) and s.unlocked + 1 != int(id.trim_prefix("tier")): bad.append(id)
		if id.begins_with("tier"): s.unlocked += 1
		elif id.begins_with("siren"): if int(id.trim_prefix("siren")) != s.level + 1: bad.append(id)
		if id.begins_with("hall"): (bad.append(id) if int(id.trim_prefix("hall")) != b.town_hall.level + 1 else null); b.town_hall.level += 1
		if id.begins_with("siren"): s.level += 1
		elif id.begins_with("ground"):
			var had := b.front() if Terrain.canyon() else float(b.of_kind("relay").size()); rich()
			if Terrain.canyon(): b.place_free("citadel", Vector3([-8.0, 8.0][k % 2], 0, b.front() - 6.0))
			else: var a := k * 1.3; b.place_free("relay", b.snap(Vector3(sin(a), 0, cos(a)) * (40.0 + k * 2.0), "relay", 0))
			await steps(2)
			if had == (b.front() if Terrain.canyon() else float(b.of_kind("relay").size())): bad.append("no way to do " + id); break
		elif id.begins_with("sun"): break
	note("goals in order: %s" % " | ".join(seen)); check(bad.is_empty() and seen.size() > 5, "each one can be done and leads to the next %s" % str(bad))
	GameState.kills = int(GameState.goal * 0.9); check(HudGoal.pick().id == "count", "near the end: finish the count"); GameState.kills = 0
	hud.front.sides[0] = HudFront.BREAK; hud.front._keep[0] = 99.0; hud.front._core[0] = 99.0; await secs(1.2); check(not g.visible, "hidden while the line breaks"); hud.front._core[0] = 0.0; hud.front._keep[0] = 0.0; await secs(3.5); check(g.visible, "and back afterwards")

## The card about the building you look at stays clear of the front map, on a small laptop too.
func _card() -> void:
	for sz: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		get_window().size = sz; await steps(6); var card: Control = hud.inspect; var f: Control = hud.front
		var a := card.get_global_rect(); a.size.y = maxf(a.size.y, 240.0) if a.size.y < 1.0 else a.size.y; var q := f.get_global_rect()
		check(not a.intersects(q), "%s: inspect card %s, front map %s" % [sz, a, q])
		# With the build card up and a pad in hand, the caps left and right of the card stay free.
		var bar := hud.build_bar.get_global_rect(); var mid := bar.get_center().x + 52.0; var o := Rect2()
		for x in hud._board.get_children(): if x is BuildOrders: o = (x as Control).get_global_rect()
		var left := Rect2(mid - 474, bar.end.y - 336, 46, 46); var right := Rect2(mid + 428, bar.end.y - 336, 46, 46)
		check(o.has_area() and not o.grow(4.0).intersects(left) and not a.grow(4.0).intersects(right), "%s: orders end at %.0f, caps from %.0f to %.0f, inspect card from %.0f" % [sz, o.end.x, left.position.x, right.end.x, a.position.x])
		check(not o.intersects(Rect2(mid - 415, bar.end.y - 418, 830, 172)) and not o.intersects(hud.vitals.get_global_rect()) and not o.intersects(hud.goal.get_global_rect()) and not o.intersects(Rect2(hud.team.global_position, Vector2(286, 222))), "%s: orders clear of card, purse, goal and three friends" % sz)
		# The list of jobs at its tallest, and the Hype meter with the friends' list below it.
		var auto: Control = hud.auto
		var jobs := Rect2(auto.get_global_transform() * Vector2(auto.size.x - HudAuto.WIDE, 0), Vector2(HudAuto.WIDE, HudAuto.FULL) * auto.get_global_transform().get_scale()); var hype := Rect2(hud.hype.global_position, Vector2(392, HudHype.H))
		check(not jobs.intersects(q) and not jobs.intersects(a) and not jobs.intersects(hud.status.get_global_rect()) and not jobs.intersects(hud.radar.get_global_rect()), "%s: job list %s clear of clock, front map, inspect card and radar" % [sz, jobs])
		check(hype.end.y + 8.0 <= hype.position.y + 84.0 and hype.end.y < o.position.y and not hype.intersects(hud.goal.get_global_rect()), "%s: Hype meter %s clear of goal and orders" % [sz, hype])
	# Prices in the inspect card never cover the words in front of them, whatever the device or the tool.
	var card: InspectCard = hud.inspect; card.set_process(false); card._b = b.place_free("tesla", ground(10, 0)); card._s = Vector2(1, 0); card.visible = true
	for sz: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		get_window().size = sz
		for c: Dictionary in [{"usd": 99_900_000, "scr": 99_900, "cor": 99_900, "hrt": 9_900}, {"usd": 4_980_000, "scr": 5_720, "cor": 3_736, "hrt": 485}, {"usd": 60_000, "scr": 60, "cor": 25}, {"usd": 25}]:
			for how: String in ["keys", "pad", "wrench"]:
				Pad.use(how == "pad"); p.set_build_mode(how != "wrench"); card.prices = c; card.queue_redraw(); await steps(4)
				var bad := card.lines.size() < 2; var used: Array[Rect2] = []; var small := 99
				for l: Dictionary in card.lines:
					small = mini(small, l.size)
					for r: Rect2 in [l.words, l.price]:
						for o in used: bad = bad or o.grow(-1.0).intersects(r)
						bad = bad or r.position.x < 20.0 or r.end.x > card.size.x - 20.0 or r.end.y > 226.0; used.append(r)
				check(not bad and small >= 16, "%s %s, $%s: words and prices apart, letters %d" % [sz, how, UI._amt(c.usd), small])
	card.prices = {}; card.set_process(true); Pad.use(false); p.set_build_mode(false)

## Late-game sums beside the build tray, and prompts that mean something else while building.
func _purse() -> void:
	await _new(); var v := hud.vitals; var bar := hud.build_bar
	for sz: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		get_window().size = sz
		for sum: Array in [[9_990_000, 99_900, 99_900, 9_900], [99_999, 999, 999, 999], [48_213_000, 99_900, 99_900, 9_900], [220, 0, 0, 0]]:
			Economy.bank = {"usd": sum[0], "scr": sum[1], "cor": sum[2], "hrt": sum[3]}; p.set_build_mode(false); await secs(1.5); var free := v.purse()
			p.select_building("wood_wall"); await secs(1.5); var f := v.purse(); var tray := bar.tray_left(); var right: float = v.global_position.x + f.end; var gaps := true; var last := -INF
			for k in Economy.KEYS: var x: float = f.x[k]; gaps = gaps and x - 20.0 >= last; last = x + 24.0 + UI.width(HudVitals._short(k, int(Economy.bank[k])), (32 if k == "usd" else 26) - int(f.small), UI.black)
			check(right <= tray - 12.0 and v.global_position.x + f.w <= tray - 8.0 and gaps and f.small <= 5, "%s %s: ends at %.0f, plate %.0f, tray from %.0f, letters %d smaller" % [sz, sum, right, v.global_position.x + f.w, tray, f.small]); check(free.w == 560.0 and free.x == HudVitals.WIDE and free.end < 560.0, "and as wide as ever otherwise (%.0f)" % free.end)
	var g := hud.goal; g.goal = {"id": "x", "g": "horn", "t": "Siren", "cost": {"usd": 1}, "key": "siren_console"}; Pad.use(true); check(p.build_mode and g.key_now() == "", "a pad's Siren button is not offered while it turns the tabs"); Pad.use(false); check(g.key_now() == "siren_console", "F still is"); g.goal.key = "build_mode"; check(g.key_now() == "", "nor the build key while building")
	p.set_build_mode(false); Pad.use(true); check(g.key_now() == "build_mode", "outside it is"); g.goal.key = "siren_console"; check(g.key_now() == "siren_console", "and so is the Siren"); Pad.use(false)

## The same side broken over and over for 50 s, another one joining in: every side is named at most once in 15 s.
func _nag() -> void:
	await _new(); wake(); var log: Array = []; hud.front.breach.connect(func(sides: Array[int]) -> void: log.append([GameState.run_time, sides.duplicate()]))
	var spots: Array = [Vector3(-34, 0, -24), Vector3(34, 0, -24)] if Terrain.canyon() else [Vector3(0, 0, -22), Vector3(22, 0, 0)]
	for k in 12:
		for i in 2:
			if i == 1 and k < 2: continue
			var at: Vector3 = spots[i]; var w := b.place_free("wood_wall", ground(at.x, at.z), 0 if Terrain.canyon() or i == 0 else 2); var into := at + Vector3(0, 0, 6) if Terrain.canyon() else at * 0.72
			for j in 9: still(0, into.x + j % 3 * 1.2, into.z + j / 3 * 1.2)
			await steps(2); b.damage(w.uid, 1e6)
		await secs(2.0); h.clear(); await secs(2.6)
	var last := {}; var close: Array[String] = []; var per := {}
	for e in log:
		for i: int in e[1]:
			per[i] = int(per.get(i, 0)) + 1; if last.has(i) and e[0] - last[i] < 14.9: close.append("%s again after %.1f s" % [HudFront.side_names()[i], e[0] - last[i]])
			last[i] = e[0]
	check(close.is_empty(), "24 holes in 55 s: no side is named twice in 15 s %s" % str(close)); check(per.size() == 2 and per.values().all(func(n: int) -> bool: return n >= 2), "but each is named again later (%s)" % str(log.map(func(e: Array) -> String: return "%.0f:%s" % [e[0], e[1]])))

## A goal that was reached says so for a moment and makes room.
func _done() -> void:
	await _new(); hud.guide.off = true; var g := hud.goal; Economy.bank = {"usd": 0, "scr": 0, "cor": 0, "hrt": 0}; await secs(1.0)
	for k in 5:
		var id: String = g.goal.id; var what: String = g.goal.t
		if id.begins_with("tier"): s.unlocked += 1
		elif id.begins_with("siren"): s.level += 1
		elif id.begins_with("ground"):
			if Terrain.canyon(): b.place_free("citadel", Vector3([-8.0, 8.0][k % 2], 0, b.front() - 6.0))
			else: b.place_free("relay", ground(sin(k * 1.3) * 42.0, cos(k * 1.3) * 42.0))
		else: break
		var t := 0; var praised := false
		while t < 600 and g.goal.id == id: await get_tree().physics_frame; t += 1; praised = praised or g._tick > 0.0
		check(praised and t > 60 and t < 200, "'%s' done: off the screen after %.1f s" % [what, t / 60.0])
	# The stage the lead saw hanging for 51 s.
	b.place_free("dawn_engine", ground(-14, 16)); var sun: Array = b.of_kind("dawn"); if sun.is_empty(): check(false, "a Dawn Engine stands"); return
	g.goal = {"id": "sun1", "g": "star", "t": "Raise the Dawn Engine", "cost": {}, "key": ""}; g._tick = 0.0; b._set_level(sun[0], 2); var t := 0
	while t < 1200 and g.goal.get("id", "") == "sun1": await get_tree().physics_frame; t += 1
	check(t < 200, "Raise the Dawn Engine leaves after %.1f s" % (t / 60.0)); await secs(2.0); check(g.goal.get("id", "") != "sun1", "and stays away (%s)" % g.goal.get("t", "none"))
