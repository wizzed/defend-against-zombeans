extends Node
## Multiplayer proof: several headless processes on localhost. Run: bash tools/net_test.sh
##   --role=host|client  --name=X  --wait=N (clients before starting)  --secs=60  --target=3000 (zombies alive)
##   --delay=S (wait before joining)  --late=<host's log> (client: join when the run is well under way; host: do not finish before that one was here)  --leave_at=S (quit mid-run)  --wrong_version (try that first)
##   --corrupt (break some slots on purpose; the digest must repair them)  --down (get knocked down)
##   --rejoin_at=S (buy things, drop out mid-run, come back under the same name)  --map=ring (host only: the others are told)
var role := ""; var who := ""
var secs := 60.0; var target := 3000
var t := -1.0                    ## seconds since this machine's world went live
var fails := 0
var world: GameWorld
var rng := RandomNumberGenerator.new()
var _sent := 0; var _bw: Array[float] = []; var _bw_full: Array[float] = []
var _done := false; var _reports := {}; var _joined := 0; var _left := 0; var _was_down := false; var _revived := false; var _expect_end := false
var _starts := 0; var _path := {}; var _seen := {}; var _corrupted := false; var _ticks := 0; var _hits_sent := 0; var _rejoined := false; var _late_n := 0; var _last_n := 0; var _bought := 0

func say(s: String) -> void: print("[%s] %s" % [who, s])
func check(ok: bool, what: String) -> void:
	say(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func finish_process() -> void:
	say("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); get_tree().quit(fails)

func _ready() -> void:
	role = Game.arg("role", "host"); who = Game.arg("name", role); secs = float(Game.arg("secs", "60")); target = int(Game.arg("target", "3000"))
	Settings.values.player_name = who; Settings.values.hand_color = who.hash() % 6
	rng.seed = who.hash()
	Net.session_started.connect(_start)
	if role == "host":
		Net.peers_changed.connect(_on_peers)
		check(Net.host_game() == OK, "hosting on port %d" % Net.port())
		var need := int(Game.arg("wait", "1")); var wait := 0.0
		while (Net.roster.size() < 1 + need or not Net.all_ready()) and wait < 300.0: await get_tree().create_timer(0.1).timeout; wait += 0.1
		check(Net.roster.size() >= 1 + need and Net.all_ready(), "%d players in the lobby, all ready" % Net.roster.size())
		Net.start_session(4242, 1_000_000)
	else:
		Net.session_failed.connect(_failed)
		if Game.flag("wrong_version"):
			var real: String = Net.version()
			ProjectSettings.set_setting("application/config/version", "9.9.9")
			for k in 40:
				Net.join_game("127.0.0.1")
				var reason: String = await Net.session_failed
				if not "ersion" in reason: await get_tree().create_timer(0.5).timeout; continue
				check(true, "wrong version refused: \"%s\"" % reason); break
			check("ersion" in Net.last_error, "the menu can read why")
			ProjectSettings.set_setting("application/config/version", real)
		await get_tree().create_timer(float(Game.arg("delay", "0.5"))).timeout
		# The late one sits ready and sets out when the host's log says that the run is well under way.
		while Game.flag("late") and not FileAccess.get_file_as_string(Game.arg("late")).contains("ready for late joiners"): await get_tree().create_timer(0.5).timeout
		_join()

func _join() -> void:
	for k in 500:  # The host may still stand in the queue of tools/gd.sh.
		Net.join_game("127.0.0.1")
		while Net.online and Net.roster.is_empty(): await get_tree().process_frame
		if Net.online: break
		if k % 20 == 19: say("still outside: %s" % Net.last_error)
		await get_tree().create_timer(0.5).timeout
	check(Net.online, "joined as %s with %d in the roster" % [Net.name_of(Net.my_id()), Net.roster.size()])
	Net.set_ready(true)

func _start() -> void:
	t = -1.0; _ticks = 0; _starts += 1
	if world: world.free()
	GameState.reset(Net.session.seed)
	world = GameWorld.new(); world.name = "World"; add_child(world)
	if role == "host":
		t = 0.0
		Economy.earn("usd", 900000)
	else:
		var id: int = await Net.peer_ready
		t = 0.0
		say("snapshot in: %d zombies, %d buildings, %d kills, run clock %.1f s" % [Game.horde.alive_count, Game.build.buildings.size(), GameState.kills, GameState.run_time])
		check(id == Net.my_id() and Net.synced, "snapshot applied")
		if Game.flag("late"): check(GameState.kills > 0 and GameState.run_time > 5.0, "late join got the running game")

func _on_peers() -> void:
	if Net.roster.size() > _joined: _joined = Net.roster.size()
	elif Net.roster.size() < _joined and not _done and t > 0.0: _left += 1

func _failed(reason: String) -> void:
	if _expect_end:
		check(reason != "" and not Net.online and Net.roster.is_empty(), "host gone, handled: \"%s\"" % reason)
		finish_process()
	elif t >= 0.0: check(false, "session lost: " + reason); finish_process()

func _physics_process(dt: float) -> void:
	# Who takes over is a matter for move_test.sh.
	if _expect_end and Net.move.busy and is_physics_processing(): set_physics_process(false); check(Net.move.head != "", "host gone, looking for the next one: %s" % Net.move.head); finish_process(); return
	if t < 0.0 or _done or Game.horde == null: return
	t += dt; _ticks += 1
	_walk()
	if role == "host": _host()
	else: _client()

func _walk() -> void:
	var p := Game.player
	if p == null or p.downed: return
	p.set("virtual_input", true)
	p.hp = p.max_hp
	if p.has_method("bot_move"):
		p.call("bot_move", Vector2(0, -1)); p.call("bot_look", t * 0.5 + who.hash() % 7, 0.0)

# ---------------------------------------------------------------- host

func _host() -> void:
	var h := Game.horde
	# Keep the crowd near the target through births, and mow it down in patches.
	if t > 3.0 and _last_n == 0:
		for k in mini(20, target - h.alive_count):
			var q := _spot(50, 190)
			h.spawn([0, 0, 0, 1, 1, 2, 3, 4][rng.randi() % 8], q.x, q.y, [0, 0, 0, 0, 0, 1][rng.randi() % 6])
		if _ticks % 12 == 0:
			var q := _spot(20, 150)
			h.damage_area(Vector3(q.x, 0, q.y), 13.0, 1e6, HordeManager.Src.BLAST, 1)
	# This is about the wire, not about surviving.
	if Game.build.town_hall: Game.build.town_hall.hp = 1e6
	if _ticks % 60 == 0: _measure()
	_place_some()
	if _ticks % 240 == 0: Net.broadcast(&"terrain", &"ev_harvested", [_ticks / 240])
	if _ticks == 240: Net.send_cmd(&"siren", &"cmd_set_volume", [40])
	if _ticks == 600: Net.send_cmd(&"siren", &"cmd_unlock")
	if _ticks == 660: Net.send_cmd(&"siren", &"cmd_shift_mix", [1, 10])
	for p: Node3D in Game.players.values():
		if p is RemotePlayer and p.downed and not p.dead:
			Game.player.teleport(p.global_position + Vector3(1, 0.3, 0))
			if _ticks % 60 == 0: Net.send_cmd(&"net", &"cmd_revive", [p.peer])
		if p is RemotePlayer: _path[p.peer] = _path.get(p.peer, 0.0) + minf(p.global_position.distance_to(_seen.get(p.peer, p.global_position)), 1.0); _seen[p.peer] = p.global_position
	if _starts == 2: _late_village()
	# Once: the host restarts the run while everybody is in it.
	if _starts == 1 and t > 6.0: Net.start_session(777, 1_000_000); return
	if _starts == 2 and _ticks == 1020: say("ready for late joiners")
	# The late joiner gets its fifteen seconds, however long the queue kept it.
	if Game.flag("late"):
		if Net.roster.values().any(func(r: Dictionary) -> bool: return r.name == "Bo" and r.in_run): _late_n += 1
		if _late_n < 900 and t < secs + 240.0: return
	# A zombie born in the very last packet has no position to compare yet, so births stop a second earlier.
	if t > secs: _last_n += 1
	if _last_n > 60: _finish()

## What a late joiner has to find: more ground, upgraded guns, a lit Dawn Engine, a mini-boss, and gaps where walls stood.
func _late_village() -> void:
	var b := Game.build
	if _ticks == 120:
		Net.broadcast(&"siren", &"ev_level", [5])
		for k in 14:
			if DawnEngine.ground_won(): break
			if Terrain.canyon(): b.place_free("citadel", Vector3([-20.0, 20.0][k % 2], 0, maxf(b.front() - 6.0, Terrain.FRONT_MAX - 6.0)))
			else: b.place_free("citadel", Vector3(0, 0, -36.0 - k * 16.0))
		b.place_free("dawn_engine", Vector3(0, 0, b.front() + 20.0) if Terrain.canyon() else Vector3(0, 0, -76), 0, 5)
		for k in 8: b.place_free("steel_wall", Vector3(-14 + k * 4, 0, 30))
		b.place_free("siren_keeper", Vector3(-26, 0, 24) if Terrain.canyon() else Vector3(-16, 0, 15))  # On the land around the hall, or it has no power.
	if _ticks == 180:
		var walls := b.of_kind("wall").filter(func(w: Building) -> bool: return w.data.id == "steel_wall")
		for k in [1, 4, 5]: if walls.size() > k: b.damage(walls[k].uid, 1e9)
		Net.broadcast(&"gadgets", &"ev_upgraded", [1, "pistol", 4])
		check(DawnEngine.ground_won() and Game.dawn.lit and b.plan.lost.size() >= 3, "a village worth joining: %d buildings, engine lit, %d walls lost" % [b.buildings.size(), b.plan.lost.size()])
	# After first light, which would take its health.
	# It stands there until the end, and so does the ground that was won.
	if _ticks == 960: Game.bosses.spawn_miniboss("hulk", ground(Vector3(20, 0, -100)), 1e5)
	if _ticks > 960: Game.hype._low = -1e6; Game.hype.value = 0.7  # Held, so that whoever comes has something to find.
	for x in Game.bosses.active: x.base_speed = 0.0
	for x in b.of_kind("relay") + b.of_kind("dawn") + b.of_kind("keeper"): x.hp = x.max_hp()

func ground(p: Vector3) -> Vector3: p.y = Game.terrain.height_at(p.x, p.z); return p

## Somewhere between r0 and r1 meters out: all around, or up the canyon.
func _spot(r0: float, r1: float) -> Vector2:
	if Terrain.canyon(): return Vector2(rng.randf_range(-44, 44), -rng.randf_range(r0, r1))
	var a := rng.randf() * TAU; return Vector2(cos(a), sin(a)) * rng.randf_range(r0, r1)

func _place_some() -> void:
	if _ticks % 90 != 0 or t > secs - 3.0: return
	var ids := ["wood_wall", "watchtower", "gatling", "wood_wall", "scavenger_hub"]
	var a := rng.randf() * TAU; var r := rng.randf_range(13, 26)
	Net.send_cmd(&"build", &"cmd_place", [ids[rng.randi() % ids.size()], Vector3(cos(a) * r, 0, sin(a) * r), rng.randi() % 8])
	var list: Array = Game.build.buildings.keys().filter(func(uid: int) -> bool: return Game.build.buildings[uid].data.id in ids)
	if not list.is_empty() and rng.randf() < 0.5:
		Net.send_cmd(&"build", &"cmd_upgrade" if rng.randf() < 0.7 else &"cmd_sell", [list[rng.randi() % list.size()]])

func _measure() -> void:
	var e := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	var bytes := e.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); var packets := e.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	var peers := Net.roster.values().filter(func(r: Dictionary) -> bool: return r.in_run).size() - 1
	if peers < 1: return
	# 28 bytes of IP and UDP header per datagram.
	var kb := (bytes + packets * 28) / 1024.0 / peers
	_bw.append(kb)
	if Game.horde.alive_count > target * 0.9: _bw_full.append(kb)
	if int(t) % 10 == 0:
		say("t=%d alive=%d kills=%d kps=%d  %.1f KB/s per client, motion %d updates/s" % [t, Game.horde.alive_count, GameState.kills, GameState.kps, kb, (Net.horde_sync.motion_updates - _sent) / 10 / peers])
		_sent = Net.horde_sync.motion_updates

func _finish() -> void:
	_done = true
	# Freeze the truth, let the last packets land, then compare.
	_freeze(); _freeze.rpc()
	await get_tree().create_timer(2.0).timeout
	check(GameState.phase == GameState.Phase.PLAYING, "the run was still going")
	_ask.rpc()
	var mine := _report(); var want := multiplayer.get_peers().size(); var w := 0.0
	while _reports.size() < want and w < 10.0: await get_tree().create_timer(0.1).timeout; w += 0.1
	check(_reports.size() == want and want >= 1, "%d of %d reports in" % [_reports.size(), want])
	for peer: int in _reports: _compare(mine, _reports[peer], peer)
	if Game.flag("expect_leave"): check(_left >= 1, "someone left mid-run and the roster shrank")
	var avg := 0.0; var top := 0.0
	for b in _bw_full: avg += b / _bw_full.size(); top = maxf(top, b)
	say("BANDWIDTH per client at %d zombies: avg %.1f KB/s, peak %.1f KB/s over %d s" % [target, avg, top, _bw_full.size()])
	check(avg > 0.0 and top < 150.0, "inside the 150 KB/s budget")
	say("horde sim %.2f ms" % Game.horde.sim_ms)
	Net.leave()
	await get_tree().create_timer(0.5).timeout
	finish_process()

func _compare(a: Dictionary, b: Dictionary, peer: int) -> void:
	var n: String = Net.name_of(peer)
	check(a.kills == b.kills and a.kills > 0, "%s kills %d = %d" % [n, a.kills, b.kills])
	check(a.bank == b.bank, "%s bank %s = %s" % [n, a.bank, b.bank])
	check(a.build == b.build, "%s buildings equal (%d, %d)" % [n, a.build.size(), b.build.size()])
	if a.build != b.build:
		for k: String in a.build:
			if not k in b.build: say("  only host: %s" % k)
		for k: String in b.build:
			if not k in a.build: say("  only %s: %s" % [n, k])
	check(a.map == b.map and a.ground == b.ground, "%s same valley (%s)" % [n, b.map])
	check(a.front == b.front, "%s same front line %s" % [n, str(b.front).left(60)])
	check(a.marks == b.marks and not a.marks.is_empty(), "%s same gun levels %s" % [n, b.marks])
	check(a.dawn == b.dawn and a.dawn[1], "%s Dawn Engine %s = %s" % [n, a.dawn, b.dawn]); check(absf(a.lens - b.lens) < 0.08, "%s lens %.2f = %.2f" % [n, a.lens, b.lens])
	check(absf(a.hype[0] - b.hype[0]) < 0.03 and a.hype[1] == b.hype[1] and a.hype[1] == 3 and absf(a.hype[2] - b.hype[2]) < 1.6, "%s Hype %s = %s" % [n, a.hype, b.hype])
	check(a.jobs == b.jobs and "siren" in a.jobs and "strike" in a.jobs, "%s the village does %s = %s" % [n, a.jobs, b.jobs])
	check(a.bosses == b.bosses and a.bosses.size() >= 1, "%s bosses %s = %s" % [n, a.bosses, b.bosses])
	check(a.lost == b.lost and a.lost.size() >= 3, "%s ghosts of lost walls %d = %d" % [n, a.lost.size(), b.lost.size()])
	if a.lost != b.lost: say("  host %s" % str(a.lost).left(400)); say("  %s %s" % [n, str(b.lost).left(400)])
	var l: Dictionary = Game.gadgets.loadout(peer); var guns: Array = Array(l.weapons).duplicate(); guns.sort()
	check(guns == b.guns and int(l.gear.vest) == b.vest, "%s carries what the host sold: %s, vest %d" % [n, b.guns, b.vest])
	check(a.nodes == b.nodes and a.nodes.count(1) > 0, "%s salvage nodes equal (%d taken)" % [n, a.nodes.count(1)])
	check(a.siren == b.siren, "%s siren %s = %s" % [n, a.siren, b.siren])
	var wrong := 0; var live := 0; var sum := 0.0; var worst := 0.0; var over := 0
	for i in HordeManager.MAX:
		if a.slots[i] != b.slots[i]: wrong += 1
		elif a.slots[i] > 0 and is_finite(a.x[i]) and is_finite(b.x[i]):
			live += 1
			var d := Vector2(a.x[i] - b.x[i], a.z[i] - b.z[i]).length(); sum += d; worst = maxf(worst, d)
			if d > 1.5: over += 1
	check(wrong == 0 and live > 0, "%s zombie slots equal: %d live, %d wrong" % [n, live, wrong])
	check(sum / maxf(live, 1) < 0.6, "%s positions: mean error %.2f m, worst %.2f m, %d beyond 1.5 m" % [n, sum / maxf(live, 1), worst, over])
	check(absf(a.time - b.time) < 0.6, "%s clock %.2f vs %.2f" % [n, a.time, b.time])
	var r: Node3D = Game.players.get(peer)
	check(r != null and r.global_position.distance_to(b.me) < 1.5, "%s stands where the host sees them (%.2f m off)" % [n, r.global_position.distance_to(b.me) if r else -1.0])
	check(_path.get(peer, 0.0) > 20.0, "%s walked %.0f m on the host's screen" % [n, _path.get(peer, 0.0)])
	say("%s: %d repairs, %d hits sent, stats %s" % [n, b.repairs, b.hits, GameState.stats.get(peer, {})])

func _report() -> Dictionary:
	var h := Game.horde; var slots := PackedByteArray(); slots.resize(HordeManager.MAX)
	for i in mini(_fb.size(), HordeManager.MAX): if h.born[i] != _fb[i]: _fx[i] = INF
	for i in HordeManager.MAX: slots[i] = 1 + h.tier[i] + h.variant[i] * 5 if h.live[i] == 1 else 0
	var list: Array[String] = []
	for uid: int in Game.build.buildings:
		var b: Building = Game.build.buildings[uid]
		list.append("%d %s l%d r%d (%.1f, %.1f)" % [uid, b.data.id, b.level, b.rot, b.global_position.x, b.global_position.z])
	list.sort()
	var s := Game.siren; var ground := 0
	for k in 400: ground = (ground * 31 + roundi(Game.terrain.height_at((k % 20) * 22 - 210, (k / 20) * 22 - 210) * 100.0)) & 0x7FFFFFFF
	var front := []
	if Terrain.canyon(): front.append(snappedf(Game.build.front(), 0.1))
	else: for k in 16: front.append(snappedf(Game.build.border_distance(Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * 80.0), 0.1))
	var d := Game.dawn; var bosses := Game.bosses.active.map(func(x: BigEnemy) -> Array: return [x.kind, x.uid, x.horde_id, snappedf(x.max_hp, 1.0), roundi(x.hp / x.max_hp * 20.0)])
	var lost := Game.build.plan.lost.map(func(x: Dictionary) -> String: return "%s l%d r%d (%.1f, %.1f)" % [x.id, x.level, x.rot, x.pos.x, x.pos.z]); lost.sort()
	var guns: Array = Array(Game.player.weapons.owned).duplicate(); guns.sort()
	return {"map": String(GameState.map), "front": front, "marks": Game.gadgets.marks.duplicate(true), "dawn": [d.b.level if d.b else 0, d.lit, d.dim, snappedf(h.fury, 0.01)], "lens": d.charge, "hype": [snappedf(Game.hype.value, 0.001), Game.hype.step, snappedf(Game.hype.lit_time(), 0.1)], "jobs": Automation.JOBS.filter(func(j: StringName) -> bool: return Game.auto.on(j)).map(func(j: StringName) -> String: return String(j)), "bosses": bosses, "lost": lost, "guns": guns, "vest": int(Game.player.gear.vest),
		"ground": ground, "nodes": Game.terrain.nodes_state(), "kills": GameState.kills, "bank": Economy.bank.duplicate(), "build": list, "slots": slots, "x": _fx, "z": _fz, "time": GameState.run_time,
		"siren": [s.volume, s.level, s.unlocked, Array(s.mix), s.relaxed], "me": _fme, "repairs": Net.horde_sync.repairs, "hits": _hits_sent}

## Positions are compared as they were in this instant, motion and all.
## Whoever was still on the way over the network then has no position to compare.
var _fb := PackedFloat32Array(); var _fx := PackedFloat32Array(); var _fz := PackedFloat32Array(); var _fme := Vector3.ZERO
@rpc("authority", "call_remote", "reliable")
func _freeze() -> void:
	_done = true
	_fb = Game.horde.born.duplicate(); _fx = Game.horde.px.duplicate(); _fz = Game.horde.pz.duplicate(); _fme = Game.player.global_position
	world.process_mode = Node.PROCESS_MODE_DISABLED

@rpc("authority", "call_remote", "reliable")
func _ask() -> void:
	if Game.flag("corrupt"): check(_corrupted and Net.horde_sync.repairs > 0, "digest caught the damage (%d repairs)" % Net.horde_sync.repairs)
	if Game.flag("down"): check(_was_down and _revived, "went down and was revived")
	if Game.flag("rejoin_at"): check(_rejoined, "came back mid-run")
	elif not Game.flag("wrong_version"): check(_starts == 2 and GameState.run_seed == 777, "followed the restart")
	check(Game.players.size() == Net.roster.size(), "%d players in the world" % Game.players.size())
	_expect_end = true
	_answer.rpc_id(1, _report())
@rpc("any_peer", "call_remote", "reliable")
func _answer(r: Dictionary) -> void: _reports[multiplayer.get_remote_sender_id()] = r

# ---------------------------------------------------------------- client

func _client() -> void:
	var h := Game.horde; var p := Game.player
	# A pistol's worth of honest shots through the real command.
	if _ticks % 14 == 0 and not p.downed:
		var id := h.find_target(p.global_position, 45.0)
		if h.alive(id): Net.send_cmd(&"horde", &"cmd_hits", [PackedInt32Array([id]), PackedFloat32Array([20.0]), PackedInt32Array([1]), 0.0, PackedStringArray([""]), {}]); _hits_sent += 1
	# And a cheater's: must do nothing much.
	if _ticks % 300 == 0: Net.send_cmd(&"horde", &"cmd_hits", [PackedInt32Array(range(200)), PackedFloat32Array([1e9]), 0, 1.0, [], {}])
	_place_some()
	if _ticks % 400 == 200 and t < secs - 3.0: Net.send_cmd(&"siren", &"cmd_set_volume", [rng.randi_range(2, 8) * 10])
	if _ticks == 300: Net.send_cmd(&"net", &"cmd_ping", ["danger", p.global_position]); Net.send_cmd(&"net", &"cmd_emote", [0])
	if Game.flag("corrupt") and t > 12.0 and not _corrupted:
		_corrupted = true
		for l: PackedInt32Array in h.lists.duplicate():
			for i in l.slice(0, 40): h.net_drop(i)
	if Game.flag("down") and t > 18.0 and not _was_down and p.has_method("_go_down"): _was_down = true; p.call("_go_down"); return
	if _was_down and not p.downed and not _revived: _revived = t < 40.0; say("revived with %d hp after %.1f s" % [p.hp, t - 18.0])
	var again := float(Game.arg("rejoin_at", "0"))
	if again > 0.0 and _starts == 2 and not _rejoined:
		# Back to the counter before every purchase: _walk() keeps us moving, and the host has to see us there.
		if _ticks > 300 and _ticks % 30 == 5 and _bought < 4: p.teleport(Game.build.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5))
		if _ticks > 360 and _ticks % 30 == 0 and _bought < 4:
			match _bought:
				0: p.weapons.buy("pump")
				1: p.weapons.upgrade("pump")
				2: GadgetSystem.cmd(&"cmd_buy_gear", ["vest"])
				3: GadgetSystem.cmd(&"cmd_buy_gadget", ["frag"])
			_bought += 1
		if t > again:
			check("pump" in p.weapons.owned and p.weapons.level("pump") == 2 and p.gear.vest == 1 and "frag" in p.weapons.gadgets, "shopped: %s, pump Mk %d, vest %d" % [p.weapons.owned, p.weapons.level("pump"), p.gear.vest])
			_rejoined = true; t = -1.0; world.free(); world = null; Net.leave(); await get_tree().create_timer(3.0).timeout; await _join(); await Net.peer_ready; await get_tree().create_timer(1.0).timeout; p = Game.player
			check("pump" in p.weapons.owned and p.weapons.level("pump") == 2 and p.gear.vest == 1 and "frag" in p.weapons.gadgets and Net.name_of(Net.my_id()) == who, "back as %s with the same kit: %s, pump Mk %d, vest %d, %s" % [Net.name_of(Net.my_id()), p.weapons.owned, p.weapons.level("pump"), p.gear.vest, p.weapons.gadgets])
			return
	var leave := float(Game.arg("leave_at", "0"))
	if leave > 0.0 and t > leave:
		_done = true; world.free(); Net.leave()
		check(not Net.online and Net.roster.is_empty() and Net.is_host(), "left cleanly")
		finish_process()
