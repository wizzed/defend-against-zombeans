extends GunKit
## Two real games: the friend joins late, sees the right levels, upgrades at the counter, and the host accepts every hit
## an upgraded gun can make. In two halves, each inside the time limit:
##   XARGS=--half=0 tools/pair_test.sh test_guns_net 27755     XARGS=--half=1 tools/pair_test.sh test_guns_net 27855
var host := false
var mate_id := 0
var _stage := {}
var _sent := {}          ## host: what the client says it dealt, by gun
class Spy extends WeaponController:
	var sent := 0.0; var pops := 0; var hits := 0
	func _flush(ignore: float, effect: Dictionary) -> Array[Dictionary]:
		if _bw != null:
			for id: int in _batch: if Game.horde.alive(id): sent += _batch[id].a; hits += 1
		return super(ignore, effect)
	func _burst_at(d: WeaponData, tag: String, pts: PackedVector3Array) -> void:
		if not pts.is_empty(): pops += 1
		super(d, tag, pts)

## Every other gun of a list, or all of them without --half.
func _share(list: Array) -> Array: var n := int(Game.arg("half", "-1")); return list if n < 0 else range(n, list.size(), 2).map(func(k: int) -> String: return list[k])
func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func soon(what: Callable, t := 8.0) -> bool:
	while t > 0.0 and not what.call(): await wait(0.05); t -= 0.05
	return what.call()
func meet(n: String) -> void:
	_mark.rpc(n)
	if not await soon(func() -> bool: return _stage.has(n), 40.0): check(false, "both reach '%s'" % n)
@rpc("any_peer", "call_remote", "reliable")
func _mark(n: String) -> void: _stage[n] = true
@rpc("any_peer", "call_remote", "reliable")
func _tell(id: String, v: Array) -> void: _sent[id] = v
## Health never travels, so the friend has to be told when these are made of sterner stuff than their kind.
@rpc("any_peer", "call_remote", "reliable")
func _health(v: float) -> void: for l in h.lists: for i in l: h.hp[i] = v

func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3)
	if host:
		check(Net.host_game() == OK, "hosting"); Net.start_session(4242, 1_000_000)
		check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active(), 40.0), "the host starts alone"); await wait(0.5); grab(); arm(); Game.hud.guide.off = true
		p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.3); rich(); w.buy("pump"); await wait(0.1)
		for k in 2: w.upgrade("pump"); w.upgrade("pistol")
		w.upgrade("pistol"); check(w.level("pump") == 3 and w.level("pistol") == 4, "host has a Mk III and a Mk IV before anyone else is there")
		check(await soon(func() -> bool: return Net.roster.size() == 2 and Game.players.size() == 2, 60.0), "a friend joins late")
	else:
		await wait(4.0)
		for k in 60:
			Net.join_game("127.0.0.1"); await wait(0.5)
			if Net.online and not Net.roster.is_empty(): break
		check(await soon(func() -> bool: return Game.world != null and Game.player != null and GameState.active() and Net.synced and Game.players.size() == 2, 60.0), "in the village"); grab(); arm(); Game.hud.guide.off = true
	await meet("in"); await _late(); await _counter(); await _hits(); await _perks_over_wire(); await _again()

func _late() -> void:
	if not host: check(g.mk_of(1, "pump") == 3 and g.mk_of(1, "pistol") == 4 and w.level("pistol") == 1, "a late joiner sees the host's Mk III and IV, and has Mk I (%s)" % str(g.marks))
	await meet("late")

func _counter() -> void:
	if host:
		Economy.bank = {"usd": 900_000_000}; Economy.earn("usd", 1)
		await meet("counter"); await meet("bought"); mate_id = Game.players.keys().filter(func(q: int) -> bool: return q != 1)[0]
		var off := []; for id: String in DB.weapons: if g.mk_of(mate_id, id) != 5: off.append(id)
		check(off.is_empty() and g.loadout(mate_id).weapons.size() == 23, "the host has the friend's 23 guns at Mk V %s" % str(off))
	else:
		var old := p.weapons; var spy := Spy.new(); spy.name = "Spy"; spy.player = p; p.add_child(spy); p.weapons = spy; w = spy; old.set_process(false)
		await meet("counter"); await wait(0.5); w.upgrade("pump"); await wait(0.4); check(w.level("pump") == 1, "no upgrade for a gun the friend does not own")
		p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await wait(0.6); var usd: int = Economy.bank.usd; var bill := 0
		for id: String in DB.weapons:
			if id != "pistol": w.buy(id); bill += int(DB.weapon(id).cost.usd)
			for mk in range(2, 6): w.upgrade(id); bill += int(DB.weapon(id).upgrade_cost(mk).usd)
		check(await soon(func() -> bool: return DB.weapons.keys().all(func(id: String) -> bool: return w.level(id) == 5 and id in w.owned)), "all 23 bought and taken to Mk V over the wire")
		for k in 3: p.buy_gear("gloves")
		await wait(1.0); var gear := 0; for l in 3: gear += int(DB.gear_item("gloves", l + 1).cost.usd)
		check(usd - Economy.bank.usd == bill + gear, "charged once each: %d of %d" % [usd - Economy.bank.usd, bill + gear]); await meet("bought")

func _marks(mk: Dictionary) -> void: for id: String in mk: Net.broadcast(&"gadgets", &"ev_upgraded", [mate_id, id, mk[id]])
func _dealt() -> float: return float(GameState.stats.get(mate_id, {}).get("damage", 0.0))
func _pack(n: int, hp: float, t := 0) -> void:
	h.clear(); ids.clear()
	for k in n: put(-3.0 + k % 7, 5.0 + (k / 7) * 2.0, hp, t)

## Bullets, bounces, wakes and sprays are the client's word. Nobody dies here, so every point it sends must arrive.
const PLAIN := {"pistol": 3, "revolvers": 5, "magnum": 4, "autopistol": 5, "pump": 4, "doublebarrel": 5, "autoflak": 3, "scrapsmg": 5, "vector": 5, "plasmasmgs": 4, "carbine": 4, "marksman": 5, "sniper": 3, "pulsedmr": 1, "minigun": 4, "laserchain": 5, "railgun": 4, "flamethrower": 2, "cryo": 5, "acidhose": 2}
func _hits() -> void:
	lane = Vector3(-28, 0, 26)
	if host: _marks(PLAIN); p.teleport(ground(0, 20))
	else: stand(lane)
	await meet("range")
	for id: String in _share(PLAIN.keys()):
		if host:
			_pack(35, 1e8); await wait(0.4); var d0 := _dealt(); var low := 1.0; await meet("go " + id)
			while not _stage.has("done " + id):
				await get_tree().physics_frame
				if h._hit_budget.has(mate_id): low = minf(low, h._hit_budget[mate_id].dmg / maxf(h._hit_limits(mate_id).get("dps", 1.0) * 1.5, 1.0))
			_mark.rpc("done " + id); await wait(0.3)
			var got := _dealt() - d0; var said: float = _sent[id][0]
			# Lightning and EMP come on top, never less.
			check(said > 0.0 and got >= said * 0.995, "%s Mk %d: the host took %.0f of %.0f damage in %d hits, budget never under %d%%" % [id, PLAIN[id], got, said, _sent[id][1], int(low * 100)])
		else:
			w.equip(DB.weapon(id).slot, id); await wait(0.5); w.refill_all(); await meet("go " + id); w.sent = 0.0; w.hits = 0; var d := w.current_data(); var e := 0.0
			while e < 1.6:
				var i := h.find_target(p.global_position, 40.0); h.relaxed = false
				if h.alive(i): face(h.pos_of(i) + Vector3.UP * (0.45 if id == "revolvers" else 0.1))
				if d.fx.has("frenzy"): w._frenzy = 1.0
				if d.fx.has("ramp"): w._ramp = 1.0
				w.ammo[id] = maxi(int(w.ammo[id]), 2)
				p.bot_fire(d.mode in ["auto", "spray", "burst"] or int(e * 60) % 4 < 2); await get_tree().physics_frame; e += get_physics_process_delta_time()
			p.bot_fire(false); await wait(0.4); _tell.rpc(id, [w.sent, w.hits]); await meet("done " + id)

## The perks that need a kill, or the host, with zombies that take several hits to die.
func _perks_over_wire() -> void:
	var need := {"autopistol": "pops", "vector": "pops", "scrapsmg": "ammo", "doublebarrel": "ammo", "flamethrower": "pops", "cryo": "pops", "acidhose": "pops", "grenadelauncher": "", "rocketpod": "", "arccannon": "", "railgun": "", "sniper": "", "minigun": "", "laserchain": ""}
	for id: String in _share(need.keys()):
		if host:
			var got := []
			for mk in [1, 5]:
				var full := DB.tiers[3].hp * (120.0 if id in ["rocketpod", "arccannon", "railgun", "sniper", "laserchain"] else 4.0)
				_marks({id: mk}); _pack(35, full, 3); for i in ids: h.spd[i] = 0.0
				await wait(0.4); _health.rpc(full); await wait(0.1); var d0 := _dealt(); var k0 := GameState.kills; await meet("%s %d" % [id, mk]); await meet("%s %d off" % [id, mk]); await wait(1.0); got.append([_dealt() - d0, GameState.kills - k0])
			check(got[1][0] > got[0][0] * 1.5 and got[1][1] >= got[0][1], "%s over the wire: %.0f damage and %d kills at Mk V, %.0f and %d at Mk I" % [id, got[1][0], got[1][1], got[0][0], got[0][1]])
		else:
			for mk in [1, 5]:
				w.equip(DB.weapon(id).slot, id); await soon(func() -> bool: return w.level(id) == mk); await wait(0.4); w.refill_all(); await meet("%s %d" % [id, mk]); w.pops = 0; var d := w.current_data(); var e := 0.0; var back := 0; var was := int(w.ammo.get(id, 0)); var shot := w._nth; var k0 := _mine()
				while e < (7.0 if id == "grenadelauncher" else 2.5) or (mk == 5 and _mine() <= k0 and e < 12.0):  # Heavies wear 70% from the front: until the first one falls.
					var i := h.find_target(p.global_position, 40.0); h.relaxed = false
					if h.alive(i): face(h.pos_of(i))
					p.bot_fire(d.mode in ["auto", "spray", "arc", "burst"] or int(e * 60) % 4 < 2); await get_tree().physics_frame; e += get_physics_process_delta_time()
					# Rounds that came back: shots fired less rounds gone. A kill in the frame of the shot never shows as a rise.
					var now := int(w.ammo.get(id, 0)); if w.reloading <= 0.0: back += maxi(0, now - was + w._nth - shot)
					was = now; shot = w._nth
				p.bot_fire(false); await wait(0.6); var kills := _mine() - k0
				if mk == 5 and need[id] == "pops": check(w.pops > 0 and w.pops <= kills + 2.0, "%s: %d perk bursts for %d kills on the client" % [id, w.pops, int(kills)])
				if mk == 5 and need[id] == "ammo": check(back > 0, "%s: %d rounds back for %d kills on the client" % [id, back, int(kills)])
				await meet("%s %d off" % [id, mk])
func _mine() -> float: return float(GameState.stats.get(Net.my_id(), {}).get("kills", 0))

func _again() -> void:
	await meet("last")
	if host: check(g.mk_of(mate_id, "vector") == 5, "levels last the run")
	if host: RunFlow.retry(false)
	await wait(1.5); check(await soon(func() -> bool: return Game.world != null and GameState.active() and GameState.run_time < 12.0 and Game.players.size() == 2, 25.0), "both are in the next run"); await wait(1.0); grab(); w = p.weapons; g = Game.gadgets
	check(g.marks.is_empty() and DB.weapons.keys().all(func(id: String) -> bool: return w.level(id) == 1) and w.owned.size() == 1, "everything is back to Mk I (%s)" % str(g.marks)); await meet("end"); await wait(0.5)
