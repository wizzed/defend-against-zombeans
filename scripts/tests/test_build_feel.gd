extends PlayKit
## Building by the row: drags, money that runs out half way, snapping, swaps. Real inputs (mouse, keys, pad) and the bot's.
## Undo, fix, group orders and moving the line: test_build_feel_b. Two machines: tools/pair_test.sh test_build_feel_net 27775.
func play() -> void:
	BuildSystem.homes = false
	await start()
	for part: Array in [["drag", _drag], ["poor", _poor], ["snap", _snap], ["swap", _swap], ["hands", _hands], ["clicks", _clicks], ["carry", _carry_one], ["sell", _sell], ["pad", _pad]]:
		if want(part[0]): await start(); await (part[1] as Callable).call()

# ---------------------------------------------------------------- helpers shared with part b

func start() -> void: await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 12)); await steps(3)
## The row where the first walls go.
func row_z() -> float: return b.plan.line_z() if Terrain.canyon() else -15.0  # Clear of the ammo crate, and on the grid of walls and towers alike.
func walls() -> Array[Building]:
	var out: Array[Building] = []; out.append_array(b.of_kind("wall")); out.append_array(b.of_kind("gate")); return out
func purse() -> Dictionary: return Economy.bank.duplicate()
func spent(was: Dictionary) -> Dictionary:
	var out := {}
	for k: String in was: if int(was[k]) != int(Economy.bank[k]): out[k] = int(was[k]) - int(Economy.bank[k])
	return out
func same(a: Dictionary, c: Dictionary) -> bool:
	for k in Economy.KEYS: if int(a.get(k, 0)) != int(c.get(k, 0)): return false
	return true
func times(c: Dictionary, n: int) -> Dictionary:
	var o := {}
	for k: String in c: o[k] = int(c[k]) * n
	return o
## Out of the first minute's full refunds.
func age() -> void: for x: Building in b.buildings.values(): x.placed_at = -1000.0
## Ground to the north, so long rows fit. Leaves the middle and x = 18 free.
func more_ground() -> void:
	for z: float in ([-36.0, -54.0, -72.0, -90.0] if Terrain.canyon() else [-40.0, -80.0]): b.place_free("relay", ground(0, z))
	await steps(3)
func over(at: Vector3) -> void:
	if not p.overhead: p._set_overhead(true)
	for k in 60: if p._over < 0.999: await steps(1)  # The camera takes a moment to rise.
	p._over_pos = ground(at.x, at.z); await steps(2); await get_tree().process_frame; await get_tree().process_frame
	p.set_cursor(p.camera.unproject_position(ground(at.x, at.z))); await steps(2)
## Press at a, pull to z, let go: from above, or standing at the player's spot.
func pull(id: String, a: Vector3, z: Vector3, above := true) -> void:
	p.select_building(id)
	if above: await over(a)
	else: p._set_overhead(false); await secs(0.6); face(ground(a.x, a.z)); await steps(2)
	p.bot_hold("fire", true); await steps(3)
	if Game.flag("dbg"): note("from %s at %s, camera %s, %s" % [p._run_from, p.build_point(), p.camera.global_position, p.cursor()])
	if above: await over(z)
	else: face(ground(z.x, z.z)); await steps(3)
	if Game.flag("dbg"): note("to %s, camera %s, %s" % [p.build_point(), p.camera.global_position, p.cursor()])
	p.bot_hold("fire", false); await steps(3)
	if Game.flag("dbg"): note("%s %s to %s: %s" % [id, a, z, walls().map(func(x: Building) -> String: return "%s%s" % [x.data.id[0], Vector2(x.position.x, x.position.z)])])
## Neighbours share an end: no hole a zombie fits through.
func chained(list: Array[Building], step: float) -> bool:
	for i in list.size() - 1: if absf(Vector2(list[i].position.x - list[i + 1].position.x, list[i].position.z - list[i + 1].position.z).length() - step) > 0.6: return false
	return true

# ---------------------------------------------------------------- parts

func _drag() -> void:
	var z := row_z(); var was := purse(); await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); var w := walls()
	check(w.size() == 8 and chained(w, 4.0) and w.all(func(x: Building) -> bool: return x.position.z == w[0].position.z and x.rot % 4 == 0), "29 m from above is 8 walls end to end (%d)" % w.size()); check(same(spent(was), {"usd": 25 * w.size()}), "paid for each one: %s" % spent(was))
	# Straight away from the enemy.
	await sweep(); was = purse(); p.build_rot = 0; await pull("wood_wall", Vector3(20, 0, 14), Vector3(20.5, 0, -10)); w = walls(); check(w.size() == 7 and w.all(func(x: Building) -> bool: return x.rot % 4 == 2) and chained(w, 4.0), "north turns the walls by itself (%d)" % w.size())
	# The longest one, and longer than that.
	await sweep(); await more_ground(); was = purse(); await pull("wood_wall", Vector3(18, 0, 1), Vector3(18, 0, -99)); w = walls(); check(w.size() == 26 and chained(w, 4.0) and same(spent(was), {"usd": 650}), "100 m is 26 walls for %s (%d) %s" % [spent(was), w.size(), "" if w.size() == 26 else b.why_not("wood_wall", b.snap(Vector3(18, 0, -22), "wood_wall", 2), 2) + str(b.snap(Vector3(18, 0, -22), "wood_wall", 2))])
	for x in w: b.ev_removed(x.uid, false)
	was = purse(); await pull("wood_wall", Vector3(18, 0, 9), Vector3(18, 0, -110)); w = walls(); check(w.size() == 26 and same(spent(was), {"usd": 650}), "longer than that stops at 26 (%d)" % w.size())
	for x in w: b.ev_removed(x.uid, false)
	# Diagonals, all four ways.
	for d: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var a := Vector3(-19.5 if d.x > 0 else -7.5, 0, 17.5 if d.y < 0 else 5.5) if not Terrain.canyon() else Vector3(-34.5 if d.x > 0 else -20.5, 0, 14.5 if d.y < 0 else 4.5)
		was = purse(); await pull("wood_wall", a, a + Vector3(d.x, 0, d.y) * 12.0); w = walls(); check(w.size() == 5 and w.all(func(x: Building) -> bool: return x.rot & 1 == 1) and chained(w, 4.24) and same(spent(was), {"usd": 125}), "diagonal %s: %d walls" % [d, w.size()])
		for x in w: b.ev_removed(x.uid, false)
	# Out of the player's own eyes, 60 m away.
	if Terrain.canyon():
		p.teleport(ground(-30, -8)); await secs(0.3); was = purse(); await pull("wood_wall", Vector3(-30, 0, -18), Vector3(25, 0, -18), false); w = walls(); check(w.size() >= 14 and chained(w, 4.0) and same(spent(was), {"usd": 25 * w.size()}), "first person, 55 m: %d walls" % w.size())
	else:
		p.teleport(ground(18, 20)); await secs(0.3); was = purse(); await pull("wood_wall", Vector3(18, 0, 13), Vector3(18, 0, -42), false); w = walls(); check(w.size() >= 13 and chained(w, 4.0) and same(spent(was), {"usd": 25 * w.size()}), "first person, 55 m: %d walls" % w.size())
	# Traps in rows, gates one at a time.
	await sweep(); was = purse(); await pull("spikes", Vector3(18, 0, 14), Vector3(18, 0, 1)); check(b.count("spikes") == 4, "spikes in a row (%d)" % b.count("spikes"))
	var sum := 0; for x in b.of_kind("hazard"): sum += x.paid_usd
	check(same(spent(was), {"usd": sum}), "each at its own price (%d)" % sum); await pull("gate", Vector3(-20, 0, 14), Vector3(-20, 0, 2)); check(b.count("gate") == 1, "a gate stays one gate (%d)" % b.count("gate"))
	# Changing your mind.
	was = purse(); p.select_building("wood_wall"); await over(Vector3(-8, 0, 20)); p.bot_hold("fire", true); await steps(3); await over(Vector3(8, 0, 20)); p.bot_press("alt_fire"); await steps(3); p.bot_hold("fire", false); await steps(4); check(b.count("wood_wall") == 0 and spent(was).is_empty() and p.build_mode and p.overhead, "right click drops the row and nothing else")
	# One quick click.
	await over(Vector3(0, 0, 22)); p.bot_press("fire"); await steps(4); check(b.count("wood_wall") == 1, "a click is one wall")

func _poor() -> void:
	var z := row_z(); Economy.bank = {"usd": 135}; await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); check(walls().size() == 5 and Economy.bank.usd == 10, "$135 buys 5 of 8, $%d left" % Economy.bank.usd)
	await sweep(); rich(); var st1 := int(DB.building("steel_wall").cost.usd); Economy.bank.usd = st1 * 2 + 9; var was := purse(); await pull("steel_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); check(walls().size() == 2 and same(spent(was), {"usd": st1 * 2}), "gold for 2 is 2 steel walls: %s" % spent(was))
	await sweep(); Economy.bank = {"usd": 20}; await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); check(walls().is_empty() and Economy.bank.usd == 20, "no money, no walls")
	# Something is in the way half way along.
	rich(); b.place_free("barracks", ground(1, z)); await steps(2); was = purse(); await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); var n := walls().size(); check(n > 4 and n < 8 and same(spent(was), {"usd": 25 * n}), "a camp in the way: %d walls, %s" % [n, spent(was)])
	await sweep(); b.place_free("watchtower", ground(1, z + 1)); await steps(2); was = purse(); await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); check(walls().size() == 8 and b.of_kind("turret").size() == 1, "in front of a tower the row goes on (%d walls)" % walls().size())
	# Nobody can order what the preview would refuse.
	await sweep(); was = purse()
	cmd(&"build", &"cmd_place_run", ["wood_wall", Vector3(0, 0, -400), 0, 0, 5]); cmd(&"build", &"cmd_place_run", ["wood_wall", Vector3(NAN, 0, 0), 0, 0, 5]); cmd(&"build", &"cmd_place_run", ["gatling", ground(0, 20), 0, 0, 5]); cmd(&"build", &"cmd_place_run", ["town_hall", ground(0, 20), 0, 0, 1]); cmd(&"build", &"cmd_place_run", ["nonsense", ground(0, 20), 0, 0, 1])
	check(b.buildings.size() == 3 and spent(was).is_empty(), "nonsense orders build nothing"); cmd(&"build", &"cmd_place_run", ["wood_wall", b.snap(ground(18, 14), "wood_wall", 2), 2, 2, 9999]); check(walls().size() <= 26 and same(spent(was), {"usd": 25 * walls().size()}), "9999 walls are cut to size (%d)" % walls().size())

func _snap() -> void:
	var pl := b.plan; var z := row_z()
	if Terrain.canyon():
		var bad := []
		for dz: float in [-2.5, -1.0, 0.0, 1.0, 2.5]: var m := pl.magnet(ground(5.3, z + dz), "wood_wall", 0); if m.z != z: bad.append([dz, m.z])
		check(bad.is_empty() and z >= b.front() - 0.03 and z < b.front() + 2.1, "within 2.5 m a wall jumps onto the front line at %.0f (border %.0f) %s" % [z, b.front(), bad])
		check(pl.magnet(ground(5, z + 6.0), "wood_wall", 0).z != z, "6 m behind it stays where you point")
	var a := b.place_free("wood_wall", ground(-18, 18)); var bad2 := []
	for off: Vector3 in [Vector3(5.6, 0, 0.9), Vector3(4.2, 0, 1.4), Vector3(2.9, 0, -0.8), Vector3(-5.6, 0, 0.5)]:
		var m := pl.magnet(a.position + off, "wood_wall", 0); if absf(absf(m.x - a.position.x) - 4.0) > 0.01 or absf(m.z - a.position.z) > 0.01 or b.snap(m, "wood_wall", 0).distance_to(m) > 0.01: bad2.append([off, m - a.position])
	check(bad2.is_empty(), "a wall pulls the next one to its end %s" % str(bad2)); bad2 = []
	for off: Vector3 in [Vector3(1.5, 0, 3.5), Vector3(-1.2, 0, 3.4), Vector3(3.4, 0, 1.4), Vector3(1.4, 0, -3.3)]:
		var m := pl.magnet(a.position + off, "wood_wall", 2); if b._overlap(DB.building("wood_wall"), m, 2) != null or not BuildSystem.boxes_touch(m, Vector2(4, 2), PI * 0.5, a.position, Vector2(4, 2), 0.0, -0.1) or b.snap(m, "wood_wall", 2).distance_to(m) > 0.01: bad2.append([off, m - a.position])
	check(bad2.is_empty(), "corners close flush %s" % str(bad2))
	# What the ghost shows is what the host builds, over the whole yard.
	var odd := []; seed(5)
	for k in 200:
		var rot := randi() % 8; var id: String = ["wood_wall", "gate"][k % 2]; var at := ground(randf_range(-26, 26), randf_range(-26, 26)); var o := pl.drag(id, at, at + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14)), rot); var plan := pl.run(o.id, o.from, o.rot, o.dir, o.n); var was := purse(); var had := b.buildings.size(); var gone := 0
		for r: Dictionary in plan.rows: if r.state == BuildPlan.OK and r.swap: gone += 1
		cmd(&"build", &"cmd_place_run", [o.id, o.from, o.rot, o.dir, o.n])
		if b.buildings.size() - had != plan.count - gone or not same(spent(was), plan.cost): odd.append([id, at, plan.count, b.buildings.size() - had, plan.cost, spent(was)])
		for r: Dictionary in plan.rows: if r.state == BuildPlan.OK: if not walls().any(func(x: Building) -> bool: return x.data.id == id and x.position.is_equal_approx(r.at)): odd.append([id, r.at])
		if k % 12 == 11: for x in walls(): b.ev_removed(x.uid, false)
	check(odd.is_empty(), "200 random drags: the preview is what gets built and paid %s" % str(odd.slice(0, 3)))

func _swap() -> void:
	var z := row_z(); await pull("wood_wall", Vector3(-14, 0, z), Vector3(15, 0, z)); age(); var w := walls(); var mid := w[4].position; var n := w.size(); var was := purse()
	p.select_building("gate"); await over(mid + Vector3(0.7, 0, 0.6)); check(b.ghost._row.size() == 1 and p.note_ok, "a gate over a wall is news: %s" % Game.hud.reticle.prompt_text); p.bot_press("fire"); await steps(4)
	check(b.count("gate") == 1 and walls().size() == n and b.of_kind("gate")[0].position == mid, "the gate takes the wall's place"); check(same(spent(was), {"usd": int(DB.building("gate").cost.usd) - 20}), "for the difference: %s" % spent(was))
	# A stronger row over a weaker one, longer than it.
	was = purse(); w = walls(); var x0 := w[0].position; await pull("steel_wall", x0 + Vector3(-8, 0, 0), x0 + Vector3(12, 0, 0)); var st := b.count("steel_wall"); var took := n - 1 - b.count("wood_wall")
	check(took == 4 and st >= 5, "steel over wood: 4 swapped, %d new" % (st - took)); check(same(spent(was), {"usd": st * int(DB.building("steel_wall").cost.usd) - took * 20}), "for the difference: %s" % spent(was))
	# Not the other way round, and not with itself.
	was = purse(); var before := b.buildings.keys(); await pull("wood_wall", x0, x0 + Vector3(8, 0, 0)); check(b.buildings.keys() == before and spent(was).is_empty(), "wood does not replace steel"); await pull("steel_wall", x0, x0 + Vector3(4, 0, 0)); check(b.buildings.keys() == before and spent(was).is_empty(), "nor steel steel")
	# Levels are paid back too, damage is not.
	var s2 := walls().filter(func(x: Building) -> bool: return x.data.id == "wood_wall")[0] as Building; up(s2); age(); s2.hp = s2.max_hp() * 0.5; var back := b.sell_value(s2); was = purse(); var tw := DB.building("titan_wall").cost.duplicate(); tw.usd = maxi(0, int(tw.usd) - int(back.usd)); cmd(&"build", &"cmd_place_run", ["titan_wall", s2.position, s2.rot, 0, 1]); check(same(spent(was), tw), "a half broken level 3 wall counts for $%d: %s" % [back.usd, spent(was)])
	# Zombies cannot walk through while it happens.
	var nav := h.nav; var holes := 0; for x in walls(): for c in x.cells: if nav.block[c] == 0: holes += 1
	check(holes == 0, "every wall still blocks its ground (%d open cells)" % holes)

## The real mouse and keyboard.
func _hands() -> void:
	p.virtual_input = false; Pad.use(false); var z := row_z(); await key(KEY_B); await steps(3); check(p.build_mode, "B opens building"); await key(KEY_4); await key(KEY_ENTER); await secs(0.7); check(p.overhead and p.build_id == "wood_wall", "4: walls from above (%s)" % p.build_id)
	await point(Vector3(-14, 0, z)); var was := purse(); mouse(MOUSE_BUTTON_LEFT, true); await steps(4); await point(Vector3(5, 0, z)); check(walls().is_empty(), "nothing stands before the button is let go"); mouse(MOUSE_BUTTON_LEFT, false); await steps(5); var n := walls().size(); check(n >= 5 and same(spent(was), {"usd": 25 * n}), "drag with the mouse: %d walls" % n)
	await key(KEY_Z); await steps(4); check(walls().is_empty() and same(purse(), was), "Z takes them back, all of the money too")
	await key(KEY_B); await key(KEY_4); await key(KEY_ENTER); await steps(3)
	await point(Vector3(0, 0, 20)); var r := p.build_rot; await key(KEY_R); await steps(2); check(p.build_rot == r + 1, "R turns"); await key(KEY_R); await steps(2); mouse(MOUSE_BUTTON_LEFT, true); await steps(3); mouse(MOUSE_BUTTON_LEFT, false); await steps(4); check(walls().size() == 1 and walls()[0].rot % 4 == 2, "a single click keeps the turn"); await point(walls()[0].position); Game.siren.ev_volume(20); await key(KEY_X); await steps(4); check(walls().size() == 1 and Game.siren.volume == 0, "X in build mode stops the Siren and sells nothing"); Game.siren.ev_relaxed(true); await steps(10); check(p._prompt.begins_with("Hold T to sell Wood Wall for $"), "the prompt says how: %s" % p._prompt); await key(KEY_T); await steps(4); check(walls().size() == 1, "a tap of T sells nothing"); await key(KEY_T, 40); await steps(4); check(walls().is_empty(), "T held sells it")
	await key(KEY_5); await key(KEY_ENTER); await steps(2); check(p.build_id == "watchtower" or DB.building(p.build_id).kind == "turret", "5 is turrets (%s)" % p.build_id); await point(Vector3(9, 0, 21)); mouse(MOUSE_BUTTON_LEFT, true); await steps(3); mouse(MOUSE_BUTTON_LEFT, false); await steps(4); check(b.of_kind("turret").size() == 1, "one click, one turret")
	await key(KEY_E); await steps(4); check(b.of_kind("turret")[0].level == 2, "E tapped is one level"); await key(KEY_E, 40); await steps(4); check(b.of_kind("turret")[0].level == 3, "E held upgrades what is in view")
	mouse(MOUSE_BUTTON_RIGHT, true); await steps(2); mouse(MOUSE_BUTTON_RIGHT, false); await steps(3); check(not p.overhead and not p.build_mode, "nothing in hand: a right click comes down and stops building"); await key(KEY_B); await steps(3); check(p.build_mode, "B builds again"); await key(KEY_B); await steps(3); check(not p.overhead and not p.build_mode, "B closes the menu and stops building")
	await key(KEY_B); await key(KEY_5); await key(KEY_ENTER); await steps(3); var had := p.build_id; var slot: int = p.weapons.current
	for w: int in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN]: mouse(w, true); await steps(1); mouse(w, false); await steps(2)
	check(had != "" and p.build_id == had and not p.picking and p.weapons.current == slot, "the wheel changes neither the building in hand nor the gun (%s)" % p.build_id)
	mouse(MOUSE_BUTTON_RIGHT, true); await steps(2); mouse(MOUSE_BUTTON_RIGHT, false); await steps(3); check(p.build_mode and p.build_id == "", "a right click empties the hand"); mouse(MOUSE_BUTTON_RIGHT, true); await steps(2); mouse(MOUSE_BUTTON_RIGHT, false); await steps(3); check(not p.build_mode, "a second one leaves")
	p.virtual_input = true
func key(code: Key, hold := 2) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = d; Input.parse_input_event(e); await steps(hold if d else 2)
func mouse(i: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = i; e.pressed = down; e.position = p.cursor(); Input.parse_input_event(e)
## Moves the view and the real pointer over a spot.
func point(at: Vector3) -> void:
	p._over_pos = ground(at.x, at.z); await steps(2); await get_tree().process_frame; await get_tree().process_frame
	var e := InputEventMouseMotion.new(); e.position = p.camera.unproject_position(ground(at.x, at.z)); e.relative = Vector2(3, 0); get_viewport().push_input(e, true); await steps(2)

## B brings the menu and the pointer, from above. Choosing puts both away, and nothing gets built on the way.
## A click on a tower picks it up, the next click puts it down as it was. The right button moves the view.
func _carry_one() -> void:
	# How far it reaches, at the level it has: pointed at, and in the hand.
	var far := func(m: MeshInstance3D) -> float: return m.mesh.get_aabb().size.x * 0.5
	for id: String in ["magnet_pylon", "watchtower"]:
		var c := lay(id, ground(8, 14)); c.level = c.data.max_level(); await secs(0.2); var want: float = BuildGhost.reach_of(c.data, c.level)[0][0]; p.select_building(""); p.picked(); await over(c.position); await secs(0.3)
		check(is_same(b.ghost._reaches[0], c) and absf(far.call(b.ghost._reaches[2].get_child(0)) - want) < 1.5 and want > float(BuildGhost.reach_of(c.data)[0][0]) + 1.0, "%s at its best level shows %.0f m" % [c.data.name, want]); if Game.flag("pic"): await secs(1.0); get_viewport().get_texture().get_image().save_png(Game.arg("out", "") + id + ".png")
		var it := c.position; p.bot_hold("fire", true); await steps(3); await over(it + Vector3(-4, 0, 0)); await steps(4); check(p._carried == c and absf(far.call(b.ghost._rings[0]) - want) < 1.5, "and in the hand too"); await over(it); p.bot_hold("fire", false); await steps(4); b.damage(c.uid, 1e9); await secs(0.3)
	var t := lay("watchtower", ground(-6, 20)); t.level = 2; t.hp = t.max_hp() * 0.6; await secs(0.3); var hp := t.hp; var was := purse(); var n := b.buildings.size(); var from := t.position
	# Something in hand: a click builds or is refused, it never selects or lifts what stands there.
	p.select_building("watchtower"); p.picked(); await over(from); p.bot_hold("fire", true); await steps(3); await over(from + Vector3(4, 0, 0)); await over(from); await steps(2)
	check(p.chosen() == null and p._carried == null and p.build_id == "watchtower" and t.position == from, "with a building in hand a click on a tower does not select it (%s)" % p._prompt); p.bot_hold("fire", false); await steps(3)
	for q: Building in b.buildings.values().filter(func(q: Building) -> bool: return q != t and q.data.id == "watchtower"): b.damage(q.uid, 1e9)
	await secs(0.3); p.select_building(""); p.picked(); await over(from); was = purse(); n = b.buildings.size(); p.bot_hold("fire", true); await steps(3)
	check(p.chosen() == t and p._carried == null and p.build_id == "" and b.buildings.size() == n and same(purse(), was), "a click on it only selects it (%s)" % p._prompt); p.bot_hold("fire", false); await steps(3)
	await over(Vector3(8, 0, 22)); await steps(3); check(p.chosen() == t and p._carried == null and t.position == from and not b.ghost.visible, "let go, moving the pointer moves nothing")
	await over(from); p.bot_hold("fire", true); await steps(3); await over(Vector3(8, 0, 22)); await steps(3); check(p._carried == t and b.ghost.visible and t.position == from, "held and dragged, the hologram follows the pointer"); p.bot_hold("fire", false); await steps(4)
	check(p._carried == null and p.chosen() == t and t.position.distance_to(from) > 8.0 and t.level == 2 and absf(t.hp - hp) < 1.0 and same(purse(), was) and b.buildings.size() == n, "letting go puts it down: same level, same health, no charge, nothing else built")
	check(p.build_id == "" and not b.ghost.visible, "and nothing is in hand afterwards"); check(b.in_radius(t.position, 1.0).has(t) and not b.in_radius(from, 1.0).has(t), "and the old place is free")
	var at := t.position; await over(at); p.bot_hold("fire", true); await steps(3); await over(b.town_hall.position); await steps(3); p.bot_hold("fire", false); await steps(3); check(t.position == at and p._carried == null, "let go where there is no room it stays")
	await over(Vector3(-2, 0, 24)); p.bot_press("fire"); await steps(3); check(p.chosen() == null and b.buildings.size() == n, "a click on the ground lets go of it")
	await over(b.town_hall.position); p.bot_press("fire"); await steps(3); await over(Vector3(9, 0, 23)); await steps(2); check(p._carried == null, "the Town Hall stays where it is"); p._choose(null)
	p._choose(null); p.select_building("watchtower"); p.picked(); await steps(4); var c := p._over_pos; var y0 := p.yaw; n = b.buildings.size()
	p.bot_hold("alt_fire", true); await steps(2); p._turn_view(Vector2(120, 0)); await steps(3); check(p.turning and absf(p.yaw - y0) > 0.1 and p._over_pos.distance_to(c) < 0.01, "the right button held turns the view, and moves nothing (%.2f)" % (p.yaw - y0))
	p.bot_hold("alt_fire", false); await steps(3); check(not p.turning and p.build_id == "watchtower" and p.build_mode, "let go: the building is still in hand")
	p.bot_hold("alt_fire", true); await steps(3); p.bot_hold("alt_fire", false); await steps(3); check(p.build_id == "" and p.build_mode and p.overhead and not b.ghost.visible and b.buildings.size() == n, "a quick right click lets go of it, and stays in the building view")
	p.bot_hold("alt_fire", true); await steps(2); p._turn_view(Vector2(120, 0)); await steps(3); p.bot_hold("alt_fire", false); await steps(3); check(p.build_mode and p.overhead, "turning the view with nothing in hand does not leave")
	p.bot_hold("alt_fire", true); await steps(3); p.bot_hold("alt_fire", false); await steps(3); check(not p.build_mode and not p.overhead and b.buildings.size() == n, "a quick right click with nothing in hand leaves the building view")
	p.set_build_mode(true); p.open_menu(); await steps(3); p.bot_hold("alt_fire", true); await steps(3); p.bot_hold("alt_fire", false); await steps(3); check(not p.build_mode and not p.overhead, "and so it does from the open menu")
	p.set_build_mode(true); p.picked(); p.build_id = ""; await steps(3)
func _clicks() -> void:
	p.virtual_input = false; Pad.use(false); if p.build_mode: p.set_build_mode(false)
	var bar := Game.hud.build_bar; p.teleport(ground(0, 26)); p.yaw = 0.0
	for up: bool in [true]:
		var how := "from above" if up else "on foot"; var was := purse(); var n := b.buildings.size()
		await key(KEY_B); await secs(0.8); check(p.build_mode and p.picking and p.menu_open() and p.overhead == up and bar._s.x > 0.9, "%s: the menu is up with a pointer" % how)
		var yaw := p.yaw; var look := InputEventMouseMotion.new(); look.position = Vector2(300, 200); look.relative = Vector2(90, 0); get_viewport().push_input(look, true); await steps(2); check(p.yaw == yaw and p.cursor() == Vector2(300, 200), "the mouse moves the pointer, not the view")
		if not up: var d := InputEventMouseButton.new(); d.button_index = MOUSE_BUTTON_LEFT; d.pressed = true; Input.parse_input_event(d); await steps(3); mouse(MOUSE_BUTTON_LEFT, false); await steps(3)
		for c: int in [5, 8, 4, 5]:
			await _press(bar, func(q: Array) -> bool: return q[1] == c); check(bar.cat == c and p.picking, "a click opens %s" % DB.CATEGORIES[c])
		check(b.buildings.size() == n and same(purse(), was) and not b.ghost.visible, "nothing built behind the menu, no hologram yet")
		for k: int in [2, 1]:
			await _press(bar, func(q: Array) -> bool: return q[1] == 0 and q[2] == k); var id: String = bar._lists[5][k]
			check(p.build_id == id and not p.picking and p.build_mode, "a click picks the %s and the menu goes" % DB.building(id).name); check(b.buildings.size() == n, "that click builds nothing")
			await secs(0.7); check(bar._s.x < 0.05 and bar._slim.x > 0.9 and b.ghost.visible, "only the small plate stays, and the hologram is there"); await key(KEY_B); await secs(0.6); check(p.build_mode and p.picking and bar._s.x > 0.9, "B brings the menu back")
		# Pressed on a card, dragged onto the ground, let go there.
		await _press(bar, func(q: Array) -> bool: return q[2] == 0, false)
		if up: await point(Vector3(9, 0, 21))
		else: face(ground(6, 20))
		await secs(0.4); check(b.buildings.size() == n, "a press that began on the menu builds nothing outside it"); mouse(MOUSE_BUTTON_LEFT, false); await steps(4)
		mouse(MOUSE_BUTTON_LEFT, true); await steps(4); mouse(MOUSE_BUTTON_LEFT, false); await steps(4); check(b.buildings.size() == n + 1 and b.count("watchtower") > 0, "the next click on the ground builds it (%s, %s)" % [p.build_id, p._prompt])
		check(p.build_id == "" and not p.picking and p.build_mode, "after it the hand is empty (%s)" % p.build_id); mouse(MOUSE_BUTTON_LEFT, true); await steps(3); mouse(MOUSE_BUTTON_LEFT, false); await steps(3); check(p.chosen() == null, "a quick second click does not grab it"); await secs(0.6); mouse(MOUSE_BUTTON_LEFT, true); await steps(3); mouse(MOUSE_BUTTON_LEFT, false); await steps(3); check(p.chosen() != null, "a later one selects it"); p._choose(null); await point(Vector3(3, 0, 23)); await secs(0.3); check(not b.ghost.visible, "no hologram"); n = b.buildings.size(); mouse(MOUSE_BUTTON_LEFT, true); await steps(4); mouse(MOUSE_BUTTON_LEFT, false); await steps(4); check(b.buildings.size() == n, "another click builds nothing")
		await key(KEY_B); await secs(0.8); check(p.picking and not b.ghost.visible, "B: the shelf again"); await get_tree().process_frame
		for go: Array in [[func(q: Array) -> bool: return q[2] == 1, true, "over a building its card is there"], [func(q: Array) -> bool: return q[1] == 6, false, "over a tab it is gone"], [func(q: Array) -> bool: return q[2] == 1, true, "and back"]]:
			await secs(0.3); var spot: Vector2 = bar.get_global_transform_with_canvas() * (bar._hits.filter(go[0])[0][0] as Rect2).get_center(); var mv := InputEventMouseMotion.new(); mv.relative = Vector2(3, 0); mv.position = spot; get_viewport().push_input(mv, true); p.set_cursor(spot); await secs(0.25); check(bar.shown() == go[1], "%s (%s over %d, %s, %s)" % [go[2], p.cursor(), bar._hover, bar._looked, p.picking])
		await key(KEY_4); await secs(0.4); check(p.picking and bar.cat == 4, "a number opens that shelf"); await key(KEY_B); await steps(3); check(not p.build_mode and not p.picking and not p.overhead, "B again leaves"); await sweep()
	p.virtual_input = true
func _press(bar: BuildBar, which: Callable, off := true) -> void:
	await get_tree().process_frame; await get_tree().process_frame
	var i := bar._hits.find_custom(which); check(i >= 0, "it is on the screen"); var at: Vector2 = bar.get_global_transform_with_canvas() * (bar._hits[i][0] as Rect2).get_center()
	var e := InputEventMouseMotion.new(); e.position = at; e.relative = Vector2(3, 0); get_viewport().push_input(e, true); p.set_cursor(at); await steps(2)
	for d: bool in ([true, false] if off else [true]):
		var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; m.pressed = d; m.position = get_viewport().get_final_transform() * at; Input.parse_input_event(m); await steps(3)

## Selling on foot: the wrench and one held key.
func _sell() -> void:
	p.virtual_input = false; Pad.use(false); if p.build_mode: p.set_build_mode(false)
	var at := b.snap(ground(-9, 14), "watchtower", 0); var a := b.place_free("watchtower", at); var c := b.place_free("watchtower", b.snap(ground(-3, 14), "watchtower", 0)); await steps(3); age()
	p.teleport(ground(-6, 19 if Terrain.canyon() else 10)); p.weapons.equip(4, "wrench"); await secs(0.6); face(a.center()); await secs(0.4)
	check(p.aims_sale() and p._prompt.contains("Hold T to sell"), "the wrench on a tower says so: %s" % p._prompt)
	var was := purse(); var worth := b.sell_value(a); await key(KEY_T, 4); await steps(4); check(is_instance_valid(a) and b.count("watchtower") == 2 and not (Game.hud.any_open()), "a tap sells nothing and opens nothing")
	var e := InputEventKey.new(); e.physical_keycode = KEY_T; e.keycode = KEY_T; e.pressed = true; Input.parse_input_event(e); await secs(0.6)
	check(b.count("watchtower") == 1, "held it does"); check(int(Economy.bank.usd) - int(was.usd) == int(worth.usd), "for %s" % worth)
	face(c.center()); await secs(0.9); check(b.count("watchtower") == 0, "still held: the next one in view goes too")
	e = InputEventKey.new(); e.physical_keycode = KEY_T; e.keycode = KEY_T; Input.parse_input_event(e); await steps(3)
	# What the village came with stays.
	var hall := b.town_hall; p.teleport(hall.position + Vector3(0, 0, hall.data.size.y * 0.5 + 3.0)); await steps(4); face(hall.center()); await secs(0.4); check(not p.aims_sale() and not p._prompt.contains("sell"), "nobody sells the Town Hall (%s)" % p._prompt)
	p.virtual_input = true

## A controller, with its shared tap and hold buttons.
func _pad() -> void:
	p.virtual_input = false; p.teleport(ground(0, row_z() + 14)); p.yaw = 0.0; joy(JOY_BUTTON_DPAD_UP, true); await steps(3); joy(JOY_BUTTON_DPAD_UP, false); await secs(0.7); check(Pad.active and p.overhead, "D-pad up: from above"); Game.hud.build_bar.select_id("wood_wall"); await steps(2)
	await spot(Vector3(-14, 0, row_z())); var was := purse(); stick(JOY_AXIS_TRIGGER_RIGHT, 1.0); await steps(4)
	# The right stick pulls the row, the left one brings the view along.
	stick(JOY_AXIS_RIGHT_X, 1.0); await secs(0.4); stick(JOY_AXIS_RIGHT_X, 0.0); await steps(3); var going := b.ghost._row.size(); check(going > 1, "the row follows the stick (%d)" % going); stick(JOY_AXIS_TRIGGER_RIGHT, 0.0); await steps(5); var n := walls().size(); check(n == going and same(spent(was), {"usd": 25 * n}), "RT let go builds it: %d walls" % n)
	await push(JOY_BUTTON_X, 3); check(walls().is_empty() and same(purse(), was), "X tapped takes the row back"); await spot(Vector3(-6, 0, 20)); stick(JOY_AXIS_TRIGGER_RIGHT, 1.0); await steps(4); stick(JOY_AXIS_TRIGGER_RIGHT, 0.0); await steps(8); check(walls().size() == 1, "RT tapped: one wall"); await secs(6.8)
	await push(JOY_BUTTON_X, 3); check(walls().size() == 1, "too late to take back, and a tap never sells"); var r := p.build_rot; await push(JOY_BUTTON_Y, 3); check(p.build_rot == (r + 1) % 8, "Y tapped turns")
	await push(JOY_BUTTON_A, 40); check(walls()[0].level == 2, "A held upgrades"); b.damage(walls()[0].uid, 100.0); await secs(4.3); await push(JOY_BUTTON_LEFT_STICK, 3); check(walls()[0].ratio() > 0.999 and walls()[0].level == 2, "L3 tapped repairs"); await push(JOY_BUTTON_X, 30); check(walls().is_empty(), "X held sells")
	# B drops a row, then comes down, then stops.
	await spot(Vector3(-6, 0, 20)); stick(JOY_AXIS_TRIGGER_RIGHT, 1.0); await steps(4); await push(JOY_BUTTON_B, 3); stick(JOY_AXIS_TRIGGER_RIGHT, 0.0); await steps(4); check(walls().is_empty() and p.overhead, "B drops the row only"); await push(JOY_BUTTON_B, 3); check(not p.overhead and not p.build_mode, "then comes down and stops building")
	if Terrain.canyon():
		for k in 5: b.place_free("wood_wall", ground(-8 + k * 4, row_z()))
		var z := row_z(); b.place_free("relay", ground(14, -36)); await steps(4); joy(JOY_BUTTON_DPAD_UP, true); await steps(3); joy(JOY_BUTTON_DPAD_UP, false); await steps(4); r = p.build_rot; await push(JOY_BUTTON_Y, 40); check(walls()[0].position.z < z - 8.0 and p.build_rot == r, "Y held moves the line up (%.0f to %.0f) and turns nothing" % [z, walls()[0].position.z])
	Pad.use(false); p.virtual_input = true
func joy(i: JoyButton, down: bool) -> void: var e := InputEventJoypadButton.new(); e.button_index = i; e.pressed = down; e.pressure = 1.0 if down else 0.0; Input.parse_input_event(e)
func stick(a: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func push(i: JoyButton, hold: int) -> void: joy(i, true); await steps(hold); joy(i, false); await steps(5)
func spot(at: Vector3) -> void: p._over_pos = ground(at.x, at.z); await steps(2); await get_tree().process_frame; await get_tree().process_frame; p.set_cursor(p.camera.unproject_position(ground(at.x, at.z))); await steps(2)
