class_name BuildOrders extends HudPart
## What the order keys would do right now, each with its full price. Only orders with something to do are listed.
## Leaves room for the D-pad caps beside the big card.
const W := 500.0
const ROW := 46.0
var _s := Vector2.ZERO
var _rows: Array[Dictionary] = []

func _process(dt: float) -> void:
	clock += dt
	var p := Game.player; var on := p != null and p.build_mode and not p.orders.is_empty() and p._run_from == Vector3.INF
	if on: _rows = _list(p)
	_s = UI.spring(_s, 1.0 if on and not _rows.is_empty() else 0.0, dt, 240, 23)
	visible = _s.x > 0.02 and not _rows.is_empty()
	if visible: paint(dt, 60.0 if absf(_s.y) > 0.02 else 12.0)

func _list(p: PlayerController) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; var o := p.orders; var pad := Pad.active; var hold := "Hold "
	var plan := Game.build.plan
	var left := plan.undo_left()
	if left > 0.0: out.append({"t": "[build_undo] %s" % ("Move them back" if plan.mine.what == "Moved" else ("Take back %d pieces" % plan.mine.n if plan.mine.n > 1 else "Take that back")), "c": plan.mine.cost, "f": left / BuildPlan.UNDO_TIME, "free": true})
	var fix: Dictionary = o.fix
	if fix.count > 0 or fix.lost + fix.hurt > 0:
		var bits := PackedStringArray()
		if fix.lost > 0: bits.append("rebuild %d" % fix.lost)
		if fix.hurt > 0: bits.append("repair %d" % fix.hurt)
		var some: bool = fix.count < fix.lost + fix.hurt
		out.append({"t": "[build_fix] %s%s" % [" and ".join(bits).capitalize() if bits.size() == 1 else "Rebuild %d, repair %d" % [fix.lost, fix.hurt], " (money for %d)" % fix.count if some else ""], "c": fix.cost, "hot": true})
	var move: Dictionary = o.move
	if not move.is_empty() and move.list.size() > 0:
		out.append({"t": "%s[build_move] %s %s, %d m" % [hold if pad else "", "Move up" if move.dz < 0.0 else "Pull back", move.what if move.what != "" else "%d walls" % move.list.size(), roundi(absf(move.dz))], "c": move.cost})
	var up: Dictionary = o.up
	if up.total > 0:
		var words := "%s[build_upgrade] Upgrade %s: %d" % [hold, o.name, up.total]
		if up.count > 0 and up.count < up.total: words += " (money for %d)" % up.count
		out.append({"t": words, "s": "%s[build_upgrade] Upgrade all %d" % [hold, up.total], "c": up.cost if up.count > 0 else up.full})
	return out

func _draw() -> void:
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * (W + 60.0); var y := size.y - _rows.size() * (ROW + 6.0)
	for i in _rows.size():
		var r := _rows[i]; var box := Rect2(x, y + i * (ROW + 6.0), W, ROW)
		UI.plate(ci, box, UI.PLUM, {"r": 14, "lip": 5.0, "ink": 4.0, "wonk": 1.5, "seed": 30 + i, "shine": false, "shadow": false, "inset": UI.RED if r.has("hot") else Color.TRANSPARENT, "inset_gap": 3.0, "inset_w": 2.5})
		# The time left to change your mind runs down along the bottom.
		if r.has("f"): UI.rr(ci, Rect2(box.position + Vector2(12, ROW - 12), Vector2((W - 24) * float(r.f), 4)), 2, UI.GOLD)
		var cost_w := 0.0; var fs := 21; var t: String = r.t
		for k in Economy.KEYS: if int(r.c.get(k, 0)) > 0: cost_w += 34.0 + UI.width(UI._amt(r.c[k]), 20, UI.black)
		var room := W - 44.0 - maxf(cost_w, 50.0)
		# A long name beside a price in four parts: say it shorter instead of writing over the price.
		if r.has("s") and UI.rich(ci, Vector2.ZERO, t, 16, Color.TRANSPARENT) > room: t = r.s
		while fs > 13 and UI.rich(ci, Vector2.ZERO, t, fs, Color.TRANSPARENT) > room: fs -= 1
		UI.rich(ci, box.position + Vector2(14, ROW * 0.5 - 3), t, fs, UI.CREAM)
		if r.has("free") and cost_w > 0.0: UI.text(ci, box.position + Vector2(W - 14 - cost_w - 8, ROW * 0.5 - 3), "+", 22, UI.GREEN, 2, UI.black)
		if cost_w > 0.0 or not r.has("free"): UI.cost(ci, box.position + Vector2(W - 14, ROW * 0.5 - 3), r.c, 20, UI.CREAM, 2, not r.has("free"))
