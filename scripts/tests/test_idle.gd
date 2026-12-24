extends PlayKit
## A village that runs itself wins on its own. Two uses:
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_idle.tscn -- --test [--map=ring] [--only=<part>]
##       short checks of the six jobs, the Keeper, the rebuilding crew, Hype and the Colossus against the base alone
##   tools/idle_runs.sh
##       whole games with the bot (--bot, see bot.gd), watched and staged from here:
##       --stage=<a,b,..>  jobs   whatever job is missing gets its building the moment the engine is lit (--stage_now: at once)
##                         no:collect|repair|rebuild|upgrade|siren   that job is taken away when the player leaves
##                         hall2  the hall is level 2 then    dial<n>  the dial is left there    half  every other turret is gone
var bot: Bot
var st := {"idle_t": -1.0, "idle_k": 0, "all_t": -1.0, "all_k": 0, "goal_t": -1.0, "down_t": -1.0, "end": "", "raised": 0, "endless": 0, "siren_up": 0, "turns": 0, "low_s": 0.0, "off_s": 0.0, "rest_s": 0.0,
	"why": {}, "kept": [], "gone": 0, "again": 0, "dark_s": 0.0, "hall": 0, "hall_hp": 0.0, "hall_low": 1.0, "hall_was": 0, "hype": 0.0, "flood": 0.0, "zero": {}, "downs": 0, "tur": [0, 0, 0], "bld": [0, 0, 0], "hands": 0}

func play() -> void:
	if Game.flag("bot"): await _watch(); return
	if want("jobs"): await _jobs()
	if want("keeper"): await _keeper()
	if want("cut"): await _cut()
	if want("bank"): await _bank()
	if want("away"): await _away()
	if want("rebuild"): await _rebuild()
	if want("engine"): await _engine()
	if want("hype"): await _hype()
	if want("safe"): await _safe()
	if (Game.flag("only") or Game.flag("full")) and want("boss"): await _boss()  # The longest part, on request.

# ---------------------------------------------------------------- short checks

func lot() -> void: Economy.bank = {"usd": 900_000_000, "scr": 90000, "cor": 90000, "hrt": 9000}
func put(id: String, x: float, z: float, lv := 1, rot := 0) -> Building: return b.place_free(id, b.snap(Vector3(x, 0, z), id, rot), rot, lv)
func job(id: StringName) -> bool: return Game.auto.on(id)
## Everything the engine needs but the light.
func sun(lv: int) -> Building:
	if Terrain.canyon(): for k in 5: put("relay", -12.0 + 24.0 * (k % 2), maxf(b.front() - 7.0, Terrain.FRONT_MAX - 5.0))
	else: for k in 6: put("citadel", sin(k * TAU / 6.0) * 60.0, cos(k * TAU / 6.0) * 60.0)
	s.level = 5; await steps(4)
	var x := put("dawn_engine", 0, b.front() + 22.0 if Terrain.canyon() else -70.0, lv); await steps(4); return x
## A fresh run with all jobs but the last two.
func village(lv := 2) -> void:
	await fresh(); lot(); Game.director.process_mode = PROCESS_MODE_DISABLED; idle()
	put("scavenger_hub", -14, 14); put("repair_bay", 14, 14, lv); put("auto_upgrader", 0, 18); await secs(0.7)

func _jobs() -> void:
	await fresh(); lot(); Game.director.process_mode = PROCESS_MODE_DISABLED; await secs(0.7)
	var list := Game.auto.jobs(); check(list.size() == 6 and list.all(func(j: Dictionary) -> bool: return not j.on and j.hint != ""), "a new village: six jobs, none running, each with a hint")
	var news: Array[String] = []; var all: Array[bool] = []
	Game.auto.job_changed.connect(func(id: StringName, on: bool) -> void: news.append("%s %s" % [id, on])); Game.auto.self_running.connect(func(on: bool) -> void: all.append(on))
	var m := put("magnet_pylon", -14, 14); await secs(0.7); check(job(&"collect"), "a Magnet Pylon collects")
	var hub := put("scavenger_hub", -20, 14); b.cmd_sell(m.uid); await secs(0.7); check(job(&"collect"), "so does a Scavenger Hub")
	var bay := put("repair_bay", 14, 14); await secs(0.7); check(job(&"repair") and not job(&"rebuild"), "a level 1 bay repairs but does not rebuild")
	b.ev_upgraded(bay.uid, 2, 0); await secs(0.7); check(job(&"rebuild"), "a level 2 bay does both")
	var u := put("auto_upgrader", 0, 18); await secs(0.7); check(job(&"upgrade"), "an Auto-Upgrader upgrades")
	put("siren_keeper", 22, 6); await secs(0.7); check(job(&"siren"), "a Siren Keeper minds the dial"); check(not Game.auto.running() and all.is_empty(), "five jobs are not enough")
	await sun(5); await secs(0.7); check(job(&"strike") and Game.auto.running() and all == ([true] as Array[bool]), "the lit engine makes six: the village runs itself, said once")
	b.cmd_sell(u.uid); await secs(0.7); check(not Game.auto.running() and all == ([true, false] as Array[bool]), "and stops when one is lost"); check(news.size() >= 7, "every change is told (%d)" % news.size())
	b.cmd_sell(hub.uid); await secs(0.7); check(not job(&"collect"), "nobody collects without a hub")

## Bodies that stand still well inside the border.
func crowd(n: int) -> void: for k in n: still(0, 26.0 + (k % 8) * 0.8, 10.0 + (k / 8) * 0.8)
func _keeper() -> void:
	await village(); put("siren_keeper", 22, 6); s.level = 5; await secs(1.0); s.cmd_set_volume(400); check(Game.auto.keeper.want == 400, "a hand on the dial is what the Keeper wants")
	Game.auto._idle = 0.0; wake(); await secs(14.0); check(s.volume == 400, "a quiet base keeps its dial (%d)" % s.volume)
	crowd(80); check(await until(func() -> bool: return s.volume < 400, 8.0), "80 zombies inside: it turns down within 8 s"); var low := s.volume
	await secs(25.0); check(s.volume < low and s.volume >= SirenKeeper.FLOOR, "and further while they stay, but never to silence (%d)" % s.volume)
	h.clear(); var t0 := GameState.run_time; Game.auto._idle = 0.0; p.bot_look(0.3, 0.0)
	check(await until(func() -> bool: Game.auto._idle = 0.0; return s.volume >= 400, 90.0), "all clear: back at 400 in %.0f s (%d)" % [GameState.run_time - t0, s.volume])
	s.ev_volume(0); await secs(20.0); check(s.volume > 0, "silence nobody chose is mended (%d)" % s.volume)
	Game.auto.dial_by_hand(0); s.ev_volume(0); Game.auto._idle = 100.0; await secs(40.0); check(s.volume == 0 and Game.auto.waiting(), "silence the player chose is kept before the engine burns, and the list says so: %s" % SirenKeeper.line(Game.auto.keeper.status()))
	s.cmd_set_volume(400); await secs(13.0); hall().hp = hall().max_hp() * 0.97; s.note_hall_damage(); await secs(6.0); check(s.volume == 400, "a scratch on a healthy hall changes nothing (%d)" % s.volume)
	s.danger = 1.0; Game.auto.keeper._fails.clear(); crowd(80); await until(func() -> bool: s.danger = 1.0; return s.volume < 400, 8.0); check(s.volume < 400 and Game.auto.keeper._fails.is_empty(), "with somebody at the portal it turns down but learns nothing"); h.clear()

## The emergency stop: the wish stays, and an empty village goes on by itself.
func _cut() -> void:
	await village(); put("siren_keeper", 22, 6); s.level = 5; await secs(1.0); s.cmd_set_volume(400); await secs(1.0); cmd(&"siren", &"cmd_cut"); await secs(3.0); var k := Game.auto.keeper
	check(s.volume == 0 and k.hush == 1 and k.want == 400 and Game.auto.waiting(), "after a cut it remembers 400 and waits: %s" % SirenKeeper.line(k.status()))
	await until(func() -> bool: Game.auto._idle = 0.0; return false, 90.0); check(s.volume == 0, "never against somebody at the keys")
	crowd(3); Game.auto._idle = 0.0; p.bot_look(0.4, 0.0); await secs(90.0); check(s.volume == 0, "nor with zombies in the base"); h.clear()
	check(await until(func() -> bool: return s.volume > 0, 26.0), "clear for 20 s and nobody there: it starts again"); check(s.volume == SirenKeeper.AGAIN, "at %d" % s.volume)
	check(await until(func() -> bool: return s.volume >= SirenKeeper.AWAY_DARK, 60.0), "and climbs back (%d)" % s.volume); check(not Game.auto.waiting(), "the list is content again")
	await sun(5); await secs(1.0); s.cmd_set_volume(0); await secs(0.6); check(k.hush == 2 and Game.auto.running(), "a dial at zero in a village that runs itself"); Game.auto._idle = 100.0
	check(await until(func() -> bool: return s.volume >= mini(400, s.cap()), 120.0), "does not stall the win either (%d)" % s.volume)

## Who may spend what.
func _bank() -> void:
	await village(); var t := Game.auto.treasury; var g := put("gatling", 6, 24); var x := await sun(2); var need := x.data.upgrade_cost(2)
	Economy.bank = {"usd": int(need.usd) + 900, "scr": 90000, "cor": 90000, "hrt": 9000}; await secs(6.0); check(g.level == 1 and int(Economy.bank.usd) >= int(need.usd), "a rising engine: upgrades leave its next stage alone (%s)" % Economy.cost_text(need))
	cmd(&"auto", &"cmd_treasury", ["on", 14]); lot(); await secs(6.0); check(g.level == 1, "upgrades switched off: nothing goes up"); cmd(&"auto", &"cmd_treasury", ["on", 15]); await secs(6.0); check(g.level > 1, "and on again")
	await secs(1.0); check(t.last_minute()[0] > 0 and t.total[0] > 0, "the ledger knows ($%d)" % t.last_minute()[0])
	put("siren_keeper", 22, 6); b.ev_upgraded(x.uid, 5, 0); var far := put("gatling", 20, 60) if Terrain.canyon() else put("gatling", 60, 60); await secs(1.0); lot(); await secs(40.0); check(Game.auto.running() and x.level == 5, "lit: nobody feeds the sun unasked"); check(far.level == far.data.max_level(), "all six jobs: the whole village is in reach (%d)" % far.level)
	cmd(&"auto", &"cmd_treasury", ["feed", 1]); lot(); await secs(50.0); check(x.level in [7, 8], "the standing order feeds it, one level every 20 s (level %d)" % x.level); lot(); Economy.bank.usd = 1_000_000; var lv := x.level; await secs(30.0); check(x.level == lv, "but not from a thin bank")
	await secs(2.0); var w := Game.auto.work; for j: Dictionary in Game.auto.jobs(): note("%s: %s%s" % [j.name, j.text, " (thin)" if j.thin else ""])
	check(not w.now.is_empty() and Game.auto.jobs().all(func(j: Dictionary) -> bool: return j.text != ""), "every job says what it does"); note(str(Game.auto.report()))

func _away() -> void:
	await village(); put("siren_keeper", 22, 6); s.level = 5; await secs(1.0); s.cmd_set_volume(400); wake(); await secs(13.0)
	crowd(80); await until(func() -> bool: return s.volume <= 100, 60.0); h.clear(); Game.auto._idle = 100.0; await secs(60.0)
	check(s.volume == SirenKeeper.AWAY_DARK, "nobody home before the engine is lit: it climbs back to %d only (%d)" % [SirenKeeper.AWAY_DARK, s.volume])
	s.cmd_set_volume(100); await secs(20.0); check(s.volume == 100, "and leaves a low dial low (%d)" % s.volume)
	await sun(5); await secs(1.0); check(Game.auto.running(), "engine lit"); Game.auto._idle = 100.0; await secs(40.0); check(s.volume == mini(SirenKeeper.AWAY_LIT, s.cap() - 10), "lit: a dial left at 100 goes to %d (%d)" % [SirenKeeper.AWAY_LIT, s.volume])
	Game.auto._idle = 0.0; s.cmd_set_volume(100); await until(func() -> bool: Game.auto._idle = 0.0; return false, 30.0); check(s.volume == 100, "but never against somebody at the keys (%d)" % s.volume)

## The legal spot nearest to x, z.
func spot(id: String, x: float, z: float) -> Vector3:
	for r in range(0, 24, 2):
		for k in maxi(1, r * 2):
			var at := b.snap(Vector3(x + cos(TAU * k / maxf(1.0, r * 2.0)) * r, 0, z + sin(TAU * k / maxf(1.0, r * 2.0)) * r), id, 0)
			if b.why_not(id, at, 0) == "": return at
	return Vector3.INF
func _rebuild() -> void:
	for lv: int in [1, 2]:
		await village(lv); for u in b.of_kind("upgrader").duplicate(): b.cmd_sell(u.uid)
		await secs(1.0); var home := b.of_kind("repair")[0].position; var line := b.front() + 5.0 if Terrain.canyon() else home.z + 14.0
		var g := b.place_free("gatling", spot("gatling", home.x + 4.0, home.z - 14.0), 0, 3); var w := b.place_free("steel_wall", spot("steel_wall", home.x - 4.0, line), 0, 2); await secs(1.0)
		var at := g.position; var wat := w.position; wake(); lot(); var bank: int = Economy.bank.usd
		b.damage(g.uid, 1e9); b.damage(w.uid, 1e9); await secs(1.0); check(b.building_at(at, 1.0) == null and b.building_at(wat, 1.0) == null, "gun and wall are gone"); await secs(14.0)
		var g2 := b.building_at(at, 1.0); var w2 := b.building_at(wat, 1.0)
		if lv == 1: check(g2 == null and w2 == null, "a level 1 bay leaves them"); continue
		if not check(g2 != null and g2.data.id == "gatling" and g2.level == 3, "a level 2 bay puts the gun back in 15 s, at its level"): note("gun: why_not '%s', lost %s" % [b.why_not("gatling", at, 0), b.plan.lost])
		if not check(w2 != null and w2.data.id == "steel_wall" and w2.level == 2, "and the wall"): note("wall: why_not '%s', lost %s" % [b.why_not("steel_wall", wat, 0), b.plan.lost])
		check(Economy.bank.usd < bank - 100, "for money (%d)" % (bank - int(Economy.bank.usd)))
		if g2 == null: return
		Economy.bank.usd = 900; b.damage(g2.uid, 1e9); await secs(14.0); check(b.building_at(at, 1.0) == null, "not without money")
		for x in b.of_kind("turret").duplicate(): b.cmd_sell(x.uid)
		for k in 6: still(0, at.x + 2.0 + k, at.z)
		lot(); await secs(12.0); check(b.building_at(at, 1.0) == null, "nor with zombies on the spot"); h.clear(); await secs(8.0); check(b.building_at(at, 1.0) != null, "back when they are gone")

## The player lights it. Money lies around and every helper stands next to it.
func _engine() -> void:
	await village(3); put("siren_keeper", 22, 6); var x := await sun(4); put("auto_upgrader", 14, x.position.z + 6.0); put("repair_bay", -14, x.position.z + 6.0, 3); wake(); var lv := s.level; var open := s.unlocked
	for k in 8: lot(); await secs(5.0)
	check(x.level == 4 and not Game.dawn.lit, "40 s with a full bank: nobody lights the engine (stage %d)" % x.level); check(s.level == lv and s.unlocked == open, "nor buys Siren levels or channels")
	b.ev_upgraded(x.uid, 5, 0)
	for k in 8: lot(); await secs(5.0)
	check(Game.dawn.lit and x.level == 5, "lit: nobody raises it further unasked (level %d)" % x.level)

func _hype() -> void:
	await village(); await sun(5); wake(); await steps(2); var y := Game.hype
	await secs(DawnEngine.RUSH_TIME + 3.0); y.value = 0.0; y._deep.clear(); y._busy.clear(); await secs(1.2); check(is_equal_approx(Game.dawn.call_now(), DawnEngine.CALL_IDLE), "no Hype calls x%.1f" % Game.dawn.call_now())
	for t in 200:
		for src: int in [HordeManager.Src.TURRET, HordeManager.Src.UNIT, HordeManager.Src.HAZARD]: h.damage(still(0, 0, -40, 10.0), 1e4, 0, src)
		await steps(3)
	check(y.value == 0.0, "600 kills by turrets, soldiers and fire do not fill it (%.2f)" % y.value)
	for t in 200: p.bot_look(0.01 * (t % 40), 0.0); h.damage(still(0, 0, -40, 10.0), 1e4, 0, HordeManager.Src.PLAYER, Net.my_id()); await steps(9)
	check(y.value > 0.4, "30 s of a player's own kills do (%.2f)" % y.value)
	var few := y.value; y.value = 0.0; y._deep.clear(); y._busy.clear(); y.hand = 0.0
	for t in 200: p.bot_look(0.01 * (t % 40), 0.0); for k in 12: h.damage(still(0, 0, -40, 10.0), 1e4, 0, HordeManager.Src.PLAYER, Net.my_id()); if k == 11: await steps(9)
	check(y.value > few + 0.1, "and a real gun fills it further than a pistol (%.2f, pistol %.2f)" % [y.value, few])
	y._awake.clear(); y._pose.clear(); var turn := 0.0; await until(func() -> bool: turn += 0.004; p.bot_look(turn, 0.0); return false, 30.0); check(float(y._awake.get(Net.my_id(), 0.0)) <= 0.0, "a stick somebody leaned on is not a player")
	y.value = 0.7; y._low = -30.0; var top := y.value; y.value = 1.0; await secs(1.2); check(is_equal_approx(Game.dawn.call_now(), DawnEngine.CALL), "full Hype calls x%.1f" % Game.dawn.call_now())
	y.value = top; y._low = 0.0; await secs(18.0); check(y.value > top - 0.08, "a short rest keeps it (%.2f)" % y.value); await secs(110.0); check(y.value < 0.02, "a long one does not (%.2f)" % y.value)

func _safe() -> void:
	await village(); put("siren_keeper", 22, 6); await sun(5); wake(); await secs(1.0); check(Game.auto.running(), "all six jobs"); p.hp = p.max_hp
	p.bot_look(0.5, 0.0); await steps(3); p.take_damage(20.0, &"hit"); check(p.hp < p.max_hp, "someone at the keys can be hurt")
	await secs(21.0); p.hp = p.max_hp; p.take_damage(5000.0, &"hit"); check(p.hp == p.max_hp and not p.downed, "after 20 s of rest nothing hurts them")
	await secs(27.0); check(p.away, "after 45 s the camera flies"); p.bot_look(1.2, 0.0); await steps(4); check(not p.away, "a look around brings them back")

## The Colossus against the base alone, hall at level 2 and already hurt.
func _boss() -> void:
	await village(3); put("siren_keeper", 22, 6); var guns: Array[String] = ["gatling", "tesla", "laser", "mortar", "frost", "artillery", "railsniper"]; await sun(5)
	if Terrain.canyon():
		for k in 22: put("steel_wall", -42.0 + k * 4.0, b.front() + 3.0, 2)
		for r in 4: for k in 10: put(guns[(k + r * 3) % 7], -40.0 + k * 8.8, b.front() + 12.0 + r * 11.0, 2)
	else:
		for r: float in [30.0, 46.0, 62.0]: for k in int(TAU * r / 13.0): put(guns[k % 7], sin(k * 13.0 / r) * r, cos(k * 13.0 / r) * r, 2)
	for x in b.of_kind("upgrader").duplicate(): b.cmd_sell(x.uid)
	b.ev_upgraded(hall().uid, 2, 0); hall().hp = hall().max_hp() * 0.7; s.cmd_set_volume(300); Game.director.process_mode = PROCESS_MODE_INHERIT; idle(); await secs(25.0)
	GameState.kills = GameState.GOAL - 1; GameState._next_ms = 99; GameState.add_kills(1); var t0 := GameState.run_time; var guns_was := b.of_kind("turret").size()
	await until(func() -> bool: return GameState.phase in [GameState.Phase.VICTORY, GameState.Phase.DEFEAT] or hall() == null or hall().dead, 700.0); var left := hall().ratio() if hall() else 0.0
	check(GameState.phase == GameState.Phase.VICTORY, "%d guns beat The Colossus alone in %.0f s" % [guns_was, GameState.run_time - t0]); check(left > 0.4, "the hall holds more than 40%% (%.0f%%), %d guns left" % [left * 100.0, b.of_kind("turret").size()])

# ---------------------------------------------------------------- whole games

## Somewhere legal near the hall.
func near_hall(id: String) -> Vector3:
	var bank := Economy.bank; Economy.bank = {"usd": 900_000_000, "scr": 90000, "cor": 90000, "hrt": 9000}; var out := Vector3.INF
	for r in range(8, 90, 3):
		for k in 24:
			var at := b.snap(Vector3(cos(k * TAU / 24.0) * r, 0, sin(k * TAU / 24.0) * r), id, 0)
			if out == Vector3.INF and b.why_not(id, at, 0) == "": out = at
		if out != Vector3.INF: break
	Economy.bank = bank; return out
func lend(id: String, lv := 1) -> void:
	var at := near_hall(id)
	if at == Vector3.INF: print("STAGE no room for ", id); return
	b.place_free(id, at, 0, lv); print("STAGE %s at %s" % [id, at])
func _jobs_up() -> void:
	if b.of_kind("scavenger").is_empty() and b.of_kind("magnet").is_empty(): lend("scavenger_hub")
	if b.of_kind("repair").is_empty(): lend("repair_bay", 2)
	elif not b.of_kind("repair").any(func(x: Building) -> bool: return x.level >= 2): b.ev_upgraded(b.of_kind("repair")[0].uid, 2, 0); print("STAGE repair_bay to level 2")
	if b.of_kind("upgrader").is_empty(): lend("auto_upgrader")
	if b.of_kind("keeper").is_empty(): lend("siren_keeper")
func _sell(kinds: Array) -> void:
	for k: String in kinds: for x: Building in b.of_kind(k).duplicate(): b.cmd_sell(x.uid)
func _leave(stage: PackedStringArray) -> void:
	for w in stage:
		if w.begins_with("dial"): Net.send_cmd(&"siren", &"cmd_set_volume", [int(w.substr(4))])
		elif w == "hall2": b.ev_upgraded(b.town_hall.uid, 2, 0)
		elif w == "half":
			var n := 0
			for x: Building in b.of_kind("turret").duplicate():
				n += 1
				if n % 2 == 0: b.cmd_sell(x.uid)
		elif w == "no:collect": _sell(["scavenger", "magnet"])
		elif w == "no:repair": _sell(["repair"])
		elif w == "no:rebuild":
			for x: Building in b.of_kind("repair"): b.ev_upgraded(x.uid, 1, 0)
		elif w == "no:upgrade": _sell(["upgrader"])
		elif w == "no:siren": _sell(["keeper"])
	print("STAGE player leaves: ", stage)

func _watch() -> void:
	while Game.world == null or Game.player == null: await get_tree().physics_frame
	p = Game.player; h = Game.horde; b = Game.build; s = Game.siren
	for n in Game.world.get_children(): if n is Bot: bot = n
	var stage := Game.arg("stage", "").split(",", false); var up := "jobs" in stage; var left := false; var vol := s.volume; var lit := false; var tick := 0
	b.removed.connect(func(_x: Building, destroyed: bool) -> void: if destroyed: st.gone += 1)
	b.upgraded.connect(func(x: Building) -> void: if x.data.kind == "dawn" and bot._idle: st["raised" if x.level <= DawnEngine.LIT else "endless"] += 1)
	b.built.connect(func(x: Building) -> void:
		if bot._idle: st.again += 1
		if x.data.kind == "dawn" and bot._idle: st.raised += 1)
	s.level_changed.connect(func(_l: int) -> void: if bot._idle: st.siren_up += 1)
	s.unlocked_changed.connect(func(_l: int) -> void: if bot._idle: st.siren_up += 1)
	GameState.phase_changed.connect(func(ph: GameState.Phase) -> void:
		if ph == GameState.Phase.BOSS: st.goal_t = GameState.run_time; _count(1)
		if ph in [GameState.Phase.VICTORY, GameState.Phase.DEFEAT]: st.end = GameState.Phase.keys()[ph]; _tell())
	Game.bosses.boss_defeated.connect(func() -> void: st.down_t = GameState.run_time; st.hall = b.town_hall.level; st.hall_hp = snappedf(b.town_hall.ratio(), 0.01); _count(2))
	var stop := float(Game.arg("quit_at", "1e9")) - 2.0; var sums := [0.0, 0.0, 0]
	while st.end == "":
		await get_tree().physics_frame
		if not GameState.active(): continue
		if Game.dawn.lit and not lit: lit = true
		if Game.dawn.lit and not Game.auto.treasury.feed and not Game.flag("no_feed"): Net.send_cmd(&"auto", &"cmd_treasury", ["feed", 1])
		if up and (lit or Game.flag("stage_now")): up = false; _jobs_up()
		var auto := Game.auto; var now := GameState.run_time; var dt := 1.0 / 60.0
		if auto.running() and st.all_t < 0.0: st.all_t = snappedf(now, 0.1); st.all_k = GameState.kills; _count(0); print("STAGE all six jobs at %.1f s, kills %d, dial %d" % [now, GameState.kills, s.volume])
		if bot._idle and not left:
			left = true; st.idle_t = snappedf(now, 0.1); st.idle_k = GameState.kills; _leave(stage); st.hall_was = b.town_hall.level; vol = s.volume
			if st.all_t < 0.0: _count(0)
		if left or (st.all_t >= 0.0 and not Game.flag("afk_from")):
			if s.volume < vol and GameState.phase == GameState.Phase.PLAYING:
				st.turns += 1
				var k := auto.keeper; var room := 8.0 + 0.6 * b.of_kind("turret").size(); var why: Array[String] = []
				if s._hall_hurt < 1.5: why.append("hall")
				if k.inside() > room: why.append("inside")
				if k._losses.size() >= maxf(3.0, b.buildings.size() * 0.02): why.append("losses")
				if Game.dawn.lit and Game.dawn.dim: why.append("dark")
				var w := "+".join(why) if not why.is_empty() else "other"; st.why[w] = st.why.get(w, 0) + 1
				if st.kept.size() < 40: st.kept.append("%d:%d>%d %s" % [now, vol, s.volume, w])
			if GameState.phase == GameState.Phase.PLAYING:
				if s.volume < mini(auto.keeper.want, s.cap()): st.low_s += dt
				sums[0] += Game.hype.value; sums[1] += Game.director.flood; sums[2] += 1; st.hype = snappedf(sums[0] / sums[2], 0.001); st.flood = snappedf(sums[1] / sums[2], 0.001)
			if not auto.running(): st.off_s += dt
			if auto.resting() or p.away: st.rest_s += dt
			if Game.dawn.lit and Game.dawn.dim: st.dark_s += dt
			st.hall_low = minf(st.hall_low, b.town_hall.ratio()) if b.town_hall else 0.0
			tick += 1
			if tick % 600 == 0:
				for m: String in ["usd", "scr", "cor", "hrt"]: if Economy.bank[m] == 0: st.zero[m] = st.zero.get(m, 0) + 10
		vol = s.volume
		if now > stop: st.end = "TIME"; _tell()
	while true: await get_tree().physics_frame  # The bot closes the game.
func _count(k: int) -> void: st.tur[k] = b.of_kind("turret").size(); st.bld[k] = b.buildings.size()
func _tell() -> void:
	st.downs = bot._downs; st.kills = GameState.kills; st.t = snappedf(GameState.run_time, 0.1); st.dial = s.volume; st.siren = s.level; st.usd = Economy.bank.usd; st.jobs = "".join(Game.auto.jobs().map(func(j: Dictionary) -> String: return "1" if j.on else "0"))
	for k: String in ["low_s", "off_s", "rest_s", "dark_s", "hall_low"]: st[k] = snappedf(st[k], 0.01)
	if st.down_t < 0.0 and b.town_hall: st.hall = b.town_hall.level; st.hall_hp = snappedf(b.town_hall.ratio(), 0.01)
	print("IDLE STATS ", JSON.stringify(st))
