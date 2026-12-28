extends Node
## Comfort settings, visible warnings, badge counters and record rules, in a real world.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_comfort.tscn -- --test --achievements [--map=ring]
var fails := 0
var p: PlayerController
var s: SirenController
var h: HordeManager
var tr: AchievementTracker
func ok(good: bool, what: String) -> void:
	print(("PASS  " if good else "FAIL  ") + what)
	if not good: fails += 1
func secs(t: float) -> void:
	var e := 0.0
	while e < t: await get_tree().physics_frame; e += get_physics_process_delta_time(); p.hp = p.max_hp
func m(k: String) -> float: return float(Platform.tracker.metrics(false)[k])

func _ready() -> void:
	GameState.reset(3); GameState.set_phase(GameState.Phase.PLAYING); add_child(GameWorld.new()); await get_tree().physics_frame
	p = Game.player; s = Game.siren; h = Game.horde; tr = Platform.tracker; p.virtual_input = true
	if Game.hud and Game.hud.guide: Game.hud.guide.skip()
	Game.director.process_mode = PROCESS_MODE_DISABLED
	await secs(1.5)
	ok(tr.enabled(), "tracker counts in this test")
	await _camera(); await _sound(); await _badges(); await _guns(); _records()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); get_tree().quit(fails)

## Largest change of the view while running, strafing, dashing and being shaken, apart from where the body is.
func _shaky() -> Vector3:
	var tilt := 0.0; var fov := 0.0; var up := 0.0; p.bot_look(0.0, 0.0); await secs(0.6); var base := p.base_fov()
	p.bot_move(Vector2(0.4, -1)); p.bot_hold("sprint", true)
	for k in 90:
		if k == 30: p.add_shake(0.8); p.add_recoil(8.0, 3.0); p._land_v = -1.5
		if k == 50: p._zoom_kick(12.0)
		await get_tree().process_frame
		# Placed again right here: the camera of the frame before would stand where the body was then.
		p._place_camera(0.0001)
		var e := p.camera.global_basis.get_euler(); tilt = maxf(tilt, maxf(absf(e.z), maxf(absf(e.x), absf(angle_difference(e.y, p.yaw)))))
		fov = maxf(fov, absf(p.camera.fov - base)); up = maxf(up, absf(p.camera.global_position.y - p._prev.lerp(p._cur, Engine.get_physics_interpolation_fraction()).y - p._eye - p._step_off))
	p.bot_move(Vector2.ZERO); p.bot_hold("sprint", false); await secs(0.5)
	return Vector3(rad_to_deg(tilt), fov, up)
func _camera() -> void:
	p.teleport(Vector3(0, 0.5, 14)); var on := await _shaky()
	ok(on.x > 1.0 and on.y > 4.0 and on.z > 0.02, "by default the view moves (%.2f deg, fov %.1f, %.3f m)" % [on.x, on.y, on.z])
	for q in [["shake", 0.0], ["camera_bob", false], ["speed_fov", false]]: Settings.values[q[0]] = q[1]
	p.teleport(Vector3(0, 0.5, 14)); await secs(0.5); var off := await _shaky()
	ok(off.x < 0.01 and off.y < 0.05 and off.z < 0.002, "all three off: nothing moves it (%.4f deg, fov %.3f, %.4f m)" % [off.x, off.y, off.z])
	for q in [["shake", 1.0], ["camera_bob", true], ["speed_fov", true]]: Settings.values[q[0]] = q[1]

## One shot of each heavy gun: how far the view turns and how much it zooms. The sniper fires often, so it has to stay calm.
func _guns() -> void:
	for id: String in ["sniper", "marksman", "railgun", "doublebarrel"]:
		p.weapons.give(id); p.weapons.equip(DB.weapon(id).slot, id); p.bot_look(0.0, 0.0); await secs(1.5); var base := p.camera.fov; var turn := 0.0; var zoom := 0.0
		p.bot_fire(true)
		for k in 30:
			await get_tree().process_frame; if k == 2: p.bot_fire(false)
			var e := p.camera.global_basis.get_euler(); turn = maxf(turn, maxf(absf(e.x), absf(e.y))); zoom = maxf(zoom, absf(p.camera.fov - base))
		print("one shot of %s: turns %.2f deg, zooms %.2f deg" % [id, rad_to_deg(turn), zoom])
		if id == "sniper": ok(turn > 0.0 and rad_to_deg(turn) < 2.0 and zoom < 2.0, "the sniper does not throw the view about")
		p.bot_fire(false); await secs(0.6)

func _sound() -> void:
	ok(Audio._bus_of(Audio._snd[&"siren_start"], true) == &"Horn" and Audio._bus_of(Audio._snd[&"siren_explode"], true) == &"SFX", "siren blasts leave the effects bus")
	Settings.set_v("siren_comfort", 0.0)
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Horn")) and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Siren")), "0% silences song and blasts"); Settings.set_v("siren_comfort", 0.7)
	Settings.set_v("sfx", 0.0); ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Alerts")), "warnings survive effects at 0"); Settings.set_v("sfx", 0.9)
	Settings.set_v("mono", true); ok(AudioServer.is_bus_effect_enabled(0, 0) and Audio._p3.players[0].panning_strength == 0.0, "mono"); Settings.set_v("mono", false)
	ok(not AudioServer.is_bus_effect_enabled(0, 0) and Audio._p3.players[0].panning_strength > 0.5, "and back")
	var got: Array[StringName] = []; Audio.warned.connect(func(w: StringName, _at: Vector3) -> void: got.append(w))
	Audio._warned_at.clear(); Audio._warn(&"surge", Vector3(0, 0, -100)); Audio._warn(&"surge", Vector3(0, 0, -100)); Audio._warn(&"close", Vector3(0, 0, -100))
	ok(got == ([&"surge", &"close"] as Array[StringName]), "each warning once in 30 s %s" % [got])
	var seen: Array = Game.hud.alarm.pings.map(func(x: Dictionary) -> StringName: return x.kind)
	ok(seen.has(&"surge") and seen.has(&"close"), "and an arrow for whoever plays without sound %s" % [seen]); await secs(0.1)

func _crowd(at: Vector3, n: int) -> void:
	for k in n:
		var i := h.spawn(0, at.x + randf_range(-6, 6), at.z + randf_range(-6, 6))
		if i >= 0: h.rise[i] = 0.0
func _badges() -> void:
	var out := Vector3(0, 0, Terrain.DREAD + 1.0) if Terrain.canyon() else Vector3(0, 0, -200.0)
	out = Terrain.hold(out, 1.0); p.teleport(out + Vector3.UP * (Game.terrain.height_at(out.x, out.z) + 0.3))
	print("danger at the far end %.2f" % SirenController.danger_at(p.global_position))
	s.ev_volume(100); await secs(4.0); ok(m("portal") >= 2.0 and m("loud") == 0.0, "seconds at the portal count (%.1f)" % m("portal"))
	s.level = 6; s.ev_volume(500); await secs(3.0); ok(m("loud") >= 1.0, "louder counts apart (%.1f)" % m("loud"))
	s.ev_volume(0); await secs(1.2); s.ev_relaxed(true); h.clear(); await secs(1.2)
	_crowd(p.global_position + Vector3(0, 0, 9), 60); await secs(2.5); ok(m("woken") >= 30.0, "sleepers woken (%.0f)" % m("woken"))
	await secs(6.0); GameState.stat(1, "kills", 7); await secs(1.5); ok(m("stirred_kills") == 7.0 and m("sleeper_kills") == 0.0, "kills outside among sleepers (%.0f, %.0f)" % [m("stirred_kills"), m("sleeper_kills")])
	h.clear(); p.teleport(Vector3(0, 0.5, 14)); await secs(4.5); s.ev_volume(0); s.ev_relaxed(true); await secs(6.5); GameState.stat(1, "kills", 3); await secs(1.5); ok(m("sleeper_kills") == 3.0 and m("stirred_kills") == 7.0, "cheap kills from inside (%.0f)" % m("sleeper_kills"))
	# The stop, pulled in earnest.
	s.ev_volume(100); await secs(1.2); _crowd(Vector3(0, 0, -9), 8); var hall := Game.build.town_hall; hall.hp = hall.max_hp() * 0.2; Net.send_cmd(&"siren", &"cmd_cut"); await secs(1.3)
	ok(s.cut and m("stop_low") < 0.3 and m("hall_low") < 0.3, "hall health at the stop (%.2f)" % m("stop_low"))
	h.clear(); await secs(8.0); ok(s.relaxed and m("recovered") == 0.0, "quiet, not yet a comeback"); s.ev_volume(100); await secs(1.3); ok(m("recovered") == 1.0, "comeback counted")
	ok(m("quiet") > 5.0, "seconds under 100%% (%.0f)" % m("quiet")); ok(m("guns") == 1.0 and m("big_guns") == 0.0, "only the pistol")
	p.weapons.give("pump"); ok(m("guns") == 2.0 and m("big_guns") == 1.0 and m("mark") == 1.0, "a shotgun is no sidearm")
	ok(m("present") == 1.0 and m("crew") <= 1.0 and m("lit_at") > 1e6, "here all along, no First Light yet")
	# Someone who joins at the end, and someone who comes back.
	var t := GameState.run_time; tr._missed = t * 0.5; ok(m("present") < 0.6, "half a run is not a run"); tr._missed = 0.0
	var ring := {"canyon_win": Terrain.canyon(), "ring_win": not Terrain.canyon()}
	for id: String in ring:
		var mm := tr.metrics(true); mm.merge({"goal": 1_000_000, "kills": 1_000_000}, true); ok(AchievementTracker.passes(Platform.achievements[id].when, mm) == ring[id], id)
		mm.goal = 10_000; ok(not AchievementTracker.passes(Platform.achievements[id].when, mm), "a short run does not count for " + id)
	ok(GameState.peak_volume == 500.0, "peak volume is the dial (%.0f)" % GameState.peak_volume)

func _records() -> void:
	Records._data().runs = {}; var g := GameState.goal; var n := Records.players()
	var run := func(time: float, cont: int, idle: float) -> Dictionary: return {"time": time, "continued": cont, "auto": 1000.0, "idle": idle, "splits": []}
	Records.submit(run.call(900.0, 1, 0.0)); ok(Records.best(n, g).time == 900.0, "a continued win is better than none")
	Records.submit(run.call(1000.0, 0, 0.0)); ok(Records.best(n, g).time == 1000.0 and Records.side(n, g).time == 900.0, "a slower clean win takes the slot")
	Records.submit(run.call(800.0, 2, 0.0)); Records.submit(run.call(700.0, 0, 990.0)); ok(Records.best(n, g).time == 1000.0 and Records.side(n, g).time == 700.0, "continued and hands-off wins stay beside it")
	Records.submit(run.call(950.0, 0, 0.0)); ok(Records.best(n, g).time == 950.0, "a faster clean win replaces it"); Records._data().runs = {}; Records._save()
	ok(DisplayOptions.preset() == DisplayOptions.MEDIUM, "defaults are Medium"); Settings.set_v("glow", false); ok(DisplayOptions.preset() == -1, "one change makes it custom"); DisplayOptions.set_preset(DisplayOptions.DECK); ok(Settings.get_v("render_scale") == 0.8, "Steam Deck preset"); DisplayOptions.set_preset(DisplayOptions.MEDIUM)
