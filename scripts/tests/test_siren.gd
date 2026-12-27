extends Node
## Siren rules and spawn director. tools/gd.sh <sandbox> --headless res://scripts/tests/test_siren.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

var s: SirenController; var h: HordeManager; var d: WaveDirector; var b: BuildSystem
const DT := 1.0 / 60.0

func step(sec: float) -> void:
	for k in int(sec / DT):
		GameState.run_time += DT
		s._physics_process(DT); d._physics_process(DT); b._physics_process(DT)
		if k & 1: h.tick()

func sum() -> int:
	var t := 0
	for x in s.mix: t += x
	return t

func quiet() -> void:
	b.town_hall.hp = 1e6
	h.clear(); s.overdrive = 0; s.overdrive_cd = 0; s.volume = 0; s.ev_relaxed(true); s._hall_hurt = 99; step(0.1)

func _ready() -> void:
	GameState.reset(11); GameState.goal = GameState.GOAL
	BuildSystem.mains = true; for n: Node in [Terrain.new(), HordeManager.new(), BuildSystem.new(), SirenController.new(), BossManager.new(), WaveDirector.new() if TestMap.canyon() else RingDirector.new()]: add_child(n)
	h = Game.horde; s = Game.siren; d = Game.director; b = Game.build
	Economy.reset(); b.setup(); h.nav.poll(true); h.nav.poll(true)
	GameState.phase = GameState.Phase.PLAYING
	for n in [h, s, d, Game.bosses]: n.set_physics_process(false)
	if not Game.flag("rates"): _volume(); _mix(); _levels(); _overdrive(); _spawns(); _wake(); _stir(); _spitters()
	_rates()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)

func _volume() -> void:
	check(s.relaxed and h.relaxed and s.effective() == 0.0 and d.spawn_rate() == 0.0, "starts in Relax Mode")
	s.cmd_set_volume(14); check(s.volume == 10 and not s.relaxed and not h.relaxed, "14 snaps to 10 and wakes the horde")
	s.cmd_set_volume(900); check(s.volume == s.cap() and s.in_red(), "clamped to the level 1 cap, in the red")
	s.cmd_set_volume(0); check(s.volume == 0 and not s.relaxed and s.spin_down == 5.0, "drop to 0 starts the wind-down, still dangerous")
	step(4.5); check(not h.relaxed, "aggressive during the wind-down")
	step(0.7); check(s.relaxed and h.relaxed, "calm after 5 s")
	s.cmd_set_volume(50); s.cmd_set_volume(0); step(2.0); s.cmd_set_volume(30)
	check(s.spin_down == 0.0 and not s.relaxed, "raising the dial cancels the wind-down")
	h.clear(); h.spawn(0, 9, 0); h.tick()
	s.cmd_set_volume(0); check(s.volume == 30 and s.jam_reason() != "", "jammed with a zombie 9 m out: %s" % s.jam_reason())
	h.clear(); h.spawn(0, 14, 0); h.tick(); check(s.jam_reason() != "", "anywhere inside the base jams it")
	var gap := Vector3(0, 0, -20)
	while b.border_distance(gap) < 24.0: gap.z -= 1.0
	h.clear(); h.spawn(0, 0, gap.z); h.tick(); check(s.jam_reason() == "", "24 m outside the border is far enough")
	h.clear(); h.tick(); step(0.1)
	b.damage(b.town_hall.uid, 5.0); step(0.1); h.clear(); h.tick()
	s.cmd_set_volume(0); check(s.volume == 30, "jammed right after Town Hall damage")
	s.volume = 0; step(2.1); check(s.jam_reason() == "", "clears 2 s later")
	quiet()

func _mix() -> void:
	s.cmd_shift_mix(0, -10); check(s.mix[0] == 100, "one channel cannot be mixed")
	Economy.bank.usd = 0; s.cmd_unlock(); check(s.unlocked == 1, "unlock refused when broke")
	var fee: int = s.unlock_cost().usd; Economy.bank.usd = fee + 10; s.cmd_unlock(); check(s.unlocked == 2 and Economy.bank.usd == 10, "Runner channel costs $%d" % fee)
	s.cmd_shift_mix(1, 10); check(s.mix[0] == 90 and s.mix[1] == 10, "90/10 %s" % s.mix)
	s.cmd_shift_mix(2, 10); check(s.mix[2] == 0, "locked tier refused")
	Economy.bank = {"usd": 0}
	for k in range(2, 5): for r: String in DB.tiers[k].unlock: Economy.bank[r] += int(DB.tiers[k].unlock[r])
	for k in 3: s.cmd_unlock()
	check(s.unlocked == 5 and Economy.bank.usd == 0, "all tiers paid from data")
	s.cmd_unlock(); check(s.unlocked == 5, "nothing past tier 5")
	s.cmd_shift_mix(2, 10); check(s.mix[0] == 80 and s.mix[2] == 10, "takes from the largest %s" % s.mix)
	s.cmd_shift_mix(3, 200); check(s.mix[3] == 100 and sum() == 100, "big shift stops at 100 %s" % s.mix)
	s.cmd_shift_mix(3, 10); check(s.mix[3] == 100, "full stays full")
	s.cmd_shift_mix(3, -30); check(s.mix[3] == 70 and sum() == 100, "lowering gives it back %s" % s.mix)
	s.cmd_set_mix(3, 20); check(s.mix[3] == 20 and sum() == 100, "a slider sets its share %s" % s.mix); s.cmd_set_mix(0, 140); check(s.mix[0] == 100, "and stops at the top"); s.cmd_set_mix(9, 10); check(sum() == 100, "no such tube")
	var ok := true
	for k in 3000:
		s.cmd_shift_mix(randi_range(-1, 6), [-10, 10, 20, -40, 7, 13][randi() % 6])
		if sum() != 100: ok = false
		for x in s.mix:
			if x < 0 or x > 100 or x % 10 != 0: ok = false
	check(ok, "3000 random shifts always sum to 100 in tens")
	s.ev_mix(PackedInt32Array([100, 0, 0, 0, 0]))

func _levels() -> void:
	for l in range(1, 6):
		var c: Dictionary = DB.siren.levels[l].cost
		Economy.bank = {"usd": 0}; s.cmd_upgrade()
		if s.level != l: check(false, "upgraded for free")
		Economy.bank.usd = int(c.usd); s.cmd_upgrade()
		check(s.level == l + 1 and Economy.bank.usd == 0 and s.cap() == DB.siren.levels[l].cap, "level %d, cap %d" % [s.level, s.cap()])
	check(b.of_kind("siren")[0].level == 6, "the tower building changed with it")
	s.cmd_upgrade(); check(s.level == 6, "no level 7")
	s.cmd_set_volume(700); check(s.volume == 700, "700%")
	quiet()

## Each map pays its own share by Siren level.
func _pay() -> float: return Game.siren.pay()

func _overdrive() -> void:
	s.level = 1; s.cmd_set_volume(100); s.cmd_overdrive(); check(s.overdrive == 0.0, "no Overdrive at level 1")
	s.level = 2; s.cmd_overdrive()
	check(s.overdrive == 45.0 and s.effective() == 150.0 and is_equal_approx(s.usd_mult(), 1.35 * _pay()), "+50 volume, +35% coins")
	check(Game.bosses.active.is_empty() and Game.bosses._calls.is_empty(), "and no boss: those come by the bell"); Game.bosses.spawn_miniboss("hulk")
	s.overdrive_cd = 170; s.overdrive = 0.5; step(1.0); check(s.overdrive == 0.5, "it waits until the Hulk is dealt with")
	for x in Game.bosses.active.duplicate(): Game.bosses.ev_die(x.uid); Game.bosses._bury(x)
	step(0.7); check(s.overdrive == 0.0 and s.effective() == 100.0, "runs out")
	s.cmd_overdrive(); check(s.overdrive == 0.0, "cooldown holds")
	s.overdrive_cd = 0; s.cmd_overdrive(); s.cmd_set_volume(0); check(s.overdrive == 0.0, "Relax ends Overdrive")
	for x in Game.bosses.active.duplicate(): Game.bosses.ev_die(x.uid); Game.bosses._bury(x)
	quiet()
	b.place_free("amplifier", Vector3(18, 0, -14)); s.level = 6; s.volume = 100; step(0.5)
	check(absf(s.effective() - 120.0) < 0.1 and absf(s.usd_mult() - 1.15 * _pay()) < 0.001, "amplifier: %.0f volume, x%.2f coins" % [s.effective(), s.usd_mult()])
	b.cmd_sell(b.of_kind("amplifier")[0].uid); step(0.5)
	quiet()

func _spawns() -> void:
	s.level = 1; s.cmd_set_volume(10)
	# On the way they stop at everything the village starts with and smash it first.
	var t := 0.0; var first := -1.0; var arrive := -1.0
	while t < 80.0 and arrive < 0.0:
		step(0.1); t += 0.1
		if first < 0.0 and h.alive_count > 0: first = t
		if not h.in_radius(Vector3.ZERO, 14.0, 1).is_empty(): arrive = t
	check(first > 0.0 and first < 1.0 and arrive > 0.0 and arrive < 70.0, "first zombie out at %.1f s, at the hall at %.1f s" % [first, arrive])
	step(20.0); check(h.alive_count <= 60, "volume 10 stays gentle (%d alive after 30 s)" % h.alive_count)
	quiet()
	if TestMap.canyon(): _births()
	else: _births_ring()

## Every volume, with outposts and a Satellite off to one side: all births legal, and the Satellite gets its share.
func _births() -> void:
	b.place_free("relay", Vector3(20, 0, -38)); b.place_free("relay", Vector3(-20, 0, -60)); b.place_free("satellite_siren", Vector3(-34, 0, 10), 0, 3)
	h.nav.poll(true); h.nav.poll(true); s.level = 6; s.unlocked = 5
	s.ev_mix(PackedInt32Array([20, 20, 20, 20, 20]))
	var seen := 0; var bad := 0; var wrong := 0; var var_count := 0; var west := 0
	for v: int in [20, 100, 300, 700]:
		s.volume = 0; step(0.05); h.clear(); s.cmd_set_volume(v); d.known = 1000.0; d.heard = v
		for k in 400:
			d._physics_process(DT * 3); GameState.run_time += DT * 3
			for l in h.lists:
				for i in l:
					var x := h.px[i]; var z := h.pz[i]; seen += 1
					# On land that is theirs or behind the veil, inside the cliffs, never in a wall.
					if z > d.land_z + 1.0 or z < WaveDirector.SPAWN_FAR or absf(x) > Terrain.HALF_W + 4.0 or h.nav.block[h.cell[i]] != 0: bad += 1
					if h.variant[i] > 0:
						var_count += 1
						if not WaveDirector.variant_allowed(h.variant[i], v, WaveDirector.night_ring(v)) or int(DB.variants[h.variant[i]].tier) != h.tier[i]: wrong += 1
					west += int(x < -20.0)
			h.clear()
	check(seen > 4000 and bad == 0, "%d births, all on their own land (%d astray)" % [seen, bad])
	check(var_count > 100 and wrong == 0, "%d variants in the right tier and volume" % var_count)
	# Level 3 claims half; three gates alone would put about a third here.
	check(west > seen * 0.42, "satellite siren drags its share (%d%% on its side)" % (west * 100 / seen))
	for x in b.buildings.values(): if not x.data.preplaced: b.cmd_sell(x.uid)
	s.volume = 0; step(1.1); quiet()

## The round valley, a lopsided base with outposts, every volume: all births legal.
func _births_ring() -> void:
	var rd := d as RingDirector
	b.place_free("relay", Vector3(46, 0, 10)); b.place_free("relay", Vector3(80, 0, 20)); b.place_free("citadel", Vector3(-50, 0, -30)); b.place_free("satellite_siren", Vector3(0, 0, 50), 0, 3)
	h.nav.poll(true); h.nav.poll(true); rd._scan_border(RingDirector.BINS); s.level = 6; s.unlocked = 5
	s.ev_mix(PackedInt32Array([20, 20, 20, 20, 20]))
	var seen := 0; var bad := 0; var near := 1e9; var wrong := 0; var var_count := 0; var south := 0
	for v: int in [20, 100, 300, 700]:
		s.volume = 0; step(0.05); h.clear(); s.cmd_set_volume(v); d.known = 1000.0; d.heard = v
		for k in 400:
			d._physics_process(DT * 3); GameState.run_time += DT * 3
			for l in h.lists:
				for i in l:
					var p := Vector2(h.px[i], h.pz[i]); seen += 1; near = minf(near, rd.border_gap(p.x, p.y))
					if p.length() < 45.0 or p.length() > 232.0 or rd.border_gap(p.x, p.y) < 19.9 or h.nav.block[h.cell[i]] != 0: bad += 1
					if h.variant[i] > 0:
						var_count += 1
						if not WaveDirector.variant_allowed(h.variant[i], v, Terrain.ring_of(p.x, p.y)) or int(DB.variants[h.variant[i]].tier) != h.tier[i]: wrong += 1
					if absf(angle_difference(atan2(p.x, p.y), 0.0)) < 0.7: south += 1
			h.clear()
	check(seen > 4000 and bad == 0, "%d births all legal, closest %.1f m outside the border" % [seen, near])
	check(var_count > 100 and wrong == 0, "%d variants in the right tier and ring" % var_count)
	# Level 3 claims half; without it this arc would hold about 22%.
	check(south > seen * 0.42, "satellite siren drags its share (%d%% from the south)" % (south * 100 / seen))
	for x in b.buildings.values(): if not x.data.preplaced: b.cmd_sell(x.uid)
	s.volume = 0; step(1.1); quiet()

func _wake() -> void:
	s.level = 6; d.known = 0.0; d.heard = 0.0; s.cmd_set_volume(500); step(0.1); check(d.heard == 500.0, "the full rate at once (%.0f)" % d.heard)
	s.cmd_set_volume(30); step(0.1); check(d.heard == 30.0, "turning down is instant")
	s.cmd_set_volume(100); step(0.1); check(d.heard == 100.0, "and up again")
	s.cmd_overdrive(); step(0.1); check(d._now == 150.0, "Overdrive hits at once")
	for x in Game.bosses.active.duplicate(): Game.bosses.ev_die(x.uid); Game.bosses._bury(x)
	quiet()

## Time outside wakes them up, distance sets how fast.
func _stir() -> void:
	var was: Dictionary = Game.players.duplicate(); var p := Node3D.new(); add_child(p); Game.players.clear(); Game.players[1] = p
	var after := func(z: float, sec: float) -> float: s.danger = 0.0; p.position = Vector3(0, 0, z); step(sec); return s.danger
	var edge := Game.build.front() - 4.0; var far := Terrain.DREAD if Terrain.canyon() else -SirenController.WILD - 60.0
	var a: float = after.call(edge, 5.0); var b2: float = after.call(edge, 15.0); var c: float = after.call(far, 5.0)
	check(after.call(0.0, 5.0) == 0.0, "nobody outside, no danger"); check(a > 0.0 and b2 > a * 2.5, "it grows the longer you stay (%.3f after 5 s, %.3f after 15)" % [a, b2])
	check(c > a * 4.0, "and much faster far out (%.3f against %.3f after 5 s)" % [c, a])
	check(after.call(far, SirenController.STIR.y + 1.0) == 1.0, "at the portal the worst is there within %d s" % int(SirenController.STIR.y))
	s.volume = 100; check(absf(s.effective() / 100.0 - (1.0 + SirenController.DANGER) * (s.call_mult() / (1.0 + SirenController.DANGER * s.danger))) < 0.01, "then 100%% calls like %d%%" % roundi(s.effective())); s.volume = 0
	p.position = Vector3.ZERO; step(SirenController.CALM * 0.5); check(s.danger > 0.3 and s.danger < 0.7, "home again, it calms down bit by bit"); step(SirenController.CALM); check(s.danger == 0.0, "until it is quiet")
	Game.players.clear(); Game.players.merge(was); p.queue_free(); quiet()

## Live run at each volume with an ideal kill-box: how fast do kills really come?
func _rates() -> void:
	h.nav.poll(true); h.nav.poll(true)
	if d is RingDirector: (d as RingDirector)._scan_border(RingDirector.BINS)
	var mixes := {10: [100, 0, 0, 0, 0], 60: [100, 0, 0, 0, 0], 100: [90, 10, 0, 0, 0], 180: [50, 40, 10, 0, 0], 300: [20, 30, 30, 20, 0], 500: [20, 30, 20, 20, 10], 700: [20, 30, 20, 20, 10]}
	var lv := {10: 1, 60: 1, 100: 1, 180: 3, 300: 4, 500: 5, 700: 6}
	print("  vol  model/s  measured/s  peak/s  live avg/max  bodies/s  mix error")
	for v: int in mixes:
		# --rates=500,700: only these.
		if Game.flag("rates") and not str(v) in Game.arg("rates").split(","): continue
		quiet(); GameState.kills = 0; GameState._next_ms = 99
		s.level = lv[v]; s.ev_mix(PackedInt32Array(mixes[v])); s.cmd_set_volume(v)
		d.spawned_bodies = 0; d.heard = v; d.known = v
		var kills := 0; var top := 0; var live := 0.0; var n := 0; var peak := 0.0; var win := 0; var by := [0, 0, 0, 0, 0]
		# Everybody needs over a minute to walk down the canyon.
		var WARM := 85.0 if TestMap.canyon() else 40.0; var SPAN := WARM + 90.0
		for k in int(SPAN * 30):
			GameState.run_time += DT * 2
			s._physics_process(DT * 2); d._physics_process(DT * 2); h.tick()
			# They fall where a base would stop them: at the hall on the ring, at the front line in the canyon.
			var there: Array = Array(h.in_radius(Vector3.ZERO, 24.0))
			if TestMap.canyon(): for l in h.lists: for i in l: if h.live[i] == 1 and h.pz[i] > b.front() - 12.0 and not i in there: there.append(i)
			for i: int in there:
				if k > WARM * 30: kills += h.many[i]; win += h.many[i]; by[h.tier[i]] += h.many[i]
				h.damage(i, 1e9)
			if k > WARM * 30:
				live += h.alive_count; n += 1; top = maxi(top, h.alive_count)
				if k % 60 == 0: peak = maxf(peak, win / 2.0); win = 0
		var rate := kills / (SPAN - WARM); var err := 0.0
		for t in 5: err = maxf(err, absf(by[t] * 100.0 / maxf(1, kills) - mixes[v][t]))
		print("  %3d  %7.1f  %10.1f  %6.0f  %5.0f/%d  %8.1f  %8.1f" % [v, d.spawn_rate(), rate, peak, live / n, top, d.spawned_bodies / SPAN, err])
		# The curve itself is balance. What has to hold: as many arrive as it promises. At the speed a loud Siren gives them, a surge comes in one piece.
		var want := WaveDirector.kills_per_second(v, s.level, s.mix) * d.supply(); check(rate > want * (0.7 if v < 700 else 0.62) and rate < want * 1.5 and top < 7900, "volume %d: %.1f kills/s arrive, %.1f promised" % [v, rate, want])
	quiet(); s.level = 6; s.cmd_set_volume(500); GameState.kills = 0; GameState._next_ms = 99; GameState.phase = GameState.Phase.PLAYING
	for k in 300: d._physics_process(DT * 2)
	var veil := h.veil_z; h.veil_z = -INF  # Behind the gate nobody can be hurt.
	var n0 := 0; for l in h.lists: for i in l.duplicate(): n0 += h.many[i] * HordeManager.KILLS[h.tier[i]]; h.damage(i, 1e9)
	h.veil_z = veil
	check(n0 > 0 and GameState.kills == n0, "each is as many kills as it is worth: %d fell, %d counted" % [n0, GameState.kills]); quiet()

func _spitters() -> void:
	s.level = 3; s.cmd_set_volume(10); h.clear(); d.fronts.clear()
	var id := h.spawn(2, 0.0, -60.0, WaveDirector.VAR_SPITTER); d._spitters[id] = 0.0
	var hp := b.town_hall.hp; var shots := 0; var closest := 99.0
	for k in 60 * 40:
		GameState.run_time += DT; var had := d._orbs.size()
		d._drive_spitters(DT); d._fly_orbs(DT); b._physics_process(DT)
		if d._orbs.size() > had: shots += 1
		if k & 1: h.tick()
		closest = minf(closest, -h.pz[id])
	check(shots >= 5 and b.town_hall.hp < hp, "spitter fired %d orbs, hall lost %.0f" % [shots, hp - b.town_hall.hp])
	check(closest > 17.0 and closest < 26.0, "and held at %.1f m" % closest)
