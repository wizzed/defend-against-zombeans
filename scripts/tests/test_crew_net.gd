extends PlayKit
## What two machines have to agree on late in a run: the Dawn Engine's beam, the Dreadnought's escort, blows from towers and
## bosses, big guns at full speed, burning ground for whoever joins late, and whose record a win is when the friend has gone.
## Pairs of processes: tools/pair_test.sh test_crew_net 27795 [ring].
var host := false
var g: GadgetSystem
var _stage := {}
var _said := {}

func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 8.0) -> bool:
	while t > 0.0 and not what.call(): await wait(0.05); t -= 0.05
	return what.call()
func mate() -> RemotePlayer:
	for k in Game.players: if Game.players[k] is RemotePlayer: return Game.players[k]
	return null
func friend() -> int:
	for k: int in Game.players: if k != 1: return k
	return 0
func meet(n: String) -> void:
	_mark.rpc(n)
	if not await soon(func() -> bool: return _stage.has(n), 40.0): check(false, "both reach '%s'" % n)
@rpc("any_peer", "call_remote", "reliable")
func _mark(n: String) -> void: _stage[n] = true
@rpc("any_peer", "call_remote", "reliable")
func _tell(k: String, v: Variant) -> void: _said[k] = v
func hear(k: String) -> Variant:
	await soon(func() -> bool: return _said.has(k), 20.0)
	return _said.get(k)

func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		Records._data().runs = {}
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 10_000)
	else: await _join(); Net.set_ready(true)
	await _arrive()
	if host: rich(); Economy.earn("usd", 1); cmd(&"siren", &"cmd_set_volume", [10])
	check(await soon(func() -> bool: return not h.relaxed), "the horn is on"); Game.director.process_mode = PROCESS_MODE_DISABLED
	await _dawn(); await _escort(); await _blows(); await _metered(); await _guns(); await _fire(); await _win()

func _join() -> void:
	for k in 300:
		Net.join_game("127.0.0.1"); await wait(0.6)
		if Net.online and not Net.roster.is_empty(): return
func _arrive() -> void:
	check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active() and (host or Net.synced) and mate() != null, 60.0), "both are in the village")
	grab(); g = Game.gadgets; Game.hud.guide.off = true; await wait(1.0)

# ---------------------------------------------------------------- the beam

var _gap := []; var _odd := 0
@rpc("any_peer", "call_remote", "reliable")
func _beam(yaw: float, on: bool, who: int, t: float) -> void:
	var d := Game.dawn
	if not d.sweeping or not on: return # The two ends of the sweep are a few frames apart.
	if who != d.shooter: _odd += 1
	_gap.append([absf(angle_difference(yaw, d._yaw)), absf(t - d._s_t)])

func _dawn() -> void:
	var d := Game.dawn
	if host:
		for k in 14:
			if DawnEngine.ground_won(): break
			if Terrain.canyon(): b.place_free("citadel", Vector3([-20.0, 20.0][k % 2], 0, maxf(b.front() - 6.0, Terrain.FRONT_MAX - 6.0)))
			else: b.place_free("citadel", Vector3(0, 0, -36.0 - k * 16.0))
		await wait(0.3); s.level = 5; var at := Vector3.INF
		for z in range(0, 60, 2): for x in range(-24, 25, 4):
			var q := b.snap(Vector3(x, 0, (b.front() + z) if Terrain.canyon() else -60.0 - z), "dawn_engine", 0)
			if at == Vector3.INF and b.why_not("dawn_engine", q, 0) == "": at = q
		check(at != Vector3.INF, "room for the engine"); b.place_free("dawn_engine", at); await wait(0.3)
		while d.b and d.b.level < DawnEngine.LIT: cmd(&"build", &"cmd_upgrade", [d.b.uid]); await wait(0.1)
	check(await soon(func() -> bool: return d.lit, 15.0), "the engine is lit on this machine"); check(await soon(d.ready_to_fire, 15.0), "and ready to fire")
	if host: # Their guns would shoot what only the sun may touch.
		for x in b.buildings.values(): if x.data.id == "citadel": Net.broadcast(&"build", &"ev_removed", [x.uid, false])
	await meet("lit"); var e := d.b.position; var out := DawnEngine.outward(e); var mid := atan2(-out.x, -out.z); var hit := mid + 0.7; var off := mid - 0.9
	var spot := func(a: float) -> Vector3: return e + Vector3(-sin(a), 0, -cos(a)) * 22.0
	if host:
		Game.units.process_mode = PROCESS_MODE_DISABLED; Game.objectives.view.process_mode = PROCESS_MODE_DISABLED # Nor the soldiers, nor the guns of a taken zone.
		h.clear(); var burn := []; var calm := []
		for k in 8:
			var o := Vector3(k % 3 - 1, 0, k / 3 - 1) * 1.5; var q: Vector3 = spot.call(hit) + o; var r: Vector3 = spot.call(off) + o
			burn.append(still(0, q.x, q.z, 200.0)); calm.append(still(0, r.x, r.z, 200.0))
		await wait(0.5); await meet("aim"); check(await soon(func() -> bool: return d.sweeping), "the friend's lever starts the sweep on the host"); check(d.shooter == friend(), "and the host knows who holds it")
		# Who falls outside the beam, when and by whose hand.
		var by := h.kills_by.duplicate(); var gone := []; var t1 := h._t; var hp0: Array = calm.map(func(i: int) -> float: return h.hp[i])
		while h._t - t1 < 5.2:
			await get_tree().physics_frame
			for k in calm.size():
				var i: int = calm[k]
				if h.live[i] == 0 and not i in gone: gone.append(i); note("a bystander falls at %.2f s, %.1f m from the engine, last hit by %d, kills by source %s, before %s" % [h._t - t1, Vector2(h.px[i] - e.x, h.pz[i] - e.z).length(), h.last_hit[i], h.kills_by, by])
				elif h.live[i] == 1 and h.hp[i] < hp0[k] - 0.5: note("a bystander is hurt at %.2f s: %.0f, stands %.1f m from where it was put, bits %d" % [h._t - t1, h.hp[i], Vector2(h.px[i] - (spot.call(off) as Vector3).x, h.pz[i] - (spot.call(off) as Vector3).z).length(), h.bits[i]]); hp0[k] = h.hp[i]
		check(burn.all(func(i: int) -> bool: return h.live[i] == 0), "what the friend looks at burns"); check(calm.all(func(i: int) -> bool: return h.live[i] == 1), "what the friend does not look at stands (%d of 8)" % calm.filter(func(i: int) -> bool: return h.live[i] == 1).size())
		await soon(func() -> bool: return not d.sweeping); await wait(0.5); var worst := 0.0; var late := 0.0
		for q: Array in _gap: worst = maxf(worst, q[0]); late = maxf(late, q[1])
		check(_gap.size() > 15 and worst < 0.25 and _odd == 0, "both beams point the same way: %.1f degrees apart at worst, clocks %.2f s, %d looks" % [rad_to_deg(worst), late, _gap.size()])
		check(float(GameState.stats.get(friend(), {}).get("kills", 0)) >= 8.0, "the kills are the friend's (%s)" % GameState.stats.get(friend(), {}).get("kills", 0)); check(d.sweeps == 1, "one sweep")
	else:
		p.max_hp = 1e6; p.hp = 1e6 # The Dread Gate's towers reach this far.
		p.teleport(e + out * 8.0 + Vector3.UP * 0.5); await wait(0.6); face(spot.call(mid)); await meet("aim"); await wait(0.2); p.bot_press("interact"); check(await soon(func() -> bool: return d.sweeping, 3.0), "the client pulls the lever with E"); check(d.shooter == Net.my_id(), "and holds it")
		var t := 0.0
		while d.sweeping and t < 9.0: face(spot.call(hit)); _beam.rpc(d._yaw, d.sweeping, d.shooter, d._s_t); await wait(0.2); t += 0.2
		check(absf(angle_difference(d._yaw, hit)) < 0.15, "it ends where the client looks (%.0f degrees off)" % rad_to_deg(absf(angle_difference(d._yaw, hit)))); check(d.charge < 0.5 and d.sweeps == 1, "the lens is empty after one sweep")
	await meet("swept")
	if host: Net.broadcast(&"build", &"ev_removed", [d.b.uid, false]); h.clear(); Game.units.process_mode = PROCESS_MODE_INHERIT; Game.objectives.view.process_mode = PROCESS_MODE_INHERIT
	await soon(func() -> bool: return d.b == null); await meet("dark")

# ---------------------------------------------------------------- the escort

func _boss() -> BigEnemy:
	for x in Game.bosses.active: if x.kind == "dreadnought" and not x.dead: return x
	return null
func _escort() -> void:
	var z := -100.0 if Terrain.canyon() else -88.0
	if host: p.teleport(ground(0, 20)); Game.bosses.spawn_miniboss("dreadnought", Vector3(0, 0, z))
	else: p.teleport(ground(6, 20))
	check(await soon(func() -> bool: return _boss() != null), "the Dreadnought is here"); var x := _boss(); await soon(func() -> bool: return x.act != &"enter", 12.0)
	if host:
		var into: Vector3 = x.call("inward")
		for k in 14: var q := x.global_position + into * (8.0 + (k / 5) * 3.0) + into.cross(Vector3.UP) * ((k % 5 - 2) * 2.0); h.spawn(3, q.x, q.z)
	await meet("march"); await wait(4.0)
	for n in 4:
		if host:
			var l := []; for id: int in x._escort: if h.live[id] == 1: l.append([id, h.px[id], h.pz[id]])
			_tell.rpc("esc%d" % n, [x.global_position, l]); await wait(1.5)
		else:
			var a: Array = await hear("esc%d" % n); var worst := 0.0; var sum := 0.0; var lost := 0; var both := 0; var bg := Vector2(a[0].x - x.global_position.x, a[0].z - x.global_position.z).length()
			for q: Array in a[1]:
				if h.live[q[0]] == 0: lost += 1; continue
				var o := Vector2(h.px[q[0]] - q[1], h.pz[q[0]] - q[2]).length(); worst = maxf(worst, o); sum += o; both += int(x._escort.has(q[0]))
			# The delay is the same however fast they run, so a loud Siren makes it more metres.
			# Whoever just got or lost the job on one side only is a step or two off until the next correction. All of them together are not.
			var m: int = a[1].size(); check(m >= 6 and lost == 0 and sum / maxf(m, 1) < 0.8 * maxf(1.0, h.haste) and worst < 4.0 * maxf(1.0, h.haste) and bg < 1.5, "look %d: %d in the escort, worst %.2f m apart, mean %.2f, boss %.2f m, %d have the job on both" % [n, m, worst, sum / maxf(m, 1), bg, both])
	await meet("marched")
	if host: h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT)
	check(await soon(func() -> bool: return _boss() == null), "it falls on both"); await wait(1.0)
	if host: h.clear()
	await meet("buried")

# ---------------------------------------------------------------- blows

func _blows() -> void:
	if host:
		p.teleport(ground(-20, 24)); await meet("stand"); await wait(0.6); var m := mate(); var at := m.global_position + Vector3.UP; var hp := p.hp
		for q: Array in [["one", 1, 0.0], ["three", 3, 0.15], ["same", 3, 0.0]]:
			await meet("blow " + q[0])
			for k in q[1]:
				h.hurt_attractors(at, 3.0, 40.0, &"hit")
				if q[2] > 0.0: await wait(q[2])
			await wait(0.8); await meet("felt " + q[0])
		await meet("blow boss"); Game.bosses.spawn_miniboss("hulk", ground(30, -60)); await wait(0.1); Game.bosses.active[-1].strike(m.global_position, 4.0, 0.0, 0.35); await wait(0.8); await meet("felt boss")
		await meet("blow far"); h.hurt_attractors(at + Vector3(12, 0, 0), 3.0, 40.0, &"hit"); await wait(0.8); await meet("felt far")
		check(is_equal_approx(p.hp, hp), "none of it reached the host, 20 m away"); h.damage(Game.bosses.active[-1].horde_id, 1e9, 0, HordeManager.Src.CHEAT); h.clear()
	else:
		p.teleport(ground(12, 24)); p.max_hp = 1000.0; check(p.can_act(), "the client is on their feet"); await meet("stand")
		for q: Array in [["one", 40.0, "one tower bolt lands once"], ["three", 120.0, "three bolts in half a second land in full"], ["same", 120.0, "three in the same frame too"], ["boss", 35.0, "a boss blow lands once"], ["far", 0.0, "a miss is a miss"]]:
			p.hp = 900.0; p._regen_wait = 99.0; await meet("blow " + q[0]); await meet("felt " + q[0]); 
			# A boss takes a share of full health, and less of it early in the game.
			var due: float = p.max_hp * 0.35 * Game.bosses.active[-1].bite() if q[0] == "boss" else q[1]
			check(absf(900.0 - p.hp - due) < 0.5, "%s: %.0f of %.0f" % [q[2], 900.0 - p.hp, due])
		p.max_hp = 100.0; p.hp = 100.0
	await meet("healed")

## Everything that touches you all the time is metered, on the client exactly as on the host. The same scene plays for each in turn.
func _metered() -> void:
	const HP := 50000.0
	var scenes := ["crowd", "bloaters", "pools", "charge", "bolts"]
	for q: String in scenes:
		if q == "bolts" and not (Terrain.canyon() and Game.dread and Game.dread.towers.size() > 0): continue
		var loss := {}
		for who: String in ["client", "host"]:
			var n := "%s %s" % [q, who]; var mine := (who == "host") == host
			p.teleport(ground(12, 24) if mine else ground(-34, 20)); p.max_hp = HP; p.hp = HP; await wait(0.8); await meet("set " + n); p.hp = HP
			if host: await _hurt_scene(q, p if mine else mate()); await wait(0.5)
			await meet("end " + n)
			if mine: loss[who] = HP - p.hp; _tell.rpc(n, HP - p.hp)
			else: loss[who] = float(await hear(n))
			await meet("next " + n)
		if host:
			note("%s: the client lost %.0f, the host %.0f" % [q, loss.client, loss.host])
			if q == "bolts": check(is_equal_approx(loss.client, 5.0 * DreadGate.HURT) and is_equal_approx(loss.host, loss.client), "five tower bolts in half a second hurt both in full (%.0f and %.0f)" % [loss.client, loss.host])
			else: check(loss.client > 0.0 and loss.client <= loss.host * 1.25 + 8.0, "%s hurts a client no more than the host (%.0f and %.0f)" % [q, loss.client, loss.host])
	p.max_hp = 100.0; p.hp = 100.0; await meet("metered")

func _hurt_scene(q: String, who: Node3D) -> void:
	var at := who.global_position
	match q:
		"crowd":
			for k in 80: var a := TAU * k / 20.0; var r := 1.2 + (k / 20) * 1.1; h.hp[h.spawn(1, at.x + cos(a) * r, at.z + sin(a) * r)] = 1e6
			await wait(5.0)
		"bloaters":
			for n in 3:
				var l := []; for k in 5: l.append(still(2, at.x + cos(k * 1.2) * 1.6, at.z + sin(k * 1.2) * 1.6))
				await wait(0.1); for i: int in l: h.damage(i, 1e9, 0, HordeManager.Src.CHEAT)
				await wait(0.3)
		"pools": # Four of the Broodmother's puddles on one spot.
			for n in 6:
				for k in 4: h.hurt_attractors(at + Vector3.UP * 0.5, 4.2, 6.0)
				await wait(0.5)
		"charge":
			Game.bosses.spawn_miniboss("hulk", Vector3(at.x, 0, at.z - 14.0)); var x: BigEnemy = Game.bosses.active[-1]; await soon(func() -> bool: return x.act != &"enter", 12.0)
			x.global_position = Vector3(at.x, at.y, at.z - 14.0); x.look_at(Vector3(at.x, at.y, at.z)); if x.forward().dot(at - x.global_position) < 0.0: x.rotate_y(PI)
			x.do_act(&"charge", at); await wait(2.2); h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT)
		"bolts":
			for k in 5: Net.broadcast(&"dread", &"ev_bolt", [k % Game.dread.towers.size(), at + Vector3.UP * 0.8, 0])
			await soon(func() -> bool: return Game.dread._bolts.is_empty(), 10.0)
	h.clear()

# ---------------------------------------------------------------- big guns

func _guns() -> void:
	const GUNS := [["grenadelauncher", "fire"], ["rocketpod", "fire"], ["rocketpod", "alt_fire"], ["arccannon", "fire"]]
	if host:
		await meet("armed"); check(["grenadelauncher", "rocketpod", "arccannon"].all(func(id: String) -> bool: return id in g.loadout(friend()).weapons), "the host has the friend's three guns")
	else:
		p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.8)
		for id in ["grenadelauncher", "rocketpod", "arccannon"]: p.weapons.buy(id)
		for k in 3: p.buy_gear("gloves"); await wait(0.3)
		check(await soon(func() -> bool: return p.weapons.owned.size() == 4 and int(p.gear.gloves) == 3), "client buys three guns and Cyber Hands (%s)" % str(p.weapons.owned)); p.teleport(ground(-24, 26)); await wait(0.5); await meet("armed")
	for q: Array in GUNS:
		var n := "%s %s" % q
		if host:
			h.clear()
			for k in 15: still(3, -24.0 + (k % 5 - 2) * 1.6, 11.0 + (k / 5) * 1.6, 1e8)
			await wait(0.5); var u := g._uid; var a: int = g._bolts.get(friend(), 0); var d0 := float(GameState.stats.get(friend(), {}).get("damage", 0.0)); await meet(n); var c: Array = await hear(n); await wait(1.2)
			var got: int = (g._bolts.get(friend(), 0) - a) if q[0] == "arccannon" else g._uid - u; var hurt := float(GameState.stats.get(friend(), {}).get("damage", 0.0)) - d0
			check(got == c[0] and got > 0, "%s: %d sent, %d fired on the host" % [n, c[0], got]); check(hurt > 0.0, "and they hurt (%.0f)" % hurt); await meet(n + " done")
		else:
			var w := p.weapons; w.equip(DB.weapon(q[0]).slot, q[0]); await wait(0.8); w.refill(); await meet(n); await wait(0.2); var d := w.current_data(); var u := g._uid; var n0 := w._nth; var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 2500:
				face(ground(-24, 14.2) + Vector3.UP * 0.8); h.relaxed = false; w.ammo[q[0]] = maxi(int(w.ammo.get(q[0], 0)), int(d.mag)); p.bot_hold(q[1], true) if d.mode == "arc" or q[1] == "alt_fire" else p.bot_hold(q[1], (Time.get_ticks_msec() / 40) % 2 == 0)
				await get_tree().physics_frame
			p.bot_hold(q[1], false); await wait(0.7); var shots := w._nth - n0; var sent := shots if d.mode == "arc" else g._uid - u
			note("%s: %d shots in 2.5 s, %.1f a second, table says %.1f, %d projectiles" % [n, shots, shots / 2.5, d.rate, sent]); _tell.rpc(n, [shots]); check(shots / 2.5 >= d.rate * 0.9 or q[1] == "alt_fire", "%s keeps its pace on the client" % n); await meet(n + " done")
	if host: h.clear()
	await meet("holstered")

# ---------------------------------------------------------------- fire for late joiners

## How many of 32 quick packets the connection lets through, from the moment that somebody joins.
func _throttle() -> void:
	var e := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(friend()); var out := []
	for k in 16:
		if e == null or not e.is_active(): break
		out.append(int(e.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))); await wait(0.25)
	note("quick packets let through after joining, every 0.25 s: %s of 32" % str(out))
func _fire() -> void:
	var at := [ground(-6, 24), ground(6, 26)]
	if host:
		await meet("leave"); check(await soon(func() -> bool: return Game.players.size() == 1, 25.0), "the friend has left"); check(GameState.active(), "the host plays on")
		for q: Vector3 in at: Net.broadcast(&"gadgets", &"ev_zone", [1, "flamethrower", q, 3.4, 90.0, "fire", 10.0])
		h.clear(); var i := still(3, 0, 30, 1e8); h.burn(i, 1.0, 90.0); await wait(0.5); check(g.zones.size() == 2, "two fires burn")
		check(await soon(func() -> bool: return mate() != null, 60.0), "the friend is back"); _throttle(); await meet("back"); _tell.rpc("fires", [g.zones.map(func(z: Dictionary) -> Array: return [z.p, z.r, z.t, z.kind]), i]); await meet("looked")
		check(Records.players() == 2, "still two people in the records (%d)" % Records.players()); g.zones.clear(); h.clear()
	else:
		await meet("leave"); Net.leave(); await wait(4.0); check(not Net.online, "client leaves"); await _join(); await _arrive(); await meet("back"); var f: Array = await hear("fires"); var ok: bool = g.zones.size() == f[0].size()
		if ok: for k in g.zones.size(): ok = ok and (g.zones[k].p as Vector3).distance_to(f[0][k][0]) < 0.1 and g.zones[k].r == f[0][k][1] and absf(g.zones[k].t - f[0][k][2]) < 1.0 and g.zones[k].kind == f[0][k][3]
		check(ok, "a late joiner has the same fires, as long left (%d of %d)" % [g.zones.size(), f[0].size()]); var lit := 0; var all := 0; var t0 := Time.get_ticks_msec(); var dark := []
		while Time.get_ticks_msec() - t0 < 4000: 
			var on := h.live[f[1]] == 1 and h.bits[f[1]] & HordeManager.S_BURN != 0; all += 1; lit += int(on)
			if not on: dark.append("%.2f:%d/%d" % [(Time.get_ticks_msec() - t0) * 0.001, h.live[f[1]], h.bits[f[1]]])
			await get_tree().physics_frame
		check(lit > all * 0.9, "and sees who is burning, %d%% of the time. Not at (s:live/bits) %s" % [100 * lit / all, dark.slice(0, 4) + dark.slice(-2)]); await meet("looked")

# ---------------------------------------------------------------- a win for two

func _win() -> void:
	await meet("bye")
	if not host: await wait(0.5); Net.leave(); await wait(1.0); check(not Net.online, "client leaves for good"); return
	check(await soon(func() -> bool: return Game.players.size() == 1, 25.0), "the host is alone again"); p.max_hp = 1e6; p.hp = 1e6
	GameState.add_kills(GameState.goal - GameState.kills, 1); check(await soon(func() -> bool: return Game.bosses.colossus != null and GameState.phase == GameState.Phase.BOSS, 25.0), "the Colossus comes"); check(Game.terrain.lava != null and Game.terrain.lava.done, "over flat ground that burns, on this machine too"); await wait(6.0); var c := Game.bosses.colossus
	for k in 60:
		if c.dead: break
		for q in c.parts: if q.weak and q.hp > 0.0: h.damage(c.horde_id, 1e6, 0, HordeManager.Src.PLAYER, 1, 0.0, q.name)
		h.damage(c.horde_id, 2e5, 0, HordeManager.Src.PLAYER, 1); await wait(0.4)
	check(c.dead, "and falls"); check(await soon(func() -> bool: return Game.hud.screen_name == "summary", 30.0), "the summary opens"); await wait(0.5)
	check(not Records.best(2, 10_000).is_empty(), "filed under two players: %s" % str(Records._data().runs.keys())); check(Records.best(1, 10_000).is_empty() and Records.best(3, 10_000).is_empty(), "and nowhere else")
	var seen := []; for n in get_tree().root.find_children("*", "Node", true, false): if n.has_method(&"_players") and n.has_method(&"_totals"): seen.append(n.call(&"_players"))
	check(seen == [2], "the time board says two as well, though the friend came back once: %s" % str(seen))
