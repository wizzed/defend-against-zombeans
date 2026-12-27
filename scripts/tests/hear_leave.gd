extends PlayKit
## What you hear when you step out of the village: records it in real time and lists every sound that starts.
##   tools/gd.sh <box> --headless res://scripts/tests/hear_leave.tscn -- --test --out=C:/.../shots/leave/ [--map=ring]
var _t0 := 0; var _seen := {}; var _looping := {}
func _watch() -> void:
	var now := (Time.get_ticks_msec() - _t0) / 1000.0
	for n: StringName in Audio._snd:
		var s: Object = Audio._snd[n]
		if s.last > _t0 and s.last != _seen.get(n, 0): _seen[n] = s.last; print("HEAR %5.1f  %s" % [now, n])
	for k: Variant in Audio._loops:
		var l: Object = Audio._loops[k]
		if l.want and not _looping.has(k): _looping[k] = true; print("HEAR %5.1f  LOOP %s (%s) %.0f dB" % [now, l.snd.name, k, l.vol])
	for k: Variant in _looping.keys(): if not Audio._loops.has(k): _looping.erase(k); print("HEAR %5.1f  loop %s ends" % [now, k])
func play() -> void:
	RunFlow.start(5, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true
	p.teleport(ground(0, -4)); await secs(12.0)
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec); rec.set_recording_active(true); _t0 = Time.get_ticks_msec(); get_tree().process_frame.connect(_watch)
	await secs(4.0); var z := 0.0
	while Game.build.border_distance(ground(0, z)) < 6.0 and z > -150.0: z -= 1.0
	print("HEAR %5.1f  --- STEPS OUT (siren %d)" % [(Time.get_ticks_msec() - _t0) / 1000.0, Game.siren.volume]); p.teleport(ground(0, z)); p.set("god", true)
	for k in 28: await secs(0.5); if k % 4 == 0: print("HEAR %5.1f  siren %d, zombeans %d, running %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, Game.siren.volume, h.alive_count, Audio._run])
	rec.set_recording_active(false); rec.get_recording().save_to_wav(Game.arg("out", "") + "leave_%s.wav" % Game.arg("map", "canyon"))
