extends PlayKit
## Leaving, coming back, being kicked, and a run that outlives its hosts. Run: [MAP=ring] bash tools/move_test.sh
## Three processes: a = Ann hosts, b = Bo and c = Cy join. They follow each other through their logs (--logs=<folder>).
##  1 Cy leaves and comes back again and again by the Rejoin button, onto a doorstep that is built over
##  2 Ann kicks Cy in the pause menu, Cy knocks in vain, Ann lets Cy in
##    then Ann's machine hangs: for 5 s nobody minds, for 10 s they lose the line and are back when it wakes up
##    and Bo sells what Ann built, turns the dial and falls down: Ann is told by name, and may keep the dial
##  3 Ann leaves by the pause menu: Bo takes over, Cy finds Bo, Ann comes back as a guest
##  4 the Colossus is there and Bo's process ends: Cy takes over from before the fight; Ann cannot find Cy, is told so, and comes by hand
##  5 Cy's process ends: Ann goes on alone
##  6 Ann leaves too, and opens the run again from disk. Bo starts the game anew and comes back (role d, in b's folder)
const NAMES := {"a": "Ann", "b": "Bo", "c": "Cy", "d": "Bo"}
const HOPS := 6
var role := ""
var _saw := false

func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end and not what.call(): await get_tree().process_frame
	return what.call()
func mark(t: String) -> void: print("MARK %s;" % t)
## Until that player's log says so. Fails after t seconds.
func hear(who: String, t: String, secs_ := 60.0) -> String:
	var path := "%s/%s.log" % [Game.arg("logs"), who]; var end := Time.get_ticks_msec() + int(secs_ * 1000.0)
	while Time.get_ticks_msec() < end:
		var s_ := FileAccess.get_file_as_string(path); var k := s_.find("MARK " + t)
		if k >= 0 and s_.find(";", k) > 0: return s_.substr(k + 5, s_.find(";", k) - k - 5)
		await wait(0.1)
	check(false, "%s waited for %s to say '%s'" % [role, who, t]); return ""
func peer_of(n: String) -> int:
	for id in Net.roster: if Net.roster[id].name == n and Net.roster[id].in_run: return id
	return 0
func inside() -> bool: return Net.online and Net.synced and Game.player != null and GameState.active() and not Net.move.busy
func settle() -> void: grab(); Game.hud.guide.off = true; p.max_hp = 1e6; p.hp = 1e6; idle()
func title() -> MainMenu: return main.menu if is_instance_valid(main.menu) else null
func kit() -> Array: var o := Array(p.weapons.owned).duplicate(); o.sort(); return [o, o.map(func(id: String) -> int: return p.weapons.level(id)), int(p.gear.vest), p.weapons.gadgets.has("frag")]
func shop(gun: String, mk: int) -> void:
	p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.8); await soon(func() -> bool: return Economy.bank.usd > 100_000, 20.0)
	for k in 5: if not gun in p.weapons.owned: p.weapons.buy(gun); await wait(1.0)
	for k in 8: if p.weapons.level(gun) < mk: p.weapons.upgrade(gun); await wait(0.5)
	check(gun in p.weapons.owned and p.weapons.level(gun) == mk, "%s has bought the %s, Mk %d" % [role, gun, mk])
	GadgetSystem.cmd(&"cmd_buy_gear", ["vest"]); GadgetSystem.cmd(&"cmd_buy_gadget", ["frag"]); await wait(0.5)
## Host: solid ground, in the base, nothing in the way, alive, and here for everybody.
func stands(n: String) -> String:
	var r: Node3D = Game.players.get(peer_of(n))
	if r == null or not r.visible: return "not to be seen"
	var at := r.global_position; var ground_y := Game.terrain.height_at(at.x, at.z)
	if r.downed or r.dead: return "dead"
	if at.y < ground_y - 0.3 or at.y > ground_y + 1.5: return "%.1f m over the ground" % (at.y - ground_y)
	if not b.inside_border(at): return "outside the base at %v" % at
	for x in b.in_radius(at, 8.0): if BuildSystem._solid(x.data) and x.edge_distance(at) < 0.3: return "inside a %s" % x.data.id
	return ""

func play() -> void:
	role = Game.arg("role", "a"); Settings.values.player_name = NAMES[role]; print("READY pid=%d" % OS.get_process_id())
	await call("_" + role)

func _join(to := "127.0.0.1") -> void:
	for k in 200:
		Net.join_game(to)
		while Net.online and Net.roster.is_empty(): await get_tree().process_frame
		if Net.online: break
		await wait(0.3)
	if role == "b": mark("here")
	Net.set_ready(true); check(await soon(inside, 300.0), "%s is in" % role); settle()
## The way back a player has: the button on the co-op page.
func _rejoin() -> bool:
	await wait(0.3); var m := title()
	if m == null: return false
	if m.page != "coop": m.go("coop"); await wait(0.1)
	if not _saw and role == "c":
		_saw = true
		if Net.lan._in == null: note("another test listens on the network port")
		else: check(await soon(func() -> bool: return Net.lan.found.keys().any(func(k: String) -> bool: return k.ends_with(":%d" % Net.port())), 6.0) and not m._near.is_empty(), "the game is found on the network: %s" % str(m._near.map(func(x: TinButton) -> String: return x.text + ", " + x.sub)))
	for c in m._page.get_children(): if c is TinButton and c.text.begins_with("Rejoin"): c.pressed.emit(); return await soon(inside, 25.0)
	check(false, "%s sees a Rejoin button" % role); return false

# ---------------------------------------------------------------- Ann

func _a() -> void:
	check(Net.host_game() == OK, "hosting"); if not check(await soon(func() -> bool: return Net.roster.size() == 3 and Net.all_ready(), 150.0), "two friends"): return
	Net.start_session(4242, 1_000_000); await soon(inside); settle(); Economy.bank = {"usd": 900000}; Economy.earn("usd", 1)
	await shop("sniper", 2); await hear("b", "shopped"); await hear("c", "shopped"); GameState.stat(peer_of("Cy"), "kills", 77); GameState.stat(peer_of("Bo"), "kills", 55); GameState.stat(1, "kills", 33)
	# 1: a wall of towers where people appear, a hall that burns, and zombies at the door.
	var at := Game.world.spawn_point()
	for x in range(-2, 3): for z in range(-2, 3): b.place_free("gatling", Vector3(at.x + x * 3.0, 0, at.z + z * 3.0))
	hall().hp *= 0.5; for k in 12: still(0, randf_range(-9, 9), at.z - 8.0)
	Net.broadcast(&"build", &"ev_moved", [PackedInt32Array([4]), -3.0]); await wait(0.2); mark("covered"); note("%d buildings, %d within 8 m of the doorstep" % [b.buildings.size(), b.in_radius(at, 8.0).size()]); var bad := []
	for k in HOPS:
		await hear("c", "hop%d" % k); await wait(0.5); var why := stands("Cy"); if why != "": bad.append(why)
		if Game.players.size() != 3: bad.append("%d players" % Game.players.size())
		if GameState.stats.get(peer_of("Cy"), {}).get("kills", 0) < 77: bad.append("their numbers are gone")
		mark("saw%d" % k)
	check(bad.is_empty(), "Cy came back %d times onto a covered doorstep, always on free ground in the base %s" % [HOPS, bad]); check(GameState.stats.size() == 3, "nobody is counted twice (%d)" % GameState.stats.size())
	# 2: two presses in the pause menu.
	Game.hud.open_pause(); await wait(0.4); var pm: PauseMenu = Game.hud.screen; var cy := peer_of("Cy"); var row := pm._rows().find_custom(func(r: Array) -> bool: return r[0] == cy); var press_row := func(t: String) -> bool:
		for c in pm._team.get_children(): if c is TinButton and not c.is_queued_for_deletion() and c.text == t and absf(c.position.y - 390.0 - 62.0 * row) < 2.0 or (c is TinButton and t in ["Really?", "Let in"] and c.text == t and not c.is_queued_for_deletion()): c.pressed.emit(); return true
		return false
	check(press_row.call("Kick"), "a Kick button for Cy"); await wait(0.2); check(Net.roster.has(cy), "one press only asks"); check(press_row.call("Really?"), "it asks"); check(await soon(func() -> bool: return Net.roster.size() == 2), "Cy is out"); mark("kicked")
	await hear("c", "refused"); await wait(0.3); check(Net.roster.size() == 2, "and stays out"); check(press_row.call("Let in"), "a button to let Cy in"); mark("open")
	await hear("c", "forgiven"); check(Net.roster.size() == 3 and peer_of("Cy") != 0, "Cy is back"); Game.hud.close_all()
	# A machine that hangs is not one that is gone.
	await hear("b", "calm"); await hear("c", "calm"); OS.delay_msec(5000); await wait(3.0); check(Net.roster.size() == 3, "a 5 s hang: everybody is still here"); mark("hung5")
	await hear("b", "still"); await hear("c", "still"); OS.delay_msec(10000); await hear("b", "again"); await hear("c", "again"); await wait(0.5)
	check(Net.is_host() and Net.roster.size() == 3 and Game.players.size() == 3 and GameState.stats.size() == 3 and stands("Bo") + stands("Cy") == "", "a 10 s hang: all three are back with Ann %s" % str(Net.roster.values().map(func(r: Dictionary) -> String: return r.name)))
	var said := func(t: String) -> bool: return Game.hud.messages.recent.any(func(r: Array) -> bool: return String(r[0]).contains(t))
	var helped := [0]; Net.pinged.connect(func(who: int, kind: String, _at: Vector3) -> void: if kind == "help" and Net.name_of(who) == "Bo": helped[0] += 1)
	var tower: int = b.of_kind("turret")[0].uid; mark("tower %d" % tower); await hear("b", "sold"); await wait(2.0); check(not b.buildings.has(tower) and said.call("Bo sold"), "Ann reads who sold it"); check(said.call("Bo turned the Siren from"), "and who turned the dial: %s" % str(Game.hud.messages.recent.map(func(r: Array) -> String: return r[0])))
	Net.set_dial("host"); mark("mydial"); await hear("b", "fell", 40.0); check(helped[0] > 0, "Bo's fall calls for help"); Net.set_dial("all")
	# 3: out by the front door.
	cmd(&"siren", &"cmd_set_volume", [30]); await wait(0.5); cmd(&"siren", &"cmd_cut"); await wait(0.3); h.kills_kind[8] += 5000; h.kills_kind[9] += 700; check(s.cut and s.volume == 0, "the Siren is cut (%s)" % s.jam_reason())
	# Everybody carries something, things lie outside, and a vote is open. Both stand still here: goods count at once in the base.
	var o := Game.objectives; var bo := Game.boons; o.process_mode = PROCESS_MODE_DISABLED; bo.process_mode = PROCESS_MODE_DISABLED; o.done = 7
	for k in 3: o.open("wreck", ground(-10 + k * 10, -70))
	Net.broadcast(&"objectives", &"ev_carry", [1, {"usd": 100000}, {}]); Net.broadcast(&"objectives", &"ev_carry", [peer_of("Bo"), {"usd": 1000000}, {}]); Net.broadcast(&"objectives", &"ev_carry", [peer_of("Cy"), {"usd": 10000000}, {}])
	Net.broadcast(&"boons", &"ev_offer", [0, bo._cards(0), false]); Net.broadcast(&"boons", &"ev_votes", [{1: 0, peer_of("Bo"): 2, peer_of("Cy"): 2}])
	Net.cmd_sender = 1; Game.auto.cmd_treasury("stance", 2); check(Game.auto.treasury.stance == 2, "the treasury takes an order")
	var uids := o.items.keys(); uids.sort(); mark("things %s %s %d %d" % [",".join(uids.map(func(u: int) -> String: return str(u))), bo.offer[2], Economy.bank.usd, bo.taken.size()])
	p.teleport(ground(4, 18)); await wait(1.5); check(await soon(func() -> bool: return Net.move.reach.has(Net.move.heir), 12.0) and Net.move.reach[Net.move.heir], "Bo can be reached"); mark("world %d %d" % [b.buildings.size(), GameState.kills]); var mine := kit(); await hear("b", "ready3"); await hear("c", "ready3")
	Game.hud.open_pause(); await wait(0.3); var t0 := Time.get_ticks_msec(); var out: TinButton = null
	for c in (Game.hud.screen as PauseMenu)._menu.get_children(): if c is TinButton and c.text == "Leave the game": out = c
	check(out != null and out.sub == "Bo takes over", "the menu says who goes on: %s" % (out.sub if out else "?")); out.pressed.emit(); await wait(0.1); if GameState.kills >= 50: out.pressed.emit()
	check(await soon(func() -> bool: return title() != null and Game.world == null, 8.0) and not Net.online, "Ann is in the menu after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); await wait(0.5); check(title()._note == "Bo runs the village now.", "it says: %s" % title()._note); mark("left")
	await hear("c", "moved3"); check(await _rejoin(), "Ann rejoins what was Ann's own game"); settle(); await wait(1.0)
	check(not Net.is_host() and Net.name_of(Net.my_id()) == "Ann" and kit() == mine, "as a guest with the same things %s" % str(kit())); check(GameState.stats.get(Net.my_id(), {}).get("kills", 0) >= 33, "and numbers"); mark("guest"); var told := (await hear("b", "shared", 60.0)).trim_prefix("shared ")
	check(await soon(func() -> bool: return shared() == told, 6.0), "somebody who joins late knows of the same objectives, boons and treasury: %s, host %s" % [shared(), told]); await _count()
	# 4: Bo goes in the middle of the big fight. This machine has a wrong address for Cy.
	await hear("b", "boss"); await soon(func() -> bool: return Net.move.line.get("name", "") == "Cy"); check(Net.move.line.name == "Cy", "Cy is next"); Net.move.line.addrs = ["10.255.255.1"]; mark("ready4")
	check(await soon(func() -> bool: return Net.move.busy, 40.0), "Ann notices"); await soon(func() -> bool: return title() != null); await wait(0.5); check(title().page == "moving", "the screen shows it: %s / %s" % [Net.move.head, Net.move.what])
	await soon(func() -> bool: return Net.move.head.contains("taking over"), 15.0); check(Net.move.head == "Cy is taking over", Net.move.head); check(await soon(func() -> bool: return not Net.move.busy, 70.0), "the search ends")
	check(title()._note == "Bo is gone, and Cy cannot be reached from here." and title().page == "coop" and not Net.online, "and says so: %s" % title()._note)
	await hear("c", "moved4"); Net.join_game("127.0.0.1:%d" % int((await hear("c", "port")).get_slice(" ", 1))); check(await soon(inside, 20.0), "Ann comes by hand"); settle(); await wait(1.0); check(kit() == mine, "and still has everything"); mark("guest4")
	# 5: nobody left.
	await soon(func() -> bool: return int(Net.move.line.get("peer", 0)) == Net.my_id() and not Net.move._copy.is_empty(), 40.0); p.teleport(ground(-5, 20)); await wait(0.5); mark("ready5"); t0 = Time.get_ticks_msec()
	check(await soon(func() -> bool: return Net.move.busy, 40.0), "Cy is gone after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); check(await soon(func() -> bool: return inside() and Net.is_host(), 25.0), "Ann goes on alone after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); settle()
	check(Net.roster.size() == 1 and Game.players.size() == 1 and kit() == mine and p.global_position.distance_to(ground(-5, 20)) < 3.0, "where Ann stood, with the same things"); check(GameState.continued == 0, "a takeover does not count as continued"); await _alive()
	# 6: from disk.
	p.teleport(ground(-5, 20)); await wait(0.3); var kills := GameState.kills; var n := b.buildings.size(); RunFlow.leave(); await soon(func() -> bool: return title() != null and not Net.online); await wait(0.3); check(RunSave.exists(RunSave.COOP) and not RunSave.exists(), "the co-op slot is there, the solo slot is empty")
	if title().page != "coop": title().go("coop"); await wait(0.1)
	for c in title()._page.get_children(): if c is TinButton and c.text == "Continue co-op run": note(c.sub); c.pressed.emit(); break
	check(await soon(func() -> bool: return inside() and Net.is_host(), 25.0), "Ann opens it again"); settle(); check(b.buildings.size() == n and absi(GameState.kills - kills) <= 3 and kit() == mine and GameState.continued == 1 and not get_tree().paused, "the same village, %d buildings, %d kills, running" % [b.buildings.size(), GameState.kills]); mark("reopened %d" % Net.port())
	check(await soon(func() -> bool: return peer_of("Bo") != 0, 90.0), "Bo is here"); await hear("d", "dressed"); check(stands("Bo") == "" and not get_tree().paused and GameState.stats.size() == 3, "and stands on free ground %s, the clock runs" % stands("Bo")); mark("done")
	h.kills_kind.fill(0); for k in 10: h.kills_kind[k] = [101, 12, 103, 14, 105, 16, 107, 18, 109, 20][k]
	GameState.set_phase(GameState.Phase.VICTORY); mark("won %s" % str(Records.toll(Records.current())).replace(" ", "")); await hear("d", "read", 20.0)
## Bo, a day later.
func _d() -> void:
	await _join("127.0.0.1:%s" % (await hear("a", "reopened")).get_slice(" ", 1)); await wait(1.0); check(kit() == [["pistol", "pump"], [1, 3], 1, true] and Net.name_of(Net.my_id()) == "Bo" and GameState.stats.get(Net.my_id(), {}).get("kills", 0) >= 55, "Bo finds everything: %s" % str(kit())); mark("dressed"); var toll := (await hear("a", "won", 30.0)).trim_prefix("won ")
	check(await soon(func() -> bool: return GameState.phase == GameState.Phase.VICTORY and Game.hud.screen is SummaryScreen, 12.0), "the end card opens"); var mine_ := str(Records.toll(Records.current())).replace(" ", ""); check(mine_ == toll, "and counts what the host's does: %s" % mine_); mark("read"); await wait(0.5)

## What everybody has to agree on besides buildings and coins.
func shared() -> String:
	var o := Game.objectives; var t := Game.auto.treasury; var uids := o.items.keys(); uids.sort()
	return str([uids, uids.map(func(u: int) -> String: return o.items[u].kind), o.taken, Game.boons.taken, Game.boons.offer, t.keep, t.on, t.order, t.feed, t.stance]).replace(" ", "")

## The run is not a picture: the clock runs, zombies come and die.
func _alive() -> void:
	for i in HordeManager.MAX: if h.live[i] == 1 and h.hp[i] > 1e5: h.hp[i] = 1.0
	var t := GameState.run_time; var k := GameState.kills; cmd(&"siren", &"cmd_set_volume", [40]); p.teleport(ground(0, -24)); await wait(1.0)
	for i in 12: still(0, randf_range(-8, 8), -36.0 - i * 0.5, 20.0)
	var had := GameState.kills + h.alive_count
	await hunt(11.0); check(GameState.kills + h.alive_count > had, "%s: new zombies still come (%d)" % [role, GameState.kills + h.alive_count - had])
	check(GameState.run_time > t + 10.0 and GameState.kills > k and GameState.active() and h.alive_count > 0, "%s: the run goes on: %d more kills" % [role, GameState.kills - k])

## Bo and Cy, while Ann's machine hangs.
func _hang() -> void:
	var id := Net.my_id(); mark("calm"); await hear("a", "hung5"); check(Net.my_id() == id and inside(), "%s sits out a 5 s hang" % role); mark("still")
	check(await soon(func() -> bool: return Net.move.busy, 20.0), "%s misses the host" % role); check(await soon(func() -> bool: return inside() and Net.name_of(1) == "Ann" and not Net.is_host(), 20.0), "%s is back with Ann" % role); settle(); await wait(0.5); mark("again")

## Bo in somebody else's kitchen.
func _meddle() -> void:
	var no := []; s.denied.connect(func(w: String) -> void: no.append(w))
	var uid := int((await hear("a", "tower")).get_slice(" ", 1)); cmd(&"build", &"cmd_sell", [uid]); await wait(0.8); check(b.buildings.has(uid) and Game.hud.messages.recent.any(func(r: Array) -> bool: return String(r[0]).begins_with("Ann built that")), "selling Ann's tower asks first")
	cmd(&"build", &"cmd_sell", [uid]); check(await soon(func() -> bool: return not b.buildings.has(uid), 4.0), "the second press sells it"); var v := s.volume; cmd(&"siren", &"cmd_set_volume", [20 if v != 20 else 30]); await wait(1.0); check(s.volume != v, "Bo may turn the dial"); mark("sold")
	await hear("a", "mydial"); await wait(0.5); v = s.volume; no.clear(); cmd(&"siren", &"cmd_set_volume", [v + 10]); await wait(1.0); check(s.volume == v and not no.is_empty(), "now only the host may: %s" % str(no)); cmd(&"siren", &"cmd_cut"); await wait(0.6); check(s.volume == 0, "but Bo can still cut it")
	p._go_down(); await wait(0.5); Input.action_press("interact"); await wait(0.6); Input.action_release("interact"); await wait(0.8); check(p.downed and not p.dead and p.down_t > 20.0, "letting go of Interact early changes nothing (%.1f s left)" % p.down_t)
	Input.action_press("interact"); await wait(1.4); Input.action_release("interact"); check(p.downed and p.dead and p.down_t > 4.0 and p.down_t <= 5.0, "holding it starts the wait, it does not skip it (%.1f s left)" % p.down_t); await wait(3.0); check(p.downed, "still waiting three seconds later"); check(await soon(func() -> bool: return not p.downed, 3.0) and not p.dead and b.inside_border(p.global_position), "then Bo is up, in the base"); mark("fell"); settle()

## The Siren is off and Bo steps out: that turns it on, and it has to be on for everybody.
func _sleepers() -> void:
	for i in HordeManager.MAX: if h.live[i] == 1: h.hp[i] = 1.0; h.damage(i, 9.0)
	Net.broadcast(&"siren", &"ev_volume", [0]); Net.broadcast(&"siren", &"ev_relaxed", [true]); var z := -20.0
	while b.border_distance(ground(0, z)) < 12.0: z -= 2.0
	if Game.auto: Game.auto._idle = 0.0  # Nobody touches the keys here, and after 20 s of that the horde lets a player be.
	p.teleport(ground(0, z)); for i in 24: var w := still(0, randf_range(-6, 6), z - 10.0 - i * 5.0, 1e5); h.stun_t[w] = 0.0
	var t0 := Time.get_ticks_msec(); await soon(func() -> bool: return not s.relaxed and not h.relaxed and s.volume >= 10, 5.0); check(not s.relaxed and not h.relaxed and s.volume >= 10, "stepping out wakes the Siren and all %d sleepers (%d%%, after %.1f s; out %.1f m for %.1f s, counts %s, least %d, siren dead %s)" % [h.alive_count, s.volume, (Time.get_ticks_msec() - t0) * 0.001, b.border_distance(p.global_position), s._out_t, s._out, s.lowest(), s.dead]); mark("awake %d" % s.volume); await hear("c", "counted", 15.0); await hear("a", "counted", 15.0); p.teleport(ground(0, -8))
func _count() -> void:
	var n := int((await hear("b", "awake", 60.0)).get_slice(" ", 1)); check(await soon(func() -> bool: return not s.relaxed and not h.relaxed and absi(s.volume - n) <= 10, 4.0), "%s has them awake too, Siren at %d%%, the host %d%%" % [role, s.volume, n]); mark("counted")

# ---------------------------------------------------------------- Bo

func _b() -> void:
	await _join(); await wait(1.0); await shop("pump", 3); mark("shopped")
	await hear("c", "forgiven", 200.0); var had := kit(); await _hang(); var at := kit(); check(await soon(func() -> bool: return kit() == had, 5.0), "Bo keeps everything: had %s, came back with %s, now %s" % [had, at, kit()]); await _meddle(); p.teleport(ground(-6, 22)); var world := (await hear("a", "world")).split(" "); check(await soon(func() -> bool: return not Net.move._copy.is_empty(), 30.0), "Bo holds a copy (%d KB)" % (Net.move._copy.get("data", PackedByteArray()).size() / 1024)); check(int(Net.move.line.get("peer", 0)) == Net.my_id(), "and knows to be next: %s, turns %s" % [Net.move.line.get("name", ""), str(Net.people.map(func(q: Dictionary) -> Array: return [q.name, q.get("turn", 0)]))]); check(await soon(func() -> bool: return RunSave.exists(RunSave.COOP), 5.0) and RunSave.slot(RunSave.COOP).why == "", "and has it on disk")
	var mine := kit(); var bank: int = Economy.bank.usd; Net.say("Still there, Cy"); await wait(0.3); mark("ready3"); check(await soon(func() -> bool: return Net.move.busy, 30.0), "the host goes"); var t0 := Time.get_ticks_msec()
	check(await soon(func() -> bool: return inside() and Net.is_host(), 20.0), "Bo is the host after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); settle()
	check(b.buildings.size() == int(world[1]) and GameState.kills >= int(world[2]) and Economy.bank.usd > bank - 3000 and Economy.bank.usd < bank + 11_100_000 + 3000, "the same village: %d buildings, %d kills, $%d" % [b.buildings.size(), GameState.kills, Economy.bank.usd]); check(h.kills_kind[8] >= 5000 and h.kills_kind[9] >= 700, "who killed what came along: %s" % str(h.kills_kind)); check(s.cut and s.volume == 0, "the Siren is still being cut"); check(GameState.goal == 1_000_000 and String(GameState.map) == Game.arg("map"), "same goal and map")
	check(kit() == mine, "Bo is Bo: %s" % str(kit())); check(p.global_position.distance_to(ground(-6, 22)) < 3.0, "where Bo stood"); check(GameState.stats.get(1, {}).get("kills", 0) >= 55 and GameState.stats[1].name == "Bo", "with Bo's numbers")
	await hear("c", "moved3"); await hear("a", "guest"); await wait(0.5); check(Net.roster.size() == 3 and Game.players.size() == 3, "all three again: %s" % str(Net.roster.values().map(func(r: Dictionary) -> String: return r.name))); check(stands("Ann") == "" and stands("Cy") == "", "on their feet %s %s" % [stands("Ann"), stands("Cy")]); check(GameState.stats.size() == 3, "nobody is counted twice (%d)" % GameState.stats.size()); check(p.weapons.level("pump") == 3, "guns still count")
	var th := (await hear("a", "things")).split(" "); var o := Game.objectives; var due := int(th[3]) + 11_100_000
	check(await soon(func() -> bool: return Economy.bank.usd >= due, 5.0) and Economy.bank.usd < due + 90000, "what each of the three carried is banked, once: %d of %d" % [Economy.bank.usd - int(th[3]), 11_100_000])
	check(Array(th[1].split(",")).all(func(u: String) -> bool: return o.items.has(int(u)) and int(u) < o._next) and o.done >= 7, "the same things lie outside: %s, next number %d, %d done" % [th[1], o._next, o.done])
	check(await soon(func() -> bool: return Game.boons.taken.size() > int(th[4]), 14.0) and Game.boons.taken[-1] == th[2], "Bo and Cy still win the vote for %s: %s" % [th[2], str(Game.boons.taken)])
	check(Game.auto.treasury.stance == 2, "the treasury keeps its orders"); mark("shared " + shared())
	await _sleepers(); await _alive()
	# The next one has a copy from before the fight, then the Colossus comes.
	await soon(func() -> bool: return Net.move._got == Net.move._n and Net.move._n > 0 and Net.move._out.is_empty(), 40.0); note("kills in the copy: about %d" % GameState.kills); GameState.add_kills(GameState.goal, 1); check(await soon(func() -> bool: return GameState.phase == GameState.Phase.BOSS and Game.bosses.colossus != null, 40.0), "the Colossus is there"); mark("boss")
	await hear("a", "ready4"); await hear("c", "ready4"); await wait(1.0); print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); print("KILL b"); await wait(60.0); check(false, "Bo was to be killed")

# ---------------------------------------------------------------- Cy

func _c() -> void:
	await hear("b", "here", 240.0) # Who joins first is next in line.
	await _join(); await wait(1.5); await shop("carbine", 2); var mine := kit(); mark("shopped"); await hear("a", "covered")
	for k in HOPS:
		RunFlow.leave() if k % 2 == 0 else Net._fail("Lost the connection to the host."); check(await soon(func() -> bool: return title() != null and not Net.online), "Cy leaves")
		if k % 2: await wait(0.3); check(title().page == "coop", "a lost line ends on the co-op page")
		check(await _rejoin(), "hop %d" % k); settle(); if k == 0: check(b.buildings[4].position.z < BuildSystem.CRATE.z - 2.5, "the crate Ann moved stands where it stands (%.1f)" % b.buildings[4].position.z)
		await wait(0.8); await soon(func() -> bool: return kit() == mine, 5.0); if kit() != mine or Net.name_of(Net.my_id()) != "Cy": check(false, "hop %d: %s %s" % [k, Net.name_of(Net.my_id()), kit()])
		mark("hop%d" % k); await hear("a", "saw%d" % k)
	check(await soon(func() -> bool: return not Net.online, 40.0), "Cy is kicked"); await wait(0.6); check(title() != null and title()._note == "The host removed you from the game.", "and told: %s" % (title()._note if title() else "")); await hear("a", "kicked")
	Net.join_game("127.0.0.1"); await soon(func() -> bool: return not Net.online, 12.0); await wait(0.2); check(title()._note.begins_with("The host removed you from this game."), "no way back: %s" % title()._note); var key := Net.install_key; Net.install_key = "0123456789abcdef0123456789abcdef"; Net.join_game("127.0.0.1"); await soon(func() -> bool: return not Net.online, 12.0); check(title()._note.begins_with("The host removed you from this game."), "nor with a new key: %s" % title()._note); Net.install_key = key
	mark("refused"); await hear("a", "open"); check(await _rejoin(), "let in again"); settle(); await wait(0.5); check(kit() == mine, "with everything"); mark("forgiven")
	await _hang(); check(kit() == mine, "Cy keeps everything")
	# 3
	await wait(2.0); mark("ready3"); check(await soon(func() -> bool: return Net.move.busy, 40.0), "the host goes"); var t0 := Time.get_ticks_msec(); await soon(func() -> bool: return title() != null or Net.online); check(await soon(func() -> bool: return inside() and not Net.is_host(), 40.0), "Cy is with the new host after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); settle(); await wait(0.8)
	var said := func(t: String) -> bool: return Net.chats.any(func(m: Dictionary) -> bool: return m.text == t)
	check(said.call("Still there, Cy"), "the chat survives the move"); Net.say("Yes, Bo"); check(await soon(func() -> bool: return said.call("Yes, Bo"), 4.0), "and goes on with the new host"); check(Net.name_of(1) == "Bo" and Net.name_of(Net.my_id()) == "Cy" and kit() == mine, "Bo's village, Cy's things: %s" % str(kit())); check(GameState.stats.get(Net.my_id(), {}).get("kills", 0) >= 77, "and numbers"); check(await soon(func() -> bool: return h.kills_kind[8] >= 5000 and h.kills_kind[9] >= 700, 4.0), "Cy counts the kinds too"); check(s.cut, "Cy hears that the Siren is cut"); mark("moved3"); await _count()
	# 4
	await hear("b", "boss", 120.0); await soon(func() -> bool: return GameState.phase == GameState.Phase.BOSS); check(int(Net.move.line.get("peer", 0)) == Net.my_id() and not Net.move._copy.is_empty(), "Cy is next and has a copy"); p.teleport(ground(5, 24)); mark("ready4"); await wait(1.0); t0 = Time.get_ticks_msec()
	check(await soon(func() -> bool: return Net.move.busy, 40.0), "Bo is gone after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); check(await soon(func() -> bool: return inside() and Net.is_host(), 25.0), "Cy is the host after %.1f s" % ((Time.get_ticks_msec() - t0) * 0.001)); settle()
	check(GameState.phase == GameState.Phase.PLAYING and GameState.kills < GameState.goal and Game.bosses.colossus == null, "back before the fight, with %d kills" % GameState.kills); check(kit() == mine, "Cy is Cy: %s" % str(kit())); await _alive(); mark("port %d" % Net.port()); mark("moved4"); await hear("a", "guest4", 120.0); check(Net.roster.size() == 2 and stands("Ann") == "", "Ann stands here %s" % stands("Ann"))
	await hear("a", "ready5", 60.0); print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); print("KILL c"); await wait(60.0); check(false, "Cy was to be killed")
