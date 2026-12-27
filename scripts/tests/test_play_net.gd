extends PlayKit
## Two real games on one machine: the client builds, buys, fights, goes down, is picked up, loses with the host and starts over.
## Pairs of processes: tools/pair_test.sh test_play_net 27735 (or --role=host / --role=client by hand).
var host := false

func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 8.0) -> bool:
	while t > 0.0 and not what.call(): await wait(0.05); t -= 0.05
	return what.call()
func mate() -> RemotePlayer:
	for k in Game.players: if Game.players[k] is RemotePlayer: return Game.players[k]
	return null
## Both sides wait here until the other has arrived.
var _stage := {}
func meet(n: int) -> void:
	_mark.rpc(n)
	check(await soon(func() -> bool: return _stage.get(n, false), 25.0), "both reach step %d" % n)
@rpc("any_peer", "call_remote", "reliable")
func _mark(n: int) -> void: _stage[n] = true

func heard(t: String) -> bool: return Net.chats.any(func(m: Dictionary) -> bool: return m.text == t)
## The box is there without asking, Enter opens the line, and both read the same with the time on it.
func _key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func _nudge(v: Vector2) -> void: var e := InputEventMouseMotion.new(); e.relative = v; e.position = Vector2(400, 300); Input.parse_input_event(e)
## A machine without a screen does not move the other beans, so time passes for this one by hand.
func _pass(secs_: float) -> void:
	if DisplayServer.get_name() == "headless": for k in ceili(secs_ * 10.0): mate()._animate(0.1)
## Hold, point, let go: as the hand does it, on both machines at once.
func _faces() -> void:
	var mine := 0 if host else 2; var theirs := 2 if host else 0; var v := p.virtual_input; p.virtual_input = false; var yaw := p.yaw; var way := Vector2.from_angle(-PI * 0.5 + TAU * mine / RunSync.EMOTES.size())
	_key(KEY_C, true); await wait(0.3); check(EmoteWheel.up() and not p.ui_open and p.just("fire") == false, "C holds the wheel open, the player may still walk")
	for k in 6: _nudge(way * 12.0); await wait(0.03)
	check(EmoteWheel.up() and EmoteWheel.now.pick == mine, "the mouse points at a face"); check(is_equal_approx(p.yaw, yaw), "and does not turn the player")
	_key(KEY_C, false); await wait(0.15); check(not EmoteWheel.up(), "letting go closes it")
	check(await soon(func() -> bool: return mate()._emote == RunSync.EMOTES[theirs] and mate()._emote_t > 0.0, 4.0), "the friend makes the face (%s)" % mate()._emote); await wait(0.3); _pass(0.3); check(mate()._bubble.visible and mate()._bubble.position.y > 2.0, "in a bubble over the head"); await wait(5.4); _pass(5.4); check(not mate()._bubble.visible, "which goes away")
	_key(KEY_C, true); await wait(0.4); _key(KEY_C, false); await wait(0.15); check(not EmoteWheel.up() and mate()._emote_t <= 0.0, "let go in the middle: nothing")
	_key(KEY_C, true); await wait(0.05); _key(KEY_C, false); await wait(0.4); check(EmoteWheel.up() and EmoteWheel.now.latched, "a tap leaves it open")
	_key(KEY_ESCAPE, true); _key(KEY_ESCAPE, false); await wait(0.2); check(not EmoteWheel.up() and not Game.hud.any_open(), "Esc closes only the wheel")
	_key(KEY_TAB, true); await wait(0.5); check(Game.hud.scores.visible and not Game.hud.any_open(), "Tab holds the scoreboard, not the Siren"); _key(KEY_TAB, false); await wait(0.6); check(not Game.hud.scores.visible, "and lets it go"); p.virtual_input = v

func _chat() -> void:
	var box := Game.hud.chat; check(box.visible and heard("Hi from the lobby") and heard("Off we go"), "the chat stands on the left and still knows the lobby")
	var enter := InputEventKey.new(); enter.physical_keycode = KEY_ENTER; enter.keycode = KEY_ENTER; enter.pressed = true
	get_viewport().push_input(enter); await wait(0.3)
	check(Game.hud.screen_name == "chat" and box.writing() and p.ui_open, "Enter opens the line, the player stands still")
	for c in "wet": var key := InputEventKey.new(); key.keycode = OS.find_keycode_from_string(c.to_upper()); key.physical_keycode = key.keycode; key.unicode = c.unicode_at(0); key.pressed = true; get_viewport().push_input(key)
	await wait(0.2); check(box.line.text == "wet" and Game.hud.screen_name == "chat", "keys write, they do nothing else (%s)" % box.line.text)
	get_viewport().push_input(enter); await wait(0.3); check(not Game.hud.any_open() and await soon(func() -> bool: return heard("wet")), "Enter sends it and does not open it again")
	get_viewport().push_input(enter); await wait(0.3); check(box.writing() and box.line.text == "", "a fresh line the next time")
	box.line.text = "%s [interact] " % ("Host" if host else "Guest") + "w".repeat(90); box.line.text_submitted.emit(box.line.text); await wait(0.2)
	check(not Game.hud.any_open() and not box.writing() and not p.ui_open, "sending closes it"); check(await soon(func() -> bool: return heard("Host [interact] " + "w".repeat(90)) and heard("Guest [interact] " + "w".repeat(90))), "both read both")
	var clock := RegEx.create_from_string("^[0-2][0-9]:[0-5][0-9]$"); check(Net.chats.all(func(m: Dictionary) -> bool: return clock.search(m.time) != null), "every line has its time (%s)" % Net.chats[-1].time)
	check(Net.chats.any(func(m: Dictionary) -> bool: return m.name == Net.name_of(1)) and Net.chats.any(func(m: Dictionary) -> bool: return m.name == Net.name_of(Net.my_id())), "and a name"); await wait(0.2)
	check(box._rows.size() > Net.chats.size() and box._rows.all(func(r: Dictionary) -> bool: return r.x + UI.width(r.t, ChatBox.FS) <= box.size.x), "long words stay inside the box (%d rows)" % box._rows.size())
	await wait(7.0); check(box.visible and heard("Hi from the lobby"), "it does not go away")
	# Out loud: from the friend's mouth, my own in my ears, and nothing at all once the slider is at 0.
	var pal := mate().peer; var n0 := Net.voice.spoken; await meet(20); Net.say("Hello! Are you ready?"); check(await soon(func() -> bool: return Net.voice.spoken >= n0 + 2, 6.0), "both lines are spoken (%d)" % (Net.voice.spoken - n0))
	var mouth: AudioStreamPlayer3D = Net.voice._mouths[pal][0]; check(mouth.stream != null and mouth.global_position.distance_to(mate().global_position) < 3.0 and mouth.playing and not Net.voice._mouths[pal][1].playing, "the friend's comes from the friend"); check(Net.voice._mouths[Net.my_id()][0].stream == null, "mine does not come from a place")
	check(AudioServer.get_bus_index(&"Voice") > 0 and mouth.bus == &"Voice", "on its own slider"); var vol: float = Settings.values["voice"]; Settings.values["voice"] = 0.0; await meet(21); n0 = Net.voice.spoken; Net.say("psst %s" % host); await soon(func() -> bool: return heard("psst true") and heard("psst false")); await wait(0.8); check(Net.voice.spoken == n0, "switched off, nobody talks"); await meet(22); Settings.values["voice"] = vol; await wait(3.0)
	if not host: for i in 20: Net.say("spam %d" % i)
	await wait(1.5); var got := Net.chats.filter(func(c: Variant) -> bool: return "spam " in str(c)).size(); check(got >= 5 and got <= 9, "nobody floods it: %d of 20 lines" % got)

func play() -> void:
	host = Game.arg("role", "host") == "host"
	await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 40.0), "a friend joins"); check(await soon(func() -> bool: return heard("Hi from the lobby"), 5.0), "and says hello in the lobby"); Net.say("Off we go"); Net.start_session(4242, 1_000_000)
	else:
		for k in 40:
			Net.join_game("127.0.0.1"); await wait(0.5)
			if Net.online and not Net.roster.is_empty(): break
		Net.say(" Hi from\nthe lobby "); Net.set_ready(true)
	check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active() and mate() != null, 40.0), "both are in the village")
	grab(); Game.hud.guide.off = true; await wait(1.0); await _chat(); await _faces()
	if host: Economy.bank = {"usd": 50000}; Economy.earn("usd", 1)
	await meet(1); await wait(0.6)
	# The client builds and shops with the shared purse.
	if host: await soon(func() -> bool: return b.count("watchtower") == 1 and b.of_kind("turret")[0].level == 2); check(b.count("watchtower") == 1 and b.count("wood_wall") == 0, "host sees the client's tower and the sold wall")
	else:
		p.teleport(ground(0, -24)); await wait(0.4); var usd: int = Economy.bank.usd; check(usd > 40000, "one purse for both (%d)" % usd)
		var at := b.snap(Vector3(0, 0, -18), "watchtower", 0); check(b.why_not("watchtower", at, 0) == "", "client may build"); cmd(&"build", &"cmd_place", ["watchtower", at, 0]); check(await soon(func() -> bool: return b.count("watchtower") == 1), "client's tower stands")
		var t := b.of_kind("turret")[0]; cmd(&"build", &"cmd_upgrade", [t.uid]); check(await soon(func() -> bool: return t.level == 2), "and grows")
		var spot := b.snap(Vector3(-8, 0, -20), "wood_wall", 0); check(b.why_not("wood_wall", spot, 0) == "", "room for a wall: %s" % b.why_not("wood_wall", spot, 0)); cmd(&"build", &"cmd_place", ["wood_wall", spot, 0]); await soon(func() -> bool: return b.count("wood_wall") == 1); cmd(&"build", &"cmd_sell", [b.of_kind("wall")[0].uid]); check(await soon(func() -> bool: return b.count("wood_wall") == 0), "a wall comes and goes")
		check(await soon(func() -> bool: return Economy.bank.usd < usd), "and the purse shrinks")
		p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.5); p.weapons.buy("pump"); check(await soon(func() -> bool: return "pump" in p.weapons.owned), "client buys a gun")
	await meet(2)
	if host: check(Game.gadgets.loadouts.values().any(func(l: Dictionary) -> bool: return "pump" in l.weapons), "the host knows what the friend bought")
	else: cmd(&"siren", &"cmd_set_volume", [10])
	check(await soon(func() -> bool: return s.volume == 10 and not h.relaxed), "the client turns the dial for everybody"); check(await soon(func() -> bool: return h.alive_count > 0), "and both see who comes")
	await meet(3)
	# Down and up again.
	if host:
		p.teleport(ground(4, 14)); check(await soon(func() -> bool: return mate().downed), "host sees the friend fall"); p.teleport(mate().global_position + Vector3(1.2, 0.2, 0)); await wait(0.4)
		p.bot_hold("interact", true); check(await soon(func() -> bool: return not mate().downed, 6.0), "holding E picks them up"); p.bot_hold("interact", false)
	else:
		p.teleport(ground(0, 16)); await wait(0.6); Game.hud.open_siren(); await wait(0.2); p.take_damage(500, &"hit"); check(p.downed and not Game.hud.any_open(), "client goes down, console closes"); check(await soon(func() -> bool: return not p.downed, 15.0), "and is picked up"); check(p.hp > 10.0 and p.can_act(), "with some health (%.0f)" % p.hp)
	await meet(4)
	# Nobody comes this time.
	if not host: p.teleport(ground(0, 30)); await wait(0.4); p.take_damage(500, &"hit"); p.down_t = 0.3; await wait(0.6); check(p.dead and p.down_t > 4.0 and p.down_t <= 5.0, "client bleeds out, five seconds to go (%.1f)" % p.down_t); p.down_t = 0.3; await wait(0.8); check(not p.downed and not p.dead and p.global_position.distance_to(Game.world.spawn_point()) < 6.0, "and wakes at the hall")
	await meet(5)
	if Terrain.canyon(): await _front()
	# Lost together, started over together.
	if host: b.damage(1, 1e7, &"boss")
	check(await soon(func() -> bool: return GameState.phase == GameState.Phase.DEFEAT), "both lose the hall"); check(await soon(func() -> bool: return Game.hud.screen_name == "defeat"), "both read the card")
	await meet(6); if host: RunFlow.retry(false)
	check(await soon(func() -> bool: return Game.world != null and GameState.active() and GameState.run_time < 5.0 and mate() != null, 20.0), "both are in the new run"); await wait(1.0); grab()
	var ids := b.buildings.values().map(func(x: Building) -> String: return x.data.id); ids.sort()
	check(ids == ["ammo_crate", "armory", "home_a", "home_b", "home_c", "home_d", "home_e", "siren", "town_hall"] and Economy.bank.usd == Economy.START_USD + Economy.START_MATE and s.volume == 0 and p.weapons.owned.size() == 1 and Game.players.size() == 2, "a clean one: %s, $%d, Siren %d, %s, %d players" % [ids, Economy.bank.usd, s.volume, p.weapons.owned, Game.players.size()]); await meet(7)
	await _again()

## Leaves in the middle of the run and comes back under the same name: everything they had is still theirs.
func _again() -> void:
	if host:
		Economy.bank = {"usd": 90000}; Economy.earn("usd", 1); await meet(8)
		check(await soon(func() -> bool: return Game.gadgets.loadouts.values().any(func(l: Dictionary) -> bool: return "pump" in l.weapons and l.gear.vest > 0)), "the friend shops again")
		p.teleport(ground(0, 16)); lay("steel_wall", Vector3(-20, 0, 18)); var w := b.of_kind("wall")[0]; w.hp = w.max_hp() * 0.5; GameState.kills = 60000; GameState.run_time += 60.0
		check(await soon(func() -> bool: return Game.players.size() == 1, 25.0), "host carries on alone"); check(GameState.active(), "in the same run")
		cmd(&"gadgets", &"cmd_gadget", ["cryomine", ground(6, 10), Vector3.ZERO]); Game.hud.open_pause(); await wait(0.3); check(not get_tree().paused, "a hosted game never stands still, not even with nobody else in it")
		check(await soon(func() -> bool: return mate() != null, 40.0), "the friend is back"); check(not get_tree().paused, "and the world goes on"); Game.hud.close_all()
	else:
		await meet(8); p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.6); p.weapons.buy("pump"); await soon(func() -> bool: return "pump" in p.weapons.owned)
		cmd(&"gadgets", &"cmd_buy_gear", ["vest"]); await soon(func() -> bool: return int(p.gear.get("vest", 0)) > 0); check("pump" in p.weapons.owned and int(p.gear.get("vest", 0)) > 0, "buys a gun and a vest")
		await wait(3.0); Net.leave(); await wait(1.5); check(not Net.online, "client leaves"); await wait(3.0)
		for k in 20:
			Net.join_game("127.0.0.1"); await wait(1.0)
			if Net.online and not Net.roster.is_empty(): break
		check(await soon(func() -> bool: return Game.world != null and Game.player != null and Net.synced and mate() != null, 40.0), "and comes back"); grab(); Game.hud.guide.off = true
		check(await soon(func() -> bool: return "pump" in p.weapons.owned and int(p.gear.get("vest", 0)) > 0), "with gun and vest (%s, %s)" % [p.weapons.owned, p.gear])
		check(Game.hud.vitals._pops.all(func(q: Dictionary) -> bool: return q.n < 5000) and Game.hud.vitals._gain.values().all(func(n: int) -> bool: return n < 5000), "no giant +$ for what was there already"); await wait(1.0)
		check(Game.hud.messages._banner.is_empty() and Game.hud.messages._queue.is_empty(), "and no old milestones")
	await meet(9); await wait(0.5)
	if host:
		var w := b.of_kind("wall")[0]; var v: int = b.sell_value(w).usd; _tell.rpc("sell", v); _tell.rpc("lying", Game.gadgets._lying().size()); w.hp = w.max_hp() * 0.5; await meet(10); var hp := w.hp; await meet(11); check(is_equal_approx(w.hp, hp), "a wrench 30 m away repairs nothing"); await meet(12); check(absf(w.hp - hp - w.max_hp() * 0.05) < 1.0, "one next to it mends a twentieth (%.1f of %.0f)" % [w.hp - hp, w.max_hp()])
		var uid: int = Game.gadgets._uid; await meet(13); await wait(0.6); check(Game.gadgets._uid == uid and Game.gadgets.last_chain.is_empty(), "nothing leaves a launcher nobody bought"); await meet(14)
	else:
		await soon(func() -> bool: return _said.has("lying")); var w := b.of_kind("wall")[0]; check(b.sell_value(w).usd == _said.get("sell", -1), "same sell value on both (%d, host %d)" % [b.sell_value(w).usd, _said.get("sell", -1)]); check(Game.gadgets._lying().size() == _said.get("lying", -1), "and the same things lying about (%d, host %d)" % [Game.gadgets._lying().size(), _said.get("lying", -1)])
		await meet(10); p.teleport(w.position + Vector3(30, 0.3, 0)); await wait(0.6); cmd(&"build", &"cmd_wrench", [w.uid]); await wait(0.6); await meet(11); p.teleport(w.position + Vector3(0, 0.3, 3)); await wait(0.8); cmd(&"build", &"cmd_wrench", [w.uid]); await wait(0.6); await meet(12)
		for id in ["grenadelauncher", "rocketpod"]: cmd(&"gadgets", &"cmd_launch", [id, p.eye_pos(), Vector3(0, 5, -20), 0.0])
		cmd(&"gadgets", &"cmd_chain", [0, "arccannon"]); cmd(&"gadgets", &"cmd_blast", ["arccannon", ground(0, -20)]); await meet(13); await meet(14)
	if not host: await wait(1.0); Net.leave(); await wait(1.0); check(not Net.online, "client leaves for good")
	else: check(await soon(func() -> bool: return Game.players.size() == 1, 25.0), "host is alone again")
var _said := {}
@rpc("any_peer", "call_remote", "reliable")
func _tell(k: String, v: Variant) -> void: _said[k] = v

## Both see the same front line, and the same bolts.
func _front() -> void:
	b.grace = 0.0
	if host: Game.objectives.claim_to(-51.0)
	else: await soon(func() -> bool: return Game.objectives.taken > 0)
	var first := Terrain.FRONT; var relays := 0 # The friend may be quicker than we can count.
	if not host: cmd(&"build", &"cmd_place", ["relay", b.snap(Vector3(12, 0, first - 6.0), "relay", 0), 0])
	check(await soon(func() -> bool: return b.count("relay") == relays + 1), "the client plants a relay"); await wait(0.3); check(b.front() < first - 10.0 and absf(Game.horde.pace_at(0, b.front() + 4.0) - 1.0) < 0.03, "both have the line at %.0f" % b.front()); await meet(50)
	if host: b.damage(b.of_kind("relay")[0].uid, 1e6)
	check(await soon(func() -> bool: return b.count("relay") == relays), "it falls"); await wait(0.3); check(b.front() < first - 10.0, "and both keep the land at %.0f" % b.front()); await meet(51)
	if not host: p.max_hp = 1000; p.hp = 1000; p.teleport(ground(0, Terrain.DREAD + 14.0))
	check(await soon(func() -> bool: return not Game.dread._bolts.is_empty(), 6.0), "both see the bolts"); await wait(2.5)
	if not host: check(p.hp < 1000.0, "which hurt the client (%.0f of 1000)" % p.hp); p.teleport(ground(0, 20)); p.max_hp = 100; p.hp = 100
	await meet(52)
