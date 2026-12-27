extends PlayKit
## What a busy minute sounds like: records real time and counts every sound that starts, for comparing the mix before and after.
##   tools/gd.sh <box> --headless res://scripts/tests/hear_fight.tscn -- --test --out=C:/.../shots/mix/before_ [--map=ring] [--nomusic]
var _n := {}; var _seen := {}; var _recs := {}
func _watch() -> void:
	for n: StringName in Audio._snd:
		var s: Object = Audio._snd[n]
		if int(s.last) != int(_seen.get(n, s.last)): _n[n] = int(_n.get(n, 0)) + 1
		_seen[n] = s.last
func _section(what: String) -> void:
	var l: Array = _n.keys(); l.sort_custom(func(a: StringName, b: StringName) -> bool: return _n[a] > _n[b])
	print("FIGHT %5.1f %s: %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, what, " ".join(l.slice(0, 26).map(func(k: StringName) -> String: return "%s:%d" % [k, _n[k]]))]); _n.clear()
var _t0 := 0
func play() -> void:
	RunFlow.start(5, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; p.set("god", true)
	if Game.flag("nomusic"): AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	var ws := p.weapons; for id: String in ["carbine", "minigun", "pump", "grenadelauncher"]: ws.give(id)
	for k in 6: Game.build.place_free("gatling", ground(-10.0 + k * 4.0, -24.0)) if DB.buildings.has("gatling") else null
	p.teleport(ground(0, -14)); await secs(8.0)
	for bus: String in ["Master", "SFX", "Guns", "Alerts", "UI", "Music", "Horn"]:
		var b := AudioServer.get_bus_index(StringName(bus))
		if b >= 0: var r := AudioEffectRecord.new(); AudioServer.add_bus_effect(b, r); r.set_recording_active(true); _recs[bus] = r
	_t0 = Time.get_ticks_msec(); _watch(); get_tree().process_frame.connect(_watch); await secs(3.0); _section("calm")
	Game.siren.set_volume(200) if Game.siren.has_method("set_volume") else Net.broadcast(&"siren", &"ev_volume", [200]); await secs(8.0); _section("siren 200")
	for id: String in ["carbine", "minigun", "pump", "grenadelauncher"]:
		ws.equip(DB.weapon(id).slot, id); ws.refill(); var end := Time.get_ticks_msec() + 7000; p.bot_fire(true)
		while Time.get_ticks_msec() < end:
			var best := -1; var bd := 1e9
			for i in h.live.size(): if h.live[i] == 1: var d: float = h.pos_of(i).distance_squared_to(p.global_position); if d < bd: bd = d; best = i
			if best >= 0: var to := h.pos_of(best) - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			await steps(6)
		p.bot_fire(false); _section(id)
	Game.bosses.spawn_miniboss("hulk"); await secs(8.0); _section("boss"); Game.bosses.host_event(&"ev_die", [Game.bosses.active[0].uid]); await secs(5.0); _section("boss falls")
	for bus: String in _recs: _recs[bus].set_recording_active(false); _recs[bus].get_recording().save_to_wav(Game.arg("out", "") + bus.to_lower() + ".wav")
