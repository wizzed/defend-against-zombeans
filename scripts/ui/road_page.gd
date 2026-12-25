class_name RoadPage
## The checklist of the run being played on one card: three easy steps, how each is done, and what comes after.
static func draw(ci: RID, r: Rect2) -> void:
	var j := Game.journey; var cx := r.get_center().x; var on: bool = Settings.get_v("checklist")
	UI.plate(ci, r, UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.GREEN_2, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(cx, r.position.y + 60), "Checklists", 46, UI.INK, 1, UI.black)
	if j == null: return
	if not on:
		UI.text(ci, Vector2(cx, r.get_center().y - 30), "The checklist is off", 32, UI.PLUM_3, 1, UI.black)
		UI.text(ci, Vector2(cx, r.get_center().y + 14), "Turn it on when you want to know what to do next", 23, UI.PLUM_3, 1); return
	var road := Journey.road(); var n := road.size(); var jobs := j.jobs(); var x := r.position.x + 48.0; var w := r.size.x - 96.0; var y := r.position.y + 118.0
	# A dot for every checklist of this game.
	for k in n:
		var at := Vector2(cx + (k - (n - 1) * 0.5) * 34.0, r.position.y + 96.0); UI.circle(ci, at, 11.0, UI.INK); UI.circle(ci, at, 7.5, UI.GREEN if k < j.at else UI.GOLD if k == j.at else UI.CREAM_2)
	Glyphs.draw(ci, j.now().g, Vector2(x + 24, y + 30), 50, UI.RED, 4.0)
	UI.text(ci, Vector2(x + 62, y + 18), "%d. %s" % [j.at + 1, j.now().t], 31, UI.INK, 0, UI.black); UI.text(ci, Vector2(x + 62, y + 48), j.now().why, 21, UI.PLUM_3)
	y += 76.0; var next := true
	for i in jobs.size():
		var ok := j.is_done(i); var now := next and not ok; var c := Rect2(x, y, w, 84); var word := Journey.words(jobs[i]); var m := Journey.measure(jobs[i])
		if now: next = false
		UI.rr(ci, c, 16, UI.INK if now else UI.CREAM_2)
		if now: UI.rr(ci, c.grow(-4.0), 13, UI.CREAM)
		# The box to tick.
		var box := Rect2(x + 18, y + 22, 40, 40); UI.rr(ci, box, 10, UI.INK); UI.rr(ci, box.grow(-4.0), 7, UI.GREEN if ok else UI.CREAM)
		if ok: Glyphs.draw(ci, "check", box.get_center(), 34, UI.CREAM, 3.0)
		var sum := "Done" if ok else "%d of %d" % m if int(m[1]) > 1 else ""; var sw := UI.text(ci, Vector2(c.end.x - 20, y + 28), sum, 23, UI.GREEN_2 if ok else UI.PLUM_3, 2, UI.black)
		var fs := 27
		while fs > 18 and UI.width(word.t, fs, UI.black) > w - 110.0 - sw: fs -= 1
		UI.text(ci, Vector2(x + 76, y + 28), word.t, fs, UI.PLUM_3 if ok else UI.INK, 0, UI.black)
		if not ok:
			var how := Journey.how(jobs[i]); var hs := 21
			while hs > 16 and UI.rich(RID(), Vector2.ZERO, how, hs, Color.TRANSPARENT) > w - 94.0: hs -= 1
			UI.rich(ci, Vector2(x + 76, y + 60), how, hs, UI.PLUM_3)
		y += 92.0
	var who := BossManager.names_at(j.at) if j.at < n - 1 else "The Colossus"; var line := "Then: %s" % who; var ls := 23
	if j.at < n - 1: line += "   Next list: %s" % Journey.chapter(j.at + 1).t
	while ls > 15 and UI.width(line, ls, UI.black) > w: ls -= 1
	UI.text(ci, Vector2(cx, y + 16), line, ls, UI.RED_2, 1, UI.black)
