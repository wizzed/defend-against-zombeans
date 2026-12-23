extends "res://scripts/tests/test_play_net.gd"
## Rows, swaps, undo, fixing and moving on two machines, and what a late joiner sees of them, of the land and of the HUD.
##   tools/pair_test.sh test_build_feel_net 27775 [ring]
func play() -> void:
	host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 150.0), "a friend joins"); Net.start_session(4242, 1_000_000, StringName(Game.arg("map", "canyon")))
	else: await _join(); Net.set_ready(true)
	check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active() and mate() != null, 60.0), "both are in the village")
	grab(); Game.hud.guide.off = true; await wait(1.0)
	if host: Game.director.process_mode = PROCESS_MODE_DISABLED; _bank(9000)
	var z := b.plan.line_z() if Terrain.canyon() else -15.0; await meet(1); await wait(0.6)
	# The client pulls a row.
	if not host: _row("wood_wall", Vector3(-14, 0, z), 7)
	check(await soon(func() -> bool: return b.count("wood_wall") == 7), "7 walls on both"); await _agree(2, "the client's row")
	if not host: check(b.plan.mine.get("n", 0) == 7, "the client may take it back"); _row("steel_wall", Vector3(-14, 0, z), 2); await soon(func() -> bool: return b.count("steel_wall") == 2); cmd(&"build", &"cmd_place_run", ["gate", b.of_kind("wall")[2].position, 0, 0, 1])
	else: check(b.plan.mine.is_empty(), "the host may not")
	check(await soon(func() -> bool: return b.count("gate") == 1 and b.count("steel_wall") == 2 and b.count("wood_wall") == 4), "swaps on both"); await _agree(3, "after swaps")
	# Nothing outside, nothing for nothing.
	if host: _bank(60, 0)
	await meet(4); await wait(0.6); var n := b.buildings.size()
	if not host:
		_row("wood_wall", Vector3(0, 0, -145), 6); _row("wood_wall", Vector3(0, 0, -260), 6); _row("wood_wall", Vector3(NAN, 0, 0), 6); _row("wood_wall", Vector3(20, 0, 60 if Terrain.canyon() else 236), 3); cmd(&"build", &"cmd_place", ["wood_wall", ground(0, -70), 0]); _row("wood_wall", Vector3(20, 0, 14), 1000000, 2); await wait(1.0)
		cmd(&"build", &"cmd_fix", [Vector3(NAN, 0, 0), INF]); cmd(&"build", &"cmd_upgrade_many", [PackedInt32Array([1, 2, 3])]); cmd(&"build", &"cmd_move_line", [-7]); await wait(0.6)
	await meet(5); await wait(0.6); check(b.buildings.size() == n + 2 and Economy.bank.usd == 10, "out of bounds is refused and $60 is two walls (%d new, $%d)" % [b.buildings.size() - n, Economy.bank.usd]); await _agree(6, "after cheating")
	# Everybody takes back only their own.
	if host: _bank(9000); p.teleport(ground(6, 20)); await wait(0.3); cmd(&"build", &"cmd_place_run", ["wood_wall", b.snap(ground(-20, 14), "wood_wall", 0), 0, 0, 3]); await wait(6.8); n = b.buildings.size(); await meet(7); await meet(8); check(b.buildings.size() == n, "a friend cannot take the host's walls back")
	else: await meet(7); await wait(0.5); cmd(&"build", &"cmd_undo"); await wait(0.6); await meet(8)
	if not host:
		await wait(0.4); var usd: int = Economy.bank.usd; n = b.buildings.size(); _row("spikes", Vector3(20, 0, -14), 2, 2); await soon(func() -> bool: return b.buildings.size() > n); var had := b.buildings.size(); cmd(&"build", &"cmd_undo"); check(had > n and await soon(func() -> bool: return b.buildings.size() == n and Economy.bank.usd == usd), "but their own, in full")
	await _agree(9, "after taking back")
	# Fixing and upgrading together.
	if host: for x: Building in b.of_kind("wall").slice(0, 3): b.damage(x.uid, 1e6)
	await meet(10); await wait(0.5); n = b.of_kind("wall").size(); check(b.plan.lost.size() == 3, "both know what fell (%d)" % b.plan.lost.size()); await meet(1010)
	if not host: p.teleport(ground(0, z + 9)); cmd(&"build", &"cmd_fix", [ground(-6, z + 6), 34.0])
	check(await soon(func() -> bool: return b.of_kind("wall").size() == n + 3), "the client closes the holes for both"); check(b.plan.lost.is_empty(), "and nobody mourns them any more")
	if not host: cmd(&"build", &"cmd_upgrade_many", [BuildPlan.uids(b.of_kind("wall"))])
	check(await soon(func() -> bool: return b.of_kind("wall").all(func(x: Building) -> bool: return x.level == 2)), "one order lifts every wall"); await _agree(11, "after fixing and upgrading")
	if Terrain.canyon():
		if host: b.place_free("relay", ground(6, -36))
		await meet(12); await wait(0.6); var line := b.plan.line_z()
		if not host: cmd(&"build", &"cmd_move_line", [0])
		check(await soon(func() -> bool: return b.of_kind("wall").any(func(x: Building) -> bool: return x.position.z == line)), "the client moves the line to %.0f" % line); await _agree(13, "after moving")
	elif host: b.place_free("relay", ground(0, -44))
	await wait(7.0); await _scene(14, "the land and the village")
	await _late()

func _join() -> void:
	for k in 200:
		Net.join_game("127.0.0.1"); await wait(0.7)
		if Net.online and not Net.roster.is_empty(): return
func _bank(usd: int, rest := 900) -> void: Economy.bank = {"usd": usd, "scr": rest, "cor": rest, "hrt": rest}; Economy._dirty = true
func _row(id: String, at: Vector3, n: int, dir := 0) -> void: cmd(&"build", &"cmd_place_run", [id, b.snap(at, id, dir) if at.is_finite() else at, dir % 4, dir, n])

func _books() -> Dictionary:
	var out := {}; for uid in b.buildings: var x := b.buildings[uid]; out[uid] = "%s %s %d L%d %.0f $%d" % [x.data.id, x.position.snapped(Vector3.ONE * 0.01), x.rot, x.level, x.hp, x.paid_usd]
	return out
## The host tells what it has, the client compares.
func _agree(step: int, what: String) -> void:
	await meet(step * 100); await wait(0.8)
	if host: _tell.rpc("books%d" % step, [_books(), Economy.bank.duplicate()])
	else:
		check(await soon(func() -> bool: return _said.has("books%d" % step)), "heard from the host"); var o: Array = _said["books%d" % step]; var mine := _books(); var odd := []
		for uid in o[0]: if mine.get(uid, "") != o[0][uid]: odd.append([o[0][uid], mine.get(uid, "missing")])
		for uid in mine: if not o[0].has(uid): odd.append(["extra", mine[uid]])
		check(odd.is_empty(), "same buildings %s %s" % [what, odd.slice(0, 3)]); check(o[1] == Economy.bank, "same bank %s (%s, host %s)" % [what, Economy.bank, o[1]])
	await meet(step * 100 + 1)
func _land_print() -> Dictionary:
	var l := Game.terrain.life; var out := {"level": l.level, "items": l._items.size()}; var k := 0
	for it in l._items: k += 1; out[k] = "%s %s %.0f" % [it.id, it.at.snapped(Vector3.ONE * 0.1), it.to] if it.kind != VillageLife.Kind.FOLK else it.id
	if Game.terrain.scenery.wall: for g in Game.terrain.scenery.wall.guardians: out["g%s" % g.z] = g.glow != null and g.glow.visible
	return out
func _scene(step: int, what: String) -> void:
	await meet(step * 100); var mine := _land_print()
	if host:
		# In pieces: one packet should not carry it all.
		_tell.rpc("land%d" % step, mine)
	else:
		check(await soon(func() -> bool: return _said.has("land%d" % step)), "heard from the host"); var o: Dictionary = _said["land%d" % step]; var odd := []
		for k in o: if mine.get(k) != o[k]: odd.append([k, o[k], mine.get(k)])
		check(odd.is_empty() and o.size() == mine.size(), "%s: same on both (%d things) %s" % [what, mine.size(), odd.slice(0, 4)])
	await meet(step * 100 + 1)

## The client leaves, the world changes, the client comes back.
func _late() -> void:
	var z := b.of_kind("wall").filter(func(q: Building) -> bool: return q.data.id == "steel_wall")[0].position.z as float
	if host:
		check(await soon(func() -> bool: return Game.players.size() == 1, 25.0), "the friend left"); _bank(500000); for x: Building in b.of_kind("wall").filter(func(q: Building) -> bool: return absf(q.position.z - z) < 1.0).slice(0, 4): b.damage(x.uid, 1e6)
		for k in 2: cmd(&"build", &"cmd_upgrade", [b.town_hall.uid])
		GameState.kills = 60_000; check(b.town_hall.level == 3, "the hall grows meanwhile"); b.place_free("gatling", ground(0, 15)); await wait(8.0)
	else:
		await wait(1.5); Net.leave(); await wait(10.0); await _join()
		check(await soon(func() -> bool: return Game.world != null and Game.player != null and Net.synced, 40.0), "back again"); grab(); Game.hud.guide.off = true
		var heads: Array[String] = []; for k in 40: await wait(0.1); var head: String = Game.hud.messages._banner.get("head", ""); if head != "" and not head in heads: heads.append(head)
		if not Game.hud.messages._call.is_empty(): heads.append(Game.hud.messages._call.text)
		check(heads.is_empty(), "no old news %s" % str(heads))
	check(await soon(func() -> bool: return mate() != null, 60.0), "together again"); await meet(20); check(b.plan.lost.size() == 4, "4 lost walls are remembered on both (%d)" % b.plan.lost.size()); await _agree(21, "for a late joiner"); await wait(3.0); await _scene(22, "for a late joiner")
	if not host:
		p.teleport(ground(0, z + 9)); p.select_building("wood_wall"); check(await soon(func() -> bool: return b.ghost._memo.size() == 4, 3.0), "and shown as ghosts (%d)" % b.ghost._memo.size()); p.set_build_mode(false)
		var n := b.of_kind("wall").size(); cmd(&"build", &"cmd_fix", [ground(0, z + 6), 34.0]); check(await soon(func() -> bool: return b.of_kind("wall").size() == n + 4), "which a late joiner can rebuild")
	await _agree(23, "at the end")
	if not host: await wait(1.0); Net.leave()
	else: await soon(func() -> bool: return Game.players.size() == 1, 25.0)
