extends PlayKit
## The Siren desk in a real village: a draft that nobody hears before it is set, one word for how risky it is, and the floor under
## the dial while a boss is around.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_siren_desk.tscn -- --test [--only=draft,risk,floor,colossus,keeper,saved] [--map=ring]
const Real := preload("res://scripts/tests/measure_risk.gd")
var con: SirenConsole

func play() -> void:
	if want("draft"): await _draft()
	if want("risk"): await _risk()
	if want("floor"): await _floor()
	if want("colossus"): await _colossus()
	if want("keeper"): await _keeper()
	if want("saved"): await _saved()

func desk() -> void: Game.hud.open_siren(); con = Game.hud.screen; await steps(4)
func told(t: String) -> bool: return Game.hud.messages.recent.any(func(r: Array) -> bool: return String(r[0]).contains(t))
func calm() -> void: Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e8; p.hp = 1e8

func _draft() -> void:
	await fresh(); rich(); calm(); s.level = 3; s.unlocked = 3; var heard := []; var mixes := [0]
	s.volume_changed.connect(func(v: int) -> void: heard.append(v)); s.mix_changed.connect(func() -> void: mixes[0] += 1)
	await desk(); check(con._set.disabled and not con.drafted(), "nothing to set yet"); con._set_it(); await steps(3); check(heard.is_empty(), "and pressing it does nothing")
	press(con, "MAX"); con._shift(1, 30); press(con, "-10"); con._pull(); await secs(0.3); check(con._now() == 290 and con._shares()[1] == 30 and con._over, "dial, mix and Overdrive on the desk (%d, %s)" % [con._now(), con._shares()])
	check(s.volume == 0 and s.mix[1] == 0 and s.overdrive == 0.0 and heard.is_empty() and mixes[0] == 0, "nothing of it is heard"); check(not con._set.disabled and s.relaxed, "the button is lit"); check(con._rate > 1.0, "the figures are those of the draft (%.1f a second)" % con._rate)
	con._set_it(); await steps(3); check(heard == [290] and mixes[0] == 1 and s.mix[1] == 30 and s.overdrive > 0.0 and not con.drafted(), "set: one change of each (%s, %d)" % [heard, mixes[0]])
	# Somebody else, or the Keeper, turns it meanwhile.
	con._dial_to(200); s.ev_volume(120); await steps(3); check(con._now() == 200 and con.drafted(), "somebody else sets 120: the draft stays"); s.ev_volume(200); s.ev_volume(180); await steps(3); check(con._now() == 200 and con.drafted(), "also when they pass the very same mark")
	con._shift(1, 10); s.cmd_set_volume(150); await steps(3); check(con._shares()[1] == 40 and s.mix[1] == 30, "so does the mix"); con._dial_to(150); con._shift(1, -10); check(not con.drafted(), "turned back to what is running: nothing to set")
	s.cmd_set_volume(110); await steps(3); check(con._now() == 110, "and the desk follows the Siren again")
	# Thrown away.
	con._dial_to(240); heard.clear(); Game.hud.close_all(); await steps(3); check(s.volume == 110 and heard.is_empty() and told("Siren unchanged"), "closed without setting: gone, and it says so"); Game.hud.messages.recent.clear()
	await desk(); check(con._now() == 110, "a new desk knows nothing of it"); con._dial_to(240); con._set_it(); Game.hud.close_all(); await steps(3); check(s.volume == 240 and not told("Siren unchanged"), "set and closed: no such word")
	# Quiet and the stop never wait.
	await desk(); con._dial_to(270); s._hall_hurt = 99.0; h.clear(); await secs(0.2); press(con, "RELAX"); await steps(3); check(s.volume == 0 and not con.drafted(), "RELAX is heard at once, and drops the draft")
	con._dial_to(100); con._set_it(); con._dial_to(150); s.note_hall_damage(); await steps(3); press(con, "EMERGENCY STOP"); await steps(3); check(s.volume == 0 and s.cut and not con.drafted(), "so is the stop"); Game.hud.close_all()
	s.cmd_set_volume(100); await desk(); con._dial_to(150); p.bot_press("siren_cut"); await steps(4); check(s.volume == 0 and not con.drafted(), "the stop key as well, with the desk open"); Game.hud.close_all(); await steps(2)
	# All or nothing.
	s.overdrive = 0.0; s.overdrive_cd = 50.0; s.cmd_set_volume(100); var m := s.mix.duplicate(); s.cmd_set_volume(200, PackedInt32Array([0, 100, 0, 0, 0]), true); check(s.volume == 100 and s.mix == m, "Overdrive refused: the rest does not happen either")
	s.cmd_set_volume(SirenController.LEAVE, PackedInt32Array([-50, 900, 7, 3, 3])); check(s.volume == 100 and s.mix[0] + s.mix[1] + s.mix[2] == 100 and s.mix[3] == 0, "nonsense becomes a proper mix (%s)" % s.mix); s.cmd_set_volume(SirenController.LEAVE, PackedInt32Array([1, 2])); check(s.volume == 100, "or nothing")

func word(v: int) -> String: return SirenController.RISK[s.risk(v, s.mix, false)]
func _risk() -> void:
	await fresh(); await secs(0.5); note("start: %s" % ", ".join([10, 20, 30, 60, 120].map(func(v: int) -> String: return "%d %s %.2f" % [v, word(v), s.strain(v, s.mix, false)])))
	check(word(0) == "Quiet" and word(10) == "Quiet", "a new village at 10%% is Quiet (%s)" % word(10)); check(word(s.cap()) == "Dangerous", "and Dangerous at MAX (%s)" % word(s.cap()))
	var last := 0; var rising := true
	for v in range(10, s.cap() + 1, 10): var k := s.risk(v, s.mix, false); rising = rising and k >= last; last = k
	check(rising, "louder is never safer"); lay("watchtower", ground(6, -14)); await secs(0.4); check(s.strain(60, s.mix, false) < 4.0 and word(10) == "Quiet" and word(s.cap()) == "Dangerous", "with a turret as well")
	await desk(); con._dial_to(s.cap()); await secs(0.5); check(con._risk == SirenController.Risk.DANGEROUS and s.volume == 0, "the desk says it about the draft"); con._dial_to(10); await secs(0.5); check(con._risk == SirenController.Risk.QUIET, "and follows the hand"); Game.hud.close_all()
	await fresh(); rich(); calm(); s.level = 5; s.unlocked = 5; s.mix = PackedInt32Array([30, 30, 20, 10, 10]); GameState.kills = 300_000; GameState._next_ms = 99; var bare := s.risk(300, s.mix, false); Real._late(b); await secs(1.0)
	note("late, %d guns: %s" % [b.of_kind("turret").size(), ", ".join([200, 300, 400, 500, 600].map(func(v: int) -> String: return "%d %s %.2f" % [v, word(v), s.strain(v, s.mix, false)]))])
	# What measure_risk saw these villages do in 130 s: both hold 300%, the canyon one 400% too, the round one loses 63 of 65 buildings at 400%.
	check(bare == SirenController.Risk.DANGEROUS and word(300) != "Dangerous", "300%% is no danger for a big late village (%s), only without its guns" % word(300))
	check((word(400) != "Dangerous") == Terrain.canyon(), "400%%: held in the canyon, fatal on the round map (%s)" % word(400))
	s.ev_volume(200); hall().hp = hall().max_hp() * 0.5; s.note_hall_damage(); check(word(200) == "Dangerous", "with the hall under attack it is dangerous whatever the sums say"); BuildSystem.mains = false

func _fall() -> void:
	for k in 40:
		for x in Game.bosses.active.duplicate(): h.damage(x.horde_id, 1e9, 0, HordeManager.Src.CHEAT)
		await secs(0.25)
		if not s.boss_here(): break
	await steps(3)

func _floor() -> void:
	await fresh(); rich(); calm(); hall().hp = 1e9; s.level = 2; s.cmd_set_volume(40); check(s.lowest() == 0, "no boss, no floor")
	Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(4); var low := s.cap() / 2; check(s.lowest() == low and s.volume == low and told("A boss is here"), "a Hulk comes: 40 goes up to %d" % s.volume)
	Game.hud.messages.recent.clear(); s.cmd_set_volume(10); check(s.volume == low and told("%d%% is the lowest" % low), "the dial goes no lower, and says why"); s.cmd_set_volume(150); check(s.volume == 150, "louder is fine")
	Game.hud.messages.recent.clear(); cmd(&"siren", &"cmd_cut"); await steps(3); check(s.volume == low and not s.cut and told("%d%% is the lowest" % low), "the emergency stop goes down to it at once and says so"); Game.hud.messages.recent.clear()
	cmd(&"siren", &"cmd_cut"); await steps(3); check(told("is the lowest") and s.volume == low, "and is no dead key down there"); s.cmd_set_volume(SirenController.LEAVE, PackedInt32Array([100, 0, 0, 0, 0])); check(s.volume == low, "the mix moves no dial")
	s.ev_volume(0); await steps(3); check(s.volume == low, "nothing else gets under it either")
	# The desk.
	await desk(); check(con._quiet.text == "DOWN TO %d%%" % low, "the button for quiet says how far: %s" % con._quiet.text); con._dial_to(0); await steps(2); check(con._now() == low and not con.drafted(), "the dial stops there"); con._dial_to(0); check(con._why.contains("is the lowest"), "with the reason: %s" % con._why)
	con._dial_to(120); con._dial_to(20); check(con._now() == low, "so does a draft"); Game.hud.close_all(); s.ev_level(3); await steps(3); check(s.volume == s.cap() / 2, "a taller Siren, a higher floor (%d)" % s.volume); s.cmd_set_volume(200)
	await _fall(); check(s.volume == 200 and s.lowest() == 0, "it falls: 200 was set meanwhile and stays (%d)" % s.volume)
	# What was there before comes back.
	s.cmd_set_volume(30); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); Game.bosses.spawn_miniboss("broodmother", Vector3(20, 0, -110)); await steps(4); check(s.volume == s.cap() / 2, "two of them"); h.damage(Game.bosses.active[0].horde_id, 1e9, 0, HordeManager.Src.CHEAT); await secs(0.5)
	if Game.bosses.active.size() == 1: check(s.volume == s.cap() / 2, "one left: still up")
	Game.hud.messages.recent.clear(); await _fall(); check(s.volume == 30 and told("back to 30%"), "the last one falls: back to 30 (%d)" % s.volume)
	s.ev_level(4); s.cmd_set_volume(100); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(4); check(s.volume == 215, "half of 430 is 215 (%d)" % s.volume); await desk(); con._dial_to(con._now() + 10); check(con._now() == 230, "tens again from there (%d)" % con._now()); con._dial_to(con._now() - 20); check(con._now() == 215, "and back"); Game.hud.close_all()
	# Stopped during the fight: quiet once it is over.
	cmd(&"siren", &"cmd_cut"); await steps(2); await _fall(); check(s.volume == 0, "stopped during the fight: silent after it"); h.clear(); s._hall_hurt = 99.0; await secs(6.5); check(s.relaxed, "and they lie down")
	# Rung for.
	await fresh(); rich(); calm(); hall().hp = 1e8; BossManager.patient = true; GameState._gated = true; GameState.add_kills(5_000, 1); await steps(3); check(GameState.waiting(), "a gate waits"); s.cmd_set_volume(10); cmd(&"siren", &"cmd_ring"); check(Game.bosses.active.is_empty() and s.volume == s.cap() / 2, "rung for and not there yet: up already (%d)" % s.volume)
	check(await until(func() -> bool: return Game.bosses.fighting(), 6.0), "it comes"); check(s.volume == s.cap() / 2, "still up"); await _fall(); await secs(1.0); check(s.volume == 10 and not Game.bosses.called, "and back to 10 after it (%d)" % s.volume); BossManager.patient = false

func _colossus() -> void:
	# As in the game: ringing for it blows the Siren up, and a dead one behaves as ever.
	await fresh(10_000); rich(); calm(); hall().hp = 1e9; s.cmd_set_volume(20); GameState._next_ms = 99; GameState.kills = GameState.goal; Game.bosses.start_finale(); await steps(4)
	check(s.dead and s.lowest() == 0, "the last bell kills the Siren: no floor"); check(await until(func() -> bool: return Game.bosses.colossus != null, 25.0), "The Colossus stands"); await secs(1.0); check(s.volume == 0 and s.dead, "and it stays dead"); cmd(&"siren", &"cmd_cut"); cmd(&"siren", &"cmd_set_volume", [50]); check(s.volume == 0, "whatever is pressed")
	# With a Siren that lives, for whoever changes that one day.
	await fresh(); calm(); hall().hp = 1e9; s.cmd_set_volume(20); Game.bosses.set_physics_process(false); Game.bosses.finale = BossManager.Finale.SILENCE; await steps(3); check(s.volume == s.cap() / 2, "on its way: up to %d" % s.volume)
	Game.bosses.finale = BossManager.Finale.NONE; await steps(3); check(s.volume == 20, "gone: back to %d" % s.volume); Game.bosses.host_event(&"ev_spawn", ["colossus", 900, 0, Vector3(0, 0, -120), 1e6, 1.0, 0.0, 0.0]); await steps(3); check(s.volume == s.cap() / 2, "standing: up to %d" % s.volume)
	s.cmd_cut(); s.cmd_set_volume(0); check(s.volume == s.cap() / 2, "neither stop nor dial gets below")

func _keeper() -> void:
	await fresh(); rich(); calm(); hall().hp = hall().max_hp(); Game.auto._on |= 1 << 4; var k := Game.auto.keeper; s.level = 5; s.cmd_set_volume(400); k.tick(0.5, true); check(k.want == 400, "it holds 400")
	Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(3); var low := s.lowest(); Game.auto._idle = 100.0
	for n in 80: k.tick(0.5, true)
	check(s.volume == low and k.want >= 400, "nobody there and a boss: down to %d, no lower (%d)" % [low, s.volume]); check(SirenKeeper.line(k.status()).contains("a boss is here"), "it says so: %s" % SirenKeeper.line(k.status()))
	for n in 60: hall().hp = hall().max_hp() * 0.4; s.note_hall_damage(); k.tick(0.5, true)
	check(s.volume == low, "not even in trouble (%d)" % s.volume); hall().hp = hall().max_hp(); s._hall_hurt = 99.0; Game.auto._idle = 0.0; await _fall()
	for n in 200: s._hall_hurt = 99.0; k.tick(0.5, true)
	check(s.volume > low and k.want == 400, "after the fight it climbs back (%d of %d)" % [s.volume, k.want])
	# A wish below the floor stays the wish.
	s.cmd_set_volume(40); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(3); k.tick(0.5, true); check(s.volume == low and k.want == 40, "lifted by a boss: no new wish (%d)" % k.want); await _fall(); k.tick(0.5, true); check(s.volume == 40 and k.want == 40, "and back (%d)" % s.volume)

func _saved() -> void:
	await fresh(); rich(); calm(); s.cmd_set_volume(30); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(4); var kept: Dictionary = s.save_state().duplicate(true); var seen: Dictionary = s.net_state().duplicate(true); check(kept.get("own") == 30, "the save knows what comes back (%s)" % str(kept.get("own")))
	await fresh(); calm(); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); s.net_apply(seen); s.save_apply(kept); await steps(4); check(s.volume == s.cap() / 2 and s.own == 30, "loaded: the floor holds (%d)" % s.volume); await _fall(); check(s.volume == 30, "and 30 comes back after the fight (%d)" % s.volume)
	await fresh(); calm(); s.save_apply({"_hall_hurt": 5.0}); s.volume = 10; s._set_relaxed(false); Game.bosses.spawn_miniboss("hulk", Vector3(0, 0, -110)); await steps(4); check(s.volume == s.cap() / 2, "a save from before the rule is lifted as well")
