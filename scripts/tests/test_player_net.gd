extends Node
## Two processes: a client buys, shoots and throws; the host must agree. Run: bash tools/... see bottom of this comment.
##   tools/gd.sh <a> --headless res://scripts/tests/test_player_net.tscn -- --test --role=host --port=27715
##   tools/gd.sh <b> --headless res://scripts/tests/test_player_net.tscn -- --test --role=client --port=27715
var host := false
var fails := 0
var p: PlayerController
func check(ok: bool, what: String) -> void:
	print("[%s] %s  %s" % ["host" if host else "client", "PASS" if ok else "FAIL", what])
	if not ok: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _ready() -> void:
	host = Game.arg("role", "host") == "host"
	Net.session_started.connect(_start)
	if host:
		check(Net.host_game() == OK, "hosting")
		var n := 0.0
		while (Net.roster.size() < 2 or not Net.all_ready()) and n < 60.0: await wait(0.1); n += 0.1
		Net.start_session(4242, 1_000_000, false)
	else:
		for k in 60:
			Net.join_game("127.0.0.1")
			while Net.online and Net.roster.is_empty(): await get_tree().process_frame
			if Net.online: break
			await wait(0.5)
		Net.set_ready(true)

func _start() -> void:
	GameState.reset(Net.session.seed); add_child(GameWorld.new())
	p = Game.player; p.virtual_input = true
	if host: await _host()
	else: await Net.peer_ready; await _client()
	print("[%s] RESULT %s" % ["host" if host else "client", "OK" if fails == 0 else "%d FAILED" % fails]); get_tree().quit(fails)

func _host() -> void:
	Economy.bank = {"usd": 99999, "scr": 999, "cor": 999, "hrt": 99}; Economy.earn("usd", 1)
	var h := Game.horde
	for k in 90:
		h.relaxed = false; Game.siren.relaxed = false; p.hp = p.max_hp
		p.teleport(Vector3(0, 0.2, -14))
		if h.alive_count < 6:
			for j in 6: var i := h.spawn(0, randf_range(-3, 3), 21 + randf() * 4); h.stun_t[i] = 60.0
		await wait(0.5)
		if Net.roster.size() < 2: break
	var peer: int = Game.gadgets.loadouts.keys().filter(func(q: int) -> bool: return q != 1)[0] if Game.gadgets.loadouts.size() > 0 else 0
	var l: Dictionary = Game.gadgets.loadouts.get(peer, {})
	check(l.get("weapons", []).size() == 5 and l.get("gear", {}).get("gloves", 0) == 1, "host tracks the client's loadout %s" % str(l))
	check(float(GameState.stats.get(peer, {}).get("kills", 0)) >= 8, "client scored %s kills" % str(GameState.stats.get(peer, {})))

func _kills() -> float: return float(GameState.stats.get(Net.my_id(), {}).get("kills", 0))

func _client() -> void:
	p.teleport(Vector3(-11, 0.2, -1)); await wait(1.5)
	for id: String in ["pump", "grenadelauncher", "arccannon", "flamethrower"]: p.weapons.buy(id); await wait(0.4)
	p.weapons.buy_gadget("frag"); p.buy_gear("gloves"); await wait(1.0)
	check(p.weapons.owned.size() == 5 and p.gear.gloves == 1 and "frag" in p.weapons.gadgets, "purchases arrive: %s" % str(p.weapons.owned))
	p.teleport(Vector3(0, 0.2, 14)); await wait(0.5)
	for id: String in ["pump", "grenadelauncher", "arccannon", "flamethrower"]:
		p.weapons.equip(DB.weapon(id).slot, id); await wait(0.6)
		var k0 := _kills(); var e := 0.0
		while e < 5.0:
			var z := Game.horde.find_target(p.global_position, 40.0)
			if not Game.horde.alive(z):
				for i in Game.horde.in_radius(p.global_position, 30.0, 1): z = i
			if Game.horde.alive(z):
				var to := Game.horde.pos_of(z) - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); p.bot_fire(true)
			await get_tree().physics_frame; e += get_physics_process_delta_time()
		p.bot_fire(false); await wait(1.2)
		check(_kills() > k0, "%s kills over the wire (%d)" % [id, _kills() - k0])
	p.bot_look(PI, -0.1); p.bot_press("gadget"); await wait(0.4)
	check(Game.gadgets.live.size() == 1, "client sees its frag"); await wait(2.0); check(Game.gadgets.live.is_empty(), "and its blast")
