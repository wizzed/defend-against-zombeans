extends Node
## Words on cards: every level-up card holds its text at every grade, every upgrade says what it is for.
var bad := 0
func check(ok: bool, what: String) -> void: print(("PASS  " if ok else "FAIL  ") + what); bad += int(not ok)
func _ready() -> void:
	Boons.load_data(); var small := 99; var worst := ""; var tall := 0.0
	for id: String in Boons.by_id:
		for g in [1, 2, 3]:
			var f := BoonScreen.fit(id, g); var high: float = f.lines.size() * f.gap; tall = maxf(tall, high)
			if f.size < small: small = f.size; worst = "%s %d: %s" % [id, g, " / ".join(f.lines)]
			if high > BoonScreen.TEXT.y or Array(f.lines).any(func(q: String) -> bool: return UI.width(q, f.size) > BoonScreen.TEXT.x): check(false, "%s %d is out of its card: %s" % [id, g, f.lines])
	check(Boons.by_id.size() > 30 and small >= 14, "%d cards, three grades, all inside; the smallest letters are %d (%s)" % [Boons.by_id.size(), small, worst]); check(BoonScreen.MID + tall * 0.5 < BoonScreen.CARD.y - 5.0, "clear of the frame (%.0f)" % tall)
	var n := 0
	for id: String in DB.buildings:
		var d: BuildingData = DB.building(id)
		for l in range(1, d.top_level()):
			var rows := InspectCard.facts_of(d, l, true); n += 1; var news := rows.filter(func(r: Array) -> bool: return r[2] != "")
			if news.is_empty(): check(false, "%s %d says nothing" % [id, l])
			if l == 1: print("  ", d.name, ": ", ", ".join(news.map(func(r: Array) -> String: return "%s %s > %s" % r)))
			for r: Array in rows: if UI.width(r[0], 19) + UI.width(r[1] + (" > " + r[2] if r[2] != "" else ""), 13, UI.black) > 332.0: check(false, "%s %d is too long: %s" % [id, l, r])
	check(n > 60, "%d upgrades, each says what it gives" % n)
	print("RESULT %s" % ("OK" if bad == 0 else "BAD (%d failures)" % bad)); get_tree().quit(int(bad > 0))
