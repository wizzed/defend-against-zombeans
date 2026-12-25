extends PlayKit
## The first steps: all of them in order by the inputs a player has, each doable at once with what is in the purse, a quiet
## screen meanwhile, and who does not see them: whoever skipped, whoever has played before, and whoever joins a running game.
var g: Guide
var hud: HUD

func play() -> void:
	Guide.asked = true
	if want("order"): await _order()
	if want("ahead"): await _ahead()
	if want("skip"): await _skip()
	if want("back"): await _back()
	if want("lost"): await _lost()
	if want("join"): await _join()
	if want("saved"): await _saved()
	if want("pad"): await _pad()

## A new run for somebody the game has never seen, unless told otherwise.
func begin(flag := false, runs := {}) -> void:
	Records._data().runs = runs; Records._data().furthest = {}; Guide.forget(); Records.set_flag(Guide.FLAG, flag); Records.set_flag("steps_again", false)
	RunFlow.start(77, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(12); grab(); hud = Game.hud; g = hud.guide; await steps(12)
func line() -> String: return g.now().get("t", "")
## Is what the line asks for within reach right now? Shooting always is: the pistol never runs dry.
## zones: only the banners; what roves may shine for a moment when it comes.
func beams(zones := false) -> int:
	var n := 0
	for q: Dictionary in Game.objectives.view._nodes.values(): n += int(q.beam.visible and (not zones or q.zone >= 0))
	return n
func done_by(what: String, t := 3.0) -> void: check(await until(func() -> bool: return g.id() != what, t), "'%s' is ticked off, next is '%s'" % [what, g.id()])

func _order() -> void:
	await begin(); var sh := hud.show_
	check(not g.off and g.id() == "siren" and line() == "Ring the Siren" and g.now().key == "siren_console", "a new player is told to ring the Siren first: %s" % line())
	await secs(0.6); check(hud.steps.visible and hud.steps._c.t == line(), "and it stands on the screen")
	check(HudShow.ALL.all(func(k: String) -> bool: return not sh.on(k)), "nothing else has come up yet"); check(not hud.goal.visible and beams() == 0, "no side goal, no beam (%d)" % beams())
	check(hud.vitals.visible and hud.counter.visible and hud.status.visible, "health, gold, kills and the Siren are there"); check(not hud.front.visible and not hud.radar.visible, "the map waits")
	p.bot_press("siren_console"); await secs(0.4); check(hud.screen_name == "siren" and g.now().has("dial"), "its key opens the desk, the line goes on: %s" % line())
	press(hud.screen, "+10"); await secs(0.2); check(line() == "Press Set it!", "one press is enough: %s" % line()); press(hud.screen, "Set it!"); await secs(0.2); check(s.volume == Guide.FIRST_DIAL, "and then it is heard"); check(g.now().get("ok", false), "it says well done: %s" % line()); await done_by("siren")
	check(g.id() == "shoot" and line() == "Close the Siren", "still at the desk: %s" % line()); hud.close_all(); await secs(0.2); check(line() == "Shoot the zombeans" and g.now().of == Guide.SHOTS, "then the shooting")
	check(await until(func() -> bool: return sh.on("map") and hud.radar.visible, 8.0), "the map comes with the first zombeans"); check(sh.on("clock") and sh.on("hall") and not sh.on("track"), "so do clock and Town Hall, not yet the road to the end")
	var most := 0; var before := GameState.kills; await until(func() -> bool: return h.find_target(p.global_position, 40.0) >= 0, 60.0)
	for k in 40:
		await hunt(3.0, GameState.kills + 1); most = maxi(most, int(g.now().get("n", 0)))
		if g.id() != "shoot" or g._done > 0.0: break
	check(GameState.kills - before >= Guide.SHOTS and most >= Guide.SHOTS - 2, "ten of them (%d, counted up to %d) after %.0f s" % [GameState.kills, most, GameState.run_time]); await done_by("shoot")
	check(g.id() == "turret" and Economy.bank.usd >= int(b.price("watchtower").usd), "a turret next, and the gold is there: %d" % Economy.bank.usd); check(line() == "Build a turret" and g.now().key == "build_mode", line())
	if not Terrain.canyon(): p.teleport(ground(0, -13.5))
	p.bot_press("build_mode"); await secs(0.8); check(p.build_mode and line() == "Place your turret", "the shelf opens at the right one: %s, %s" % [line(), p.build_id]); check(g._spot != Vector3.INF and b.why_not("watchtower", g._spot, 0) == "", "the arrow is on free ground")
	face(g._spot); await secs(0.4); p.bot_press("fire"); await secs(0.3)
	if b.of_kind("turret").is_empty(): note("the arrow's place was not taken"); for a in 12:
		p.bot_look(a * TAU / 12.0, -0.35); await steps(4)
		if b.why_not("watchtower", b.snap(p.build_point(), "watchtower", 0), 0) == "": p.bot_press("fire"); await steps(8); break
	check(b.of_kind("turret").size() == 1, "it stands"); await done_by("turret"); check(g.id() == "gun" and line() == "Stop building", "way out of building: %s" % line()); p.bot_press("build_mode"); await secs(0.3)
	var said := {}
	for k in 60:
		said[line()] = true
		if Economy.bank.usd >= int(Guide.first_gun().cost.usd): break
		if line() == "Pick up the gold": await walk(g.now().at, 1.5, 4.0); await secs(0.5)
		else: await hunt(2.0)
	note("on the way to the gun it said %s" % str(said.keys())); check(said.keys().all(func(t: String) -> bool: return t in ["Shoot for gold", "Pick up the gold", "Buy a gun at the Armory"]), "it says how to get the gold"); check(GameState.run_time < 180.0, "the first gun is within reach after %.0f s" % GameState.run_time)
	var arm: Building = b.of_kind("armory")[0]; check(line() == "Open the Armory" or (line() == "Buy a gun at the Armory" and g.now().at.distance_to(arm.center()) < 8.0), "the arrow is on the Armory: %s" % line()); await walk(arm.global_position, 5.0); face(arm.center()); await secs(0.4); check(line() == "Open the Armory" and g.now().key == "interact", line())
	p.bot_press("interact"); await secs(0.4); check(hud.screen_name == "armory" and line() == "Buy a gun" and Economy.can_afford(Guide.first_gun().cost), line()); p.weapons.buy(Guide.first_gun().id); await secs(0.3); await done_by("gun"); check(p.weapons.owned.size() == 2, "bought"); check(line() == "Close the Armory", line()); hud.close_all(); await secs(0.6); check(sh.on("slots"), "all four slots now")
	check(g.id() == "loud" and line() == "Turn the Siren up", line()); p.bot_press("siren_console"); await secs(0.3); press(hud.screen, "+10"); await steps(3); check(line() == "Turn the dial to %d%%" % Guide.LOUD, "not far enough yet: %s" % line()); press(hud.screen, "+10"); await secs(0.2); check(line() == "Press Set it!" and (hud.screen as SirenConsole).more == (hud.screen as SirenConsole)._set, "the arrow is on the button: %s" % line()); press(hud.screen, "Set it!"); await secs(0.2); check(s.volume >= Guide.LOUD, "at %d%%" % s.volume)
	check(await until(func() -> bool: return g.off and g.bye > 0.0, 3.0), "all done"); hud.close_all(); await secs(0.2); check(line() == "You know it all!" and Records.flag(Guide.FLAG), "a last word, and it is written down")
	await secs(7.5); check(g.now().is_empty() and not hud.steps.visible, "then the line is gone"); check(await until(func() -> bool: return hud.goal.visible, 8.0), "the next goal takes over: %s" % hud.goal.goal.get("t", "")); check(beams(true) == 0 or hud.goal.for_banners(), "beams only for banners asked for (%d)" % beams(true)); note("all steps in %.0f s" % GameState.run_time); check(GameState.run_time < 300.0, "within five minutes")
	s.unlocked = 5; Economy.bank = {"usd": 0}; await secs(1.5)
	if Terrain.canyon(): check(hud.goal.for_banners() == (beams(true) > 0), "banners shine while they are the goal: %s, %d beams" % [hud.goal.goal.get("t", ""), beams(true)])

## Whatever is done already is never asked for.
func _ahead() -> void:
	# In another order: walks away without setting it, and then sets far more than asked for.
	await begin(); hud.open_siren(); await secs(0.3); press(hud.screen, "MAX"); await secs(0.2); hud.close_all(); await secs(0.4); check(s.volume == 0 and g.id() == "siren" and line() == "Ring the Siren", "closed without setting it: still to do (%s)" % line())
	hud.open_siren(); await secs(0.3); check(line() == "Turn the dial to 10%", "and from the start: %s" % line()); press(hud.screen, "MAX"); await secs(0.2); check(line() == "Press Set it!", line()); press(hud.screen, "Set it!"); await secs(0.2); check(s.volume == s.cap(), "at %d" % s.volume); await done_by("siren"); hud.close_all()
	await begin(); rich(); lay("watchtower", ground(6, -14)); p.weapons.give("revolvers"); await secs(0.5); check(g.id() == "siren", "still at the first step"); cmd(&"siren", &"cmd_set_volume", [40]); await done_by("siren")
	GameState.kills = 10; await done_by("shoot", 4.0); check(g.off and Records.flag(Guide.FLAG), "turret, gun and volume were there: nothing left to say (step %d)" % g.step)

func _skip() -> void:
	await begin(); await secs(0.4); check(hud.steps.visible, "the line is up"); g.skip(); await secs(1.0); check(g.off and not hud.steps.visible and g.now().is_empty(), "held H: gone")
	check(Records.flag(Guide.FLAG), "and remembered"); await secs(3.0); check(hud.show_.on("map") and hud.show_.on("clock"), "the panels come at once"); check(hud.goal.visible, "and the next goal: %s" % hud.goal.goal.get("t", ""))
	await begin(true); await secs(1.0); check(g.off and not hud.steps.visible, "not again in the next run")

func _back() -> void:
	await begin(false, {"1_50000_canyon": [{"time": 900.0, "won": true}]}); await secs(1.0); check(g.off and g.now().is_empty(), "somebody who finished a run sees none of it"); check(hud.show_.on("map") and hud.show_.on("slots"), "and has the whole screen")
	Guide.again(); await secs(0.6); check(not g.off and line() == "Ring the Siren", "'Show again' in the settings brings them back in a running game"); g.off = true; Records.set_flag(Guide.FLAG, false)
	RunFlow.start(78, 1_000_000); await steps(20); grab(); g = Game.hud.guide; await steps(6); check(not g.off, "and in the next one"); g.skip(); check(Guide.knows(), "until they are through")

## Lost halfway: the next game goes on with the rest, until they are through or sent away.
func _next_game() -> void: Records._data().furthest = {"1p_1000000_strict": {"kills": 569, "time": 200.0}}; RunFlow.start(79, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(20); grab(); hud = Game.hud; g = hud.guide; await steps(12)
func _lost() -> void:
	await begin(); cmd(&"siren", &"cmd_set_volume", [10]); await done_by("siren"); GameState.kills = 20; await done_by("shoot"); check(g.id() == "turret", "lost at the turret"); GameState.set_phase(GameState.Phase.DEFEAT); await _next_game()
	check(not g.off and g.id() == "turret" and line() == "Build a turret", "the next game goes on there: %s" % line()); lay("watchtower", ground(6, -14)); await done_by("turret"); Economy.bank = {"usd": 0}; h.clear(); await secs(0.3); check(g.id() == "gun" and line() in ["Ring the Siren", "Shoot for gold", "Pick up the gold"], "and there is a way to the gun: %s" % line())
	p.weapons.give("revolvers"); await done_by("gun"); check(g.id() == "loud", "only the volume is left"); GameState.set_phase(GameState.Phase.DEFEAT); await _next_game(); check(g.id() == "loud" and line() == "Turn the Siren up", "a third game: %s" % line())
	cmd(&"siren", &"cmd_set_volume", [Guide.LOUD]); check(await until(func() -> bool: return g.off, 4.0) and Records.flag(Guide.FLAG), "through"); GameState.set_phase(GameState.Phase.DEFEAT); await _next_game(); check(g.off, "and never again")
	await begin(); g.skip(); GameState.set_phase(GameState.Phase.DEFEAT); await _next_game(); check(g.off, "nor for somebody who sent them away"); Guide.forget(); await _next_game(); check(g.off, "nor for a loss from before there were steps")
	# Down on the ground: the way to stop the Siren, by its real key.
	s.ev_volume(40); check(HudMessages.down_stop() == "[siren_cut] stops the Siren right now", HudMessages.down_stop()); Settings.rebind("siren_cut", [KEY_J]); check(Settings.key_text("siren_cut") == "J", "bound anew it is that key"); Settings.custom_binds.erase("siren_cut"); Settings.apply_bind("siren_cut"); Settings.save()
	Pad.use(true); check(HudMessages.down_stop() == "Hold [siren_console] to stop the Siren right now", "on a pad: %s" % HudMessages.down_stop()); Pad.use(false)
	p._go_down(); await steps(3); check(p.downed, "down"); p.bot_press("siren_cut"); await steps(4); check(s.volume == 0 and HudMessages.down_stop() == "", "it does work from there, and then the line goes")
	Game.bosses.spawn_miniboss("hulk"); await steps(3); s.level = 3; s.ev_volume(s.cap()); check("turns the Siren down" in HudMessages.down_stop(), "with a boss about: %s" % HudMessages.down_stop()); p.bot_press("siren_cut"); await steps(4); check(s.volume == s.lowest() and HudMessages.down_stop() == "", "down to %d%%, and nothing more to say" % s.volume)

## Somebody comes into a game that is going on: only what makes sense.
func _join() -> void:
	await begin(); g.off = true; cmd(&"siren", &"cmd_set_volume", [40]); GameState.kills = 500; rich(); lay("watchtower", ground(6, -14)); await secs(0.3)
	Economy.bank.usd = 400; g.step = 0; g._begun = false; g.off = false; await secs(0.3); check(g.id() == "gun" and line() == "Buy a gun at the Armory", "rung, shot and built already: only the gun is left (%s)" % line())
	p.weapons.give("revolvers"); await secs(2.0); check(g.off, "and then nothing")
	Records.set_flag(Guide.FLAG, false); g.step = 0; g._begun = false; g.off = false; await secs(0.3); check(g.off and not Records.flag(Guide.FLAG), "with nothing to learn it stays away, and is not taken for learnt")

## A continued run goes on where it was and never starts them again.
func _saved() -> void:
	await begin(); cmd(&"siren", &"cmd_set_volume", [10]); await done_by("siren"); GameState.kills = 4; await secs(0.2); var kept: Dictionary = g.save_state(); await begin(); GameState.kills = 4; g.save_apply(kept); s.ev_volume(10); await secs(0.4)
	check(not g.off and g.id() == "shoot" and int(g.now().get("n", -1)) == 4, "goes on at the shooting with 4 of 10: %s" % str(g.now().get("n", -1)))
	g.skip(); kept = g.save_state(); await begin(); g.save_apply(kept); await secs(0.4); check(g.off and g.now().is_empty(), "a run that was through them stays without"); await begin(); g.save_apply({"step": 3}); await secs(0.4); check(g.off, "so does a save from before they existed")
	Guide.again(); await begin(); Records.set_flag("steps_again", true); g.save_apply({}); await secs(0.4); check(not g.off and g.id() == "siren", "unless asked for in the settings"); Records.set_flag("steps_again", false)

func _pad() -> void:
	await begin(); Pad.use(true); await secs(0.4); check(Settings.key_text(g.now().key) == Settings.key_text("siren_console") and Settings.key_text("siren_console") != "F", "a pad shows its own button: %s" % Settings.key_text("siren_console"))
	Pad.use(false); Settings.rebind("siren_console", [KEY_G]); await secs(0.2); check(Settings.key_text(g.now().key) == "G", "a key bound anew is the one shown: %s" % Settings.key_text("siren_console")); check(hud.status.key() == "G", "on the Siren's plate as well")
	Settings.custom_binds.erase("siren_console"); Settings.apply_bind("siren_console"); Settings.save()
