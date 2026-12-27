extends PlayKit
## Mini-bosses and what hits you: damage once, attacks that can be stopped, towers that play fair. The gate itself: test_dread.

func play() -> void:
	await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED
	if want("once"): await _once()
	if want("fair") and Terrain.canyon(): await _fair()
	if want("stagger"): await _stagger()
	if want("brood"): await _brood()
	if want("cost"): await _cost()
	if want("hunt"): await _hunt()
	if want("sleep"): await _sleep()
	if want("crowd"): await _crowd()
	if want("blows"): await _blows()
	if want("paths"): await _paths()
	if want("pack"): await _pack()
	if want("special"): await _special()
	if want("armor"): await _armor()
	if want("perch"): await _perch()
	if want("stampede"): await _stampede()
	if want("pace"): await _run_and_walk()
	if want("speed"): await _speed()

func boss(kind: String, at: Vector3) -> BigEnemy:
	Game.bosses.spawn_miniboss(kind, at); await steps(2); var x := Game.bosses.active[-1]; x.global_position = Vector3(at.x, x.global_position.y, at.z); return x

## A blast near a player and a squad takes its amount once from each.
func _once() -> void:
	await sweep(); wake(); p.set_gear("vest", 0); p.max_hp = 1000; p.hp = 1000; p.teleport(ground(0, -20)); var q := b.place_free("barracks", Vector3(8, 0, 6), 0, 1); await secs(9.0)
	var m: Soldier = Game.units._men[0]; m.set_physics_process(false); m.pos = p.global_position + Vector3(1.5, 0, 0); m.max_hp = 1e5; m.hp = 1e5; await steps(6); m.pos = p.global_position + Vector3(1.5, 0, 0); p.hp = 1000.0; var a := p.hp; var c := m.hp
	h.hurt_attractors(p.global_position + Vector3.UP * 0.8, 3.0, 40.0); check(is_equal_approx(a - p.hp, 40.0), "a 40 point blast costs a player %.1f" % (a - p.hp)); check(is_equal_approx(c - m.hp, 40.0), "and a soldier %.1f" % (c - m.hp))
	p.hp = 1000.0; h.hurt_attractors(p.global_position + Vector3(9, 0.8, 0), 3.0, 40.0); check(p.hp == 1000.0, "and nobody 9 m away"); await sweep()

## The towers' shots can be read: leave the disc and it misses, past the line it does not.
func _fair() -> void:
	await sweep(); wake(); var g: DreadGate = Game.dread; p.max_hp = 1e6; p.set_gear("boots", 0)
	p.teleport(ground(9, -131)); await secs(3.0); p.hp = 1e6; var known: Array = g._bolts.duplicate(); var n := 0; var hit := 0; var side := 0
	for k in 60 * 16:
		await get_tree().physics_frame
		for o in known: if not g._bolts.has(o): hit += int((o.b as Vector3).distance_to(p.global_position) < DreadGate.BLAST)
		for o in g._bolts: if not known.has(o): n += 1
		known = g._bolts.duplicate()
		# Reading the disc: whichever lands first and has me inside, away from its middle. Otherwise drift back.
		var run := Vector2.ZERO; var soon := 9.0
		for o in known:
			var off := Vector2(p.global_position.x - o.b.x, p.global_position.z - o.b.z); var left: float = o.d - o.t
			if off.length() < DreadGate.BLAST + 1.2 and left < soon: soon = left; run = off.normalized() if off.length() > 0.2 else Vector2(1, 0)
		if run == Vector2.ZERO and absf(p.global_position.x - 9.0) > 8.0: run = Vector2(-signf(p.global_position.x - 9.0), 0)
		if run == Vector2.ZERO: idle(); continue
		# Against a rock: along it, like anybody would.
		if p.is_on_wall(): side = 40
		side -= 1; if side > 0: run = Vector2(-run.y, run.x) if absf(run.y) > 0.5 else Vector2(run.x * -0.2, 1.0).normalized()
		if p.global_position.z < -140.0: run.y = absf(run.y)
		p.bot_look(atan2(-run.x, -run.y), 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1))
	idle(); check(n > 6 and hit < n * 0.35, "at (9, -131) stepping out of the disc saves you: %d bolts, %d hit" % [n, hit])
	p.teleport(ground(0, 26)); await secs(5.0); p.hp = 1e6; p.teleport(ground(9, -156)); var early := 0; var late := 0; known = g._bolts.duplicate()
	for k in 60 * 18:
		await get_tree().physics_frame; p.hp = 1e6; p.bot_look(-PI / 2.0 if (k / 40) % 2 == 0 else PI / 2.0, 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1)); p.global_position.z = minf(p.global_position.z, -154.0)
		for o in g._bolts: if not known.has(o): early += int(k < 240); late += int(k >= 840)
		known = g._bolts.duplicate()
	idle(); check(early > 2 and late > early * 1.25, "past the line they lose patience: %d bolts in the first 4 s, %d in the last" % [early, late]); await secs(1.5)
	p.teleport(ground(0, 26)); await secs(2.0); var w := b.place_free("steel_wall", Vector3(38, 0, -117)); w.hp = w.max_hp(); await secs(8.0); check(w.hp == w.max_hp(), "a wall on the finished front line is never shot at (%.0f of %.0f)" % [w.hp, w.max_hp()]); await sweep()

## Real shots into the lit spot during the wind-up.
func _stagger() -> void:
	for q: Array in [["hulk", &"windup", "Eyes"], ["broodmother", &"spit", "Throat"], ["dreadnought", &"horn", "Horn"]]:
		for hit: bool in [true, false]:
			await sweep(); wake(); p.max_hp = 1e6; p.hp = 1e6; p.set_gear("gloves", 3); var x := await boss(q[0], ground(0, -46)); await until(func() -> bool: return x.act != &"enter", 6.0); x.max_hp = 4000.0; x.hp = 4000.0
			x.global_position = ground(0, -46); x.rotation.y = PI; p.teleport(ground(0, -31)); p.weapons.give("carbine"); p.weapons.equip(DB.weapon("carbine").slot, "carbine"); await secs(0.8); x.do_act(q[1], hall().position if q[1] == &"slam" else p.global_position); await steps(2)
			var got := false; var spots := 0; var n := 0
			for k in 150:
				var lit: Array = x.parts.filter(func(o: Dictionary) -> bool: return o.weak and o.on and (q[2] == "" or o.name == q[2])); spots = maxi(spots, lit.size())
				if not lit.is_empty(): face((lit[0].node as Node3D).global_position)
				p.bot_fire(hit and not lit.is_empty()); await get_tree().physics_frame; n += 1
				if x.act == &"dazed": got = true; break
				if x.act != q[1]: break
			p.bot_fire(false)
			if hit: check(got, "%s: shots into the %s stop its %s after %.2f s" % [q[0], q[2] if q[2] != "" else "lit part", q[1], n / 60.0])
			else: check(not got and spots > 0, "%s: left alone, the %s goes through" % [q[0], q[1]])
	await sweep()

## Never more spawn than she is allowed, however long she lives and however often slots are reused.
func _brood() -> void:
	await sweep(); wake(); p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 26)); var x := await boss("broodmother", ground(0, -70)); x.max_hp = 1e8; x.hp = 1e8; hall().hp = 1e9; var top := 0; var born := 0; var last := {}
	for k in 90:
		await secs(1.0); x.hp = 1e8; hall().hp = 1e9; p.hp = 1e7; var mine: Dictionary = x.get("_brood"); top = maxi(top, mine.size()); for i in mine: if not last.has(i): born += 1
		last = mine.duplicate()
		# Kill some, and fill their slots with ordinary people.
		if k % 6 == 0:
			var some := mine.keys().slice(0, 40); for i: int in some: h.damage(i, 1e6, 0, HordeManager.Src.CHEAT)
			for j in 30: h.spawn(0, -40 + j * 2, -100.0)
	check(top <= AcidBroodmother.BROOD_MAX and born > AcidBroodmother.BROOD_MAX, "at most %d of hers alive at once (%d born, limit %d)" % [top, born, AcidBroodmother.BROOD_MAX]); await sweep()

## They go for the player first, tear down what is in between, and a player near the portal calls more of them.
func _hunt() -> void:
	await sweep(); wake(); p.max_hp = 1e6; p.hp = 1e6; hall().hp = 1e9; var out := Vector3(0, 0, -78) if Terrain.canyon() else Vector3(0, 0, -72)
	# Out in the open, 45 m to the side of their road home.
	p.teleport(ground(out.x + 30, out.z)); await secs(0.5); var i := h.spawn(0, -14.0, out.z - 6.0); h.stun_t[i] = 0.0; h.rise[i] = 0.0; h.spd[i] = 4.0; h.hp[i] = 1e9; var d0 := h.pos_of(i).distance_to(p.global_position)
	await secs(4.0); var d1 := h.pos_of(i).distance_to(p.global_position); check(d1 < d0 - 9.0, "from %.0f m away it turns on the player: %.0f m after four seconds" % [d0, d1])
	p.teleport(ground(0, 8)); await secs(3.0); var z := h.pos_of(i); check(HordeManager.sense(p.global_position) == HordeManager.SENSE and z.distance_to(p.global_position) > HordeManager.SENSE, "home and out of its reach, %.0f m" % z.distance_to(p.global_position))
	# A tower in between.
	h.clear(); var t := b.place_free("watchtower", ground(out.x, out.z), 0, 1); await steps(4); t.hp = 1e5; var hp := t.hp; p.teleport(ground(t.position.x, t.position.z + 4.0)); p.hp = 1e6
	for k in 5: var j := h.spawn(0, t.position.x - 1.0 + k * 0.5, t.position.z - 14.0); h.stun_t[j] = 0.0; h.rise[j] = 0.0; h.spd[j] = 4.0; h.hp[j] = 1e9
	Game.turrets.process_mode = Node.PROCESS_MODE_DISABLED; await secs(6.0); check(t.hp < hp - 20.0, "hiding behind a tower: they hit the tower first (%.0f damage)" % (hp - t.hp)); Game.turrets.process_mode = Node.PROCESS_MODE_INHERIT
	h.clear(); b.ev_removed(t.uid, false)
	# The longer outside, the louder, and the closer to the portal, the faster.
	var s := Game.siren; s.ev_level(2); cmd(&"siren", &"cmd_set_volume", [100]); await secs(0.3); var got: Array[float] = []
	for q: Vector3 in ([ground(0, 0), ground(0, -90), ground(0, -147)] if Terrain.canyon() else [ground(0, 0), ground(0, -73), ground(0, -125)]): p.teleport(q); p.hp = 1e6; s.danger = 0.0; await secs(4.0); p.hp = 1e6; got.append(s.danger)
	check(got[0] == 0.0 and got[1] > 0.02 and got[2] > got[1] * 1.3, "the danger after 4 s at home, halfway and at the portal: %s" % str(got))
	s.danger = 0.97; await secs(1.0); p.hp = 1e6; check(absf(s.effective() - 150.0) < 0.1, "in the end a Siren at 100%% calls like %.0f%%" % s.effective())
	p.teleport(ground(0, 0)); await secs(SirenController.CALM * 0.5); check(s.danger > 0.3 and s.danger < 0.7, "it calms down bit by bit when they come home"); await secs(SirenController.CALM * 0.6); check(is_equal_approx(s.effective(), 100.0), "and is calm again"); cmd(&"siren", &"cmd_set_volume", [0]); Game.director.known = 0.0; Game.director.heard = 0.0; await sweep()

func _coins() -> float:
	var n: float = Game.loot._bank[0]
	for i in LootManager.MAX: if Game.loot.state[i] != LootManager.FREE and Game.loot.res[i] == 0: n += Game.loot.amount[i]
	return n

## Siren off: they sleep until somebody leaves the base. Shooting them from inside hardly pays. And the emergency stop.
func _sleep() -> void:
	await sweep(); wake(); p.max_hp = 1e6; p.hp = 1e6; hall().hp = 1e9; b.town_hall.last_hurt = -99.0; var z0 := -76.0 if Terrain.canyon() else -64.0
	p.teleport(ground(0, 6)); await steps(4); for k in 30: var i := h.spawn(0, -15.0 + k, z0); h.rise[i] = 0.0; h.stun_t[i] = 0.0; h.spd[i] = 0.0
	cmd(&"siren", &"cmd_set_volume", [100]); await steps(3); s._hall_hurt = 99.0; cmd(&"siren", &"cmd_set_volume", [0]); await secs(19.0); check(h.relaxed and h.stirred == 0 and h.alive_count == 30, "Siren off, you at home: all %d sleep" % h.alive_count); for l in h.lists: for q: int in l: h.spd[q] = 2.0
	# From inside, then a kill from outside.
	Game.loot.process_mode = Node.PROCESS_MODE_DISABLED
	var lying := func() -> float: return _coins()
	var one := func() -> float:
		var a: float = lying.call(); var i: int = Array(h.lists[0]).filter(func(q: int) -> bool: return h.live[q] == 1)[0]
		h.last_hit[i] = 1; h._kill(i, HordeManager.Src.PLAYER); return lying.call() - a
	var full: float = DB.tiers[0].usd * s.usd_mult(); var k0 := GameState.kills; var paid: float = one.call()
	var sum := 0; for n in h.kills_kind: sum += n
	check(sum == GameState.kills and h.kills_kind[1] > 0, "every kill is filed by kind and by hand or not (%d of %d)" % [sum, GameState.kills])
	check(absf(paid - full * 0.2) < 0.6 and GameState.kills == k0 + 1, "a sleeper shot from inside pays $%.1f of $%.1f and still counts" % [paid, full])
	check(Game.hud.messages.get_children().size() >= 0 and s._told.has(1), "and the shooter is told")
	Game.loot.process_mode = Node.PROCESS_MODE_INHERIT
	# The one line: half a metre inside nobody stirs, half a metre outside they do.
	var turrets: Node.ProcessMode = Game.turrets.process_mode; Game.turrets.process_mode = Node.PROCESS_MODE_DISABLED; h.clear(); var rim: float = b.front() if Terrain.canyon() else -float(b.bubbles()[0].radius)
	for k in 30: var i := h.spawn(0, -15.0 + k, rim - 27.0); h.rise[i] = 0.0; h.stun_t[i] = 0.0; h.spd[i] = 0.0; h.hp[i] = 1e9
	var twin := h.spawn(0, 0.0, rim - 45.0); var loner := h.spawn(0, 30.0, rim - 62.0); for i: int in [twin, loner]: h.rise[i] = 0.0; h.spd[i] = 0.0; h.hp[i] = 1e9
	p.teleport(ground(0, rim + 0.5)); await secs(2.0); check(h.stirred == 0, "half a metre inside: nobody wakes")
	h.damage(h.lists[0][3], 5.0, 0, HordeManager.Src.PLAYER, 1); await secs(1.0); check(h.stirred == 0, "a shot does not wake the one it hits, nor its neighbours")
	# A second outside puts the Siren at a tenth (owner's rule), and that wakes them all.
	var up := func() -> int: return Array(h.lists[0]).filter(func(q: int) -> bool: return h.live[q] == 1 and h.awake(q)).size()
	p.teleport(ground(0, rim - 0.5)); await secs(0.5); var first: int = up.call(); await secs(7.0); check(first == 0 and s.volume >= 10 and up.call() >= 30, "half a metre outside: the Siren goes to %d%%, %d up after half a second and %d of 32 soon after" % [s.volume, first, up.call()])
	check(Game.turrets != null and h.find_target(ground(0, rim - 30.0), 12.0) != HordeManager.NONE, "guns see those who are up")
	p.teleport(ground(0, 6)); check(await until(func() -> bool: return s.volume == 0 and h.relaxed and up.call() == 0, 40.0), "home again: quiet, and all asleep")
	# At the walls they do not lie down again.
	h.clear(); var guest := h.spawn(0, 0.0, rim - 6.0); h.rise[guest] = 0.0; h.spd[guest] = 0.0; h.hp[guest] = 1e9; h.ev_woke(PackedInt32Array([guest])); await secs(15.0); check(h.stirred == 1, "one that is up at the edge of the base stays up")
	# The Siren starts: near ones first.
	h.clear(); var close := still(0, 11.0, -40.0); var away := still(0, 0.0, -130.0); await steps(4); s._set_relaxed(false); await secs(4.5); check(h.awake(close) and not h.awake(away), "the Siren wakes them from the tower outward"); check(is_equal_approx(h._share(away), 0.2) and h._share(close) == 1.0, "a sleeper pays a fifth, one that is up pays in full")
	await secs(7.0); check(h.awake(away), "all are up after ten seconds"); h.clear(); wake(false); Game.turrets.process_mode = turrets
	# Emergency stop with zombies in the base.
	h.clear(); s.ev_level(2); cmd(&"siren", &"cmd_set_volume", [150]); await steps(4); var i := h.spawn(0, 6.0, -12.0); h.spd[i] = 0.0; h.hp[i] = 1e9; h.rise[i] = 0.0; await secs(0.4)
	Game.turrets.process_mode = Node.PROCESS_MODE_DISABLED; cmd(&"siren", &"cmd_set_volume", [0]); check(s.volume == 150, "with one inside the dial is jammed"); cmd(&"siren", &"cmd_cut"); await steps(3)
	check(s.volume == 0 and s.effective() == 0.0 and not s.relaxed, "the emergency stop works anyway: nobody new comes"); await secs(6.5); check(not s.relaxed and s.cut, "but no peace while one is inside")
	var edge := b.front() if Terrain.canyon() else -28.0; var chaser := _put(0, ground(4, edge - 22.0)); var idler := _put(0, ground(4, edge - 75.0)); h.spd[chaser] = 0.2; h.spd[idler] = 0.2
	h.damage(i, 1e10); s._hall_hurt = 99.0; await secs(6.0); check(s.relaxed and not s.cut, "base clear: the Siren winds down"); check(h.awake(chaser) and not h.awake(idler), "whoever is near the base stays awake, the far ones sleep"); var was := h.pz[chaser]; await secs(3.0); check(h.awake(chaser) and absf(h.pz[chaser] - was) > 0.1, "and keeps coming"); await secs(12.0); check(not h.awake(chaser), "until it gives up"); Game.turrets.process_mode = Node.PROCESS_MODE_INHERIT; await sweep()

func _put(t: int, at: Vector3, v := 0, hp := 1e9) -> int:
	var i := h.spawn(t, at.x, at.z, v); h.rise[i] = 0.0; h.stun_t[i] = 0.0; h.hp[i] = hp; h.scl[i] = 1.0; return i
func _open_field() -> Vector3: return ground(0, -72)
func _guns_off(off := true) -> void: for x: Node in [Game.turrets, Game.units, Game.siren]: x.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
func _body(hp := 1e6) -> void: p.set_gear("vest", 0); p.set_gear("boots", 0); p.max_hp = hp; p.hp = hp; p._regen_wait = 1e6

## A crowd takes more the louder the tower, and holds you.
func _crowd() -> void:
	await sweep(); wake(); _guns_off(); _body(); var at := _open_field()
	for lv: int in [1, 6]:
		s.level = lv; h.clear(); p.teleport(at); for k in 40: _put(k % 2, at + Vector3(cos(k), 0, sin(k)) * (1.2 + k * 0.03))
		await secs(1.0); _body(); p.teleport(at); await secs(2.0); var rate := (1e6 - p.hp) / 2.0; var want: float = PlayerController.CROWD_CAP[lv - 1]; check(absf(rate - want) < want * 0.12, "Siren %d: a crowd takes %.0f a second (%.0f)" % [lv, rate, want])
	s.level = 1; h.clear(); p.teleport(at); await secs(0.5); p.bot_look(0.0, 0.0); p.bot_hold("sprint", true); p.bot_move(Vector2(0, -1)); await secs(0.6); var free := Vector2(p.velocity.x, p.velocity.z).length()
	for n: int in [4, 10]:
		h.clear(); p.teleport(at); for k in n: var i := _put(0, at + Vector3(cos(k * TAU / n), 0, sin(k * TAU / n)) * 1.5); h.spd[i] = 14.0
		await secs(0.35); var v := Vector2(p.velocity.x, p.velocity.z).length(); note("%d around: %.1f m/s of %.1f, packed %.2f" % [n, v, free, p._packed])
		if n == 10: check(v < free * 0.45 and not p.sprinting, "surrounded by ten: no running, %.1f m/s instead of %.1f" % [v, free])
		else: check(v > free * 0.6, "four do not hold you (%.1f m/s)" % v)
	idle(); s.level = 1; _guns_off(false); await sweep()

## The big ones strike, two at a time, and can be stepped away from.
func _blows() -> void:
	await sweep(); wake(); _guns_off(); var at := _open_field()
	for t: int in [2, 3, 4]:
		var o: Dictionary = DB.tiers[t].p("blow"); h.clear(); _body(); p.teleport(at); await steps(3)
		for k in 6: var i := _put(t, at + Vector3(cos(k), 0, sin(k)) * 1.7); h.spd[i] = 0.0
		var most := 0; var hits := 0; var hp := p.hp; var worst := 0.0; var moved := 0.0
		for k in 60 * 6:
			await get_tree().physics_frame; most = maxi(most, h.brawl.acts.values().filter(func(a: Dictionary) -> bool: return a.k == HordeBrawl.WIND).size())
			if p.hp < hp - 1.0: hits += 1; worst = maxf(worst, hp - p.hp)
			moved = maxf(moved, Vector2(p.velocity.x, p.velocity.z).length()); hp = p.hp; p.global_position = Vector3(at.x, p.global_position.y, at.z)
		check(hits >= 2 and hits <= ceili(12.0 / o.every) + 2 and most <= 2, "%s: six around, %d blows in 6 s, %d at once" % [DB.tiers[t].name, hits, most]); check(worst >= o.damage and worst <= o.damage * 2.0 + 1.0 and moved > o.shove * 0.6, "of %.0f, and they shove (%.1f m/s)" % [worst, moved])
		# One of them, and a step back when it winds up.
		h.clear(); _body(); p.teleport(at); await steps(3); var one := _put(t, at + Vector3(0, 0, -1.7)); h.spd[one] = 0.0; await until(func() -> bool: return h.act[one] == HordeBrawl.WIND, 3.0); p.bot_look(0.0, 0.0); p.bot_move(Vector2(0, 1)); await secs(o.wind + 0.1); idle(); check(p.hp == 1e6 and h.act[one] == HordeBrawl.OPEN, "stepping back in time: it hits nothing")
	_guns_off(false); await sweep()

## Around the wall through the gap, unless there is none.
func _paths() -> void:
	await sweep(); wake(); _guns_off(); hall().hp = 1e9; var z := -72.0
	for gap: bool in [true, false]:
		h.clear(); for uid: int in b.buildings.keys(): if uid > 3: b.ev_removed(uid, false)
		var walls: Array[Building] = []
		# A box around the player, 14 m to each side, with the door on the far side.
		for k in 8:
			var o := -14.0 + k * 4.0
			for q: Array in [[Vector3(o, 0, z - 16), 0], [Vector3(o, 0, z + 16), 0], [Vector3(-16, 0, z + o), 2], [Vector3(16, 0, z + o), 2]]:
				if gap and q[0].x == 16.0 and k in [3, 4]: continue
				var w := b.place_free("steel_wall", ground(q[0].x, q[0].z), q[1], 3); walls.append(w); w.hp = 1e6
		h.nav.poll(true); h.nav.poll(true); _body(); p.teleport(ground(0, z)); await secs(1.2)
		# Sped up, the worker needs more game time than it ever would in play.
		await until(func() -> bool: return h.hunt._task < 0 and h.hunt._was_nav == h.nav.version, 30.0)
		var ids: Array[int] = []; for k in 12: var i := _put(0, ground(-6.0 + k, z - 30.0)); h.spd[i] = 5.0; ids.append(i)
		await secs(16.0); var inside := ids.filter(func(i: int) -> bool: return h.pos_of(i).distance_to(p.global_position) < 8.0).size(); var hurt := 0.0; for w in walls: if is_instance_valid(w): hurt += 1e6 - w.hp
		if gap: check(inside >= 10 and hurt < 30.0, "a door on the side: %d of 12 walk in, %.0f damage to the walls" % [inside, hurt])
		else: check(hurt > 200.0, "no door: they tear the wall down (%.0f damage)" % hurt)
	note("hunt field: %.1f ms on a worker, %d solves" % [h.hunt.solve_ms, h.hunt.solves]); var n0 := h.hunt.solves
	for k in 60 * 4: p.teleport(ground(-8.0 + k % 16, z)); await get_tree().physics_frame
	check(h.hunt.solves - n0 <= 9, "%d solves in 4 s of running about" % (h.hunt.solves - n0)); _guns_off(false); await sweep()

## Only the nearest are after one player.
func _pack() -> void:
	await sweep(); wake(); _guns_off(); _body(); s.level = 2; p.teleport(ground(0, -72)); check(HordeManager.exposed(p) and not HordeManager.exposed(null), "outside counts as exposed"); await steps(4)
	for k in 1500: var i := _put(0, ground(randf_range(-40, 40), -72.0 + randf_range(-60, 40))); h.spd[i] = 0.0
	await secs(1.0); var n: int = h.hunting.get(1, 0); check(n > 50 and n < 130, "%d of 1,500 hunt the player (80 wanted)" % n)
	var low := h.stun_t.duplicate(); h.clear(); var a := _put(0, _open_field()); var z := _put(4, _open_field() + Vector3(5, 0, 0)); h.stun_for(a, 1.0); h.stun_for(z, 1.0); check(is_equal_approx(h.stun_t[a], 1.0) and is_equal_approx(h.stun_t[z], 0.15), "a stun of 1 s holds an Apex for %.2f s" % h.stun_t[z])
	await secs(1.3); h.stun_for(a, 1.0); check(h.stun_t[a] <= 0.0, "and none follows on its heels"); await secs(1.5); h.stun_for(a, 1.0); check(h.stun_t[a] > 0.9 and low.size() > 0, "a while later it works again")
	s.level = 1; _guns_off(false); await sweep()

func _special() -> void:
	await sweep(); wake(); _guns_off(); var at := _open_field(); var d := Game.director
	# Spitter: a disc, a second, a splash and a puddle.
	_body(); p.teleport(at); await steps(3); var i := _put(2, at + Vector3(0, 0, -15), 2); d._spitters[i] = 0.0; d.process_mode = Node.PROCESS_MODE_INHERIT; var hp := p.hp
	await until(func() -> bool: return not d._orbs.is_empty(), 3.0); check(d._orbs.size() == 1 and d._orbs[0].has("lob") and p.hp == hp, "a Spitter lobs at the player"); await secs(1.1); check(absf(hp - p.hp - 25.0) < 6.0, "standing still costs %.0f" % (hp - p.hp)); hp = p.hp; h.clear(); await secs(1.2); check(p.hp < hp - 5.0, "the puddle bites (%.0f)" % (hp - p.hp)); await secs(4.0); check(d._puddles.is_empty(), "and dries up")
	i = _put(2, at + Vector3(0, 0, -15), 2); d._spitters[i] = 0.0; await until(func() -> bool: return not d._orbs.is_empty(), 3.0); h.clear(); hp = p.hp; p.bot_look(PI / 2.0, 0.0); p.bot_move(Vector2(0, -1)); await secs(1.2); idle(); check(p.hp == hp, "walking on: it misses"); d.process_mode = Node.PROCESS_MODE_DISABLED
	# Sapper on a player, and shot in its own crowd.
	h.clear(); _body(); p.teleport(at); await steps(3); i = _put(2, at + Vector3(0, 0, -1.6), 3); await until(func() -> bool: return h.act[i] == HordeBrawl.FUSE, 2.0); check(h.act[i] == HordeBrawl.FUSE and p.hp == 1e6, "a Sapper next to you hisses first"); await secs(1.0); check(h.live[i] == 0 and absf(1e6 - p.hp - 60.0) < 1.0, "then costs %.0f" % (1e6 - p.hp))
	h.clear(); p.teleport(at + Vector3(0, 0, 30)); await steps(3); for k in 20: _put(k % 2, at + Vector3(cos(k), 0, sin(k)) * 2.5, 0, 50.0)
	i = _put(2, at, 3, 10.0); await steps(3); var kills := GameState.kills; var mine: float = GameState.stats.get(1, {}).get("kills", 0); h.damage(i, 100.0, 0, HordeManager.Src.PLAYER, 1); await secs(0.4); check(GameState.kills - kills == 21, "shot dead, its keg takes %d friends along, one kill each" % (GameState.kills - kills - 1)); check(GameState.stats.get(1, {}).get("kills", 0) - mine == 21, "all credited to the shooter")
	h.clear(); for k in 12: _put(0, at + Vector3(cos(k), 0, sin(k)) * 2.0, 0, 20.0)
	i = _put(2, at, 0, 10.0); await steps(3); kills = GameState.kills; h.damage(i, 100.0, 0, HordeManager.Src.PLAYER, 1); await secs(0.4); check(GameState.kills - kills == 13, "a Bloater shot by a player bursts over %d Shamblers" % (GameState.kills - kills - 1))
	# Leaper: jumps at one who stands still.
	h.clear(); _body(); p.teleport(at); await steps(3); i = _put(1, at + Vector3(0, 0, -9), 1); h.spd[i] = 0.0; await until(func() -> bool: return h.act[i] == HordeBrawl.LUNGE, 2.0); check(h.act[i] == HordeBrawl.LUNGE, "a Leaper pounces from 9 m"); await secs(0.8); check(h.pos_of(i).distance_to(p.global_position) < 3.0 and 1e6 - p.hp >= 20.0, "and lands on you (%.0f)" % (1e6 - p.hp))
	# Heads, not shares.
	h.clear(); s.level = 6; s.ev_mix(PackedInt32Array([10, 30, 30, 20, 10])); d._now = 500.0; d.fronts.clear(); for k in 5: d._open_front(500.0, -1)
	for k in 4000: if h.capacity_left() > 200: var t := k % 5; h.spawn(t, -40 + k % 80, -120.0, d._roll_variant(t, 500.0, 4))
	check(h.var_counts[4] == 5 and h.var_counts[2] == 12 and h.var_counts[3] == 0 and h.var_counts[1] <= 30, "of 4,000: %d Heralds for 5 fronts, %d Spitters, %d Leapers" % [h.var_counts[4], h.var_counts[2], h.var_counts[1]])
	h.clear(); d._squads(); check(h.var_counts[3] >= 3 and h.var_counts[3] <= 8, "a squad of %d Sappers" % h.var_counts[3]); var n := h.var_counts[3]; for l in h.lists: for q in l.duplicate(): h.damage(q, 1e9, 0, HordeManager.Src.CHEAT)
	check(n > 0 and h.var_counts[3] == 0 and h.special.is_empty(), "the head count goes down again"); d.fronts.clear(); d._now = 0.0; s.level = 1; _guns_off(false); await sweep()

## Front and back of a Heavy, belly of an Apex.
func _armor() -> void:
	await sweep(); wake(); _guns_off(); _body(); var at := _open_field(); p.teleport(at + Vector3(0, 0, 12)); await steps(3)
	var hit := func(i: int, src: int, part := "") -> float: var was := h.hp[i]; h.damage(i, 100.0, 0, src, 1 if src == HordeManager.Src.PLAYER else 0, 0.0, part); return snappedf(was - h.hp[i], 0.1)
	var i := still(3, at.x, at.z); h.hp[i] = 5000.0; h.stun_t[i] = 0.0; h.spd[i] = 0.0; h.fsin[i] = 0.0; h.fcos[i] = -1.0; var front: float = hit.call(i, HordeManager.Src.PLAYER); var gun: float = hit.call(i, HordeManager.Src.TURRET); h.fcos[i] = 1.0; var back: float = hit.call(i, HordeManager.Src.PLAYER); var gun2: float = hit.call(i, HordeManager.Src.TURRET)
	check(front == 30.0 and back == 100.0, "a Heavy takes %.0f of 100 from the front and %.0f from behind" % [front, back]); check(gun == 60.0 and gun2 == 60.0, "turrets as before: %.0f" % gun)
	h.clear(); i = still(4, at.x, at.z); h.hp[i] = 50000.0; h.scl[i] = 1.0; h.stun_t[i] = 0.0; h.fsin[i] = 0.0; h.fcos[i] = -1.0; await steps(3); h.fsin[i] = 0.0; h.fcos[i] = -1.0; var y := h.py[i]
	var low := h.raycast(Vector3(at.x, y + 1.1, at.z + 10), Vector3(0, 0, -1), 30.0); var high := h.raycast(Vector3(at.x, y + 2.2, at.z + 10), Vector3(0, 0, -1), 30.0); var rear := h.raycast(Vector3(at.x, y + 1.1, at.z - 10), Vector3(0, 0, 1), 30.0)
	check(low.size() == 1 and low[0].part == "belly" and high[0].part == "" and rear[0].part == "", "a ray finds the Apex's belly from the front only"); check(hit.call(i, HordeManager.Src.PLAYER, "belly") == 2.0 * float(hit.call(i, HordeManager.Src.PLAYER)), "the belly takes double")
	await secs(1.5); for k in 4: h.damage(i, 100.0, 0, HordeManager.Src.PLAYER, 1)
	check(h.act[i] == HordeBrawl.NONE, "320 damage in a second: it stands"); for k in 2: h.damage(i, 100.0, 0, HordeManager.Src.PLAYER, 1)
	check(h.act[i] == HordeBrawl.DAZED and h.stun_t[i] > 1.0, "480: it staggers"); await secs(1.5); check(h.act[i] == HordeBrawl.NONE, "and recovers"); for k in 40: h.damage(i, 100.0)
	check(h.act[i] == HordeBrawl.NONE, "turrets do not stagger it"); _guns_off(false); await sweep()

## Out of reach is no hiding place.
func _perch() -> void:
	await sweep(); wake(); _guns_off(); _body(); var at := _open_field(); var spot: Array[Vector3] = [at + Vector3.UP * 3.1]; p.teleport(spot[0]); p.set_physics_process(false)
	var keep := func(t: float) -> void: for k in ceili(t * 60.0): p.global_position = spot[0]; h.add_attractor(spot[0], HordeManager.sense(spot[0]), p, 0.6, true); p._clock += 1.0 / 60.0; p._contact = 5.6; await get_tree().physics_frame
	var ids: Array[int] = []; for k in 16: ids.append(_put(0, at + Vector3(cos(k), 0, sin(k)) * 22.0))
	await keep.call(9.0); var near := ids.filter(func(i: int) -> bool: return Vector2(h.px[i] - at.x, h.pz[i] - at.z).length() < 6.0).size(); check(near >= 12, "up on a ledge: %d of 16 gather below" % near); check(p.hp < 1e6 - 20.0, "and claw at you (%.0f)" % (1e6 - p.hp))
	h.clear(); var one := _put(0, at + Vector3(0.5, 0, 0)); h.spd[one] = 0.0; var a := p.hp; await keep.call(2.0); var half := a - p.hp; spot[0] = at; a = p.hp; await keep.call(2.0); check(absf(half * 2.0 - (a - p.hp)) < 3.0 and half > 5.0, "at half strength: %.0f against %.0f" % [half, a - p.hp])
	p.set_physics_process(true); p.teleport(at); await steps(3)
	_guns_off(false); await sweep()

## They run at their own end and walk at yours, whether they hunt or not, and the slope moves along with the line.
func _run_and_walk() -> void:
	await sweep(); wake(); _guns_off(); hall().hp = 1e9
	Game.objectives.process_mode = PROCESS_MODE_DISABLED; for q: int in Game.objectives.items.keys(): if Game.objectives.items[q].kind in ["raid", "fissure"]: Game.objectives.items.erase(q)
	Game.objectives.driven.clear()  # Nobody runs faster for a Dread Banner here.
	for moved: bool in [false, true]:
		if moved:
			b.place_free("relay", ground(11, -37)); b.place_free("relay", ground(-9, -57)); await steps(6)
		var rim := 0.0; while b.border_distance(Vector3(0, 0, rim)) <= 0.0: rim -= 0.25
		var end := Terrain.DREAD + 6.0 if Terrain.canyon() else rim - 96.0; var from := Terrain.DREAD if Terrain.canyon() else rim - 90.0
		note("base edge at %.0f, a sleeper's road from %.0f" % [rim, end])
		for hunts: bool in [false, true]:
			var got: Array[float] = []; var want: Array[float] = []; var sure := true
			for z: float in [end, (rim + from) * 0.5, rim - 2.0]:
				h.clear(); _body(); p.teleport(ground(0, minf(z + 26.0, rim + 12.0)) if hunts else ground(0, 30)); await steps(4)
				var i := _put(0, ground(0, z - (9.0 if z > end else 4.0))); h.spd[i] = 4.0; h.phase[i] = 0.0; var v := 0.0; var n := 0; var odd := 0
				for k in 60 * 5:
					await get_tree().physics_frame
					if absf(h.pz[i] - z) < 2.5 and k > 40: v += Vector2(h.vx[i], h.vz[i]).length() / 4.0 / h.haste / h.drive[i]; n += 1; odd += int((h.hunting.get(1, 0) > 0) != hunts)
				sure = sure and odd * 10 <= n; got.append(snappedf(v / maxf(n, 1), 0.01)); want.append(1.0 + 0.5 * clampf((rim - z) / (rim - from), 0.0, 1.0))
			check(sure and absf(got[0] - want[0]) < 0.07 and absf(got[1] - want[1]) < 0.07 and absf(got[2] - want[2]) < 0.1, "%s%s: %s of its pace at the far end, halfway and at the base (%s)" % ["the line moved, " if moved else "", "hunting" if hunts else "marching", got, want])
	h.clear(); wake(false); await steps(4); var i := _put(0, ground(0, -140)); var z0 := h.pos_of(i); await secs(2.0); check(h.pos_of(i).distance_to(z0) < h.spd[i] * 2.0, "sleepers do not run"); _guns_off(false); await sweep()

func _stampede() -> void:
	await sweep(); wake(); _guns_off(); var d := Game.director; var calls: Array = []; var see := func(a: float, l: bool) -> void: calls.append([a, l])
	d.fronts.clear(); d._now = 150.0; d._stamp_t = -1.0; d._peaks = 0; d._events(0.0); for k in 4: d._open_front(200.0, -1)
	d.front_opened.connect(see); for k in 6: d._on_peak()
	check(d._stamp_t < 0.0, "a quiet night has none"); d._now = 200.0; d._on_peak(); d._on_peak(); check(d._stamp_t < 0.0, "two peaks: not yet"); d._on_peak(); check(d._stamp_t == 0.0 and calls.size() == 1, "the third calls a stampede")
	var got := {}; for k in 60 * 34: d._events(1.0 / 60.0); var m := d.stampede(); got[m] = got.get(m, 0.0) + 1.0 / 60.0; if k == 600: check(d.fronts.filter(func(f: Dictionary) -> bool: return d.stampede_share(f) > 1.0).size() == 1, "down one road")
	check(absf(got.get(2.5, 0.0) - 15.0) < 0.1 and absf(got.get(0.3, 0.0) - 12.0) < 0.1 and d.stampede() == 1.0, "15 s of flood, 12 s of lull: %s" % str(got)); d.front_opened.disconnect(see); d.fronts.clear(); d._now = 0.0; _guns_off(false); await sweep()

func _mean(q: PackedFloat32Array, n: int) -> float:
	var sum := 0.0
	for k in n: sum += q[k]
	return sum / n

## 7,000 out, player in the middle of it.
func _speed() -> void:
	await sweep(); wake(); _guns_off(); _body(1e9); hall().hp = 1e9; s.level = 6; p.teleport(ground(0, -72))
	for k in 7000:
		var a := k * 2.4; var at := Vector2(randf_range(-45, 45), -60.0 - randf() * 100.0) if Terrain.canyon() else Vector2(cos(a), sin(a)) * (60.0 + k % 120)
		var i := h.spawn([0, 0, 0, 1, 1, 1, 2, 2, 3, 4][k % 10], at.x, at.y); h.hp[i] = 1e9; h.rise[i] = 0.0; h.stun_t[i] = 0.0
	await secs(1.0); h.set_physics_process(false); p.set_physics_process(false); var took: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for k in 300:
		var with := int(k / 25) % 2; h._frame += 2
		if with: h.add_attractor(p.global_position, 75.0, p, 0.6, true); h.add_attractor(p.global_position, 75.0, p, 0.6, true)
		var t := Time.get_ticks_usec(); h.tick(); took[with].append((Time.get_ticks_usec() - t) / 1000.0); p.hp = 1e9; hall().hp = 1e9; await get_tree().process_frame
	h.set_physics_process(true); p.set_physics_process(true); for q in took: q.sort()
	# Other programs share this machine, so the quick quarter says what it costs.
	var cost := _mean(took[1], 37); note("7,000 zombies: %.2f ms a tick with a player among them, %.2f without; mean %.2f, worst %.2f; hunt field %.1f ms" % [cost, _mean(took[0], 37), _mean(took[1], 150), took[1][149], h.hunt.solve_ms]); check(cost < 4.8, "the horde stays under 4.8 ms a tick, solid bodies included"); s.level = 1; _guns_off(false); await sweep()

## What the crowd effects cost with 4,000 out, on and off, in turns.
func _cost() -> void:
	await sweep(); wake(); p.teleport(ground(0, 20)); hall().hp = 1e9; for k in 4000: h.spawn(k % 3, -46.0 + (k * 7.3) - floorf(k * 7.3 / 92.0) * 92.0, -60.0 - (k % 90)) if Terrain.canyon() else h.spawn(k % 3, cos(k * 2.4) * (60 + k % 100), sin(k * 2.4) * (60 + k % 100))
	var fx := h.get_node("HordeFx") as HordeFx; fx.set_process(false); var sum := 0.0; var worst := 0.0; await steps(60)
	for k in 300: var t := Time.get_ticks_usec(); fx._process(1.0 / 60.0); var d := (Time.get_ticks_usec() - t) / 1000.0; sum += d; worst = maxf(worst, d); hall().hp = 1e9; await get_tree().physics_frame
	fx.set_process(true); note("horde_fx with %d zombies: %.3f ms a frame, worst %.2f; the horde itself %.2f ms" % [h.alive_count, sum / 300.0, worst, h.sim_ms]); check(sum / 300.0 < 1.0, "crowd effects stay under a millisecond"); await sweep()
