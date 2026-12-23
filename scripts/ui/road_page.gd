class_name RoadPage
## The whole road of the run on one card: every chapter with the boss at its end, and the jobs of the one being played.
static func draw(ci: RID, r: Rect2) -> void:
	var j := Game.journey
	UI.plate(ci, r, UI.CREAM, {"r": 40, "lip": 16.0, "ink": 8.0, "inset": UI.GREEN_2, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 6.0, "seed": 19, "screws": true, "shine": false})
	UI.text(ci, Vector2(r.get_center().x, r.position.y + 58), "The road ahead", 42, UI.INK, 1, UI.black)
	if j == null: return
	var road := Journey.road(); var n := road.size(); var jobs := j.jobs(); var top := r.position.y + 96.0
	var step := minf(58.0, (r.end.y - 40.0 - top) / (n + jobs.size() * 0.86)); var fs := int(minf(27.0, step * 0.62)); var y := top + step * 0.5; var x := r.position.x + 52.0; var end := r.end.x - 48.0
	for k in n:
		var c := Journey.chapter(k); var past := k < j.at; var here := k == j.at
		if here: UI.rr(ci, Rect2(r.position.x + 30, y - step * 0.48, r.size.x - 60, step * (0.98 + jobs.size() * 0.86)), 16, UI.CREAM_2)
		Glyphs.draw(ci, "check" if past else c.g, Vector2(x + 14, y), step * (0.62 if not here else 0.8), UI.GREEN if past else UI.RED if here else UI.MUTE, 3.5)
		UI.text(ci, Vector2(x + 46, y), "%d. %s" % [k + 1, c.t], fs + (3 if here else 0), UI.INK if here else UI.PLUM_3, 0, UI.black if here else null)
		var who := BossManager.names_at(k); var ws := fs - 5
		while ws > 12 and UI.width(who, ws) > 290.0: ws -= 1
		UI.text(ci, Vector2(end, y), who, ws, UI.RED if here else UI.PLUM_3, 2)
		y += step
		if not here: continue
		for i in jobs.size():
			var w := Journey.words(jobs[i]); var m := Journey.measure(jobs[i]); var ok := j.is_done(i); var yy := y - step * 0.07
			Glyphs.draw(ci, "check" if ok else w.g, Vector2(x + 60, yy), step * 0.52, UI.GREEN if ok else UI.tier_color(int(String(w.g).right(1)) - 1) if String(w.g).begins_with("tier") else UI.RED, 3.0)
			UI.text(ci, Vector2(x + 90, yy), w.t, fs - 2, UI.PLUM_3 if ok else UI.INK)
			UI.text(ci, Vector2(end, yy), "Done" if ok else "%d of %d" % m if int(m[1]) > 1 else "To do", fs - 4, UI.PLUM_3 if ok else UI.INK, 2, UI.black)
			y += step * 0.86
