extends Node
## Headless audio checks: tools/gd.sh <sandbox> --headless res://scripts/tests/test_audio.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

class FakeSiren extends SirenController:
	func _ready() -> void: position = Vector3(11, 0, -8)
	func _process(_dt: float) -> void: pass
	func _physics_process(_dt: float) -> void: pass
	func effective() -> float: return volume

func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func track(n: StringName) -> float: return Audio._tracks[n].gain if Audio._tracks.has(n) else -1.0
func busy(p: Object) -> int:
	var n := 0
	for q in p.players: n += int(q.playing)
	return n

func _ready() -> void:
	await wait(0.2)
	_names(); await _files()
	var cam := Camera3D.new(); add_child(cam); cam.position = Vector3(0, 2, 12); cam.make_current()
	await get_tree().process_frame; await get_tree().process_frame
	await _spam(); await _coins(); await _loops(); await _siren()
	print("RESULT %s (%d failures)" % ["OK" if fails == 0 else "BAD", fails])
	get_tree().quit(1 if fails else 0)

## Budgets here are three times what a quiet machine needs: tests often run beside other builds.
func _names() -> void:
	var want: Array[String] = []
	for id in DB.weapons: want.append("fire_" + id); if DB.weapons[id].mag > 0: want.append("reload_" + DB.weapons[id].cat)
	for t in DB.tiers: want.append("groan_" + t.id)
	for b: BuildingData in DB.buildings.values(): if b.raw.has("turret"): want.append("turret_" + b.raw.turret.fx)
	for n in Audio.ALIAS: want.append(n)
	for n in Audio.LOOPED: want.append(n)
	for n in Audio.DUCKS: want.append(n)
	want.append_array("miniboss_roar_hulk miniboss_roar_broodmother miniboss_roar_dreadnought hit_flesh hit_head hit_armor kill_pop kill_pop_big explosion_small explosion_medium explosion_big explosion_acid explosion_frost explosion_emp artillery_whistle orbital_beam coin scrap build_place build_deny build_sell build_upgrade repair wall_hit wall_break alarm_breach footstep jump land dash hurt downed revive dry_fire weapon_swap ui_hover ui_click ui_open ui_close ui_deny ui_buy leaper spitter colossus_roar colossus_step colossus_hurt rib_open boss_die siren_explode victory defeat milestone relax storm crimson music_calm music_tense_1 music_tense_2 music_boss siren_t1 siren_t2 siren_t3 siren_t4 siren_t5".split(" "))
	# Every literal name anywhere in the game's scripts.
	var re := RegEx.create_from_string("Audio\\.(?:play|play_at|ui|loop_start)\\(([^\\n]*)"); var lit := RegEx.create_from_string("&\"([a-z0-9_]+)\"")
	for f in _scripts("res://scripts"):
		if f.contains("/tests/") or f.contains("audio_manager"): continue
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			for k in lit.search_all(m.get_string(1).get_slice(";", 0)): want.append(k.get_string(1))
	var missing := {}
	for n in want: if not Audio.has(StringName(n)): missing[n] = 1
	for n: String in ["rage", "hall_dance"]: missing.erase(n)  # An animation inside a call, and the name of a loop: no sounds.
	check(missing.is_empty(), "%d referenced names resolve, missing %s" % [want.size(), missing.keys()])

func _scripts(d: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(d): if f.ends_with(".gd"): out.append(d + "/" + f)
	for s in DirAccess.get_directories_at(d): out.append_array(_scripts(d + "/" + s))
	return out

func _files() -> void:
	var t := Time.get_ticks_usec(); var bad := []; var loops := 0; var n := 0; var worst := 0
	for s in Audio._snd.values():
		for i in s.paths.size():
			var u := Time.get_ticks_usec(); var st := Audio._stream(s, i); worst = maxi(worst, Time.get_ticks_usec() - u); n += 1
			if st == null: bad.append(s.paths[i]); continue
			if s.loop:
				loops += 1
				if st is AudioStreamWAV and (st.loop_mode != AudioStreamWAV.LOOP_FORWARD or absf(st.loop_end / float(st.mix_rate) - st.get_length()) > 0.001) or st is AudioStreamOggVorbis and not st.loop: bad.append("loop " + s.name)
	check(bad.is_empty(), "%d streams load, %d loops set (%.0f ms, worst %.1f ms) %s" % [n, loops, (Time.get_ticks_usec() - t) / 1000.0, worst / 1000.0, bad])
	# Horns and drums run side by side for hours: every stem is a whole number of rounds of the chords, to the sample.
	for g: Array in [["siren_t1", "siren_t2", "siren_t3", "siren_t4", "siren_t5"], Audio.STEMS]:
		var one := 0.0
		for n_: String in g:
			var l := Audio._stream(Audio._snd[StringName(n_)], 0).get_length(); one = l if one == 0.0 else one; var r := l / Audio.SIREN_LOOP
			check(absf(l - one) < 0.00005 and absf(r - roundf(r)) < 0.00001 and r > 0.5, "%s: %.5f s, %.5f rounds" % [n_, l, r])
	var f := Audio.FENCE.map(func(n_: StringName) -> float: return Audio._stream(Audio._snd[n_], 0).get_length()); check(absf(f.max() - f.min()) < 0.00005 and f[0] > 60.0, "the layers of the fence are equally long %s" % str(f))
	Audio.play(&"no_such_sound"); Audio.play_at(&"nor_this", Vector3.ONE); Audio.ui(&"nope"); Audio.loop_start(1, &"nothing"); Audio.loop_stop(99)
	await get_tree().process_frame
	check(true, "missing sounds are silent")

func _spam() -> void:
	var names: Array[StringName] = [&"kill_pop", &"hit_flesh", &"turret_bullet", &"coin", &"explosion_small", &"fire_minigun", &"hit_head", &"hit_armor", &"groan_shambler", &"wall_hit"]
	var total := 0; var worst := 0; var calls := 0; var peak := 0
	for f in 60:
		var u := Time.get_ticks_usec()
		for k in 84:
			var nm := names[(k + f) % names.size()]
			if k % 3 == 0: Audio.play(nm)
			else: Audio.play_at(nm, Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)))
		u = Time.get_ticks_usec() - u; total += u; worst = maxi(worst, u); calls += 84
		peak = maxi(peak, busy(Audio._p2) + busy(Audio._p3))
		await get_tree().process_frame
	check(total < 90000 and worst < 9000, "%d calls in 60 frames: %.2f ms total, worst frame %.2f ms, peak %d voices" % [calls, total / 1000.0, worst / 1000.0, peak])
	var u2 := Time.get_ticks_usec()
	for k in 5000: Audio.play_at(&"kill_pop", Vector3(k % 50, 0, 5))
	u2 = Time.get_ticks_usec() - u2
	check(u2 < 25000, "5,000 kill pops in one frame: %.2f ms" % (u2 / 1000.0))
	var n := 0
	for i in Audio._p3.owners.size(): if Audio._p3.owners[i] == Audio._snd[&"kill_pop"] and Audio._p3.ends[i] > Time.get_ticks_msec(): n += 1
	check(n <= 7, "kill_pop stays under its cap (%d)" % n)
	await get_tree().process_frame
	for k in 200: Audio.play_at(&"groan_shambler", Vector3.ZERO)
	Audio.play(&"ui_click"); await get_tree().process_frame
	check(Audio._snd[&"ui_click"].last > Time.get_ticks_msec() - 200, "interface still speaks under load")

func _coins() -> void:
	await wait(1.6)
	var ps: Array[float] = []
	for k in 12: Audio.play(&"coin"); ps.append(pow(2.0, Audio.PENTA[mini(Audio._coin_i, 5)] / 12.0)); await wait(0.06)
	check(ps[0] == 1.0 and ps[5] > 1.4 and ps.max() <= 2.0, "coin ladder climbs and is capped %s" % str(ps.slice(0, 7)))
	for f in 30:
		for k in 8: Audio.play(&"coin")
		await get_tree().process_frame
	check(Audio.loop_playing("~shimmer"), "coin rain becomes a shimmer")
	await wait(2.5)
	check(not Audio._loops.has("~shimmer"), "and dries up")

func _loops() -> void:
	var n := Node3D.new(); add_child(n)
	Audio.loop_start("flame", &"fire_flamethrower", n); await wait(0.3)
	check(Audio._loops["flame"].p != null and Audio._loops["flame"].p.playing, "loop follows a node")
	n.free(); await wait(0.5); check(not Audio._loops.has("flame"), "loop ends with its node")
	for k in 200: Audio.loop_start(k, &"turret_flame_loop", Vector3(k, 0, 0))
	await wait(0.4)
	var live := 0
	for l in Audio._loops.values(): live += int(l.p != null)
	check(live <= 4, "200 loops share %d voices" % live)
	for k in 200: Audio.loop_stop(k)
	for k in 8: Audio.play(&"fire_cryo"); await wait(0.1)
	check(Audio._loops.has("~fire_cryo") and Audio._loops["~fire_cryo"].gain == 1.0, "repeated play() of a loop holds it open")
	await wait(0.7); check(Audio._loops.is_empty(), "and it stops when the trigger is released (%s)" % str(Audio._loops.keys()))

## The band grows with the Siren, and the two fight songs take turns.
func _turns(s: FakeSiren) -> void:
	var act := Audio._act; s.volume = 60; await wait(9.0); var low: Array = Audio._layer.duplicate(); check(low[0] > 0.4 and low[2] > 0.5 and low[3] < 0.1 and low[5] < 0.05, "a low Siren: only a few of them %s" % str(low))
	s.volume = 500; await wait(9.0); var high: Array = Audio._layer.duplicate(); check(high[0] > 0.9 and high[1] > 0.9 and high[3] > 0.9 and high[2] < 0.1 and high[5] > 0.4, "a loud one: the whole band %s" % str(high))
	var a: AudioStreamPlayer = Audio._tracks[&"tense"].p; var b: AudioStreamPlayer = Audio._tracks[&"fence"].p; check(a.playing and not b.playing and Audio._turn == 0, "the battle has the first round")
	var gap := 0.0; var most := 0.0
	a.seek(127.8); for i in 30: await wait(0.05); var g := track(&"tense") + track(&"fence"); gap = maxf(gap, 1.0 - g); most = maxf(most, minf(track(&"tense"), track(&"fence")))
	check(Audio._turn == 1 and b.playing and not a.playing and track(&"fence") > 0.9 and b.get_playback_position() < 2.5, "then the fence, from its first bar (%.2f, %.1f s)" % [track(&"fence"), b.get_playback_position()]); check(gap < 0.6 and most < 0.6, "no hole and no jumble between them (%.2f, %.2f)" % [gap, most])
	check(Audio._fence_on.min() > 0.8, "all of its layers %s" % str(Audio._fence_on)); b.seek(97.45); await wait(1.5); check(Audio._turn == 0 and a.playing and not b.playing, "and back to the battle"); check(Audio._act == act, "still the same act")

func _siren() -> void:
	check(Game.siren == null and track(&"calm") > 0.0, "menu plays the calm tune")
	var s := FakeSiren.new(); s.volume = 0; s.relaxed = true; add_child(s); GameState.set_phase(GameState.Phase.PLAYING)
	await wait(0.5); check(not Audio._horn.playing, "Relax Mode: siren silent")
	s.relaxed = false; s.volume = 100; s.mix = PackedInt32Array([60, 20, 20, 0, 0]); await wait(0.6); check(not Audio.siren_sounds() and Audio._stem[0] < 0.01, "turned up by nobody: not a sound")
	Audio.siren_call(); await wait(1.0)
	check(Audio._snd[&"siren_start"].last > Time.get_ticks_msec() - 1500 and Audio._stem[0] < 0.01, "it winds up alone first"); await wait(3.5)
	var st := Audio._stem
	check(Audio._horn.playing and st[0] > st[1] and absf(st[1] - st[2]) < 0.01 and st[3] < 0.001 and Audio.siren_beat() >= 0.0, "stems follow the mix %s beat %.1f" % [str(st), Audio.siren_beat()])
	var tp: AudioStreamPlayer = Audio._tracks[&"tense"].p
	check(tp.playing and absf(tp.get_playback_position() - Audio._horn.get_playback_position()) < 0.05, "drums locked to horns (%.1f ms apart)" % (1000.0 * (tp.get_playback_position() - Audio._horn.get_playback_position())))
	check(track(&"tense") > 0.3 and track(&"calm") < 0.4, "music turned tense")
	var lo := st[0]; s.volume = 700; await wait(2.0); check(Audio._stem[0] > lo * 1.4, "louder at 700 (%.2f > %.2f)" % [Audio._stem[0], lo])
	Settings.values["siren_comfort"] = 0.3; Settings.changed.emit("siren_comfort"); await wait(0.1)
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Siren")) < -14.0 and Audio._siren_lp.cutoff_hz < 4000.0, "comfort slider softens the siren")
	Settings.values["siren_comfort"] = 0.7; Settings.changed.emit("siren_comfort")
	await wait(3.0); check(not Audio.siren_sounds() and Audio._snd[&"siren_relax"].last > Time.get_ticks_msec() - 4500 and Audio._stem[0] < 0.01, "once, then it winds down by itself")
	s.volume = 300; await wait(2.0); check(Audio._stem[0] < 0.01 and Audio._horn.playing and Audio.siren_beat() >= 0.0, "it stays quiet, the band keeps its beat")
	await _turns(s)
	s.volume = 0; await wait(0.3)
	s.spin_down = 0.0; s.relaxed = true; await wait(5.0)
	check(not Audio._horn.playing and track(&"relax") > 0.8 and track(&"tense") == 0.0, "then birds")
	s.relaxed = false; s.volume = 300; Audio.siren_call(); await wait(3.5)
	s.dead = true; Audio.siren_overload(); await wait(3.2); check(Audio._stem[0] < 0.01, "overload kills the song")
	GameState.set_phase(GameState.Phase.BOSS); await wait(1.5); check(track(&"boss") > 0.3, "boss music")
	s.free(); await wait(0.2); GameState.set_phase(GameState.Phase.VICTORY); await wait(0.2)
	check(Audio._snd[&"victory"].last > 0, "victory jingle"); GameState.set_phase(GameState.Phase.MENU); await wait(0.2)
	check(true, "survives losing the world")
