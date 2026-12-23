extends PlayKit
## People who vanish without a goodbye, and where everybody stands after a jump. Run: [MAP=ring] bash tools/lost_test.sh
## host: gives the orders and writes "KILL <who>" when the script should end that process.  b: a friend who stays.
## a1, a2, a3: the same player, Ada, three times over: killed, back later, killed again and back at once. Then the host is killed, and Bo and Ada go on.
const KIT := ["pistol", "pump"]
const KEY := "0123456789abcdef0123456789abcdef"
var role := ""
var said := {}                  ## host: what the others answered
var ada := 0
var chats: Array[String] = []

func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end and not what.call(): await get_tree().process_frame
	return what.call()
func body(peer: int) -> RemotePlayer: return Game.players.get(peer) as RemotePlayer
func flat(a: Vector3, c: Vector3) -> float: return Vector2(a.x - c.x, a.z - c.z).length()

func play() -> void:
	role = Game.arg("role", "host"); Settings.values.player_name = {"host": "Host", "b": "Bo"}.get(role, "Ada")
	# As if all of them ran on one PC from one folder. Bo, who is alive, must not be mistaken for the Ada who is not.
	if role != "host": Net.install_key = KEY
	print("READY pid=%d" % OS.get_process_id())
	if role == "host": await _host()
	else: await _client()

# ---------------------------------------------------------------- clients: do what the host asks, tell what they see

func _client() -> void:
	var after := Game.arg("after")
	while after != "" and not FileAccess.get_file_as_string(Game.arg("log")).contains(after): await wait(0.05)
	var t0 := Time.get_ticks_msec()
	for k in 600:
		Net.join_game("127.0.0.1")
		while Net.online and Net.roster.is_empty(): await get_tree().process_frame
		if Net.online: break
		await wait(0.3)
	Net.set_ready(true)
	check(await soon(func() -> bool: return Net.online and Net.synced and Game.player != null and GameState.phase != GameState.Phase.MENU, 1200.0), "%s is in as %s" % [role, Net.name_of(Net.my_id())])
	grab(); Game.hud.guide.off = true; p.max_hp = 1e6; p.hp = 1e6; idle(); await wait(1.0)
	if role in ["a2", "a3"]:
		check(Net.name_of(Net.my_id()) == "Ada" and p.weapons.owned.size() == 2 and p.weapons.owned.all(func(id: String) -> bool: return id in KIT) and p.weapons.level("pump") == 2 and p.gear.vest == 1 and "frag" in p.weapons.gadgets,
			"%s: back as %s after %.1f s with %s, pump Mk %d, vest %d, %s" % [role, Net.name_of(Net.my_id()), (Time.get_ticks_msec() - t0) * 0.001, p.weapons.owned, p.weapons.level("pump"), p.gear.vest, p.weapons.gadgets])
	check(Net._keys.is_empty() and Net.people.is_empty() and not KEY in str(Net.roster) + str(Net.session) + str(Net.lobby), "%s: no keys in what the host tells us" % role)
	_told.rpc_id(1, "%s in" % role, fails == 0)
	# Until the host is gone. Then one of us goes on with the run (test_net_move.gd looks at that closely).
	await soon(func() -> bool: return Net.move.busy, 1800.0)
	print("GONE at %d" % int(Time.get_unix_time_from_system()))
	check(await soon(func() -> bool: return not Net.move.busy and Net.online and Net.synced and GameState.active() and Net.roster.size() == 2, 40.0), "%s: the host vanished, the run goes on, %s hosts" % [role, Net.name_of(1)])
	await wait(3.0)

@rpc("any_peer", "call_remote", "reliable")
func _told(what: String, v: Variant) -> void: said[what] = v

@rpc("authority", "call_remote", "reliable")
func _do(what: String, to: Vector3) -> void:
	match what:
		"shop":
			p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.6)
			p.weapons.buy("pump"); await soon(func() -> bool: return "pump" in p.weapons.owned); p.weapons.upgrade("pump"); GadgetSystem.cmd(&"cmd_buy_gear", ["vest"]); GadgetSystem.cmd(&"cmd_buy_gadget", ["frag"])
			_told.rpc_id(1, "shop", await soon(func() -> bool: return p.weapons.level("pump") == 2 and p.gear.vest == 1 and "frag" in p.weapons.gadgets))
		"respawn":
			p.teleport(to); await wait(0.5); p._go_down(); p.dead = true; p.down_t = 0.05
			await soon(func() -> bool: return not p.downed); _landed.rpc_id(1, p.global_position); await wait(1.0); _told.rpc_id(1, "stand", p.global_position)
		"travel":
			p.travel_to(to); await get_tree().process_frame; await soon(func() -> bool: return not p._zipping); _landed.rpc_id(1, p.global_position); await wait(1.0); _told.rpc_id(1, "stand", p.global_position)
		"look": var a := body(who("Ada")); _told.rpc_id(1, "seen", a.global_position if a else Vector3.INF)
		"hype": _told.rpc_id(1, "hype", _hype())
		"lie": await _lie(to.x, to.y > 0.0); _told.rpc_id(1, "lied", true)
		"hunt": p.teleport(to); await hunt(12.0); _told.rpc_id(1, "hunted", GameState.stats.get(Net.my_id(), {}).get("damage", 0.0))
		"count": _told.rpc_id(1, "bodies", Game.players.size())
		"stance": Net.send_cmd(&"auto", &"cmd_treasury", ["stance", 2]); await wait(1.0); _told.rpc_id(1, "purse", _purse())
		"purse": await wait(2.5); _told.rpc_id(1, "purse", _purse())

## The Treasury and the live numbers of the jobs, as this machine has them.
func _purse() -> Array: return [Game.auto.treasury.state(), Game.auto.work.now.get("all", -1), Game.auto.jobs().all(func(j: Dictionary) -> bool: return not j.on or j.text != "")]
func _hype() -> Array: return [Game.hype.value, Game.hype.step, Game.hype.lit_time(), Game.auto._on]
## A cheat for t seconds: the most the wire takes, every frame, and every handler by its name.
func _lie(t: float, moving: bool) -> void:
	idle()
	for k in ceili(t * 60.0):
		if moving: p.bot_look(k * 0.05, 0.0)
		Net.send_cmd(&"horde", &"cmd_hits", [PackedInt32Array(range(250)), PackedFloat32Array([1e9]), HordeManager.HEAD, 1.0, [], {}])
		if k % 30 == 0:
			for m: StringName in [&"ev_value", &"award", &"hit", &"net_apply"]: Net.send_cmd(&"hype", m, [1.0])
			Net.send_cmd(&"auto", &"ev_jobs", [63]); Net.send_cmd(&"dawn", &"ev_lit", [])
		await get_tree().physics_frame

## Host: Ada has just jumped. How far off is she here, and for how long?
var jump_off := 0.0; var jump_t := -1.0
@rpc("any_peer", "call_remote", "reliable")
func _landed(at: Vector3) -> void:
	var r := body(ada)
	if r == null: return
	jump_off = flat(r.global_position, at); jump_t = -1.0; var t0 := Time.get_ticks_msec()
	if await soon(func() -> bool: return is_instance_valid(r) and flat(r.global_position, at) < 2.0, 3.0): jump_t = (Time.get_ticks_msec() - t0) * 0.001

func ask(peer: int, what: String, to: Vector3, answer: String, t := 15.0) -> Variant:
	said.erase(answer); _do.rpc_id(peer, what, to); await soon(func() -> bool: return said.has(answer), t)
	return said.get(answer)

# ---------------------------------------------------------------- host

## The queue may keep the next Ada waiting for minutes. The village has to be there when she comes.
func _physics_process(_dt: float) -> void:
	if role == "host" and Game.build and Game.build.town_hall: Game.build.town_hall.hp = Game.build.town_hall.max_hp()
	if _flat_out and Engine.get_physics_frames() % 15 == 0: _targets()

func who(n: String) -> int:
	for id in Net.roster: if Net.roster[id].name == n and Net.roster[id].in_run: return id
	return 0
func order(line: String) -> int: print(line); return Time.get_ticks_msec()

func _host() -> void:
	Net.chat.connect(func(_p: int, t: String) -> void: chats.append(t))
	check(Net.host_game() == OK, "hosting")
	if not check(await soon(func() -> bool: return Net.roster.size() == 3 and Net.all_ready(), 1200.0), "two friends"): return
	Net.start_session(4242, 1_000_000); check(await soon(func() -> bool: return said.has("a1 in") and said.has("b in"), 90.0), "all in")
	grab(); Game.hud.guide.off = true; Economy.bank = {"usd": 500000, "scr": 900, "cor": 900, "hrt": 90}; Economy.earn("usd", 1); ada = who("Ada"); var bo := who("Bo"); p.max_hp = 1e6; p.hp = 1e6
	b.place_free("relay", Vector3(0, 0, -34) if Terrain.canyon() else Vector3(0, 0, 40)); b.place_free("relay", Vector3(24, 0, -34) if Terrain.canyon() else Vector3(38, 0, 0))
	check(await ask(ada, "shop", Vector3.ZERO, "shop") == true, "Ada shops"); check(is_equal_approx(h._hp_mult, DB.coop_hp[2]), "zombies as tough as for three (x%.2f)" % h._hp_mult)
	# Where is she? A second after every jump all three have to agree.
	cmd(&"siren", &"cmd_set_volume", [30]); var far := 0.0; var worst := 0.0; var bo_worst := 0.0; var slow := 0.0; var lost := 0
	for k in 12:
		var relay: Building = b.of_kind("relay")[k / 2 % 2]; var how: String = ["respawn", "travel"][k % 2]
		var at: Variant = await ask(ada, how, ground(0, 46.0 if Terrain.canyon() else -46.0) if how == "respawn" else relay.global_position + Vector3(3, 0.3, 3), "stand")
		if at == null or body(ada) == null: lost += 1; continue
		var d := flat(body(ada).global_position, at); var seen: Variant = await ask(bo, "look", Vector3.ZERO, "seen"); var d2 := flat(seen, at) if seen != null else INF
		worst = maxf(worst, d); bo_worst = maxf(bo_worst, d2); far = maxf(far, jump_off); slow = maxf(slow, jump_t if jump_t >= 0.0 else 9.0)
		if d > 2.0 or d2 > 2.0: note("%s %d: host %.1f m off, Bo %.1f m off" % [how, k, d, d2])
	check(lost == 0 and worst < 2.0 and bo_worst < 2.0, "a second after 6 respawns and 6 travels: host %.2f m off at most, Bo %.2f m" % [worst, bo_worst])
	note("at the moment she lands the host still shows her up to %.0f m away" % far); check(slow < 0.6, "and catches up within %.2f s" % slow)
	await _effort(bo)
	cmd(&"siren", &"cmd_set_volume", [0])
	# She is gone, without a word.
	var t := await _kill("a1"); check(t < 20.0, "a killed player is gone after %.1f s" % t); check(is_equal_approx(h._hp_mult, DB.coop_hp[1]), "zombies as tough as for two again (x%.2f)" % h._hp_mult)
	await wait(0.5); check(await ask(bo, "count", Vector3.ZERO, "bodies") == 2, "Bo does not see her either"); check("Ada left" in chats, "and everybody is told: %s" % str(chats.slice(-2)))
	check(not Game.auto._others.has(ada) and Game.auto._others.has(bo), "nobody waits for her to touch the controls")
	_hold(0.55); order("GO a2"); check(await soon(func() -> bool: return said.has("a2 in"), 900.0) and said["a2 in"], "she comes back with her things"); ada = who("Ada")
	check(ada != 0 and body(ada) != null and is_equal_approx(h._hp_mult, DB.coop_hp[2]) and Game.players.size() == 3, "three again, three bodies"); await _agree("a2", ada, 0.55)
	# This time she is back before the old connection has timed out: so a3 has to be loaded and waiting, however long the queue took.
	var log3 := Game.arg("log").replace("host.log", "a3.log"); check(await soon(func() -> bool: return FileAccess.get_file_as_string(log3).contains("READY pid="), 900.0), "a3 stands ready"); await wait(3.0); var t0 := order("KILL a2"); await wait(2.5); order("GO a3")
	check(await soon(func() -> bool: return said.has("a3 in"), 60.0) and said["a3 in"], "back %.1f s after the crash, still Ada, still her things" % ((Time.get_ticks_msec() - t0) * 0.001)); await wait(1.0)
	check(Net.roster.size() == 3 and Game.players.size() == 3 and who("Ada 2") == 0 and is_equal_approx(h._hp_mult, DB.coop_hp[2]), "no ghost of her %s" % str(Net.roster.values().map(func(r: Dictionary) -> String: return r.name))); check(await ask(bo, "count", Vector3.ZERO, "bodies") == 3, "Bo sees three as well"); await _agree("a3", who("Ada"), 0.55); await _agree("Bo", bo, 0.55); var got: Variant = await ask(who("Ada"), "purse", Vector3.ZERO, "purse"); check(got != null and got[0] == Game.auto.treasury.state() and got[0].values().has(2) and got[2], "a late friend gets the Treasury as it stands: %s" % str(got))
	await wait(14.0); check(Net.roster.size() == 3 and body(who("Ada")) != null and body(bo) != null, "and the old connection takes nobody along when it ends"); check(GameState.phase == GameState.Phase.PLAYING, "the run goes on")
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); order("KILL host"); await wait(60.0); check(false, "the host was to be killed")

# Hype and the six jobs: one meter for all, filled by what people really do.

## A lit engine and the Siren Keeper, then: a friend's lies, a friend's shots, and what everybody reads.
func _effort(bo: int) -> void:
	Net.broadcast(&"siren", &"ev_level", [5])
	for k in 14:
		if DawnEngine.ground_won(): break
		if Terrain.canyon(): b.place_free("citadel", Vector3([-20.0, 20.0][k % 2], 0, maxf(b.front() - 6.0, Terrain.FRONT_MAX - 6.0)))
		else: b.place_free("citadel", Vector3(0, 0, -36.0 - k * 16.0))
	b.place_free("dawn_engine", Vector3(0, 0, b.front() + 20.0) if Terrain.canyon() else Vector3(0, 0, -76), 0, 5); b.place_free("siren_keeper", Vector3(-12, 0, 24) if Terrain.canyon() else Vector3(-20, 0, 12))
	check(await soon(func() -> bool: return Game.hype.on() and Game.auto.on(&"siren") and Game.auto.on(&"strike")), "engine lit, Keeper at the dial (%s)" % str(Game.auto.jobs().filter(func(j: Dictionary) -> bool: return j.on).map(func(j: Dictionary) -> String: return j.name))); await wait(12.0)
	cmd(&"siren", &"cmd_set_volume", [10])
	# Nobody at the controls, and one of them claims a million hits.
	_flat_out = true; await soon(func() -> bool: return float(Game.hype._awake.get(ada, 0.0)) <= 0.0, 30.0); _hold(0.0, false)
	await ask(ada, "lie", Vector3(6, 0, 0), "lied", 30.0); check(Game.hype.value < 0.001, "a player who stands still and sends hits gets nothing (%.3f)" % Game.hype.value); check(not Game.auto.running(), "nor can they switch the jobs on")
	_hold(0.0, false); var t0 := Time.get_ticks_msec(); await ask(ada, "lie", Vector3(8, 1, 0), "lied", 30.0); var most := (Time.get_ticks_msec() - t0) * 0.001 / Hype.FILL + 0.02
	check(Game.hype.value <= most, "nor does flooding fill it faster than honest play could (%.3f of %.3f)" % [Game.hype.value, most])
	_hold(0.0, false); var hurt: Variant = await ask(ada, "hunt", ground(0, -10), "hunted", 40.0); _flat_out = false
	check(Game.hype.value > 0.04, "a client's own shots fill the shared meter: %.3f in 12 s, %s damage" % [Game.hype.value, hurt])
	await _agree("Ada", ada, 0.55); await _agree("Bo", bo, 0.55)
	await ask(ada, "stance", Vector3.ZERO, "purse"); check(Game.auto.treasury.stance == 2, "a client turns the Keeper to Greedy for everybody"); var got: Variant = await ask(bo, "purse", Vector3.ZERO, "purse"); check(got != null and got == _purse() and got[2], "and Bo reads the same Treasury and live jobs: %s, %s" % [got, _purse()])

## Host: something to shoot at, close to Ada.
var _flat_out := false
func _targets() -> void:
	var r := body(ada)
	if r == null or h.alive_count > 60: return
	for k in 8: var a := randf() * TAU; still(0, r.global_position.x + cos(a) * randf_range(7, 14), r.global_position.z + sin(a) * randf_range(7, 14), 200.0)
## The meter at v. keep: nobody has to fight for it for the next hours.
func _hold(v: float, keep := true) -> void:
	Game.hype._busy.clear(); Game.hype._deep.clear(); Game.hype.value = v; Game.hype._low = -1e6 if keep else 0.0
func _agree(n: String, peer: int, v: float) -> void:
	_hold(v); await wait(2.5); var got: Variant = await ask(peer, "hype", Vector3.ZERO, "hype"); var mine := _hype()
	check(got != null and absf(got[0] - mine[0]) < 0.03 and got[1] == mine[1] and mine[1] > 0 and absf(got[2] - mine[2]) < 1.0 and got[3] == mine[3] and mine[3] != 0, "%s reads the same Hype and jobs as the host: %s, %s" % [n, got, mine])

## Seconds until the host has noticed. It must not stand still meanwhile.
func _kill(r: String) -> float:
	var t0 := order("KILL " + r); var last := t0; var gap := 0; var id := ada
	while Net.roster.has(id) and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame; gap = maxi(gap, Time.get_ticks_msec() - last); last = Time.get_ticks_msec()
	await get_tree().process_frame; await get_tree().process_frame
	check(gap < 500 and not Net.roster.has(id) and body(id) == null and Game.world.get_node_or_null("Players/P%d" % id) == null, "her body goes too, and the host never stopped (longest frame %d ms)" % gap)
	return (last - t0) * 0.001
